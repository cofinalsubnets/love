; src/apps/fat.l -- FAT32 read and written (module 'fat), and `love fat` (module 'fatcmd).
;
; a device is a chain (rd wr nsec [ms]): (rd lba n) -> n*512 bytes | (), (wr lba s) ->
; sectors written | (). ms, when present, is the one time stamped, so the same files
; give the same image; else the clock.
; the surface (paths "/"-split, case-insensitive):
; case-insensitive, the FAT way):
;   (fat-mkfs dev)         -> 1 | ()        format the whole device FAT32
;   (fat-mount dev)        -> fs | ()
;   (fat-ls fs path)       -> (1 names) | ()
;   (fat-stat fs path)     -> (1 size attr) | ()
;   (fat-read fs path)     -> (1 bytes) | ()
;   (fat-write fs path s)  -> 1 | ()        create or replace, parent must exist
;   (fat-mkdir fs path)    -> 1 | ()
;   (fat-rm fs path)       -> 1 | ()        a file, or an empty dir
;   (fat-rename fs from to) -> 1 | ()       a file over a file, an empty dir over an empty dir
;   (fat-mtime fs path)    -> ms | ()       the write time, at dos's 2 s grain
;   (fat-hold fs) (fat-release fs) -> 1      mark the volume in use, and cleanly stopped
;   (fat-clean? fs)        -> 1 | 0         whether its last use stopped cleanly
; a stop at any point (a crash, a power cut) leaves each file its old self or its new one,
; and at worst clusters leaked: entries change in place, a sector at a time, in an order
; that never names a free cluster
;   (fat-disk d)           -> the kernel's disk d as a dev | (); () the first
; and a dev's GPT, read:
;   (gpt-parts dev)        -> [[name first count type uid] ..] in table order | () for no GPT;
;                             name its label, type its GUID spelled as blkid does, uid the
;                             partition's own GUID as its 16 bytes
;   (gpt-dev dev p)        -> partition p (one of gpt-parts') as a dev, kept inside it
;   (gpt-find dev name)    -> the partition labelled name | ()
;
; presence rides the (1 _) wrapper: an empty file or dir is a real answer.
; long names: UCS-2's low byte (past 255 reads ?); 8.3 when it fits, else LFN over
; a ~N alias, mtools-compatible.
; FAT32 only: under 65525 clusters the type is FAT16 by definition, so fat-mkfs
; refuses a device under ~33 MB.
(module (fat fat-mkfs fat-mount fat-ls fat-stat fat-read fat-write fat-mkdir fat-rm fat-rename fat-mtime
         fat-hold fat-release fat-clean?
         fat-disk gpt-parts gpt-dev gpt-find)
(borrow '(bytes cal))
(:
   ; --- little-endian scalars ---
   (w16 b i v) (pin b i (v & 255), pin b (i + 1) (v >> 8 & 255), ())
   (w32 b i v) (w16 b i v, w16 b (i + 2) (v >> 16))
   (bcopy b i s) (#s @ n (n ? (pour b i s 0 n), ()))      ; pour refuses an empty
   (bfill b i n v) (n ? (pin b i v, bfill b (i + 1) (n - 1) v))

   ; --- the fs tablet, read by slot: 0 rd, 1 wr, 2 spc, 3 rsvd, 4 nfats, 5 fatsz,
   ;     6 rootcl, 7 data0, 8 nclus, 9 fat-cache lba, 10 fat-cache string, 11 free hint,
   ;     12 the device's own time (ms) or () ---
   (rd1 f lba) (f 0 lba 1)
   (rdn f lba n) (f 0 lba n)
   (wr1 f lba s) (f 1 lba s)

   ; --- the FAT itself, one cached sector over it ---
   (fat-sec f cl) (f 3 + cl * 4 // 512)
   (fat@ f cl)                                        ; 28 bits
    (: lba (fat-sec f cl)
       s (lba = f 9 ? (f 10)
          (rd1 f lba @ t (pin f 9 lba, pin f 10 t, t)))
       (rdle s (cl * 4 % 512) 4 & 0x0FFFFFFF))
   (fat! f cl v)                                      ; both copies, top nibble kept
    (: lba (fat-sec f cl)
       s (lba = f 9 ? (f 10) (rd1 f lba))
       b (cask 512) _ (bcopy b 0 s)
       off (cl * 4 % 512)
       _ (w32 b off ((rdle s off 4 & 0xF0000000) + (v & 0x0FFFFFFF)))
       t (string b)
       (wr1 f lba t,
        wr1 f (lba + f 5) t,                          ; the mirror
        pin f 9 lba, pin f 10 t, ()))
   (fat-end? v) (0x0FFFFFF8 <= v)
   ; a file's clusters first to last, at most `most`; a cluster seen twice is a loop: stop
   (fat-cl? f cl) (1 < cl && cl <= f 8 + 1)
   (chain-upto f cl most)
    (: seen {}
       (go c k acc) (fat-cl? f c && 0 < k && !(peep seen c 0) ?
                       (pin seen c 1, go (fat@ f c) (k - 1) (c . acc))
                       (rev acc))
       (go cl most ()))
   (chain-of f cl) (chain-upto f cl (f 8))
   (chain-zap f cl)
    (: (go c k) (fat-cl? f c && 0 < k ? (fat@ f c @ nx (fat! f c 0, go nx (k - 1))))
       (go cl (f 8)))
   ; one free cluster, marked end -- () when the disk is full
   (fat-take f)
    (:- (go (f 11) n) n (f 8) (go cl left)
     (left ?  (: c (n + 1 < cl ? 3 cl)
                (fat@ f c ? (go (c + 1) (left - 1))
                 (fat! f c 0x0FFFFFFF, pin f 11 (c + 1), c)))))
   ; k fresh clusters chained -- () (and nothing kept) when the disk fills mid-take
   (chain-take f k) (k ?
                     (fat-take f @ c
                      (? !(charm? c) ()
                         (k = 1) [c]
                         (chain-take f (k - 1) @ r
                          (two? r ? (fat! f c <r, c . r)
                           (fat! f c 0, ()))))))

   ; --- clusters <-> bytes ---
   (clu-lba f c) (f 7 + f 2 * (c - 2))
   (clu-rd f c) (rdn f (clu-lba f c) (f 2))
   (clu-wr f c s) (wr1 f (clu-lba f c) s)
   (clu-bytes f) (f 2 * 512)
   ; a whole chain's bytes, and bytes laid over a chain (the tail zero-padded)
   (chain-rd f cl most) (map (clu-rd f) (chain-upto f cl most) @ l (atom? l ? "" (cats l)))
   (chain-wr f cls s)
    (: cb (clu-bytes f)
       n #s
       (go c off) (atom? c ? 1
                   (: hi (off + cb < n ? (off + cb) n)
                      b (cask cb)
                    (bcopy b 0 (snip s off hi),
                     clu-wr f <c (string b),
                     go >c (off + cb))))
       (go cls 0))

   ; --- names: FAT is case-blind; 8.3 when it fits, LFN over an alias when not ---
   (up1 c) (97 <= c <= 122 ? (c - 32) c)
   (dn1 c) (65 <= c <= 90 ? (c + 32) c)
   (name=? a b) (#a @ n
                   (n = #b &&
                    ((: (go i) (i < n ? (up1 (a i) = up1 (b i) ? (go (i + 1)) 0) 1)) 0)))
   ; split at the last dot: (base . ext), ext "" when dotless
   (splitext s) (: n #s
                   (go i d) (? (i < n) (go (i + 1) (s i = 46 ? i d))
                               (d < 0) (s . "")
                               (snip s 0 d . snip s (d + 1) n))
                   (go 0 -1))
   (plain? c) (alnum? c || c = 95 || c = 45 || c = 126)
   (allc? s p) ((: (go i) (i < #s ? (p (s i) ? (go (i + 1)) 0) 1)) 0)
   (lower? s) (allc? s (\ c !(65 <= c <= 90)))
   (upper? s) (allc? s (\ c !(97 <= c <= 122)))
   (upcopy b i s) (: (go j) (j < #s ? (pin b (i + j) (up1 (s j)), go (j + 1)))
                     (go 0))
   ; the 11 raw name bytes + basis flags | () when the name needs LFN
   (fit83 s)
    (splitext s @ (b . e)
     (#b && #b <= 8 && #e <= 3 &&
      allc? b plain? && allc? e plain? &&
      (lower? b || upper? b) &&
      (lower? e || upper? e) ?
      (cask 11 @ r
       (bfill r 0 11 32,
        upcopy r 0 b,
        upcopy r 8 e,
        [(string r) ((lower? b ? 8 0) + (lower? e ? 16 0))]))))
   (cksum n11) (foldl (\ s i (255 & n11 i + ((s & 1) << 7) + (s >> 1))) 0 ^11)
   ; the ~N alias: up to 6 plain upcased chars + "~" + N, unique among taken raw11s
   (alias gs s)
    (: base ((: (go i acc) (i = #s || 6 <= #acc ? acc
                            (go (i + 1) (alnum? (s i) ? (acc + string [(up1 (s i))]) acc))))
             0 "")
       base' (#base ? base "F")
       (go n) (99 < n ? ()
               (: r (cask 11)
                  _ (bfill r 0 11 32, bcopy r 0 (base' + "~" + show n))
                  t (string r)
                (any (g \ t = peep g 4 ()) gs ? (go (n + 1)) t)))
       (go 1))

   ; --- directory entries. a group is one slot's LFN run + short entry, as a tablet:
   ;     0 name (() for the label and dots: out of lookups, raw kept), 1 attr,
   ;     2 cluster, 3 size, 4 raw11, 5 raw, and once read off a dir 6 the byte offset of
   ;     its first slot, 7 of its short entry ---
   (group nm at cl sz r11 raw) {0 nm 1 at 2 cl 3 sz 4 r11 5 raw}
   lfn-offs '(1 3 5 7 9 14 16 18 20 22 24 28 30)      ; where the 13 UCS-2 chars sit
   (lfn-part s o)                                     ; one LFN entry's text
    (: (ch i) (rdle s (o + i) 2 @ v (!v || v = 0xFFFF ? () (v < 256 ? v 63)))
       (go l) (atom? l ? "" (ch <l @ c (charm? c ? (string [c] + go >l) "")))
     (go lfn-offs))
   (short-name s o flags)                             ; 8.3 back to text, basis flags honored
    (: (part i n lc) ((: (go j acc) (j < n ?
                          (: c (s $ o + i + j)
                             (c = 32 ? (go (j + 1) acc)
                                (go (j + 1) (acc + string [(lc ? (dn1 c) c)]))))
                          acc))
                      0 "")
       b (part 0 8 (flags & 8)) e (part 8 3 (flags & 16))
       (#e ? (b + "." + e) b))
   ; raw dir bytes -> groups. an LFN run rides `start` until its short entry
   ; claims it; a freed slot or the end drops a half-run.
   (dir-scan s)
    (: n #s
       (go o lfn start acc)
        (n <= o ? (rev acc)
           (s o @ c0
              (? !c0 (rev acc)                     ; 0x00: end of directory
                 (c0 = 0xE5) (go (o + 32) "" () acc)
                 (s (o + 11) @ at
                    (at & 15 = 15 ?
                       (go (o + 32) (lfn-part s o + lfn) (charm? start ? start o) acc)
                       (: cl (rdle s (o + 26) 2 + (rdle s (o + 20) 2 << 16))
                          label (at & 8 = 8)
                          nm (#lfn ? lfn (short-name s o (s (o + 12))))
                          dot (name=? nm "." || name=? nm "..")
                          raw (snip s (charm? start && !label ? start o) (o + 32))
                          g (group (label || dot ? () nm) at cl (rdle s (o + 28) 4)
                                   (snip s o (o + 11)) raw)
                          _ (pin g 6 (charm? start && !label ? start o), pin g 7 o)
                          (go (o + 32) "" () (g . acc))))))))
       (go 0 "" () ()))
   (dir-find (g . s) nm)
    (peep g 0 () @ n (string? n && name=? n nm ? g (dir-find s nm)))
   (dir-names gs) (:- (go gs ()) (go m acc) (two? m ?
                                   (go >m (peep <m 0 () @ n (string? n ? (n . acc) acc)))
                                   (rev acc)))

   ; --- a directory, read whole and changed in place: an entry is added into free slots and
   ;     taken out where it sits, so no other entry moves and each step is a sector or two.
   ;     past the end marker the slots are zero: fat-mkfs, a dir's growth and mkfs.fat all
   ;     lay them so ---
   (dir-load f cl) (dir-scan (chain-rd f cl (f 8)))
   ; a byte offset in a dir's chain -> the sector holding it | () past its end
   (dir-lba f cls o) (: cb (clu-bytes f) k (o // cb)
                        (k < #cls ? (clu-lba f (cls k) + (o % cb) // 512)))
   ; bytes over a dir at offset o, a sector at a time in order, the rest of each kept
   (dir-put f cl o s)
    (: cls (chain-of f cl)
       (go o i) (i < #s ?
                  (dir-lba f cls o @ lba
                   (charm? lba ?
                      (: so (o % 512) k (min (512 - so) (#s - i)) b (cask 512)
                         _ (bcopy b 0 (rd1 f lba), bcopy b so (snip s i (i + k)), wr1 f lba (string b))
                         (go (o + k) (i + k)))))
                  1)
       (go o 0))
   ; the first run of n free slots, a freed one or any past the end marker -> its offset | ()
   (dir-room s n)
    (: m (#s // 32)
       (go i run end) (m <= i ? ()
                        (: c (s (i * 32)) e (end || !c)
                           r (e || c = 0xE5 ? (run + 1) 0)
                           (r = n ? ((i - n + 1) * 32) (go (i + 1) r e))))
       (go 0 0 0))
   ; a new group into the first free run its slots fit, the dir grown by a zeroed cluster when
   ; it has none. its LFN slots land before its short entry, which is what makes it be
   (dir-add f cl g)
    (: r (peep g 5 ())
       (dir-room (chain-rd f cl (f 8)) (#r // 32) @ o
        (charm? o ? (dir-put f cl o r)
           (fat-take f @ c
            (charm? c ?
               (: _ (clu-wr f c (zbytes (clu-bytes f)))
                  (fat! f (last (chain-of f cl)) c, dir-add f cl g)))))))
   ; a group out: its short entry freed first, which unmakes it in one sector, then its LFN slots
   (dir-del f cl g)
    (: a (peep g 6 ()) z (peep g 7 ()) r (peep g 5 ())
       (marks o) (o < z ? (string [0xE5] + snip r (o - a + 1) (o - a + 32) + marks (o + 32)) "")
       (dir-put f cl z (string [0xE5]) ? (a < z ? (dir-put f cl a (marks a)) 1)))
   ; a group's short entry, its last 32 bytes
   (short-of g) (peep g 5 () @ r (snip r (#r - 32) #r))
   ; a short entry with its chain and size put anew, and its write time when ms is given
   (reshort sh cl sz ms)
    (: b (cask 32)
       _ (bcopy b 0 sh, w16 b 20 (cl >> 16), w16 b 26 (cl & 0xFFFF), w32 b 28 sz)
       _ (charm? ms ? (dos-at ms @ dt (w16 b 18 <dt, w16 b 22 >dt, w16 b 24 <dt)))
       (string b))

   ; --- paths: the walk answers [dircl nm g|()], () when a mid component is absent
   ;     or no dir; "" and "/" answer [rootcl "" ()] ---
   (comps p)
    (:- (go 0 "" ()) n #p (go i w acc)
     (n <= i ? (rev (#w ? (w . acc) acc))
      (p i @ 47 (go (i + 1) "" (#w @ 0 acc (w . acc)))
             c  (go (i + 1) (w + string [c]) acc))))
   (fat-walk f path)
    (: (go cl cs) (: nm <cs g (dir-find (dir-load f cl) nm)
                   (atom? >cs ? [cl nm g]
                    (tablet? g && (16 & peep g 1 ()) ? (go (peep g 2 ()) >cs))))
       cs (comps path)
       (two? cs ? (go (f 6) cs) [(f 6) "" ()]))

   ; --- timestamps: ms -> the dos (date . time) ---
   (fs-ms f) (f 12 @ () (clock 0) t t)                 ; no time: the clock. 0 is a time, and a bignum is too
   (dos-at ms)                                        ; dos time starts in 1980
    (: ms' (max ms 315532800000) secs (ms' // 1000 % 86400)
       ymd (civil (ms' // 86400000)) y <ymd m <>ymd d <>>ymd
       ((y - 1980 << 9) + (m << 5) + d .
        (secs // 3600 << 11) + (secs // 60 % 60 << 5) + (secs % 60 // 2)))

   ; --- building one entry group for a name ---
   (mk-short n11 flags at cl sz ms)
    (: b (cask 32) _ (bcopy b 0 n11, pin b 11 at, pin b 12 flags)
       dt (dos-at ms) dat <dt tim >dt
       (w16 b 14 tim, w16 b 16 dat, w16 b 18 dat,
        w16 b 20 (cl >> 16), w16 b 22 tim, w16 b 24 dat,
        w16 b 26 (cl & 0xFFFF), w32 b 28 sz,
        string b))
   (mk-lfn nm ck)                                     ; the run, highest seq first
    (: k ((#nm + 12) // 13)
       (chr i) (? (i < #nm) (nm i) (i = #nm) 0 0xFFFF)
       (one seq first)
        (: b (cask 32) o ((seq - 1) * 13)
           _ (pin b 0 (seq + (first ? 64 0)), pin b 11 15, pin b 13 ck)
           (stamp j offs) (two? offs ? (w16 b <offs (chr (o + j)), stamp (j + 1) >offs))
           (stamp 0 lfn-offs,
            string b))
       (go seq first acc) (seq ? (go (seq - 1) 0 (acc + one seq first)) acc)
       (go k 1 ""))
   (mk-group gs nm at cl sz ms)                       ; -> a group | () (no alias left)
    (fit83 nm @ [n11 fl] (group nm at cl sz n11 (mk-short n11 fl at cl sz ms))
     (alias gs nm @ n11
      (string? n11 ?
       (mk-short n11 0 at cl sz ms @ sh
        (group nm at cl sz n11 (mk-lfn nm (cksum n11) + sh))))))

   ; --- mkfs: reserved 32, two fats, one-sector clusters, no label; fsinfo says its counts are
   ;     unknown, since nothing here keeps them ---
   (fat-mkfs dev)
    (: wr <>dev nsec <>>dev
       fatsz ((: (go fz) (: cl (nsec - (32 + 2 * fz))
                            need (((cl + 2) * 4 + 511) // 512)
                            (need <= fz ? fz (go need))))
              1)
       nclus (nsec - (32 + 2 * fatsz))
       (nclus < 65525 ? ()                          ; smaller would be fat16: refuse
          (: b (cask 512)
             _ (pin b 0 0xEB, pin b 1 0x58, pin b 2 0x90, bcopy b 3 "love fat")
             _ (w16 b 11 512, pin b 13 1, w16 b 14 32, pin b 16 2)
             _ (pin b 21 0xF8, w16 b 24 32, w16 b 26 8)
             _ (w32 b 32 nsec, w32 b 36 fatsz, w32 b 44 2)
             _ (w16 b 48 1, w16 b 50 6, pin b 64 0x80, pin b 66 0x29)
             _ (w32 b 67 ((#dev > 3 ? (dev 3 // 1000) (clock 0)) & 0xFFFFFFFF))
             _ (bcopy b 71 "NO NAME    ", bcopy b 82 "FAT32   ", w16 b 510 0xAA55)
             bpb (string b)
             i (cask 512)
             _ (w32 i 0 0x41615252, w32 i 484 0x61417272,
                w32 i 488 0xFFFFFFFF, w32 i 492 0xFFFFFFFF, w32 i 508 0xAA550000)
             inf (string i)
             _ (wr 0 bpb, wr 1 inf, wr 6 bpb, wr 7 inf)
             ; zero both fats + the root cluster, 64 sectors a stroke
             z64 (zbytes 32768)
             (go lba left) (left ?
                            (: k (left < 64 ? left 64)
                             (wr lba (k = 64 ? z64 (snip z64 0 (k * 512))),
                              go (lba + k) (left - k))))
             _ (go 32 (2 * fatsz + 1))                ; the root cluster rides the tail
             ; FAT[0] media, FAT[1] end, FAT[2] the root dir's end
             fb (cask 512)
             _ (w32 fb 0 0x0FFFFFF8, w32 fb 4 0x0FFFFFFF, w32 fb 8 0x0FFFFFFF)
             ft (string fb)
             (wr 32 ft, wr (32 + fatsz) ft, 1))))

   ; --- mount: the bpb read back, refused unless it is the FAT32 this writes; else an
   ;     MBR's first FAT32 partition (types 0x0B, 0x0C), the way a PC lays a card ---
   (fat-mount dev)
    (fat-bpb dev @ f
     (f ? f
        (<dev 0 1 @ s
         (string? s && rdle s 510 2 = 0xAA55 ?
            (mbr-part s 0 @ p (p ? (fat-bpb (part-dev dev <p <>p))))))))
   (mbr-part s i)
    (i < 4 ? (s (450 + 16 * i) @ t
              (t = 11 || t = 12 ? [(rdle s (454 + 16 * i) 4) (rdle s (458 + 16 * i) 4)]
                 (mbr-part s (i + 1)))))
   ; a device seen from lba o on, n sectors long
   (part-dev dev o n)
    ((l \ k \ <dev (l + o) k) . (l \ x \ <>dev (l + o) x) . n . >>>dev)
   (fat-bpb dev)
    (: rd <dev s (rd 0 1)
       (? !(string? s) ()
          (rdle s 510 2 != 0xAA55 || rdle s 11 2 != 512 || rdle s 22 2 || !(rdle s 36 4)) ()
          (: spc (s 13) rsvd (rdle s 14 2) nfats (s 16) fatsz (rdle s 36 4)
             nsec (rdle s 32 4) data0 (rsvd + nfats * fatsz)
             {0 rd 1 <>dev 2 spc 3 rsvd 4 nfats 5 fatsz 6 (rdle s 44 4)
              7 data0 8 ((nsec - data0) // spc) 9 () 10 () 11 3
              12 (#dev > 3 ? (dev 3) ())})))

   ; --- the verbs ---
   (fat-ls f path)
    (fat-walk f path @ [dcl nm g]
     (: cl (#nm ? (tablet? g && (peep g 1 () & 16) ? (peep g 2 ())) dcl)
      (charm? cl ? [1 (dir-names (dir-load f cl))])))
   (fat-stat f path)
    (fat-walk f path @ [_ _ g]
     (tablet? g ? [1 (peep g 3 ()) (peep g 1 ())]))
   (fat-read f path)
    (fat-walk f path @ [_ _ g]
     (!(tablet? g) || peep g 1 () & 16 ? ()
        (peep g 3 () @ sz
         (sz ? [1 (snip (chain-rd f (peep g 2 ()) ((sz + clu-bytes f - 1) // clu-bytes f)) 0 sz)]
               [1 ""]))))
   ; the order is the safety: the new chain laid, then one sector names it (the old entry
   ; rewritten where it sits, or a new one added), then the old chain freed. a stop anywhere
   ; leaves the old file whole or the new one, at worst with clusters leaked
   (fat-write f path s)
    (fat-walk f path @ [dcl nm old]
     (!#nm || tablet? old && peep old 1 () & 24 ? ()
        (: cb (clu-bytes f)
           need ((#s + cb - 1) // cb)
           cls (chain-take f need)
           (need && atom? cls ? ()                  ; disk full; nothing changed
              (: _ (need ? (chain-wr f cls s))
                 c (need ? <cls 0)
                 ok (tablet? old ?
                       (dir-put f dcl (peep old 7 ()) (reshort (short-of old) c #s (fs-ms f)))
                       (mk-group (dir-load f dcl) nm 32 c #s (fs-ms f) @ ng
                        (tablet? ng ? (dir-add f dcl ng))))
                 (ok ? (tablet? old && 1 < peep old 2 () ? (chain-zap f (peep old 2 ())), 1)
                  (need ? (chain-zap f <cls),
                   ())))))))
   (fat-mkdir f path)
    (fat-walk f path @ [dcl nm g]
     (!#nm || tablet? g ? ()                 ; no name, or it exists
        (chain-take f 1 @ cls
           (atom? cls ? ()
              (: c <cls cb (clu-bytes f)
                 b (cask cb)
                 _ (bcopy b 0 (mk-short ".          " 0 16 c 0 (fs-ms f)),
                    bcopy b 32 (mk-short "..         " 0 16 (dcl = f 6 ? 0 dcl) 0 (fs-ms f)),
                    clu-wr f c (string b))
                 ng (mk-group (dir-load f dcl) nm 16 c 0 (fs-ms f))
                 ok (tablet? ng ? (dir-add f dcl ng))
                 (ok ? 1 (chain-zap f c, ())))))))
   (fat-rm f path)
    (fat-walk f path @ [dcl nm g]
     (!(tablet? g) ? ()
        (: at (peep g 1 ()) cl (peep g 2 ())
           ; the entry goes first, then its chain: a stop between leaks clusters, never
           ; leaves an entry over free ones another file could take
           (at & 16 && two? (dir-names (dir-load f cl)) ? ()   ; a dir must be empty
              (dir-del f dcl g ? (1 < cl ? (chain-zap f cl), 1))))))
   ; rename: the entry moves, its chain and times stay. the new name is made before the old
   ; goes, so a refusal or a crash between leaves the old name, or both, never neither. a
   ; file replaces a file and an empty dir an empty dir, the entry there taking the moved
   ; one's chain in place; a dir never moves under itself
   (fat-rename f from to)
    (fat-walk f from @ [sd sn sg]
     (fat-walk f to @ [dd dn dg]
      (: at (tablet? sg ? (peep sg 1 ()) 0)
         dir? (at & 16)
         cl (tablet? sg ? (peep sg 2 ()) 0)
         same (sd = dd && name=? sn dn)            ; the one entry, its case changed
         (? (!(tablet? sg) || !#dn || at & 8 || name=? dn "." || name=? dn "..") ()
            (dir? && under? f cl dd (f 8)) ()
            (tablet? dg && !same && in-way? f dir? dg) ()
            (: over (tablet? dg && !same)
               made (? over (dir-put f dd (peep dg 7 ()) (onto (short-of dg) (short-of sg)))
                       (mk-group (dir-load f dd) dn at cl (peep sg 3 ()) (fs-ms f) @ ng
                        (tablet? ng ?
                           (dir-add f dd (pin ng 5 (keep-times (peep sg 5 ()) (peep ng 5 ())))))))
               (made ?
                  (: _ (dir-del f sd sg)
                     _ (dir? && sd != dd ? (repoint f cl dd))
                     _ (over && 1 < peep dg 2 () ? (chain-zap f (peep dg 2 ())))
                     1)))))))
   ; the entry at a replaced name keeps its name and takes the rest of the moved one's
   (onto dsh ssh) (: b (cask 32) _ (bcopy b 0 ssh, bcopy b 0 (snip dsh 0 11), pin b 12 (dsh 12))
                     (string b))
   ; what stands at the new name refuses unless it is the same kind, and a dir there is empty
   (in-way? f dir? dg)
    (peep dg 1 () & 16 @ d
     (dir? ? (!d || two? (dir-names (dir-load f (peep dg 2 ())))) d))
   (dotdot? g) (peep g 4 () = "..         ")
   ; a dir's parent, by its .. entry (0 there means the root)
   (dotdot f cl)
    (filter dotdot? (dir-load f cl) @ l
     (two? l && 1 < peep <l 2 () ? (peep <l 2 ()) (f 6)))
   ; is d the dir a or under it, k steps at most
   (under? f a d k) (? (d = a) 1 (d = f 6 || k <= 0) 0 (under? f a (dotdot f d) (k - 1)))
   ; a moved dir's .. names its new parent
   (repoint f cl pd)
    (filter dotdot? (dir-load f cl) @ l
     (two? l ? (dir-put f cl (peep <l 7 ()) (reshort (short-of <l) (pd = f 6 ? 0 pd) 0 ()))))
   ; the short entry's times (bytes 13..19 and 22..25) from old onto new, each its group's
   ; last 32 bytes
   (keep-times old new)
    (: o (#old - 32) n (#new - 32) b (cask #new)
       _ (bcopy b 0 new, bcopy b (n + 13) (snip old (o + 13) (o + 20)),
          bcopy b (n + 22) (snip old (o + 22) (o + 26)))
       (string b))
   ; --- the volume's clean bit, FAT[1]'s bit 27 as linux keeps it: cleared while a mount is
   ;     in use, set again when it stops cleanly, so a stop that was not is seen ---
   (fat-clean? f) (fat@ f 1 & 0x08000000 ? 1 0)
   (fat-hold f) (fat@ f 1 @ v (fat! f 1 (v - (v & 0x08000000)), 1))
   (fat-release f) (fat@ f 1 @ v (fat! f 1 (v | 0x08000000), 1))
   ; the write time, ms since 1970 at dos's 2 s grain | () for the root or an unset date
   (fat-mtime f path)
    (fat-walk f path @ [_ _ g]
     (tablet? g ?
        (: r (peep g 5 ()) o (#r - 32)
           tm (rdle r (o + 22) 2) dt (rdle r (o + 24) 2)
           (dt ? (: z (epoch-days ((dt >> 9) + 1980) ((dt >> 5) & 15) (dt & 31))
                    s ((tm >> 11) * 3600 + ((tm >> 5) & 63) * 60 + (tm & 31) * 2)
                    (1000 * (z * 86400 + s)))))))

   ; --- a dev's GPT: its partitions, each a dev of its own ---
   (gpt-hx v n) (zpad n (radix v 16))
   gpt-unused (string (map (_ \ 0) ^16))
   ; mixed-endian, as everyone spells it: three little words, then the bytes
   (gpt-guid s) (gpt-hx (rdle s 0 4) 8 + "-" + gpt-hx (rdle s 4 2) 4 + "-" + gpt-hx (rdle s 6 2) 4 + "-"
                 + join "" (map (i \ gpt-hx (s i) 2) [8 9]) + "-"
                 + join "" (map (i \ gpt-hx (s i) 2) [10 11 12 13 14 15]))
   ; UCS-2's low bytes to the first nul
   (gpt-label s) (: (go i acc) (i + 1 < #s && rdle s i 2 ? (go (i + 2) ((rdle s i 2 @ c (c < 128 ? c 63)) . acc))
                                             (string (rev acc)))
                    (go 0 ()))
   (gpt-parts dev)
    (: rd <dev h (rd 1 1)
       (string? h && snip h 0 8 = "EFI PART" ?
        (: at (rdle h 72 8) n (rdle h 80 4) es (rdle h 84 4)
           t (0 < n <= 1024 && 128 <= es <= 4096 ? (rd at ((n * es + 511) // 512)))
           (string? t ?
              (foldr (\ i acc (: e (snip t (i * es) (i * es + es))
                                 (snip e 0 16 = gpt-unused ? acc
                                    [(gpt-label (snip e 56 128)) (rdle e 32 8) (rdle e 40 8 - rdle e 32 8 + 1)
                                     (gpt-guid e) (snip e 16 32)] . acc)))
                     () ^n)))))
   (gpt-dev dev p)
    (: rd <dev wr <>dev a (p 1) n (p 2)
       [(l \ k \ (0 <= l && l + k <= n ? (rd (a + l) k)))
        (l \ s \ (0 <= l && l + #s // 512 <= n ? (wr (a + l) s)))
        n])
   (gpt-find dev name) (foldr (\ p acc (<p = name ? p acc)) () (gpt-parts dev))

   ; --- one of the kernel's disks as a dev: d its number, () the first ---
   (fat-disk d) (elem 'disk (names ()) ?
                   (ev 'disk d @ n
                      (n ? [(ev 'disk-read d) (ev 'disk-write d) n]))))
) ; module 'fat

; --- `love fat` and `love mkfs.vfat` ---
;   love fat ls|stat|cat|get|put|mkdir|rm IMG PATH ..; love fat mkfs IMG [SIZE]
;   love mkfs.vfat [-C] IMG [BLOCKS] (and mkdosfs): busybox's spelling
; the device is the whole image in memory (a cask), written back only if something
; wrote: the same device shape the laws drive.
; status: 0 ok, 1 the operation said no, 2 usage or an unreadable image.
(module 'fatcmd
(borrow '(fat cli))

(borrow 'posix)
(: fatc-usage "usage: fat {ls|stat|cat|get|put|mkdir|rm|mv|mkfs} IMG [PATH..]"
   mkfsv-usage "usage: mkfs.vfat [-C] IMG [BLOCKS]"
   (fatc-moan m) (say err ("fat: " + m), put err 10, flush err, 1)
   (fatc-die c m) (udie c ("fat: " + m))

   ; a size word: 64M, 40m, 33554432 -> a charm | ().
   (fatc-size s)
    (: n #s
       (dig k a) (? (n <= k) [a ""]
                    (48 <= s k <= 57) (dig (k + 1) (a * 10 + s k - 48))
                    [a (snip s k n)])
       p (dig 0 0)
       v <p sfx <>p
       (? !#s () !(48 <= s 0 <= 57) ()
        (sfx @ "" v
         ("k" || "K") (v * 1024)
         ("m" || "M") (v * 1048576)
         ("g" || "G") (v * 1073741824))))

   ; rd answers a fresh string; wr pours into the cask and marks it dirty.
   (fatc-dev im dirty)
    [(lba \ n \ (cask (n * 512) @ b (pour b 0 im (lba * 512) (n * 512), string b)))
     (lba \ s \ (pour im (lba * 512) s 0 #s, pin dirty 0 1, #s // 512))
     (#im // 512)]

   ; -> [im dirty fs], or dies -- a missing file and a non-FAT32 one told apart.
   (fatc-open img)
    (: t (uread img)
       _ (!t && fatc-die 2 ("cannot read " + img))
       s <>t
       im (cask #s)
       _ (#s && pour im 0 s 0 #s)
       dirty {}
       f (fat-mount (fatc-dev im dirty))
       (tablet? f || fatc-die 2 (img + ": not a FAT32 filesystem"),
        [im dirty f]))
   ; an image laid whole beside itself, synced, then renamed over: a stop leaves the old
   ; image or the new one, never a torn one
   (fatc-save img s)
    (: t (img + ".new~")
       (uwrite t s && !(nom? (fsync t 0)) && !(rename t img) ? 0
          (unlink t, fatc-moan ("cannot write " + img))))
   ; the write-back, only when something wrote
   (fatc-sync img im dirty) (peep dirty 0 0 ? (fatc-save img (string im)) 0)

   (fatc-ls img path)
    (: b (fatc-open img)
       r (fat-ls <>>b path)
     (two? r ? (map (n \ (say out n, put out 10)) (sort <>r), flush out, 0)
      (fatc-moan (path + ": no such directory"))))
   (fatc-stat img path)
    (: b (fatc-open img)
       r (fat-stat <>>b path)
       (two? r ? (say out (show <>r + " bytes, attr " + show <>>r), put out 10, flush out, 0)
          (fatc-moan (path + ": no such file"))))
   (fatc-get img path dst)
    (: b (fatc-open img)
       r (fat-read <>>b path)
       (? (atom? r) (fatc-moan (path + ": no such file"))
          (dst = "" || dst = "-") (say out <>r, flush out, 0)
          (uwrite dst <>r ? 0 (fatc-moan ("cannot write " + dst)))))
   (fatc-put img path src)
    (: t (src @ ("" || "-") [1 (slurp in)] (uread src))
       _ (t || fatc-die 2 ("cannot read " + src))
       b (fatc-open img)
       im <b dirty <>b f <>>b
       ok (fat-write f path <>t)
       (ok ? (fatc-sync img im dirty)
          (fatc-moan (path + ": cannot write (no parent directory, or the disk is full)"))))
   (fatc-mkdir img path)
    (fatc-open img @ b
       (fat-mkdir <>>b path ? (fatc-sync img <b <>b)
          (fatc-moan (path + ": cannot make (it exists, or its parent does not)"))))
   (fatc-rm img path)
    (fatc-open img @ b
       (fat-rm <>>b path ? (fatc-sync img <b <>b)
          (fatc-moan (path + ": cannot remove (no such file, or a directory with things in it)"))))
   (fatc-mv img from to)
    (fatc-open img @ b
       (fat-rename <>>b from to ? (fatc-sync img <b <>b)
          (fatc-moan (from + ": cannot move to " + to
                      + " (no such file, no parent, a different kind or a full directory there, or under itself)"))))
   ; mkfs: a SIZE remakes the image at that size (mkfs.vfat -C); else format in place.
   (fatc-mkfs img size)
    (: have (uread img)
       n (charm? size ? size (? have #(<>have) 0))
       _ (charm? n && 0 < n ? () (fatc-die 2 ("no size for " + img + ", and no image there")))
       _ (n % 512 ? (fatc-die 2 "the size must be a whole number of 512-byte sectors"))
       im (cask n)
       _ (!(charm? size) && have && (<>have @ s (#s && pour im 0 s 0 #s)))
       dirty {}
       (fat-mkfs (fatc-dev im dirty) ?
          (fatc-save img (string im))
          (fatc-moan (img + ": too small for FAT32 (it wants about 33 MB; "
                          + "under 65525 clusters the format IS FAT16)"))))

   (fat-main av)
    (: n #av
       (arg k) (n <= k ? "" (av k))
       v <av img (arg 1) p (arg 2)
       (n < 2 ? (say err (fatc-usage + "\n"), 2)
        (v @
         "ls"    (fatc-ls img p)
         "stat"  (#p || fatc-die 2 "stat wants a path", fatc-stat img p)
         "cat"   (#p || fatc-die 2 "cat wants a path", fatc-get img p "-")
         "get"   (#p || fatc-die 2 "get wants a path", fatc-get img p (arg 3))
         "put"   (#p || fatc-die 2 "put wants a path", fatc-put img p (arg 3))
         "mkdir" (#p || fatc-die 2 "mkdir wants a path", fatc-mkdir img p)
         "rm"    (#p || fatc-die 2 "rm wants a path", fatc-rm img p)
         "mv"    (#p && #(arg 3) || fatc-die 2 "mv wants two paths", fatc-mv img p (arg 3))
         "mkfs"  (fatc-mkfs img (#p ? (fatc-size p)))
         w       (say err ("fat: unknown verb " + w + "\n" + fatc-usage + "\n"),
                  2))))
   ; mkfs.vfat -C BLOCKS: 1024-byte blocks
   (mkfsv-main av)
    (: w (two? av ? <av "")
       as (two? av && <av = "-C" ? >av av)
       (atom? as ? (say err (mkfsv-usage + "\n"), 2)
          (: img <as
             bl (two? >as && fatc-size <>as)
             (fatc-mkfs img (charm? bl && bl * 1024)))))

   E (cite 'verbs 'enlist)
   ; urun: a main that leaves deep; bounded by its image, so a shell may run it in its own process
   _ (E 'fat (udoor 'fat (urun fat-main) fatc-usage 1 1) ['self])
   _ (E 'mkfs.vfat (udoor 'mkfs.vfat (urun mkfsv-main) mkfsv-usage 1 1) ['self])
   _ (E 'mkdosfs (udoor 'mkdosfs (urun mkfsv-main) mkfsv-usage 1 1) ['self]))

) ; module 'fatcmd
