; test/gate/encver.l -- test/uuenc.l's encoder on all 1792 ops and register pairs: the kernel's
; bytes, the laid bytes and holo's agree, and llvm-mc's x86-64 decoder reads the laid bytes back
; as the instruction they encode. loads after test/00-init.l, test/uu.l and test/uuenc.l;
; answers "encver: N / N PASS" and "encllvm: N / N PASS", or the misses
(: U (cite 'uu) enc (U 'lof 'xeenc) H (cite 'holo)
   ops '((xemov "mov" m) (xeadd "add" a) (xesub "sub" a) (xeand "and" a) (xeor "or" a) (xexor "xor" a) (xecmp "cmp" m))
   ; holo's registers by hardware number, and the decoder's names at 64 and 32 bits
   hr '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   r64 ["rax" "rcx" "rdx" "rbx" "rsp" "rbp" "rsi" "rdi" "r8" "r9" "r10" "r11" "r12" "r13" "r14" "r15"]
   r32 ["eax" "ecx" "edx" "ebx" "esp" "ebp" "esi" "edi" "r8d" "r9d" "r10d" "r11d" "r12d" "r13d" "r14d" "r15d"]
   (pw k) (k = 0 ? 1 (2 * pw (k - 1)))
   (bits n k) (map (i \ (n // pw (k - 1 - i)) % 2 = 1 ? 'true 'false) ^k)
   (val bs) (foldl (\ a b (2 * a + (b == 'true ? 1 0))) 0 bs)
   (bytes v) (v @ ('in 'lcons _ x t) (val >>x . bytes t) ())
   (kbits v) (v @ ['na f b] (kbits f + [b]) ())
   (kbytes v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (val (kbits x) . kbytes t) ())
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   (hex bs) (string (catmap (b \ [(hexdig (b // 16)) (hexdig (b % 16))]) bs))
   (hx b) ("0x" + hex [b])
   cases (catmap (o \ catmap (d \ map (s \ [o d s]) ^16) ^16) ops)
   laid (map (c \ bytes (enc ['in <(c 0)] ('in . 'xreg . bits (c 1) 4) ('in . 'xreg . bits (c 2) 4))) cases)

   ; --- kernel = laid = holo ---
   (holo c) (: o (c 0) r (hr (c 1)) q (hr (c 2)) m (name (o 1))
               (H 'holo-hex 'x64 (o 2 == 'a ? [[m r r q]] [[m r q]])))
   kbad (filter (i \ (: c (cases i) l (laid i)
                      (l != kbytes (U 'vof 0 ['xeenc <(c 0) ('xreg . bits (c 1) 4) ('xreg . bits (c 2) 4)]) || (lit? H && hex l != holo c))))
                ^#cases)
   _ (each (snip kbad 0 8) (i \ puts ("FAIL " + show (cases i) + " laid " + hex (laid i) + "\n")))
   _ (puts ("encver: " + show (#cases - #kbad) + " / " + show #cases + (() = kbad ? " PASS\n" " FAIL\n")))

   ; --- llvm-mc reads the laid bytes back. xor r,r is the 32-bit zeroing form; the rest the
   ; 64-bit r/m, reg form, AT&T src first ---
   (want c) (: o (c 0) d (c 1) s (c 2)
               (<o == 'xexor && d = s ? ("xorl %" + r32 s + ", %" + r32 d)
                                      (o 1 + "q %" + r64 s + ", %" + r64 d)))
   ; ENCVER_NOLLVM set: the box has no llvm-mc, and the lane says so
   nollvm (getenv "ENCVER_NOLLVM" @ e (string? e && 0 < #e))
   f "out/.encllvm.txt"
   p (open f "w")
   _ (each laid (l \ say p (join " " (map hx l) + "\n")))
   _ (close p)
   r (nollvm ? [0 ""] (hark ["sh" "-c" ("llvm-mc --disassemble -triple=x86_64 " + f + " 2>&1")]))
   got (filter (l \ two? l && <l != ".text") (map words (lines (>r @ (s && string? s) s ""))))
   gs (map (w \ join " " w) got)
   bad (filter (i \ gs i != want (cases i)) ^(min #cases #gs))
   _ (each (snip bad 0 8) (i \ puts ("FAIL " + show (cases i) + " want " + want (cases i) + " got " + gs i + "\n")))
   ok (nollvm || <r = 0 && #gs = #cases && () = bad)
   _ (nollvm ? 0 (puts (ok ? ("encllvm: " + show #cases + " / " + show #cases + " PASS\n")
                ("encllvm: llvm-mc rc " + show <r + ", " + show #gs + " decoded of " + show #cases + ", " + show #bad + " wrong FAIL\n"))))
 (ok && () = kbad ? 0 (quit 1)))
