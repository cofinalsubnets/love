; test/gate/encmem.l -- test/uuencmem.l's base+disp load and store on both ops, every data and
; base register and its 20 offsets: the kernel's bytes, the laid bytes and holo's agree, and
; llvm-mc's decoder reads the laid bytes back as the instruction they encode. loads after
; test/00-init.l, test/uu.l, test/uuenc.l and test/uuencmem.l; answers "encmem: N / N PASS" and
; "encmemllvm: N / N PASS", or the misses. ENCVER_NOLLVM set skips llvm-mc
(: U (cite 'uu) enc (U 'lof 'xmenc) H (cite 'holo)
   hr '(r0 r1 r2 r3 sp r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14)
   r64 ["rax" "rcx" "rdx" "rbx" "rsp" "rbp" "rsi" "rdi" "r8" "r9" "r10" "r11" "r12" "r13" "r14" "r15"]
   offs [0 1 -1 8 -8 100 -100 127 -127 128 -128 -129 255 -256 4096 -4096 100000 -100000 2000000000 -2000000000]
   (pw k) (k = 0 ? 1 (2 * pw (k - 1)))
   (bits n k) (map (i \ (n // pw (k - 1 - i)) % 2 = 1 ? 'true 'false) ^k)
   (u32 off) (off < 0 ? (off + 4294967296) off)
   (wb off) (map (k \ (u32 off // pw (8 * k)) % 256) ^4)
   (val bs) (foldl (\ a b (2 * a + (b == 'true ? 1 0))) 0 bs)
   (lbytes v) (v @ ('in 'lcons _ x t) (val >>x . lbytes t) ())
   (kbits v) (v @ ['na f b] (kbits f + [b]) ())
   (kbytes v) (v @ ['na ['na ['na ['nv 'lcons] _] x] t] (val (kbits x) . kbytes t) ())
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   (hex bs) (string (catmap (b \ [(hexdig (b // 16)) (hexdig (b % 16))]) bs))
   (hx b) ("0x" + hex [b])
   cases (catmap (o \ catmap (d \ catmap (b \ map (f \ [o d b f]) offs) ^16) ^16) '(xmld xmst))
   laid (map (c \ lbytes (enc ['in (c 0)] ('in . 'xreg . bits (c 1) 4) ('in . 'xreg . bits (c 2) 4)
                              ('in . 'xmword . map (b \ 'in . 'xby . bits b 8) (wb (c 3)))))
             cases)

   ; --- kernel = laid = holo ---
   (kernel c) (kbytes (U 'vof 0 ['xmenc (c 0) ('xreg . bits (c 1) 4) ('xreg . bits (c 2) 4)
                                    ('xmword . map (b \ 'xby . bits b 8) (wb (c 3)))]))
   (holo c) (: r (hr (c 1)) q (hr (c 2)) off (c 3)
               (H 'holo-hex 'x64 (c 0 == 'xmld ? [['ld r q off]] [['st q off r]])))
   kbad (filter (i \ (: c (cases i) l (laid i) (l != kernel c || (lit? H && hex l != holo c)))) ^#cases)
   _ (each (snip kbad 0 8) (i \ puts ("FAIL " + show (cases i) + " laid " + hex (laid i) + "\n")))
   _ (puts ("encmem: " + show (#cases - #kbad) + " / " + show #cases + (() = kbad ? " PASS\n" " FAIL\n")))

   ; --- llvm-mc reads the laid bytes back: AT&T, the memory operand disp(%base) ---
   (mem c) ((c 3 = 0 ? "" (show (c 3))) + "(%" + r64 (c 2) + ")")
   (want c) (c 0 == 'xmld ? ("movq " + mem c + ", %" + r64 (c 1)) ("movq %" + r64 (c 1) + ", " + mem c))
   nollvm (getenv "ENCVER_NOLLVM" @ e (string? e && 0 < #e))
   f "out/.encmemllvm.txt"
   p (open f "w")
   _ (each laid (l \ say p (join " " (map hx l) + "\n")))
   _ (close p)
   r (nollvm ? [0 ""] (hark ["sh" "-c" ("llvm-mc --disassemble -triple=x86_64 " + f + " 2>&1")]))
   got (filter (l \ two? l && <l != ".text") (map words (lines (>r @ (s && string? s) s ""))))
   gs (map (w \ join " " w) got)
   bad (filter (i \ gs i != want (cases i)) ^(min #cases #gs))
   _ (each (snip bad 0 8) (i \ puts ("FAIL " + show (cases i) + " want " + want (cases i) + " got " + gs i + "\n")))
   ok (nollvm || <r = 0 && #gs = #cases && () = bad)
   _ (nollvm ? 0 (puts (ok ? ("encmemllvm: " + show #cases + " / " + show #cases + " PASS\n")
                ("encmemllvm: llvm-mc rc " + show <r + ", " + show #gs + " decoded of " + show #cases + ", " + show #bad + " wrong FAIL\n"))))
 (ok && () = kbad ? 0 (quit 1)))
