; test/host/pier.l -- pier over real ptys: pty -> parser -> grid, replies home, panes,
; stages, faces, the bar, the server. interactive berthing stays a live probe.
; not in the corpus: the screen nifs are not in love0. run: cat test/00-init.l test/host/00-host.l test/host/pier.l | out/love

(borrow 'quay)
(borrow "src/apps/mitty/mooring.l")
(borrow "src/apps/mitty/pier.l")
(borrow "src/apps/mitty/wharf.l")
(borrow "src/apps/mitty/limn.l")
(borrow 'bytes)
; a scratch nest for the whole file: no shell a pane runs reads or writes the user's rc or history
(: pier-nest (cwd 0 + "/out/.pier-nest-" + show (getpid 0)))
(setenv "LOVE_NEST" pier-nest)

(: (chat s i) (2097151 & glass s i 0)             ; a cell's codepoint
   (rowtx s r) (gaze s 2 @ c
                (foldl (a \ i \ (a + (chat s (r * c + i) @ ch (0 = ch ? " " (utf8 ch)))))
                       "" (jot c))))

; a child's plain output lands on the grid, colours and all
(: md (tether ["sh" "-c" "printf 'hi\\033[31mred'; exit 3"])
 _ (test (two? md))
 s (h-mkscr 5 20)
 bx {s}
 _ (moor bx >md ())
 _ (test
    ("hired" = snip (rowtx s 0) 0 5)
    (0 = glass s 1 1)
    (1 << 24 | 1 = glass s 2 1))     ; the r: red, index 1
 st (waitfor <md)
 (test (two? st) (3 = <st),
  close >md))

; the pty's onlcr: a child's bare \n arrives as \r\n
(: md (tether ["sh" "-c" "printf 'a\\nb'"])
 s (h-mkscr 5 20)
 bx {s}
 (moor bx >md (),
  test (97 = chat s 0)
       (98 = chat s 20),               ; b at row 1 column 0, not under the a
  waitfor <md,
  close >md))

; a dsr answer rides home to the child in order, said back through cat -v.
; raw -echo: a cooked slave holds input until a newline, and echoes it onto the grid
(: md (tether ["sh" "-c" "stty raw -echo; printf '\\033[6n'; head -c 6 | cat -v"])
 s (h-mkscr 5 20)
 bx {s}
 (moor bx >md (),
  test ("^[[1;1R" = snip (rowtx s 0) 0 7),
  waitfor <md,
  close >md))

; a full-screen guest: clear, address, paint, leave
(: md (tether ["sh" "-c" "printf '\\033[2J\\033[3;5Hdeep\\033[7msea'"])
 s (h-mkscr 6 20)
 bx {s}
 (moor bx >md (),
  test ("    deepsea" = snip (rowtx s 2) 0 11)
       (4 = glass s (2 * 20 + 8) 0 >> 24), ; the s of sea: reverse video
  waitfor <md,
  close >md))

; utf-8 round trip through full pier on its own pty: ─ and é come back out the same
 ; the octal escapes ride through two love readers before sh: hence \\\\
(: md (tether ["out/love" "-l" "src/apps/mitty/pier.l"
           "-e" "(: _ (borrow 'pier) (pier [\"sh\" \"-c\" \"printf 'x\\\\342\\\\224\\\\200y\\\\303\\\\251z'; sleep 1\"]))"])
 outb (slurp >md)
 st (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md))
 (test (two? st)
       (has? outb "x\xe2\x94\x80y")       ; the ─ came back out as utf-8
       (has? outb "\xc3\xa9z"),
  close >md))

; many panes on one wharf: pier's entry needs a tty and blocks, so these drive its
; pieces directly. a pane is (box master pid)
(: (mkhb r c argv)
    (: p0 (hopen argv r c)
       panes {}
       _ (pin panes 1 p0)
       hb {}
       (pin hb 'plan 1, pin hb 'focus 1, pin hb 'next 2,
        pin hb 'rows r, pin hb 'cols c,
        pin hb 'panes panes, pin hb 'more (_ \ (hopen argv 1 1)),
        pin hb 'dirt {1}, pin hb 'jobs (), pin hb 'lay (),
        hrelay hb,
        hb))
   (scrof hb id) (peep (hbox (hpane hb id)) () 0)

 ; one pane is the whole wharf, its frame from the home cell
 hb (mkhb 10 20 ["sh" "-c" "printf hi"])
 _ (moor (hbox (hpane hb 1)) (hmas (hpane hb 1)) ())
 f (hframe hb)
 _ (test
    ('((1 0 0 10 20)) = hb 'lay)
    (20 = gaze (scrof hb 1) 2)
    (has? f "\e[1H")
    (has? f "hi"))
 _ (waitfor (hpid (hpane hb 1)))
 _ (close (hmas (hpane hb 1)))

 ; a split re-opens both screens: 21 columns are 10 + bar + 10
 hb2 (mkhb 10 21 ["sh" "-c" "sleep 30"])
 _ (hsplit hb2 'beside)
 ; both pids, before hshut drops the panes that hold them
 p1 (hpid (hpane hb2 1)) p2 (hpid (hpane hb2 2))
 lay (hb2 'lay)
 _ (test
    (2 = #lay)
    (10 = wharf-cols <lay) (10 = wharf-cols <>lay)
    (0 = wharf-col <lay)   (11 = wharf-col <>lay)
    (2 = hb2 'focus)
    (10 = gaze (scrof hb2 1) 2)         ; pane 1 was re-opened, not left at 21
    (10 = gaze (scrof hb2 2) 2)
    (10 = gaze (scrof hb2 1) 1))        ; the undivided axis is untouched

 ; the frame composites each pane at its origin, plus a bar
 f2 (hframe hb2)
 (test (has? f2 "\e[1H")
       (has? f2 "\e[1;11H")
       (has? f2 limn-down)
       ; not row 1: the cursor lands at 1;12 even if the painter ignored pane 2
       (has? f2 "\e[2;12H")                ; pane 2's second row, one past the bar
       (has? f2 "\e[10;12H")
       (has? f2 ("\e[1H\e[0;39;49m" + cats (map (_ \ "\e[10X\r\n") ^9) + "\e[10X")),   ; pane 1's rows, CR LF down the wharf's edge
  ; the bar stands: the next frame says it not again, a relay's forgotten glass once more
  test !(has? (hframe hb2) limn-down),
  hrelay hb2,
  test (has? (hframe hb2) limn-down),

  ; steering moves the focus and nothing else
  hsteer hb2 'left,
  test (1 = hb2 'focus),
  hsteer hb2 'up,
  test (1 = hb2 'focus),              ; the wall: a no-op
  hsteer hb2 'right,
  test (2 = hb2 'focus),

  ; shutting promotes the sibling over the bar they shared
  hshut hb2 2,
  test (1 = hb2 'plan)
       (1 = hb2 'focus)
       ('((1 0 0 10 21)) = hb2 'lay)
       (21 = gaze (scrof hb2 1) 2),
  hshut hb2 1,
  test (() = hb2 'plan)                    ; the empty wharf ends pier's swim
       (() = wharf-panes (hb2 'plan))
       (() = hb2 'focus),
  waitfor p1, waitfor p2,                 ; reap, or they outlive the file
  map (t \ (landed? t ? (catch t) (freeze t))) (hb2 'jobs)))

; a stage berths like a child: a key is a step and a repaint, a split re-shows it, the
; tick door paints on a yes, its last step shuts the pane
(: (scrof hb id) (peep (hbox (hpane hb id)) () 0)
   keys {} ticks {}
   sg (pier-stage (w \ h \ ("\e[H\e[2J" + show w + "x" + show h + " k" + show (peep keys () 0) + " t" + show (peep ticks () 0)))
                   (c \ (pin keys () c))
                   (_ \ (113 = peep keys () 0)))
   (mkhb r c sg argv)
    (: p0 (hopen-stage sg r c)
       panes {}
       _ (pin panes 1 p0)
       hb {}
       (pin hb 'plan 1, pin hb 'focus 1, pin hb 'next 2,
        pin hb 'rows r, pin hb 'cols c,
        pin hb 'panes panes, pin hb 'more (_ \ (hopen argv 1 1)),
        pin hb 'dirt {1}, pin hb 'jobs (), pin hb 'lay (),
        hrelay hb,
        hb))
   hb (mkhb 10 21 sg ["sh" "-c" "sleep 30"])
   (nfd _) #(readdir "/proc/self/fd")
   (landing t n) (landed? t || n < 1 ? (landed? t) (do (rest 10) (landing t (n - 1))))
   ; a stage whose leavings shut it again, as a pty's moor does when its master closes
   shuts {0}
   sg3 (pier-stage (w \ h \ "three") (_ \ 0) (_ \ 0))
   _ (pin sg3 'shut (_ \ (pin shuts () (1 + peep shuts () 0), 1 = peep shuts () 0 ? (hshut hb 3) 0)))
   _ (test
      !(hpty? (hpane hb 1))
      (has? (rowtx (scrof hb 1) 0) "21x10 k0 t0")
      (has? (hframe hb) "21x10"))
   _ (pin (hb 'dirt) () 0)
   _ (hfeed hb 97)
   _ (test
      (97 = peep keys () 0)
      (has? (rowtx (scrof hb 1) 0) "21x10 k97")
      (1 = peep (hb 'dirt) () 0))
   fd0 (nfd ())
   _ (hsplit hb 'beside)
   p2 (hpid (hpane hb 2))
   moor2 <(hb 'jobs)
   (test (2 = #(hb 'lay))
         (hpty? (hpane hb 2))
         (10 = gaze (scrof hb 1) 2)
         (has? (rowtx (scrof hb 1) 0) "10x10 k97"),
    hshut hb 2,
    waitfor p2,
    test (has? (rowtx (scrof hb 1) 0) "21x10 k97")
         (landing moor2 500)                      ; the moor ends on the close, and its shut finds nothing
         (fd0 = nfd ())                           ; the master closed, and nothing else
         (1 = hb 'plan),
    pin sg 'tick (_ \ (1 + peep ticks () 0 @ n (pin ticks () n, (0 = n % 2)))),
    pin (hb 'dirt) () 0,
    htick hb,
    test (1 = peep ticks () 0) (0 = peep (hb 'dirt) () 0) (has? (rowtx (scrof hb 1) 0) " t0"),
    htick hb,
    test (2 = peep ticks () 0) (1 = peep (hb 'dirt) () 0) (has? (rowtx (scrof hb 1) 0) " t2"),
    ; a second shut while the first is under way finds the pane gone
    pin hb 'more (_ \ hopen-stage sg3 1 1),
    hsplit hb 'beside,
    test (3 = hb 'focus) (2 = #(hb 'lay)),
    hshut hb 3,
    test (1 = peep shuts () 0) (1 = hb 'plan) (1 = hb 'focus) (() = hpane hb 3)
         (has? (rowtx (scrof hb 1) 0) "21x10 k97"),
    hfeed hb 113,
    test (() = hb 'plan)
         (() = hpane hb 1)
         (() = hb 'focus),
    map (t \ (landed? t ? (catch t) (freeze t))) (hb 'jobs)))

; the clip: copy mode is a vi buffer of the pane's screen, a yank the register, a paste
; typed at a child or handed to a stage's paste door
(: (mkhb r c p0 argv)
    (: panes {}
       _ (pin panes 1 p0)
       hb {}
       (pin hb 'plan 1, pin hb 'focus 1, pin hb 'next 2,
        pin hb 'rows r, pin hb 'cols c,
        pin hb 'panes panes, pin hb 'more (_ \ (hopen argv 1 1)),
        pin hb 'dirt {1}, pin hb 'jobs (), pin hb 'lay (), pin hb 'clip {},
        hrelay hb,
        hb))
   hb (mkhb 10 20 (hopen ["sh" "-c" "printf 'hi there\\nsecond'"] 10 20) ["sh" "-c" "sleep 30"])
   _ (moor (hbox (hpane hb 1)) (hmas (hpane hb 1)) ())
   _ (waitfor (hpid (hpane hb 1)))
   rows (hscreen-text (hpane hb 1))
   t0 (hclip-text hb)
   st (hcopy hb)                            ; C-b [
   _ (hfeed hb 121, hfeed hb 121)           ; yy
   clip (peep (hb 'clip) () ())
   t1 (hclip-text hb)
   _ (hfeed hb 106, hfeed hb 121, hfeed hb 119)         ; j yw
   t2 (hclip-text hb)
   _ (test
      ("hi there" = <rows) ("second" = <>rows) (10 = #rows)
      ("" = t0)
      (tablet? st) ("hi there" = <(st 'lines)) (2 = #(hb 'lay)) (2 = hb 'focus)
      ('lin = <clip) ("hi there\n" = t1)
      ("second" = t2))
   hb2 (mkhb 10 21 (hopen ["sh" "-c" "sleep 30"] 10 21) ["sh" "-c" "sleep 30"])
   _ (hmoor hb2 1)
   _ (pin (hb2 'clip) () ['chr "pasted"])
   _ (hpaste hb2)
   _ (rest 400)
   p2 (hpid (hpane hb2 1))
   rows2 (hscreen-text (hpane hb2 1))
   _ (hshut hb2 1)
   _ (waitfor p2)
   got {}
   sg (pier-stage (w \ h \ "\e[Hstage") (c \ 0) (_ \ 0))
   _ (pin sg 'paste (v \ (pin got () v)))
   hb3 (mkhb 10 20 (hopen-stage sg 10 20) ["sh" "-c" "sleep 30"])
   (pin (hb3 'clip) () ['lin ["a" "b"]],
    hpaste hb3,
    test (has? <rows2 "pasted")
         ('lin = <(got ())) (["a" "b"] = <>(got ())),
    map (t \ (landed? t ? (catch t) (freeze t))) (hb2 'jobs)))

; osc 52 from a pane: a frame takes its text into the clip; a body past 64K leaves it be
(: (oschb sh) (: panes {} hb {}
                 (pin panes 1 (hopen ["sh" "-c" sh] 10 20),
                  pins hb 'plan 1 'focus 1 'next 2 'rows 10 'cols 20 'panes panes
                     'dirt {1} 'jobs () 'lay () 'clip {},
                  hrelay hb, hb))
   (osclip sh) (: hb (oschb sh) p (hpane hb 1)
                  (moor (hbox p) (hmas p) (),
                   waitfor (hpid p),
                   hframe hb,
                   hclip-text hb))
   (test ("hi there" = osclip "printf '\\033]52;c;aGkgdGhlcmU=\\a'")
         ("" = osclip "printf '\\033]52;c;'; head -c 70000 /dev/zero | tr '\\0' A; printf '\\a'")
         ("" = osclip "printf '\\033]52;c;?\\a'")))

; a stage over a real pty: frame out through the painter, keys in through edkey, q ends it
(: md (tether ["out/love" "-l" "src/apps/mitty/pier.l"
             "-e" "(: _ (borrow 'pier) b {} (pier (pier-stage (\\ w h (\"\\e[Hstage \" + show w)) (\\ c (pin b () c)) (\\ _ (= 113 (peep b () 0))))))"])
 _ (test (two? md))
 m >md
 _ (rest 1200)
 _ (put m 113, flush m)
 outb (slurp m)
 (test (has? outb "stage 80")
       (has? outb "\e[?1049l"),
  (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md)),
  close m))

; C-b v over a real pty: the prefix lives in the key pump. a fresh pty reports 0x0, so
; pier falls back to 24x80: 39 + bar + 40
(: md (tether ["out/love" "-l" "src/apps/mitty/pier.l"
             "-e" "(: _ (borrow 'pier) (pier [\"sh\" \"-c\" \"sleep 5\"]))"])
 _ (test (two? md))
 m >md
 _ (rest 1200)
 _ (put m 2, put m 118, flush m)           ; C-b v: split beside
 outb (slurp m)
 (test (has? outb "\e[1;40H")              ; the bar's column, 39 zero-based
       (has? outb limn-down)                   ; drawn with the box glyph
       (has? outb "\e[2;41H"),          ; the new pane's second row, past the bar
  (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md)),
  close m))

; the outer terminal: shift+PgUp brings back scrolled TOPMARK; the child's mouse and
; paste wishes pass out, a click and paste pass in. the script rides BK, past three quotings
(: _ (setenv "BK" ("printf 'TOPMARK" + cats (map (_ \ "\\n") (jot 30)) + "'; stty raw -echo; "
                 + "printf '\\033[?1000h\\033[?1006h\\033[?2004h'; r=$(dd bs=1 count=33 2>/dev/null); "
                 + "printf '%s' \"$r\" | cat -v; sleep 1"))
 md (tether ["out/love" "-l" "src/apps/mitty/pier.l"
             "-e" "(: _ (borrow 'pier) (pier [\"sh\" \"-c\" \"eval \\\"$BK\\\"\"]))"])
 _ (test (two? md))
 m >md
 ; read until pier asks the outer terminal for the mouse, then send
 (upto acc) (? (has? acc "\e[?1000h") acc
               (see m @ c (c < 0 ? acc
                             (: bf (cask 8192) n (swig m bf)
                                (upto (acc + string c + (charm? n && 0 < n ? (snip bf 0 n) "")))))))
 pre (upto "")
 _ (say m "\e[5;2~") _ (flush m)                  ; shift+PgUp
 _ (rest 400)
 _ (say m "\e[<0;3;2M\e[<0;3;2m\e[200~p\nq\e[201~") _ (flush m)   ; a click at row 2 col 3, a paste
 outb (pre + slurp m)
 (test (has? outb "TOPMARK")
       (has? outb "\e[?1000h")
       (has? outb "^[[<0;3;2M^[[<0;3;2m^[[200~p^Mq^[[201~"),
  (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md)),
  close m))

; pictures: answered as kitty, a child's sixel goes out as a=t and a=p, freed once swept
(: (count h n i k) (i + #n < #h + 1 ? (count h n (i + 1) (n = snip h i (i + #n) ? (k + 1) k)) k)
 _ (setenv "BK" ("sleep 1; printf '\\033P0;1;0q#0;2;100;0;0#0!10~-#0!10~\\033\\\\'; sleep 1; "
                 + "printf '\\033[5;1Hzz'; sleep 1; printf '\\033[2J\\033[H\\033P0;1;0q#0;2;0;100;0#0!7~\\033\\\\'; sleep 2"))
 md (tether ["out/love" "-l" "src/apps/mitty/pier.l"
             "-e" "(: _ (borrow 'pier) (pier [\"sh\" \"-c\" \"eval \\\"$BK\\\"\"]))"])
 _ (test (two? md))
 m >md
 _ (rest 500)
 _ (say m "\e_Gi=31;OK\e\\") _ (flush m)             ; yes, kitty
 outb (slurp m)
 (test (has? outb "\e_Gi=31,s=1,v=1,a=q")
       (1 = count outb "\e_Ga=t,f=24,s=10,v=12," 0 0)
       (has? outb "\e_Ga=p,i=")
       (has? outb "\e_Ga=t,f=24,s=7,v=6,")
       (has? outb "\e_Ga=d,d=I,i=")
       (has? outb "\e_Ga=d,d=A"),
  (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md)),
  close m))

; and as sixels where DA says 4: laid once, not again when the child writes elsewhere
(: (count h n i k) (i + #n < #h + 1 ? (count h n (i + 1) (n = snip h i (i + #n) ? (k + 1) k)) k)
 _ (setenv "BS" "sleep 1; printf '\\033P0;1;0q#0;2;100;0;0#0!10~-#0!10~\\033\\\\'; sleep 1; printf '\\033[5;1Hzz'; sleep 1")
 md (tether ["out/love" "-l" "src/apps/mitty/pier.l"
             "-e" "(: _ (borrow 'pier) (pier [\"sh\" \"-c\" \"eval \\\"$BS\\\"\"]))"])
 _ (test (two? md))
 m >md
 _ (rest 500)
 _ (say m "\e[6;24;12t\e[?62;4;22c") _ (flush m)       ; no kitty: a cell 12x24, and sixels
 outb (slurp m)
 (test (has? outb "\e[16t\e[c")
       (1 = count outb "\eP0;0;0q\"1;1;" 0 0)
       (has? outb "#180;2;100;0;0")
       (has? outb "zz")
       !(has? outb "\e_Ga="),
  (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md)),
  close m))

; faces: each its own plan over one table of panes; an emptied face hands over the glass
(: (dsg tag) (pier-stage (\ w h tag) (\ c 0) (\ _ 0))
   n {0}
   hb (pier-up 10 20)
   _ (pin hb 'more (_ \ (pin n () (peep n () 0 + 1), hopen-stage (dsg ("pane" + show (peep n () 0))) 1 1)))
   _ (hberth hb 'stack 50 (hb 'more ()))
   _ (hsplit hb 'beside)
   _ (test (0 = hb 'face) ([1 2] = wharf-panes (hb 'plan)) (2 = hb 'focus))
   _ (hfresh hb)
   _ (test (1 = hb 'face) ([3] = wharf-panes (hb 'plan)) ([0] = hfaces hb))
   _ (hgo hb 5)
   _ (test (5 = hb 'face) ([0 1] = hfaces hb) ([4] = wharf-panes (hb 'plan)))
   _ (hcycle hb 1)                                  ; past the last, round to face 0
   _ (test (0 = hb 'face) (2 = hb 'focus) ([1 5] = hfaces hb) (2 = #(hb 'lay)))
   _ (hshut hb 3)                                   ; face 1's only pane
   _ (test ([5] = hfaces hb) ([1 2] = wharf-panes (hb 'plan)))
   _ (hshut hb 1)
   _ (hshut hb 2)                                   ; face 0 emptied: face 5 takes the glass
   (test (5 = hb 'face) (() = hfaces hb) ([4] = wharf-panes (hb 'plan)) (4 = hb 'focus)))

; the clip goes out through osc 52 once when it changes, and pier is a verb
(: hb (pier-up 4 10)
   _ (hberth hb 'stack 50 (hopen-stage (pier-stage (\ w h "x") (\ c 0) (\ _ 0)) 1 1))
   _ (test (["" "Zg==" "Zm8=" "Zm9v" "YQpi/w=="] = map (s \ b64e s 1) ["" "f" "fo" "foo" "a\nb\xff"])
           !(has? (hframe hb) "\e]52"))
   _ (pin (hb 'clip) () ['chr "hi"])
   (test (has? (hframe hb) "\e]52;c;aGk=\a")
         !(has? (hframe hb) "\e]52")
         !(() = peep (cite 'verbs 'tab) 'pier ())))

; the bar: the bottom row, the shown face lit; a click on a label shows that face; names off argv
(: hb (pier-up 10 40)
   _ (pins hb 'bar 1 'barx (_ \ "XTRA"))
   _ (pin hb 'more (_ \ hopen-stage (pier-stage (\ w h "s") (\ c 0) (\ _ 0)) 1 1))
   _ (hberth hb 'stack 50 (hopen-stage (pin (pier-stage (\ w h "s") (\ c 0) (\ _ 0)) 'name "TOPPANE") 1 1))
   _ (hfresh hb)
   _ (hfresh hb)                                     ; faces 0 1 2, 2 shown
   _ (hbartick hb)
   l (hbarline hb)
   f (hframe hb)
   b (<(filter (x \ wharf-id x = hb 'focus) (hb 'lay)))
   _ (hmouse hb 0 2 10 0)                            ; a press on " 0 ", columns 0-2
   (test (9 = hlr hb) (9 = wharf-rows b)
         (has? l " 0  1 ") (has? l "\e[1;7m 2 ")
         (has? l "stage") (has? l "XTRA")
         (has? f "\e[10;1H")
         (0 = hbarface hb 0) (1 = hbarface hb 4) (() = hbarface hb 30)
         (0 = hb 'face) (has? (hbarline hb) "TOPPANE")
         ("lush" = hname-of ["/x/out/love" "lush"]) ("vi" = hname-of ["/usr/bin/vi" "f"]) ("love" = hname-of ["love"])))

; the picker narrows as typed; enter becomes what its item opens; no pane, or esc, closes it
(: (stg nm) (pin (pier-stage (\ w h nm) (\ c 0) (\ _ 0)) 'name nm)
   hb (pier-up 12 40)
   _ (hberth hb 'stack 50 (hopen-stage (stg "base") 1 1))
   went {0}
   items [["alpha" (_ \ hopen-stage (stg "ALPHA") 1 1)]
          ["beta" (_ \ hopen-stage (stg "BETA") 1 1)]
          ["gone" (_ \ (pin went () 1, ()))]]
   _ (hberth hb 'beside 50 (hpicker hb "open" items))         ; 2, with the keyboard
   f0 (hscreen-text (hpane hb 2))
   _ (map (hfeed hb) [101 116])                              ; "et": beta alone
   f1 (hscreen-text (hpane hb 2))
   _ (hfeed hb 13)
   n2 (hname (hpane hb 2))
   fc (hb 'focus)
   _ (hberth hb 'beside 50 (hpicker hb "open" items))         ; 3
   _ (map (hfeed hb) [-9 -9 10])                              ; down twice: gone
   p3 (hpane hb 3)
   _ (hberth hb 'beside 50 (hpicker hb "open" items))         ; 4
   _ (hfeed hb 27)
   (j ls) (foldl (a \ l \ a + l + "\n") "" ls)
   (test (hsub? (j f0) "alpha") (hsub? (j f0) "gone")
         !(hsub? (j f1) "alpha") (hsub? (j f1) "beta")
         ("BETA" = n2) (2 = fc)
         (1 = peep went () 0) (() = p3)
         (() = hpane hb 4)
         ([1 2] = sort (wharf-panes (hb 'plan)))))

; a bar dragged by the mouse; with 'mouse on, drags are asked for even of a pane that wants none
(: (stg nm) (pier-stage (\ w h nm) (\ c 0) (\ _ 0))
   hb (pier-up 10 40)
   _ (pin hb 'mouse 1)
   _ (hberth hb 'stack 50 (hopen-stage (stg "a") 1 1))
   _ (hberth hb 'beside 50 (hopen-stage (stg "b") 1 1))
   b0 (wharf-bars (hb 'plan) 10 40)
   _ (hmouse hb 0 20 3 0)                                     ; press on the bar, col 19
   g (hb 'drag)
   _ (hmouse hb 32 11 3 0)                                    ; drag to col 10
   _ (hmouse hb 0 11 3 1)                                     ; let go
   b1 (wharf-bars (hb 'plan) 10 40)
   _ (hmouse hb 32 30 3 0)                                    ; motion, nothing held
   (test ('((down 0 19 10)) = b0)
         ([2 19 'down] = g)
         ('((down 0 10 10)) = b1)
         ('((down 0 10 10)) = wharf-bars (hb 'plan) 10 40)
         (() = hb 'drag)
         (10 = wharf-cols <(hb 'lay))
         ("\e[?1002h" = hmice hb 0)))

; the shell's bar text: the hive's live cards only, and a queue's rows and head
(: d ("out/.pier-bar-" + show (getpid 0))
   _ (hark ["sh" "-c" ("rm -rf " + d + "; mkdir -p " + d + "/hive/live " + d + "/hive/dead; "
                       + "printf 'pid " + show (getpid 0) + "\\nstate idle\\n' > " + d + "/hive/live/card; "
                       + "printf 'pid 999999\\n' > " + d + "/hive/dead/card; "
                       + "git init -q " + d + "/repo; cd " + d + "/repo; "
                       + "h=$(printf '# header\\nleader x\\n7 alice feat - - waiting  # n\\n8 bob b2 - - waiting\\n' | git hash-object -w --stdin); "
                       + "git update-ref refs/queue/main $h")])
   _ (setenv "LOVE_RUN" d)
   _ (setenv "GIT_DIR" (d + "/repo/.git"))
   hv (pier-hive 0)
   qs (pier-queues 0)
   bx (pier-barx 0)
   x1 (bx ())
   _ (setenv "LOVE_RUN" (d + "/none"))
   x2 (bx ())                                                ; within ten seconds: as it was
   _ (setenv "LOVE_RUN" ())
   _ (setenv "GIT_DIR" "")
   _ (hark ["rm" "-rf" d])
   (test (1 = hv)
         (["main 2 rows, alice waiting"] = qs)
         ("hive 1 · main 2 rows, alice waiting" = x1)
         (x1 = x2)))

; a pane never attaches to the pier it is in (PIER names it): refused, nothing started
(: d ("out/.pier-in-" + show (getpid 0))
   _ (setenv "LOVE_RUN" d)
   _ (setenv "PIER" (pier-sock "zz"))
   r (pier-main ["new" "-s" "zz"])
   _ (setenv "PIER" "") _ (setenv "LOVE_RUN" ())
   (test (1 = r) !(two? (stat (d + "/pier/zz.sock")))))

; tmux's keys after the prefix: % and " split, arrows steer, o goes round, the prefix itself is literal
(: pi (pipe 0) kr (fdopen <pi) kw (fdopen >pi)
   hb (pier-up 10 40)
   (stg _) (hopen-stage (pier-stage (\ w h "s") (\ c 0) (\ _ 0)) 1 1)
   _ (pins hb 'in kr 'more stg)
   _ (hberth hb 'stack 50 (stg 0))
   (key s) (say kw s, flush kw, hkey hb)
   a (hb 'focus)
   _ (key "%")
   b (hb 'focus)
   beside (hb 'plan 0)
   _ (key "\e[D")
   left (hb 'focus)
   _ (key "\e[C")
   right (hb 'focus)
   _ (key "\"")
   c (hb 'focus)
   _ (key "o") round (hb 'focus)
   _ (setenv "PIER_PREFIX" "C-a") ha (pier-up 2 20) _ (setenv "PIER_PREFIX" "")
   (close kw, close kr,
    test (a != b) ('beside = beside)
         (a = left) (b = right)
         (c != b) (3 = #(wharf-panes (hb 'plan)))
         (a = round)                                 ; past the last, to the first
         (2 = hb 'prefix) (1 = ha 'prefix)))

; tmux's commands on a server: new -d, ls, a duplicate refused, split-window and select-pane from
; outside, ls leaving the attached client be, attach to none refused, kill-session ending it
(: d ("out/.pier-cmd-" + show (getpid 0))
   _ (hark ["rm" "-rf" d])
   _ (setenv "LOVE_RUN" d) _ (setenv "PIER" "")
   (p as) (hark ("out/love" . "pier" . as))
   (rd s ms) (: (go acc t) (? (t <= 0) acc
                               (cue? s) (see s @ b (b < 0 ? acc (go (acc + string b) t)))
                               (rest 50, go acc (t - 50)))
                (go "" ms))
   r0 (p ["new" "-d" "-s" "c"])
   ls0 (p ["ls"])
   dup (p ["new" "-d" "-s" "c"])
   none (p ["attach" "-t" "nosuch"])
   s (connect ['unix (d + "/pier/c.sock")])
   _ (say s (pier-size 12 60), flush s)
   _ (rd s 800)
   sp (p ["split-window" "-h" "-t" "c" "sh" "-c" "echo SPL''IT; read x; echo GOT$x; sleep 20"])
   o1 (rd s 800)
   _ (say s "zz\r", flush s)
   o2 (rd s 800)
   sel (p ["select-pane" "-L" "-t" "c"])
   _ (rest 100)
   _ (p ["ls"])                                      ; asks, and the glass stays
   _ (say s "echo FIR''ST\r", flush s)
   o3 (rd s 800)
   bad (p ["select-pane" "-t" "c"])
   kl (p ["kill-session" "-t" "c"])
   o4 (rd s 1500)
   _ (rest 300)
   gone !(two? (stat (d + "/pier/c.sock")))
   _ (close s) _ (setenv "LOVE_RUN" ()) _ (hark ["rm" "-rf" d])
   (test (0 = <r0) (has? >ls0 "c")
         (0 != <dup) (0 != <none)
         (0 = <sp) (has? o1 "SPLIT")
         (has? o2 "GOTzz")
         (0 = <sel) (has? o3 "FIRST")
         (0 != <bad)
         (0 = <kl) (has? o4 "\e[?1049l")
         gone))

; the server outlives its clients; the next client sees the screen; the last exit ends it
(: d ("out/.pier-srv-" + show (getpid 0))
   _ (hark ["rm" "-rf" d])
   _ (setenv "LOVE_RUN" d)
   path (d + "/pier/s.sock")
   md (tether ["out/love" "pier" "--serve" "s"])
   (rd s ms) (: (go acc t) (? (t <= 0) acc
                               (cue? s) (see s @ b (b < 0 ? acc (go (acc + string b) t)))
                               (: _ (rest 50) (go acc (t - 50))))
                (go "" ms))
   (up n) (? (n = 0) () (: s (connect ['unix path]) (hot? s ? s (: _ (rest 50) (up (n - 1))))))
   s1 (up 60)
   _ (say s1 (pier-size 12 50), flush s1)
   o1 (rd s1 1500)
   _ (say s1 "echo HAR''BOUR\r", flush s1)
   o1b (rd s1 1500)
   _ (close s1)
   _ (rest 300)
   s2 (up 20)
   _ (say s2 (pier-size 12 50), flush s2)
   o2 (rd s2 1500)
   _ (say s2 "exit\r", flush s2)
   o3 (rd s2 4000)
   _ (rest 300)
   gone !(two? (stat path))
   _ (setenv "LOVE_RUN" ())
   _ (hark ["rm" "-rf" d])
   (test (hot? s1) (has? o1 "\e[?1049h")
         (has? o1b "HARBOUR")
         (hot? s2) (has? o2 "HARBOUR")                     ; the screen kept
         (has? o3 "\e[?1049l")                             ; given back as it was
         gone,
    (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 20, wf p))) (wf <md)),
    close >md))

; a frame says only the rows that changed; a pane the full width whose rows moved scrolls them,
; then says the row that came in
(: tx {"ant\r\nbee\r\ncat\r\ndog"}
   sg (pier-stage (\ w h ("\e[H\e[2J" + tx ())) (\ c 0) (\ _ 0))
   hb (pier-up 4 10)
   _ (hberth hb 'stack 50 (hopen-stage sg 4 10))
   f1 (hframe hb)
   f2 (hframe hb)
   _ (pin tx () "bee\r\ncat\r\ndog\r\neel")
   _ (hshow (hpane hb 1))
   f3 (hframe hb)
   _ (pin tx () "ant\r\nbee\r\ncat\r\ndog")
   _ (hshow (hpane hb 1))
   f4 (hframe hb)
   _ (hrelay hb)
   f5 (hframe hb)
   (test (has? f1 "ant") (has? f1 "dog")
         !(has? f2 "ant") !(has? f2 "\e[1H")
         (has? f3 "\e[1;4r\e[4H\eD\e[r") (has? f3 "eel") !(has? f3 "bee") !(has? f3 "dog")
         (has? f4 "\e[1;4r\e[1H\eM\e[r") (has? f4 "ant") !(has? f4 "cat")
         (has? f5 "ant") (has? f5 "dog")))       ; a relay forgets the glass

(hark ["rm" "-rf" pier-nest])
(test_fin ())
(puts "pier: ok")
