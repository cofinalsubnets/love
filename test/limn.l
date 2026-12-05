; --- limn, the cell painter: a grid of cells in, escapes out; 0-based in, 1-based on the wire
(borrow "src/apps/mitty/limn.l")
(borrow 'quay)

; sub? searches from i, at? is the exact-position twin
(: (at? h n i) (((i + #n) <= #h) && n = snip h i (i + #n))
   (sub? h n i) (? ((i + #n) < (#h + 1))
                   (at? h n i ? 1 (sub? h n (i + 1)))
                   0)
   (mkscr r c) (screen r c)
   (paint s r c row0 col0)                     ; limn one whole grid into a jug
    (jug 0 @ j (limn-rows j s r c row0 col0 0 -1 0, slurp j))

; --- the address: row then col
   _ (test
      ("\e[1;1H" = limn-go 0 0)
      ("\e[3;12H" = limn-go 2 11)
      ("\e[25;80H" = limn-go 24 79))

; --- a codepoint out as utf-8, cached; the blank is a space ---
   _ (test
      ("x" = limn-glyph 120)
      (" " = limn-glyph 0)
      (2 = #(limn-glyph 233))                        ; é
      (3 = #(limn-glyph 9474))                       ; │ the box glyph
      (4 = #(limn-glyph 128512))                     ; past the bmp: the cell holds it whole
      (limn-down = limn-glyph 9474)
      (limn-across = utf8 9472)
      (limn-glyph 201 = limn-glyph 201))              ; cached

; --- the pen: a face byte and two colour words; one sgr per change, from zero.
; a colour's top byte is its kind: 0 default, 1 index, 2 rgb
   _ (: (idx v) ((1 << 24) | v) (rgb v) ((2 << 24) | v)
        (test
           ("\e[0;39;49m" = limn-sgr (limn-pen 0 0 0))
           ("\e[0;38;5;1;48;5;4m" = limn-sgr (limn-pen 0 (idx 1) (idx 4)))
           ("\e[0;38;2;255;128;0;49m" = limn-sgr (limn-pen 0 (rgb 16744448) 0))
           ; faces: bold 1, under 2, reverse 4, dim 8, italic 16, strike 32, blink 64, hidden 128
           (sub? (limn-sgr (limn-pen (1 << 24) 0 0)) ";1" 0)
           (sub? (limn-sgr (limn-pen (2 << 24) 0 0)) ";4" 0)
           (sub? (limn-sgr (limn-pen (4 << 24) 0 0)) ";7" 0)
           (sub? (limn-sgr (limn-pen (16 << 24) 0 0)) ";3" 0)
           (sub? (limn-sgr (limn-pen (32 << 24) 0 0)) ";9" 0)))

; --- limned says a run as limn-sgr and limn-glyph would, and answers the cells done and the pen ---
   _ (: s (mkscr 1 8)
        _ (scribe s "\e[1;3;7;9;38;5;200;48;2;9;8;7mA\e[0;2;4;5;8mB\e[m\u{4e16}c")
        r (limned s 0 8 -1 0 0)
        (pen k) (limn-pen (glass s k 0) (glass s k 1) (glass s k 2))
        (test
           ((limn-sgr (pen 0) + "A" + limn-sgr (pen 1) + "B" + limn-sgr (pen 2) + limn-glyph 19990
             + "c   ") = <r)
           ([8 0 0 0] = >r)))

; --- truecolour and a non-cp437 codepoint come back out as they went in ---
   _ (: s (mkscr 1 4)
        _ (scribe s "\e[1;38;2;1;2;3m\u{4e16}")   ; bold, rgb 1 2 3, and 世
        f (paint s 1 4 0 0)
        (test
           (sub? f "\e[0;1;38;2;1;2;3;49m" 0)
           (sub? f "\u{4e16}" 0)))

; --- a wide char's tail says nothing: the outer terminal steps two for the lead ---
   _ (: s (mkscr 1 4)
        _ (scribe s "\u{4e16}a")
        f (paint s 1 4 0 0)
        (test (sub? f "\u{4e16}a " 0)))

; --- a picture's tile is one ▀, top half's mean colour over bottom's; a bare half is the bg ---
   _ (: s (mkscr 3 4)                               ; room for its two tile rows and the line under
        _ (scribe s "\ePq#0;2;100;0;0!8~-!8~-!8~\e\\")    ; solid red, 8x18: one tile and a sliver
        f (paint s 3 4 0 0)
        (test (sub? f "\e[0;38;2;255;0;0;48;2;255;0;0m\u{2580}" 0)))
   _ (: s (mkscr 2 4)                               ; two rows: the line under a picture
        _ (scribe s "\ePq#0;2;0;0;100!8~\e\\")             ; blue, one band: the top half only
        f (paint s 2 4 0 0)
        (test (sub? f "\e[0;38;2;0;0;255;49m\u{2580}" 0)))

; --- every row is addressed at its own origin, so a rectangle paints, not full lines ---
   _ (: s (mkscr 3 4)
        _ (scribe s "ab")
        f (paint s 3 4 5 9)
        (test
           (sub? f "\e[6;10H" 0)                      ; row 0 of the grid at (5,9)
           (sub? f "\e[7;10H" 0)                      ; row 1 at the same column
           (sub? f "\e[8;10H" 0)
           (sub? f "ab" 0)
           !(sub? f "\e[1;1H" 0)))                    ; never the home cell

; --- a blank cell is a space, so no stale glyph survives under a pane ---
   _ (: s (mkscr 1 4)
        _ (scribe s "z")
        f (paint s 1 4 0 0)
        (test (sub? f "z   " 0)))

; --- a tail of four or more plain blanks is erased where it starts; a reversed one is written ---
   _ (: s (mkscr 2 10)
        _ (scribe s "ab\r\n\e[7mcd    \e[m")
        r0 (<(limned s 0 10 -1 0 0))
        r1 (<(limned s 10 10 -1 0 0))
        (test ("\e[0;39;49mab\e[8X" = r0) (sub? r1 "cd    \e[27m\e[4X" 0)))

; --- limn-rows answers its last pen, and a run in one pen says its sgr once ---
   _ (: s (mkscr 1 6)
        _ (scribe s "aaaaaa")
        j (jug 0)
        p (limn-rows j s 1 6 0 0 0 -1 0)
        f (slurp j)
        (cnt t sb i n) (? (#t <= i) n
                          (at? t sb i) (cnt t sb (i + 1) (n + 1))
                          (cnt t sb (i + 1) n))
        (test
           (0 <= p)
           (1 = cnt f "\e[0;" 0 0)))                  ; and exactly one SGR was said

; --- the bars, straight off wharf-bars' list: (dir row col len) ---
   _ (: j (jug 0)
        _ (limn-bars j '((across 4 0 3) (down 0 7 2)))
        f (slurp j)
        (test
           (sub? f "\e[5;1H" 0)
           (sub? f (limn-across + limn-across + limn-across) 0)
           (sub? f "\e[1;8H" 0)                       ; the down bar, row by row
           (sub? f "\e[2;8H" 0)))

; --- a view looking back paints the history first, the grid below it ---
   _ (: s (mkscr 2 4)
        _ (scribe s "ab\r\ncd\r\nef")                 ; ab scrolls into the history
        home (paint s 2 4 0 0)
        _ (peer s 1)
        back (paint s 2 4 0 0)
        (test (sub? home "cd" 0) (sub? home "ef" 0) !(sub? home "ab" 0)
                (sub? back "ab" 0) (sub? back "cd" 0) !(sub? back "ef" 0)))

; --- a picture: ▀ blocks to a plain terminal, kitty's picture to one that takes them,
; sent once and placed each time
   _ (: s (mkscr 2 6)
        _ (scribe s ("\e_Ga=T,f=24,s=10,v=12,q=2;" + cats (map (_ \ "/wAA") (jot 120)) + "\e\\"))
        blocks (paint s 2 6 0 0)
        j (jug 0) l (limn-fresh j s 2 6 0 0 0 1 ()) bare (slurp j)
        j2 (jug 0) _ (limn-fresh j2 s 2 6 0 0 0 1 l) again (slurp j2)
        sent {}
        k (jug 0) _ (limn-pics k s 2 6 3 4 1 sent) one (slurp k)
        k2 (jug 0) _ (limn-pics k2 s 2 6 3 4 1 sent) two (slurp k2)
        (test (sub? blocks (utf8 9600) 0) !(sub? bare (utf8 9600) 0)
                (sub? bare "\e[0;39;49m      \r\n" 0) (again = "")   ; tiles: one pen, a space each
                (sub? one "\e_Ga=t,f=24,s=10,v=12,i=1048577,q=2,m=0;" 0)   ; pane 1, gen 1
                (sub? one "\e[4;5H\e_Ga=p,i=1048577,p=1,q=2,C=1,z=-1,x=0,y=0,w=10,h=12,c=2,r=1\e\\" 0)
                !(sub? two "a=t" 0) (sub? two "a=p,i=1048577" 0)))
   ; ..text over its top row's start: placed from its own left edge all the same
   _ (: s (mkscr 2 6)
        _ (scribe s ("\e_Ga=T,f=24,s=10,v=20,q=2;" + cats (map (_ \ "/wAA") (jot 200)) + "\e\\\e[Hx"))
        k (jug 0) _ (limn-pics k s 2 6 0 0 1 {}) one (slurp k)
        (test (sub? one "x=0,y=0,w=10,h=20,c=2,r=2" 0)))

; --- sixels: cube registers, six-pixel bands, runs as !n, unset pixels '?', scaled nearest ---
   _ (: (px r g b a) (cats [(string r) (string g) (string b) (string a)])
        red (px 255 0 0 255) blue (px 0 0 255 255) clear (px 0 0 0 0)
        six "\eP0;0;0q\"1;1;"
        (test ((six + "2;2#180;2;100;0;0BB$-\e\\") = limn-sixel (cats [red red red red]) 2 0 0 2 2 2 2)
                ((six + "4;4#180;2;100;0;0!4N$-\e\\") = limn-sixel (cats [red red red red]) 2 0 0 2 2 4 4)
                ((six + "2;1#180;2;100;0;0?@$-\e\\") = limn-sixel (cats [clear red]) 2 0 0 2 1 2 1)
                ((six + "1;2#5;2;0;0;100A$#180;2;100;0;0@$-\e\\") = limn-sixel (cats [red blue]) 1 0 0 1 2 1 2)
                ((six + "1;7#180;2;100;0;0~$-#180@$-\e\\") = limn-sixel (cats (map (_ \ red) (jot 7))) 1 0 0 1 7 1 7)
                ((six + "1;1#228;2;52;52;52@$-\e\\") = limn-sixel (px 128 128 128 255) 1 0 0 1 1 1 1)
                ((six + "1;1#216;2;0;0;0@$-\e\\") = limn-sixel (cats [red (px 0 0 0 255)]) 2 1 0 1 1 1 1)))

; --- ..in a pane: tiles stepped over, each part laid at its top-left tile, its cells erased ---
   _ (: s (mkscr 2 6)
        _ (scribe s ("\e_Ga=T,f=24,s=10,v=12,q=2;" + cats (map (_ \ "/wAA") (jot 120)) + "\e\\"))
        ps (limn-placed s 2 6)
        j (jug 0) _ (limn-rows j s 2 6 0 0 0 -1 2) stepped (slurp j)
        laid {} k (jug 0) _ (limn-sixes k s ps 3 4 (gaze s 6) (gaze s 7) {} laid) one (slurp k)
        laid2 {} k2 (jug 0) _ (limn-sixes k2 s ps 3 4 (gaze s 6) (gaze s 7) laid laid2) two (slurp k2)
        u (jug 0) _ (limn-unsix u ps 3 4) gone (slurp u)
        (test (1 = tally ps) ([0 0 0 0 10 12 2 1] = drop 2 <ps)
                (sub? stepped "\e[C\e[C" 0) !(sub? stepped (utf8 9600) 0)
                (sub? one "\e[4;5H\eP0;0;0q\"1;1;10;12#180;2;100;0;0" 0)
                (one = two) (1 = tally (keys laid2))
                (gone = "\e[4;5H\e[2X")))

; --- a widened vs16 or zwj sequence (?2027): two cells erased, the cursor stepped two ---
   _ (: s (mkscr 1 10)
        fam "\u{1f468}\u{200d}\u{1f469}\u{200d}\u{1f467}"
        _ (scribe s ("\e[?2027h\u{2764}\u{fe0f}x\u{4e16}" + fam + "y"))
        f (paint s 1 10 0 0)
        (test (sub? f "\e[2X\e7\u{2764}\u{fe0f}\e8\e[2Cx" 0)
                (sub? f "x\u{4e16}" 0)
                (sub? f ("\e[2X\e7" + fam + "\e8\e[2Cy") 0)))

; --- a selected cell wears the reverse face: said alone, the pen known; its end from zero ---
   _ (: s (mkscr 1 4)
        _ (scribe s "abcd")
        plain (paint s 1 4 0 0)
        _ (select s 1 2 0)
        chosen (paint s 1 4 0 0)
        (test !(sub? plain "7m" 0) (sub? chosen "a\e[7mbc\e[27md" 0)))

; --- a known pen changes by what changed: a colour alone, a face added alone ---
   _ (: s (mkscr 1 4)
        _ (scribe s "\e[31ma\e[32mb\e[1mc")
        f (paint s 1 4 0 0)
        (test (sub? f "\e[0;38;5;1;49ma\e[38;5;2mb\e[1mc" 0)))

; --- an rgb on xterm's palette is said by its index, the same colour shorter; one off it, or
; one of the sixteen a terminal theme moves, stays rgb ---
   _ (: s (mkscr 1 3)
        _ (scribe s "\e[38;2;208;208;208;48;2;18;18;18ma\e[38;2;1;2;3mb\e[38;2;128;0;0mc")
        (test ("\e[0;38;5;252;48;5;233ma\e[38;2;1;2;3mb\e[38;2;128;0;0mc" = <(limned s 0 3 -1 0 0))))

; --- a kept glass: the same grid again says nothing; rows moved by one scroll in a margin and
; say the row that came in, when the rows span the terminal; else only the cells that changed ---
   _ (: (run s last wide?) (jug 0 @ j (limn-fresh j s 4 6 0 0 wide? 0 last @ l [l (slurp j)]))
        (three wide?) (: s (mkscr 4 6)
                         _ (scribe s "a\r\nb\r\nc\r\nd")
                         r1 (run s () wide?)
                         r2 (run s <r1 wide?)
                         _ (scribe s "\e[H\e[2Jb\r\nc\r\nd\r\ne")
                         [<>r1 <>r2 <>(run s <r2 wide?)])
        w (three 1)
        n (three 0)
        (test ("\e[1H\e[0;39;49ma\e[K\r\nb\e[K\r\nc\e[K\r\nd\e[K" = <w) ("" = <>w)
              ("\e[1;4r\e[4H\eD\e[r\e[4He\e[K" = <>>w)
              ("" = <>n) ("\e[1Hb\r\nc\r\nd\r\ne" = <>>n)))

; --- a face that goes is said off, not the pen again: bold off keeps dim with 22;2 ---
   _ (: s (mkscr 1 4)
        _ (scribe s "\e[1;2;38;5;9ma\e[22;2mb\e[mc")
        (test ("\e[0;1;2;38;5;9;49ma\e[22;2mb\e[22;39mc " = <(limned s 0 4 -1 0 0))))

; --- rows said one under another: CR LF between them at column 0, the pen said once, the
; edge's tail EL ---
   _ (: s (mkscr 2 8)
        _ (scribe s "ab\r\ncd")
        f (jug 0 @ j (limn-fresh j s 2 8 0 0 1 0 () @ _ (slurp j)))
        g (jug 0 @ j (limn-fresh j s 2 8 0 3 0 0 () @ _ (slurp j)))
        (test ("\e[1H\e[0;39;49mab\e[K\r\ncd\e[K" = f)
                ("\e[1;4H\e[0;39;49mab\e[6X\e[2;4Hcd\e[6X" = g)))

; --- a blank shows no fg: it keeps the pen held, but under a face that shows on it ---
   _ (: (shown t) (limn-show {} 5 1 t)
        (test (sub? (shown "\e[31ma\e[32m \e[33m \e[34mb") "\e[0;38;5;1;49ma  \e[38;5;4mb " 0)
              (sub? (shown "\e[31ma\e[4;32m \e[24;33m b") "\e[0;38;5;1;49ma\e[4;38;5;2m \e[24m \e[38;5;3mb " 0)))

; --- a whole frame through a grid of its own: once laid, the same frame is the cursor alone ---
   _ (: box {}
        f1 (limn-show box 6 3 "\e[Hhi")
        f2 (limn-show box 6 3 "\e[Hhi")
        (test (sub? f1 "hi" 0) ("\e[?2026h\e[?25l\e[1;3H\e[?25h\e[?2026l" = f2)))

; --- an empty bar list paints nothing, and a zero-row pane paints nothing ---
   _ (jug 0 @ j (limn-bars j (), (test ("" = slurp j))))
   _ (mkscr 1 4 @ s (test ("" = paint s 0 4 0 0)))

; --- cell by cell: only the cells that changed, in the pen kept from the frame before; a short
; gap written through, a long one stepped (CUF), a blank tail to the edge erased (EL), a
; selection's cells reversed; a status row under the rows that scroll stays out of the margin ---
   _ (: (fr s last) (jug 0 @ j (limn-fresh j s 2 20 0 0 1 0 last @ l [l (slurp j)]))
        s (mkscr 2 20)
        _ (scribe s "hello world, again\r\nsecond line here")
        a (fr s ())
        b (: _ (scribe s "\e[1;2HE") (fr s <a))
        c (: _ (scribe s "\e[1;2Hex\e[1;5HO") (fr s <b))
        d (: _ (scribe s "\e[1;1HH\e[1;17HN") (fr s <c))
        e (: _ (scribe s "\e[2;1H\e[K") (fr s <d))
        f (: _ (select s 0 4 0) (fr s <e))
        (test ("\e[1;2HE" = <>b) ("\e[1;2HexlO" = <>c)
              ("\e[1HH\e[15CN" = <>d) ("\e[2H\e[K" = <>e)
              ("\e[1H\e[7mHexlO" = <>f)))

   _ (: (pg k) (cats (map (i \ "\e[\(i + 1);1H\e[Kline \(i + k)   x") ^7) + "\e[8;1H\e[K\e[7mstat \(k)\e[0m")
        s (mkscr 8 20)
        _ (scribe s (pg 0))
        a (jug 0 @ j (limn-fresh j s 8 20 0 0 1 0 () @ l (slurp j, l)))
        _ (scribe s (pg 1))
        (test ("\e[1;7r\e[7H\eD\e[r\e[7Hline 7   x\e[K\e[8;6H\e[7m1" = (jug 0 @ j (limn-fresh j s 8 20 0 0 1 0 a @ _ (slurp j))))))

; --- the glass kept is the grid: frames of random edits, painted into a second screen as the
; outer terminal, leave every cell looking as the grid's (a blank by its ground alone) ---
   _ (: r 8 c 16
        (look s i) (: g (glass s i 0) cp (g & 2097151)
                      (? ((cp = 0 || cp = 32) && (g & 8388608) = 0 && ((g >> 24) & 38) = 0) ['blank (glass s i 2)]
                         [(cp = 0 ? (g | 32) (g & 4292870143)) (glass s i 1) (glass s i 2)]))
        (bad s o) (filter (i \ look s i != look o i) ^(r * c))
        bits ["x" "yy" "\e[31m" "\e[1m" "\e[7m" "\e[m" "\e[44m" "\e[K" "\e[2K" " " "  " "\r\n" "\e[3;5H" "\e[8;1H\r\n"
              "\e[S" "\e[T" "\e[1;1H" "\u{4e16}" "\e[2@" "\e[3P" "\e[L" "\e[M" "abcdef" "\e[5X" "\e[2;12H"
              "\e[38;2;1;2;3m" "\e[4m" "\e[24m"]
        (run seed wide n)
         (: s (mkscr r c) o (mkscr r c)
            (go k g last) (? (n <= k) ()
               (: g2 ((g * 1103515245 + 12345) & 2147483647)
                  _ (scribe s (cats (map (i \ bits ((g2 >> (i * 3)) % #bits)) ^(1 + g2 % 4))))
                  l (jug 0 @ j (limn-fresh j s r c 0 0 wide 0 last @ l2 (scribe o (slurp j), l2)))
                  b (bad s o)
                  (two? b ? [seed k b] (go (k + 1) g2 l))))
            (go 0 seed ()))
        (test (() = filter two? (map (sd \ run sd 1 40) ^8)) (() = filter two? (map (sd \ run sd 0 40) ^8))))

   (test_fin ()))
