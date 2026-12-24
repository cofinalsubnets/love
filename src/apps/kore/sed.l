; src/apps/kore/sed.l -- sed, the stream editor, over the re.l engine; loads after re.l in the cat.
; every verb GNU's has but e F v, and every flag of s but e m. -i and -s make each file its
; own stream: numbers, hold and ranges start over.
; the pure floor: (sparse sc ere?) -> (1 cmds) | (), and (usub nodes repl ln g?) ->
; (changed text), the one substitution walk.
(module 'kore
(borrow '(cli posix text re))

(:
   ; GNU's \a \f \n \r \t \v: the control character an escape letter c spells, or ()
   (ctl c) (assoc c [[97 7] [102 12] [110 10] [114 13] [116 9] [118 11]] @ e (e ? <>e ()))
   ; -- the substitution: replace matches of nodes in ln by repl (g? = all) --
   (usub nodes repl ln g?) (usubn nodes repl ln g? 1)
   ; ..from the nth match on: the ones before it ride through as they were (ed's s///N)
   (usubn nodes repl ln g? nth)
    (: n #ln
       ; the replacement text for one match at (ms me) with group spans sp. GNU's case
       ; escapes: \U \L case what follows to \E, \u \l the next character alone; \n \t its own
       (expand ms me sp)
        (: rn #repl
           (cased t m o) (: u (? (m = 85) (upper t) (m = 76) (lower t) t)
                            (o && 0 < #u ? (cpnext u 0 @ k ((o = 117 ? upper lower) (snip u 0 k) + snip u k #u)) u))
           ; t onto acc, then on from j: a one-shot case spends itself on the first character
           (xgo i acc m o)
            (: (on t j) (xgo j (acc + cased t m o) m (0 < #t ? () o))
               (rn <= i ? acc
                (repl i @ c
                   (? (c = 38) (on (snip ln ms me) (i + 1))
                      (c = 92 && i + 1 < rn)
                       (repl (i + 1) @ d
                          (? (49 <= d && d <= 57)
                              (assoc (d - 48) sp @ e (on (two? e ? (snip ln <>e <>>e) "") (i + 2)))
                             (elem d [76 85]) (xgo (i + 2) acc d ())
                             (d = 69) (xgo (i + 2) acc () ())
                             (elem d [108 117]) (xgo (i + 2) acc m d)
                             (on (string (ctl d @ x (x ? x d))) (i + 2))))
                      (on (string c) (i + 1))))))
           (xgo 0 "" () ()))
       ; ate marks "a match ended exactly here": an empty match at that point is
       ; discarded (the POSIX rule -- s/x*/-/g on "xbz" is "-b-z-", one dash)
       ; k counts the matches met, so the ones before nth keep their own text
       (walk i acc ate hit k)
        (refind nodes ln i @ [_ ms me sp]
          (ate && me = ms && ms = i ?
             (i < n ? (cpnext ln i @ j (walk j (acc + snip ln i j) () hit k))
              [hit acc])
             (: rep? (nth <= k)
                acc2 (acc + snip ln i ms + (rep? ? (expand ms me sp) (snip ln ms me)))
                hit2 (rep? ? 1 hit)
                (? (rep? && !g?) [1 (acc2 + snip ln me n)]
                   ; g at an empty match: keep one character and step past it
                   (me = ms) (me < n ?
                                (cpnext ln me @ j (walk j (acc2 + snip ln me j) () hit2 (k + 1)))
                                [hit2 acc2])
                   (walk me acc2 1 hit2 (k + 1)))))
          [hit (acc + snip ln i n)])
       (walk 0 "" () () 1))

   ; the escape whose letter is s's i-th, GNU's numbers (\dNNN \oNNN \xHH) and \cX among them
   ; -> [char past] | ()
   (sed-esc s i)
    (: n #s
       (dig b c) (: v (? (48 <= c && c <= 57) (c - 48) (97 <= c && c <= 102) (c - 87) (65 <= c && c <= 70) (c - 55) 99)
                    (v < b ? v -1))
       (num b k j v) (k < 1 || n <= j ? [v j]
                        (dig b (s j) @ e (e < 0 ? [v j] (num b (k - 1) (j + 1) (b * v + e)))))
       (nums b k) (num b k (i + 1) 0 @ [v j] (j = i + 1 ? () [(v % 256) j]))
       (n <= i ? ()
        (s i @ c
           (? (c = 100) (nums 10 3) (c = 111) (nums 8 3) (c = 120) (nums 16 2)
              (c = 99) (i + 1 < n ? [(31 & s (i + 1)) (i + 2)] ())
              (ctl c @ x (x ? [x (i + 1)] ()))))))

   ; -- the script parser: text -> (1 cmds) | (). a command is (a1 a2 verb payload bang); an
   ; address is () | ('ln N) | ('last) | ('step N S) | ('re nodes), nodes () the last one used,
   ; and a second may be ('plus N) | ('mult N). payloads: s (nodes repl g? p? nth file),
   ; y a byte table, blk its commands, l q Q a number or (), the rest a text. ere? picks the
   ; regex dialect --
   (sparse sc ere?)
    (: n #sc
       (rx p ci?) (p = "" ? [()] ((ere? ? reere rebre) p @ [_ m _] [(ci? ? (refold m) m)] ()))
       (sep? c) (c = 32 || c = 9 || c = 10 || c = 59)
       (eol i) (i < n && sc i != 10 ? (eol (i + 1)) i)
       (skip i) (? (i < n && sep? (sc i)) (skip (i + 1))
                   (i < n && sc i = 35) (skip (eol i))   ; a # comment runs to the line's end
                   i)
       (spc i) (i < n && (sc i = 32 || sc i = 9) ? (spc (i + 1)) i)
       (dig? c) (48 <= c && c <= 57)
       (num i v) (i < n && dig? (sc i) ? (num (i + 1) (10 * v + (sc i - 48))) [v i])
       (num? i) (i < n && dig? (sc i))
       ; does a command end here
       (done? i) (spc i @ j (n <= j || elem (sc j) '(10 59 125 35)))
       ; s's replacement or a set of y's, to the unescaped delimiter d: \d -> d, all else
       ; verbatim, a bare newline refused -> (text j) | ()
       (until i d acc)
        (n > i ?
         (sc i @ c
            (? (c = d) [acc (i + 1)]
               (c = 10) ()
               (c = 92 && i + 1 < n && sc (i + 1) = d && d != 38)
                (until (i + 2) d (acc + string d))
               (c = 92 && i + 1 < n)
                (until (i + 2) d (acc + snip sc i (i + 2)))
               (until (i + 1) d (acc + string c)))))
       ; a regex to d: as until, but a bracket is copied whole -- a d inside it is no delimiter
       (bkend i)                                 ; i just past the [ -> just past its ]
        (: j0 (i < n && sc i = 94 ? (i + 1) i)
           j1 (j0 < n && sc j0 = 93 ? (j0 + 1) j0)
           (cls j e) (n <= j + 1 ? n (sc j = e && sc (j + 1) = 93 ? (j + 2) (cls (j + 1) e)))
           (go j) (? (n <= j) n
                     (sc j = 93) (j + 1)
                     (sc j = 91 && j + 1 < n && elem (sc (j + 1)) '(58 46 61)) (go (cls (j + 2) (sc (j + 1))))
                     (go (j + 1)))
           (go j1))
       ; a bracket's escapes, which GNU reads there too
       (bkesc t) ((: (g i acc) (? (#t <= i) acc
                                 (t i = 92 && i + 1 < #t)
                                  (sed-esc t (i + 1) @ [c j] (g j (acc + string c)) (g (i + 2) (acc + snip t i (i + 2))))
                                 (g (i + 1) (acc + string (t i))))) 0 "")
       (untilre i d acc)
        (n > i ?
         (sc i @ c
            (? (c = d) [acc (i + 1)]
               (c = 10) ()
               (c = 91) (bkend (i + 1) @ e (untilre e d (acc + bkesc (snip sc i e))))
               (c = 92 && i + 1 < n)
                (? (sc (i + 1) = d || sc (i + 1) = 10) (untilre (i + 2) d (acc + string (sc (i + 1))))
                   (sed-esc sc (i + 1) @ [x j] (untilre j d (acc + string x))
                      (untilre (i + 2) d (acc + snip sc i (i + 2)))))
               (untilre (i + 1) d (acc + string c)))))
       ; one address or none: (addr j) | () malformed
       (raddr i)
        (n <= i ? [() i]
         (sc i @ c
            (? (dig? c) (num i 0 @ [v j]
                          (spc j @ k (k < n && sc k = 126 ? (num (k + 1) 0 @ [s e] [(s = 0 ? ['ln v] ['step v s]) e]) [['ln v] j])))
               (c = 36) ['(last) (i + 1)]
               (c = 47) (rre (i + 1) 47)
               (c = 92 && i + 1 < n && sc (i + 1) != 10 && sc (i + 1) != 92) (rre (i + 2) (sc (i + 1)))
               (c = 43 || c = 126) (num? (i + 1) ? (num (i + 1) 0 @ [v j] [[(c = 43 ? 'plus 'mult) v] j]))
               [() i])))
       (rre i d) (untilre i d "" @ [txt j]
                    (: ci? (j < n && sc j = 73)
                       (rx txt ci? @ [m] [['re m] (ci? ? (j + 1) j)] ()))
                    ())
       ; the first address and the second: 0 only ahead of a regex, + and ~ only second
       (addrs? a1 a2)
        (? (atom? a1) (atom? a2)
           (elem <a1 '(plus mult)) 0
           (a1 = '(ln 0)) (two? a2 && <a2 = 're)
           1)
       ; the replacement's numbered characters, & and \ among them made ink; \0 is &
       (repesc t)
        ((: (g i acc) (? (#t <= i) acc
                         (t i = 92 && i + 1 < #t && t (i + 1) = 48) (g (i + 2) (acc + "&"))
                         (t i = 92 && i + 1 < #t)
                          ((elem (t (i + 1)) '(99 100 111 120) ? (sed-esc t (i + 1)) ()) @
                             [c j] (g j (acc + (elem c '(38 92) ? "\\" "") + string c))
                             (g (i + 2) (acc + snip t i (i + 2))))
                         (g (i + 1) (acc + string (t i))))) 0 "")
       (rfile i) (: a (spc i) e (eol a) (a < e ? [(snip sc a e) e]))
       (rlab i) (: a (spc i)
                   (go j) (j < n && !(sep? (sc j)) && sc j != 125 ? (go (j + 1)) j)
                   (go a @ e [(snip sc a e) e]))
       ; the s command's tail past the verb: delimiter, regex, replacement,
       ; flags -> (payload j) | ()
       (rsub j3)
        (n <= j3 + 1 ? ()
         (sc (j3 + 1) @ dl
            (dl = 92 || dl = 10 ? ()
             (untilre (j3 + 2) dl "" @ [re j4]
                 (until j4 dl "" @ [rp j5]
                   (: (fgo k g? p? nth ci?)
                       (? (done? k) [k g? p? nth ci? ()]
                          (sc k @ c
                             (? (c = 32 || c = 9) (fgo (k + 1) g? p? nth ci?)
                                (c = 103 && !g?) (fgo (k + 1) 1 p? nth ci?)
                                (c = 112 && !p?) (fgo (k + 1) g? 1 nth ci?)
                                (c = 73 || c = 105) (fgo (k + 1) g? p? nth 1)
                                (dig? c && nth = 0) (num k 0 @ [v j] (0 < v ? (fgo j g? p? v ci?)))
                                (c = 119) (rfile (k + 1) @ [f j] [j g? p? nth ci? f] ())
                                ())))
                      (fgo j5 0 0 0 0 @ [j6 g? p? nth ci? f]
                         (rx re ci? @ [m] [[m (repesc rp) g? p? (max 1 nth) f] j6] ())
                         ()))
                   ())
                 ()))))
       ; y's tail: two equal-length sets -> (table j) | ()
       (yun t) ((: (g i acc) (? (i >= #t) (rev acc)
                                (t i = 92 && i + 1 < #t)
                                 (sed-esc t (i + 1) @ [c j] (g j (c . acc)) (g (i + 2) (t (i + 1) . acc)))
                                 (g (i + 1) (t i . acc)))) 0 ())
       (ry j3)
        (n <= j3 + 1 ? ()
         (sc (j3 + 1) @ dl
            (dl = 92 || dl = 10 ? ()
             (until (j3 + 2) dl "" @ [a j4]
               (until j4 dl "" @ [b j5]
                 (yun a @ xa (yun b @ xb
                   (#xa = #xb && done? j5 ? [(foldl (t \ i \ pin t (xa i) (xb i)) {} (rev ^#xa)) j5] ()))))))))
       ; a i c: the text on this line, or past `\` on this one or the next, where its leading
       ; blanks are kept. a line runs on past a `\` newline
       (rtext i)
        (: (go i acc)
            (? (n <= i || sc i = 10) [(acc + "\n") i]
               (sc i = 92)
                (? (n <= i + 1) [(acc + "\n") n]
                   (sed-esc sc (i + 1) @ [c j] (go j (acc + string c))
                      (go (i + 2) (acc + string (sc (i + 1))))))
               (go (i + 1) (acc + string (sc i))))
           j (spc i)
           (? (n <= j || sc j = 10) ()
              (sc j != 92) (go j "")
              (n <= j + 1) ["" n]
              (go (sc (j + 1) = 10 ? (j + 2) (j + 1)) "")))
       ; the commands from i, to the script's end or in a block to its } -> (cmds j) | ()
       (cmds i acc in?)
        (skip i @ j
           (? (n <= j) (in? ? () [(rev acc) j])
              (sc j = 125) (in? ? [(rev acc) (j + 1)] ())
              (cmd j @ [c k] (cmds k (c . acc) in?) ())))
       (cmd j)
        (raddr j @ [a1 j1]
          (: k (spc j1)
             comma (k < n && sc k = 44)
             ((comma ? (raddr (spc (k + 1))) [() k]) @ [a2 j2]
               (: j0 (spc j2)
                  ; `addr!verb`: the verb runs on the lines the address does not select
                  bang (j0 < n && sc j0 = 33)
                  j3 (bang ? (spc (j0 + 1)) j0)
                  (n <= j3 || (comma && atom? a2) || !(addrs? a1 a2) ? ()
                   (verb (sc j3) (j3 + 1) a1 a2 @ [v pay e] [[a1 a2 v pay bang] e] ())))
               ()))
          ())
       (verb c i a1 a2)
        (: ends (e \ v \ p \ (done? e ? [v p e]))
           (? (elem c "pPdDnNgGhHxz=") (ends i (intern (string c)) ())
              (elem c "lqQ")
               (? (c != 108 && two? a2) ()
                  (: a (spc i) (num? a ? (num a 0 @ [v e] (ends e (intern (string c)) v)) (ends i (intern (string c)) ()))))
              (elem c "aic") (rtext i @ [t e] [(intern (string c)) t e] ())
              (elem c "rRwW") (rfile i @ [f e] [(intern (string c)) f e] ())
              (elem c "btT") (rlab i @ [l e] [(intern (string c)) l e])
              (c = 58) (two? a1 ? () (rlab i @ [l e] (l = "" ? () ['lab l e])))
              (c = 115) (rsub (i - 1) @ [p e] ['s p e] ())
              (c = 121) (ry (i - 1) @ [p e] ['y p e] ())
              (c = 123) (cmds i () 1 @ [b e] (ends e 'blk b) ())
              ()))
       (cmds 0 () 0 @ [cs _] [1 cs] ()))

   ; -- the outputs: {'p port 'owe a newline not yet written 'fl flushed each write?}. a line
   ; whose source ended without its newline owes it, paid ahead of whatever is written next --
   (sed-out p fl) {'p p 'owe 0 'fl fl}
   (sed-owed S o) (o 'owe ? (put (o 'p) (S 'dl), pin o 'owe 0) 0)
   (sed-raw S o x) (x = "" ? 0 (sed-owed S o, say (o 'p) x, (o 'fl ? (flush (o 'p)) 0)))
   (sed-put S o x tm)
    (sed-owed S o,
     say (o 'p) x,
     (tm ? (put (o 'p) (S 'dl)) (pin o 'owe 1)),
     (o 'fl ? (flush (o 'p)) 0))
   ; the file a w names, opened once for the whole run
   (sed-file F nm)
    (peep F nm 0 @ o
       (tablet? o ? o
        (open nm "w" @ q
           (hot? q ? (sed-out q 0 @ o (pin F nm o, o))
            (udie 4 "sed: couldn't open file \(nm)")))))
   ; l's face of a line, folded short of w columns
   (sed-list x w)
    (: o (jug 0) n #x
       (face c) (? (c = 92) "\\\\"
                   (32 <= c && c <= 126) (string c)
                   (assoc c [[7 "\\a"] [8 "\\b"] [12 "\\f"] [10 "\\n"] [13 "\\r"] [9 "\\t"] [11 "\\v"]] @
                      [_ e] e ("\\" + string (48 + c // 64) + string (48 + c // 8 % 8) + string (48 + c % 8))))
       (go i k) (n <= i ? 0
                 (: e (face (x i))
                    fold? (0 < w && w - 1 < k + #e)
                    ((fold? ? (say o "\\\n") 0), say o e, go (i + 1) (fold? ? #e (k + #e)))))
       (go 0 0, say o "$", slurp o))

   ; -z's lines: each file cut at its NULs, its last piece without one
   (sed-zrd miss fs)
    (: (cut f) (uin miss f @ [q cl]
                 (: s (slurp q) _ (cl ? (close q) 0) ps (rev (usplit 0 s))
                    (rev (map (x \ [x 1]) >ps) + (<ps = "" ? () [[<ps 0]])))
                 ())
       box {'l (catmap cut fs)}
       (_ \ (box 'l @ ([x tm] . more) (pin box 'l more, [x tm (atom? more)]) ())))
   ; a reader over files: called, the next [line term? last?] | ()
   (sed-rd miss fs z?) (z? ? (sed-zrd miss fs) (urdj miss fs @ b (_ \ urdj-line b)))

   ; -- the run. a script is closures, each command holding the ones after it: called with the
   ; pattern space, it calls on. S is one stream's state: 'rd its lines, 'no the number, 'last
   ; is it the last, 'tm did it end in a newline, 'hs 'ht the hold space and its newline, 'aq
   ; what waits for the cycle's end, 'sub has s changed this line, 're the last regex.
   ; -> [status] when q or Q left, () at the end of the lines --
   (sed-run cs S)
    (: o (S 'out) n? (S 'n?) F (S 'F) ds (string (S 'dl))
       lab {} uses {'l ()}
       rds {}                                    ; R's files, a name read once through
       op (o 'p) dl (S 'dl) fl (o 'fl) rd (S 'rd)
       ; sed-put on the stream's own output, its fields in hand: the line every line takes
       (emit x tm)
        ((o 'owe ? (sed-owed S o) 0),
         say op x,
         (tm ? (put op dl) (pin o 'owe 1)),
         (fl ? (flush op) 0))
       ; does the script hold any of these verbs: what no command can touch, no line looks at
       (any-of vs cs) (any (c \ (elem (c 2) vs || c 2 = 'blk && any-of vs (c 3))) cs)
       waits? (any-of '(a r R) cs) tests? (any-of '(t T) cs)
       (drain _) (!waits? ? 0 (S 'aq @ q (two? q ? (pin S 'aq (), sed-owed S o, each (rev q) (f \ f 0)) 0)))
       (wait f) (pin S 'aq (f . S 'aq))
       ; the next line, handed to f; () when there is none
       (next f) (rd 0 @ [x tm last?]
                   (pin S 'no (S 'no + 1),
                    (tm = S 'tm ? 0 (pin S 'tm tm)),
                    (last? ? (pin S 'last 1) 0),
                    (tests? && S 'sub ? (pin S 'sub 0) 0),
                    f x)
                   ())
       (cyc _) (next (lab 0))
       ; the cycle's two ends, picked once: without and with the pattern space printed
       drop (waits? ? (_ \ (drain 0, cyc 0)) cyc)
       fin (n? ? drop (ps \ (emit ps (S 'tm), drop 0)))
       (re m) (? (two? m) (pin S 're m, m)
                 (two? (S 're)) (S 're)
                 (udie 1 "sed: no previous regular expression"))
       (am a) (a @ ['ln k] (_ \ S 'no = k)
                   ['last] (_ \ S 'last)
                   ['step k s] (_ \ (S 'no @ i (k <= i && (i - k) % s = 0)))
                   ['re m] (ps \ rehas (re m) ps))
       ; a range opens on its first address and closes on its second, a regex tried from the
       ; next line on; an end already passed selects the one line. a first line number opens
       ; its range late when lines went by unseen, and opens it once
       (range a1 a2 r)
        (: v <a2 k (elem v '(ln plus mult) ? <>a2 0)
           m2 (elem v '(ln plus mult) ? 0 (am a2))
           m1 (a1 @ ['ln j] (_ \ (S 'no @ i (!(r 'shut) && (i = j || j < i && (v != 'ln || i <= k)))))
                    (am a1))
           (stop i) (v @ 'ln k 'plus (i + k) 'mult (k < 1 ? i (k * (i // k + 1))) 'last (S 'last ? i -1) -1)
           (shut _) (pins r 'on 0 'shut 1)
           _ (a1 = '(ln 0) ? (pins r 'on 1 'end -1) 0)
           (ps \ (r 'on ?
                  (: i (S 'no) e (r 'end)
                     (0 <= e ? ((e <= i ? (shut 0) 0), i <= e || v != 'ln)
                      ((m2 ps ? (shut 0) 0), 1)))
                  (m1 ps ?
                   (: i (S 'no) e (stop i)
                      ((0 <= e && e <= i ? (shut 0) (pins r 'on 1 'end e)), 1))
                   0))))
       (comp cs k) (cs @ (c . more) (one c (comp more k)) k)
       (one c k)
        (c @ [a1 a2 v p bang]
           (: r {'on 0 'shut 0 'end -1}
              act (verb v p k r)
              (? (atom? a1) (bang ? k act)
                 (: sel? (atom? a2 ? (am a1) (range a1 a2 r))
                    (bang ? (ps \ (sel? ps ? (k ps) (act ps)))
                     (ps \ (sel? ps ? (act ps) (k ps))))))))
       (jump l) (pin uses 'l (l . uses 'l), (ps \ lab l ps))
       (upto ps) (subidx ps dl 0)
       (line x) (x = "" ? 0 (emit (snip x 0 (#x - 1)) 1))    ; i's and c's text
       (verb v p k r)
        (v @ 's (p @ [m rp g? p? nth w]
                   (: wf (string? w ? (sed-file F w) 0)
                      (ps \ (usubn (re m) rp ps g? nth @ [hit? x]
                         (hit? ?
                          ((tests? ? (pin S 'sub 1) 0),
                           (p? ? (emit x (S 'tm)) 0),
                           (tablet? wf ? (sed-put S wf x (S 'tm)) 0),
                           k x)
                          (k ps))))))
             'y (ps \ k (string (map (ch \ peep p ch ch) (chars ps))))
             'blk (comp p k)
             'lab (pin lab p k, k)
             'b (jump p)
             't (jump p @ j (ps \ (S 'sub ? (pin S 'sub 0, j ps) (k ps))))
             'T (jump p @ j (ps \ (S 'sub ? (pin S 'sub 0, k ps) (j ps))))
             'p (ps \ (emit ps (S 'tm), k ps))
             'P (ps \ (upto ps @ i ((i < 0 ? (emit ps (S 'tm)) (emit (snip ps 0 i) 1)), k ps)))
             'd drop
             ; what waits goes on waiting: no line is read
             'D (ps \ (upto ps @ i (i < 0 ? (drop 0) (lab 0 (snip ps (i + 1) #ps)))))
             ; with no next line, n and N print and end; the rest of the script does not run
             'n (ps \ (S 'last ? (fin ps) ((n? ? 0 (emit ps (S 'tm))), drain 0, next k)))
             'N (ps \ (S 'last ? (fin ps) (drain 0, next (x \ k (ps + ds + x)))))
             'g (_ \ (pin S 'tm (S 'ht), k (S 'hs)))
             'G (ps \ (pin S 'tm (S 'ht), k (ps + ds + S 'hs)))
             'h (ps \ (pins S 'hs ps 'ht (S 'tm), k ps))
             'H (ps \ (pins S 'hs (S 'hs + ds + ps) 'ht (S 'tm), k ps))
             'x (ps \ (: x (S 'hs) t (S 'ht) (pins S 'hs ps 'ht (S 'tm) 'tm t, k x)))
             'z (_ \ k "")
             '= (ps \ (emit (show (S 'no)) 1, k ps))
             'l (ps \ (emit (sed-list ps (charm? p ? p (S 'll))) 1, k ps))
             'a (ps \ (wait (_ \ sed-raw S o p), k ps))
             'i (ps \ (line p, k ps))
             ; c speaks once, where its range closes
             'c (_ \ ((r 'on ? 0 (line p)), drop 0))
             'r (ps \ (wait (_ \ (uread p @ [_ x] (sed-raw S o x) 0)), k ps))
             'R (: rd (peep rds p 0 @ d (charm? d ? (sed-rd (_ \ 0) [p] (dl = 0) @ d (pin rds p d, d)) d))
                   (ps \ ((rd 0 @ [x tm _] (wait (_ \ sed-raw S o (tm ? (x + ds) x))) 0), k ps)))
             'w (: f (sed-file F p) (ps \ (sed-put S f ps (S 'tm), k ps)))
             'W (: f (sed-file F p)
                   (ps \ (upto ps @ i ((i < 0 ? (sed-put S f ps (S 'tm)) (sed-put S f (snip ps 0 i) 1)), k ps))))
             'q (ps \ ((n? ? 0 (emit ps (S 'tm))), drain 0, sed-owed S o, [(charm? p ? p 0)]))
             'Q (_ \ [(charm? p ? p 0)]))
       _ (pin lab "" fin)
       _ (pin lab 0 (comp cs fin))
       _ (each (uses 'l) (l \ (peep lab l 0 = 0 ? (udie 4 "sed: can't find label for jump to `\(l)'") 0)))
       (cyc 0))

   ; -- sed: the flags, then one of the two stream models --
   ; two GNU shapes uopt cannot say: -i's suffix rides glued or not at all (-in is -i with
   ; suffix n), and -f FILE keeps its order among the -e's; a cluster ending in f (-nf FILE)
   ; keeps its other letters. -> [words suffix]
   (sed-pre as)
    (: box {'sfx ()}
       (script f) (uread f @ r (two? r ? (chomp <>r) (udie 4 ("sed: couldn't open file " + f + ": No such file or directory"))))   ; 4, GNU's i/o status
       (go a acc)
        (atom? a ? (rev acc)
         (: w <a n #w
            (w @ "--" (rev acc + a)
               "--in-place" (go >a ("-i" . acc))
               ("--in-place=" + s) (pin box 'sfx s, go >a ("-i" . acc))
               ("--file=" + f) (go >a ((script f) . "-e" . acc))
               ("-i" + (s && 0 < #s)) (pin box 'sfx s, go >a ("-i" . acc))
               (? (1 < n && w 0 = 45 && !(w 1 = 45) && has? w "f"
                   && !(has? (snip w 0 (findsub w "f")) "e")))
                (: k (findsub w "f") pre (snip w 0 k) glued (snip w (k + 1) n)
                   f (? (0 < #glued) glued (two? >a) <>a (udie 1 "sed: option requires an argument -- 'f'"))
                   more (0 < #glued ? >a >>a)
                   (go more (script f . "-e" . (1 < #pre ? (pre . acc) acc))))
               (go >a (w . acc)))))
       ws (go as ())
       [ws (box 'sfx)])
   (sed-main as0)
    (: pre (sed-pre as0) as <pre sfx <>pre
       t {}
       ; -e script, stacking; GNU order
       o (uoptp as t '(101 108) '(101)
            {"quiet" 110 "silent" 110 "regexp-extended" 69 "expression" 101 "separate" 115
             "null-data" 122 "zero-terminated" 122 "unbuffered" 117 "line-length" 108})
       _ (two? o ? () (udie 1 "sed: bad option"))
       _ (uoptbad as t "nEeirszul" @ c (!c ? () (udie 1 "sed: unknown option -\(string c)")))
       eps <>o rest (o 2)
       _ (two? eps || two? rest ? ()
          (udie 1 "usage: sed [-nErsuz] [-i[SUFFIX]] [-l N] [-e SCRIPT].. [-f FILE].. SCRIPT [FILE..]"))
       i? (peep t 105 0) s? (peep t 115 0) z? (peep t 122 0)
       _ (peep t 114 0 ? (pin t 69 1) 0)                 ; -r is -E, as GNU's
       sc (two? eps ? (ujoinc 10 eps) <rest)
       n? (peep t 110 0 || starts? sc "#n")               ; GNU's: a script opening #n is -n
       ll (uoptv t 108 @ v (string? v ? (uatoi v) 70))
       _ (charm? ll ? () (udie 1 "sed: invalid line length"))
       fs (ustray "sed" as (two? eps ? rest >rest) @ l (two? l ? l '("-")))
       pc (sparse sc (peep t 69 0))
       _ (two? pc ? () (udie 1 "sed: invalid script: \(sc)"))
       B {'bad 0 'miss 0}
       ; GNU's own sentence for an unreadable operand, and the one the gate pins
       (sed-miss f) (say err "sed: can't read \(f): No such file or directory", put err 10, pins B 'bad 1 'miss 1, 0)
       so (sed-out out (peep t 117 0))
       F {"/dev/stdout" (sed-out out 0) "/dev/stderr" (sed-out err 1)}
       (run fs o)
        (: rd (sed-rd sed-miss fs z?)
           (sed-run <>pc {'rd rd 'out o 'n? n? 'F F 'dl (z? ? 0 10) 'no 0 'last 0 'tm 1
                          'hs "" 'ht 1 'aq () 'sub 0 're () 'll ll}))
       ; -i: each file its own stream, edited and written back; one that will not open
       ; complains and the rest flow. the answer is held whole, since it overwrites its input;
       ; a suffix keeps the old file beside it first. -s is the same walk said on out
       (each1 a)
        (a @ (f . more)
           (: _ (pin B 'miss 0)
              j (i? ? (jug 0) out)
              r (run [f] (i? ? (sed-out j 0) so))
              _ (!i? || B 'miss ? 0
                 ((sfx ? (uread f @ [_ x] (uwrite (f + sfx) x) 0) 0),
                  (uwrite f (slurp j) ? 0
                   (say err "sed: couldn't open \(f)", put err 10))))
              (two? r ? r (each1 more)))
           ())
       r (i? || s? ? (each1 fs) (run fs so))
       (each (keys F) (f \ flush (F f 'p)), flush out, flush err,
        (? (B 'bad) 2 (two? r) <r 0))))
) ; module 'kore
