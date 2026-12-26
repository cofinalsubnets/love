; src/apps/moon/moon.l -- the C compiler's driver: lex -> cpp -> parse -> gen -> the holo book.
;   mooncc [-c] [-I dir] [-D name[=val]] [-o out] in.c|in.o|lib.a ..
; -c lays objects; without it every input links (holo's link.l) with crt0 and the runtime. our
; headers are the only standard set. advisory gcc flags ride through (tol?); a link owing libc
; symbols pulls moonlibc + lm + sys by need, unless -nostdlib. errors exit 1, usage 2. moon-main
; quits with the status; moon-run answers it, for a caller in the image.
(module 'moon
(borrow '(kore cli))
(borrow 'holo) ; the assembler module: asm-text, arbytes, the linker
(borrow '(gz hashes zstd tree))

(borrow 'posix)
(borrow 'glob) ; match and ones, under the wildcard
(borrow 'path) ; lastslash, under cdir
(borrow 'bytes)

(:
   ; the directory portion of a path (up to and including the last '/'), or ""
   (cdir path) (lastslash path @ d (0 < d ? (snip path 0 d) ""))
   ; the toolchain slice's place in the tree, spelled once
   mtree "src/apps/moon/"
   ; the toolchain roots, in order: the dev tree off the cwd, then the installed nest beside the
   ; binary (../lib/love/moon/). read at each call, never bound: a baked image would keep the path
   (mseat _) (selfpath 0 @ x
                (string? x && "\(cdir x)../lib/love/moon/"))
   (mroots _) (mseat () @ s (string? s ? [mtree s] [mtree]))
   (oursinc _) (map (r \ "\(r)include/") (mroots ()))
   ; the runtime home: the first root that carries the sources, by read (core.c is in every link)
   (mhome _) (: (go rs) (? !(two? rs) ()
                           (two? (uread "\(<rs)lib/moonlibc/core.c")) <rs
                           (go >rs))
                (go (mroots ())))
   ; a read-only ustar walk: nom (prefix + name), size, body
   (ttxt s o k) (: (go i) (k <= i || s (o + i) = 0 ? i (go (i + 1)))
                   m (go 0)
                   (m ? (cask m @ c (pour c 0 s o m, string c)) ""))
   ; noms are "[./]<top>/apps/moon/..": strip the top
   (strip1 nom) (: s (nom @ ("./" + t) t nom)
                   m #s
                   (go i) (? (m <= i) ""
                             (s i = 47) (snip s (i + 1) m)
                             (go (i + 1)))
                   (go 0))
   (tarfiles s)                             ; -> [[nom body] ..], files only
    (: n #s
       (go o acc) (n < o + 512 || s o = 0 ? acc
                     (: nm (ttxt s o 100)
                        pf (ttxt s (o + 345) 155)
                        nom (#pf ? "\(pf)/\(nm)" nm)
                        sz (rdoct s (o + 124) 12)
                        k (s (o + 156))
                        acc2 (k = 48 || k = 0
                                ? (cask sz @ c (pour c 0 s (o + 512) sz,
                                                [nom (string c)] . acc))
                                acc)
                        (go (o + 512 + 512 * ((sz + 511) // 512)) acc2)))
       (go 0 ()))
   ; no nest on disk: the toolchain slice (include/ and lib/) the binary carries, as a table
   ; keyed by nest-relative path. () when nothing is carried (love0)
   (msub nom) (: rel (strip1 nom) sub (starts? rel mtree ? (snip rel #mtree #rel) "")
                 (starts? sub "include/" || starts? sub "lib/" ? sub))
   (mblob _)
    (tree-tar "moon" @ s
       (!(string? s) ? ()
          (foldl (a \ e \ msub <e @ sub (sub ? (pin a sub <>e) a)) {} (tarfiles s))))
   ; the first three of a name list, comma-joined, with a count of the rest
   (mfew ns)
    (: n #ns
       (go l k acc) (!(two? l) || 3 <= k ? acc
                       (go >l (k + 1) (0 < k ? "\(acc), \(<l)" <l)))
       s (go ns 0 "")
       (3 < n ? "\(s) (+\(n - 3) more)" s))
   ; #include resolver for a source dir + the -I list: "" searches the src dir, the cwd, then
   ; -I; <> the -I dirs; both end at our headers, unless -idirafter laid them among the -I
   ; already. vb, the carried source's table, in the same order. -> (1 text child-incf path)
   ; | (), the child resolving the hit's own quote includes
   (incload vb is srcdir name sys?)
    (: ours (filter (o \ !(elem o is)) (oursinc ()))
       dirs (sys? ? (is + ours) ([srcdir ""] + is + ours))
       (go ds) (!(two? ds) ? ()
                  (uread (<ds + name) @ r
                     (two? r ?
                        (cdir (<ds + name) @ hd
                           ; the resolved path keys cpp's header memo beside the text
                           [1 <>r (n2 \ s2 \ incload vb is hd n2 s2) (<ds + name)])
                        (go >ds))))
       r (go dirs)
       (? (two? r) r
          !vb ()
          ; the carried source: beside the includer, then our headers -- the disk walk's order
          (: k1 (pnorm (srcdir + name))
             h1 (!sys? && vb k1)
             (string? h1 ? [1 h1 (n2 \ s2 \ incload vb is (cdir k1) n2 s2) k1]
                (: k2 "include/\(name)"
                   h2 (vb k2)
                   (string? h2 ? [1 h2 (n2 \ s2 \ incload vb is (cdir k2) n2 s2) k2]))))))
   ; a -D as #define text: the first = becomes a space (-DX -> "X 1", -DF(x)=x -> "F(x) x",
   ; function-like since the ( stays glued)
   (eqsp d) (d @ (k + "=" + v) (k + " " + v) (d + " 1"))
   ; one line per entry keeps clexat's skew exact; a -U rides as ('u name), in line order, and
   ; an -include as ('i path), after them all
   (deftext ds) (foldl (a \ d \ (? (string? d) "\(a)#define \(eqsp d)\n" (<d = 'i) "\(a)#include \"\(<>d)\"\n"
                                    "\(a)#undef \(<>d)\n")) "" ds)
   ; -include f as gcc reads it: a relative f found from the cwd first, else by the include chain
   (fincs fs) (map (f \ ['i (0 < #f && f 0 != 47 && two? (uread f) ? (cwd 0 + "/" + f) f)]) fs)
   ; the -t names, spelled as the prel's arch-canon. the arch predefine rides the -D channel,
   ; so cpp stays target-blind
   (totgt s) (archof s @ t (t || udie 2 "cc: unknown target \(s)"))

   ; the arch predefines, both spellings where gcc gives two (pdclib asks `defined(__x86_64)`)
   (archdefs tgt)
   ; __CHAR_UNSIGNED__ where plain char is unsigned (parse.l's pchar), as gcc and clang predefine it
   (tgt @ 'a64                          '("__aarch64__" "__CHAR_UNSIGNED__")
          'rv64                        '("__riscv" "__riscv_xlen=64" "__CHAR_UNSIGNED__")
          'rv32                        '("__riscv" "__riscv_xlen=32" "__riscv_float_abi_soft" "__CHAR_UNSIGNED__" "__ILP32__")
          'xtensa                      '("__xtensa__" "__XTENSA__" "__XTENSA_EL__" "__XTENSA_CALL0_ABI__" "__XTENSA_SOFT_FLOAT__" "__CHAR_UNSIGNED__" "__ILP32__")
          ; o32, big-endian, soft float: plain char signed
          'mips                        '("__mips__" "__mips" "mips" "__mips=32" "__mips_isa_rev=2" "__MIPSEB__" "__MIPSEB" "_MIPSEB"
                                         "_MIPS_ISA=_MIPS_ISA_MIPS32" "_MIPS_ISA_MIPS32=32" "_ABIO32=1" "_MIPS_SIM=_ABIO32" "__mips_o32"
                                         "_MIPS_SZINT=32" "_MIPS_SZLONG=32" "_MIPS_SZPTR=32" "__mips_soft_float" "__ILP32__")
          ; avr5, as clang lays it for -mmcu=atmega32u4 bar the device's own name: plain char signed
          'avr                         '("__AVR" "__AVR__" "AVR" "__AVR_ARCH__=5" "__AVR_2_BYTE_PC__" "__AVR_HAVE_JMP_CALL__"
                                         "__AVR_HAVE_LPMX__" "__AVR_HAVE_MOVW__" "__AVR_HAVE_MUL__")
          'wasm                        '("__wasm__" "__wasm64__")   ; plain char signed, as wasm's C conventions (emcc)
          't32                         '("__arm__" "__arm" "__CHAR_UNSIGNED__" "__ILP32__" "__ARM_FP=14")   ; gcc's fpu bits: half, single, double
          't32sp                       '("__arm__" "__arm" "__CHAR_UNSIGNED__" "__ILP32__" "__ARM_FP=6")    ; no double: it is soft
          't32a                        '("__arm__" "__arm" "__CHAR_UNSIGNED__" "__ILP32__" "__ARM_EABI__" "__thumb__" "__thumb2__" "__ARM_FP=14")
          't16                         '("__arm__" "__arm" "__CHAR_UNSIGNED__" "__ARM_ARCH_6M__" "__ILP32__")   ; gcc's for -mcpu=cortex-m0
          ('i386 || 'i386m16)          '("__i386__" "__i386" "__ILP32__")
                                          '("__x86_64__" "__x86_64" "__amd64__" "__amd64"))
   ; an avr chip's own name as clang spells it: AT, then a letter past a digit upper case
   (avrdevdefs mc)
    (: d (string (mc || 'atmega32u4))
       (up i) (: c (d i) (0 < i && 48 <= d (i - 1) <= 57 && 97 <= c <= 122 ? (c - 32) c))
       [("__AVR_AT" + (string (map up (drop 2 ^#d))) + "__")])
   ; __CHAR_UNSIGNED__ follows the target and -f[un]signed-char
   (uchar? tgt uc) (uc @ 'u 1 's 0 (elem "__CHAR_UNSIGNED__" (archdefs tgt) ? 1 0))
   ; gcc's spelling of the -fstack-protector level
   (sspdefs sp) (sp @ 1 ["__SSP__=1"] 2 ["__SSP_STRONG__=2"] 3 ["__SSP_ALL__=3"] 4 ["__SSP_EXPLICIT__=4"] ())
   (chdefs tgt uc) (filter (d \ d != "__CHAR_UNSIGNED__") (archdefs tgt) + (uchar? tgt uc = 1 ? ["__CHAR_UNSIGNED__"] ()))
   ; the OS predefines: gcc's spellings but the unprefixed linux/unix, which collide with
   ; identifiers, and no __linux__: moonlibc's one binary meets every kernel, so a program finds
   ; an api by configure, not by the kernel's name. takes a flag's text or love-os's nom
   (toos s) ((string? s ? (name s) s) @
    'linux   'linux
    'inle    'linux      ; its processes speak linux's numbers, src/inle/sys.c's door: its own when it has one
    'none    'none
    'freebsd 'freebsd
    'netbsd  'netbsd
    'dragonfly 'dragonfly
             (udie 2 "cc: unknown os \(string s)"))
   ; the ground: main.c pins `love-os` per run, since one binary meets three kernels. read as
   ; data (a bare ref would fold the bake's absence in); unpinned owes a diagnostic, not a guess
   (host-os _)
    (elem 'love-os (names ()) && ev 'love-os @ n
       (nom? n ? (toos n)
                 (udie 2 "cc: cannot tell which kernel this is -- name one with -os")))
   ; an unnamed os is the one binary, whichever kernel runs it, never the host's: the host's
   ; kernel is pinned to the flags where a link takes it (a t32 love's)
   (osdefs os)
    (? !os '("__unix__" "__unix")
       (os @ 'none    ()
             'freebsd '("__FreeBSD__=14" "__unix__" "__unix")   ; stable/14, whose syscall.h the tables speak
             'netbsd  '("__NetBSD__" "__unix__" "__unix")
             'dragonfly '("__DragonFly__" "__unix__" "__unix")
             'linux   '("__unix__" "__unix")
                      (udie 2 "cc: no predefines for os \(os)")))
   ; what -mbranch-protection lays, as acle names it (gen.l's bprot): the a key, non-leaf
   (bpdefs bp) ((elem 'bti bp ? '("__ARM_FEATURE_BTI_DEFAULT=1")) + (elem 'pac bp ? '("__ARM_FEATURE_PAC_DEFAULT=1")))
   ; gcc's atomic predefines: a width's lock-free answer as gen lays it, 2 or 0 (t32 has no
   ; doubleword, t16 no exclusives)
   (atomws tgt) (tgt @ ('t16 || 'xtensa || 'mips || 'avr) () ('i386 || 'i386m16 || 'rv32) '(1 2 4) (_ && t32? tgt) '(1 2 4) '(1 2 4 8))
   (atomdefs tgt sw)
    (: ws (atomws tgt)
       tm (tmrow tgt)
       (lf n) (elem n ws ? "2" "0")
       ('("__ATOMIC_RELAXED=0" "__ATOMIC_CONSUME=1" "__ATOMIC_ACQUIRE=2" "__ATOMIC_RELEASE=3"
          "__ATOMIC_ACQ_REL=4" "__ATOMIC_SEQ_CST=5" "__GCC_ATOMIC_TEST_AND_SET_TRUEVAL=1")
        + map (p \ "__GCC_ATOMIC_\(<p)_LOCK_FREE=\(lf (p 1))")
                [["BOOL" 1] ["CHAR" 1] ["CHAR16_T" 2] ["CHAR32_T" 4] ["WCHAR_T" (sw ? 2 4)]
                 ["SHORT" 2] ["INT" (tmint tm)] ["LONG" (tmlong tm)] ["LLONG" (tmll tm)] ["POINTER" (tmptr tm)]]
        + map (n \ "__GCC_HAVE_SYNC_COMPARE_AND_SWAP_\(n)") ws))
   ; C11's conditional features (6.10.8.3): an absence only where it refuses; u"" is utf-16, U"" utf-32
   (featdefs tgt)
    ('("__STDC_UTF_16__=1" "__STDC_UTF_32__=1")
     + (elem tgt '(x64 a64 i386 rv64 rv32 t32a mips) ? () '("__STDC_NO_THREADS__=1"))
     + (elem 1 (atomws tgt) ? () '("__STDC_NO_ATOMICS__=1"))   ; a byte's rmw is what the rest lack
     + (tgt = 'avr ? '("__STDC_NO_COMPLEX__=1") ()))
   ; gcc's <stdint>/<limits>/<float.h> predefines, forked on word width and wchar, each gcc's
   ; value on that target. __LDBL_* answer double's: a long double lays as one. a -D wins.
   stdcommon
    ; __mooncc__ says the compiler, __moonlibc__ the libc; __moon__ (cc-defs) the dialect
    '("__mooncc__=1" "__moonlibc__=1"
      "__CHAR_BIT__=8" "__SCHAR_MAX__=0x7f" "__SHRT_MAX__=0x7fff"
      "__SCHAR_WIDTH__=8" "__SHRT_WIDTH__=16"
      "__LONG_LONG_MAX__=0x7fffffffffffffffLL" "__LONG_LONG_WIDTH__=64"
      "__ORDER_LITTLE_ENDIAN__=1234" "__ORDER_BIG_ENDIAN__=4321" "__ORDER_PDP_ENDIAN__=3412"
      "__BYTE_ORDER__=__ORDER_LITTLE_ENDIAN__" "__FLOAT_WORD_ORDER__=__ORDER_LITTLE_ENDIAN__"
      "__INT8_TYPE__=signed char" "__UINT8_TYPE__=unsigned char"
      "__INT8_MAX__=0x7f" "__UINT8_MAX__=0xff" "__INT8_C(c)=c" "__UINT8_C(c)=c"
      "__INT16_TYPE__=short int" "__UINT16_TYPE__=short unsigned int"
      "__INT16_MAX__=0x7fff" "__UINT16_MAX__=0xffff" "__INT16_C(c)=c" "__UINT16_C(c)=c"
      "__INT32_TYPE__=int" "__UINT32_TYPE__=unsigned int"
      "__INT32_MAX__=0x7fffffff" "__UINT32_MAX__=0xffffffffU"
      "__INT32_C(c)=c" "__UINT32_C(c)=c ## U"
      "__INT_LEAST8_TYPE__=signed char" "__UINT_LEAST8_TYPE__=unsigned char"
      "__INT_LEAST8_MAX__=0x7f" "__UINT_LEAST8_MAX__=0xff" "__INT_LEAST8_WIDTH__=8"
      "__INT_LEAST16_TYPE__=short int" "__UINT_LEAST16_TYPE__=short unsigned int"
      "__INT_LEAST16_MAX__=0x7fff" "__UINT_LEAST16_MAX__=0xffff" "__INT_LEAST16_WIDTH__=16"
      "__INT_LEAST32_TYPE__=int" "__UINT_LEAST32_TYPE__=unsigned int"
      "__INT_LEAST32_MAX__=0x7fffffff" "__UINT_LEAST32_MAX__=0xffffffffU" "__INT_LEAST32_WIDTH__=32"
      "__CHAR16_TYPE__=short unsigned int" "__CHAR32_TYPE__=unsigned int"
      "__WINT_TYPE__=unsigned int" "__WINT_MAX__=0xffffffffU" "__WINT_MIN__=0U" "__WINT_WIDTH__=32"
      "__SIZEOF_SHORT__=2" "__SIZEOF_FLOAT__=4" "__SIZEOF_WINT_T__=4"
      "__FLT_RADIX__=2"
      "__FLT_MANT_DIG__=24" "__FLT_DIG__=6" "__FLT_DECIMAL_DIG__=9"
      "__FLT_MIN_EXP__=(-125)" "__FLT_MIN_10_EXP__=(-37)" "__FLT_MAX_EXP__=128" "__FLT_MAX_10_EXP__=38"
      "__FLT_MIN__=1.17549435082228750796873653722224568e-38F"
      "__FLT_EPSILON__=1.19209289550781250000000000000000000e-7F"
      "__FLT_DENORM_MIN__=1.40129846432481707092372958328991613e-45F"
      "__FLT_NORM_MAX__=3.40282346638528859811704183484516925e+38F"
      "__FLT_HAS_DENORM__=1" "__FLT_HAS_INFINITY__=1" "__FLT_HAS_QUIET_NAN__=1"
      "__DBL_MANT_DIG__=53" "__DBL_DIG__=15" "__DBL_DECIMAL_DIG__=17"
      "__DBL_MIN_EXP__=(-1021)" "__DBL_MIN_10_EXP__=(-307)" "__DBL_MAX_EXP__=1024" "__DBL_MAX_10_EXP__=308"
      "__DBL_MIN__=2.22507385850720138309023271733240406e-308"
      "__DBL_EPSILON__=2.22044604925031308084726333618164062e-16"
      "__DBL_DENORM_MIN__=4.94065645841246544176568792868221372e-324"
      "__DBL_NORM_MAX__=1.79769313486231570814527423731704357e+308"
      "__DBL_HAS_DENORM__=1" "__DBL_HAS_INFINITY__=1" "__DBL_HAS_QUIET_NAN__=1"
      "__LDBL_MANT_DIG__=53" "__LDBL_DIG__=15" "__LDBL_DECIMAL_DIG__=17"
      "__LDBL_MIN_EXP__=(-1021)" "__LDBL_MIN_10_EXP__=(-307)" "__LDBL_MAX_EXP__=1024" "__LDBL_MAX_10_EXP__=308"
      "__LDBL_MIN__=2.22507385850720138309023271733240406e-308"
      "__LDBL_MAX__=1.79769313486231570814527423731704357e+308"
      "__LDBL_EPSILON__=2.22044604925031308084726333618164062e-16"
      "__LDBL_DENORM_MIN__=4.94065645841246544176568792868221372e-324"
      "__LDBL_NORM_MAX__=1.79769313486231570814527423731704357e+308"
      "__LDBL_HAS_DENORM__=1" "__LDBL_HAS_INFINITY__=1" "__LDBL_HAS_QUIET_NAN__=1"
      "__DECIMAL_DIG__=17")
   stdlp64
    '("__LP64__=1" "_LP64=1"
      "__INT64_TYPE__=long int" "__UINT64_TYPE__=long unsigned int"
      "__INT64_MAX__=0x7fffffffffffffffL" "__UINT64_MAX__=0xffffffffffffffffUL"
      "__INT64_C(c)=c ## L" "__UINT64_C(c)=c ## UL"
      "__INT_LEAST64_TYPE__=long int" "__UINT_LEAST64_TYPE__=long unsigned int"
      "__INT_LEAST64_MAX__=0x7fffffffffffffffL" "__UINT_LEAST64_MAX__=0xffffffffffffffffUL"
      "__INT_LEAST64_WIDTH__=64"
      "__INT_FAST8_TYPE__=signed char" "__UINT_FAST8_TYPE__=unsigned char"
      "__INT_FAST8_MAX__=0x7f" "__UINT_FAST8_MAX__=0xff" "__INT_FAST8_WIDTH__=8"
      "__INT_FAST16_TYPE__=long int" "__UINT_FAST16_TYPE__=long unsigned int"
      "__INT_FAST16_MAX__=0x7fffffffffffffffL" "__UINT_FAST16_MAX__=0xffffffffffffffffUL"
      "__INT_FAST16_WIDTH__=64"
      "__INT_FAST32_TYPE__=long int" "__UINT_FAST32_TYPE__=long unsigned int"
      "__INT_FAST32_MAX__=0x7fffffffffffffffL" "__UINT_FAST32_MAX__=0xffffffffffffffffUL"
      "__INT_FAST32_WIDTH__=64"
      "__INT_FAST64_TYPE__=long int" "__UINT_FAST64_TYPE__=long unsigned int"
      "__INT_FAST64_MAX__=0x7fffffffffffffffL" "__UINT_FAST64_MAX__=0xffffffffffffffffUL"
      "__INT_FAST64_WIDTH__=64"
      "__INTMAX_TYPE__=long int" "__UINTMAX_TYPE__=long unsigned int"
      "__INTMAX_MAX__=0x7fffffffffffffffL" "__UINTMAX_MAX__=0xffffffffffffffffUL"
      "__INTMAX_C(c)=c ## L" "__UINTMAX_C(c)=c ## UL" "__INTMAX_WIDTH__=64"
      "__BIGGEST_ALIGNMENT__=16")                    ; the widest ask, and bare aligned
   stdt32
    '("__INT64_TYPE__=long long int" "__UINT64_TYPE__=long long unsigned int"
      "__INT64_MAX__=0x7fffffffffffffffLL" "__UINT64_MAX__=0xffffffffffffffffULL"
      "__INT64_C(c)=c ## LL" "__UINT64_C(c)=c ## ULL"
      "__INT_LEAST64_TYPE__=long long int" "__UINT_LEAST64_TYPE__=long long unsigned int"
      "__INT_LEAST64_MAX__=0x7fffffffffffffffLL" "__UINT_LEAST64_MAX__=0xffffffffffffffffULL"
      "__INT_LEAST64_WIDTH__=64"
      "__INT_FAST8_TYPE__=int" "__UINT_FAST8_TYPE__=unsigned int"
      "__INT_FAST8_MAX__=0x7fffffff" "__UINT_FAST8_MAX__=0xffffffffU" "__INT_FAST8_WIDTH__=32"
      "__INT_FAST16_TYPE__=int" "__UINT_FAST16_TYPE__=unsigned int"
      "__INT_FAST16_MAX__=0x7fffffff" "__UINT_FAST16_MAX__=0xffffffffU" "__INT_FAST16_WIDTH__=32"
      "__INT_FAST32_TYPE__=int" "__UINT_FAST32_TYPE__=unsigned int"
      "__INT_FAST32_MAX__=0x7fffffff" "__UINT_FAST32_MAX__=0xffffffffU" "__INT_FAST32_WIDTH__=32"
      "__INT_FAST64_TYPE__=long long int" "__UINT_FAST64_TYPE__=long long unsigned int"
      "__INT_FAST64_MAX__=0x7fffffffffffffffLL" "__UINT_FAST64_MAX__=0xffffffffffffffffULL"
      "__INT_FAST64_WIDTH__=64"
      "__INTMAX_TYPE__=long long int" "__UINTMAX_TYPE__=long long unsigned int"
      "__INTMAX_MAX__=0x7fffffffffffffffLL" "__UINTMAX_MAX__=0xffffffffffffffffULL"
      "__INTMAX_C(c)=c ## LL" "__UINTMAX_C(c)=c ## ULL" "__INTMAX_WIDTH__=64"
      "__BIGGEST_ALIGNMENT__=8")                     ; AAPCS's widest ask, and bare aligned
   ; what the type model says: int's, long's and double's widths, and size_t, ptrdiff_t and intptr_t
   ; as floor.l's tmsz spells them
   (modeldefs tm)
    (: l? (tmsz tm = 'ulong) n (tmptr tm) s (l? ? "long " "") w (show (8 * n))
       (hex c n) ((c = 102 ? "f" "7") + cats (map (_ \ "f") ^(2 * n - 1)))
       sm "0x\(hex 55 n)\(l? ? "L" "")" um "0x\(hex 102 n)\(l? ? "UL" "U")"
       (sz t v) "__SIZEOF_\(t)__=\(show v)"
       ["__INT_WIDTH__=\(show (8 * tmint tm))" "__LONG_WIDTH__=\(show (8 * tmlong tm))"
        "__INT_MAX__=0x\(hex 55 (tmint tm))" "__LONG_MAX__=0x\(hex 55 (tmlong tm))L"
        (sz "INT" (tmint tm)) (sz "LONG" (tmlong tm)) (sz "LONG_LONG" (tmll tm)) (sz "DOUBLE" (tmdbl tm))
        (sz "POINTER" n) (sz "SIZE_T" n) (sz "PTRDIFF_T" n)
        "__SIZE_TYPE__=\(s)unsigned int" "__SIZE_MAX__=\(um)" "__SIZE_WIDTH__=\(w)"
        "__PTRDIFF_TYPE__=\(s)int" "__PTRDIFF_MAX__=\(sm)" "__PTRDIFF_WIDTH__=\(w)"
        "__INTPTR_TYPE__=\(s)int" "__UINTPTR_TYPE__=\(s)unsigned int"
        "__INTPTR_MAX__=\(sm)" "__UINTPTR_MAX__=\(um)" "__INTPTR_WIDTH__=\(w)"])
   ; wchar_t forks by ABI: int on SysV, unsigned int on AAPCS; -fshort-wchar unsigned short
   (wchdefs tgt sw)
    (? sw '("__WCHAR_TYPE__=short unsigned int" "__WCHAR_MAX__=0xffff" "__WCHAR_MIN__=0" "__WCHAR_WIDTH__=16"
            "__SIZEOF_WCHAR_T__=2")
       (wchu? tgt)
       '("__WCHAR_TYPE__=unsigned int" "__WCHAR_MAX__=0xffffffffU" "__WCHAR_MIN__=0U" "__WCHAR_WIDTH__=32"
         "__SIZEOF_WCHAR_T__=4")
       '("__WCHAR_TYPE__=int" "__WCHAR_MAX__=0x7fffffff" "__WCHAR_MIN__=(-__WCHAR_MAX__ - 1)" "__WCHAR_WIDTH__=32"
         "__SIZEOF_WCHAR_T__=4"))
   ; mips o32 as gcc and clang lay it: the fast-8 types a byte
   stdmips
    (: own '("__INT_FAST8_TYPE__=signed char" "__INT_FAST8_MAX__=0x7f" "__INT_FAST8_WIDTH__=8"
             "__UINT_FAST8_TYPE__=unsigned char" "__UINT_FAST8_MAX__=0xff")
       (key d) <(usplit 61 d)
       (filter (d \ !(elem (key d) (map key own))) stdt32 + own))
   ; a big-endian target's byte order
   stdbe {"__BYTE_ORDER__=__ORDER_LITTLE_ENDIAN__" "__BYTE_ORDER__=__ORDER_BIG_ENDIAN__"
          "__FLOAT_WORD_ORDER__=__ORDER_LITTLE_ENDIAN__" "__FLOAT_WORD_ORDER__=__ORDER_BIG_ENDIAN__"}
   ; i386 is the 32-bit table but where SysV i386 parts from AAPCS: the fast-8 types a
   ; byte, the widest alignment SSE's 16, and wchar_t a long
   stdi386
    (: own '("__INT_FAST8_TYPE__=signed char" "__INT_FAST8_MAX__=0x7f" "__INT_FAST8_WIDTH__=8"
             "__UINT_FAST8_TYPE__=unsigned char" "__UINT_FAST8_MAX__=0xff" "__BIGGEST_ALIGNMENT__=16")
       (key d) <(usplit 61 d)
       (filter (d \ !(elem (key d) (map key own))) stdt32 + own))
   ; avr as clang lays it: int and pointer 16 bits, long 32, double and long double a float's,
   ; every alignment a byte
   ; avr as clang lays it: int and pointer 16 bits, long 32, double and long double a float's,
   ; every alignment a byte
   stdavr
    (: own '("__INT16_TYPE__=int" "__UINT16_TYPE__=unsigned int" "__INT16_MAX__=0x7fff" "__UINT16_MAX__=0xffffU"
             "__INT16_C(c)=c" "__UINT16_C(c)=c ## U"
             "__INT32_TYPE__=long int" "__UINT32_TYPE__=long unsigned int" "__INT32_MAX__=0x7fffffffL" "__UINT32_MAX__=0xffffffffUL"
             "__INT32_C(c)=c ## L" "__UINT32_C(c)=c ## UL"
             "__INT_LEAST16_TYPE__=int" "__UINT_LEAST16_TYPE__=unsigned int" "__INT_LEAST16_MAX__=0x7fff" "__UINT_LEAST16_MAX__=0xffffU"
             "__INT_LEAST32_TYPE__=long int" "__UINT_LEAST32_TYPE__=long unsigned int"
             "__INT_LEAST32_MAX__=0x7fffffffL" "__UINT_LEAST32_MAX__=0xffffffffUL"
             "__CHAR16_TYPE__=unsigned int" "__CHAR32_TYPE__=long unsigned int"
             "__INT_FAST8_TYPE__=signed char" "__UINT_FAST8_TYPE__=unsigned char" "__INT_FAST8_MAX__=0x7f" "__UINT_FAST8_MAX__=0xff" "__INT_FAST8_WIDTH__=8"
             "__INT_FAST16_TYPE__=int" "__UINT_FAST16_TYPE__=unsigned int" "__INT_FAST16_MAX__=0x7fff" "__UINT_FAST16_MAX__=0xffffU" "__INT_FAST16_WIDTH__=16"
             "__INT_FAST32_TYPE__=long int" "__UINT_FAST32_TYPE__=long unsigned int"
             "__INT_FAST32_MAX__=0x7fffffffL" "__UINT_FAST32_MAX__=0xffffffffUL" "__INT_FAST32_WIDTH__=32"
             "__WINT_TYPE__=int" "__WINT_MAX__=0x7fff" "__WINT_MIN__=(-__WINT_MAX__ - 1)" "__WINT_WIDTH__=16" "__SIZEOF_WINT_T__=2"
             "__WCHAR_TYPE__=int" "__WCHAR_MAX__=0x7fff" "__WCHAR_MIN__=(-__WCHAR_MAX__ - 1)" "__WCHAR_WIDTH__=16" "__SIZEOF_WCHAR_T__=2"
             "__SIZEOF_LONG_DOUBLE__=4" "__DECIMAL_DIG__=9" "__BIGGEST_ALIGNMENT__=1"
             "__DBL_MANT_DIG__=24" "__DBL_DIG__=6" "__DBL_DECIMAL_DIG__=9" "__DBL_MIN_EXP__=(-125)"
             "__DBL_MIN_10_EXP__=(-37)" "__DBL_MAX_EXP__=128" "__DBL_MAX_10_EXP__=38"
             "__DBL_MIN__=1.17549435082228750796873653722224568e-38"
             "__DBL_EPSILON__=1.19209289550781250000000000000000000e-7"
             "__DBL_DENORM_MIN__=1.40129846432481707092372958328991613e-45"
             "__DBL_NORM_MAX__=3.40282346638528859811704183484516925e+38" "__DBL_HAS_DENORM__=1"
             "__DBL_MAX__=3.40282346638528859811704183484516925e+38"
             "__DBL_HAS_INFINITY__=1" "__DBL_HAS_QUIET_NAN__=1"
             "__LDBL_MANT_DIG__=24" "__LDBL_DIG__=6" "__LDBL_DECIMAL_DIG__=9" "__LDBL_MIN_EXP__=(-125)"
             "__LDBL_MIN_10_EXP__=(-37)" "__LDBL_MAX_EXP__=128" "__LDBL_MAX_10_EXP__=38"
             "__LDBL_MIN__=1.17549435082228750796873653722224568e-38L"
             "__LDBL_EPSILON__=1.19209289550781250000000000000000000e-7L"
             "__LDBL_DENORM_MIN__=1.40129846432481707092372958328991613e-45L"
             "__LDBL_NORM_MAX__=3.40282346638528859811704183484516925e+38L" "__LDBL_HAS_DENORM__=1"
             "__LDBL_HAS_INFINITY__=1" "__LDBL_HAS_QUIET_NAN__=1"
             "__LDBL_MAX__=3.40282346638528859811704183484516925e+38L")
       (key d) <(usplit 61 d)
       (filter (d \ !(elem (key d) (map key own))) (stdt32 + stdcommon) + own))
   ; where a long double is avr-gcc's binary64, its values
   stdf64
    '("__SIZEOF_LONG_DOUBLE__=8" "__DECIMAL_DIG__=17"
      "__LDBL_MANT_DIG__=53" "__LDBL_DIG__=15" "__LDBL_DECIMAL_DIG__=17"
      "__LDBL_MIN_EXP__=(-1021)" "__LDBL_MIN_10_EXP__=(-307)" "__LDBL_MAX_EXP__=1024" "__LDBL_MAX_10_EXP__=308"
      "__LDBL_MIN__=2.2250738585072014e-308L"
      "__LDBL_MAX__=1.7976931348623157e+308L"
      "__LDBL_EPSILON__=2.2204460492503131e-16L"
      "__LDBL_DENORM_MIN__=4.9406564584124654e-324L"
      "__LDBL_NORM_MAX__=1.7976931348623157e+308L")
   ; where a long double is binary128, clang's values for it
   stdf128
    '("__SIZEOF_LONG_DOUBLE__=16" "__DECIMAL_DIG__=36"
      "__LDBL_MANT_DIG__=113" "__LDBL_DIG__=33" "__LDBL_DECIMAL_DIG__=36"
      "__LDBL_MIN_EXP__=(-16381)" "__LDBL_MIN_10_EXP__=(-4931)" "__LDBL_MAX_EXP__=16384" "__LDBL_MAX_10_EXP__=4932"
      "__LDBL_MIN__=3.36210314311209350626267781732175260e-4932L"
      "__LDBL_MAX__=1.18973149535723176508575932662800702e+4932L"
      "__LDBL_EPSILON__=1.92592994438723585305597794258492732e-34L"
      "__LDBL_DENORM_MIN__=6.47517511943802511092443895822764655e-4966L"
      "__LDBL_NORM_MAX__=1.18973149535723176508575932662800702e+4932L")
   ; where it is x87's extended, its size x64's (i386's is 12)
   stdf80
    '("__SIZEOF_LONG_DOUBLE__=16" "__DECIMAL_DIG__=21"
      "__LDBL_MANT_DIG__=64" "__LDBL_DIG__=18" "__LDBL_DECIMAL_DIG__=21"
      "__LDBL_MIN_EXP__=(-16381)" "__LDBL_MIN_10_EXP__=(-4931)" "__LDBL_MAX_EXP__=16384" "__LDBL_MAX_10_EXP__=4932"
      "__LDBL_MIN__=3.36210314311209350626e-4932L"
      "__LDBL_MAX__=1.18973149535723176502e+4932L"
      "__LDBL_EPSILON__=1.08420217248550443401e-19L"
      "__LDBL_DENORM_MIN__=3.64519953188247460253e-4951L"
      "__LDBL_NORM_MAX__=1.18973149535723176502e+4932L")
   (lddefs tgt os l6 l)
    (: own (l6 ? () (tmldof tgt os @ 'f128 stdf128 'f64 stdf64 'f80 (tgt = 'x64 ? stdf80 ("__SIZEOF_LONG_DOUBLE__=12" . >stdf80)) ()))
       (!own ? l (: (key d) <(usplit 61 d) ks (map key own) (filter (d \ !(elem (key d) ks)) l + own))))
   (stddefs tgt sw)
    (tgt = 'avr ? (modeldefs (tmrow tgt) + stdavr + (sw ? (wchdefs tgt sw)))
    (modeldefs (tmrow tgt) +
     (? (i386? tgt)
       (stdi386 + (sw ? (wchdefs tgt sw)
                      '("__WCHAR_TYPE__=long int" "__WCHAR_MAX__=0x7fffffffL" "__WCHAR_MIN__=(-__WCHAR_MAX__ - 1)"
                        "__WCHAR_WIDTH__=32" "__SIZEOF_WCHAR_T__=4"))
        + stdcommon)
       (tgt = 'mips) (stdmips + wchdefs tgt sw + map (d \ peep stdbe d d) stdcommon)
       ((thumb? tgt || elem tgt '(rv32 xtensa) ? stdt32 stdlp64) + wchdefs tgt sw + stdcommon))))
   ; a gripe prints "cc: <file>:<line>:<col>: msg" (no file: the source; no line/col: elided);
   ; anything else prints plain. both exit 1
   (ccdie val src plain)
    (gripe? val ?
       (: file (val 1 @ f (f || src))
          ln (val 2) col (val 3) msg (val 4)
          loc (file + (ln ? ":\(ln)" "") + (col ? ":\(col)" ""))
          (udie 1 "cc: \(loc): \(msg)"))
       (udie 1 plain))
   ; `.incbin "path"[, skip[, count]]` in assembly text: the file's bytes, found from the working
   ; directory then the -I dirs as gas finds them, laid as the .base64 gas-top reads whole
   b64set "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
   (b64s s) (: n #s
               (q i) (: b (i + 1 < n ? (s (i + 1)) 0) c (i + 2 < n ? (s (i + 2)) 0) w (s i << 16 | b << 8 | c)
                        [(b64set ((w >> 18) & 63)) (b64set ((w >> 12) & 63))
                         (i + 1 < n ? (b64set ((w >> 6) & 63)) 61) (i + 2 < n ? (b64set (w & 63)) 61)])
               (string (catmap q (filter (i \ i % 3 = 0) ^n))))
   (incbins txt is src)
    (: (one ln) (: t (xa-trim ln)
                   (? (!(starts? t ".incbin") || (7 < #t && !(blank? (t 7)))) ln
                      (: xs (xa-oplist (snip t 7 #t)) nm (xa-unquote (xa-trim <xs))
                         r (foldl (\ a d (two? a ? a (uread (d + nm)))) () ("" . is))
                         _ (two? r || udie 1 "cc: \(src): .incbin: cannot open \(nm)")
                         k (two? >xs ? (gimm (gtoks (xs 1))) 0) n (two? >>xs ? (gimm (gtoks (xs 2))) (#<>r - k))
                         (? (k < 0 || n < 0 || k + n > #<>r) (udie 1 "cc: \(src): .incbin: past the end of \(nm)")
                            "\t.base64 \"\(b64s (snip <>r k (k + n)))\""))))
       ls (gsplit txt 10)
       (any (ln \ starts? (xa-trim ln) ".incbin") ls ? (xa-join "\n" (map one ls)) txt))
   ; an assembly source's text as gen hands it to gas-top, its carriage returns dropped
   (asmtext s) (gsplit s 13 @ l (two? >l ? (cats l) s))
   ; a .S: the assembly lexed on its own terms, preprocessed as C is (includes, macros, #if),
   ; spelled back into lines, and taken as a .s is. it goes a block of q bytes at a time, cut
   ; at line ends, so the tokens alive are one block's
   (asmcpp src s ds is vb) (asmcppk src s ds is vb 65536)
   (asmcppk src s ds is vb q)
    (: d2 ("__ASSEMBLER__=1" . ds)
       txt (deftext d2 + s)
       ar (elem "__aarch64__" ds || elem "__arm__" ds)
       (incf name sys?) (incload vb is (cdir src) name sys?)
       st (cppopen src)
       sink (jug 0)
       (lay pp) (okv? pp || ccdie pp src "cc: preprocessor error in \(src)", say sink (asmspell <>pp))
       (go i ln)
        (#txt <= i ? (lay (cppclose st), slurp sink)
           (clexasmk txt i (i + q) ln ar @ lx
              (okv? lx || ccdie lx src "cc: lex error in \(src)",
               lay (cppfeed st <>lx incf),
               go (lx 2) (lx 3))))
       (go 0 (1 - #d2)))
   ; tokens back to assembly text: an unexpanded token from a later line opens a new one; a
   ; space where the source had one and between two words that would paste (v0.16b stays one)
   (asmspell ts)
    (: (word? t) (<t != 'p && <t != 'str)
       (qesc s) "\"\(string (catmap (c \ (c @ 34 [92 34] 92 [92 92] 10 [92 110] 9 [92 116]
                                                   (c < 32 || 126 < c ? (c & 255 @ o [92 (48 + (o >> 6)) (48 + ((o >> 3) & 7)) (48 + (o & 7))]) [c])))
                                        (chars s)))\""
       (spell t) (: sp (4 < #t && string? (t 4) ? (t 4))
                    (<t @ 'id <>t 'kw (show <>t) 'p <>t 'str (sp ? sp (qesc <>t)) (sp ? sp (show <>t))))
       (go l prev acc)
        (atom? l ? (string (catall (rev acc)))
           (<l @ t
              (? (<t = 'fspans) (go >l prev acc)                  ; cpp's file-span record, not text
                 (<t = 'p && <>t = "\n") (go >l () ([10] . acc))
                 (: sep (? (atom? prev) () (spaced? prev || word? prev && word? t && pastes? () (spell prev) (spell t)) [32] ())
                    (go >l t (chars (spell t) . sep . acc))))))
       (go ts () ()))
   ; the -D lines a TU starts from: the machine's, the OS's, the libc's and the dialect's, then
   ; the command line's. GNU C 8.1, each extension a header reaches carried or refused by name;
   ; __GNUC_STDC_INLINE__: inline is C99's under every -std
   gnudefs '("__GNUC__=8" "__GNUC_MINOR__=1" "__GNUC_PATCHLEVEL__=0" "__GNUC_STDC_INLINE__=1")
   ; bool/true/false bare under -std=c23 alone, as gcc; before c23 they are plain names a
   ; source may define itself (typedef _Bool bool)
   (booldefs dia) (dia = 'c23 && '("bool=_Bool" "true=1" "false=0"))
   (cc-pre {'tgt tgt 'os os 'dia dia 'undef un 'swch sw 'bp bp 'uch uc 'cfb cf 'ssp sp 'mmcu mc 'ld64 l6})
    (un ? (lddefs tgt os l6 (stddefs tgt sw) + booldefs dia) (chdefs tgt uc + (tgt = 'avr ? (avrdevdefs mc) ()) + osdefs os + featdefs tgt + atomdefs tgt sw + bpdefs bp + (cf ? ["__CET__=\(cf)"]) + (sspdefs sp) + lddefs tgt os l6 (stddefs tgt sw)
                 ; our libc carries its whole surface on every kernel: a source asks it, not the kernel
                 + '("LvMoonlibc=1")
                 + (dia = 'moon && '("__moon__=1"))       ; the dialect's own macro: extensions on
                 + booldefs dia
                 + gnudefs
                 + (0 < bimax tgt ? ["__BITINT_MAXWIDTH__=\(bimax tgt)"] ())   ; C23's widest _BitInt, parse's
                 +
                 (elem tgt '(x64 a64 rv64 wasm) ? '("__SIZEOF_INT128__=16") ())))      ; the wide pair (gen's d128 lane), as gcc's
   ; a define's name and body, a bare name's body 1
   (dparts d) (d @ (n + "=" + b) [n b] _ [d "1"])
   ; under -Werror a -D that gives a predefine another body is an error, as gcc's and clang's
   ; redefinition warning is; a -U ahead of it says the change is meant
   (redef pre ds us)
    (? (atom? ds) 0
       (string? <ds)
        (: nb (dparts <ds) n (nb 0)
           hit (filter (p \ dparts p @ q (q 0 = n && q 1 != nb 1)) pre)
           (two? hit && !(elem n us) ? (udie 1 "cc: \(n) redefined on the command line (-Werror)") (redef pre >ds us)))
       (redef pre >ds (<ds 1 . us)))
   (cc-defs t) (: pre (cc-pre t) ds (t 'ds) _ (t 'werr ? (redef pre ds ()) 0) (pre + ds))
   ; -fmacro-prefix-map=OLD=NEW: __FILE__ and __BASE_FILE__ with a leading OLD spelled NEW, the
   ; last match winning (gcc's); laid as a -D over cpp's predefine
   (filedef src mp)
    (: (go l) (? !(two? l) ()
                 (<l @ [o n] (starts? src o ? (n + snip src #o #src) (go >l))))
       f (go mp)
       q (f ? "\"\(string (catmap (c \ (c @ 92 [92 92] 34 [92 34] [c])) (chars f)))\"")
       (f ? ["__FILE__=\(q)" "__BASE_FILE__=\(q)"]))
   ; the shared front end: source -> (1 ast stag sigs ..) | a fatal exit. the -D lines prepend
   ; to the text before the one lex, stamped 1-k..0, so every source line keeps its number
   (cc-parse src (t @ {'is is 'ds ds 'tgt tgt 'os os 'vb vb 'dia dia 'swch sw 'mpm mp 'uch uc 'ssp sp 'fis fi 'dbg dbg 'ld64 l6}))
    (: ds9 (cc-defs t + filedef src mp + fincs fi)
       _ (pin filemap 'l mp)                         ; ..and cpp maps a header's __FILE__ the same way
       ; `-` is stdin, for every door; cdir answers "" (the cwd). then disk, then vb by key
       r (src = "-" ? [1 (slurp in)]
            (uread src @ q
               (? (two? q) q
                  !vb ()
                  (vb src @ h (string? h && [1 h])))))
       _ (two? r || udie 1 "cc: cannot open \(src)")
       ; an assembly source is one file-scope asm of its whole text, and no C is read
       asm (dotS? src || dots? src)
       atx (asm && asmtext (incbins (dotS? src ? (asmcpp src <>r ds9 is vb) <>r) is src))
       txt (asm ? "" <>r)
       lx (mprof 'lex (_ \ clexw (deftext ds9 + txt) (1 - #ds9)))
       _ (okv? lx || ccdie lx src "cc: lex error in \(src)")
       pp (mprof 'cpp (_ \ cpp <>lx (name \ sys? \ incload vb is (cdir src) name sys?) src))
       _ (okv? pp || ccdie pp src "cc: preprocessor error in \(src)")
       ps (mprof 'parse (_ \ cparse-o <>pp tgt dia {'swch sw 'uch (uchar? tgt uc) 'ssp sp 'lazy 1 'dbg dbg 'os os 'ld64 l6}))   ; the target sizes pointers/longs at the ABI width; the dialect says what grammar
       (okv? ps || ccdie ps src "cc: parse error in \(src)",
        ; a file-scope asm's .incbin (kernel/configs.c) reads its file as a .s does
        (ps 1 @ a (<ps . (<a . (asm ? (<>a + [['tasm atx]]) (map (f \ (f @ ('tasm t) ['tasm (incbins t is src)] f)) <>a)) . >>a) . >>ps))))
   ; a relocatable object: the standard sections + symbols + relocations, plus one section per
   ; other section(NAME) the TU used, in declaration order (its address is the program's to fix).
   ; the wide tuples are named once, here; `[]` is strict, so a changed arity refuses
   ; the marks a -mbranch-protection object carries, clang's bytes: the gnu property note (a
   ; linker ands every input's feature bits) and the aeabi_feature_and_bits build attributes
   (bpsecs bp)
    (!(two? bp) ? ()
       (: b (elem 'bti bp ? 1 0) p (elem 'pac bp ? 1 0)
          [[".note.gnu.property" 7 2 8
             [['raw (le32 4 + le32 16 + le32 5 + o-strbytes "GNU" + [0]
                     + le32 3221225472 + le32 4 + le32 (b | p << 1) + le32 0)]]]   ; aarch64 feature_1_and
           [".ARM.attributes" 1879048195 0 1                                         ; SHT_AARCH64_ATTRIBUTES
             [['raw ([65] + le32 35 + o-strbytes "aeabi_feature_and_bits"
                     + [0 1 0 0 b 1 p 2 0])]]]]))                              ; optional, uleb; bti pac gcs
   ; -fcf-protection's mark, gcc's bytes: x86's feature_1_and, ibt 1 and shstk 2, its data
   ; padded to the class's word
   (cfsecs cf tgt)
    (!cf ? ()
       (: w (tgt = 'x64 ? 8 4)
          [[".note.gnu.property" 7 2 w
             [['raw (le32 4 + le32 (w + 8) + le32 5 + o-strbytes "GNU" + [0]
                     + le32 3221225474 + le32 4 + le32 cf + (w = 8 ? (le32 0)))]]]]))
   ; the stack protector's guard, (mode reg symbol offset): 'global a symbol's word, 'tls x86's
   ; segment off fs or gs, 'sysreg an a64 system register's pointer
   (sspguard f)
    (: tgt (f 'tgt) x86 (elem tgt '(x64 i386))
       m (f 'sspm || (f 'sspr || f 'ssps ? (x86 ? 'tls 'sysreg) 'global))
       r (f 'sspr || (m = 'tls ? (tgt = 'x64 ? "fs" "gs")))
       o (charm? (f 'sspo) ? (f 'sspo) (m = 'tls ? (tgt = 'x64 ? 40 20) 0))
       (? !(elem tgt '(x64 i386 a64)) (udie 2 "cc: \(tgt): no -fstack-protector")
          (x86 ? (m = 'sysreg) (m = 'tls)) (udie 2 "cc: \(tgt): no -mstack-protector-guard=\(m)")
          (m = 'tls && !(elem r '("fs" "gs"))) (udie 2 "cc: -mstack-protector-guard-reg=\(r) -- x86's guard sits off fs or gs")
          (m = 'sysreg && !(elem r '("sp_el0" "tpidr_el0" "tpidr_el1" "tpidrro_el0")))
           (udie 2 "cc: \(tgt): no -mstack-protector-guard-reg=\(r)")
          (m = 'sysreg && !(0 <= o <= 32760 && o % 8 = 0))
           (udie 2 "cc: -mstack-protector-guard-offset=\(o) -- a64's is a word offset under 32768")
          (!x86 && f 'ssps) (udie 2 "cc: -mstack-protector-guard-symbol -- x86 only")
          [m r (f 'ssps || (m = 'global ? "__stack_chk_guard")) o]))
   ; an asm's own labels, local in the symtab as gas lays them: modpost finds an export by its
   ; __export_symbol_ label. gas's numbered (l911.1, a function's fn.asm.3.l911.1) and pool (.L..) labels stay out
   (asmlocs secs)
    (: (digs? s) (0 < #s && all digit? (map s (jot #s)))
       (lnum? sp) (rev (split "." sp) @ p (1 < #p && starts? <>p "l" && digs? (snip <>p 1 #(<>p)) && digs? <p))
       (lab f) (two? f && <f = 'label && !(fn-mark? <>f) ? (show <>f @ sp (lnum? sp || starts? sp ".L" ? () sp)))
       (filter string? (catall (map (s \ map lab (s 3)) secs))))
   ; a64: an undefined weak's address is a literal word, not adrp+add. a pie link (the kernel's)
   ; refuses a page reach of a symbol that may be absent; an abs64 there answers 0
   (wkla tgt wu fs)
    (: wn (map name wu)
       (la? f) (two? f && <f = 'la && (elem (f 2) wu || elem (f 2) wn))
       (tgt != 'a64 || !(two? wu) ? fs (catall (map (f \ (la? f ? [['align 8] ['lia (f 1) (f 2)]] [f])) fs))))
   ; arm under -fpic: an address this unit lays is pc-relative, movw/movt from the pc an add
   ; reads; any other is its got slot's word, pooled as R_ARM_GOT_PREL (-8 counts the word to
   ; the add's pc) and loaded, which the link makes a nop where it lays the name itself. a
   ; thread-local's offset is pooled too (R_ARM_TLS_LE32), the thread pointer added
   (picla tgt pc laid fs)
    (? (any (f \ two? f && <f = 'call && f 1 = 'tgd && two? >>f) fs)
        (picla tgt pc laid (catall (map (f \ (two? f && <f = 'call && f 1 = 'tgd && two? >>f ? (tgd tgt (f 2) laid) [f])) fs)))
       (thumb-hosted? tgt && any (f \ two? f && <f = 'tpa) fs)
        (picla tgt pc laid (catall (map (f \ (? (two? f && <f = 'tpa)
                                                [['align 4] ['lapool (f 1)] ['raw [['fix 4 ['elf 108] (f 2) 0]]] ['addtp (f 1)]]
                                                [f])) fs)))
       !pc fs
       (thumb-hosted? tgt) (catall (map (f \ (? !(two? f && <f = 'la) [f]
                                         (peep laid (lkey (f 2)) 0) [('lap . >f)]
                                         [['align 4] ['lapool (f 1)] ['raw [['fix 4 'gotprel (f 2) -8]]]
                                          ['addpc (f 1)] ['ld (f 1) (f 1) 0]]))
                                 fs))
       (tgt = 'i386) (pic386 fs)
       fs)
   (lkey x) (string? x ? (intern x) x)
   ; a thread-local's address asked of the loader, in the return register: x64's 16 bytes of
   ; general dynamic, a64's descriptor call, riscv's and arm's general dynamic
   (tgd tgt l laid)
    (tgt @
       'x64 [['raw [102 72 141 61 ['fix 4 '(elf 19) l -4] 102 102 72 232 ['fix 4 '(elf 4) '__tls_get_addr -4]]]]
       'a64 [['raw (catall (map ([k w] \ (? k [['fix 0 ['elf k] l 0]]) + map (i \ w >> 8 * i & 255) ^4)
                             [[562 0x90000000] [563 0xf9400001] [564 0x91000000] [569 0xd63f0020] [0 0xd53bd041] [0 0x8b000020]]))]]
       'rv64 (: n (peep laid " gd" 0) _ (pin laid " gd" (n + 1))
                [['label (name ".L0 gd\(n)")]
                 ['raw [['fix 0 '(elf 22) l 0] 23 5 0 0 ['fix 4 'plo12i l 0x50513]]] '(call __tls_get_addr)])
       [['align 4] '(lapool r0) ['raw [['fix 4 '(elf 104) l -8]]] '(addpc r0) '(call __tls_get_addr)])
   ; the names a unit's forms lay, as picla asks them
   (laidin ns fss)
    (: t (foldl (\ t n (pin t (lkey n) 1)) {} ns)
       (go x) (two? x ? (<x = 'label && two? >x ? (pin t (lkey <>x) 1) (each x go)))
       (each fss go, t))
   ; i386 under -fpic: an address is lar's, pc-relative; a symbol's word reads through a register,
   ; the load's own or one pushed aside
   (pic386 fs)
    (: gp '(r0 r1 r2 r3 r5 r6)
       (sw f r) (: (go l) (? !(two? l) l (<l = 'rip ? (r . (<>l 1) . go >>l) (<l . go >l))) (go f))
       (sym f) (: (go l) (? !(two? l) () (<l = 'rip ? (<>l 0) (go >l))) (go f))
       (aside f s mk)
        (filter (r \ !(elem r f)) gp @ fr
           (? (elem 'sp f || !(two? fr)) (udie 1 "cc: -fpic on i386 -- no register for \(show f)")
              (: t <fr [['push t] ['lar t s] (mk t) ['pop t]])))
       (one f)
        (? !(two? f) [f]
           (elem <f '(la lia)) [['lar (f 1) (f 2)]]
           (<f = 'laa) [['lar (f 1) (f 2)] ['lea (f 1) (f 1) (f 3)]]
           (<f = 'ldsdl) (aside f (f 2) (t \ ['ldsd (f 1) t 0]))
           (<f = 'pushl) (udie 1 "cc: -fpic on i386 -- an address pushed whole")
           !(elem 'rip f) [f]
           (elem <f '(callm jmpm)) (udie 1 "cc: -fpic on i386 -- a call through a global's word")
           (elem <f '(ld ld1 ld2 ld4 ldu1 ldu2 ldu4) && elem (f 1) gp) [['lar (f 1) (sym f)] (sw f (f 1))]
           (aside f (sym f) (t \ sw f t)))
       (catmap one fs))
   ; t32 (sp too) and arm, absolute: (la Rd L) becomes (lal Rd L P), P a word of L in its fn's pool, laid
   ; before the fn's end label, and so does an li that wants a movt; holo loads it pc-relative
   ; where it reaches, else lays movw/movt. t32's (fli f g k) becomes (flal f g k P) alike, and
   ; its pools lay after each jmp too, so a vldr's 1020 bytes reach one. t32sp's la is (lalp Rd L
   ; P), whose far form loads P from the pc: its loader moves abs32 words, never a movw/movt pair
   (lpool tgt pc fs)
    (? (pc || !(t32? tgt) || elem 'lpool (ablenv 0)) (tgt = 't32sp ? (t16la fs) fs)
       (: (onto a xs) (foldl (\ b x (x . b)) a xs)
          (word x) (charm? x ? (map (i \ (x >> 8 * i & 255)) ^4) [['fix 4 'abs32 x 0]])
          (flush ps a) (two? ps ? (onto a ('(align 4) . catall (map (e \ [['label <e] ['raw (word >e)]]) (rev ps)))) a)
          (big? f) (<f = 'li && #f = 3 && charm? (f 2) && 65535 < (f 2 & 4294967295))
          (go l ix ps n a)
           (? !(two? l) (rev (flush ps a))
              (<l @ f
                 (? (two? f && <f = 'fli)
                    (peep ix (f 3) 0 @ p
                       (p != 0 ? (go >l ix ps n (['flal (f 1) (f 2) (f 3) p] . a))
                          (name ".lp\(n)" @ q
                             (go >l (pin ix (f 3) q) ((q . f 3) . ps) (n + 1) (['flal (f 1) (f 2) (f 3) q] . a)))))
                    (two? f && (<f = 'la && #f = 3 || big? f))
                    (peep ix (f 2) 0 @ p
                       (: k (tgt = 't32sp && <f = 'la ? 'lalp 'lal)
                          (p != 0 ? (go >l ix ps n ([k (f 1) (f 2) p] . a))
                             (name ".lp\(n)" @ q
                                (go >l (pin ix (f 2) q) ((q . f 2) . ps) (n + 1) ([k (f 1) (f 2) q] . a))))))
                    (two? f && <f = 'label && ends? (show (f 1)) " end") (go >l {} () n (f . flush ps a))
                    (!(thumb-hosted? tgt) && two? f && <f = 'jmp && two? ps) (go >l {} () n (flush ps (f . a)))
                    (go >l ix ps n (f . a)))))
          (go fs {} () 0 ())))
   ; -g's types for obj.l, the C left behind: (types vars sigs). types is a list each entry of
   ; which names the others by index: (base name enc size) (ptr size j) (arr j n) (struct name size
   ; members union?) (decl name) (fn j) (unspec name) (enum name j size ((name value)..)), j () for
   ; void, an untagged enum's name (); a member (name j off), a bit-field's (name j off bitoff width).
   ; vars ((name j external?)..) the unit's globals less its thread-locals, which have no one address, sigs a function's (ret ((param j)..)) by name,
   ; lv its scopes (gen's dlfin) by name, the types by index. ed: what parse's enum seam erased
   ; (elay), so an enum keeps its own type; a local takes its declared one only where its function
   ; declared that name once, and the type gen laid is that one's erased
   (dwtys w stag0 ast0 svars sects sigs0 lv ed)
    (: ast (two? ed ? (ed 0) ast0) stag (two? ed ? (ed 1) stag0) sigs (two? ed ? (ed 2) sigs0)
       its (two? ed ? (ed 3) {}) lts (two? ed ? (ed 4) {})
       (lty fn in n ty) (peep (peep lts (two? in ? <in fn) {}) n () @ () ty 'clash ty
                          d (show (enoff d) = show ty ? d ty))
       tb (pin {} 'n 0)
       base {'char ["char" 6 1] 'schar ["signed char" 6 1] 'cchar ["char" 8 1] 'uchar ["unsigned char" 8 1]
             'bool ["_Bool" 2 1] 'short ["short" 5 2] 'ushort ["unsigned short" 7 2] 'int ["int" 5 4]
             'uint ["unsigned int" 7 4] 'long ["long" 5 w] 'ulong ["unsigned long" 7 w] 'llong ["long long" 5 8]
             'ullong ["unsigned long long" 7 8] 'half ["_Float16" 4 2] 'bf16 ["__bf16" 4 2] 'float ["float" 4 4] 'double ["double" 4 8]
             'i128 ["__int128" 5 16] 'u128 ["unsigned __int128" 7 16] 'f128 ["long double" 4 16] 'f80 ["long double" 4 (w = 4 ? 12 16)] 'f64 ["long double" 4 8]}
       ; an entry's index is taken before its parts are, so a struct may point at itself
       (ix ty) (? (ty = 'void) ()
                  (show ty @ k (peep tb k -1 @ i (? (0 <= i) i
                                                    (: j (tb 'n) _ (pins tb 'n (j + 1) k j) (pin tb j (ent ty), j))))))
       (mem m) (@ m (nm . off . mt . _) (bitf? mt ? [nm (ix (mt 1)) off (mt 2) (mt 3)] [nm (ix mt) off]))
       (ent ty)
        (? (ptr? ty) ['ptr w (ix (ty 1))]
           (arr? ty) ['arr (ix (ty 1)) (ty 2)]
           (two? ty && <ty = 'varr) ['arr (ix (ty 1)) ()]
           (stru? ty) (peep stag (ty 1) () @ (fl . sz . _) ['struct (ty 1) sz (map mem fl) (1 < #fl && !(any (m \ m 1 != 0) fl))]
                         _ ['decl (ty 1)])
           (fn? ty) ['fn (? (two? >ty) (ix (ty 1)))]
           (enty? ty) ['enum (string? (ty 1) ? <(split "#" (ty 1))) (ix (ty 2)) (peep base (ty 2) [0 0 0] 2) (peep its (ty 1) ())]
           (peep base ty () @ () ['unspec (show ty)] b ('base . b)))
       fs (ast 1)
       vs (catmap (f \ f @ ('gdecl ds) (map (d \ [<d (ix (d 1)) !(peep svars <d 0)]) (filter (d \ !(fn? (d 1)) && sects <d != ".tdata") ds)) _ ()) fs)
       sg (foldl (\ t f (f @ ('fn . nm . ps . _) (pin t nm [(ix <(peep sigs nm ['void])) (map (p \ [<p (ix (p 1))]) ps)
                                                          (f 3 @ ('blk (('loc . fl . ln . _) . _)) [fl ln] _ ())]) _ t)) {} fs)
       lt (foldl (\ t f (pin t <f [(map ([k par bs in sp] \ [k par (map ([n h ty] \ [n h (ix (lty <f in n ty))]) bs) in sp]) (f 1)) (f 2)])) {} lv)
       [(map tb ^(tb 'n)) vs sg lt])
   ; an -march's single letters carry c, or none was given (rv64gc)
   (rvc-ma? tgt ma) (elem tgt '(rv64 rv32) && (!(string? ma) || (: k #ma (go i) (? (i >= k || ma i = 95) 0 (ma i = 99 || ma i = 103) 1 (go (i + 1))) (go 4))))
   (cc-objbytes src (t @ {'ni ni 'tgt tgt 'sal sal 'bp bp 'rp rp 'old old 'nofp nofp 'osz osz 'uch uc 'njt njt 'nbi nbi 'falg fa 'nsib ns 'avz av 'cfb cf 'wrapv wv 'pfe pfe 'sspg sg 'xk xk 'npic np 'march ma 'mrelax rl 'pic pc 'uwa ua 'uws us 'dbg dbg 'ffs ffs 'fds fds}))
    (@ (cc-parse src t)
       [_ ast stag sigs weaks sfns svars sects alias aligns ainl noinl consts gregs anames pfes nopro hids famt utag isrs ldtag gqs fasks edbg]
       ; wasm rides gen's rv64 lane and lays no ELF: its object is the gen tuple as text
       (: ob (mprof 'cgen (_ \ cgen-obj ast stag sigs weaks
                       [sfns svars sects alias aligns ainl noinl consts ni gregs [sal bp rp old osz nofp (uchar? tgt uc) njt nbi fa ns av (cf && cf & 1) wv pfe sg xk np (rl = () ? ma [ma rl])] pfes nopro famt utag isrs ldtag gqs fasks] tgt))
          (okv? ob || ccdie ob src "cc: codegen error in \(src)",
           ; -mno-sse and kin: a float register anywhere in the code is the refusal, by the file
           !(nofp && fpuse? (ob 1)) || udie 1 "cc: \(src): floating-point code, and -mno-sse (or its kin) rules it out",
           (@ ob [_ tforms dforms fnames gnames nforms iforms lnames xsecs bforms rforms xfns asecs dlv fpva]
              (: ; the file-scope asm's sections, and the names its .globl exports by where they landed
                 at (two? asecs ? asecs [() () () ()])
                 fns (fnames + filter (s \ !(elem s fnames)) (at 1))
                 gns (gnames + filter (s \ !(elem s gnames)) (at 2))
                 ; C alone: whether an unnamed argument is past the integers and pointers, a weak undefined
                 ; nothing refers to. a link whose every file says no leaves float formatting out
                 mark (? (two? <at || dotS? src || dots? src) () fpva ["__moon_fp"] ["__moon_nofp"])
                 wks (weaks + filter (s \ !(elem s weaks)) (at 3) + mark)   ; ..and those its .weak binds weak
                 wu (filter (s \ !(elem s fns || elem s gns)) wks)       ; weak and not laid here
                 laid (thumb-hosted? tgt && pc ? (laidin (fns + gns + lnames + hids + asmlocs <at) [tforms dforms rforms bforms nforms iforms (map (x \ x 1) xfns)]) {})
                 tforms' (lpool tgt pc (picla tgt pc laid (wkla tgt wu tforms)))
                 xfns' (map ([nm forms al] \ [nm (lpool tgt pc (picla tgt pc laid (wkla tgt wu forms))) al]) xfns)
                 xs (map ([nm forms ro] \ objsec-named nm forms ro) xsecs
                     + map ([nm forms al] \ objsec-code nm forms al) xfns'   ; ..and the fns that named a section
                     + bpsecs bp + cfsecs cf tgt)
                 ; -ffunction-sections, -fdata-sections: each lane cut at the names laid in it
                 ; 'auto: on where moon links what it lays (the runtime's members, a one-step
                 ; build), off for a -c object another link may place, as gcc's
                 (on? v) ((v = 1) || ((v = 'auto) && !(peep t 'c ())))
                 cuts ((on? ffs ? [".text"] ()) + (on? fds ? [".data" ".rodata" ".bss"] ()))
                 (cut ss) (two? cuts ? (o-cut ss cuts (fns + gns + lnames)
                                             (filter (n \ sfns n = 'used || svars n = 'used) (keys sfns + keys svars))
                                             (tgt = 'xtensa)) ss)
                 ; an a64 mapping symbol only where gas laid the whole unit: moon's own code carries none
                 locs (lnames + (foldl (\ t s (pin t s 1)) {} (fns + gns + lnames) @ have
                                  (filter (s \ !(peep have s 0) && (dotS? src || dots? src || !(o-map? s))) (asmlocs <at))))
                 ; the asm's data names typed as gas types them, its absolute symbols and its sizes
                 asmax [(at 2 + asmlocs <at) (5 < #at ? (at 5) ()) (6 < #at ? (at 6) ())
                          ((7 < #at && (dotS? src || dots? src) ? (at 7 0) ()) + mark) (7 < #at ? (at 7 1) ())
                          ; -g: the unit, its dir, whether .eh_frame serves its unwind, and its types
                          (dbg ? [src (cwd 0) (ua || us) (dwtys (hf tgt 'w64 ? 8 4) stag ast svars sects sigs dlv edbg)])
                          ; the asm's .cfi_ frames, its .loc rows, its file name and commons
                          (8 < #at ? (at 8) ()) (9 < #at ? (at 9) ()) (10 < #at ? (at 10) ())]
                 ; arm32 has no local func symbols
                 (? (tgt = 'wasm)
                    (? (two? <at) (udie 1 "cc: wasm: no file-scope asm, in \(src)")
                       (show (wasm-labels anames [tforms' dforms fnames gnames nforms iforms lnames xsecs bforms rforms xfns' (weaks + mark)])))
                    (elf32? tgt)
                    (: s32 (objsec-merge ((i386? tgt && (dotS? src || dots? src) ? [[".text" 1 6 4 ()]] (cut (objsecs3 tgt tforms' dforms nforms iforms bforms rforms) @ s3 (nofp ? (armsoft tgt s3) s3))) + xs) <at)
                       (i386? tgt ? (objsecs32x tgt s32 fns gns wks anames locs asmax)
                          (objsecs32x tgt s32 fns gns wks anames (dbg ? locs ()) [() () () mark () (asmax 5)])))
                    ; riscv's .text holds 2-byte instructions under rvc, as gas aligns it
                    (objsecsn tgt (objsec-merge ((dotS? src || dots? src ? [[".text" 1 6 (rvc-ma? tgt ma ? 2 4) ()]] (cut (objsecs4 tforms' dforms nforms iforms bforms rforms))) + xs) <at)
                              fns gns wks locs anames asmax
                              ; the functions C laid, not the asm's, under unwind tables or -g
                              (ua || us || dbg ? (fnames + lnames + map cap xfns') ()))))
              (udie 1 "cc: the code generator answered an unexpected shape for \(src)"))))
       (udie 1 "cc: the parser answered an unexpected shape for \(src)"))
   ; -E: the source preprocessed, to -o or stdout; a refusal exits as a compile's does, which is
   ; how a configure script tells a header that is there from one that is not
   ; a .S reads as -x assembler-with-cpp does, __ASSEMBLER__ defined
   (cc-pre' src dst (t @ {'is is 'vb vb 'xasm xa 'mpm mp 'fis fi 'P np 'C kc}))
    (: xasm (xa || dotS? src)
       ds9 ((xasm ? ("__ASSEMBLER__=1" . cc-defs t) (cc-defs t)) + filedef src mp + fincs fi)
       _ (pin filemap 'l mp)
       r (src = "-" ? [1 (slurp in)]
            (uread src @ q (? (two? q) q !vb () (vb src @ h (string? h && [1 h])))))
       _ (two? r || udie 1 "cc: cannot open \(src)")
       wm (kc ? 2 1)                                 ; -C keeps the comments as tokens
       lx (xasm ? (clexm (deftext ds9 + <>r) (1 - #ds9) 2 wm) (clexm (deftext ds9 + <>r) (1 - #ds9) () wm))
       _ (okv? lx || ccdie lx src "cc: lex error in \(src)")
       _ (pin cppdeps 'l ())
       pp (cpp-text <>lx (incload vb is (cdir src)) src np kc)
       _ (okv? pp || ccdie pp src "cc: preprocessor error in \(src)")
       _ (t 'md && cc-deps src dst t)                ; -E -MD writes the dependencies as a compile does
       (dst ? (open dst "w" @ q (!(hot? q) ? (udie 1 "cc: cannot write \(dst)"), say q <>pp, close q))
              (puts <>pp, flush out)))
   ; an asm label's name through a wasm object, which has no symbol table to rename in: code
   ; names a symbol by nom, the object's name lists by string
   (wasm-labels an ob)
    (: t ({} @ t (map (k \ (pin t k (an k), pin t (nom k) (nom (an k)))) (keys an), t))
       (sub x) (two? x ? (sub <x . sub >x) (peep t x x))
       (two? (filter (k \ an k != k) (keys an)) ? (sub ob) ob))
   ; a wasm object is text: write-bytes walks a byte list, and a string lands as an empty file
   ; -- -S: the object -c lays, said as GNU assembly. a section's bytes are .byte rows, a symbol a
   ; label with its .globl, .type and .size, a relocation a .reloc at its place (one on a
   ; section through the label at its head); an inline asm
   ; blob that bears no fix is the text it was written in. it assembles to the object again --
   (obj-asm s tx)
    (: w (s 4 = 2)                                   ; elf64
       mach (rle16 s 18)
       at (mach = 40 ? "%" "@")
       shoff (w ? (rle64 s 40) (rle32 s 32))
       shes (rle16 s (w ? 58 46)) shn (rle16 s (w ? 60 48)) shx (rle16 s (w ? 62 50))
       ; a section: name type flags offset size link info align entsize
       (sh k) (shoff + k * shes @ b
                (w ? [(rle32 s b) (rle32 s (b + 4)) (rle64 s (b + 8)) (rle64 s (b + 24)) (rle64 s (b + 32))
                      (rle32 s (b + 40)) (rle32 s (b + 44)) (rle64 s (b + 48)) (rle64 s (b + 56))]
                     [(rle32 s b) (rle32 s (b + 4)) (rle32 s (b + 8)) (rle32 s (b + 16)) (rle32 s (b + 20))
                      (rle32 s (b + 24)) (rle32 s (b + 28)) (rle32 s (b + 32)) (rle32 s (b + 36))]))
       secs (map sh ^shn)
       (cstr o) (: (e i) (s i = 0 ? i (e (i + 1))) (snip s o (e o)))
       (sname h) (cstr ((secs shx) 3 + h 0))
       symh (filter (h \ h 1 = 2) secs @ l (two? l ? <l ()))
       strh (two? symh ? (secs (symh 5)) ())
       sz (w ? 24 16)
       ; a symbol: name info section value size
       (sym k) (symh 3 + k * sz @ b
                 (w ? [(cstr (strh 3 + rle32 s b)) (s (b + 4)) (rle16 s (b + 6)) (rle64 s (b + 8)) (rle64 s (b + 16))]
                      [(cstr (strh 3 + rle32 s b)) (s (b + 12)) (rle16 s (b + 14)) (rle32 s (b + 4)) (rle32 s (b + 8))]))
       syms (two? symh ? (map sym ^(symh 4 // sz)) ())
       (symnm k) (syms k @ y (((y 1) & 15) = 3 ? ".Lsec\(y 2)" (y 0)))
       (s64 v) (9223372036854775807 < v ? (v - 18446744073709551616) v)
       (s32 v) (2147483647 < v ? (v - 4294967296) v)
       ; a section's relocations: offset type symbol addend, the addend () where the field holds it
       (rels i)
        (catmap (h \ (? ((h 1 = 4 || h 1 = 9) && h 6 = i)
                       (: rela (h 1 = 4) es (w ? (rela ? 24 16) (rela ? 12 8))
                          (map (k \ h 3 + k * es @ b
                                 (w ? (rle64 s (b + 8) @ inf [(rle64 s b) (inf & 4294967295) (symnm (inf >> 32)) (rela ? (s64 (rle64 s (b + 16))) ())])
                                      (rle32 s (b + 4) @ inf [(rle32 s b) (inf & 255) (symnm (inf >> 8)) (rela ? (s32 (rle32 s (b + 8))) ())])))
                               ^(h 4 // es)))
                       ()))
                secs)
       (rname t) (peep (peep gf-relnames mach {}) t () @ n (string? n ? n (show t)))
       (rline r) ("\t.reloc ., " + rname (r 1) + ", " + r 2
                  + (r 3 @ a (? !(charm? a) "" (a = 0) "" (0 < a) ("+" + show a) (show a))) + "\n")
       (sline y) (: n (y 0) b ((y 1) >> 4) t ((y 1) & 15)
                    ((? (b = 1) "\t.globl \(n)\n" (b = 2) "\t.weak \(n)\n" "")
                     + (? (t = 2) "\t.type \(n),\(at)function\n" (t = 1) "\t.type \(n),\(at)object\n" "")
                     + (0 < y 4 ? "\t.size \(n),\(show (y 4))\n" "")
                     + n + ":\n"))
       (rows bs) (atom? bs ? "" ("\t.byte " + join "," (map show (take 16 bs)) + "\n" + rows (drop 16 bs)))
       (log2 n) (n <= 1 ? 0 (1 + log2 (n >> 1)))
       ; the blobs that may stand as text, by their first byte
       blobs (foldl (t \ p \ (p 0 @ bs (all (x \ charm? x || string? x) bs ?
                                       (elf-flat bs @ z (0 < #z ? (pin t (z 0) ([z (p 1)] . peep t (z 0) ())) t)) t)))
                    {} tx)
       (sect i)
        (: h (secs i) nm (sname h) base (h 3) n (h 4) bits (h 1 != 8)
           f (h 2)
           (fb m c) (0 < (f & m) ? c "")
           fl (fb 2 "a" + fb 1 "w" + fb 4 "x" + fb 16 "M" + fb 32 "S" + fb 1024 "T")
           ty (h 1 @ 1 "progbits" 8 "nobits" 7 "note" 14 "init_array" 15 "fini_array" t (show t))
           labs (foldl (t \ y \ (y 2 = i && ((y 1) & 15) != 3 && 0 < #(y 0) ? (pin t (y 3) (y . peep t (y 3) ())) t)) {} syms)
           rs (foldl (t \ r \ pin t (r 0) r) {} (rels i))
           (ev? o) (two? (peep labs o ()) || two? (peep rs o ()))
           (nextev o) (? (n <= o) n (ev? o) o (nextev (o + 1)))
           (clear? a b) (a = b ? 1 (ev? a ? 0 (clear? (a + 1) b)))
           ; the longest blob standing at o, no symbol or relocation inside it
           (blob o) (bits && o < n ? (filter (p \ o + #(p 0) <= n && snip s (base + o) (base + o + #(p 0)) = p 0
                                                 && !(two? (peep rs o ())) && clear? (o + 1) (o + #(p 0)))
                                            (peep blobs (s (base + o)) ()) @ l (two? l ? (foldl (a \ p \ (#(a 0) < #(p 0) ? p a)) <l >l) ()))
                                     ())
           (flush run) (? (two? run) (rows (rev run)) "")
           (go o run acc)
            (: here (map sline (rev (peep labs o ()))) rl (peep rs o () @ r (two? r ? [(rline r)] ()))
               pre (two? here || two? rl ? (rev (here + rl) + [(flush run)] + acc) acc)
               run1 (two? here || two? rl ? () run)
               (? (n <= o) (rev ([(flush run1)] + pre))
                  !bits (nextev (o + 1) @ e (go e () (["\t.zero \(show (e - o))\n"] + pre)))
                  (blob o @ p (two? p ? (go (o + #(p 0)) () ([(p 1 + "\n") (flush run1)] + pre))
                                         (go (o + 1) (s (base + o) . run1) pre)))))
           ("\t.section \(nm),\"\(fl)\",\(at)\(ty)" + (0 < (f & 16) ? ",\(show (h 8))" "") + "\n"
            + "\t.p2align \(show (log2 (h 7)))\n.Lsec\(i):\n" + join "" (go 0 () ())))
       keep (filter (i \ (secs i) 1 @ t (!(elem t [0 2 3 4 9 17]) && sname (secs i) != ".shstrtab")) ^shn)
       ; a weak name defined nowhere here is still weak, and a thread-local one still that
       weak (catmap (y \ (? (y 2 != 0) ()
                                 (((y 1) >> 4) = 2) ["\t.weak \(y 0)\n"]
                                 (((y 1) & 15) = 6) ["\t.type \(y 0),\(at)tls_object\n"]
                                 ())) syms)
       (join "" (weak + map sect keep)))
   (cc-obj src dst (t @ {'tgt tgt}))
    (pin cppdeps 'l (), pin asmtx 'on (t 'S), pin asmtx 'l (),
     cc-objbytes src t @ b
       (? (t 'S && tgt != 'wasm) (open dst "w" @ q
                                   (!(hot? q) ? (udie 1 "cc: cannot write \(dst)"),
                                    say q (obj-asm (elf-flat b) (rev (asmtx 'l))),
                                    close q))
          (tgt != 'wasm) (write-bytes dst b)
        (open dst "w" @ q
           (!(hot? q) ? (udie 1 "cc: cannot write \(dst)"),
            say q b,
            close q))),
     t 'md && cc-deps src dst t)
   ; the rule -MD asks for: the object, then its source and every file the #includes opened,
   ; in the order they opened, each once; -MMD leaves our own headers out. -MF names the file,
   ; else the object's with .d; -MT the target, else the object
   (cc-deps src dst t)
    (: ours (map (r \ "\(r)include/") (mroots ()))
       (sys? p) (any (starts? p) ours || (t 'vb && starts? p "include/"))
       hs (filter (p \ !(t 'mmd && sys? p)) (uniq (rev (peep cppdeps 'l ()))))
       df (t 'mf || (dst @ (b + ".o") "\(b).d" "\(dst).d"))
       txt ("\(t 'mt || dst): \(join " \\\n  " (src . hs))\n"
            + (t 'mp ? (join "" (map (h \ "\n\(h):\n") hs)) ""))
       (open df "w" @ q
          (!(hot? q) ? (udie 1 "cc: cannot write \(df)"),
           say q txt,
           close q)))
   ; the link path: every input lands as object bytes, crt0 first (its text is the entry), and
   ; ldlink binds the static exe. __love_start is weak here (calls main); moonlibc overrides it.
   ; x64's entry serves every kernel: linux zeroes rdi, freebsd hands the vector base there with
   ; a pad word maybe below argc, so zero says linux and freebsd pushes once to restore parity.
   ; netbsd rides the linux side, where 60 is umask: it returns, and 1 exits
   crt0 '((cmp r6 0)
          (br ne c0-fb)
          (mov r6 sp)
          (li r5 0)
          (call __love_start)
          (mov r3 r0)
          (mov r6 r3) (li r0 60) (sys)
          (mov r6 r3) (li r0 1) (sys)
          (label c0-fb)
          (push r6)
          (li r5 0)
          (call __love_start)
          (mov r6 r0) (li r0 1) (sys)
          (label __love_start)
          (push r6)
          (lea r5 r6 8)
          (ld r6 r6 0)
          (call main)
          (pop r6)
          (ret))
   ; the i386 entry: argc at [esp], the vector's address and what ebx says of the kernel handed to
   ; __love_start as cdecl arguments with esp 16-aligned at the call, then exit_group 252 (exit 1,
   ; a BSD's, if it returns)
   crt0-i386 '((mov r0 sp)
               (and sp sp -16)
               (sub sp sp 8)
               (li r1 1)                ; linux zeroes ebx at entry: osv 1
               (cmp r3 0)
               (br eq c0i-lx)
               (li r1 0)                ; both BSDs hand ps_strings there: os.c asks which
               (label c0i-lx)
               (push r1)
               (push r0)
               (call __love_start)
               (mov r3 r0) (li r0 252) (sys)
               (li r0 1) (sys)
               (label __love_start)
               (push r4) (mov r4 sp)
               (ld r1 r4 8)
               (ld r0 r1 0)
               (lea r2 r1 4)
               (push r2) (push r0)
               (call main)
               (mov sp r4) (pop r4)
               (ret))
   ; the arm entry: linux and freebsd zero r0, freebsd's 32-bit lane on arm64 hands the vector
   ; there, netbsd ps_strings -- zero is asked later (os.c), sp is freebsd, else netbsd. two
   ; pushes keep the alignment
   crt0-arm '((mov r2 sp)
              (cmp r0 0)
              (br eq c0r-ask)
              (cmp r0 r2)
              (br eq c0r-fb)
              (mov r0 r2)
              (li r1 3)
              (call __love_start)
              (mov r12 r0)
              (li r0 1) (raw (255 223))
              (label c0r-fb)
              (mov r0 r2)
              (li r1 2)
              (call __love_start)
              (li r7 1) (sys)
              (label c0r-ask)
              (mov r0 r2)
              (li r1 0)
              (call __love_start)
              (li r7 248) (sys)
              (li r7 1) (sys)
              (label __love_start)
              (push lr) (push r4)
              (lea r1 r0 4)
              (ld r0 r0 0)
              (call main)
              (pop r4) (pop lr)
              (ret))
   ; the a64 entry: linux zeroes x0 (sp is the vector), freebsd hands the vector base in x0.
   ; a64 cannot probe blind (netbsd's number is the svc immediate, freebsd sigills any but zero),
   ; so freebsd answers 2 and linux/netbsd are asked, sharing one exit (x8 93, svc 1).
   ; mov from sp must be lea: orr reads xzr at 31.
   crt0-a64 '((cmp r0 0)
              (br ne c0a-fb)
              (lea r0 sp 0)
              (li r1 0)
              (call __love_start)
              (li r8 93) (svcn 1)
              (label c0a-fb)
              (li r1 2)
              (call __love_start)
              (li r8 1) (sys)
              (label __love_start)
              (push lr)
              (lea r1 r0 8)
              (ld r0 r0 0)
              (call main)
              (pop lr)
              (ret))
   ; a dynamic exe's entry, its libc's. glibc's __libc_start_main takes main, argc, argv, no
   ; init or fini of ours, the loader's fini (rdx, x0, a0) and the stack's end; musl's the same
   ; leading six
   crt0-glibc-x64 '((li r4 0)
                    (mov r8 r2)
                    (ld r5 sp 0)
                    (lea r2 sp 8)
                    (and sp sp -16)
                    (mov r0 sp) (push r0) (push r0)
                    (li r1 0) (li r7 0)
                    (la r6 main)
                    (call __libc_start_main))
   ; ..and atexit, weak: glibc keeps it out of libc.so (libc_nonshared's) and bionic in its crt,
   ; both as __cxa_atexit(f, 0, the exe's handle 0); the push keeps x64's stack aligned
   (crt-atexit tgt) (? (tgt = 'x64) '((label atexit) (push r3) (li r5 0) (li r2 0) (call __cxa_atexit) (pop r3) (ret))
                       (thumb-hosted? tgt) '((label atexit) (push lr) (push r4) (li r1 0) (li r2 0) (call __cxa_atexit) (pop r4) (pop lr) (ret))
                       '((label atexit) (push lr) (li r1 0) (li r2 0) (call __cxa_atexit) (pop lr) (ret)))
   crt0-glibc-rv '((mov r5 r0)
                   (ld r1 sp 0)
                   (lea r2 sp 8)
                   (and sp sp -16)
                   (lea r6 sp 0)
                   (li r3 0) (li r4 0)
                   (la r0 main)
                   (call __libc_start_main))
   crt0-glibc-a64 '((mov r5 r0)
                    (ld r1 sp 0)
                    (lea r2 sp 8)
                    (lea r6 sp 0)
                    (li r3 0) (li r4 0)
                    (la r0 main)
                    (call __libc_start_main))
   ; ..bionic's __libc_init takes the kernel's block, main, and the exe's structors, here three
   ; empty slots on the stack (it never returns). bionic's loader runs an exe's init array but
   ; not its fini array, so a walker of it is registered first, to run after every atexit
   crt0-bionic-a64 '((lea r0 sp 0)
                     (mov r19 r0)
                     (la r0 c0b-fini) (li r1 0) (li r2 0)
                     (call __cxa_atexit)
                     (mov r0 r19)
                     (sub sp sp 32)
                     (li r9 0) (st sp 0 r9) (st sp 8 r9) (st sp 16 r9)
                     (lea r3 sp 0)
                     (li r1 0)
                     (la r2 main)
                     (call __libc_init)
                     (label c0b-fini)
                     (push lr) (push r19) (push r20)
                     (la r19 __fini_array_start) (la r20 __fini_array_end)
                     (label c0b-next)
                     (cmp r20 r19)
                     (br eq c0b-done)
                     (sub r20 r20 8)
                     (ld r9 r20 0)
                     (callr r9)
                     (jmp c0b-next)
                     (label c0b-done)
                     (pop r20) (pop r19) (pop lr)
                     (ret))
   ; ..arm's the same, its addresses pc-relative (a pie), its stack kept 8-aligned
   crt0-bionic-arm '((mov r4 sp)
                     (lap r0 c0ba-fini) (li r1 0) (li r2 0)
                     (call __cxa_atexit)
                     (mov r0 r4)
                     (sub sp sp 16)
                     (li r3 0) (st sp 0 r3) (st sp 4 r3) (st sp 8 r3)
                     (mov r3 sp)
                     (li r1 0)
                     (lap r2 main)
                     (call __libc_init)
                     (label c0ba-fini)
                     (push lr) (push r4) (push r5) (push r6)
                     (lap r4 __fini_array_start) (lap r5 __fini_array_end)
                     (label c0ba-next)
                     (cmp r5 r4)
                     (br eq c0ba-done)
                     (sub r5 r5 4)
                     (ld r6 r5 0)
                     (callr r6)
                     (jmp c0ba-next)
                     (label c0ba-done)
                     (pop r6) (pop r5) (pop r4) (pop lr)
                     (ret))
   ; the riscv entry: a non-zero a0 is freebsd's vector, handed down as 2; linux and netbsd
   ; are asked. linux exits by 94 in a7, netbsd 1 in t6 (holo's scratch, set raw), freebsd 1 in t0
   crt0-rv '((cmp r0 0)
             (br ne c0r-fb)
             (lea r0 sp 0)
             (li r1 0)
             (call __love_start)
             (li r7 94)
             (raw (147 15 16 0))      ; li t6, 1
             (sys)
             (label c0r-fb)
             (li r1 2)
             (call __love_start)
             (li r8 1) (sys)
             (label __love_start)
             (push lr)
             (lea r1 r0 8)
             (ld r0 r0 0)
             (call main)
             (pop lr)
             (ret))
   ; ..rv32's: argv a word past argc
   crt0-rv32 (map (f \ f = '(lea r1 r0 8) ? '(lea r1 r0 4) f) crt0-rv)
   ; mips o32: linux alone, the vector at sp. each call leaves its callee 16 home bytes
   ; below the frame, so the frames are made by hand
   crt0-mips '((mov r2 sp)
               (li r3 0)
               (lea sp sp -32)
               (call __love_start)
               (mov r2 r0)
               (li r0 4246)             ; exit_group
               (sys)
               (label __love_start)
               (lea sp sp -32)
               (st sp 28 lr)
               (lea r3 r2 4)
               (ld r2 r2 0)
               (call main)
               (ld lr sp 28)
               (lea sp sp 32)
               (ret))
   ; avr's reset, laid for one chip: its vector table (reset, then each __vector_N, weak, onto a
   ; stop), r1 and SREG cleared, SP at RAM's top, .data copied out of flash by lpm, .bss cleared,
   ; then exit (main ()): exit is weak, and stops with interrupts off. the copy and the clear
   ; answer to the names avr-gcc's objects ask for them by
   (crt0-avr dev)
    (: r (cite 'holo 'avr-devs dev) top (r 2 + r 3 - 1)
       ab (cite 'holo 'avr-bytes)
       (a mn ops) ['raw (ab 'avr5 mn ops)]
       (R n) ['r n]
       (K n) ['im n]
       ; an ldi or cpi whose immediate is a symbol's low or high byte
       (ks k mn d sym) (ab 'avr5 mn [(R d) (K 0)] @ [lo hi] ['raw [['fix 2 k sym (lo | hi << 8)]]])
       vs (map (i \ name "__vector_\(i)") (cup (jot (r 4))))
       ; X walks from lo up to hi, the loop body skipped into at its test
       (walk lo hi body)
        ([(ks 'avlo8 'ldi 26 lo) (ks 'avhi8 'ldi 27 lo) (ks 'avhi8 'ldi 17 hi) (a 'rjmp [['rel (2 * #body)]])]
         + body + [(ks 'avlo8 'cpi 26 hi) (a 'cpc [(R 27) (R 17)]) (a 'brne [['rel (0 - 2 * #body - 6)]])])
       ; each entry a jmp's four bytes, never relaxed: the table's place is the vector's number
       (vj v) ['raw [['fix 4 'avcall v 0x940c0000]]]
       fs [((vj '__init) . map vj vs)
        ['(label __init) (a 'eor [(R 1) (R 1)]) (a 'out [(K 0x3f) (R 1)])
         (a 'ldi [(R 28) (K (top & 255))]) (a 'ldi [(R 29) (K (top >> 8))]) (a 'out [(K 0x3e) (R 29)]) (a 'out [(K 0x3d) (R 28)])
         '(label __do_copy_data) (ks 'avlo8 'ldi 30 '__data_load__) (ks 'avhi8 'ldi 31 '__data_load__)]
        (walk '__data_start__ '__data_end__ [(a 'lpm [(R 0) ['ptr "Z+"]]) (a 'st [['ptr "X+"] (R 0)])])
        ['(label __do_clear_bss)]
        (walk '__bss_start__ '__bss_end__ [(a 'st [['ptr "X+"] (R 1)])])
        '((call main) (call exit) (label exit))
        (map (v \ ['label v]) vs)
        [(a 'cli ()) (a 'rjmp [['rel -2]])]]
       ws (map string (['exit '__do_copy_data '__do_clear_bss] + vs))
       (objelf 'avr (catall fs) () ws () ws () () () () ()))
   ; the integer helpers keep every register but their answers, whatever a caller's compiler
   ; assumes of them: the C bodies are preserve_all, keeping what they write, so a helper is a jmp
   ; to its body, or the moves below with what they overwrite kept around a call.
   ; the widening multiplies take gcc's registers, a short in r19:r18 or r27:r26, a long in
   ; r21:r18, moved (movw to from) to where the body's C calling convention wants them. they
   ; are their own member, avrmul.o over mul.c, so a link that wants none pays for none.
   ; long long's, a long long in r25:r18 and the right one in r17:r10 where the body's C wants them
   ; already: avr__muldi3.o and kin, a member a helper over di.c's and dicvt.c's L_ blocks, so a
   ; link pays for what it calls; avrdi.o's add, subtract, compare, negate and rotate laid here, the
   ; compares answering in SREG, the _s8 forms taking a signed byte in r26
   ; avrbit.o: popcount, parity, clz, ctz, ffs and bswap over bits.c, each operand where its body wants it
   avr-dis '(__muldi3 __mulsidi3 __umulsidi3 __divdi3 __udivdi3 __moddi3 __umoddi3 __ashldi3 __ashrdi3 __lshrdi3
             __floatdisf __floatundisf __fixsfdi __fixunssfdi)
   ; a member's wrapped helpers, [name answer-registers moves]
   (avr-hs nm)
    (: hl '(22 23 24 25) dl '(18 19 20 21 22 23 24 25) sl '((24 18) (22 26)) ll '((22 20) (20 18) (24 26))
       (? (nm = "avrmul.o") [['__umulhisi3 hl sl] ['__mulhisi3 hl sl] ['__usmulhisi3 hl sl] ['__muluhisi3 hl ll] ['__mulshisi3 hl ll]]
          (nm = "avrbit.o")
           (map (h \ [h (elem h '(__bswapsi2 __bswapdi2) ? (h = '__bswapsi2 ? hl dl) '(24 25)) ()])
                '(__popcounthi2 __parityhi2 __clzhi2 __ctzhi2 __ffshi2 __popcountsi2 __paritysi2 __clzsi2 __ctzsi2 __ffssi2
                  __bswapsi2 __popcountdi2 __paritydi2 __clzdi2 __ctzdi2 __ffsdi2 __bswapdi2))
          (elem nm ["avrdi.o" "avrcsv.o"]) ()
          (starts? nm "avr__") (name (snip nm 3 (#nm - 2)) @ h [[h (elem h '(__floatdisf __floatundisf) ? hl dl) ()]])
          [['__udivmodhi4 hl ()] ['__divmodhi4 hl ()] ['__udivmodsi4 dl ()] ['__divmodsi4 dl ()] ['__mulsi3 hl ()]]))
   ; every wrapped helper's answer registers by its name: a call to one writes those alone
   avr-houts (foldl (t \ m \ foldl (t2 \ h \ pin t2 (show <h) <>h) t (avr-hs m)) {}
                    (["avrhw.o" "avrmul.o" "avrbit.o"] + map (h \ "avr\(h).o") avr-dis))
   (avr-hw nm)
    (: ab (cite 'holo 'avr-bytes)
       hs (avr-hs nm)
       (s8 h o1 o2) [['label h] ['raw (catall ([(ab 'avr5 'eor '((r 0) (r 0))) (ab 'avr5 'sbrc '((r 26) (im 7))) (ab 'avr5 'com '((r 0)))
                                                 (ab 'avr5 o1 '((r 18) (r 26)))] + map (i \ ab 'avr5 o2 [['r (19 + i)] '(r 0)]) ^7))] '(ret)]
       (chain h o1 o2) [['label h] ['raw (catall (map (i \ ab 'avr5 (i = 0 ? o1 o2) [['r (18 + i)] ['r (10 + i)]]) ^8))] '(ret)]
       ; -Os's shared saves, avr-gcc's pairs from r17 down to a low pair L (18: none). a fn does
       ; ldi r26,L and call __csave, or with its frame (N bytes, r27) __csavef, which also pushes Y,
       ; moves sp down by N and points Y at it; each takes its return into Z and goes back by it. an
       ; exit jumps to __crestL, which pops rL up to r17 and returns for it; a framed one first to
       ; __crestf with X at __crestL and N in r30, which takes the frame down, pops Y and goes to X
       (pa mn ops) (ab 'avr5 mn ops)
       (pp p) (catall [(pa 'push [['r (p + 1)]]) (pa 'push [['r p]])])
       (sv p) (? (p = 2) (pp 2) (: tl (sv (p - 2)) (catall [(pp p) (pa 'cpi [['r 26] ['im p]]) (pa 'breq [['rel #tl]]) tl])))
       fr (catall [(pa 'push '((r 29))) (pa 'push '((r 28))) (pa 'in '((r 28) (im 0x3d))) (pa 'in '((r 29) (im 0x3e)))
                   (pa 'sub '((r 28) (r 27))) (pa 'sbc '((r 29) (r 1))) (pa 'in '((r 0) (im 0x3f))) (pa 'cli ())
                   (pa 'out '((im 0x3e) (r 29))) (pa 'out '((im 0x3f) (r 0))) (pa 'out '((im 0x3d) (r 28))) (pa 'adiw '((r 28) (im 1)))])
       body (catall [(pa 'pop '((r 31))) (pa 'pop '((r 30))) (: s (sv 16) (catall [(pa 'cpi '((r 26) (im 18))) (pa 'breq [['rel #s]]) s]))
                     (pa 'brtc [['rel #fr]]) fr (pa 'ijmp ())])
       csv ([[['label '__csave] ['raw (catall [(pa 'clt ()) (pa 'rjmp '((rel 2)))])]]
             [['label '__csavef] ['raw (catall [(pa 'set ()) body])]]
             [['label '__crestf]
              ['raw (catall [(pa 'add '((r 28) (r 30))) (pa 'adc '((r 29) (r 1))) (pa 'sbiw '((r 28) (im 1)))
                             (pa 'in '((r 0) (im 0x3f))) (pa 'cli ()) (pa 'out '((im 0x3e) (r 29))) (pa 'out '((im 0x3f) (r 0)))
                             (pa 'out '((im 0x3d) (r 28))) (pa 'pop '((r 28))) (pa 'pop '((r 29))) (pa 'movw '((r 30) (r 26))) (pa 'ijmp ())])]]]
            + map (p \ [['label (name "__crest\(p)")] ['raw (catall [(pa 'pop [['r p]]) (pa 'pop [['r (p + 1)]])])]]) [2 4 6 8 10 12 14 16]
            + [[['label '__crest18] '(ret)]])
       rs (? (nm = "avrcsv.o") csv (nm = "avrdi.o")
             [(chain '__adddi3 'add 'adc) (chain '__subdi3 'sub 'sbc) (chain '__cmpdi2 'cp 'cpc)
              [['label '__negdi2] ['raw (catall (map (n \ ab 'avr5 'com [['r n]]) '(25 24 23 22 21 20 19) + [(ab 'avr5 'neg '((r 18)))]
                                                 + map (n \ ab 'avr5 'sbci [['r n] ['im 255]]) '(19 20 21 22 23 24 25)))] '(ret)]
              (s8 '__adddi3_s8 'add 'adc) (s8 '__cmpdi2_s8 'cp 'cpc)
              [['label '__rotldi3]
               ['raw (catall ([(ab 'avr5 'push '((r 16))) (ab 'avr5 'andi '((r 16) (im 63))) (ab 'avr5 'breq '((rel 22)))]
                      + map (i \ ab 'avr5 (i = 0 ? 'add 'adc) [['r (18 + i)] ['r (18 + i)]]) ^8
                      + [(ab 'avr5 'adc '((r 18) (r 1))) (ab 'avr5 'dec '((r 16))) (ab 'avr5 'brne '((rel -22))) (ab 'avr5 'pop '((r 16)))]))]
               '(ret)]])
       (one [h outs mvs])
        (: ks (filter (n \ nelem n outs) (catall (map ([d _] \ [d (d + 1)]) mvs)))
           bd (name ("__c" + snip (string h) 1 #(string h)))
           (? !(two? mvs) [['label h] ['jmp bd]]
              [['label h] ['raw (catall (map (n \ ab 'avr5 'push [['r n]]) ks + map ([d s] \ ab 'avr5 'movw [['r d] ['r s]]) mvs))]
               ['call bd] ['raw (catall (map (n \ ab 'avr5 'pop [['r n]]) (rev ks)))] '(ret)]))
       ns (map (h \ string <h) hs + map (r \ string (<r 1)) rs)
       (objelf 'avr (catall (map one hs + rs)) () ns () () () () () () ()))
   ; the driver's libc: a link still owing strong symbols pulls moonlibc + lm + sys, compiled
   ; from the sources beside us, member by need. -nostdlib leaves it off. noms still owed are
   ; said at once (a misspelling, an undefined function, a goto label gen spells main.<lbl>)
   (qfew ns) (mfew (map (n \ "'\(n)'") ns))       ; a taste of the bag, each nom quoted
   (undie us) (udie 1 "cc: undefined reference to \(qfew us)")
   ; every .a on the line, read here so an unopenable one says `cc: cannot open x`
   (arload srcs paths tgt)
    (!(two? paths) ? ()
       (ldarch srcs
               (map (p \ (uread p @ r
                              (two? r || udie 1 "cc: cannot open \(p)",
                               ld-ar? <>r || udie 1 "cc: not an archive: \(p)",
                               [p <>r])))
                    paths)
               tgt))
   ; -- the runtime cache -- a member must be compiled to know what it defines, so the compiled
   ; runtime rides <cachedir>/moon/<sha256>.a, one archive per (compiler, target, os), its ranlib
   ; index answering the pull. the carried archives answer a stock tree; this, an edited one.
   ; the compiler's identity is the baked image's bytes, never the .l sources (a link before the
   ; image catches up would wear old codegen). no identity, no cache
   (sdir? st) (two? st && st 2 & 61440 = 16384)
   ; path's cachedir says where; none, or one that cannot be made, and nothing is kept
   (mcdir _)
    (cachedir 0 @ c
       (string? c && ("\(c)/moon/" @ d
          (umkdirs d 493, sdir? (stat d) && d))))
   ; the input-name predicates, ahead of every reader of them.
   (dota? p) (#p @ n (2 < n && p (n - 2) = 46 && p (n - 1) = 97))
   (dotc? p) (#p @ n (2 < n && p (n - 2) = 46 && p (n - 1) = 99))
   (dots? p) (#p @ n (2 < n && p (n - 2) = 46 && p (n - 1) = 115))   ; assembly
   (dotS? p) (#p @ n (2 < n && p (n - 2) = 46 && p (n - 1) = 83))    ; ..that the preprocessor reads first
   (dotsrc? p) (dotc? p || dots? p || dotS? p)                         ; a source this compiler lays an object from
   (doto? p) (#p @ n (2 < n && p (n - 2) = 46 && p (n - 1) = 111))
   (dotim? p) (p @ ((s && 0 < #s) + ".image") 1 0)
   (dotcid? p) (p @ ((s && 0 < #s) + ".cid") 1 0)
   ; the images: beside the love in a build tree, lib/love/ in a nest. not point-free: the
   ; lambda reads `d`
   (mcims d) (map (f \ [f (mccid (d + f))]) (sort (filter dotim? (readdir d))))
   ; a directory's whole text, names and bytes, sorted and recursive (the headers are input too)
   (mctree d)
    (foldl (a \ f \ (: p (d + f)
                       st (stat p)
                       (? !(two? st) a
                          (sdir? st) "\(a)\(f)/\n\(mctree "\(p)/")"
                          (uread p @ r "\(a)\(f)\n\(two? r ? <>r "")\n"))))
           "" (sort (readdir d)))
   ; the same walk with stats for bytes: it moves whenever an edit does, enough for a key
   (mcshape d)
    (foldl (a \ f \ (: p (d + f)
                       st (stat p)
                       (? !(two? st) a
                          (sdir? st) "\(a)\(f)/\n\(mcshape "\(p)/")"
                          "\(a)\(f)\n\(show st)\n")))
           "" (sort (readdir d)))
   ; the toolchain dirs, as bytes and as shape
   (mcsrctext home) (mctree "\(home)include/" + mctree "\(home)lib/")
   (mcsrcshape home) (mcshape "\(home)include/" + mcshape "\(home)lib/")
   ; a digest memoized under a shape: `mk` is the real read, tag parts the memos
   (mcmemo tag shape mk)
    (: d (mcdir ())
       k (string? d && sha256 "\(tag)\n\(shape)")
       hit (string? k && mcget d "\(k).cid" "cid1 ")
       (two? hit && utime "\(d)\(k).cid" (clock ()),        ; the sweep orders by use
        two? hit ? (snip <>hit 5 69)
          (mk () @ h
             (string? k && mcput d "\(k).cid" "cid1 \(h)\n",
              h))))
   (mcsrcid home)
    (mcmemo "moon-src 1" (mcsrcshape home) (_ \ sha256 (mcsrctext home)))
   ; the exe's path rides beside its content (two worktrees share cwd-relative include paths).
   ; the image is main.c's `love-image` pin, read as data (mooncc lives baked: a bare ref folds
   ; in the bake's value); unpinned, every *.image beside the binary. "<baked>" is the binary's own
   (mcid home)
    (: x (selfpath 0)
       d (string? x && cdir x)
       w (elem 'love-image (names ()) && [1 (ev 'love-image)])
       ims (two? w ? (<>w @ im
                        (? !(string? im) ()
                           (im = "<baked>") ["<baked>"]
                           [[im (mccid im)]]))
                     (string? d && mcims d + mcims "\(d)../lib/love/"))
       src (two? ims ? (mcsrcid home) "")
       ; the ablation knob compiles a different runtime; unset stays out of the key
       ab (getenv "MOON_ABLATE" @ s (string? s && 0 < #s ? "\nabl \(s)" ""))
       (two? ims ? (sha256 "moon-rt 2\n\(x)\n\(mccid x)\n\(show ims)\n\(src)\(ab)")))
   ; an entry, read back and checked for its magic -> (1 bytes) | ()
   (mcget d f mag)
    (: r (uread (d + f))
       s (two? r ? <>r "")
       (#mag <= #s && snip s 0 #mag = mag ? [1 s] ()))
   ; write beside, then rename onto: racing links land the same bytes and none reads a torn one.
   ; failures are silent: a cache is never owed a link's correctness
   (mcput d f bs)
    (: p (d + f)
       t "\(p).\(getpid ())"
       q (open t "w")
       (hot? q ? (say q bs, close q),
        hot? q && !(rename t p) ? () (unlink t),       ; anything but (): the rename lost
        ()))
   ; a file's identity is its bytes, memoized under its stat; with no cache the stat stands in
   (mccid p)
    (: st (stat p)
       d (mcdir ())
       k (string? d && two? st && sha256 "moon-cid 1\n\(p)\n\(show st)")
       hit (string? k && mcget d "\(k).cid" "cid1 ")
       (two? hit && utime "\(d)\(k).cid" (clock ()),        ; the sweep orders by use
        two? hit ? (snip <>hit 5 69)
          (uread p @ r
             (!(two? r) ? (show st)
                (sha256 <>r @ h
                   (string? k && mcput d "\(k).cid" "cid1 \(h)\n",
                    h))))))
   ; bounded by count, not age (rebuilds mint generations fast), swept on every link, ordered
   ; by use -- the touch on a hit
   (mcsweep d)
    (: mckeep 32                                       ; ~400K each
       ; one generation per (worktree, lane, target), hence the room. archives and .cid memos
       ; are each bounded; anything else goes
       _ (foldl (a \ f \ dota? f || dotcid? f ? a (unlink (d + f), a)) 0 (readdir d))
       (ages pk) (foldl (a \ f \ stat (d + f) @ st
                                   (pk f && two? st ? (a + [[(st 1) f]]) a))
                        () (readdir d))
       (go l k most) (!(two? l) ? 0
                       (<l @ e
                          (most <= k && unlink (d + <>e),
                           go >l (k + 1) most)))
       (old pk most) (go (sortby (a \ b \ <b <= <a) (ages pk)) 0 most)
       (old dota? mckeep,
        old dotcid? mckeep))
   ; the pure runtime identity: names and bytes of the headers + lib sources, nothing of the
   ; machine. mkrt.l stamps it beside the carried archives; it travels, so the formula is fixed
   (rtcid home)
    (mcmemo "moon-rtcid 1" (mcsrcshape home)
     (_ \ sha256 "moon-rtc 1\n\(mcsrctext home)"))
   ; the carried runtime: each ISA's compiled archive beside the source blob (runtime-ar), served
   ; only when the home hashes to the stamped id. cut under -os linux: impl.h parts the kernels
   ; at run time. i386 and arm have no translation tables, so their BSDs owe a compile (#error);
   ; a hosted isa under -os none owes one too, whose door answers ENOSYS. a bare isa's archive
   ; speaks no kernel under any os
   (rtcut? tgt os) (? (os = 'none && !(rtbare? tgt)) 1 (elem tgt '(i386 arm rv32) && elem os '(freebsd netbsd dragonfly)))
   (rtcarried home tgt os)
    (? (rtcut? tgt os) ()
       (string tgt @ nm
          (string? home && rtcid home != runtime-ar "id" ? ()
             (runtime-ar nm @ a
                (string? a && 8 <= #a && snip a 0 8 = "!<arch>\n" ? a ())))))
   ; a runtime table as runtime-ar reads it, entries of name[16] ref[16] len[8] and the bytes
   ; padded to 8: `id`, `base` (base's archive, one zstd frame), then each of ars, [isa archive]
   ; in order, base's first, a frame against its kin's archive or the base's; 40 zero bytes end it. no ars
   ; lays the id alone. -> the bytes, or () if zstd refuses an archive. mkrt.l's and the bake's
   ; the kin a frame shares most with: t32 is t32a's code without a kernel, t32sp t32's softened
   rt-refs {"t32" "t32a" "t32sp" "t32"}
   ; every isa a table may carry, in the Makefile's rt_all order
   rt-isas '("x64" "a64" "rv64" "i386" "t32a" "rv32" "mips" "wasm" "t16" "t32" "t32sp" "xtensa")
   ; a table carrying isas (names, the first the base) from the runtimes in reach: carried,
   ; else compiled (rtarch, which caches). the id is home's, else the carried one. -> the bytes
   ; or () with the isa that failed said
   (rtpack isas)
    (: home (mhome ()) vb (string? home ? () (mblob ()))
       cid (string? home ? rtcid home (runtime-ar "id"))
       (one i) (: _ (rtcarried home (name i) 'linux @ c (string? c ? 0 (say err "bake: compiling the \(i) runtime\n")))
                  a (rtarch home (name i) 'linux vb ())
                  (string? a ? [i a] (say err "bake: no \(i) runtime\n", ())))
       ars (map one isas)
       (all two? ars ? (rttable (string? cid ? cid "") (two? isas ? <isas "") ars) ()))
   (rttable cid base ars)
    (: (zs k) (string (map (_ \ 0) ^k))
       (le8 v) (string (map (i \ (v >> (8 * i)) & 255) ^8))
       (ent nm ref s) (nm + zs (16 - #nm) + ref + zs (16 - #ref) + le8 #s + s + zs ((8 - (#s & 7)) & 7))
       (ar i) (: (go l) (? (atom? l) () (<l 0 = i) (<l 1) (go >l)) (go ars))
       isas (map cap ars @ is (elem base is ? (base . filter (i \ i != base) is) is))
       (ref i) (rt-refs i @ k (string? k && elem k isas ? k "base"))
       ba (ar base)
       (z i) (: a (ar i) r (ref i @ k (k = "base" ? ba (ar k)))
                (zstde-by a r 19))
       zb (string? ba ? (zstde ba 19) ())
       (ent "id" "" cid @ h
          (? (atom? ars) (h + zs 40)
             !(string? zb) ()
             (foldl (a \ i \ string? a && (z i @ f (string? f ? (a + ent i (ref i) f) ()))) (h + ent "base" "" zb) isas @ t
                (string? t ? (t + zs 40) ())))))
   ; the isas no kernel runs on, whose leaves are nosys.c's
   (rtbare? tgt) (elem tgt '(t16 t32 t32sp xtensa))
   ; the built runtime: -rt DIR names group archives as make lays them, DIR/<isa>/<group>.a
   ; (mkrt.l -m), cut under linux like the carried ones and refused where those are. served
   ; only whole, in roster order; a roster member short, and the cache answers, said once;
   ; an isa make built none for goes to the cache unsaid.
   ; the directory is trusted to be this compiler's over these sources: make's order says so
   (rtbuilt dir home tgt os vb)
    (? (!(string? dir) || rtcut? tgt os || !(sdir? (stat "\(dir)/\(tgt)"))) ()
       (: d "\(dir)/\(tgt)/"
          (add t f) (uread (d + f) @ r
                       (dota? f && two? r && ld-ar? <>r ? (foldl (t \ m \ pin t <m <>m) t (rt-armems <>r)) t))
          t (foldl add {} (stat d @ st (sdir? st ? (sort (readdir d)) ())))
          want (map cap (rtplan home tgt 'linux vb))
          lack (filter (n \ !(string? (peep t n ()))) want)
          (two? lack ? (say err "cc: -rt \(dir): \(tgt) lacks \(#lack) of \(#want) members (\(mfew lack)); compiling the runtime\n", ())
             (arbytes (map (n \ [n (t n)]) want)))))
   ; the carried archive first, then the built one; the cache key is cut only on the lane they refused
   (rtarch home tgt os vb rtd)
    (rtcarried home tgt os @ cr
       (string? cr ? cr
        (rtbuilt rtd home tgt os vb @ bl
         (string? bl ? bl
          ; the key carries the OS: two kernels' archives can share a target name
          (: id (string? home && mcid home)
             cd (string? id && mcdir ())        ; no identity, no cache, no directory made
             k (string? cd && string? id && sha256 "\(id)\n\(tgt)\n\(os)")
             hit (string? k && mcget cd "\(k).a" "!<arch>\n")
             _ (two? hit && utime "\(cd)\(k).a" (clock ()))        ; the sweep orders by use
             bs (two? hit ? <>hit
                   (arbytes (rtmems home tgt os vb) @ b
                      (string? k && mcput cd "\(k).a" b,
                       b)))
             (string? cd && mcsweep cd,
              bs))))))
   ; the roster: [name source includes] per member, an empty source naming one laid, not
   ; compiled. moonlibc's .c files and one level down, flattened with _ (an archive resolves by
   ; name alone; time.c and sys/time.c share a basename)
   (rtplan home tgt os vb)
    (: disk (string? home)                ; () home = the blob lane: paths are vb keys
       ndir (disk ? "\(home)lib/moonlibc/" "lib/moonlibc/")
       inc  (disk ? "\(home)include/" "include/")
       (dotobj n) (dotc? n ? "\(snip n 0 (#n - 2)).o" n)
       (src-text p) (? disk (uread p @ q (two? q ? (q 1) "")) (vb p @ h (string? h ? h "")))
       (swap47 s) (: n #s c (cask n)
                     _ (pour c 0 s 0 n)
                     (each ^n (i \ peep c i 0 = 47 && pin c i 95), string c))
       (nlmems d)
        (disk ?
           (foldl (a \ e \ d + e @ p
                             (? (dotc? e) (a + [[(dotobj e) p]])
                                (sdir? (stat p))
                                 (a + foldl (a2 \ f \ a2 + [[(dotobj "\(e)_\(f)") "\(p)/\(f)"]])
                                            () (sort (filter dotc? (readdir p))))
                                a))
                  () (sort (readdir d)))
           ; the carried source: the same pairs off vb's keys
           (foldl (a \ k \ snip k #d #k @ sub
                             (dotc? sub ? (a + [[(dotobj (swap47 sub)) k]]) a))
                  () (sort (filter (k \ starts? k d) (keys vb)))))
       ; the 32-bit isas have no 64-bit divide: gen calls rt.c's __udivdi3 and kin. avr's runtime
       ; is its helpers alone, under libgcc's names: a file's L_ blocks a member each, compiled
       ; with its L_ defined, and avr-hw's members laid here
       (? (tgt = 'avr) (foldl (a \ [o p] \ (: ls (filter (l \ starts? l "#ifdef L_") (lines (src-text p)))
                                              (a + (two? ls ? (map (l \ (snip l 9 #l @ x ["\(snip o 0 (#o - 2))_\(x).o" p [inc] ["L_\(x)"]])) ls)
                                                              [[o p [inc]]]))))
                              () (nlmems (disk ? "\(home)lib/avr/" "lib/avr/"))
                        + map (n \ [n "" ()]) (["avrhw.o" "avrmul.o" "avrdi.o" "avrbit.o" "avrcsv.o"] + map (h \ "avr\(h).o") avr-dis))
          (map ((a b) \ [a b [inc]]) (nlmems ndir + (!(elem tgt '(x64 a64 rv64 wasm)) ? [["rt.o" (disk ? "\(home)lib/rt.c" "lib/rt.c")]] ()))
           + (elem tgt '(x64 a64 rv64 i386 t32a rv32 mips t16 t32 t32sp xtensa) ? [["mksys.o" "" ()]] ()))))
   ; the members compile under the link's os (impl.h's table opens on it)
   (rtflags tgt os vb is ds) (pins (fseed tgt 'moon) 'os os 'is is 'ds ds 'vb vb)
   ; one roster member, compiled -> [name bytes]
   (rtmem1 tgt os vb e)
    (: nm (e 0) src (e 1) is (e 2) ds (e 3)
       [nm (!#src ? (elf-flat (tgt = 'avr ? (avr-hw nm) (mksys-bytes tgt)))
                    (elf-flat (cc-objbytes src (rtflags tgt os vb is ds))))])
   ; every member compiled, ready to index -- our own sources reaching only our own headers.
   (rtmems home tgt os vb) (map (rtmem1 tgt os vb) (rtplan home tgt os vb))
   (rtpull srcs tgt os nostd vb bare rtd pie)
    (: mach (hf tgt 'em)
       ; crt0's __love_start is weak, so a runtime in reach owes its own outright when the set owes
       ; the runtime anything or lays a constructor: nothing else pulls it. a set that owes nothing
       ; runs crt0's tail alone. a bare link has no crt0 to call it. a thread template owes it
       ; regardless, for the first thread's copy, and a pie for the slide of its data's addresses. a set with a strong one of its own (a board's startup) owes none
       lg (ldledger srcs mach) dt <lg
       home (!nostd && mhome ())
       owed (!(lg 3 "__love_start") && (lg 2 || (two? <>lg || lg 4 || pie) && !bare && !nostd && (string? home || vb))
             ? ("__love_start" . <>lg) <>lg)
       ; -nostdlib: no runtime, so an owed nom is undefined
       _ (nostd && two? owed && undie owed)
       ; owed and no runtime in reach: the certain fact first
       (two? owed && !(string? home) && !vb
        && udie 1 "cc: undefined reference to \(qfew owed); no runtime in reach to supply it either (looked in \(mfew (mroots ()))) -- check the spelling, then the nest",
        nostd || !(two? owed) || !(string? home) && !vb ? ()      ; nothing owed compiles nothing
          ; every file but crt0 saying it prints no float, the float door binds to its empty twin;
          ; a member pulled that prints one takes the pull again with the door whole
          ((rtarch home tgt os vb rtd @ ar
              (any (p \ <p != "crt0" && !(ld-wkundef? <p <>p mach "__moon_nofp")) srcs ? (arpull "moon-runtime" ar dt owed mach)
                 (arpull9 "moon-runtime" ar dt owed mach ["__fmt_fp"] @ p1
                    (any (m \ ld-wkundef? <m <>m mach "__moon_fp") <p1 ? (arpull "moon-runtime" ar <(ldledger srcs mach) owed mach) p1)))) @ pr
             ; the owe left at the end is exactly what nothing defines, said whole
             (two? <>pr && undie <>pr,
              <pr))))
   ; -- the wasm link -- objects are gen tuples as text (or a container, wasm-tu-read), the
   ; runtime the same members for wasm, by need; __love_sys, the page loader's, is the one import.
   ; crt0 lays a stack in data for __love_start
   (wasm-tu text) (wasm-tu-read text @ r (two? r ? r (udie 1 "cc: not a wasm object")))
   crt0-wasm '(((label _start) (la r0 __love_osstack) (call __love_start) (mov r1 r0) (li r0 231) (call __love_sys) (ret)
                (label __love_start) (push lr) (lea r1 r0 8) (ld r0 r0 0) (call main) (pop lr) (ret))
               ((label __love_osstack) (raw (1 0 0 0 0 0 0 0 (fix 8 abs64 __love_argv0 0) 0 0 0 0 0 0 0 0
                                           0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0))
                (label __love_argv0) (raw (97 46 111 117 116 0)))
               ("_start" "__love_start") ("__love_osstack") () () () () () () () ("__love_start"))
   ; the runtime for wasm: rtmems' members under the wasm target (text objects) -> ((name
   ; text) ..), off the carried archive when it answers, else cached whole as one text under
   ; the same key law as the ELF archives
   (wasm-rt home os vb) (rtcarried home 'wasm os @ cr (string? cr ? (rt-armems cr) (wasm-rt1 home os vb)))
   ; an archive's members [name bytes], past the index and the long-name table
   (rt-armems s)
    (: fld (cite 'holo 'ld-arfld) next (cite 'holo 'ld-arnext) mem (cite 'holo 'ld-armem)
       lt ((cite 'holo 'ld-arlong) s)
       (go off acc) (? (#s < off + 60) (rev acc)
                       (elem (fld s off 16) '("/" "//")) (go (next s off) acc)
                       (go (next s off) (mem s off lt . acc)))
       (go 8 ()))
   (wasm-rt1 home os vb)
    (: id (string? home && mcid home)
       cd (string? id && mcdir ())
       k (string? cd && string? id && sha256 "\(id)\nwasm\n\(os)")
       hit (string? k && mcget cd "\(k).wrt" "wrt1\n")
       _ (two? hit && utime "\(cd)\(k).wrt" (clock ()))
       txt (two? hit ? (snip <>hit 5 #<>hit)
              (show (rtmems home 'wasm os vb) @ s
                 (string? k && mcput cd "\(k).wrt" "wrt1\n\(s)",
                  s)))
       <(sound txt))
   ; the inputs stay TEXT until the link reads them, and what is held of each here is its
   ; ledger alone: the link's live set is one copy of the program, not three
   ; what a program's module shows when nothing is asked: its entry both ways (the loader's
   ; _start, a process's __love_start), the heap door the loader marshals strings through, and
   ; the wake it calls where a module has one
   wasm-face '("_start" "__love_start" "wake")
   wasm-heap '("malloc" "free")        ; the loader's string door: a root beside a named export, else shown where laid
   (cc-wasm ins dst (t @ {'tgt tgt 'os os 'nostd nostd 'vb vb}))
    (: os9 (!os ? 'linux os)                          ; the loader speaks linux's numbers
       t9 (pin t 'os os9)
       texts (map (f \ (? (dotsrc? f) (cc-objbytes f t9)
                          (doto? f) (uread f @ r (two? r ? <>r (udie 1 "cc: cannot open \(f)")))
                          (udie 2 "cc: not a .c/.o input for wasm: \(f)")))
                  ins)
       tsyms (map (x \ wasm-tu-syms (wasm-tu x)) texts)          ; (defs . refs) each
       ; the runtime by need: a member whose defs meet an owed name joins, and its own
       ; wants join the owe, until nothing more is owed or nothing more answers
       ledger (ss \ (: defs {} refs {}
                       (map (s \ (map (d \ pin defs d 1) <s,
                                   map (r \ pin refs r 1) >s))
                            ss,
                        filter (r \ !(defs r)) (keys refs))))
       ; crt0 rides when an input defines main; a module with a face of its own needs no entry
       entry? (foldl (a \ s \ a || elem 'main <s) 0 tsyms)      ; a ledger names noms
       base (entry? ? (crt0-wasm . texts) texts)
       bsyms (entry? ? (wasm-tu-syms crt0-wasm . tsyms) tsyms)
       ; crt0's __love_start is weak, so a runtime in reach owes its own outright, as on elf
       home (!nostd && mhome ())
       ; a module with no main shows every function, as --export-all asks: its exports are its
       ; face. else the named exports, which the runtime owes like any reference
       wx (map nom (rev (t 'wx)))
       whole? (t 'wxall || !entry?)
       bdefs (catmap cap bsyms)
       owed0 (ledger bsyms @ l0 (l0 + filter (x \ nelem x l0 && nelem x bdefs) wx) @ l
                (entry? && !nostd && (string? home || vb) ? ('__love_start . l) l))
       rt (two? owed0 && !nostd && wasm-rt home os9 vb)
       mems (map (m \ [(m 0) (m 1) (wasm-tu-syms (wasm-tu (m 1)))]) rt)   ; name, text, ledger
       ; the float door as on elf: its empty twin while every file and member prints no float
       (tuw x) (wasm-tu x @ u (11 < #u ? (u 11) ()))
       (pullx shun) (filter (m \ m 0 != shun) mems @ ms9
                      (: (go set owed) (: hit (filter (m \ foldl (a \ d \ a || elem d owed) 0 <(m 2)) ms9)
                                          new (filter (m \ !(elem m set)) hit)
                                          (!(two? new) ? set
                                             (set + new @ set2 (go set2 (ledger (bsyms + map (m \ m 2) set2))))))
                         (go () owed0)))
       picked (any (x \ !(elem "__moon_nofp" (tuw x))) texts ? (pullx "fmt_fmtnofp.o")
                 (pullx "fmt_fmtfp.o" @ p1 (any (m \ elem "__moon_fp" (tuw (m 1))) p1 ? (pullx "fmt_fmtnofp.o") p1)))
       all (base + map (m \ m 1) picked)
       ; a name nothing answers is the program's refusal, not an internal one
       imps (t 'wundef ? 'any '("__love_sys"))
       m (trap (a \ wasm-link a (pin (whole? ? {'imports imps 'exports 'all}
                                                {'imports imps 'exports (map show wx)
                                                 'exports? (two? wx ? (wasm-face + wasm-heap) wasm-face) 'offers wasm-heap})
                                       'mem32 (t 'wm32 ? 1 0)))
               all
               (a \ b \ a @ 'wasm-undefined
                          (udie 1 "cc: wasm: no \(join " " (map show b)), wanted by \(join " " ins)")
                          'wasm-unresolved
                          (udie 1 "cc: nothing defines \(show b), wanted by the wasm link of \(join " " ins)")
                          (scare a b)))
       q (open dst "w")
       (!(hot? q) ? (udie 1 "cc: cannot write \(dst)"),
        say q (wasm-emit m),
        close q,
        0))
   (cc-link ins dst t) (t 'tgt @ 'wasm (cc-wasm ins dst t) (cc-link-elf ins dst t))
   (cc-link-elf ins dst (t @ {'is is 'ds ds 'tgt tgt 'os os 'pie pie 'org org 'dorg dorg
                          'nostd nostd 'vb vb 'ni ni 'rdme rdme 'relo relo 'so so 'libs libs 'static static 'ip ip 'xk xk 'gcs gc}))
    ; a BSD links where mksys lays the translation tail (impl.h's LvOsTranslate):
    ; x64, a64 and rv64. elsewhere os.c has no tables for it, so it is refused here
    (: _ (elem os '(freebsd netbsd) && !(elem tgt '(x64 a64 rv64))
          && udie 1 "cc: -os \(os) links on x64, a64 and rv64 only")
       _ (os = 'dragonfly && tgt != 'x64 && udie 1 "cc: -os dragonfly links on x64 only")
       ars (filter dota? ins)
       srcs (map (f \ (? (dotsrc? f) [f (elf-flat (cc-objbytes f t))]
                         (doto? f) (uread f @ r
                                      (two? r ? [f <>r]
                                                (udie 1 "cc: cannot open \(f)")))
                         (udie 2 "cc: not a .c/.s/.o/.a input: \(f)")))
                 (filter (f \ !(dota? f)) ins))
       ; a thumb link is a board's: the image lays at the address the core boots from, and
       ; no crt0 rides first: the first text byte is the vector table. t32 with a kernel named is
       ; hosted, as i386 is. rv32 and mips under -os none are a board's too, entered at _start; xtensa links
       ; only so, moonlibc not yet speaking its syscalls
       arm? (rtbare? tgt || elem tgt '(rv32 mips) && os = 'none)
       ; an avr link is its chip's: the vector table and the memory map are the device row's
       av (tgt = 'avr)
       dev (av && (t 'mmcu || udie 2 "cc: an avr link needs -mmcu=chip, whose row lays the vectors and the memory map"))
       _ (av && (pie || so || charm? org || charm? dorg) && udie 2 "cc: an avr link lays its chip's map: no -pie, -shared, -Ttext or -Tdata")
       _ (arm? && pie && udie 2 "cc: -pie needs an MMU; a bare link is bare metal")
       _ (so && (pie || arm?) && udie 2 "cc: -shared lays a shared object alone, on a hosted target")
       _ (arm? && !(charm? org) && udie 2 "cc: a bare link needs -Ttext <addr>")
       ; -dynamic-linker: a pie the system's loader runs, its libc the one that loader keeps
       ; (android's under /system), what it lacks imported from the -l libraries
       dx (string? ip)
       _ (dx && (so || static || arm?) && udie 2 "cc: -dynamic-linker lays a hosted executable: no -shared, -static or bare link")
       bionic (dx && starts? ip "/system/")
       _ (dx && !(elem tgt '(x64 a64 rv64) || bionic && thumb-hosted? tgt) && udie 1 "cc: -dynamic-linker links on x64, a64 and rv64, and arm under /system")
       ; the two --emit-relocs cannot answer: 64-bit has its own table under -pie, and t32's
       ; `la` splits an address across MOVW/MOVT
       _ (relo && !arm? && udie 2 "cc: \(tgt): no --emit-relocs; a 64-bit link carries its own table under -pie")
       _ (relo && tgt = 't32 && udie 2 "cc: --emit-relocs cannot answer -t t32: its `la` splits an address across MOVW/MOVT, which no loader can slide -- -t t32sp pools it")
       ; the board's map: -Ttext alone is one region (code and data share a memory); -Tdata
       ; splits it as an xip mcu wants -- .data stored after the code, copied off __data_load__;
       ; xtensa's instruction memory takes words alone, so its constants go with the data
       ; avr's: flash from 0, RAM from the chip's start at 0x800000 up, rodata in RAM so a data
       ; pointer reads it; each holds no more than the chip has
       runs (? av (cite 'holo 'avr-devs dev @ r [['at 0 'text ['room (r 1)]] ['copy (0x800000 + r 2) 'rodata 'data 'bss ['room (r 3)]]])
               !(charm? dorg) [['at org 'text 'rodata 'data 'nifs 'bss]]
               (tgt = 'xtensa) [['at org 'text 'nifs] ['copy dorg 'rodata 'data 'bss]]
               [['at org 'text 'rodata 'nifs] ['copy dorg 'data 'bss]])
       _ (bionic && !(tgt = 'a64 || thumb-hosted? tgt) && udie 1 "cc: -dynamic-linker under /system links on a64 and arm")
       ; moonlibc is laid hard-float: a softfp link takes its libc from the loader, or none
       _ (elem 'sfp xk && !(so || dx || nostd) && udie 2 "cc: -mfloat-abi=softfp links with -shared, -dynamic-linker or -nostdlib: moonlibc passes floats in the float file")
       c9 (? dx (tgt @ 'a64 (bionic ? crt0-bionic-a64 crt0-glibc-a64) 'rv64 crt0-glibc-rv (_ && thumb-hosted? tgt) crt0-bionic-arm crt0-glibc-x64)
             (tgt @ 'a64 crt0-a64 'rv64 crt0-rv 'rv32 crt0-rv32 'mips crt0-mips ('i386 || 'i386m16) crt0-i386 (_ && thumb-hosted? tgt) crt0-arm crt0))   ; x64's serves every kernel
       ent (? dx ["_start" "atexit"] '("__love_start"))
       all (? av (["crt0" (elf-flat (crt0-avr dev))] . srcs)
              (arm? || so) srcs
                   (["crt0" (elf-flat (objelf tgt (dx ? (['label '_start] . c9 + crt-atexit tgt) c9) () ent () (dx ? ["atexit"] ent) () () () () ()))] . srcs))
       ; the archives first, then whatever the runtime still owes: a library the
       ; line named is what the link meant, and the implicit one is the fallback.
       lib (all + arload all ars tgt)
       ; a shared object pulls no runtime: what it owes it imports, from the -l libraries
       set (so || dx ? lib (lib + rtpull lib tgt os nostd vb (arm? || av) (t 'rtd) pie))
       prod "love \(<(usplit 43 love-version))"
       ; an image past its chip's room is the program's refusal, not an internal one
       ps (? av (trap (_ \ ldbare32 tgt runs set () relo gc) 0
                      (a \ b \ (a = 'link-overfull ? (udie 1 "cc: the image overfills \(dev)'s \((b 0) < 0x800000 ? "flash" "RAM"): \(b 1) bytes, room for \(b 2)")
                                  (scare a b))))
             arm? (ldbare32 tgt runs set () relo gc)
             (so || dx) (trap (_ \ ldshared tgt (last (usplit 47 dst)) (map (l \ l @ (":" + f) f "lib\(l).so") libs) set prod (dx ? ip ()) (elem 'sfp xk)) 0
                          (a \ b \ (a = 'link-tls-exec ? (udie 1 "cc: the thread-local '\(b)' is reached as a program's own: compile it with -fpic for a -shared object")
                                      (scare a b))))
             (ldlink tgt pie org set prod rdme (elem 'sfp xk) gc))
       ; the ei_osabi brand is ldlink's, so kore's `ld` and this driver agree
       nw (ld-write dst ps)
       (nom? nw && udie 1 "cc: cannot write \(dst) -- \(nw)",
        chmod dst 493))
   usage "usage: mooncc [-c] [-pie] [-shared] [-dynamic-linker path] [--emit-relocs] [-rt dir] [-Wl,--export=name] [-Wl,--export-all] [-Wl,--allow-undefined] [-x c] [-t x64|a64|rv64|rv32|xtensa|mips|t32|avr] [-mmcu=chip] [-os linux|inle|none|freebsd|netbsd|dragonfly] [-Ttext addr] [-Tdata addr] [-I dir] [-D name[=val]] [-U name] [-lname] [-freadme=F] [-o out] in.c|in.o|lib.a|- .."
   ; a flag's numeric argument: 0x.. hex or decimal (-Ttext 0x80000000)
   (tonum s)
    (: n #s
       hex (2 < n && s 0 = 48 && (s 1 = 120 || s 1 = 88))
       (go i acc b) (n <= i ? acc
                       (: c (s i)
                          d (? (48 <= c <= 57) (c - 48)
                               (97 <= c <= 102) (c - 87)
                               (65 <= c <= 70) (c - 55)
                               (udie 2 usage))
                          (d < b || udie 2 usage,
                           go (i + 1) (acc * b + d) b)))
       (hex ? (go 2 0 16) (go 0 0 10)))
   ; -pie links an et_dyn static-pie that slides its abs64 pointers at startup; the default is
   ; a fixed-base et_exec
   (glu? a ch) (2 < #a && a 0 = 45 && a 1 = ch)
   ; the cc tolerance: advisory families (-W, -O, -g, -pipe) ride through so `CC=mooncc`
   ; drives a gcc recipe; an -f or -m is honoured or refuses by name (fok?), and -Wl,/-Wa,/-Wp,
   ; carry real arguments and refuse. -L: we search no library
   ; path. -l/-L glued only, so a bare one refuses rather than eat the next word
   ; -- the dialects --
   ; -std= is loud: reading one dialect as another is worse than refusing. `moon`, the default, is
   ; C plus extensions C rejects outright (a strict superset); `c` is strict C (C11; the iso names
   ; are one dialect to codegen). no `holyc` row: real HolyC would fail on line 1
   stds {"moon" 'moon
         "c" 'c "c89" 'c "c90" 'c "c99" 'c "c11" 'c "c17" 'c "c18" 'c "c23" 'c23
         "gnu89" 'c "gnu90" 'c "gnu99" 'c "gnu11" 'c "gnu17" 'c "gnu18" 'c "gnu23" 'c23}
   (stdof w) (stds w)                            ; a tablet indexes itself; () is the miss
   ; sorted: `keys` answers hash order
   (stdnames _) (ujoin (sort (keys stds)))
   ; a pre-pass: -std= interacts with nothing else on the line
   (std-take as)                                   ; -> (dialect args-without-std)
    (: (go l dia acc)
        (!(two? l) ? [dia (rev acc)]
           (<l @ a
              (a @ ("-std=" + w)
                 (: d (stdof w)
                    (d || udie 2 "cc: unknown -std=\(w) -- mooncc reads: \(stdnames ())",
                     go >l d acc))
                 (go >l dia (a . acc)))))
       (go as 'moon ()))          ; unsaid means moon: our C, extensions and all
   ; `none` is gcc's word for "read the suffix again", which for us is the default.
   (xlang? w) (w = "c" || w = "none")
   (xdie w) "cc: -x \(w) -- mooncc reads: c none assembler-with-cpp"
   ; a float register named anywhere in a function's forms (the xmm file, f0..f15)
   (fpuse? l) (? (two? l) (any fpuse? l)
                 (name? l) (show l @ s (#s > 1 && s 0 = 102 && all (i \ 48 <= s i <= 57) >^#s))
                 0)
   ; the float units a flag turns off (on 1) or back on
   (fpset t ks on) (: o (filter (k \ !(elem k ks)) (peep t 'fpoff ())) (pin t 'fpoff (on ? (ks + o) o)))
   ; the float file refused: x64's float is the sse file's alone, so x87 off takes nothing from it
   (fpoff? f) (: s (peep f 'fpoff ())
                 (elem 'all s || elem 'sse1 s || elem 'sse2 s || (elem 'x87 s && f 'tgt != 'x64) ? 1 ()))
   (dbgon? a) (elem a '("-g" "-g1" "-g2" "-g3" "-ggdb" "-ggdb1" "-ggdb2" "-ggdb3") || starts? a "-gdwarf")
   (tol? a) (a = "-pipe" || a = "-static" ||
             starts? a "-g" || starts? a "-O" ||
             glu? a 108 || glu? a 76 ||
             starts? a "-W" &&
             !(starts? a "-Wl," || starts? a "-Wa," || starts? a "-Wp,"))
   ; the -nostdlib family: no runtime, so an owed symbol is an undefined reference
   ; the -f flags taken as they stand, the code already being what each asks (no canary or
   ; ident laid, pc-relative where fpic? allows), and the hints that change nothing seen
   fsound '("-fno-strict-aliasing" "-fstrict-aliasing" "-fno-delete-null-pointer-checks" "-fdelete-null-pointer-checks" "-fno-common"
            "-fno-pie" "-fno-PIE" "-fno-pic" "-fno-PIC" "-fomit-frame-pointer" "-fno-plt"
            "-fno-exceptions" "-fno-stack-check"
            "-fno-stack-clash-protection" "-fno-addrsig" "-fno-ident"
            "-fno-dwarf2-cfi-asm" "-fno-semantic-interposition" "-fintegrated-as" "-fno-integrated-as"
            "-fvisibility=default" "-fstrict-flex-arrays" "-fms-extensions")
   fhint '("-fconserve-stack" "-fno-inline-functions-called-once" "-fno-partial-inlining"
           "-fno-tree-vectorize" "-fno-unroll-loops" "-fno-reorder-blocks" "-fno-gcse"
           "-fno-var-tracking" "-fno-var-tracking-assignments" "-fcolor-diagnostics"
           "-fverbose-asm" "-fno-verbose-asm"                    ; -S's comments, of which it lays none
           "-fno-color-diagnostics" "-fno-caret-diagnostics" "-fno-diagnostics-show-caret")
   (fok? a) (elem a fsound || elem a fhint || starts? a "-fstrict-flex-arrays=" ||
             starts? a "-falign-loops" || starts? a "-falign-jumps" || starts? a "-falign-labels" ||
             starts? a "-fno-align-loops" || starts? a "-fno-align-jumps" || starts? a "-fno-align-labels" ||
             starts? a "-fdiagnostics-" || starts? a "-fmessage-length=" || starts? a "-fdebug-prefix-map=")
   ; the -m flags taken as they stand: x64 never stores below sp, a tuning is a hint, and a long
   ; double already lays as a double
   (mok? a) (a = "-mno-red-zone" || a = "-mred-zone" || starts? a "-mtune=")
   (nostd? a) (a = "-nostdlib" || a = "-nostartfiles" ||
               a = "-nodefaultlibs" || a = "-ffreestanding")
   ; -mbranch-protection's words: clang's leaf, b-key, pc and standard (gcs) have no lane here
   bps {"none" 'none "bti" '(bti) "pac-ret" '(pac) "pac-ret+bti" '(bti pac) "bti+pac-ret" '(bti pac)}
   (bpof w) (peep bps w () @ v
              (? (v = 'none) () v v
                 (udie 2 "cc: -mbranch-protection=\(w) -- mooncc lays: none bti pac-ret pac-ret+bti")))
   (dirn d) (#d @ n (? !n d (d (n - 1) = 47) d "\(d)/"))
   (obase p) (pbase p @ b "\(snip b 0 (#b - 1))o")   ; dir/x.c -> x.o (in the cwd, gcc-shaped)
   ; the flags are one tablet, each a pin at its own arm; is ds ins libs collect reversed
   ; and are righted at the end, every other key last-one-wins
   (fpush t k v) (pin t k (v . t k))
   (xkon t k) (elem k (t 'xk) ? t (fpush t 'xk k))
   ; every key seeded: a map pattern matches on presence, so a key pinned only with its flag
   ; would fail the consumers' destructure exactly when the flag is absent
   (fseed tgt dia) {'c () 'is () 'ds () 'o () 'ins () 'tgt tgt 'os () 'pie () 'org () 'dorg ()
                    'nostd () 'vb () 'ni () 'rdme () 'relo () 'so () 'libs () 'static () 'ip () 'dia dia 'md () 'mmd () 'mf () 'mt () 'mp () 'E () 'P () 'C () 'xasm () 'undef () 'fis ()
                    'swch () 'mpm () 'fx18 () 'sal () 'bp () 'rp () 'old () 'nofp () 'osz () 'uch () 'njt () 'nbi () 'falg () 'nsib () 'kfp () 'pic () 'senum () 'avz () 'cfb () 'wrapv () 'pfe () 'march () 'mrelax ()
                   'uwa () 'uws () 'cmt () 'ssp () 'sspm () 'sspr () 'ssps () 'sspo () 'sspg () 'xk () 'x6f () 'npic () 'a32 () 'isy () 'ia () 'dbg () 'dl () 'mmcu () 'ld64 () 'gcs 1 'ffs 'auto 'fds 'auto}
   ; one arm per flag, matched on the line itself: a flag that takes a word binds it in its
   ; pattern, and one with none after it falls through to the dash refusal below
   (flags as t)
    (as @ ()
          (two? (t 'dl) && (t 'so || t 'ip)
           ? (udie 2 "cc: \(<(t 'dl)) wants a loader to read it, and a dynamic link lays none yet")
           (pins t 'is (rev (t 'is)) 'isy (rev (t 'isy)) 'ia (rev (t 'ia))
                  'ds (rev (t 'ds))
                  'ins (rev (t 'ins)) 'fis (rev (t 'fis))
                  'libs (rev (t 'libs))))
          ("-c" . r) (flags r (pin t 'c 1))
          ; -S: -c's object, said as assembly
          ("-S" . r) (flags r (pin (pin t 'c 1) 'S 1))
          ; -g lays line tables (.debug_line under a bare compile unit); -g0 none. every other
          ; -g form rides through tol?
          ("-g0" . r) (flags r (pin t 'dbg ()))
          ((a . r) && dbgon? a) (flags r (pin t 'dbg 1))
          ("-E" . r) (flags r (pin t 'E 1))
          ; -P: -E without its line markers
          ("-P" . r) (flags r (pin t 'P 1))
          ; -C: -E keeping the comments, those in directives and macro arguments aside
          ("-C" . r) (flags r (pin t 'C 1))
          ; love's own version: mooncc is a verb on the love binary
          (("--version" || "-v") . _)
           (puts (uvers "mooncc"), putc 10, flush out, uleave 0)
          (("--help" || "-h") . _)
           (puts usage, putc 10, flush out, uleave 0)
          ("-pie" . r) (flags r (pin t 'pie 1))
          ("-no-pie" . r) (flags r (pin t 'pie ()))
          ; the stack is never executable already (no PT_GNU_STACK: the kernel maps it rw)
          ((a . r) && elem a '("-Wl,-z,noexecstack" "-Wl,-znoexecstack")) (flags r t)
          ; the link warns of nothing, so there is no warning to make fatal (kbuild's host link)
          ("-Wl,--fatal-warnings" . r) (flags r t)
          ; the sections no root reaches, dropped from the link
          ("-Wl,--gc-sections" . r) (flags r (pin t 'gcs 1))
          ; a function, and a datum, a section of its own: what --gc-sections, on for an
          ; executable unless refused, drops. unasked, a -c object is cut not
          ("-ffunction-sections" . r) (flags r (pin t 'ffs 1))
          ("-fno-function-sections" . r) (flags r (pin t 'ffs ()))
          ("-fdata-sections" . r) (flags r (pin t 'fds 1))
          ("-fno-data-sections" . r) (flags r (pin t 'fds ()))
          ("-Wl,--no-gc-sections" . r) (flags r (pin t 'gcs ()))
          ; the exports and run path only a loader reads: nothing to a static link, refused
          ; at the end of the line on a dynamic one
          ; the wasm link's face: a named export is a root of its drop, --export-all lays and
          ; exports every function. nothing to an elf
          ("-Wl,--export-all" . r) (flags r (pin t 'wxall 1))
          ; ..and every function nothing defines an import from env, as wasm-ld's flag takes it
          ("-Wl,--allow-undefined" . r) (flags r (pin t 'wundef 1))
          (("-Wl,--export=" + n) . r) (flags r (fpush t 'wx n))
          ; wasm's memory 32-bit, each access wrapping its address; pointers stay eight bytes
          ("-mmemory32" . r) (flags r (pin t 'wm32 1))
          ((a . r) && elem a '("-rdynamic" "-Wl,-E" "-Wl,--export-dynamic")) (flags r (fpush t 'dl a))
          ((a . d . r) && elem a '("-Wl,-rpath" "-Wl,--rpath") && starts? d "-Wl,") (flags r (fpush t 'dl a))
          ((a . r) && any (starts? a) '("-Wl,-rpath," "-Wl,-rpath=" "-Wl,--rpath," "-Wl,--rpath=")) (flags r (fpush t 'dl a))
          ; -shared: an et_dyn whose undefined names are imports, -lNAME naming the
          ; library each comes from (a DT_NEEDED libNAME.so; -l:FILE names FILE as it is, libc.so.6).
          ; without -shared, -l rides through
          ("-shared" . r) (flags r (pin t 'so 1))
          ; -dynamic-linker PATH (or -Wl,'s spellings): an executable that loader runs
          (("-dynamic-linker" || "-Wl,-dynamic-linker" || "-Wl,--dynamic-linker") . p . r) (flags r (pin t 'ip p))
          ((("-Wl,-dynamic-linker," + p) || ("-Wl,--dynamic-linker=" + p)) . r) (flags r (pin t 'ip p))
          ((("-l" + w) . r) && #w) (flags r (fpush t 'libs w))
          ; -static: the output already is; -dynamic-linker refuses it
          ("-static" . r) (flags r (pin t 'static 1))
          ; --emit-relocs: keep the ABS32 sites in .rel.* beside a linked image, for a loader
          ; that slides it (arm32 only)
          ("--emit-relocs" . r) (flags r (pin t 'relo 1))
          ("-I" . d . r) (flags r (fpush t 'is d))
          ; -isystem: after every -I dir, ahead of ours; -idirafter: after ours (a host's kernel
          ; headers sit there, under its libc's)
          ("-isystem" . d . r) (flags r (fpush t 'isy d))
          ("-idirafter" . d . r) (flags r (fpush t 'ia d))
          ("-include" . f . r) (flags r (fpush t 'fis f))
          ("-D" . d . r) (flags r (fpush t 'ds d))
          ("-U" . d . r) (flags r (fpush t 'ds ['u d]))
          ("-o" . o . r) (flags r (pin t 'o o))
          ("-t" . w . r) (flags r (pin t 'tgt (totgt w)))
          ("-os" . w . r) (flags r (pin t 'os (toos w)))
          ; -rt DIR: the runtime's group archives as make built them, ahead of the cache. DIR is
          ; trusted: nothing ties its groups to this compiler or these sources, so an old one links old code
          ("-rt" . d . r) (flags r (pin t 'rtd d))
          ("-Ttext" . w . r) (flags r (pin t 'org (tonum w)))
          ; -Tdata: .data runs there, stored after the code (xip)
          ("-Tdata" . w . r) (flags r (pin t 'dorg (tonum w)))
          ; -fno-inline bars every splice, as noinline does one name
          (("-fno-inline" || "-fno-inline-functions") . r) (flags r (pin t 'ni 1))
          ; -fshort-wchar: wchar_t is unsigned short and L"" lays 16-bit units
          ("-fshort-wchar" . r) (flags r (pin t 'swch 1))
          ("-fno-short-wchar" . r) (flags r (pin t 'swch ()))
          ; -f[un]signed-char: plain char's sign over the target's
          (("-funsigned-char" || "-fno-signed-char") . r) (flags r (pin t 'uch 'u))
          (("-fsigned-char" || "-fno-unsigned-char") . r) (flags r (pin t 'uch 's))
          ("-fno-jump-tables" . r) (flags r (pin t 'njt 1))
          ("-fjump-tables" . r) (flags r (pin t 'njt ()))
          ; -fno-builtin[-NAME]: a plain memset or memcpy stays a call
          ("-fno-builtin" . r) (flags r (pin t 'nbi 1))
          ((("-fno-builtin-" + w) . r) && #w) (flags r (t 'nbi = 1 ? t (fpush t 'nbi w)))
          ("-fbuiltin" . r) (flags r (pin t 'nbi ()))
          ; -falign-functions=N: every fn at N or its own wider; bare, gcc's 16
          ((("-falign-functions=" + w) . r) && #w) (flags r (pin t 'falg (tonum w)))
          ("-falign-functions" . r) (flags r (pin t 'falg 16))
          ("-fno-align-functions" . r) (flags r (pin t 'falg ()))
          ("-fno-optimize-sibling-calls" . r) (flags r (pin t 'nsib 1))
          ("-foptimize-sibling-calls" . r) (flags r (pin t 'nsib ()))
          ; -fwrapv, -fno-strict-overflow: an int's arithmetic wraps at 32 bits where it is read
          ((a . r) && elem a '("-fwrapv" "-fno-strict-overflow")) (flags r (pin t 'wrapv 1))
          ((a . r) && elem a '("-fno-wrapv" "-fstrict-overflow")) (flags r (pin t 'wrapv ()))
          ("-fno-omit-frame-pointer" . r) (flags r (xkon (pin t 'kfp 1) 'kfp))   ; a64's frame record, x86's rbp link
          ((a . r) && elem a '("-fpic" "-fPIC" "-fpie" "-fPIE")) (flags r (pins t 'pic a 'npic ()))
          ; -fno-pie said outright (the kernel's): no load base moves the image, so a const the
          ; linker writes rides .rodata, as clang lays it
          ((a . r) && elem a '("-fno-pie" "-fno-PIE" "-fno-pic" "-fno-PIC")) (flags r (pins t 'pic () 'npic 1))
          ("-ftrivial-auto-var-init=zero" . r) (flags r (pin t 'avz 1))
          ("-ftrivial-auto-var-init=uninitialized" . r) (flags r (pin t 'avz ()))
          ; -fcf-protection: 1 endbr (ibt), 2 the shadow stack's mark alone, 3 both
          ((a . r) && elem a '("-fcf-protection=branch" "-fcf-protection=full" "-fcf-protection")) (flags r (pin t 'cfb (a = "-fcf-protection=branch" ? 1 3)))
          ("-fcf-protection=return" . r) (flags r (pin t 'cfb 2))
          ("-fcf-protection=none" . r) (flags r (pin t 'cfb ()))
          ; -fpatchable-function-entry=N[,M]: N nops at each entry, M of them ahead of it
          ((("-fpatchable-function-entry=" + w) . r) && #w)
           (: ws (split "," w) n (tonum <ws) k (two? >ws ? (tonum <>ws) 0)
              (charm? n && charm? k && 0 <= k <= n ? (flags r (pin t 'pfe (n = 0 ? () [n k])))
                 (udie 2 "cc: -fpatchable-function-entry=\(w) -- N, or N,M with M at most N")))
          ; -fstack-protector*: 1 and 2 protect as -strong, 3 every fn, 4 the stack_protect attribute's
          ("-fstack-protector" . r) (flags r (pin t 'ssp 1))
          ("-fstack-protector-strong" . r) (flags r (pin t 'ssp 2))
          ("-fstack-protector-all" . r) (flags r (pin t 'ssp 3))
          ("-fstack-protector-explicit" . r) (flags r (pin t 'ssp 4))
          ("-fno-stack-protector" . r) (flags r (pin t 'ssp ()))
          ((("-mstack-protector-guard=" + w) . r) && elem w '("global" "tls" "sysreg")) (flags r (pin t 'sspm (intern w)))
          ((("-mstack-protector-guard-reg=" + w) . r) && #w) (flags r (pin t 'sspr w))
          ((("-mstack-protector-guard-symbol=" + w) . r) && #w) (flags r (pin t 'ssps w))
          ((("-mstack-protector-guard-offset=" + w) . r) && #w) (flags r (pin t 'sspo (tonum w)))
          ; an enum's width is the ABI's (parse.l's ety): short on the AAPCS32 targets alone
          ("-fshort-enums" . r) (flags r (pin t 'senum 's))
          ("-fno-short-enums" . r) (flags r (pin t 'senum 'n))
          ; -ffixed-x18: a64 never allocates x18 anyway; any other -ffixed- refuses
          ("-ffixed-x18" . r) (flags r (pin t 'fx18 1))
          (("-ffixed-" + w) . _) (udie 2 "cc: -ffixed-\(w) -- mooncc reserves x18 on a64 only")
          ; -fmacro-prefix-map=OLD=NEW, or -ffile-prefix-map (no debug map here): newest first
          ((("-fmacro-prefix-map=" + m) || ("-ffile-prefix-map=" + m)) . r)
           (m @ (o + "=" + n) (flags r (fpush t 'mpm [o n]))
                (udie 2 "cc: \(<as) -- wants OLD=NEW"))
          ; -freadme=file: plain text into the output's `.love.README` section, ignored with -c.
          ; ahead of tol?, which swallows every other -f
          (("-freadme=" + f) . r)
           (uread f @ rt (two? rt ? (flags r (pin t 'rdme <>rt))
                                    (udie 1 "cc: cannot open \(f)")))
          ; gcc's dependency rule: -MD, -MMD (our headers left out), -MF file, -MT/-MQ target,
          ; -MP an empty rule per header, and kbuild's -Wp,-MD,FILE (tools/build's -Wp,-MT,TARGET)
          ("-MD" . r) (flags r (pin t 'md 1))
          ("-MMD" . r) (flags r (pins t 'md 1 'mmd 1))
          ("-MP" . r) (flags r (pin t 'mp 1))
          ("-MF" . f . r) (flags r (pin t 'mf f))
          (("-MT" || "-MQ") . w . r) (flags r (pin t 'mt w))
          (("-Wp,-MD," + f) . r) (flags r (pins t 'md 1 'mf f))
          (("-Wp,-MMD," + f) . r) (flags r (pins t 'md 1 'mmd 1 'mf f))
          (("-Wp,-MT," + w) . r) (flags r (pin t 'mt w))
          (("-Wp,-MQ," + w) . r) (flags r (pin t 'mt w))
          ((("-I" + d) . r) && #d) (flags r (fpush t 'is d))
          ((("-D" + d) . r) && #d) (flags r (fpush t 'ds d))
          ((("-U" + d) . r) && #d) (flags r (fpush t 'ds ['u d]))
          ((("-t" + w) . r) && #w) (flags r (pin t 'tgt (totgt w)))
          ; --target=TRIPLE (clang's): its head names the machine, as uname's would
          ((("--target=" + w) . r) && #w) (flags r (pin t 'tgt (totgt <(split "-" w))))
          ; -nostdinc: our headers are the only standard set already
          ("-nostdinc" . r) (flags r t)
          ; -ffreestanding also defines __STDC_HOSTED__ 0 (cpp applies -D after its predefines)
          ; and pins -os none, which a later -os overrides. -nostdlib alone stays hosted
          ("-ffreestanding" . r)
           (flags r (pins (fpush t 'ds "__STDC_HOSTED__=0") 'nostd 1 'os 'none))
          ((a . r) && nostd? a) (flags r (pin t 'nostd 1))
          ; -x: loud like -std= (`-x c++` names a compiler we are not); assembler-with-cpp is a .S
          (("-x" . w . r) || ((("-x" + w) . r) && #w))
           (w @ "assembler-with-cpp" (flags r (pin t 'xasm 1))
                (xlang? w ? (flags r (pin t 'xasm ())) (udie 2 (xdie w))))
          ; -undef: none of the system's or the compiler's predefines, only the standard's
          ("-undef" . r) (flags r (pin t 'undef 1))
          ; a64 and riscv: no access its alignment cannot carry (gen.l)
          ; -mmcu: an avr5 chip holo knows, its predefine its own
          (("-mmcu=" + w) . r) (: n (name w) (cite 'holo 'avr-devs n @ ('avr5 . _) (flags r (pin t 'mmcu n))
                                                                    () (udie 2 "cc: unknown avr chip \(w)")
                                                                    _ (udie 2 "cc: -mmcu=\(w) -- only avr5's chips yet")))
          ; avr's shared saves (__csave/__crest): on at -Os, these as gcc spells them
          ("-mcall-prologues" . r) (flags r (xkon t 'cpro))
          ("-mno-call-prologues" . r) (flags r (xkon t 'ncp))
          ("-mstrict-align" . r) (flags r (pin t 'sal 1))
          ("-mno-strict-align" . r) (flags r (pin t 'sal -1))
          ; gcc's x86 widths: -m32 the i386 ABI, -m16 its 16-bit face, -m64 x86-64
          ("-m32" . r) (flags r (pin t 'tgt 'i386))
          ("-m16" . r) (flags r (pin t 'tgt 'i386m16))
          ("-m64" . r) (flags r (pin t 'tgt 'x64))
          (("-mbranch-protection=" + w) . r) (flags r (pin t 'bp (bpof w)))
          ; its older spelling: non-leaf is pac-ret, all would sign a leaf
          (("-msign-return-address=" + w) . r)
           (flags r (pin t 'bp (w @ "non-leaf" (bpof "pac-ret") "none" ()
                                   _ (udie 2 "cc: -msign-return-address=\(w) -- mooncc lays: none non-leaf"))))
          ; the x86 cpu named: one before the 686 has no cmov, so a select branches instead
          ; ..and riscv's isa, which a .s spells in its mapping symbols
          (("-march=" + w) . r) (flags r (pin t 'old (elem w ["i386" "i486" "i586" "pentium" "pentium-mmx" "lakemont"]),
                                         pin t 'march (starts? w "rv" ? w ())))
          ; the float units asked off, and back on: which leave the float file refused is the
          ; target's to say, past the walk (fpoff?)
          ; riscv's linker relaxation, which an assembly text lays for as gas does
          ("-mrelax" . r) (flags r (pin t 'mrelax 1))
          ("-mno-relax" . r) (flags r (pin t 'mrelax 0))
          ("-mno-sse" . r) (flags r (fpset t '(sse1 sse2) 1))
          ("-mno-sse2" . r) (flags r (fpset t '(sse2) 1))
          ("-mno-80387" . r) (flags r (fpset t '(x87) 1))
          ((a . r) && elem a ["-msoft-float" "-mgeneral-regs-only"]) (flags r (fpset t '(all) 1))
          ("-msse" . r) (flags r (fpset t '(sse1) ()))
          ("-msse2" . r) (flags r (fpset t '(sse1 sse2) ()))
          ("-mhard-float" . r) (flags r (fpset t '(x87) ()))
          ; arm's asks: thumb-2 is what it lays, aapcs-linux the arm target's own abi, and a soft
          ; float abi refuses the float file as -msoft-float does
          ("-mfloat-abi=soft" . r) (flags r (fpset (fpush t 'a32 "-mfloat-abi=soft") '(all) 1))
          ; ..softfp the float file computing, every float at a call in the words
          ("-mfloat-abi=softfp" . r) (flags r (xkon (fpush t 'a32 "-mfloat-abi=softfp") 'sfp))
          ((a . r) && elem a ["-mthumb" "-mabi=aapcs-linux"]) (flags r (fpush t 'a32 a))
          ; no lane of ours would use these, so asking for none of them asks nothing
          ((a . r) && elem a ["-mno-mmx" "-mno-3dnow" "-mno-avx" "-mno-sse4a"]) (flags r t)
          ; every call keeps esp 16-aligned, which satisfies any boundary asked for
          (("-mpreferred-stack-boundary=" + _) . r) (flags r t)
          ; i386's register arguments: the first n words in eax edx ecx (the kernel's realmode
          ; and 32-bit units ask for 3)
          (("-mregparm=" + w) . r) (flags r (pin t 'rp (elem w ["0" "1" "2" "3"] ? (tonum w)
                                                     (udie 2 "cc: -mregparm=\(w) -- 0 to 3"))))
          ; the x86-64 kernel's asks, words in 'xk: x64 code is rip-relative and its data words abs64,
          ; which the kernel model and the small one both take; long double is double, returned in xmm0
          ((a . r) && elem a ["-mcmodel=small" "-mcmodel=kernel" "-mno-fp-ret-in-387" "-mno-skip-rax-setup"
                              "-mindirect-branch=keep" "-mfunction-return=keep"]) (flags r (fpush t 'x6f a))
          ; a64's tiny model: its adrp+add pairs reach a superset of tiny's adr
          ("-mcmodel=tiny" . r) (flags r (pin t 'cmt 1))
          (("-mcmodel=" + w) . r) (udie 2 "cc: -mcmodel=\(w) -- x64's code is rip-relative within 2GB: small and kernel")
          ; unwind tables, each of the pair on until its -fno-: an a64 or x64 .eh_frame, as clang lays it
          ("-fasynchronous-unwind-tables" . r) (flags r (pin t 'uwa 1))
          ("-fno-asynchronous-unwind-tables" . r) (flags r (pin t 'uwa ()))
          ("-funwind-tables" . r) (flags r (pin t 'uws 1))
          ("-fno-unwind-tables" . r) (flags r (pin t 'uws ()))
          ; an 8-aligned incoming stack (4 on i386, the realmode units' ask): a local asking more is
          ; realigned through a pointer
          (("-mstack-alignment=" + w) . r)
           (? (w = "16") (flags r t)
              (w = "8") (flags r (fpush (xkon t 'sa8) 'x6f "-mstack-alignment=8"))
              (w = "4") (flags r (xkon t 'sa4))
              (udie 2 "cc: -mstack-alignment=\(w) -- 4, 8 or 16"))
          ; varargs calls skip al, the count of vector registers
          ("-mskip-rax-setup" . r) (flags r (fpush (xkon t 'nal) 'x6f "-mskip-rax-setup"))
          ; indirect calls and jumps go through __x86_indirect_thunk_REG, returns through
          ; __x86_return_thunk: the kernel lays both, mooncc only names them
          ((a . r) && elem a ["-mindirect-branch=thunk-extern" "-mretpoline-external-thunk"]) (flags r (fpush (xkon t 'thk) 'x6f a))
          ; ..or by a retpoline laid at the site, gcc's thunk-inline and clang's -mretpoline: the vdso's ask
          ((a . r) && elem a ["-mindirect-branch=thunk-inline" "-mretpoline"]) (flags r (xkon t 'thki))
          ("-mindirect-branch=thunk" . r)
           (udie 2 "cc: -mindirect-branch=thunk -- mooncc lays no shared thunk body: thunk-inline or thunk-extern")
          ("-mfunction-return=thunk-extern" . r) (flags r (fpush (xkon t 'rth) 'x6f "-mfunction-return=thunk-extern"))
          ((("-mfunction-return=" + w) . r) && elem w ["thunk" "thunk-inline"])
           (udie 2 "cc: -mfunction-return=\(w) -- mooncc lays no thunk body: thunk-extern names the kernel's")
          ; an indirect call or jump reads its target from a register, never memory
          ("-mindirect-branch-register" . r) (flags r (fpush (xkon t 'ibr) 'x6f "-mindirect-branch-register"))
          ; a cs prefix on a thunk call through r8-r15, room for the kernel to patch it inline
          ("-mindirect-branch-cs-prefix" . r) (flags r (fpush (xkon t 'cs) 'x6f "-mindirect-branch-cs-prefix"))
          ; -Os/-Oz ask for size: returns share one epilogue. any other -O asks it back off
          ((a . r) && starts? a "-O") (flags r (pin t 'osz (elem a ["-Os" "-Oz"])))
          ("-Werror" . r) (flags r (pin t 'werr 1))
          ((a . r) && tol? a) (flags r t)
          ((a . r) && (fok? a || mok? a)) (flags r t)
          ; a long double laid as a double where it is binary128; already one elsewhere
          ("-mlong-double-64" . r) (flags r (pin t 'ld64 1))
          ; avr-gcc's spellings: 32 lays it as avr's double, a float's; 64 is avr's own
          ("-mlong-double=32" . r) (flags r (pin t 'ld64 1))
          ("-mlong-double=64" . r) (flags r t)
          ; a bare `-` is an input, the source on stdin
          ("-" . r) (flags r (fpush t 'ins "-"))
          ((a . _) && (starts? a "-f" || starts? a "-m")) (udie 2 "cc: \(a) -- mooncc does not honour it")
          (("-" + _) . _) (udie 2 usage)
          (a . r) (flags r (fpush t 'ins a)))
   ; every cc says its sentence: an internal raise from gen or holo becomes `cc: internal error`.
   ; moon-run answers the status, so a caller in this image survives a failed compile. 'leave is
   ; the exit door (udie), not a fault: it keeps usage's 2
   (moon-run as)
    (trap (x \ (moon-cc x @ r (charm? r ? r 0))) as
          (a \ b \ a @ 'leave b
                     (say err "cc: internal error: \(show a) \(show b)\n",
                      flush err,
                      1)))
   ; moon-main quits with the status
   (moon-main as) (quit (moon-run as))
   (moon-cc as)
    ; the default target is love-arch, the running binary's; -t is the cross flag
    (: sd (std-take as)
       dia <sd
       as9 <>sd                                    ; the line with -std= lifted off it
       ntv (love-arch @ 't32 't32a a (elem a '(x64 a64 rv64) ? a 'x64))   ; a hosted t32 is its key; unknown grounds keep x64
       f (flags as9 (fseed ntv dia))       ; the flag set, seeded whole
       ; -I dirs want a trailing slash: normalised in the tablet, before anything reads
       _ (pin f 'is (map dirn (f 'is + f 'isy) + (two? (f 'ia) ? (oursinc () + map dirn (f 'ia)) ())))
       _ (f 'fx18 && f 'tgt != 'a64 && udie 2 "cc: -ffixed-x18 names an a64 register, and the target is \(f 'tgt)")
       _ (f 'cmt && f 'tgt != 'a64 && udie 2 "cc: -mcmodel=tiny -- an a64 model, and the target is \(f 'tgt)")
       _ ((f 'uwa || f 'uws) && !(elem (f 'tgt) '(a64 x64)) && udie 2 "cc: unwind tables lay on a64 and x64 only")
       ; wasm's kernel is the page's loader, which speaks linux's numbers: the os unless named
       _ (f 'tgt = 'wasm && !(f 'os) && pin f 'os 'linux)
       ; no kernel runs on an avr
       _ (f 'tgt = 'avr && (f 'os ? (f 'os != 'none && udie 2 "cc: -os \(f 'os) -- avr runs no kernel: -os none") (pin f 'os 'none)))
       ; t32 with a kernel named is the hosted profile, keyed t32a, and with none a board's.
       ; the hosted key unnamed takes the kernel under a t32 love, else linux
       _ (f 'tgt = 't32a && (f 'os ? (f 'os = 'none && pin f 'tgt 't32)
                                  (pin f 'os (love-arch = 't32 && elem 'love-os (names ()) && elem (host-os 0) '(freebsd netbsd) ? (host-os 0) 'linux))))
       _ (f 'tgt = 't32 && f 'os && f 'os != 'none && pin f 'tgt 't32a)
       _ (f 'sal = 1 && !(elem (f 'tgt) '(a64 rv64 rv32)) &&
          udie 2 "cc: -mstrict-align lays on a64, rv64 and rv32 only")
       _ (two? (f 'bp) && f 'tgt != 'a64 && udie 2 "cc: -mbranch-protection lays on a64 only")
       _ (f 'rp && !(elem (f 'tgt) '(i386 i386m16)) && udie 2 "cc: -mregparm lays on i386 only")
       _ (elem 'sa4 (f 'xk) && !(elem (f 'tgt) '(i386 i386m16)) && udie 2 "cc: -mstack-alignment=4 lays on i386 only")
       _ (f 'kfp && !(elem (f 'tgt) '(a64 x64 i386)) && udie 2 "cc: -fno-omit-frame-pointer -- mooncc keeps no frame pointer on \(f 'tgt)")
       _ (f 'senum && (thumb? (f 'tgt) && f 'tgt != 't32a @ a32 (f 'senum = 's ? !a32 a32)) &&
          udie 2 "cc: \((f 'senum = 's ? "-fshort-enums" "-fno-short-enums")) -- an enum's width is the ABI's on \(f 'tgt)")
       _ (f 'cfb && !(elem (f 'tgt) '(x64 i386 i386m16)) && udie 2 "cc: -fcf-protection lays on x86 only")
       _ (f 'pfe && !(elem (f 'tgt) '(x64 i386 a64 rv64 rv32)) && udie 2 "cc: -fpatchable-function-entry -- no nop pad on \(f 'tgt)")
       a32x (filter (a \ !(? (a = "-mabi=aapcs-linux") (thumb-hosted? (f 'tgt)) (thumb? (f 'tgt)))) (f 'a32))
       _ (two? a32x && udie 2 "cc: \(f 'tgt): no \(<a32x)")
       _ (f 'pic && !(elem (f 'tgt) '(x64 a64 rv64 wasm t32a i386)) && udie 2 "cc: \(f 'pic) -- mooncc's code is absolute on \(f 'tgt)")
       _ (f 'ssp && pin f 'sspg (sspguard f))
       _ (pin f 'nofp (fpoff? f))
       ; i386 keeps three: no al to skip, an 8-aligned stack realigned as 4's, and floats in eax where
       ; -msoft-float lets none be
       x6 (f 'tgt != 'i386 ? (f 'x6f)
             (filter (a \ !(elem a ["-mskip-rax-setup" "-mstack-alignment=8"] || (f 'nofp && a = "-mno-fp-ret-in-387"))) (f 'x6f)))
       _ (f 'tgt = 'i386 && elem "-mstack-alignment=8" (f 'x6f) && !(elem 'sa4 (f 'xk)) && pin f 'xk ('sa4 . f 'xk))
       _ (two? x6 && f 'tgt != 'x64 && udie 2 "cc: \(f 'tgt): no \(<x6)")
       _ (elem 'thki (f 'xk) && !(elem (f 'tgt) '(x64 i386)) && udie 2 "cc: -mretpoline lays on x86 only")
       _ ((elem 'thk (f 'xk) || elem 'thki (f 'xk)) && pin f 'njt 1)   ; a table jump is an indirect one: a switch compares instead
       _ (f 'pic && f 'tgt = 'i386 && pin f 'njt 1)                       ; ..and i386's table holds absolute words
       ; an arm exe under a system loader is a pie: absolute movw/movt in its text could not slide
       _ (string? (f 'ip) && thumb-hosted? (f 'tgt) && !(f 'pic) &&
          (f 'npic ? (udie 2 "cc: -dynamic-linker on arm lays a pie: drop -fno-pic") (pin f 'pic "-fpie")))
       ; what a loader reads has its thread-locals placed by it, and -fpic says the object may be a library's
       _ ((f 'so || string? (f 'ip) || elem (f 'pic) '("-fpic" "-fPIC")) && elem (f 'tgt) '(x64 a64 rv64 t32a) && xkon f 'gd)
       ; ..and android's arm abi is softfp: its libraries take a float in the words
       _ (string? (f 'ip) && starts? (f 'ip) "/system/" && thumb-hosted? (f 'tgt) && !(f 'nofp) && xkon f 'sfp)
       ; no nest on disk: the carried source, pinned once so every TU shares one inflate
       _ (!(string? (mhome ())) && pin f 'vb (mblob ()))
       c (f 'c) o (f 'o) ins (f 'ins)
       ; -c lays objects, anything else links (a configure line binds a libc). the arms are
       ; ordered; `(? g)` fits anything g holds for, and a failing guard falls through
       (? (f 'E) (: (go l) (? !(two? l) 0 (cc-pre' <l o f, go >l))
                    (two? ins ? (go ins) (udie 2 usage)))
       (ins @
        []      (udie 2 usage)
        (? o)   (c ? (two? >ins ? (udie 2 "cc: -o takes one input")
                                  (cc-obj <ins o f, 0))
                     (cc-link ins o f, 0))
        ; the legacy pair `in out`: a .c/.o mix is a link, and a .a is never an out
        (? (!(dotsrc? b) && !(dota? a) && !(dota? b)
            && (c || (!(doto? a) && !(doto? b)))) [a b])
                (c ? (cc-obj a b f) (cc-link [a] b f), 0)
        (? c)   (: (go l) (? !(two? l) 0
                             ; stdin has no name to derive an .o from
                             (<l = "-") (udie 2 "cc: a source on stdin needs -o")
                             !(dotsrc? <l) (udie 2 "cc: not a .c or .s input: \(<l)")
                             ; -S lays x.s, and never over its own source
                             (f 'S && !(ends? <l ".c")) (udie 2 "cc: -S of \(<l) needs -o")
                             (cc-obj <l (obase <l @ b (f 'S ? "\(snip b 0 (#b - 1))s" b)) f, go >l))
                   (go ins))
                (cc-link ins "a.out" f, 0)))))

; fire moon-main iff mooncc is the real command line's program (positional or a `-l` preload),
; taking the args after it. every image carrying moon.l answers `love mooncc ..` and `love cc ..`
; (a Makefile's default CC), each quitting with moon-run's status
(: E (cite 'verbs 'enlist)
   _ (E 'mooncc moon-run ['self])
   _ (E 'cc moon-run ['self])
   s (cite 'verbs 'fire ["mooncc" "mooncc.l" "moon.l"])
   (two? s && moon-main >s))
) ; module 'moon
