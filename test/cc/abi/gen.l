; test/cc/abi/gen.l -- calls between two compilers, drawn from a seed: a caller and a callee.
;   love gen.l TARGET EXPECT SEED N DIR   TARGET x64, i386, a64, rv64, t32a, t16, t32sp, rv32, mips or xtensa; EXPECT names the kinds mooncc refuses or lays otherwise
; x64 adds ms_abi's, ms
; every kind is swept through each place first, so coverage does not rest on the seed.
; DIR/GROUP-caller.c GROUP-callee.c, layout.c, report.c (the names) and kinds
(borrow 'posix)
(: nl (string 10)
   (times n f) (0 < n ? ((f 0) . (times (n - 1) f)) ())
   (glue l) (join "" l)
   (map2 f a b) (two? a && two? b ? (f <a <b . map2 f >a >b) ())
   (pick l) (l (rand #l))
   (slurpf p) (open p "r" @ q (hot? q ? (slurp q @ t (close q, t)) ""))
   (write p t) (string? t && 0 < #t ? (open p "w" @ q (say q t, close q)) (say out ("abi: no text for " + p + nl), quit 1))
   (lines s) (filter (l \ 0 < #l) (split nl s))

   ; a kind: name, C type, psABI classes (I an integer eightbyte, S an sse, M memory, "" none),
   ; its leaves as (path type), and the declaration. a leaf's type spells its check
   (k nm ty cls lv decl) {'nm nm 'ty ty 'cls cls 'lv lv 'decl decl}
   (sc nm ty cls t) (k nm ty cls [["" t]] "")
   (st nm cls lv body) (k nm ("struct " + nm) cls lv ("struct " + nm + " " + body + ";"))
   (un nm cls lv body) (k nm ("union " + nm) cls lv ("union " + nm + " " + body + ";"))
   (arr a n t) (map (i \ [(a + "[" + show i + "]") t]) ^n)
   (fs names t) (map (a \ [("." + a) t]) names)
   (vec nm cls t n ety) (k nm nm cls (arr "" n t) ("typedef " + ety + " " + nm + " __attribute__((vector_size(" + show (n * (t @ "c" 1 "s" 2 ("i" || "f") 4 _ 8)) + ")));"))
   kinds [(sc "bool" "_Bool" "I" "b") (sc "char" "char" "I" "ch") (sc "schar" "signed char" "I" "c")
          (sc "uchar" "unsigned char" "I" "uc") (sc "short" "short" "I" "s") (sc "ushort" "unsigned short" "I" "us")
          (sc "int" "int" "I" "i") (sc "uint" "unsigned" "I" "ui") (sc "long" "long" "I" "l")
          (sc "ulong" "unsigned long" "I" "ul") (sc "llong" "long long" "I" "ll")
          (k "enum" "enum e" "I" [["" "e"]] "enum e { e0, e1 = 0x7fffffff };")
          (k "enumneg" "enum en" "I" [["" "i"]] "enum en { en0 = -1, en1 = 0x7fffffff };")
          (sc "ptr" "char *" "I" "p") (sc "float" "float" "S" "f") (sc "double" "double" "S" "d")
          (sc "ldouble" "long double" "M" "E")
          (k "cfloat" "float _Complex" "S" [["" "cf"]] "") (k "cdouble" "double _Complex" "SS" [["" "cd"]] "")
          (k "cldouble" "long double _Complex" "M" [["" "cE"]] "")
          (sc "i128" "__int128" "II" "w") (sc "half" "_Float16" "S" "h")
          (sc "bf16" "__bf16" "S" "y")
          (sc "bi5" "_BitInt(5)" "I" "#-5") (sc "ub17" "unsigned _BitInt(17)" "I" "#17")
          (sc "ub32" "unsigned _BitInt(32)" "I" "#32") (sc "bi40" "_BitInt(40)" "I" "#-40")
          (sc "ub63" "unsigned _BitInt(63)" "I" "#63") (sc "bi64" "_BitInt(64)" "I" "#-64")
          (st "sbi" "I" [[".a" "#-5"] [".b" "#17"]] "{ _BitInt(5) a; unsigned _BitInt(17) b; }")
          (sc "bw100" "_BitInt(100)" "II" "#-100") (sc "ubw65" "unsigned _BitInt(65)" "II" "#65")
          (sc "bw128" "_BitInt(128)" "II" "#-128") (sc "ubw127" "unsigned _BitInt(127)" "II" "#127")
          (st "sbw" "M" [[".a" "c"] [".b" "#-100"]] "{ signed char a; _BitInt(100) b; }")
          (st "s1" "I" (fs ["a"] "c") "{ signed char a; }") (st "s2" "I" (fs ["a"] "s") "{ short a; }")
          (st "s3" "I" (arr ".a" 3 "c") "{ signed char a[3]; }") (st "s5" "I" (arr ".a" 5 "uc") "{ unsigned char a[5]; }")
          (st "s4i" "I" (fs ["a"] "i") "{ int a; }") (st "s8" "I" (fs ["a" "b"] "i") "{ int a, b; }")
          (st "s9" "II" (arr ".a" 9 "c") "{ signed char a[9]; }") (st "s12" "II" (fs ["a" "b" "c"] "i") "{ int a, b, c; }")
          (st "s15" "II" (arr ".a" 15 "uc") "{ unsigned char a[15]; }")
          (st "s16" "II" (fs ["a" "b"] "l") "{ long a, b; }") (st "s17" "M" (arr ".a" 17 "c") "{ signed char a[17]; }")
          (st "s24" "M" (fs ["a" "b" "c"] "l") "{ long a, b, c; }") (st "s40" "M" (arr ".a" 10 "i") "{ int a[10]; }")
          (st "f1" "S" (fs ["a"] "f") "{ float a; }") (st "f2" "S" (fs ["a" "b"] "f") "{ float a, b; }")
          (st "f3" "SS" (fs ["a" "b" "c"] "f") "{ float a, b, c; }") (st "f4" "SS" (arr ".a" 4 "f") "{ float a[4]; }")
          (st "f5" "M" (arr ".a" 5 "f") "{ float a[5]; }") (st "d1" "S" (fs ["a"] "d") "{ double a; }")
          (st "d2" "SS" (fs ["a" "b"] "d") "{ double a, b; }") (st "d3" "M" (fs ["a" "b" "c"] "d") "{ double a, b, c; }")
          (st "di" "SI" [[".a" "d"] [".b" "i"]] "{ double a; int b; }") (st "ld" "IS" [[".a" "l"] [".b" "d"]] "{ long a; double b; }")
          (st "fi" "I" [[".a" "f"] [".b" "i"]] "{ float a; int b; }") (st "ifd" "IS" [[".a" "i"] [".b" "f"] [".c" "d"]] "{ int a; float b; double c; }")
          (st "ffi" "SI" [[".a" "f"] [".b" "f"] [".c" "i"]] "{ float a, b; int c; }")
          (st "nest" "II" (arr ".in.a" 3 "c" + [[".b" "s"] [".c" "l"]]) "{ struct { signed char a[3]; } in; short b; long c; }")
          (st "cfs" "SS" [[".z" "cf"] [".b" "f"]] "{ float _Complex z; float b; }")
          (st "w1" "II" (fs ["a"] "w") "{ __int128 a; }") (st "ea" "M" (fs ["a"] "E") "{ long double a; }")
          (st "pk9" "M" [[".a" "c"] [".b" "l"]] "{ signed char a; long b; } __attribute__((packed))")
          (st "pk3" "M" [[".a" "c"] [".b" "s"]] "{ signed char a; short b; } __attribute__((packed))")
          (st "pkm5" "M" [[".a" "c"] [".b" "i"]] "{ signed char a; int b __attribute__((packed)); }")
          (st "pkd" "M" [[".a" "c"] [".d" "d"]] "{ signed char a; double d; } __attribute__((packed))")
          (st "pkal" "I" (fs ["a" "b"] "i") "{ int a, b; } __attribute__((packed))")
          (st "pkn" "M" [[".a" "s"] [".p.c" "c"] [".p.s" "s"]] "{ short a; struct { signed char c; short s; } __attribute__((packed)) p; }")
          (un "pku" "M" [[".p.a" "c"] [".p.b" "s"]] "{ struct { signed char a; short b; } __attribute__((packed)) p; int i; }")
          (st "pkbf" "I" [[".a" "c"] [".x" "#-20"]] "{ signed char a; int x : 20; } __attribute__((packed))")
          (st "pka" "M" [[".a" "c"] [".b[0].c" "c"] [".b[0].s" "s"] [".b[1].c" "c"] [".b[1].s" "s"]]
              "{ signed char a; struct { signed char c; short s; } __attribute__((packed)) b[2]; }")
          (st "al16" "II" [[".a" "l"] [".b" "i"]] "{ long a; int b; } __attribute__((aligned(16)))")
          (st "al16m" "M" (fs ["a" "b" "c"] "l") "{ long a, b, c; } __attribute__((aligned(16)))")
          (st "al16p" "I" (fs ["a"] "l") "{ long a; } __attribute__((aligned(16)))")
          (st "alm" "I" (fs ["a" "b"] "i") "{ int a __attribute__((aligned(16))); int b; }")
          (st "al32" "M" [[".a" "l"] [".b" "i"]] "{ long a; int b; } __attribute__((aligned(32)))")
          (st "bf1" "I" [[".a" "#5"] [".b" "#-3"] [".c" "#20"]] "{ unsigned a : 5; int b : 3; unsigned c : 20; }")
          (st "bf2" "II" [[".a" "#33"] [".b" "#31"] [".c" "c"]] "{ unsigned long long a : 33, b : 31; signed char c; }")
          (st "bf3" "II" [[".a" "l"] [".b" "#7"]] "{ long a; unsigned b : 7; }")
          (st "bff" "I" [[".a" "f"] [".b" "#-8"]] "{ float a; int b : 8; }") (st "bfb" "I" [[".b" "#-8"] [".a" "f"]] "{ int b : 8; float a; }")
          (un "uif" "I" [[".a" "i"]] "{ int a; float b; }") (un "udl" "I" [[".a" "d"]] "{ double a; long b; }")
          (un "ufd" "S" [[".a" "d"]] "{ double a; float b; }") (un "u12" "II" (arr ".a" 3 "i") "{ int a[3]; float b; }")
          (st "empty" "" [] "{ }") (st "flex" "M" [[".a" "i"]] "{ int a; char b[]; }")
          (st "flexl" "M" [[".a" "l"] [".b" "i"]] "{ long a; int b; char c[]; }")
          (st "flexn" "M" [[".a" "i"] [".in.c" "i"]] "{ int a; struct { int c; char d[]; } in; }")
          (st "zlen" "I" [[".a" "i"]] "{ int a; char b[0]; }")
          (st "h1" "S" (fs ["a"] "h") "{ _Float16 a; }") (st "h2" "S" (fs ["a" "b"] "h") "{ _Float16 a, b; }")
          (st "h3" "S" (fs ["a" "b" "c"] "h") "{ _Float16 a, b, c; }") (st "h5" "SS" (arr ".a" 5 "h") "{ _Float16 a[5]; }")
          (st "hf" "S" [[".a" "h"] [".b" "f"]] "{ _Float16 a; float b; }") (st "hi" "I" [[".a" "h"] [".b" "i"]] "{ _Float16 a; int b; }")
          (st "dh" "SS" [[".a" "d"] [".b" "h"]] "{ double a; _Float16 b; }")
          (st "y1" "S" (fs ["a"] "y") "{ __bf16 a; }") (st "y2" "S" (fs ["a" "b"] "y") "{ __bf16 a, b; }")
          (st "y3" "S" (fs ["a" "b" "c"] "y") "{ __bf16 a, b, c; }") (st "y5" "SS" (arr ".a" 5 "y") "{ __bf16 a[5]; }")
          (st "yf" "S" [[".a" "y"] [".b" "f"]] "{ __bf16 a; float b; }") (st "yh" "S" [[".a" "y"] [".b" "h"]] "{ __bf16 a; _Float16 b; }")
          (st "dy" "SS" [[".a" "d"] [".b" "y"]] "{ double a; __bf16 b; }")
          ; gcc's and clang's vectors, each a typedef the structs after them name
          (vec "vi4" "S" "i" 4 "int") (vec "vf4" "S" "f" 4 "float") (vec "vd2" "S" "d" 2 "double")
          (vec "vc16" "S" "c" 16 "signed char") (vec "vf2" "S" "f" 2 "float") (vec "vi2" "S" "i" 2 "int")
          (vec "vs2" "I" "s" 2 "short") (vec "vc4" "I" "c" 4 "signed char") (vec "vf1" "I" "f" 1 "float")
          (vec "vl1" "S" "ll" 1 "long long") (vec "vd1" "M" "d" 1 "double") (vec "vi8" "M" "i" 8 "int")
          (st "sv4" "S" (arr ".a" 4 "i") "{ vi4 a; }") (st "sv22" "SS" (arr ".a" 2 "f" + arr ".b" 2 "f") "{ vf2 a, b; }")
          (st "svi" "SI" (arr ".a" 2 "f" + [[".b" "i"]]) "{ vf2 a; int b; }")
          (st "sv2x" "M" (arr ".a" 4 "i" + arr ".b" 4 "i") "{ vi4 a, b; }")
          (st "sv3" "M" (arr ".a" 2 "f" + arr ".b" 2 "f" + arr ".c" 2 "f") "{ vf2 a, b, c; }")
          (st "svf" "I" [[".f" "f"] [".v[0]" "f"]] "{ float f; vf1 v; }")
          (st "svh" "M" (arr ".a" 4 "i" + [[".f" "f"]]) "{ vi4 a; float f; }")]
   byname {}
   _ (each kinds (x \ pin byname (x 'nm) x))


   ; a leaf drawn: the words it holds as C text, signs and high halves set, no nan
   (digit s) (string (s (rand #s)))
   (hex n) (glue (times n (_ \ digit "0123456789abcdef")))
   cty {"c" "signed char" "ch" "char" "uc" "unsigned char" "s" "short" "us" "unsigned short" "i" "int" "ui" "unsigned"
        "l" "long" "ul" "unsigned long" "ll" "long long"}
   ; hex digits by type; a long's are the target's, pinned in main
   wid {"c" 2 "ch" 2 "uc" 2 "s" 4 "us" 4 "i" 8 "ui" 8 "l" 16 "ul" 16 "ll" 16}
   ; a float's bits, which a cell's .f reads from its high word on big-endian mips
   (fb _) ("0x" + digit "4c" + digit "1234" + hex 6 + "ull" @ v (tgt 0 = "mips" ? ("(" + v + " << 32)") v))
   ; a binary16's value as a float's bits, normal and exact in both
   (hb _) (show (rand 2 * 2147483648 + (113 + rand 30) * 8388608 + rand 1024 * 8192) + "ull" @ v (tgt 0 = "mips" ? ("(" + v + " << 32)") v))
   ; a bfloat16's value as a float's bits, normal and exact in both
   (yb _) (show (rand 2 * 2147483648 + (64 + rand 128) * 8388608 + rand 128 * 65536) + "ull" @ v (tgt 0 = "mips" ? ("(" + v + " << 32)") v))
   (db _) ("0x" + digit "4c" + digit "01" + digit "159" + hex 13 + "ull")
   (word _) ("0x" + hex 16 + "ull")
   (bitw t) (read (snip t (t 1 = 45 ? 2 1) #t))
   (draw t)
    (? (t = "b") [("(_Bool)" + digit "01")] (t = "p") [("(char *)0x" + hex (wid "l") + "ull")] (t = "e") ["e1"]
       (t = "f") [(fb 0)] (t = "h") [(hb 0)] (t = "y") [(yb 0)] (t = "d" || t = "E") [(db 0)] (t = "cf") [(fb 0) (fb 0)] (t = "cd" || t = "cE") [(db 0) (db 0)]
       (t = "w") [(word 0) (word 0)]
       ; past 64 bits the high word holds the rest, extended from the top as the low word's narrowing is
       (t 0 = 35 && 64 < bitw t) (show (128 - bitw t) @ n [("(" + (t 1 = 45 ? "(long long)" "") + "(" + word 0 + " << " + n + ") >> " + n + ")") (word 0)])
       (t 0 = 35) (show (64 - bitw t) @ n [("(" + (t 1 = 45 ? "(long long)" "") + "(" + word 0 + " << " + n + ") >> " + n + ")")])
       [("(" + cty t + ")0x" + hex (wid t))])
   ; a leaf's words: each got laid in G, each float taken from V, both the linking side's tables
   (gots t x)
    (? (t = "f" || t = "h" || t = "y") [(".f=" + x)] (t = "d" || t = "E") [(".d=" + x)]
       (t = "cf") (map (i \ ".f=((float *)&" + x + ")[" + i + "]") ["0" "1"])
       (t = "cd") (map (i \ ".d=((double *)&" + x + ")[" + i + "]") ["0" "1"])
       (t = "cE") (map (i \ ".d=(double)((long double *)&" + x + ")[" + i + "]") ["0" "1"])
       (t = "w" || t 0 = 35 && 64 < bitw t) [(".u=(ul)(" + x + " >> 64)") (".u=(ul)" + x)]
       (t = "p") [(".u=(ul)(unsigned long)" + x)]
       [(".u=(ul)" + x)])
   (sets t x v n)
    (: (f i) ("V[" + show (n + i) + "]")
     (? (t = "f" || t = "h" || t = "y") (x + "=" + f 0 + ".f;") (t = "d" || t = "E") (x + "=" + f 0 + ".d;")
       (t = "cf") ("((float *)&" + x + ")[0]=" + f 0 + ".f;((float *)&" + x + ")[1]=" + f 1 + ".f;")
       (t = "cd") ("((double *)&" + x + ")[0]=" + f 0 + ".d;((double *)&" + x + ")[1]=" + f 1 + ".d;")
       (t = "cE") ("((long double *)&" + x + ")[0]=" + f 0 + ".d;((long double *)&" + x + ")[1]=" + f 1 + ".d;")
       (t = "w") (x + "=(__int128)(((unsigned __int128)" + <v + " << 64) | " + <>v + ");")
       ; a _BitInt past 64 bits by way of the widest unsigned one, as arm's clang has no __int128
       (t 0 = 35 && 64 < bitw t) (x + "=((unsigned _BitInt(128))" + <v + " << 64) | " + <>v + ";")
       ; half the integers come from a word with other bits above theirs, for the caller to narrow
       (n % 2 = 1 && 0 < peep wid t 0) (x + "=(" + cty t + ")W[" + show n + "].u;")
       (x + "=" + <v + ";")))
   (vals kd) (map (l \ draw (l 1)) (kd 'lv))
   (words vs) (net (map tally vs))
   ; n the value's first word in V
   (setk kd x vs n) (: (go l v n) (two? l ? (sets (<l 1) (x + <l 0) <v n + go >l >v (n + #(<v))) "") (go (kd 'lv) vs n))
   ; lay a value's words in G from g on
   (chkk kd x g) (: ws (catmap (l \ gots (l 1) (x + l 0)) (kd 'lv))
                    (glue (map2 (i \ w \ "G[" + show (g + i) + "]" + w + ";") ^(#ws) ws)))
   ; the first word of each value in a list
   (offs vs) (: (go l n) (two? l ? (n . go >l (n + words <l)) ()) (go vs 0))
   (zapk kd x) (glue (map (l \ (elem (l 1) ["cf" "cd" "cE"]) ? "" (x + l 0 + "=0;")) (kd 'lv)))

   ; where the psABI puts each: reg, last (its file's last register), spill (too few left,
   ; one still free), stack; i386 passes all on the stack, the rest count x64's classes on their integer registers
   ; (ngi), t16, rv32 and mips with no float registers, so a float class rides an integer one.
   ; a name for the report and the floor, nothing is laid by it
   tgt {}
   (count c s) (tally (filter (x \ x = c) (bytes s)))
   (bytes s) (map (i \ s i) ^(#s))
   (ngi t) (elem t ["a64" "rv64" "rv32"] ? 8 (elem t ["t32a" "t16" "t32sp" "mips"] ? 4 6))
   (soft? t) (elem t ["t16" "rv32" "mips" "xtensa"])
   (placed ks) (: gi (ngi (tgt 0)) sf (soft? (tgt 0))
                  (go l ni ns) (? (nil? l) ()
                     (: cl (<l 'cls) i (count 73 cl + (sf ? (count 83 cl) 0)) f (sf ? 0 (count 83 cl))
                        (? (cl = "") ("none" . go >l ni ns)
                           (cl = "M" || (i = 0 || ni = gi) && (f = 0 || ns = 8)) ("stack" . go >l ni ns)
                           (gi < ni + i || 8 < ns + f) ("spill" . go >l ni ns)
                           (((0 < i && ni + i = gi) || (0 < f && ns + f = 8) ? "last" "reg") . go >l (ni + i) (ns + f)))))
                  (tgt 0 = "i386" ? (map (x \ x 'cls = "" ? "none" "stack") ks) (go ks 0 0)))

   ; one signature: rt and ks kinds, nn named (the rest after `...`)
   names {} seen {} msq {}
   (ms? s) (peep msq (s 'q) 0)
   (decl s) (: nn (s 'nn) ks (s 'ks)
               (s 'rt 'ty + (ms? s ? " MS" "") + " f" + show (s 'q) + "("
                + (nn < 1 ? "void" (join ", " (map (j \ ks j 'ty + " p" + show j) ^nn))) + (nn < #ks ? ", ..." "") + ")"))
   nv {}
   (mksig q rt ks nn) (: vs (map vals ks) rv (vals rt) n (peep nv 0 0) na (net (map words vs))
                         _ (pin nv 0 (n + na + words rv))
                         {'q q 'rt rt 'ks ks 'nn nn 'vs vs 'rv rv 'at n 'na na 'off (offs vs)})
   (callee s) (: q (s 'q) ks (s 'ks) nn (s 'nn) na (s 'na)
     (decl s + "{"
      + (nn < #ks ? (: m (ms? s ? "ms_" "")
                       ("__builtin_\(m)va_list ap;__builtin_\(m)va_start(ap,p" + show (nn - 1) + ");"
                        + glue (map (j \ ks (nn + j) 'ty + " p" + show (nn + j) + "=__builtin_va_arg(ap," + ks (nn + j) 'ty + ");") ^(#ks - nn))
                        + "__builtin_\(m)va_end(ap);")) "")
      + glue (map (j \ chkk (ks j) ("p" + show j) (s 'off j)) ^(#ks))
      + glue (map (j \ zapk (ks j) ("p" + show j)) ^(#ks))
      + "ck(" + show q + ",0," + show na + ");"
      + s 'rt 'ty + " r;" + setk (s 'rt) "r" (s 'rv) (s 'at + na) + "return r;}" + nl))
   ; odd signatures leak their arguments' addresses and look at them again after the call
   (caller s) (: q (s 'q) ks (s 'ks) a (j \ "a" + show j) odd (q % 2 = 1) na (s 'na)
     ("static void t" + show q + "(void){"
      + glue (map (j \ ks j 'ty + " " + a j + ";" + setk (ks j) (a j) (s 'vs j) (s 'at + s 'off j)) ^(#ks))
      + (odd ? (glue (map (j \ "keep(&" + a j + ");") ^(#ks))) "")
      + s 'rt 'ty + " r=f" + show q + "(" + join "," (map a ^(#ks)) + ");"
      + (odd ? (glue (map (j \ chkk (ks j) (a j) (s 'off j)) ^(#ks))) "")
      + chkk (s 'rt) "r" na
      + "ck(" + show q + "," + (odd ? "1" "2") + "," + show (na + words (s 'rv)) + ");}" + nl))
   ; the values the tables hold, and each word's (argument word)
   (allv s) (catmap (catmap id) (s 'vs) + catmap id (s 'rv))
   ; a word of V with other bits above its type's
   ; a value as a word; a pointer by way of an integer its width, so no compiler sign-extends it
   (cellw v) ("{(ul)(" + (v @ ("(char *)" + _) ("(unsigned long)" + v) v) + ")}")
   (widen t v) (: n (4 * peep wid t 16)
                (n = 64 ? (cellw v)
                 ("{((ul)(" + v + ") & 0x" + glue (times (n // 4) (_ \ "f")) + "ull) | 0x5a5a5a5a5a5a5a5aull << " + show n + "}")))
   (leaft s) (catmap (x \ catmap (l \ (elem (l 1) ["cf" "cd" "cE" "w"] || l 1 0 = 35 && 64 < bitw (l 1)) ? [(l 1) (l 1)] [(l 1)]) (x 'lv)) (s 'ks + [(s 'rt)]))
   (where s) (: (go l j) (two? l ? ((: ws (catmap id <l) (map (i \ show j + "," + show i) ^(#ws))) + go >l (j + 1)) ())
                 (go (s 'vs) 0 + (: ws (catmap id (s 'rv)) (map (i \ "99," + show i) ^(#ws)))))

   (prelude _) ("typedef unsigned long long ul;" + nl + "#define MS __attribute__((ms_abi))" + nl
     + "typedef union { ul u; float f; double d; } cell;" + nl
     + "extern cell G[]; extern const cell V[], W[]; extern void ck(int, int, int), keep(void *);" + nl
     + glue (map (x \ x 'decl = "" ? "" (x 'decl + nl)) (tgt 1)))
   (group dir nm ss)
    (: ds (glue (map (s \ decl s + ";" + nl) ss))
       _ (write (dir + "/" + nm + "-callee.c") (prelude 0 + ds + glue (map callee ss)))
       (write (dir + "/" + nm + "-caller.c")
        (prelude 0 + ds + glue (map caller ss)
         + "void run_" + nm + "(void){" + glue (map (s \ "t" + show (s 'q) + "();") ss) + "}" + nl)))

   ; sizeof, alignof and each member's place, as numbers to compare
   (member? p) (0 < #p && !(elem 91 (bytes p)))
   (lays kd) ([["sizeof" ("sizeof(" + kd 'ty + ")")] ["align" ("_Alignof(" + kd 'ty + ")")]]
              + map (l \ [(l 0) ("(long)&((" + kd 'ty + " *)0)->" + snip (l 0) 1 #(l 0))]) (filter (l \ member? (l 0) && !(l 1 0 = 35)) (kd 'lv)))
   (main a)
    (: t (a 1) _ (pin tgt 0 t)
       w32 (elem t ["i386" "t32a" "t16" "t32sp" "rv32" "mips" "xtensa"])
       _ (elem t ["x64" "i386" "a64" "rv64" "t32a" "t16" "t32sp" "rv32" "mips" "xtensa"] || (say out ("abi: no target " + t + nl), quit 1))
       _ (w32 ? (pin wid "l" 8, pin wid "ul" 8) 0)
       ex (map (l \ split " " l) (filter (l \ !(l 0 = 35)) (lines (slurpf (a 2)))))
       (exp w) (map (l \ l 1) (filter (l \ <l = w) ex))
       refuse (exp "varefuse" + exp "vanoctl") differ (catmap exp ["pass" "wrong" "split"])
       seed (read (a 3)) n (read (a 4)) dir (a 5)
       _ (rng-set (wheel seed))
       b byname
       ; the kinds the target has
       ; _Float16 where clang has it: not on mips nor xtensa; __bf16 nor on t16
       hk ["half" "h1" "h2" "h3" "h5" "hf" "hi" "dh"]
       yk ["bf16" "y1" "y2" "y3" "y5" "yf" "yh" "dy"]
       ; vectors where mooncc lays clang's convention for them
       vk ["vi4" "vf4" "vd2" "vc16" "vf2" "vi2" "vs2" "vc4" "vf1" "vl1" "vd1" "vi8" "sv4" "sv22" "svi" "sv2x" "sv3" "svf" "svh"]
       ; _BitInt where clang has it: not on xtensa; past 64 bits where mooncc lays one
       bk ["bi5" "ub17" "ub32" "bi40" "ub63" "bi64" "sbi"]
       bkw ["bw100" "ubw65" "bw128" "ubw127" "sbw"]
       kt (filter (x \ !(w32 && elem (x 'nm) ["i128" "w1"] || elem t ["mips" "xtensa"] && elem (x 'nm) (hk + yk)
                         || t = "t16" && elem (x 'nm) yk || !(elem t ["x64" "a64" "rv64" "rv32"]) && elem (x 'nm) vk
                         || t = "xtensa" && elem (x 'nm) bk
                         || elem t ["i386" "t16" "rv32" "mips" "xtensa"] && elem (x 'nm) bkw)) kinds)
       _ (pin tgt 1 kt)
       qn {} sigs {}
       (q! _) (: v (peep qn 0 0) (pin qn 0 (v + 1), v))
       (sig rt ks nn) (: s (mksig (q! 0) rt ks nn)
                          _ (pin sigs (s 'q) s)
                          _ (pin names (s 'q) (decl s + (nn < #ks ? ("  then " + join ", " (map (j \ ks (nn + j) 'nm) ^(#ks - nn))) ""))) s)
       lng (b "long") dbl (b "double") int (b "int") ch (b "schar")
       (reps m x) (times m (_ \ x))
       odd? (x \ elem (x 'nm) differ)
       ; arm's gcc takes _Float16 only by a flag, and lays a struct of them wrong even against itself:
       ; there the halves are a group of their own, clang alone its judge
       armt (elem t ["t32a" "t16" "t32sp"])
       ; on arm gcc reads a _BitInt past 32 bits extended, which clang's leaves unset; rv64's gcc
       ; aligns one past 64 bits to 16, clang's to 8
       solt (armt || t = "rv64")
       solk (armt ? (hk + yk + ["bi40" "ub63" "bi64"]) bkw)
       hks (filter (x \ elem (x 'nm) solk) kt)
       plain (filter (x \ !(odd? x) && !(solt && elem (x 'nm) solk)) kt)
       (fsig rt ks) (sig rt ks #ks)
       ; the integer registers less two, and less one, so a pair lands last and straddles;
       ; with no float registers a double takes integer ones, so one more lands x last after longs alone
       gi (ngi t)
       (sweep x) ([(fsig x (reps (gi - 2) lng + [x lng lng x ch x]))
                   (fsig x (reps 7 dbl + [x dbl x ch x]))
                   (fsig x (reps (gi - 1) lng + reps 6 dbl + [x lng dbl ch x int x]))]
                  + (soft? t ? [(fsig x (reps (gi - 1) lng + [x ch x]))] []))
       narrow? (x \ elem (x 'nm) ["bool" "char" "schar" "uchar" "short" "ushort" "float"])
       (vsweep x) [(sig int ([int x] + reps 3 lng + [x dbl x] + reps 7 dbl + [x int x]) 1)]
       vok (filter (x \ !(narrow? x)) plain)
       oddv (filter (x \ odd? x && !(narrow? x)) kt)
       refused? (x \ elem (x 'nm) refuse)
       _ (write (dir + "/refuse") (join nl (map (x \ x 'nm) (filter refused? vok + oddv)) + nl))
       _ (write (dir + "/odd") (join nl (map (x \ x 'nm) (filter odd? kt)) + nl))
       (one _) (: ks (times (1 + rand 14) (_ \ pick plain)) (sig (pick plain) ks #ks))
       ; esp gcc's own callee misreads the unnamed values past a named one aligned to 16 on the stack
       named (t = "xtensa" ? (filter (x \ !(elem (x 'nm) ["al16" "al16m" "al16p" "alm" "al32"])) plain) plain)
       (vone _) (: nn (1 + rand 8) ks (times nn (_ \ pick named) + times (1 + rand 8) (_ \ pick (filter (x \ !(refused? x)) vok)))
                   (sig (pick plain) ks nn))
       fix (catmap sweep plain + times (n * 3 // 4) one)
       va (catmap vsweep (filter (x \ !(refused? x)) vok) + times (n - n * 3 // 4) vone)
       _ (group dir "fix" fix) _ (group dir "va" va)
       ; ms_abi's, x64 alone: each kind at each slot and as the answer, then fixed and variadic
       (ms! s) (pin msq (s 'q) 1, s)
       ; no vector: clang's ms_abi lays one unlike itself, and mooncc refuses one there, as a _BitInt
       ; past 64 bits
       msp (filter (x \ !(elem (x 'nm) (vk + bkw))) plain) msv (filter (x \ !(elem (x 'nm) (vk + bkw))) vok)
       (msone _) (? (rand 4 = 0) (: nn (1 + rand 6) (ms! (sig (pick msp) (times nn (_ \ pick msp) + times (1 + rand 6) (_ \ pick msv)) nn)))
                    (: ks (times (1 + rand 10) (_ \ pick msp)) (ms! (sig (pick msp) ks #ks))))
       _ (t = "x64" ? (group dir "ms" (map (x \ ms! (fsig x (reps 3 dbl + [x lng x dbl x]))) msp + times n msone)) 0)
       (hfone _) (: ks (times (1 + rand 10) (_ \ pick (rand 2 = 0 ? hks plain))) (sig (pick hks) ks #ks))
       ; rv64's clang passes a variadic _BitInt past 64 bits a register off from where its own va_arg reads
       _ (solt ? (group dir "hf" (catmap sweep hks + catmap vsweep (t = "rv64" ? () hks) + times (n // 2) hfone)) 0)
       _ (each (filter refused? vok + oddv) (x \ group dir ("vax_" + x 'nm) (vsweep x)))
       _ (each (filter odd? kt) (x \ group dir ("odd_" + x 'nm) (sweep x)))
       ; the floor: each kind that has registers is seen at each place it can be
       _ (each (fix + va) (s \ map2 (x \ p \ pin seen (x 'nm + " " + p) 1) (s 'ks) (placed (s 'ks))))
       (want x) (x 'cls = "" ? ["none"] (x 'cls = "M" || t = "i386") ["stack"] (#(x 'cls) = 1) ["reg" "last" "stack"] ["reg" "last" "spill" "stack"])
       short (catmap (x \ filter (w \ !(peep seen w 0)) (map (w \ x 'nm + " " + w) (want x))) plain)
       ; gcc aligns a 32-byte vector to 16 on x64 (with no avx) and riscv, clang to 32, and rv64's
       ; _BitInt past 64 bits to 16, clang to 8: their calls are held, their layout not
       ls (catmap (x \ map (t \ [(x 'nm + (t 0 0 = 46 ? (t 0) ("." + t 0))) (t 1)]) (lays x))
              (filter (x \ !(elem t ["x64" "rv64" "rv32"] && x 'nm = "vi8" || t = "rv64" && elem (x 'nm) bkw)) kt))
       _ (write (dir + "/layout.c") (prelude 0 + "const ul lay[]={" + join "," (map (l \ "(ul)(" + l 1 + ")") ls) + "};" + nl))
       _ (write (dir + "/report.h")
          ("static const char *const sigs[]={" + join ("," + nl) (map (i \ "\"" + names i + "\"") ^(peep qn 0 0)) + "};" + nl
           + "static const char *const lays[]={" + join ("," + nl) (map (l \ "\"" + l 0 + "\"") ls) + "};" + nl
           + "#define e1 0x7fffffff" + nl
           + "cell G[256]; const cell V[]={" + join ("," + nl) (map (i \ join "," (map cellw (allv (sigs i)))) ^(peep qn 0 0)) + "};" + nl
           + "const cell W[]={" + join ("," + nl) (map (i \ join "," (map2 widen (leaft (sigs i)) (allv (sigs i)))) ^(peep qn 0 0)) + "};" + nl
           + "static const struct { short at, n, na; } at[]={" + join "," (map (i \ "{" + show (sigs i 'at) + "," + show (#(allv (sigs i))) + "," + show (sigs i 'na) + "}") ^(peep qn 0 0)) + "};" + nl
           + "static const short wh[][2]={" + join ("," + nl) (map (i \ join "," (map (t \ "{" + t + "}") (where (sigs i)))) ^(peep qn 0 0)) + "};" + nl))
       _ (say out ("abi: seed " + show seed + ", " + show #kt + " kinds, " + show #fix + " fixed and " + show #va
                   + " variadic signatures, " + show #ls + " layout words" + nl))
       (nil? short ? 0 (say out ("abi: never placed: " + join ", " short + nl), quit 1)))
   (main argv))
