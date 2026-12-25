; src/apps/moon/parse.l -- the C parser: tokens -> (1 ast stbl) | (). recursive descent, with
; expressions and blocks through c.y's grammar (cgram.l); the cursor is a token list threaded
; as (value rest), () the error riding up.
; ps holds what C cannot be parsed without: typedef names 'types, enum constants 'enums, and
; 'stag (tag -> (fields size align)), which rides out with the AST. unions flatten into 'struct
; entries at offset zero; an anonymous member splices into its parent.
; nodes beyond the obvious: ('dot e name), ('switch e items) with ('case v)/('dflt) inline,
; ('do body cond), ('goto name) ('lbl name), ('tdef), ('call headexpr args), ('clit ty init),
; ('init (item..)) with item plain | ('dfield name val) | ('didx n val), the first maybe
; ('merge): parts laid over what the member holds (dbuild).
; a new node is also clay's, which re-says this output: an arity row, a precedence, a rendering.
(module 'moon
(borrow 'kore)
(:
   ; token readers: t = (kind val line)
   (tkk t) <t (tkv t) <>t
   ; a nom in a pattern is a fresh binder, so the value is checked by guard
   (tp? ('p . v . _) s) (v = s)
   (tkw? ('kw . v . _) k) (v = k)
   (idv? ('id . v . _) s) (v = s)
   (idat? (tk . _)) (tkk tk = 'id)         ; an identifier heads ts
   (strat? (tk . _)) (tkk tk = 'str)
   cx-door {}                                       ; cgram.l's parse, laid after this file
   ; -- where a refusal stood --
   ; cpp's spans ((index file)..) ride a marker token at the head; raw lexer output reads ().
   ; the file is carried since an #include splices the header's own line numbering in
   ; -- the prefix memo -- the state where a unit's first include ends, kept as (toks k state
   ; forms key), and given to a later unit whose first k tokens and key are the same, so its
   ; parse starts at its own text. MOON_NOSNAP=1 parses every unit whole
   psmemo {}                                        ; 'l -> the entries, newest first, three kept
   (tcopy t) (foldl (n \ key \ (pin n key (t key))) {} (keys t))
   ; the fields are tablets of lists and plain values: two levels is the whole copy
   (pscopy t) (foldl (n \ key \ (t key @ v (pin n key (tablet? v ? (tcopy v) v)))) {} (keys t))
   (pssame? a b n) (? (n < 1) 1 (atom? a || atom? b) 0 (<a == <b || <a = <b) (pssame? >a >b (n - 1)) 0)
   (psfind toks k key)
    (: (go l) (atom? l ? () (<l @ e (((<>e = k) && (e 4 = key) && pssame? toks <e k) ? e (go >l))))
       (go (peep psmemo 'l ())))
   (psput e) (pin psmemo 'l (take 3 (e . peep psmemo 'l ())))
   ; what a unit sets for itself, and a given state leaves alone
   pskeep '(ehint lazy nomode swch uch ssp dbg dtoks dspans dcur cxls)
   (psgive ps st) (map (key \ (elem key pskeep ? 0 (st key @ v (pin ps key (tablet? v ? (tcopy v) v), 0)))) (keys st))
   (fspans ts) (two? ts && tkk <ts = 'fspans ? (tkv <ts))
   (fsbody ts) (two? ts && tkk <ts = 'fspans ? >ts ts)
   (filat spans i)                                  ; the file in force at stream index i
    (: (go l cur) (? (atom? l) cur (i < <<l) cur (go >l <><l))
       (go spans ()))
   ; a token the failing form's re-parse stamped: (kind val line seq file)
   (stampf ts i spans)
    (atom? ts ? ()
       (<ts @ t
          ([(tkk t) (tkv t) <>>t i (filat spans i)] . stampf >ts (i + 1) spans)))
   (stamped? t) (two? >>>>t)                       ; a 5th cell
   (seqof t) (stamped? t ? <>>>t)
   (filof t) (stamped? t ? <>>>>t)
   ; the watermark: a refusal unwinds with no position, so the deepest token any lookahead
   ; stood on is remembered. only a failing form's re-parse runs on stamped tokens.
   far {}
   (mark ts)                                        ; seqof, spelled out: it runs on every lookahead
    ((two? ts ?
        (: t <ts
           (two? >>>>t ? (<>>>t @ s (charm? s && peep far 'seq -1 < s ? (pin far 'seq s, pin far 'tok t)))))),
     ts)
   (want ts s) (mark ts, (two? ts && tp? <ts s ? >ts))
   (peekp ts s) (mark ts, two? ts && tp? <ts s)
   ; a (v rest) | () answer carried past one required token s -> (v rest') | ()
   (thenw r s) (atom? r ? () (want <>r s @ rest (two? rest ? [<r rest])))
   ; a refusal that knows its cause files its sentence; pfail reports it while still deepest
   (blame ts msg)
    (: _ (mark ts)
       s (two? ts ? (seqof <ts))
       (charm? s && peep far 'seq -1 = s ?
          (pin far 'why msg, pin far 'wseq s),
        ()))
   asnops [["=" ()] '("+=" +) '("-=" -) '("*=" *) '("/=" /) '("%=" %)
             '("&=" &) '("|=" |) '("^=" ^) '("<<=" shl) '(">>=" shr)]
   scalars '(char short int long void double float)
   ; a type-specifier run canonicalizes to one type symbol: `unsigned long` -> 'ulong.
   ; `long long` is 'long on 64-bit targets, 'llong/'ullong (a register pair) on 32-bit ones
   tyspec '(char short int long void double float signed unsigned _Bool _Complex __int128 _Float16 __bf16 _BitInt)
   (canon ps specs)
    (? (any (s \ two? s || s = 'bitbad) specs) (pbint ps specs)
       (elem '_Complex specs)                   ; C99 complex: a seeded two-member struct
        (? (elem 'float specs) '(struct "__cplx_float")
           (elem 'long specs && pldw? ps) (pcxl ps)
           '(struct "__cplx_double"))
       (elem 'void specs) 'void
       (elem '_Bool specs) 'bool                  ; one byte, stores normalize to 0/1 (C11 6.3.1.2)
       (elem 'double specs) (elem 'long specs ? (pin ps 'ldany 1, 'ldouble) 'double)
       (elem 'float specs) 'float
       (elem '_Float16 specs) (ps 'tgt = 'avr ? (clblame "_Float16 on avr") 'half)   ; binary16: stored as itself, its arithmetic a float's
       (elem '__bf16 specs) (ps 'tgt = 'avr ? (clblame "__bf16 on avr") 'bf16)         ; bfloat16 the same
       (elem '__int128 specs) (elem 'unsigned specs ? 'u128 'i128)
       (: uns (elem 'unsigned specs)
          ll (psll? ps && (: (n2 l k) (atom? l ? k (n2 >l (<l = 'long ? (k + 1) k)))
                             (1 < n2 specs 0)))                             ; two longs, where it is no long
          base (? (elem 'char specs) 'char (elem 'short specs) 'short
                  ll 'llong (elem 'long specs) 'long 'int)
          (? (base = 'char && !uns) (elem 'signed specs ? 'schar (pchar ps))   ; signed char, or plain: the target's own
             !uns base
             (base = 'char) 'uchar (base = 'short) 'ushort
             (base = 'llong) 'ullong (base = 'long) 'ulong 'uint)))
   ; ignorable specifiers, skipped wherever a type or a declarator may carry them;
   ; __attribute__((..)) / _Alignas(..) balance-skip their parens. __extension__ is not one:
   ; it leads a declaration or a member's, or an operand, as gcc takes it
   qualkw '(const volatile restrict register auto inline extern static)
   ; _Alignof is an operator: a skip would eat its operand. leadthr? reads _Thread_local
   qualid '("__attribute__" "__inline" "__inline__" "__restrict" "__restrict__"
            "__volatile__" "__volatile" "__const" "__const__" "_Noreturn" "_Alignas"
            "_Thread_local" "__thread" "_Atomic")
   thrid '("_Thread_local" "__thread")
   ; typeof, and C23's typeof_unqual, which drops the operand's top-level mask.
   ; `typeof` is not reserved in C11, so an object of that name reads as a declaration
   ; `_Atomic(T)`, a specifier, reads as one of them, its name respelled by atomtk
   tyofid '("__typeof" "__typeof__" "typeof" "__typeof_unqual__" "typeof_unqual" "_Atomic(")
   ; gcc's __auto_type: the declared type is the initializer's
   autoid "__auto_type"
   ; gcc's library builtins: the prefix names the plain function, which libsig declares.
   ; kept with the rosters: further down the block, love0's lane answers `;; missing libbin`.
   ; __builtin_alloca keeps its name: gen lays it on the stack, and no symbol carries it
   libbin '("__builtin_memcpy" "__builtin_memmove" "__builtin_memset"
            "__builtin_memcmp" "__builtin_strlen" "__builtin_strcpy" "__builtin_alloca")
   ; the rest of gcc's library builtins (builtins.def): name, return and parameter codes, `va` for
   ; a `...`. i int, u unsigned, l long, L long long, z size_t, f float, d double, D long double,
   ; Cf Cd CD their complex, v void, c char *, p any other pointer, V a va_list
   libbt (foldl (t \ r \ pin t <r >r) {} '(
            ("acos" d d) ("acosf" f f) ("acosh" d d) ("acoshf" f f) ("acoshl" D D) ("acosl" D D)
            ("aligned_alloc" p z z) ("asin" d d) ("asinf" f f) ("asinh" d d) ("asinhf" f f) ("asinhl" D D)
            ("asinl" D D) ("atan" d d) ("atan2" d d d) ("atan2f" f f f) ("atan2l" D D D) ("atanf" f f)
            ("atanh" d d) ("atanhf" f f) ("atanhl" D D) ("atanl" D D) ("cbrt" d d) ("cbrtf" f f)
            ("cbrtl" D D) ("ceil" d d) ("ceilf" f f) ("ceill" D D) ("copysign" d d d) ("copysignf" f f f)
            ("copysignl" D D D) ("cos" d d) ("cosf" f f) ("cosh" d d) ("coshf" f f) ("coshl" D D)
            ("cosl" D D) ("drem" d d d) ("dremf" f f f) ("dreml" D D D) ("erf" d d) ("erfc" d d)
            ("erfcf" f f) ("erfcl" D D) ("erff" f f) ("erfl" D D) ("exp" d d) ("exp10" d d) ("exp10f" f f)
            ("exp10l" D D) ("exp2" d d) ("exp2f" f f) ("exp2l" D D) ("expf" f f) ("expl" D D) ("expm1" d d)
            ("expm1f" f f) ("expm1l" D D) ("fabs" d d) ("fabsf" f f) ("fabsl" D D) ("fdim" d d d)
            ("fdimf" f f f) ("fdiml" D D D) ("feclearexcept" i i) ("fegetenv" i p) ("fegetexceptflag" i p i)
            ("fegetround" i) ("feholdexcept" i p) ("feraiseexcept" i i) ("fesetenv" i p)
            ("fesetexceptflag" i p i) ("fesetround" i i) ("fetestexcept" i i) ("feupdateenv" i p)
            ("floor" d d) ("floorf" f f) ("floorl" D D) ("fma" d d d d) ("fmaf" f f f f) ("fmal" D D D D)
            ("fmax" d d d) ("fmaxf" f f f) ("fmaxl" D D D) ("fmin" d d d) ("fminf" f f f) ("fminl" D D D)
            ("fmod" d d d) ("fmodf" f f f) ("fmodl" D D D) ("frexp" d d p) ("frexpf" f f p) ("frexpl" D D p)
            ("gamma" d d) ("gammaf" f f) ("gammal" D D) ("gamma_r" d d p) ("gammaf_r" f f p)
            ("gammal_r" D D p) ("hypot" d d d) ("hypotf" f f f) ("hypotl" D D D) ("ilogb" i d)
            ("ilogbf" i f) ("ilogbl" i D) ("j0" d d) ("j0f" f f) ("j0l" D D) ("j1" d d) ("j1f" f f)
            ("j1l" D D) ("jn" d i d) ("jnf" f i f) ("jnl" D i D) ("ldexp" d d i) ("ldexpf" f f i)
            ("ldexpl" D D i) ("lgamma" d d) ("lgammaf" f f) ("lgammal" D D) ("lgamma_r" d d p)
            ("lgammaf_r" f f p) ("lgammal_r" D D p) ("llrint" L d) ("llrintf" L f) ("llrintl" L D)
            ("llround" L d) ("llroundf" L f) ("llroundl" L D) ("log" d d) ("log10" d d) ("log10f" f f)
            ("log10l" D D) ("log1p" d d) ("log1pf" f f) ("log1pl" D D) ("log2" d d) ("log2f" f f)
            ("log2l" D D) ("logb" d d) ("logbf" f f) ("logbl" D D) ("logf" f f) ("logl" D D) ("lrint" l d)
            ("lrintf" l f) ("lrintl" l D) ("lround" l d) ("lroundf" l f) ("lroundl" l D) ("modf" d d p)
            ("modff" f f p) ("modfl" D D p) ("nanl" D c) ("nearbyint" d d) ("nearbyintf" f f)
            ("nearbyintl" D D) ("nextafter" d d d) ("nextafterf" f f f) ("nextafterl" D D D)
            ("nexttoward" d d D) ("nexttowardf" f f D) ("nexttowardl" D D D) ("pow" d d d) ("pow10" d d)
            ("pow10f" f f) ("pow10l" D D) ("powf" f f f) ("powl" D D D) ("remainder" d d d)
            ("remainderf" f f f) ("remainderl" D D D) ("remquo" d d d p) ("remquof" f f f p)
            ("remquol" D D D p) ("rint" d d) ("rintf" f f) ("rintl" D D) ("roundeven" d d)
            ("roundevenf" f f) ("roundevenl" D D) ("round" d d) ("roundf" f f) ("roundl" D D)
            ("scalb" d d d) ("scalbf" f f f) ("scalbl" D D D) ("scalbln" d d l) ("scalblnf" f f l)
            ("scalblnl" D D l) ("scalbn" d d i) ("scalbnf" f f i) ("scalbnl" D D i) ("significand" d d)
            ("significandf" f f) ("significandl" D D) ("sin" d d) ("sincos" v d p p) ("sincosf" v f p p)
            ("sincosl" v D p p) ("sinf" f f) ("sinh" d d) ("sinhf" f f) ("sinhl" D D) ("sinl" D D)
            ("sqrt" d d) ("sqrtf" f f) ("sqrtl" D D) ("tan" d d) ("tanf" f f) ("tanh" d d) ("tanhf" f f)
            ("tanhl" D D) ("tanl" D D) ("tgamma" d d) ("tgammaf" f f) ("tgammal" D D) ("trunc" d d)
            ("truncf" f f) ("truncl" D D) ("y0" d d) ("y0f" f f) ("y0l" D D) ("y1" d d) ("y1f" f f)
            ("y1l" D D) ("yn" d i d) ("ynf" f i f) ("ynl" D i D) ("cabs" d Cd) ("cabsf" f Cf) ("cabsl" D CD)
            ("cacos" Cd Cd) ("cacosf" Cf Cf) ("cacosh" Cd Cd) ("cacoshf" Cf Cf) ("cacoshl" CD CD)
            ("cacosl" CD CD) ("carg" d Cd) ("cargf" f Cf) ("cargl" D CD) ("casin" Cd Cd) ("casinf" Cf Cf)
            ("casinh" Cd Cd) ("casinhf" Cf Cf) ("casinhl" CD CD) ("casinl" CD CD) ("catan" Cd Cd)
            ("catanf" Cf Cf) ("catanh" Cd Cd) ("catanhf" Cf Cf) ("catanhl" CD CD) ("catanl" CD CD)
            ("ccos" Cd Cd) ("ccosf" Cf Cf) ("ccosh" Cd Cd) ("ccoshf" Cf Cf) ("ccoshl" CD CD) ("ccosl" CD CD)
            ("cexp" Cd Cd) ("cexpf" Cf Cf) ("cexpl" CD CD) ("cimag" d Cd) ("cimagf" f Cf) ("cimagl" D CD)
            ("clog" Cd Cd) ("clogf" Cf Cf) ("clogl" CD CD) ("clog10" Cd Cd) ("clog10f" Cf Cf)
            ("clog10l" CD CD) ("conj" Cd Cd) ("conjf" Cf Cf) ("conjl" CD CD) ("cpow" Cd Cd Cd)
            ("cpowf" Cf Cf Cf) ("cpowl" CD CD CD) ("cproj" Cd Cd) ("cprojf" Cf Cf) ("cprojl" CD CD)
            ("creal" d Cd) ("crealf" f Cf) ("creall" D CD) ("csin" Cd Cd) ("csinf" Cf Cf) ("csinh" Cd Cd)
            ("csinhf" Cf Cf) ("csinhl" CD CD) ("csinl" CD CD) ("csqrt" Cd Cd) ("csqrtf" Cf Cf)
            ("csqrtl" CD CD) ("ctan" Cd Cd) ("ctanf" Cf Cf) ("ctanh" Cd Cd) ("ctanhf" Cf Cf)
            ("ctanhl" CD CD) ("ctanl" CD CD) ("bcmp" i p p z) ("bcopy" v p p z) ("bzero" v p z)
            ("index" c c i) ("memchr" p p i z) ("mempcpy" p p p z) ("rindex" c c i) ("stpcpy" c c c)
            ("stpncpy" c c c z) ("strcasecmp" i c c) ("strcat" c c c) ("strchr" c c i) ("strcspn" z c c)
            ("strdup" c c) ("strndup" c c z) ("strncasecmp" i c c z) ("strncat" c c c z) ("strncmp" i c c z)
            ("strncpy" c c c z) ("strnlen" z c z) ("strpbrk" c c c) ("strrchr" c c i) ("strspn" z c c)
            ("strstr" c c c) ("fprintf" i p c va) ("fprintf_unlocked" i p c va) ("putc" i i p)
            ("putc_unlocked" i i p) ("fputc" i i p) ("fputc_unlocked" i i p) ("fputs" i c p)
            ("fputs_unlocked" i c p) ("fscanf" i p c va) ("fwrite" z p z z p) ("fwrite_unlocked" z p z z p)
            ("printf" i c va) ("printf_unlocked" i c va) ("putchar" i i) ("putchar_unlocked" i i) ("puts" i c)
            ("puts_unlocked" i c) ("scanf" i c va) ("snprintf" i c z c va) ("sprintf" i c c va)
            ("sscanf" i c c va) ("vfprintf" i p c V) ("vfscanf" i p c V) ("vprintf" i c V) ("vscanf" i c V)
            ("vsnprintf" i c z c V) ("vsprintf" i c c V) ("vsscanf" i c c V) ("isalnum" i i) ("isalpha" i i)
            ("isascii" i i) ("isblank" i i) ("iscntrl" i i) ("isgraph" i i) ("islower" i i) ("isprint" i i)
            ("ispunct" i i) ("isspace" i i) ("isupper" i i) ("isxdigit" i i) ("toascii" i i) ("tolower" i i)
            ("toupper" i i) ("iswalnum" i u) ("iswalpha" i u) ("iswblank" i u) ("iswcntrl" i u)
            ("iswdigit" i u) ("iswgraph" i u) ("iswlower" i u) ("iswprint" i u) ("iswpunct" i u)
            ("iswspace" i u) ("iswupper" i u) ("iswxdigit" i u) ("towlower" u u) ("towupper" u u)
            ("abort" v) ("abs" i i) ("calloc" p z z) ("dcgettext" c c c i) ("dgettext" c c c)
            ("execl" i c c va) ("execlp" i c c va) ("execle" i c c va) ("execv" i c p) ("execvp" i c p)
            ("execve" i c p p) ("exit" v i) ("ffsimax" i L) ("fork" i) ("free" v p) ("gettext" c c)
            ("imaxabs" L L) ("labs" l l) ("llabs" L L) ("malloc" p z) ("posix_memalign" i p z z)
            ("realloc" p p z) ("strfmon" l c z c va) ("strftime" z c z c p) ("_exit" v i) ("_Exit" v i)
            ("__gcc_nested_func_ptr_created" v p p p) ("__gcc_nested_func_ptr_deleted" v)
            ("__memcpy_chk" p p p z z) ("__memmove_chk" p p p z z) ("__mempcpy_chk" p p p z z)
            ("__memset_chk" p p i z z) ("__stpcpy_chk" c c c z) ("__stpncpy_chk" c c c z z)
            ("__strcat_chk" c c c z) ("__strcpy_chk" c c c z) ("__strncat_chk" c c c z z)
            ("__strncpy_chk" c c c z z) ("__snprintf_chk" i c z i z c va) ("__sprintf_chk" i c i z c va)
            ("__vsnprintf_chk" i c z i z c V) ("__vsprintf_chk" i c i z c V) ("__fprintf_chk" i p i c va)
            ("__printf_chk" i i c va) ("__vfprintf_chk" i p i c V) ("__vprintf_chk" i i c V)))
   ; gcc's classifying builtins lay no call: each reads __fpclassify or __signbit of its type, the
   ; type-generic isnan and signbit by their operand's. isinf is lo's, laid inline
   bicls {"isinff" ['eq 1 "f"] "isinfl" ['eq 1 "l"] "isnan" ['eq 0 ()] "isnanf" ['eq 0 "f"]
          "isnanl" ['eq 0 "l"] "finite" ['gt 1 ""] "finitef" ['gt 1 "f"] "finitel" ['gt 1 "l"]
          "signbit" ['sb 0 ()] "signbitf" ['sb 0 "f"] "signbitl" ['sb 0 "l"] "isfinite" ['gt 1 ()]
          "isnormal" ['eq 4 ()]}
   ; gcc's typed overflow and carry builtins: the generic op, over their one type
   bicy (foldl (t \ r \ pin t <r >r) {} '(
            ("sadd_overflow" add int) ("saddl_overflow" add long) ("saddll_overflow" add long long)
            ("ssub_overflow" sub int) ("ssubl_overflow" sub long) ("ssubll_overflow" sub long long)
            ("smul_overflow" mul int) ("smull_overflow" mul long) ("smulll_overflow" mul long long)
            ("uadd_overflow" add unsigned) ("uaddl_overflow" add unsigned long)
            ("uaddll_overflow" add unsigned long long) ("usub_overflow" sub unsigned)
            ("usubl_overflow" sub unsigned long) ("usubll_overflow" sub unsigned long long)
            ("umul_overflow" mul unsigned) ("umull_overflow" mul unsigned long)
            ("umulll_overflow" mul unsigned long long)
            ("addc" addc unsigned) ("addcl" addc unsigned long) ("addcll" addc unsigned long long)
            ("subc" subc unsigned) ("subcl" subc unsigned long) ("subcll" subc unsigned long long)))
   ; gcc's rounding conversions: the libc rounding, cast to their integer
   biround (foldl (t \ r \ pin t "\(<r)\(r 1)\(r 2)" r) {}
              (foldl (a \ p \ a + foldl (b \ o \ b + map (s \ [p o s]) ["" "f" "l"]) ()
                                         (p = "i" ? ["ceil" "floor" "rint" "round"] ["ceil" "floor"]))
                     () ["i" "l" "ll"]))
   atgens ["__atomic_load" "__atomic_store" "__atomic_exchange" "__atomic_compare_exchange"]
   bicmp {"isgreater" 'gt "isgreaterequal" 'ge "isless" 'lt "islessequal" 'le "iseqsig" 'eq}
   ; the shape gate the builtin arms hide their string compares behind: the shortest is 16
   (bib? s) (#s @ n (n < 16 ? () (s 2 = 98)))     ; `__b..`, 16+
   ; `__builtin_X` that calls X, as gcc's does where it lays no code of its own -> "X" | ()
   (libfwd s) (10 < #s && snip s 0 10 = "__builtin_" ? (snip s 10 #s @ r (two? (peep libbt r ()) ? r)))
   (libty ps c) (c @ 'i 'int 'u 'uint 'l 'long 'L (canon ps '(long long)) 'z (szty ps) 'f 'float 'd 'double
                     'D (canon ps '(long double)) 'Cf '(struct "__cplx_float") 'Cd '(struct "__cplx_double")
                     'CD (canon ps '(_Complex long double)) 'v 'void 'c ['ptr (pchar ps)]
                     'V (peep (ps 'types) "__builtin_va_list" () @ t (arr? t ? (pto (t 1)) t))
                     '(ptr void))
   (libsig ps nm)
    (: vp '(ptr void) cp ['ptr (pchar ps)] sz (szty ps) cs (peep libbt nm ())
       (? (two? cs) [(libty ps <cs) (map (c \ libty ps c) (filter (c \ c != 'va) >cs)) (elem 'va cs ? 1 ())]
          (nm = "memset") [vp [vp 'int sz] ()]
          (nm = "memcmp") ['int [vp vp sz] ()]
          (nm = "strlen") [sz [cp] ()]
          (nm = "strcpy") [cp [cp cp] ()]
          (nm = "strcmp") ['int [cp cp] ()]
          (nm = "alloca") [vp [sz] ()]
          [vp [vp vp sz] ()]))                     ; memcpy and memmove
   ; one qualifier token, and the cursor past it (an attribute id carries its parens)
   (qual? t) (? (tkk t = 'kw) (elem (tkv t) qualkw) (tkk t = 'id) (elem (tkv t) qualid) ())
   (qskip ts) (>ts @ r
                 (tkk <ts = 'id && peekp r "(" ?
                     (skipbal >r 1 @ e (idv? <ts "__attribute__" && cleanup? ts e ? (nocleanup e) e))
                    r))
   (pquals ts) (two? ts && qual? <ts ? (pquals (qskip ts)) ts)
   ; skip a trailing run of __attribute__((..)) / __asm__(..) off a declarator's tail. a bare
   ; name with no `(` is not decoration
   (patt ts)
    (? (atom? ts) ts
       ((tkk <ts = 'id && elem (tkv <ts) '("__attribute__" "__asm__" "__asm")) &&
        peekp >ts "(")
        (skipbal >>ts 1 @ e (cleanup? ts e ? (nocleanup e) (patt e)))
       ts)
   ; the statement-position skip: __attribute__ only, a leading __asm__(..) is inline asm
   (pattr ts)
    (? (atom? ts) ts
       (idv? <ts "__attribute__" && peekp >ts "(")
        (skipbal >>ts 1 @ e (cleanup? ts e ? (nocleanup e) (pattr e)))
       ts)
   ; cleanup is not decoration: it runs code at every scope exit
   (cleanup? a b) (a = b ? () (idv? <a "cleanup" || idv? <a "__cleanup__" || cleanup? >a b))
   (nocleanup ts) (blame ts "__attribute__((cleanup)) is not carried out")
   ; gcc's mode(M): the type laid at M's width, keeping its signedness, and vector_size(N): a
   ; vector of N bytes of it. scans from the head to the first depth-0 `;`/`{`, or the `)`/type-led
   ; `,` ending a parameter.
   ; -> M | ('vs N) | 'many (several declarators) | 'deriv (a derived declarator) | ()
   (modeat ps ts)
    (: (inatt s d) (atom? s ? ()
                     (? (peekp s "(") (inatt >s (d + 1))
                        (peekp s ")") (d < 2 ? () (inatt >s (d - 1)))
                        ((idv? <s "mode" || idv? <s "__mode__") && peekp >s "(" && idat? >>s)
                         (tkv <>>s @ nm (nm @ ("__" + m + "__") m nm))
                        ((idv? <s "vector_size" || idv? <s "__vector_size__") && peekp >s "(")
                         (thenw (pexpr ps >>s) ")" @ er ['vs (atom? er ? 0 (cfold (ptm ps) <er @ v (charm? v ? v 0)))])
                        (inatt >s d)))
       ; m: the mode met so far; c: a declarator-list `,` passed; v: a derived declarator
       (go s d m c v)
        (: fv (? !m () c 'many v 'deriv m)
           (atom? s ? fv
              (<s @ t
                 (? (d < 1 && (tp? t ";" || tp? t "{" || tp? t ")")) fv
                    (d < 1 && tp? t "," && (tyat? ps >s || peekp >s "...")) fv
                    (d < 1 && tp? t ",") (go >s d m 1 v)
                    (d < 1 && tp? t "=") (go (pinit >s) d m c v)
                    (d < 1 && (idv? t "__attribute__" || idv? t "__attribute") && peekp >s "(")
                     (inatt >s 0 @ m2 (go (skipbal >>s 1) d (m2 != () ? m2 m) c v))
                    (tp? t "(" || tp? t "[") (go >s (d + 1) m c (d < 1 || v))
                    (tp? t ")" || tp? t "]") (go >s (d - 1) m c v)
                    (go >s d m c (d < 1 && tp? t "*" || v))))))
       ; an initializer's tokens, to the depth-0 `,` or `;` that ends it
       (pinit s) (: (sk s d) (? (atom? s) s
                                (d < 1 && (peekp s "," || peekp s ";" || peekp s ")")) s
                                (peekp s "(" || peekp s "[" || peekp s "{") (sk >s (d + 1))
                                (peekp s ")" || peekp s "]" || peekp s "}") (sk >s (d - 1))
                                (sk >s d))
                    (sk s 0))
       (ps 'nomode ? () (go ts 0 () () ())))      ; cparse-o's: the unit never names mode or vector_size
   (pw2? x) (x = 1 || 1 < x && x % 2 = 0 && pw2? (x // 2))
   ; a vector's elements: their type and count; x parked in a temporary unless it is pure, its
   ; type in locals so the forms reading it are typed; a statement expression carries the parks
   (pvel ps ty) (<(<(peep (ps 'stag) <>ty ())) 2)
   (pvk ps ty) #<(peep (ps 'stag) <>ty ())
   (pvtmp ps ty x) (: n (1 + peep ps 'vecn 0) v "__vec\(n)"
                      (pin ps 'vecn n, pin (ps 'locals) v ty, [['var v] [['decl [[v ty x]]]]]))
   (pvpark ps x) (elvpure? x ? [x ()] (pvtmp ps (pdecay (ptype ps x)) x))
   (pvwrap ds e ty) (two? ds ? ['sexpr ds e ty] e)
   ; vector_size(n) over ty: gcc's and clang's vector, a seeded struct of its elements named "0"..,
   ; aligned to its size up to the target's cap -> the type, or a refusal's sentence
   (pvec ps n ty)
    (: e (tsz ps ty) k (n // (max e 1)) tg "__vec_\(ty)_\(k)"
       al (? (ps 'tgt = 'avr) 1 (aa32? ps) (min n 8) (ps 'tgt = 'a64) (min n 16) (ps 'tgt = 'xtensa) (min n 16) n)
       (? !(elem ty '(char schar cchar uchar short ushort int uint long ulong llong ullong half bf16 float double))
           "__attribute__((vector_size)) of this element type is not carried out"
          (n < 1 || n % e != 0 || !(pw2? k)) "__attribute__((vector_size(\(n)))) is not a power-of-two multiple of its element's size"
          (peep (ps 'stag) tg () ? ['struct tg]
             (pin (ps 'stag) tg [(map (i \ [(show i) (i * e) ty]) ^k) n al], ['struct tg]))))
   ; the type mode M lays ty at -> a type, or a refusal's sentence
   (modety ps m ty)
    (: uns (elem ty '(uchar cchar ushort uint ulong ullong u128))
       w (m @ ("QI" || "byte") 1 "HI" 2 "SI" 4 "DI" 8 "TI" 16 ("word" || "pointer") (psword ps) 0)
       (? (m = "HF" && elem ty '(half float double ldouble) && ps 'tgt != 'avr) 'half
          (m = "SF" && elem ty '(half float double ldouble)) 'float
          (m = "DF" && elem ty '(half float double ldouble)) 'double
          (w < 1) "__attribute__((mode(\(m)))) is not carried out"
          !(elem ty '(char schar cchar uchar short ushort int uint long ulong llong ullong i128 u128))
           "__attribute__((mode(\(m)))) on a non-integer type is not carried out"
          (w = 16 && psword ps < 8) "__attribute__((mode(\(m)))) is not carried out on a 32-bit target"
          (w @ 1 (uns ? 'uchar 'schar) 2 (uns ? 'ushort 'short) 4 (uns ? 'uint 'int)
             8 (? (psll? ps) (uns ? 'ullong 'llong) uns 'ulong 'long)
             (uns ? 'u128 'i128))))
   ; gcc's `__label__ a, b;`: each name takes a fresh spelling for the rest of its block
   ; (restored with the block's shadows). -> (rest shadows)
   (plabs ps ts sh)
    (? (atom? ts) [ts sh]
       (peekp ts ";") [>ts sh]
       (idat? ts)
        (: nm (tkv <ts) k (ps 'lrn)
           _ (pin ps 'lrn (k + 1))
           old (peep (ps 'lren) nm 'none)
           (pin (ps 'lren) nm "\(nm)__L\(k)",   ; C-legal, so clay reads it back
            plabs ps >ts (['lren nm old] . sh)))
       (plabs ps >ts sh))
   (lname ps nm) (peep (ps 'lren) nm nm)
   (leadkw? ps ts k)
    (atom? ts ? ()
       (<ts @ t
          (? (tkw? t k || k = 'thread && tkk t = 'id && elem (tkv t) thrid) 1
             (tkk t = 'kw && elem (tkv t) tyspec) (leadkw? ps >ts k)
             (qual? t) (leadkw? ps (qskip ts) k)
             ; a typedef name is a specifier: `uint32_t const x`, and so is a tag head with its
             ; name and body: `struct s const x`
             (tkk t = 'id && tkbty? ps t) (leadkw? ps >ts k)
             (tkk t = 'kw && elem (tkv t) '(struct union enum)) (leadkw? ps (tagskip >ts) k)
             ())))
   ; tp?, never peekp: a lookahead here must not raise the watermark a refusal is reported at
   (tagskip ts) ((idat? ts ? >ts ts) @ r (two? r && tp? <r "{" ? (braceskip >r 1) r))
   (braceskip s d) (? (d < 1 || atom? s) s
                      (tp? <s "{") (braceskip >s (d + 1))
                      (tp? <s "}") (braceskip >s (d - 1))
                      (braceskip >s d))
   ; a block-scope `static` local is laid in .bss, not a stack slot
   (leadstatic? ps ts) (leadkw? ps ts 'static)
   (leadextern? ps ts) (leadkw? ps ts 'extern)
   ; `_Thread_local` or `__thread` among the specifiers: 1 where each thread gets a copy (the section
   ; ".tdata" marks the name for gen), () where the target starts no thread and one object serves,
   ; or a string, the refusal: a typedef, or a target that starts threads and has no thread-local lowering
   (leadthr? ps ts)
    (? !(peep ps 'thrs ()) ()
       !(thrat? ps ts) ()
       (leadkw? ps ts 'typedef) "'_Thread_local' on a typedef"
       (ps 'tgt @ ('x64 || 'a64) 1 ('i386 || 'rv64 || 'rv32 || 't32a || 'mips) "thread-local storage is not carried on \(ps 'tgt)" _ ()))
   (thrat? ps ts) (peep ps 'thrs () && leadkw? ps ts 'thread)
   (leadregister? ps ts) (leadkw? ps ts 'register)
   ; a file-scope `register T nm asm("R")`, GNU's global register variable: no storage laid.
   ; caught before patt, which would skip the asm name and rename the object in silence
   (pgreg ps ts nm regv)
    (? (!regv || atom? ts) ts
       (!(asmid? <ts) || !(peekp >ts "(") || !(strat? >>ts) || !(peekp >>>ts ")")) ts
       (tkv <>>ts @ s
          ; only the stack pointer: gcc reserves the register TU-wide and we cannot
          (!(elem s '("rsp" "sp" "esp" "%rsp" "%esp")) ?
             (blame >>>>ts "a global register variable is taken on the stack pointer only, not '\(s)'")
             (pin (ps 'gregs) nm [s 'long], >>>>ts))))
   ; a file-scope asm label, `void f(void) asm("g")`: the symbol is g, the C name stays.
   ; adjacent strings join; any other shape refuses rather than rename in silence
   (plabel ps ts nm)
    (? (atom? ts || !(asmid? <ts) || !(peekp >ts "(")) ts
       !(strat? >>ts) (blame >ts "an asm label is a string")
       (: (strs l acc) (strat? l ? (strs >l (acc + tkv <l)) [acc l])
          (strs >>ts "" @ [lb r]
             (!(peekp r ")") ? (blame r "an asm label is a string")
                (pin (ps 'anames) nm lb, >r)))))
   ; a block-scope asm label -> (label rest) | (), adjacent strings joined; any other shape blames
   (plab ts)
    (? (atom? ts || !(asmid? <ts) || !(peekp >ts "(")) ()
       !(strat? >>ts) (blame >ts "an asm label is a string")
       (: (strs l acc) (strat? l ? (strs >l (acc + tkv <l)) [acc l])
          (strs >>ts "" @ [lb r] (!(peekp r ")") ? (blame r "an asm label is a string") [lb >r]))))
   ; `const` in the specifier run; cobj? decides per declarator whether it names the object
   (leadconst? ps ts) (leadkw? ps ts 'const)
   ; arrays are transparent to it, a pointer is not: `const char *p` qualifies the pointee
   (cobj? ty) (? (atom? ty) 1 (<ty = 'arr) (cobj? <>ty) (<ty != 'ptr))
   ; `alias("TARGET")` to the first depth-0 `;` or `{`, with any `weak` in the same run.
   ; -> (TARGET weak?) | ()
   (aliasat? ts)
    (: (go s d tgt wk)
        (atom? s ? (tgt ? [tgt wk])
           (<s @ t
              (? (d < 1 && (tp? t ";" || tp? t "{")) (tgt ? [tgt wk])
                 (tp? t "(") (go >s (d + 1) tgt wk)
                 (tp? t ")") (go >s (d - 1) tgt wk)
                 (idv? t "weak" || idv? t "__weak__") (go >s d tgt 1)
                 (idv? t "alias" || idv? t "__alias__")
                  (>s @ r
                     (!(peekp r "(") ? (go >s d tgt wk)
                        (>r @ r2
                           (strat? r2 ?
                              (go >s d (tkv <r2) wk) (go >s d tgt wk)))))
                 (go >s d tgt wk))))
       (go ts 0 () ()))
   ; an attribute anywhere in the declaration (musl's `weak` follows the storage class).
   ; always_inline admits the name to gen's inline table unbounded, noinline bars it
   (attrany? ts a b)
    (: (go s d) (atom? s ? ()
                   (<s @ t
                      (? (d < 1 && (tp? t ";" || tp? t "{")) ()
                         (tp? t "(") (go >s (d + 1))
                         (tp? t ")") (go >s (d - 1))
                         (idv? t a || idv? t b) 1
                         (go >s d))))
       (go ts 0))
   ; `section("NAME")` to the first depth-0 `;` or `{`. -> NAME | ()
   (secat? ts)
    (: (go s d) (atom? s ? ()
                   (<s @ t
                      (? (d < 1 && (tp? t ";" || tp? t "{")) ()
                         (tp? t "(") (go >s (d + 1))
                         (tp? t ")") (go >s (d - 1))
                         (idv? t "section" || idv? t "__section__")
                          (peekp >s "(" && strat? >>s ?
                             (tkv <>>s)
                             (go >s d))
                         (go >s d))))
       (go ts 0))
   ; `visibility("hidden")` (or internal) to the first depth-0 `;` or `{` -> 1 | ()
   (hidat? ts)
    (: (go s d) (atom? s ? ()
                   (<s @ t
                      (? (d < 1 && (tp? t ";" || tp? t "{")) ()
                         (tp? t "(") (go >s (d + 1))
                         (tp? t ")") (go >s (d - 1))
                         ((idv? t "visibility" || idv? t "__visibility__") && peekp >s "(" && strat? >>s)
                          (elem (tkv <>>s) ["hidden" "internal"] ? 1 (go >s d))
                         (go >s d))))
       (go ts 0))
   ; `patchable_function_entry(N)` or `(N, M)`, to the first depth-0 `;` or `{` -> (N M) | ()
   (pfeat? ts)
    (: (num t) (tkk t = 'num ? (tkv t))
       (go s d) (atom? s ? ()
                   (<s @ t
                      (? (d < 1 && (tp? t ";" || tp? t "{")) ()
                         (tp? t "(") (go >s (d + 1))
                         (tp? t ")") (go >s (d - 1))
                         (0 < d && (idv? t "patchable_function_entry" || idv? t "__patchable_function_entry__") &&
                          peekp >s "(" && two? >>s && charm? (num <>>s))
                          (: n (num <>>s) r >>>s
                             (? (peekp r ")") [n 0]
                                (peekp r "," && two? >r && charm? (num <>r)) [n (num <>r)]
                                (go >s d)))
                         (go >s d))))
       (go ts 0))
   ; `constructor` / `destructor`, each with its priority or (), to the first depth-0 `;` or
   ; `{` -> (('init P) ('fini P) ..)
   (ctorat? ts)
    (: (go s d acc) (atom? s ? acc
                       (<s @ t
                          (? (d < 1 && (tp? t ";" || tp? t "{")) acc
                             (tp? t "(") (go >s (d + 1) acc)
                             (tp? t ")") (go >s (d - 1) acc)
                             (0 < d && (idv? t "constructor" || idv? t "__constructor__" || idv? t "destructor" || idv? t "__destructor__"))
                              (: k (idv? t "constructor" || idv? t "__constructor__" ? 'init 'fini)
                                 p (peekp >s "(" && two? >>s && tkk <>>s = 'num ? (tkv <>>s))
                                 (go >s d ([k p] . acc)))
                             (go >s d acc))))
       (go ts 0 ()))
   ; the attribute groups right after a struct/union/enum body are the type's (gcc): past them
   ; the declaration's own begin
   (tyattr s)
    (: (parn s n) (? (atom? s || n < 1) s
                     (tp? <s "(") (parn >s (n + 1))
                     (tp? <s ")") (parn >s (n - 1))
                     (parn >s n))
       (two? s && (idv? <s "__attribute__" || idv? <s "__attribute") && peekp >s "(" ? (tyattr (parn >>s 1)) s))
   ; one `aligned` ask, the tokens after the word -> (N rest): bare is the target's widest,
   ; a constant expression folds, one that will not fold asks nothing
   (palask ps ts)
    (!(peekp ts "(") ? [(aa32? ps ? 8 16) ts]   ; AAPCS32's 8; i386's SSE asks 16
       (thenw (pexpr ps >ts) ")" @ er
          (atom? er ? [0 ts]
             (cfold (ptm ps) <er @ v [(charm? v ? v 0) <>er]))))
   ; gcc's `aligned(N)` and C11's `_Alignas(N|type)` at one door, to the first depth-0 `;`
   ; or `{`. `aligned` counts only inside parens. -> N | ()
   (alignat? ps ts)
    (: (go s d) (atom? s ? ()
                   (<s @ t
                      (? (d < 1 && (tp? t ";" || tp? t "{")) ()
                         (tp? t "(") (go >s (d + 1))
                         (tp? t ")") (go >s (d - 1))
                         (0 < d && (idv? t "aligned" || idv? t "__aligned__"))
                          (palask ps >s @ a (0 < <a ? <a (go >s d)))
                         ; `_Alignas(T)` is `_Alignof(T)`
                         (idv? t "_Alignas" && peekp >s "(")
                          (two? >>s && tkk <>>s = 'num ? (tkv <>>s)
                             (pctya ps >>s @ tr
                                (two? tr ? (tyask ps <tr) (go >s d))))
                         (go >s d))))
       (go ts 0))
   ; the words the scans above answer to, read in one walk by their bounds: a scan whose
   ; words are absent answers () having looked at nothing else, so ptop runs only the rest
   hdword {"section" 1 "__section__" 1 "alias" 1 "__alias__" 1 "weak" 1 "__weak__" 1
           "visibility" 1 "__visibility__" 1
           "always_inline" 1 "__always_inline__" 1 "noinline" 1 "__noinline__" 1 "used" 1
           "__used__" 1 "gnu_inline" 1 "__gnu_inline__" 1 "aligned" 1 "__aligned__" 1 "_Alignas" 1
           "patchable_function_entry" 1 "__patchable_function_entry__" 1
           "no_stack_protector" 1 "__no_stack_protector__" 1 "stack_protect" 1 "__stack_protect__" 1
           "no_profile_instrument_function" 1 "__no_profile_instrument_function__" 1
           "constructor" 1 "__constructor__" 1 "destructor" 1 "__destructor__" 1
           "signal" 1 "__signal__" 1 "interrupt" 1 "__interrupt__" 1 "preserve_all" 1 "__preserve_all__" 1}
   ; a word counts inside an __attribute__((..)) group (a at the depth it opened, else -1), never
   ; as a parameter's name: `int used` is no attribute. _Alignas is a keyword, counted anywhere
   (hdhits ts)
    (: (go s d a acc) (atom? s ? acc
                         (<s @ t
                            (? (d < 1 && (tp? t ";" || tp? t "{")) acc
                               (tp? t "(") (go >s (d + 1) a acc)
                               (tp? t ")") (go >s (d - 1) (d - 1 <= a ? -1 a) acc)
                               (a < 0 && (idv? t "__attribute__" || idv? t "__attribute")) (go >s d d acc)
                               (tkk t = 'id && peep hdword (tkv t) () && (a >= 0 && a < d || tkv t = "_Alignas"))
                                (go >s d a (tkv t . acc))
                               (go >s d a acc))))
       (go ts 0 -1 ()))
   (hwin hw a b) (elem a hw || elem b hw)

   ; -- the parse state --
   (psnew tgt) (psnew-d tgt 'moon)                ; the default language
   ; a new door, not a wider one: a shifted call would hand back a closure in silence
   (psnew-d tgt dia) ({} @ t
                (pin t 'dia dia,                  ; the dialect: moon | c | c23
                 pin t 'tgt tgt,                  ; the codegen target
                 pin t 'types {},         ; typedef name -> ty
                 pin t 'weaks (),                 ; __attribute__((weak)) function names
                 pin t 'hids (),                  ; visibility("hidden") names: bound in the module
                 pin t 'ainl (),                  ; always_inline function names
                 pin t 'noinl (),                 ; noinline function names
                 pin t 'nopro (),                 ; no_profile_instrument_function names: clang splices only always_inline into them
                 pin t 'isrs {},          ; avr's interrupt handlers: name -> signal | interrupt | keep (preserve_all)
                 pin t 'enums {},         ; enum constant -> value
                 pin t 'etys {},          ; enum constant -> its enum's type, when a value is past int
                 pin t 'declaring {},     ; the names being declared now (C11 6.2.1p7)
                 pin t 'labs {},          ; the function's labels (C11 6.8.1p3)
                 pin t 'xren {},          ; a name a block-scope extern hides a local of -> its alias
                 pin t 'lren {},          ; a __label__ name -> its spelling in the current block
                 pin t 'lrn 0,
                 pin t 'etag {},          ; enum tag -> its lowered type
                 pin t 'ekey {},          ; ..and its key, the tag again for a tag defined twice
                 pin t 'edefs {},         ; enum tag -> its definitions so far
                 pin t 'eanon 0,          ; the untagged enums so far, each its own key
                 pin t 'eitems {},        ; an enum's key -> its enumerators, (name value) in order, for -g
                 pin t 'efwd {},          ; an enum tag named before its definition
                 pin t 'ehint {},         ; enum tag -> the type its definition lays, from a pass before
                 pin t 'stag {},          ; tag -> (fields size align)
                 pin t 'tags {},          ; a block tag's spelling -> its stag key
                 pin t 'utag {},          ; the union tags
                 pin t 'tunion {},        ; ..and the transparent_union ones
                 pin t 'famtag {},        ; ..and the ones ending in a flexible array, `[]` (not gnu `[0]`)
                 pin t 'ldtag {},         ; ..and the ones holding a long double, as ldlay finds them
                 pin t 'sigs {},          ; fn/proto name -> (rettype (paramty..))
                 pin t 'psigs {},         ; ..the first prototype the source gave it, for a redeclaration to answer
                 pin t 'anon 0,                   ; the anonymous-tag counter
                 pin t 'sfns {},          ; top-level `static` fn names
                 pin t 'fdefs {},         ; fn name -> 'hard | 'soft, its definition so far
                 pin t 'gdefs {},         ; file-scope object names laid with an initializer
                 pin t 'c99inl {},        ; fn name -> 'inl while every declaration says plain `inline`
                 pin t 'svars {},         ; top-level `static` globals
                 pin t 'sects {},         ; global name -> its section
                 pin t 'consts {},        ; global name -> 1: a const object with an initializer
                 pin t 'gregs {},         ; a file-scope register variable: nm -> (R ty)
                 pin t 'anames {},        ; a file-scope asm label: nm -> its symbol
                 pin t 'aligns {},        ; global name -> its aligned(N)
                 pin t 'fasks {},         ; tag -> ((member its alignment)..), where a member's is not its type's
                 pin t 'lasks {},         ; local name -> its aligned(N)
                 pin t 'tdask {},         ; typedef name -> the aligned(N) its declarator asks
                 pin t 'pfes {},          ; fn name -> its patchable_function_entry (N M)
                 pin t 'locals {},        ; local/param name -> its declared type
                 pin t 'globals {},       ; file-scope name -> ty
                 pin t 'hoist (),                 ; block-scope `extern` decls, hoisted as ('xdecl ..)
                 pin t 'lqs {},           ; ..-> its mask, where it has one
                 pin t 'gqs {},           ; file-scope name -> its mask, likewise
                ; gcc's builtin va_list: gen bakes the offsets, only size/align/decay ride here
                 pin (t 'stag) "__va_list_tag"
                     (? (tgt = 'avr) '((("__ap" 0 (ptr void))) 2 2)
                        ; xtensa's: the stack as it would be were a2..a7 its first words, their saves, a byte index
                        (tgt = 'xtensa) '((("__va_stk" 0 (ptr int)) ("__va_reg" 4 (ptr int)) ("__va_ndx" 8 int)) 12 4)
                        (psword t = 4) '((("__ap" 0 (ptr void))) 4 4)
                        (tgt = 'rv64) '((("__ap" 0 (ptr void))) 8 8)   ; LP64: one walking pointer, 8-byte slots
                        (tgt = 'a64)
                         '((("__stack" 0 (ptr void)) ("__gr_top" 8 (ptr void)) ("__vr_top" 16 (ptr void))
                            ("__gr_offs" 24 int) ("__vr_offs" 28 int)) 32 8)
                        '((("gp_offset" 0 int) ("fp_offset" 4 int) ("overflow_arg_area" 8 (ptr void))
                           ("reg_save_area" 16 (ptr void))) 24 8)),
                 ; ..an array of one, so it decays; where it is passed by value, AAPCS32's struct or a pointer
                 pin (t 'types) "__builtin_va_list" (pvaby? t @ 0 '(arr (struct "__va_list_tag") 1) 'ptr '(ptr void) _ '(struct "__va_list_tag")),
                 pin (t 'types) "__builtin_ms_va_list" '(ptr char),   ; win64's: the next slot's address
                ; gcc's typedef names for the wide pair
                 pin (t 'types) "__int128_t" 'i128,
                 pin (t 'types) "__uint128_t" 'u128,
                ; the bswap trio types unsigned at its exact width: compare/divide/sizeof read it
                 pin (t 'sigs) "__builtin_bswap16" '(ushort (ushort) ()),
                 pin (t 'sigs) "__builtin_bswap32" (tmint (ptm t) = 2 ? '(ulong (ulong) ()) '(uint (uint) ())),
                 pin (t 'sigs) "__builtin_bswap64" (psll? t ? '(ullong (ullong) ()) '(ulong (ulong) ())),
                ; the popcount trio: an unsigned operand, a plain int result
                 pin (t 'sigs) "__builtin_popcount" '(int (uint) ()),
                 pin (t 'sigs) "__builtin_popcountl" '(int (ulong) ()),
                 pin (t 'sigs) "__builtin_popcountll" '(int (ulong) ()),
                ; clz/ctz likewise, so an __auto_type or a typeof over one types
                 pin (t 'sigs) "__builtin_clz" '(int (uint) ()),
                 pin (t 'sigs) "__builtin_clzl" '(int (ulong) ()),
                 pin (t 'sigs) "__builtin_clzll" '(int (ulong) ()),
                 pin (t 'sigs) "__builtin_ctz" '(int (uint) ()),
                 pin (t 'sigs) "__builtin_ctzl" '(int (ulong) ()),
                 pin (t 'sigs) "__builtin_ctzll" '(int (ulong) ()),
                ; ffs: signed operands, int answer (0 for 0, else the lowest set bit's 1-based index)
                 pin (t 'sigs) "__builtin_ffs" '(int (int) ()),
                 pin (t 'sigs) "__builtin_ffsl" '(int (long) ()),
                 pin (t 'sigs) "__builtin_ffsll" '(int (llong) ()),
                ; C99 _Complex as two-member structs, the tags canon maps onto; i386 aligns a double's at 4
                 pin (t 'stag) "__cplx_double" [[["re" 0 'double] ["im" 8 'double]] 16 (elem tgt '(i386 i386m16) ? 4 8)],
                 pin (t 'stag) "__cplx_float" '((("re" 0 float) ("im" 4 float)) 8 4),
                 pin t 'vlan 0,                   ; the VLA decl-site counter
                 pin t 'alias {},         ; alias("t"): name -> its target
                 t))
   ; does a type begin here?
   (tkbty? ps t)
    (? (atom? t) ()
       (tkk t = 'kw) (elem (tkv t) tyspec || elem (tkv t) '(struct union enum))
       (tkk t = 'id) (? (elem (tkv t) tyofid) 1
                          (tkv t = autoid) 1
                          (peep (ps 'types) (tkv t) 0) 1 ())
       ())

   (tyat? ps ts) (tkbty? ps <(pquals ts))              ; a type begins at ts, past its qualifiers
   (ptyat? ps ts) (peekp ts "(" && tyat? ps >ts)       ; ..inside a `(`: a cast, a type-name operand
   ; -- the type floor (floor.l, shared with gen) takes the word and the tag table from ps --
   (pvaby? ps) (? (aa32? ps || ps 'tgt = 'xtensa) 'struct (elem (ps 'tgt) '(i386 i386m16 rv32 rv64 mips avr)) 'ptr 0)
   (pvap ps e) (pvaby? ps = 0 ? e ['addr e])          ; the list's address, as the va builtins take it
   ; win64's places: a 1, 2, 4 or 8 byte aggregate rides its slot, any other, a long double or an
   ; __int128 a copy's address; h, the slot a large aggregate's answer takes first (msren)
   (msarg) "__msabi_args"
   (msret) "__msabi_ret"
   (msref? ps t) (: b (qbare t) (? (stru? b) !(elem (tsz ps b) '(1 2 4 8)) (elem b '(ldouble f80 i128 u128))))
   (msh ps rt) (stru? (qbare rt) && msref? ps rt ? 1 0)
   ; char is three types (C11 6.2.5p15): 'schar, 'uchar, and plain char -- 'char where the ABI
   ; makes it signed, 'cchar where unsigned. each symbol's sign is its own
   (paapcs? ps) (ps 'tgt = 'a64 || aa32? ps)   ; bit-fields laid by AAPCS
   (pchar ps) (pcharof (ps 'tgt) (ps 'uch))
   (pcharof tgt uch) (uch @ 1 'cchar 0 'char (elem tgt '(a64 rv64 rv32 xtensa t16 t32 t32sp t32a) ? 'cchar 'char))   ; -f[un]signed-char's, else the ABI's
   (tmch tm) (tm 6)                              ; plain char, which the parse's model carries last
   ; a plain double literal, rounded once from its digits to the target's double: binary32 on avr
   (pflo ps v) (tmdbl (ptm ps) = 4 ? (cflo32 v) (cflo v))
   (ptm ps) (peep ps 'tm () @ tm (two? tm ? tm (tmof (ps 'tgt) 'linux)))   ; the target's type model
   (psword ps) (tmptr (ptm ps))
   (psll? ps) (tmwll? (ptm ps))
   (szty ps) (tmsz (ptm ps))                     ; size_t
   (tsz ps ty) (tysz (ptm ps) (ps 'stag) ty)
   (talign ps ty) (tyalign (ptm ps) (psacap ps) (ps 'stag) ty)
   (psacap ps) (? (elem (ps 'tgt) '(i386 i386m16)) 4 (ps 'tgt = 'avr) 1 (psword ps < 8 && ps 'tgt != 'rv32) 8 16)   ; the widest scalar alignment: avr's every type a byte's, rv32's binary128 16

   ; -- parse-time expr typer (for sizeof folding): the undecayed type of an expr, () when
   ; unknown (gen sizes a deferred 'szof then). sizeof of an array is its span.
   (fldty ps sty nm) (peep (ps 'stag) <>sty () @ e     ; the type of member nm off a struct type
                        (atom? e ? ()
                           (assoc nm <e @ f (two? f ? <>>f))))
   (fmof ps sty nm) (!(stru? sty) ? ()                  ; a member's (byte-offset ty) off a struct type
                       (peep (ps 'stag) <>sty () @ e
                          (atom? e ? ()
                             (assoc nm <e @ f (two? f ? [<>f <>>f])))))
   ; &((T*)0)->fld (and a.b chains over it) folds to the member's byte offset, offsetof's idiom;
   ; one not grounded in a null pointer cast stays an address
   (nulloff ps e)
    (: (ground b)                                    ; -> (byte-offset struct-ty) | ()
        (? (atom? b) ()
           (<b = 'deref)
            (<>b @ c
               (two? c && <c = 'cast ?
                   (: ty <>c v (cfold (ptm ps) <>>c)
                      (ptr? ty && charm? v && v = 0 ? [0 <>ty]))
                  ; a constant index off a null-grounded array or pointer: in[1].b
                  (: pv (zbase? c ? (pval c))
                     t (two? pv ? (ptype ps c))
                     (ptr? t || arr? t ? [<pv <>t]))))
           (<b = 'dot)
            (ground <>b @ gr
               (atom? gr ? ()
                  (fmof ps <>gr <>>b @ f
                     (two? f ? [(<gr + <f) <>f]))))
           ())
       ; the pointer under an index grounds at null itself, never at another constant
       (zbase? x)
        (? (atom? x) ()
           (<x = 'cast) (cfold (ptm ps) <>>x @ v (charm? v && v = 0))
           (<x = 'bin) (zbase? <>>x || zbase? <>>>x)
           (<x = 'dot) (two? (ground x))
           ())
       ; a null-grounded pointer value -> (byte-address stride) | (): ((T*)K) and + over it
       (pval x)
        (? (atom? x) ()
           (<x = 'cast && ptr? <>x)
            (: ty <>x
               v (cfold (ptm ps) <>>x)
               (charm? v ? [v (tsz ps <>ty)]))
           (<x = 'bin && <>x = '+)
            (pval <>>x @ pa
               (two? pa ?
                  (cfold (ptm ps) <>>>x @ n (charm? n ? [(<pa + n * <>pa) <>pa]))
                  (pval <>>>x @ pb
                     (atom? pb ? ()
                        (cfold (ptm ps) <>>x @ n (charm? n ? [(<pb + n * <>pb) <>pb]))))))
           ; a null-grounded array member decays to its constant address, element stride
           (<x = 'dot)
            (ground x @ gr
               (atom? gr ? ()
                  (<>gr @ ty
                     (arr? ty ? [<gr (tsz ps <>ty)]))))
           ())
       (? (two? e && <e = 'deref)                  ; &*(ptr-expr): the pointer's own value
           (pval <>e @ pv (two? pv ? <pv))
          !(two? e && <e = 'dot) ()
          (ground <>e @ gr
             (atom? gr ? ()
                (fmof ps <>gr <>>e @ f
                   (two? f ? (<gr + <f)))))))
   (ptrarg ps e) (!(two? e && <e = 'bin) ? ()          ; the ptr/arr operand of a `bin +` (a[i] desugars so)
                    (: a (ptype ps <>>e) b (ptype ps <>>>e)
                       (? (ptr? a || arr? a) a (ptr? b || arr? b) b ())))
   ; a null pointer constant (C11 6.3.2.3p3): an integer constant expression folding to 0,
   ; cast or not (cfold folds through a pointer cast)
   (npc? e) (cfold tm-lp64 e @ v (cint? v && v = 0 ? 1))
   (ptype ps e)
    (atom? e ? ()
       (<e @ k
          (? (k = 'sexpr) <>>>e                            ; a statement expression carries its own
             (k = 'var) (peep (ps 'locals) <>e () @ lt   ; locals shadow; a file-scope name falls through
                           (lt ? lt
                              (peep (ps 'globals) <>e () @ gt
                                 (gt ? gt
                                    ; a bare function name: its 'sigs row as ('fn rty ptys)
                                    (peep (ps 'sigs) <>e () @ sg
                                       (two? sg ? (sg 2 ? ['fn <sg <>sg 'va] ['fn <sg <>sg])))))))
             (k = 'dot) (ptype ps <>e @ bt (stru? bt ? (fldty ps bt <>>e)))
             (k = 'deref) (ptype ps <>e @ it
                             (? (ptr? it) <>it (arr? it) <>it
                                (fn? it) it                       ; *f of a function is f, decayed and back
                                (ptrarg ps <>e @ pt (? (ptr? pt) <>pt (arr? pt) <>pt ()))))
             (k = 'cast) <>e
             (k = 'clit) <>e
             ; &x only when x's type is known, so a wrong stride never folds
             (k = 'addr) (ptype ps <>e @ it (it ? (pmk it 0 (accq ps <>e))))
             (k = 'laddr) '(ptr void)
             ; a call through a named function: its 'sigs return type
             (k = 'call) (: sg (two? <>e && <<>e = 'var ? (peep (ps 'sigs) <><>e ()))
                            (? (two? sg) <sg
                               (<>e = ['var "__builtin_expect"]) 'long   ; gcc's: long, its args left as written
                               (elem <>e '((var "__builtin_inf") (var "__builtin_nan"))) 'double
                               (<>e = ['var "__builtin_nanf"]) 'float
                               ; else through the callee's own type: a function, or a pointer to one
                               (ptype ps <>e @ ft
                                  (? (two? ft && <ft = 'fn) <>ft
                                     (two? ft && <ft = 'ptr && two? <>ft && <<>ft = 'fn) <><>ft
                                     ()))))
             (k = 'str) ['arr (pchar ps) (#<>e + 1)]     ; a literal is its array: sizeof("ab") is 3
             ; sizeof('T') is sizeof(int); a plain decimal past int32 is a long
             (k = 'num) (-2147483648 <= <>e && <>e <= 2147483647 ? 'int 'long)
             (k = 'bcp) 'int
             (k = 'flo) 'double
             (k = 'flof) 'float
             (k = 'flol) 'ldouble
             ; arithmetic: ptr - ptr is ptrdiff_t, ptr +- int the decayed pointer, both
             ; arithmetic their puac, so sizeof(c + x) folds to 4. unknown defers to gen
             (k = 'bin && elem <>e '(+ - * / % & ^ |))
              (: a (ptype ps <>>e) b (ptype ps <>>>e)
                 (? ((ptr? a || arr? a) && (ptr? b || arr? b)) (<>e = '- ? 'long)
                    (ptr? a || arr? a) (elem <>e '(+ -) ? (edecay ps <>>e a))
                    (ptr? b || arr? b) (<>e = '+ ? (edecay ps <>>>e b))
                    (parith? a && parith? b) (puac (ptm ps) a b)
                    (elem <>e '(+ - * /) && (cplxty? a || cplxty? b) && a && b) (cxuac ps a b)
                    ()))
             ; a shift is the promoted left operand alone (C11 6.5.7)
             (k = 'bin && elem <>e '(shl shr))
              (ptype ps <>>e @ a (parith? a ? (pprom (ptm ps) a)))
             (k = 'un && elem <>e '(neg bnot))
              (ptype ps <>>e @ a (? (parith? a) (pprom (ptm ps) a) (cplxty? a && <>e = 'neg) a))
             ; ?: arms meet by puac (6.5.15); one non-arithmetic type rides through
             (k = 'cond)
              (: a (tdecay (ptype ps <>>e)) b (tdecay (ptype ps <>>>e))   ; an array arm decays
                 (? (parith? a && parith? b) (puac (ptm ps) a b)
                    (two? a && alstrip a = alstrip b) a
                    ; 6.5.15p6: beside a null pointer constant, the other's type. a cast is
                    ; one only when its operand folds, which the kernel's __is_constexpr reads
                    (npc? <>>e && ptr? b) b
                    (npc? <>>>e && ptr? a) a
                    ; two pointers meet with both pointees' masks: to compatible types, or one to void
                    (!(ptr? a && ptr? b)) ()
                    (tbare a = tbare b) (pmk <>a 0 (ptq a | ptq b))
                    (fn? <>a && fn? <>b && (fnold? <>a || fnold? <>b)) (ptrjoin a b)
                    (<>a = 'void || <>b = 'void) (pmk 'void 0 (ptq a | ptq b))
                    ()))
             ; a truth value is an int (C11 6.5.3.3, 6.5.8, 6.5.13), whatever the operand
             (k = 'un && <>e = 'not) 'int
             (k = 'bin && elem <>e '(eq ne lt le gt ge)) 'int
             (elem k '(land lor)) 'int
             ; an assignment or increment answers the lvalue's type, a comma its right side
             (elem k '(asn post)) (ptype ps <>e)
             (elem k '(rmw comma)) (ptype ps <>>e)
             ())))

   ; -- declarators. a function pointer is ('ptr ('fn ret ptys)): ptys classifies its
   ; arguments by the prototype, the only thing that tells a float from its widened double.
   (skipbal s d) (? (d < 1) s
                    (atom? s) ()
                    (peekp s "(") (skipbal >s (d + 1))
                    (peekp s ")") (skipbal >s (d - 1))
                    (skipbal >s d))
   ; a run of [const-expr] / [] suffixes -> (dims rest) | (). only the outer dim may be []
   ; (0); a parameter's [static n] drops its quals. a dim that will not fold is a VLA dim,
   ; ('vdim expr): a local allocates, a pointee scales, sizeof multiplies, else varr refuses.
   (adims ps ts2 acc) (!(peekp ts2 "[") ? [(rev acc) ts2]
                         (pquals >ts2 @ t2
                            (? (peekp t2 "]") (adims ps >t2 (0 . acc))
                               ; `[*]`: a prototype's unspecified VLA bound (C11 6.7.6.2p4)
                               (peekp t2 "*" && peekp >t2 "]") (adims ps >>t2 (0 . acc))
                               (thenw (pexpr ps t2) "]" @ er
                                  (atom? er ? ()
                                     (cfold (ptm ps) <er @ dv
                                        (charm? dv ? (adims ps <>er (dv . acc))
                                           (adims ps <>er (['vdim <er] . acc)))))))))
   ; fold dims (outer..inner) into a nested arr: [3][4] of T -> (arr (arr T 4) 3);
   ; a 'vdim dim lays ('varr elt expr) instead
   (mkarr ety dims) (? (atom? dims) ety
                       (qd? ety) (qarr ety (t \ mkarr t dims))
                       (<dims @ d
                          (two? d && <d = 'vdim ? ['varr (mkarr ety >dims) <>d]
                             ['arr (mkarr ety >dims) d])))
   (varr? ('varr . _)) 1
   (vmod? ty) (varr? ty ? 1 ((ptr? ty || arr? ty) && vmod? <>ty))   ; a VLA anywhere in the derivation
   ; the (params)/[dims] suffixes on a direct declarator -> ((name w dat bare) rest). w maps
   ; the eventual pointee to the declared type, so the type grows inside-out; dat is the
   ; name's own (params), which a fn def binds; bare: still a (paren-wrapped) name.
   ; a function type off pparams' answer: the parameter types, names dropped, and 'va for a `...`
   ; an _Atomic struct crosses a call no one way (clang's in memory, gcc's as the plain struct), so a function
   ; returning one keeps its mask here for illty? to refuse
   (atstr? ty) (qof ty & 8 > 0 && stru? (qbare ty))
   (rett ty) (atstr? ty ? ty (qbare ty))
   (atcross _) (clblame "an _Atomic struct or union as a parameter or a return is not carried out")
   (fnof t rp) (: ts (map caup <rp) (rp 2 ? ['fn t ts 'va] ['fn t ts]))
   (psufs ps ts name w dat bare)
    (? (peekp ts "(")
        (: rp (pparams ps >ts ())
           (atom? rp ? () (psufs ps <>rp name (t \ w (fnof (rett t) rp)) (bare ? rp dat) ())))
       (peekp ts "[")
        (adims ps ts () @ ar
           (atom? ar ? () (psufs ps <>ar name (t \ w (mkarr t <ar)) dat ())))
       [[name w dat bare] ts])
   ; direct declarator, recursive: name | ( *.. dtor ), then suffixes, so `void (*(*x)(a))(b)`.
   ; the head may be empty (abstract `(*)(params)`). -> ((name w dat bare) rest) | ()
   (pdirect ps ts)
    (: ; the stars and the run after each, the run before the first dropped: (masks rest)
       (nstars s ms) (pquals s @ s2 (peekp s2 "*" ? (nstars >s2 (qrun s . ms)) [>(rev (qrun s . ms)) s2]))
       (ptrk ms t) (atom? ms ? t (ptrk >ms (qw <ms (pto t))))
       (? (idat? ts) (psufs ps >ts (tkv <ts) (t \ t) () 1)
          !(peekp ts "(") (psufs ps ts () (t \ t) () ())
          ; a `(` with a type inside, or none, opens a parameter list (C11 6.7.7): `int f(int (int), int ())`
          (tyat? ps >ts || peekp >ts ")") (psufs ps ts () (t \ t) () ())
          (: sr (nstars >ts ())
             k <sr t2 <>sr
             dr (pdirect ps t2)
             (atom? dr ? ()
                (: e <dr
                   r (want <>dr ")")
                   (atom? r ? ()
                      (psufs ps r <e (t \ <>e (ptrk k t)) <>>e (<>>>e && atom? k))))))))
   ; a leading `*..` run (quals interleaved) over ty -> (ty rest)
   (pstars ts ty) (pquals ts @ s (qw (qrun ts) ty @ t (peekp s "*" ? (pstars >s (pto t)) [t s])))
   ; C11 6.7.6.3p1: no function returns a function or an array, no array holds functions
   (illty? t) (two? t && (? (<t = 'fn) (two? <>t && elem <<>t '(fn arr varr qual) || illty? <>t)
                            (elem <t '(arr varr)) (two? <>t && <<>t = 'fn || illty? <>t)
                            (<t = 'ptr) (illty? <>t)
                            (qd? t) (illty? <>>t)
                            ()))
   (atfn? t) (two? t && (? (<t = 'fn) (qd? <>t || atfn? <>t) (elem <t '(arr varr ptr)) (atfn? <>t) (qd? t) (atfn? <>>t) ()))
   (illblame t) (atfn? t ? (atcross 0) (clblame "a function returning a function or an array, or an array of functions"))
   ; ms_abi anywhere in a declarator marks the first function its type reaches: ('fn ret params 'ms), 'msva past a `...`.
   ; x64's alone: gcc lets it go by elsewhere
   (pms? ps) (peep ps 'tgt 'x64 = 'x64)
   (pdtor ps ts base) (pdtor0 ps ts base @ dr (two? dr && pms? ps && msin? ts <>dr ? [(msent <dr) <>dr] dr))
   ; ..with a typedef's ask a on each pointer to the run's own type, so a deref keeps it
   (pdtora ps ts base a) (pdtor ps ts base @ dr (two? dr && 0 < a ? [([<<dr (pask <><dr base a)] + >><dr) <>dr] dr))
   (pask ty base a)
    (: t (qbare ty) own (qbare <>t = qbare base)
       (qw (qof ty) (? (ptr? t) (pmk (own ? <>t (pask <>t base a)) (own ? a (2 < #t ? t 2 0)) (ptq t))
                       (arr? t) ['arr (pask <>t base a) <>>t]
                       t)))
   (msin? a b) (? (atom? a || a = b) () (tkk <a = 'id && elem (tkv <a) '("ms_abi" "__ms_abi__")) 1 (msin? >a b))
   (msty t) (? (fn? t) [<t <>t (2 < #t ? (t 2)) (3 < #t && elem (t 3) '(va msva) ? 'msva 'ms)]
               (two? t && elem <t '(ptr arr varr qual)) (qd? t ? ['qual <>t (msty <>>t)] (<t . (msty <>t . >>t)))
               t)
   (msent e) (<e . (msty <>e . >>e))
   (pdtor0 ps ts base)                              ; -> ((name ty) rest) | ()
    (: (stars ts2 ty)
        (pquals ts2 @ s
           (qw (qrun ts2) ty @ t (peekp s "*" ? (stars >s (pto t)) [t s])))
       sr (stars ts base)
       ty <sr ts2 (pquals <>sr)           ; attrs may sit before the name
       (? (peekp ts2 "(")                            ; a parenthesized declarator: pdirect recurses;
           ; dat (the name's own params) rides out third when it is a fn
           (pdirect ps ts2 @ dr
              (atom? dr ? ()
                 (: e <dr ty2 (<>e ty) dat <>>e
                    (illty? ty2 ? (illblame ty2) [(two? dat ? [<e ty2 dat] [<e ty2]) <>dr]))))
          !(idat? ts2)           ; an abstract declarator
           (? (peekp ts2 "[")                          ; `struct timespec const[2]`
               (adims ps ts2 () @ dr                 ; pparams decays it to a pointer
                  (atom? dr ? () [[() (mkarr ty <dr)] <>dr]))
              ; ":" is _Generic's association (pmembers takes a bitfield's first)
              (peekp ts2 ")" || peekp ts2 "," || peekp ts2 ":") [[() ty] ts2]
              ())
          (: name (tkv <ts2)
             ts3 >ts2
             (? (peekp ts3 "(")                       ; name(params): ('fn ty pts), as psufs lays a prototype's
                 ; an identifier list is a definition's alone; a name no type holds opening
                 ; the list is gcc's unknown type name, said where the reading stopped
                 (: p >ts3
                    rp (? !(krhead? ps p) (pparams ps p ())
                          (two? (kids p ())) (clblame "parameter names without types in a declaration of '\(name)'")
                          (clblame "unknown type name '\(tkv <p)'"))
                    (atom? rp ? ()
                       (skipbal p 1 @ t2
                          (? !(two? t2) () (illty? ['fn (rett ty)]) (illblame ['fn (rett ty)])
                             [[name (two? <rp ? (fnof (rett ty) rp) ['fn (rett ty)])] t2]))))
                !(peekp ts3 "[") [[name ty] ts3]
                (adims ps ts3 () @ dr
                   (atom? dr ? ()
                      [[name (mkarr ty <dr)] <>dr]))))))

   ; -- base types: scalars, struct/union (bodies register into ps 'stag), enum, typedef names --
   ; ": const-expr" bitfield width (ts AT the ":") -> (width rest) | ()
   (pbits ps ts) (!(peekp ts ":") ? ()
                    (pasn ps >ts @ er
                       (atom? er ? ()
                          (cfold (ptm ps) <er @ cv (charm? cv ? [cv <>er])))))
   ; _BitInt's "( const-expr )", ts after the keyword -> (width rest) | ()
   (pbitw ps ts) (want ts "(" @ r1
                    (atom? r1 ? ()
                       (thenw (pasn ps r1) ")" @ er
                          (atom? er ? ()
                             (cfold (ptm ps) <er @ cv (charm? cv ? [cv <>er]))))))
   ; the widest _BitInt a target lays: 128 where an __int128 holds it, 64 where none does, 0
   ; where clang has none
   (bimax tgt) (? (elem tgt '(avr xtensa)) 0 (elem tgt '(i386 i386m16 rv32 mips t16)) 64 128)
   ; a run with _BitInt(n): ('bint n 's|'u), its one other specifier signed or unsigned
   (pbint ps specs)
    (: w (foldl (\ a s (two? s ? <>s a)) () specs)
       u (elem 'unsigned specs)
       mx (bimax (ps 'tgt))
       _ (pin ps 'biany 1)
       (? (w = ()) (clblame "_BitInt wants a constant width in parentheses")
          (any (s \ !(two? s) && !(elem s '(signed unsigned))) specs) (clblame "_BitInt with another type specifier")
          (mx = 0) (clblame "_BitInt is not supported on \(ps 'tgt)")
          (u && w < 1) (clblame "unsigned _BitInt must have a bit size of at least 1")
          (!u && w < 2) (clblame "signed _BitInt must have a bit size of at least 2")
          (w > mx) (clblame "_BitInt of bit sizes greater than \(mx) not supported on \(ps 'tgt)")
          ; past 64 bits clang's alignment rides along: a64's 16, the rest 8
          (w > 64) ['bint w (u ? 'u 's) (ps 'tgt = 'a64 ? 16 8)]
          ['bint w (u ? 'u 's)]))
   ; the extensions ride the `moon` dialect, the default; `-std=c` fences them
   (moon? ps) (peep ps 'dia 'moon = 'moon)
   ; a label: an identifier then `:`
   (plabel? ts) (<ts @ t
                   (? (atom? ts) 0
                      (tkk t != 'id) 0
                      (peekp >ts ":")))
   (pmembers ps ts acc)                             ; member pairs ((name ty)..); () name = anonymous splice; (name ty width) = a bitfield
    (? (atom? ts) ()
       (peekp ts "}") [(rev acc) >ts]
       ; a bare `;` declares nothing; gcc takes one (C23 spells it)
       (peekp ts ";") (pmembers ps >ts acc)
       (two? ts && idv? <ts "__extension__") (pmembers ps >ts acc)
       ; a static_assert is a struct-declaration declaring no member (C11 6.7.2.1)
       (sassert? ts)
        (pstatic ps ts @ r
           (two? r ? (pmembers ps <>r acc)))
       ; a struct label `name:` (moon dialect only): a virtual member naming an offset, no
       ; space. a type name is not one: `s32:32` is an anonymous bitfield
       (moon? ps && plabel? ts && !(tkbty? ps <ts))
        (tkv <ts @ nm
           (two? (want >ts ":") ? (pmembers ps >>ts ([nm 'label] . acc))))
       (thrat? ps ts) (clblame "'_Thread_local' on a member")
       (pbty ps ts @ br
          (atom? br ? ()
             (: bty <br ts2 <>br
                (peekp ts2 ";" ?                   ; an anonymous struct/union member
                   (stru? (qbare bty) ? (pmembers ps >ts2 ([() bty] . acc)))
                   (: sa (specasks ps ts)   ; an ask among the specifiers, every declarator's
                      ; (name ty () ask td): td stands in for ty's own alignment, a typedef's;
                      ; (name ty W ask td 1) a packed member, W its width or ()
                      (asked m a p)
                       (: n (max <sa a)
                          td (0 < <>sa && tdbase? <>m bty ? <>sa 0)
                          (? ((sa 2) | p) (m + [() n td 1]) (0 < td) (m + [() n td]) (0 < n) (m + [() n]) m))
                      (pkbf m w p) ((sa 2) | p ? (m + [w 0 0 1]) (m + [w]))
                      (dfin mem2 toks acc2)          ; after a declarator (+ optional bitfield): , or ;
                       (peekp toks "," ? (dts >toks (mem2 . acc2))
                          (want toks ";" @ rest
                             (two? rest ? [(mem2 . acc2) rest])))
                      (dts ts3 acc2)                 ; dtor [: width] (, dtor [: width])* ;
                       ; an anonymous bitfield is a declarator of the list: `u32 : 31, invalid : 1;`
                       (peekp ts3 ":" ?
                          (pbits ps ts3 @ bw
                             (atom? bw ? () (dfin (pkbf [() bty] <bw (<(pattpk ps <>bw))) (pattr <>bw) acc2)))
                       (pdtora ps ts3 bty <>sa @ dr
                          (? (atom? dr) ()
                             (peekp <>dr ":")        ; a bitfield: append the width
                              (pbits ps <>dr @ bw
                                 (atom? bw ? () (dfin (pkbf <dr <bw (<(pattpk ps <>bw))) (pattr <>bw) acc2)))
                             ; gcc's variably modified member is not carried out, as clang has it
                             (vmod? (qbare <>(<dr))) (clblame "a variably modified member '\(<<dr)' in a struct")
                             ; a trailing __attribute__((..)): its own ask
                             (pattpk ps <>dr @ pa (famck <dr ts3 <>dr, dfin (asked <dr (pa 2) <pa) (pattr <>dr) acc2)))))
                      ; a count-0 array member spelled `[]` is flexible, its struct's finish pins it
                      (famck m ts rest)
                       (qbare <>m @ ty (arr? ty && <>>ty = 0 && emptyb? ts (#ts - #rest) ? (pin ps 'famseen 1)))
                      (emptyb? ts n) (0 < n && (peekp ts "[" && peekp >ts "]" || emptyb? >ts (n - 1)))
                      r (dts ts2 ())
                      ; <r and acc are both reversed (pmembers revs at "}"): prepend as is
                      (two? r ? (pmembers ps <>r (<r + acc)))))))))
   ; layout: a union flattens every offset to 0. a bitfield sits at the bit cursor, bumped to
   ; the next declared-type unit only to avoid straddling (SysV/gcc)
   (bfmem? m) (two? >>m && charm? (m 2))            ; a member carrying a width: (name ty width); (name ty () N [td]) asks N
   ; a struct body's __attribute__((..)) run, before the tag or after the body
   ; -> (packed rest aligned): `packed` inside, and the widest `aligned` ask (0 for none)
   (pattpk ps ts)
    (!(two? ts && idv? <ts "__attribute__") ? [0 ts 0]
       (>ts @ r
          (!(peekp r "(") ? [0 ts 0]
             (: (scan s d pk al)
                 (? (atom? s || d < 1) [pk s al]
                    (peekp s "(") (scan >s (d + 1) pk al)
                    (peekp s ")") (scan >s (d - 1) pk al)
                    (tkk <s = 'id && elem (tkv <s) '("packed" "__packed__")) (scan >s d 1 al)
                    (tkk <s = 'id && elem (tkv <s) '("aligned" "__aligned__"))
                     (palask ps >s @ a (scan <>a d pk (max al <a)))
                    (scan >s d pk al))
                r2 (scan >r 1 0 0)
                nx (pattpk ps <>r2)
                [(<r2 | <nx) <>nx (max (r2 2) (nx 2))]))))
   ; an aligned ask raises a laid struct's alignment, and its size rounds up to it
   (alask lay a) (a > lay 2 ? [<lay (a * ((lay 1 + a - 1) // a)) a] lay)
   ; a member type with no size yet (C11 6.7.2.1p3): a struct not laid out, or an array of one
   (incty? ps ty) (? (arr? ty) (incty? ps <>ty) (stru? ty) (atom? (peep (ps 'stag) <>ty 0)) ())
   ; a member's alignment: an ask outranks packed, as gcc has it
   (memal ps m pk)
    (: own (two? (drop 4 m) && 0 < m 4 ? (m 4) (talign ps (qbare <>m)))
       (max (pk || mpk? m ? 1 (packcap ps own)) (two? >>>m ? (m 3) 0)))
   ; a member packed on its own: (name ty W ask td 1)
   (mpk? m) (two? (drop 5 m) && m 5 = 1)
   ; #pragma pack's cap on a member's alignment
   (packcap ps x) (peep ps 'pack 0 @ cap (0 < cap && cap < x ? cap x))
   ; the members whose alignment is not their type's, __alignof__'s; an anonymous one's come with it
   (memasks ps ms pk)
    (catmap (m \ (qbare <>m @ t
                    (? (t = 'label || bfmem? m) ()
                       !<m (stru? t ? (peep (ps 'fasks) <>t ()))
                       (: a (memal ps m pk) (a != talign ps t ? [[<m a]]))))) ms)
   (playout ps ms uni pk)                           ; -> (fields size align); pk: packed, every member aligns 1
    (: cap (peep ps 'pack 0)
       (capa x) (packcap ps x)
       (go l bit mx acc)
        (atom? l ?
           (: a2 (mx < 1 ? 1 mx)
              [(rev acc) (aup (>> (bit + 7) 3) a2) a2])
           ; a laid record is (name offset ty), its mask a fourth slot when it has one
           (: m <l name <m ty (qbare <>m) mq (qof <>m) qt (0 < mq ? [mq])
              (? (ty = 'label)
                 ; a zero-length char array, so `s.hdr` decays and stays an lvalue. it aligns
                 ; as the next member, or at the end as the struct, so it then equals sizeof
                 (: (nxt r) (atom? r ? () (<>(<r) @ t2 (t2 = 'label ? (nxt >r) t2)))
                    nt (nxt >l)
                    la (? pk 1 nt (capa (talign ps nt)) (mx < 1 ? 1 mx))
                    at (uni ? 0 (aup bit (la * 8) >> 3))   ; a union flattens every offset
                    (go >l bit mx ([name at ['arr 'char 0]] . acc)))
                 (bfmem? m)                          ; a bitfield member: (name ty width)
                 (: w <>>m
                    usz (tsz ps ty) ubits (usz * 8) a (talign ps ty) bpk (pk || mpk? m)
                    _ (w > ubits && pin ps 'widebf 1)             ; wider than its type: C's constraint
                    ; the struct's alignment: an unnamed field asks none but under AAPCS, and #pragma pack outranks packed
                    nmx (max mx (? !(name || paapcs? ps) 1  (0 < cap) (capa a)  bpk 1  a))
                    ; packed or under any #pragma pack: the bits run on from the cursor; the unit is the n bytes they touch
                    run (bpk || 0 < cap)
                    pn (((& bit 7) + w + 7) >> 3)
                    ; `:0` aligns the cursor off a union; AAPCS also raises the struct's alignment
                    za (paapcs? ps && mx < a ? a mx)
                    (? (w = 0) (go >l (uni ? bit (aup bit (a * 8))) za acc)
                       (uni && run) (: fld (name ? ([name 0 ['bitfield ty (pbfo ps (((w + 7) >> 3) * 8) 0 w) w ((w + 7) >> 3)]] + qt))
                                      (go >l (bit < w ? w bit) nmx (name ? (fld . acc) acc)))
                       uni (: fld (name ? ([name 0 ['bitfield ty (pbfo ps ubits 0 w) w]] + qt))
                              (go >l (bit < w ? w bit) nmx (name ? (fld . acc) acc)))
                       run (: fld (name ? ([name (bit >> 3) ['bitfield ty (pbfo ps (pn * 8) (& bit 7) w) w pn]] + qt))
                             (go >l (bit + w) nmx (name ? (fld . acc) acc)))
                       (: bit2 ((& bit (ubits - 1)) + w > ubits ? (aup bit ubits) bit)   ; bump to avoid straddling the unit
                          uoff (& (bit2 >> 3) (0 - usz))              ; the aligned unit holding the bits
                          bitoff (bit2 - uoff * 8)
                          fld (name ? ([name uoff ['bitfield ty (pbfo ps ubits bitoff w) w]] + qt))   ; anonymous -> reserve bits, no field
                          (go >l (bit2 + w) nmx (name ? (fld . acc) acc)))))
                 !name                               ; the anonymous struct/union splice
                 (: inner (peep (ps 'stag) <>ty 0)
                    ia (pk ? 1 (capa <>>inner))
                    isz <>inner
                    sbit (uni ? 0 (aup bit (ia * 8)))
                    at (sbit >> 3)
                    (spl fs acc2) (atom? fs ? acc2
                                     (<fs @ f
                                        (spl >fs ((<f . (at + <>f) . >>f) . acc2))))
                    nmx (mx < ia ? ia mx)
                    nbit (uni ? (bit < isz * 8 ? (isz * 8) bit) (sbit + isz * 8))
                    (go >l nbit nmx (spl <inner acc)))
                 (incty? ps ty) (: _ (peep ps 'incmem () || pin ps 'incmem name)
                                   (go >l bit mx acc))
                 (: a (memal ps m pk)
                    sz (tsz ps ty)
                    abit (uni ? 0 (aup bit (a * 8)))
                    at (abit >> 3)
                    nmx (mx < a ? a mx)
                    nbit (uni ? (bit < sz * 8 ? (sz * 8) bit) (abit + sz * 8))
                    (go >l nbit nmx (([name at ty] + qt) . acc))))))
       (go ms 0 0 ()))
   ; a bitfield's shift in its unit of ub bits: big-endian mips counts the cursor from the top
   (pbfo ps ub o w) (ps 'tgt = 'mips ? (ub - o - w) o)
   ; a name laid twice, an anonymous member's among its parent's (C11 6.7.2.1p13)
   (dupnm fs seen) (atom? fs ? () (<<fs @ n (seen n ? n (pin seen n 1, dupnm >fs seen))))
   (panon ps) (peep ps 'anon 0 @ k (pin ps 'anon (k + 1), ".anon\(k)"))
   ; a block's tag (C11 6.7.2.3) cannot be scoped like an enum constant: gen lays by the key
   ; long after the brace. so a key is minted, `.`-led so clay calls the block inexpressible.
   ; spin: a scoped binding into tbl, the old value a shadow entry in ps 'scopacc
   (spin ps tbl nm v)
    (peep (ps tbl) nm 'none @ old
       (pin ps 'scopacc ([tbl nm old] . peep ps 'scopacc ()),
        pin (ps tbl) nm v))
   (ptagkey ps nm)
    (peep ps 'blkd 0 < 1 ? nm
       (: k (peep ps 'anon 0)
          _ (pin ps 'anon (k + 1))
          key ".\(nm).\(k)"
          (spin ps 'tags nm key,
           key)))
   ; ..and a bare `struct T` reads the innermost block tag, else the bare name -- never a
   ; fresh incomplete tag as C says: accepts more, never less
   (tagref ps nm) (peep (ps 'tags) nm nm)
   ; ps 'lmode: a leading attribute run's mode, taken by the first base type after it
   (pbty ps ts0)
    (pbtyq ps ts0 @ r (two? r && qof <r & 8 > 0 ? (atno ps (qbare <r) @ no (no ? (clblame no) (atal ps <r . >r))) r))
   ; an atomic struct aligns to its size, one of no power of two padded up to the next, as clang has it
   (atal ps t)
    (: b (qbare t) p (atsz ps b)
       (stru? b ? (qw (qof t) (['struct <>b (max p (talign ps b))] + (p = tsz ps (atbare b) ? () [p]))) t))
   (atsz ps b) (: n (tsz ps (atbare b)) (up p) (p < n ? (up (2 * p)) p) (stru? b && 0 < n && n <= 16 ? (up 1) n))
   ; why an object of type t is never atomic here | (): a scalar or a struct a load or a store moves whole
   (atno ps t)
    (: b (ebase t)
       (? (arr? b || fn? b || b = 'void) "_Atomic on \(arr? b ? "an array" (fn? b ? "a function" "void"))"
          (bint? b || cplxty? b || vecty? b) "_Atomic on a \(bint? b ? "_BitInt" (cplxty? b ? "complex type" "vector")) is not carried out"
          (incty? ps b) "_Atomic on an incomplete struct or union"
          (: n (atsz ps b) (!(ptr? b) && !(elem n '(1 2 4 8) && n <= max 4 (tmlong (ptm ps)))))
           "\(ps 'tgt): no \(show (atsz ps b))-byte _Atomic object"
          ()))
   (pbtyq ps ts0)
    (peep ps 'lmode () @ lm
     (lm != () ? (pin ps 'lmode ()) 0,
      pbty0 ps ts0 @ r0
       (atom? r0 ? r0
          ; the qualifiers around the specifiers wrap what they name: ahead of them, and a plain
          ; run after (`char const a, b`), which every declarator shares
          (qtail <>r0 @ [m2 rest] [(qw (qrun ts0 | m2) <r0) rest]) @ r
          (modeat ps ts0 @ m0 (m0 = () ? lm m0) @ m
             (? (m = ()) r
                (m = 'many) (clblame "__attribute__((mode)) or ((vector_size)) on a declaration of several declarators is not carried out")
                (m = 'deriv) (clblame "__attribute__((mode)) or ((vector_size)) on a pointer, array or function declarator is not carried out")
                ((two? m ? (pvec ps <>m (ebase (qbare <r))) (modety ps m (ebase (qbare <r)))) @ ty (string? ty ? (clblame ty) (qw (qof <r) ty . >r))))))))
   (pbty0 ps ts0)
    (pquals ts0 @ ts
     (atom? ts ? ()
       (<ts @ t
          (? (tkk t = 'kw && elem (tkv t) tyspec)         ; a run of type specifiers -> one canonical type
              (: (grab l acc m) (two? l && tkk <l = 'kw && elem (tkv <l) tyspec ?
                                   (tkv <l = '_BitInt ? (pbitw ps >l @ bw (two? bw ? (grab <>bw (['bitint <bw] . acc) m) [(rev ('bitbad . acc)) >l m]))
                                      (grab >l (tkv <l . acc) m))
                                   ; a qualifier inside the run (`unsigned const char`) is its mask
                                   (pquals l @ l2
                                      (two? l2 && tkk <l2 = 'kw && elem (tkv <l2) tyspec ?
                                         (grab l2 acc (m | qrun l))
                                         [(rev acc) l m])))
                 r (grab ts () 0)
                 (canon ps <r @ () () ty [(qw (r 2) ty) <>r]))   ; () a refusal clblame named
             (tkw? t 'struct || tkw? t 'union)
              (: uni (tkw? t 'union)
                 ; an attribute run may precede the tag; unread, it would be the tag name
                 pb (pattpk ps >ts)
                 ts2 <>pb
                 tag (idat? ts2 ? (tkv <ts2))
                 ts3 (tag ? >ts2 ts2)
                 (peekp ts3 "{" ?
                    ; the key binds before the body: `struct T { struct T *n; }` means itself
                    (: tag2 (tag ? (ptagkey ps tag) (panon ps))
                       mr (pmembers ps >ts3 ())
                       (atom? mr ? ()
                          (: pa (pattpk ps <>mr)       ; a trailing packed lays align-1
                             lay (alask (playout ps <mr uni (<pb | <pa)) (max (pb 2) (pa 2)))
                             tu (uni && attrany? <>mr "transparent_union" "__transparent_union__")
                             dm (dupnm <lay {})
                             (? (peep ps 'widebf ()) (pin ps 'widebf (), clblame "the width of a bit-field exceeds its type")
                                (peep ps 'incmem ()) (ps 'incmem @ n (pin ps 'incmem (), clblame "field '\(n)' has incomplete type"))
                                (tu && !(tuok? ps lay)) (clblame "a transparent union wants members of one word-sized scalar type")
                                dm (clblame "duplicate member '\(dm)'")
                             (pin (ps 'stag) tag2 lay,
                              pin (ps 'fasks) tag2 (memasks ps <mr (<pb | <pa)),
                              pin ps 'tagdef 1,
                              uni ? (pin (ps 'utag) tag2 1) 0,
                              tu ? (pin (ps 'tunion) tag2 1) 0,
                              ps 'famseen ? (pin (ps 'famtag) tag2 1, pin ps 'famseen ()) 0,
                              [['struct tag2] <>pa])))))
                    (tag ? [['struct (tagref ps tag)] ts3])))
             (tkw? t 'enum)
              ; unsigned when no enumerator is negative (gcc), seen in a bit-field: `enum c
              ; code : 8` holding 148 loads 148. an attribute run may precede the tag
              (: hp (pattpk ps >ts) lpk <hp
                 ts2 <>hp
                 tag (idat? ts2 ? (tkv <ts2))
                 ts3 (tag ? >ts2 ts2)
                 ; an enum tag scopes by restoring, not renaming: the type is a plain integer.
                 ; AAPCS32 or a packed enum takes the smallest type holding every enumerator,
                 ; others int; past 32 bits both widen
                 (ety pos lo hi pk m)
                  (: tm (ptm ps)
                     (ll x b) (psll? ps && !(sfits x (tmlong tm)) && !(b && 0 <= x && x < 2 ** (8 * tmlong tm)))
                     wide (? (pos && (2 ** (8 * tmint tm)) <= hi) (ll hi 1 ? 'ullong 'ulong)
                             (!pos && !(sfits hi (tmint tm) && sfits lo (tmint tm))) (ll hi 0 || ll lo 0 ? 'llong 'long) ())
                     narrow (? pos (? (hi <= 255) 'uchar (hi <= 65535) 'ushort 'uint)
                               (-128 <= lo && hi <= 127) 'char
                               (-32768 <= lo && hi <= 32767) 'short
                               'int)
                     ty0 (? wide wide
                            (aa32? ps && ps 'tgt != 't32a || pk) narrow   ; a bare AAPCS32's short enums; arm linux's and the rest say int
                            pos 'uint 'int)
                     ; mode(M): M's width, signedness kept; refused if an enumerator won't fit
                     ty (? (m = ()) ty0
                           (m = 'many) (clblame "__attribute__((mode)) on a declaration of several declarators is not carried out")
                           (m = 'deriv) (clblame "__attribute__((mode)) on a pointer, array or function declarator is not carried out")
                           (two? m) (clblame "__attribute__((vector_size)) on an enum is not carried out")
                           (modety ps m (pos ? 'uint 'int) @ mt
                              (? (string? mt) (clblame mt)
                                 (tsz ps mt @ n (8 * n - (pos ? 0 1) @ b
                                    (lo < -(2 ** b) || (2 ** b) <= hi)))
                                  (clblame "an enumerator does not fit the enum's __attribute__((mode))")
                                 mt)))
                     (? (ty = ()) ()
                        ; a name typed ahead took the hint, or uint: another type files a hint, and
                        ; cparse-o parses again; a second disagreement refuses
                        (tag && peep (ps 'efwd) tag 0 && ty != peep (ps 'ehint) tag 'uint)
                         (peep (ps 'ehint) tag () ?
                            (clblame "an enum named before its definition lays other than its first reading")
                            (pin (ps 'ehint) tag ty, spin ps 'etag tag ty, ty))
                        (tag ? (spin ps 'etag tag ty) 0,
                         ty)))
                 (peekp ts3 "{" ?
                    (: ; once the list closes, every enumerator has the enum's type when a value is past int
                       (efin ns lo hi ty) (pin (ps 'eitems) ek (map (n \ [n (peep (ps 'enums) n 0)]) (rev ns)),
                                           (? (ty = () || sfits lo (tmint (ptm ps)) && sfits hi (tmint (ptm ps))) ty
                                              (map (n \ spin ps 'etys n ty) ns, ty)))
                       (consts ts4 v pos lo hi ns)
                        (? (peekp ts4 "}")                         ; a trailing comma, or an empty body
                            (pattpk ps >ts4 @ pa (efin ns lo hi (ety pos lo hi (max <pa lpk) (modeat ps >ts4)) @ ty (ty = () ? () [ty <>pa])))
                           !(idat? ts4) ()
                           (: name (tkv <ts4)
                              ts5 >ts4
                              vr (peekp ts5 "=" ?
                                    (pasn ps >ts5 @ er              ; = const-expr, folded
                                       (atom? er ? ()
                                          (cfold (ptm ps) <er @ cv
                                             ; a wide enumerator widens the type, as gcc's
                                             (cint? cv ? [cv <>er]))))
                                    [v ts5])
                              (atom? vr ? ()
                                 (: _ (spin ps 'enums name <vr, spin ps 'etys name ())
                                    ts6 <>vr
                                    pos2 (pos && !(<vr < 0))
                                    lo2 (<vr < lo ? <vr lo)   hi2 (hi < <vr ? <vr hi)
                                    (peekp ts6 "," ? (consts >ts6 (<vr + 1) pos2 lo2 hi2 (name . ns))
                                       (: rest (want ts6 "}")
                                          pa (two? rest ? (pattpk ps rest) [0 rest])
                                          (two? rest ? (efin (name . ns) lo2 hi2 (ety pos2 lo2 hi2 (max <pa lpk) (modeat ps rest)) @ ty (ty = () ? () [ty <>pa])))))))))
                       ; a definition's key: its tag, or tag#n past the first, or a number
                       ek (? tag (peep (ps 'edefs) tag 0 @ n (pin (ps 'edefs) tag (n + 1), n = 0 ? tag "\(tag)#\(n)"))
                             (ps 'eanon @ n (pin ps 'eanon (n + 1), n)))
                       _ (tag ? (spin ps 'ekey tag ek) 0)
                       (pin ps 'tagdef 1, pin ps 'eany 1, consts >ts3 0 1 0 0 () @ r (two? r ? [['enum ek <r] <>r])))
                    ; a tag not yet defined reads its hint, else uint, gcc's non-negative enum
                    (tag && !(peep (ps 'etag) tag ()) ? (spin ps 'efwd tag 1) 0,
                     pin ps 'eany 1,
                     [['enum (peep (ps 'ekey) tag tag) (peep (ps 'etag) tag (peep (ps 'ehint) tag 'uint))] ts3])))
             (tkk t = 'id && (peep (ps 'types) (tkv t) 0 ? 1))
              [(peep (ps 'types) (tkv t) 0) >ts]
             ; __auto_type NAME = init: the initializer's type, the cursor left at the name.
             ; attributes may stand before the = (linux's scoped guards)
             (tkk t = 'id && tkv t = autoid)
              (>ts @ r1
                 (: (atts l) (? (two? l && idv? <l "__attribute__" && peekp >l "(") (skipbal >>l 1 @ e (atts e)) l)
                    r2 (two? r1 ? (atts >r1) r1)
                 (? !(idat? r1) ()
                    !(peekp r2 "=") ()
                    (pasn ps >r2 @ er
                       (atom? er ? ()
                          (ptype ps <er @ ty
                             (ty ? [ty r1])))))))
             ; __typeof(expr | type-name): pcty for a type-name, ptype for an expression
             (tkk t = 'id && elem (tkv t) tyofid)
              (: unq (elem (tkv t) '("__typeof_unqual__" "typeof_unqual"))
                 atm (tkv t = "_Atomic(")
               (want >ts "(" @ r1
                 (? (atom? r1) ()
                    (tyat? ps r1) (thenw (pcty0 ps r1) ")" @ r (two? r && (unq || atm) ? [(atm ? (qw (qof <r | 8) (qbare <r)) (atbare (qbare <r))) <>r] r))
                    atm ()
                    (thenw (pexpr ps r1) ")" @ er
                       (atom? er ? ()
                          (ptype ps <er @ ty
                             (ty ? [(unq ? ty (qw (accq ps (atlv ps <er)) ty)) <>er])))))))
             ()))))
   ; a type-name (casts, sizeof): base + an abstract declarator, `T (*)(params)` included.
   ; its top-level mask is an rvalue's, so dropped; pcty0 keeps it, typeof's
   (pcty ps ts) (pcty0 ps ts @ r (two? r ? [(qbare <r) <>r]))
   (pcty0 ps ts)
    (pbty ps ts @ br
       (atom? br ? ()
          (pdtora ps <>br <br <>(specasks ps ts) @ dr
             (? (atom? dr) () (<<dr != ()) (blame <>br "a type name names '\(<<dr)'") [<><dr <>dr]))))
   ; a type name with the ask its run lays on it, on the run's own type or an array of it: ((ty ask) rest)
   (pctya ps ts)
    (pbty ps ts @ br
       (atom? br ? ()
          (pdtora ps <>br <br <>(specasks ps ts) @ dr
             (? (atom? dr) () (<<dr != ()) (blame <>br "a type name names '\(<<dr)'")
                [[(qbare <><dr) (tdbase? <><dr <br ? (tdrun ps ts) 0)] <>dr]))))
   ; what such a type name aligns to: an ask may lower as well as raise
   (tyask ps st) (0 < st 1 ? (st 1) (talign ps <st))
   ; an expression's alignment: a named object's ask or a member's over its type's
   (exal ps e ty)
    (e @ ['var nm] (peep (ps 'locals) nm 'none = 'none ? (max (talign ps ty) (peep (ps 'aligns) nm 0))
                      (max (talign ps ty) (peep (ps 'lasks) nm 0)))
         ['dot b m] (ptype ps b @ bt
                       (assoc m (stru? bt ? (peep (ps 'fasks) <>bt ())) @ f (two? f ? <>f (talign ps ty))))
         ['deref q] (ptype ps q @ pt (ptr? pt && 2 < #pt && 0 < pt 2 ? (pt 2) (talign ps ty)))
         _ (talign ps ty))

   ; -- qualifiers (6.7.3) ride what holds a type: a pointer's fourth slot is its pointee's
   ; mask, an entry's or a member's record its object's. 1 const, 2 volatile, 4 restrict, 8 atomic.
   ; while a declarator is read, a run's mask wraps its type as ('qual m t); no type leaves
   ; parse wrapped but a typedef's, which 'types keeps so a use takes its mask
   (qbit t) (? (tkk t = 'kw) (tkv t @ 'const 1 'volatile 2 'restrict 4 0)
               (tkk t = 'id) (tkv t @ ("__const" || "__const__") 1 ("__volatile__" || "__volatile") 2
                                      ("__restrict" || "__restrict__") 4 "_Atomic" 8 0)
               0)
   (qrun ts) (two? ts && qual? <ts ? (qbit <ts | qrun (qskip ts)) 0)   ; the run pquals skips
   (qtail ts) (two? ts && 0 < qbit <ts ? (qtail >ts @ [m r] [(qbit <ts | m) r]) [0 ts])
   (qd? ('qual . _)) 1
   (qw m t) (? (m = 0) t (qd? t) ['qual (m | <>t) <>>t] ['qual m t])
   (qbare t) (qd? t ? <>>t t)
   (qof t) (qd? t ? <>t 0)
   ; a pointer to t, its pointee's ask a and mask q laid only when they are not 0
   (pmk t a q) (? (0 < q) ['ptr t a q] (0 < a) ['ptr t a] ['ptr t])
   (pto t) (pmk (qbare t) 0 (qof t))                ; a declarator's star
   (ptq ty) (ptr? ty && 3 < #ty ? (ty 3) 0)           ; the pointee's mask
   ; an array of qualified elements is a qualified object; a function's return sheds its mask
   (qarr t f) (qd? t ? (qw <>t (f <>>t)) (f t))
   ; an lvalue's mask: its object's, or the pointer's it is reached through, or a member's
   ; over its base's
   (accq ps e)
    (? (atom? e) 0
       (e @ ['var nm] (peep (ps 'locals) nm 'none = 'none ? (peep (ps 'gqs) nm 0) (peep (ps 'lqs) nm 0))
            ['deref p] (ptype ps p @ pt (? (ptr? pt) (ptq pt) (arr? pt) (accq ps p) 0))
            ['dot b m] (accq ps b | (ptype ps b @ bt (stru? bt ? (fmq ps bt m) 0)))
            _ 0))
   ; -- _Atomic: an access is a seq_cst builtin over the object's address, laid as its node is read.
   ; a read stands where its lvalue would, and atlv answers the lvalue back to what wants one --
   (atq? ps e) (ps 'atomic && accq ps e & 8 > 0)
   (atcall k as) ['call ['var "__atomic_\(k)"] as]
   ; the integer a float's or a struct's bytes move as, its own type for the rest
   (atrep ps ty) (: b (ebase ty) (lofltt? b || stru? b ? (tsz ps b @ 1 'uchar 2 'ushort 4 'uint (psll? ps ? 'ullong 'ulong)) b))
   (lofltt? b) (elem b '(float double ldouble half bf16))
   (atpt ps ty e) ['cast ['ptr (atrep ps ty)] ['addr e]]
   (atpun ty e) ['deref ['cast ['ptr ty] ['addr e]]]
   (atrd ps e)
    (? !(atq? ps e) e
       (ptype ps e @ ty0
          (? (!ty0 || arr? ty0 || fn? ty0) e
             (: ty (atbare ty0) rt (atrep ps ty0) x (atcall "load_n" [(atpt ps ty0 e) '(num 5)])
                (rt = ebase ty ? ['cast ty x]
                   (pvtmp ps rt ['cast rt x] @ [v ds] ['sexpr ds (atpun ty v) ty]))))))
   (atbare ty) (stru? ty ? [<ty <>ty] ty)             ; a struct's value sheds the object's alignment
   (atlv ps e)
    (? !(ps 'atomic) e
       (e @ ['cast _ ['call ['var "__atomic_load_n"] [['cast _ ['addr l]] _]]] (atq? ps l ? l e)
            ['sexpr [['decl [[_ _ ['cast _ ['call ['var "__atomic_load_n"] [['cast _ ['addr l]] _]]]]]]] _ _] (atq? ps l ? l e)
            _ e))
   (atst ps e r)
    (: ty (ptype ps e) rt (atrep ps ty)
       (stru? ty ? (atin ps rt (atbare ty) r @ [v ds]
                      ['sexpr (ds + [['expr (atcall "store_n" [(atpt ps ty e) v '(num 5)])]]) (atpun (atbare ty) v) (atbare ty)])
          (pvtmp ps ty ['cast ty r] @ [v ds]
             ['sexpr (ds + [['expr (atcall "store_n" [(atpt ps ty e) (rt = ebase ty ? v (atpun rt v)) '(num 5)])]]) v ty])))
   ; a struct r of type ty in a fresh rt, its padding 0 -> [the temporary, its forms]
   (atin ps rt ty r) (pvtmp ps rt '(num 0) @ [v ds] [v (ds + [['expr ['asn (atpun ty v) r]]])])
   ; e op= r, its answer the new value, or the old where post says so; f lays old op r. an integer's
   ; or a pointer's own rmw where one is, else a compare-exchange loop
   (atrmw ps op e r post f)
    (: ty (ptype ps e) b (ebase ty) rt (atrep ps ty) rty (pdecay (ptype ps r))
       k (op @ '+ "add" '- "sub" '& "and" '| "or" '^ "xor" _ ())
       (? (stru? b) (f (atrd ps e) r)                       ; no operator takes one
          (k && (ptr? b ? (elem op '(+ -)) (ity? b && b != 'bool && !(bint? b) && ity? rty)))
           ['cast ty (atcall (post ? "fetch_\(k)" "\(k)_fetch")
                       [(atpt ps ty e)
                        (ptr? b ? ['bin '* ['cast (szty ps) r] ['num (<>b = 'void || fn? <>b ? 1 (tsz ps <>b))]] ['cast b r])
                        '(num 5)])]
          (pvtmp ps ['ptr rt] (atpt ps ty e) @ [p dp]
           (pvtmp ps rty r @ [v dv]
            (pvtmp ps rt ['cast rt (atcall "load_n" [p '(num 5)])] @ [o do]
             (pvtmp ps ty ['cast ty '(num 0)] @ [n dn]
              (f (rt = b ? o (atpun ty o)) v @ x
                 (atom? x ? x
                    ['sexpr (dp + dv + do + dn
                             + [['do ['blk [['expr ['asn n ['cast ty x]]]]]
                                     ['un 'not (atcall "compare_exchange_n"
                                                  [p ['addr o] (rt = b ? n (atpun rt n)) '(num 0) '(num 5) '(num 5)])]]])
                            (post ? (rt = b ? ['cast ty o] (atpun ty o)) n) ty]))))))))
   (fmq ps sty nm) (peep (ps 'stag) <>sty () @ e (atom? e ? 0 (assoc nm <e @ f (3 < #f ? (f 3) 0))))
   ; an array or function in an rvalue's place: its pointer, an array's elements its access's mask
   (edecay ps e ty) (? (arr? ty) (pmk <>ty 0 (accq ps e)) (fn? ty) ['ptr ty] ty)
   (pdecay ty) (? (arr? ty) ['ptr <>ty] (fn? ty) ['ptr ty] ty)
   ; a specifier run's alignments -> (ask td packed): the widest aligned or _Alignas among the
   ; specifiers, the alignment its typedef name carries (0 for none), and a packed among them
   (specasks ps ts)
    (: (go l sawty a td pk)
        (atom? l ? [a td pk]
           (<l @ t
              (? (tkk t = 'kw && (elem (tkv t) qualkw || elem (tkv t) tyspec)) (go >l (sawty || elem (tkv t) tyspec) a td pk)
                 (tkk t != 'id) [a td pk]
                 (tkv t = "__attribute__") (pattpk ps l @ r (<>r == l ? [a td pk] (go <>r sawty (max a (r 2)) td (pk | <r))))   ; bare, no `(`: the run ends
                 (tkv t = "_Alignas") (go (qskip l) sawty (max a (alignat? ps l @ n (n ? n 0))) td pk)
                 (elem (tkv t) qualid) (go (qskip l) sawty a td pk)
                 sawty [a td pk]
                 (go >l 1 a (peep (ps 'tdask) (tkv t) 0) pk))))
       (go ts () 0 0 0))
   ; the widest ask in a specifier run, a typedef's alignment counted as one; 0 for none
   (specask ps ts) (specasks ps ts @ r (max <r <>r))
   ; what a typedef's run gives it: its own ask, which may lower, else its typedef name's
   (tdbty ps ts) (thrat? ps ts ? (clblame "'_Thread_local' on a typedef") (pbty ps ts))
   (tdrun ps ts) (specasks ps ts @ r (0 < <r ? <r <>r))
   ; a declarator's type is the run's own (or an array of it), not a pointer or function to it
   (tdbase? ty base) (: t (qbare ty) (? (t = qbare base) 1 (arr? t) (tdbase? <>t base) ()))
   ; a type-name for an association: its type, whether its top level is qualified (a row no
   ; lvalue-converted expression matches), and the rest. -> (ty topq rest) | ()
   (pcqty ps ts) (pcty0 ps ts @ r (two? r ? [(qbare <r) (0 < qof <r) <>r]))
   ; the controlling expression's type, lvalue-converted (6.3.2.1): its top-level mask is gone,
   ; and a bitfield is its declared type, as clang has it
   (gctl ps e) (edecay ps e (ptype ps e) @ t (bitf? t ? <>t t))
   ; _Generic's associations: `type-name : expr` rows, `default` wearing 'dflt.
   ; a row is (ty topq expr). -> (rows rest) | ()
   (pgarms ps ts)
    (: tr (tkw? <ts 'default ? ['dflt () >ts] (pcqty ps ts))
       rk (two? tr ? (want <>>tr ":"))
       er (two? rk ? (pasn ps rk))
       (atom? er ? ()
          (: r <>er row [<tr <>tr <er]
             (!(peekp r ",") ? [[row] r]
                (pgarms ps >r @ more
                   (two? more ? [(row . <more) <>more]))))))
   ; the selected expression, presence-wrapped. equality is structural, a pointee's mask
   ; included, so `const int *` and `int *` are two rows; a top-level-qualified row matches
   ; nothing. an ask is no part of a type, as gcc has it
   (gpick rows ty)
    (: (go l w) (atom? l ? w                       ; w: the default so far
                   (: r <l t <r q <>r e <>>r
                      (!q && gteq? (alstrip t) (alstrip ty) ? [1 e] (go >l (t = 'dflt ? [1 e] w)))))
       (go rows ()))
   ; an association's type takes the controlling one: the same, or an enum and the type it lays as
   (gteq? a b) (a = b || enty? a != enty? b && ebase a = ebase b)
   ; a type as C spells it, for a refusal's sentence; past these shapes, as it is held
   (ctn ty)
    (: (qs m) ((m & 1 ? "const " "") + (m & 2 ? "volatile " "") + (m & 8 ? "_Atomic " ""))
       names '((bool "_Bool") (schar "signed char") (cchar "char") (uchar "unsigned char")
               (ushort "unsigned short") (uint "unsigned int") (ulong "unsigned long") (llong "long long")
               (ullong "unsigned long long") (ldouble "long double") (i128 "__int128") (u128 "unsigned __int128"))
       (? (atom? ty) (assoc ty names @ a (two? a ? <>a (show ty)))
          (qd? ty) (qs <>ty + ctn <>>ty)
          (enty? ty) (string? (ty 1) ? "enum \((ty 1) @ (t + "#" + n) t t)" "enum <anonymous>")
          (ptr? ty) "\(qs (ptq ty))\(ctn <>ty) *"
          (cplxty? ty) (<>ty @ "__cplx_float" "float _Complex" "__cplx_ldouble" "long double _Complex" "double _Complex")
          (stru? ty && string? <>ty) "struct \(<>ty)"
          (show ty)))
   ; a type without the ask its structs carry
   ; ..and without any mask, the unqualified version compatibility reads
   (tbare ty) (? (stru? ty) [<ty <>ty] (ptr? ty) ['ptr (tbare <>ty)] (arr? ty) ['arr (tbare <>ty) <>>ty] ty)
   (alstrip ty) (? (stru? ty) [<ty <>ty]
                   (ptr? ty) (pmk (alstrip <>ty) 0 (ptq ty))
                   (arr? ty) ['arr (alstrip <>ty) <>>ty]
                   ty)

   ; complex usual arithmetic conversion (C99 6.3.1.8): a real side rises to {x, 0}, a
   ; single-eval clit, so gen's complex lane only meets complex operands
   (cxwrap ty x) ['clit ty ['init [x '(flo 0.0)]]]
   ; a long double past a double's (x87's, binary128, avr's f64): its complex is a struct of two,
   ; seeded at first sight, since -mlong-double-64 sets the model after the parser is made
   (pldw? ps) (elem (tmld (ptm ps)) '(f80 f128 f64))
   (pcxl ps)
    (: ty '(struct "__cplx_ldouble") n (tsz ps 'ldouble) _ (pin ps 'ldany 1)
       (peep (ps 'stag) "__cplx_ldouble" () ? ty
          (pin (ps 'stag) "__cplx_ldouble" [[["re" 0 'ldouble] ["im" n 'ldouble]] (2 * n) (talign ps 'ldouble)], ty)))
   ; the complex type two operands meet at: long double's if either side is one, else double, else float
   (cxuac ps ta tb)
    (? (elem '(struct "__cplx_ldouble") [ta tb] || pldw? ps && elem 'ldouble [ta tb]) (pcxl ps)
       (elem '(struct "__cplx_double") [ta tb] || (elem 'double [ta tb] || elem 'ldouble [ta tb])) '(struct "__cplx_double")
       '(struct "__cplx_float"))
   ; a real divisor divides each part in gen; a complex one calls __divsc3/__divdc3 (__divxc3 over
   ; x87's, __divtc3 over binary128) on the four parts, an impure operand parked first
   (cxdiv ps l r ta tb)
    (: w (cxuac ps ta tb) b (? (w = '(struct "__cplx_float")) 'float (w = '(struct "__cplx_ldouble")) 'ldouble 'double)
       nm (? (b = 'float) "__divsc3" (b = 'double) "__divdc3" (tmld (ptm ps) = 'f80) "__divxc3" "__divtc3")
       _ (peep (ps 'sigs) nm () ? 0 (pin (ps 'sigs) nm [w [b b b b] ()]))
       (side x t) (elvpure? x ? [x ()]
                     (: n (1 + peep ps 'cxdn 0) _ (pin ps 'cxdn n) v "__cxdiv_\(n)"
                        [['var v] [['decl [[v t x]]]]]))
       (part x t f) (t = w ? ['dot x f] ['cast b ['dot x f]])     ; a float side widens per part
       sl (side l ta) sr (side r tb)
       call ['call ['var nm] [(part <sl ta "re") (part <sl ta "im") (part <sr tb "re") (part <sr tb "im")]]
       (two? (<>sl + <>sr) ? ['sexpr (<>sl + <>sr) call w] call))
   ; complex + or - of two clits is one clit, each part its own sum: how a static 1 + 2i lays
   (cxb w) (? (w = '(struct "__cplx_float")) 'float (w = '(struct "__cplx_ldouble")) 'ldouble 'double)
   (cxadd op l r w)
    (: b (cxb w)
       (parts x) (x @ ['clit t ['init [a c]]] (elvpure? a && elvpure? c ? (t = w ? [a c] [['cast b a] ['cast b c]]) ()) _ ())
       pl (parts l) pr (parts r)
       (elem op '(+ -) && two? pl && two? pr ? ['clit w ['init [['bin op <pl <pr] ['bin op <>pl <>pr]]]] ['bin op l r]))
   ; complex == and != (C11 6.5.9p4): both parts equal, or either differs; a real side is {x, 0}
   (cxeq ps op l r ta tb)
    (: w (cxuac ps ta tb) b (? (w = '(struct "__cplx_float")) 'float (w = '(struct "__cplx_ldouble")) 'ldouble 'double)
       (side x t) (elvpure? x ? [x ()]
                     (: n (1 + peep ps 'cxdn 0) _ (pin ps 'cxdn n) v "__cxeq_\(n)"
                        [['var v] [['decl [[v (pdecay (qbare t)) x]]]]]))
       (part x t f) (? (cplxty? t) (t = w ? ['dot x f] ['cast b ['dot x f]]) (f = "re") ['cast b x] ['cast b '(flo 0.0)])
       sl (side l ta) sr (side r tb)
       (cmp f) ['bin op (part <sl ta f) (part <sr tb f)]
       e [(op = 'eq ? 'land 'lor) (cmp "re") (cmp "im")]
       (two? (<>sl + <>sr) ? ['sexpr (<>sl + <>sr) e 'int] e))
   (mkbin ps op l r)
    (: tl (ptype ps l) tr (ptype ps r)
       cl (cplxty? tl) cr (cplxty? tr)
       (ar? t) (t && !(ptr? t || arr? t || stru? t && !(cplxty? t)))
       (? (elem op '(eq ne) && (cl || cr) && ar? tl && ar? tr) (cxeq ps op l r (qbare tl) (qbare tr))
          (cl && !cr && tr && !(ptr? tr || arr? tr || stru? tr))
           (cxuac ps tl tr @ w (op = '/ ? ['bin op (w = tl ? l ['cast w l]) r] (cxadd op l (cxwrap w r) w)))
          (cr && !cl && tl && !(ptr? tl || arr? tl || stru? tl))
           (cxuac ps tl tr @ w (op = '/ ? (cxdiv ps (cxwrap w l) r w tr) (cxadd op (cxwrap w l) r w)))
          (cl && cr && op = '/) (cxdiv ps l r tl tr)
          (cl && cr) (cxadd op l r (cxuac ps (qbare tl) (qbare tr)))
          ((bint? tl || bint? tr) && parith? tl && parith? tr) (pbibin ps op l r tl tr)
          ['bin op l r]))
   ; an op on a _BitInt: both sides in the usual type, a shift's left alone in its own, and the
   ; answer brought back to its width where + - * << can leave it outside
   (pbibin ps op l r tl tr)
    (: sh (elem op '(shl shr))
       ty (sh ? tl (puac (ptm ps) tl tr))
       (cv e t) (t = ty ? e ['cast ty e])
       e ['bin op (cv l tl) (sh ? r (cv r tr))]
       (bint? ty && elem op '(+ - * shl) ? ['cast ty e] e))

   ; an integer literal in C11 6.4.4.1's type, bare where numt gives it that one
   (plit tm t)
    (: k (tkk t) v (tkv t) ll (tmwll? tm)
       (fits n) (v < 2 ** (8 * n - 1))
       (ufits n) (0 <= v && v < 2 ** (8 * n))
       (as ty) ['cast ty ['num v]]
       (k @ 'num (!ll || fits (tmptr tm) ? ['num v] (as (fits (tmlong tm) ? 'long 'llong)))
            'unum (as (ufits (tmint tm) ? 'uint 'ulong))
            'ulnum (as (ll && !(ufits (tmlong tm)) ? 'ullong 'ulong))
            'ullnum (as (ll ? 'ullong 'ulong))
            'llnum (as (ll ? 'llong 'long))
            (: sp (t 4)
               dec !(sp 0 = 48 && 1 < #sp && !(elem (sp 1) '(108 76 117 85)))
               (as (? (!ll || fits (tmlong tm)) 'long
                      (!dec && ufits (tmlong tm)) 'ulong
                      'llong)))))
   ; C23's 5wb: a _BitInt of the fewest bits that hold the value, a sign bit among them; 5uwb
   ; an unsigned one
   (pwblit ps t)
    (: v (tkv t) u (tkk t = 'uwbnum)
       (bl x k) (x = 0 ? k (bl (x >> 1) (k + 1)))
       n (u ? (max 1 (bl v 0)) (max 2 (bl v 0 + 1)))
       (pbint ps [(u ? 'unsigned 'signed) ['bitint n]] @ ty (ty ? ['cast ty ['num v]])))
   ; a wide literal's element: u char16_t, U char32_t, L wchar_t (int, uint on arm, ushort under
   ; -fshort-wchar)
   (pwel ps k) (? (k = 'str16) 'ushort (k = 'str32) (ps 'tgt = 'avr ? 'ulong 'uint) (ps 'swch) 'ushort (wchu? (ps 'tgt)) 'uint 'int)
   ; a prefixed char constant takes its prefix's type (C11 6.4.4.4) -> the literal | ()
   (pwch ps t)
    (: sp (t 4)
       (tkk t = 'num && string? sp && 2 < #sp && sp 1 = 39 && elem (sp 0) '(117 85 76) ?
          ['cast (pwel ps (sp 0 @ 117 'str16 85 'str32 _ 'wstr)) ['num (tkv t)]]))
   ; primary := num | str | id (an enum constant folds here) | ( expr )
   (pprim ps ts)
    (atom? (mark ts) ? ()         ; a bad operand reports itself
       (<ts @ t
          (? (tkk t = 'num && pchar ps = 'char && chq? t && 127 < tkv t && tkv t < 256)   ; 'c' is (int) (char) c
              [['num (tkv t - 256)] >ts]
             (pwch ps t) [(pwch ps t) >ts]
             (elem (tkk t) '(num unum ulnum ullnum llnum lnum)) [(plit (ptm ps) t) >ts]
             (elem (tkk t) '(wbnum uwbnum)) [(pwblit ps t) >ts]
             (tkk t = 'flo) [['flo (pflo ps (tkv t))] >ts]
             ; an f suffix (C11 6.4.4.2): cflo32 rounds to binary32 once and the cast keeps float
             (tkk t = 'flof) [['cast 'float ['flo (cflo32 (tkv t))]] >ts]
             (tkk t = 'flol) (pin ps 'ldany 1, [['cast 'ldouble ['flq (tkv t)]] >ts])   ; an l suffix: a long double, its pieces kept for ldlay
             ; an imaginary literal is {0, v}, complex-double (complex floats compute as doubles)
             (tkk t = 'iflo)
              [['clit '(struct "__cplx_double") ['init ['(flo 0.0) ['flo (pflo ps (tkv t))]]]] >ts]
             (tkk t = 'str) [['str (tkv t)] >ts]
             ; a wide literal is a bounded compound literal of its element type, char16's
             ; surrogate pairs, marked 'lit: static, as a string literal is (C11 6.4.5p6)
             (elem (tkk t) '(wstr str16 str32))
              (: ety (pwel ps (tkk t))
                 (s16 l) (? (atom? l) ()
                            (65536 <= <l) (<l - 65536 @ v
                                             (55296 + (v >> 10) . 56320 + (v & 1023) . s16 >l))
                            (<l . s16 >l))
                 cps (utf8dec (tkv t) @ raw (ety = 'ushort ? (s16 raw) raw))
                 (nums l) (atom? l ? [['num 0]] (['num <l] . nums >l))
                 [['clit ['arr ety (#cps + 1)] ['init (nums cps)] 'lit] >ts])
             ; _Generic (C11 6.5.1.1): the controlling expression is typed, never evaluated
             (idv? t "_Generic")
              (: r1 (want >ts "(")
                 rc (two? r1 ? (pasn ps r1))
                 r2 (two? rc ? (want <>rc ","))
                 ga (two? r2 ? (pgarms ps r2))
                 rest (two? ga ? (want <>ga ")"))
                 ty (two? rest ? (gctl ps <rc))
                 hit (two? rest ? (gpick <ga ty))
                 (? (two? hit) [<>hit rest]
                    (two? rest) (clblame "_Generic: no association takes \(ctn ty), and there is no default")))
             ; gcc's __builtin_complex(x, y): x + iy of x's and y's one real floating type, its
             ; parts laid as they are, a constant expression when both are
             (idv? t "__builtin_complex")
              (: r1 (want >ts "(")
                 rx (two? r1 ? (pasn ps r1))
                 r2 (two? rx ? (want <>rx ","))
                 ry (two? r2 ? (pasn ps r2))
                 rest (two? ry ? (want <>ry ")"))
                 tx (two? rest ? (qbare (ptype ps <rx))) ty (two? rest ? (qbare (ptype ps <ry)))
                 cty (? (tx != ty) ()
                        (tx = 'float) '(struct "__cplx_float")
                        (tx = 'ldouble && pldw? ps) (pcxl ps)
                        (tx = 'double || tx = 'ldouble) '(struct "__cplx_double"))
                 (part x) (ifold ps x)   ; folded as an initializer's item
                 (? (atom? rest) ()
                    !cty (clblame "__builtin_complex wants two operands of one real floating type")
                    [['clit cty ['init [(part <rx) (part <ry)]]] rest]))
             ; clang's and gcc's __builtin_convertvector(v, T): each element cast, as many each side
             (idv? t "__builtin_convertvector")
              (: r1 (want >ts "(")
                 re (two? r1 ? (pasn ps r1))
                 r2 (two? re ? (want <>re ","))
                 tr (two? r2 ? (pcty ps r2))
                 rest (two? tr ? (want <>tr ")"))
                 st (two? rest ? (pdecay (ptype ps <re))) ty (two? rest ? <tr)
                 (? (atom? rest) ()
                    !(vecty? st && vecty? ty && pvk ps st = pvk ps ty)
                     (clblame "__builtin_convertvector wants a vector and a vector type of as many elements")
                    (pvpark ps <re @ [x ds]
                       [(pvwrap ds ['clit ty ['init (map (i \ ['cast (pvel ps ty) ['dot x (show i)]]) ^(pvk ps ty))]] ty) rest])))
             ; clang's __builtin_shufflevector(a, b, i..): the elements of a then b picked by constant
             ; indices, -1 any one (the first)
             (idv? t "__builtin_shufflevector")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 r2 (two? ra ? (want <>ra ","))
                 rb (two? r2 ? (pasn ps r2))
                 (ixs r) (? (peekp r ",") (pasn ps >r @ e (two? e ? (ixs <>e @ m (two? m ? [(<e . <m) <>m]))))
                            ((want r ")") @ q (two? q ? [() q])))
                 ri (two? rb ? (ixs <>rb))
                 ta (two? ri ? (pdecay (ptype ps <ra))) tb (two? ri ? (pdecay (ptype ps <rb)))
                 ns (two? ri ? (map (e \ cfold (ptm ps) e @ v (charm? v ? v 'no)) <ri))
                 k (two? ri ? (pvk ps ta))
                 (? (atom? ri) ()
                    !(vecty? ta && ta = tb) (clblame "__builtin_shufflevector wants two vectors of one type")
                    (atom? ns || any (n \ n = 'no || n < -1 || 2 * k <= n) ns || !(pw2? #ns))
                     (clblame "__builtin_shufflevector wants a power-of-two count of constant indices into its vectors")
                    (pvpark ps <ra @ [xa da] (pvpark ps <rb @ [xb db]
                       (: et (pvel ps ta) rt (pvec ps (#ns * tsz ps et) et)
                          [(pvwrap (da + db) ['clit rt ['init (map (n \ (n < k ? ['dot xa (show (max n 0))] ['dot xb (show (n - k))])) ns)]] rt) <>ri])))))
             ; va_arg's second operand is a type, so the va builtins skip the call path
             (idv? t "__builtin_va_arg")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 r2 (two? ra ? (want <>ra ","))
                 tr (two? r2 ? (pcty ps r2))
                 rest (two? tr ? (want <>tr ")"))
                 (two? rest ? [['vaarg (pvap ps <ra) <tr] rest]))
             (idv? t "__builtin_va_start")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 r2 (two? ra ? (want <>ra ","))
                 rb (two? r2 ? (pasn ps r2))         ; the last named param (unused)
                 rest (two? rb ? (want <>rb ")"))
                 (two? rest ? [['vastart (pvap ps <ra)] rest]))
             ; an ms_abi definition's list: past the named slots of its array (msren)
             (idv? t "__builtin_ms_va_start")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 r2 (two? ra ? (want <>ra ","))
                 rb (two? r2 ? (pasn ps r2))
                 rest (two? rb ? (want <>rb ")"))
                 sg (peep (ps 'sigs) (peep ps 'fnname ()) ())
                 (? (atom? rest) ()
                    !(3 < #sg && sg 3 = 'ms && sg 2) (clblame "__builtin_ms_va_start outside a variadic ms_abi function")
                    [['asn <ra ['bin '+ ['var (msarg)] ['num (8 * (msh ps <sg + #(sg 1)))]]] rest]))
             (elem (tkv t) '("__builtin_ms_va_end" "__builtin_ms_va_copy") && tkk t = 'id)
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 cp (tkv t = "__builtin_ms_va_copy")
                 r2 (two? ra && cp ? (want <>ra ","))
                 rb (two? r2 ? (pasn ps r2))
                 rest (two? (cp ? rb ra) ? (want <>(cp ? rb ra) ")"))
                 (two? rest ? [(cp ? ['asn <ra <rb] ['num 0]) rest]))
             (idv? t "__builtin_va_end")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 rest (two? ra ? (want <>ra ")"))
                 (two? rest ? [['vaend <ra] rest]))
             ; va_copy: an array of one tag copies as `*dst = *src`
             (idv? t "__builtin_va_copy")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 r2 (two? ra ? (want <>ra ","))
                 rb (two? r2 ? (pasn ps r2))
                 rest (two? rb ? (want <>rb ")"))
                 (two? rest ? [(pvaby? ps = 0 ? ['asn ['deref <ra] ['deref <rb]] ['asn <ra <rb]) rest]))
             ; __builtin_strcmp over two literals answers at parse; else strcmp's call
             (tkk t = 'id && bib? (tkv t) && tkv t = "__builtin_strcmp")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 r2 (two? ra ? (want <>ra ","))
                 rb (two? r2 ? (pasn ps r2))
                 rest (two? rb ? (want <>rb ")"))
                 a <ra b <rb
                 (? (atom? rest) ()
                    (<a = 'str && <b = 'str) [['num (<>a @ x (<>b @ y (? (x = y) 0 (x < y) -1 1)))] rest]
                    (peep (ps 'sigs) "strcmp" () ? 0 (pin (ps 'sigs) "strcmp" (libsig ps "strcmp")),
                     [['call ['var "strcmp"] [a b]] rest])))
             ; a library builtin is its plain name, declared if nothing else has
             (tkk t = 'id && tkv t = "__builtin_alloca")
              (peep (ps 'sigs) (tkv t) () ? 0 (pin (ps 'sigs) (tkv t) (libsig ps "alloca")),
               [['var (tkv t)] >ts])
             (tkk t = 'id && bib? (tkv t) && elem (tkv t) libbin)
              (snip (tkv t) 10 #(tkv t) @ nm
                 (peep (ps 'sigs) nm () ? 0 (pin (ps 'sigs) nm (libsig ps nm)),
                  [['var nm] >ts]))
             ; the type-level builtins answer a constant at parse: their operands are types or
             ; never evaluated. offsetof seeds &((T*)0)->NAME, takes the postfix tail and folds
             ; through nulloff; a runtime index folds nowhere and the address is the answer
             (tkk t = 'id && bib? (tkv t) && tkv t = "__builtin_offsetof")
              (: r1 (want >ts "(")
                 tr (two? r1 ? (pcty ps r1))
                 r2 (two? tr ? (want <>tr ","))
                 nm (idat? r2 ? (tkv <r2))
                 dr (nm ? (ppostfrom ps ['dot ['deref ['cast ['ptr <tr] '(num 0)]] nm] >r2))
                 rest (two? dr ? (want <>dr ")"))
                 off (two? rest ? (nulloff ps <dr))
                 (? (charm? off) [['cast (szty ps) ['num off]] rest]
                    (two? rest) [['cast (szty ps) ['addr <dr]] rest]
                    ()))
             ; __builtin_types_compatible_p: structural equality, no decay (__must_be_array)
             (tkk t = 'id && bib? (tkv t) && tkv t = "__builtin_types_compatible_p")
              (: r1 (want >ts "(")
                 ta (two? r1 ? (pcqty ps r1))
                 r2 (two? ta ? (want <>>ta ","))
                 tb (two? r2 ? (pcqty ps r2))
                 rest (two? tb ? (want <>>tb ")"))
                 ; marked types, so `const char *` is not `char *`; the top-level one drops
                 (two? rest ? [['num (tyeq? <ta <tb ? 1 0)] rest]))
             ; __builtin_constant_p: 1 when the operand folds now, else ('bcp e) for gen to settle
             ; after inlining, a constant context reading 0 (the safe end). never evaluated.
             (tkk t = 'id && bib? (tkv t) && tkv t = "__builtin_constant_p")
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 rest (two? ra ? (want <>ra ")"))
                 (two? rest ? [(charm? (cfold (ptm ps) <ra) ? ['num 1] ['bcp <ra]) rest]))
             ; __builtin_object_size and its dynamic spelling: gcc's unseen-object answer,
             ; (size_t)-1 for types 0/1, 0 for 2/3, where fortify checks stand down
             (tkk t = 'id && bib? (tkv t) &&
              elem (tkv t) '("__builtin_object_size" "__builtin_dynamic_object_size"))
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 r2 (two? ra ? (want <>ra ","))
                 rb (two? r2 ? (pasn ps r2))
                 rest (two? rb ? (want <>rb ")"))
                 tv (two? rb ? (cfold (ptm ps) <rb))
                 (atom? rest ? ()
                    [['cast (szty ps) ['num (charm? tv && 1 < tv ? 0 -1)]] rest]))
             ; __builtin_assume_aligned(p, a[, off]) is p, the promise dropped;
             ; __builtin_extract_return_addr(a) is a (no signed return addresses)
             (tkk t = 'id && bib? (tkv t) &&
              elem (tkv t) '("__builtin_assume_aligned" "__builtin_extract_return_addr"))
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 (tail l) (? (atom? l) () (peekp l ")") >l
                             (peekp l ",") (pasn ps >l @ r (two? r ? (tail <>r)))
                             ())
                 rest (two? ra ? (tail <>ra))
                 (two? rest ? [['cast '(ptr void) <ra] rest]))
             ; __builtin_parity{,l,ll}(x): the popcount's low bit
             (tkk t = 'id && bib? (tkv t) &&
              elem (tkv t) '("__builtin_parity" "__builtin_parityl" "__builtin_parityll"))
              (: r1 (want >ts "(")
                 ra (two? r1 ? (pasn ps r1))
                 rest (two? ra ? (want <>ra ")"))
                 pc "__builtin_popcount\(snip (tkv t) 16 #(tkv t))"
                 (two? rest ? [(mkbin ps '& ['call ['var pc] [<ra]] ['num 1]) rest]))
             ; __builtin_choose_expr(c,a,b): c must fold; the unchosen arm is parsed and dropped
             (tkk t = 'id && bib? (tkv t) && tkv t = "__builtin_choose_expr")
              (: r1 (want >ts "(")
                 rc (two? r1 ? (pasn ps r1))
                 r2 (two? rc ? (want <>rc ","))
                 ra (two? r2 ? (pasn ps r2))
                 r3 (two? ra ? (want <>ra ","))
                 rb (two? r3 ? (pasn ps r3))
                 rest (two? rb ? (want <>rb ")"))
                 cv (two? rc ? (cfold (ptm ps) <rc))
                 (? (atom? rest) ()
                    !(charm? cv) (blame r1 "__builtin_choose_expr wants a constant condition")
                    [(cv = 0 ? <rb <ra) rest]))
             ; __func__ (C99 6.4.2.2) and gcc's spellings: the enclosing function's name, pinned
             ; by the two body-parsing sites; outside a body an undeclared identifier
             (tkk t = 'id && elem (tkv t) '("__func__" "__FUNCTION__" "__PRETTY_FUNCTION__") && string? (ps 'fnname))
              [['str (ps 'fnname)] >ts]
             ; a name being declared right now is not an enum constant (C11 6.2.1p7): in
             ; `int N = g(), n = N * 2;` N is the local
             (tkk t = 'id)
              (: nm (tkv t)
                 ev (peep (ps 'declaring) nm () ? () (peep (ps 'enums) nm ()))
                 (cint? ev ? [(enumnum ps nm ev) >ts]
                    [['var (peep (ps 'xren) nm nm)] >ts]))
             ; ({ .. }): gcc's statement expression -- the leading statements, and the last as
             ; its value when it is an expression, else void
             (tp? t "(" && peekp >ts "{")
              (pblock ps >ts @ br
                 (atom? br ? ()
                    (: rest (want <>br ")")
                       items (two? <br && <<br = 'blk ? <><br [<br])
                       (lst l) (? (atom? l) () (atom? >l) <l (lst >l))
                       (butl l) (? (atom? l) () (atom? >l) () (<l . butl >l))
                       lv (lst items)
                       val? (two? lv && <lv = 'expr)
                       ty0 (val? ? (ps 'blkval))         ; pblock typed it in scope
                       (? (atom? rest) ()
                          val? [['sexpr (butl items) <>lv (ty0 ? ty0 'long)] rest]
                          [['sexpr items () 'void] rest]))))
             (tp? t "(") (thenw (pexpr ps >ts) ")")
             ())))
   ; postfix: calls, indexing, members, ++/--
   (pargs ps ts acc)
    (peekp ts ")" ? [(rev acc) >ts]
       (pasn ps ts @ r
          (? (atom? r) ()
             (peekp <>r ",") (pargs ps ><>r (<r . acc))
             (want <>r ")" @ rest
                (two? rest ? [(rev (<r . acc)) rest])))))
   ; tuargs: a transparent union parameter takes any member's type, the argument laid as the
   ; union through its first member. bicall: __builtin_isdigit(c) is (unsigned)(c - '0') < 10.
   ; ppostfrom: the suffix run from a seed, a primary or a compound literal
   (tuok? ps lay) (: w (psword ps)
                     (<>lay = w && all (f \ (f 2 @ t (ptr? t || elem (ebase t) '(long ulong int uint))) && tsz ps (f 2) = w) <lay))
   (tuargs ps e as)
    (: sg (pcsig ps e)
       (wrap a pt) (pt @ (('struct tag) && peep (ps 'tunion) tag ())
                      (ptype ps a @ at (stru? at ? a
                         ['clit pt ['init [['cast (<<(peep (ps 'stag) tag ()) 2) a]]]]))
                      (pt && bint? pt) (ptype ps a = pt ? a ['cast pt a])   ; a _BitInt parameter takes its width
                      a)
       (go l ps9) (? (atom? l) () (atom? ps9) l (wrap <l <ps9 . go >l >ps9))
       (two? sg ? (go as (sg 1)) as))
   ; a call's prototype, (ret params flag): a named function's sig, else its callee's type
   (pcsig ps e)
    (e @ ('var nm) (peep (ps 'sigs) nm () @ sg (two? sg ? sg (pcsigt ps e))) (pcsigt ps e))
   (pcsigt ps e) (ptype ps e @ t (? (fn? t) >t (ptr? t && fn? <>t) ><>t ()))
   ; a call: its arguments as tuargs lays them; a loose _BitInt answer brought to its width, a
   ; struct-passed one marked for bilay to pass and take as its struct
   (pcall ps e as)
    (: c0 (bicall ps e (tuargs ps e as)) sg (pcsig ps e)
       (wa a) (ptype ps a @ t (bistru? ps t ? ['biarg t a] a))
       c (c0 @ ['call f a2] ['call f (map wa a2)] c0)
       (? !(two? sg && <c = 'call) c
          ; ms_abi's convention for one is not laid: lo refuses the node by its name
          (bims? ps sg) ['msbitint]
          (bistru? ps <sg) ['cast <sg ['biabi c]]
          (biloose? ps <sg) ['cast <sg c]
          c))
   ; a _BitInt clang passes and answers with the bits above n unset: a64's, mips', and one of
   ; 33 to 64 bits on i386 and arm
   (biloose? ps t)
    (bint? t && (elem (ps 'tgt) '(a64 mips) || 32 < t 1 <= 64 && (aa32? ps || elem (ps 'tgt) '(i386 i386m16))))
   ; an ms_abi signature with a _BitInt past 64 bits
   (bims? ps sg) (3 < #sg && elem (sg 3) '(ms msva) && any (t \ bint? t && 64 < t 1) (<sg . sg 1))
   ; a _BitInt clang passes as a struct of two words aligned 8: arm's and x64's past 64 bits
   (bistru? ps t)
    (bint? t && 64 < t 1 && (aa32? ps || ps 'tgt = 'x64))
   (bicall ps e as)
    (? (e = ['var "__builtin_isdigit"] && two? as && atom? >as)
        ['bin 'lt ['cast 'uint ['bin '- <as '(num 48)]] '(num 10)]
       ; __builtin_expect's hint runs for its effects, ahead of the value it rides on
       (e = ['var "__builtin_expect"] && #as = 2 && !(elvpure? (as 1)))
        ['call e [['comma (as 1) <as] '(num 0)]]
       (: r (e @ (['var nm] && libfwd? nm) (bism ps (snip nm 10 #nm) as)
                 (['var nm] && elem nm atgens) (atgen ps nm as)
                 _ ())
          (two? r ? r (bicl ps e as))))
   ; gcc's generic __atomic forms take their values by address: each is its _n form over the
   ; object read as the unsigned of its size, 1 2 4 or 8 bytes aligned to it (the rest refuse,
   ; gcc's libatomic's)
   (atgen ps nm as)
    (: pt (two? as ? (pdecay (qbare (ptype ps <as))))
       ot (ptr? pt ? (qbare <>pt))
       sz (ot && !(ot = 'void) ? (tsz ps ot) 0)
       n (0 < sz && sz <= talign ps ot ? sz 0)
       u (n @ 1 'uchar 2 'ushort 4 'uint 8 'ullong _ ())
       (p x) ['cast ['ptr u] x]
       (n_ k xs) ['cast u ['call ['var "__atomic_\(k)_n"] xs]]
       (v x) ['cast 'void x]
       ; a padded atomic struct's values are the plain struct's: in through a zeroed temporary, out by its bytes
       vt (stru? ot ? (atbare ot) ot)
       (vp x) ['deref ['cast ['ptr vt] x]]
       (st x) ['expr x]
       (vout x r) (pvtmp ps u r @ [t dt] (v ['sexpr (dt + [(st ['asn (vp x) (atpun vt t)])]) '(num 0) 'int]))
       (? !u ()
          (atpad? ot)
           (? (nm = "__atomic_load" && #as = 3) (vout (as 1) (n_ "load" [(p <as) (as 2)]))
              (nm = "__atomic_store" && #as = 3)
               (atin ps u vt (vp (as 1)) @ [t dt] (v ['sexpr (dt + [(st (n_ "store" [(p <as) t (as 2)]))]) '(num 0) 'int]))
              (nm = "__atomic_exchange" && #as = 4)
               (atin ps u vt (vp (as 1)) @ [t dt] (vout (as 2) ['sexpr (dt + [(st ['asn t (n_ "exchange" [(p <as) t (as 3)])])]) t u]))
              ; the expected value goes back only on a miss
              (nm = "__atomic_compare_exchange" && #as = 6)
               (pvtmp ps ['ptr vt] ['cast ['ptr vt] (as 1)] @ [e de]
                  (atin ps u vt ['deref e] @ [t dt]
                     (atin ps u vt (vp (as 2)) @ [d dd]
                        (pvtmp ps 'int ['call ['var "__atomic_compare_exchange_n"] [(p <as) ['addr t] d (as 3) (as 4) (as 5)]] @ [k dk]
                           ['sexpr (de + dt + dd + dk + [(st ['cond k '(num 0) ['sexpr [(st ['asn ['deref e] (atpun vt t)])] '(num 0) 'int]])]) k 'int]))))
              ())
          (nm = "__atomic_load" && #as = 3) (v ['asn ['deref (p (as 1))] (n_ "load" [(p <as) (as 2)])])
          (nm = "__atomic_store" && #as = 3) (v ['call ['var "__atomic_store_n"] [(p <as) ['deref (p (as 1))] (as 2)]])
          (nm = "__atomic_exchange" && #as = 4)
           (v ['asn ['deref (p (as 2))] (n_ "exchange" [(p <as) ['deref (p (as 1))] (as 3)])])
          (nm = "__atomic_compare_exchange" && #as = 6)
           ['call ['var "__atomic_compare_exchange_n"] [(p <as) (p (as 1)) ['deref (p (as 2))] (as 3) (as 4) (as 5)]]
          ()))
   (bicl ps e as)
    (e @ (['var nm] && two? as && atom? >as && libfwd? nm && two? (peep bicls (snip nm 10 #nm) ()))
          (bicls (snip nm 10 #nm) @ [op k sf]
             (op = 'sb ? (bifc ps <as sf 1) ['bin op (bifc ps <as sf ()) ['num k]]))
          _ ['call e as])
   ; a float type's libm suffix
   (bisuf t) (? (t = 'float) "f" (t = 'ldouble) "l" "")
   ; __fpclassify, or __signbit when sb, of x: by the suffix sf, else x's own type
   (bifc ps x sf sb)
    (: f (string? sf ? sf (bisuf (qbare (ptype ps x))))
       fn (sb ? "__signbit\(f)" "__fpclassify\(f)")
       at (? (f = "f") 'float (f = "l") (canon ps '(long double)) 'double)
       (peep (ps 'sigs) fn () ? 0 (pin (ps 'sigs) fn ['int [at] ()]),
        ['call ['var fn] [x]]))
   ; a call of libc's f, declared as gcc has it if nothing else is
   (licall ps f as) (peep (ps 'sigs) f () ? 0 (pin (ps 'sigs) f (libsig ps f)), ['call ['var f] as])
   ; x bound once to a fresh local of its own type, k's form laid on it, of type ty
   (bitmp ps x k ty)
    (: tx (ptype ps x) n (1 + peep ps 'bitn 0) t "__bi_\(n)"
       (!tx ? () (pin ps 'bitn n, ['sexpr [['decl [[t (pdecay (qbare tx)) x]]]] (k ['var t]) ty])))
   (bitmp2 ps x y ct k ty)
    (: n (1 + peep ps 'bitn 0) a "__bi_\(n)a" b "__bi_\(n)b"
       (pin ps 'bitn n,
        ['sexpr [['decl [[a ct ['cast ct x]] [b ct ['cast ct y]]]]] (k ['var a] ['var b]) ty]))
   ; clrsb: the leading bits that copy the sign, past it
   (bicrs ps x st ut cz)
    (bitmp ps ['cast st x]
       (t \ ['call ['var cz] [['bin '| ['bin 'shl ['cast ut ['bin '^ t ['bin 'shr t ['num (tbits (ptm ps) st - 1)]]]]
                                         ['num 1]] ['num 1]]]])
       'int)
   (bipar pc x) ['bin '& ['call ['var pc] [x]] ['num 1]]
   ; gcc's small builtins laid as C: typed overflow, carries, bit counts over any width, the
   ; type class, the classification and comparison macros, infinities and roundings -> form | ()
   (bism ps n as)
    (: tm (ptm ps) na #as x (two? as ? <as)
       ll (canon ps '(long long)) ull (canon ps '(unsigned long long)) ld (canon ps '(long double))
       cy (peep bicy n ())
       rd (peep biround n ())
       sfx (snip n (#n - 1) #n @ "f" "f" "l" "l" _ "")
       fty (sfx @ "f" 'float "l" ld _ 'double)
       (gw x) (qbare (ptype ps x))
       (? (two? cy && <cy != 'addc && <cy != 'subc && na = 3)
           (canon ps >cy @ T ['call ['var "__builtin_\(<cy)_overflow"] [['cast T (as 0)] ['cast T (as 1)] (as 2)]])
          (two? cy && elem <cy '(addc subc) && na = 4)
           (: T (canon ps >cy) ov ['var (<cy = 'addc ? "__builtin_add_overflow" "__builtin_sub_overflow")]
              m (1 + peep ps 'bitn 0) sv "__bi_\(m)s" cv "__bi_\(m)c"
              (pin ps 'bitn m,
               ['sexpr [['decl [[sv T ['cast T ['num 0]]]]]
                        ['decl [[cv 'int ['call ov [(as 0) (as 1) ['addr ['var sv]]]]]]]
                        ['expr ['asn ['deref (as 3)]
                                 ['cast T ['bin '| ['var cv] ['call ov [['var sv] (as 2) ['addr ['var sv]]]]]]]]]
                  ['var sv] T]))
          ; intmax_t is long long
          (na = 1 && 4 < #n && snip n (#n - 4) #n = "imax")
           (snip n 0 (#n - 4) @ b
              (? (b = "parity") (bipar "__builtin_popcountll" x)
                 (b = "clrsb") (bicrs ps x ll ull "__builtin_clzll")
                 ['call ['var "__builtin_\(b)ll"] as]))
          (na = 1 && elem n ["clrsb" "clrsbl" "clrsbll"])
           (n @ "clrsb" (bicrs ps x 'int 'uint "__builtin_clz")
                "clrsbl" (bicrs ps x 'long 'ulong "__builtin_clzl")
                _ (bicrs ps x ll ull "__builtin_clzll"))
          ; the type-generic bit counts: the narrowest of int, long and long long that holds x
          (0 < na && na < 3 && elem n ["clzg" "ctzg" "popcountg" "parityg" "clrsbg" "ffsg"])
           (: tx (gw x) w (ity? tx ? (tbits tm tx) 0)
              sx (? (w <= tbits tm 'int) "" (w <= tbits tm 'long) "l" "ll")
              bt (sx @ "" 'uint "l" 'ulong _ ull) st (sx @ "" 'int "l" 'long _ ll)
              d (tbits tm bt - w)
              sgn (elem n ["clrsbg" "ffsg"])
              (? (w = 0 || 64 < w || tx = 'bool) (clblame "__builtin_\(n) wants an integer of 64 bits or fewer")
                 (sgn ? (tusg? tx) !(tusg? tx)) (clblame "__builtin_\(n) wants \(sgn ? "a signed" "an unsigned") integer")
                 (n = "popcountg") ['call ['var "__builtin_popcount\(sx)"] [['cast bt x]]]
                 (n = "parityg") (bipar "__builtin_popcount\(sx)" ['cast bt x])
                 (n = "ffsg") ['call ['var "__builtin_ffs\(sx)"] [['cast st x]]]
                 (n = "clrsbg") ['bin '- (bicrs ps x st bt "__builtin_clz\(sx)") ['num d]]
                 (: f (t \ (n = "clzg" ? ['bin '- ['call ['var "__builtin_clz\(sx)"] [['cast bt t]]] ['num d]]
                                         ['call ['var "__builtin_ctz\(sx)"] [['cast bt t]]]))
                    (na = 1 ? (f x) (bitmp ps x (t \ ['cond t (f t) (as 1)]) 'int)))))
          (n = "classify_type" && na = 1) ['num (bicty ps (gw x))]
          (n = "fpclassify" && na = 6)
           (bitmp ps (bifc ps (as 5) () ())
              (k \ (: (is i) ['bin 'eq k ['num i]]
                      ['cond (is 0) (as 0) ['cond (is 1) (as 1) ['cond (is 2) (as 4) ['cond (is 3) (as 3) (as 2)]]]]))
              'int)
          (n = "isinf_sign" && na = 1)
           (bisuf (gw x) @ f
              (bitmp ps x (t \ ['cond ['bin 'eq (bifc ps t f ()) ['num 1]] ['cond (bifc ps t f 1) ['num -1] ['num 1]] ['num 0]])
                 'int))
          (na = 2 && elem n (keys bicmp)) ['bin (bicmp n) (as 0) (as 1)]
          (na = 2 && elem n ["islessgreater" "isunordered"])
           (qbare (ptype ps ['bin '+ (as 0) (as 1)]) @ ct
              (bitmp2 ps (as 0) (as 1) (ct ? ct 'double)
                 (a \ b \ (n = "isunordered" ? ['bin '| ['bin 'ne a a] ['bin 'ne b b]]
                                              ['bin '| ['bin 'lt a b] ['bin 'gt a b]]))
                 'int))
          (na = 0 && elem n ["huge_val" "huge_valf" "huge_vall" "inff" "infl"])
           (: c ['call ['var "__builtin_inf"] ()]
              (? (elem n ["huge_valf" "inff"]) ['cast 'float c] (elem n ["huge_vall" "infl"]) ['cast ld c] c))
          (na = 1 && two? rd)
           (: T (rd 0 @ "i" 'int "l" 'long _ ll) ['cast T (licall ps "\(rd 1)\(rd 2)" as)])
          (na = 2 && elem n ["powi" "powif" "powil"]) (licall ps "pow\(sfx)" [(as 0) ['cast fty (as 1)]])
          (na = 1 && elem n ["cexpi" "cexpif" "cexpil"])
           (: cty (? (sfx = "f") '(struct "__cplx_float") (sfx = "l" && pldw? ps) (pcxl ps) '(struct "__cplx_double"))
              (bitmp ps ['cast fty x]
                 (t \ ['clit cty ['init [(licall ps "cos\(sfx)" [t]) (licall ps "sin\(sfx)" [t])]]]) cty))
          (n = "expect_with_probability" && na = 3) ['call ['var "__builtin_expect"] [(as 0) (as 1)]]
          (0 < na && na < 3 && (n = "speculation_safe_value" || 23 < #n && snip n 0 23 = "speculation_safe_value_")) x
          (n = "bswap128" && na = 1)
           (bitmp ps ['cast 'u128 x]
              (t \ (: (sw v) ['cast 'u128 ['call ['var "__builtin_bswap64"] [['cast ull v]]]]
                      ['bin '| ['bin 'shl (sw t) ['num 64]] (sw ['bin 'shr t ['num 64]])]))
              'u128)
          (n = "FUNCTION" && na = 0) ['str (string? (ps 'fnname) ? (ps 'fnname) "")]
          ()))
   ; gcc's type_class for an expression's type: an enum's is an int's, as gcc's
   (bicty ps t)
    (? !t -1 (t = 'void) 0 (t = 'bool) 4 (ity? t) 1 (ptr? t || arr? t || fn? t) 5
       (elem t ['float 'double 'ldouble 'half 'bf16]) 8 (cplxty? t) 9
       (stru? t) (peep (ps 'utag) <>t () ? 13 12)
       -1)
   (libfwd? s) (10 < #s && snip s 0 10 = "__builtin_")
   (ppostfrom ps e0 ts0)
    (: (more e ts2)
              (? (peekp ts2 "(")                     ; the head is any postfix expr
                  (pargs ps >ts2 () @ ra
                     (two? ra ? (more (pcall ps e <ra) <>ra) [() ()]))
                 (peekp ts2 "[")
                  (thenw (pexpr ps >ts2) "]" @ ri
                     (two? ri ? (more ['deref ['bin '+ e <ri]] <>ri) [() ()]))
                 (peekp ts2 ".")
                  (>ts2 @ t2
                     (idat? t2 ?
                        (more ['dot e (tkv <t2)] >t2)
                        [() ()]))
                 (peekp ts2 "->")
                  (>ts2 @ t2
                     (idat? t2 ?
                        (more ['dot ['deref e] (tkv <t2)] >t2)
                        [() ()]))
                 (peekp ts2 "++") (more ['post e 1] >ts2)
                 (peekp ts2 "--") (more ['post e -1] >ts2)
                 [e ts2])
       m (more e0 ts0)
       (two? <m ? m))
   ; ++x desugars by duplicating x, evaluating the lvalue twice: fine for a calm one, which
   ; keeps gen's lanes (bitfield, pair, wide, all of which `post` refuses); else `post` takes
   ; the address once. `op=` goes the same way, to pasn's ('rmw ..).
   (calm? e)
    (atom? e ? 1
       (<e @ k
          (? (elem k '(var num flo str szof)) 1
             (elem k '(deref addr dot)) (calm? <>e)
             (elem k '(un cast)) (calm? <>>e)
             (k = 'bin) (calm? <>>e && calm? <>>>e)
             ())))
   (preop lv step)
    (: op (step < 0 ? '- '+)
       (calm? lv ? ['asn lv ['bin op lv '(num 1)]]
          ['bin op ['post lv step] '(num 1)]))
   ; gcc's `a ?: b` reads a once: a pure a repeats, anything else takes a temp in a sexpr
   (elvpure? e)
    (e @ (('num || 'flo || 'flq || 'str || 'var || 'szof || 'bcp) . _) 1
         (('un || 'cast) _ x) (elvpure? x)
         (('deref || 'addr) x) (elvpure? x)
         ('dot x _) (elvpure? x)
         ('bin _ a b) (elvpure? a && elvpure? b)
         (('land || 'lor) a b) (elvpure? a && elvpure? b)
         ('cond c a b) (elvpure? c && elvpure? a && elvpure? b)
         ())
   (pelvis ps a b)
    (elvpure? a ? ['cond a a b]
       (: ty (ptype ps a)
          ty2 (ptype ps ['cond a a b])
          n (1 + peep ps 'elvn 0)
          _ (pin ps 'elvn n)
          t "__elvis_\(n)"
          (!ty || !ty2 ? ()
             ['sexpr [['decl [[t (pdecay ty) a]]]] ['cond ['var t] ['var t] b] ty2])))
   ; the doors: c.y's grammar, laid in cx-door by cgram.l
   (pexpr ps ts) ((cx-door 'parse) ps ts 'expr)
   (pasn ps ts) ((cx-door 'parse) ps ts 'asn)
   (pcond ps ts) ((cx-door 'parse) ps ts 'cond)
   (pblock ps ts) ((cx-door 'parse) ps ts 'blk)

   ; a file-scope name types in its own initializer (typeof, sizeof), C11 6.2.1p7
   (gpinit ps nm ty ts) (: old (peep (ps 'globals) nm 'none)
                           _ (pin (ps 'globals) nm ty)
                           r (pinit ps ts)
                           (old = 'none ? (pull (ps 'globals) nm 0) (pin (ps 'globals) nm old), r))
   ; an initializer: an assignment-expr or ('init (item..)), an item plain | ('dfield name
   ; init) | ('didx n init). dbuild nests a designator chain (.a.b = v, C99 6.7.9), coalescing
   ; the chains that share a head into one sub-init, else the later would zero the earlier's
   ; members (.r.t = 1, .p = 3, .r.s = 5 keeps r.t).
   (pinit ps ts)
    (peekp ts "{" ?
        (: (items ts2 acc)
            (peekp ts2 "}" ? [['init (dbuild (rev acc))] >ts2]
               (: it (pinititem ps ts2)
                  (rcat l a) (atom? l ? a (rcat >l (<l . a)))
                  (atom? it ? ()
                     (: es <it ts3 <>it
                        (? (peekp ts3 ",") (items >ts3 (rcat es acc))
                           (peekp ts3 "}") [['init (dbuild (rev (rcat es acc)))] >ts3]
                           ())))))
           (items >ts ()))
       ; a scalar initializer that folds is its number (globals demand it)
       (pasn ps ts @ r
          (atom? r ? ()
             [(ifold ps <r) <>r])))
   ; an initializer item that folds is its number: a sun-sized fold, or a negated float literal,
   ; -0.0 keeping its sign
   (ifold ps e)
    (cfold (ptm ps) e @ v
       (? (cint? v) ['num v]
          (<e = 'un && <>e = 'neg && <<>>e = 'flo) ['flo (-1.0 * <><>>e)]
          e))
   ; scini: a scalar's initializer may stand in braces, `int x = {0};` (C11 6.7.9p11).
   ; fillarr: a `[]` bound completes from the initializer (6.7.9p22), else the type stands
   (scini ty ini)
    (? (arr? ty || stru? ty || varr? ty) ini
       (ini @ ('init (x)) (two? x && elem <x '(dfield didx init) ? ini x)   ; one level: {{0}} is not a scalar's
              ini))
   ; a complex static's unbraced initializer meets its type, so it lays: a real x is {x, 0},
   ; another complex clit's parts are cast (an automatic one converts in lo)
   (cxini ps ty x)
    (: b (cxb ty) t (two? x && <x != 'init ? (qbare (ptype ps x)))
       (? (!t || t = ty) x
          (cplxty? t && (x @ ['clit _ ['init [a c]]] (elvpure? a && elvpure? c) _ ()))
           (<>>x @ ['init [a c]] ['clit ty ['init [['cast b a] ['cast b c]]]])
          (ity? t || elem t ['float 'double 'ldouble 'half 'bf16]) (cxwrap ty ['cast b x])
          x))
   ; a wide literal laid in an array of another element width: C's constraint (6.7.9p15)
   (wlitw? ps ty ini) (arr? ty && !(ptr? <>ty) && two? ini && <ini = 'clit && arr? <>ini && tsz ps <>ty != tsz ps <><>ini)
   (wlitbad _) (clblame "a wide literal initializes an array of another element width")
   (fillarr ps ty ini)
    (arr? ty && <>>ty = 0 && charm? (initcount ps <>ty ini) ?
       ['arr <>ty (initcount ps <>ty ini)] ty)
   ; fills: the plain items one `ty` takes with its braces elided (6.7.9p20), answering the
   ; rest: a scalar one, an aggregate its members, a union its first, a char array a string.
   ; an incomplete tag or a [0] bound takes nothing, which stops the caller's walk
   (uni? ps ty) (stru? ty && peep (ps 'utag) <>ty 0)
   (chart? ty) (elem ty '(char schar cchar uchar))
   (fills ps ty items)
    (? (atom? items) items
       (arr? ty)
        (chart? <>ty && two? <items && <<items = 'str ||
         !(ptr? <>ty) && two? <items && <<items = 'clit && arr? <><items ? >items   ; a string / wide literal is the array
           (: (go n l) (!(0 < n) || atom? l ? l (go (n - 1) (fills ps <>ty l)))
              (go <>>ty items)))
       (stru? ty)
        (: e (peep (ps 'stag) <>ty 0)
           fs (two? e ? <e)
           (uni? ps ty ? (two? fs ? (fills ps <>><fs items) items)
              (foldl (l \ f \ fills ps <>>f l) items fs)))
       >items)
   ; initcount: the elements an initializer implies for a [] bound: a string its bytes + NUL,
   ; a brace list the highest index reached, () if nothing; an elided run counts fills' walks
   ; (int a[][2] = {1,2,3,4} is 2 rows)
   (allplain? items) (foldl (ok \ it \ ok && !(elem <it '(init didx dfield))) 1 items)
   (initcount ps elt ini)
    (? (two? ini && <ini = 'str) (#<>ini + 1)
       ; a wide literal (a bounded clit-of-array after the desugar): its own bound
       (two? ini && <ini = 'clit && arr? <>ini && !(ptr? elt)) <>><>ini
       (two? ini && <ini = 'init)
        (<>ini @ items
           ; { "s" } sizing a char array (6.7.9p14) counts the string, unless elt is a pointer
           (? (two? items &&
               atom? >items &&
               two? <items && <<items = 'str && !(ptr? elt))
               (#<><items + 1)
              (two? items &&                            ; { L"s" }: p14's wide twin
               atom? >items &&
               two? <items && <<items = 'clit && arr? <><items && !(ptr? elt))
               <>><><items
              ((arr? elt || stru? elt) && two? items && allplain? items)
               (: (rows l n) (atom? l ? n
                                 (fills ps elt l @ r (r = l ? n (rows r (n + 1)))))
                  (rows items 0))
               (: (go l i mx)
                   (atom? l ? mx
                      (: it <l
                         ci (<it = 'didx ? <>it i)
                         (go >l (ci + 1) (mx < ci + 1 ? (ci + 1) mx))))
                  (go items 0 0))))
       ())
   ; a designator path: (.name | [const-expr])+ then `=` -> ((('f name)|('i n)..) rest) | ()
   (pdesigs ps ts acc)
    (? (peekp ts ".")
        (>ts @ t2
           (!(idat? t2) ? ()
              (pdesigs ps >t2 (['f (tkv <t2)] . acc))))
       (peekp ts "[")
        (pexpr ps >ts @ er                         ; any const-expr
           (? (atom? er) ()
              (peekp <>er "...")                     ; gcc's range designator: one item per index
               (: e2 (thenw (pexpr ps ><>er) "]")
                  n (cfold (ptm ps) <er)
                  m (two? e2 ? (cfold (ptm ps) <e2))
                  (? (atom? e2) ()
                     !(charm? n && charm? m) ()
                     (pdesigs ps <>e2 (['r n m] . acc))))
              (: r2 (want <>er "]")
                 n (cfold (ptm ps) <er)
                 (? (atom? r2) () (charm? n) (pdesigs ps r2 (['i n] . acc)) ()))))
       (atom? acc) ()
       (want ts "=" @ r
          (two? r ? [(rev acc) r])))
   ; dbuild folds (path value) pairs (path () plain) into 'dfield/'didx items, one nested
   ; init per consecutive same-head run. tb counts the pairs each head opens: a head named once
   ; (a range designator's every index) has a window of one, without span's walk
   (dbuild prs) (dbuild1 (foldl (t \ pv \ two? <pv ? (pin t <<pv (peep t <<pv 0 + 1)) t) {} prs) prs)
   (dbuild1 tb prs)
    (atom? prs ? ()
       (: pv <prs path <pv v <>pv
          (atom? path ? (v . dbuild1 tb >prs)
             (: h <path dh (<h = 'f ? 'dfield 'didx)
                (hd? p) (two? <p && <<p = h)
                ; the window: through the last pair headed h before a plain item, whose
                ; place the merged member takes, so a plain item after it goes on from there
                (span l i last) (atom? l || atom? <<l ? last (span >l (i + 1) (hd? <l ? i last)))
                n (tb h = 1 ? 1 (span >prs 1 0 + 1))
                win (take n prs)
                gr (map (p \ [><p <>p]) (filter hd? win))
                ; a whole value for the head overrides all the run laid before it (6.7.9p19)
                (fromleaf l k) (atom? l ? k (fromleaf >l (atom? <<l ? l k)))
                subs (fromleaf gr gr)
                lf (atom? <<subs)
                ; plain items after a chain into h go on inside what it reached (6.7.9p17): they ride
                ; in h's parts, and gen hands back the ones h has no room for
                rest (drop n prs)
                (plains l) (l @ (q . u) (atom? <q ? (q . plains u) ()) _ ())
                tail (two? ><(win (n - 1)) ? (plains rest) ())
                ; ..and parts after a whole value lay over it: a node of parts opens on ('merge), which
                ; gen folds into whatever the member holds by then, a whole value here or one laid earlier
                parts ((lf ? >subs subs) + tail)
                nodes ((lf ? [[dh <>h <>(<subs)]] ()) + (two? parts ? [[dh <>h ['init ('(merge) . dbuild parts)]]] ()))
                (dbuild1 tb (filter (p \ !(hd? p)) win) + nodes + dbuild1 tb (drop #tail rest))))))
   ; -> (((path value)..) rest) | (): a range designator is one item per index, taken alone
   ; and on an array only, as gcc does, capped at 64k items so a runaway bound refuses
   (rng1? p) (two? p && atom? >p && two? <p && <<p = 'r)
   (rexp lo hi v acc) (hi < lo ? (rev acc) (rexp (lo + 1) hi v ([[['i lo]] v] . acc)))
   (pinititem ps ts)
    (? (peekp ts "." || peekp ts "[")
        (pdesigs ps ts () @ dr
           (atom? dr ? ()
              (: v (pinit ps <>dr)
                 pth <dr
                 (? (atom? v) ()
                    (rng1? pth)
                     (: lo <><pth hi <>><pth
                        (? (hi < lo) (blame ts "an empty range designator")
                           (65536 < hi - lo) (blame ts "range designator too wide")
                           [(rexp lo hi <v ()) <>v]))
                    [[[pth <v]] <>v]))))
       ; gcc's obsolete `name: v`, the designator `.name = v`
       (idat? ts && peekp >ts ":")
        (pinit ps >>ts @ v (two? v ? [[[[['f (tkv <ts)]] <v]] <>v]))
       (pinit ps ts @ v
          (two? v ? [[[() <v]] <>v])))

   ; a constant-expression folder: an integer | () when not constant. it folds C's way: each
   ; value in its type, operands meeting by puac (-1 < 1u is 0), results wrapping to their
   ; width, an unsigned answer never negative. tm is the type model.
   (cint? x) (charm? x || sun? x)
   ; an enum constant as an operand: int when it fits, then uint, then the first of long and long long
   ; an enumerator: its enum's type, else (in its own list, or an int enum) its value's
   (enumnum ps nm v)
    (: tm (ptm ps)
       (? (peep (ps 'etys) nm ()) ['cast (ps 'etys nm) ['num v]]
          (!(charm? v) || sfits v (tmint tm)) ['num v]
          (0 < v && v < 2 ** (8 * tmint tm)) ['cast 'uint ['num v]]
          (!(tmwll? tm)) ['num v]
          ['cast (sfits v (tmlong tm) ? 'long 'llong) ['num v]]))
   (ity? ty) (bint? ty || elem (ebase ty) '(bool char schar cchar uchar short ushort int uint long ulong llong ullong i128 u128))
   (tbits tm ty) (bint? ty ? (ty 1) (ebase ty @ 'bool 1 ('char || 'schar || 'cchar || 'uchar) 8 ('short || 'ushort) 16 ('int || 'uint) (8 * tmint tm)
                        ('long || 'ulong) (8 * tmlong tm) ('i128 || 'u128) 128 (8 * tmll tm)))
   ; v as a value of ty (C11 6.3.1.3): an unsigned type is v modulo its width, a signed one
   ; that residue re-signed, _Bool a compare with 0
   (wrapt tm ty v)
    (ty = 'bool ? (v = 0 ? 0 1)
       (: n (tbits tm ty) m (v & ((2 ** n) - 1))
          (biu? ty || m < (2 ** (n - 1)) ? m (m - (2 ** n)))))
   ; a bit builtin's name -> (op operand-type) | ()
   (bltab tm nm)
    (nm @ "__builtin_bswap16" '(bswap ushort) "__builtin_bswap32" ['bswap (tmint tm = 2 ? 'ulong 'uint)]
          "__builtin_bswap64" ['bswap (tmlong tm = 8 ? 'ulong 'ullong)]
          "__builtin_clz" '(clz uint) "__builtin_clzl" '(clz ulong) "__builtin_clzll" '(clz ullong)
          "__builtin_ctz" '(ctz uint) "__builtin_ctzl" '(ctz ulong) "__builtin_ctzll" '(ctz ullong)
          "__builtin_popcount" '(pop uint) "__builtin_popcountl" '(pop ulong)
          "__builtin_popcountll" '(pop ullong)
          "__builtin_ffs" '(ffs uint) "__builtin_ffsl" '(ffs ulong) "__builtin_ffsll" '(ffs ullong)
          ())
   (bctz v) (v & 1 = 1 ? 0 (1 + bctz (v >> 1)))
   (bpop v) (v = 0 ? 0 ((v & 1) + bpop (v >> 1)))
   (bswp v n) (n = 0 ? 0 ((v & 255) * (2 ** (8 * (n - 1))) + bswp (v >> 8) (n - 1)))
   ; v already in ty, unsigned -> (value type) | (); clz and ctz of 0 are undefined, no fold
   (bfold tm op ty v)
    (op @ 'bswap [(bswp v (tbits tm ty // 8)) ty]
          'clz (v = 0 ? () [(tbits tm ty - bitlen v) 'int])
          'ctz (v = 0 ? () [(bctz v) 'int])
          'pop [(bpop v) 'int]
          'ffs [(v = 0 ? 0 (bctz v + 1)) 'int]
          ())
   ; an int where it fits, else the long that holds it (llong on ilp32)
   (sfits n w) (: h (2 ** (8 * w - 1)) (-h <= n && n < h))
   (numt tm n) (? (sfits n (tmint tm)) 'int
                   (tmlong tm = 8) (n < (2 ** 63) ? 'long 'ulong)
                   (sfits n (tmlong tm)) 'long
                   (n < (2 ** 63) ? 'llong 'ullong))
   ; a const float expression -> its gem | 'bad; gen.l's ffold is the image-time twin
   (fcfold tm e) (atom? e ? 'bad (cfold tm e @ iv (cint? iv ? (0.0 + iv) (fcfold1 tm e))))
   ; e's double once cfold has said it is no integer: a cast's fold asks this of its operand, its
   ; own cfold of it already made, so a tower of casts folds each level once
   (fcfold1 tm e)
    (atom? e ? 'bad
          (? (<e = 'flo) (0.0 + <>e)
             (<e = 'flq) (0.0 + cflo <>e)
             (<e = 'cast) (elem <>e '(double float ldouble) ? (fcfold tm <>>e) 'bad)
             (<e = 'un) (fcfold tm <>>e @ v
                           (? (v = 'bad) 'bad (<>e = 'neg) (0.0 - v) 'bad))
             (<e = 'bin)
              (: op <>e a (fcfold tm <>>e) b (fcfold tm <>>>e)
                 (? (a = 'bad || b = 'bad) 'bad
                    (op = '+) (a + b) (op = '-) (a - b) (op = '*) (a * b)
                    (op = '/) (b = 0.0 ? 'bad (a / b))
                    'bad))
             'bad))
   (cfold tm e) (cfty tm e @ r (two? r ? <r))
   ; e has a float type by its form alone: a float literal or cast, or arithmetic over one
   (fty? e)
    (e @ (('flo || 'flq) . _) 1
         ('cast t _) (0 < fk t)
         ('un 'neg x) (fty? x)
         ('bin op a b) (elem op '(+ - * /) && (fty? a || fty? b))
         0)
   ; an object read where every fold must evaluate it, an operand of a cast, a un or a bin: no
   ; fold of e can answer, so cfty, ffty and fcfold1 need not each descend to say so again
   (cfno? e)
    (e @ ('var . _) 1
         (('cast || 'un) _ x) (cfno? x)
         ('bin _ a b) (cfno? a || cfno? b)
         0)
   ; a finite double truncated toward zero, exactly at any size: past ceil's reach, an integral
   ; double halves exactly. an infinity or nan (undefined in C) takes ceil's answer, never halving
   (ftrunc x) (? !(x - x = 0.0) (ceil (x // 1))
                 (: a ((x < 0.0 ? (0.0 - x) x) // 1) t (fint a) (x < 0.0 ? (0 - t) t)))
   (fint t) (t < 4611686018427387904.0 ? (ceil t) (2 * fint (t / 2.0)))
   ; ('call ('var "strlen") (('str s))) -> the bytes before s's first nul, else ()
   (litlen e)
    (? (atom? e || <e != 'call || e 1 != ['var "strlen"]) ()
       (: as (e 2) a (two? as ? <as)
          (? (two? as && atom? >as && two? a && <a = 'str)
             (: s (a 1) (z i) (i < #s && s i != 0 ? (z (i + 1)) i) (z 0)))))
   ; ('str s), ('bin + ('str s) i) or its mirror -> (byte char) | (); a byte past 127 wants the
   ; model's plain char
   (strat tm p)
    (: (at s i) (? !(charm? i && 0 <= i && i <= #s) () (: b (i = #s ? 0 (s i)) ch (tmch tm)
                                                          (? (b < 128) [b (ch = () ? 'char ch)] (ch != ()) [(wrapt tm ch b) ch])))
       (lit? x) (two? x && <x = 'str)
       (? (atom? p) ()
          (<p = 'str) (at (p 1) 0)
          (!(<p = 'bin && p 1 = '+)) ()
          (: a (p 2) b (p 3) l (lit? a ? a (lit? b ? b)) r (lit? a ? (cfty tm b) (lit? b ? (cfty tm a)))
             (two? l && two? r ? (at (l 1) <r)))))
   ; -- floats in a constant: e -> (b ty) | (), b the value's bits in ty's IEEE format, each
   ; operation lex.l's exact one rounded once (fwop); one past finite folds nothing. an integer
   ; operand rides as its (n ity)
   (fk ty) (ty @ 'ldouble 3 'double 2 'float 1 0)
   (cffmt tm ty) (ty @ 'float [23 8] 'double (tmdbl tm = 4 ? [23 8] [52 11])
                       'ldouble (tmld tm @ 'f80 [63 15] 'f128 [112 15] 'f64 [52 11] _ (cffmt tm 'double)) _ ())
   ; an operand's exact [n d], d > 0, or the atom 'inf or 'ninf (fx's '-inf reads as a pair);
   ; () for a nan
   (cfrat tm v) (? (fk <>v = 0) [<v 1] (: fw (cffmt tm <>v) r (fx <v <fw <>fw) (? (r = 'nan) () (r = '-inf) 'ninf r)))
   (cfinf? q) (q == 'inf || q == 'ninf)
   ; two such values ordered -> -1 | 0 | 1
   (cford p q) (? (p == q && cfinf? p) 0 (p == 'ninf || q == 'inf) -1 (p == 'inf || q == 'ninf) 1
                  (: l (<p * <>q) m (<q * <>p) (l < m ? -1 (l = m ? 0 1))))
   ; an operand as ty's bits, rounded once
   (cfcv tm ty v)
    (: fw (cffmt tm ty) f <fw w <>fw
       b (? (<>v = ty) <v
            (: r (cfrat tm v) sg (fk <>v = 0 ? (<v < 0 ? 1 0) (: sf (cffmt tm <>v) (fsgn <v <sf <>sf)))
               (? (two? r) (fround sg (abs <r) <>r f w) (cfinf? r) (finf (r == 'ninf ? 1 0) f w))))
       (b != () && fx b f w != 'nan ? b))
   ; a finite double's exact [n d], d a power of 2: doubling is exact. lex.l's fexactw wants
   ; gen's fbits, which the parse lacks
   (cfdrat x) (? !(x - x = 0.0 || x - x = 0) ()
                 (: (go y k) (: t (ftrunc y) (0.0 + t = y || t = y ? [t (2 ** k)] (go (y * 2.0) (k + 1)))) (go x 0)))
   (cfval tm e) (cfvalr tm e (cfty tm e))
   (cfvalr tm e r) (two? r ? r (ffty tm e))
   ; a float literal or a cast to a float type somewhere in e: else no float folds, and ffty
   ; answers at once
   (fhas? e) (? (atom? e) 0 (elem <e '(flo flq)) 1 (<e = 'cast && 0 < fk <>e) 1 (any fhas? >e))
   (ffty tm e) (fhas? e ? (ffty1 tm e))
   ; a finite (b ty) | ()
   (cfin tm b ty) (: fw (cffmt tm ty) (b != () && two? (fx b <fw <>fw) ? [b ty]))
   ; ..or an infinity: a conversion past range is one (Annex F), where an operation's overflow is no constant
   (cfinf tm b ty) (: fw (cffmt tm ty) (b != () && fx b <fw <>fw != 'nan ? [b ty]))
   (ffty1 tm e)
    (? (atom? e) ()
       ; a literal past its type's range is an infinity, as gcc and clang read it
       (<e = 'flo) (: fw (cffmt tm 'double) x <>e r (cfdrat x)
                      (cfinf tm (? (two? r) (fround (<r < 0 ? 1 0) (abs <r) <>r <fw <>fw)
                                   (x = x && 0.0 < x) (finf 0 <fw <>fw) (x = x && x < 0.0) (finf 1 <fw <>fw))
                             'double))
       (<e = 'flq) (? (atom? <>e) () (: fw (cffmt tm 'ldouble) (cfinf tm (cflow <>e <fw <>fw) 'ldouble)))   ; its digits
       (<e = 'cast) (? (fk <>e = 0) () (: r (cfval tm <>>e) (two? r ? (cfinf tm (cfcv tm <>e r) <>e))))
       (<e = 'un) (? (<>e != 'neg) () (: r (ffty tm <>>e) fw (cffmt tm <>r) (two? r ? [(<r ^ (1 << (<fw + <>fw))) <>r])))
       (<e = 'bin && elem <>e '(+ - * /))
        (: a (cfval tm <>>e) b (cfval tm <>>>e)
           ty (two? a && two? b ? (fk <>a < fk <>b ? <>b <>a))
           (? (fk ty = 0) ()
              ; an infinity out of finite operands is an overflow, no constant (6.6p4)
              (: fw (cffmt tm ty) x (cfcv tm ty a) y (cfcv tm ty b)
                 fin (x != () && y != () && two? (fx x <fw <>fw) && two? (fx y <fw <>fw))
                 (? (x = () || y = ()) () fin (cfin tm (fwop <fw <>fw <>e x y) ty) (cfinf tm (fwop <fw <>fw <>e x y) ty)))))
       ())
   ; a compare with a float side -> 0 | 1 | (); ra and rb are the sides' cfty
   (fcmp tm op a0 b0 ra rb)
    (: a (cfvalr tm a0 ra) b (cfvalr tm b0 rb)
       ty (two? a && two? b ? (fk <>a < fk <>b ? <>b <>a))
       (? (fk ty = 0) ()
          (: x (cfcv tm ty a) y (cfcv tm ty b)
             p (x = () ? () (cfrat tm [x ty])) q (y = () ? () (cfrat tm [y ty]))
             (? (p = () || q = ()) ()
                (: c (cford p q)
                   (op @ 'eq (c = 0) 'ne (c != 0) 'lt (c < 0) 'le (c <= 0) 'gt (0 < c) (0 <= c)))))))
   ; e as a condition -> 0 | 1 | (): nonzero is true, a float's too
   (ctru tm e) (: r (cfty tm e) f (two? r ? () (ffty tm e)) q (two? f ? (cfrat tm f))
                  (? (two? r) (<r != 0 ? 1 0) (two? q) (<q != 0 ? 1 0) (cfinf? q) 1))
   ; e -> (value type) | (), the value canonical in its type
   (cfty tm e)
    (: (wr ty v) [(wrapt tm ty v) ty]
       (? (atom? e || cfno? e) ()
          (<e = 'num) (cint? <>e ? [<>e (numt tm <>e)])
          ; arithmetic with a float operand has a float type: none of it is this fold's, and ffty
          ; reads the operands itself
          (<e = 'bin && !(elem <>e '(eq ne lt le gt ge)) && (fty? <>>e || fty? <>>>e)) ()
          (<e = 'bin)
           (: op <>e ra (cfty tm <>>e) rb (cfty tm <>>>e)
              (? (atom? ra || atom? rb)
                  (? (elem op '(eq ne lt le gt ge)) (: c (fcmp tm op <>>e <>>>e ra rb) (charm? c ? [c 'int])))
                 (elem op '(shl shr))                   ; the left operand's promoted type
                  (: ty (pprom tm <>ra) a (wrapt tm ty <ra) b <rb
                     (? !(0 <= b && b <= 256) ()
                        (op = 'shl) (wr ty (a * (2 ** b)))
                        (wr ty (a >> b))))
                 (: ty (puac tm <>ra <>rb)
                    a (wrapt tm ty <ra) b (wrapt tm ty <rb)
                    (op @ '+ (wr ty (a + b)) '- (wr ty (a - b)) '* (wr ty (a * b))
                          '/ (b = 0 ? () (wr ty (a // b)))
                          '% (b = 0 ? () (wr ty (a - (a // b) * b)))
                          '& (wr ty (a & b)) '| (wr ty (a | b)) '^ (wr ty (a ^ b))
                          'eq [(a = b ? 1 0) 'int] 'ne [(a = b ? 0 1) 'int]
                          'lt [(a < b ? 1 0) 'int] 'le [(a <= b ? 1 0) 'int]
                          'gt [(b < a ? 1 0) 'int] 'ge [(b <= a ? 1 0) 'int]
                          ()))))
          (<e = 'un)
           (cfty tm <>>e @ r
              (atom? r ? (? (<>e != 'not) () (: f (ffty tm <>>e) q (two? f ? (cfrat tm f)) (? (two? q) [(<q = 0 ? 1 0) 'int] (cfinf? q) [0 'int])))
                 (: ty (pprom tm <>r) v (wrapt tm ty <r)
                    (<>e @ 'neg (wr ty (0 - v)) 'bnot (wr ty (0 - v - 1))
                           'not [(v = 0 ? 1 0) 'int] ()))))
          (<e = 'cast)
           (: ty <>e r (cfty tm <>>e)
              ; C11 6.6p6: an integer cast may take a float constant -- an unfoldable array
              ; dim would read as a VLA in silence
              (? (two? r) (? (ity? ty) (wr ty <r)
                             (ptr? ty) (wr (tmptr tm = 8 ? 'ulong 'uint) <r)
                             (0 < fk ty) ()           ; a float is ffty's, rounded in its type
                             r)                       ; a type this fold does not know: the value rides
                 !(ity? ty) ()
                 (: t (ffty tm <>>e) q (two? t ? (cfrat tm t))
                    (? (two? q) (ty = 'bool ? [(<q = 0 ? 0 1) 'bool] (wr ty (<q // <>q)))
                       (two? t) ()
                       (fcfold1 tm <>>e @ f
                          (? (f = 'bad) ()
                             (ty = 'bool) [(f = 0.0 ? 0 1) 'bool]   ; to _Bool is a compare, never a truncation
                             (wr ty (ftrunc f))))))))           ; and every other one truncates toward zero
          ; a deferred __builtin_constant_p in a constant context: 1 if its operand folds, else 0
          (<e = 'bcp) (cfty tm <>e @ r (two? r ? [1 'int] [0 'int]))
          ; strlen of a literal, as gcc and clang fold it
          (charm? (litlen e)) [(litlen e) (tmsz tm)]
          ; a narrow literal's byte at a constant index, its nul included, as plain char
          (<e = 'deref) (strat tm <>e)
          ; the bit builtins over a constant fold, so one can label a case or size a bit-field
          (<e = 'call)
           (: h <>e as <>>e
              k (two? h && <h = 'var ? (bltab tm <>h))
              r (two? k && two? as && atom? >as ? (cfty tm <as))
              (atom? r ? () (bfold tm <k <>k (wrapt tm <>k <r))))
          ; land/lor are 3-element ('land l r); truthiness is != 0 (-1 && 1 == 1), a float's too.
          ; a left side that decides answers alone, the right never evaluated
          (elem <e '(land lor))
           (: a (ctru tm <>e) b (ctru tm <>>e) k (<e = 'land ? 0 1)
              (? (a = k) [k 'int] (charm? a && charm? b) [b 'int]))
          ; ('cond c a b): only the selected arm need be constant (C11 6.6). unless the other
          ; folds too its type is unknown, so only a value no conversion moves stands
          (<e = 'cond)
           (ctru tm <>e @ c
              (!(charm? c) ? ()
                 (: r (c = 0 ? (cfty tm <>>>e) (cfty tm <>>e))
                    o (c = 0 ? (cfty tm <>>e) (cfty tm <>>>e))
                    (? (atom? r) () (atom? o) (0 <= <r && <r < 2147483648 ? r ()) (wr (puac tm <>r <>o) <r)))))
          ()))
   ; an operand no constant expression may hold, outside what folds: an object or function,
   ; a call, an assignment, a comma. a literal, a sizeof, an object's address are not
   (ncop? tm e) (charm? (ctru tm e) ? 0 (ncop1 tm e))  ; a subtree that folds holds none
   (ncop1 tm e)
    (e @ (('num || 'flo || 'flq || 'str || 'szof || 'bcp) . _) 0
         ('cast _ x) (ncop? tm x || fover? tm e)
         ('un _ x) (ncop? tm x)
         ('deref x) (two? (strat tm x) ? 0 1)          ; a read of an object, but a literal's byte
         ('addr x) (ncopl? tm x)
         ('dot x _) (ncop? tm x)
         ('bin _ a b) (ncop? tm a || ncop? tm b || fover? tm e)
         (('land || 'lor) a b) (ncop? tm a || ncop? tm b)
         ('cond c a b) (ncop? tm c || ncop? tm a || ncop? tm b)
         1)
   ; a float operation over operands that fold, past its type's range (C11 6.6p4): an overflow
   ; or a division by zero
   (fover? tm e)
    (? !(fhas? e) 0
       (<e = 'cast) (0 < fk <>e && two? (cfval tm <>>e) && atom? (ffty tm e))
       (<e = 'bin) (: a (cfval tm <>>e) b (cfval tm <>>>e)
                      (elem <>e '(+ - * /) && two? a && two? b && 0 < fk <>a + fk <>b && atom? (ffty tm e)))
       0)
   ; ..under an address an object names its place, not its value: &g is gcc's constant
   (ncopl? tm e) (e @ ('var _) 0 ('dot x _) (ncopl? tm x) ('deref x) (ncop? tm x) (ncop? tm e))
   ; _Static_assert ( const-expr [, "message"] ) ; -> (('tdef) rest) | (). false fails the
   ; compile, and so does one over a non-constant operand; a constant this fold cannot reach
   ; passes. the message is optional (C23)
   (pstatic ps ts)
    (: r1 (want >ts "(")
       re (two? r1 ? (pcond ps r1))
       r2 (two? re ? (want <>re ","))
       r3 (strat? r2 ? >r2)
       r4 (? (two? r3) (want r3 ")")                ; the long form: expr, "message"
             (two? re) (want <>re ")") ())          ; ..and the short one: expr alone
       ; peek the `;` first: want answers () when it matched the last token
       (!(two? r4 && peekp r4 ";") ? ()
          (: v (ctru (ptm ps) <re)
             (? (v = 0) (blame r4 (strat? r2 ? "static assertion failed: \(tkv <r2)" "static assertion failed"))
                (!(charm? v) && ncop? (ptm ps) <re) (blame r4 "expression in static assertion is not constant")
                ['(tdef) >r4]))))
   (sassert? (tk . _)) (idv? tk "_Static_assert")

   ; decl := type [dtor [= asn] (, dtor [= asn])*] ;
   ; a local's __attribute__((cleanup(f))) comes off its tokens first, and the block gets
   ; ('cln name f id) after it; pcln lays the calls
   (pdecl ps ts) (clsplit ps ts @ sp (sp ? (pdecl ps sp) (pdecl1 ps ts)))
   ; ..one declaration as written: a for's init, which may hold only one
   (pdecl1 ps ts)
     (clstrip ts @ cs
       (? !<cs (pdecl0 ps ts)
          (<cs = 'many) (blame ts "more than one cleanup in one declaration")
          (: r (pdecl0 ps <>cs)
             d (two? r ? <r)
             es (two? d ? <>d)
             (? (atom? d) r
                ; the attribute trails the first declarator's name; in the specifiers it would clean all
                !(<d = 'decl && two? es && (atom? >es || <>>cs = <<es))
                 (blame <>r "a cleanup wants one automatic variable")
                (1 + peep ps 'clid 0 @ n
                   (pins ps 'clid n 'clfn 1 'clpend ['cln <<(<>d) <cs n],
                    r))))))
   ; several declarators with a cleanup read as one declaration each, specifiers respelled.
   ; -> the rewritten tokens | ()
   (clsplit ps ts)
    (: (cl? l) (? (atom? l) () (tp? <l ";") () (clgrp? l) 1 (cl? >l))
       ; up to the first depth-0 `,` -> (the tokens before it  the tail past it  the comma) | ()
       (cut l d acc)
        (? (atom? l) ()
           (d = 0 && tp? <l ";") ()
           (d = 0 && tp? <l ",") [(rev acc) >l <l]
           (tp? <l "(" || tp? <l "[" || tp? <l "{") (cut >l (d + 1) (<l . acc))
           (tp? <l ")" || tp? <l "]" || tp? <l "}") (cut >l (d - 1) (<l . acc))
           (cut >l d (<l . acc)))
       (? !(cl? ts) ()
          (cut ts 0 () @ c
             (? (atom? c) ()
                (pbty ps ts @ br
                   (? (atom? br) ()
                      (take (#ts - #(<>br)) ts @ sp
                         ; a cleanup in the specifiers would clean every declarator: pdecl1 refuses it
                         (any (t \ tp? t "{") sp || cl? sp || clgrp? (clat <c #sp) ? ()
                            (<c + [(<(c 2) . ";" . >>(c 2))] + sp + <>c)))))))))
   (clat l i) (? (atom? l) () (i = 0) l (clat >l (i - 1)))   ; the tail at token i
   (clp? l i s) (clat l i @ t (two? t && tp? <t s))
   (cli? l i s) (clat l i @ t (two? t && idv? <t s))
   (clgrp? l) (two? (clpick l))
   ; an __attribute__((..)) holding cleanup(f) among its items -> (f  the attribute without
   ; that item, () when it was the only one  the tokens past the attribute) | ()
   (clpick l)
    (: (cl1? it) (#it = 4 && (idv? <it "cleanup" || idv? <it "__cleanup__") && tp? (it 1) "("
                  && idat? (clat it 2) && tp? (it 3) ")")
       ; the items at depth 0 of the list, each its tokens, up to the closing `))`
       (items s d cur acc cm)
        (? (atom? s) ()
           (d = 0 && tp? <s ")") (two? >s && tp? <>s ")" ? [(rev (rev cur . acc)) cm s] ())
           (d = 0 && tp? <s ",") (items >s 0 () (rev cur . acc) <s)
           (tp? <s "(") (items >s (d + 1) (<s . cur) acc cm)
           (tp? <s ")") (items >s (d - 1) (<s . cur) acc cm)
           (items >s d (<s . cur) acc cm))
       (? !(cli? l 0 "__attribute__" && clp? l 1 "(" && clp? l 2 "(") ()
          (items (clat l 3) 0 () () () @ r
             (? (atom? r) ()
                (: its <r cm <>r cl <>>r ks (filter (it \ !(cl1? it)) its)
                   (#ks = #its - 1 ?
                      [(tkv (<(filter cl1? its) 2))
                       (#ks = 0 ? () (take 3 l + foldl (\ a it (a = () ? it (a + [cm] + it))) () ks + take 2 cl))
                       >>cl]
                      ()))))))
   ; over the first declarator, up to its `=` `,` or `;` -> (f-name | () | 'many  tokens
   ; the-word-before-the-attribute)
   (clstrip ts)
    (: (go l d acc f pv)
        (? (atom? l) [() ts]
           (d = 0 && (tp? <l ";" || tp? <l "=" || tp? <l ",")) (f ? [f (rev acc + l) pv] [() ts])
           (clpick l @ k
              (? (two? k) (go <>>k d (rev <>k + acc) (f ? 'many <k) (two? acc ? (tkv <acc)))
                 (tp? <l "(" || tp? <l "[" || tp? <l "{") (go >l (d + 1) (<l . acc) f pv)
                 (tp? <l ")" || tp? <l "]" || tp? <l "}") (go >l (d - 1) (<l . acc) f pv)
                 (go >l d (<l . acc) f pv))))
       (go ts 0 () () ()))
   (pdecl0 ps ts)
    (: br (pbty ps ts)
       stat (leadstatic? ps ts)                          ; block-scope `static` -> ('sdecl ..), laid in .bss
       ; block-scope `extern` declares the file-scope object: no slot, no local name
       ext (leadextern? ps ts)
       thr (leadthr? ps ts)
       regv (leadregister? ps ts)
       (atom? br ? ()
          (: base <br ts0 <>br
             lal (specasks ps ts)   ; an ask among the specifiers, every declarator's, and its typedef's
             sct (? !stat () (thr = 1) ".tdata" (secat? ts @ sc (string? sc ? sc (secat? (tyattr ts0)))))   ; a block static's section, past a tag body too
             (? (string? thr) (clblame thr)
                (thr && !stat && !ext) (clblame "a block's '_Thread_local' object is 'static' or 'extern'")
                (peekp ts0 ";") [['decl ()] >ts0]   ; a bare definition (struct S {..};)
                (: (one ts2)
                    (pdtora ps ts2 base <>lal @ dr
                       (atom? dr ? ()
                          (: name <<dr ty0 (qbare <><dr) oq (qof <><dr)
                             ; a VLA local: the decl site's slot index stamps the type (gen's
                             ; prescan keys by it); an initializer or a `static` refuses
                             ty (!(varr? ty0) ? ty0
                                   (peep ps 'vlan 0 @ ix
                                      (pin ps 'vlan (ix + 1),
                                       ty0 + [ix])))
                             ts30 (pattr <>dr)                 ; a trailing attribute
                             ; an asm label: `register T v asm("x0")`'s register rides fourth, for gen's
                             ; inline asm, and a static's symbol too; an extern's or a function's names
                             ; the file-scope symbol; an automatic's is ignored, as gcc and clang do
                             al (plab ts30)
                             ap (two? al && (regv || stat) ? al)
                             pinl0 (two? ap ? [<ap])
                             ; the ask past the type's own rides a fifth slot, the fourth () unless pinned
                             ask (max (max <lal (tdbase? ty base ? <>lal 0)) (pattpk ps <>dr 2))
                             pinl1 (talign ps ty < ask ? ((two? pinl0 ? pinl0 [()]) + [ask]) pinl0)
                             ; ..and a static's section a sixth, the slots before it padded
                             pinl2 (sct ? (take 2 (pinl1 + [() 0]) + [sct]) pinl1)
                             ; ..and the object's mask a seventh
                             pinl (0 < oq ? (take 3 (pinl2 + [() 0 ()]) + [oq]) pinl2)
                             ts3 (two? al ? (pattr <>al) ts30)
                             ; a block-scope function declaration: no storage, no slot; its sig
                             ; joins the table unless one is already on file
                             ; a fn type spells `f()` as `f(void)`, so only one with params is held
                             ((two? al && !regv && !stat && (ext || fn? ty) ? (pin (ps 'anames) name <al)),
                              (fn? ty && two? (fnps ty) ? (fsig ps name (fnsig ty))),
                              !(fn? ty) || peep (ps 'sigs) name () ? 0
                                (pin (ps 'sigs) name (fnsig ty)),
                             ; the name is in scope for every initializer after its declarator
                              pin (ps 'declaring) name 1,
                              (? (varr? ty && (stat || peekp ts3 "=")) ()
                                 (peekp ts3 "=")
                                 ; the name types in its own initializer (typeof(p), sizeof *p)
                                 (: old (peep (ps 'locals) name 'none)
                                    _ (pin (ps 'locals) name ty)
                                    r (pinit ps >ts3)
                                    (old = 'none ? (pull (ps 'locals) name 0) (pin (ps 'locals) name old),
                                     atom? r ? ()
                                       (<r @ ini
                                          (wlitw? ps ty ini ? (wlitbad 0)
                                             [([name (fillarr ps ty ini) (scini ty (stat && cplxty? ty ? (cxini ps (qbare ty) ini) ini))] + pinl) <>r]))))   ; [] local: infer size
                                 [([name ty ()] + pinl) ts3])))))
                   (more ts2 acc)
                    (one ts2 @ r
                       (? (atom? r) ()
                          ; a finished declarator is in scope for the ones after it, typeof
                          ; and sizeof included
                          (peekp <>r ",")
                           (: e <r nm <e old (peep (ps 'locals) nm 'none)
                              _ (fn? (e 1) ? 0 (pin (ps 'locals) nm (e 1)))
                              res (more ><>r (<r . acc))
                              (fn? (e 1) ? 0 (old = 'none ? (pull (ps 'locals) nm 0) (pin (ps 'locals) nm old)),
                               res))
                          (fn? <><r && peekp <>r "{") (blame <>r "nested function '\(<<r)' is not supported")
                          (: rest (want <>r ";")
                             es (filter (e \ !(fn? <>e)) (rev (<r . acc)))
                             ; extern entries hoist to the TU's top, for gen's global pass
                             (ext && two? es ?
                                (: ; one hiding a local names the file-scope object by an alias of
                                   ; its symbol, read in the name's stead to the block's end
                                   (xal e) (peep (ps 'locals) <e 'none @ ol
                                              (ol = 'none ? e
                                                 (: k (ps 'anon) al "\(<e)__X\(k)"
                                                    (pin ps 'anon (k + 1),
                                                     pin (ps 'anames) al (peep (ps 'anames) <e <e),
                                                     pin ps 'scopacc (['locals <e ol] . peep ps 'scopacc ()),
                                                     pull (ps 'locals) <e 0,
                                                     spin ps 'xren <e al,
                                                     (al . >e)))))
                                   xs (map xal es)
                                   (gox l) (atom? l ? 1
                                              (pin (ps 'globals) <<l <><l, (thr ? (pin (ps 'sects) <<l ".tdata")), gox >l))
                                   (pin ps 'hoist (['xdecl xs] . ps 'hoist),
                                    gox xs)),
                              two? rest ? [[(stat ? 'sdecl 'decl) (ext ? () es)] rest]))))
                   ; saved and put back: a declaration nests (a `for` init, a compound literal)
                   olddecl (ps 'declaring)
                   _ (pin ps 'declaring {})
                   res (more ts0 ())
                   (pin ps 'declaring olddecl,
                    res))))))

   ; asm [volatile] [goto] ( "template" [: outputs [: inputs [: clobbers [: labels]]]] ) ;
   ; the template in holo's neutral text, adjacent strings joined; operands ((constraint
   ; expr)..), clobbers (string..), labels (name..). -> (('asm tmpl outs ins clobs labs) rest) | ()
   (asmid? t) (two? t && tkk t = 'id &&
               elem (tkv t) '("asm" "__asm__" "__asm"))
   ; `volatile`, `inline` and `goto` in any order; inline means nothing here
   (asmqual? t) (? (tkk t = 'kw) (elem (tkv t) '(volatile inline goto))
                   (tkk t = 'id) (elem (tkv t) '("__volatile__" "__inline__" "__inline"))
                   ())
   ; `%[name]` -> the operand's number, in gcc's order: outputs, inputs, labels. a modifier
   ; keeps its place (`%l[name]`); an unmatched name is left for gen
   (anynm? l) (? (atom? l) () (string? <l) 1 (anynm? >l))
   (asmnm tmpl nms)
    (: n #tmpl
       (idx nm l k) (? (atom? l) () (<l = nm) k (idx nm >l (k + 1)))
       (rbr j) (? (n <= j) -1 (tmpl j = 93) j (rbr (j + 1)))
       (go i acc)
        (: md (i + 2 < n && alpha? (tmpl (i + 1)))     ; %c[ reads past the letter
           b (md ? (i + 2) (i + 1))
           (? (n <= i) acc
              (tmpl i = 37 && i + 1 < n && tmpl (i + 1) = 37) (go (i + 2) "\(acc)%%")
              (tmpl i = 37 && b < n && tmpl b = 91)
               (: e (rbr (b + 1))
                  nm (e < 0 ? () (snip tmpl (b + 1) e))
                  k (string? nm ? (idx nm nms 0))
                  (charm? k ? (go (e + 1) (acc + snip tmpl i b + show k))
                     (go (i + 1) (acc + string (tmpl i)))))
              (go (i + 1) (acc + string (tmpl i)))))
       (go 0 ""))
   (pasm ps ts st)
    (: r >ts
       (t1 l) (two? l && asmqual? <l ? (t1 >l) l)
       r0 (want (t1 r) "(")
       (!(strat? r0) ? ()
          (: (tmpl ts2 acc) (strat? ts2 ?
                               (tmpl >ts2 (acc + tkv <ts2))
                               [acc ts2])
             ; an operand run: [name] "constraint" ( expr ) , .. -- empty before : or ). the
             ; name rides third, taken off again below
             (ops ts2 acc)
              (? (peekp ts2 "[")
                  (: nm (idat? >ts2 ? (tkv <>ts2))
                     r0 (nm ? (want >>ts2 "]"))
                     (two? r0 ? (op1 r0 nm acc)))
                 !(strat? ts2) [(rev acc) ts2]
                 (op1 ts2 () acc))
             (op1 ts2 nm acc)
              (!(strat? ts2) ? ()
                 (: c (tkv <ts2)
                    r1 (want >ts2 "(")
                    re (two? r1 ? (thenw (pexpr ps r1) ")"))
                    (? (atom? re) ()
                       (peekp <>re ",") (ops ><>re ([c <re nm] . acc))
                       [(rev ([c <re nm] . acc)) <>re])))
             (opbare e) [<e (atlv ps <>e)]                        ; the (constraint expr) pair gen takes
             ; an input tied to an output by its name ("[sum]") is tied by its number
             (optie outs e)
              (: c <e n #c
                 (idx l k) (? (atom? l) () (<l = snip c 1 (n - 1)) k (idx >l (k + 1)))
                 (1 < n && c 0 = 91 && c (n - 1) = 93 ? (idx (map opnm outs) 0 @ k (charm? k ? [(show k) <>e] e)) e))
             (opnm e) <>>e
             (clobs ts2 acc)
              (!(strat? ts2) ? [(rev acc) ts2]
                 (tkv <ts2 @ c
                    (peekp >ts2 "," ? (clobs >>ts2 (c . acc))
                       [(rev (c . acc)) >ts2])))
             (golabs ts2 acc)
              (!(idat? ts2) ? [(rev acc) ts2]
                 (lname ps (tkv <ts2) @ c
                    (peekp >ts2 "," ? (golabs >>ts2 (c . acc))
                       [(rev (c . acc)) >ts2])))
             tr (tmpl r0 "")
             s1 (peekp <>tr ":" ? (ops ><>tr ()) [() <>tr])
             (atom? s1 ? ()
                (: s2 (peekp <>s1 ":" ? (ops ><>s1 ()) [() <>s1])
                   (atom? s2 ? ()
                      (: s3 (peekp <>s2 ":" ? (clobs ><>s2 ()) [() <>s2])
                         (atom? s3 ? ()
                            (: s4 (peekp <>s3 ":" ? (golabs ><>s3 ()) [() <>s3])
                               r9 (want <>s4 ")")
                               semi (two? r9 && peekp r9 ";")      ; the rest may be empty at EOF
                               nms (map opnm <s1 + map opnm <s2 + <s4)
                               ; a statement's basic asm (no `:`) spells its registers bare: every % is literal
                               tm (? (anynm? nms) (asmnm <tr nms)
                                     (st && !(peekp <>tr ":")) (join "%%" (split "%" <tr))
                                     <tr)
                               (semi ?
                                  [['asm tm (map opbare <s1) (map (e \ opbare (optie <s1 e)) <s2) <s3 <s4] >r9]))))))))))

   ; a file-scope asm("..") is gcc's basic form, gas's whole language for holo's gas-top;
   ; no operands out here. -> (('tasm tmpl) rest) | ()
   (ptasm ps ts)
    (pasm ps ts () @ r
       (atom? r ? ()
          (<r @ ('asm t () () () ()) [['tasm t] <>r]
                (blame >ts "a file-scope asm takes no operands"))))

   ; a statement-position __attribute__((..)) run skips but for musttail, which lands in the
   ; ret's pre slot for gen's sibcall pass, and holo, which marks an asm template as holo's
   ; neutral text. on any other statement either refuses.
   (attrin a b nm) (a = b ? ()                  ; a `nm` token before the b spine?
                      (idv? <a nm || attrin >a b nm))
   ; a sigs row off a function type, a typedef's: (rettype (paramty..) variadic? [ms])
   (fnsig t) (: f (fnfl t) ([(t 1) (fnps t) (elem f '(va msva) ? 1 ())] + (elem f '(ms msva) ? '(ms) ())))
   (fnfl t) (3 < #t ? (t 3))
   (fnps t) (2 < #t ? (t 2))
   ; a musttail returns a call whose callee has the caller's prototype, neither variadic (clang's rule)
   (mtok ps ts e)
    (: sg (peep (ps 'sigs) (ps 'fnname) ())
       ce (two? e && <e = 'call ? <>e)
       ft (ce ? (ptype ps ce @ t (ptr? t ? <>t t)))
       cs (ce @ ('var n) (? (peep (ps 'locals) n ()) () (peep (ps 'sigs) n ())) ())
       (sgn s) [<s <>s (s 2 ? 1 0) (3 < #s && s 3 = 'ms ? 1 0)]
       k (two? cs ? (sgn cs) (fn? ft ? (sgn (fnsig ft))))
       (? (atom? ft) (blame ts "a musttail whose return value is not a call")
          (atom? k || atom? sg) 1
          (k 2 = 1 || sgn sg 2 = 1) (blame ts "a musttail and a variadic function")
          (k != sgn sg) (blame ts "a musttail into a prototype unlike its caller's")
          1))
   ; a bare non-zero integer literal returned where the sig says pointer; a cast means it
   (intptr? ps e)
    (: fn (ps 'fnname)
       sg (fn ? (peep (ps 'sigs) fn ()))
       rt (two? sg ? <sg)
       (? !(ptr? rt) ()
          (two? e && <e = 'num && charm? <>e && <>e != 0) 1
          ()))
   (pstmt ps ts0)
    (atom? ts0 ? ()
       (pattr ts0 @ ts
          (atom? ts ? ()
             (: r (? (sassert? ts) (pstatic ps ts)
                     (ts0 = ts) (pstmt2 ps ts)
                     (pin ps 'lmode (modeat ps ts0), pstmt2 ps ts @ r2 (pin ps 'lmode (), r2)))
                mt (attrin ts0 ts "musttail")
                ho (attrin ts0 ts "holo")
                (? (!mt && !ho) r
                   (atom? r) ()
                   (<r @ st
                      (? (mt && <st = 'ret && two? <>st) (mtok ps <>r <>st ? [(st + '("__attribute__((musttail))")) <>r])
                         (ho && !mt && <st = 'asm) [(st + '(holo)) <>r]
                         ())))))))
   ; a label is a flat marker a block splices beside its statement. an arm has no list, so it
   ; takes the marker run with the statement under it as one block.
   (markerp (h . _)) (elem h '(lbl case dflt))
   (parm ps ts)
    ((: (go ts acc)
        (pstmt ps ts @ r
           (? (atom? r) ()
              (markerp <r) (go <>r (<r . acc))
              (atom? acc) r
              [['blk (rev (<r . acc))] <>r])))
     ts ())
   ; the `( expr )` after a statement keyword at ts -> (expr rest) | ()
   (pparen ps ts) (want >ts "(" @ r1 (two? r1 ? (thenw (pexpr ps r1) ")")))
   (pstmt2 ps ts)
    (atom? ts ? ()
       (<ts @ t
          (? (tkw? t 'return)
              (peekp >ts ";" ? [['ret ()] >>ts]    ; bare `return;` -- a void return
                 (pexpr ps >ts @ r
                    (? (atom? r) ()
                       ; C11 6.8.6.4, 6.5.16.1: an integer for a pointer only as a null pointer constant
                       (intptr? ps <r) (blame <>r "an integer where a pointer is owed")
                       (want <>r ";" @ rest
                          (two? rest ? [['ret <r] rest])))))
             (tkw? t 'if)
              (: rc (pparen ps ts)
                 rt (two? rc ? (parm ps <>rc))
                 ; if (__builtin_expect(e, k)): the test is e, and a (nop cold|hot) heads the then-arm
                 xa (two? rc ? (<rc @ ('call ('var "__builtin_expect") (e ('num k)) && elem k '(0 1)) [e k] ()))
                 c9 (? (atom? xa) (two? rc ? <rc)
                       (elem (ptype ps <xa) '(float double ldouble)) ['cast 'long <xa]   ; expect's long, where it differs
                       <xa)
                 (arm s) (atom? xa ? s
                            (['nop (<>xa = 0 ? 'cold 'hot)] @ m
                               (s @ ('blk items) ['blk (m . items)] ['blk [m s]])))
                 (atom? rt ? ()
                    (two? <>rt && tkw? <<>rt 'else ?
                       (parm ps ><>rt @ re
                          (two? re ?
                             [['if c9 (arm <rt) <re] <>re]))
                       [['if c9 (arm <rt) ()] <>rt])))
             (tkw? t 'while)
              (: rc (pparen ps ts)
                 rb (two? rc ? (parm ps <>rc))
                 (two? rb ? [['while <rc <rb] <>rb]))
             (tkw? t 'do)
              (parm ps >ts @ rb
                 (? (atom? rb) ()
                    !(two? <>rb && tkw? <<>rb 'while) ()
                    (: rc (pparen ps <>rb)
                       rest (two? rc ? (want <>rc ";"))
                       (two? rest ? [['do <rb <rc] rest]))))
             (tkw? t 'for)
              (want >ts "(" @ r1
                 (atom? r1 ? ()
                    (: ri (? (tyat? ps r1) (pdecl1 ps r1)        ; quals skip: `for (const char *x; ..`
                             (peekp r1 ";") [() >r1]
                             (thenw (pexpr ps r1) ";" @ r
                                (two? r ? [['expr <r] <>r])))
                       ; a cleanup in the init moves into a block around the for: break leaves it
                       cm (clpop ps)
                       ; the init's names type the rest of the for, as a block's declarations do
                       fsh (two? ri && two? <ri && <<ri = 'decl ?
                              (bindlocs ps (loctypes <ri) (shadowdecl ps (declnames <ri) ())))
                       res (? (atom? ri) ()
                              cm (pfor ps [() <>ri] @ r (two? r ? [['blk [<ri cm <r]] <>r]))
                              (pfor ps ri))
                       (unshadow ps fsh,
                        res))))
             (tkw? t 'switch)
              (: rc (pparen ps ts)
                 r2 (two? rc ? <>rc)
                 ; a braced body is a block and the switch keeps its flat items; a brace-less
                 ; body is one labeled statement, which parm takes with its label run
                 (? (atom? r2) ()
                    (peekp r2 "{")
                     (pblock ps r2 @ rb
                        (two? rb ? [['switch <rc <><rb] <>rb]))
                    (parm ps r2 @ rb
                       (two? rb ? [['switch <rc [<rb]] <>rb]))))
             (tkw? t 'goto)
              (>ts @ t2
                 (? (peekp t2 "*")                  ; gcc's computed goto, through a label's address
                     (thenw (pexpr ps >t2) ";" @ r (two? r ? [['igoto <r] <>r]))
                    !(idat? t2) ()
                    (want >t2 ";" @ rest
                       (two? rest ? [['goto (lname ps (tkv <t2))] rest]))))
             (tkw? t 'break)
              (want >ts ";" @ rest (two? rest ? ['(brk) rest]))
             (tkw? t 'continue)
              (want >ts ";" @ rest (two? rest ? ['(cont) rest]))
             ; case/default are labels at any depth (Duff's device); gen ties each to its
             ; nearest switch. `case A ... B:` lays a label per value when narrow, else ('case A B)
             (tkw? t 'case)
              (pexpr ps >ts @ rv
                 (atom? rv ? ()
                    (: v (cfold (ptm ps) <rv)
                       (crange lo hi acc) (hi < lo ? (rev acc) (crange (lo + 1) hi (['case lo] . acc)))
                       (? !(cint? v) ()
                          (peekp <>rv "...")
                           (pexpr ps ><>rv @ r2
                              (atom? r2 ? ()
                                 (: hi (cfold (ptm ps) <r2)
                                    rest (want <>r2 ":")
                                    (? !(cint? hi) ()
                                       (atom? rest) ()
                                       (hi < v) (blame <>rv "an empty case range")
                                       (16 < hi - v) [['case v hi] rest]
                                       [['blk (crange v hi ())] rest]))))
                          (want <>rv ":" @ rest
                             (two? rest ? [['case v] rest]))))))
             (tkw? t 'default)
              (want >ts ":" @ rest (two? rest ? ['(dflt) rest]))
             (asmid? t) (pasm ps ts 1)     ; before the call/label fallthroughs: asm( is a statement
             (tp? t "{") (pblock ps ts)
             (tp? t ";") ['(nop) >ts]
             ; a label: id ':'
             (plabel? ts)
              ; C11 6.8.1p3: a label's scope is its whole function; a duplicate would take every goto
              (lname ps (tkv t) @ nm
                 (peep (ps 'labs) nm () ? (blame ts "duplicate label '\(nm)'")
                    (pin (ps 'labs) nm 1, [['lbl nm] >>ts])))
             (thenw (pexpr ps ts) ";" @ r
                (two? r ? [['expr <r] <>r])))))
   ; block-scoped shadowing: a local named like a typedef or enum constant hides it for the
   ; rest of the block. record (table name old); a typedef pins to 0, an enum constant is
   ; pulled (the fold tests charm?, and 0 is one); restored on exit.
   (declnames form) (two? form && elem <form '(decl sdecl) ? (map cap <>form))
   (shadow1 ps nm shadows)
    (: s1 (peep (ps 'types) nm 'none @ old
             (old = 'none ? shadows
                (pin (ps 'types) nm 0, ['types nm old] . shadows)))
       olde (peep (ps 'enums) nm 'none)
       (olde = 'none ? s1
          (pull (ps 'enums) nm 0, ['enums nm olde] . s1)))
   (shadowdecl ps names shadows) (atom? names ? shadows
                                     (shadowdecl ps >names (shadow1 ps <names shadows)))
   ; a type specifier binds names where written (enum constants, an enum tag's type, a block
   ; tag), at block scope the block's: move the run staged since epre onto its shadow list,
   ; newest first. file scope drains nowhere -- `note` clears the run per form.
   (sdrain ps epre shadows)
    (: now (ps 'scopacc)
       (go l k) (k < 1 ? shadows (<l . go >l (k - 1)))
       (pin ps 'scopacc epre,
        go now (#now - #epre)))
   (unshadow ps shadows) (atom? shadows ? ()
                            (<shadows @ e
                               (<>>e = 'none ? (pull (ps <e) <>e 0) (pin (ps <e) <>e <>>e),   ; 'none: the name was absent, so remove it
                                unshadow ps >shadows)))
   ; bindloc records a local or param (name ty ..) into 'locals, its ask into 'lasks and its
   ; mask into 'lqs, the old bindings ('none if fresh) on the block's shadow list for unshadow
   (bindloc ps ent shadows) (: nm <ent
                                old (peep (ps 'locals) nm 'none)
                                oq (peep (ps 'lqs) nm 'none)
                                oa (peep (ps 'lasks) nm 'none)
                                ox (peep (ps 'xren) nm 'none)
                                (pin (ps 'locals) nm <>ent,
                                 (ox != 'none ? (pull (ps 'xren) nm 0)),
                                 ; the record's fifth slot, the ask past the type's own, and its seventh, the mask
                                 (? (charm? (ent 4) && 0 < ent 4) (pin (ps 'lasks) nm (ent 4))
                                    (oa != 'none) (pull (ps 'lasks) nm 0)),
                                 (? (charm? (ent 6) && 0 < ent 6) (pin (ps 'lqs) nm (ent 6))
                                    (oq != 'none) (pull (ps 'lqs) nm 0)),
                                 ['locals nm old] . ['lqs nm oq] . ['lasks nm oa] . ['xren nm ox] . shadows))
   (bindlocs ps ents shadows) (atom? ents ? shadows (bindlocs ps >ents (bindloc ps <ents shadows)))
   (loctypes form) (two? form && elem <form '(decl sdecl) ? <>form)       ; a block decl's entries, () otherwise
   ; a block-scope typedef: each declarator into ps 'types, the old binding on the shadow
   ; list; file scope hands () and drops it. -> (rest sh2) | (); the remainder may be empty
   (btdefs ps base ts sh ra)
    (pdtora ps ts base ra @ dr
       (atom? dr ? ()
          (: nm <<dr
             old (peep (ps 'types) nm 'none)
             ; n's alignment, its size unchanged: `typedef T n __aligned(N)` sets it, else the
             ; run's (ra) reaches a declarator of the run's own type. it may lower as well as raise
             v (pattpk ps <>dr 2 @ a (? (0 < a) a (tdbase? <><dr base) ra 0))
             _ (0 < v || peep (ps 'tdask) nm 0 ? (pin (ps 'tdask) nm v) 0)
             ; a struct carries it in its type's third slot, so a deref, index or member keeps it.
             ; the type stays wrapped in its mask, which each use takes
             nt (qbare <><dr @ ty (qw (qof <><dr) (0 < v && stru? ty ? ([<ty <>ty v] + drop 3 ty) ty)))
             ; C11 6.7p3: a typedef named again at file scope names the same type. redecl says it
             _ (? (peep ps 'blkd 0 < 1 && old != 'none && old != 0 && tyclash? (qbare old) (qbare nt))
                  (pin ps 'tdclash "conflicting types for typedef '\(nm)'") 0)
             _ (pin (ps 'types) nm nt)
             sh2 (['types nm old] . sh)
             af (patt <>dr)                ; glibc's trailing __attribute__
             (? (peekp af ",") (btdefs ps base >af sh2 ra)
                (peekp af ";") [>af sh2]
                ()))))

   ; a for past its init: ri is (init rest-after-;) -> (('for ..) rest) | ()
   (pfor ps ri)
    (: rc (peekp <>ri ";" ? [() ><>ri] (thenw (pexpr ps <>ri) ";"))
       (atom? rc ? ()
          (: rs (peekp <>rc ")" ? [() ><>rc] (thenw (pexpr ps <>rc) ")"))
             (atom? rs ? ()
                (parm ps <>rs @ rb
                   (two? rb ? [['for <ri <rc <rs <rb] <>rb]))))))

   ; an entry with the object's mask laid in its seventh slot, the ones before it padded
   (qslot ent q) (0 < q ? (take 6 (ent + drop #ent '(() () () () 0 ())) + [q]) ent)
   ; params := void | type '*'* id (, ..)* [, ...]   -> (entries rest variadic?)
   (pparams ps ts acc)
    (? (peekp ts ")") [(rev acc) >ts (atom? acc ? -1 ())]   ; () is no prototype: -1, false as a test
       (two? ts && tkw? <ts 'void && peekp >ts ")") [() >>ts ()]
       ; a name no type holds, not alone in its place, is gcc's unknown type name
       !(tyat? ps ts) (idat? ts && !(peekp >ts ",") && !(peekp >ts ")") ? (clblame "unknown type name '\(tkv <ts)'") ())
       (thrat? ps ts) (clblame "'_Thread_local' on a parameter")
       (pbty ps ts @ br
          (atom? br ? ()
             (: dr (pdtora ps <>br <br <>(specasks ps ts))
                (atom? dr ? () (atstr? <><dr) (atcross 0)
                   ; an array or function parameter decays to a pointer (a va_list is an array)
                   (: e0 <dr ty0 (qbare <>e0) oq (qof <>e0)
                      ; a declarator's (fn ret) has no params; the pointer wears (fn ret ptys).
                      ; an array's elements' mask moves onto its pointer, the rest stays the param's
                      entry (? (arr? ty0) [<e0 (pmk <>ty0 0 oq)] (fn? ty0) [<e0 ['ptr (two? >>ty0 ? ty0 [<ty0 <>ty0 ()])]]
                               (qslot (<e0 . ty0 . >>e0) oq))
                      ts3 (pattr <>dr)                     ; ..and on a parameter
                      (peekp ts3 "," ?
                          (peekp >ts3 "..." ?              ; ... after this param -> variadic
                              (want >>ts3 ")" @ rest
                                 (two? rest ? [(rev (entry . acc)) rest 1]))
                             (pparams ps >ts3 (entry . acc)))
                         (want ts3 ")" @ rest
                            (two? rest ? [(rev (entry . acc)) rest ()])))))))))

   ; -- K&R definitions: `f(a, b) int a; char *b; { .. }`, an undeclared id int. answers
   ; pparams' (entries rest variadic?), rest at the `{`. a bare non-type id after `(` is the
   ; tell; a qualifier spelled as an id (`__const`) opens a prototype.
   (krhead? ps ts) (idat? ts && !(tkbty? ps <ts) && !(qual? <ts))
   (kids ts acc)                                     ; the identifier list -> (names rest-after-`)`)
    (idat? ts ?
        (: nm (tkv <ts) r >ts
           (? (peekp r ",") (kids >r (nm . acc))
              (peekp r ")") [(rev (nm . acc)) >r]
              ())))
   (klook nm l) (? (atom? l) 'int (<<l = nm) <><l (klook nm >l))
   (kdtors ps ts base a acc)                         ; `dtor (, dtor)* ;` -> (name ty) pairs, K&R arrays decay to ptr
    (pdtora ps ts base a @ dr
       (atom? dr ? () (atstr? <><dr) (atcross 0)
          (: nm <<dr ty0 <><dr rest (patt <>dr)       ; `char *s __attribute__ ((unused));`
             ty (tdecay (qbare ty0))
             acc2 ([nm ty] . acc)
             (? (peekp rest ",") (kdtors ps >rest base a acc2)
                (peekp rest ";") (kdecls ps >rest acc2)
                ()))))
   (kdecls ps ts acc)                                ; the run of parameter declarations up to `{` -> (tmap rest)
    (peekp ts "{" ? [acc ts]
       (pbty ps ts @ br
          (atom? br ? () (kdtors ps <>br <br <>(specasks ps ts) acc))))
   (pkr ps ts)                                       ; ts after `(` -> (entries rest-at-`{` ()) | ()
    (kids ts () @ kr
       (atom? kr ? ()
          (: names <kr afterp <>kr
             dr (kdecls ps afterp ())
             (atom? dr ? ()
                (: tmap <dr rest <>dr
                   [(map (nm \ [nm (klook nm tmap)]) names) rest ()])))))

   (addweak ps nm) (pin ps 'weaks (nm . ps 'weaks))   ; the .o binds nm's symbol weak
   ; -g: the file a body stands in, its stream index found by a cursor that walks forward, once
   ; round from the start for a lazy body behind it
   (dfileat ps ts)
    (: (go l i w) (? (l == ts) (pin ps 'dcur [l i], filat (ps 'dspans) i)
                     (atom? l) (w ? () (go (ps 'dtoks) 0 1))
                     (go >l (i + 1) w))
       (ps 'dcur @ [l i] (go l i ())))
   ; a 'sigs row off pparams' answer: (rettype (paramty..) variadic?)
   (mksig rty rp) [rty (map caup <rp) <>>rp]
   ; C11 6.7.6.3p15: a function redeclared keeps a compatible prototype. types compare by shape
   ; down pointers and arrays, qualifiers below the top counting; an unprototyped `f()` answers any.
   ; a fn type spells `()` as `(void)`, so one with no params answers any by its return alone
   (tyeq? a0 b0)
    (: a (qbare a0) b (qbare b0)
       (pq t) (3 < #t ? (t 3 & 3) 0)
       ; an enum is compatible with itself, and with the integer type it lays as (6.7.2.2p4)
       (? (enty? a && enty? b) (a 1 = b 1)
          (enty? a || enty? b) (ebase a = ebase b)
          (atom? a || atom? b) (a = b)
          ; an array of unknown length, `[]` laid as 0, answers any length of its element
          (arr? a && arr? b) (tyeq? (a 1) (b 1) && (a 2 = 0 || b 2 = 0 || a 2 = b 2))
          (ptr? a && ptr? b) (pq a = pq b && tyeq? (a 1) (b 1))
          (fn? a && fn? b) (: x (fnsig a) y (fnsig b)
                              (? (atom? (x 1) && !(x 2) || atom? (y 1) && !(y 2)) (tyeq? <x <y)
                                 (sigeq? x y)))
          (tyshape a != tyshape b) ()
          (a = b)))
   (sigeq? x y)
    ; a param of array or function type is a pointer (6.7.6.3p7, p8)
    (: (pr t) (: u (qbare t) (? (arr? u) (pto (u 1)) (fn? u) (pto u) t))
       (? (x 2 = -1 || y 2 = -1) 1
          (#(x 1) != #(y 1) || !(x 2) != !(y 2)) ()
          !(tyeq? <x <y) ()
          (all id (map (p \ tyeq? (pr <p) (pr >p)) (zip (x 1) (y 1))))))
   ; a prototype filed for nm; one unlike the first given is held for redecl to refuse
   (fsig ps nm sg)
    (peep (ps 'psigs) nm () @ old
       (? (atom? sg || sg 2 = -1) ()
          (atom? old) (pin (ps 'psigs) nm sg, ())
          (sigeq? old sg) ()
          (pin ps 'tdclash "conflicting types for '\(nm)'", ())))
   ; a function definition from its `{`: params, __func__ and the label table per function,
   ; undone on the way out. -> (('fn name params body) rest) | ()
   (pfbody ps name prms ts)
    (: psh (bindlocs ps prms (shadowdecl ps (filter string? (map cap prms)) ()))   ; a param hides a typedef of its name
       _ (pin ps 'fnname name)
       _ (pins ps 'labs {} 'clfn ())
       _ (ps 'dbg ? (pin ps 'dfile (dfileat ps ts)))
       b0 (pblock ps ts @ r
             (two? r && ps 'dbg ? (<r @ ('blk l) [['blk (['loc (ps 'dfile) <>><ts 1] . l)] <>r] r) r))
       b (two? b0 ? [(ahoist ps <b0) <>b0] b0)
       _ (pin ps 'fnname ())
       _ (unshadow ps psh)
       sig (peep (ps 'sigs) name ())
       b2 (two? b && peep ps 'clfn () ?
              (pcln ps <b (two? sig ? <sig 'int) @ r
                 (r = 'bad ? (clblame "a jump into the scope of a cleanup variable") [r <>b]))
              b)
       b3 (two? b2 && sspfn? ps prms <b2 ? [(sspw ps <b2 (two? sig ? <sig 'int)) <>b2] b2)
       (two? b3 ? [['fn name prms <b3] <>b3]))
   ; a static definition's body waits as ('lazy ts n ssp), its n tokens from `{` and what
   ; pfbody reads of the form, and is parsed at
   ; the unit's end only if the unit can reach it (lzres). a body that declares a tag or a
   ; typedef is parsed where it stands
   (pfdef ps name prms ts)
    (: sg (peep (ps 'sigs) name ())
       sf (peep (ps 'sfns) name ())
       n (peep ps 'lazy () && (peep ps 'curstat () || sf) && sf != 'used && !(peep ps 'curused ()) && !(peep ps 'curctor ())
          && !(3 < #sg && sg 3 = 'ms) && peekp ts "{" ? (lzlen ts))
       (charm? n ?
          [['fn name prms ['lazy ts n (peep ps 'curssp ())]] (drop n ts)]
          (pfbody ps name prms ts)))
   (lzlen ts)
    (: (tag? l) (two? >l && (patt >l @ r (idat? r ? (two? >r && tp? <>r "{") (two? r && tp? <r "{"))))
       (go l d k) (? (atom? l) ()
                     (: t <l
                        (? (tp? t "{") (go >l (d + 1) (k + 1))
                           (tp? t "}") (d = 1 ? (k + 1) (go >l (d - 1) (k + 1)))
                           (tkw? t 'typedef) ()
                           (tkk t = 'kw && elem (tkv t) '(struct union enum) && tag? l) ()
                           (go >l d (k + 1)))))
       (go ts 0 0))
   ; the names a string may hold: an asm text's identifiers
   (lzidws s acc)
    (: (idc? c) (c = 95 || 48 <= c <= 57 || 65 <= c <= 90 || 97 <= c <= 122)
       (go i j acc) (? (#s <= i) (j < i ? (snip s j i . acc) acc)
                       (idc? (s i)) (go (i + 1) j acc)
                       (go (i + 1) (i + 1) (j < i ? (snip s j i . acc) acc)))
       (go 0 0 acc))
   ; the unit's items, newest first, their reachable lazy bodies parsed and the rest dropped.
   ; reach starts at every other item, the hoisted externs and the alias targets, and runs
   ; through a body's tokens. -> items | 'lazyfail
   (lzres ps acc)
    (: (lz? f) (<f = 'fn && two? <>>>f && <<>>>f = 'lazy)
       lzt (foldl (t \ f \ (lz? f ? (pin t <>f f) t)) {} acc)
       (refs x asm acc) (? (string? x) (asm ? (lzidws x (x . acc)) (x . acc))
                           !(two? x) acc
                           (: a (asm || <x = 'asm || <x = 'tasm) (refs >x a (refs <x a acc))))
       (trefs l n acc) (? (n < 1 || atom? l) acc
                          (: t <l
                             (trefs >l (n - 1)
                                    (? (tkk t = 'id) (tkv t . acc) (tkk t = 'str && string? (tkv t)) (lzidws (tkv t) acc) acc))))
       reach {}
       (visit nm) (? (reach nm) 0
                     (two? (lzt nm)) (: _ (pin reach nm 1) lb (<>>>(lzt nm))
                                        (foldl (_ \ n \ visit n) 0 (trefs <>lb <>>lb ())))
                     0)
       roots (foldl (a \ f \ (lz? f ? a (refs f () a))) (refs (ps 'hoist) () ()) acc)
       _ (foldl (_ \ n \ visit n) 0 (roots + map (ps 'alias) (keys (ps 'alias))))
       (one f) (: lb <>>>f
                  _ (pin ps 'curssp (lb 3))
                  r (pfbody ps <>f <>>f <>lb)
                  _ (pin ps 'curssp ())
                  (two? r ? <r 'lazyfail))
       (go l out) (? (atom? l) out
                     !(lz? <l) (go >l (<l . out))
                     !(reach <><l) (go >l out)
                     (one <l @ f (f = 'lazyfail ? f (go >l (f . out)))))
       (go (rev acc) ()))

   ; an alloca where gen would find an operand parked on the stack (an argument, a store through
   ; a pointer) moves ahead of its statement into a temp. under && || ?:, a comma's right, a loop
   ; condition or a declaration of several it stays, and gen refuses it
   (ahoist ps body)
    (: (ab? e) (e @ ('call ('var n) _) (n = "__builtin_alloca") ())
       (fresh _) (1 + peep ps 'aloc 0 @ n (pin ps 'aloc n, "__alloca." + show n))
       (in? e) (? !(two? e) () (ab? e) 1 (in? <e || in? >e))
       (mp f l) (two? l ? (f <l . mp f >l) l)          ; a node's dotted tail rides along
       (hx sf e)
        (? !(in? e) e
           (ab? e) (: e2 ['call <>e (map (hx 1) <>>e)]
                      (sf ? e2 (: t (fresh 0) (pin ps 'apre ([t '(ptr void) e2] . peep ps 'apre ()), ['var t]))))
           (elem <e '(land lor szof bcp sexpr)) e
           (e @ ('cast ty x) ['cast ty (hx sf x)]
                ('comma a b) ['comma (hx sf a) b]
                ('cond c a b) ['cond (hx sf c) a b]
                ('asn ('var v) r) ['asn ['var v] (hx sf r)]
                (mp (hx ()) e)))
       ; a root expression -> [decls e']
       (root e) (: _ (pin ps 'apre ()) e2 (hx 1 e)
                   [(map (d \ ['decl [d]]) (rev (peep ps 'apre ()))) e2])
       ; a statement -> the statements it becomes
       (hi s) (? !(in? s) [s]
                 (s @ ('blk items) [['blk (catmap hi items)]]
                      ('expr pe) (root pe @ (ds e2) (ds + [['expr e2]]))
                      ('ret . e . pre) (two? e ? (root e @ (ds e2) (ds + [(['ret e2] + pre)])) [s])
                      ('decl ds) (#ds = 1 && two? >><ds ?
                                   (<ds @ p (root <>>p @ (d2 e2) (d2 + [['decl [([<p <>p e2] + >>>p)]]])))
                                   [s])
                      ('if . c . t . er) (root c @ (ds c2) (ds + [(['if c2 (hw t)] + map hw er)]))
                      ('while c b) [['while c (hw b)]]
                      ('do b c) [['do (hw b) c]]
                      ('for i c st b) [['for i c st (hw b)]]
                      ('switch ce items) (root ce @ (ds c2) (ds + [['switch c2 (catmap hi items)]]))
                      [s]))
       (hw s) (hi s @ l (#l = 1 ? <l ['blk l]))
       (in? body ? (hi body @ l (#l = 1 ? <l ['blk l])) body))

   ; -- the stack protector: a canary set at entry, checked on every way out (gen lays both).
   ; 'ssp is 1|2 (strong; -fstack-protector protects that superset), 3 all, 4 the attribute alone
   (sspfn? ps prms body)
    (ps 'ssp @ lv
       (? (!lv || ps 'curssp = 'no) ()
          (lv = 3 || ps 'curssp) 1
          (lv < 4) (sspstrong? ps prms body)
          ()))
   ; an array local or an aggregate holding one, a VLA, alloca, or the address of a local or param
   (sspstrong? ps prms body)
    (: (dnames x acc) (? (atom? x) acc
                         (<x = 'decl && two? >x) (foldl (a \ d \ (two? d ? (<d . a) a)) acc <>x)
                         (dnames >x (dnames <x acc)))
       ns (dnames body (map cap prms))
       (lroot e) (? (atom? e) () (<e = 'var) <>e (<e = 'dot) (lroot <>e) ())
       (arrin? ty d) (? (atom? ty) () (elem <ty '(arr varr)) 1
                        (stru? ty && d < 16) (peep (ps 'stag) <>ty () @ e (two? e && any (f \ arrin? <>>f (d + 1)) <e))
                        ())
       (hit? x) (? (atom? x) ()
                   (<x = 'decl && two? >x)
                    (any (d \ two? d && arrin? <>d 0) <>x || any hit? <>x)
                   ; ..but two addresses only compared (typecheck's &__dummy == &__dummy2) escape nowhere
                   (x @ ('bin op ('addr _) ('addr _)) (elem op '(eq ne)) ()) ()
                   (<x = 'addr && two? >x && elem (lroot <>x) ns) 1
                   (<x = 'call && two? >x) (<>x @ ('var n) (elem n '("alloca" "__builtin_alloca") || any hit? x) (any hit? x))
                   (any hit? x))
       (hit? body))
   (sspw ps body rty)
    (: (fresh s) (1 + peep ps 'sspid 0 @ n (pin ps 'sspid n, s + show n))
       chk '(ssp chk)
       (w s) (? (atom? s) s
                (<s = 'ret)
                 (? (two? >>s || atom? <>s) ['blk [chk s]]        ; a musttail's check runs before its call
                    (rty = 'void) ['blk [['expr (w <>s)] chk '(ret ())]]
                    (fresh "__ssp_ret_" @ t ['blk [['decl [[t rty (w <>s)]]] chk ['ret ['var t]]]]))
                (map w s))
       ['blk ['(ssp set) (w body) chk]])

   ; -- cleanup: the pending marker a declaration left, taken once by the block that holds it
   (clpop ps) (ps 'clpend @ m (pin ps 'clpend (), m))
   ; a refusal found past the tokens: the sentence files at the deepest point read
   (clblame msg) (pins far 'why msg 'wseq (peep far 'seq -1), ())
   ; pcln lays f(&v) on every way out of a cleanup's scope: block end, return (value held
   ; first), break/continue, a goto out, an asm goto through a pad. a jump into one is 'bad
   (clcalls cs) (map (c \ ['expr ['call ['var (c 2)] [['addr ['var (c 1)]]]]]) cs)
   (clup st stops) (? (atom? st) ()                  ; the live cleanups inside the nearest stop
                      (two? <st) (<st . clup >st stops)
                      (elem <st stops) ()
                      (clup >st stops))
   (clids st) (map (c \ c 3) (clup st ()))
   (clbad? x) (x = 'bad)
   (clmap f l) (atom? l ? l                      ; map, 'bad if any element answered it
                  (: h (f <l) t (clmap f >l)
                     (clbad? h || clbad? t ? 'bad (h . t))))
   (cllabs x st t)                                  ; every label -> the cleanup ids live at it
    (? (atom? x) t
       (<x = 'lbl) (pin t <>x (clids st))
       (: (go l st2) (atom? l ? t
                        (<l @ e
                           (two? e && <e = 'cln ? (go >l (['c (e 1) (e 2) (e 3)] . st2))
                              (cllabs e st2 t, go >l st2))))
          (go x st)))
   (cllads x acc) (? (atom? x) acc (<x = 'laddr && two? >x) (<>x . acc) (foldl (a \ e \ cllads e a) acc x))
   (pcln ps body rty)
    (: labt (cllabs body () {})
       lads (cllads body ())                         ; the labels a computed goto may reach
       (fresh s) (1 + peep ps 'clid 0 @ n (pin ps 'clid n, s + show n))
       (wrap cs s) (two? cs ? ['blk (clcalls cs + [s])] s)
       ; the cleanups a jump from st to label nm runs, 'bad into a scope, () for no such label
       (leave st nm)
        (peep labt nm 'none @ lt
           (lt = 'none ? ()
              (clids st @ here
                 (any (i \ nelem i here) lt ? 'bad
                    (filter (c \ nelem (c 3) lt) (clup st ()))))))
       ; a block's items -> (items' live-cleanups stack) | 'bad
       (wi items st)
        (: (go l st2 loc acc)
            (atom? l ? [(rev acc) loc st2]
               (<l @ e
                  (? (two? e && <e = 'cln)
                      (: c ['c (e 1) (e 2) (e 3)] (go >l (c . st2) (c . loc) acc))
                     (two? e && elem <e '(case dflt))
                      (two? (clup st2 '(S)) ? 'bad (go >l st2 loc (e . acc)))
                     (ws e st2 @ e2 (clbad? e2 ? 'bad (go >l st2 loc (e2 . acc)))))))
           (go items st () ()))
       (xw e st)                                    ; an expression: its statement expressions
        (? (atom? e) e
           (<e = 'sexpr)
            (wi (e 1) st @ r
               (clbad? r ? 'bad
                  (: loc <>r v (xw (e 2) <>>r)
                     (? (clbad? v) 'bad
                        (atom? loc) ['sexpr <r v (e 3)]
                        (atom? v) ['sexpr (<r + clcalls loc) v (e 3)]
                        (fresh "__cln_val_" @ t
                           ['sexpr (<r + [['decl [[t (e 3) v]]]] + clcalls loc) ['var t] (e 3)])))))
           (clmap (x \ xw x st) e))
       (ws s st)
        (atom? s ? s
           (<s @ k
              (? (k = 'blk)
                  (wi (s 1) st @ r (clbad? r ? 'bad ['blk (<r + clcalls <>r)]))
                 (k = 'if)
                  (: c (xw (s 1) st) a (ws (s 2) st) b (two? >>>s ? (ws (s 3) st))
                     (? (clbad? c || clbad? a || clbad? b) 'bad
                        (two? >>>s) ['if c a b] ['if c a]))
                 (k = 'while)
                  (: c (xw (s 1) st) b (ws (s 2) ('L . st))
                     (clbad? c || clbad? b ? 'bad ['while c b]))
                 (k = 'do)
                  (: b (ws (s 1) ('L . st)) c (xw (s 2) st)
                     (clbad? c || clbad? b ? 'bad ['do b c]))
                 (k = 'for)
                  (: i (xw (s 1) st) c (xw (s 2) st) n (xw (s 3) st) b (ws (s 4) ('L . st))
                     (clbad? i || clbad? c || clbad? n || clbad? b ? 'bad ['for i c n b]))
                 (k = 'switch)
                  (: c (xw (s 1) st) r (wi (s 2) ('S . st))
                     (clbad? c || clbad? r ? 'bad ['switch c (<r + clcalls <>r)]))
                 (k = 'ret)
                  (: cs (clup st ())
                     x (xw (s 1) st)
                     (? (clbad? x) 'bad
                        (atom? cs) (['ret x] + >>s)
                        (two? >>s) 'bad                ; a musttail cannot run code after its call
                        (atom? x) (wrap cs ['ret ()])
                        (rty = 'void) ['blk ([['expr x]] + clcalls cs + ['(ret ())])]
                        (fresh "__cln_ret_" @ t
                           ['blk ([['decl [[t rty x]]]] + clcalls cs + [['ret ['var t]]])])))
                 (k = 'brk) (wrap (clup st '(L S)) s)
                 (k = 'cont) (wrap (clup st '(L)) s)
                 (k = 'goto) (leave st (s 1) @ cs (clbad? cs ? 'bad (wrap cs s)))
                 ; an asm goto's edge to a label outside lands on a pad that runs the cleanups
                 (k = 'asm && two? (s 5))
                  (: (go ls nl pads)
                      (atom? ls ? [(rev nl) pads]
                         (: l9 <ls cs (leave st l9)
                            (? (clbad? cs) 'bad
                               (atom? cs) (go >ls (l9 . nl) pads)
                               (fresh "__cln_pad_" @ p9
                                  (go >ls (p9 . nl) (pads + [['lbl p9]] + clcalls cs + [['goto l9]]))))))
                     r (go (s 5) () ())
                     (? (clbad? r) 'bad
                        (atom? <>r) s
                        (: sk (fresh "__cln_pad_")
                           a2 ([(s 0) (s 1) (s 2) (s 3) (s 4) <r] + >>>>>>s)
                           ['blk ([a2 ['goto sk]] + <>r + [['lbl sk]])])))
                 ; a computed goto lands on some label whose address is taken: each must leave
                 ; no cleanup behind and enter no scope
                 (k = 'igoto)
                  (atom? (clup st ()) || !(any (l \ leave st l @ cs (two? cs || clbad? cs)) lads) ? s 'bad)
                 (elem k '(lbl case dflt nop goto asm tdef)) s
                 (xw s st))))
       (ws body ()))
   ; a comma-list of `*.. name (params)` prototypes sharing a base type, each sig registered.
   ; -> [rest-after-`;`] | (). each sibling's own stars ride into its sig's return slot.
   (mproto ps base ts)
    (: sr (pstars ts base)
       rty <sr s0 <>sr
       (!(idat? s0) ? ()
          (: nm (tkv <s0) s1 >s0
             (!(peekp s1 "(") ? () (atstr? rty) (atcross 0)
                (pparams ps >s1 () @ rp
                   (atom? rp ? ()
                      (: _ (fsig ps nm (mksig (qbare rty) rp))
                         _ (pin (ps 'sigs) nm (mksig (qbare rty) rp))
                         af <>rp
                         (? (peekp af ",") (mproto ps base >af)
                            ; wrapped [rest]: a bare rest would conflate EOF with refusal
                            (peekp af ";") [>af]
                            ()))))))))

   ; `typedef T a, b;`: btdefs' walk with nothing to shadow
   (tdeflist ps base ts ra) (btdefs ps base ts () ra @ r (two? r ? ['(tdef) <r]))

   ; the top level. staticness, section and the other attributes are noted at entry (the
   ; outermost sighting wins) and pinned per name by note.
   (ptop ps ts)
    (hdhits ts @ hw
     ((peep ps 'curstat () ? () (leadstatic? ps ts ? (pin ps 'curstat 1))),
      (peep ps 'curthr () ? () (leadthr? ps ts @ th (th ? (pin ps 'curthr th)))),
      pinat ps ts hw,
      ; C99 inline: plain `inline` lays no external definition, `extern inline` does;
      ; gnu_inline (gnu89's) the other way about
      (peep ps 'curlink () ? ()
         (pin ps 'curlink (leadkw? ps ts 'inline && !!(leadextern? ps ts) = !!(hwin hw "gnu_inline" "__gnu_inline__") ? 'inl 'ext))),
      (peep ps 'curkwi () ? () (leadkw? ps ts 'inline ? (pin ps 'curkwi 1))),
      ptop9 ps ts))
   ; the attributes a declaration names, hw its head words. ptop reads them at entry, where the
   ; scans stop at the first `{`, and ptop9 again past a struct/union/enum body
   (pinat ps ts hw)
    ((peep ps 'cursect () ? () (hwin hw "section" "__section__" && secat? ts @ sc (sc ? (pin ps 'cursect sc)))),
     (peep ps 'curalias () ? () (hwin hw "alias" "__alias__" && aliasat? ts @ al (al ? (pin ps 'curalias al)))),
     (peep ps 'curweak () ? () (hwin hw "weak" "__weak__" ? (pin ps 'curweak 1))),
     (peep ps 'curhid () ? () (hwin hw "visibility" "__visibility__" && hidat? ts ? (pin ps 'curhid 1))),
     (peep ps 'curinl () ? () (hwin hw "always_inline" "__always_inline__" ? (pin ps 'curinl 1))),
     (peep ps 'curnoinl () ? () (hwin hw "noinline" "__noinline__" ? (pin ps 'curnoinl 1))),
     (peep ps 'curnopro () ? ()
        (hwin hw "no_profile_instrument_function" "__no_profile_instrument_function__" ? (pin ps 'curnopro 1))),
     (peep ps 'curused () ? () (hwin hw "used" "__used__" ? (pin ps 'curused 1))),
     (peep ps 'curisr () ? ()
        (? (hwin hw "interrupt" "__interrupt__") (pin ps 'curisr 'interrupt) (hwin hw "signal" "__signal__") (pin ps 'curisr 'signal)
           (hwin hw "preserve_all" "__preserve_all__") (pin ps 'curisr 'keep))),
     (peep ps 'curctor () ? ()
        (hwin hw "constructor" "__constructor__" || hwin hw "destructor" "__destructor__" ? (pin ps 'curctor (ctorat? ts)))),
     (peep ps 'curalign () ? ()
        (hwin hw "aligned" "__aligned__" || elem "_Alignas" hw ? (alignat? ps ts @ an (an ? (pin ps 'curalign an))))),
     (peep ps 'curtdal () ? () (specask ps ts @ ta (0 < ta ? (pin ps 'curtdal ta)))),   ; a variable's typedef ask
     (two? (peep ps 'curpfe ()) ? ()
        (hwin hw "patchable_function_entry" "__patchable_function_entry__" ? (pfeat? ts @ pf (two? pf ? (pin ps 'curpfe pf))))),
     (hwin hw "no_stack_protector" "__no_stack_protector__" ? (pin ps 'curssp 'no)),
     (peep ps 'curssp () ? () (hwin hw "stack_protect" "__stack_protect__" ? (pin ps 'curssp 1))))
   (ptop9 ps ts)
    (? (peekp ts ";") ['(tdef) >ts]           ; a stray top-level `;` -- an empty declaration
       ; a leading __extension__ strips before the keyword checks (`__extension__ typedef`)
       (two? ts && idv? <ts "__extension__") (ptop9 ps >ts)
       (sassert? ts) (pstatic ps ts)
       (asmid? <ts) (ptasm ps ts)
       (string? (peep ps 'curthr ())) (clblame (ps 'curthr))
       ; a leading __attribute__((..)): ptop's entry scans read the whole form, so skip it
       (pattr ts != ts) (pin ps 'lmode (modeat ps ts), ptop ps (pattr ts) @ r (pin ps 'lmode (), r))
       ; an init-less gdecl under a leading `extern` becomes ('xdecl pairs): no storage laid
       (tkw? <ts 'extern && two? >ts && idv? <>ts "__extension__") (blame >ts "__extension__ inside a declaration's specifiers")
       (tkw? <ts 'extern)
        (ptop ps >ts @ r
           (? (atom? r) ()
              (<<r != 'gdecl) r
              (: (initless? prs) (? (atom? prs) 1
                                    (two? <>><prs) ()
                                    (initless? >prs))
                 (initless? <><r ? [['xdecl <><r] <>r] r))))
       (tkw? <ts 'typedef)
        (tdbty ps >ts @ br
           (atom? br ? () (tdeflist ps <br <>br (tdrun ps >ts))))
       (pin ps 'tagdef (), pbty ps ts @ br
          (atom? br ? ()
             (: base <br ts0 <>br
                _ (pin ps 'curtdbase base)   ; note lays the typedef's ask on its own type alone
                (peekp ts0 ";" ? ['(tdef) >ts0]     ; a bare struct/enum definition
                   (: _ (tyattr ts0 @ ta (pinat ps ta (hdhits ta)))   ; what a tag body hid from ptop
                      ; a tag body ahead of a declarator leaves the form no place to show it
                      _ (peep ps 'tagdef () ? (pin ps 'tagmark 1))
                      sr (pstars ts0 base)
                      td <>(specasks ps ts)   ; the typedef's ask, laid on each pointer to the run's own type
                      rty (0 < td ? (pask <sr base td) <sr) ts1 (pquals <>sr)
                      ; the first declarator: a plain name, or a paren declarator through pdtor,
                      ; the leading stars already in rty. -> (name rest ty prms), ty () if plain
                      fdr (? (idat? ts1) [(tkv <ts1) >ts1 () ()]
                             (peekp ts1 "(")
                              (pdtor ps ts1 rty @ dr
                                 (? (atom? dr) ()
                                    !<<dr ()                          ; abstract at top level: refuse
                                    [<<dr <>dr (0 < td ? (pask <><dr base td) <><dr) <>><dr]))                                 ; 4th = a fn declarator's parsed params
                             ())
                      (atom? fdr ? ()
                         (: name <fdr
                            ts2 <>fdr
                            fpty <>>fdr
                            fprm <>>>fdr                              ; the inner params of a fn declarator
                            ; the object lanes, also reached from a function-first mixed list
                            ; (`int f(int), a;`). the object's mask files for ptype's &
                            (one ts3 nm t2) (one0 ts3 nm (qbare t2) @ r
                                               (0 < qof t2 && two? r ? (pin (ps 'gqs) <<r (qof t2)) 0,
                                                r))
                            (one0 ts3 nm t2)                ; t2 is the element type (stars included)
                             (? (peekp ts3 "[")
                                (adims ps ts3 () @ dr  ; one or more [n]/[] dims
                                   (atom? dr ? ()
                                      (: dims <dr rest0 (patt (plabel ps <>dr nm))   ; trailing attributes too
                                         (atom? >dims && <dims = 0 ?      ; a lone []: size from init, or 0
                                             (!(peekp rest0 "=") ? [[nm ['arr t2 0] ()] rest0]      ; incomplete, size 0
                                                (pinit ps >rest0 @ ir
                                                   (? (atom? ir) () (wlitw? ps ['arr t2 0] <ir) (wlitbad 0)
                                                      (initcount ps t2 <ir @ n
                                                         (charm? n ?
                                                            [[nm ['arr t2 n] <ir] <>ir])))))
                                            ; nested arr, optional init; an outer [] counts the init's top level
                                            (mkarr t2 dims @ aty0
                                               (peekp rest0 "=" ?     ; T a[n].. = init
                                                   (gpinit ps nm aty0 >rest0 @ ir
                                                      (? (atom? ir) () (wlitw? ps aty0 <ir) (wlitbad 0)
                                                         [[nm (fillarr ps aty0 <ir) <ir] <>ir]))
                                                  [[nm aty0 ()] rest0]))))))
                                (peekp ts3 "=")
                                 (gpinit ps nm t2 >ts3 @ r
                                    (? (atom? r) () (wlitw? ps t2 <r) (wlitbad 0)
                                       ; a later declarator arrives with its dims parsed (t2 the
                                       ; whole array type), so a lone [] bound fills in here too
                                       [[nm (fillarr ps t2 <r) (scini t2 (cplxty? t2 ? (cxini ps (qbare t2) <r) <r))] <>r]))
                                ; a global register variable's row was pinned before its type was known
                                (peep (ps 'gregs) nm () @ gv
                                   (two? gv ? (pin (ps 'gregs) nm [<gv t2]),
                                    [[nm t2 ()] ts3])))
                            (more ts3 acc)
                                (peekp ts3 "," ?
                                   (pdtora ps >ts3 base td @ dr
                                      (atom? dr ? ()
                                         (one (patt (plabel ps (pgreg ps <>dr <<dr (leadregister? ps ts)) <<dr)) <<dr <><dr @ r
                                            (two? r ? (more <>r (<r . acc))))))
                                   ; a declarator of function type (a function typedef) declares
                                   ; a function: its sig, no storage. the remainder may be empty
                                   (!(peekp ts3 ";") ? ()
                                      (: rest >ts3
                                         (fnp? pr) (fn? <>pr)
                                         _ (: (regs l) (atom? l ? ()
                                                          (<l @ p2
                                                             ; never clobber a filed sig
                                                             ((fnp? p2 && two? (fnps <>p2) ? (fsig ps <p2 (fnsig <>p2))),
                                                              fnp? p2 && !(peep (ps 'sigs) <p2 ()) ?
                                                                (pin (ps 'sigs) <p2 (fnsig <>p2)),
                                                             ; an alias through a function type answers a nameless 'tdef
                                                              (peep ps 'curalias () @ al
                                                                 (atom? al ? ()
                                                                    (pin (ps 'alias) <p2 <al,
                                                                     (<>al ? (addweak ps <p2))))),
                                                              regs >l)))
                                              (regs acc))
                                         vps (: (go2 l a2) (atom? l ? a2
                                                              (go2 >l (fnp? <l || two? (peep (ps 'gregs) <<l ()) ?
                                                                         a2 (<l . a2))))
                                                (go2 acc ()))
                                         ; a const object with an initializer is a .rodata candidate,
                                         ; per declarator (only some carry a star); init-less rides .bss.
                                         ; 1 a plain one, whose reads may fold; 2 a volatile one
                                         vol (leadkw? ps ts 'volatile)
                                         _ (!(leadconst? ps ts) ? ()
                                              (: (goc l) (atom? l ? 1
                                                            (<l @ p
                                                               (cobj? <>p && two? <>>p ?
                                                                  (pin (ps 'consts) <p (vol || peep (ps 'gqs) <p 0 & 2 != 0 ? 2 1)),
                                                                goc >l)))
                                                 (goc vps)))
                                         ; C11 6.7.6.2p2: no variably modified object at file scope
                                         vm (filter (p \ vmod? <>p) vps)
                                         (? (two? vm) (blame rest "variably modified '\(<<vm)' at file scope")
                                            (two? vps) [['gdecl vps] rest]
                                            ['(tdef) rest]))))
                            (? (atom? fpty && peekp ts2 "(")        ; a function
                               ; a name list ending the declaration has no types; a name no type
                               ; holds, opening a list no definition reads, is gcc's unknown type name
                               (: rp (? (atstr? rty) (atcross 0)
                                        !(krhead? ps >ts2) (pparams ps >ts2 ())
                                        (pkr ps >ts2 @ r
                                           (two? r ? r
                                              (kids >ts2 () @ k
                                                 (? (two? k && (peekp <>k ";" || peekp <>k ","))
                                                     (clblame "parameter names without types in a declaration of '\(name)'")
                                                    (two? k) ()
                                                    (clblame "unknown type name '\(tkv <>ts2)'"))))))
                                  (atom? rp ? ()
                                     (: aft (patt (plabel ps <>rp name))    ; a trailing attribute
                                        _ (krhead? ps >ts2 ? () (fsig ps name (mksig (qbare rty) rp)))
                                        _ (pin (ps 'sigs) name (mksig (qbare rty) rp + (pms? ps && (msin? ts0 ts1 || msin? <>rp aft) ? '(ms) ())))
                                        (? (peekp aft ";") [['proto name] >aft]
                                           ; more `* nm (params)` prototypes sharing base, to `;`. a
                                           ; mixed list (`int f(int), a;`) takes the object lane
                                           (peekp aft ",")
                                            (mproto ps base >aft @ rest
                                               (two? rest ? [['proto name] <rest]
                                                  ((peep ps 'curstat () ? (pin (ps 'sfns) name 1)),
                                                   more aft ())))
                                           (pfdef ps name <rp aft)))))
                               (fn? fpty)                                ; returns a fn-ptr: <>fpty, params in fprm
                                (: _ (fsig ps name (mksig <>fpty fprm))
                                   _ (pin (ps 'sigs) name (mksig <>fpty fprm))
                                   aft (patt (plabel ps ts2 name))
                                   (peekp aft ";" ? [['proto name] >aft]
                                      (pfdef ps name <fprm aft)))
                               ; a global declaration; the first declarator's stars came off `sr`
                               (one (patt (plabel ps (pgreg ps ts2 name (leadregister? ps ts)) name)) name (two? fpty ? fpty rty) @ first
                                  (two? first ? (more <>first [<first]))))))))))))
   ; the name standing for a type where token i of l stopped the parse | (): two names opening
   ; a declaration, or a name past the specifiers that open form i0. gcc's unknown type name
   (unktype ps l i i0)
    (: (at k) (k < 0 ? () (clat l k @ c (two? c ? <c)))
       (tk? k ss) (at k @ t (two? t && any (tp? t) ss))
       (nm? t) (two? t && tkk t = 'id && !(qual? t))
       (nty? t) (nm? t && !(tkbty? ps t))
       (rec? k) (tkw? (at k) 'struct || tkw? (at k) 'union)
       ; what may stand before a declaration, at token k: an enum's or an initializer's `{` may not
       (opens? k) (? (k < i0 || tk? k '(";" "}")) 1
                     (tk? k '("{")) (tk? (k - 1) '(")" ";" "}") || rec? (k - 1) || (nm? (at (k - 1)) && rec? (k - 2)))
                     (tk? k '("(")) (tkw? (at (k - 1)) 'for)
                     (at k @ t (two? t && qual? t && opens? (k - 1))))
       (skip c) (? (atom? c) c (qual? <c || (tkk <c = 'kw && elem (tkv <c) '(static extern register typedef))) (skip (qskip c)) c)
       c (clat l i) p (skip c)
       (? (nm? (at i) && nty? (at (i - 1)) && tk? (i + 1) '(";" "=" "," "[" "(" ":") && opens? (i - 2)) (tkv (at (i - 1)))
          (two? p && (i = i0 || #p < #c) && nty? <p && two? >p && (nm? <>p || tp? <>p "*")) (tkv <p)
          ()))
   ; a parse refusal names where it stood: stamp just this form and re-run ptop, marking. the
   ; furthest token reached is the site; the form's first token is the fallback, for a form
   ; dying before any mark or a re-parse that succeeds (ps keeps half-registered typedefs)
   (pfail ps ts2 spans toks)
    (: i0 (#toks - #ts2)       ; the failing form's index, O(n) on the dying path
       ft (two? ts2 ? <ts2)
       _ (pin far 'seq -1)
       _ (pin far 'tok ())
       _ (pin far 'why ())
       _ (pin far 'wseq ())
       _ (pin ps 'nomode ())                     ; its lookaheads move the watermark
       r (ptop ps (stampf ts2 i0 spans))
       dt (two? r ? () (far 'tok))
       t (two? dt ? dt ft)
       ; a cause filed at the deepest token names the fault; shallower, an abandoned branch's
       why (peep far 'wseq () = peep far 'seq () ? (far 'why))
       (atom? t ? (gripe () () () "parse error at end of input")
          (gripe (two? dt ? (filof t) (filat spans i0)) <>>t ()
                 (? why why
                    (unktype ps toks (two? dt ? (seqof dt) i0) i0 @ u
                       (u ? "unknown type name '\(u)'" "parse error near \(spell t)"))))))
   ; C11 6.7p4: a redeclared file-scope object keeps a compatible type, compared by shape:
   ; scalar, pointer, struct, and two different arithmetic types
   (tyshape t) (? (atom? t) t (ptr? t) 'ptr (arr? t) 'arr (stru? t) t (fn? t) 'fn 'other)
   (tyclash? a b) (? (fn? a || fn? b) () (enty? a || enty? b) !(tyeq? a b) (atom? a && atom? b) (a != b) (tyshape a != tyshape b))
   ; C11 6.9p3: one definition per function; a gnu `extern inline` body may be followed by the
   ; real one, so only a static or externally laid definition counts. an object's definition is
   ; its initializer (6.9.2p1), a tentative one none
   (redecl ps f)
    (? (peep ps 'tdclash ()) (ps 'tdclash @ tc (pin ps 'tdclash (), tc))
       (peep ps 'curthr () && elem <f '(fn proto)) "'_Thread_local' on a function, '\(<>f)'"
       (<f = 'fn)
        (: hard (peep ps 'curstat () || peep ps 'curlink () = 'ext)
           (peep (ps 'fdefs) <>f () = 'hard ? "redefinition of '\(<>f)'"
              (pin (ps 'fdefs) <>f (hard ? 'hard 'soft), ())))
       !(elem <f '(gdecl xdecl)) ()
       (: (go prs) (atom? prs ? ()
                     (<prs @ pr
                        (peep (ps 'globals) <pr () @ old
                           (? (old && !!(peep ps 'curthr ()) != !!(peep (ps 'sects) <pr () = ".tdata"))
                               "'\(<pr)' is declared both thread-local and not"
                              (two? pr && old && <>pr && tyclash? old <>pr) "conflicting types for '\(<pr)'"
                              (<f = 'gdecl && two? pr && two? >>pr && two? <>>pr)
                               (peep (ps 'gdefs) <pr () ? "redefinition of '\(<pr)'"
                                  (pin (ps 'gdefs) <pr 1, go >prs))
                              (go >prs)))))
          (go <>f)))
   (cparse ts) (cparse-t ts 'x64)          ; law tests and bare callers: 64-bit widths
   (cparse-t ts tgt) (cparse-d ts tgt 'moon)  ; ..and the default dialect
   (cparse-d ts tgt dia) (cparse-o ts tgt dia {})
   ; opts: the driver's language flags beyond the dialect ('swch, -fshort-wchar).
   ; a pass that filed an enum hint is parsed again, the forward names read as defined
   (cparse-o ts tgt dia opts)
    (: eh {}
       ; opts 'lazy: static bodies wait for reach (pfdef), the driver's choice; one that will not
   ; parse sends the unit through again where it stands, for the error's site
       (go n lz) (cparse-h ts tgt dia opts eh lz @ r
                    (? (r = 'lazyfail) (go n ())
                       (tally (keys eh) @ m (n < m ? (go m lz) r))))
       (go 0 (opts 'lazy)))
   ; `_Atomic (` names a type and `_Atomic` alone qualifies one: the first takes a name of its own
   (atomtk l) (? (atom? l) ()
                 (idv? <l "_Atomic" && two? >l && tp? <>l "(") (('id . "_Atomic(" . >><l) . atomtk >l)
                 (<l . atomtk >l))
   (cparse-h ts tgt dia opts eh lz)
    (: ps (pins (psnew-d tgt dia) 'swch (opts 'swch) 'uch (opts 'uch) 'ssp (opts 'ssp) 'ehint eh 'lazy lz
                'tm ((peep opts 'ld64 () ? (tmrow tgt + ['double]) (tmof tgt (peep opts 'os 'linux))) + [(pcharof tgt (opts 'uch))]))   ; -mlong-double-64: a double
       toks0 (fsbody ts)
       atm (any (t \ idv? t "_Atomic") toks0)
       _ (pin ps 'atomic (atm ? 1 ()))
       toks (atm ? (atomtk toks0) toks0) spans (fspans ts)
       _ (? (opts 'dbg) (pins ps 'dbg 1 'dtoks toks 'dspans spans 'dcur [toks 0] 'cxls ()))
       ; a unit with no `mode(M)` or `__mode__(M)` has no mode attribute, so modeat's walk
       ; of every declaration is skipped; pfail's re-parse walks it again
       (mdw? l) (? (atom? l) ()
                   ((idv? <l "mode" || idv? <l "__mode__") && two? >l && tp? <>l "(" && idat? >>l) 1
                   ((idv? <l "vector_size" || idv? <l "__vector_size__") && two? >l && tp? <>l "(") 1
                   (mdw? >l))
       _ (mdw? toks ? () (pin ps 'nomode 1))
       ; likewise a unit with no thread-local
       _ (any (t \ two? t && tkk t = 'id && elem (tkv t) thrid) toks ? (pin ps 'thrs 1))
       ; note the completed form's attributes per declared name, then clear the stashes
       (note f)
        (: _ (elem <f '(gdecl xdecl) ?         ; register file-scope names -> types (ptype's global fallback)
                (: (gogl prs) (atom? prs ? 1
                                 (<<prs @ nm
                                    (pin (ps 'globals) nm <><prs,
                                     gogl >prs)))
                   (gogl <>f)))
           st (ps 'curstat) sc (ps 'cursect) an (ps 'curalign) an0 (an ? an 0) td (peep ps 'curtdal 0) va (max an0 td)
           fnp (elem <f '(fn proto))
           ; a `used` static is kept though nothing here calls it (gen's dead-static sweep); an
           ; 'inl one lays for no asm that names it
           (st && fnp ? (peep (ps 'sfns) <>f () @ was
                           (pin (ps 'sfns) <>f (? (ps 'curused || peep ps 'curctor () || was = 'used) 'used (ps 'curkwi || was = 'inl) 'inl 1))),
           ; a constructor or destructor: its slot in the arrays, laid once at the unit's end
            fnp ? (map (c \ pin ps 'ctors (elem (<>f . c) (peep ps 'ctors ()) ? (ps 'ctors) ((<>f . c) . peep ps 'ctors ()))) (peep ps 'curctor ())),
           ; a function may name its section and alignment too (where code lands, its spacing)
            sc && fnp ? (pin (ps 'sects) <>f sc),
            an && fnp ? (pin (ps 'aligns) <>f an),
            (ps 'curpfe @ pf (two? pf && fnp ? (pin (ps 'pfes) <>f pf))),
            (peep ps 'curthr () && elem <f '(gdecl xdecl) ? (map (p \ pin (ps 'sects) <p ".tdata") <>f)),
            <f = 'gdecl && (st || sc || 0 < va) ?
              (: (go2 prs) (atom? prs ? 1
                              (<<prs @ nm
                                 (st ? (pin (ps 'svars) nm (ps 'curused ? 'used 1)),
                                  sc && !(peep ps 'curthr ()) ? (pin (ps 'sects) nm sc),
                                  (max an0 (tdbase? <><prs (ps 'curtdbase) ? td 0)) @ a (0 < a ? (pin (ps 'aligns) nm a)),
                                  go2 >prs)))
                 (go2 <>f)),
           ; an alias names no storage: another name for a symbol in this TU; cgen lays the label
            (ps 'curalias @ al
               (atom? al ? ()
                  (: nms (? (<f = 'gdecl) (map cap <>f) fnp [<>f] ())
                     (go3 l) (atom? l ? 1
                                (pin (ps 'alias) <l <al,
                                 <>al ? (addweak ps <l),
                                 go3 >l))
                     (go3 nms)))),
            (ps 'curweak @ wk
               (!wk ? ()
                  (: nms (? (elem <f '(gdecl xdecl)) (map cap <>f)
                            fnp [<>f] ())
                     (go4 l) (atom? l ? 1 (addweak ps <l, go4 >l))
                     (go4 nms)))),
            (ps 'curhid ? (? (elem <f '(gdecl xdecl)) (pin ps 'hids (map cap <>f + ps 'hids))
                             fnp (pin ps 'hids (<>f . ps 'hids)))),
            peep ps 'curinl () && fnp ?
              (pin ps 'ainl (<>f . ps 'ainl)),
            peep ps 'curnoinl () && fnp ?
              (pin ps 'noinl (<>f . ps 'noinl)),
            peep ps 'curnopro () && fnp ?
              (pin ps 'nopro (<>f . ps 'nopro)),
            ; interrupt outranks signal, whichever declaration says it
            peep ps 'curisr () @ k (k && fnp && peep (ps 'isrs) <>f () != 'interrupt ? (pin (ps 'isrs) <>f k)),
            ; C11 6.7.4p7: a function every file-scope declaration of which says plain `inline`
            ; has no external definition here
            fnp ? (pin (ps 'c99inl) <>f (peep (ps 'c99inl) <>f 'inl = 'inl && ps 'curlink = 'inl ? 'inl 'ext)),
            pin ps 'curlink (),
            pin ps 'curkwi (),
            pin ps 'curstat (),
            pin ps 'curthr (),
            pin ps 'curalias (),
            pin ps 'curweak (),
            pin ps 'curhid (),
            pin ps 'curinl (),
            pin ps 'curnoinl (),
            pin ps 'curnopro (),
            pin ps 'curisr (),
            pin ps 'curused (),
            pin ps 'curctor (),
            pin ps 'curalign (),
            pin ps 'curtdal (),
            pin ps 'curtdbase (),
            pin ps 'curpfe (),
            pin ps 'curssp (),
            pin ps 'scopacc (),        ; what a file-scope specifier bound is nobody's to take back
            pin ps 'cursect ()))
       ; the prefix: the unit opens on an include, which ends at the first span no file names.
       ; -g keeps token cursors and a second pass carries enum hints: both parse whole
       snap? (!(string? (getenv "MOON_NOSNAP")) && !(opts 'dbg) && (#(keys eh) = 0))
       (bnd l) (? (atom? l) #toks (!(string? <><l)) <<l (bnd >l))
       k (snap? && two? spans && (<<spans = 0) && string? <><spans ? (bnd >spans) 0)
       kt (0 < k ? (drop k toks) ())
       pkey [tgt dia lz (opts 'swch) (opts 'uch) (opts 'ssp) (ps 'atomic)]
       ent (0 < k ? (psfind toks k pkey) ())
       took {}
       (tops ts2 acc)
        ; the hoisted block-scope externs lead the program; a later real definition takes the
        ; entry back (C's tentative rule)
        (? ((0 < k) && atom? ent && (ts2 == kt) && !(took 't)) (pin took 't 1, psput [(take k toks) k (pscopy ps) acc pkey], tops ts2 acc)
           (two? ts2 && tkk <ts2 = 'pack) (pin ps 'pack (tkv <ts2), tops >ts2 acc)   ; cpp's #pragma pack mark
           (atom? ts2) ((map (nm \ (peep (ps 'c99inl) nm () = 'inl && peep (ps 'sfns) nm () != 'used ? (pin (ps 'sfns) nm 'inl))) (keys (ps 'c99inl))),
                      (peep ps 'lazy () ? (lzres ps acc) acc) @ acc2
                      (acc2 = 'lazyfail ? acc2
                         (ps 'tgt = 'wasm && two? (peep ps 'ctors ()))   ; wasm's start function has no array to walk
                          (gripe () () () "__attribute__((constructor)) and destructor are not carried out on wasm")
                         ((elay ps (ldlay ps (bilay ps ['prog (ps 'hoist + rev acc2 + msasm ps + ctasm ps)]))) @ p2   ; the seams first: -g reads what elay kept
                         [1 p2 (ps 'stag) (ps 'sigs) (ps 'weaks)  ; an empty TU is valid
                            (ps 'sfns) (ps 'svars) (ps 'sects) (ps 'alias) (ps 'aligns) (ps 'ainl) (ps 'noinl)
                            (ps 'consts) (ps 'gregs) (ps 'anames) (ps 'pfes) (ps 'nopro) (ps 'hids) (ps 'famtag) (ps 'utag) (ps 'isrs) (ps 'ldtag) (ps 'gqs) (ps 'fasks) (peep ps 'edbg ())])))
           (pin ps 'tagmark (), ptop ps ts2 @ r
              (? !(two? r) (pfail ps ts2 spans toks)
                 (redecl ps <r @ why
                    (why ? (gripe (filat spans (#toks - #ts2)) (<>><ts2) () why)
                       ; a bare (tdef) after the form stands for the tag body it carried
                       (note <r, msren ps <r . acc @ a2 (tops <>r (peep ps 'tagmark () ? ('(tdef) . a2) a2))))))))
   ; the seam for enums: past parse an enum is the integer type it lays as. a unit that named
   ; one has its program and the tables gen reads laid; a subtree holding none is kept as it is.
   ; it runs last, so -g keeps what it erased: (prog stag sigs items locals), locals a function's
   ; C names -> the type declared, 'clash where two declarations of one name differ
   (elay ps prog)
    (? !(ps 'eany) prog
       (: (copy t) (foldl (a \ k \ pin a k (t k)) {} (keys t))
          (cname n) (string? n ? <(split "`" n) n)
          (note t p) (two? p && string? <p ?
                        (cname <p @ k (peep t k () @ () (pin t k (p 1)) old (old = 'clash || show old = show (p 1) ? t (pin t k 'clash)))))
          (rows x t) (? (atom? x) t
                        (x @ [('decl || 'sdecl) ps] (foldl note t ps) _ (rows >x (rows <x t))))
          lt (ps 'dbg ? (foldl (\ t f (f @ ['fn nm prms body] (pin t nm (rows body (foldl note {} prms))) _ t)) {} (prog 1)))
          _ (ps 'dbg ? (pin ps 'edbg [prog (copy (ps 'stag)) (copy (ps 'sigs)) (ps 'eitems) lt]))
          _ (each '(stag sigs globals types) (nm \ ps nm @ t (each (keys t) (key \ pin t key (enoff (t key))))))
          (enoff prog)))
   ; the seam: past parse a long double is its model's type, so gen never meets one. a unit that
   ; named one has its program and the tables gen reads laid, the struct tags holding one noted first
   (ldlay ps prog)
    (? !(ps 'ldany) prog
       (: k (tmld (ptm ps))
          ; a long double literal: binary128's or x87's exact bits (x87's folded hidden-bit), else a double
          (lay x) (? (x = 'ldouble) k
                     (two? x) (x @ ['flq v] (k @ 'f128 ['fq (cflo128 v)] 'f80 ['fq (cflow v 63 15)] 'f64 ['fq (cflow v 52 11)] ['flo (cflo v)]) _ (lay <x . lay >x))
                     x)
          st (ps 'stag)
          _ (each (keys st) (tag \ ldin? st ['struct tag] ? (pin (ps 'ldtag) tag 1)))
          _ (each '(stag sigs globals types) (nm \ ps nm @ t (each (keys t) (key \ pin t key (lay (t key))))))
          (lay prog)))
   ; the seam for _BitInt, the same: past parse one is its container, and a cast to one is the
   ; container's value brought to its width. a return, an initializer and a loose parameter on
   ; entry take the width of their type. a struct-passed one crosses a call as __bint_s, its
   ; bytes the container's, through a fresh local either way
   (bilay ps prog)
    (? !(ps 'biany) prog
       (: tm (ptm ps) cx {}
          st ['struct "__bint_s"]
          _ (pin (ps 'stag) "__bint_s" [[["lo" 0 'ullong] ["hi" 8 'ullong]] 16 8])
          (pun x a b) (: n (1 + peep ps 'bwn 0) t "__bw_\(n)"
                         (pin ps 'bwn n, ['sexpr [['decl [[t a x]]]] ['deref ['cast ['ptr b] ['addr ['var t]]]] b]))
          (abi t) (bistru? ps t ? st (lay t))
          (bini t i) (i @ ('init (x)) ['init [['cast t x]]] ['cast t i])
          (drow r) (r @ (v . (t && bint? t) . (i && two? i) . more) ([v t (bini t i)] + more) r)
          (entry p) (two? p && biloose? ps (p 1) ? [['expr ['asn ['var <p] ['cast (p 1) ['var <p]]]]] ())
          ; a struct-passed parameter arrives as __bw_NAME, read into NAME
          (sname p) "__bw_\(<p)"
          (sprm p) (bistru? ps (p 1) ? ([(sname p) st] + drop 2 p) (lay p))
          (sent p) (bistru? ps (p 1) ? [['decl [[<p (bicont tm (p 1)) (pun ['var (sname p)] st (bicont tm (p 1)))]]]] ())
          (lay x) (? (bint? x) (bicont tm x)
                     (two? x)
                      (x @ ['cast (t && bint? t) ['biabi e]] (pun (lay e) st (bicont tm t))
                           ['biarg t e] (pun (lay e) (bicont tm t) st)
                           ; a call whose answer goes unread, its cast dropped
                           ['biabi e] (lay e)
                           ['cast (t && bint? t) e] (binorm tm t (lay (biring t e)))
                           ['fn (nm && string? nm) prms body]
                            (: sg (peep (ps 'sigs) nm ()) rt (two? sg ? <sg 'int)
                               _ (pin cx 'rt rt)
                               ent ((two? sg && bims? ps sg ? [['expr ['msbitint]]]) + catmap sent prms + catmap entry prms)
                               b2 (two? ent && two? body && <body = 'blk ? ['blk (ent + body 1)] body)
                               ['fn nm (map sprm prms) (lay b2)])
                           ; a function's type: a struct-passed _BitInt its struct
                           ('fn (rt && !(string? rt)) . more) (['fn (abi rt)] + (two? more ? [(map abi <more)] + >more ()))
                           ['vaarg ap (t && bistru? ps t)] (pun ['vaarg (lay ap) st] st (bicont tm t))
                           ; a slot holds an int at least, which a big-endian narrow read misses
                           ['vaarg ap (t && bint? t)]
                            (: c (bicont tm t) w (tysz tm {} c < tmint tm ? (biu? t ? 'uint 'int) c)
                               (binorm tm t ['vaarg (lay ap) w]))
                           ['ret (e && two? e)]
                            (: rt (cx 'rt)
                               (? (bistru? ps rt) ['ret (pun (lay ['cast rt e]) (bicont tm rt) st)]
                                  (bint? rt) ['ret (lay ['cast rt e])]
                                  ['ret (lay e)]))
                           [(k && elem k '(decl gdecl)) rows] [k (map (r \ lay (drow r)) rows)]
                           _ (lay <x . lay >x))
                     x)
          ; a 'sigs row (ret params flag..), its struct-passed _BitInts their struct
          (lsig sg) (two? sg ? ([(abi <sg) (map abi (sg 1))] + drop 2 sg) sg)
          p2 (lay prog)
          _ (each '(stag globals types) (nm \ ps nm @ t (each (keys t) (key \ pin t key (lay (t key))))))
          _ (ps 'sigs @ t (each (keys t) (key \ pin t key (lsig (t key)))))
          p2))
   ; + - * and << leave the low n bits right whatever lies above them, so a ring op's operand of
   ; its own type, itself a ring op, takes no width of its own: the outermost brings the chain's
   (biring t e)
    (: (ring? x) (x @ ['bin (op && elem op '(+ - * shl)) _ _] 1 _ 0)
       (open x) (x @ ['cast t2 y] (t2 = t && ring? y ? (biring t y) x) x)
       (e @ ['cast t2 y] (t2 = t && ring? y ? (biring t y) e)
            ['bin (op && elem op '(+ - *)) x y] ['bin op (open x) (open y)]
            ['bin 'shl x y] ['bin 'shl (open x) y]
            e))
   (binorm tm t e)
    (: c (bicont tm t) n (t 1) u (t 2 = 'u)
       wc (8 * tysz tm {} c)
       ; the shift's type, an int at the least as C promotes
       st (8 * tmint tm < wc ? c (u ? 'uint 'int))
       k (8 * tysz tm {} st - n)
       (? (n = wc) ['cast c e]
          (u && wc <= 64) ['cast c ['bin '& ['cast st e] ['cast st ['num (2 ** n - 1)]]]]
          ; the left shift unsigned, where a signed one's overflow is undefined, from the signed
          ; value a floating one converts to
          ['cast c ['bin 'shr ['cast st ['bin 'shl ['cast (tusg st) ['cast st e]] ['num k]]] ['num k]]]))
   ; an ms_abi definition: the body lays as a static __msabi_NAME on the sysv side, its params read from
   ; the ms caller's slots, one array (msarg) the trampoline NAME (msasm) lays, keeping what ms keeps.
   ; an aggregate answers by the pointer msret takes, a large one's in slot 0
   (msname nm) "__msabi_\(nm)"
   (msren ps f)
    (f @ ('fn nm prms body)
          (peep (ps 'sigs) nm () @ sg
             (? !(3 < #sg && sg 3 = 'ms) f
                (: rt <sg agg (stru? (qbare rt)) h (msh ps rt)
                   (rd p i) (: t <>p a ['bin '+ ['var (msarg)] ['num (8 * (i + h))]]
                               ['decl [[<p t (msref? ps t ? ['deref ['deref ['cast ['ptr ['ptr (qbare t)]] a]]]
                                                 ['deref ['cast ['ptr (qbare t)] a]])]]])
                   ; an aggregate's return, through the pointer
                   (rw x) (? (atom? x) x
                             (<x = 'ret && two? >x && two? <>x) ['blk [['expr ['asn ['deref ['var (msret)]] <>x]] ['ret ()]]]
                             (map rw x))
                   ps2 ([[(msarg) '(ptr char)]] + (agg ? [[(msret) ['ptr (qbare rt)]]]))
                   _ (pin ps 'msdefs (nm . peep ps 'msdefs ()))
                   _ (pin (ps 'sigs) (msname nm) [(agg ? 'void rt) (map (p \ <>p) ps2) ()])
                   _ (pin (ps 'sfns) (msname nm) 1)
                   _ (peep (ps 'sects) nm () @ sc (sc ? (pin (ps 'sects) (msname nm) sc)))
                   ['fn (msname nm) ps2 ['blk ((bims? ps sg ? [['expr ['msbitint]]]) + map2i rd prms + [(agg ? (rw body) body)])]])))
        f)
   (map2i f l) (map (i \ f (l i) i) ^#l)
   ; each constructor's and destructor's word in .init_array / .fini_array, gcc's section
   ; names: a priority's in .NNNNN, which the link lays first, in order
   (ctasm ps)
    (: w (8 = psword ps)
       (sec k p) ((k = 'init ? ".init_array" ".fini_array") + (charm? p ? "." + snip (show (100000 + p)) 1 6 ""))
       (map ((nm k p) \ ['tasm (cats ["\t.pushsection \(sec k p),\"aw\"\n\t.p2align \(w ? 3 2)\n"
                                       "\t\(w ? ".quad" ".long") \(nm)\n\t.popsection\n"])])
            (rev (peep ps 'ctors ()))))
   (msasm ps)
    (map (nm \ (: sg (ps 'sigs nm)
                  sc (peep (ps 'sects) nm ".text")
                  vis (? (peep (ps 'sfns) nm ()) "" (elem nm (ps 'weaks)) "\t.weak \(nm)\n" "\t.globl \(nm)\n")
                  xs (map (i \ "\(16 * i)(%rsp)") ^10)
                  rt (qbare <sg) h (msh ps rt) pt (sg 1)
                  ; each register slot into the caller's shadow, a named float's from its xmm: the
                  ; args one array of words above the return address, 192 past the saves
                  (sp j) (: t (0 <= j - h < #pt ? (qbare (pt (j - h))))
                            (elem t '(half bf16 float double) ? "\tmovsd %xmm\(j),\(8 + 8 * j)(%rsp)\n"
                               "\tmov %\(["rcx" "rdx" "r8" "r9"] j),\(8 + 8 * j)(%rsp)\n"))
                  ['tasm (cats ["\t.pushsection \(sc),\"ax\"\n" vis "\t.type \(nm),@function\n\(nm):\n"
                                (cats (map sp ^4))
                                "\tpush %rdi\n\tpush %rsi\n\tsub $168,%rsp\n"
                                (cats (map (i \ "\tmovaps %xmm\(i + 6),\(xs i)\n") ^10))
                                "\tlea 192(%rsp),%rdi\n"
                                ; an aggregate's pointer: the caller's in slot 0, else a zeroed word of the frame
                                (? (h = 1) "\tmov 192(%rsp),%rsi\n" (stru? rt) "\tmovq $0,160(%rsp)\n\tlea 160(%rsp),%rsi\n" "")
                                "\tcall \(msname nm)\n"
                                (? (h = 1) "\tmov 192(%rsp),%rax\n" (stru? rt) "\tmov 160(%rsp),%rax\n"
                                   (elem rt '(i128 u128)) "\tmovq %rax,%xmm0\n\tmovq %rdx,%xmm1\n\tpunpcklqdq %xmm1,%xmm0\n" "")
                                (cats (map (i \ "\tmovaps \(xs i),%xmm\(i + 6)\n") ^10))
                                "\tadd $168,%rsp\n\tpop %rsi\n\tpop %rdi\n\tret\n"
                                "\t.size \(nm),.-\(nm)\n\t.popsection\n"])]))
         (rev (peep ps 'msdefs ())))
       (attrbad tgt toks spans @ ab (gripe? ab ? ab (two? ent ? (psgive ps (ent 2), tops kt (ent 3)) (tops toks ())))))
   ; an __attribute__ whose skip would change the code (cpp.l's gnuattrs 'no) refuses where
   ; written, each item read by its first word. -> a gripe | ()
   (attrbad tgt toks spans)
    (: ; inside __attribute__((, at paren depth d; w: the next word names an item
       ; (the opening or a `,` at its depth), so an argument never passes for one
       (item l i d w)
        (? (atom? l) ()
           (<l @ t
              (? (tp? t "(") (item >l (i + 1) (d + 1) ())
                 (tp? t ")") (d = 2 ? (scan >>l (i + 2)) (item >l (i + 1) (d - 1) ()))
                 (d = 2 && tp? t ",") (item >l (i + 1) d 1)
                 (w && elem (tkk t) '(id kw))
                  (: nm (tkk t = 'kw ? show (tkv t) (tkv t))
                     (attrdoes nm @ d (d = 'no || d = 'avr && tgt != 'avr) ?
                        (gripe (filat spans i) (<>>t) () "__attribute__((\(attrname nm))) is not carried out")
                        (item >l (i + 1) d ())))
                 (item >l (i + 1) d ()))))
       (scan l i)
        (? (atom? l) ()
           (: t <l
              (? (tkk t = 'id && elem (tkv t) '("__attribute__" "__attribute") && two? >l && tp? <>l "("
                  && two? >>l && tp? <>>l "(")
                  (item >>>l (i + 3) 2 1)
                 (scan >l (i + 1)))))
       (scan toks 0)))
) ; module 'moon
