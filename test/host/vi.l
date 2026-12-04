; test/host/vi.l -- vi on a pier, over a real pty
; the engine's laws are test/law/vi.l; this drives panes: :vs, :sp, the prefix, :q
;   cat test/00-init.l test/host/00-host.l test/host/vi.l | out/love

(borrow 'posix)
; a scratch nest: the user's etc/vi.l and etc/hue.l stay out
(setenv "LOVE_NEST" (cwd 0 + "/out/.vi-nest-" + show (getpid 0)))

; what came, scribed as it comes: a diff may paint a word in pieces
(: sc (h-mkscr 24 80)
   (shown _) (string (map (i \ 2097151 & glass sc i 0 @ c (c = 0 ? 32 c)) ^(24 * 80)))
   (drink m) (:- (go "" @ a (scribe sc a, a))
                 (go acc) (? (cue? m) (: b (cask 4096) n (swig m b)
                                         (charm? n && 0 < n ? (go (acc + snip b 0 n)) acc))
                             (heed m 150) (go acc)
                             acc))
   (say! m s) (say m s, flush m, drink m)
   ; ..or until n shows, up to 30 s: a loaded box can paint long after the quiet
   (until! m s n) (: _ (say m s, flush m) t0 (clock 0)
                     (go acc) (acc + drink m @ a (has? a n || has? (shown 0) n || 30000 < clock t0 ? a (go a)))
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
   b1 (until! m "ihello\e" "hello") s1 (shown 0)
   b2 (until! m ":vs\r" "\e[2;41H")          ; 39 + bar + 40
   b3 (until! m "isecond\e" "second") s3 (shown 0)
   b4 (say! m "\x02h")                     ; C-b h
   b5 (until! m "Aagain\e" "again") s5 (shown 0)
   b6 (say! m ":sp\r")                     ; a third, under the first
   b7 (say! m ":q\r")
   ba (say! m "yy\x02l")                    ; the first line yanked, over to the second pane
   bb (until! m "p" "helloagain")           ; one register across panes
   bc (until! m "\x02]" "helloagain")       ; C-b ]: the pier's put
   b8 (say! m "\x02h:q!\r")                ; the first, dirty
   b9 (until! m ":q!\r" "\e[?1049l")        ; the last pane, and vi
   st (: (wf p) (gather p @ g2 (two? g2 ? g2 (rest 2, wf p))) (wf <md))
 (test (has? b0 "\e[?1049h")
       (has? s1 "hello")
       (has? b2 "\e[1;40H") (has? b2 "\e[2;41H")
       (has? s3 "second")
       (has? s5 "helloagain")               ; the append beside the line
       (after? bb "\e[2;41H" "helloagain")    ; pane 2, row 2: the put line
       (after? bc "\e[3;41H" "helloagain")    ; ..and row 3, the paste
       (has? b9 "\e[?1049l")
       (two? st)))

(test_fin ())
(puts "vi: ok -- a buffer is a pane, :vs and :sp open another, and :q shuts the one it is in\n")
