; src/apps/mitty/limn.l -- to limn is to paint: cb cells onto an outer terminal, as escapes.
; cb says what is in a grid, wharf.l where the rectangle is, limn its cells at an origin.
; it takes a grid and an origin, never a pane or a mitty; the bars come as wharf-bars' list.
; a row's tail of plain blanks is erased (ECH), the rest written: a caller whose panes and
; bars tile its wharf covers every cell every frame. a caller that leaves gaps owns them.
; test/limn.l is its gate.
(module '(limn limn-across limn-bars limn-down limn-glyph limn-glyphs limn-go limn-half limn-ink
          limn-cursor limn-frame limn-fresh limn-pen limn-stale limn-pics limn-placed limn-row limn-rows limn-run limn-sgr
          limn-show limn-sixel limn-sixes
          limn-spans limn-tile limn-unsix)
(borrow 'quay)                          ; the screen's cells and pictures, in C
(:
   ; --- the pen: face | fg << 8 | bg << 34, a colour word being 26 bits. limn-sgr says one
   ; from zero; limned says what changed from a pen it knows, faces off and on, when shorter ---
   (limn-pen g fg bg) (g >> 24 | fg << 8 | bg << 34)
   ; a colour word's SGR (base 38 fg, 48 bg): the terminal's default, an xterm-256 index, or rgb
   (limn-ink base k) (k & 16777215 @ v
                        ((k >> 24) @- (show (base + 1))
                         1 "\(base);5;\(v)"
                         2 "\(base);2;\(v >> 16);\(v >> 8 & 255);\(v & 255)"))
   (limn-sgr p) (p & 255 @ fa
                 ("\e[0" + (fa & 1 ? ";1" "") + (fa & 8 ? ";2" "") + (fa & 16 ? ";3" "")
                  + (fa & 2 ? ";4" "") + (fa & 64 ? ";5" "") + (fa & 4 ? ";7" "")
                  + (fa & 128 ? ";8" "") + (fa & 32 ? ";9" "")
                  + ";" + limn-ink 38 (p >> 8 & 67108863) + ";" + limn-ink 48 (p >> 34) + "m"))

   ; codepoints rendered to utf-8 once and cached; the blank is a space
   limn-glyphs {}
   (limn-glyph cp) (limn-glyphs cp @ g
                      (string? g ? g
                       ((cp = 0 ? " " (utf8 cp)) @ s
                          (pin limn-glyphs cp s, s))))

   (limn-go row col) "\e[\(row + 1);\(col + 1)H"
   limn-down (utf8 9474)                      ; │
   limn-across (utf8 9472)                    ; ─

   ; a picture's tile as one ▀: top half's mean colour over the bottom's, a bare half the cell's
   ; bg. its SGR is its own, so the pen after it is none (-1)
   (limn-half s k y0 y1 w)
    (: (px x y) (tilepx s k x y)
       (sum x y a) (? (y1 <= y) a (w <= x) (sum 0 (y + 1) a)
                      (px x y @ v (sum (x + 1) y (v >> 24 ? [(<a + (v >> 16 & 255)) (<>a + (v >> 8 & 255))
                                                           (<>>a + (v & 255)) (a 3 + 1)] a))))
       t (sum 0 y0 [0 0 0 0])
       n (t 3)
       (n < 1 ? () [(<t // n) (<>t // n) (<>>t // n)]))
   (limn-tile s k)
    (: w (gaze s 6) h (gaze s 7)
       top (limn-half s k 0 (h // 2) w)
       bot (limn-half s k (h // 2) h w)
       (rgb c) "\(<c);\(<>c);\(<>>c)"
       bg (limn-ink 48 (glass s k 2))
       ; ▀ a top over what is under it, ▄ a bottom alone, a space for a tile the picture left bare
       (? (two? top) ("\e[0;38;2;" + rgb top + ";" + (two? bot ? ("48;2;" + rgb bot) bg) + "m" + utf8 9600)
          (two? bot) ("\e[0;38;2;" + rgb bot + ";" + bg + "m" + utf8 9604)
          ("\e[0;" + bg + "m ")))

   ; ..or, where the terminal takes the pictures themselves (limn-pics), the cell's ground
   (limn-bare s k) ("\e[0;" + limn-ink 48 (glass s k 2) + "m ")

   ; paint row i from column q, threading the pen, through limned. a wide lead with more to it
   ; (VS16, ZWJ, a mark) is erased first and stepped past, since a terminal may draw it at any
   ; width. at a tile: a ▀ (pk 0), bare ground for kitty (1), or stepped over for sixel (2)
   (limn-row j s c i q p pk)
    (q < c ?
       (([b t f fg bg] \
         (say j b,
          (q + t < c ?
             ((i * c + q + t) @ k
                (say j (pk @- (limn-tile s k) 1 (limn-bare s k) 2 "\e[C"),
                 limn-row j s c i (q + t + 1) -1 pk))
             (f < 0 ? -1 (f | fg << 8 | bg << 34)))))
        (limned s (i * c + q) (c - q) (p < 0 ? -1 (p & 255)) (p < 0 ? 0 (p >> 8 & 67108863))
                (p < 0 ? 0 (p >> 34))))
       p)

   ; --- the glass kept: a grid's r x c rows at an origin, said only in the cells that differ from
   ; what its sheet says the glass shows (limnd). last is what the last call answered, () when the
   ; glass may hold anything; the cursor is taken as moved since, the pen as kept (limn-stale).
   ; wide? says the rows span the terminal: the rows that moved scroll in a margin of their own
   ; (rolled), and EL reaches the edge. answers the new last ----------
   (limn-fresh j s r c row0 col0 wide? pk last)
    (: at [row0 col0 r c pk]
       sh (two? last && <last = at ? <>last (sheet r c row0 col0 (wide? ? 1 0)))
       v (gaze s 8)
       ; a tile limnd stopped at is painted here, a ▀ (pk 0) or bare ground (1), then on past it
       (cells i q) (? (c <= q) 0
                      (limnd s sh ((i - v) * c + q) (c - q) i q pk @ [t n]
                         (say j t,
                          q + n < c ? ((i - v) * c + q + n @ k (say j (pk = 1 ? (limn-bare s k) (limn-tile s k)), cells i (q + n + 1))) 0)))
       (blur sh 1, say j (rolled s sh v), each ^r (i \ cells i 0),
        [at sh]))
   ; a kept glass whose pen something else has said since: its next frame says the pen whole
   (limn-stale last) (two? last ? (blur <>last 2) 0)
   ; the grid's cursor at its origin, r rows tall, shown when the grid asks and it is in view
   (limn-cursor s row0 col0 r)
    (: w (gaze s 0) c (gaze s 2) cr (w // c + gaze s 8)
       (limn-go (row0 + min cr (r - 1)) (col0 + w % c) + (1 & gaze s 3 && cr < r ? "\e[?25h" "")))
   ; --- a frame's panes, pictures and all, onto a glass g: 'rows 'cols the terminal, 'pics how
   ;     it shows pictures (0 none, 1 kitty, 2 sixel), 'opx a cell's pixels as it said them, and
   ;     what the glass shows: 'seen a pane's last by id ({} when it may hold anything), 'sent
   ;     the kitty pictures sent, 'six the sixels laid. 'sole: nothing else says pens
   ;     between frames. ps are [id s r c row0 col0 wide?]; (have id) a pane's grid, shown or
   ;     not, else 0. opens the frame's sync, the caller closes it ---
   (limn-frame j g ps have)
    (: pk (peep g 'pics 0) old (peep g 'six {}) now {}
       seen (peep g 'seen () @ t (tablet? t ? t (pin g 'seen {}, g 'seen)))
       ; a shown pane's sixel entry: [sig ps rr laid], sig what they hang on, rr the rows
       ; they may take, laid the sixels sent, by what they show
       (placed s r c row0 col0) (: rr (max 0 (min r (g 'rows - 1 - row0)))
                                   pl (limn-placed s rr c)
                                   [[row0 col0 (g 'rows) (g 'cols) pl] pl rr {}])
       (six id s r c row0 col0) (: n (now id) o (peep old id ()) rr (n 2) op (peep g 'opx ())
                                   (limn-rows j s rr c row0 col0 0 -1 2,
                                    limn-rows j s r c row0 col0 rr -1 0,
                                    two? o && <o = <n ? (pin now id [<n (n 1) rr (o 3)])
                                      ({} @ laid
                                         (limn-sixes j s (n 1) row0 col0 (two? op ? <op (gaze s 6)) (two? op ? <>op (gaze s 7))
                                                     (two? o ? (o 3) {}) laid,
                                          pin now id [<n (n 1) rr laid]))))
       (fresh id s r c row0 col0 w?) (: last (peep seen id ())
                                        (peep g 'sole 0 ? 0 (limn-stale last),
                                         pin seen id (limn-fresh j s r c row0 col0 w? pk last),
                                         pk = 1 ? (limn-pics j s r c row0 col0 id (g 'sent)) 0))
       (pk = 2 ? (map ([id s r c row0 col0 w?] \ pin now id (placed s r c row0 col0)) ps) 0,
        say j (pk = 1 ? "\e[?2026h\e[?25l\e_Ga=d,d=a,q=2\e\\" "\e[?2026h\e[?25l"),
        map (id \ (: o (old id) n (peep now id ()) sg <o
                     (two? n && <n = sg ? 0 (limn-unsix j (o 1) (sg 0) (sg 1)))))
            (keys old),
        map ([id s r c row0 col0 w?] \ (pk = 2 ? (six id s r c row0 col0) (fresh id s r c row0 col0 w?))) ps,
        pk = 2 ? (pin g 'six now) 0,
        pk = 1 ? (limn-free j g have) 0))
   ; kitty: a picture sent that no pane's grid keeps any more is freed
   (limn-free j g have)
    (: live {} seen {}
       (look ib) (peep seen ib 0 ? 0
                    (: _ (pin seen ib 1) s (have ib)
                       (map (sl \ (picture s sl 2 @ gn (charm? gn ? (pin live (ib * 1048576 + (gn & 1048575)) 1) 0)))
                            (jot 128))))
       (keep t id) (look (id // 1048576),
                    peep live id 0 ? (pin t id 1) (say j ("\e_Ga=d,d=I,i=" + show id + ",q=2\e\\"), t))
       (pin g 'sent (foldl keep {} (sort (keys (peep g 'sent {}))))))
   ; a whole terminal's frame through a grid of its own: box is its glass, keeping the grid; a
   ; new size a new grid. the text is scribed, then said as what changed
   (limn-show box w h t)
    (: s (peep box 'size () = [h w] ? (box 's)
            (screen h w @ s1 (pins box 's s1 'size [h w] 'seen {}, s1)))
       _ (scribe s t)
       j (jug 0)
       (pins box 'rows h 'cols w 'sole 1,
        limn-frame j box [[0 s h w 0 0 1]] (_ \ s),
        say j (limn-cursor s 0 0 h + "\e[?2026l"),
        slurp j))

   ; one pane, every grid row at its own origin. p is the pen, threaded across panes.
   ; a view v lines back shows history first: row i is grid row i - v
   (limn-rows j s r c row0 col0 i p pk)
    (i < r ?
       (say j (limn-go (row0 + i) col0),
        limn-rows j s r c row0 col0 (i + 1) (limn-row j s c (i - gaze s 8) 0 p pk) pk)
       p)

   ; --- the pictures to a kitty-graphics terminal: each sent once by an id of the pane's ib and
   ;     its gen (sent keeps which), rgb when it has no clear pixel, then placed over its tiles, clipped, under the text over
   ;     them. the caller clears old placements first (a=d) ---
   ; slot -> [row col tx ty last-row last-col]: its top-left visible tile and how far its tiles run
   (limn-spans s r c)
    (: t {} v (gaze s 8)
       (cell i q) (glass s ((i - v) * c + q) 0 @ g
                     ((g >> 23 & 1) = 1 ?
                        (: sl (g >> 16 & 127) e (peep t sl ())
                           (pin t sl (? !(two? e) [i q (g >> 8 & 255) (g & 255) i q]
                                        (q < e 1) [<e q (g >> 8 & 255) (e 3) (max (e 4) i) (e 5)]
                                        [<e (e 1) (e 2) (e 3) (max (e 4) i) (max (e 5) q)])))
                        0))
       (each ^r (i \ each ^c (cell i)),
        t))
   ; each picture's view: [slot gen row col x y pw ph nc nr] -- top-left tile, the part x y pw ph
   ; in its own pixels, over nc x nr cells
   (limn-placed s r c)
    (: cw (gaze s 6) ch (gaze s 7) t (limn-spans s r c)
       (one sl) (: e (t sl) w (picture s sl 5) h (picture s sl 6) iw (picture s sl 0) ih (picture s sl 1)
                   (? !(charm? w) ()
                      (: x (e 2 * cw) y (e 3 * ch)
                         nc (e 5 - e 1 + 1) nr (e 4 - <e + 1)
                         pw (min (nc * cw) (w - x)) ph (min (nr * ch) (h - y))
                         sx (x * iw // w) sy (y * ih // h)
                         (0 < pw && 0 < ph ? [sl (picture s sl 2) <e (e 1) sx sy ((x + pw) * iw // w - sx) ((y + ph) * ih // h - sy) nc nr] ()))))
       (filter two? (map one (sort (keys t)))))
   (limn-send j id w h f b)                         ; a=t in 4096-byte pieces, m=1 until the last
    (: n #b
       (go i) (i < n ?
                 (min n (i + 4096) @ e
                    (say j ((i = 0 ? "\e_Ga=t,f=\(f),s=\(w),v=\(h),i=\(id),q=2," "\e_G")
                            + "m=" + (e < n ? "1" "0") + ";" + snip b i e + "\e\\"),
                     go e))
                 0)
       (go 0))
   (limn-pics j s r c row0 col0 ib sent)
    (map ([sl g row col x y pw ph nc nr] \
          (ib * 1048576 + (g & 1048575) @ id
             (peep sent id 0 ? 0
                (picture s sl 7 @ b (limn-send j id (picture s sl 0) (picture s sl 1) (string? b ? 24 32) (string? b ? b (picture s sl 3))),
                 pin sent id 1),
              say j (limn-go (row0 + row) (col0 + col) + "\e_Ga=p,i=\(id),p=1,q=2,C=1,z=-1,x=\(x),y=\(y),w=\(pw),h=\(ph),c=\(nc),r=\(nr)\e\\"))))
         (limn-placed s r c))

   ; --- the pictures as sixels: they live in the text layer, so a tile is stepped over (pk 2), a
   ;     picture resent only when its shown part moves, and the caller erases the old cells
   ;     first (limn-unsix). the part shown is scaled to ow x oh a cell ---
   ; a colour's register: the 6x6x6 cube's 216, then 24 greys past them
   (limn-reg r g b) (: hi (max r (max g b)) lo (min r (min g b))
                       (hi - lo < 12 ? (216 + ((r + g + b) * 23 + 382) // 765)
                          ((r * 5 + 127) // 255 * 36 + ((g * 5 + 127) // 255 * 6 + (b * 5 + 127) // 255))))
   (limn-rgb n) (n < 216 ? "\(n // 36 * 20);\(n // 6 % 6 * 20);\(n % 6 * 20)"
                   ((n - 216) * 100 // 23 @ v "\(v);\(v);\(v)"))
   (limn-sixrun j ch n) (? (n < 1) 0 (n < 4) (say j (cats (map (_ \ ch) (jot n)))) (say j "!\(n)\(ch)"))
   ; one register's row of a band, off its [x bits] ascending: runs of one char, a gap '?'
   (limn-sixrow j l pos ch n)
    (two? l ?
       (: e <l x <e c (string (63 + <>e))
          (x = pos && c = ch ? (limn-sixrow j >l (pos + 1) ch (n + 1))
             (limn-sixrun j ch n, limn-sixrun j "?" (x - pos), limn-sixrow j >l (x + 1) c 1)))
       (limn-sixrun j ch n))
   ; the part x y pw ph of a picture w wide (b rgba) as a tw x th sixel, nearest pixel; an unset
   ; pixel is the ground
   (limn-sixel b w x y pw ph tw th)
    (: j (jug 0) def {}
       (reg tx ty) (((y + (ty * ph) // th) * w + (x + (tx * pw) // tw)) * 4 @ i
                     (b (i + 3) = 0 ? -1 (limn-reg (b i) (b (i + 1)) (b (i + 2)))))
       (col tx y0 k acc) (k = 6 || th <= y0 + k ? acc
                            (reg tx (y0 + k) @ n
                               (col tx y0 (k + 1) (n < 0 ? acc (pin acc n (peep acc n 0 | 1 << k))))))
       (band y0) ({} @ t
                    (map (tx \ (col tx y0 0 {} @ cs (map (n \ pin t n ([tx (cs n)] . peep t n ())) (keys cs))))
                         (jot tw),
                     map (n \ (say j (peep def n 0 ? "#\(n)" (pin def n 1, "#\(n);2;\(limn-rgb n)")),
                               limn-sixrow j (rev (t n)) 0 "" 0,
                               say j "$"))
                         (sort (keys t)),
                     say j "-"))
       (bands y0) (y0 < th ? (band y0, bands (y0 + 6)) 0)
       (say j "\eP0;0;0q\"1;1;\(tw);\(th)",
        bands 0,
        say j "\e\\",
        slurp j))
   ; a pane's placements ps as sixels; old holds those already laid, by what they show, new the used
   (limn-sixes j s ps row0 col0 ow oh old new)
    (: cw (gaze s 6) ch (gaze s 7)
       (map ([sl g row col x y pw ph nc nr] \
             (: tw (max 1 (pw * ow // cw)) th (max 1 (ph * oh // ch))
                key (show [g x y pw ph tw th])
                six (peep old key () @ o (string? o ? o (limn-sixel (picture s sl 4) (picture s sl 0) x y pw ph tw th)))
                (pin new key six,
                 say j (limn-go (row0 + row) (col0 + col) + six))))
            ps))
   ; the cells placements ps covered, erased: a sixel goes with the text under it
   (limn-unsix j ps row0 col0)
    (map ([sl g row col x y pw ph nc nr] \
          (map (i \ say j (limn-go (row0 + (row + i)) (col0 + col) + "\e[\(nc)X")) (jot nr)))
         ps)

   (limn-run j n s) (0 < n ? (say j s, limn-run j (n - 1) s) 0)

   ; the bars between panes, straight off wharf-bars: (dir row col n), 'across or 'down
   (limn-bars j bs)
    (map ([d row col n] \
          (d = 'across ? (say j (limn-go row col), limn-run j n limn-across)
             (each ^n (i \ (say j (limn-go (row + i) col), say j limn-down)))))
         bs))
) ; module limn
