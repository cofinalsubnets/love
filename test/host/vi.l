; test/host/vi.l -- vi on a pier, over a real pty
; the engine's laws are test/law/vi.l; this drives panes: :vs, :sp, the prefix, :q
;   cat test/00-init.l test/host/vi.l | out/love

(borrow 'posix)
; a scratch nest: the user's etc/vi.l and etc/hue.l stay out
(setenv "LOVE_NEST" (cwd 0 + "/out/.vi-nest-" + show (getpid 0)))

(: (drink m) (:- (go "") (go acc) (? (cue? m) (: b (cask 4096) n (swig m b)
                                                  (charm? n && 0 < n ? (go (acc + snip b 0 n)) acc))
                                    (heed m 150) (go acc)
                                    acc))
   (say! m s) (say m s, flush m, drink m)
   ; ..or until n shows, up to 3 s: a loaded box can paint after the quiet
   (until! m s n) (: _ (say m s, flush m) t0 (clock 0)
                     (go acc) (acc + drink m @ a (has? a n || 3000 < clock t0 ? a (go a)))
                     (go ""))
   ; n within a row of at: the row's cells follow its address
   (after? h at n) (:- (go 0) (go i) (? (#h < i + #at) 0
                                        (at = snip h i (i + #at)) (has? (snip h i (min #h (i + 120))) n)
                                        (go (i + 1))))
   md (tether ["out/love" "vi"])
   _ (test (two? md))
   m >md
   _ (rest 1200)
   b0 (until! m "" "\e[?1049h")
   b1 (until! m "ihello\e" "hello")
   b2 (until! m ":vs\r" "\e[2;41H")          ; 39 + bar + 40
   b3 (until! m "isecond\e" "second")
   b4 (say! m "\x02h")                     ; C-b h
   b5 (until! m "Aagain\e" "again")
   b6 (say! m ":sp\r")                     ; a third, under the first
   b7 (say! m ":q\r")
   ba (say! m "yy\x02l")                    ; the first line yanked, over to the second pane
   bb (until! m "p" "helloagain")           ; one register across panes
   bc (until! m "\x02]" "helloagain")       ; C-b ]: the pier's put
   b8 (say! m "\x02h:q!\r")                ; the first, dirty
   b9 (until! m ":q!\r" "\e[?1049l")        ; the last pane, and vi
   st (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md))
 (test (has? b0 "\e[?1049h")
       (has? b1 "hello")
       (has? b2 "\e[1;40H") (has? b2 "\e[2;41H")
       (has? b3 "second")
       (has? b5 "again")                    ; only the cells that changed
       (after? bb "\e[2;41H" "helloagain")    ; pane 2, row 2: the put line
       (after? bc "\e[3;41H" "helloagain")    ; ..and row 3, the paste
       (has? b9 "\e[?1049l")
       (two? st)))

(test_fin ())
(puts "vi: ok -- a buffer is a pane, :vs and :sp open another, and :q shuts the one it is in\n")
