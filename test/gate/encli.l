; test/gate/encli.l -- test/uuencli.l's immediate load on every register and its 32 values: the
; kernel's bytes, the laid bytes and holo's agree, and llvm-mc's decoder reads the laid bytes back
; as the instruction they encode. loads after test/00-init.l, test/uu.l, test/uuenc.l and
; test/uuencli.l; answers "encli: N / N PASS" and "enclillvm: N / N PASS", or the misses.
; ENCVER_NOLLVM set skips llvm-mc
(: U (cite 'uu) enc (U 'lof 'xlenc) H (cite 'holo)
   hr '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   r64 ["rax" "rcx" "rdx" "rbx" "rsp" "rbp" "rsi" "rdi" "r8" "r9" "r10" "r11" "r12" "r13" "r14" "r15"]
   r32 ["eax" "ecx" "edx" "ebx" "esp" "ebp" "esi" "edi" "r8d" "r9d" "r10d" "r11d" "r12d" "r13d" "r14d" "r15d"]
   vals [0 1 60 127 128 255 1000000 2147483647 2147483648 4294967295
         -1 -2 -128 -129 -1000000 -2147483648
         4294967296 4294967297 8589934591 1099511627776 -1099511627776 9223372036854775807
         -9223372036854775808 -2147483649 -4294967296 -4294967297 1311768467463790320
         -1311768467463790320 4611686018427387904 -4611686018427387904 9223372034707292160
         -9223372032559808513]
   (pw k) (k = 0 ? 1 (2 * pw (k - 1)))
   (bits n k) (map (i \ (n // pw (k - 1 - i)) % 2 = 1 ? 'true 'false) ^k)
   (vb v) (map (k \ ((v < 0 ? (v + pw 64) v) // pw (8 * k)) % 256) ^8)
   (val bs) (foldl (\ a b (2 * a + (b == 'true ? 1 0))) 0 bs)
   (lbytes v) (v @ ('in 'lcons _ x t) (val >>x . lbytes t) ())
   (kbits v) (v @ ['na f b] (kbits f + [b]) ())
   (kbytes v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (val (kbits x) . kbytes t) ())
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   (hex bs) (string (catmap (b \ [(hexdig (b // 16)) (hexdig (b % 16))]) bs))
   (hx b) ("0x" + hex [b])
   cases (catmap (d \ map (v \ [d v]) vals) ^16)
   (lw bs) ('in . 'xword . map (b \ 'in . 'xby . bits b 8) bs)
   (kw bs) ('xword . map (b \ 'xby . bits b 8) bs)
   laid (map (c \ (: bs (vb (c 1))
                    (lbytes (enc ('in . 'xreg . bits (c 0) 4) ['in 'xlquad (lw (snip bs 0 4)) (lw (snip bs 4 8))]))))
             cases)

   ; --- kernel = laid = holo ---
   (kernel c) (: bs (vb (c 1))
                 (kbytes (U 'vof 0 ['xlenc ('xreg . bits (c 0) 4) ['xlquad (kw (snip bs 0 4)) (kw (snip bs 4 8))]])))
   (holo c) (H 'holo-hex 'x64 [['li (hr (c 0)) (c 1)]])
   kbad (filter (i \ (: c (cases i) l (laid i) (l != kernel c || (lit? H && hex l != holo c)))) ^#cases)
   _ (each (snip kbad 0 8) (i \ puts ("FAIL " + show (cases i) + " laid " + hex (laid i) + "\n")))
   _ (puts ("encli: " + show (#cases - #kbad) + " / " + show #cases + (() = kbad ? " PASS\n" " FAIL\n")))

   ; --- llvm-mc reads the laid bytes back: AT&T, a zero-extending movl, a sign-extending movq, a movabsq ---
   (want c) (: d (c 0) v (c 1)
               (0 <= v && v < pw 32 ? ("movl $" + show v + ", %" + r32 d)
                ((0 - pw 31) <= v && v < 0 ? ("movq $" + show v + ", %" + r64 d)
                 ("movabsq $" + show v + ", %" + r64 d))))
   nollvm (getenv "ENCVER_NOLLVM" @ e (string? e && 0 < #e))
   f "out/.enclillvm.txt"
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
   _ (nollvm ? 0 (puts (ok ? ("enclillvm: " + show #cases + " / " + show #cases + " PASS\n")
                ("enclillvm: llvm-mc rc " + show <r + ", " + show #gs + " decoded of " + show #cases + ", " + show #bad + " wrong FAIL\n"))))
 (ok && () = kbad ? 0 (quit 1)))
