; src/holo/link.l -- a static ELF linker over relocatable objects of either class:
; resolve every symbol across the set (strong over weak, the nif brackets synthesized over
; the packed region), lay the sections by its default script (the engine ld.l's scripts
; share), apply the relocations, and write the executable.
; entry is the first object's text (a crt0). a foreign .o (gcc's) links too: sections a
; static image cannot use are dropped by a stated rule (see `class`), any other with bytes
; scares. x86-64 relocs replace their field; a64, rv64 and arm ones or bits into the word
; the placeholder carries.
; `ldkern` lays the same objects for bare metal: page-aligned pt_loads with p_paddr =
; p_vaddr - bias, for a loader that copies physical or one that maps virtual. `ldbare32`
; lays an ELF32 image for a part with no MMU from a map of runs.
; loads after src/holo/obj.l and lds.l.
(module 'holo
(borrow '(posix bytes))

(:
   ; little-endian reads; a signed u64 field (a RELA addend) goes through s64
   (rle16 s i) (? (i + 2 > #s) (rdle s i 2) (s i + s (i + 1) * 256))
   (rle32 s i) (? (i + 4 > #s) (rdle s i 4) (s i + s (i + 1) * 256 + s (i + 2) * 65536 + s (i + 3) * 16777216))
   (rle64 s i) (? (i + 8 > #s) (rdle s i 8) (rle32 s i + rle32 s (i + 4) * 4294967296))
   ; a field of any width: the table below asks for 1, 2, 3, 4 and 8
   (rlew s i n) (n < 1 ? 0 (s i + 256 * rlew s (i + 1) (n - 1)))

   ; --- the field table: where each class keeps what the readers read. ---
   ; not one shape at two widths: Elf32_Sym reorders, a REL r_info splits at a byte (type
   ; low) where RELA's splits at a word, and REL has no `rl-add`, its addend in the field.
   ; a row is (offset width), a lone scalar a one-element row; presence is `two?`.
   (ld-cls c) (foldl (t \ (a . u) \ pin t a u) {} c)
   (ld-row fs nm) (fs nm)
   (ld-n fs nm) (ld-row fs nm @ r (two? r ? <r (scare 'link-field nm)))
   (ld-f fs s b nm)
    (ld-row fs nm @ r (two? r ? (rlew s (b + <r) <>r) (scare 'link-field nm)))
   ; hold a table stride to sh_entsize: a wrong one reads well-formed garbage
   (ld-esz fs s h want sec)
    (ld-f fs s h 'sh-esz != ld-n fs want ? (scare 'link-entsize sec))
   ; the ph- rows are copy.l's, which reads linked files
   ;                     elf64 / RELA                        ELF32 / rel
   elf64f (ld-cls '((sh-ent 64) (sy-ent 24) (rl-ent 24) (rl-ty 4) (ph-ent 56)
                    (e-entry 24 8) (e-phoff 32 8) (e-phent 54 2) (e-phnum 56 2)
                    (e-shent 58 2) (e-shoff 40 8) (e-shnum 60 2) (e-shstrx 62 2)
                    (ph-type 0 4) (ph-off 8 8) (ph-pa 24 8) (ph-fsz 32 8)
                    (sh-name 0 4) (sh-type 4 4) (sh-flags 8 8) (sh-off 24 8)
                    (sh-size 32 8) (sh-link 40 4) (sh-info 44 4) (sh-align 48 8) (sh-esz 56 8)
                    (sy-name 0 4) (sy-info 4 1) (sy-shndx 6 2) (sy-val 8 8) (sy-size 16 8)
                    (rl-off 0 8) (rl-kind 8 4) (rl-sym 12 4) (rl-add 16 8)))
   elf32f (ld-cls '((sh-ent 40) (sy-ent 16) (rl-ent 8) (rl-ty 9) (ph-ent 32)
                    (e-entry 24 4) (e-phoff 28 4) (e-phent 42 2) (e-phnum 44 2)
                    (e-shent 46 2) (e-shoff 32 4) (e-shnum 48 2) (e-shstrx 50 2)
                    (ph-type 0 4) (ph-off 4 4) (ph-pa 12 4) (ph-fsz 16 4)
                    (sh-name 0 4) (sh-type 4 4) (sh-flags 8 4) (sh-off 16 4)
                    (sh-size 20 4) (sh-link 24 4) (sh-info 28 4) (sh-align 32 4) (sh-esz 36 4)
                    (sy-name 0 4) (sy-info 12 1) (sy-shndx 14 2) (sy-val 4 4) (sy-size 8 4)
                    (rl-off 0 4) (rl-kind 4 1) (rl-sym 5 3)))
   ; riscv's ELF32 is RELA: the REL entry and an addend word
   elf32rf (foldl (t \ (a . u) \ pin t a u) (ld-cls '((rl-ent 12) (rl-ty 4) (rl-add 8 4)))
                  (filter (p \ !(elem <p '(rl-ent rl-ty))) (map (k \ (k . elf32f k)) (keys elf32f))))
   (ld-cstr s i) (: j (subidx s "\0" i) (snip s i (? (j < 0) #s j)))
   (ld-zeros n) (n >= 1 ? (0 . ld-zeros (n - 1)))
   (ld-align a v) (a < 2 ? v (v % a @ r (r = 0 ? v (v + a - r))))
   ; a segment's address for file offset f: the next page at or after v plus f's place in a
   ; page, the least fresh-page address with p_vaddr = p_offset (mod a). a < 2 packs tight.
   (ld-lift a v f) (a < 2 ? v (ld-align a v + f % a))
   ; .love.image's grain: a page, or the link's page where that is smaller
   (ld-imgal pg) (min pg 4096)
   ; an executable's header room: the elf header, n phdrs, and nz bytes of ident notes
   (ld-ehsz w32 n nz) ((w32 ? 52 64) + (w32 ? 32 56) * n + nz)
   ; the ident notes a BSD's exec wants: netbsd's everywhere, dragonfly's on x64 after it
   (ld-notesz mach) (mach = 62 ? 52 24)
   ; relocation arithmetic is modular; % truncates, so a negative sum is folded up
   (ld-u64 v) (v % 18446744073709551616 @ r
                 (r < 0 ? (r + 18446744073709551616) r))
   (ld-u32 v) (v % 4294967296 @ r (r < 0 ? (r + 4294967296) r))

   ; --- one ELF reader, either class and any e_type: link.l's lanes, nm and ld.l read
   ;     through it. rels? reads the relocations too. -> a tablet
   ;   'id 'src 'class 32|64 'type 'mach 'shnum
   ;   'sec        index -> [name type flags off size align entsize link info]
   ;   'syms 'nsym index -> [name bind type shndx value size other], 'nsym 0 with no .symtab;
   ;               'nloc the first global's index. 'sec is a tray, 'syms one that indexes;
   ;               under rels? 2 a function that does, with 'symr, by index
   ;   'rela       target index -> [(off kind sym addend) ..] in file order, the addend ()
   ;               on a REL; 'rels the same as [(target . entries) ..] in header order.
   ;               rels? 2 keeps 'relz target index -> a decoder instead, read by ld-relas
   ; the ELF32 machines whose relocations are RELA: rv32, xtensa, mips as holo lays it, avr
   ld-rela32 '(243 94 8 83)
   ; a big-endian file reads as its swap: its tables little-endian, its sections as they were
   (ld-obj id s0 rels?)
    (: _ (#s0 > 52 && s0 0 = 127 && s0 1 = 69 && s0 2 = 76 && s0 3 = 70 ? 0 (scare 'link-not-elf id))
       s (s0 5 = 2 ? (elf-swap s0) s0)
       fs (? (s 4 = 2) elf64f (s 4 = 1) (elem (rle16 s 18) ld-rela32 ? elf32rf elf32f) (scare 'link-elf-class id))
       (f b r) (: i (b + <r) w <>r (? (w = 4) (rle32 s i) (w = 8) (rle64 s i) (w = 2) (rle16 s i) (rdle s i w)))
       (fx nm) (ld-row fs nm)
       shoff (ld-f fs s 0 'e-shoff) shnum (ld-f fs s 0 'e-shnum)
       _ (shnum = 0 || ld-f fs s 0 'e-shent = ld-n fs 'sh-ent ? 0 (scare 'link-shentsize id))
       she (ld-n fs 'sh-ent)
       hn (fx 'sh-name) ht (fx 'sh-type) hf (fx 'sh-flags) ho (fx 'sh-off) hz (fx 'sh-size)
       ha (fx 'sh-align) he (fx 'sh-esz) hl (fx 'sh-link) hi (fx 'sh-info)
       shstro (? (shnum = 0) 0 (f (shoff + she * ld-f fs s 0 'e-shstrx) ho))
       sec (spread (map (i \ (: h (shoff + she * i)
                               [(ld-cstr s (shstro + f h hn)) (f h ht) (f h hf) (f h ho) (f h hz)
                                (f h ha) (f h he) (f h hl) (f h hi)]))
                        ^shnum))
       ; a mips object is RELA as holo lays it, or REL as gcc and GNU as do
       mrel (rle16 s 18 = 8 && elem 9 (map (i \ sec i 1) ^shnum))
       rf (mrel ? elf32f fs)
       ob {'id id 'src s 'class (? (s 4 = 2) 64 32) 'type (rle16 s 16) 'mach (rle16 s 18) 'shnum shnum
           'sec sec 'syms {} 'nsym 0 'rela {} 'rels () 'relz {}}
       ; held to sh_entsize: a wrong stride reads well-formed garbage
       (esz r want) (? (r 6 = ld-n fs want) 0 (scare 'link-entsize <r))
       symi ((: (g i) (? (shnum <= i) -1 (sec i 1 = 2) i (g (i + 1)))) 1)
       _ (? (symi < 0) 0
            (: y (sec symi) _ (esz y 'sy-ent) ye (ld-n fs 'sy-ent) stro (sec (y 7) 3)
               yn (fx 'sy-name) yi (fx 'sy-info) yo (<yi + 1) yx (fx 'sy-shndx)
               yv (fx 'sy-val) yz (fx 'sy-size) n (y 4 // ye)
               nl (min (y 8) n)
               _ (pin ob 'nsym n, pin ob 'nloc nl)
               (row i) (: e (y 3 + ye * i) info (f e yi)
                          [(ld-cstr s (stro + f e yn)) (info >> 4) (info & 15)
                           (f e yx) (f e yv) (f e yz) (s (e + yo))])
               (? (rels? = 2)
                  ; at a kernel's scale a local is read when asked for, kept once a relocation has;
                  ; 'symr reads afresh, for a pass over them all
                  (: g (spread (map (i \ row (i + nl)) ^(n - nl))) memo {}
                     (sym i) (? (i >= nl) (g (i - nl))
                                (: m (memo i)
                                   (? (two? m) m (: v (row i) _ (pin memo i v) v))))
                     (pin ob 'symr row, pin ob 'syms sym))
                  (pin ob 'syms (spread (map row ^n))))))
       rty (ld-n rf 'rl-ty) re (ld-n rf 'rl-ent)
       ro (ld-row rf 'rl-off) rk (ld-row rf 'rl-kind) rs (ld-row rf 'rl-sym) ad (ld-row rf 'rl-add)
       ; entries i to j of the section r holds
       (ents r i j) (: (go k acc) (? (k < i) acc
                                     (: e (r 3 + re * k)
                                        (go (k - 1) ([(f e ro) (f e rk) (f e rs) (? (two? ad) (f e ad @ v (<>ad = 4 && 2147483647 < v ? (v - 4294967296) (s64 v))))] . acc))))
                       (go (j - 1) ()))
       ; ..whether their offsets ascend, which ELF does not promise (gas lays some of libgcc's out of order)
       (ents-up? r n) (: (go k p) (? (k >= n) 1 (f (r 3 + re * k) ro @ o (o < p ? 0 (go (k + 1) o)))) (go 0 0))
       _ (? rels? (each ^shnum (i \ (: r (sec i)
                                       (? (r 1 != rty) 0
                                          (: _ (r 6 = re ? 0 (scare 'link-entsize <r))
                                             ; read lazily at scale while they ascend, else whole and sorted; o32's
                                             ; stay in file order for ld-mreladd, which answers them by offset
                                             (? (rels? = 2 && !mrel && ents-up? r (r 4 // re)) (pin (ob 'relz) (r 8) (q \ (? (q = ()) (r 4 // re) (ents r <q (q 1)))))
                                                (: es (ents r 0 (r 4 // re) @ l (mrel ? l (ld-asc l))) (pin (ob 'rela) (r 8) es, pin ob 'rels ((r 8 . es) . ob 'rels)))))))))
            0)
       _ (pin ob 'rels (rev (ob 'rels)))
       _ (mrel ? (pin ob 'rels (map (p \ (: es (ld-mreladd s (sec <p 3) >p (ob 'syms)) (pin (ob 'rela) <p es, <p . es)))
                                   (ob 'rels))))
       ob)

   ; relocations by offset: kept as they are when they ascend, else sorted with ties in input order
   (ld-asc es) (ld-up? es ? es (map (x \ x 2) (sort (rev <(foldl (t \ e \ (t @ [acc i] [([<e i e] . acc) (i + 1)])) [() 0] es)))))
   (ld-up? es) (? (atom? es || atom? >es) 1 (<<es <= <<>es) (ld-up? >es) 0)
   ; section si's relocations, decoded afresh under 'relz; the target sections that have them
   (ld-relas ob si) (: z (peep (peep ob 'relz {}) si ()) (? (z = ()) (peep (ob 'rela) si ()) (z [0 (z ())])))
   (ld-reltgs ob) (keys (ob 'rela) + keys (peep ob 'relz {}))
   ; a cursor over them, ld-relnext answering the next k at most, () once done
   (ld-relcur ob si)
    (: z (peep (peep ob 'relz {}) si ())
       (? (z = ()) {'l (peep (ob 'rela) si ()) 'n -1} {'f z 'i 0 'n (z ())}))
   (ld-relnext c k)
    (? (c 'n < 0) (: l (c 'l) _ (pin c 'l ()) l)
       (: i (c 'i) j (min (c 'n) (i + k)) _ (pin c 'i j) (? (i < j) ((c 'f) [i j]) ())))

   ; o32 REL addends out of their fields, as GNU ld reads them: a 32 the word, a 26 its
   ; word target (sign-extended for a global), a PC16 its words, a LO16 its signed half, a
   ; HI16 its half above the low half of the next LO16 against the same symbol. es are
   ; [off kind sym ()] in file order (GNU as files a HI16 out of place, beside its LO16), the
   ; target's bytes at base; a GOT16 against a local pairs as a HI16 does, the gp-relative kinds
   ; take their signed field, a kind left out answers 0. -> by offset, as the patcher reads them
   (ld-mreladd s base es syms)
    (: (w o) (rdbe s (base + o) 4)
       (sx v b) (: m (2 ** b) h (m // 2) ((v & (m - 1) ^ h) - h))
       (lo16 l n sy) (? (l = ()) (scare 'link-mips-hi16 sy)
                        (<l 1 = n && <l 2 = sy) (sx (w (<l 0)) 16)
                        (lo16 >l n sy))
       (add e l) (: k (e 1) v (w (e 0))
                    (? (k = 2) (sx v 32)
                       (k = 4) (: a ((v & 0x3ffffff) << 2) (peep (peep syms (e 2) ()) 1 0 = 0 ? a (sx a 28)))
                       (k = 10) (sx v 16 << 2)
                       (elem k '(6 50)) (sx v 16)                          ; 49 and 50 a thread-local's pair
                       (k = 49) (((v & 0xffff) << 16) + lo16 l 50 (e 2))
                       (k = 5 || k = 9 && peep (peep syms (e 2) ()) 1 0 = 0) (((v & 0xffff) << 16) + lo16 l 6 (e 2))
                       (elem k '(7 9 11)) (sx v 16)
                       (k = 12) (sx v 32)
                       0))
       (go l) (l = () ? () ([(<l 0) (<l 1) (<l 2) (add <l >l)] . go >l))
       (sort (go es)))
   ; --- the relocation table, every machine's: e_machine -> kind -> (width how), how the
   ; field takes S+A at P. RELA: abs whole, pc S+A-P whole, abs32 four bytes in either range,
   ; u32 u16 u8 unsigned, s32 signed, pc32 S+A-P signed; else a backend's instruction field, ored
   ; into the word already there. arm and i386 are REL, each kind pulling its addend out of
   ; the field: w32 w16 w8 S+A, r32 r16 r8 S+A-P. the numbers collide across machines, so
   ; the machine picks the row first
   ld-rtab {62 (ld-cls '((1 8 abs) (10 4 u32) (11 4 s32) (12 2 u16) (14 1 u8) (2 4 pc32) (4 4 pc32) (24 8 pc)
                         (18 8 tpoff) (23 4 tpoff32) (22 4 gottpoff) (17 8 dtpoff) (21 4 dtpw) (9 4 gotpcrel) (41 4 gotpcrelx) (42 4 gotpcrelx)))
            183 (ld-cls '((257 8 abs) (258 4 abs32) (260 8 pc) (261 4 pc32) (273 4 ld19) (274 4 adr21)
                          (275 4 adrp21) (277 4 addlo12) (278 4 addlo12) (279 4 b14) (280 4 b19) (282 4 b26)
                          (283 4 b26) (284 4 lo12s2) (285 4 lo12s4) (286 4 lo12s8) (299 4 lo12s16)
                          (549 4 tphi12) (550 4 tplo12) (551 4 tplo12nc) (553 4 tpst0) (555 4 tpst1)
                          (557 4 tpst2) (559 4 tpst3) (571 4 tpst4) (541 4 gottprel21) (542 4 gottprel12)))
            ; call_plt spans the auipc pair
            ; ..gas's auipc pair, its lo naming the auipc's label; branches; and a - b's ADD then SUB
            243 (ld-cls '((1 4 abs32) (2 8 abs) (57 4 pc32) (17 4 j21) (19 8 pcrel) (26 4 hi20) (27 4 lo12i) (28 4 lo12s)
                          (16 4 b13) (44 2 cb) (45 2 cj) (20 4 phi20) (23 4 phi20) (24 4 plo12i) (25 4 plo12s)
                          (33 1 add) (34 2 add) (35 4 add) (36 8 add) (37 1 sub) (38 2 sub) (39 4 sub) (40 8 sub)
                          ; an unwind table's: S+A laid whole, then less the SUB's
                          (53 1 set6) (52 1 sub6) (54 1 set) (55 2 set) (56 4 set)
                          ; dwarf's a - b in a uleb128, as wide as the field already is
                          (60 1 setu) (61 1 subu)
                          (46 2 clui) (47 4 gpi) (48 4 gps)
                          (29 4 tphi20) (30 4 tplo12i) (31 4 tplo12s) (32 0 tpadd)))
            ; slot0 is the pc-relative field of whatever its opcode says: j, call0, l32r, a branch
            94 (ld-cls '((1 4 abs32) (20 3 slot0)))
            ; big-endian: the word's own kind, not abs32's little-endian one
            ; ..and ld-mgot's: gp16 gp32, _gp_disp's hi and lo, a local GOT16's lui
            8 (ld-cls '((2 4 mabs32) (4 4 mj26) (5 4 mhi16) (6 4 mlo16) (10 4 mb16)
                        (256 4 mlo16) (257 4 mabs32) (258 4 mhi16) (259 4 mlo16) (260 4 mgotlui) (49 4 tpmhi) (50 4 tpmlo)))
            ; the thumb bit rides in S (st_value's bit 0) and every branch field drops bit 0, so
            ; ((S+A)|T) falls out of S+A; one image may mix cores, so the widest arm32 backend
            40 (ld-cls '((2 4 w32) (3 4 r32) (42 4 p31) (28 4 acall) (29 4 a24) (10 4 bl) (30 4 b) (47 4 movw16) (48 4 movt16) (49 4 movw16p) (50 4 movt16p) (51 4 bcc) (96 4 gotprel) (108 4 tpw) (106 4 dtpw)
                         ; ..and ld-tlsle's: a pooled offset less its own place
                         (1104 4 tpwp) (1105 4 tpwp)))
            ; every avr field but 32's is avr.l's to write
            83 (ld-cls '((1 4 abs32) (2 2 av7) (3 2 av13) (4 2 av16) (5 2 av16pm) (6 2 avlo8) (7 2 avhi8)
                         (9 2 avlo8neg) (10 2 avhi8neg) (12 2 avlo8pm) (13 2 avhi8pm) (18 4 avcall)
                         (24 2 avlo8gs) (25 2 avhi8gs) (26 1 av8)))
            ; gotoff S+A-GOT and gotpc GOT+A-P, laid by ld.l alone
            3 (ld-cls '((1 4 w32) (2 4 r32) (4 4 r32) (9 4 gotoff) (10 4 gotpc) (20 2 w16) (21 2 r16) (22 1 w8) (23 1 r8) (17 4 tpw)))}
   ; a64's thread-pointer kinds -> (how shift): an add's imm12 (hi or lo, the lo checked or
   ; not), a load's scaled imm12, or initial-exec's adrp and ldr from the got
   ld-a64tp {'tphi12 '(hi 12) 'tplo12 '(lo 0) 'tplo12nc '(nc 0) 'tpst0 '(nc 0) 'tpst1 '(nc 1)
             'tpst2 '(nc 2) 'tpst3 '(nc 3) 'tpst4 '(nc 4) 'gottprel21 '(movz 16) 'gottprel12 '(movk 0)}
   ; riscv's and mips's halves of S + A - tp -> the field each fills
   ld-tpfld {'tphi20 'hi20 'tplo12i 'lo12i 'tplo12s 'lo12s 'tpmhi 'mhi16 'tpmlo 'mlo16}
   ld-tpkinds ('(tpoff tpoff32 gottpoff tpadd tpw tpwp) + keys ld-a64tp + keys ld-tpfld)
   ; a thread-local takes the thread-pointer kinds alone, and only where the link lays a template
   (ld-tlsok k tp sy glo)
    (? (elem k ld-tpkinds) (charm? tp ? 0 (scare 'link-tls <sy))
       (elem k '(dtpoff dtpw)) (two? (glo " tl0") ? 0 (scare 'link-tls <sy))
       (sy 2 = 6 || sy 3 = 0 && elem 'tls (glo <sy)) (scare 'link-tls-plain <sy))
   ; machine, kind -> its row, or a scare
   (ld-rk mach kind) (: t (ld-rtab mach) r (? (t = ()) () (t kind))
                        (two? r ? r (scare 'link-reloc kind)))
   ; a RELA field: row r, the field's old bytes bs, S+A, P -> its bytes, () out of reach
   (ld-fix be r bs sa p)
    (: k (r 1)
       (? (k == 'abs) (le64 (ld-u64 sa))
          (k == 'pc) (le64 (ld-u64 (sa - p)))
          (k == 'pc32) (: v (s64 (ld-u64 (sa - p))) (fits32 v ? (le32 v)))
          (k == 'abs32) (: v (s64 (ld-u64 sa)) (0 <= v && v <= 4294967295 || fits32 v ? (le32 v)))
          (k == 'u32) (: v (ld-u64 sa) (v <= 4294967295 ? (le32 v)))
          (k == 's32) (: v (s64 (ld-u64 sa)) (fits32 v ? (le32 v)))
          (k == 'u16) (: v (ld-u64 sa) (v <= 65535 ? (le16 v)))
          (k == 'u8) (: v (ld-u64 sa) (v <= 255 ? [v]))
          ; riscv's a - b: the field's own value plus S+A, then less the SUB's, wrapping at its width
          (elem k '(add sub)) (: w <r m (2 ** (8 * w)) o (foldl (\ a i (a + (bs i << 8 * i))) 0 ^w)
                                 v (((k == 'add ? (o + sa) (o - sa)) % m + m) % m)
                                 (map (i \ v >> 8 * i & 255) ^w))
          (k == 'set) (: v (ld-u64 sa) (map (i \ v >> 8 * i & 255) ^<r))
          ; ..and in a byte's low six bits, its top two the opcode's
          (elem k '(set6 sub6)) (: b (bs 0) [(b & 192 | ((k == 'set6 ? sa (b - sa)) & 63))])
          ; the SET keeps the field; the SUB comes with a - b whole, laid at the field's width
          (k == 'setu) bs
          (k == 'subu) (: v (s64 (ld-u64 sa)) n #bs
                          (0 <= v && v < 2 ** (7 * n) ? (map (i \ v >> 7 * i & 127 | (i < n - 1 ? 128 0)) ^n)))
          ; riscv relaxation's: a c.lui's six bits of S+A's high part, and a lo12 based on x0,
          ; S+A within an imm12 (this link lays no gp)
          (k == 'clui) (: v (s64 (ld-u64 (sa + 2048)) >> 12) w (bs 0 | (bs 1 << 8))
                          (v != 0 && -32 <= v && v < 32 ? (le16 (w & 61315 | ((v >> 5 & 1) << 12) | ((v & 31) << 2)))))
          (elem k '(gpi gps)) (: v (s64 (ld-u64 sa)) w (rle32 bs 0)
                                 (-2048 <= v && v < 2048 ? (refix-with be (k == 'gpi ? 'lo12i 'lo12s) (le32 (w & 4293951487)) sa p 4)))
          ; i386's, as lld checks them: the absolute in either range, a pc16 within 17 bits
          (elem k '(w32 r32 w16 r16 w8 r8))
           (: w <r v (s64 (ld-u64 (elem k '(w32 w16 w8) ? sa (sa - p)))) h (2 ** (8 * w))
              ok (? (k == 'r16) (-65536 <= v && v < 65536)
                    (elem k '(r32 r8)) (0 - h // 2 <= v && v < h // 2)
                    (0 - h // 2 <= v && v < h))
              u ((v % h + h) % h)
              (ok ? (w @ 4 (le32 u) 2 (le16 u) [u])))
          ; arm's prel31, an unwind table's: 31 bits of S+A-P, the field's top bit kept
          (k == 'p31) (: v (s64 (ld-u64 (sa - p)))
                         (-1073741824 <= v && v < 1073741824 ? (le32 ((bs 3 & 128) << 24 | v & 2147483647))))
          (refix-with be k bs sa p <r)))
   ; a uleb128's bytes
   (ld-ulen s o) (s o < 128 ? 1 (1 + ld-ulen s (o + 1)))
   ; a REL field: S+A whole, or less P, or the backend's
   (ld386 s off sv kind site tp)
    (: r (ld-rk 3 kind) w <r k (r 1)
       _ (elem k '(gotoff gotpc) ? (scare 'link-got kind))   ; this link lays no got
       sa (sv + rdle s off w)
       v (? (elem k '(w32 w16 w8)) sa (k == 'tpw) (sa - tp) (sa - site))
       (w @ 4 (le32 (ld-u32 v)) 2 (le16 (ld-u32 v)) [(ld-u32 v & 255)]))
   (ld-hex v) ("0x" + radix v 16)
   ; a field past its reach refuses, naming the symbol, the site and the target
   (ldarm be s off sv kind site nm tp)
    (: r (ld-rk 40 kind) k (r 1) sa (sv + rle32 s off)
       (? (k == 'w32) (le32 (ld-u32 sa))
          (k == 'r32) (le32 (ld-u32 (sa - site)))
          (k == 'tpw) (le32 (ld-u32 (sa - tp)))
          (k == 'tpwp) (le32 (ld-u32 (sa - tp - site)))
          (refix-with be k (map (i \ s (off + i)) ^4) sv site 4 @ f
             (two? f ? f (scare 'link-range [nm (ld-hex site) (ld-hex sv)])))))

   ; R_ARM_GOT_PREL, the word thumb's got load pools: lapool's word, then add rD, pc and
   ; ldr rD, [rD] -> (end pieces), the pieces last first. an import's word reaches its got
   ; slot; a symbol the link defines, itself, and the ldr becomes a nop
   (ldarmgot s off slot sv site sym)
    (: a (rle32 s off) o (off + 6) h (s o | s (o + 1) << 8)
       (field t) (le32 (ld-u32 (t + a - site)))
       (? (charm? slot) [(off + 4) [(field slot)]]
          ((h & 0xFFC0) = 0x6800 && (h & 7) = (h >> 3 & 7)) [(o + 2) [[0 191] (snip s (off + 4) o) (field sv)]]
          ((h & 0xFFF0) = 0xF8D0 && ((s (o + 2) | s (o + 3) << 8) & 4095) = 0 && s (o + 3) >> 4 = (h & 15))
           [(o + 4) [[175 243 0 128] (snip s (off + 4) o) (field sv)]]
          (scare 'link-got-load sym)))

   ; --- archives: "!<arch>\n", GNU shape. only the "/" ranlib index is walked, so an
   ; archive without one refuses (`ranlib` repairs it). a header is 60 bytes of left-justified
   ; space-padded ASCII; the size excludes the "\n" a member pads to even with.
   (ld-arfld s i n)
    (: t (snip s i (i + n))
       (go k) (0 < k && t (k - 1) = 32 ? (go (k - 1)) (snip t 0 k))
       (go n))
   (ld-arnum t) (foldl (\ a k (10 * a + t k - 48)) 0 ^#t)
   (ld-arsz s off) (ld-arnum (ld-arfld s (off + 48) 10))
   (ld-arnext s off) (ld-arsz s off @ z (off + 60 + z + z % 2))
   (ld-be32 s i) ((s i << 8 | s (i + 1)) << 16 | (s (i + 2) << 8 | s (i + 3)))
   (ld-ar? s) (8 <= #s && snip s 0 8 = "!<arch>\n")
   ; nom -> the member header offset that defines it; the first definer wins, the last for a nom in `late`
   (ld-arsyms id s) (ld-arsyms9 id s ())
   (ld-arsyms9 id s late)
    (: _ (ld-arfld s 8 16 != "/" ? (scare 'link-ar-noindex id))
       d0 68 n (ld-be32 s d0) t {}
       (go i o) (n <= i ? t
                   (ld-cstr s o @ nom
                      (o-has? t nom && !(elem nom late) ? 0 (pin t nom (ld-be32 s (d0 + 4 + 4 * i))),
                       go (i + 1) (o + 1 + #nom))))
       (go 0 (d0 + 4 + 4 * n)))
   ; the "//" table of names past 15 characters (a member named "/<offset>", entries
   ; ending at "/"), or ""
   (ld-arlong s)
    (ld-arnext s 8 @ p
       (p + 60 <= #s && ld-arfld s p 16 = "//" ?
        (snip s (p + 60) ((p + 60) + ld-arsz s p)) ""))
   (ld-armem s off lt)
    (: nm (ld-arfld s off 16) d0 (off + 60)
       real (nm 0 = 47 ?
             (: o (ld-arnum (snip nm 1 #nm))
                (go k) (k < #lt && lt k != 47 ? (go (k + 1)) k)
              (snip lt o (go o)))
             (#nm @ z (nm (z - 1) = 47 ? (snip nm 0 (z - 1)) nm)))
       [real (snip s d0 (d0 + ld-arsz s off))])

   ; the unwinder's tables, by prefix as gcc splits them per function
   (ld-unwind? nm)
    (starts? nm ".eh_frame" || starts? nm ".ARM.exidx" || starts? nm ".ARM.extab")
   ; the lanes the linker knows by name; anything else allocated is a named lane
   ld-lanes '(text rodata data nifs bss image note boot tdata tbss)
   ; an allocated progbits or nobits section of another name is its own lane, laid contiguous;
   ; gcc's init_array, fini_array and preinit_array types are progbits here
   (ld-any nm ty fl) (elem ty '(1 8 14 15 16) && 0 < fl & 2 ? (name nm))
   ; and travels with the known lane its flags name: exec text, write data, nobits bss,
   ; else rodata
   (ld-home lane fl ty)
    (? (elem lane ld-lanes) lane
     (ty = 8) 'bss (0 < fl & 4) 'text (0 < fl & 1) 'data 'rodata)
   ; a section name -> its lane, by prefix (gcc splits a lane: .text.unlikely, .rodata.str1.1)
   (ld-lane nm ty fl)
    (? (0 < fl & 1024) (ty = 8 ? 'tbss 'tdata)        ; shf_tls: the thread template
       (ty = 8) (nm = ".bss" || starts? nm ".bss." ? 'bss (ld-any nm ty fl))
       (nm = ".text" || starts? nm ".text.") 'text
       ; xtensa's literals ride in text in header order, so an object's sit behind its code, where l32r reaches
       (nm = ".literal" || starts? nm ".literal.") 'text
       (nm = ".rodata" || starts? nm ".rodata.") 'rodata
       (nm = ".data" || starts? nm ".data.") 'data
       (nm = "love_nifs") 'nifs
       (nm = ".love.image") 'image
       ; ldkern's: the boot stub, and the PVH note qemu reads for the 32-bit entry
       (nm = ".boot" || nm = ".boot.text") 'boot
       (nm = ".note.pvh") 'note
       (ld-any nm ty fl))

   ; an object's commons (shn_common, the value its alignment) as its own: zeros in a .bss.common
   ; past its sections, each symbol defined weak there, so a definition elsewhere wins
   (ld-common r)
    (: sy (r 'syms) k (r 'shnum) cms (filter (i \ (sy i) 3 = 65522) ^(r 'nsym))
       (? (atom? cms) r
          (: lay (foldl (\ a i (: e (sy i) al (max 1 (e 4)) o (ld-align al <a)
                                  [(o + e 5) (max al (a 1)) (pin (a 2) i o)]))
                        [0 1 {}] cms)
             (pin r 'sec (spread (map (r 'sec) ^k + [[".bss.common" 8 3 0 <lay (lay 1) 0 0 0]])),
              pin r 'shnum (k + 1),
              pin r 'syms (spread (map (i \ (peep (lay 2) i () @ o (charm? o ? (sy i @ e [<e 2 (e 2) k o (e 5) (e 6)]) (sy i)))) ^(r 'nsym))),
              r))))

   ; an edit of a raw object, riscv relaxation's and xtensa's veneers: ed t is [cuts pats rows]
   ; or [cuts pats rows tail] for section t -- spans [at n] deleted (old offsets, ascending),
   ; patches [at bytes] laid first, t's relocations as they stand after, still in old offsets,
   ; and bytes laid past its end, the section then aligned to 4 at least. symbols, sizes and
   ; sites move with the bytes as ld moves them, past a cut back, spanning one shorter; an
   ; addend stays, as ld's does
   (ld-redit r ed)
    (: ts (sort (keys ed)) sec (r 'sec) sy (r 'syms) src (r 'src) rl (r 'rela)
       ; an old offset in section t to its new one; within a deleted span, the span's start
       (mv t o) (foldl (\ a c (c @ [s n] (? (o >= s + n) (a - n) (o > s) (a - (o - s)) a))) o (<(ed t)))
       (lay t) (: h (sec t) o0 (h 3) e (ed t)
                  b (foldl (\ b p (p @ [at bs] (elf-flat [(snip b 0 at) bs (snip b (at + #bs) #b)]))) (snip src o0 (o0 + h 4)) (e 1))
                  (go at cs acc) (? (atom? cs) (rev (snip b at #b . acc))
                                    (<cs @ [s n] (go (s + n) >cs (snip b at s . acc))))
                  (elf-flat (go 0 <e () + (#e > 3 ? [(e 3)]))))
       nb (foldl (\ a t (pin a t (lay t))) {} ts)
       at (foldl (\ a t [(<a + #(nb t)) (pin (a 1) t <a)]) [#src {}] ts)
       (rows t) (elem t ts ? (map (e \ e @ [o k x a] [(mv t o) k x a]) (ed t 2)) (rl t))
       nr (foldl (\ a t (pin a t (rows t))) {} (keys rl))
       (pin r 'src (elf-flat (src . map nb ts)),
        pin r 'sec (spread (map (i \ sec i @ h (elem i ts ? [<h (h 1) (h 2) (at 1 i) #(nb i) (#(ed i) > 3 ? (max (h 5) 4) (h 5)) (h 6) (h 7) (h 8)] h)) ^(r 'shnum))),
        pin r 'syms (spread (map (i \ sy i @ e (elem (e 3) ts ? (: v (mv (e 3) (e 4)) [<e (e 1) (e 2) (e 3) v (mv (e 3) (e 4 + e 5) - v) (e 6)]) e)) ^(r 'nsym))),
        pin r 'rela nr, pin r 'rels (map (p \ <p . nr <p) (r 'rels)),
        r))

   ; riscv: each R_RISCV_ALIGN's worst-case pad cut to what its place needs, as ld relaxes
   ; it -- a pad cut is laid again, 4-byte nops then a c.nop, the rest deleted; one kept stays.
   ; the section is aligned to every pad's power, so an offset within it decides. ALIGN and RELAX go
   (ld-rvalign r)
    (: rl (r 'rela)
       ts (filter (t \ any (e \ e 1 = 43) (rl t)) (sort (keys rl)))
       (pow k) ((: (g n) (n > k ? n (g (n * 2)))) 2)
       (nops m) (catall (map (_ \ [19 0 0 0]) ^(m // 4)) + (m % 4 = 2 ? [1 0] ()))
       ; a section's cuts and patches, d the bytes cut before a pad
       (edit t) (: (go es d cs ps)
                    (? (atom? es) [(rev cs) (rev ps) (rl t)]
                       (<es @ [o _ _ k] (: p (o - d) n (pow k) need ((n - p % n) % n)
                                           (need <= k ? 0 (scare 'link-rv-align (r 'id)),
                                            (need = k ? (go >es d cs ps)
                                               (go >es (d + k - need) ([(o + need) (k - need)] . cs) ([o (nops need)] . ps)))))))
                   (go (filter (e \ e 1 = 43) (rl t)) 0 () ()))
       r2 (atom? ts ? r (ld-redit r (foldl (\ a t (pin a t (edit t))) {} ts)))
       nr (foldl (\ a t (pin a t (filter (e \ !(e 1 = 43 || e 1 = 51)) (r2 'rela t)))) {} (keys (r2 'rela)))
       (pin r2 'rela nr, pin r2 'rels (map (p \ <p . nr <p) (r2 'rels)), r2))

   ; riscv relaxing: pass 0 until a pass shortens nothing, each read from the lay the last
   ; left, then the align pass -> the objects to lay at last
   (ld-rvloop raw prep lay mach pic)
    (: (form _) (prep (map (q \ ld-form (q 'id) q mach) raw))
       (go n)
        (: os (form 0) _ (lay os) glo (ldsyms os) outs (ld-rvouts os)
           mal (foldl (\ a o (max a (o 3))) 1 outs)
           d (foldl (\ a i (a + ld-rvrelax (raw i) (os i) glo outs mal pic)) 0 ^#raw)
           (? (d = 0) 0 (n > 64) (scare 'link-rv-relax n) (go (n + 1))))
       _ (go 0)
       (prep (map (q \ ld-form (q 'id) (ld-rvalign q) mach) raw)))
   ; the laid output sections, [lo hi home align] each, by the home lane that names one
   (ld-rvouts os)
    (: t {}
       _ (each os (ob \ each (keys (ob 'secs))
                     (i \ (: se (ob 'secs i) b (peep (ob 'base) i ())
                             (? (b = ()) 0
                                (: nm (se 4) o (peep t nm [b b 1])
                                   (pin t nm [(min <o b) (max (o 1) (b + se 2)) (max (o 2) (se 3))])))))))
       (map (k \ t k @ [lo hi al] [lo hi k al]) (keys t)))

   ; riscv's pass 0 as ld runs it, over a raw object r beside its laid form ob: each call,
   ; jal, lui or auipc a RELAX follows shortened when its reach allows -- a call to jal, or c.j
   ; for a tail; a jal to c.j; a lui gone near zero or to c.lui; an auipc gone near zero, its lo
   ; found by the auipc's label as ld finds it, unless the lo came first. a reach is read from the lay before
   ; the pass, widened by the alignment that may yet open between: its output section's when
   ; the target shares it, else the widest. a pic image keeps its auipcs. -> the bytes deleted, 0 when none
   (ld-rvrelax r ob glo outs mal pic)
    (: sy (r 'syms) src (r 'src) sec (r 'sec) rvc (0 < rle32 src 48 & 1)
       bs (ob 'base) secs (ob 'secs)
       (home a) (foldl (\ h o (o @ [lo hi nm al] (lo <= a && a < hi ? o h))) () outs)
       ; a symbol's address with the addend, or () where ld would not look
       (sval x a) (: e (sy x) sh (e 3)
                     (? (sh = 65521) (e 4 + a)
                        (elem (e 1) '(1 2) && two? (glo <e)) (<(glo <e) + a)
                        (0 < sh && two? (secs sh)) (peep bs sh () @ b (b = () ? () (b + e 4 + a)))
                        ()))
       (uw? x) (: e (sy x) (e 1 = 2 && e 3 = 0 && atom? (glo <e)))
       (vj v) (-1048576 <= v && v < 1048576 && v % 2 = 0)
       (vcj v) (-2048 <= v && v < 2048 && v % 2 = 0)
       (vi v) (-2048 <= v && v < 2048)
       (vclui v) (: h (v >> 12) (h != 0 && -32 <= h && h < 32))
       (hi v) ((v + 2048) >> 12 << 12)
       ; the slack a jump keeps: its output section's alignment, or the widest
       (slack pc v) (: a (home pc) b (home v) ma (two? a && two? b && a 2 = b 2 ? (a 3) mal)
                       (v - pc < 0 ? (0 - ma) ma))
       (w32 o0 o) (rle32 src (o0 + o))
       ; one section's edit, or () when nothing shortens
       (one t)
        (: o0 (sec t 3) base (bs t) hs {} ls {}
           ; -> [cut patch kind keep-relax?], [.. sym addend] when the lo takes its hi's, or () as it stands
           (pick e) (e @ [o k x a]
                     (: pc (base + o) sv (sval x a)
                        (? (elem k '(18 19))
                            (? (sv = ()) ()
                               (: f0 (sv - pc) f (vj f0 ? (f0 + slack pc sv) f0)
                                  nz (!pic && -2048 <= sv && sv < 2048)
                                  rd (w32 o0 (o + 4) >> 7 & 31)
                                  (? (!(vj f) && !nz) ()
                                     (rvc && vcj f && rd = 0) [[(o + 2) 6] [o [1 160]] 45 0]
                                     (vj f) [[(o + 4) 4] [o (le32 (111 | rd << 7))] 17 1]
                                     [[(o + 4) 4] [o (le32 (103 | rd << 7))] 27 0])))
                           (k = 17)
                            (: rd (w32 o0 o >> 7 & 31) f0 (sv = () ? 4096 (sv - pc))
                               f (vcj f0 ? (f0 + slack pc sv) f0)
                               (rvc && rd = 0 && sv != () && vcj f ? [[(o + 2) 2] [o [1 160]] 45 0] ()))
                           (elem k '(26 27 28))
                            (: u (uw? x)
                               (? (u || sv != () && vi sv)
                                   (k @ 26 [[o 4] () 0 0] 27 [() () 47 1] 28 [() () 48 1])
                                  (k = 26 && rvc && sv != () && vclui (hi sv) && vclui (hi sv + 4096))
                                   (: w (w32 o0 o) rd (w >> 7 & 31)
                                      (elem rd '(0 2) ? () [[(o + 2) 2] [o (le16 (w & 3968 | 24577))] 46 0]))
                                  ()))
                           ; an auipc near zero, or to a weak undefined; its section's code or merged bytes may yet move
                           (k = 23)
                            (: u (uw? x) e (sy x) sh (e 3) v (u ? a sv)
                               (? (pic || !u && (sh = 0 || 0 < (sec sh 2 & 20))) ()
                                  (peep ls o 0) ()
                                  (u || v != () && vi v) (pin hs o [a v x u], [[o 4] () 0 0])
                                  ()))
                           (elem k '(24 25))
                            (: lab (sy x 4) hr (peep hs lab ())
                               (? pic ()
                                  (atom? hr) (pin ls lab 1, ())
                                  (hr @ [ha hv hx hu] (hu || vi hv ? [() () (k = 24 ? 47 48) 1 hx (a + ha)] ()))))
                           ())))
           (go es cs ps acc ch)
            (? (atom? es) (? ch [(rev cs) (rev ps) (rev acc)] ())
               (: e <es nx (>es @ (n . _) n ())
                  rx (two? nx && nx 1 = 51 && <nx = <e)
                  p (rx ? (pick e) ())
                  (? (atom? p) (go >es cs ps (e . acc) ch)
                     (p @ (c . pt . k . kr . _)
                       (: cs2 (two? c ? (c . cs) cs) ps2 (two? pt ? (pt . ps) ps)
                          row (? (k = 0) () (#p > 4) [[<e k (p 4) (p 5)]] [[<e k (e 2) (e 3)]])
                          (go >>es cs2 ps2 ((kr ? [nx] ()) + row + acc) 1))))))
           (go (r 'rela t) () () () 0))
       ed (foldl (\ a t (two? (peep secs t ()) && peep bs t () != () ? (one t @ v (two? v ? (pin a t v) a)) a)) {} (keys (r 'rela)))
       (? (atom? (keys ed)) 0
          (: n (foldl (\ a t (a + +(map (c \ c 1) (ed t 0)))) 0 (keys ed))
             (ld-redit r ed, n))))

   ; xtensa's reach: a call0 or j whose target lies past it goes by a veneer laid after its
   ; own section, a literal and `l32r a8, lit; jx a8` -- a0 already holds the return, a8 is
   ; scratch at a call. one veneer per target in a section; its call or jump patched here,
   ; the literal an abs32 against the target. read from the lay ob, -> [r' veneers]
   (ld-xtfar r ob glo)
    (: sy (r 'syms) src (r 'src) sec (r 'sec) bs (ob 'base) secs (ob 'secs)
       (sval x a) (: e (sy x) sh (e 3)
                     (? (sh = 65521) (e 4 + a)
                        (elem (e 1) '(1 2) && two? (glo <e)) (<(glo <e) + a)
                        (0 < sh && two? (secs sh)) (peep bs sh () @ b (b = () ? () (b + e 4 + a)))
                        ()))
       (w3 w) [(w & 255) (w >> 8 & 255) (w >> 16 & 255)]
       ; a slot0 site holding call0 (op0 5) or j (op0 6), out of reach of what it names
       (far? t e) (e @ [o k x a]
                   (: op (src (sec t 3 + o) & 63) pc (bs t + o) v (k = 20 ? (sval x a))
                      (? (v = ()) 0
                         (op = 5) !(-524288 <= v - ((pc >> 2 << 2) + 4) <= 524287)
                         (op = 6) !(-131072 <= v - (pc + 4) <= 131071)
                         0)))
       (ix l y) (: (go l i) (<l = y ? i (go >l (i + 1))) (go l 0))
       (one t)
        (: h (sec t) es (r 'rela t) fs (filter (far? t) es)
           v0 (ld-align 4 (h 4))
           tgs (foldl (\ l e (e @ [_ _ x a] (elem [x a] l ? l (l + [[x a]])))) () fs)
           (en e) (e @ [_ _ x a] (v0 + 12 * ix tgs [x a] + 4))
           (patch e) (: o <e d (en e - (src (h 3 + o) & 63 = 5 ? (o >> 2 << 2) o) - 4)
                        [o (src (h 3 + o) & 63 = 5
                            ? (-524288 <= d <= 524287 ? (w3 ((d >> 2 & 262143) << 6 | 5)) (scare 'link-xt-veneer [(r 'id) o]))
                            (-131072 <= d <= 131071 ? (w3 ((d & 262143) << 6 | 6)) (scare 'link-xt-veneer [(r 'id) o])))])
           (? (atom? fs) ()
              [() (map patch fs)
               (filter (e \ !(elem e fs)) es + map (i \ tgs i @ [x a] [(v0 + 12 * i) 1 x a]) ^#tgs)
               (ld-zeros (v0 - h 4) + catall (map (_ \ [0 0 0 0 129 255 255 160 8 0 0 0]) tgs))]))
       ed (foldl (\ a t (two? (peep secs t ()) && peep bs t () != () ? (one t @ v (two? v ? (pin a t v) a)) a)) {} (keys (r 'rela)))
       (? (atom? (keys ed)) [r 0]
          [(ld-redit r ed) +(map (t \ #(ed t 3) // 12) (keys ed))]))
   ; xtensa: laid, veneered and laid again until every call reaches; os the formed objects of
   ; raw, -> the objects to lay at last
   (ld-xtloop raw os prep lay mach)
    (: (go rs os n)
        (: _ (lay os) glo (ldsyms os) vs (map (i \ ld-xtfar (rs i) (os i) glo) ^#rs)
           (? (all (v \ v 1 = 0) vs) os
              (n > 64) (scare 'link-xt-veneers n)
              (map (v \ <v) vs @ rs2 (go rs2 (prep (map (q \ ld-form (q 'id) q mach) rs2)) (n + 1)))))
       (go raw os 0))

   ; parse one relocatable object (id names it in scares) -> a tablet
   ;   'id 'src            the name and the raw bytes
   ;   'secs               section index -> (lane off size align home), the placed ones
   ;   'lanes              lane -> its section indices, ascending (header order)
   ;   'drops              section index -> 1, the ones ruled out (see `class`)
   ;   'syms / 'nsym       symbol index -> (name bind typ shndx value size)
   ;   'relas              ((secidx (off kind symidx addend)..) ..), the addend ()
   ;                       on a rel, where it rides in the field instead
   ;   'dsecs / 'drelas    a debug section's index -> (name off size align flags), and its relas
   ; layout pins 'base later, section index -> load address; ld-dbg 'dbase, -> its offset
   (ld-read id s mach) (ld-form id (ld-raw id s @ o (o 'mach = 243 ? (ld-rvalign o) o)) mach)
   (ld-raw id s) (ld-common (ld-obj id s 1))
   ; the tablet from a raw object, its relocations read
   (ld-form id r mach)
    (: s (r 'src) sec (r 'sec) shnum (r 'shnum) rty (? (r 'class = 64 || elem (r 'mach) ld-rela32) 4 9)
       _ (r 'type = 1 && r 'mach = mach ? 0 (scare 'link-machine id))
       secs {} lanes {} drops {} dsecs {}
       ; 'pic: a mips object laid pic (e_flags bit 1), each function's gp from $t9
       ob {'id id 'src (r 'src) 'lanes lanes 'secs secs 'drops drops 'base {} 'mach mach 'dsecs dsecs 'dbase {}
           'pic (mach = 8 && 0 < rle32 (r 'src) 36 & 2)}
       ; droppable: empty, no shf_alloc, a note, or the unwinder's tables. the index is
       ; recorded so a relocation against it is skipped, not scared at.
       (drop? i ty fl nm sz)
        (sz = 0 || 0 = fl & 2 || ty = 7 || ld-unwind? nm ?
           (pin drops i 1, 1) ())
       ; classify: progbits and nobits onto their lane, symtab/rela by type, the droppable
       ; set dropped; anything else with bytes refuses.
       (class i)
        (shnum <= i ? ()
           (: h (sec i) nm <h ty (h 1) fl (h 2) off (h 3) sz (h 4)
              ; a note with a lane (.note.pvh) is placed like progbits
              (? (elem ty '(1 8 14 15 16) || ty = 7 && ld-lane nm ty fl)
                   ; a nobits section's sh_offset is a placeholder
                   (ld-lane nm ty fl @ lane
                      (? lane (pin secs i [lane (ty = 8 ? 0 off) sz (h 5) (ld-home lane fl ty)],
                               pin lanes lane (i . lanes lane),
                               class (i + 1))
                         ; a debug section rides aside, laid past the image by ld-dbg
                         (ty = 1 && 0 = fl & 2 && 0 < sz && ld-debug? nm)
                          (pin dsecs i [nm off sz (h 5) (fl & 48)], class (i + 1))
                         ; .comment is dropped but kept: the output's is the union of the inputs'
                         (drop? i ty fl nm sz)
                          (nm = ".comment" ? (pin ob 'comment (snip s off (off + sz))) 0,
                           class (i + 1))
                         (scare 'link-section nm)))
                  (ty = 2 || ty = rty || elem ty '(0 3) || mach = 8 && ty = 9) (class (i + 1))
                  (drop? i ty fl nm sz) (class (i + 1))
                  ; mips's .reginfo and .MIPS.abiflags: allocated, read by no static image
                  (mach = 8 && elem ty '(1879048198 1879048234)) (pin drops i 1, class (i + 1))
                  (scare 'link-section nm))))
       _ (class 1)
       ; the named lanes this object carries, first-seen in header order
       nmd (: (go i acc)
               (shnum <= i ? (rev acc)
                  (secs i @ se
                     (go (i + 1) (? (atom? se) acc
                                    (elem <se ld-lanes) acc
                                    (elem <se acc) acc
                                    (<se . acc)))))
              (go 1 ()))
       _ (pin ob 'named nmd)
       _ (foldl (\ _ l (pin lanes l (rev (lanes l)))) 0 (ld-lanes + nmd))
       _ (r 'nsym = 0 ? (scare 'link-no-symtab id))
       _ (pin ob 'syms (r 'syms), pin ob 'nsym (r 'nsym), pin ob 'sec (r 'sec), pin ob 'shnum shnum)
       ; a .rela whose target was dropped goes with it; one neither placed nor dropped scares.
       ; a REL addend arrives () and the patcher pulls it from the field. a debug section's are its own
       rs (rev (r 'rels))
       _ (pin ob 'drelas (filter (x \ two? (dsecs <x)) rs))
       (pin ob 'relas (filter (x \ (? (two? (secs <x)) 1
                                     (drops <x) ()
                                     (two? (dsecs <x)) ()
                                     (scare 'link-rela-target id)))
                              rs),
        ob))

   ; every symbol in .symtab of a file of any e_type (`love nm`) -> rows
   ;   (name bind typ shndx value size sec)
   ; sec the defining section's (name type flags), or () for an undefined or reserved index.
   ; a file without .symtab answers ().
   (ld-syms id s)
    (: r (ld-obj id s 0) sec (r 'sec) shnum (r 'shnum) sy (r 'syms)
       (map (i \ (: e (sy i) x (e 3)
                    [<e (e 1) (e 2) x (e 4) (e 5) (0 < x && x < shnum ? [<(sec x) (sec x 1) (sec x 2)])]))
            >^(r 'nsym)))

   ; -- archives. the noms the linker synthesizes, never looked for in a .a. gcc names
   ; _GLOBAL_OFFSET_TABLE_ beside a gottpoff the link relaxes; no got is laid, and a
   ; relocation that would read one refuses by its kind
   ldsynth '("__start_love_nifs" "__stop_love_nifs" "__start_love_rela" "__stop_love_rela"
             "__data_start__" "__data_end__" "__data_load__"
             "__bss_start__" "__bss_end__" "__load_size__" "_GLOBAL_OFFSET_TABLE_" "_TLS_MODULE_BASE_"
             "__init_array_start" "__init_array_end" "__fini_array_start" "__fini_array_end"
             "__preinit_array_start" "__preinit_array_end" "_gp" "_gp_disp" "__gnu_local_gp")
   (dusyms id bs mach)                     ; (id bytes) -> (defs strong-undefs tls? strong-defs ctor?), global noms
    (: ob (ld-read id bs mach) sy9 (peep ob 'syms 0)
       (go i ds us ss)
        (peep ob 'nsym 0 <= i ? [ds us (ld-tls? [ob]) ss (any (l \ ld-arr l = 1) (keys (peep ob 'lanes {})))]
           (: sy (sy9 i) bind (sy 1)
              (? !(elem bind '(1 2)) (go (i + 1) ds us ss)
                 (0 < sy 3) (go (i + 1) (<sy . ds) us (bind = 1 ? (<sy . ss) ss))
                 (bind = 1) (go (i + 1) ds (<sy . us) ss)
                 (go (i + 1) ds us ss))))    ; a weak undef resolves to 0, owing nothing
       (go 1 () () ()))
   ; whether an object carries the weak undefined nom `w`: a note a compiler leaves a link
   (ld-wkundef? id bs mach w)
    (: ob (ld-read id bs mach) sy9 (peep ob 'syms 0) n (peep ob 'nsym 0)
       (go i) (i < n && (sy9 i @ sy (sy 1 = 2 && !(0 < sy 3) && <sy = w ? 1 (go (i + 1)))))
       (go 1))
   ; --- writing one: `ar rcs`, deterministic (date/uid/gid 0, mode 644) and always indexed.
   ; `ms` is ((name bytes)..), names unique: a repeated one is unreachable through the index.
   (ld-arp w s) (#s < w ? (ld-arp w (s + " ")) s)
   (ld-arb4 v) (string (v >> 24 & 255) + string (v >> 16 & 255) + string (v >> 8 & 255) + string (v & 255))
   (ld-arhdr nm date uid gid mode sz)
    (ld-arp 16 nm + ld-arp 12 date + ld-arp 6 uid + ld-arp 6 gid + ld-arp 8 mode + ld-arp 10 (show sz) + "`\n")
   (ld-arpad s) (#s & 1 ? (s + "\n") s)
   (ld-arelf? b) (20 <= #b && b 0 = 127 && b 1 = 69 && b 2 = 76 && b 3 = 70)
   ; a member's defined globals in symbol-table order; a non-ELF member defines nothing
   (ld-ardefs f b) (ld-arelf? b ? (rev <(dusyms f b (b 5 = 2 ? (256 * b 18 + b 19) (b 18 + 256 * b 19)))))   ; e_machine in the member's order
   (arbytes ms) (arlay 0 1 ms)
   ; ..any shape: thin keeps only each member's header, its name (a path from the archive's
   ; directory) in "//" however short, as llvm-ar lays one; ix 0 leaves the index out
   (arlay thin ix ms)
    (: names (map cap ms)
       datas (map caup ms)
       ; the long-name table: parallel to names, each entry (offset) | ()
       lofs (: (go l off acc) (atom? l ? (rev acc)
                                 (#<l @ ln
                                    (ln < 16 && !thin ? (go >l off (() . acc))
                                       (go >l (off + ln + 2) ([off] . acc)))))
               (go names 0 ()))
       ; padded to even inside its own size, as GNU and llvm-ar count it
       ltab (ld-arpad (: (go ns ls) (atom? ns ? ""
                                       (two? <ls ? (<ns + "/\n" + go >ns >ls) (go >ns >ls)))
                         (go names lofs)))
       syml (map (m \ ix ? (ld-ardefs <m <>m) ()) ms)
       nsym (foldl (+) 0 (map tally syml))
       strt (foldl (+) "" (map (ss \ foldl (a \ s \ a + s + string 0) "" ss) syml))
       ; the index pads to even with a NUL counted in its size, as GNU does
       isz (4 + 4 * nsym + #strt @ z (z + (z & 1)))
       ; member header offsets: magic, index hdr + data (when any), "//" (when any), then each
       m0 (ix ? (8 + 60 + isz) 8)
       m1 (#ltab ? (m0 + 60 + #ltab) m0)
       offs (: (go ds off acc) (atom? ds ? (rev acc)
                                (go >ds (off + 60 + (thin ? 0 (#<ds @ z (z + (z & 1))))) (off . acc)))
               (go datas m1 ()))
       idx (: raw ((ld-arb4 nsym
                    + (: (go os ss) (atom? os ? ""
                                       (foldl (\ a _ (a + ld-arb4 <os)) "" <ss + go >os >ss))
                         (go offs syml)))
                   + strt)
              (#raw & 1 ? (raw + string 0) raw))
       body (: (go ns ls ds) (atom? ns ? ""
                                (: nf (two? <ls ? ("/" + show <<ls) (<ns + "/"))
                                 (ld-arhdr nf "0" "0" "0" "644" #<ds + (thin ? "" (ld-arpad <ds)) + go >ns >ls >ds)))
               (go names lofs datas))
       (((thin ? "!<thin>\n" "!<arch>\n") + (ix ? (ld-arhdr "/" "0" "0" "0" "0" isz + idx) "")
         + (#ltab ? (ld-arhdr "//" "" "" "" "" #ltab + ltab) ""))
        + body))
   ; a set of objects -> (dt owed tls? sd ctor?): dt every nom defined or synthesized, a tablet the
   ; caller pins into; owed the strong undefineds left; tls? whether one carries a thread
   ; template; sd the noms one defines strongly; ctor? whether one lays a constructor.
   ; __start_X/__stop_X are ldres's to answer.
   (ld-bracket? nm)
    (nm @ ("__start_" + (s && 0 < #s)) 1 ("__stop_" + (s && 0 < #s)) 1 0)
   (ldledger srcs mach)
    (: duos (map (p \ (dusyms <p <>p mach)) srcs)
       dt {}
       (map (nm \ pin dt nm 1) (ldtga . ldsynth),          ; ld-tlsle leaves no call of it
        map (du \ map (nm \ pin dt nm 1) <du) duos,
        [dt (foldl (\ a du (foldl (\ a2 nm (dt nm || elem nm a2
                                            || ld-bracket? nm ? a2 (nm . a2)))
                                  a <>du))
                   () duos)
         (any (du \ du 2) duos)
         (foldl (\ t du (foldl (\ t nm (pin t nm 1)) t (du 3))) {} duos)
         (any (du \ du 4) duos)]))
   ; pull the members the index names for owed noms, each pull's undefineds joining the owed,
   ; until none hits -> (picked-srcs owed); `dt` grows in place.
   (arpull path s dt owed mach) (arpull9 path s dt owed mach ())
   (arpull9 path s dt owed mach late)
    (: idx (ld-arsyms9 path s late) lt (ld-arlong s) seen {}
       (go u picked)
        (: hit (foldl (\ a nm (two? a ? a
                                 (idx nm @ o
                                    (? !(o-has? idx nm) a (o-has? seen o) a [o]))))
                      () u)
           (atom? hit ? [picked u]
              (: off <hit
                 _ (pin seen off 1)
                 m (ld-armem s off lt)
                 id (path + "(" + <m + ")")
                 du (dusyms id <>m mach)
                 _ (map (nm \ pin dt nm 1) <du)
                 u2 (foldl (\ a nm (dt nm || elem nm a ? a (nm . a)))
                           (filter (nil? * dt) u) <>du)
                 (go u2 (picked + [[id <>m]])))))
       (go owed ()))
   ; every archive in command order, after every object; `pairs` are read (path bytes)
   (ldarch srcs pairs tgt)
    (atom? pairs ? ()
       (: mach (hf tgt 'em)
          lg (ldledger srcs mach) dt <lg
          (go ps u acc)
           (atom? ps ? acc
              (: r <ps
                 _ (ld-ar? <>r ? 0 (scare 'link-not-archive <r))
                 pr (arpull <r <>r dt u mach)
                 (go >ps <>pr (acc + <pr))))
          (go pairs <>lg ())))

   ; lay one lane across the set, object order then header order, each section aligned as it
   ; asks. pins the base per section index -> the address past the last.
   (ldlay1 lane cur os)
    (atom? os ? cur
       (: ob <os bs (peep ob 'base 0)
          (go c is) (atom? is ? c
                       (: se (peep (peep ob 'secs 0) <is ())
                          a (ld-align (se 3) c)
                          (pin bs <is a,
                           go (a + se 2) >is)))
          (ldlay1 lane (go cur (peep (peep ob 'lanes 0) lane ())) >os)))

   ; the named lanes of a set that travel with `home`, first-seen order: layout and emit both walk it
   ; the constructor and destructor arrays each laid as one, a priority's .NNNNN first in
   ; order, the plain one last; every other named lane as first seen
   (ld-arr nm) (: s (show nm)
                  (? (starts? s ".init_array") 1 (starts? s ".fini_array") 2 ()))
   (ld-arrkey nm) (: s (show nm) (#s = 11 ? "~" (snip s 11 #s)))
   (ld-nlanes objs home)
    (: ls (ld-nlanes0 objs home)
       srt (sort (map (l \ [(ld-arr l) (ld-arrkey l) l]) (filter ld-arr ls)))
       (filter (l \ !(ld-arr l)) ls + map (r \ r 2) srt))
   ; the arrays' brackets, over every lane of the kind (k 1 or 2) -> (start end) | ()
   (ld-arrx xt k)
    (foldl (\ a l (ld-arr l = k ? (xt l @ v (atom? a ? v [(min <a <v) (max <>a <>v)])) a)) () (keys xt))
   (ld-nlanes0 objs home)
    (: seen {}
       (nhome ob l) (peep (peep ob 'secs 0) <(peep (peep ob 'lanes 0) l ()) () 4)
       (go os acc)
        (atom? os ? (rev acc)
           (<os @ ob
              (go >os (foldl (\ a l (0 < peep seen l 0 || nhome ob l != home ? a
                                       (pin seen l 1, l . a)))
                             acc (ob 'named)))))
       (go objs ()))
   ; lay them, each whole, after the known lane they travel with -> the next address
   (ldlayn home cur objs)
    (foldl (c \ l \ ldlay1 l c objs) cur (ld-nlanes objs home))
   ; and emit them in that same order
   (ldemitn cx home objs r)
    (foldl (a \ l \ ldemit cx l <a objs >a) r (ld-nlanes objs home))

   ; how many bytes a lane holds in one object; a lane may be present and empty
   (ld-lanesz ob lane)
    (foldl (\ a i (a + (peep (peep ob 'secs 0) i ()) 2))
           0 (peep (peep ob 'lanes 0) lane ()))
   ; the set's thread template: any tdata or tbss section, and the widest alignment among them
   (ld-tls? objs) (any (ob \ two? (peep (peep ob 'lanes 0) 'tdata ()) || two? (peep (peep ob 'lanes 0) 'tbss ())) objs)
   (ld-tlsalign objs)
    (foldl (\ a ob (foldl (\ b i ((peep (peep ob 'secs 0) i ()) 3 @ x (x > b ? x b)))
                          a (peep (peep ob 'lanes 0) 'tdata () + peep (peep ob 'lanes 0) 'tbss ())))
           1 objs)

   ; pin every section's load address: hdrsz of headers, text, rodata, data, then the nif
   ; region, 16-aligned and packed so the __start_/__stop_ bracket reads one array. bss is
   ; the caller's. salign is the grain the lanes are cut on (a page, or 1 to pack). dense 0
   ; writes a cut's gap as zeros; 1 keeps the file offset and lifts only the address; 2 lifts
   ; by the address, as ldlink's script does. -> (end nifstart o0 d0 t1 o1); under dense an
   ; end is not the next start.
   (ldlay objs base hdrsz salign dense)
    (: (cut v f) (? (dense = 2) (ld-lift salign v v) dense (ld-lift salign v f) (ld-align salign v))
       t1 (ldlayn 'text (ldlay1 'text (base + hdrsz) objs) objs)
       o0 (cut t1 (t1 - base))
       o1 (ldlayn 'rodata (ldlay1 'rodata o0 objs) objs)
       d0 (cut o1 (o1 - base - (o0 - t1)))
       d1 (ldlayn 'data (ldlay1 'data d0 objs) objs)
       n0 (ld-align 16 d1)
       [(ldlay1 'nifs n0 objs) n0 o0 d0 t1 o1])

   ; the symbol book: name -> (addr weak?), and 'tls after a thread-local's, every defined
   ; global/weak across the set. strong beats weak, two strongs scare, the first weak stands.
   ; -- the sections no root reaches, dropped (--gc-sections). the roots: the first object's
   ; every section (crt0, whose text is the entry), every section of a lane past text, rodata,
   ; data and bss, every SHF_GNU_RETAIN one, and the definitions of the names in keep. a reached section reaches what its
   ; relocations name: a local or a section in its own object, a global (its own object's def
   ; too, which another may override) at its first strong definition, else its first weak. a dropped section leaves 'secs, 'lanes and 'relas for 'drops, where the
   ; script's scan skips it, and 'gone, where ldsyms and ldpatch find it. -> objs
   ld-gclanes '(text rodata data bss)
   (ld-gc objs keep)
    (: M 1048576
       ks (ld-zip objs)
       ot (foldl (t \ [k ob] \ pin t k ob) {} ks)
       ; each object's relas by section index: (index entry ..)
       rt (foldl (t \ [k ob] \ pin t k (foldl (\ u x (pin u <x >x)) {} (ob 'relas))) {} ks)
       defs (foldl (d \ [k ob] \
                     (: syms (ob 'syms) secs (ob 'secs)
                        (foldl (\ d2 i (: sy (syms i) bind (sy 1) shx (sy 3)
                                         (? (!(elem bind '(1 2)) || !(0 < shx < 65280) || atom? (secs shx)) d2
                                            (d2 <sy @ o (atom? o || (o 1 = 2 && bind = 1) ? (pin d2 <sy [(k * M + shx) bind]) d2)))))
                               d >(^(ob 'nsym)))))
                   {} ks)
       (succ v) (: k (v // M) i (v % M) ob (ot k) syms (ob 'syms) secs (ob 'secs)
                   (foldl (\ a e (: sy (syms (e 2)) shx (sy 3)
                                    (? (elem (sy 1) '(1 2)) (defs <sy @ d (two? d ? (<d . a) a))
                                       (0 < shx < 65280) (two? (secs shx) ? ((k * M + shx) . a) a)
                                       a)))
                          () (peep (rt k) i ())))
       roots (foldl (a \ [k ob] \ (: secs (ob 'secs)
                                   (foldl (\ a2 i (k = 0 || !(elem <(secs i) ld-gclanes) || 0 < (((ob 'sec) i @ h (h 2)) & 2097152)
                                                    ? ((k * M + i) . a2) a2))
                                          a (keys secs))))
                    (foldl (\ a nm (defs nm @ d (two? d ? (<d . a) a))) () keep) ks)
       seen {}
       (walk todo) (? (atom? todo) 0
                      (seen <todo) (walk >todo)
                      (: v <todo _ (pin seen v 1) (walk (succ v + >todo))))
       _ (walk roots)
       (prune ko)
        (: k <ko ob <>ko secs (ob 'secs) ls (ob 'lanes)
           gone (foldl (\ g i (seen (k * M + i) ? g (pin g i 1))) {} (keys secs))
           (atom? (keys gone) ? ob
              (pins ob 'secs (foldl (\ t i (gone i ? t (pin t i (secs i)))) {} (keys secs))
                       'lanes (foldl (\ t l (pin t l (filter (i \ !(gone i)) (ls l)))) {} (keys ls))
                       'relas (filter (x \ !(gone <x)) (ob 'relas))
                       'drops (foldl (\ d i (pin d i 1)) (ob 'drops) (keys gone))
                       'gone gone)))
       (map prune ks))
   (ldsyms objs)
    (: glo {}
       (one ob i)
        (peep ob 'nsym 0 <= i ? 0
           (: sy (peep (peep ob 'syms 0) i ())
              bind (sy 1) shx (sy 3)
              (shx = 0 || !(elem bind '(1 2)) || peep (peep ob 'gone {}) shx 0 ? (one ob (i + 1))
                 (: nm <sy
                    _ (two? (peep (peep ob 'secs 0) shx ()) ? 0
                         (scare 'link-sym-section nm))
                    a (peep (peep ob 'base 0) shx 0 + sy 4)
                    w (bind = 2) e (sy 2 = 6 ? [a w 'tls] [a w])
                    old (glo nm)
                    ((? (atom? old) (pin glo nm e)
                        w 0
                        (old 1) (pin glo nm e)
                        (scare 'link-dup nm)),
                     one ob (i + 1))))))
       ; a global gone with its section, marked so the debug sections that still name it lay
       ; the tombstone
       (tomb ob) (: g (peep ob 'gone {}) syms (peep ob 'syms {})
                    (each >(^(peep ob 'nsym 0)) (i \ (syms i @ sy (g (sy 3) && elem (sy 1) '(1 2) && atom? (glo <sy) && pin glo <sy [0 1 'gone])))))
       ((: (each os) (atom? os ? 0 (one <os 1, each >os))
           (each objs)),
        each objs tomb,
        glo))

   ; every laid named lane -> (start end), for ldres's generic bracket
   (ld-extents objs)
    ({} @ xt
       (map (ob \ map (l \ map (i \ : a (peep (peep ob 'base 0) i 0)
                                      e (a + peep (peep ob 'secs 0) i () 2)
                                      r (xt l)
                                      (pin xt l (atom? r ? [a e] [(a < <r ? a <r) (<>r < e ? e <>r)])))
                                 (peep (peep ob 'lanes 0) l ()))
                       (ob 'named))
            objs,
        xt))

   ; resolve a name: the symbol book, or a bracket: the nif region (n0..n1), the -pie
   ; relative-reloc table (r0..r1, empty without -pie) moonlibc's startup walks, a bare
   ; link's .bss (xt's "__bss", for a startup that clears it), or ld's generic
   ; __start_X/__stop_X over a section named X.
   (ldres glo n0 n1 r0 r1 xt nm)
    (glo nm @ r
       (? (two? r) <r
          (nm = "__start_love_nifs") n0
          (nm = "__stop_love_nifs") n1
          (nm = "__start_love_rela") r0
          (nm = "__stop_love_rela") r1
          (elem nm '("__bss_start__" "__bss_end__"))
           (xt "__bss" @ v (two? v ? (nm = "__bss_start__" ? <v <>v) (scare 'link-undef nm)))
          ; the constructor and destructor arrays, an absent one empty; preinit is always empty
          (elem nm '("__init_array_start" "__init_array_end" "__fini_array_start" "__fini_array_end"
                     "__preinit_array_start" "__preinit_array_end"))
           (ld-arrx xt (starts? nm "__init" ? 1 2) @ v
              (two? v && !(starts? nm "__pre") ? (ends? nm "start" ? <v <>v) n0))
          (: x (nm @ ("__start_" + (s && 0 < #s)) (xt (name s) @ v (two? v ? [<v]))
                     ("__stop_" + (s && 0 < #s)) (xt (name s) @ v (two? v ? [<>v]))
                     ())
             (two? x ? <x (scare 'link-undef nm)))))

   ; one a64 field: (how sh), the section's bytes s, the word's offset o, v = S + A - tp -> its
   ; four bytes. the got's adrp and ldr relax, as ld does, to movz and movk of v, the ldr's
   ; base its own target
   (ld-a64tls [how sh] s o v nm)
    (: wd (+(map (i \ (s (o + i)) << (8 * i)) ^4))
       rd (wd & 31)
       _ (0 <= v < (? (how == 'hi) 16777216 (how == 'lo) 4096 4294967296) ? 0 (scare 'link-range nm))
       _ (how == 'nc && (v % (1 << sh)) != 0 ? (scare 'link-tls-align nm))
       _ (how == 'movz && (wd & 2667577344) != 2415919104 ? (scare 'link-tls-gottprel nm))
       _ (how == 'movk && ((wd & 4290772992) != 4181721088 || ((wd >> 5) & 31) != rd) ? (scare 'link-tls-gottprel nm))
       (le32 (? (how == 'movz) (3533701120 | (((v >> 16) & 65535) << 5) | rd)
                (how == 'movk) (4068474880 | ((v & 65535) << 5) | rd)
                ((wd & 4290774015) | (((v >> sh) & 4095) << 10)))))

   ; patch one object's one section: its bytes as text snips + byte lists, each relocation's
   ; field spliced in. entries ascend by offset, as the reader sorts them. cx: (glo n0 n1 r0 r1 relbox rv arm? be
   ; xt tp), the symbol book, the brackets, the -pie/-shared site box, the riscv flag, the arm
   ; flag ('i386 for EM_386), the backend fields re-encode through, the named-lane extents,
   ; the thread pointer's address beside the template (x64's variant II ends the block at it,
   ; a64's variant I starts it a control block past), () where the link lays no tls.
   ; kind numbers collide across machines (R_RISCV_64 is R_X86_64_PC32), so dispatch is by machine.
   (ldpatch ob ix base [glo n0 n1 r0 r1 relbox rv arm? be xt tp])
    (: s (peep ob 'src 0) se (peep (peep ob 'secs 0) ix ())
       off0 (se 1) sz (se 2)
       his {}                                     ; riscv: each auipc's S+A-P, by its address
       (ent es) (? (atom? es) ()
                   (<<es = ix) ><es
                   (ent >es))
       (go pos es acc)
        (atom? es ? (rev (snip s pos (off0 + sz) . acc))
           (: e <es ro <e kind (e 1) ad (e 3)
              ; riscv's SUB rides the ADD or SET just laid at its offset, reading the field it wrote
              sub? (rv && (37 <= kind && kind <= 40 || elem kind '(52 61)) && pos - off0 = ro + (kind = 61 ? (ld-ulen s (off0 + ro)) <(ld-rk 243 kind)) && two? acc && two? <acc)
              _ (sub? || pos - off0 <= ro ? 0 (scare 'link-unsorted (peep ob 'id 0)))
              sy (peep (peep ob 'syms 0) (e 2) ())
              ; a -shared import's dynsym index, () for anything this link defines
              dyn (? relbox (peep relbox 'dyn 0) 0)
              ix (? (dyn = 1 && sy 3 = 0) (peep (relbox 'imp) <sy ()) ())
              ; a section --gc-sections dropped, or a global gone with one: only a debug section
              ; still names it, and lays lld's tombstone
              gone (peep (peep ob 'gone {}) (sy 3) 0 || (sy 3 = 0 && ((glo <sy) @ g (2 < #g && g 2 == 'gone))))
              sv (? (sy 2 = 3)
                    (two? (peep (peep ob 'secs 0) (sy 3) ()) || gone ? 0
                        (scare 'link-sym-section (peep ob 'id 0)),
                     peep (peep ob 'base 0) (sy 3) 0)
                    ; a defined local resolves in its own object, never the book (clang
                    ; relocates against .L labels)
                    (sy 1 = 0 && 0 < sy 3 < 65280)
                     (two? (peep (peep ob 'secs 0) (sy 3) ()) || gone ? 0
                         (scare 'link-sym-section <sy),
                      gone ? 0 (peep (peep ob 'base 0) (sy 3) 0 + sy 4))
                    ; a weak undefined symbol resolves to zero
                    (sy 1 = 2 && sy 3 = 0 && atom? (glo <sy)) 0
                    (ldres glo n0 n1 r0 r1 xt <sy))
              ; the REL machines: the addend is in the field and `ad` arrives (). an ARM field
              ; is always 4 bytes, an i386 one by kind.
              (? (arm? == 'i386)
                 (: w <(ld-rk 3 kind)
                    _ (ld-tlsok (ld-rk 3 kind 1) tp sy glo)
                    (ro + w <= sz ? 0 (scare 'link-oob (peep ob 'id 0)),
                     relbox ? (scare 'link-i386-pie <sy),
                     go (off0 + ro + w) >es
                        (ld386 s (off0 + ro) sv kind (base + ro) tp
                         . (snip s pos (off0 + ro) . acc))))
                 arm?
                 (ro + 4 <= sz ? 0 (scare 'link-oob (peep ob 'id 0)),
                  ld-tlsok (ld-rk 40 kind 1) tp sy glo,
                  ; a relocatable image: each abs32 site for the loader to slide. a shared object
                  ; says (site import ()), the field holding the addend; a weak undefined stays zero
                  relbox && dyn != 1 && kind = 2 ? (pin relbox 0 ((base + ro) . relbox 0)),
                  dyn = 1 && kind = 2 && se 4 = 'rodata ? (scare 'link-rodata-pie <sy),
                  dyn = 1 && kind = 2 && !(sy 1 = 2 && sy 3 = 0 && atom? (glo <sy)) ?
                     (pin relbox 0 ([(base + ro) ix ()] . relbox 0)),
                  ; ..a movw/movt pair's split immediates cannot be slid: `la` must use a
                  ; pooled abs32 word there
                  relbox && elem kind '(47 48) ? (scare 'link-abs-imm <sy),
                  ; ..nor can a pc-relative pair reach an import: its address is its got slot's word
                  charm? ix && elem kind '(47 48 49 50) ? (scare 'link-import-addr <sy),
                  (kind = 96 ? (ldarmgot s (off0 + ro) (charm? ix ? (peep relbox 'got 0 + 4 * (ix - 1))) sv (base + ro) <sy @ [np bs]
                                  (go np >es (bs + (snip s pos (off0 + ro) . acc))))
                     (go (off0 + ro + 4) >es
                        ; a debug word naming what --gc-sections dropped: the tombstone, every bit
                        (((gone && string? <se && kind = 2) ? (le32 4294967295)
                            (ldarm be s (off0 + ro) (? (charm? ix && kind = 2) 0 (kind = 1105) <(glo " tl0") sv)
                                   (kind = 106 ? 108 kind) (base + ro) <sy (kind = 106 ? <(glo " tl0") tp)))
                         . (snip s pos (off0 + ro) . acc)))))
                 (: ; ld-mgot's mips kinds: S + A less _gp, or less the site (_gp_disp's lo four back)
                    mk (? (peep ob 'mach 0 != 8 || kind < 256) 0
                          (kind < 258) (ldres glo n0 n1 r0 r1 xt "_gp")
                          (kind = 258) (base + ro)
                          (kind = 259) (base + ro - 4)
                          0)
                    sa (ld-u64 (sv + ad - mk))
                    _ (kind = 256 && mk != 0 && !(-32768 <= s64 sa <= 32767) ? (scare 'link-mips-gp16 <sy))
                    row (ld-rk (peep ob 'mach 0) kind) k (row 1) w (elem k '(setu subu) ? (ld-ulen s (off0 + ro)) <row)
                    abs64? (k == 'abs)
                    abs32? (elem k '(abs32 u32 s32 u16 u8))
                    _ (ld-tlsok k tp sy glo)
                    ; GOTTPOFF's mov or add from the got, relaxed as ld does to the same op on an
                    ; immediate: the three bytes ahead of the field rewritten
                    gx (? (k == 'gottpoff)
                          (: o (off0 + ro) rx (s (o - 3)) op (s (o - 2)) md (s (o - 1))
                             (pos <= o - 3 && elem rx '(72 76) && (md & 199) = 5 && elem op '(139 3) ?
                              [(rx = 76 ? 73 72) (op = 139 ? 199 129) (192 | ((md >> 3) & 7))]
                              (scare 'link-tls-gottpoff <sy))))
                    ax (peep ld-a64tp k () @ f (two? f ? (ld-a64tls f s (off0 + ro) (s64 (ld-u64 (sa - tp))) <sy)))
                    ; a -shared import's address is its got slot's word: x64's lea of it a mov from
                    ; the slot (ld's relaxation run backward), a64's adrp the slot's page and the add
                    ; after it a load from the slot. the symbol's own address only: no offset rides
                    gs (charm? ix ? (peep relbox 'got 0 + 8 * (ix - 1)))
                    dx (? (charm? gs && k == 'pc32 && ad = -4)
                          (: o (off0 + ro) rx (s (o - 3)) op (s (o - 2)) md (s (o - 1))
                             (pos <= o - 3 && elem rx '(72 76) && op = 141 && (md & 199) = 5 ? [rx 139 md])))
                    da (? (charm? gs && k == 'addlo12 && ad = 0)
                          (: wd (rle32 s (off0 + ro)) lo ((gs + ad) & 4095)
                             ((wd & 4290772992) = 2432696320 && (lo & 7) = 0 ?
                                (le32 (4181721088 | ((lo >> 3) << 10) | (wd & 1023))))))
                    ; ..and a got load of one is from its slot; of a symbol the link defines, relaxed as
                    ; ld does: a mov from the slot a lea, a call through it an addr32 call, a jump
                    ; through it a jump a byte back and a nop. any other wants a got this link does not lay
                    gp (elem k '(gotpcrel gotpcrelx))
                    gv (? gp (: v (s64 (ld-u64 ((charm? gs ? (gs + ad) sa) - (base + ro))))
                                (fits32 v ? v (scare 'link-range <sy))))
                    wu (sy 1 = 2 && sy 3 = 0 && atom? (glo <sy))
                    ; x64's address of a weak undefined under a load bias: the lea or the got mov a
                    ; mov of the constant. a got slot held to zero, `cmpq $0`: a compare that answers as
                    ; the slot would, rsp with itself for a null, with 0 for an address. -> (bytes field)
                    wx (? (peep ob 'mach 0 = 62 && !(charm? gs) && pos <= off0 + ro - 2 && elem k '(pc32 gotpcrel gotpcrelx))
                          (: o (off0 + ro) op (s (o - 2)) md (s (o - 1)) x3 (pos <= o - 3) rx (x3 ? (s (o - 3)) 0)
                             im [199 (192 | ((md >> 3) & 7))] rw (72 | ((rx >> 2) & 1))
                             (? (k == 'gotpcrel)
                                 (? (x3 && ad = -5 && rx = 72 && op = 131 && md = 61 && ro + 5 <= sz && s (o + 4) = 0)
                                    (wu || !relbox && sv = 0 ? [[72 57 228] [15 31 68 0]] [[72 131 252] [0 15 31 64]]))
                                (!relbox || !wu || (md & 199) != 5) ()
                                (kind = 41) (? (op = 139) [im (le32 0)])
                                (x3 && elem rx '(72 76) && op = (k == 'pc32 ? 141 139) && (k == 'pc32 || ad = -4))
                                 [(rw . im) (le32 (ld-u32 (ad + 4)))])))
                    px (? (gp && !(charm? gs) && !(two? wx))
                          (: o (off0 + ro) op (s (o - 2)) md (s (o - 1)) ok (k == 'gotpcrelx && pos <= o - 2)
                             (? (ok && op = 139) [141 md]
                                (ok && op = 255 && md = 21) [103 232]
                                (ok && op = 255 && md = 37) [233 (byte (ld-u32 (gv + 1)))]
                                (scare 'link-got <sy))))
                    ; riscv's got auipc: of an import the slot's; else the symbol's own, its load by the
                    ; label an addi, and a weak undefined's a lui of zero, which no load bias moves
                    rg (rv && kind = 20)
                    _ (rg && ad != 0 ? (scare 'link-got <sy))
                    _ (rg && !(charm? gs) ? (pin his ['got (base + ro)] <sy))
                    lz (d \ le32 (ld-u32 (rle32 s (off0 + ro) & 3968 | 55 | ((d + 2048) & -4096))))
                    ; ..under a load bias a plain auipc's too, its lo the addend's, and a call pair's
                    ru (? !wu () rg (lz 0) !(rv && relbox) () (kind = 23) (lz ad)
                          (kind = 19) (lz ad + le32 (ld-u32 (rle32 s (off0 + ro + 4) & 1048575 | ((ad & 4095) << 20)))))
                    rl (? (rv && (kind = 24 || kind = 25) && string? (peep his ['got sv] ()))
                          (: wd (rle32 s (off0 + ro))
                             (kind = 24 && elem (wd & 28799) '(8195 12291) ? (le32 (wd & 4294938496 | 19)) (scare 'link-got (his ['got sv])))))
                    ; ..riscv's address pair, auipc and addi, an auipc and a load of the slot
                    ri (? (charm? gs && rv && kind = 19 && ad = 0 && !(ld-rvjump? s (off0 + ro + 4)))
                          (: a (rle32 s (off0 + ro)) b (rle32 s (off0 + ro + 4)) d (gs - (base + ro))
                             ((b & 1044607) = (((a >> 7 & 31) << 15) | 19) ?
                                (le32 (ld-u32 (a & 4095 | ((d + 2048) & -4096)))
                                 + le32 (ld-u32 (((d & 4095) << 20) | (b & 1019776) | 12291))))))
                    gk (two? dx || two? da || two? ri || charm? gs && (gp || rg || k == 'adrp21 && ad = 0))
                    ; the tombstone: every bit of the field, but -2 where -1 selects a base
                    tv ((w = 8 ? (ld-u64 -1) 4294967295) - (elem <se [".debug_ranges" ".debug_loc"] ? 1 0))
                    ; a pcrel lo reads its auipc's value: the target that lays it there
                    tg (? (gone && string? <se) tv gk (ld-u64 (gs + ad))
                          (rv && (kind = 24 || kind = 25))
                           (peep his sv () @ h (charm? h ? (h + base + ro - 4) (scare 'link-pcrel-lo <sy)))
                          sa)
                    ; a uleb128's SUB takes the SET's S+A, kept by its place
                    sg (k == 'subu ? (peep his (base + ro) () @ h (charm? h ? (h - tg) (scare 'link-unsorted (peep ob 'id 0)))) tg)
                    _ (k == 'setu ? (pin his (base + ro) tg) 0)
                    _ (rv && (kind = 23 || rg) ? (pin his (base + ro) (two? ru ? ad (s64 (ld-u64 (tg - (base + ro)))))) 0)
                    ; -pie: record each abs64 site for the startup relocator to add the base.
                    ; -shared: record (site import value) for the loader, an import's addend or
                    ; the link-time value; a weak undefined stays zero.
                    _ (? (relbox && abs64? && dyn = 1)
                          (wu ? 0 (pin relbox 0 ([(base + ro) ix (ix ? ad sa)] . relbox 0)))
                         (relbox && abs64?) (wu ? 0 (pin relbox 0 (base + ro . relbox 0)))
                         (charm? ix && !gk && nelem kind (relbox 'br)) (scare 'link-import-addr <sy)
                         ; ..riscv's pair kind is a call where a jalr ends it, or a tail's addi then a jump
                         ; through it (jalr, c.jr, c.jalr); else an address
                         (charm? ix && !gk && rv && kind = 19 && !(ld-rvjump? s (off0 + ro + 4))) (scare 'link-import-addr <sy))
                    ; an abs32 site cannot be slid by a 64-bit base
                    _ (relbox && abs32? ? (scare 'link-abs32-pie <sy))
                    ; ..nor a site in .rodata, which the startup cannot write: a -fno-pie object's
                    ; const that holds an address
                    _ (relbox && abs64? && se 4 = 'rodata ? (scare 'link-rodata-pie <sy))
                    _ (ro + w <= sz ? 0 (scare 'link-oob (peep ob 'id 0)))
                    bs (? (two? ax) ax
                          (two? da) da
                          (two? ri) ri
                          (two? ru) ru
                          (two? wx) (wx 1)
                          (k == 'tpoff) (le64 (ld-u64 (sa - tp)))
                          (k == 'dtpoff) (le64 (ld-u64 (sa - <(glo " tl0"))))
                          (k == 'dtpw) (le32 (ld-u32 (sa - <(glo " tl0"))))
                          (k == 'tpadd) ()          ; the add's, for relaxation: no field
                          (ld-tpfld k) (: v (s64 (ld-u64 (sa - tp)))
                                          (ld-fix be [w (ld-tpfld k)] (map (i \ s (off0 + ro + i)) ^4) v 0 @ r
                                             (two? r ? r (scare 'link-range <sy))))
                          (two? px && <px = 233) (snip (le32 (ld-u32 (gv + 1))) 1 4 + [144])
                          gp (le32 (ld-u32 gv))
                          ; GOTTPOFF's addend is the -4 of its rip-relative field, gone with the got
                          (elem k '(tpoff32 gottpoff))
                           (: v (s64 (ld-u64 ((k == 'gottpoff ? sv sa) - tp)))
                              (fits32 v ? 0 (scare 'link-range <sy),
                               le32 (ld-u32 v)))
                          (: r (ld-fix be row (? sub? <acc (two? rl) rl (map (i \ s (off0 + ro + i)) ^w)) sg (base + ro))
                             (two? r ? r (scare 'link-range [<sy (ld-hex (base + ro)) (ld-hex sg)]))))
                    g3 (? (two? gx) gx (two? dx) dx (two? wx) <wx px)
                    (? sub? (go pos >es (bs . >acc))
                       (go (off0 + ro + w) >es
                           (? (two? g3) (bs . g3 . snip s pos (off0 + ro - #g3) . acc)
                              (bs . snip s pos (off0 + ro) . acc))))))))
       (go off0 (ent (ob 'relas)) ()))

   ; emit one lane in layout order, zero-padding up to each base -> (end . pieces)
   (ldemit cx lane cur os acc)
    (? (#cx != 11) (scare 'link-cx #cx)          ; a short cx misses ldpatch's pattern: () in silence
       (atom? os) (cur . acc)
       (: ob <os
          (go c ac is)
           (atom? is ? (c . ac)
              (: se (peep (peep ob 'secs 0) <is ())
                 b (peep (peep ob 'base 0) <is 0)
                 pad (c < b ? [(ld-zeros (b - c))])
                 (go (b + se 2) (ac + pad + ldpatch ob <is b cx) >is)))
          r (go cur acc (peep (peep ob 'lanes 0) lane ()))
          (ldemit cx lane <r >os >r)))

   ; the executable's symbol table: every defined symbol across the set, locals first (sh_info
   ; names the first global), then the globals that won. st_size rides through from the object.
   ; lanesx maps a lane to its section index in the image, a named lane by its home. mksym/esz
   ; are the class's entry writer and stride. -> (bytes strs nlocal)
   (ldstab objs glo lanesx mksym esz) (ld-stab (ldsyrows objs glo lanesx) mksym esz)
   ; the symbols a link keeps, locals first: (name bind type shndx addr size) each
   (ldsyrows objs glo lanesx)
    (: (lx se) (o-has? lanesx (se 0) ? (peep lanesx (se 0) 0)
                  (peep lanesx (se 4) 0))
       (one ob acc)
        (: bs (peep ob 'base 0) secs (peep ob 'secs 0) syms (peep ob 'syms 0)
           (go i a)
            (peep ob 'nsym 0 <= i ? a
               (: sy (syms i)
                  nm <sy bind (sy 1) typ (sy 2) shx (sy 3)
                  se (secs shx)
                  ad (peep bs shx 0 + sy 4)
                  won (glo nm @ r (two? r ? (ad = <r) 0))
                  (go (i + 1)
                      (? (atom? se || 0 = #nm ||
                          !(elem typ '(0 1 2)) || !(elem bind '(0 1 2)))
                          a                             ; undefined, unnamed, a file/section marker, or dropped
                         ; a weak def a strong one replaced keeps its laid bytes covered, as a local ".lost"
                         (0 < bind && !won) ([(nm + ".lost") 0 typ (lx se) ad (sy 5)] . a)
                         ([nm bind typ (lx se) ad (sy 5)] . a)))))
           (go 1 acc))
       all (foldl (\ a ob (one ob a)) () objs)
       (filter (e \ <>e = 0) all + filter (e \ 0 < <>e) all))
   ; the rows as .symtab and .strtab bytes, and the first global's index
   (ld-stab ord mksym esz)
    (: locs (filter (e \ <>e = 0) ord)
       str (o-strtab (map cap ord))
       ; the NULL entry counts as a local
       [(ld-zeros esz + catall (o-mapi (\ i e (mksym (<>str i) (e 1) (e 2)
                                                        (e 3) (e 4) (e 5)))
                                         ord))
        <str (1 + tally locs)])

   ; the abs64 relocations across the set: the -pie table's entry count. a weak undefined's
   ; word stays zero wherever the image lands, so it has no entry
   (ld-nabs objs imps)
    (: defs {}
       _ (each imps (n \ pin defs n 1))
       _ (each objs (ob \ each ^(peep ob 'nsym 0) (i \ peep (ob 'syms) i () @ sy (two? sy && 0 < sy 3 && elem (sy 1) '(1 2) && pin defs <sy 1))))
       (null? ob e) (peep (ob 'syms) (e 2) () @ sy (two? sy && sy 1 = 2 && sy 3 = 0 && !(defs <sy)))
       (foldl (\ a ob (: t (peep ld-rtab (peep ob 'mach 0) {})
                         (foldl (\ a2 tr (foldl (\ a3 e (peep t (e 1) () @ r (two? r && (r 1 == 'abs || r 1 == 'w32) && !(null? ob e) ? (a3 + 1) a3))) a2 >tr))
                                a (ob 'relas))))
          0 objs))

   ; -- .comment, the producer record: NUL-separated strings, the inputs' deduped ahead of
   ; `prod`. a blob need not end in NUL, so the split is bounded.
   (ld-cmsplit s)
    (: n #s
       (go i j acc) (? (n <= j) (rev (j <= i ? acc (snip s i j . acc)))
                       (s j = 0) (go (j + 1) (j + 1) (j <= i ? acc (snip s i j . acc)))
                       (go i (j + 1) acc))
       (go 0 0 ()))
   (ld-comment objs prod)
    (: (add acc t) (elem t acc ? acc (acc + [t]))
       ins (foldl (\ a ob (a + ld-cmsplit (peep ob 'comment ""))) () objs)
       (catall (map (t \ o-strbytes t + '(0)) (foldl add () (ins + [prod])))))

   ; link ((id bytes)..) into an executable's piece list for ld-write. three segments, r-x
   ; code, r literals, rw data, plus one for .image.
   ; pie: et_dyn at base 0, every abs64 site in a table bracketed by __start_/__stop_love_rela
   ; for moonlibc's startup to add the load base.
   ; org: () for the default base (pie 0 / elf-base), or a number: a bare-metal image there,
   ; in one segment.
   ; prod: the .comment producer string, without the vcs suffix, which would make a fixpoint's
   ; two compilers differ. readme: text in an unmapped `.love.README`, "" for none.
   ;; --- glob: * ? [set] [!set] [^set], over a whole name
   (ld-glob p s)
    (: np #p ns #s
       (cls j c)                                  ; [..] at j -> (matched? . index past "]")
        (: neg (j < np && (p j = 33 || p j = 94))
           (go k hit) (? (k >= np) (scare 'link-glob p)
                         (p k = 93 && k > (? neg (j + 1) j)) [hit (k + 1)]
                         (k + 2 < np && p (k + 1) = 45 && p (k + 2) != 93)
                          (go (k + 3) (hit || (p k <= c && c <= p (k + 2))))
                         (go (k + 1) (hit || p k = c)))
           r (go (? neg (j + 1) j) 0)
           [(? neg !(<r) <r) <>r])
       (m i j)
        (? (i >= np) (j >= ns)
           (p i = 42) (m (i + 1) j || (j < ns && m i (j + 1)))
           (j >= ns) 0
           (p i = 63) (m (i + 1) (j + 1))
           (p i = 91) (: r (cls (i + 1) (s j)) (<r && m <>r (j + 1)))
           (p i = s j && m (i + 1) (j + 1)))
       (m 0 0))

   ;; --- placement: each input section to the first SECTIONS input description whose pattern
   ;     names it (the file patterns here are all *), ordered as lld orders one description:
   ;     unsorted matches by input position, a SORT pattern's by its key. the synthetic
   ;     sections come after every object's, as lld appends them.
   ld-skip '(0 2 3 4 9 17 1879002115)             ; null symtab strtab rela rel group addrsig
   (ld-debug? nm) (starts? nm ".debug" || starts? nm ".zdebug")
   ; ldlink's debug sections, past the image: each name once in first-seen order, its pieces in
   ; object order on their alignment, patched as a lane is but with no -pie table, since no loader
   ; reads them. cx as ldpatch takes it -> ((name flags size pieces)..)
   (ld-dbg objs cx)
    (: (ixs ob) (sort (keys (ob 'dsecs)))
       nms (uniq (catmap (ob \ map (i \ <(ob 'dsecs i)) (ixs ob)) objs))
       (lay nm) (foldl (\ c ob (foldl (\ c2 i (: se (ob 'dsecs i)
                                               (<se = nm ? (: a (ld-align (max 1 (se 3)) c2) (pin (ob 'dbase) i a, a + se 2)) c2)))
                                        c (ixs ob)))
                       0 objs)
       ends (map lay nms)
       cxd (take 5 cx + [()] + drop 6 cx)
       ; the object as ldpatch reads it: its debug sections beside its lanes, their relas alone
       (view ob) (: v {} ss {} bs {}
                    _ (map (k \ pin v k (ob k)) (keys ob))
                    _ (map (k \ pin ss k (ob 'secs k)) (keys (ob 'secs)), map (k \ pin ss k (ob 'dsecs k)) (ixs ob))
                    _ (map (k \ pin bs k (ob 'base k)) (keys (ob 'base)), map (k \ pin bs k (ob 'dbase k)) (ixs ob))
                    (pins v 'secs ss 'base bs 'relas (ob 'drelas)))
       vs (map view objs)
       (pieces nm) (foldl (\ acc v (foldl (\ a2 i (: se (v 'secs i) b (v 'base i)
                                                   (<se = nm ? (@ a2 [c ps] [(b + se 2) (ps + (c < b ? [(ld-zeros (b - c))]) + ldpatch v i b cxd)]) a2)))
                                           acc (ixs v)))
                          [0 ()] vs @ r (r 1))
       (flags nm) (catmap (ob \ filter (se \ <se = nm) (map (ob 'dsecs) (ixs ob))) objs @ l (<l 4))
       (o-mapi (\ k nm [nm (flags nm) (ends k) (pieces nm)]) nms))
   (ld-zip l) (: (go l i acc) (? (atom? l) (rev acc) (go >l (i + 1) ([i <l] . acc))) (go l 0 ()))
   ; SECTIONS' output sections -> [tablet ..], each with 'pos
   (ld-outs cmds)
    (: secs (foldl (\ a c (? (<c = 'sections) <>c a)) () cmds)
       os (map (i \ <>i) (filter (i \ <i = 'osec) secs))
       _ (foldl (\ i t (pin t 'pos i, i + 1)) 0 os)
       os)
   ; -> [[d osec desc] ..] in script order, d numbering every description
   (ld-descs os)
    (: (go l d acc)
        (? (atom? l) (rev acc)
           (: t <l
              ins (filter (b \ <b = 'in) (t 'body))
              (go >l (d + #ins) (rev (map (p \ [(d + <p) t <>p]) (ld-zip ins)) + acc))))
       (go os 0 ()))
   ; -> a fn: name -> [d pi], the first description and its first pattern naming it, else ()
   (ld-matcher descs)
    (: memo {}
       (hit pats nm i) (? (atom? pats) -1 (ld-glob (<pats 1) nm) i (hit >pats nm (i + 1)))
       (find l nm) (? (atom? l) ()
                      (: dd <l h (hit (dd 2 3) nm 0)
                         (? (h >= 0) [<dd h] (find >l nm))))
       (nm \ (: m (peep memo nm 0)
                (? (m = 0) (: r (find descs nm) _ (pin memo nm r) r) m))))
   ; one description's entries [(pos e pi) ..] -> its e's in lld's order
   (ld-order es pats)
    (: (bypos l) (map (x \ x 1) (sort l))
       (keyed k x) (? (k = 'SORT_BY_ALIGNMENT) [(0 - (x 1 4)) <x x]
                      (elem k '(SORT SORT_BY_NAME)) [(x 1 5) <x x]
                      (scare 'link-sort k))
       (go ps i pend acc)
        (? (atom? ps) (acc + bypos pend)
           (: ms (filter (x \ x 2 = i) es) k <(<ps)
              (? (k = 'none || k = 'SORT_NONE) (go >ps (i + 1) (pend + ms) acc)
                 (go >ps (i + 1) () (acc + bypos pend + map (y \ y 2 1) (sort (map (keyed k) ms)))))))
       (go pats 0 () ()))
   ; objects, script, synthetic sections [(name size align type flags) ..] -> [outs orphans], an orphan
   ; [oi name si] or ('synth name), under erel a .rela too, which no pattern takes: each
   ; output section tablet gains 'steps, its body with every description expanded to its
   ; ('isec oi si size align name) and ('synth name size align name type flags) in order
   (ld-place objs cmds synth strip erel)
    (: os (ld-outs cmds)
       descs (ld-descs os)
       mt (ld-matcher descs)
       bk {}
       orph {'l ()}
       (put d e) (pin bk d (e . peep bk d ()))
       (scan oi ob)
        (each >^(ob 'shnum)
           (si \ (: r (ob 'sec si) ty (r 1) fl (r 2) nm <r
                    (? (erel && elem ty '(4 9)) (pin orph 'l ([oi nm si] . orph 'l))
                       (elem ty ld-skip || 0 < (fl & 2147483648) || peep (peep ob 'drops {}) si 0) 0
                       (strip && 0 = (fl & 2) && ld-debug? nm) 0
                       (: m (mt nm)
                          (? (two? m) (put <m [(oi * 65536 + si) ['isec oi si (r 4) (r 5) nm] <>m])
                             (pin orph 'l ([oi nm si] . orph 'l))))))))
       _ (foldl (\ oi ob (scan oi ob, oi + 1)) 0 objs)
       _ (foldl (\ k s (: m (mt <s)
                          _ (? (two? m) (put <m [k ['synth <s (s 1) (s 2) <s (s 3) (s 4)] <>m])
                               (pin orph 'l (['synth <s] . orph 'l)))
                          (k + 1)))
                4294967296 synth)
       dmap (: t {} _ (each descs (dd \ pin t (dd 2) dd)) t)
       (expand b) (: dd (dmap b) (ld-order (rev (bk <dd)) (b 3)))
       _ (each os
            (t \ (pin t 'isds (map expand (filter (b \ <b = 'in) (t 'body))),
                  pin t 'steps
                   (foldr (\ b acc (? (<b = 'in) (expand b + acc) (b . acc))) () (t 'body)))))
       [os (rev (orph 'l))])

   ;; --- 64-bit words. & is wrong on a bignum >= 2^63, so the bit ops go by 32-bit halves
   ld-m64 18446744073709551616
   ld-m32 4294967296
   (ld-w v) (: r (v % ld-m64) (? (r < 0) (r + ld-m64) r))
   (ld-bits f a b) (: x (ld-w a) y (ld-w b)
                     (f (x // ld-m32) (y // ld-m32) * ld-m32 + f (x % ld-m32) (y % ld-m32)))
   (ld-and a b) (ld-bits (&) a b)
   (ld-or a b) (ld-bits (|) a b)
   (ld-xor a b) (ld-bits (^) a b)
   (ld-not a) (ld-m64 - 1 - ld-w a)
   (ld-al v a) (? (a < 2) v (: r (v % a) (? (r = 0) v (v + a - r))))   ; align up

   ;; --- the script's expressions, over a layout env:
   ;     'dot, 'sv script symbols, 'osv output sections by name -> [addr size lma align],
   ;     'gv a fn nom -> an object symbol's value or ()
   (ld-sym env nom)
    (: v (peep (env 'sv) nom ())
       (? (whole? v) v
          (: g ((env 'gv) nom) (? (whole? g) g (pin env 'undef 1, 0)))))
   (ld-osv env nm k) (: r (peep (env 'osv) nm ()) (? (two? r) (r k) (pin env 'undef 1, 0)))
   (ld-ev env e)
    (? (whole? e) (ld-w e)
       (string? e) (? (e = ".") (env 'dot)
                      (e = "SIZEOF_HEADERS") (: h (env 'hdrs) (? (whole? h) h (scare 'link-headers e)))
                      (ld-sym env e))
       (: o <e (a u) (ld-ev env (e 1)) (b u) (ld-ev env (e 2))
          (? (o = '+) (ld-w (a 0 + b 0)) (o = '-) (ld-w (a 0 - b 0)) (o = '*) (ld-w (a 0 * b 0))
             (o = '/) (? (b 0 = 0) (scare 'link-div e) (a 0 // b 0))
             (o = '%) (? (b 0 = 0) (scare 'link-div e) (a 0 % b 0))
             (o = '<<) (ld-w (a 0 * 2 ** b 0)) (o = '>>) (a 0 // 2 ** b 0)
             (o = '&) (ld-and (a 0) (b 0)) (o = '|) (ld-or (a 0) (b 0)) (o = '^) (ld-xor (a 0) (b 0))
             (o = '==) (? (a 0 = b 0) 1 0) (o = '!=) (? (a 0 = b 0) 0 1)
             (o = '<) (? (a 0 < b 0) 1 0) (o = '<=) (? (a 0 <= b 0) 1 0)
             (o = '>) (? (a 0 > b 0) 1 0) (o = '>=) (? (a 0 >= b 0) 1 0)
             (o = '&&) (? (a 0 != 0 && b 0 != 0) 1 0) (o = '||) (? (a 0 != 0 || b 0 != 0) 1 0)
             (o = 'neg) (ld-w (0 - a 0)) (o = 'not) (? (a 0 = 0) 1 0) (o = 'cpl) (ld-not (a 0))
             (o = '?) (? (a 0 != 0) (b 0) (ld-ev env (e 3)))
             (o = 'call) (ld-call env (e 1) (e 2))
             (scare 'link-op o))))
   (ld-call env f as)
    (: (x i) (ld-ev env (as i)) nm as
       (? (f = "ALIGN") (? (#as = 1) (ld-al (env 'dot) (x 0)) (ld-al (x 0) (x 1)))
          (f = "ABSOLUTE") (x 0)
          (f = "ADDR") (ld-osv env (nm 0) 0)
          (f = "SIZEOF") (ld-osv env (nm 0) 1)
          (f = "LOADADDR") (ld-osv env (nm 0) 2)
          (f = "ALIGNOF") (ld-osv env (nm 0) 3)
          (f = "DEFINED") (? (whole? (peep (env 'sv) (nm 0) ()) || whole? ((env 'gv) (nm 0))) 1 0)
          (f = "MAX") (? (x 0 > x 1) (x 0) (x 1))
          (f = "MIN") (? (x 0 < x 1) (x 0) (x 1))
          (f = "SEGMENT_START") (x 1)
          (f = "CONSTANT") (? (nm 0 = "MAXPAGESIZE") 65536 (nm 0 = "COMMONPAGESIZE") 4096 (scare 'link-constant (nm 0)))
          (scare 'link-call f)))
   ; the section names an expression reads by ADDR or LOADADDR, which keep one though empty
   (ld-named e acc)
    (? (atom? e) acc
       (<e = 'call && elem (e 1) '("ADDR" "LOADADDR")) ((e 2 0) . acc)
       (foldl (\ a x (ld-named x a)) acc >e))
   ; SECTIONS inline; f folded over every command, an output section as ('hdr t) then its body
   (ld-flat cmds) (foldr (\ c acc (? (<c = 'sections) (<>c + acc) (c . acc))) () cmds)
   (ld-walk f l acc) (foldl (\ a c (? (<c = 'osec) (: t <>c (ld-walk f (t 'body) (f ['hdr t] a))) (f c a))) acc l)
   ; the symbol names an expression reads, onto acc
   (ld-reads e acc)
    (? (string? e) (? (e = "." || e = "SIZEOF_HEADERS") acc (e . acc))
       (atom? e) acc
       (<e = 'call) (? (elem (e 1) '("ADDR" "SIZEOF" "LOADADDR" "ALIGNOF" "DEFINED" "CONSTANT" "SEGMENT_START")) acc
                       (foldl (\ a x (ld-reads x a)) acc (e 2)))
       (foldl (\ a x (ld-reads x a)) acc >e))
   ; the names a command reads, a PROVIDE's aside
   (ld-creads c a) (? (<c = 'set) (ld-reads (c 3) a) (<c = 'assert) (ld-reads (c 1) a) (<c = 'data) (ld-reads (c 2) a)
                      (<c = 'hdr) (: t (c 1) (ld-reads (t 'align) (ld-reads (t 'lma) (ld-reads (t 'addr) a))))
                      a)
   ; the PROVIDEs the link takes -> name -> 1: a name no object defines, which one leaves
   ; undefined, the script reads outside a PROVIDE, or a taken PROVIDE reads
   (ld-taken cx cmds)
    (: und (cx 'und) glob (cx 'glob) flat (ld-flat cmds)
       ref (: t {} _ (each (ld-walk ld-creads flat ()) (n \ pin t n 1)) t)
       ps (ld-walk (\ c a (? (<c = 'provide) (c . a) a)) flat ())
       tk {}
       (want? nm) (!(peep tk nm 0) && !(two? (glob nm)) && (peep und nm 0 > 0 || peep ref nm 0))
       (go u)
        (: n (foldl (\ k c (? (want? (c 1))
                              (: _ (pin tk (c 1) 1) _ (each (ld-reads (c 2) ()) (x \ pin ref x 1)) (k + 1))
                              k))
                    0 ps)
           (? (n > 0) (go 0) tk))
       (go 0))

   ; a script assignment's op applied to the old value a and the expression's b
   (ld-aop op a b) (? (op = '=) b (op = '+=) (ld-w (a + b)) (op = '-=) (ld-w (a - b))
                      (op = '*=) (ld-w (a * b)) (op = '/=) (a // b)
                      (op = '<<=) (ld-w (a * 2 ** b)) (op = '>>=) (a // 2 ** b)
                      (op = '&=) (ld-and a b) (op = '|=) (ld-or a b) (scare 'link-assign op))

   ;; --- layout: the script's commands in order, SECTIONS inline, in passes until every
   ;     address holds still; the ASSERTs are checked on the last. synth [(name size align
   ;     type flags [entsize ghost]) ..], a ghost lending its flags and align but keeping no
   ;     section, as lld's empty .got and .plt do. answers the env: 'sv 'osv 'isa isec key ->
   ;     address, 'msa merge id -> address; each output section tablet gains 'dead, or 'va
   ;     'sz 'la 'al 'flags 'stype
   (ld-lay cx cmds mx synth)
    (: ot (: t {} _ (foldl (\ i ob (pin t i ob, i + 1)) 0 (cx 'objs)) t)
       glob (cx 'glob) und (cx 'und) ms (mx 'ms) im (mx 'im)
       sy (: t {} _ (each synth (s \ pin t <s s)) t)
       flat (ld-flat cmds)
       tk (ld-taken cx cmds)
       phr (foldl (\ a c (? (<c = 'phdrs) <>c a)) () cmds)
       named (foldl (\ a c (? (<c = 'osec)
                              (: t <>c (ld-named [(t 'addr) (t 'lma) (t 'align) (t 'body)] a))
                              (ld-named c a)))
                    () flat)
       (mflags x) (? (<x = 'isec) (ot (x 1) 'sec (x 2) 2) (<x = 'synth) (sy (x 1) 4)
                     (<x = 'msec) (ms (x 1) 'flags) -1)
       (mtype x) (? (<x = 'isec) (ot (x 1) 'sec (x 2) 1) (<x = 'synth) (sy (x 1) 3) (ms (x 1) 'type))
       (malign x) (? (<x = 'isec) (x 4) (<x = 'synth) (x 3) (ms (x 1) 'align))
       (ments x) (? (<x = 'isec) (ot (x 1) 'sec (x 2) 6)
                    (<x = 'synth) (: s (sy (x 1)) y (s 3) (? (whole? (s 5)) (s 5) (y = 4) 24 (y = 19) 8 0))
                    (ms (x 1) 'entsize))
       (ghost? x) (<x = 'synth && sy (x 1) 6 = 1)
       (held? b) ((<b = 'set && b 1 != ".") || <b = 'data)
       osof {} mof {}                                 ; isec key, merge id -> output section
       ; a section with no inputs keeps the one before's alloc and write, never its exec
       _ (foldl (\ pf c
                  (? (<c != 'osec) pf
                     (: t <>c mem (filter (x \ mflags x >= 0) (t 'steps))
                        (? (t 'name = "/DISCARD/"
                            || (all ghost? mem && nelem (t 'name) named && !(any held? (t 'body))))
                           (pin t 'dead 1, pf)
                           (: fl (? (atom? mem) (pf & 3) (foldl (\ a x (a | mflags x)) 0 mem))
                              ty (: ts (map mtype mem) nb (filter (y \ y != 8) ts)
                                    (? (atom? ts) 1 (atom? nb) 8 <nb))
                              _ (pin t 'flags fl, pin t 'stype ty,
                                 pin t 'malign (foldl (\ a x (max a (malign x))) 1 mem),
                                 pin t 'entsize (? (atom? mem) 0
                                                   (: e (ments <mem) (? (all (x \ ments x = e) mem) e 0))))
                              _ (each mem (x \ (? (<x = 'isec) (pin osof (x 1 * 65536 + x 2) (t 'name))
                                                  (<x = 'msec) (pin mof (x 1) (t 'name)) 0)))
                              fl)))))
                0 flat)
       env {'dot 0 'sv {} 'osv {} 'isa {} 'msa {} 'undef 0 'osof osof 'mof mof 'ssec {} 'stype {} 'cur ()
            'hdrs (? (two? phr) (? (peep cx 'w32 0) (52 + 32 * (#phr + peep cx 'exidx 0)) (64 + 56 * #phr)) ())}
       isa (env 'isa) msa (env 'msa) sv (env 'sv) ssec (env 'ssec) stype (env 'stype)
       ; the address of byte off of input section si of object oi, or () if not laid
       (at oi si off)
        (: k (oi * 65536 + si) a (isa k)
           (? (whole? a) (a + off)
              (: m (im k)
                 (? (two? m)
                    (: st (m 1)
                       (go lo hi) (? (hi - lo < 2) lo (: c ((lo + hi) // 2) (? (st c > off) (go lo c) (go c hi))))
                       i (go 0 #st)
                       (? (#st = 0) (msa <m + off) (msa <m + m 2 i + off - st i)))
                    ()))))
       (gv nom)
        (: g (glob nom)
           (? (atom? g) ()
              (: r (ot <g 'syms (g 1)) sh (r 3)
                 (? (sh = 65521) (r 4) (at <g sh (r 4))))))
       _ (pin env 'gv gv, pin env 'at at)
       ; the output section a value is relative to, () when absolute, as lld carries it:
       ; + and & | keep the relative side, a difference of two relatives is absolute,
       ; ALIGN(x, a) keeps x's, ADDR names its section, and . is the last section's
       (osec-of oi sh) (? (sh = 65521 || sh = 0) () (: k (oi * 65536 + sh) n (osof k)
                                                     (? (string? n) n
                                                        (: m (im k) (? (two? m) (mof <m) ())))))
       (symsec nom)
        (? (whole? (sv nom)) (: q (ssec nom) (? (rel? q) q ()))
           (: g (glob nom) (? (two? g) (osec-of <g (ot <g 'syms (g 1) 3)) ())))
       ; the aether: before any output section, where lld counts . relative to the first
       (rel? x) (string? x || x = 'aether)
       (secof e)
        (? (whole? e) ()
           (string? e) (? (e = ".") (? (string? (env 'cur)) (env 'cur) 'aether) (symsec e))
           (: o <e (a u) (secof (e 1)) (b u) (secof (e 2))
              (? (o = '+ || o = '& || o = '|) (: x (a 0) (? (rel? x) x (b 0)))
                 (o = '-) (: x (a 0) (? (rel? x && !(rel? (b 0))) x ()))
                 (o = '?) (? (ld-ev env (e 1) != 0) (b 0) (secof (e 3)))
                 (o = 'call) (? (e 1 = "ALIGN" && #(e 2) = 2) (secof (e 2 0))
                                (e 1 = "ADDR") (e 2 0)
                                ())
                 ())))
       ; a symbol assigned a symbol takes its type
       (typeof e) (? (!(string? e) || e = ".") 0
                     (whole? (sv e)) (peep stype e 0)
                     (: g (glob e) (? (two? g) (ot <g 'syms (g 1) 2) 0)))
       (setsym nm v e) (: _ (pin sv nm v, pin ssec nm (secof e)) (pin stype nm (typeof e)))
       (ev e) (ld-ev env e)
       (dot u) (env 'dot)
       (setdot v) (pin env 'dot v)
       (cmd final c)
        (: k <c
           (? (k = 'set) (: nm (c 1) v (ev (c 3))
                            (? (nm = ".") (setdot (ld-aop (c 2) (dot 0) v))
                               (setsym nm (ld-aop (c 2) (peep sv nm 0) v) (c 3))))
              (k = 'provide) (? (peep tk (c 1) 0) (setsym (c 1) (ev (c 2)) (c 2)) 0)
              (k = 'assert) (? (final && ev (c 1) = 0) (scare 'link-assert (c 2)) 0)
              (k = 'data) (setdot (dot 0 + c 1))
              (k = 'osec) (? (peep <>c 'dead 0) 0 (lay final <>c))
              0))
       (step final x)
        (: k <x
           (? (k = 'isec) (: a (ld-al (dot 0) (x 4)) _ (pin isa (x 1 * 65536 + x 2) a) (setdot (a + x 3)))
              (k = 'synth) (? (ghost? x) 0 (: a (ld-al (dot 0) (x 3)) _ (pin isa (x 1) a) (setdot (a + sy (x 1) 1))))
              (k = 'msec) (: m (ms (x 1)) a (ld-al (dot 0) (m 'align)) _ (pin msa (x 1) a)
                             (setdot (a + m 'size)))
              (cmd final x)))
       (lay final t)
        (: alloc (0 < (t 'flags & 2)) saved (dot 0)
           _ (pin env 'cur (t 'name))
           ; an address given is taken as it stands, its alignment ignored, as lld takes it
           at? (two? (t 'addr) || whole? (t 'addr) || string? (t 'addr))
           _ (setdot (? at? (ev (t 'addr)) alloc (dot 0) 0))
           al (max (t 'malign) (? (atom? (t 'align)) (? (whole? (t 'align)) (t 'align) 1) (ev (t 'align))))
           a (? at? (dot 0) (ld-al (dot 0) al))
           _ (setdot a)
           lma (? (atom? (t 'lma)) a (ev (t 'lma)))
           _ (pin (env 'osv) (t 'name) [a 0 lma al])
           _ (each (t 'steps) (step final))
           z (dot 0 - a)
           _ (pin t 'va a, pin t 'sz z, pin t 'la lma, pin t 'al al)
           _ (pin (env 'osv) (t 'name) [a z lma al])
           (? alloc 0 (setdot saved)))
       (snap u) (map (c \ (? (<c = 'osec && !(peep <>c 'dead 0)) [(<>c 'va) (<>c 'sz)] 0)) flat)
       (pass final) (: _ (setdot 0, pin env 'undef 0, pin env 'cur ()) _ (each flat (cmd final)) (snap 0))
       (go n prev)
        (: s (pass 0)
           (? (s = prev) (pass 1, env)
              (n > 12) (scare 'link-unsettled n)
              (go (n + 1) s)))
       ; a pass that read nothing before it was set is where the passes would settle
       asserts (ld-walk (\ c a (? (<c = 'assert) (c . a) a)) flat ())
       (? (atom? asserts && (: _ (pass 1) (env 'undef = 0))) env (go 0 ())))

   ; the static image's default script, link.l's layout said as one: each lane an output
   ; section at the address reached, so none is lifted to its widest input; a cut lifts the
   ; address a page, the file offset running on. read once; a link sets the __ld_ words
   ld-dtmpl (lds-read """
     SECTIONS {
     . = __ld_start;
     .text . : { *(.literal .text .literal.* .text.*) }
     __t1 = .;
     . = ALIGN(__ld_cut) + (. & (__ld_cut - 1));
     __o0 = .;
     .rodata . : { *(.rodata .rodata.*) }
     __o1 = .;
     . = ALIGN(__ld_cut) + (. & (__ld_cut - 1));
     __d0 = .;
     .data . : { *(.data .data.*) }
     . = ALIGN(16);
     __n0 = .;
     .love.nifs . : { *(love_nifs) }
     __end = .;
     . = ALIGN(__ld_tal);
     __tl0 = .;
     .tdata . : { *(.tdata .tdata.*) }
     .tbss . : { *(.tbss .tbss.*) }
     __tl1 = .;
     . = ALIGN(__ld_ra);
     __r0 = .;
     . = . + __ld_rsz;
     . = ALIGN(16);
     __dend = .;
     .bss . : { *(.bss .bss.*) }
     __bend = .;
     . = ALIGN(__ld_pg) + ((__dend - __ld_base + __ld_ia - 1) & (__ld_pg - __ld_ia));
     __ia = .;
     .love.image . : { *(.love.image) }
     __ie = .;
     }
     """)
   ; -> the commands for one link: its words, then a template's output sections afresh,
   ; each lane's named lanes inside it after it, first-seen
   ld-dhome {".text" 'text ".rodata" 'rodata ".data" 'data ".bss" 'bss}
   (ld-tscript objs words tmpl)
    (: (osec t) (: n {} _ (each (keys t) (k \ pin n k (t k)))
                   h (peep ld-dhome (t 'name) 0)
                   _ (? (h != 0) (pin n 'body (t 'body + map (l \ ['in 0 "*" [['none (show l)]]]) (ld-nlanes objs h))) 0)
                   n)
       (item c) (<c = 'osec ? ['osec (osec <>c)] c)
       (map (p \ ['set <p '= <>p]) words
        + map (c \ (<c = 'sections ? ['sections (map item <>c)] c)) tmpl))
   (ld-dscript objs base hdrsz pg wx? pie nrel tal)
    (ld-tscript objs [["__ld_start" (base + hdrsz)] ["__ld_cut" (wx? ? pg 1)] ["__ld_tal" tal]
                      ["__ld_ra" (pie ? 16 1)] ["__ld_rsz" (8 * nrel)] ["__ld_pg" pg] ["__ld_base" base]
                      ["__ld_ia" (ld-imgal pg)]]
       ld-dtmpl)
   ; lay the set by a script: each placed section's address pinned in its object's 'base,
   ; each in the output section `want` names for it, or a scare -> the script's symbols
   ld-lanesec {'text ".text" 'rodata ".rodata" 'data ".data" 'nifs ".love.nifs" 'tdata ".tdata"
               'tbss ".tbss" 'bss ".bss" 'image ".love.image"}
   (ld-homesec se) (ld-lanesec (se 4))
   (ld-kernsec se) (peep ld-lanesec (se 4) () || peep {'note ".note.pvh" 'boot ".boot"} (se 4) ())

   ; the bare-metal kernel's default script: the PVH note in the header page, then boot, text,
   ; rodata and data each on its own page, nifs, image and bss running on from data
   ld-ktmpl (lds-read """
     SECTIONS {
     . = __ld_vbase;
     .note.pvh . : { *(.note.pvh) }
     . = ALIGN(4096);
     __b0 = .;
     .boot . : { *(.boot .boot.text) }
     __b1 = .;
     . = ALIGN(4096);
     __t0 = .;
     .text . : { *(.text .text.*) }
     __t1 = .;
     . = ALIGN(4096);
     __o0 = .;
     .rodata . : { *(.rodata .rodata.*) }
     __o1 = .;
     . = ALIGN(4096);
     __d0 = .;
     .data . : { *(.data .data.*) }
     . = ALIGN(16);
     __n0 = .;
     .love.nifs . : { *(love_nifs) }
     __n1 = .;
     .love.image . : { *(.love.image) }
     __i1 = .;
     .bss . : { *(.bss .bss.*) }
     __kend = .;
     }
     """)
   (ld-script objs cmds want)
    (: _ (ld-place objs cmds () 0 0)
       env (ld-lay {'objs objs 'glob {} 'und {}} cmds {'ms {} 'im {}} ())
       isa (env 'isa) osof (env 'osof)
       _ (foldl (\ oi ob
                  (: secs (ob 'secs) bs (ob 'base)
                     _ (each (keys secs)
                          (i \ (: se (secs i) k (oi * 65536 + i) w (want se)
                                  (? (!(string? w)) 0
                                     (peep osof k () = w) (pin bs i (isa k))
                                     (scare 'link-script-lane [(ob 'id) (ob 'sec i 0)])))))
                     (oi + 1)))
                0 objs)
       (env 'sv))
   ; mips abicalls objects linked static, as GNU ld lays them: a got of one word for each symbol
   ; a GOT16 or CALL16 names, after a reserved word that _gp starts (every entry gp-relative); a
   ; local's GOT16, its lw of a page, turned to a lui of the high half the LO16 after it ends;
   ; _gp_disp's pair gp less its own address; GPREL16 and GPREL32 against _gp; a JALR hint
   ; dropped. kinds past a byte are this link's: 256 gp16, 257 gp32, 258 and 259 _gp_disp's hi
   ; and lo, 260 the lui. a jal from outside pic into a pic function wants gnu's la25 stub, and
   ; refuses. no such kind anywhere and the objects pass untouched
   (ld-mgot objs mach)
    (: (sy ob i) (peep (peep ob 'syms 0) i ())
       (glob? ob i) (elem (sy ob i 1) '(1 2))
       (gotk? ob e) (e 1 = 11 || e 1 = 9 && glob? ob (e 2))
       (walk f) (each objs (ob \ each (peep ob 'relas ()) (p \ each >p (f ob))))
       (names f) (: t {} (f (ob \ e \ gotk? ob e ? (pin t <(sy ob (e 2)) 1)), sort (keys t)))
       gn (names walk)
       need (: t {} (walk (ob \ e \ elem (e 1) '(7 9 11 12) || elem <(sy ob (e 2)) '("_gp_disp" "__gnu_local_gp") ? (pin t 0 1)), t 0 = 1))
       ; the globals a pic object defines, whose gp wants $t9: a jal from outside pic may not reach one
       cp (: t {} (each objs (ob \ peep ob 'pic 0 ? (each ^(peep ob 'nsym 0) (i \ sy ob i 3 != 0 && glob? ob i ? (pin t <(sy ob i) 1)))), t))
       _ (walk (ob \ e \ !(peep ob 'pic 0) && e 1 = 4 && glob? ob (e 2) && cp <(sy ob (e 2)) ? (scare 'link-mips-la25 <(sy ob (e 2)))))
       (fix ob)
        (: n (peep ob 'nsym 0) s (peep ob 'src 0) secs (peep ob 'secs 0)
           used (names (f \ each (peep ob 'relas ()) (p \ each >p (f ob))))
           ; _gp at n, each got entry's own nom after it
           xs (["_gp" 1 0 0 0 0 0] . map (m \ [("__got." + m) 1 0 0 0 0 0]) used)
           ix (: t {} (each ^#used (j \ pin t (used j) (n + 1 + j)), t))
           (one si e)
            (: k (e 1) o (e 0) y (sy ob (e 2))
               (? (k = 37) ()
                  (k = 9 && !(glob? ob (e 2)))
                   (: w (rdbe s (secs si 1 + o) 4)
                      (w >> 26 = 35 ? [[o 260 (e 2) (e 3)]] (scare 'link-mips-got16 (peep ob 'id 0))))
                  (gotk? ob e) [[o 256 (ix <y) 0]]
                  (k = 7) [[o 256 (e 2) (e 3)]]
                  (k = 12) [[o 257 (e 2) (e 3)]]
                  (elem k '(5 6) && <y = "_gp_disp") [[o (k = 5 ? 258 259) n (e 3)]]
                  [e]))
           (pin ob 'relas (map (p \ (<p . catall (map (one <p) >p))) (peep ob 'relas ())),
            pin ob 'syms (spread (map (sy ob) ^n + xs)), pin ob 'nsym (n + #xs), ob))
       (got u) (objsecs 'mips [[".data" 1 3 16 (['align 16] . ['label '_gp] . ['label '__gnu_local_gp] . ['raw [0 0 0 0]]
                                              . catall (map (m \ [['label (name ("__got." + m))] ['raw [['fix 4 'abs32 (name m) 0]]]]) gn))]]
                    () ("_gp" . "__gnu_local_gp" . map (m \ "__got." + m) gn) gn ())
       (need ? (map fix objs + [(ld-read "<got>" (elf-flat (got 0)) mach)]) objs))

   ; --- thread-locals reached through the loader: general and local dynamic, descriptors ---
   ldtga "__tls_get_addr"
   (ld-word src o) (rle32 src o)
   ; src with each (offset bytes) of eds, ascending, laid over it
   (ld-over src eds)
    (: (go at es acc) (? (atom? es) (acc + snip src at #src)
                         (<es @ [o bs] (go (o + #bs) >es (acc + snip src at o + string bs))))
       (go 0 eds ""))
   (ld-hasrel? ob ks) (any (p \ any (e \ elem (e 1) ks) >p) (ob 'relas))
   ; objects a program takes: each such reach made the direct one, as ld relaxes it, since the
   ; template's place is the link's to know. x64's 16 bytes become the thread pointer and a lea;
   ; a64's descriptor call the movz and movk ldpatch lays for an initial-exec pair; riscv's
   ; auipc pair a lui pair, and its call an add of tp; arm's pooled word an offset, its call one
   ; to a stub that adds the thread pointer. an object with none passes untouched
   (ld-tlsle objs mach)
    (: ks (peep {62 '(19 20 34 35) 183 '(562 563 564 569) 243 '(21 22) 40 '(104 105)} mach ())
       use? (two? ks && any (ob \ ld-hasrel? ob ks) objs)
       (!use? ? objs
          (map (ob \ (ld-hasrel? ob ks ? (ld-tlsle1 ob mach) ob)) objs
           ; mrc p15,0,r1,c13,c0,3; add r0,r1; bx lr
           + (mach = 40 ? [{'id "<tls>" 'src (string [29 238 112 31 8 68 112 71]) 'mach 40 'shnum 2
                            'sec {0 ["" 0 0 0 0 0 0 0 0] 1 [".text" 1 6 0 8 4 0 0 0]}
                            'secs {1 ['text 0 8 4 'text]} 'lanes {'text [1]} 'drops {} 'dsecs {} 'dbase {} 'drelas ()
                            'syms {0 ["" 0 0 0 0 0 0] 1 ["__love_tlsaddr" 1 2 1 1 8 0]} 'nsym 2 'relas () 'named () 'base {}}]))))
   (ld-tlsle1 ob mach)
    (: src (ob 'src) syms (ob 'syms) secs (ob 'secs) n (ob 'nsym)
       eds {0 ()}
       (over o bs) (pin eds 0 ([o bs] . eds 0))
       (at? o bs) (0 <= o && o + #bs <= #src && all (i \ src (o + i) = bs i) ^#bs)
       (tga? e) (<(syms (e 2)) = ldtga)
       (no e) (scare 'link-tls-reach <(syms (e 2)))
       le16b [100 72 139 4 37 0 0 0 0 72 141 128 0 0 0 0]
       ; riscv: each auipc of a pair, by its section and offset, what its lo names
       his {}
       _ (mach = 243 && each (ob 'relas) (p \ each >p (e \ elem (e 1) '(21 22) && pin his [<p <e] [(e 2) (e 3) (e 1)])))
       (go f si es acc)
        (? (atom? es) (rev acc)
           (: e <es r >es o (e 0) k (e 1) x (e 2) ad (e 3) a (f + o) nx (two? r ? <r [-1 0 0 0])
              (keep _) (go f si r (e . acc))
              (? (mach = 62)
                 (? (k = 19) ((at? (a - 4) [102 72 141 61] && nx 0 = o + 8 && tga? nx) ?
                               (over (a - 4) le16b, go f si >r ([(o + 8) 23 x (ad + 4)] . acc)) (no e))
                    (k = 20) ((at? (a - 3) [72 141 61] && (nx 0 = o + 5 || nx 0 = o + 6) && tga? nx) ?
                               (over (a - 3) ((nx 0 = o + 6 ? [102]) + '(102 102 102 100 72 139 4 37 0 0 0 0)), go f si >r acc) (no e))
                    (k = 21) (go f si r ([o 23 x ad] . acc))
                    (k = 34) (at? (a - 3) [72 141 5] ? (over (a - 3) [72 199 192],
                                 ; the module's own base is the thread pointer's place: a dtpoff off it is a tpoff
                                 go f si r (<(syms x) = "_TLS_MODULE_BASE_" ? acc ([o 23 x (ad + 4)] . acc))) (no e))
                    (k = 35) (over a [102 144], go f si r acc)
                    (keep 0))
                 (mach = 183)
                 (: w (ld-word src a)
                    (? (k = 562) (go f si r ([o 541 x ad] . acc))
                       (k = 563) (over a (le32 ((w & 4294967264) | ((w >> 5) & 31))), go f si r ([o 542 x ad] . acc))
                       (k = 564 || k = 569) (over a (le32 0xd503201f), go f si r acc)
                       (keep 0)))
                 (mach = 243)
                 (? (k = 21 || k = 22) (over a (le32 ((ld-word src a & 4294967168) | 55)), go f si r ([o 29 x ad] . acc))
                    (k = 24 && two? (peep his [(syms x 3) (syms x 4)] ()))
                     (: h (his [(syms x 3) (syms x 4)]) w (ld-word src a)
                        ; the got's ld becomes an addi
                        (h 2 = 21 ? (over a (le32 ((w & 4294938496) | 19))) 0,
                         go f si r ([o 30 (h 0) (h 1)] . acc)))
                    (elem k '(17 18 19) && tga? e) (over a (le32 0x450533 + (k = 17 ? () (le32 19))), go f si r acc)
                    (keep 0))
                 ; arm
                 (? (k = 104 || k = 105) (go f si r ([o (1000 + k) x ad] . acc))
                    (tga? e) (go f si r ([o k n ad] . acc))
                    (keep 0)))))
       rl (map (p \ (<p . (two? (secs <p) ? (go (secs <p 1) <p >p ()) >p))) (ob 'relas))
       (pin ob 'relas rl, pin ob 'src (ld-over src (sort (eds 0))),
        (mach = 40 ? (pin ob 'syms (spread (map syms ^n + [["__love_tlsaddr" 1 2 0 0 0 0]])), pin ob 'nsym (n + 1)) 0),
        ob))
   ; objects a loader takes: each reach names a slot the loader fills, one a symbol. a kind -> the
   ; slot and the plain relocation that reads it: gd a module and an offset, ld the module
   ; alone, ie the offset from the thread pointer, desc a descriptor. -> (objects slots imports), a slot
   ; [kind object symbol addend name]; an import is a thread-local no object here defines
   ld-tlskinds {62 {19 '(gd 2) 20 '(ld 2) 34 '(desc 2) 22 '(ie 2)}
                183 {562 '(desc 275) 563 '(desc 286) 564 '(desc 277) 541 '(ie 275) 542 '(ie 286)}
                243 {22 '(gd 23) 21 '(ie 23)}
                40 {104 '(gd 3) 105 '(ld 3) 107 '(ie 3)}}
   ; ..the direct reaches, a program's own; what the loader's dynamic relocations are numbered:
   ; module, offset, offset from the thread pointer, descriptor; and the offset's bias
   ld-tlsdir {62 '(18 23) 183 '(549 550 551 553 555 557 559 571) 243 '(29 30 31) 40 '(108)}
   ld-tlsdyn {62 '(16 17 18 36 0) 183 '(1028 1029 1030 1031 0) 243 '(7 9 11 12 2048) 40 '(17 18 19 13 0)}
   (ld-tlsslots objs mach exe)
    (: tk (peep ld-tlskinds mach {}) dir (peep ld-tlsdir mach ()) keyed {} st {'n 0 'l () 'imp ()} defs {} seen {}
       _ (each objs (ob \ each >(^(ob 'nsym)) (i \ ob 'syms i @ sy (elem (sy 1) '(1 2) && 0 < sy 3 && pin defs <sy 1))))
       (undef? sy) (0 < sy 1 && sy 3 = 0 && !(defs <sy) && <sy != "_TLS_MODULE_BASE_")
       (slot ob oi x k ad)
        (: sy (ob 'syms x) id (? (k == 'ld) 0 (0 < sy 1) <sy [oi x]) key [k id ad]
           _ (!(k == 'ld) && undef? sy && !(seen <sy) && (pin seen <sy 1, pin st 'imp (<sy . st 'imp)))
           (peep keyed key () @ j
              (charm? j ? j (: j (st 'n) _ (pin keyed key j, pin st 'n (j + 1), pin st 'l ([k ob x ad (undef? sy ? <sy)] . st 'l)) j))))
       (one oi ob)
        (: syms (ob 'syms) n (ob 'nsym) mine {} add {'n n 'l ()}
           (sidx j) (peep mine j () @ i (charm? i ? i
                        (: i (add 'n) _ (pin mine j i, pin add 'n (i + 1), pin add 'l ([(" tls." + show j) 1 0 0 0 0 0] . add 'l)) i)))
           (rel e) (? (peep tk (e 1) () @ t (two? t && t))
                      (: t (tk (e 1)) x64 (mach = 62) a (? !(charm? (e 3)) 0 x64 (e 3 + 4) (e 3))
                         [[(e 0) (t 1) (sidx (slot ob oi (e 2) <t (<t == 'ld ? 0 a))) (? !(charm? (e 3)) (e 3) x64 -4 0)]])
                      (elem (e 1) '(35 569) && (mach = (e 1 = 35 ? 62 183))) ()
                      (elem (e 1) dir && !exe) (scare 'link-tls-exec <(syms (e 2)))
                      (elem (e 1) dir && undef? (syms (e 2))) (scare 'link-tls-import <(syms (e 2)))
                      [e])
           rl (map (p \ (<p . (two? (ob 'secs <p) ? (catmap rel >p) >p))) (ob 'relas))
           (pin ob 'relas rl, pin ob 'syms (spread (map syms ^n + rev (add 'l))), pin ob 'nsym (add 'n), ob))
       os (o-mapi one objs)
       [os (rev (st 'l)) (rev (st 'imp))])

   (ldlink target pie org srcs prod readme sf gc)
    (: mach (hf target 'em)
       _ (0 < mach ? 0 (scare 'link-target target))
       (prep os) (: os2 (gc ? (ld-gc os ["_start"]) os) (mach = 8 ? (ld-mgot os2 mach) (ld-tlsle os2 mach)))
       raw (map (p \ ld-raw <p <>p) srcs)
       ; riscv objects laid for relaxation shorten against the lay, before the last one
       rx? (mach = 243 && any (q \ any (t \ any (e \ e 1 = 51) (q 'rela t)) (keys (q 'rela))) raw)
       objs0 (prep (map (q \ ld-form (q 'id) (rx? || mach != 243 ? q (ld-rvalign q)) mach) raw))
       rv (mach = 243)
       ; a thread template: .tdata then .tbss as file zeros, past the nifs, a pt_tls
       tls? (ld-tls? objs0)
       _ (tls? && !(elem mach '(62 183 243 3 40 8)) ? (scare 'link-tls target))
       ; em_386 and em_arm: ELF32 headers, symbols and REL fields; rv32, xtensa and mips the headers and symbols
       w32 (hf target 'w64 = 0)
       _ (w32 && pie ? (scare 'link-i386-pie target))
       ; the largest page a kernel may map with: two segments sharing one overlap.
       ; aarch64 meets 4K, 16K and 64K kernels.
       pg (mach = 183 ? 65536 4096)
       base (? (charm? org) org pie 0 elf-base)
       ; w^x, three segments, only under an OS. with `org` one segment: a bare-metal caller
       ; sets org from hdrsz, the header plus one phdr per segment, so more would move the entry.
       img? (0 < foldl (\ a ob (a + ld-lanesz ob 'image)) 0 objs0)
       wx? !(charm? org)
       ; netbsd's exec requires the ident note: 24 bytes in the header reserve, a pt_note plus
       ; an alloc section so strip keeps it, on the ISAs that can meet a BSD
       bsd? (elem mach '(62 183 243 3) || thumb-hosted? target)
       nb? (wx? && bsd?)
       hdrsz (ld-ehsz w32 ((wx? ? 4 1) + ?img? + ?nb? + ?tls?) (nb? ? (ld-notesz mach) 0))
       nrel (pie ? (ld-nabs objs0 ()) 0)
       tal (ld-tlsalign objs0)
       (lay os) (ld-script os (ld-dscript os base hdrsz pg wx? pie nrel tal) ld-homesec)
       objs (? rx? (ld-rvloop raw prep lay mach pie) (mach = 94) (ld-xtloop raw objs0 prep lay mach) objs0)
       sv (lay objs)
       end (sv "__end") n0 (sv "__n0") o0 (sv "__o0") d0 (sv "__d0") t1 (sv "__t1") o1 (sv "__o1")
       ; the template, a symbol's offset its address less tp: x64's and i386's thread pointer is the
       ; block's end on its alignment, a64's and arm's lies a control block (two words, aligned)
       ; before it, riscv's is its start and mips's 0x7000 past that
       tl0 (sv "__tl0") tl1 (sv "__tl1")
       tp (tls? ? (mach @ 183 (tl0 - ld-align tal 16) 40 (tl0 - ld-align tal 8) 243 tl0 8 (tl0 + 28672) (tl0 + ld-align tal (tl1 - tl0))))
       r0 (sv "__r0")
       r1 (r0 + 8 * nrel)
       ; the file bytes end on 16, for .bss and .image; the slack is outside .love.rela, where
       ; the relocator would read a zero as a site
       dend (sv "__dend")
       ; .bss: p_memsz runs to bend, p_filesz stops at dend
       bend (sv "__bend")
       ; .image last, past .bss, so `love bake` can grow it at the file's tail
       iaddr (img? ? (sv "__ia") dend)
       iend (img? ? (sv "__ie") dend)
       relbox (pie ? {0 ()})    ; abs64 sites
       glo (ldsyms objs)
       _ (tls? && pins glo " tl0" [tl0 0] "_TLS_MODULE_BASE_" [tl0 0 'tls])
       ; the entry: `_start` when defined, else the first object's text (mooncc's crt0)
       ent (: e (glo "_start")
              o1 <objs
              (two? e ? <e
                 (peep (peep o1 'base 0) <(peep (peep o1 'lanes 0) 'text ()) 0)))
       cx [glo n0 end r0 r1 relbox rv (ld-rel32 mach) (backends target) (ld-extents objs) tp]
       et (ldemitn cx 'text objs (ldemit cx 'text (base + hdrsz) objs ()))
       eo (ldemitn cx 'rodata objs (ldemit cx 'rodata o0 objs >et))
       ed (ldemitn cx 'data objs (ldemit cx 'data d0 objs >eo))
       en (ldemit cx 'nifs <ed objs >ed)
       etd (ldemit cx 'tdata <en objs >en)
       tbz (<etd < tl1 ? [(ld-zeros (tl1 - <etd))])
       tail (tl1 < r0 ? [(ld-zeros (r0 - tl1))])
       _ (pie && #(relbox 0) != nrel ? (scare 'link-pie-table [#(relbox 0) nrel]))
       rtab ((pie ? (catall (map le64 (rev (relbox 0))))) + ld-zeros (dend - r1))
       ei (img? ? (ldemit cx 'image iaddr objs ()) [iaddr])
       lanesx {'text 1 'rodata 2 'data 3 'nifs 4 'bss 6 'image 7}
       (elf-pack {'w32 w32 'mach mach 'target target 'sf sf 'pie pie 'tls? tls? 'img? img? 'wx? wx?
                  'bsd? bsd? 'nb? nb? 'pg pg 'base base 'hdrsz hdrsz 'ent ent
                  't1 t1 'o0 o0 'o1 o1 'd0 d0 'ed <ed 'n0 n0 'en <en 'r0 r0 'r1 r1 'dend dend 'bend bend
                  'iaddr iaddr 'iend iend 'tl0 tl0 'tl1 tl1 'tal tal
                  'rows (ldsyrows objs glo lanesx) 'cmt (ld-comment objs prod) 'readme readme
                  'body (>etd + tbz + tail + [rtab]) 'image >ei 'dbg (ld-dbg objs cx)}))

   ; the file from a lay: its addresses, its bytes from past the header to .love.rela's
   ; end (body) and from iaddr (image), the symbols as ldsyrows answers them
   (elf-pack L)
    (: w32 (L 'w32) mach (L 'mach) target (L 'target) sf (L 'sf) pie (L 'pie) tls? (L 'tls?)
       img? (L 'img?) wx? (L 'wx?) bsd? (L 'bsd?) nb? (L 'nb?) pg (L 'pg) base (L 'base)
       hdrsz (L 'hdrsz) ent (L 'ent) t1 (L 't1) o0 (L 'o0) o1 (L 'o1) d0 (L 'd0) n0 (L 'n0)
       r0 (L 'r0) r1 (L 'r1) dend (L 'dend) bend (L 'bend) iaddr (L 'iaddr) iend (L 'iend)
       tl0 (L 'tl0) tl1 (L 'tl1) tal (L 'tal) readme (L 'readme) cmt (L 'cmt)
       shf (w32 ? elf-shdr32 elf-shdr)
       phf (w32 ? elf32-phdr elf64-phdr)
       ; the address the cuts skipped, which the file does not carry: from d0 on an offset is
       ; `addr - base - sk`, o0's is `t1 - base`
       sk ((o0 - t1) + (d0 - o1))
       ; .image its own segment, or the .bss gap would be file zeros. no .image section, no segment.
       ; it starts on a page, zeros before it in the file, so a kernel lends its pages as they lie
       ioff (img? ? (ld-align (ld-imgal pg) (dend - base - sk)) (dend - base - sk))
       ipad (ioff - (dend - base - sk))
       isz (iend - iaddr)
       endf (img? ? (ioff + isz) ioff)
       ; .image's bytes start up to 15 above iaddr, on its 16 grain, and its headers name that
       ; start: one beginning below it is an image the wake cannot find
       ist (img? ? (ld-align 16 iaddr) iaddr)
       isho (ioff + (ist - iaddr))
       iszr (iend - ist)
       nz (ld-notesz mach)
       nbo (hdrsz - nz)
       nbnote (nb? ? (catall [(le32 7) (le32 4) (le32 1)                 ; namesz descsz netbsd_tag
                              '(78 101 116 66 83 68 0 0) (le32 1000000000)   ; "NetBSD\0\0", 10.0
                              (mach = 62 ? (catall [(le32 10) (le32 4) (le32 1)   ; nt_dragonfly_abi_tag
                                                    '(68 114 97 103 111 110 70 108 121 0 0 0)   ; "DragonFly\0\0\0"
                                                    (le32 600400)]) ())]))     ; 6.4
       st (ld-stab (L 'rows) (w32 ? elf-sym32 elf-sym) (w32 ? 16 24))
       ; e_shstrndx and .symtab's sh_link are fixed at 10 and 9, so new sections go last.
       ; an object says love_nifs, a C identifier, so GNU ld synthesizes its brackets; the
       ; binary may say .love.nifs, ldres defining the pair itself.
       en (L 'en)
       ; ld-dbg's sections, the file's last before the headers: no loader reads them
       dbg (peep L 'dbg ())
       shstr (o-strtab ('(".text" ".rodata" ".data" ".love.nifs" ".love.rela" ".bss" ".love.image"
                          ".symtab" ".strtab" ".shstrtab" ".comment" ".love.README" ".note.tag")
                        + (tls? ? '(".tdata")) + map cap dbg))
       (snm k) (<>shstr k)
       symo (ld-align 8 endf) symz #<st
       stro (symo + symz) strz #<>st
       ssto (stro + strz) sstz #<shstr
       cmto (ssto + sstz) cmtz #cmt
       rdm (string? readme ? (o-strbytes readme))
       rdmo (cmto + cmtz) rdmz #rdm
       dbgo (rdmo + rdmz)
       dos (rev (foldl (\ a d ((<a + d 2) . a)) [dbgo] dbg))     ; each one's offset, then their end
       nsh ((0 < rdmz ? 13 12) + ?nb? + ?tls? + #dbg)
       shto (ld-align 8 (rev dos @ l <l))
       sht (catall ([(shf 0 0 0 0 0 0 0 0 0 0)                                   ; the reserved null header
                     ; a lane's offset follows the last byte before it, so no gap is unowned
                    (shf (snm 0) 1 6 (base + hdrsz) hdrsz (t1 - (base + hdrsz)) 0 0 16 0)
                    (shf (snm 1) 1 2 o0 (t1 - base) (o1 - o0) 0 0 16 0)
                    (shf (snm 2) 1 3 d0 (d0 - base - sk) (L 'ed - d0) 0 0 16 0)
                    (shf (snm 3) 1 3 (min n0 en) (min n0 en - base - sk) (en - min n0 en) 0 0 16 0)   ; from the first row, if any
                    (shf (snm 4) 1 2 r0 (r0 - base - sk) (r1 - r0) 0 0 16 0)     ; the -pie table (empty non-pie)
                    (shf (snm 5) 8 3 dend (dend - base - sk) (bend - dend) 0 0 16 0)
                    (shf (snm 6) 1 3 ist isho iszr 0 0 16 0)
                    (shf (snm 7) 2 0 0 symo symz 9 (st 2) 8 (w32 ? 16 24))         ; link=.strtab info=first global
                    (shf (snm 8) 3 0 0 stro strz 0 0 1 0)
                    (shf (snm 9) 3 0 0 ssto sstz 0 0 1 0)
                    (shf (snm 10) 1 48 0 cmto cmtz 0 0 1 1)                     ; .comment: merge|strings, no alloc
                    (0 < rdmz ? (shf (snm 11) 1 32 0 rdmo rdmz 0 0 1 0) ())    ; .love.README: strings, no alloc
                    (nb? ? (shf (snm 12) 7 2 (base + nbo) nbo nz 0 0 4 0))     ; sht_note, alloc: strip keeps it
                    (tls? ? (shf (snm 13) 1 1027 tl0 (tl0 - base - sk) (tl1 - tl0) 0 0 tal 0))]
                   + o-mapi (\ k d (shf (snm (13 + ?tls? + k)) 1 (d 1) 0 (dos k) (d 2) 0 0 1 (d 1 & 32 ? 1 0))) dbg))   ; alloc|write|tls
       ; w^x: headers + code r-x; literals r; .data through love_rela, bss in memsz, rw; the
       ; image rw. no page is in two segments, and the file pays no padding: offsets run on
       ; while addresses skip. sound only while no relocation lands in text or rodata.
       ; .image ends its segment with no load above it, as bake_tail requires.
       phs ((wx? ? [(phf 1 5 0 base base (t1 - base) (t1 - base) pg)
                    (phf 1 4 (t1 - base) o0 o0 (o1 - o0) (o1 - o0) pg)
                    (phf 1 6 (d0 - base - sk) d0 d0 (dend - d0) (bend - d0) pg)]
                 [(phf 1 7 0 base base (dend - base) (bend - base) pg)])
            + (img? ? [(phf 1 6 isho ist ist iszr iszr pg)])
            + (nb? ? [(phf 4 4 nbo (base + nbo) (base + nbo) nz nz 4)])
            + (tls? ? [(phf 7 4 (tl0 - base - sk) tl0 tl0 (tl1 - tl0) (tl1 - tl0) tal)])
            ; ..and pt_gnu_stack rw: without it a 32-bit arm kernel reads every map as
            ; executable, for the process and all it execs
            + (wx? ? [(phf 0x6474e551 6 0 0 0 0 0 16)]))
       hdr (w32 ? (elf32-hdrn 2 ent mach (sf ? 83886592 (elf32-eflags target)) [shto nsh 10] phs) (elf64-hdrn (pie ? 3 2) ent mach [shto nsh 10] phs))
       ; ei_osabi = 9 (freebsd) in e_ident[7]: freebsd refuses an unbranded exe, linux ignores it
       hdr9 (bsd? ? (ld-brand hdr 7 9) hdr)
       (elf-order mach
        (hdr9 . ((nb? ? [nbnote]) + L 'body + [(ld-zeros ipad)] + L 'image
                  + [(ld-zeros (symo - endf)) <st <>st <shstr cmt rdm]
                  + catmap (d \ d 3) dbg
                  + [(ld-zeros (shto - (rev dos @ l <l))) sht]))))

   ; --- the shared object: ldlink's lay at base 0, plus what a dynamic loader reads ---
   ; a strong undefined no object defines is an import: a plt stub branches through a got
   ; slot the loader fills (glob_dat), and an abs64 site gets a dynamic relocation. every
   ; defined global is exported. the dynamic tables ride the data segment past the nifs,
   ; bss after them. a64, x64, and arm with its REL tables, 32-bit words and thumb stubs.
   ; so is a weak one, bound weak: the loader leaves its slot null where nothing defines it. a
   ; hidden one is null here, and mooncc's own marks ask nothing. bd says which, 1 strong, 2 weak
   (ld-imports objs bd)
    (: defs {}
       (walk f) (map (ob \ map (i \ f (peep (peep ob 'syms 0) i ())) ^(peep ob 'nsym 0)) objs)
       _ (walk (sy \ two? sy && elem (sy 1) '(1 2) && (0 < sy 3 || bd = 2 && (sy 6 & 3) != 0) ? (pin defs <sy 1)))
       (: seen {}
          (go os acc)
           (atom? os ? (rev acc)
              (: ob <os
                 (one i a) (peep ob 'nsym 0 <= i ? a
                              (peep (peep ob 'syms 0) i () @ sy
                                 (one (i + 1)
                                      (sy 1 = bd && sy 3 = 0 && !(defs <sy) && !(seen <sy)
                                       && (bd = 1 || sy 2 != 6 && !(starts? <sy "__moon_"))
                                       && (nelem <sy ldsynth) && !(ld-bracket? <sy) ?
                                          (pin seen <sy 1, <sy . a) a))))
                 (go >os (one 1 acc))))
          (go objs ())))
   ; the defined globals that won the link, first-seen: (name bind typ addr size)
   (ld-exports objs glo)
    (: seen {}
       (one ob acc)
        (: (go i a)
            (peep ob 'nsym 0 <= i ? a
               (: sy (peep (peep ob 'syms 0) i ())
                  ad (peep (peep ob 'base 0) (sy 3) 0 + sy 4)
                  (go (i + 1)
                      (0 < sy 3 && elem (sy 1) '(1 2) && elem (sy 2) '(0 1 2 6) && !(seen <sy)
                       && (glo <sy @ r (two? r && <r = ad)) ?
                          (pin seen <sy 1, [<sy (sy 1) (sy 2) ad (sy 5)] . a) a))))
           (go 1 acc))
       (rev (foldl (\ a ob (one ob a)) () objs)))
   ; the sysv hash a loader looks an export up by
   (ld-elfhash s)
    (foldl (\ h c (: g ((h << 4) + c) t (g & 0xf0000000)
                     ((t ? (g ^ (t >> 24)) g) & (0xffffffff - 0xf0000000))))
           0 (o-strbytes s))
   (ld-hash names)
    (: n #names nb (n < 1 ? 1 n)
       bk {} ch {}
       _ (each ^n (i \ (ld-elfhash (names i) % nb @ b
                          (pin ch i (peep bk b 0), pin bk b i))))
       (catall ([(le32 nb) (le32 n)] + map (b \ le32 (peep bk b 0)) ^nb
                + map (i \ le32 (peep ch i 0)) ^n)))
   ; a64: adrp x16, got; ldr x17, [x16, lo12]; br x17; nop
   (ld-plt-a64 stub got)
    (: pd ((got >> 12) - (stub >> 12)) lo (got & 4095)
       (catall [(le32 (0x90000010 | ((pd & 3) << 29) | ((pd >> 2 & 0x7ffff) << 5)))
                (le32 (0xf9400211 | ((lo >> 3) << 10)))
                (le32 0xd61f0220) (le32 0xd503201f)]))
   ; x64: jmp *got(%rip), then int3 to the slot's end
   (ld-plt-x64 stub got) (catall [[255 37] (le32 (ld-u32 (got - (stub + 6)))) (map (_ \ 204) ^10)])
   ; thumb: movw ip, movt ip, add ip, pc (which reads its own address plus 4); ldr pc, [ip]; nop
   (ld-plt-thm stub got)
    (: v (ld-u32 (got - (stub + 12)))
       (imm op x) (catall [(le16 (op | ((x >> 11 & 1) << 10) | (x >> 12 & 15)))
                           (le16 (((x >> 8 & 7) << 12) | 3072 | (x & 255)))])
       (catall [(imm 0xf240 (v & 65535)) (imm 0xf2c0 (v >> 16 & 65535))
                (le16 0x44fc) (le16 0xf8dc) (le16 0xf000) (le16 0xbf00)]))
   ; a riscv pair's second word at o: a jalr, or an addi whose next jumps through it
   (ld-rvjump? s o)
    (: w ((s o) & 127) h ((s (o + 4)) | ((s (o + 5)) << 8))
       rd ((((s o) >> 7) | ((s (o + 1)) << 1)) & 31)
       jr (((s (o + 4)) & 127) = 103 && ((((s (o + 5)) >> 7) | ((s (o + 6)) << 1)) & 31) = rd)
       cj ((h & 57471) = 32770 && ((h >> 7) & 31) = rd)
       (w = 103 || w = 19 && (((s (o + 1)) >> 4) & 7) = 0 && (jr || cj)))
   ; rv64: auipc t3, got; ld t3, lo(t3); jalr t1, t3; nop
   (ld-plt-rv stub got)
    (: d (got - stub) hi ((d + 2048) >> 12) lo (ld-u32 (d - (hi << 12)) & 4095)
       (catall [(le32 (ld-u32 (hi << 12) | 3607)) (le32 ((lo << 20) | 933379))
                (le32 918375) (le32 19)]))
   ; a machine's row: the branch kinds that may reach an import, relative / abs64 / glob_dat, the stub, the page.
   ; riscv has no glob_dat: its 64 fills the slot
   ld-dyn {183 ['(282 283) 1027 257 1025 ld-plt-a64 65536]
           62 ['(4) 8 1 6 ld-plt-x64 4096]
           243 ['(19 17) 3 2 2 ld-plt-rv 4096]
           40 ['(10 30) 23 2 21 ld-plt-thm 4096]}
   ; ip names an exe's loader: a pie that loads needed and runs, else ()
   (ldshared target soname needed srcs prod ip sf)
    (: mach (hf target 'em)
       dm (ld-dyn mach)
       w32 (mach = 40) wz (w32 ? 4 8) symz (w32 ? 16 24) relz (w32 ? 8 24) dynz (w32 ? 8 16)
       lew (w32 ? le32 le64) symf (w32 ? elf-sym32 elf-sym) shf (w32 ? elf-shdr32 elf-shdr)
       phf (w32 ? elf32-phdr elf64-phdr)
       _ (two? dm ? 0 (scare 'link-shared-target target))
       objs0 (map (p \ ld-read <p <>p mach) srcs)
       _ (0 < foldl (\ a ob (a + ld-lanesz ob 'image)) 0 objs0 ? (scare 'link-shared-image soname))
       exe (string? ip)
       ; the thread-locals' slots, an object of their own in the data, and those imported
       tsl (ld-tlsslots objs0 mach exe) slots (tsl 1) timps (tsl 2) nti #timps
       tdy (ld-tlsdyn mach)
       (slw s) (<s == 'ie ? 1 2)
       (sldyn s) (<s == 'gd && string? (s 4) ? 2 1)           ; how many relocations it asks
       slat (rev (foldl (\ a s ((<a + wz * slw s) . a)) [0] slots)) slz +(map (s \ wz * slw s) slots)
       tls? (ld-tls? objs0) tal (ld-tlsalign objs0)
       (impb bd) (filter (n \ !(elem n timps || starts? n " tls.")) (ld-imports objs0 bd))
       ; a64's weak ones stay null: mooncc keeps such an address in .text, which no loader may write
       simps (impb 1) imps (simps + (mach = 183 ? () (filter (n \ !(elem n simps)) (impb 2)))) ni #imps
       tgot {'id "<tls>" 'src "" 'secs {1 ['data 0 slz 16 'data]} 'lanes {'data [1]}
             'drops {} 'syms {} 'nsym 0 'relas () 'named () 'base {}}
       plt {'id "<plt>" 'src "" 'secs {1 ['text 0 (16 * ni) 16 'text]} 'lanes {'text [1]}
            'drops {} 'syms {} 'nsym 0 'relas () 'named () 'base {}}
       objs (objs0 + [plt] + (two? slots ? [tgot]))
       pg (dm 5)
       nph ((exe ? 7 6) + ?tls?)                          ; phdr, interp, three loads, dynamic, gnu_stack
       phz ((w32 ? 32 56) * nph) eh (w32 ? 52 64)
       ipo (eh + phz) ipz (exe ? (#ip + 1) 0)
       hdrsz (ld-align 16 (ipo + ipz))
       lay (ldlay objs 0 hdrsz pg 1)
       n0 <>lay o0 <>>lay d0 <>>>lay t1 (lay 4) o1 (lay 5)
       ; the thread template past the nifs, .tbss as file zeros, as ldlink lays it
       tl0 (tls? ? (ld-align tal <lay) <lay) tl2 (tls? ? (ldlay1 'tdata tl0 objs) tl0)
       end (tls? ? (ldlay1 'tbss tl2 objs) tl0)
       tp (exe && tls? ? (mach @ 183 (tl0 - ld-align tal 16) 40 (tl0 - ld-align tal 8) 243 tl0 (tl0 + ld-align tal (end - tl0))))
       sk ((o0 - t1) + (d0 - o1))
       glo (ldsyms objs)
       _ (pins glo " tl0" [tl0 0] "_TLS_MODULE_BASE_" [tl0 0 'tls])
       _ (each ^#slots (j \ pin glo (" tls." + show j) [(peep (tgot 'base) 1 0 + slat j) 0]))
       p0 (peep (plt 'base) 1 0)
       _ (each ^ni (k \ pin glo (imps k) [(p0 + 16 * k + ?w32) 0]))   ; a thumb function's address is odd
       exps (ld-exports objs0 glo) ne #exps
       ; dynsym: the null symbol, the imports, the exports
       dstr (o-strtab ((soname . needed) + imps + timps + map cap exps))
       (soff k) (<>dstr k)
       nn #needed
       nrel (ld-nabs objs imps + +(map sldyn slots))
       ; ..the constructor and destructor arrays, for the loader to run
       ia (ld-arrx (ld-extents objs) 1) fa (ld-arrx (ld-extents objs) 2)
       arrs ((two? ia ? [[25 <ia] [27 (<>ia - <ia)]] ()) + (two? fa ? [[26 <fa] [28 (<>fa - <fa)]] ()))
       ndy (nn + (exe ? 12 11) + #arrs)
       dy0 (ld-align 16 end)       got0 (dy0 + dynz * ndy)
       ra0 (got0 + wz * ni)        ds0 (ra0 + relz * (nrel + ni))
       nsym (1 + ni + nti + ne)    hs0 (ds0 + symz * nsym)
       htab (ld-hash ("" . imps + timps + map cap exps))
       st0 (hs0 + #htab)           dend (ld-align 16 (st0 + #<dstr))
       bend (ldlayn 'bss (ldlay1 'bss dend objs) objs)
       (fo a) (a - sk)
       _ (pin plt 'src (string (catall (map (k \ (dm 4) (p0 + 16 * k) (got0 + wz * k)) ^ni))))
       imp ({} @ t (each ^ni (k \ pin t (imps k) (1 + k)), t))
       relbox {0 () 'dyn 1 'imp imp 'br <dm 'got got0}
       cx [glo n0 <lay dy0 dy0 relbox (mach = 243) (w32 ? (ld-rel32 mach)) (backends target) (ld-extents objs) tp]
       ; a slot's symbol: its offset in the template and the addend, or its place in dynsym
       timp ({} @ t (each ^nti (k \ pin t (timps k) (1 + ni + k)), t))
       (sloff s) (<s == 'ld || string? (s 4) ? 0
                    (: sy (s 1 'syms (s 2)) ((0 < sy 1 ? <(glo <sy) (peep (s 1 'base) (sy 3) 0 + sy 4)) + s 3 - tl0)))
       (slsym s) (string? (s 4) ? (timp (s 4)) 0)
       ; ..what the slot holds in the file: an offset the link knows, and arm's addends
       (slfile s) (<s @ 'gd [0 (string? (s 4) ? 0 (sloff s - tdy 4))] 'ld [0 0] 'ie [(w32 ? (sloff s) 0)] [0 0])
       _ (pin tgot 'src (string (catall (map (v \ lew (w32 ? (ld-u32 v) (ld-u64 v))) (catmap slfile slots)))))
       et (ldemitn cx 'text objs (ldemit cx 'text hdrsz objs ()))
       eo (ldemitn cx 'rodata objs (ldemit cx 'rodata o0 objs >et))
       ed (ldemitn cx 'data objs (ldemit cx 'data d0 objs >eo))
       en0 (ldemit cx 'nifs <ed objs >ed) ne0 <en0
       en1 (tls? ? (ldemit cx 'tdata ne0 objs >en0) en0)
       en (<en1 < end && tls? ? (end . >en1 + [(ld-zeros (end - <en1))]) en1)
       (rela off ty sy ad) (w32 ? (catall [(le32 off) (le32 (sy * 256 + ty))])
                                  (catall [(le64 off) (le32 ty) (le32 sy) (le64 (ld-u64 ad))]))
       rels (map (r \ (r 1 @ k (charm? k ? (rela <r (dm 2) k (r 2)) (rela <r (dm 1) 0 (r 2)))))
                 (rev (relbox 0))
             + catall (o-mapi (\ j s (: a (peep (tgot 'base) 1 0 + slat j) y (slsym s) v (string? (s 4) ? (s 3) (sloff s))
                                       (<s @ 'gd ([(rela a <tdy y 0)] + (0 < y ? [(rela (a + wz) (tdy 1) y v)]))
                                             'ld [(rela a <tdy 0 0)]
                                             'ie [(rela a (tdy 2) y v)]
                                             [(rela a (tdy 3) y v)]))) slots)
             + map (k \ rela (got0 + wz * k) (dm 3) (1 + k) 0) ^ni)
       nr #rels
       dyn (catall (map (d \ catall [(lew <d) (lew <>d)])
                        (map (k \ [1 (soff (1 + k))]) ^nn
                         ; ..an exe's debug slot and pie flag, else the soname
                         + (exe ? [[21 0]] [[14 (soff 0)]])
                         + [[4 hs0] [5 st0] [6 ds0] [10 #<dstr] [11 symz]
                            [(w32 ? 17 7) ra0] [(w32 ? 18 8) (relz * nr)] [(w32 ? 19 9) relz] [30 (!exe && any (s \ <s == 'ie) slots ? 24 8)]]   ; bind now; static tls
                         + arrs + (exe ? [[0x6ffffffb 0x8000000]] ()) + [[0 0]])))
       dsym (catall ([(ld-zeros symz)]
                     + map (k \ symf (soff (1 + nn + k)) (k < #simps ? 1 2) 2 0 0 0) ^ni
                     + map (k \ symf (soff (1 + nn + ni + k)) 1 6 0 0 0) ^nti
                     + o-mapi (\ k e (symf (soff (1 + nn + ni + nti + k)) (e 1) (e 2)
                                              (? (e 2 = 6) 16 (e 3 < t1) 1 (e 3 < o1) 2 (e 3 < dend) 3 11)
                                              (e 2 = 6 ? (e 3 - tl0) (e 3)) (e 4)))
                              exps))
       dbytes (catall [dyn (ld-zeros (wz * ni)) (catall rels) (ld-zeros (relz * (nrel + ni - nr)))
                       dsym htab <dstr (ld-zeros (dend - (st0 + #<dstr)))])
       pad (<en < dy0 ? [(ld-zeros (dy0 - <en))])
       endf (fo dend)
       lanesx {'text 1 'rodata 2 'data 3 'nifs 4 'bss 11}
       st (ldstab objs glo lanesx symf symz)
       shstr (o-strtab [".text" ".rodata" ".data" ".love.nifs" ".dynamic" ".got" (w32 ? ".rel.dyn" ".rela.dyn")
                         ".dynsym" ".hash" ".dynstr" ".bss" ".symtab" ".strtab" ".shstrtab" ".comment" ".tdata"])
       (snm k) (<>shstr k)
       symo (ld-align 8 endf)
       stro (symo + #<st) strz #<>st
       ssto (stro + strz) sstz #<shstr
       cmt (ld-comment objs prod) cmto (ssto + sstz) cmtz #cmt
       shto (ld-align 8 (cmto + cmtz))
       sht (catall [(shf 0 0 0 0 0 0 0 0 0 0)
                    (shf (snm 0) 1 6 hdrsz hdrsz (t1 - hdrsz) 0 0 16 0)
                    (shf (snm 1) 1 2 o0 t1 (o1 - o0) 0 0 16 0)
                    (shf (snm 2) 1 3 d0 (fo d0) (<ed - d0) 0 0 16 0)
                    (shf (snm 3) 1 3 (min n0 ne0) (fo (min n0 ne0)) (ne0 - min n0 ne0) 0 0 16 0)
                    (shf (snm 4) 6 3 dy0 (fo dy0) (dynz * ndy) 10 0 wz dynz)      ; link=.dynstr
                    (shf (snm 5) 1 3 got0 (fo got0) (wz * ni) 0 0 wz wz)
                    (shf (snm 6) (w32 ? 9 4) 2 ra0 (fo ra0) (relz * nr) 8 0 wz relz)        ; link=.dynsym
                    (shf (snm 7) 11 2 ds0 (fo ds0) (symz * nsym) 10 1 wz symz)    ; info=first global
                    (shf (snm 8) 5 2 hs0 (fo hs0) #htab 8 0 4 4)
                    (shf (snm 9) 3 2 st0 (fo st0) #<dstr 0 0 1 0)
                    (shf (snm 10) 8 3 dend (fo dend) (bend - dend) 0 0 16 0)
                    (shf (snm 11) 2 0 0 symo #<st 13 (st 2) wz symz)
                    (shf (snm 12) 3 0 0 stro strz 0 0 1 0)
                    (shf (snm 13) 3 0 0 ssto sstz 0 0 1 0)
                    (shf (snm 14) 1 48 0 cmto cmtz 0 0 1 1)
                    (tls? ? (shf (snm 15) 1 1027 tl0 (fo tl0) (end - tl0) 0 0 tal 0))])
       ; ..pt_phdr first: bionic's linker will not run an object without one
       phs ([(phf 6 4 eh eh eh phz phz wz)] + (exe ? [(phf 3 4 ipo ipo ipo ipz ipz 1)] ())
            + [(phf 1 5 0 0 0 t1 t1 pg)
            (phf 1 4 t1 o0 o0 (o1 - o0) (o1 - o0) pg)
            (phf 1 6 (fo d0) d0 d0 (dend - d0) (bend - d0) pg)
            (phf 2 6 (fo dy0) dy0 dy0 (dynz * ndy) (dynz * ndy) wz)
            (phf 0x6474e551 6 0 0 0 0 0 16)]
            + (tls? ? [(phf 7 4 (fo tl0) tl0 tl0 (end - tl0) (end - tl0) tal)]))
       ; a `_start` makes the object runnable too, through the system loader: its entry
       ent (glo "_start" @ e (two? e ? <e 0))
       ; ..a softfp link says so: EF_ARM_ABI_FLOAT_SOFT for the hard bit
       hdr (w32 ? (elf32-hdrn 3 ent mach (sf ? 83886592 (elf32-eflags target)) [shto (16 + ?tls?) 14] phs) (elf64-hdrn 3 ent mach [shto (16 + ?tls?) 14] phs))
       ; ..the loader's path after the phdrs, then zeros out to the text
       ipb [((exe ? (chars ip) ()) + ld-zeros (hdrsz - ipo - (exe ? #ip 0)))]
       (hdr . (ipb + >en + pad + [dbytes]
               + [(ld-zeros (symo - endf)) <st <>st <shstr cmt
                  (ld-zeros (shto - (cmto + cmtz))) sht])))

   ; --- the kernel lane ---------------------------------------------------------
   ; every PT_LOAD carries p_paddr = p_vaddr - bias: laid where it runs, loaded where it lands
   ; (`qemu -kernel` copies by p_paddr with the MMU off). page-aligned segments: `boot`,
   ; text, rodata, data (nifs and image with it, .bss past p_filesz). .note.pvh sits in the
   ; header page, in no PT_LOAD: qemu finds the 32-bit entry through pt_note. `ent` names the
   ; entry symbol; `kimage_end` is synthesized past .bss, where the heap's RAM begins.
   (ldkern target ent vbase bias srcs)
    (: mach (hf target 'em)
       _ (0 >= mach ? (scare 'link-target target))
       objs (map (p \ ld-read <p <>p mach) srcs)
       _ (ld-tls? objs ? (scare 'link-tls target))   ; a thread template is ldlink's alone
       (lsz lane) (foldl (\ a ob (a + ld-lanesz ob lane)) 0 objs)
       sv (ld-script objs (ld-tscript objs [["__ld_vbase" vbase]] ld-ktmpl) ld-kernsec)
       b0 (sv "__b0") b1 (sv "__b1") t0 (sv "__t0") t1 (sv "__t1") o0 (sv "__o0") o1 (sv "__o1")
       d0 (sv "__d0") n0 (sv "__n0") n1 (sv "__n1") i1 (sv "__i1") kend (sv "__kend")
       ; p_offset is the address one page in (the first page holds headers and the note),
       ; congruent to p_vaddr mod page
       (fo a) (a - vbase + 4096)
       (gap a b) (a < b ? [(ld-zeros (b - a))])
       nsz (lsz 'note)
       segs (filter (g \ 0 < g 6)
              [[1 7 (fo b0) b0 (b0 - bias) (b1 - b0) (b1 - b0) 4096]
               [1 5 (fo t0) t0 (t0 - bias) (t1 - t0) (t1 - t0) 4096]
               [1 4 (fo o0) o0 (o0 - bias) (o1 - o0) (o1 - o0) 4096]
               [1 6 (fo d0) d0 (d0 - bias) (i1 - d0) (kend - d0) 4096]])
       hdrsz (64 + 56 * (#segs + (0 < nsz)))
       phs (0 < nsz ? ([4 4 hdrsz vbase vbase nsz nsz 4] . segs) segs)
       _ (hdrsz + nsz > 4096 ? (scare 'link-kern-headers hdrsz))
       glo (ldsyms objs)
       _ (pin glo "kimage_end" [kend 0])
       e (glo ent)
       _ (atom? e ? (scare 'link-entry ent))
       ; no -pie table and no arm32 kernel; the riscv flag picks ldpatch's reloc numbers
       cx [glo n0 n1 n1 n1 () (mach = 243) () (backends target) (ld-extents objs) ()]
       en (ldemit cx 'note vbase objs ())
       eb (ldemit cx 'boot b0 objs (gap vbase b0))  ; from vbase, at offset 4096
       et (ldemitn cx 'text objs (ldemit cx 'text t0 objs (>eb + gap <eb t0)))
       eo (ldemitn cx 'rodata objs (ldemit cx 'rodata o0 objs (>et + gap <et o0)))
       ed (ldemitn cx 'data objs (ldemit cx 'data d0 objs (>eo + gap <eo d0)))
       ef (ldemit cx 'nifs n0 objs (>ed + gap <ed n0))
       eg (ldemit cx 'image n1 objs (>ef + gap <ef n1))
       fsz (fo i1)
       ; the section headers and symbol table ride past p_filesz
       lanesx {'note 1 'boot 2 'text 3
               'rodata 4 'data 5 'nifs 5 'image 5 'bss 6}
       st (ldstab objs glo lanesx elf-sym 24)
       shstr (o-strtab '(".note.pvh" ".boot" ".text" ".rodata"
                         ".data" ".bss" ".symtab" ".strtab" ".shstrtab"))
       (snm k) (<>shstr k)
       symo (ld-align 8 fsz) symz #<st
       stro (symo + symz) strz #<>st
       ssto (stro + strz) sstz #<shstr
       shto (ld-align 8 (ssto + sstz))
       sht (catall [(elf-shdr 0 0 0 0 0 0 0 0 0 0)                                 ; the reserved null header
                    (elf-shdr (snm 0) 7 2 vbase hdrsz nsz 0 0 4 0)                 ; .note.pvh, in the header page
                    (elf-shdr (snm 1) 1 7 b0 (fo b0) (b1 - b0) 0 0 4096 0)
                    (elf-shdr (snm 2) 1 6 t0 (fo t0) (t1 - t0) 0 0 4096 0)
                    (elf-shdr (snm 3) 1 2 o0 (fo o0) (o1 - o0) 0 0 4096 0)
                    (elf-shdr (snm 4) 1 3 d0 (fo d0) (i1 - d0) 0 0 4096 0)         ; .data, with nifs and image
                    (elf-shdr (snm 5) 8 3 i1 (fo i1) (kend - i1) 0 0 16 0)
                    (elf-shdr (snm 6) 2 0 0 symo symz 8 (st 2) 8 24)            ; link=.strtab info=first global
                    (elf-shdr (snm 7) 3 0 0 stro strz 0 0 1 0)
                    (elf-shdr (snm 8) 3 0 0 ssto sstz 0 0 1 0)])
       hdr (elf64-hdrn 2 <e mach [shto 10 9] (map (foldl id elf64-phdr) phs))
       (hdr . (>en + [(ld-zeros (4096 - (hdrsz + nsz)))] + >eg
                + [(ld-zeros (symo - fsz)) <st <>st <shstr
                   (ld-zeros (shto - (ssto + sstz))) sht])))

   ; --- the bare-metal 32-bit image ----------------------------------------------
   ; one ELF32 executable for a part with no MMU, laid where it runs; a loader copies each
   ; segment by p_paddr. the ELF header is in no segment: the first laid byte is the first
   ; mapped one, where the core looks (an M7 reads SP and PC from the vector table).
   ;
   ; `runs` is the map, as data -- a linker script in one list:
   ;   (at   VADDR lane..)   laid and loaded there, a gap from the run before padded in the file
   ;   (copy VADDR lane..)   laid at vaddr, loaded after the file bytes so far (`> RAM AT> FLASH`),
   ;                         the port's startup copying it across
   ; a lane slot may instead hold `(flags N)`, segment permissions overriding ld-segflags (a
   ; vector table is const to the silicon yet holds relocated addresses).
   ; consecutive `at` runs fuse into one segment; each `copy` run takes its own. after a
   ; `copy` every run must be one. `bss` may only end the last run. every lane the objects
   ; fill must be in the map. the copied region's noms (__data_start__ ..) are synthesized.
   ld-lanenames (ld-cls '((text ".text") (rodata ".rodata") (data ".data")
                          (nifs ".love.nifs") (bss ".bss") (image ".love.image")))
   (ld-lanenm l) (peep ld-lanenames l () @ r (two? r ? <r (string l)))
   ; a lane's first section in lay order, or (); its home and alignment are the lane's
   (ld-lane0 objs l)
    (: (go os) (atom? os ? ()
                  (peep (peep <os 'lanes 0) l () @ is
                     (two? is ? (peep (peep <os 'secs 0) <is ()) (go >os))))
       (go objs))
   ; a lane's home across the set; a known lane is its own
   (ld-homeof objs l)
    (elem l ld-lanes ? l
       (ld-lane0 objs l @ s (two? s ? (s 4) 'rodata)))
   (ld-secflags h) (? (h == 'text) 6 (elem h '(data bss nifs image)) 3 2)
   (ld-segflags objs ls)                                    ; pf_r plus what the lanes ask
    (foldl (\ a l (ld-homeof objs l @ h
                     (a | (? ( h == 'text) 1 (elem h '(data bss nifs image)) 2 0))))
           4 ls)
   ; a run row's lanes (atoms), its `(flags N)` word and its `(room N)`, the bytes it may fill
   (ld-fword? (('flags || 'room) . _)) 1
   (ld-runlanes r) (filter (nil? * ld-fword?) >>r)
   (ld-runroom r) (filter (w \ ld-fword? w && <w == 'room) >>r @ f (two? f ? <><f))
   (ld-runflags r) (filter (w \ ld-fword? w && <w == 'flags) >>r @ f
                      (two? f ? (<><f @ v
                                   (charm? v && 0 < v <= 7 ? 0 (scare 'link-run-flags v),
                                    v))))
   ; the fused `at` segment's one flags word; two that disagree scare
   (ld-onef vs)
    (foldl (\ a v (? !v a !a v (a = v) a (scare 'link-run-flags v))) () vs)
   ; the map said as a script: each run from its address, each lane an output section of
   ; its inputs between __lb and __le words, a known lane's by its patterns, a named one's by name
   ld-lanepats {'text [".literal" ".text" ".literal.*" ".text.*"] 'rodata [".rodata" ".rodata.*"] 'data [".data" ".data.*"]
                'nifs ["love_nifs"] 'bss [".bss" ".bss.*"] 'image [".love.image"]}
   (ld-bscript lruns)
    (: (w nm v) ['set nm '= v]
       (lane a l) (: nm (ld-lanenm l)
                     (a + [(w ("__lb" + nm) ".")
                           ['osec {'phdrs () 'name nm 'addr "."
                                   'body [['in 0 "*" (map (p \ ['none p]) (peep ld-lanepats l [nm]))]]}]
                           (w ("__le" + nm) ".")]))
       [['sections (foldl (\ a r (foldl lane (a + [(w "." (r 1))]) (ld-runlanes r))) () lruns)]])
   (ld-lanesecof se) (ld-lanenm <se)
   ; every lane the set actually puts bytes or address space in, first-seen order
   (ld-uselanes objs)
    (: seen {}
       (go os acc)
        (atom? os ? (rev acc)
           (go >os (foldl (\ a l (? (0 < peep seen l 0) a
                                    !(0 < ld-lanesz <os l) a
                                    (pin seen l 1, l . a)))
                          acc (ld-lanes + <os 'named))))
       (go objs ()))

   ; an avr image's e_flags, its objects' family: one family to a link, the relaxable bit clear
   (ld-avrflags objs)
    (foldl (\ f ob (rle32 (ob 'src) 36 & 127 @ g (f = () || f = g ? g (scare 'link-avr-family [f g]))))
           () objs)
   ; which 32-bit reloc patcher a machine's objects take: i386's, arm's (1), or none
   (ld-rel32 mach) (? (mach = 3) 'i386 (mach = 40) 1 ())
   (ldbare32 target runs srcs pns rel? gc)
    (: mach (hf target 'em)
       _ (0 >= mach  ? (scare 'link-target target))
       _ (atom? runs ? (scare 'link-no-map target))
       ; the re-encoder is the arm32 family's (see ldarm), else the target's own
       be (backends (thumb? target ? 't32 target))
       raw (map (p \ ld-raw <p <>p) srcs)
       (prep os) (gc && !rel? ? (ld-gc os ()) os)
       objs0 (prep (map (q \ ld-form (q 'id) (mach = 243 ? (ld-rvalign q) q) mach) raw))
       _ (ld-tls? objs0 ? (scare 'link-tls target))   ; a thread template is ldlink's alone
       ; expand each run's lanes in place: every lane followed by the named lanes homed with
       ; it, unless the map names them itself (a table the silicon reads at a fixed address)
       (lrf a r) (a + ld-runlanes r)
       spoken (foldl lrf () runs)
       (unspoken n) (nelem n spoken)
       lruns (map (r \ <r . <>r . filter ld-fword? >>r
                                + foldl (a \ l \ a + cons l (filter unspoken (ld-nlanes objs0 l)))
                                  () (ld-runlanes r))
                  runs)
       maplanes (foldl lrf () lruns)
       ; a lane laid twice would part the bytes from lpos's one entry
       _ (foldl (\ seen l (elem l seen ? (scare 'link-lane-twice l) (l . seen)))
                () maplanes)
       _ (foldl (\ _ l (elem l maplanes ? 0 (scare 'link-unmapped-lane l)))
                0 (ld-uselanes objs0))
       ; xtensa's far calls veneered against the map's lay
       (lay os) (ld-script os (ld-bscript lruns) ld-lanesecof)
       objs (mach = 94 ? (ld-xtloop raw objs0 prep lay mach) objs0)
       org (<lruns 1)
       foff (4096 + org % 4096)               ; the header's page, congruent to org
       ; -- the map laid as a script, then read in its order; lpos records each lane's
       ; (vaddr fileoff size). -> per run: (kind vaddr fileoff filesz memsz lanes flags)
       sv (lay objs)
       lpos {}
       plan (: (go rs cur fpos copied acc)
                (atom? rs ? (rev acc)
                   (: r <rs kind <r start (r 1) ls (ld-runlanes r) fl (ld-runflags r)
                      copy? (kind == 'copy)
                      _ (!copy? && kind !== 'at ? (scare 'link-run-kind kind))
                      _ (copied && !copy? ? (scare 'link-run-after-copy start))
                      _ (elem 'bss ls && (two? >rs || last ls !== 'bss) ?
                         (scare 'link-run-bss start))
                      _ (!copy? && cur > start ? (scare 'link-run-back start))
                      fo (copy? ? fpos (fpos + start - cur))
                      ; [end fpos bytes-end]: bss lays no bytes, and a lane holding none is its own
                      ; alignment's pad alone, which a copy run's file (and __data_end__) never ends on
                      w (foldl (\ a l (: f <>a nm (ld-lanenm l)
                                         c (sv ("__lb" + nm)) n (sv ("__le" + nm))
                                         f2 (l = 'bss ? f (f + n - c))
                                         (pin lpos l [c f (n - c)],
                                          [n f2 (l = 'bss || copy? && !(0 < foldl (\ s o (s + ld-lanesz o l)) 0 objs) ? (a 2) f2)])))
                               [start fo fo] ls)
                      (go >rs (copy? ? cur <w) <>w (copied || copy?)
                          ([kind start fo (w 2 - fo) (<w - start) ls fl (<>w - fo)] . acc))))   ; 3 the bytes the file carries, 7 its whole span
               (go lruns org foff () ()))
       ; -- each run within its room: an at run's from its start through the last loaded byte
       ; (the copied loads ride after it), a copy run's memory
       fend0 (last plan @ pN (pN 2 + pN 3))
       _ (each ^#plan (i \ (: p (plan i) room (ld-runroom (lruns i))
                              need (<p == 'copy ? (p 4) (fend0 - p 2))
                              (? (room && need > room) (scare 'link-overfull [(p 1) need room]) 0))))
       ; -- the segments, (vaddr paddr fileoff filesz memsz flags) each
       (fladdr f) (org + f - foff)            ; a file offset -> the address it loads at
       ats (filter (r \ <r == 'at) plan)
       cps (filter (r \ <r == 'copy) plan)
       aseg (two? ats ?
               (: a0 <ats aN (last ats)
                  [[(a0 1) (a0 1) (a0 2)
                    (aN 2 + aN 3 - a0 2)
                    (aN 1 + aN 4 - a0 1)
                    (ld-onef (map (r \ r 6) ats) @ af
                       (af ? af (ld-segflags objs (foldl (a \ r \ a + r 5) () ats))))]]))
       segs (aseg + map (r \ [(r 1) (fladdr (r 2)) (r 2) (r 3) (r 4)
                              (r 6 || ld-segflags objs (r 5))]) cps)
       hdrsz (52 + 32 * #segs)
       _ (hdrsz > foff ? (scare 'link-bare-headers hdrsz))
       glo (ldsyms objs)
       ; -- the board's absolutes, (name value), pinned first: the brackets below override them
       _ (foldl (\ _ p (pin glo <p [<>p 0], 0)) 0 pns)
       ; -- the copied region's brackets
       _ (<cps @ (_ . dv . da . df . dm . _)
          (pins glo "__data_start__" [dv 0]
                    "__data_end__"   [(dv + df) 0]
                    "__data_load__"  [(fladdr da) 0]
                    "__bss_start__"  [(dv + <cps 7) 0]
                    "__bss_end__"    [(dv + dm) 0]))
       ; -- the file bytes from org, .bss excluded, for a boot rom's length field
       _ (last plan @ pN
            (pin glo "__load_size__" [(pN 2 + pN 3 - foff) 0]))
       ; e_entry is for tools: the core takes the vector table
       ent (glo "_start" @ e (two? e ? <e org))
       ; the nif bracket: lpos's start is before the first section's alignment pad, so align it
       nif (lpos 'nifs @ r (two? r ? r [org org 0]))
       n0 (ld-align (ld-lane0 objs 'nifs @ s (two? s ? (s 3) 1)) <nif)
       relbox (rel? ? {0 ()})    ; the emit-relocs sites
       ; .bss's bounds, where no copied region brackets them, answered to a name that asks
       xt (ld-extents objs @ t (lpos 'bss @ q (two? q ? (pin t "__bss" [<q (<q + q 2)]) t)))
       cx [glo n0 (<nif + nif 2) org org relbox (mach = 243) (ld-rel32 mach) be xt ()]
       body (: (go rs fp acc)
                (atom? rs ? [fp acc]
                   (: r <rs
                      pad (fp < r 2 ? [(ld-zeros (r 2 - fp))])
                      e (foldl (a \ l \ ldemit cx l <a objs >a)
                               [(r 1)] (filter (!== 'bss) (r 5)))
                      (go >rs (r 2 + r 7) (acc + pad + >e))))   ; the whole span: an empty lane still lays its pad
               (go plan foff ()))
       fend <body  pieces <>body
       ; -- the section headers and symbol table, past every loaded byte, one header per lane
       shl0 (filter (l \ elem l (ld-uselanes objs)) maplanes)
       ; with relocations, a named lane folds into the contiguous header before it with the same
       ; flags, as a loader may relocate only known section names. -> ((lane addr off flags size) ..)
       secs (: (go ls acc)
                (atom? ls ? (rev acc)
                   (: l <ls q (peep lpos l '(0 0 0))
                      p (two? acc ? <acc)
                      fl (ld-secflags (ld-homeof objs l))
                      (rel? && !(elem l '(text rodata data bss)) && two? p
                       && p 3 = fl && p 1 + p 4 = <q ?
                          (go >ls ([<p (p 1) (p 2) fl (p 4 + q 2)] . >acc))
                          (go >ls ([l <q <>q fl (q 2)] . acc)))))
               (go shl0 ()))
       shl (map cap secs)
       lanesx ({} @ t (foldl (\ i l (pin t l i, i + 1)) 1 shl, t))
       st (ldstab objs glo lanesx elf-sym32 16)
       ; -- the abs32 sites by lane, each an Elf32_Rel R_ARM_ABS32 against symbol 0 (value 0),
       ; so S + A and a load delta agree. no shf_alloc.
       rsites (sort (rel? ? (relbox 0)))
       (rlane v) (: (go es) (atom? es ? ()
                               (<es @ e
                                  ((e 1) <= v < (e 1) + (e 4) ? <e (go >es))))
                    (go secs))
       rgrp (foldl (\ t v (rlane v @ l (l ? (pin t l (peep t l () + [v])) t))) {} rsites)
       rlanes (filter (l \ two? (rgrp l)) shl)
       nr #rlanes
       shstr (o-strtab (map ld-lanenm shl + '(".symtab" ".strtab" ".shstrtab")
                        + map (l \ ".rel" + ld-lanenm l) rlanes))
       (snm k) (<>shstr k)
       nl #shl
       symo (ld-align 4 fend) symz #<st
       stro (symo + symz) strz #<>st
       ssto (stro + strz) sstz #<shstr
       relo (ld-align 4 (ssto + sstz))
       relbs (map (l \ catall (map (v \ catall [(le32 v) (le32 2)]) (rgrp l))) rlanes)
       reloffs (: (go bs cur acc) (atom? bs ? acc (go >bs (cur + #<bs) (acc + [cur])))
                  (go relbs relo ()))
       relsz (foldl (\ a b (a + #b)) 0 relbs)
       shto (ld-align 4 (relo + relsz))
       sht (catall ([(elf-shdr32 0 0 0 0 0 0 0 0 0 0)]                        ; the reserved null header
                    + o-mapi (\ i e (elf-shdr32 (snm i) (<e == 'bss ? 8 1) (e 3)
                                                (e 1) (e 2) (e 4) 0 0 4 0))
                             secs
                    + [(elf-shdr32 (snm nl) 2 0 0 symo symz (nl + 2) (st 2) 4 16)    ; link=.strtab
                       (elf-shdr32 (snm (nl + 1)) 3 0 0 stro strz 0 0 1 0)
                       (elf-shdr32 (snm (nl + 2)) 3 0 0 ssto sstz 0 0 1 0)]
                    + o-mapi (\ i l (elf-shdr32 (snm (nl + 3 + i)) 9 64 0           ; sht_rel, shf_info_link
                                                (reloffs i) #(relbs i)
                                                (nl + 1) (peep lanesx l 0) 4 8))
                             rlanes))
       hdr (elf32-hdrn 2 ent mach (mach = 83 ? (ld-avrflags objs) (elf32-eflags target)) [shto (nl + 4 + nr) (nl + 3)]
                       (map (g \ elf32-phdr 1 (g 5) (g 2) <g (g 1) (g 3) (g 4) 4096) segs))
       (elf-order mach
        (hdr . ([(ld-zeros (foff - hdrsz))] + pieces
                + [(ld-zeros (symo - fend)) <st <>st <shstr
                   (ld-zeros (relo - (ssto + sstz)))]
                + relbs
                + [(ld-zeros (shto - (relo + relsz))) sht]))))

   ; set byte i of a piece, a text or a byte list
   (ld-brand p i v)
    (string? p ? (snip p 0 i + string v + snip p (i + 1) #p)
       (: (go k l) (k = i ? (v . >l) (<l . (go (k + 1) >l))) (go 0 p)))

   ; write a piece list to a file: texts pass through, byte lists as casks. unlinked first,
   ; as a running binary refuses writing (ETXTBSY) and keeps its old inode.
   ; -> bytes written | open's error nom ('enoent ..); test with nom?, as zero bytes is falsy too.
   (ld-write path ps)
    (: _ (unlink path)
       q (open path "w")
       (go l n) (atom? l ? (close q, n)
                   (<l @ p
                      (say q (string? p ? p (cask p)),
                       go >l (n + #p))))
       (hot? q ? (go ps 0) q)))
) ; module 'holo
