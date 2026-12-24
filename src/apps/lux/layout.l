; src/apps/lux/layout.l -- layouts as data records, messages as symbols. a layout answers
; two questions, both pure (no X, no sockets):
;
;   (lay-tile lay rect z) -> (placements lay')   ; place the zipper's row in the rect
;   (lay-msg  lay msg  z) -> lay' | ()            ; () = "I don't take this message"
;
; rect is (x y w h); a placement is (win x y w h). `z` is the focus zipper (core.l): the
; row (zrow) and the focus (zfoc). () from a message means unhandled, so modifier stacks
; fall through. a body-less `:` in the module lux, which the driver shares.
(module 'lux
(borrow 'wharf)    ; the bsp layout's plan algebra
(:
   ; --- geometry: a rect is (x y w h); splits return rect lists ---
   (rct x y w h) [x y w h]
   (rx r) <r  (ry r) <>r  (rw r) (r 2)  (rh r) (r 3)
   (splitv-eq n r)                                                               ; n equal vertical strips, last takes the remainder
    (n < 1 ? ()
       (rh r // n @ hh
          (: (go i) (i < n ? (. (rct (rx r) (ry r + i * hh) (rw r)
                                        (i = (n - 1) ? (rh r - (n - 1) * hh) hh))
                                   (go (i + 1))))
             (go 0))))
   (splitv-w fracs r)                                                            ; weighted vertical split (ResizableTall's slave heights)
    (: n #fracs tot (foldl (+) 0.0 fracs)
       (: (go i yy) (i < n ?
                       (: fr (fracs i)
                          hh (i = n - 1 ? (ry r + rh r - yy) (int (rh r * (fr / tot))))
                          (rct (rx r) yy (rw r) hh . go (i + 1) (yy + hh))))
          (go 0 (ry r))))
   (splith-by ratio r)                                                          ; split width by ratio -> (left right)
    (int (ratio * rw r) @ mw
       [(rct (rx r) (ry r) mw (rh r)) (rct (rx r + mw) (ry r) (rw r - mw) (rh r))])
   (placeat wins rects) (two? wins && two? rects ?                              ; zip windows with rects -> (win x y w h)..
                           ((<wins . <rects) . placeat >wins >rects))
   (posof x l) (: (go i m) (!(two? m) ? -1 (<m = x ? i (go (i + 1) >m))) (go 0 l))
   (mx2 a b) (a < b ? b a)  (mn2 a b) (a < b ? a b)
   (padfr fr ns) (: (go i f) (i < ns ? ((two? f ? <f 1.0) .              ; a length-ns slave-frac list, padded with 1.0
                                        (go (i + 1) (two? f ? >f))))
                    (go 0 fr))

   ; --- ResizableTall (nmaster delta frac slaves): xmonad's Tall + slave heights ---
   (resizable-tall nm delta frac) ['rtall nm frac delta ()]                    ; slaves start equal (())
   (tall nm) (resizable-tall nm 0.03 0.5)                                       ; plain Tall, 3% steps, half master
   (rt-nm lay n) (lay 1 @ m (m < 1 ? 1 (m > n ? n m)))                 ; master count, clamped to [1,n]
   (rt-tile lay rect z)
    (: row (zrow z) n #row ratio (lay 2) fracs (lay 4) nm (rt-nm lay n)
       (? (n < 1) [() lay]
          (n <= nm) [(placeat row (splitv-eq n rect)) lay]                     ; all fit the master column
          (: hs (splith-by ratio rect) rl <hs rr <>hs
             ns (n - nm)
             ms (placeat (take nm row) (splitv-eq nm rl))
             ss (placeat (drop nm row) (splitv-w (padfr fracs ns) rr))
             [(ms + ss) lay])))
   (rt-set lay k v) (: (go i p) (!(two? p) ? () ((i = k ? v <p) . go (i + 1) >p)) (go 0 lay))
   (rt-msg lay msg z)
    (: ratio (lay 2) delta (lay 3)
     (msg @ 'shrink     (rt-set lay 2 (mx2 0.05 (ratio - delta)))
            'expand     (rt-set lay 2 (mn2 0.95 (ratio + delta)))
            'inc-master (rt-set lay 1 (lay 1 + 1))
            'dec-master (rt-set lay 1 (mx2 1 (lay 1 - 1)))
            ('mirror-shrink || 'mirror-expand)                     ; nudge the focused slave's height
             (: row (zrow z) n #row nm (rt-nm lay n)
                slaves (drop nm row) idx (posof (zfoc z) slaves)
              (idx < 0 ? lay                                                    ; a master is focused: no slave to resize
               (: sf (padfr (lay 4) #slaves) d (msg @ 'mirror-shrink -delta delta)
                (rt-set lay 4 (rt-set sf idx (mx2 0.1 (sf idx + d)))))))))

   ; --- Full: the focused window owns the whole rect; the rest go unplaced (unmapped) ---
   full '(full)
   (full-tile lay rect z) (zfoc z @ f [(f ? [(f . rect)] ()) lay])

   ; --- Dwindle: the golden spiral, each window a phi-fraction of the rest, axes alternating ---
   (dwindle ratio) ['dwindle ratio]
   (dw-go rect wins ratio axis)
    (? !(two? wins) ()
       !(two? >wins) [(<wins . rect)]                                          ; last window fills the remainder
       (: f (ratio / (1.0 + ratio))                                              ; the focused window's fraction (phi/(1+phi))
          hs (axis = 0 ?                                                          ; axis 0 = split left|right, 1 = top|bottom
                (int (f * rw rect) @ fw [(rct (rx rect) (ry rect) fw (rh rect)) (rct (rx rect + fw) (ry rect) (rw rect - fw) (rh rect))])
                (int (f * rh rect) @ fh [(rct (rx rect) (ry rect) (rw rect) fh) (rct (rx rect) (ry rect + fh) (rw rect) (rh rect - fh))]))
          ((<wins . <hs) . dw-go <>hs >wins ratio (1 - axis))))
   (dw-tile lay rect z) [(dw-go rect (zrow z) (lay 1) 0) lay]
   (dw-msg lay msg z) (msg @ 'expand (rt-set lay 1 (lay 1 * 1.1))       ; expand/shrink nudge the spiral ratio
                             'shrink (rt-set lay 1 (mx2 1.05 (lay 1 / 1.1))))

   ; --- BSP: pier's wharf plan as a layout, synced with the row on every tile: a new window
   ;     splits the focused one (else the last) along `dir` at `pct`, a gone one gives its half
   ;     to its sibling. gap is between halves, in the rect's units ---
   ; the record: ['bsp plan dir pct gap], plan () until the first tile meets a window
   (bsp dir pct gap) ['bsp () dir pct gap]
   (bsp-sync plan row foc dir pct)
    (: p1 (foldl (p \ w \ elem w row ? p (wharf-shut p w)) plan (wharf-panes plan))
       (foldl (p \ w \ (wharf-panes p @ ws
                          (? (elem w ws) p (() = p) w
                             (wharf-split p (elem foc ws ? foc (last ws)) dir pct w))))
              p1 row))
   (bsp-tile lay rect z)
    (: plan (bsp-sync (lay 1) (zrow z) (zfoc z) (lay 2) (lay 3))
       bs (filter wharf-show? (wharf-layg plan (rh rect) (rw rect) (lay 4)))
       [(map (b \ [(wharf-id b) (rx rect + wharf-col b) (ry rect + wharf-row b) (wharf-cols b) (wharf-rows b)]) bs)
        ['bsp plan (lay 2) (lay 3) (lay 4)]])
   ; the split holding leaf id as a direct child, through (f node side), side 0 or 1
   (bsp-at p id f) (two? p ? (p @ [d pct a b] (? (a = id) (f p 0) (b = id) (f p 1)
                                                  [d pct (bsp-at a id f) (bsp-at b id f)]))
                      p)
   (bsp-grow by) (n \ s \ (n @ [d pct a b] [d (mn2 95 (mx2 5 (s = 0 ? (pct + by) (pct - by)))) a b]))
   (bsp-msg lay msg z)
    (: plan (lay 1) foc (zfoc z)
       (put p) ['bsp p (lay 2) (lay 3) (lay 4)]
       (msg @ 'split-beside ['bsp plan 'beside (lay 3) (lay 4)]
              'split-stack ['bsp plan 'stack (lay 3) (lay 4)]
              'expand (put (bsp-at plan foc (bsp-grow 5)))
              'shrink (put (bsp-at plan foc (bsp-grow -5)))
              'rotate (put (bsp-at plan foc (n \ s \ (n @ [d pct a b] [(d = 'stack ? 'beside 'stack) pct a b]))))
              ()))

   ; --- modifiers: a record holding an inner layout, transforming its placements and/or
   ;     taking its own messages, delegating the rest ---
   (with-border p b) [(p 0) (p 1) (p 2) (p 3) (p 4) b]    ; a 6th field: the border width
   (keep-border src dst) (#src < 6 ? dst (dst + [(src 5)]))            ; carry a border hint through a transform

   ; smartBorders: a lone tiled window (or a fullscreen one) wears no border ---
   (smart-borders inner) ['smart inner]
   (sb-tile lay rect z) (: inner (lay 1) res (lay-tile inner rect z) pls <res
                           pls2 (#pls = 1 ? (map (p \ with-border p 0) pls)
                                   (map (p \ ? (p 3 = rw rect && p 4 = rh rect) (with-border p 0) p) pls))
                           [pls2 ['smart <>res]])
   (sb-msg lay msg z) (lay-msg (lay 1) msg z @ r (r ? ['smart r]))

   ; mirror: transpose every output rect. starts off ---
   (mirror inner) ['mirror 0 inner]
   (mir-place p rect) ([(p 0) (rx rect + (p 2 - ry rect)) (ry rect + (p 1 - rx rect)) (p 4) (p 3)] @ base
                         (keep-border p base))                                    ; reflect across the rect's diagonal
   (mir-tile lay rect z)
    (: on (lay 1) inner (lay 2)
       (!on ? (lay-tile inner rect z @ res [<res ['mirror on <>res]])
          (lay-tile inner (rct (rx rect) (ry rect) (rh rect) (rw rect)) z @ res     ; tile in the transposed rect
             [(map (p \ mir-place p rect) <res) ['mirror on <>res]])))
   (mir-msg lay msg z)
    (: on (lay 1) inner (lay 2)
     (msg @ 'mirror ['mirror (on ? 0 1) inner]                             ; Toggle mirror
      (lay-msg inner msg z @ r (r ? ['mirror on r]))))

   ; toggleLayouts Full: the inner layout and a flag flipping to Full and back. starts off ---
   (toggle-full inner) ['toggle-lay 0 inner]
   (tf-tile lay rect z)
    (: on (lay 1) inner (lay 2)
     (on ? (zfoc z @ f [(f ? [(f . rect)]) lay])                          ; Full: only the focus, whole rect
      (lay-tile inner rect z @ res [<res ['toggle-lay on <>res]])))
   (tf-msg lay msg z)
    (: on (lay 1) inner (lay 2)
     (msg @ 'toggle-layout ['toggle-lay (on ? 0 1) inner]
      (lay-msg inner msg z @ r (r ? ['toggle-lay on r]))))

   ; minimize: minimized windows leave the row before tiling. (minimize-window w) hides,
   ;     restore un-hides ---
   (minimize inner) ['minimize () inner]
   (mn-tile lay rect z)
    (: mins (lay 1) inner (lay 2)
       z2 (foldl (\ zz w (zdel w zz)) z mins)
       res (lay-tile inner rect z2)
       [<res ['minimize mins <>res]])
   (mn-msg lay msg z)
    (: mins (lay 1) inner (lay 2)
       (? (two? msg && <msg = 'minimize-window) ['minimize (<>msg . filter (w \ w != <>msg) mins) inner]
          (two? msg && <msg = 'restore-window)                                  ; un-hide a named window (a taskbar activate)
          (any (w \ w = <>msg) mins ?
             ['minimize (filter (w \ w != <>msg) mins) inner])
          (msg = 'restore) ['minimize (two? mins ? >mins ()) inner]            ; un-hide the most recent
          (lay-msg inner msg z @ r (r ? ['minimize mins r] ()))))

   ; windowNavigation: nav-target names the window nearest the focus in a direction
   ;     ('left/'right/'up/'down) for the driver to focus or swap; nav-swap the pair ---
   (pcx p) (p 1 + p 3 // 2)  (pcy p) (p 2 + p 4 // 2)
   (in-dir dir fx fy px py) (dir @ 'left (px < fx) 'right (px > fx) 'up (py < fy) (py > fy))
   (dist2 ax ay bx by) ((ax - bx) * (ax - bx) + (ay - by) * (ay - by))
   (nav-target pls focus dir)
    (afind (p \ p 0 = focus) pls @ fp
       (two? fp ?
          (: fx (pcx fp) fy (pcy fp)
             cands (filter (p \ p 0 != focus && in-dir dir fx fy (pcx p) (pcy p)) pls)
             (two? cands ?
                (foldl (b \ p \ (!(two? b) ? p (dist2 fx fy (pcx p) (pcy p) < dist2 fx fy (pcx b) (pcy b) ? p b))) () cands 0)))))

   ; --- ||| : a list of layouts + an index; NextLayout bumps it ---
   (choice subs) ['choice 0 subs]
   (ch-cur lay) (lay 2 (lay 1))
   (ch-put lay cur2) (: idx (lay 1) subs (lay 2)                       ; replace the active sublayout
                      ['choice idx (map2 (i \ s \ (i = idx ? cur2 s)) (jot #subs) subs)])
   (ch-tile lay rect z) (lay-tile (ch-cur lay) rect z @ res
                           [<res (ch-put lay <>res)])
   (ch-msg lay msg z)
    (msg @ 'next-layout ['choice ((lay 1 + 1) % tally (lay 2)) (lay 2)]
     (lay-msg (ch-cur lay) msg z @ r (r ? (ch-put lay r))))

   ; --- the book: one layout per tag, ((tag lay)..); a tag with no entry reads the default ---
   (lays-of lb t d) (assoc t lb @ (_ . p . _) p d)
   (lays-put lb t l) ([t l] . filter (p \ <p != t) lb)

   ; the windows a layout holds minimized, its minimize wrap wherever the wraps put it
   (lay-mins lay) (<lay @ 'minimize (lay 1)  'smart (lay-mins (lay 1))
                          ('mirror || 'toggle-lay) (lay-mins (lay 2))  'choice (lay-mins (ch-cur lay))  _ ())

   ; map over two lists in lockstep
   (map2 f a b) (two? a && two? b ? (f <a <b . map2 f >a >b))

   ; --- the dispatch: case on the record tag. the tag may be a function answering
   ;     ('tile lay rect z) -> (placements lay') and ('msg lay msg z) -> lay' | (), so a
   ;     layout defined at the repl enters as plain data ---
   (lay-tile lay rect z) (<lay @
    'rtall (rt-tile lay rect z)
    'full  (full-tile lay rect z)
    'dwindle (dw-tile lay rect z)
    'bsp (bsp-tile lay rect z)
    'smart (sb-tile lay rect z)
    'mirror (mir-tile lay rect z)
    'toggle-lay (tf-tile lay rect z)
    'minimize (mn-tile lay rect z)
    'choice (ch-tile lay rect z)
     k (lit? k ? (k 'tile lay rect z) [() lay]))
   (lay-msg lay msg z) (<lay @
    'rtall (rt-msg lay msg z)
    'full  ()
    'dwindle (dw-msg lay msg z)
    'bsp (bsp-msg lay msg z)
    'smart (sb-msg lay msg z)
    'mirror (mir-msg lay msg z)
    'toggle-lay (tf-msg lay msg z)
    'minimize (mn-msg lay msg z)
    'choice (ch-msg lay msg z)
    k (lit? k ? (k 'msg lay msg z))))
) ; module lux
