; test/gate/encver.l -- the laid uu x86-64 encoders: test/uuenc.l's seven ops on every register
; pair, test/uuencmem.l's base+disp load and store on every data and base register at 20 offsets,
; test/uuencli.l's immediate load on every register at 32 values. on each case the kernel's bytes,
; the laid bytes and holo's agree, and llvm-mc's decoder reads the laid bytes back as the
; instruction they encode. loads after test/00-init.l, test/uu.l and those three; answers
; "NAME: N / N PASS" and "NAMEllvm: N / N PASS" for encver, encmem and encli, or the misses.
; ENCVER_NOLLVM set: the box has no llvm-mc, and the lane says so
(: U (cite 'uu) H (cite 'holo)
   ; holo's registers by hardware number, and the decoder's names at 64 and 32 bits
   hr '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   r64 ["rax" "rcx" "rdx" "rbx" "rsp" "rbp" "rsi" "rdi" "r8" "r9" "r10" "r11" "r12" "r13" "r14" "r15"]
   r32 ["eax" "ecx" "edx" "ebx" "esp" "ebp" "esi" "edi" "r8d" "r9d" "r10d" "r11d" "r12d" "r13d" "r14d" "r15d"]
   (pw k) (k = 0 ? 1 (2 * pw (k - 1)))
   (bits n k) (map (i \ (n // pw (k - 1 - i)) % 2 = 1 ? 'true 'false) ^k)
   (val bs) (foldl (\ a b (2 * a + (b == 'true ? 1 0))) 0 bs)
   (lbytes v) (v @ ('in 'lcons _ x t) (val >>x . lbytes t) ())
   (kbits v) (v @ ['na f b] (kbits f + [b]) ())
   (kbytes v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (val (kbits x) . kbytes t) ())
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   (hex bs) (string (catmap (b \ [(hexdig (b // 16)) (hexdig (b % 16))]) bs))
   (hx b) ("0x" + hex [b])
   (lreg r) ('in . 'xreg . bits r 4)
   (kreg r) ('xreg . bits r 4)
   (lword bs) ('in . 'xword . map (b \ 'in . 'xby . bits b 8) bs)
   (kword bs) ('xword . map (b \ 'xby . bits b 8) bs)
   nollvm (getenv "ENCVER_NOLLVM" @ e (string? e && 0 < #e))

   ; one encoder: kernel = laid = holo, then llvm-mc reads the laid bytes back. 1 when both hold
   (judge nm lv cases laid kernel holo want)
     (: kbad (filter (i \ (: c (cases i) l (laid i) (l != kernel c || (lit? H && hex l != holo c)))) ^#cases)
        _ (each (snip kbad 0 8) (i \ puts ("FAIL " + show (cases i) + " laid " + hex (laid i) + "\n")))
        _ (puts (nm + ": " + show (#cases - #kbad) + " / " + show #cases + (() = kbad ? " PASS\n" " FAIL\n")))
        f ("out/." + lv + ".txt")
        p (open f "w")
        _ (each laid (l \ say p (join " " (map hx l) + "\n")))
        _ (close p)
        r (nollvm ? [0 ""] (hark ["sh" "-c" ("llvm-mc --disassemble -triple=x86_64 " + f + " 2>&1")]))
        ; llvm-mc says an imm's hex after a #
        got (filter (l \ two? l && <l != ".text") (map (l \ words (l @ (a + "#" + b) a l)) (lines (>r @ (s && string? s) s ""))))
        gs (map (w \ join " " w) got)
        bad (filter (i \ gs i != want (cases i)) ^(min #cases #gs))
        _ (each (snip bad 0 8) (i \ puts ("FAIL " + show (cases i) + " want " + want (cases i) + " got " + gs i + "\n")))
        ok (nollvm || <r = 0 && #gs = #cases && () = bad)
        _ (nollvm ? 0 (puts (ok ? (lv + ": " + show #cases + " / " + show #cases + " PASS\n")
                     (lv + ": llvm-mc rc " + show <r + ", " + show #gs + " decoded of " + show #cases + ", " + show #bad + " wrong FAIL\n"))))
        (ok && () = kbad ? 1 0))

   ; --- reg-direct: AT&T src first; xor r,r is the 32-bit zeroing form, the rest 64-bit r/m, reg ---
   ops '((xemov "mov" m) (xeadd "add" a) (xesub "sub" a) (xeand "and" a) (xeor "or" a) (xexor "xor" a) (xecmp "cmp" m))
   ve (U 'lof 'xeenc)
   vc (catmap (o \ catmap (d \ map (s \ [o d s]) ^16) ^16) ops)
   vl (map (c \ lbytes (ve ['in <(c 0)] (lreg (c 1)) (lreg (c 2)))) vc)
   (vk c) (kbytes (U 'vof 0 ['xeenc <(c 0) (kreg (c 1)) (kreg (c 2))]))
   (vh c) (: o (c 0) r (hr (c 1)) q (hr (c 2)) m (name (o 1))
             (H 'holo-hex 'x64 (o 2 == 'a ? [[m r r q]] [[m r q]])))
   (vw c) (: o (c 0) d (c 1) s (c 2)
             (<o == 'xexor && d = s ? ("xorl %" + r32 s + ", %" + r32 d) (o 1 + "q %" + r64 s + ", %" + r64 d)))

   ; --- base+disp: the memory operand disp(%base) ---
   me (U 'lof 'xmenc)
   offs [0 1 -1 8 -8 100 -100 127 -127 128 -128 -129 255 -256 4096 -4096 100000 -100000 2000000000 -2000000000]
   (wb off) (map (k \ ((off < 0 ? (off + 4294967296) off) // pw (8 * k)) % 256) ^4)
   mc (catmap (o \ catmap (d \ catmap (b \ map (f \ [o d b f]) offs) ^16) ^16) '(xmld xmst))
   ml (map (c \ lbytes (me ['in (c 0)] (lreg (c 1)) (lreg (c 2)) (lword (wb (c 3))))) mc)
   (mk c) (kbytes (U 'vof 0 ['xmenc (c 0) (kreg (c 1)) (kreg (c 2)) (kword (wb (c 3)))]))
   (mh c) (: r (hr (c 1)) q (hr (c 2)) off (c 3)
             (H 'holo-hex 'x64 (c 0 == 'xmld ? [['ld r q off]] [['st q off r]])))
   (mem c) ((c 3 = 0 ? "" (show (c 3))) + "(%" + r64 (c 2) + ")")
   (mw c) (c 0 == 'xmld ? ("movq " + mem c + ", %" + r64 (c 1)) ("movq %" + r64 (c 1) + ", " + mem c))

   ; --- the immediate load: a zero-extending movl, a sign-extending movq, a movabsq ---
   le (U 'lof 'xlenc)
   vals [0 1 60 127 128 255 1000000 2147483647 2147483648 4294967295
         -1 -2 -128 -129 -1000000 -2147483648
         4294967296 4294967297 8589934591 1099511627776 -1099511627776 9223372036854775807
         -9223372036854775808 -2147483649 -4294967296 -4294967297 1311768467463790320
         -1311768467463790320 4611686018427387904 -4611686018427387904 9223372034707292160
         -9223372032559808513]
   (vb v) (map (k \ ((v < 0 ? (v + pw 64) v) // pw (8 * k)) % 256) ^8)
   lc (catmap (d \ map (v \ [d v]) vals) ^16)
   ll (map (c \ (: bs (vb (c 1)) (lbytes (le (lreg (c 0)) ['in 'xlquad (lword (snip bs 0 4)) (lword (snip bs 4 8))])))) lc)
   (lk c) (: bs (vb (c 1)) (kbytes (U 'vof 0 ['xlenc (kreg (c 0)) ['xlquad (kword (snip bs 0 4)) (kword (snip bs 4 8))]])))
   (lh c) (H 'holo-hex 'x64 [['li (hr (c 0)) (c 1)]])
   (lw c) (: d (c 0) v (c 1)
             (0 <= v && v < pw 32 ? ("movl $" + show v + ", %" + r32 d)
              ((0 - pw 31) <= v && v < 0 ? ("movq $" + show v + ", %" + r64 d)
               ("movabsq $" + show v + ", %" + r64 d))))

   a1 (judge "encver" "encllvm" vc vl vk vh vw)
   a2 (judge "encmem" "encmemllvm" mc ml mk mh mw)
   a3 (judge "encli" "enclillvm" lc ll lk lh lw)
 (a1 + a2 + a3 = 3 ? 0 (quit 1)))
