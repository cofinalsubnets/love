; src/apps/sfdisk.l -- `love sfdisk`: a disk's partition table, dos (mbr) or gpt, read and written
; in util-linux sfdisk's script form, on a device or an image file, 512-byte sectors.
; a script as sfdisk takes it: header lines (label, label-id, first-lba, last-lba) and a partition
; a line, fields start= size= type= uuid= name= attrs= bootable, or start,size,type,bootable bare.
; a missing start takes the first free gap (gpt: right after the part before, when it fits), a
; missing size the rest of it, its end at the 1 MiB grain; a size given is laid exactly, where
; sfdisk bends a size that is not whole MiB toward the grain
; dos holds four primaries, no extended; CHS as 255 heads and 63 sectors, 1023/254/63 past it
(module 'sfdisk
(borrow '(bytes posix gz cli))
(: sf-usage "usage: love sfdisk [-n] [-q] DEV < SCRIPT   lay DEV's table from a script
       love sfdisk -d DEV                       the table as a script (--dump)
       love sfdisk -l DEV..                     the table, to read (--list)
  -n, --no-act   lay the table and print it, write nothing
  -q, --quiet    print nothing after a write
"
   grain 2048
   find fsub
   (oops m) (udie 1 ("sfdisk: " + m))
   (digits s) (0 < #s && all (c \ 48 <= c <= 57) (map s ^#s) ? (read s) (oops "\(s): not a number"))
   (lead p l) (? (two? l) (? (p <l) (<l . lead p >l)))
   (pad w s) (#s < w ? (pad w (" " + s)) s)
   (hexs v w) (upper (zpad w (radix v 16)))

   ; --- the device: its size, and sectors at an lba ---
   (dev-bytes p)
    (stat p @ st
       (? !(two? st) (oops "\(p): cannot stat")
          (0 < <st) <st
          (openfd p 0 @ fd (? (charm? fd && 0 <= fd)
                                (: n (ioctl fd 0x80081272 0) _ (close fd) (charm? n ? n 0))  ; BLKGETSIZE64
                                0))))
   (rd p lba n) (uread-at p (lba * 512) (n * 512) @ r (two? r && #(r 1) = n * 512 ? (r 1) (oops "\(p): cannot read sector \(lba)")))
   (wr p lba t) (uwrite-at p (lba * 512) t ? 1 (oops "\(p): cannot write sector \(lba)"))

   ; --- guids: text in sfdisk's case, the disk's bytes with the first three fields little-endian ---
   (rvb b) (foldl (a \ i \ string (b i) + a) "" ^#b)
   (guidb s) (split "-" s @ [a b c d e] (rvb (hex2b a) + rvb (hex2b b) + rvb (hex2b c) + hex2b d + hex2b e)
                            _ (oops "\(s): not a guid"))
   (guids b) (upper (b2hex (rvb (snip b 0 4)) + "-" + b2hex (rvb (snip b 4 6)) + "-" + b2hex (rvb (snip b 6 8))
                     + "-" + b2hex (snip b 8 10) + "-" + b2hex (snip b 10 16)))
   (guid? s) (#s = 36 && #(split "-" s) = 5)
   (uuid4 _) (: r (uread-at "/dev/urandom" 0 16 @ x (two? x ? (x 1) (oops "no /dev/urandom")))
                h (b2hex r)
                (upper (snip h 0 8 + "-" + snip h 8 12 + "-4" + snip h 13 16 + "-"
                        + radix (8 + (r 8 & 3)) 16 + snip h 17 20 + "-" + snip h 20 32)))

   ; --- types: sfdisk's aliases, else a guid (gpt) or a hex byte (dos) ---
   gpt-types {"L" "0FC63DAF-8483-4772-8E79-3D69D8477DE4" "linux" "0FC63DAF-8483-4772-8E79-3D69D8477DE4"
              "S" "0657FD6D-A4AB-43C4-84E5-0933C84B4F4F" "swap" "0657FD6D-A4AB-43C4-84E5-0933C84B4F4F"
              "H" "933AC7E1-2EB4-4F13-B844-0E14E2AEF915" "home" "933AC7E1-2EB4-4F13-B844-0E14E2AEF915"
              "U" "C12A7328-F81F-11D2-BA4B-00A0C93EC93B" "uefi" "C12A7328-F81F-11D2-BA4B-00A0C93EC93B"
              "R" "A19D880F-05FC-4D3B-A006-743F0F84911E" "raid" "A19D880F-05FC-4D3B-A006-743F0F84911E"
              "V" "E6D6D379-F507-44C2-A23C-238F2A3DF928" "lvm" "E6D6D379-F507-44C2-A23C-238F2A3DF928"}
   dos-types {"L" 0x83 "linux" 0x83 "S" 0x82 "swap" 0x82 "U" 0xEF "uefi" 0xEF "R" 0xFD "raid" 0xFD
              "V" 0x8E "lvm" 0x8E "H" 0x83 "home" 0x83}
   type-names {"0FC63DAF-8483-4772-8E79-3D69D8477DE4" "Linux filesystem" "0657FD6D-A4AB-43C4-84E5-0933C84B4F4F" "Linux swap"
               "933AC7E1-2EB4-4F13-B844-0E14E2AEF915" "Linux home" "C12A7328-F81F-11D2-BA4B-00A0C93EC93B" "EFI System"
               "A19D880F-05FC-4D3B-A006-743F0F84911E" "Linux RAID" "E6D6D379-F507-44C2-A23C-238F2A3DF928" "Linux LVM"
               0x83 "Linux" 0x82 "Linux swap / Solaris" 0x0C "W95 FAT32 (LBA)" 0x0B "W95 FAT32" 0x0E "W95 FAT16 (LBA)"
               0x06 "FAT16" 0x07 "HPFS/NTFS/exFAT" 0xEF "EFI (FAT-12/16/32)" 0xFD "Linux raid autodetect" 0x8E "Linux LVM"}
   (hexv s) (: t (lower (s @ ("0x" + r) r s))
               (0 < #t && all (c \ (48 <= c <= 57) || (97 <= c <= 102)) (map t ^#t) ? (rdbe (hex2b (zpad (#t + #t % 2) t)) 0 ((#t + 1) // 2)) ()))
   (gpt-type s) (gpt-types s || gpt-types (lower s) || (guid? s ? (upper s) (oops "\(s): no such gpt type")))
   (dos-type s) (dos-types s || dos-types (lower s) || hexv s @ v (charm? v && 0 < v < 256 && !(elem v [5 0xF 0x85]) ? v
                   (oops "\(s): no such dos type (extended partitions are not laid)")))

   ; --- gpt attributes: the names sfdisk spells, bits 48-63 as GUID:n ---
   attr-names [[0 "RequiredPartition"] [1 "NoBlockIOProtocol"] [2 "LegacyBIOSBootable"]]
   (attrs-text a) (join " " (map (b \ (filter (x \ <x = b) attr-names @ x (two? x ? (<x 1) ("GUID:" + show b))))
                                 (filter (b \ (a >> b) & 1) ^64)))
   (attrs-val s) (foldl (a \ w \ a | (1 << (w @ ("GUID:" + n) (digits n)
                                            _ (filter (x \ x 1 = w) attr-names @ x (two? x ? <<x (oops "\(w): no such attribute"))))))
                        0 (words s))

   ; --- a table: {'label 'id 'first 'last 'parts}, a part {'n 'start 'size 'type 'uuid 'name 'boot 'attrs} ---
   (u16 s) (join "" (map (c \ wrle c 2) (map s ^#s)))
   (un16 b) (: (go i a) (? (#b <= i + 1) a (rdle b i 2 @ c (c = 0 ? a (go (i + 2) (a + string c)))))
              (go 0 ""))
   (read-table p)
    (: s0 (rd p 0 1)
       (? (s0 510 != 0x55 || s0 511 != 0xAA) ()
          (s0 450 = 0xEE && snip (rd p 1 1) 0 8 = "EFI PART") (read-gpt p)
          (read-dos s0)))
   (read-dos s0)
    {'label "dos" 'id (rdle s0 440 4)
     'parts (filter (q \ q 'type != 0)
                    (map (i \ (: e (snip s0 (446 + 16 * i) (462 + 16 * i))
                                {'n (i + 1) 'type (e 4) 'start (rdle e 8 4) 'size (rdle e 12 4) 'boot (e 0 = 0x80)}))
                         ^4))}
   (read-gpt p)
    (: h (rd p 1 1) hs (rdle h 12 4)
       _ (gz-crc32 (snip h 0 16 + zbytes 4 + snip h 20 hs) = rdle h 16 4 ? 0 (oops "\(p): the gpt header's crc is wrong"))
       n (rdle h 80 4) es (rdle h 84 4)
       ents (rd p (rdle h 72 8) ((n * es + 511) // 512))
       _ (gz-crc32 (snip ents 0 (n * es)) = rdle h 88 4 ? 0 (oops "\(p): the gpt entries' crc is wrong"))
       (ent i) (: e (snip ents (i * es) (i * es + es))
                  (? (e = zbytes es || snip e 0 16 = zbytes 16) ()
                     {'n (i + 1) 'type (guids (snip e 0 16)) 'uuid (guids (snip e 16 32))
                      'start (rdle e 32 8) 'size (rdle e 40 8 - rdle e 32 8 + 1) 'attrs (rdle e 48 8)
                      'name (un16 (snip e 56 es))}))
       {'label "gpt" 'id (guids (snip h 56 72)) 'first (rdle h 40 8) 'last (rdle h 48 8) 'len n
        'parts (filter tablet? (map ent ^n))})

   ; --- the script sfdisk dumps, and reads ---
   (pname dev n) (dev + (dev (#dev - 1) @ c (48 <= c <= 57 ? "p" "")) + show n)
   (dump-text t dev)
    (: g (t 'label = "gpt")
       hd (g ? ["label: gpt" ("label-id: " + t 'id) ("device: " + dev) "unit: sectors"
                ("first-lba: " + show (t 'first)) ("last-lba: " + show (t 'last))]
               ["label: dos" ("label-id: 0x" + lower (hexs (t 'id) 8)) ("device: " + dev) "unit: sectors"])
       ln (\ q (pname dev (q 'n) + " : start=" + pad 12 (show (q 'start)) + ", size=" + pad 12 (show (q 'size))
                + ", type=" + (g ? (q 'type) (lower (radix (q 'type) 16)))
                + (g ? (", uuid=" + q 'uuid) "")
                + (g && 0 < #(q 'name) ? (", name=\"" + q 'name + "\"") "")
                + (g && 0 < q 'attrs ? (", attrs=\"" + attrs-text (q 'attrs) + "\"") "")
                + (!g && q 'boot ? ", bootable" "")))
       (join "\n" (hd + (g && t 'len != 128 ? ["table-length: \(t 'len)"] ()) + ["sector-size: 512" ""] + map ln (t 'parts)) + "\n"))
   ; a field list split at commas outside quotes, each stripped
   (fields s) (: (go i q cur acc)
                  (? (#s <= i) (rev (strip cur . acc))
                     (s i = 34) (go (i + 1) !q (cur + "\"") acc)
                     (!q && s i = 44) (go (i + 1) 0 "" (strip cur . acc))
                     (go (i + 1) q (cur + string (s i)) acc))
                (go 0 0 "" ()))
   (unq s) (s @ ("\"" + r) (r @ (x + "\"") x r) s)
   ; a size: sectors, or K M G T with an optional iB/B, in bytes -> sectors
   (sectors s)
    (: t (strip (s @ ("+" + r) r s))
       ds (lead (c \ 48 <= c <= 57) (map t ^#t))
       u (upper (snip t #ds #t))
       k (u @ "" 1 ("K" || "KIB" || "KB") 1024 ("M" || "MIB" || "MB") 1048576 ("G" || "GIB" || "GB") 1073741824
              ("T" || "TIB" || "TB") 1099511627776 _ 0)
       (? (#ds = 0 || k = 0) (oops "\(s): not a size")
          (k = 1) (digits t) (digits (snip t 0 #ds) * k // 512)))
   hdr-keys ["label" "label-id" "first-lba" "last-lba" "device" "unit" "sector-size" "table-length" "grain"]
   (parse-script text)
    (: ls (filter (l \ 0 < #l) (map (l \ strip (find l "#" 0 @ k (k < 0 ? l (snip l 0 k)))) (lines text)))
       (hdr? l) (find l ":" 0 @ k (0 < k && elem (strip (snip l 0 k)) hdr-keys && (find l "=" 0 @ e (e < 0 || k < e))))
       hs (foldl (t \ l \ find l ":" 0 @ k (pin t (strip (snip l 0 k)) (strip (snip l (k + 1) #l)))) {} (filter hdr? ls))
       ; a partition line, its device name cut: `NAME : fields`
       (body l) (find l ":" 0 @ k (k < 0 || (find l "=" 0 @ e (0 <= e && e < k)) ? l (strip (snip l (k + 1) #l))))
       (part l)
        (: fs (fields (body l))
           kv (filter (f \ 0 <= find f "=" 0) fs)
           pos (filter (f \ find f "=" 0 < 0) fs)
           (named t f) (find f "=" 0 @ k (pin t (strip (snip f 0 k)) (unq (strip (snip f (k + 1) #f)))))
           t (foldl named {} kv)
           ; bare fields: start size type bootable, a - or nothing the default
           bare (? (two? kv) (filter (f \ f = "bootable" || f = "*") pos) pos)
           _ (? (two? kv) 0
                (each (zip ["start" "size" "type" "bootable"] bare)
                      (x \ x @ (k . v) (0 < #v && v != "-" ? (pin t k (k = "bootable" ? 1 v)) 0))))
           _ (elem "bootable" bare || elem "*" bare ? (pin t "bootable" 1) 0)
           t)
       [hs (map part (filter (l \ !(hdr? l)) ls))])

   ; --- laying: each part placed against the ones before it, in script order ---
   (lay hs ps total)
    (: label (hs "label" || "dos")
       _ (elem label ["dos" "gpt"] ? 0 (oops "label \(label): dos or gpt"))
       g (label = "gpt")
       _ (hs "unit" && hs "unit" != "sectors" ? (oops "unit \(hs "unit"): sectors only") 0)
       _ (hs "sector-size" && hs "sector-size" != "512" ? (oops "sector-size \(hs "sector-size"): 512 only") 0)
       _ (!g && 4 < #ps ? (oops "dos lays four partitions") 0)
       len (g ? (hs "table-length" @ v (v ? (digits v) 128)) 4)
       _ (len < #ps ? (oops "\(#ps) partitions over a table of \(len)") 0)
       ents (g ? ((len * 128 + 511) // 512) 0)
       first (hs "first-lba" @ v (v ? (digits v) grain))
       last (hs "last-lba" @ v (v ? (digits v) (g ? (total - 2 - ents) (min (total - 1) 4294967295))))
       _ (first <= last && (!g || (2 + ents <= first && last < total - 1 - ents)) ? 0 (oops "first-lba \(first) and last-lba \(last) do not fit the disk"))
       (up x) ((x + grain - 1) // grain * grain)
       (busy us x) (any (u \ <u <= x <= u 1) us)
       (next us x) (foldl (a \ u \ (x < <u && <u < a) ? <u a) (last + 1) us)
       (place us i q)
        (: st (q "start" @ v (v ? (sectors v) ()))
           sz (q "size" @ v (v && v != "+" ? (sectors v) ()))
           ; the first aligned free sector that holds sz, from first and after each part;
           ; gpt tries right after the part before first, as sfdisk does
           gaps (sort (map up (first . map (u \ u 1 + 1) us)))
           cand (g && two? us ? (up (<us 1 + 1) . gaps) gaps)
           s (? st st (<(filter (x \ x <= last && !(busy us x) && (!sz || x + sz - 1 < next us x)) cand) || (oops "no room for partition \(i + 1)")))
           lim (next us s)
           e (? sz (s + sz - 1) (lim // grain * grain @ a (s < a ? (a - 1) (lim - 1))))
           _ (s < first || last < e || e < s ? (oops "partition \(i + 1): \(s)..\(e) is off the disk's \(first)..\(last)") 0)
           _ (any (u \ !(e < <u || u 1 < s)) us ? (oops "partition \(i + 1): \(s)..\(e) overlaps another") 0)
           ty (q "type" @ v (g ? (gpt-type (v || "L")) (dos-type (v || "L"))))
           {'n (i + 1) 'start s 'size (e - s + 1) 'type ty 'boot (q "bootable" @ b (b ? 1 0))
            'uuid (g ? (q "uuid" @ u (u ? (upper u) (uuid4 ()))) ()) 'name (q "name" || "")
            'attrs (q "attrs" @ a (a ? (attrs-val a) 0))})
       (go us i l acc) (atom? l ? (rev acc) (place us i <l @ q (go ([(q 'start) (q 'start + q 'size - 1)] . us) (i + 1) >l (q . acc))))
       id (hs "label-id" @ v (? g (v ? (upper v) (uuid4 ())) v (hexv v || oops "label-id \(v): not hex")
                               (rdle (uread-at "/dev/urandom" 0 4 @ x (x 1)) 0 4)))
       {'label label 'id id 'first first 'last last 'len len 'parts (go () 0 ps ())})

   ; --- writing ---
   (chs lba) (: c (lba // 16065) r (lba % 16065)
               (1023 < c ? (string 0xFE + string 0xFF + string 0xFF)
                  (string (r // 63) + string ((r % 63 + 1) | (c >> 2 & 0xC0)) + string (c & 255))))
   (dos-sector old t)
    (: (ent i) (filter (q \ q 'n = i + 1) (t 'parts) @ q
                 (? (atom? q) (zbytes 16)
                    (: q <q e (q 'start + q 'size - 1)
                       (string (q 'boot ? 0x80 0) + chs (q 'start) + string (q 'type) + chs e
                        + wrle (q 'start) 4 + wrle (q 'size) 4))))
       (snip old 0 440 + wrle (t 'id) 4 + zbytes 2 + join "" (map ent ^4) + string 0x55 + string 0xAA))
   (gpt-ents t)
    (: (ent q) (guidb (q 'type) + guidb (q 'uuid) + wrle (q 'start) 8 + wrle (q 'start + q 'size - 1) 8
                + wrle (q 'attrs) 8 + (u16 (q 'name) @ w (snip (w + zbytes 72) 0 72)))
       e (join "" (map (i \ filter (q \ q 'n = i + 1) (t 'parts) @ q (two? q ? (ent <q) (zbytes 128))) ^(t 'len)))
       (e + zbytes (padk #e 512)))
   (gpt-head t me alt elba ents total)
    (: (fn c) ("EFI PART" + wrle 0x10000 4 + wrle 92 4 + wrle c 4 + wrle 0 4 + wrle me 8 + wrle alt 8
                + wrle (t 'first) 8 + wrle (t 'last) 8 + guidb (t 'id) + wrle elba 8 + wrle (t 'len) 4 + wrle 128 4
                + wrle (gz-crc32 (snip ents 0 (t 'len * 128))) 4)
       (fn (gz-crc32 (fn 0)) @ h (h + zbytes (512 - #h))))
   ; the protective mbr keeps the boot code before it
   (pmbr old total) (snip old 0 440 + zbytes 6 + string 0 + string 0 + string 2 + string 0 + string 0xEE
                 + string 0xFF + string 0xFF + string 0xFF + wrle 1 4 + wrle (min (total - 1) 4294967295) 4
                 + zbytes 48 + string 0x55 + string 0xAA)
   (write-table p t total)
    (? (t 'label = "gpt")
       (: e (gpt-ents t) n (#e // 512)
          (wr p 0 (pmbr (rd p 0 1) total), wr p 1 (gpt-head t 1 (total - 1) 2 e total), wr p 2 e,
           wr p (total - 1 - n) e, wr p (total - 1) (gpt-head t (total - 1) 1 (total - 1 - n) e total)))
       (: old (rd p 0 1)
          ; a gpt laid before loses the signature of both its headers
          (each [1 (total - 1)] (k \ snip (rd p k 1) 0 8 = "EFI PART" ? (uwrite-at p (k * 512) (zbytes 8)) 0),
           wr p 0 (dos-sector old t))))
   ; the kernel told to read a device's table again; a file has none to tell
   (reread p) (openfd p 0 @ fd (charm? fd && 0 <= fd ?
                (ioctl fd 0x125F 0 @ r (close fd, nom? r && !(elem (lower (show r)) ["enotty" "einval"]) ?
                   (say err "sfdisk: \(p): the kernel keeps its old table (\(show r)) until it reads it again\n") 0))))

   ; --- -l: the table to read ---
   ; bytes as fdisk shows them: 512M, 1.5G
   (human n) (: us ["B" "K" "M" "G" "T" "P"]
               (tenths v) (int (v * 10 + 0.5) @ t (t % 10 = 0 ? (show (t // 10)) (show (t // 10) + "." + show (t % 10))))
               (go v i) (? (i < 5 && 1024 <= v) (go (v / 1024) (i + 1)) (tenths v + us i))
               (go n 0))
   (list-text t dev total)
    (: g (t 'label = "gpt")
       hd ["Disk \(dev): \(human (total * 512)), \(total * 512) bytes, \(total) sectors"
           "Units: sectors of 1 * 512 = 512 bytes"
           ("Disklabel type: " + t 'label)
           ("Disk identifier: " + (g ? (t 'id) ("0x" + lower (hexs (t 'id) 8)))) ""]
       rows (map (\ q [(pname dev (q 'n)) (!g && q 'boot ? "*" "") (show (q 'start)) (show (q 'start + q 'size - 1))
                       (show (q 'size)) (human (q 'size * 512))
                       (type-names (q 'type) || (g ? (q 'type) (lower (radix (q 'type) 16))))])
                 (t 'parts))
       cols ["Device" (g ? () "Boot") "Start" "End" "Sectors" "Size" "Type"]
       hdr (filter (c \ c != ()) cols)
       rs (map (r \ g ? (<r . >>r) r) rows)
       ws (map (i \ foldl (a \ r \ max a #(r i)) #(hdr i) rs) ^#hdr)
       (row r) (join " " (map (i \ i = 0 || i = #r - 1 ? (r i + (i = 0 ? (cats (map (_ \ " ") ^(ws i - #(r i)))) "")) (pad (ws i) (r i))) ^#r))
       (join "\n" (hd + (two? rows ? (row hdr . map row rs) ())) + "\n"))

   (sf-main as)
    (: t {}
       o (uoptp as t () () {"dump" 100 "list" 108 "no-act" 110 "quiet" 113})
       un (uoptun t '(100 108 110 113))
       _ (un ? (udie 2 ("sfdisk: unknown option -" + string un + "\n" + sf-usage)) 0)
       ops (o 2)
       _ (two? ops ? 0 (udie 2 sf-usage))
       dev <ops
       total (dev-bytes dev // 512)
       _ (total < 64 ? (oops "\(dev): \(total) sectors is too small for a table") 0)
       (? (t 100) (read-table dev @ r (r ? (say out (dump-text r dev), 0) (oops "\(dev): no partition table")))
          (t 108) (: _ (each ops (d \ read-table d @ r (r ? (say out (list-text r d (dev-bytes d // 512))) (oops "\(d): no partition table")))) 0)
          (: s (parse-script (slurp in + ""))
             tb (lay <s (s 1) total)
             _ (t 110 ? 0 (write-table dev tb total, reread dev))
             (t 113 && !(t 110) ? 0 (say out (dump-text tb dev))), 0))))

; the seat, its own form so the binder above stays body-less: fire sf-main iff `sfdisk` is
; the program word; a raise off /love runs it by name
(: door (udoor 'sfdisk (urun sf-main) sf-usage 1 1)
   _ (cite 'verbs 'enlist 'sfdisk door ())
   s (cite 'verbs 'fire ["sfdisk"])
   (two? s ? (quit (door >s))))
) ; module sfdisk
