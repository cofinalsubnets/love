; lux's driver: it asks X what an event means, hands step.l the plain event, and paints the
; scene that answers. read after {core,layout,wire,ewmh,manage,keys,config,step}.l in that order,
; all in the module lux. a carried
; unit: `love lux` raises it off /love, the shebang script runs it, and loading it runs nothing.
; the sheaf's zipper holds every window on a view, floats too, so wsfoc is the one focus.
; hist is the mru focus ring; lays is the layout book, one layout per tag.

; --- the lux repl: an eval server on a unix socket in $XDG_RUNTIME_DIR (else /tmp).
; reads take the (sh lays hist) snapshot in lux-cell; changes queue through (lux! f)
; and the loop applies them, refused unless the answer is a 3-list whose sheaf is
; wssane?. the repl never touches the X socket. (lux-restart ()) is the back door.
(module 'lux
(borrow 'xwire)   ; the X wire, src/apps/lux/wire.l
(borrow '(posix cli))
(: lux-cell {}
   (lux-st u) (lux-cell 'st)
   ; a change waits for the loop's next X event; no wake from here, the wire is the
   ; driver's alone. a headless caller nudges with an event of its own
   (lux! f) (pin lux-cell 'q (f . lux-cell 'q), 'queued)                 ; (a peep+pin pair -- a concurrent drain in the gap can lose
                                                                         ;  a change; prompt-scale odds, and wssane? guards either way)
   ; the book: lays is ((tag lay)..), a tag without an entry on the configured stack
   (lay-at lays t) (lays-of lays t (lux-cfg 'layout))
   (cur-lay sh lays) (lay-at lays (wscur sh))
   (lays-send lays t msg z)                                                      ; sendMessage to one tag's layout; unhandled (()) keeps the book
    (lay-msg (lay-at lays t) msg z @ l2 (l2 ? (lays-put lays t l2) lays))
   ; the command sugar -- each a (lux! ..) over the snapshot shape (sh lays hist),
   ; addressing the current tag's layout
   (lay u)   (lux-st () @ st (cur-lay <st <>st))
   (lay! l)  (lux! (st \ [<st (lays-put <>st (wscur <st) l) (st 2)]))
   (msg! m)  (lux! (st \ [<st (lays-send <>st (wscur <st) m (wstilez <st)) (st 2)]))
   (sink! w) (lux! (st \ [(wssink <st w) <>st (st 2)]))
   (float! w r) (lux! (st \ [(wsdofloat <st w r) <>st (st 2)]))
   (row u) (wsrow <(lux-st ()))

   ; a task per client, never caught: lux runs forever
   (lux-rundir u) (getenv "XDG_RUNTIME_DIR" @ rd (1 < #rd ? rd "/tmp"))
   (lux-sock u) (lux-rundir () + "/lux-" + lux-cfg 'dispnum + ".sock")
   ; sockets are never unlinked on exit: a sibling that refuses connect is dead, unlink it
   (lux-sweep own)
    (: dir (lux-rundir ())
       (sockish? n) (n @ ("lux-" + _ + ".sock") 1 0)
       (dead? p) (connect ['unix p] @ c (hot? c ? (close c, 0) 1))
       (go ns acc) (? !(two? ns) acc
                    (dir + ("/" + <ns) @ p
                     (p != own && dead? p ? (unlink p, go >ns (p . acc))
                      (go >ns acc))))
       (go (filter sockish? (readdir dir)) ()))
   ; our script path, either argv shape: plain `love lux` gives (script ..);
   ; the -l shebang gives the raw OS argv (love -l script ..) -- the -l operand
   (lux-self u) (:- (go argv) (go m)
    (? !(two? m) <argv
       (<m = "-l") (two? >m ? <>m <argv)
       (go >m)))
   ; restart in place, same pid: the sockets close on exec and the new generation adopts
   ; every window. as the verb, this very binary again; else the original argv, then fallbacks
   (lux-argv u) (<argv = "lux" ? ((selfpath 0) . argv) argv)
   (lux-restart u) (say out "lux: restart over the moor -- exec\n", flush out,
                    exec (lux-argv ()),
                    exec [(lux-self ())],
                    exec [(selfpath 0) (lux-self ())],
                    'restart-failed)
   ; read lines (see parks the task) and sound the text, never the fd: a parse must not
   ; block the wm. a torn form carries to the next line; every form on a line runs
   (lux-session c)
    (: (rdline acc) (see c @ -1 () 10 (rev (10 . acc)) ch (rdline (ch . acc)))
       (go pend) (rdline () @ cl
                    (? !(two? cl) 0
                       ((: (h cl) (sound cl @ r
                                     (? (two? r) (ev <r @ v
                                                    (say c (show v + "\n"),
                                                     flush c,
                                                     h >r))
                                        (r = 'torn) (go cl)
                                        (go ()))))
                        (pend + cl))))
       (go ()))
   ; the repl evaluates in lux's own vocabulary, the module this file shares
   (lux-moor path)
    (: _ (ev '(borrow 'lux))
       gone (lux-sweep path)
       _ (two? gone ? (say out ("lux: swept " + (show #gone + " stale socket(s)\n")),
                       flush out))
       lp (listen ['unix path])
       (? !(lit? lp) (say out ("lux: no moor at " + (path + "\n")), flush out)
          (: _ (say out ("lux: moored at " + (path + "\n")))
             _ (flush out)
             (knock _) (: _ (await lp)
                          c (accept lp)
                          (lit? c ? (twirl (_ \ (lux-session c, close c)) 0) 0,
                           knock ()))
             (knock ())))))

; the wm: it manages the display until the display dies or quit
(: (lux-main as)
    (: _ (hear (a \ b \ ['scare a b]))                                      ; a scare answers ('scare a b) instead of dropping the wm
       s (x-connect (lux-cfg 'display))
       _ (hot? s ? 0 (say err "lux: no display -- Xephyr up?\n", quit 1))
       (line m) (say out m, say out "\n", flush out)
       sc (x-setup s (lux-cfg 'auth))
       _ (sc ? 0 (say err "lux: setup refused (auth?)\n", quit 1))
       root (scr-root sc) wpx (scr-w sc) hpx (scr-h sc)
       _ (x-redirect s root ? 0 (say err "lux: another WM owns this display\n", quit 1))
       _ (line ("lux: managing " + show root + " " + show wpx + "x" + show hpx))
       _ (ewmh-init s root (scr-idbase sc) (lux-cfg 'tags))                          ; the support window + _net_* root properties
       rr (x-randr-init s root)                                                      ; randr 1.5: the monitors are the screens, their changes events
       _ (line (rr ? ("lux: randr events from " + show <>rr) "lux: no randr 1.5 -- the root is the one screen"))

       ; --- the config's face: border pixels, the root cursor, the startup spawns ---
       npix (x-color s (scr-cmap sc) (lux-cfg 'normal-color))
       fpix (x-color s (scr-cmap sc) (lux-cfg 'focused-color))
       _ (line ("lux: colors " + show npix + " " + show fpix))
       _ (x-cursor s root (scr-idbase sc + 1) (scr-idbase sc + 2))                   ; setDefaultCursor xC_left_ptr
       _ (map spawn (lux-cfg 'startup))

       ; --- keyboard: each chord grabbed per lock variant (bare, CapsLock=2, Mod2=16, both),
       ;     or a latched lock kills every binding; kmodmask drops them at match time.
       ;     the table lives in a cell so MappingNotify can regrab ---
       (keys-resolve u) (x-keymap s (scr-mink sc) (scr-maxk sc) (keys-syms (lux-cfg 'keymap)) @ km
                           (filter (r \ <>r > 0)                                   ; rows (lib keycode action); keysym absent -> dropped
                                   (map (r \ [(kb-mods r) (peep km (kb-sym r) 0) (kb-act r)]) (lux-cfg 'keymap))))
       (keys-grab tab) (map (r \ map (lm \ x-grab s root (lm | <r) <>r) '(0 2 16 18)) tab,
                          x-flush s)
       ktabc {}
       (ktab u) (ktabc 0)
       _ (pin ktabc 0 (keys-resolve ()))
       _ (keys-grab (ktab ()))
       _ (line ("lux: grabbed " + show #(ktab ()) + " chords"))

       cf [(lux-cfg 'border) (lux-cfg 'layout)]
       (monitors root-rect) ((rr ? (x-monitors s rr root) ()) @ ms (two? ms ? ms [root-rect]))   ; the screens, else the whole root
       (pointer u) (x-queryptr s root)

       ; --- the unmap ledger: mapd holds what we mapped, owed counts our own unmap echoes.
       ;     a real UnmapNotify with none owed is the client's withdraw, synthetic or not ---
       mapd (tablet 8) owed (tablet 8)
       (map! w) (pin mapd w 1, x-map s w, fwin w @ f (f = w ? 0 (x-map s f)))
       (hide! w) (fwin w @ f (f = w ? 0 (x-unmap s f)),
                  peep mapd w 0 ? (pin owed w (1 + peep owed w 0)) 0,              ; only a mapped window echoes -- an unmap of the
                  pull mapd w 0, x-unmap s w)                                        ; already-hidden fires no event, so no count

       ; --- frames: reparenting, some toolkits assume it. the frame takes the client's depth
       ;     and visual (a compositor reads alpha off the top-level) and is override-redirect,
       ;     so a restart never adopts one. the border is the frame's background, never an X
       ;     border, so a border change is a resize a compositor sees. a moved frame tells the
       ;     client its root geometry (ICCCM 4.2.3). record: 'f frame, 'own visual,
       ;     'g (x y w h bw) as placed, 'bw for the next move!, 'px ---
       frm (tablet 8) fidc {'n 16 'free ()} cmaps (tablet 4)
       (fid u) (fidc 'free @ fr (two? fr ? (pin fidc 'free >fr, <fr)
                                   (fidc 'n @ n (pin fidc 'n (n + 1), scr-idbase sc + n))))
       (fwin w) (peep frm w () @ r (r ? (r 'f) w))                                    ; what moves and stacks: the frame, else the window
       (visdepth w)                                                                  ; -> (visual depth) | ()
        (: _ (x-w8 s 3, x-w8 s 0, x-w16 s 2, x-w32 s w, x-flush s)                   ; GetWindowAttributes: the visual at byte 8
           a (x-reply s) _ (<a = 1 ? (x-rbytes s (u32 a 4 * 4)) 0)
           _ (x-w8 s 14, x-w8 s 0, x-w16 s 2, x-w32 s w, x-flush s)                  ; GetGeometry: the depth at byte 1
           g (x-reply s)
           (<a = 1 && <g = 1 ? [(u32 a 8) (g 1)] ()))
       (frame! w g)                                                                  ; g: the client's root rect
        (visdepth w @ vd
           (? !vd 0
              (: f (fid ()) own (vd 1 != scr-depth sc || <vd != scr-visual sc)
                 cm (? !own 0 (peep cmaps <vd 0) (peep cmaps <vd 0)
                       (fid () @ m (x-w8 s 78, x-w8 s 0, x-w16 s 4, x-w32 s m, x-w32 s root, x-w32 s <vd,   ; CreateColormap, alloc None
                                    pin cmaps <vd m, m)))
                 (x-w8 s 1, x-w8 s (own ? (vd 1) 0), x-w16 s (own ? 12 10), x-w32 s f, x-w32 s root,      ; CreateWindow, no background
                  x-w16 s (g 0), x-w16 s (g 1), x-w16 s (mx2 1 (g 2)), x-w16 s (mx2 1 (g 3)), x-w16 s 0, x-w16 s 1,
                  x-w32 s (own ? <vd 0),
                  (own ? (x-w32 s 10760, x-w32 s 0, x-w32 s 1, x-w32 s 1572864, x-w32 s cm)   ; border-pixel, override-redirect,
                         (x-w32 s 2560, x-w32 s 1, x-w32 s 1572864)),                          ; event-mask (substructure redirect+notify), colormap
                  peep mapd w 0 ? (pin owed w (1 + peep owed w 0)) 0,               ; reparenting a mapped window unmaps it: an echo owed
                  x-w8 s 6, x-w8 s 0, x-w16 s 2, x-w32 s w,                          ; ChangeSaveSet Insert: our exit hands it back to the root
                  x-border s w 0,
                  x-w8 s 7, x-w8 s 0, x-w16 s 4, x-w32 s w, x-w32 s f, x-w16 s 0, x-w16 s 0,   ; ReparentWindow into the frame at (0 0)
                  x-chprop32 s w (ewmh-atom "_NET_FRAME_EXTENTS") 6 '(0 0 0 0),
                  pin frm w {'f f 'own own 'g [(g 0) (g 1) (g 2) (g 3) 0] 'bw 0 'px -1},
                  f))))
       (unframe! w back)                                                             ; the frame goes; back: the client returns to the root first
        (peep frm w () @ r
           (r ? (: f (r 'f) g (r 'g)
                   (back ? (x-w8 s 7, x-w8 s 0, x-w16 s 4, x-w32 s w, x-w32 s root, x-w16 s (g 0 + g 4), x-w16 s (g 1 + g 4),
                            x-w8 s 6, x-w8 s 1, x-w16 s 2, x-w32 s w) 0,               ; ChangeSaveSet Delete
                    x-w8 s 4, x-w8 s 0, x-w16 s 2, x-w32 s f,                         ; DestroyWindow
                    pin fidc 'free (f . fidc 'free), pull frm w 0)) 0))
       (synconf w x y cw ch)                                                         ; a synthetic ConfigureNotify: the client's root geometry
        (x-w8 s 25, x-w8 s 0, x-w16 s 11, x-w32 s w, x-w32 s 131072,                 ; SendEvent, mask StructureNotify
         x-w8 s 22, x-w8 s 0, x-w16 s 0, x-w32 s w, x-w32 s w,
         x-w32 s 0, x-w16 s x, x-w16 s y, x-w16 s cw, x-w16 s ch,
         x-w16 s 0, x-w16 s 0, x-w32 s 0)
       (tell! w) (peep frm w () @ r                                                  ; a ConfigureRequest overruled: its answer
                   (r ? (r 'g @ g (synconf w (g 0 + g 4) (g 1 + g 4) (g 2) (g 3))) (x-confnotify s w)))
       (geom w) (peep frm w () @ r (r ? (take 4 (r 'g)) (x-getgeom s w)))           ; (x y w h) as the screen sees it
       (bord! w bw px)                                                               ; a frame's width waits for the move! that follows
        (peep frm w () @ r
           (? !r (x-border s w bw, x-borderpix s w px)
              (: f (r 'f) p (r 'own ? (px | 4278190080) px)                          ; a 32-bit frame's pixel carries opaque alpha
                 (pin r 'bw bw,
                  r 'px = p ? 0 (x-bgpix s f p, x-clear s f, pin r 'px p)))))
       (move! w x y cw ch)                                                           ; (x y) the outer corner, (cw ch) the client
        (peep frm w () @ r
           (? !r (x-configure s w x y cw ch)
              (: g (r 'g) bw (r 'bw)
                 ([x y cw ch bw] = g ? 0
                    (x-configure s (r 'f) x y (cw + 2 * bw) (ch + 2 * bw),
                     g 2 = cw && g 3 = ch && g 4 = bw ? 0 (x-configure s w bw bw cw ch),
                     pin r 'g [x y cw ch bw],
                     synconf w (x + bw) (y + bw) cw ch)))))

       ; --- the states a client reads off itself. worn: the _net_wm_state atoms of ours each window has on ---
       worn (tablet 8)
       a-state (ewmh-atom "_NET_WM_STATE") a-full (ewmh-atom "_NET_WM_STATE_FULLSCREEN") a-hidden (ewmh-atom "_NET_WM_STATE_HIDDEN")
       a-max [(ewmh-atom "_NET_WM_STATE_MAXIMIZED_VERT") (ewmh-atom "_NET_WM_STATE_MAXIMIZED_HORZ")]
       a-ours (a-full . a-hidden . a-max)
       (ours l) (filter (a \ any (= a) a-ours) l)
       (wm-state! w v) (x-intern s "WM_STATE" @ a (x-chprop32 s w a a [v 0]))       ; ICCCM's: 1 normal, 3 iconic
       (kind-of w) (peep worn w () @ l                                              ; the state a new window came wearing
                      (? (any (= a-full) l) 'full (any (a \ any (= a) a-max) l) 'max ()))
       (wear! sc w)                                                                 ; w's states as the scene has them, written when they change
        (: min (any (= w) (sc-mins sc)) old (peep worn w ())
           new ((min ? [a-hidden]) + (assoc w (sc-marks sc) @ [_ 'full] [a-full] [_ 'max] a-max ()))
           (new = old ? 0
              (x-getprop-atoms s w a-state @ l
                 (x-chprop32 s w a-state 4 (new + filter (a \ !(any (= a) a-ours)) l),
                  any (= a-hidden) old = any (= a-hidden) new ? 0 (wm-state! w (min ? 3 1)),
                  pin worn w new))))

       (unled! w) (pull mapd w 0, pull owed w 0, pull worn w 0)                      ; the window left management: clear its ledger
       (watch w) (x-cwa-events s w 16, x-grabbtn s w)                         ; the mouse wires: EnterWindow selected (focus follows the
                                                                                     ; pointer in) + buttons 1-3 sync-grabbed (click-to-focus)

       ; --- the painter: X made to show the scene. nothing is sent when it already does ---
       seen {}
       (paint st)
        (: sc (wm-scene cf st) sh (st-sh st) f (sc-focus sc) shown (sc-shown sc)
           (place p) (: w (p 0) (bord! w (p 5) (w = f ? fpix npix), move! w (p 1) (p 2) (p 3) (p 4), map! w))
           ((sc = seen 'sc ? 0
              (each (wsallw sh) (wear! sc),
               each (sc-tiles sc) place,
               each (filter (w \ !(any (= w) shown) && peep mapd w 0) (wsallw sh)) hide!,
               each (sc-floats sc) (p \ (place p, x-raise s (fwin (p 0)))),          ; bottom to top
               x-clear-enters s,                                                     ; the crossings this paint caused are not the user's
               focus! f,
               pin seen 'sc sc)),
           ewmh-sync s sh f (st-root st) (wm-tiling st (st-root st))))               ; what a pager reads
       (focus! f) (x-focus s (f ? f root), x-flush s)                                ; nothing to focus takes the root: PointerRoot would
                                                                                     ; hand the keys to whatever the pointer sits over

       ; --- pointer drag: 'move or 'resize from start rect g0 and pointer (rx0 ry0); the
       ;     live pointer is at bytes 20/22. other events wait in held, newest first, and are read after the
       ;     drag, but for the pointer's own and w's requests, both stale by then ---
       (drag-rect mode g0 rx0 ry0 rx ry)
        (: dx (rx - rx0) dy (ry - ry0)
           (mode @ 'move [(g0 0 + dx) (g0 1 + dy) (g0 2) (g0 3)]
            [(g0 0) (g0 1) (mx2 40 (g0 2 + dx)) (mx2 40 (g0 3 + dy))]))
       (drag-stale? w e) (4 <= ev-code e <= 8 || (ev-code e = 23 && ev-window e = w))
       (drag mode w g0 rx0 ry0 held)
        (x-next s @ e
           (? !e g0                                                                 ; display gone: keep the start rect
              (ev-code e = 6) (: pkt (ev-raw e)                                     ; MotionNotify: reconfigure live
                                    g1 (drag-rect mode g0 rx0 ry0 (u16 pkt 20) (u16 pkt 22))
                                    (move! w (g1 0) (g1 1) (g1 2) (g1 3), x-flush s,
                                     drag mode w g0 rx0 ry0 held))
              (ev-code e = 5) (x-unread s (rev held), ev-raw e @ pkt (drag-rect mode g0 rx0 ry0 (u16 pkt 20) (u16 pkt 22)))       ; ButtonRelease: settle
              (drag mode w g0 rx0 ry0 (drag-stale? w e ? held (ev-raw e . held)))))

       ; --- an event taken: the step decides, the scene is painted, the acts are done. -> the state, or () to stop ---
       (feed st ev) (: r (wm-step cf st ev) st2 <r
                       (paint st2, foldl (x \ a \ (two? x ? (do-act x a))) st2 <>r))
       (note st ev) (line ("lux: " + show ev), feed st ev)                           ; one worth a line in the log
       (do-act st a)
        (a @ ['close w] (x-has-atom s w "WM_PROTOCOLS" "WM_DELETE_WINDOW" ? (x-wmdel s w) (x-kill s w),   ; ask first: KillClient takes the
                         x-flush s, line ("lux: close " + show w), st)               ; whole client; DestroyNotify does the eviction
             ['tell w] (tell! w, x-flush s, st)
             ['warp x y] (x-warp s root x y, x-flush s, st)
             ['refocus] (focus! (wm-focus cf st), st)
             ['rescreen] (rescreen st)
             ['spawn argv] (spawn argv @ p (line ("lux: spawn " + (<argv + " " + show p)), st))
             ['exec argv] (line "lux: exec -- abdicating", exec argv, st)            ; returns only on failure
             ['restart] (line ("lux: restart -- exec, pid " + show (getpid 0)),      ; restart in place: exec the original argv (execvp, so love
                         exec (lux-argv ()),                                         ; re-resolves off PATH -- an upgraded binary lands first try,
                         exec [(lux-self ())],                                       ; and a dev pile of -l modules re-runs whole; exec'ing
                         exec [(selfpath 0) (lux-self ())],                          ; the seat path would pin a deleted build forever). the
                         line "lux: restart failed", st)                             ; cloexec'd socket drops, the redirect releases, the new
             ['quit] (line "lux: quit", ())                                          ; generation adopts the survivors
             st)
       (rescreen st)                                                                 ; read the screens again
        (feed st ['screens (monitors (st-root st)) (pointer ())] @ st2
           (wsvis (st-sh st2) = wsvis (st-sh st) ? 0 (line ("lux: screens " + show (wsvis (st-sh st2)))), st2))

       ; --- the repl gate: publish the snapshot, drain (lux!) changes; a scare's answer is
       ;     not a 3-list, so it is refused like any other bad change ---
       (repl st)
        (: q (pull lux-cell 'q ()) old [(st-sh st) (st-lays st) (st-hist st)]
           new (foldl (acc \ f \ (f acc @ r
                                     (two? r && 3 = #r && wssane? <r ? r
                                        (line "lux: change refused", acc))))
                      old (two? q ? (rev q) ()))
           st2 (new = old ? st (line ("lux: changed x" + show #q), feed st ('repl . new)))
           (pin lux-cell 'st [(st-sh st2) (st-lays st2) (st-hist st2)], st2))        ; after the drain, so a moor read sees the change

       ; --- a window's first MapRequest: its facts, asked while it is still the root's child ---
       (meet st w)
        (: strut (ewmh-strut s w) p (pointer ()) g (x-getgeom s w)
           sh (wm-point (st-sh st) p) r (wsrectof sh (wscur sh))                     ; a new window lands where the pointer is
           how (manage-window (lux-cfg 'manage) (mg-ctx s w r g) (admit (wsrescreen (sheaf '(1)) [r]) w) @ one   ; the hook's answer, off a
                  (? !(wsknownw? one w) 'ignore (wsfloating? one w) (wsrect one w) 'tile))   ; sheaf of this window alone
           (how = 'ignore ?
              (x-cwa-events s w 4194304, x-map s w,                                  ; PropertyChange: a dock may move its strut later. mapped raw:
               note st ['map w how () strut () p] @ st2                              ; a desktop under everything, a dock or notification on top
                  (x-has-atom s w "_NET_WM_WINDOW_TYPE" "_NET_WM_WINDOW_TYPE_DESKTOP" ? (x-lower s w) (x-raise s w),
                   x-flush s, st2))
              (take! w g, note st ['map w how (x-transient s w) strut (kind-of w) p])))
       (take! w g) (wm-state! w 1,                                                   ; the ICCCM stamp: a restart finds us even hidden
                    pin worn w (ours (x-getprop-atoms s w a-state)),
                    watch w,
                    frame! w g)

       ; --- an X event -> the state after it, () to stop ---
       (answer st e)
        (: code (ev-code e) win (ev-window e) pkt (ev-raw e) sh (st-sh st)
           (known w) (wsknownw? sh w)
           (? (code = 0)                                                             ; an X error. the code alone names neither the request
              (line ("lux: X error " + show (ev-detail e) +                          ; nor the resource, so a window that died between its
                       " req " + show (pkt 10) + "." + show (u16 pkt 8) +            ; unmap and our delprop reads exactly like a real bug
                          " id " + show (u32 pkt 4)), st)
              (code = 20) (known win ? (note st ['map win 'tile () () () ()])        ; MapRequest: a known window's is its way out of a
                                       (meet st win))                                ; minimize, and nothing else
              (code = 19) (win = wm-focus cf st ? (focus! win, st) st)               ; MapNotify: focus if it's the top
              (code = 17) (unled! win, unframe! win 0, note st ['gone win])          ; DestroyNotify
              (code = 18)                                                            ; UnmapNotify: xmonad's waitingUnmap rule. Our own hides echo
              (? !(known win) st                                                     ; back counted (the owed ledger); a synthetic (send-event bit
                 (: syn (127 < <pkt) p (peep owed win 0)                             ; on the raw byte) is a withdraw (ICCCM 4.1.4) -- and so is a
                    (!syn && 0 < p ?                                                 ; real one we're owed no echo for: the client unmapped it,
                       (pin owed win (p - 1), st)                                    ; courtesy synthetic or not
                       (x-delprop s win (x-intern s "WM_STATE"),                     ; unstamp: a restart must not re-adopt the withdrawn
                        x-unmap s win,                                               ; (the tray ghost). a paint in the event gap may have re-mapped
                        unframe! win 1,                                              ; it (telegram's media viewer): withdrawn means unmapped, and
                        unled! win,                                                  ; back to the root as it came; a re-map is a fresh MapRequest
                        note st ['gone win]))))
              (code = 7)                                                             ; EnterNotify: focus follows the pointer, normal crossings only:
              (? (pkt 30 != 0 || ev-detail e = 2) st                                 ; mode Grab/Ungrab or detail Inferior is no real entry. the
                 (feed st ['enter (u32 pkt 12)]))                                    ; window is the event field, byte 12
              (code = 4)                                                             ; ButtonPress via the sync grab: mod+drag moves or resizes a
              (: w (u32 pkt 12) btn (ev-detail e)                                    ; float (xmonad mouseBindings); a plain click focuses
                 (? !(ev-state e & (lux-cfg 'mod) && known w) (x-replay s, x-flush s, feed st ['enter w])   ; the app has the click too
                    (btn = 2) (x-allow-async s, x-flush s, note st ['master w])      ; mod+btn2: the clicked window to master
                    (: g0 (geom w)
                       _ (x-focus s w) _ (x-raise s (fwin w))
                       _ (x-grabptr s w) _ (x-allow-async s) _ (x-flush s)           ; capture motion, thaw the sync freeze without replaying
                       gf (drag (btn @ 1 'move 'resize) w g0 (u16 pkt 20) (u16 pkt 22) ())
                       (x-ungrabptr s, x-flush s, note st ['drag w gf]))))
              (code = 2)                                                             ; KeyPress: the table answers
              (: stm (ev-state e & kmodmask)
                 (afind (r \ <r = stm && <>r = ev-detail e) (ktab ()) @ hit
                    (two? hit ? (note st ['act (hit 2)]) st)))
              (code = 34)                                                            ; MappingNotify: the keyboard/modifier map changed under us
              (pkt 4 = 2 ? st                                                        ; (a replug, setxkbmap, xmodmap) -- stale keycodes would
                 (: _ (x-ungrabkeys s root) tab (keys-resolve ())                    ; leave every grab dead; pointer mapping (2) is not ours
                    (pin ktabc 0 tab, keys-grab tab,
                     line ("lux: mapping changed -- regrabbed " + show #tab), st)))
              (rr && (code = <>rr || code = <>rr + 1)) (rescreen st)                 ; RRScreenChangeNotify / RRNotify: the monitors moved
              (code = 22)                                                            ; ConfigureNotify: the root's is randr reshaping the screen
              (: r [0 0 (u16 pkt 20) (u16 pkt 22)]                                   ; (a rotation, a mode, a hotplug); a child's is noise
                 (win = root && r != st-root st ? (rescreen (note st ['root r])) st))
              (code = 28)                                                            ; PropertyNotify (window@4, atom@8): a panel changing outputs
              (: w (u32 pkt 4) a (u32 pkt 8)                                         ; rewrites its strut in place, never remapping
                 (a = ewmh-atom "_NET_WM_STRUT_PARTIAL" || a = ewmh-atom "_NET_WM_STRUT" ?
                    (note st ['strut w (ewmh-strut s w)]) st))
              (code = 23)                                                            ; ConfigureRequest: a tile is told its real place (silence leaves
              (: mask (u16 pkt 26) g (geom win)                                      ; VTE drawing a phantom grid); a float, and a window not yet
                 r [(mask & 1 ? (i16 pkt 16) (g 0)) (mask & 2 ? (i16 pkt 18) (g 1))   ; mapped, gets what it asked -- a client may wait on this
                    (mask & 4 ? (u16 pkt 20) (g 2)) (mask & 8 ? (u16 pkt 22) (g 3))]   ; before mapping (deny = no MapRequest, the 1x1 deadlock)
                 (known win && !(wsfloating? sh win) ? 0 (move! win (r 0) (r 1) (r 2) (r 3), x-flush s),
                  known win ? (feed st ['ask win r]) st))
              (code = 33) (message st (ewmh-cm-win pkt) (ewmh-cm-type pkt) (ewmh-cm-d0 pkt) [(ewmh-cm-d1 pkt) (ewmh-cm-d2 pkt)])
              st))
       (message st w ty d0 ds)                                                       ; ClientMessage: EWMH requests ride SendEvent to the root
        (: (is nm) (ty = ewmh-atom nm) (names l) (any (d \ any (= d) l) ds)
           (? (is "_NET_WM_STATE") (? (names [a-full]) (note st ['state w d0 'full])
                                      (names a-max) (note st ['state w d0 'max])     ; either axis reads as "maximize"
                                      st)
              (is "WM_CHANGE_STATE") (d0 = 3 ? (note st ['minimize w]) st)           ; ICCCM iconify
              (is "_NET_CLOSE_WINDOW") (note st ['close w])
              (is "_NET_CURRENT_DESKTOP") (note st ['view (d0 + 1)])                 ; a pager switches the desktop
              (is "_NET_WM_DESKTOP") (note st ['send w (d0 + 1)])                    ; a pager drags a window to another
              (is "_NET_ACTIVE_WINDOW") (note st ['activate w d0])
              st))

       (loop st0)
        (: st (repl st0)
           _ (glean 0)                                                               ; glean one spawned zombie home, if any
           e (x-next s)
           (? !e (line "lux: display gone")
              (answer st e @ st2 (two? st2 ? (loop st2) 0))))

       ; adopt the windows already mapped before we grabbed the redirect (closes the startup race; survives a restart-in-place)
       (furniture? w) (x-has-atom s w "_NET_WM_WINDOW_TYPE" "_NET_WM_WINDOW_TYPE_DESKTOP" ||     ; desktops and docks are furniture, never clients
                          x-has-atom s w "_NET_WM_WINDOW_TYPE" "_NET_WM_WINDOW_TYPE_DOCK")
       (ghostly? w) (two? (x-getprop-atoms s w (x-intern s "WM_STATE")))             ; the last generation's stamp: managed then, maybe hidden now
       ; LUX_SWEEP_DELAY, test-only: milliseconds to wait before the sweep reads the tree
       sweep-wait (: v (getenv "LUX_SWEEP_DELAY") w (0 < #v ? (gem v) 0)
                      (w && 0 < w ? w 0))
       _ (0 < sweep-wait ? (line ("lux: sweep delayed " + show sweep-wait), rest sweep-wait))
       ; one query for both reads below; () is a failed round trip, not an empty root
       tree (x-querytree s root)
       _ (atom? tree ?  (line "lux: QueryTree FAILED at startup -- the stream is garbled, adopting nothing"))
       ; LUX_SWEEP_MISS=1, test-only: the first sweep sees an empty tree, as a lost race
       ; leaves it; resweep below must recover
       twins (? ("1" = getenv "LUX_SWEEP_MISS") (line "lux: sweep MISSED (forced)", ())
                (two? tree) <>tree ())
       kids (filter (nil? * furniture?)
                    (filter (w \ x-manageable? s w || ghostly? w) twins))
       st0 (with-struts (wm-new (sheaf (lux-cfg 'tags)) [0 0 wpx hpx])               ; a pre-existing dock's strut still shrinks the rect
                        (filter (p \ two? <>p) (map (w \ [w (ewmh-strut s w)]) twins)))
       _ (map (w \ furniture? w ? (x-cwa-events s w 4194304) 0) twins, x-flush s)   ; and follows the dock's later moves (PropertyChange)
       (adopt-tag w) (: d (x-getprop-atoms s w (x-intern s "_NET_WM_DESKTOP"))       ; the last generation wrote each window's tag on the window
                        t (two? d ? (1 + <d) 1)                                    ; (floats wear their HOME tag too, so they come back to it,
                        (0 < t && #(lux-cfg 'tags) >= t ? t 1))                 ; tiled; out of range -> tag 1)
       ; admit a batch: each on its tag, its states read, its mouse wired, the map ledger seeded, painted
       (take-in st ws tag)
        (: sh (foldl (ss \ w \ wsview (admit (wsview ss (adopt-tag w)) w) <(lux-cfg 'tags)) (st-sh st) ws)
           own (filter (p \ <>p) (map (w \ [w (x-transient s w)]) ws))
           _ (each ws (w \ (: up (x-manageable? s w) (up ? (pin mapd w 1) 0, take! w (x-getgeom s w)))))
           st2 (feed (with-owners (with-sh st sh) (own + st-owners st)) '(adopted))
           (each ws (w \ any (= w) (sc-shown (wm-scene cf st2)) ? 0 (x-unmap s w)), x-flush s,   ; on a hidden tag: unmapped, or it lingers painted
            line (tag + show ws), st2))
       st1 (rescreen st0)                                                             ; the screens, before any window lands
       st2 (two? kids ? (take-in st1 kids "lux: adopted ") st1)
       ; look again: an already-mapped window gets no MapRequest, so a sweep that ran before
       ; the server settled would lose it for good. stops at the first pass that finds nothing
       (adoptable sh ws) (filter (w \ !(wsknownw? sh w) &&
                                      !(furniture? w) &&
                                      (x-manageable? s w || ghostly? w)) ws)
       (resweep st n)
        (n < 1 ? st
           (: _ (rest 40)
              t2 (x-querytree s root)
              fresh (two? t2 ? (adoptable (st-sh st) <>t2) ())                       ; a failed query adds nothing
              (two? fresh ? (resweep (take-in st fresh "lux: adopted late ") (n - 1)) st)))
       st3 (resweep st2 4)
       _ (twirl (u \ lux-moor (lux-sock ())) 0)                                   ; the repl moor: its own task, its own sockets
       _ (loop st3)
       _ (close s)
       _ (line "lux: done")
       (quit 0)))                                                                    ; the shebang's -l makes this file a preload: falling off
                                                                                    ; the end lands in cli's stdin shell and the process never
                                                                                    ; exits, so `exec lux` outlives the wm and the session hangs

; the seat, its own form so the binder above stays body-less: fire lux-main iff `lux` is
; the program word, as the shebang script's -l names it; a raise off /love runs it by name
(: lux-usage "usage: love lux
  the window manager, over the display DISPLAY names; settings ride the nest's etc/lux.l
"
   door (udoor 'lux lux-main lux-usage 1 1)
   _ (cite 'verbs 'enlist 'lux door ())
   s (cite 'verbs 'fire ["lux"])
   (two? s ? (quit (door >s))))
) ; module lux
