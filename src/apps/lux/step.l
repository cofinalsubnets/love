; src/apps/lux/step.l -- what lux decides, apart from X: (wm-step cf st ev) answers [st acts],
; (wm-scene cf st) what the screen should show. the driver asks X an event's questions first,
; then paints the scene; nothing here reads or writes the display (test/law/luxstep.l).
; a body-less `:` in the module lux, which the driver shares.
(module 'lux
(:
   ; --- the config the step reads: (border layout), the layout a tag with no entry wears ---
   (cf-border cf) <cf  (cf-layout cf) <>cf

   ; --- the state: (sheaf layouts focus-history marks owners struts avoid root).
   ;     marks   ((w kind was)..), a float fullscreen ('full) or maximized ('max); was is the
   ;             rect it floated at before, or 1 when it was a tile
   ;     owners  ((w owner)..), a dialog's parent    struts  ((w strut)..), a panel's edges
   ;     avoid   1 when tiles keep off the struts    root    the whole display's rect ---
   (wm-new sh root) [sh () () () () () 1 root]
   (st-sh st) <st  (st-lays st) <>st  (st-hist st) (st 2)  (st-marks st) (st 3)
   (st-owners st) (st 4)  (st-struts st) (st 5)  (st-avoid st) (st 6)  (st-root st) (st 7)
   (with-sh st v) (rt-set st 0 v)  (with-lays st v) (rt-set st 1 v)  (with-hist st v) (rt-set st 2 v)
   (with-marks st v) (rt-set st 3 v)  (with-owners st v) (rt-set st 4 v)  (with-struts st v) (rt-set st 5 v)
   (with-avoid st v) (rt-set st 6 v)  (with-root st v) (rt-set st 7 v)
   (row-cut w l) (filter (p \ <p != w) l)                                        ; an alist without w's row

   ; --- reading it ---
   (wm-lay cf st t) (lays-of (st-lays st) t (cf-layout cf))
   (wm-min? cf st w) (wstagof (st-sh st) w @ t (t && any (= w) (lay-mins (wm-lay cf st t)) ? 1 0))
   (wm-focus cf st) (wsfoc (st-sh st) @ f (f && !(wm-min? cf st f) ? f))         ; () when nothing is shown
   (wm-tiling st r) (strut-rect (st-avoid st ? (st-struts st)) r (st-root st))   ; a screen's rect less the struts
   (wm-screen st w) (: sh (st-sh st) r (wsscreenof sh w)                         ; w's screen, the current one when it is on none
                       (two? r ? r (wsrectof sh (wscur sh))))
   (wm-mark st w) (assoc w (st-marks st) @ (_ . k . _) k ())                     ; 'full | 'max | ()
   (wm-owner st w) (assoc w (st-owners st) @ (_ . o . _) o ())

   ; --- the scene: [tiles floats focus minimized marks]. a tile or float is (w x y cw ch border),
   ;     floats bottom to top above every tile; a managed window in neither is hidden ---
   (sc-tiles sc) <sc  (sc-floats sc) <>sc  (sc-focus sc) (sc 2)  (sc-mins sc) (sc 3)  (sc-marks sc) (sc 4)
   (wm-scene cf st)
    (: sh (st-sh st) f (wsfoc sh)
       (tile q) (: bw (#q < 6 ? (cf-border cf) (q 5))                            ; the client is the tile less its border
                   [(q 0) (q 1) (q 2) (mx2 1 (q 3 - 2 * bw)) (mx2 1 (q 4 - 2 * bw)) bw])
       (tiles p) (map tile <(lay-tile (wm-lay cf st <p) (wm-tiling st <>p) (wstilezof sh <p)))
       (floated r w) (wsrect sh w @ g (w . g + [(g = r ? 0 (cf-border cf))]))      ; one that covers its screen wears no border
       (floats p) (map (floated <>p) (filter (w \ !(wm-min? cf st w)) (wsstack (wsflof sh <p) f (wm-owner st))))
       (every g) (foldl (a \ p \ a + g p) () (wsvis sh))
       [(every tiles) (every floats) (wm-focus cf st) (filter (wm-min? cf st) (wsallw sh)) (map (take 2) (st-marks st))])
   (sc-rect sc w) (afind (p \ <p = w) (sc-floats sc + sc-tiles sc) @ p (two? p ? (take 4 >p)))   ; as the screen shows it, or ()
   (sc-shown sc) (map cap (sc-tiles sc + sc-floats sc))

   ; --- changing it ---
   (wm-show st w) (wstagof (st-sh st) w @ t                                      ; no longer minimized
                     (!t ? st (assoc t (st-lays st) @ (_ . l . _)
                                 (lay-msg l ['restore-window w] () @ l2 (two? l2 ? (with-lays st (lays-put (st-lays st) t l2)) st))
                                 st)))
   (wm-send cf st t msg) (lay-msg (wm-lay cf st t) msg (wstilezof (st-sh st) t) @ l   ; a message to a tag's layout; unhandled, nothing
                            (two? l ? (with-lays st (lays-put (st-lays st) t l)) st))
   (wm-aim st w) (: sh (st-sh st) t (wstagof sh w)                               ; w the focus of its own tag, whatever is on view
                    (t ? (with-sh st (wsset sh t (zfocto w (wsget sh t)))) st))
   (wm-move st w t) (: sh2 (shiftwin (st-sh st) w t)                             ; to another tag, minimized no more
                       (sh2 = st-sh st ? st (with-sh (wm-show st w) sh2)))
   (wm-float cf st w r)                                                          ; to float at r; the screen that is on may be another tag's,
    (: t (wstagof (st-sh st) w) s (with-sh st (wsdofloat (st-sh st) w r)) t2 (wstagof (st-sh s) w)   ; where a minimized one stays so
       (t2 != t && wm-min? cf st w ? (wm-send cf (with-sh (wm-show st w) (st-sh s)) t2 ['minimize-window w]) s))
   (wm-forget st w)                                                              ; every trace of w
    (: s (wm-show st w)
       [(evict (st-sh s) w) (st-lays s) (znub w (st-hist s)) (row-cut w (st-marks s)) (row-cut w (st-owners s))
        (row-cut w (st-struts s)) (st-avoid s) (st-root s)])
   (wm-point sh p) (two? p ? (wsscreenat sh <p <>p @ t (t ? (wsview sh t) sh)) sh)   ; the pointer's screen becomes the current one
   (wm-strut st w v) (with-struts st (two? v ? ([w v] . row-cut w (st-struts st)) (row-cut w (st-struts st))))

   ; after every event: a tile wears no mark, the focus is on no minimized window while its tag
   ; shows another, the history leads with the focus, and a layout keeps what tiling made of it
   (wm-settle cf st0)
    (: s1 (with-marks st0 (filter (m \ wsfloating? (st-sh st0) <m) (st-marks st0)))
       sh (st-sh s1) f (wsfoc sh)
       z (wsget sh (wscur sh))
       heir (f && wm-min? cf s1 f ? (zfoc (foldl (z \ w \ (wm-min? cf s1 w ? (zdel w z) z)) z (zrow z))))
       s2 (heir ? (wm-aim s1 heir) s1)
       g (wsfoc (st-sh s2)) h (st-hist s2)
       s3 (g && g != (two? h ? <h) ? (with-hist s2 (g . znub g h)) s2)
       (kept s p) (: l (wm-lay cf s <p) l2 <>(lay-tile l (wm-tiling s <>p) (wstilezof (st-sh s) <p))
                     (l2 = l ? s (with-lays s (lays-put (st-lays s) <p l2))))
       (foldl kept s3 (wsvis (st-sh s3))))

   ; --- the step. an act is what is left for the driver: (close w) (tell w) (warp x y) (spawn argv)
   ;     (exec argv) (refocus) (rescreen) (quit) (restart) ---
   (wm-step cf st ev) (: r (wm-event cf st ev) [(wm-settle cf <r) <>r])
   (wm-event cf st ev)
    (: sh (st-sh st)
       (to st2) [st2 ()]
       (view t) (to (with-sh st (wsgreedy sh t)))
       (known w) (wsknownw? sh w)
       (focus w) (to (with-sh st (wsfocw sh w)))
      (ev @
       ; a window asks to be shown: how is 'tile, 'ignore or the rect to float at; p the pointer
       ['map w how own strut mark p]
        (? (known w) (wm-min? cf st w ? (to (wm-aim (wm-show st w) w)) (to st))
           (: s1 (two? strut ? (wm-strut st w strut) st) at (wm-point sh p)
              (? (how = 'ignore) (to (with-sh s1 at))
                 (: in (admit at w)
                    s2 (with-sh s1 (? !(two? how) in
                                       (wsdofloat in w how @ x                   ; a place on no screen slides onto its own
                                          (wsdofloat x w (wsfitr x x (wstagof x w) how)))))
                    s3 (own ? (with-owners s2 ([w own] . row-cut w (st-owners s2))) s2)
                    (to (mark ? (with-marks s3 ([w mark 1] . row-cut w (st-marks s3))) s3))))))
       ['gone w] (to (wm-forget st w))                                           ; closed, or taken back by its client
       ['enter w] (focus w)
       ['master w] (to (with-sh st (wsmaster (wsfocw sh w))))
       ['drag w r] (to (known w ? (with-sh st (wsdofloat (wsfocw sh w) w r)) st))   ; let go at r
       ['ask w r] (wsfloating? sh w ? (to (wm-float cf st w r)) [st [['tell w]]])   ; a tile's place is the layout's
       ['screens rs p] (to (with-sh st (wm-point (wsrescreen sh rs) p)))
       ['root r] (to (with-root st r))
       ['strut w v] (to (wm-strut st w v))
       ['state w op kind] (known w ? (wm-state st w op kind) (to st))
       ['minimize w] (wstagof sh w @ t (to (t ? (wm-send cf st t ['minimize-window w]) st)))
       ['close w] [st (known w ? [['close w]])]
       ['view t] (view t)
       ['send w t] (to (wm-move st w t))
       ; src 1 is the app asking for itself: it may have the keyboard on this view, but may not
       ; pull the view to itself. any other is the user, by a panel
       ['activate w src]
        (: t (wstagof sh w)
           (? !t (to st)
              (src = 1 && t != wscur sh) (to st)
              [(wm-aim (with-sh (wm-show st w) (wsgreedy sh t)) w) ['(refocus)]]))
       ['repl sh2 lays hist] (to (with-hist (with-lays (with-sh st sh2) lays) hist))
       ['act a] (wm-act cf st a)
       (to st)))

   ; a client or panel puts on, takes off or toggles (op 1 0 2) a state: on, w floats over its
   ; screen, all of it or the tiling part; off, it is a float again where it was, or a tile
   (wm-state st w op kind)
    (: sh (st-sh st) m (assoc w (st-marks st)) on (two? m && <>m = kind ? 1 0)
       want (op @ 1 1 0 0 !on)
       was (? (two? m) (m 2) (wsfloating? sh w) (wsrect sh w) 1)
       off (with-marks st (row-cut w (st-marks st)))
       (? (want = on) [st ()]
          want (: s (wm-aim (with-marks st ([w kind was] . st-marks off)) w)
                  r (wm-screen st w)
                  [(with-sh s (wsdofloat (st-sh s) w (kind = 'full ? r (wm-tiling st r)))) ['(refocus)]])
          (two? was) [(with-sh off (wsdofloat sh w (wsfitr sh sh (wstagof sh w) was))) ()]
          [(with-sh off (wssink sh w)) ()]))

   ; a key's action (keys.l) on the focused window, if one is shown
   (wm-act cf st a)
    (: sh (st-sh st) k <a fw (wm-focus cf st) cur (wscur sh)
       (to st2) [st2 ()]
       (sheaf-to sh2) (to (with-sh st sh2))
       (aim w) (to (w ? (wm-aim st w) st))
       (walk op) (: (go n s) (0 < n && wm-min? cf (with-sh st s) (wsfoc s) ? (go (n - 1) (wsmap s op)) s)   ; past the minimized
                    (sheaf-to (go #(wsring sh) (wsmap sh op))))
       (nth-tag n) (wsvistags sh @ ts (n < #ts ? (ts n)))                        ; the tag on screen n, or ()
       (nudge r d) (k @ 'go [(r 0 + <d) (r 1 + <>d) (r 2) (r 3)]
                        [(r 0) (r 1) (mx2 20 (r 2 + <d)) (mx2 20 (r 3 + <>d))])
      (k @
       'msg (to (wm-send cf st cur <>a))
       'focus-dn (walk zfocdn)
       'focus-up (walk zfocup)
       'focus-master (aim (afind (w \ !(wm-min? cf st w)) (wsrow sh)))           ; the first tile: a float is never master
       'swap-dn (sheaf-to (wsswapdn sh))
       'swap-up (sheaf-to (wsswapup sh))
       'swap-master (sheaf-to (wsmaster sh))
       'view (sheaf-to (wsgreedy sh <>a))
       'shift (to (fw ? (wm-move st fw <>a) st))
       'screen (nth-tag <>a @ t
                  (? (!t || t = cur) (to st)
                     (: r (wsrectof sh t) [(with-sh st (wsview sh t)) [['warp (r 0 + r 2 // 2) (r 1 + r 3 // 2)]]])))
       'to-screen (nth-tag <>a @ t (to (t && fw ? (wm-move st fw t) st)))
       ('spawn || 'exec || 'quit || 'restart) [st [a]]
       'kill [st (fw ? [['close fw]])]
       'refresh [st ['(rescreen)]]
       'reset-layout (to (with-lays st (lays-put (st-lays st) cur (cf-layout cf))))
       'toggle-struts (to (with-avoid st !(st-avoid st)))
       'sink (to (fw ? (with-sh st (wssink sh fw)) st))
       'float-toggle (? !fw (to st)
                        (wsfloating? sh fw) (sheaf-to (wssink sh fw))
                        (sc-rect (wm-scene cf st) fw @ r (sheaf-to (wsdofloat sh fw (two? r ? r (wm-screen st fw))))))   ; where the layout had it
       'next-match (aim (nm-pick (filter (w \ !(wm-min? cf st w)) (wsring sh)) fw (st-hist st) <>a))
       ('go || 'swapd || 'resize)
        (? !fw (to st)
           (wsfloating? sh fw) (sheaf-to (wsdofloat sh fw (nudge (wsrect sh fw) (a 2))))
           (: pls <(lay-tile (wm-lay cf st cur) (wm-tiling st (wsrectof sh cur)) (wstilez sh))
              near (nav-target pls fw <>a)
              (k @ 'go (aim near)
                   'swapd (near ? (sheaf-to (wsmap sh (zswapw fw near))) (to st))
                   (to (wm-send cf st cur (<>a @ ('left || 'down) 'shrink 'expand))))))
       (to st))))
) ; module lux
