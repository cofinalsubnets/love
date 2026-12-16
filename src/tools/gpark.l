; src/tools/gpark.l -- the group lane's park and the glaze's tally as bytes: glaze.l's gpark and gtally
; assembled per target, laid into out/lib/gpark_gen.h by love0 in the build. their only addresses
; are their own labels and g's reach, so the bytes run wherever the link puts them. glaze and the
; backends load from source, so the bytes follow the tree, not the love that lays them
(:
   _ (borrow "src/love/holo/x64.l")
   _ (borrow "src/love/holo/a64.l")
   _ (borrow "src/love/holo/rv64.l")
   _ (borrow "src/love/boot/glaze.l")
   G (cite 'glaze)
   A (cite 'holo 'assemble)
   rows [['x64 "defined(__x86_64__)"] ['a64 "defined(__aarch64__)"] ['rv64 "defined(__riscv) && (!defined(__riscv_xlen) || __riscv_xlen == 64)"]]
   (bytes f t) (A t (G f t) 'bytes)
   dg "0123456789abcdef"
   (hx n) ("0x" + snip dg (n // 16) (n // 16 + 1) + snip dg (n % 16) (n % 16 + 1))
   (lines l) (atom? l ? ()
                (: n (#l < 16 ? #l 16)
                   (("    \".byte " + join "," (map hx (take n l)) + "\\n\"\n") . lines (drop n l))))
   (arm r) (: t <r m (r 1)
      (cats ["#" (t = 'x64 ? "if" "elif") " " m "\n"
            "__asm__(\".text\\n.balign 16\\n.globl \" GparkSym \"\\n\" GparkSym \":\\n\"\n"
            (cats (lines (bytes 'gpark t)))
            "    \".balign 16\\n.globl \" GtallySym \"\\n\" GtallySym \":\\n\"\n"
            (cats (lines (bytes 'gtally t))) "    );\n"]))
   gpark-h (cats ["// gpark_gen.h -- laid by src/tools/gpark.l in the build, from glaze.l's gpark and gtally. edit those.\n"
                  (cats (map arm rows)) "#endif\n"])
   gpark-ok (all (r \ 0 < #(bytes 'gpark <r) && 0 < #(bytes 'gtally <r)) rows))
