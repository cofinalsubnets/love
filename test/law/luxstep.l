; test/law/luxstep.l -- lux's step and scene (src/apps/lux/step.l) without a display: each event's
; answer, then the rules every state keeps, fuzzed over whole runs of events
(borrow 'lux)
(: r1 '(0 0 1000 800) r2 '(1000 0 1000 800) dlg '(300 200 200 150)
   cf [3 (minimize (smart-borders (toggle-full (mirror (choice [(resizable-tall 1 0.02 0.5) (dwindle 1.618)])))))]
   s0 <(wm-step cf (wm-new (sheaf '(1 2 3)) '(0 0 2000 800)) ['screens [r1 r2] ()])
   (go st evs) (foldl (st \ ev \ <(wm-step cf st ev)) st evs)
   (acts st ev) <>(wm-step cf st ev)
   (sc st) (wm-scene cf st)
   (foc st) (sc-focus (sc st))
   (at st w) (sc-rect (sc st) w)
   (shown? st w) (any (= w) (sc-shown (sc st)))
   (mapw w) ['map w 'tile () () () ()]
   (key a) ['act a]
   s3 (go s0 [(mapw 10) (mapw 20) (mapw 30)])
   d (go s3 [['map 40 dlg 30 () () ()]])                                         ; a dialog of 30's
   (test
      (sc-shown (sc s3) = '(30 20 10)) (foc s3 = 30) (at s3 30 = '(0 0 494 794))
      (sc-floats (sc d) = [(40 . dlg + '(3))]) (foc d = 40) (at d 30 = at s3 30)
      (acts s3 ['close 20] = '((close 20))) !(acts s3 ['close 99]) (acts s3 (key '(kill)) = '((close 30)))
      ; minimize: gone from the scene, the focus on the next; activate, or its own map, brings it back
      (go d [['minimize 40]] @ m (!(shown? m 40) && foc m = 30 && sc-mins (sc m) = '(40)
                                  && sc (go m [['activate 40 2]]) = sc d && sc (go m [(mapw 40)]) = sc d))
      (sc (go s3 [['minimize 30] ['minimize 30] ['activate 30 2]]) = sc s3)
      (go s3 [['minimize 30] ['minimize 20] ['minimize 10]] @ m (!(foc m) && !(sc-shown (sc m))
                                                               && foc (go m [['activate 20 0]]) = 20))
      (foc (go s3 [['minimize 20] ['gone 30]]) = 10)                              ; past a minimized neighbour
      (foc (go s3 [['minimize 20] (key '(focus-dn))]) = 10)
      (foc (go s3 [['minimize 20] (key '(next-match 1))]) = 10)
      (shown? (go s3 [['minimize 30] ['gone 30] (mapw 30)]) 30)                   ; not born minimized
      (go s3 [['minimize 30] ['send 30 3] ['send 30 1]] @ m (shown? m 30))
      ; fullscreen and maximize, a float and a tile
      (go d [['state 40 1 'full]] @ m (at m 40 = r1 && (<(sc-floats (sc m)) 5) = 0 && sc-marks (sc m) = '((40 full))
                                        && sc (go m [['state 40 0 'full]]) = sc d && sc (go m [['state 40 2 'full]]) = sc d))
      (go s3 [['state 30 2 'max]] @ m (at m 30 = r1 && sc (go m [['state 30 0 'max]]) = sc s3))
      (sc (go d [['state 40 0 'full]]) = sc d)                                    ; off when it was not on
      (at (go d [['state 40 1 'max] ['state 40 1 'full] ['state 40 0 'full]]) 40 = dlg)
      !(sc-marks (sc (go s3 [['state 30 1 'full] (key '(sink))])))                ; a tile wears no mark
      ; a panel's strut
      (: p (go s3 [['strut 90 '(0 0 40 0 0 65535 0 65535 0 65535 0 65535)]])
         (at p 30 = '(0 40 494 754) && sc (go p [(key '(toggle-struts))]) = sc s3 && sc (go p [['gone 90]]) = sc s3
          && at (go p [['state 30 1 'max]]) 30 = '(0 40 1000 760) && at (go p [['state 30 1 'full]]) 30 = r1))
      ; the app's own activation may not pull the view, a panel's may
      (go s3 [['view 3]] @ m (!(shown? m 30) && !(foc m)
                              && sc (go m [['activate 30 1]]) = sc m && foc (go m [['activate 30 2]]) = 30))
      (acts s3 ['ask 30 dlg] = '((tell 30))) (at (go d [['ask 40 '(10 10 50 50)]]) 40 = '(10 10 50 50))
      ; two screens
      (at (go s0 [['map 50 '(5000 100 200 150) () () () ()]]) 50 = '(800 100 200 150))   ; not born where no screen is
      (go d [['minimize 40] ['ask 40 '(1300 200 200 150)]] @ m (sc-mins (sc m) = '(40) && !(shown? m 40)
                                                                && at (go m [['activate 40 2]]) 40 = '(1300 200 200 150)
                                                                && !(sc-mins (sc (go m [['activate 40 2]])))))
      (go s3 [['send 30 2]] @ m (at m 30 = '(1000 0 1000 800) && at m 20 = '(0 0 494 794)
                                 && !(shown? (go m [['screens [r1] ()]]) 30)))
      (acts s3 (key '(screen 1)) = '((warp 1500 400))) (acts s3 (key '(screen 7)) = ())
      (at (go d [['view 2]]) 40 = '(1300 200 200 150))                            ; the tags trade screens, the dialog goes along
      ; a float back where the layout had it
      (at (go s3 [(key '(float-toggle))]) 30 = at s3 30)
      (at (go s3 [['drag 20 '(1200 100 300 200)]]) 20 = '(1200 100 300 200))      ; dropped on the other screen, it lives there
      (wstagof (st-sh (go s3 [['drag 20 '(1200 100 300 200)]])) 20 = 2)))

; --- the bsp layout keeps the plan it was given, whatever takes the focus ---
(: cf [0 (bsp 'beside 50 0)]
   (go st evs) (foldl (st \ ev \ <(wm-step cf st ev)) st evs)
   s (go (wm-new (sheaf '(1)) '(0 0 800 600)) [['screens ['(0 0 800 600)] ()] ['map 1 'tile () () () ()] ['map 2 'tile () () () ()]
                                              ['act '(msg split-stack)] ['map 3 'tile () () () ()]])
   (places st) (sort (sc-tiles (wm-scene cf st)))
   (test (#(places s) = 3) (places (go s ['(act (focus-dn))]) = places s) (places (go s ['(act (focus-up))]) = places s)))

; --- the rules, over seeded runs of every event. live: the windows mapped and not yet gone ---
(: r1 '(0 0 1000 800) r2 '(1000 0 1000 800) r3 '(1000 0 640 480)
   cf [3 (minimize (smart-borders (toggle-full (mirror (choice [(resizable-tall 1 0.02 0.5) (dwindle 1.618) full])))))]
   keys '((msg next-layout) (msg toggle-layout) (msg mirror) (msg expand) (focus-dn) (focus-up) (focus-master)
          (swap-dn) (swap-up) (swap-master) (view 2) (view 3) (shift 1) (shift 2) (shift 3) (screen 1) (to-screen 0)
          (reset-layout) (toggle-struts) (sink) (float-toggle) (next-match 1) (next-match 0)
          (go left (-20 0)) (swapd right (20 0)) (resize down (0 20)))
   ; an event of kind k on window w, with n to choose by
   (mk k w n) (k @
      0 ['map w 'tile () () () ()]  1 ['map w 'tile () () () '(1500 100)]
      2 ['map w [(100 + n * 40) 100 300 200] (100 + n) () () ()]  3 ['map w r1 () () 'full ()]
      4 ['gone w]  5 ['enter w]  6 ['master w]  7 ['drag w [(n * 45) 50 300 200]]
      8 ['ask w [(n * 60) (n * 40) 200 100]]  9 ['screens (n @ 0 [r1] 1 [r1 r3] 2 [r2] [r1 r2]) ()]
      10 ['strut 90 (n % 2 ? '(0 0 30 0 0 65535 0 65535 0 65535 0 65535))]
      11 ['state w (n % 3) (n % 2 ? 'full 'max)]  12 ['minimize w]  13 ['view (1 + n % 3)]  14 ['send w (1 + n % 3)]
      15 ['activate w (n % 3)]  16 ['minimize w]
      ['act (keys (n % #keys))])
   (count w sh) #(filter (= w) (wsallw sh))
   (home? s) (all (p \ all (fp \ wsmeets? <>fp <>p) (wsvisflof (st-sh s) <p)) (wsvis (st-sh s)))
   ; a float where its client or the user hung it off its screen comes back from fullscreen slid inside
   (rests? s w) (: sh (st-sh s) r (wsrect sh w) (!(two? r) || wsfitr sh sh (wstagof sh w) r = r))
   ; each rule, by name, on the step from s to t by ev
   (broken s t ev live)
    (: sh (st-sh t) c (wm-scene cf t) f (sc-focus c) k <ev w (two? >ev ? <>ev) in? (any (= w) live)
       (? !(wssane? sh) 'sane
          !(all (x \ count x sh = 1) live) 'lost
          !(#(wsallw sh) = #live) 'ghost
          !(znodup? (sc-shown c)) 'shown-twice
          !(all (x \ wsvisible? sh (wstagof sh x)) (sc-shown c)) 'shown-off-view
          (any (x \ any (= x) (sc-mins c)) (sc-shown c)) 'minimized-shown
          (f && !(any (= f) (sc-shown c))) 'focus-hidden
          (!f && any (x \ !(wm-min? cf t x)) (wsring sh)) 'focus-none
          !(all (m \ wsfloating? sh <m) (sc-marks c)) 'mark-on-tile
          (home? s && !(home? t) && !(any (= k) '(ask drag act))) 'float-off-screen
          (k = 'gone && (any (= w) (st-hist t) || two? (assoc w (st-marks t)) || any (p \ any (= w) (lay-mins <>p)) (st-lays t))) 'traces
          (k = 'activate && in? && <>>ev = 2 && !(f = w && any (= w) (sc-shown c))) 'activate-hidden
          (k = 'activate && <>>ev = 1 && wscur sh != wscur (st-sh s)) 'app-pulls-view
          (k = 'send && any (p \ any (= w) (lay-mins <>p) && <p != wstagof sh w) (st-lays t)) 'stale-minimize
          ; there and back, from the focused window
          (f && wm-scene cf (go t [['minimize f] ['activate f 2]]) != c) 'minimize-and-back
          (f && !(wm-mark t f) && rests? t f && wm-scene cf (go t [['state f 1 'full] ['state f 0 'full]]) != c) 'fullscreen-and-back))
   (go st evs) (foldl (st \ ev \ <(wm-step cf st ev)) st evs)
   (run i g s live trail)
    (i < 1 ? 'ok
       (: a (random g 26) b (random >a 9) c (random >b 26)
          w (11 + <b) e (mk <a w <c)                                             ; the pointer meets only what is shown
          ev (any (= <e) '(enter master drag) && !(any (= w) (sc-shown (wm-scene cf s))) ? '(none) e)
          t <(wm-step cf s ev)
          live2 (<ev @ 'map (any (= w) live ? live (w . live)) 'gone (filter (x \ x != w) live) live)
          bad (broken s t ev live2)
          (bad ? [bad (ev . take 5 trail) s t] (run (i - 1) >c t live2 (ev . trail)))))
   s0 (go (wm-new (sheaf '(1 2 3)) '(0 0 2000 800)) [['screens [r1 r2] ()]])
   (seeded n) (run 300 (wheel n) s0 () ())
   ran (map seeded (jot 12))
   _ (each ran (r \ (r = 'ok ? 0 (say err ("luxstep: " + show r + "\n")))))
   (test (#ran = 12) (all (= 'ok) ran)))
