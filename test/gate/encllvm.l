; test/gate/encllvm.l -- the laid uu encoder (test/uuenc.l) read back by llvm-mc's x86-64
; decoder: every op and register pair disassembles to the instruction it encodes. loads after
; test/00-init.l, test/uu.l and test/uuenc.l; answers "encllvm: N / N PASS" or the misses
(: enc ((cite 'uu) 'lof 'xeenc)
   ops '((xemov "mov") (xeadd "add") (xesub "sub") (xeand "and") (xeor "or") (xexor "xor") (xecmp "cmp"))
   r64 ["rax" "rcx" "rdx" "rbx" "rsp" "rbp" "rsi" "rdi" "r8" "r9" "r10" "r11" "r12" "r13" "r14" "r15"]
   r32 ["eax" "ecx" "edx" "ebx" "esp" "ebp" "esi" "edi" "r8d" "r9d" "r10d" "r11d" "r12d" "r13d" "r14d" "r15d"]
   (bytes v) (v @ ('in 'lcons _ x t) (x . bytes t) ())
   (hexdig k) (k < 10 ? (48 + k) (87 + k))
   (hx b) ("0x" + string [(hexdig (b // 16)) (hexdig (b % 16))])
   cases (catmap (o \ catmap (d \ map (s \ [o d s]) ^16) ^16) ops)
   ; xor r,r is the 32-bit zeroing form; the rest are the 64-bit r/m, reg form, AT&T src first
   (want c) (: o (c 0) d (c 1) s (c 2)
               (<o == 'xexor && d = s ? ("xorl %" + r32 s + ", %" + r32 d)
                                      (o 1 + "q %" + r64 s + ", %" + r64 d)))
   f "out/.encllvm.txt"
   p (open f "w")
   _ (each cases (c \ say p (join " " (map hx (bytes (enc ['in <(c 0)] (c 1) (c 2)))) + "\n")))
   _ (close p)
   r (hark ["sh" "-c" ("llvm-mc --disassemble -triple=x86_64 " + f + " 2>&1")])
   got (filter (l \ two? l && <l != ".text") (map words (lines (>r @ (s && string? s) s ""))))
   gs (map (w \ join " " w) got)
   bad (filter (i \ gs i != want (cases i)) ^(min #cases #gs))
   _ (each (snip bad 0 8) (i \ puts ("FAIL " + show (cases i) + " want " + want (cases i) + " got " + gs i + "\n")))
 (? (<r = 0 && #gs = #cases && () = bad)
    (puts ("encllvm: " + show #cases + " / " + show #cases + " PASS\n"))
    (: _ (puts ("encllvm: llvm-mc rc " + show <r + ", " + show #gs + " decoded of " + show #cases + ", " + show #bad + " wrong FAIL\n"))
     (quit 1))))
