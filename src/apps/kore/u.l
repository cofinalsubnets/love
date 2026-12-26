; src/apps/kore/u.l -- the u-floor: the helpers every kore tool stands on, and the only part of
; kore that anything outside kore uses. its own file so mooncc's cat does not carry the toolbox.
(module 'kore
(borrow '(posix cli))
(borrow 'path) ; lastslash, for the path clips
(borrow 'text) ; cpat/cpnext/cpn, for tr's sets and wc -m
(borrow 'cal) ; civil, epoch-days, monl, wdl, for udate

(:
   ; -- the u-floor --
   ; decimal text -> a charm (a leading - reads negative)
   (uatoi s)
    (: n #s
       (go i acc) (i >= n ? acc (go (i + 1) (10 * acc + s i - 48)))
       (0 < n && s 0 = 45 ? (0 - go 1 0) (go 0 0)))
   ; text with its sgr runs taken out, for output that is not going to a terminal
   (usgr s)
    (: n #s o (jug 0)
       (go i) (? (n <= i) (slurp o)
                 (i + 1 < n && s i = 27 && s (i + 1) = 91)
                  ((: (g k) (? (n <= k) (slurp o) (s k = 109) (go (k + 1)) (g (k + 1)))) (i + 2))
                 (put o (s i), go (i + 1)))
       (go 0))
   ; pad with spaces to width w, on the left and on the right; a wider text never shrinks
   (upad w s) (#s < w ? (upad w (" " + s)) s)
   (urpad w s) (#s < w ? (urpad w (s + " ")) s)
   ; join texts with single spaces
   (ujoin a) (? (atom? a) ""
                (atom? >a) <a
                (<a + " " + ujoin >a))
   ; the many-file banner head and tail share: none before the first, a blank between
   (uhdr first f) (first ? ("==> " + f + " <==\n") ("\n==> " + f + " <==\n"))
   ; the pure line clips. each chomps only when the source's last line rode through: a head
   ; that cut before it keeps its newline
   (uhead n t) (: ls (lines t) k #ls cut (n < k)
                  o (unlines (cut ? (take n ls) ls))
                  (cut || nl-end? t ? o (chomp o)))
   (utail n t) (: ls (lines t) k #ls
                  o (unlines (n < k ? (drop (k - n) ls) ls))
                  (nl-end? t ? o (chomp o)))
   ; the wc counter as a fold over gulps: st is [inw lines words bytes]. inw rides between
   ; gulps, or a word straddling the boundary counts twice
   (ucount-go st s)
    (: n #s
       (ws? c) (c = 32 || 8 < c < 14)
       (go k inw l w) (n <= k ? [inw l w]
                       (s k @ c
                        (ws? c ? (go (k + 1) 0 (c = 10 ? (l + 1) l) w)
                                 (go (k + 1) 1 l (inw ? w (w + 1))))))
       r (go 0 <st <>st <>>st)
       [<r <>r <>>r (<>>>st + n)])
   ; lighter folds for a wc not asked for words, or asked for bytes alone
   (ucount-b st s) [<st <>st <>>st (<>>>st + #s)]
   (ucount-l st s)
    (: n #s
       (go k l) (subidx s 10 k @ i (i < 0 ? l (go (i + 1) (l + 1))))
       [<st (go 0 <>st) <>>st (<>>>st + n)])
   (ucount-for l? w?)
    (w? ? ucount-go (l? ? ucount-l ucount-b))
   ucount0 [0 0 0 0]
   ; wc -m as a fold: st is [chars held], held the torn sequence a gulp ended in. a byte that
   ; begins no valid character counts nothing
   (ucharc-go st s)
    (: t (<>st + s) n #t
       (need b) (? (b < 194) 0 (b < 224) 2 (b < 240) 3 (b < 245) 4 0)
       (tails? k) (? (n <= k) 1 (t k & 192 = 128) (tails? (k + 1)) 0)
       (go i m) (n <= i ? [m ""]
                 (cpn t i @ w
                    (? (0 < w) (go (i + w) (m + 1))
                       (n < i + need (t i) && tails? (i + 1)) [m (snip t i n)]
                       (go (i + 1) m))))
       (go 0 <st))
   ucharc0 [0 ""]
   (ucount-say st) [<>st <>>st <>>>st]      ; the state's (lines words bytes) face
   ; text -> (lines words bytes), a word a maximal ink run
   (ucount t) (ucount-say (ucount-go ucount0 t))
   ; the pure path clips, basename and dirname in posix's faces: trailing slashes are stripped
   ; first (uchop), and a bare name's directory is ".", not make's "./"
   (uchop p) (: (e k) (0 < k && p (k - 1) = 47 ? (e (k - 1)) k) (e #p))
   (ubase p sfx)
    (uchop p @ e0
       (e0 = 0 ? (0 < #p ? "/" "")
      (: s (snip p (lastslash (snip p 0 e0)) e0)
         m #sfx n #s
       (0 < m && m < n && snip s (n - m) n = sfx ? (snip s 0 (n - m)) s))))
   ; the process umask, read and put back
   (umask-now _) (umask 18 @ o
                    (umask o, o))
   ; a tool's flags off the head of as -> [t operands], letters in `ok`, value letters in
   ; `vals`. a stranger, a flag after an operand or a value flag with none refuses with 2
   (uflags who as vals ok) (uflagsl who as vals ok ())
   ; the same with long words, `longs` uopt's map of a name to its key
   (uflagsl who as vals ok longs) (ucmdflagsl who as vals ok longs @ [t r] [t (ustray who as r)])
   ; a tool that runs a command -> [t cmd..]: the command's own flags are not its to judge
   (ucmdflags who as vals ok) (ucmdflagsl who as vals ok ())
   (ucmdflagsl who as vals ok longs)
    (: t {}
       o (uopt as t vals () longs)
       (atom? o && udie 2 (who + ": an option wants a value"),
        uoptbad as t ok @ c (!c ? () (udie 2 (who + ": unknown option -" + string c))),
        [t <>>o]))
   ; a hand-walked tool's operands, refused with 2 when one still looks like a flag
   (ustray who as rest) (uoptstray as rest @ w (!w ? rest (udie 2 (who + ": unknown option " + w))))
   ; octal text -> a charm ("755" is 493), chmod's one argument shape
   (uoct s) (foldl (\ acc i (8 * acc + s i - 48)) 0 ^#s)
   ; a mode word onto the mode cur: octal, or chmod's symbolic clauses (u+x,go-w,a=rX). no who
   ; is all three less the umask um; a directory keeps setuid/setgid through = and octal, as GNU's.
   ; () for a word that is neither
   (umode m cur dir? um)
    (: n #m
       (oct? i) (? (n <= i) 1 (48 <= m i <= 55) (oct? (i + 1)) 0)
       (base c) (? (c = 117) 64 (c = 103) 8 1)
       (over ws f) (foldl (a \ w \ a | f w) 0 ws)
       (perm ws cur c) (c @
        114 (over ws (w \ 4 * base w))
        119 (over ws (w \ 2 * base w))
        120 (over ws base)
        88 (dir? || 0 < cur & 73 ? (over ws base) 0)
        115 ((elem 117 ws ? 2048 0) | (elem 103 ws ? 1024 0))
        116 (elem 111 ws ? 512 0)
        (cur // base c & 7 @ v (over ws (w \ v * base w))))
       (class ws) (over ws (w \ 7 * base w) | (dir? ? 0 (perm ws 0 115)) | perm ws 0 116)
       (who i ws) (i < n && elem (m i) "ugoa" ?
                     (who (i + 1) (m i = 97 ? (117 . 103 . 111 . ws) (m i . ws)))
                     [i ws])
       ; one clause's op runs from i to its comma or the end: [i cur], or () on a stranger
       (ops i ws mask cur)
        (? (n <= i || m i = 44) [i cur]
           (nelem (m i) "+-=") ()
           (: op (m i)
              (run j p) (? (j < n && elem (m j) "rwxXst") (run (j + 1) (p | perm ws cur (m j)))
                           (j < n && elem (m j) "ugo") [(j + 1) (p | perm ws cur (m j))]
                           [j p])
              r (run (i + 1) 0)
              b (r 1 & mask)
              (ops (r 0) ws mask (? (op = 43) (cur | b) (op = 45) (cur - (cur & b)) (cur - (cur & class ws) | b)))))
       (clauses i cur)
        (: w (who i ())
           ws (two? (w 1) ? (w 1) '(117 103 111))
           mask (two? (w 1) ? 4095 (4095 - (4095 & um)))
           r (w 0 < n && elem (m (w 0)) "+-=" ? (ops (w 0) ws mask cur))
           (? !(two? r) ()
              (n <= r 0) (r 1)
              (clauses (r 0 + 1) (r 1))))
       (? (0 < n && n <= 4 && oct? 0) (uoct m | (dir? ? (cur & 3072) 0)) (0 < n) (clauses 0 cur) ()))
   ; -- a date as GNU's -d reads the common spellings -> ms since the epoch, or () --
   ; absolute and relative items stack; a date alone is its midnight, a time alone today's,
   ; read in the zone zf, utc seconds -> [seconds-east ..], unless one is spelled. a weekday
   ; rides a date (date's own output reads back) and alone is refused
   (uint w) (: n #w sg (0 < n && (w 0 = 43 || w 0 = 45) ? 1 0) d (snip w sg n)
               (udigs? d ? (sg && w 0 = 45 ? (0 - unum d) (unum d))))
   ; figures and nothing else, at least one
   (udigs? s) (0 < #s && all digit? (chars s))
   ; a wall clock ms -> the moment it names, or () where the clock skips it. told twice, the
   ; first guess settles it, as glibc's does; so, an offset in force, is tried first, and then
   ; a skipped time slides past the gap
   (ulocal zf l so)
    (: (off t) (1000 * <(zf (t // 1000)))
       (fits o) (off (l - o) = o)
       a (off l) b (off (l - a))
       (? (charm? so && fits so) (l - so)
          (fits a) (l - a)
          (fits b) (l - b)
          (charm? so) (l - min a b)))
   (udate s now zf) (udaten s now zf @ v (v = () ? v ((v - umod v 1000000) // 1000000)))
   ; the remainder that is never negative
   (umod a b) (a % b @ r (r < 0 ? (r + b) r))
   ; the same moment in nanoseconds. a fraction, .5 or ,5, is a second's alone
   (udaten s now zf)
    (: day 86400000
       ; figures past the point -> nanoseconds, the tenth and on dropped, or () where there are none
       (nano f) (udigs? f ? (unum (snip (f + "000000000") 0 9)))
       ; [-]S.F -> [seconds ns], both signed; under 0 a dropped figure still counts, as GNU floors
       (fsec w) (w @ (a + "." + f)
                   (uint a @ q
                      (charm? q && udigs? f ?
                         (w 0 = 45 ? [q (0 - nano f - (9 < #f && unum (snip f 9 #f) ? 1 0))] [q (nano f)])))
                   ())
       ; H:M:S.F and what follows it -> [(H:M:S and the rest) ns]
       (ftime w) (w @ (a + "." + r)
                    (: n #r (g i) (i < n && digit? (r i) ? (g (i + 1)) i) k (g 0)
                       (#(usplit 58 a) = 3 && 0 < k ? [(a + snip r k n) (nano (snip r 0 k))]))
                    ())
       ; a comma between two figures is a point
       (points l) (foldl (\ a b (a + (0 < #a && 0 < #b && digit? (a (#a - 1)) && digit? (b 0) ? "." " ") + b)) <l >l)
       here (now + 1000 * <(zf (now // 1000)))     ; now, on the zone's wall clock
       units {"sec" 1000 "second" 1000 "min" 60000 "minute" 60000 "hour" 3600000 "day" day
              "week" (7 * day) "fortnight" (14 * day) "month" 'm "year" 'y}
       (unit w) (units w @ v (? v v (w @ (s + "s") (units s) ())))
       (mon w) ((3 <= #w ? (findsub "janfebmaraprmayjunjulaugsepoctnovdec" (snip w 0 3)) -1) @ k
                  (0 <= k && k % 3 = 0 && (#w = 3 || starts? (lower (monl (k // 3))) w) ? (k // 3 + 1)))
       (ymd a b c) (uint a && uint b && uint c ? [(uint a) (uint b) (uint c)])
       (wkday? w) ((3 <= #w ? (findsub "sunmontuewedthufrisat" (snip w 0 3)) -1) @ k
                     (0 <= k && k % 3 = 0 && (#w = 3 || starts? (lower (wdl (k // 3))) w)))
       (isod w) (usplit 45 w @ p (#p = 3 && #(<p) = 4 ? (ymd <p <>p <>>p)))
       (usd w) (usplit 47 w @ p (#p = 3 ? (ymd <p <>p <>>p @ v (v ? [(v 2) <v (v 1)]))))
       ; HH:MM[:SS] with a zone glued on (Z, +HHMM) -> [h m s off-ms | () for none] | ()
       (zone w) (w = "z" || w = "utc" || w = "gmt" ? 0
                 (#w @ n ((n = 5 || n = 6) && (w 0 = 43 || w 0 = 45) ?
                            (replace (snip w 1 n) ":" "" @ d (#d = 4 && uint d ? (60000 * (60 * uint (snip d 0 2) + uint (snip d 2 4)) @ v
                                                                                    (w 0 = 45 ? (0 - v) v)))))))
       (hms w) (: k (ends? w "z" ? (#w - 1) ((: (g i) (? (#w <= i) -1 (w i = 43 || w i = 45) i (g (i + 1)))) 0))
                  t (0 < k ? (snip w 0 k) w) z (0 < k ? (zone (snip w k #w)))
                  p (usplit 58 t)
                  (0 < k && !(charm? z) || #p < 2 || 3 < #p ? ()
                   (: h (uint <p) m (uint <>p) sc (#p = 3 ? (uint (p 2)) 0)
                      (charm? h && charm? m && charm? sc && 0 <= h < 24 && 0 <= m < 60 && 0 <= sc < 61 ? [h m sc z]))))
       ; the words, a date and its time split at a T
       ws (foldl (\ l w (w @ ((d && 0 < #d && isod d) + "t" + tm) (l + [d tm]) (l + [w])))
                 () (words (lower (points (usplit 44 s)))))
       st {'d () 't () 'at () 'ms 0 'dy 0 'mo 0 'last () 'ok 1 'wd 0 'ydef 0 'ns 0}
       (zoned _) (two? (st 't) && charm? (st 't 3))
       (rel q k) ((? (k = 'm) (pin st 'mo (st 'mo + q)) (k = 'y) (pin st 'mo (st 'mo + 12 * q))
                        (k % day = 0) (pin st 'dy (st 'dy + q * k)) (pin st 'ms (st 'ms + q * k))) @ v
                    (pin st 'last [q k 0]))
       (nudge v) (pin st 'ns (st 'ns + v))
       (go l)
        (atom? l ? 0
         (: w <l n2 (two? >l ? <>l) iv (uint w) u (n2 ? (unit n2)) fw (fsec w) ft (ftime w)
            (? (w 0 = 64 && charm? (uint (snip w 1 #w))) (pin st 'at (1000 * uint (snip w 1 #w)), go >l)
               (w 0 = 64 && two? (fsec (snip w 1 #w)))
                (fsec (snip w 1 #w) @ q (pin st 'at (1000 * <q), nudge <>q, go >l))
               (two? ft) (nudge <>ft, go (<ft . >l))
               (two? fw && u = 1000) (rel <fw 1000, nudge <>fw, pin st 'last [<fw 1000 <>fw], go >>l)
               (w = "now" || w = "today") (go >l)
               (w = "yesterday") (rel -1 day, go >l)
               (w = "tomorrow") (rel 1 day, go >l)
               (w = "ago") (st 'last @ q
                              (two? q ? (rel (-2 * <q) <>q, nudge (-2 * q 2)) 0, pin st 'last (), go >l))
               (wkday? w) (pin st 'wd 1, go >l)
               (st 'ydef && charm? iv && !u && 999 < iv) (st 'd @ d (pins st 'd [iv (d 1) (d 2)] 'ydef 0, go >l))
               ; a signed number just after a time is its zone, as GNU reads it: +1, +0130
               (two? (st 't) && !(zoned 0) && (w 0 = 43 || w 0 = 45) && charm? iv)
                (: dg (#w - 1) a (iv < 0 ? (0 - iv) iv)
                   hm (? (dg <= 2) [a 0] (dg <= 4) [(a // 100) (a % 100)] ())
                   (two? hm && <hm <= 24 && <>hm < 60 ?
                      (: t (st 't) off (60000 * (60 * <hm + <>hm))
                         (pin st 't [<t <>t (t 2) (iv < 0 ? (0 - off) off)], go >l))
                      (pin st 'ok 0)))
               ((w = "next" || w = "last") && u) (rel (w = "next" ? 1 -1) u, go >>l)
               (unit w) (rel 1 (unit w), go >l)
               (charm? iv && u) (rel iv u, go >>l)
               (isod w) (pin st 'd (isod w), go >l)
               (usd w) (pin st 'd (usd w), go >l)
               (two? (hms w)) (pin st 't (hms w), go >l)              ; two?: midnight is [0 0 0 0], which sums false
               (two? (st 't) && charm? (zone w)) (st 't @ t
                                             (pin st 't [<t <>t (t 2) (zone w)], go >l))
               (mon w)
                (: a (n2 ? (uint n2)) b (two? >>l ? (uint <>>l))
                   (? (charm? a && charm? b) (pin st 'd [(31 < a ? a b) (mon w) (31 < a ? b a)], go >>>l)
                      (charm? a) (<(civil (here // day)) @ y
                                    (pins st 'd [y (mon w) a] 'ydef 1, go >>l))
                      (pin st 'ok 0)))
               (charm? iv && two? l && mon n2)
                ((two? >>l ? (uint <>>l)) @ y
                   (pin st 'd [(charm? y ? y <(civil (here // day))) (mon n2) iv], go (charm? y ? >>>l >>l)))
               (pin st 'ok 0, 0))))
       _ (go ws)
       t (st 't) d (st 'd)
       (!(st 'ok) || atom? ws || st 'wd && !d || charm? (st 'at) && two? >ws ? ()     ; @N stands alone
        ((charm? (st 'at) ? (st 'at)
          (: c (civil (here // day))
             dd (d ? d c)
             mo (st 'mo) m0 (dd 1 - 1 + mo) y (<dd + m0 // 12 - (m0 < 0 && !(m0 % 12 = 0) ? 1 0))
             m ((m0 % 12 + 12) % 12 + 1)
             tod (? (two? t) (1000 * (3600 * <t + 60 * t 1 + t 2)) d 0 (here % day))
             ; days and months move the wall clock, hours the moment after it. from now alone
             ; the offset in force stays, as GNU's
             wall (day * epoch-days y m (dd 2) + st 'dy + tod)
             moved !(mo = 0 && st 'dy = 0)
             named (two? d || two? t)
             at (named ? (ulocal zf (day * epoch-days <dd (dd 1) (dd 2) + tod) ()) now)
             (? (zoned 0) (wall - t 3)
                !(charm? at) ()
                (moved && !named) (wall - (here - now))
                moved (ulocal zf wall (1000 * <(zf (at // 1000))))
                at))) @ base
           (charm? base ? ((base + st 'ms) * 1000000 + st 'ns)))))
   ; -- backslash escapes, printf's and echo -e's --
   ; the escape whose letter is at s k -> (text next) | 'stop for \c. %b's and echo's
   ; octal may lead with a 0 (\0NNN, b?); the format's is \NNN alone. who names a refusal
   (uesc s k b? who)
    (: n #s c (s k)
       (dig j lim base acc cnt)
        ((j < n ? (hexv (s j)) -1) @ d
           (cnt < lim && 0 <= d && d < base ? (dig (j + 1) lim base (acc * base + d) (cnt + 1))
            [acc j cnt]))
       (bad _) (flush out, udie 1 (who + ": missing hexadecimal number in escape"))
       (? (c = 99) 'stop
          (48 <= c && c <= 55)
           (dig (b? && c = 48 ? (k + 1) k) 3 8 0 0 @ r [(string (<r & 255)) <>r])
          (c = 120)
           (dig (k + 1) 2 16 0 0 @ r
              (<>>r = 0 ? (bad 0) [(string <r) <>r]))
          (c = 117 || c = 85)
           (dig (k + 1) (c = 117 ? 4 8) 16 0 0 @ r
              (<>>r = 0 ? (bad 0) [(utf8 <r) <>r]))
          ((c @ 34 34 92 92 97 7 98 8 101 27 102 12 110 10 114 13 116 9 118 11 -1) @ m
             (m < 0 ? [("\\" + string c) (k + 1)] [(string m) (k + 1)]))))
   ; a string with its escapes laid -> (text stop?), stop? when a \c ended it
   (ubexp s who)
    (: n #s
       (go k acc)
        (? (n <= k) [acc 0]
           (!(s k = 92) || n <= k + 1) (go (k + 1) (acc + string (s k)))
           (uesc s (k + 1) 1 who @ e
              (e = 'stop ? [acc 1] (go <>e (acc + <e)))))
       (go 0 ""))
   (udir p)
    (uchop p @
     0 (0 < #p ? "/" ".")
     e0 (lastslash (snip p 0 e0) @ 0 "."
         b0 (uchop (snip p 0 b0) @ 0 "/" z (snip p 0 z))))
   ; split at charm c, every piece kept: "a:" is ("a" ""), "" is ("")
   (usplit c s)
    (: n #s
       (go cite acc) (subidx s c cite @ k
                        (k < 0 ? (rev (snip s cite n . acc))
                           (go (k + 1) (snip s cite k . acc))))
       (go 0 ()))
   ; join with charm c between
   (ujoinc c ls)
    (: o (jug 0)
       (go m first) (atom? m ? (slurp o)
                       (first ? () (put o c), say o <m, go >m 0))
       (go ls 1))
   ; cut's list -> ((lo hi)..): N, N-M, N- (open above), -M (from 1)
   (uspec s)
    (: (one p)
        (p @ (a + "-" + b) [(a = "" ? 1 (uatoi a)) (b = "" ? 536870911 (uatoi b))]
           (uatoi p @ v [v v]))
       (map one (usplit 44 s)))
   ; does 1-based seat k sit in the spec
   (upick spec k)
    (atom? spec ? 0
   (<spec @ r (k >= <r && <>r >= k || upick >spec k)))
   ; tr's set -> the code point list: a-z ranges expand, \n \t \r \0 \\ escape, a dash at
   ; either end stays literal
   (uset s)
    (: n #s
       (esc c) (c @ 110 10 116 9 114 13 48 0 c)
       (span a b acc) (b < a ? acc (span a (b - 1) (b . acc)))
       ; the POSIX classes as their C-locale spans; an unknown [:x:] stays literal
       clstab {"alpha" '((65 90) (97 122))  "alnum" '((48 57) (65 90) (97 122))
               "digit" '((48 57))           "lower" '((97 122))
               "upper" '((65 90))           "space" '((9 13) (32 32))
               "blank" '((9 9) (32 32))     "punct" '((33 47) (58 64) (91 96) (123 126))
               "print" '((32 126))          "graph" '((33 126))
               "cntrl" '((0 31) (127 127))  "xdigit" '((48 57) (65 70) (97 102))}
       (spans rs acc) (atom? rs ? acc
                       (spans >rs (rev (span <<rs <><rs ()) + acc)))
       ; a [:name:] opening at k -> (spans past-the-]); () when it is not one
       (cls k)
        (k + 3 < n && s k = 91 && s (k + 1) = 58 ?
         (: (fin j) (? (n <= j + 1) -1
                       (s j = 58 && s (j + 1) = 93) j
                       (fin (j + 1)))
            e (fin (k + 2))
          (e >= 0 ?  (clstab (snip s (k + 2) e) @ () () rs [rs (e + 2)]))))
       (go k acc)
        (n <= k ? (rev acc)
           (: c (cpat s k) j (cpnext s k) hit (cls k)
              (? (two? hit) (go <>hit (spans <hit acc))
                 (c = 92 && j < n) (go (cpnext s j) (esc (cpat s j) . acc))
                 (j + 1 < n && s j = 45 && cpat s (j + 1) >= c)
                  (go (cpnext s (j + 1)) (rev (span c (cpat s (j + 1)) ()) + acc))
                 (go j (c . acc)))))
       (go 0 ()))
   ; --- reading an input without holding it ----------------------------------
   ; a gulp or a line at a time, never the whole input. see/unsee/chug, core's in every world.
   ; 'p is the unread cursor, 'm how far the newline scan has looked; the read-through prefix
   ; drops on a fill, not per line, so a line costs its own length, not the tail behind it
   (urd q) {'q q 'h "" 'p 0 'm 0 'e 0}
   (urd-drop t)                                  ; let the read-through bytes go
    (peep t 'p 0 @ 0 0 p 
     (peep t 'h "" @ h (pins t 'h (snip h p #h) 'm (peep t 'm 0 - p) 'p 0)))
   ; one gulp onto the held bytes; 1 when something arrived, 0 at the end. `see` touches the
   ; device (chug never does), and its unseen byte keeps a gulp from being empty
   (urd-fill t)
    (: q (t 'q)
       c (see q)
       (c @ -1 (pin t 'e 1, 0)
          (unsee q c, urd-drop t, pin t 'h (peep t 'h "" + chug q), 1)))
   ; the next line -> [line term?], () when spent; term? when the source ended it with a
   ; newline. the scan mark keeps a newline-less input from costing its length squared
   (urd-line t)
    (: h (peep t 'h "") n #h p (peep t 'p 0) m (peep t 'm 0)
       i (subidx h 10 (m < p ? p m))          ; the newline
       (0 <= i ? (pins t 'p (i + 1) 'm (i + 1), [(snip h p i) 1])
          (peep t 'e 0)
           (p < n ? (pins t 'h "" 'p 0 'm 0, [(snip h p n) 0]))
          (pin t 'm n, urd-fill t, urd-line t)))
   ; the gulp just read, handed over and let go; "" when the input is spent
   (urd-gulp t)
    (urd-fill t ?
       (: h (peep t 'h "") p (peep t 'p 0)
          (pins t 'h "" 'p 0 'm 0,
           p @ 0 h (snip h p #h)))
       "")
   ; a tool that stops short hands the held tail back to the port, so the next reader of stdin
   ; starts where it stopped. a fill comes only when no line is held, so the tail lies inside
   ; the port's last run, which is as far as unchug reaches
   (urd-back t k) (0 < k ? (unchug (t 'q) k) 0)   ; the last k bytes of the latest gulp, back to the port
   (urd-give t)
    (: h (peep t 'h "") p (peep t 'p 0)
       (urd-back t (#h - p),
        pins t 'h "" 'p 0 'm 0))

   ; --- the operand walk -----------------------------------------------------
   ; each name in turn; a miss costs the status without stopping the run. uwalk's no
   ; operands is stdin
   (ueach one as) (: (go a ok) (two? a ? (go >a (one <a ok)) (flush out, !ok)) (go as 1))
   (uwalk one as) (two? as ? (ueach one as) (one "-" 1, flush out, 0))
   ; is the path a directory (stat follows links, like the tools want)
   (udirp q) (stat q @ st (two? st && 16384 = 61440 & <>>st))
   ; a path's own kind, a link not followed: 'dir, 'link or 'file, () when there is none
   (ukind q) (lstat q @ st (atom? st ? () (61440 & <>>st @ m (? (m = 16384) 'dir (m = 40960) 'link 'file))))
   ; an operand open for reading -> [port close?] | (). "-" is stdin, never closed: a later
   ; operand may be it again. `miss` says the complaint, each tool its own sentence
   (uin miss f)
    (? (f = "-") [in 0]
       ; a directory opens and reads as raw getdents bytes, so it is a miss
       (udirp f) (miss f, ())
       (open f "r" @ q (hot? q ? [q 1] (miss f, ()))))
   (umiss who) (f \ (say err (who + ": cannot open " + f), put err 10, 0))
   ; the driver the rest ride: body gets (name first? reader) per operand and answers
   ; truth to keep the status. first? is 1 on the leading one, all `uhdr` needs.
   (ureachm miss body as)
    ({'f 1} @ t
     (uwalk (\ f ok
              (uin miss f @ p
                 (!p ? 0
                    (: fst (peep t 'f 1)
                       _ (pin t 'f 0)
                       rd (urd <p)
                       v (body f fst rd)
                       (<>p ? (close <p) (urd-give rd),
                        v ? ok 0)))))
            as))
   (ureach who body as) (ureachm (umiss who) body as)
   ; dot gets the bytes a bufferful at a time -- for tools that do not care where
   ; the lines fall (cat)
   (uchunks who dot as)
    (ureach who
            (\ f fst rd (: (go _) (urd-gulp rd @ h (#h ? (dot h, go 0) 1))
                           (go 0)))
            as)
   ; --- the operands as one stream -------------------------------------------
   ; sed's joined lane: line numbers and `$` run through the files, and `$` needs one line
   ; of lookahead. a miss only sets 'bad, read off the box after the walk
   (urdj-box miss fs)
    {'m miss 'fs (two? fs ? fs '("-")) 'rd () 'cl () 'bad 0 'h "" 'hp 0}
   ; open the next operand; 1 when one did, 0 when the list is spent
   (urdj-step t)
    (: _ (t 'cl ? (close (t 'cl), pin t 'cl ()) 0)
       fs (t 'fs)
       (atom? fs ? 0
      (: _ (pin t 'fs >fs)
         p (uin (t 'm) <fs)
         (!p ? (pin t 'bad 1, urdj-step t)
            (pin t 'rd (urd <p), <>p ? (pin t 'cl <p) 0, 1)))))
   ; the next line ignoring the lookahead, crossing operands as it runs out of them
   (urdj-raw t)
    (: rd (t 'rd)
       l (rd ? (urd-line rd))
       (? (two? l) l (urdj-step t) (urdj-raw t)))
   (urdj-line t)                            ; -> [line term? last?] | ()
    (t 'pk @ pk
       (two? pk ?
        (urdj-raw t @ nx
           (pin t 'pk nx,
            [<pk <>pk (atom? nx)]))))
   ; the line face: primed, so `last?` is answerable from the first line on
   (urdj miss fs) (urdj-box miss fs @ t (pin t 'pk (urdj-raw t)))
   ; the byte face, for od: unprimed, because priming would eat a line
   (urdb miss fs) (urdj-box miss fs)
   ; up to k bytes off the joined stream, "" when it is spent. 'hp is the unread cursor, so
   ; small bites do not re-copy the held tail
   (urdj-drop t)
    (peep t 'hp 0 @ 0 0 p
     (peep t 'h "" @ h (pins t 'h (snip h p #h) 'hp 0)))
   (urdj-take t k)
    (: (fill _) (k <= #(peep t 'h "") - peep t 'hp 0 ? 1
                (: _ (urdj-drop t)
                   rd (t 'rd)
                   g (rd ? (urd-gulp rd) "")
                   (? #g (pin t 'h (peep t 'h "" + g), fill 0)
                      (urdj-step t) (fill 0)
                      0)))
       _ (fill 0)
       h (peep t 'h "")
       p (peep t 'hp 0)
       a (#h - p)
       m (a < k ? a k)
       (pin t 'hp (p + m),
        snip h p (p + m)))

   ; dot gets (line term?), one line at a time; dot answering 0 stops this operand
   (ulines who dot as)
    (ureach who
            (\ f fst rd (: (go _) (urd-line rd @ l (? (atom? l) 1 (dot <l <>l) (go 0) 1))
                           (go 0)))
            as))
) ; module 'kore
