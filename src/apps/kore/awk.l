; src/apps/kore/awk.l -- awk, the POSIX dialect; each regex compiled once and cached. not here:
; an RS other than newline, and printf's `*` width and `#` flag. also the shell's printf, over the same number engine.
(module 'kore
(borrow '(posix text re cal))

(:
   ; -- values --------------------------------------------------------------
   ; a value is () uninitialised, a number, a string, or ('sn n s), a strnum: input that looks
   ; numeric compares as a number and prints as it arrived ("007"). the empty question is a
   ; match on (), never truth: love's `nil?` answers 1 for 0 and "" too
   (aw-nil? ()) 1
   (aw-sn? ('sn . _)) 1
   (aw-numeric? v) !(string? v)          ; () and strnum both compare numeric
   (aw-blank? (32 || 9 || 10)) 1
   (aw-dig? c) (48 <= c <= 57)
   ; the numeric span of s inside [a,b): (past-the-end) -- a if there is no number
   (aw-nspan s a b)
    (: (run k) (k < b && aw-dig? (s k) ? (run (k + 1)) k)
       i1 (a < b && (s a @ (45 || 43) 1) ? (a + 1) a)
       i2 (run i1)
       i3 (i2 < b && s i2 = 46 ? (run (i2 + 1)) i2)
       (? (i2 = i1 && i3 = i2) a                       ; no digits at all
          (i3 < b && (s i3 = 101 || s i3 = 69))
           (: k (i3 + 1 < b && (s (i3 + 1) = 45 || s (i3 + 1) = 43) ?
                   (i3 + 2) (i3 + 1))
              k2 (run k)
              (k2 = k ? i3 k2))                          ; a bare e is not an exponent
          i3))
   ; the text of a number -> the number, correctly rounded as C's strtod; a whole value a
   ; double holds exactly comes back a charm
   (aw-parse s a b) (gem (snip s a b) @ v (abs v < 9.0e15 && v = int v ? (int v) v))
   ; awk's string->number: the longest numeric prefix, blanks first, 0 for none
   (aw-s2n s)
    (: n #s
       (sp k) (k < n && aw-blank? (s k) ? (sp (k + 1)) k)
       a (sp 0)
       e (aw-nspan s a n)
       (e = a ? 0 (aw-parse s a e)))
   ; does the whole text (blanks aside) read as a number -- the strnum question
   (aw-looks-num? s)
    (: n #s
       (sp k) (k < n && aw-blank? (s k) ? (sp (k + 1)) k)
       (bk k) (0 < k && aw-blank? (s (k - 1)) ? (bk (k - 1)) k)
       a (sp 0) b (bk n)
       (a >= b ? 0 (aw-nspan s a b = b)))
   ; a text off the input -> the value it should behave as
   (aw-mk s) (aw-looks-num? s ? ['sn (aw-s2n s) s] s)
   (aw-numv v) (? (aw-nil? v) 0 (string? v) (aw-s2n v) (aw-sn? v) <>v v)
   (aw-bool v) (? (aw-nil? v) 0
                  (string? v) (0 < #v)
                  (aw-sn? v) (<>v != 0)
                  (v != 0))

   ; -- the decimal engine: C's %f, %e and %g by hand --------------------------
   (aw-trunc x) (-9.0e18 < x < 9.0e18 ? (int x) x)
   (aw-inf? x) (abs x = 2.0 ** 2000)
   ; an integral double past a charm still owes its digits, and `int` overflows there: it is
   ; m*2^k for an exact m under 2^53, so take m as a charm and scale up through bigints, exact
   (aw-bigint x)
    (: a (abs x)
       (k j) (a / 2 ** j < 9.0e15 ? j (k (j + 1)))
       j (k 0)
       (int (x / 2 ** j) * 2 ** j))
   (aw-intstr x)
    (-9.0e18 < x < 9.0e18 ? (show (int x)) (show (aw-bigint x)))
   (aw-zeros k) (k < 1 ? "" ("0" + aw-zeros (k - 1)))
   (aw-spaces k) (k < 1 ? "" (" " + aw-spaces (k - 1)))
   (aw-lpad w s) (#s < w ? (aw-lpad w ("0" + s)) s)
   ; |x| > 0 -> the decimal exponent e with 1 <= |x|/10^e < 10
   (aw-exp10 a)
    (: q (aw-exact a)
       (ge e) (e < 0 ? (<>q <= <q * 10 ** (0 - e)) (<>q * 10 ** e <= <q)) ; a >= 10^e, exact
       (up e) (ge (e + 1) ? (up (e + 1)) e)
       (dn e) (ge e ? e (dn (e - 1)))
       (dn (up (aw-trunc (log a / log 10)))))
   ; a double as the exact fraction it is (num den): halving a big one and doubling a
   ; small one are both exact, so the scaling never rounds
   (aw-exact a)
    (9.0e15 <= a ?
       (: (dn b j) (b < 9.0e15 ? [(int b * 2 ** j) 1] (dn (b / 2) (j + 1))) (dn a 0))
       (: (up b j) (b = int b || 1100 < j ? [(int b) (2 ** j)] (up (b * 2) (j + 1))) (up a 0)))
   ; round(a * 10^nd) off that exact value, ties to even, as glibc rounds
   (aw-round a nd)
    (: q (aw-exact a)
       num (nd < 0 ? <q (<q * 10 ** nd))
       den (nd < 0 ? (<>q * 10 ** (0 - nd)) <>q)
       r (num // den) rem (num - r * den)
       (den < 2 * rem || 2 * rem = den && r % 2 = 1 ? (r + 1) r))
   ; a > 0 to p+1 significant digits -> (digits exponent), the carry to a new place taken
   (aw-edig a p)
    (: e (aw-exp10 a)
       r (aw-round a (p - e))
       ((10 ** (p + 1) <= r) ? [(show (aw-round a (p - e - 1))) (e + 1)] [(show r) e]))
   ; %.<nd>f
   (aw-fixed x nd)
    (: neg (x < 0)
       s (show (aw-round (abs x) nd))
       body (nd < 1 ? s
               (: p (aw-lpad (nd + 1) s)
                  m #p
                  (snip p 0 (m - nd) + "." + snip p (m - nd) m)))
       (neg ? ("-" + body) body))
   ; %.<nd>e
   (aw-expo x nd)
    (: neg (x < 0)
       a (abs x)
       sg (neg ? "-" "")
       (tl e) (show (e < 0 ? -e e) @ d
                 ("e" + (e < 0 ? "-" "+") + (#d < 2 ? ("0" + d) d)))
       (a = 0 ? (sg + aw-fixed 0 nd + tl 0)
          (: de (aw-edig a nd) ds <de
             (sg + snip ds 0 1 + (nd < 1 ? "" ("." + snip ds 1 #ds)) + tl <>de))))
   ; drop the trailing zeros of a fraction, then a bare trailing point
   (aw-strip s)
    (: n #s
       (dot k) (? (n <= k) -1 (s k = 46) k (dot (k + 1)))
       d (dot 0)
       (d < 0 ? s
          (: (bk k) (d < k && s (k - 1) = 48 ? (bk (k - 1)) k)
             b (bk n)
             (snip s 0 (b - 1 = d ? d b)))))
   ; %.<np>g -- e-form outside [-4, np), f-form inside, trailing zeros dropped
   (aw-gen x np0)
    (: np (np0 < 1 || np0)
       neg (x < 0)
       a (abs x)
       (a = 0 ? "0"
          (<>(aw-edig a (np - 1)) @ e
             (e < -4 || !(e < np) ?
                (: s (aw-expo x (np - 1))
                   n #s
                   (ep k) (? (n <= k) n (s k = 101 || s k = 69) k (ep (k + 1)))
                   i (ep 0)
                   (aw-strip (snip s 0 i) + snip s i n))
                (aw-strip (aw-fixed x (np - 1 - e)))))))
   ; a number as awk writes it: an integral value is its digits, whatever convfmt
   (aw-numstr x fmt)
    (x = aw-trunc x && !(aw-inf? x) ? (aw-intstr x) (aw-sprintf fmt [x] "%.6g"))
   (aw-str v cf) (? (aw-nil? v) ""
                    (string? v) v
                    (aw-sn? v) <>>v
                    (aw-numstr v cf))
   ; by character, as gawk's towupper/towlower: a byte no character wears goes through as is
   (aw-map-case s up)
    (: n #s o (jug 0)
       (go k) (n <= k ? (slurp o)
               (: c (s k) m (c < 128 ? 1 (cpn s k))
                ((? (c < 128) (put o (? (up && 97 <= c <= 122) (c - 32)
                                        (!up && 65 <= c <= 90) (c + 32)
                                        c))
                    (m < 1) (put o c)
                    (say o (utf8 ((up ? cpupper cplower) (cpat s k))))),
                 go (k + (m < 1 ? 1 m)))))
       (go 0))
   (aw-up s) (aw-map-case s 1)
   (aw-down s) (aw-map-case s 0)

   ; -- sprintf --------------------------------------------------------------
   (aw-sp-int x) (aw-intstr x)
   (aw-base n b caps)
    (: dg (caps ? "0123456789ABCDEF" "0123456789abcdef")
       (go v acc) (v = 0 ? acc (go (v // b) (string (dg (v % b)) + acc)))
       (n = 0 ? "0" (go n "")))
   ; a conversion's flags, width and precision -> (minus zero plus space w prec k)
   (aw-spec f n k0)
    (: (fl k m z p sp)
        (n <= k ? [m z p sp 0 -1 k]
         (f k @ c
            (c @ 45 (fl (k + 1) 1 z p sp)
                 48 (fl (k + 1) m 1 p sp)
                 43 (fl (k + 1) m z 1 sp)
                 32 (fl (k + 1) m z p 1)
                 (: (num j acc got) (j < n && aw-dig? (f j) ?
                                       (num (j + 1) (10 * acc + f j - 48) 1)
                                       [acc got j])
                    w (num k 0 0)
                    k2 <>>w
                    pr (k2 < n && f k2 = 46 ? (num (k2 + 1) 0 1) [0 0 k2])
                    [m z p sp <w (<>pr ? <pr -1) <>>pr]))))
       (fl k0 0 0 0 0))
   ; a width counts characters, as gawk's does
   (aw-pad m z w s)
    (cplen s @ t
       (? (t >= w) s
          m (s + aw-spaces (w - t))
          z (0 < t && (s 0 = 45 || s 0 = 43) ?
               (string (s 0) + aw-zeros (w - t) + snip s 1 t)
               (aw-zeros (w - t) + s))
          (aw-spaces (w - t) + s)))
   (aw-sgn p sp s) (? (0 < #s && s 0 = 45) s  p ("+" + s)  sp (" " + s)  s)
   ; one conversion at f k (which is a %) -> (next-k args-left), the text said into o;
   ; sg? writes inf's plus as gawk does
   (aw-conv o f n k l cf sg?)
    (aw-spec f n (k + 1) @ [m z pl spc w pr j]
     (n <= j ? (put o 37, [(k + 1) l])
        (: d (f j)
           v (two? l && <l)
           rest (two? l ? >l l)
           num (aw-numv v)
           done [(j + 1) rest]
           (aw-inf? num && elem d [100 105 111 117 120 88 102 70 101 69 103 71] ?
           (: s (num < 0 ? "-inf" (aw-sgn (pl || sg?) spc "inf"))
              (say o (aw-pad m 0 w (elem d [88 70 69 71] ? (aw-up s) s)), done))
           (d @ 37 (put o 37, [(j + 1) l])
              99
               (: t (? (aw-nil? v) "" (string? v) v (aw-sn? v) <>>v ())
                  c (aw-trunc num)
                  ; a number is a code point: a surrogate is a nul, as glibc's wcrtomb leaves it
                  s (? (string? t) (cpsnip t 0 1)
                       (55296 <= c < 57344) (string 0)
                       (127 < c < 1114112) (utf8 c)
                       (string c))
                  ; gawk pads a number's character by its bytes, a string's by characters
                  (say o (aw-pad m 0 (string? t ? w (w - #s + cplen s)) s), done))
              115
               (: s0 (aw-str v cf)
                  s (pr < 0 ? s0 (cpsnip s0 0 pr))
                  (say o (aw-pad m 0 w s), done))
              (100 || 105)
               (aw-sgn pl spc (aw-sp-int num) @ s
                  (say o (aw-pad m z w s), done))
              (111 || 120 || 88 || 117)
               (: x (aw-trunc num)
                  y (abs x)
                  s0 (d @ 111 (aw-base y 8 0)
                         117 (show y)
                         (aw-base y 16 (d = 88)))
                  s (x < 0 ? ("-" + s0) s0)
                  (say o (aw-pad m z w s), done))
              (102 || 70)
               (aw-sgn pl spc (aw-fixed num (pr < 0 ? 6 pr)) @ s
                  (say o (aw-pad m z w s), done))
              (101 || 69)
               (: s0 (aw-expo num (pr < 0 ? 6 pr))
                  s (aw-sgn pl spc (d = 69 ? (aw-up s0) s0))
                  (say o (aw-pad m z w s), done))
              (103 || 71)
               (: s0 (aw-gen num (pr < 0 ? 6 pr))
                  s (aw-sgn pl spc (d = 71 ? (aw-up s0) s0))
                  (say o (aw-pad m z w s), done))
              (put o 37, [(k + 1) l])))))
     [(k + 1) l])
   (aw-lay f as cf sg?)
    (: n #f o (jug 0)
       (go k l)
        (n <= k ? (slurp o)
         (f k @ c
          (c = 37 && k + 1 < n ?
             (aw-conv o f n k l cf sg? @ [nk rest] (go nk rest) (slurp o))
             (put o c, go (k + 1) l))))
       (go 0 as))
   (aw-sprintf f as cf) (aw-lay f as cf 1)
   ; C's sprintf, pic's and grap's
   (aw-csprintf f as cf) (aw-lay f as cf 0)

   ; -- printf, the shell's ----------------------------------------------------
   ; the format walked as C walks it; each argument read as C's strto* reads it, so a word not
   ; wholly a number is said on err, printed as far as it went, and the status left 1. the
   ; format is reused while arguments remain. no %a
   (pf-die m) (flush out, udie 1 ("printf: " + m))
   ; the escapes are u.l's, which echo -e shares
   (pf-esc s k b?) (uesc s k b? "printf")
   (pf-bexp s) (ubexp s "printf")
   (pf-bad st w m) (say err ("printf: '" + w + "': " + m + "\n"), pin st 'bad 1)
   (pf-cchar st w)                     ; 'c and "c: the character's code
    (#w @ n
       ((2 < n ? (say err ("printf: warning: " + snip w 2 n
                           + ": character(s) following character constant have been ignored\n")) 0),
        n < 2 ? 0 (w 1)))
   ; an argument as a number: a quoted character's code, else f's reading of it from a,
   ; past its blanks, n its length
   (pf-arg st w f)
    (#w @ n
       (0 < n && (w 0 = 39 || w 0 = 34) ? (pf-cchar st w)
        (: (sp k) (k < n && (w k = 32 || w k = 9 || w k = 10) ? (sp (k + 1)) k)
           (f n (sp 0)))))
   ; an argument as a whole number: C's strtoimax (strtoumax under u?, a minus wrapping)
   (pf-int st w u?)
    (pf-arg st w (n \ a \
        (: neg (a < n && w a = 45)
           b (a < n && (w a = 45 || w a = 43) ? (a + 1) a)
           hx (b + 2 < n && w b = 48 && (w (b + 1) = 120 || w (b + 1) = 88) && 0 <= hexv (w (b + 2)))
           base (? hx 16 (b < n && w b = 48) 8 10)
           s0 (hx ? (b + 2) b)
           (go j acc) ((j < n ? (hexv (w j)) -1) @ d
                         (0 <= d && d < base ? (go (j + 1) (acc * base + d)) [acc j]))
           r (go s0 0)
           v0 <r e <>r
           lim (u? || !neg ? (u? ? 18446744073709551615 9223372036854775807) 9223372036854775808)
           v1 (lim < v0 ? (pf-bad st w "Numerical result out of range", lim) v0)
           v (neg ? (0 - v1) v1)
           ((? (e = s0) (pf-bad st w "expected a numeric value")
               (e < n && !(lim < v0)) (pf-bad st w "value not completely converted")
               0),
            u? && v < 0 ? (v + 18446744073709551616) v))))
   ; an argument as a real: C's strtold, and inf and nan by name
   (pf-flt st w)
    (pf-arg st w (n \ a \
        (: b (a < n && (w a = 45 || w a = 43) ? (a + 1) a)
           neg (a < n && w a = 45)
           lw (aw-down (snip w b n))
           (? (lw = "inf" || lw = "infinity") (neg ? '-inf 'inf)
              (lw = "nan") 'nan
              (b + 1 < n && w b = 48 && (w (b + 1) = 120 || w (b + 1) = 88)) (pf-hexflt st w b neg)
              (aw-nspan w a n @ e
                 (e = a ? (pf-bad st w "expected a numeric value", 0)
                  (aw-parse w a e @ v
                     (e < n ? (pf-bad st w "value not completely converted") 0,
                      v))))))))
   ; 0x h.h p e: the mantissa's digits, then the binary exponent
   (pf-hexflt st w b neg)
    (: n #w
       (dg j acc sc dot) ((j < n ? (hexv (w j)) -1) @ d
                            (? (0 <= d) (dg (j + 1) (acc * 16 + d) (dot ? (sc * 16) sc) dot)
                               (j < n && w j = 46 && !dot) (dg (j + 1) acc sc 1)
                               [acc sc j]))
       r (dg (b + 2) 0 1 0)
       e (r 2)
       pe (e + 1 < n && (w e = 112 || w e = 80) ?
             (: sg (w (e + 1) = 45 ? -1 1) st2 (w (e + 1) = 45 || w (e + 1) = 43 ? (e + 2) (e + 1))
                (ex j acc) (j < n && 48 <= w j && w j <= 57 ? (ex (j + 1) (acc * 10 + w j - 48)) [acc j])
                x (ex st2 0)
                (<>x = st2 ? [0 e] [(sg * <x) <>x]))
             [0 e])
       v (<r / (r 1) * 2.0 ** <pe)
       (<>pe < n ? (pf-bad st w "value not completely converted") 0,
        neg ? (0 - v) v))
   ; GNU's %q: bare when every byte is safe, '..' when printable, ".." when a ' is the
   ; one reason not to use '..', and a control byte as its own $'\n' between quotes
   (pf-safe? c) (? (97 <= c <= 122 || 65 <= c <= 90 || 48 <= c <= 57) 1
                   (elem c [37 43 44 45 46 47 58 61 64 94 95]) 1 0)
   (pf-q s)
    (: n #s
       (all p) (: (go k) (? (n <= k) 1 (p (s k)) (go (k + 1)) 0) (go 0))
       odd? (c \ (c < 32 || 126 < c))
       (? (n = 0) "''"
          (all pf-safe?) s
          (all (c \ !(odd? c)))
           (? (nelem 39 s) ("'" + s + "'")
              (all (c \ (nelem c [36 96 34 92 33]))) ("\"" + s + "\"")
              (: (go k acc) (? (n <= k) (acc + "'")
                               (s k = 39) (go (k + 1) (acc + "'\\''"))
                               (go (k + 1) (acc + string (s k))))
                 (go 0 "'")))
          ; a run of odd bytes leaves the quote for one $'..' of escapes
          (: (esc c) (c @ 10 "\\n" 9 "\\t" 13 "\\r" 27 "\\E" 7 "\\a" 8 "\\b" 12 "\\f" 11 "\\v"
                        ("\\" + zpad 3 (radix c 8)))
             (go k acc md)               ; md 1 inside '..', 2 inside $'..'
              (? (n <= k) (acc + "'")
                 (odd? (s k)) (go (k + 1) (acc + (md = 1 ? "'$'" "") + esc (s k)) 2)
                 (: c (s k)
                    pre (md = 2 ? "''" "")
                    (go (k + 1) (acc + pre + (c = 39 ? "'\\''" (string c))) 1)))
             (go 0 "'" 1))))
   ; the laid field: pre (a sign or 0x) and the digits, spaces or zeros to the width
   (pf-lay m z w pre body)
    (#pre + #body @ t
       (? (w <= t) (pre + body)
          m (pre + body + aw-spaces (w - t))
          z (pre + aw-zeros (w - t) + body)
          (aw-spaces (w - t) + pre + body)))
   (pf-sign pl sp neg) (? neg "-" pl "+" sp " " "")
   (pf-real d x pr alt)                ; f F e E g G of a finite x, unsigned
    (: a (abs x) p (pr < 0 ? 6 pr)
       ; # keeps the point, and g's trailing zeros
       (dot t) (elem 46 t ? t
                (: (ep k) (? (#t <= k) k (t k = 101) k (ep (k + 1)))
                   i (ep 0) (snip t 0 i + "." + snip t i #t)))
       gp (p = 0 ? 1 p)
       s (d @ (102 || 70) (aw-fixed a p)
              (101 || 69) (aw-expo a p)
              (? !alt (aw-gen a gp)
                 (a = 0) (aw-fixed 0 (gp - 1))
                 (<>(aw-edig a (gp - 1)) @ e
                    (e < -4 || !(e < gp) ? (aw-expo a (gp - 1)) (aw-fixed a (gp - 1 - e))))))
       s2 (alt ? (dot s) s)
       (elem d [70 69 71] ? (aw-up s2) s2))
   ; one conversion at f k (a %) -> (next args-left) | 'stop
   (pf-conv st f k l)
    (: n #f
       (flags j m z pl sp alt)
        ((j < n ? (f j) 0) @ c
           (c @ 45 (flags (j + 1) 1 z pl sp alt)  48 (flags (j + 1) m 1 pl sp alt)
                43 (flags (j + 1) m z 1 sp alt)   32 (flags (j + 1) m z pl 1 alt)
                35 (flags (j + 1) m z pl sp 1)    39 (pin st 'grp 1, flags (j + 1) m z pl sp alt)
                [j m z pl sp alt]))
       _ (pin st 'grp 0)
       fr (flags (k + 1) 0 0 0 0 0)
       (num j) (: (go i acc) (i < n && 48 <= f i && f i <= 57 ? (go (i + 1) (acc * 10 + f i - 48)) [acc i])
                  (go j 0))
       (arg a) (two? a ? <a "")
       ; an argument that is not there reads as 0, and says nothing
       (int a u?) (two? a ? (pf-int st <a u?) 0)
       j0 <fr
       ; the width: digits, or * off the arguments (a minus there is the - flag)
       wr (j0 < n && f j0 = 42 ? [(int l 0) (j0 + 1) (two? l ? >l l)]
           (num j0 @ r [<r <>r l]))
       w0 <wr j1 <>wr l1 <>>wr
       m (fr 1 || w0 < 0) w (abs w0)
       pr (j1 < n && f j1 = 46 ?
             (j1 + 1 < n && f (j1 + 1) = 42 ?
                [(int l1 0) (j1 + 2) (two? l1 ? >l1 l1)]
                (num (j1 + 1) @ r [<r <>r l1]))
             [-1 j1 l1])
       p (<pr < 0 ? -1 <pr) j2 <>pr l2 <>>pr
       ; C's length modifiers are taken and change nothing
       (skip i) (i < n && elem (f i) [104 108 76 106 122 116] ? (skip (i + 1)) i)
       j3 (skip j2)
       d (j3 < n ? (f j3) -1)
       a (arg l2) rest (two? l2 ? >l2 l2)
       z (fr 2) pl (fr 3) sp (fr 4) alt (fr 5)
       spec (snip f k (j3 < n ? (j3 + 1) n))
       ; GNU's refusals: %b and %q stand bare; # never on c d i s u, 0 never on c s, a
       ; precision never on c, the ' grouping never on c e E o s x X
       plain (j3 = k + 1)
       ((elem d [98 113] && !plain
         || alt && elem d [99 100 105 115 117] || z && elem d [99 115]
         || d = 99 && !(<pr < 0 && j2 = j1) || st 'grp && elem d [99 101 69 111 115 120 88] ?
           (pf-die (spec + ": invalid conversion specification")) 0),
        (? (d = 37 && j3 = k + 1) (put out 37, [(j3 + 1) l])
           (d = 115)
            ((p < 0 || #a <= p ? a (snip a 0 p)) @ s
               (say out (pf-lay m 0 w "" s), [(j3 + 1) rest]))
           (d = 99)
            (say out (pf-lay m 0 w "" (string (0 < #a ? (a 0) 0))), [(j3 + 1) rest])
           (d = 98)
            (: r (pf-bexp a)
               s (p < 0 || #<r <= p ? <r (snip <r 0 p))
               (say out (pf-lay m 0 w "" s),
                <>r ? 'stop [(j3 + 1) rest]))
           (d = 113) (say out (pf-lay m 0 w "" (pf-q a)), [(j3 + 1) rest])
           (d = 100 || d = 105)
            (: v (int l2 0)
               ds (show (abs v))
               ds2 (? (p = 0 && v = 0) "" (0 < p) (aw-lpad p ds) ds)
               (say out (pf-lay m (z && p < 0) w (pf-sign pl sp (v < 0)) ds2),
                [(j3 + 1) rest]))
           (elem d [111 117 120 88])
            (: v (int l2 1)
               ds (d @ 111 (aw-base v 8 0) 117 (show v) (aw-base v 16 (d = 88)))
               ds1 (? (p = 0 && v = 0) "" (0 < p) (aw-lpad p ds) ds)
               ds2 (alt && d = 111 && !(0 < #ds1 && ds1 0 = 48) ? ("0" + ds1) ds1)
               pre (? (alt && 0 < v && d = 120) "0x" (alt && 0 < v && d = 88) "0X" "")
               (say out (pf-lay m (z && p < 0) w pre ds2),
                [(j3 + 1) rest]))
           (elem d [102 70 101 69 103 71])
            (: x (two? l2 ? (pf-flt st a) 0)
               up (elem d [70 69 71])
               (fin s neg) (say out (pf-lay m z w (pf-sign pl sp neg) s))
               ((? (x = 'nan) (say out (pf-lay m 0 w "" (up ? "NAN" "nan")))
                   (x = 'inf || x = '-inf)
                    (say out (pf-lay m 0 w (pf-sign pl sp (x = '-inf)) (up ? "INF" "inf")))
                   (fin (pf-real d x p alt) (x < 0))),
                [(j3 + 1) rest]))
           (pf-die (spec + ": invalid conversion specification")))))
   ; one pass of the format -> (args-left used?) | 'stop
   (pf-pass st f l)
    (: n #f
       (go k l u)
        (n <= k ? [l u]
         (f k @ c
            (? (c = 92 && k + 1 < n)
               (pf-esc f (k + 1) 0 @ e
                  (e = 'stop ? 'stop (say out <e, go <>e l u)))
               (c = 37)
                (k + 1 < n ?
                   (pf-conv st f k l @ r
                      (r = 'stop ? 'stop (go <r <>r (u || !(<>r = l)))))
                   (pf-die "%: invalid conversion specification"))
               (put out c, go (k + 1) l u))))
       (go 0 l 0))
   (printf-main as0)
    (: as (two? as0 && <as0 = "--" ? >as0 as0)          ; -- ends the options, as POSIX's
       _ (two? as ? 0 (udie 1 "printf: missing operand\nTry 'printf --help' for more information."))
       st {'bad 0}
       f <as
       (go l) (pf-pass st f l @ r
                 (? (r = 'stop) ()
                    (two? <r && <>r) (go <r)
                    (two? <r)
                     (say err ("printf: warning: ignoring excess arguments, starting with '" + <<r + "'\n"))
                    ()))
       (go >as,
        flush out,
        st 'bad ? 1 0))

   ; -- the lexer -----------------------------------------------------------
   ; every refusal from here down leaves through one scare, caught in awk-main:
   ; a syntax error is not a value any caller could do anything with
   (aw-err m) (scare 'awk-err m)
   (aw-alp? c) (97 <= c <= 122 || 65 <= c <= 90 || c = 95)
   (aw-aln? c) (aw-alp? c || aw-dig? c)
   (aw-kw? w) (elem w '("BEGIN" "END" "function" "func" "if" "else" "while"
                           "for" "do" "break" "continue" "next" "exit" "return"
                           "delete" "in" "print" "printf" "getline"))
   ; the / is two tokens depending on what came before it: division after a
   ; value, and the opening of a regex everywhere else. this is the whole reason
   ; the lexer carries the previous token
   (aw-div? t)
    (aw-nil? t ? 0
     (<t @ ('num || 'str || 'name || 'ere) 1
           'op (elem <>t '(")" "]" "++" "--"))
           0))
   aw-ops '("**=" "+=" "-=" "*=" "/=" "%=" "^=" "==" "!=" "<=" ">=" "&&" "||"
            "++" "--" "!~" ">>" "**" "{" "}" "(" ")" "[" "]" ";" "," "+" "-"
            "*" "/" "%" "^" "!" ">" "<" "|" "?" ":" "~" "$" "=")
   ; the first of ops (the longest first) at k -> [text next] | ()
   (aw-op-in ops s n k)
    (: (has t) (#t @ m (k + m <= n && t = snip s k (k + m)))
       (try (w . u)) (has w ? [w (k + #w)] (try u))
       (try ops))
   (aw-op-at s n k) (aw-op-in aw-ops s n k @ [w j] [(w @ "**" "^" "**=" "^=" w) j] ())
   (aw-esc c) (c @ 110 10  116 9  114 13  92 92  34 34
                   47 47  97 7  98 8  102 12  118 11  c)
   ; a "..." body from i (past the quote) -> [text next]; the escapes are eaten here
   (aw-strlit s n i)
    (: o (jug 0)
       (go k) (n <= k ? (aw-err "unterminated string")
               (s k @ c
                (c @- (put o c, go (k + 1))
                 34 [(slurp o) (k + 1)]
                 (92 && k + 1 < n)
                  (s (k + 1) @ d
                     (48 <= d <= 55 ?
                        (:- (oct (k + 1) 0 0 @ [v j] (put o v, go j) ())
                         (oct j v cnt)
                          (cnt < 3 && j < n && 48 <= s j <= 55 ?
                             (oct (j + 1) (8 * v + s j - 48) (cnt + 1))
                             [v j]))
                        (put o (aw-esc d), go (k + 2)))))))
       (go i))
   ; a /.../ body from i -> [text next]; only \/ is eaten, the rest is the engine's
   (aw-erelit s n i)
    (: o (jug 0)
       (go k) (n <= k ? (aw-err "unterminated regex")
               (s k @ c
                (c @- (put o c, go (k + 1))
                 47 [(slurp o) (k + 1)]
                 10 (aw-err "newline in regex")
                 (92 && k + 1 < n)
                  (s (k + 1) @ d
                     (d = 47 ? (put o 47, go (k + 2))
                      (put o 92, put o d, go (k + 2)))))))
       (go i))
   (aw-lex src)
    (: n #src
       (eol j) (j < n && src j != 10 ? (eol (j + 1)) j)
       (wd j) (j < n && aw-aln? (src j) ? (wd (j + 1)) j)
       (go k prev acc)
        (n <= k ? (rev (['eof ""] . acc))
         (src k @ c
          (c @ (32 || 9 || 13) (go (k + 1) prev acc)
               35 (go (eol k) prev acc)
               ; a backslash-newline is a continuation: neither token nor break
               92 (go (k + 1 < n && src (k + 1) = 10 ? (k + 2) (k + 1)) prev acc)
               10 (['nl ""] @ t (go (k + 1) t (t . acc)))
               34 (aw-strlit src n (k + 1) @ [s j]
                    (['str s] @ t (go j t (t . acc))) ())
               (?- (aw-op-at src n k @ [w j]
                     (['op w] @ t (go j t (t . acc)))
                     (aw-err ("unexpected character " + string c)))
                (c = 47 && !(aw-div? prev))
                 (aw-erelit src n (k + 1) @ [s j]
                   (['ere s] @ t (go j t (t . acc))) ())
                (aw-dig? c || c = 46 && k + 1 < n && aw-dig? (src (k + 1)))
                 (: e (aw-nspan src k n)
                    t ['num (aw-parse src k e)]
                    (go e t (t . acc)))
                (aw-alp? c)
                 (: e (wd k)
                    w (snip src k e)
                    ; a ( glued to the name is a call; spaced, it is concatenation
                    t (? (aw-kw? w) ['kw w]
                         (e < n && src e = 40) ['fname w]
                         ['name w])
                    (go e t (t . acc)))))))
       (go 0 () ()))

   ; -- the parser ----------------------------------------------------------
   ; every door answers [node rest]; a refusal scares, so nothing here carries a
   ; failure shape and the arms stay readable
   (aw-k? ts k) (two? ts && <<ts == k)
   (aw-op? ts v) (two? ts && <<ts == 'op && <><ts = v)
   (aw-kwd? ts v) (two? ts && <<ts == 'kw && <><ts = v)
   (aw-eof? ts) (two? ts ? (aw-k? ts 'eof) 1)
   (aw-nl ts) (aw-k? ts 'nl ? (aw-nl >ts) ts)             ; newlines only
   (aw-term ts) (aw-k? ts 'nl || aw-op? ts ";" ? (aw-term >ts) ts)
   (aw-want ts v m) (aw-op? ts v ? >ts (aw-err m))
   (aw-lval? e) (<e @ ('var || 'field || 'idx) 1 0)
   aw-assigns '("=" "+=" "-=" "*=" "/=" "%=" "^=")
   aw-rels '("<" "<=" "==" "!=" ">=" ">")
   aw-bis '("length" "substr" "index" "split" "sub" "gsub" "match" "sprintf"
            "sin" "cos" "atan2" "exp" "log" "sqrt" "int" "rand" "srand"
            "tolower" "toupper" "system" "close" "fflush" "strftime" "systime" "mktime")
   ; can this token open an operand -- the whole of concatenation's grammar
   (aw-starts? ts)
    (two? ts &&
     (<<ts @ ('num || 'str || 'ere || 'name || 'fname) 1
             'op (elem <><ts '("$" "(" "!" "++" "--"))
             0))
   ; a comma-separated expression list, closed by the caller
   (aw-elist ts ng acc)
    (aw-e-assign ts ng @ [e r]
      (aw-op? r "," ? (aw-elist (aw-nl >r) ng (e . acc)) [(rev (e . acc)) r])
      ())
   (aw-subs ts)                                  ; [ e , e .. ] -> [subs rest]
    (aw-elist ts 0 () @ [es r]
      [es (aw-want r "]" "expected ] after a subscript")] ())
   (aw-e-prim ts ng)
    (atom? ts ? (aw-err "unexpected end of program")
     (: t <ts k <t v <>t r >ts
        (k @ 'num [['num v] r]
             'str [['str v] r]
             'ere [['ere v] r]
             'name
              (? (aw-op? r "[") (aw-subs >r @ [es r2] [['idx v es] r2] ())
                 (elem v aw-bis) [['bi v ()] r]
                 [['var v] r])
             'fname
              (aw-want r "(" "expected (" @ r2
                 (aw-op? r2 ")" ?
                    [(elem v aw-bis ? ['bi v ()] ['call v ()]) >r2]
                    (aw-elist (aw-nl r2) 0 () @ [es r3]
                      (aw-want r3 ")" "expected ) after the arguments" @ r4
                         [(elem v aw-bis ? ['bi v es] ['call v es]) r4])
                      ())))
             'kw
              (v @ "getline"
                 (aw-getvar r ng @ [lv r2]
                   (aw-op? r2 "<" ?
                      (aw-e-prim >r2 ng @ [f r3] [['getl "<" lv f] r3] ())
                      [['getl () lv ()] r2])
                   ())
                 (aw-err ("`" + v + "' is not an expression")))
             (?- (aw-err ("unexpected `" + (string? v ? v "") + "'"))
              (aw-op? ts "$") (aw-e-prim r ng @ [e r2] [['field e] r2] ())
              (aw-op? ts "!") (aw-e-un r ng @ [e r2] [['not e] r2] ())
              (aw-op? ts "++" || aw-op? ts "--")
               (aw-e-prim r ng @ [e r2]
                 (aw-lval? e ? [['pre v e] r2] (aw-err "++ wants a variable")) ())
              (aw-op? ts "(")
               (aw-elist (aw-nl r) 0 () @ [es r2]
                 (aw-want r2 ")" "expected )" @ r3
                    (two? >es ? [['glist es] r3] [['grp <es] r3]))
                 ())))))
   ; the name a getline reads into -> [lvalue rest], () for the record
   (aw-getvar ts ng)
    (aw-k? ts 'name || aw-op? ts "$" ?
       (aw-e-prim ts ng @ [e r] (aw-lval? e ? [e r] (aw-err "getline wants a variable")) ())
       [() ts])
   (aw-e-post ts ng)
    (aw-e-prim ts ng @ [e r]
      ((aw-op? r "++" || aw-op? r "--") && aw-lval? e ?
         [['post <><r e] >r] [e r])
      ())
   (aw-e-pow ts ng)
    (aw-e-post ts ng @ [a r]
      (aw-op? r "^" ? (aw-e-un >r ng @ [b r2] [['pow a b] r2] ()) [a r])
      ())
   (aw-e-un ts ng)
    (? (aw-op? ts "!") (aw-e-un >ts ng @ [e r] [['not e] r] ())
       (aw-op? ts "-") (aw-e-un >ts ng @ [e r] [['neg e] r] ())
       (aw-op? ts "+") (aw-e-un >ts ng @ [e r] [['pos e] r] ())
       (aw-e-pow ts ng))
   ; sub's leaning left, joined by any of ops
   (aw-chain sub ops ts ng)
    (sub ts ng @ [a r]
      (: (go n m)
          (two? m && <<m == 'op && elem <><m ops ?
             (sub >m ng @ [b m2] (go ['bin <><m n b] m2) ())
             [n m])
         (go a r))
      ())
   (aw-e-mul ts ng) (aw-chain aw-e-un ["*" "/" "%"] ts ng)
   (aw-e-add ts ng) (aw-chain aw-e-mul ["+" "-"] ts ng)
   ; concatenation is the operator with no spelling: two operands side by side
   (aw-e-cat ts ng)
    (aw-e-add ts ng @ [a r]
      (: (go n m)
          (aw-starts? m ? (aw-e-add m ng @ [b m2] (go ['cat n b] m2) ()) [n m])
         (go a r))
      ())
   ; "cmd" | getline: the command is a whole concatenation
   (aw-e-pipe ts ng)
    (aw-e-cat ts ng @ [a r]
      (: (go n m)
          (aw-op? m "|" && aw-kwd? >m "getline" ?
             (aw-getvar >>m ng @ [lv m2] (go ['getl "|<" lv n] m2) ())
             [n m])
         (go a r))
      ())
   ; non-associative, like awk: a < b < c is a parse error there and here too,
   ; which is why this takes one relop and stops
   (aw-e-rel ts ng)
    (aw-e-pipe ts ng @ [a r]
      (aw-k? r 'op && elem <><r (ng ? '("<" "<=" "==" "!=" ">=") aw-rels) ?
         (aw-e-pipe >r ng @ [b r2] [['cmp <><r a b] r2] ())
         [a r])
      ())
   (aw-e-match ts ng)
    (aw-e-rel ts ng @ [a r]
      (: (go n m)
          (aw-op? m "~" || aw-op? m "!~" ?
             (aw-e-rel >m ng @ [b m2] (go ['match (<><m = "!~") n b] m2) ())
             [n m])
         (go a r))
      ())
   (aw-e-in ts ng)
    (aw-e-match ts ng @ [a r]
      (: (go n m)
          (aw-kwd? m "in" ?
             (aw-k? >m 'name ?
                (go ['inarr (<n == 'glist ? <>n [n]) <><>m] >>m)
                (aw-err "in wants an array name"))
             [n m])
         (go a r))
      ())
   (aw-e-and ts ng)
    (aw-e-in ts ng @ [a r]
      (: (go n m)
          (aw-op? m "&&" ? (aw-e-in (aw-nl >m) ng @ [b m2] (go ['and n b] m2) ())
             [n m])
         (go a r))
      ())
   (aw-e-or ts ng)
    (aw-e-and ts ng @ [a r]
      (: (go n m)
          (aw-op? m "||" ? (aw-e-and (aw-nl >m) ng @ [b m2] (go ['or n b] m2) ())
             [n m])
         (go a r))
      ())
   (aw-e-tern ts ng)
    (aw-e-or ts ng @ [c r]
      (aw-op? r "?" ?
         (aw-e-tern (aw-nl >r) ng @ [a r2]
           ((aw-op? r2 ":" ? (aw-nl >r2) (aw-err "expected : in ?:")) @ r3
              (aw-e-tern r3 ng @ [b r4] [['cond c a b] r4] ()))
           ())
         [c r])
      ())
   (aw-e-assign ts ng)
    (aw-e-tern ts ng @ [n r]
      (aw-k? r 'op && elem <><r aw-assigns && aw-lval? n ?
         (aw-e-assign (aw-nl >r) ng @ [v r2] [['assign <><r n v] r2] ())
         [n r])
      ())
   (aw-expr ts) (aw-e-assign ts 0)

   ; -- statements ----------------------------------------------------------
   (aw-body ts)                                  ; the statement a control form owns
    (aw-stmt (aw-nl ts))
   (aw-block ts)                                 ; { .. } -> [stmts rest]
    (: r (aw-want ts "{" "expected {")
       (go m acc)
        (aw-term m @ m2
           (? (aw-op? m2 "}") [(rev acc) >m2]
              (aw-eof? m2) (aw-err "unexpected end of program: a { is unclosed")
              (aw-stmt m2 @ [s r2] (go r2 (s . acc)) ())))
       (go r ()))
   (aw-redir ts)                                 ; -> [redir rest]
    (aw-op? ts ">" || aw-op? ts ">>" || aw-op? ts "|" ?
       (<><ts @ mode
          (aw-e-cat >ts 1 @ [e r] [[mode e] r] ()))
       [() ts])
   (aw-prargs ts)                                ; print's list -> [args redir rest]
    (aw-k? ts 'nl || aw-op? ts ";" || aw-op? ts "}" || aw-eof? ts
     || aw-op? ts ">" || aw-op? ts ">>" || aw-op? ts "|" ?
       (aw-redir ts @ [rd r] [() rd r] ())
       (aw-elist ts 1 () @ [es r]
         ; `print (a, b)` is the whole list in brackets, not one grouped operand
         ((atom? >es && <<es == 'glist ? <><es es) @ es2
            (aw-redir r @ [rd r2] [es2 rd r2] ()))
         ()))
   (aw-simple ts)                                ; a statement with no body of its own
    (: t <ts k <t v <>t r >ts
       ((k == 'kw && v) @- (aw-expr ts @ [e r2] [['expr e] r2] ())   ; a keyword's text, or not one
        "print" (aw-prargs r @ [es rd r2] [['print es rd] r2] ())
        "printf" (aw-prargs r @ [es rd r2]
                   (two? es ? [['printf es rd] r2] (aw-err "printf wants a format")) ())
        "next" [['next] r]
        "break" [['break] r]
        "continue" [['cont] r]
        "exit" (aw-starts? r ? (aw-expr r @ [e r2] [['exit e] r2] ()) [['exit ()] r])
        "return" (aw-starts? r ? (aw-expr r @ [e r2] [['ret e] r2] ()) [['ret ()] r])
        "delete"
         (? !(aw-k? r 'name) (aw-err "delete wants an array")
            (aw-op? >r "[") (aw-subs >>r @ [es r2] [['del <><r es] r2] ())
            [['delall <><r] >r])))
   (aw-stmt ts)
    (? (aw-op? ts "{") (aw-block ts @ [ss r] [['blk ss] r] ())
       (aw-op? ts ";") [['nop] >ts]
       (aw-kwd? ts "if")
        (aw-want >ts "(" "expected ( after if" @ r
           (aw-expr (aw-nl r) @ [c r2]
             (aw-want r2 ")" "expected ) after the if condition" @ r3
                (aw-body r3 @ [a r4]
                  (aw-term r4 @ r5
                     (aw-kwd? r5 "else" ?
                        (aw-body >r5 @ [b r6] [['if c a b] r6] ())
                        [['if c a ()] r4]))
                  ()))
             ()))
       (aw-kwd? ts "while")
        (aw-want >ts "(" "expected ( after while" @ r
           (aw-expr (aw-nl r) @ [c r2]
             (aw-want r2 ")" "expected ) after the while condition" @ r3
                (aw-body r3 @ [b r4] [['while c b] r4] ()))
             ()))
       (aw-kwd? ts "do")
        (aw-body >ts @ [b r]
          (: r2 (aw-term r)
             r3 (aw-kwd? r2 "while" ? (aw-want >r2 "(" "expected ( after while")
                   (aw-err "expected while after a do body"))
             (aw-expr (aw-nl r3) @ [c r4]
               [['do b c] (aw-want r4 ")" "expected ) after the do condition")] ()))
          ())
       (aw-kwd? ts "for") (aw-for >ts)
       (aw-simple ts))
   ; the two for shapes: (v in arr) and the three-part one
   (aw-for ts)
    (aw-want ts "(" "expected ( after for" @ r
       (aw-k? r 'name && aw-kwd? >r "in" ?
          (!(aw-k? >>r 'name) ? (aw-err "for .. in wants an array")
             (: nm <><r arr <><>>r
                r2 (aw-want >>>r ")" "expected ) after for .. in")
                (aw-body r2 @ [b r3] [['forin nm arr b] r3] ())))
          (: ini (aw-op? r ";" ? [() r] (aw-simple r))
             r2 (aw-want <>ini ";" "expected ; in for")
             cnd (aw-op? r2 ";" ? [() r2] (aw-expr (aw-nl r2)))
             r3 (aw-want <>cnd ";" "expected ; in for")
             stp (aw-op? (aw-nl r3) ")" ? [() (aw-nl r3)] (aw-simple (aw-nl r3)))
             r4 (aw-want <>stp ")" "expected ) after the for clauses")
             (aw-body r4 @ [b r5] [['for <ini <cnd <stp b] r5] ()))))

   ; -- the program ---------------------------------------------------------
   ; items answer as ('begin body) ('end body) ('item pat body) ('range p1 p2 body)
   (aw-params ts acc)
    (? (aw-op? ts ")") [(rev acc) >ts]
       !(aw-k? ts 'name) (aw-err "a parameter must be a name")
       (: nm <><ts r (aw-nl >ts)
          (aw-op? r "," ? (aw-params (aw-nl >r) (nm . acc))
             (aw-params r (nm . acc)))))
   (aw-program ts fns acc)
    (aw-term ts @ t
       (? (aw-eof? t) (rev acc)
          (aw-kwd? t "function" || aw-kwd? t "func")
           (!(aw-k? >t 'name || aw-k? >t 'fname) ?
              (aw-err "function wants a name")
              (: nm <><>t
                 r (aw-want (aw-nl >>t) "(" "expected ( after a function name")
                 (aw-params (aw-nl r) () @ [ps r2]
                   (aw-block (aw-nl r2) @ [b r3]
                     (pin fns nm [ps b], aw-program r3 fns acc) ())
                   ())))
          (aw-kwd? t "BEGIN")
           (aw-block (aw-nl >t) @ [b r] (aw-program r fns (['begin b] . acc)) ())
          (aw-kwd? t "END")
           (aw-block (aw-nl >t) @ [b r] (aw-program r fns (['end b] . acc)) ())
          (aw-op? t "{")
           (aw-block t @ [b r] (aw-program r fns (['item () b] . acc)) ())
          (aw-expr t @ [p r]
            (? (aw-op? r ",")
               (aw-expr (aw-nl >r) @ [p2 r2]
                 (aw-op? r2 "{" ?
                    (aw-block r2 @ [b r3] (aw-program r3 fns (['range p p2 b] . acc)) ())
                    (aw-program r2 fns (['range p p2 ()] . acc)))
                 ())
               (aw-op? r "{")
                (aw-block r @ [b r2] (aw-program r2 fns (['item p b] . acc)) ())
               (aw-program r fns (['item p ()] . acc)))
            ())))

   ; -- the runtime ---------------------------------------------------------
   ; E carries the world: 'g globals, 'loc the frame or (), 'fn functions, 'rec the record,
   ; its split, 'flds the touched slots, 'fs its separator, 're the regex cache, 'ports
   ; the open redirections, 'order their keys, newest first, 'ranges the ranges that are on,
   ; 'ph the phase, 'argi the ARGV slot last looked at, 'cur the operand being read
   (aw-new fns)
    (: E {} g {}
       (pins E 'g g  'fn fns  'loc ()
               'flds 'none  'raws 'none  'fs " "  'rec ""  're {}
               'ports {}  'order ()  'ranges {}  'ph 'begin,
        pins g "FS" " "  "OFS" " "  "ORS" "\n"
               "NR" 0  "NF" 0  "FNR" 0
               "SUBSEP" (string 28)  "CONVFMT" "%.6g"  "OFMT" "%.6g"
               "FILENAME" ""  "RSTART" 0  "RLENGTH" -1
               "ENVIRON" (foldl (t \ w \ w @ (k + "=" + v) (pin t k (aw-mk v)) t) {} (environ 0)),
        E))
   (aw-g E) (E 'g)
   (aw-sv E v) (aw-str v (peep (aw-g E) "CONVFMT" "%.6g"))
   (aw-pv E v) (? (string? v) v
                  (aw-nil? v) ""
                  (aw-sn? v) <>>v
                  (aw-numstr v (peep (aw-g E) "OFMT" "%.6g")))
   (aw-nrn E nm) (aw-trunc (aw-numv (peep (aw-g E) nm 0)))
   (aw-local? E nm) (E 'loc @ l (tablet? l && peep l nm 'nope != 'nope))
   (aw-get E nm)
    (E 'loc @ l
       (tablet? l ? (peep l nm 'nope @ 'nope (aw-g E nm) v v)
          (aw-g E nm)))
   (aw-put E nm v)
    (aw-local? E nm ? (pin (E 'loc) nm v, v)
     (nm @- (pin (aw-g E) nm v, v) "NF"
      (aw-raws E,                       ; the split it is about to resize
       pin (aw-g E) nm v,
       aw-setnf E (aw-trunc (aw-numv v)),
       v)))
   (aw-arr E nm)
    (aw-get E nm @ v (tablet? v ? v ({} @ t (aw-put E nm t, t))))
   ; a deleted element stays in the tablet wearing 'nope: there is no unpin, and `delete a`
   ; in a function must empty the caller's array, which a fresh tablet would not
   (aw-akeys a) (:- (go (keys a) ())
    (go l acc) (l @- (rev acc) (k . u) (go u (peep a k 'nope == 'nope ? acc (k . acc)))))
   (aw-key E subs)
    (: ss (aw-sv E (peep (aw-g E) "SUBSEP" (string 28)))
       (go l acc first) (l @- acc (s . u) (go u (first ? (aw-sv E s) (acc + ss + aw-sv E s)) 0))
       (go subs "" 1))
   (aw-recomp E pat)
    (: c (E 're)
       r (peep c pat 'none)
       (r !== 'none ? r
        (aw-re pat @ nds (pin c pat nds, nds))))
   ; gawk's word boundary is \y, and its \b a backspace; the engine speaks grep's \b. a string's
   ; escapes (\t \n ..) are their bytes, in a bracket too
   (aw-gnu pat)
    (: o (jug 0) n #pat
       ctl {116 9 110 10 114 13 102 12 118 11 97 7}
       (go k) (? (n <= k) (slurp o)
                 (pat k = 92 && k + 1 < n)
                  (pat (k + 1) @ d
                     ((? (d = 121) (say o "\\b") (d = 98) (put o 8) (ctl d) (put o (ctl d)) (put o 92, put o d)),
                      go (k + 2)))
                 (put o (pat k), go (k + 1)))
       (go 0))
   (aw-re pat)
    (reere (aw-gnu pat) @ p
       (two? p ? <>p (aw-err ("bad regular expression: /" + pat + "/"))))

   ; -- fields ---------------------------------------------------------------
   (aw-splitw t)                                 ; the default fs: runs of blank
    (: n #t
       (go i st acc)
        (n <= i ? (rev (st < 0 ? acc (snip t st i . acc)))
         (t i @ c
          (aw-blank? c ? (go (i + 1) -1 (st < 0 ? acc (snip t st i . acc)))
             (go (i + 1) (st < 0 ? i st) acc))))
       (go 0 -1 ()))
   (aw-splitc t c)                               ; a single charm, literally
    (#t @ n
       (n = 0 ? ()
        (: (go cite k acc) (? (n <= k) (rev (snip t cite k . acc))
                              (t k = c) (go (k + 1) (k + 1) (snip t cite k . acc))
                              (go cite (k + 1) acc))
           (go 0 0 ()))))
   (aw-splitre E t pat)
    (: n #t nds (aw-recomp E pat)
       (n = 0 ? ()
        (: (go i acc)
            (refind nds t i @ [_ st en _]
              (en <= st ? (rev (snip t i n . acc))          ; an empty match cannot walk
                 (go en (snip t i st . acc)))
              (rev (snip t i n . acc)))
           (go 0 ()))))
   (aw-fields E t fs)
    (? (fs = " ") (aw-splitw t)
       (#fs = 1) (aw-splitc t (fs 0))
       (aw-splitre E t fs))
   ; a record is split, and a field read as a number, only when asked. fs is sampled when the
   ; record arrives, so changing fs mid-record still splits by the one it came in on
   (aw-setrec E s)
    (pins E 'rec s  'raws 'none  'flds 'none
            'fs (aw-sv E (peep (aw-g E) "FS" " ")),
     s)
   (aw-raws E)
    (E 'raws @ r
       (r !== 'none ? r
        (aw-fields E (peep E 'rec "") (peep E 'fs " ") @ fs
           (pin E 'raws fs, pin (aw-g E) "NF" #fs, fs))))
   ; the tablet holds only the slots a program has read or written
   (aw-fl E)
    (E 'flds @ fl
       (fl !== 'none ? fl ({} @ t (pin E 'flds t, t))))
   (aw-nf E) (aw-raws E, aw-trunc (aw-numv (peep (aw-g E) "NF" 0)))
   ; the value at k as it stands, cooked or raw -- what $0 is rebuilt from
   (aw-fldv E k)
    (: fl (E 'flds)
       v (fl == 'none ? 'nope (peep fl k 'nope))
       (v !== 'nope ? v (aw-raws E (k - 1))))
   (aw-rebuild E)
    (: ofs (aw-sv E (peep (aw-g E) "OFS" " "))
       n (aw-nf E) o (jug 0)
       (go k) (n < k ? (slurp o)
               (1 < k && say o ofs,
                say o (aw-sv E (aw-fldv E k)),
                go (k + 1)))
       s (go 1)
       (pin E 'rec s, s))
   (aw-grow E cite to)
    (: fl (aw-fl E)
       (fill j) (j <= to && (pin fl j (peep fl j ""), fill (j + 1)))
       (fill cite))
   (aw-setnf E k)
    (aw-nf E @ n
       (n < k && aw-grow E (n + 1) k,
        pin (aw-g E) "NF" k,
        aw-rebuild E))
   (aw-getfld E k)
    (? (k < 0) (aw-err "a field index cannot be negative")
       (k = 0) (aw-mk (peep E 'rec ""))
       (k <= aw-nf E ?
          (: fl (E 'flds)
             v (fl == 'none ? 'nope (peep fl k 'nope))
             (v !== 'nope ? v
                (aw-mk (aw-raws E (k - 1)) @ c
                   (pin (aw-fl E) k c, c))))))
   ; $0 as text: aw-str and aw-pv both answer a strnum's own spelling, so the
   ; record needs no cooking where only its letters are wanted
   (aw-rec E) (peep E 'rec "")
   (aw-setfld E k v)
    (? (k < 0) (aw-err "a field index cannot be negative")
       (k = 0) (aw-setrec E (aw-sv E v), v)
       (aw-nf E @ n
          (n < k && (aw-grow E (n + 1) k, pin (aw-g E) "NF" k),
           pin (aw-fl E) k v,
           aw-rebuild E,
           v)))

   ; -- comparison ------------------------------------------------------------
   ; the strnum rule: two numeric-ish values compare as numbers, anything else as text
   (aw-slt a b)
    (: na #a nb #b
       (go k) (? (na <= k && nb <= k) 0
                 (na <= k) 1
                 (nb <= k) 0
                 (a k < b k) 1
                 (b k < a k) 0
                 (go (k + 1)))
       (go 0))
   ; -- the analyser ---------------------------------------------------------
   ; a node becomes a lambda of E, once, before the run
   (aw-an e)
    (<e @ ('num || 'str) (<>e @ v (E \ v))
          'grp (aw-an <>e)
          'var (aw-anvar <>e)
          'field (aw-anfld <>e)
          ; a bare /re/ in an expression is `$0 ~ /re/`, not a value
          'ere (aw-re <>e @ nds
                  (E \ (rehas nds (aw-rec E) ? 1 0)))
          ; mentioning a[i] creates it -- awk's rule, and `if (a[k])` then leaves
          ; k in the array for a later `in`
          'idx (: nm <>e k (aw-ankey <>>e) (E \ (aw-idx E nm (k E))))
          'cat (: a (aw-an <>e) b (aw-an <>>e)
                  (E \ (aw-sv E (a E) @ x (x + aw-sv E (b E)))))
          'and (: a (aw-an <>e) b (aw-an <>>e)
                  (E \ (aw-bool (a E) && aw-bool (b E) ? 1 0)))
          'or (: a (aw-an <>e) b (aw-an <>>e)
                 (E \ (aw-bool (a E) || aw-bool (b E) ? 1 0)))
          'not (aw-an <>e @ a (E \ !(aw-bool (a E))))
          'neg (aw-an <>e @ a (E \ -(aw-numv (a E))))
          'pos (aw-an <>e @ a (E \ (aw-numv (a E))))
          'pow (: a (aw-an <>e) b (aw-an <>>e)
                  (E \ (aw-numv (a E) @ x (x ** aw-numv (b E)))))
          'cond (: c (aw-an <>e) a (aw-an <>>e) b (aw-an <>>>e)
                   (E \ (aw-bool (c E) ? (a E) (b E))))
          'cmp (aw-ancmp <>e (aw-an <>>e) (aw-an <>>>e))
          'bin (aw-anbin <>e (aw-an <>>e) (aw-an <>>>e))
          'match (aw-anmatch <>e (aw-an <>>e) <>>>e)
          'inarr (: nm <>>e k (aw-ankey <>e)
                    (E \ (peep (aw-arr E nm) (k E) 'nope != 'nope ? 1 0)))
          'assign (aw-anassign <>e (aw-anl <>>e) (aw-an <>>>e))
          'pre (aw-anstep <>e (aw-anl <>>e) 0)
          'post (aw-anstep <>e (aw-anl <>>e) 1)
          'bi (aw-anbi <>e <>>e)
          'call (aw-ancall <>e <>>e)
          'getl (aw-angetl <>e <>>e <>>>e)
          'glist (aw-err "a parenthesised list is only usable before `in'")
          (aw-err "internal: an expression shape with no analyser"))
   ; nf is owed by the lazy split, so reading it opens the record first
   (aw-anvar nm) (nm @- (E \ aw-get E nm) "NF" (E \ (aw-raws E, aw-get E nm)))
   (aw-idx E nm key)
    (aw-arr E nm @ a (peep a key 'nope @ 'nope (pin a key (), ()) v v))
   ; a field index: a literal one is folded, so $1 costs a tablet read and no more
   (aw-anfldk ke)
    (<ke @ 'num (aw-trunc <>ke @ k (E \ k))
     (aw-an ke @ f (E \ aw-trunc (aw-numv (f E)))))
   (aw-anfld ke)
    (<ke @ 'num (aw-trunc <>ke @ k (E \ aw-getfld E k))
     (aw-an ke @ f (E \ aw-getfld E (aw-trunc (aw-numv (f E))))))
   ; the subscripts of a[i,j] -> one lambda answering the subsep-joined key
   (aw-ankey es)
    (map aw-an es @ fs
       (atom? >fs ? (<fs @ f (E \ aw-sv E (f E)))
          (E \ aw-key E (map (f \ f E) fs))))
   ; an lvalue -> [read write], both lambdas of E
   d0 "division by zero"
   d0m "division by zero in %"
   (aw-anl lv)
    (<lv @ 'var (<>lv @ nm [(aw-anvar nm) (E \ v \ aw-put E nm v)])
           'field (aw-anfldk <>lv @ kf
                     [(E \ aw-getfld E (kf E)) (E \ v \ aw-setfld E (kf E) v)])
           (: nm <>lv k (aw-ankey <>>lv)
              [(E \ aw-idx E nm (k E))
               (E \ v \ (pin (aw-arr E nm) (k E) v, v))]))
   (aw-anbin op a b) (:- (E \ f (g E) (h E))
   h (aw-numv * b)
   g (aw-numv * a)
   f (op @ "+" (x \ y \ x + y)
           "-" (x \ y \ x - y)
           "*" (x \ y \ x * y)
           "/" (x \ y \ y = 0 && aw-err d0 || x / y)
               (x \ y \ y = 0 && aw-err d0m || x - y * aw-trunc (x / y))))
   ; each comparison is analysed into its numeric and text faces (the strnum rule)
   (aw-ancmp op a b)
    (: p (op @ "<" [(x \ y \ x < y) aw-slt]
               "<=" [(x \ y \ x <= y) (nil? * flip aw-slt)]
               ">" [(x \ y \ y < x) (flip aw-slt)]
               ">=" [(x \ y \ y <= x) (nil? * aw-slt)]
               "==" [(x \ y \ x = y) (=)]
                    [(x \ y \ x != y) (!=)])
       n <p t <>p
       (E \ (: u (a E) v (b E)
               (aw-numeric? u && aw-numeric? v ? (n (aw-numv u) (aw-numv v))
                  (t (aw-sv E u) (aw-sv E v))))))
   ; a pattern node -> a lambda answering the compiled regex; a literal /re/ is
   ; compiled here and never looked up again
   (aw-anpat pe)
    (<pe @ 'ere (aw-re <>pe @ nds (E \ nds))
            (aw-an pe @ f (E \ (aw-recomp E (aw-sv E (f E))))))
   (aw-anmatch neg a pe)
    (aw-anpat pe @ g
       (neg ? (E \ (rehas (g E) (aw-sv E (a E)) ? 0 1))
          (E \ (rehas (g E) (aw-sv E (a E)) ? 1 0))))
   (aw-anassign op lp rhs)
    (: get <lp put <>lp
       (op = "=" ? (E \ put E (rhs E))
          ((op @ "+=" (x \ y \ x + y)
                 "-=" (x \ y \ x - y)
                 "*=" (x \ y \ x * y)
                 "/=" (x \ y \ y = 0 && aw-err d0 || x / y)
                 "%=" (x \ y \ y = 0 && aw-err d0m || x - y * aw-trunc (x / y))
                      (x \ y \ x ** y)) @ f
             (E \ aw-numv (rhs E) @ y (put E (f (aw-numv (get E)) y))))))
   (aw-anstep op lp post)
    (: get <lp put <>lp d (op @ "++" 1 -1)
     (post ? (E \ aw-numv (get E) @ old (put E (old + d), old))
             (E \ put E (aw-numv (get E) + d))))

   ; -- the builtins ----------------------------------------------------------
   ; a start under 1 clamps and the length is not docked for it, as gnu's (substr("hello",0,3)
   ; is "hel"; POSIX says "he")
   ; the characters in s; the last answer is kept, so a loop over one string walks it once
   (aw-cpn E s)
    (peep E 'cpn () @ c
       (two? c && <c = s ? >c (cplen s @ n (pin E 'cpn (s . n), n))))
   (aw-substr E s m n has)
    (: len (aw-cpn E s)
       st (m < 1 ? 1 m)
       en0 (has ? (st + n) (len + 1))
       en (len + 1 < en0 ? (len + 1) en0)
       (? (en <= st) ""
          (len = #s) (snip s (st - 1) (en - 1))
          (cpsnip s (st - 1) (en - 1))))
   ; by character: t is tried where each character of s starts
   (aw-index E s t)
    (: n #s m #t asc (aw-cpn E s = n)
       (go k i) (? (n - m < k) 0
                   (snip s k (k + m) = t) i
                   (go (asc ? (k + 1) (cpnext s k)) (i + 1)))
       (m = 0 ? (n != 0) (go 0 1)))
   ; & in a replacement is the matched text; \& is a literal &
   (aw-repl rep matched)
    (:- (go 0) n #rep o (jug 0)
     (go k) (n <= k ? (slurp o)
      (rep k @ c
       (c @- (put o c, go (k + 1))
        38 (say o matched, go (k + 1))
        (92 && k + 1 < n) (rep (k + 1) @
         38 (put o 38, go (k + 2))
         92 (put o 92, go (k + 2))
            (put o 92, go (k + 1)))))))
   (aw-subst E nds s rep glob)                   ; -> [text count]
    (:- (go 0 0 -1) n #s o (jug 0)
     ; ban: where the last match ended, and an empty one may not stand
     (go i cnt ban) (n < i ? [(slurp o) cnt]
       (refind nds s i @-
        (say o (snip s i n), [(slurp o) cnt])
        [_ st en _]
         (en = st && st = ban ?
            (n <= st ? [(slurp o) cnt]
             (cpnext s st @ nx (say o (snip s st nx), go nx cnt -1)))
            (say o (snip s i st),
             say o (aw-repl rep (snip s st en)),
             (?- (go en (cnt + 1) en)
              !glob     (say o (snip s en n), [(slurp o) (cnt + 1)])
              ; an empty match steps past a whole character, as gawk's does
              (en = st) (cpnext s st @ nx (st < n && say o (snip s st nx), go nx (cnt + 1) -1))))))))
   (aw-anbi nm as)
    (: cnt #as
       (an k) (as k @- (E \ ()) ((_ . _) @ nd) (aw-an nd))
       a0 (an 0) a1 (an 1) a2 (an 2)
       (s0 E) (aw-sv E (a0 E))
       (s1 E) (aw-sv E (a1 E))
       (x0 E) (aw-numv (a0 E))
       (x1 E) (aw-numv (a1 E))
       (nm @ "length"
           (cnt = 0 ? (E \ aw-cpn E (aw-rec E))
              (: nd (as 0)
                 vnm (<nd == 'var ? <>nd ())
                 (E \ ((aw-nil? vnm ? () (aw-get E vnm)) @ cur
                         (tablet? cur ? #(aw-akeys cur) (aw-cpn E (s0 E)))))))
          "substr"
           (cnt < 2 ? (aw-err "substr wants two arguments")
              (2 < cnt @ has
                 (E \ (: s (s0 E) m (aw-trunc (x1 E))
                         (aw-substr E s m (aw-trunc (aw-numv (a2 E))) has)))))
          "index" (E \ (s0 E @ s (aw-index E s (s1 E))))
          "sprintf"
           (map aw-an >as @ rest
              (E \ (aw-sprintf (s0 E) (map (f \ f E) rest)
                               (peep (aw-g E) "CONVFMT" "%.6g"))))
          "split"
           (cnt < 2 ? (aw-err "split wants a string and an array")
              (: nd (as 1)
                 _ (<nd != 'var ? (aw-err "split wants an array name"))
                 anm <>nd
                 pf (2 < cnt && aw-anfs (as 2) || (E \ aw-sv E (peep (aw-g E) "FS" " ")))
                 (E \ (: a (aw-arr E anm)
                         _ (:- (clr (keys a)) (clr l) (two? l && (pin a <l 'nope, clr >l)))
                         t (s0 E)
                         ps (aw-fields E t (pf E))
                         (go l k) (two? l ? (pin a (show k) (aw-mk <l), go >l (k + 1))
                                     (k - 1))
                         (go ps 1)))))
          ("sub" || "gsub")
           (cnt < 2 ? (aw-err (nm + " wants a pattern and a replacement"))
              (: lv (2 < cnt ? (as 2) ['field ['num 0]])
                 _ (aw-lval? lv || aw-err (nm + " wants a variable to change"))
                 lp (aw-anl lv) get <lp put <>lp
                 pf (aw-anpat (as 0))
                 glob (nm = "gsub" ? 1 0)
                 (E \ (: re (pf E) rep (s1 E)
                         r (aw-subst E re (aw-sv E (get E)) rep glob)
                         (0 < <>r && put E <r, <>r)))))
          "match"
           (aw-anpat (as 1) @ pf
              (E \ (: s (s0 E) re (pf E)
                      (refind re s 0 @ [_ st en _]
                       (: asc (aw-cpn E s = #s)
                          r (asc ? (st + 1) (cplen (snip s 0 st) + 1))
                        (pin (aw-g E) "RSTART" r,
                         pin (aw-g E) "RLENGTH" (asc ? (en - st) (cplen (snip s st en))),
                         r))
                       (pin (aw-g E) "RSTART" 0,
                        pin (aw-g E) "RLENGTH" -1,
                        0)))))
          "int" (E \ aw-trunc (x0 E))
          "sqrt" (E \ (1 / 2) (x0 E))
          "exp" (E \ e ** x0 E)
          "log" (E \ log (x0 E))
          "sin" (E \ sine (x0 E))
          "cos" (E \ cosine (x0 E))
          "atan2" (E \ (x0 E @ y (aw-atan2 y (x1 E))))
          "rand" randf
          "srand" (E \ (: old (peep E 'seed 0)
                          v (0 < cnt ? (aw-trunc (x0 E)) 0)
                          (pin E 'seed v, rng-set v, old)))
          "tolower" (E \ aw-down (s0 E))
          "toupper" (E \ aw-up (s0 E))
          "system" (E \ ((aw-flushall E, aw-env E,
                          spawn ["/bin/sh" "-c" (s0 E)]) @ p
                         (nom? p ? 127 (wait p))))
          "close" (E \ (aw-held E (s0 E) '(">" "|" "<" "|<") @ k (k ? (aw-shut E k) -1)))
          "fflush"
           (E \ ((cnt ? (s0 E) "") @ f
                   (? !#f (aw-flushall E, 0)
                      (f = "/dev/stdout") (flush out, 0)
                      (aw-held E f '(">" "|") @ k (k ? (flush <(E 'ports k), 0) -1)))))
          "systime" (E \ clock 0 // 1000)
          "mktime" (E \ (aw-mktime E (s0 E) (1 < cnt && aw-bool (a1 E))))
          "strftime"
           (E \ (: f (cnt ? (s0 E) "%a %b %e %H:%M:%S %Z %Y")
                   ms (1 < cnt ? (aw-trunc (x1 E) * 1000) (clock 0))
                   zf (2 < cnt && aw-bool (a2 E) ? (_ \ [0 "GMT"]) (aw-zone E))
                   (udatez f ms (zf (ms // 1000)))))
          (aw-err ("no such builtin " + nm))))
   ; split's third argument: a literal /re/ is its own text, anything else a value
   (aw-anfs nd)
    (<nd @ 'ere (<>nd @ p (E \ p)) (aw-an nd @ f (E \ (aw-sv E (f E)))))
   ; "YYYY MM DD HH MM SS [DST]" -> seconds, or -1: scanf's reading, a field past its range carried
   ; over. an hour told twice falls by the offset the last answer had, as glibc's does; a DST of 0
   ; or 1 reads the clock by that year's offset of the kind
   (aw-mktime E s utc?)
    (: n #s
       (sp k) (k < n && (s k = 32 || 8 < s k < 14) ? (sp (k + 1)) k)
       (run k) (k < n && aw-dig? (s k) ? (run (k + 1)) k)
       (go k acc) (: a (sp k) b (a < n && (s a = 45 || s a = 43) ? (a + 1) a) c (run b)
                     (c = b || 6 < #acc ? (rev acc) (go c (aw-s2n (snip s a c) . acc))))
       f (go 0 ())
       (#f < 6 ? -1
        (: m ((f 1 - 1) % 12 @ r (r < 0 ? (r + 12) r))
           Y (f 0 + (f 1 - 1 - m) // 12)
           l ((((epoch-days Y (m + 1) 1 + f 2 - 1) * 24 + f 3) * 60 + f 4) * 60 + f 5)
           (utc? ? l
            (: zf (aw-zone E)
               dst (6 < #f ? (f 6) -1)
               t (dst < 0 ? (ulocal zf (l * 1000) (peep E 'mko 0) // 1000)
                  (: want (0 < dst)
                     zs (map (q \ zf (86400 * epoch-days Y q 1)) '(1 7))
                     hit (filter (z \ !!(z 2) = want) zs)
                     (l - (two? hit ? <<hit (min <(zs 0) <(zs 1) + (want ? 3600 0))))))
               (pin E 'mko (1000 * (l - t)), t))))))
   ; atan2 off the arc tangent love carries, quadrant by quadrant
   (aw-atan2 y x)
    (: (at t) (: s (abs t)
                 a (aw-atan1 s)
                 (t < 0 ? -a a))
       (? (0 < x) (at (y / x))
          (x < 0) (y < 0 ? (at (y / x) - pi) (at (y / x) + pi))
          (0 < y) (pi / 2)
          (y < 0) (-pi / 2)
          0))
   ; arctan on [0,inf) by bisecting tangent -- love carries tangent, not its inverse
   (aw-atan1 t)
    (: (go lo hi k)
        (k < 1 ? ((lo + hi) / 2)
           ((lo + hi) / 2 @ m
              (tangent m < t ? (go m hi (k - 1)) (go lo m (k - 1)))))
       (go 0 (pi / 2) 60))
   ; a signal that walks out of a call has no answer-place, so it leaves by scare. `rk` says
   ; whether any function can do this; where none can, no trap is armed for the whole run
   (aw-flee sig)
    (sig @ 'nxt (scare 'awk-next ())
         'brk (scare 'awk-break ())
         'cnt (scare 'awk-cont ())
         (scare 'awk-exit <>sig))
   (aw-exi? r) (two? r && <r == 'exi)
   ; does any function body carry a statement that can leave it?
   (aw-flow? x)
    (two? x ? (aw-flow? <x || aw-flow? >x)
       (x == 'break || x == 'cont || x == 'next))
   (aw-risky? fns)
    (:- (go (keys fns))
     (go l) (l @ (nm . u) (peep fns nm () @ f (aw-flow? <>f || go u)) 0))
   ; an array argument passes its tablet, awk's one aliasing rule; a scalar is copied
   (aw-anarg nd)
    (<nd @ 'var (: nm <>nd f (aw-anvar nm)
                   (E \ (aw-get E nm @ cur (tablet? cur ? cur (f E)))))
            (aw-an nd))
   (aw-ancall nm as)
    (: gs (map aw-anarg as)
       vs (map (nd \ <nd == 'var ? <>nd ()) as)
       (E \ (aw-call E nm gs vs)))
   (aw-call E nm gs vs)
    (: fns (E 'fn)
       f (peep fns nm 'none)
       _ (f == 'none && aw-err ("calling an undefined function " + nm))
       ps <f body <>f
       loc {}
       (bind l a)
        (two? l && ((two? a ? (<a E) ()) @ v
                      (pin loc <l v, bind >l (two? a ? >a a))))
       _ (bind ps gs)
       old (E 'loc)
       _ (pin E 'loc loc)
       ; a signal that is not this function's own has nowhere to go but out (aw-flee)
       sig (body E)
       _ (pin E 'loc old)
       r (? (sig == 0) ()
            (two? sig && <sig == 'ret) <>sig
            (aw-flee sig))
       ; an untyped name handed in becomes an array iff the callee subscripted it: carry
       ; the tablet back to the caller's name
       ((: (back l a)
            (atom? l || atom? a ? 0
               (: vnm <a
                  v (loc <l)
                  (!(aw-nil? vnm) && tablet? v && !(tablet? (aw-get E vnm))
                   ? (aw-put E vnm v),
                   back >l >a)))
           (back ps vs)),
        r))

   ; -- redirections ----------------------------------------------------------
   ; a door is [port pid reader], kept in 'ports under its kind and name: > a file written,
   ; | a command's input, < a file read, |< a command's output
   ; the zone, found again when ENVIRON's TZ has been written
   (aw-zone E)
    (: tz (aw-envof E (peep (aw-g E) "ENVIRON" {}) "TZ")
       (E 'zone @ (([t] . z) && t = tz) z
        (: _ (aw-env E) z (tz-zone 0) (pin E 'zone ([tz] . z), z))))
   ; an ENVIRON slot's text, () for none: a deleted one, or one only looked at
   (aw-envof E a k) (peep a k 'nope @ v (v == 'nope || v = () ? () (aw-sv E v)))
   ; the environment a command is handed is ENVIRON's, laid before each is run. a name that is
   ; empty or holds a = is none
   (aw-env E)
    (: a (peep (aw-g E) "ENVIRON" {}) seen {}
       _ (each (environ 0)
            (w \ w @ (k + "=" + v) (aw-envof E a k @ x (pin seen k 1, x = v ? 0 (setenv k x))) 0))
       (each (keys a) (k \ (aw-envof E a k @ x (x = () || seen k || !#k || 0 <= subidx k 61 0 ? 0 (setenv k x))))))
   (aw-flushall E)
    (flush out, flush err, each (E 'order) (k \ (E 'ports k @ d (d 2 ? 0 (flush <d)))))
   (aw-sh E nm i o cl) (aw-env E, spawnio ["/bin/sh" "-c" nm] i o -1 cl -1 0)
   ; -> a door, or () where there is nothing to read
   (aw-open E how nm)
    (how @ "<" (nm @ ("-" || "/dev/stdin") [in () (urd in)]
                (!(udirp nm) && (open nm "r" @ q (hot? q ? [q () (urd q)]))))
           ("|" || "|<")
            (: _ (aw-flushall E) pp (pipe 0)
               _ (nom? pp && aw-err ("cannot open a pipe to " + nm))
               rd? (how = "|<")
               p (rd? ? (aw-sh E nm -1 >pp [<pp]) (aw-sh E nm <pp -1 [>pp]))
               _ (close (rd? ? >pp <pp))
               _ (nom? p && aw-err ("cannot run " + nm))
               q (fdopen (rd? ? <pp >pp))
               [q p (rd? && urd q)])
           (nm @ "/dev/stdout" [out () ()] "/dev/stderr" [err () ()]
            (open nm (how = ">>" ? "a" "w") @ q
               (hot? q || aw-err ("cannot open " + nm + " for writing"), [q () ()]))))
   (aw-door E how nm)
    (: ps (E 'ports) k ((how = ">>" ? ">" how) + nm) d (ps k)
       (two? d ? d
        (aw-open E how nm @ d2
           (two? d2 && (pin ps k d2, pin E 'order (k . E 'order)), d2))))
   ; the key nm is open under, the kinds tried in turn, or ()
   (aw-held E nm hows)
    (hows @ (h . u) (two? (E 'ports (h + nm)) ? (h + nm) (aw-held E nm u)) ())
   ; a door closed: a command's status, 0 for a file
   (aw-shut E k)
    (: d (E 'ports k) q <d
       (q == in || q == out || q == err ? (flush out) (close q),
        pin (E 'ports) k (),
        pin E 'order (filter (j \ j != k) (E 'order)),
        charm? (d 1) ? (wait (d 1)) 0))
   ; getline: 1 a line read, 0 the end, -1 nothing there to open. the main input alone counts
   (aw-angetl how lv src)
    (: put (two? lv && <>(aw-anl lv)) f (two? src && aw-an src)
       (lay E l) (two? l ? (put ? (put E (aw-mk <l)) (aw-setrec E <l), 1) 0)
       (how ? (E \ (aw-door E how (aw-sv E (f E)) @ d (two? d ? (lay E (urd-line (d 2))) -1)))
          (E \ (aw-next E @ l (two? l && aw-count E, lay E l)))))

   ; -- statements ------------------------------------------------------------
   (aw-anport rd)
    (aw-nil? rd ? (E \ out)
       (: how <rd f (aw-an <>rd)
          (E \ <(aw-door E how (aw-sv E (f E))))))
   (aw-do-print E vs p)
    (: ofs (aw-sv E (peep (aw-g E) "OFS" " "))
       ors (aw-sv E (peep (aw-g E) "ORS" "\n"))
       (go (a . u) first) (first || say p ofs, say p (aw-pv E a), go u 0)
       (go vs 1,
        say p ors,
        0))
   (aw-anprint es rd)
    (aw-anport rd @ pf
       (two? es ? (map aw-an es @ fs
                     (E \ (aw-do-print E (map (f \ f E) fs) (pf E))))
          (E \ (aw-do-print E [(aw-rec E)] (pf E)))))
   (aw-anprintf es rd)
    (: pf (aw-anport rd) f0 (aw-an <es) rest (map aw-an >es)
       (E \ (say (pf E) (aw-sprintf (aw-sv E (f0 E)) (map (g \ g E) rest)
                                    (peep (aw-g E) "CONVFMT" "%.6g")),
             0)))
   ; a statement answers its completion instead of throwing it: 0 falls through, 'brk 'cnt
   ; 'nxt bare, ['ret v] ['exi c] with a value. each construct absorbs what it owns and hands
   ; the rest up, so no trap is armed per record, iteration or call
   (aw-anlist rk ss)
    (map (aw-ax rk) ss @ fs
       (? (atom? fs) (_ \ 0)
          (atom? >fs) <fs
          (E \ (: (go l) (l @ (f . u) (f E @ r (r == 0 ? (go u) r)) 0)
                  (go fs)))))
   ; one turn of a loop: 1 go round again, 0 the break came through, else the
   ; signal is not this loop's to keep
   (aw-turn E b)
    (b E @ r
       (r @ (0 || 'cnt) 1  'brk 0  r))
   ; the guarded turn, armed only where a call can throw one of these out
   (aw-turnt E b)
    (trap (_ \ (aw-turn E b))
          ()
          (a \ c \ a @ 'awk-break  0 'awk-cont 1 (scare a c)))
   (aw-loop E turn c b st)
    (aw-bool (c E) ?
       (turn E b @ t
          (t @ 1 (st E @ r (r == 0 ? (aw-loop E turn c b st) r))
               0 0
               t))
       0)
   (aw-forin E turn nm arr b)
    (: a (aw-arr E arr)
       (go l)
        (l @ (al . ul)
           (aw-put E nm (aw-mk al),
            turn E b @ 1 (go ul)  0 0  t t)
           0)
       (go (aw-akeys a)))
   (aw-ax rk s)
    ((rk ? aw-turnt aw-turn) @ turn
     (<s @ 'blk (aw-anlist rk <>s)
          'nop (_ \ 0)
          'expr (aw-an <>s @ f (E \ (f E, 0)))
          'print (aw-anprint <>s <>>s)
          'printf (aw-anprintf <>s <>>s)
          'if (: c (aw-an <>s) a (aw-ax rk <>>s)
                 (aw-nil? <>>>s ? (E \ (aw-bool (c E) ? (a E) 0))
                    (aw-ax rk <>>>s @ b (E \ (aw-bool (c E) ? (a E) (b E))))))
          'while (: c (aw-an <>s) b (aw-ax rk <>>s)
                    (E \ (aw-loop E turn c b (_ \ 0))))
          'do (: b (aw-ax rk <>s) c (aw-an <>>s)
                 (E \ (:- (again 0)
                        (again _)
                         (turn E b @ 1 (aw-bool (c E) ? (again 0) 0)
                                       0 0
                                       t t))))
          'for (: ini (aw-nil? <>s ? (_ \ 0) (aw-ax rk <>s))
                  c (aw-nil? <>>s ? (_ \ 1) (aw-an <>>s))
                  st (aw-nil? <>>>s ? (_ \ 0) (aw-ax rk <>>>s))
                  b (aw-ax rk <>>>>s)
                  (E \ (ini E @ r (r == 0 ? (aw-loop E turn c b st) r))))
          'forin (: nm <>s arr <>>s b (aw-ax rk <>>>s)
                    (E \ (aw-forin E turn nm arr b)))
          'next (_ \ 'nxt)
          'break (_ \ 'brk)
          'cont (_ \ 'cnt)
          'exit (aw-nil? <>s ? (_ \ ['exi ()])
                   (aw-an <>s @ f
                      (E \ ['exi (aw-trunc (aw-numv (f E)))])))
          'ret (aw-nil? <>s ? (_ \ ['ret ()])
                  (aw-an <>s @ f (E \ ['ret (f E)])))
          'del (: nm <>s k (aw-ankey <>>s)
                  (E \ (pin (aw-arr E nm) (k E) 'nope, 0)))
          'delall (<>s @ nm
                     (E \ (: a (aw-arr E nm)
                             (go l) (two? l ? (pin a <l 'nope, go >l) 0)
                             (go (keys a)))))))

   ; -- the record loop -------------------------------------------------------
   ; an item is analysed once: ('begin f) ('end f) ('item pf af) ('range pf qf af)
   (aw-anact rk b)
    (aw-nil? b ? (E \ (aw-do-print E [(aw-rec E)] out)) (aw-anlist rk b))
   (aw-anitem rk it)
    (<it @ 'begin ['begin (aw-anlist rk <>it)]
            'end ['end (aw-anlist rk <>it)]
            'item ['item (aw-nil? <>it ? () (aw-an <>it)) (aw-anact rk <>>it)]
            ['range (aw-an <>it) (aw-an <>>it) (aw-anact rk <>>>it)])
   (aw-anfns rk fns)
    (:- (go (keys fns))
     (go l) (l @ (nm . u)
              (peep fns nm () @ f
                 (pin fns nm [<f (aw-anlist rk <>f)], go u))
              0))
   (aw-range E it i)
    (: rs (E 'ranges)
       b <>>>it
       (peep rs i 0 ?
          (aw-bool (<>>it E) && pin rs i 0, b E)
          (aw-bool (<>it E) ?
             (aw-bool (<>>it E) || pin rs i 1, b E)
             0)))
   (aw-count E) (pins (aw-g E) "NR" (aw-nrn E "NR" + 1) "FNR" (aw-nrn E "FNR" + 1))
   (aw-record E items line)
    (:- (aw-count E,
         aw-setrec E line,
         go items 0)
     (go l i)
      (l @ (it . u)
         ((it @ ['item a b] (aw-nil? a || aw-bool (a E) ? (b E) 0)
                 ('range . _) (aw-range E it i)
                 0) @ r                          ; a begin/end item is not this walk's
            (r == 0 ? (go u (i + 1)) r))
         0))
   ; 'nxt is the record's own; an exit walks out past the loop
   (aw-feed E items line)
    (aw-record E items line @ r (r == 'nxt ? 0 r))
   (aw-feedt E items line)                       ; where a call can throw one
    (trap (_ \ aw-feed E items line)
          ()
          (a \ b \ a == 'awk-next ? 0 (scare a b)))
   (aw-cmdas? a)
    (: n #a
       (go k) (? (n <= k) 0
                 (a k = 61) (0 < k)
                 (aw-aln? (a k)) (k = 0 && aw-dig? (a k) ? 0 (go (k + 1)))
                 0)
       (go 0))
   (aw-unesc s)
    (: n #s o (jug 0)
       (go k) (n <= k ? (slurp o)
               (s k @ c
                  (c = 92 && k + 1 < n ? (put o (aw-esc (s (k + 1))), go (k + 2))
                   (put o c, go (k + 1)))))
       (go 0))
   (aw-cmdas E a)
    (a @ (k + "=" + v) (aw-put E k (aw-mk (aw-unesc v))))
   ; the operands ride the u-floor's line reader, a record at a time, the rules and getline
   ; drawing on the one place. ARGV is read as it stands when its turn comes, an empty or a
   ; deleted slot passed by; with no file among them the input is stdin
   (aw-onto E f)
    (: q (f = "-" ? in
          (open f "r" @ p (hot? p ? p (aw-err ("cannot open " + f)))))
       (pins (aw-g E) "FILENAME" f "FNR" 0,
        pins E 'any 1 'cur [q (urd q)]))
   (aw-next E)                                   ; -> [line term?], or () past the last
    (E 'cur @ c
       (two? c ?
          (urd-line <>c @ l
             (two? l ? l (<c == in || close <c, pin E 'cur (), aw-next E)))
          (: i (peep E 'argi 0 + 1)
             (? (i < aw-nrn E "ARGC")
                 (pin E 'argi i,
                  peep (aw-arr E "ARGV") (show i) 'nope @ v
                     (: a (v == 'nope ? "" (aw-sv E v))
                        (0 < #a && (aw-cmdas? a ? aw-cmdas aw-onto) E a)),
                  aw-next E)
                (E 'any) ()
                (aw-onto E "-", aw-next E)))))
   (aw-input E items feed)
    (:- (go 0)
     (go _) (aw-next E @ l
               (two? l ? (feed E items <l @ r (r == 0 ? (go 0) r)) 0)))
   (aw-phase E items which)
    (:- (go items)
     (go l) (l @ (a . u) ((<a == which ? (<>a E) 0) @ r (r == 0 ? (go u) r)) 0))
   (aw-argv g files)
    (: a {} (go l i) (two? l ? (pin a (show i) (aw-mk <l), go >l (i + 1)) i)
       (pins g "ARGV" a "ARGC" (go ("awk" . files) 0)))
   (aw-needs? items)
    (: (go (a . u)) (<a != 'begin || go u) (go items))   ; a pattern head keeps the plain :

   ; -- the tool --------------------------------------------------------------
   (aw-flags a fs vs pfs)
    (atom? a ? [fs (rev vs) (rev pfs) a]
     (: w <a n #w
        glued (2 < n ? (snip w 2 n))
        (w @ "--" [fs (rev vs) (rev pfs) >a]
             "-F" (two? >a ? (aw-flags >>a <>a vs pfs) (udie 2 "awk: -F wants a separator"))
             "-v" (two? >a ? (aw-flags >>a fs (<>a . vs) pfs) (udie 2 "awk: -v wants var=value"))
             "-f" (two? >a ? (aw-flags >>a fs vs (<>a . pfs)) (udie 2 "awk: -f wants a file"))
             ;; a glued -Fx -vx -fx; any other dash word is refused, not read as the program
             (1 < n && w 0 = 45 @ f?
                (? !f? [fs (rev vs) (rev pfs) a]
                   (2 < n && elem (w 1) '(70 118 102))
                    (w 1 @ 70 (aw-flags >a glued vs pfs)
                            118 (aw-flags >a fs (glued . vs) pfs)
                            (aw-flags >a fs vs (glued . pfs)))
                   (udie 2 ("awk: unknown option " + w)))))))
   (awk-main as)
    (aw-flags as () () () @ [fs vs pfs rest]
     (: fns {}
        src (two? pfs ?
               (:- (cat pfs "")
                (cat l acc) (atom? l ? acc
                             (uread <l @ r
                                (two? r ? (cat >l (acc + <>r + "\n"))
                                   (udie 2 ("awk: cannot open " + <l))))))
               (two? rest ? <rest
                  (udie 2 "usage: awk [-F FS] [-v var=val].. 'PROGRAM' [FILE..]")))
        files (two? pfs ? rest (two? rest ? >rest ()))
        E (aw-new fns)
        (blow m) (say err ("awk: " + m), put err 10, uleave 2)
        anp (trap (_ \ (: is (aw-program (aw-lex src) fns ())
                          rk (aw-risky? fns ? 1 0)
                          (aw-anfns rk fns, [(map (aw-anitem rk) is) rk])))
                  ()
                  (a \ b \ a @ 'awk-err (blow b) (scare a b)))
        items <anp
        feed (<>anp ? aw-feedt aw-feed)
        _ (aw-nil? fs || pin (aw-g E) "FS" (aw-unesc fs))
        _ (map (aw-cmdas E) vs)
        _ (aw-argv (aw-g E) files)
        ; exit outside end still runs the end rules (POSIX); an exit inside them ends it
        (ending b)
         (peep E 'ph 'end == 'end
          || (pin E 'ph 'end,
              trap (_ \ aw-phase E items 'end)
                   ()
                   (a2 \ b2 \ a2 @ 'awk-exit 0
                                    'awk-err (blow b2)
                                    (scare a2 b2))),
          aw-nil? b ? 0 b)
        code
         (trap
          (_ \ (aw-phase E items 'begin @ r1
                 (aw-exi? r1 ? (ending <>r1)
                  ((aw-needs? items ? (pin E 'ph 'main, aw-input E items feed) 0) @ r2
                     (aw-exi? r2 ? (ending <>r2)
                      (pin E 'ph 'end,
                       (aw-phase E items 'end @ r3
                          (aw-exi? r3 && !(aw-nil? <>r3) ? <>r3 0))))))))
          ()
          (a \ b \ a @ 'awk-err (blow b)
                        'awk-exit (ending b)
                        (scare a b)))
        (each (E 'order) (aw-shut E),
         flush out,
         code))
     2))
) ; module 'kore
