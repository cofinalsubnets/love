; src/apps/moon/floor.l -- the C type floor: laws neither syntax nor codegen, read by parse and gen.
; pure over the type vocabulary ('int .. | ('ptr t) | ('arr t n) | ('struct tag) | ('bitfield ty off w [n]) | ('bint n s)
; | ('enum key ty), an enum: its own type to parse, ty to every law here and past parse);
; the word and the struct-tag table are parameters. never name a token, parse state, register or target.
(module 'moon
(:
   ; -- the type shapes --
   (ptr? ('ptr . _)) 1
   (arr? ('arr . _)) 1
   (fn? ('fn . _)) 1                     ; ('fn ret? params? flag?) -- a function; decays to its address. flag: 'va a `...`, 'ms ms_abi, 'msva both
   (fnold? t) (fn? t && !(2 < #t && two? (t 2)))   ; its type says no parameter
   ; ?:'s two pointers: the first's type, or the other's where it alone has a prototype (C11 6.5.15p6)
   (ptrjoin a b) (fn? <>b && fnold? <>a ? b a)
   (stru? ('struct . _)) 1
   (atpad? ty) (stru? ty && two? (drop 3 ty))   ; an atomic struct laid wider than its tag
   (bitf? ('bitfield . _)) 1             ; (bitfield uty bitoff width [n]); its lvalue is a unit address, n bytes when packed
   (bint? ('bint . _)) 1                 ; (bint n 's|'u [al]): C23's _BitInt(n), held in its container; al past 64 bits
   (cplxty? ty) (stru? ty && elem <>ty '("__cplx_double" "__cplx_float" "__cplx_ldouble"))   ; a seeded complex
   (vecty? ty) (stru? ty && (<>ty @ ("__vec_" + r) 1 _ ()))   ; a seeded vector, parse's pvec
   (enty? ('enum . _)) 1                 ; ('enum key ty): key the tag, or a mint for an untagged one
   (ebase ty) (enty? ty ? (ty 2) ty)
   ; ..and every enum in a form laid as its type, a subtree holding none kept as it is
   (enoff x) (? (atom? x) x (enty? x) (x 2) (: a (enoff <x) d (enoff >x) (a == <x && d == >x ? x (a . d))))

   ; -- the type model: a target's [int long llong double pointer] in bytes, the one place they are said,
   ; then the type a long double lays as
   tm-lp64 '(4 8 8 8 8)
   tm-ilp32 '(4 4 8 8 4)
   tm-ip16 '(2 4 8 4 2)                  ; avr: a 16-bit int and pointer, double a float's 4 bytes
   (tmrow tgt) (? (tgt = 'x64) tm-lp64 (elem tgt '(t32 t32sp t32a t16 i386 i386m16 rv32 xtensa mips)) tm-ilp32 (tgt = 'avr) tm-ip16 tm-lp64)
   ; how a long double lays, clang's: binary128 ('f128) on a64, rv64, rv32 and wasm; x87's
   ; extended ('f80) on x64 and i386; avr-gcc's binary64 ('f64) on avr, whose double is a float's;
   ; a double on arm, mips and xtensa
   (tmldof tgt os) (? (elem tgt '(rv64 rv32 wasm a64)) 'f128 (elem tgt '(x64 i386 i386m16)) 'f80 (tgt = 'avr) 'f64 'double)
   (tmof tgt os) (tmrow tgt + [(tmldof tgt os)])
   (wchu? tgt) (elem tgt '(a64 t32 t32sp t32a t16))   ; wchar_t is unsigned int
   thumbt? (cite 'holo 'thumb?)
   (aa32? g) (thumbt? (g 'tgt))            ; AAPCS32: armv7e-m, linux's arm, armv6-M; g a parse or a gen state
   (tmint tm) <tm
   (tmlong tm) (tm 1)
   (tmll tm) (tm 2)
   (tmdbl tm) (tm 3)
   (tmptr tm) (tm 4)
   (tmld tm) (tm 5)
   ; a type as the code lays it: a long double its model's type, every other type itself
   (tlay tm ty) (ty = 'ldouble ? tmld tm ty)
   ; the integer type a _BitInt lays in: the narrowest that holds its bits, __int128 past 64
   (bicont tm ty) (: n (ty 1) u (ty 2 = 'u)
                     (? (n <= 8) (u ? 'uchar 'schar)
                        (n <= 16) (u ? 'ushort 'short)
                        (n <= 8 * tmint tm) (u ? 'uint 'int)
                        (n <= 8 * tmlong tm) (u ? 'ulong 'long)
                        (n <= 64) (u ? 'ullong 'llong)
                        (u ? 'u128 'i128)))

   (tmsz tm) (tmptr tm = tmint tm ? 'uint 'ulong)   ; size_t; ptrdiff_t is its signed twin
   (tmwll? tm) (tmlong tm < tmll tm)                ; a long long is wider than a long

   ; -- sizes and alignment. tm is the model, stag: tag -> (fields size align).
   ; one body: parse bakes member offsets into stag and gen trusts them.
   (tysz tm stag ty)
    (? (ptr? ty) (tmptr tm)
       (enty? ty) (tysz tm stag (ty 2))
       (arr? ty) (<>>ty * tysz tm stag <>ty)
       (stru? ty) (two? (drop 3 ty) ? (ty 3) <>(stag <>ty))   ; a fourth element: the size a padded atomic one lays at
       (bitf? ty) (two? (drop 4 ty) ? (ty 4) (tysz tm stag <>ty))   ; the unit's size: a packed one's own, else its declared type's
       (bint? ty) (tysz tm stag (bicont tm ty))
       (ty @ ('char || 'schar || 'cchar || 'uchar || 'bool || 'void) 1   ; void is gcc's: void * steps by bytes
             ('short || 'ushort) 2
             'float 4
             'half 2
             'bf16 2
             ('int || 'uint) (tmint tm)
             ('llong || 'ullong) (tmll tm)
             'double (tmdbl tm)
             'ldouble (tysz tm stag (tmld tm))
             'f128 16
             'f64 8
             'f80 (tmptr tm = 4 ? 12 16)          ; ten bytes padded: i386's to 12, x64's to 16
             ('i128 || 'u128) 16
             ('long || 'ulong) (tmlong tm)
             (tmptr tm)))
   ; a scalar aligns to its size, up to cap (16 on 64-bit, 8 under AAPCS32, 4 under SysV i386)
   (tyalign tm cap stag ty)
    (? (ptr? ty) (tmptr tm)
       (enty? ty) (tyalign tm cap stag (ty 2))
       (arr? ty) (tyalign tm cap stag <>ty)
       (stru? ty) (two? (drop 2 ty) ? (ty 2) <>>(stag <>ty))   ; a third element: the alignment its address carries
       (bitf? ty) (tyalign tm cap stag <>ty)
       (bint? ty && 3 < #ty) (ty 3)
       (min (tysz tm stag ty) cap))

   ; -- integer promotions (C11 6.3.1.1) and usual arithmetic conversions (6.3.1.8).
   ; on ilp32 long meets uint at ulong, on LP64 at long.
   (parith? ty) (bitf? ty || bint? ty || enty? ty ? 1
                   (elem ty '(bool char schar cchar uchar short ushort int uint long ulong
                                 llong ullong i128 u128 half bf16 float double ldouble f128 f80 f64)))
   (trank ty) (ebase ty @ ('i128 || 'u128) 4 ('llong || 'ullong) 3 ('long || 'ulong) 2 1)
   (tusg? ty) (elem (ebase ty) '(cchar uchar ushort uint ulong ullong u128))
   (tusg ty) (ebase ty @ 'int 'uint 'long 'ulong 'llong 'ullong 'i128 'u128 ty)
   (tw tm ty) (trank ty @ 1 (tmint tm) 2 (tmlong tm) 3 (tmll tm) 16)
   ; a bit-field an int holds is an int, one of exactly unsigned int's width that, a wider one its type
   (pprom tm ty) (? (bitf? ty) (: w (ty 3) b (8 * tmint tm) (? (w < b || w = b && !(tusg? <>ty)) 'int (w = b) 'uint (pprom tm <>ty)))
                 (enty? ty) (pprom tm (ty 2))
                 (ty = 'ushort && tmint tm = 2) 'uint
                 (elem ty '(bool char schar cchar uchar short ushort)) 'int
                 ty)
   (puac tm ta0 tb0)
    (: ta (ebase ta0) tb (ebase tb0)
    (? (ta = 'ldouble || tb = 'ldouble) 'ldouble
       (ta = 'f128 || tb = 'f128) 'f128
       (ta = 'f80 || tb = 'f80) 'f80
       (ta = 'f64 || tb = 'f64) 'f64
       (ta = 'double || tb = 'double) 'double
       (ta = 'float || tb = 'float) 'float
       (ta = 'half || tb = 'half) 'half
       (ta = 'bf16 || tb = 'bf16) 'bf16
     (: a (pprom tm ta) b (pprom tm tb)
      (? (a = b) a
       (bint? a || bint? b) (biuac tm a b)
       (: ua (tusg? a) ub (tusg? b)
        (ua && ub || !ua && !ub ? (trank a < trank b ? b a)   ; same signedness: higher rank
         (: u (ua ? a b) s (ua ? b a)     ; one of each: the unsigned one, the signed one
            (? (trank s <= trank u) u     ; unsigned rank >= signed: unsigned wins
               (tw tm u < tw tm s) s    ; signed strictly wider: it represents all of u
               (tusg s)))))))))           ; same width: the signed one's unsigned twin
   ; ..with a _BitInt (C23 6.3.1.1): rank by width, a standard type above a _BitInt as wide; no
   ; promotion, so the unsigned side keeps its own width
   (biw tm ty) (bint? ty ? (ty 1) (8 * tysz tm {} ty))
   (birk tm ty) (2 * biw tm ty + (bint? ty ? 0 1))
   (biu? ty) ((bint? ty ? (ty 2 = 'u) (tusg? ty)) ? 1 0)
   (biuac tm a b)
    (? (biu? a = biu? b) (birk tm a < birk tm b ? b a)
       (: u (biu? a ? a b) s (biu? a ? b a)
          (? (birk tm s <= birk tm u) u
             (biw tm s - 1 >= biw tm u) s
             (bint? s) (['bint (s 1) 'u] + drop 3 s)
             (tusg s))))
   (tdecay ty) (arr? ty ? ['ptr <>ty] ty)
   ; a long double, or a struct or array holding one
   (ldin? stag ty) (? (ty = 'ldouble) 1 (stru? ty) (any (f \ ldin? stag (f 2)) <(stag <>ty)) (arr? ty) (ldin? stag <>ty) 0))
) ; module 'moon
