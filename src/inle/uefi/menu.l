; src/inle/uefi/menu.l -- the boot menu, love.cmd's program for the firmware's guest. boot.l
; on the volume names the entries; an arrow or a digit picks one, the timeout boots the
; default, and the firmware starts it. an image that returns, or a refused load, comes back to
; the menu with its status. the last row is love's own shell.
;
; boot.l, its forms read as data:
;   (timeout 5)                        seconds before the default boots, and after a boot that
;                                      comes back, before a reboot; 0 waits for a key
;   (default 0)                        the row the timeout boots, from 0
;   (entry TITLE PATH [CMD [INITRD]])  PATH and INITRD on the boot volume, CMD its LoadOptions;
;                                      either as LABEL:/PATH is a file on the FAT partition
;                                      labelled LABEL, on any disk the kernel has
;   (run TITLE WORD ..)                a row running love's program WORD .. on the console
;   (title "love boot")                the menu's heading
;   (shell "love")                     the shell row's name
;   (saver "pom")                      the menu a box over this lore saver, as greet's login is
;
;
; the menu enlists the verb boot, so a shell it started brings it back by `boot` or `love boot`;
; `boot ROW` boots a row at once, by its digit, its title, or the start of one title alone
;
; read by a law (argv names another file) it only defines; the doors are what it boots through
(borrow '(cli fat saver))
(: ; a text's forms; a torn one ends it
   (bm-forms t) (sound t @ r (two? r ? (<r . bm-forms >r) ()))
   ; a row with no path runs its words, argv, on the console
   bm-shell ["love" () ["pier" "--here"] ()]
   ; boot.l as {'timeout 'default 'title 'rows}, each row [title path cmd initrd], the shell row last
   (bm-conf t)
    (: (add c f)
        (f @ ['timeout (s && charm? s && 0 <= s)] (pin c 'timeout s)
             ['default (i && charm? i && 0 <= i)] (pin c 'default i)
             ['title (s && string? s)] (pin c 'title s)
             ['shell (s && string? s)] (pin c 'shell s)
             ['saver (s && string? s && elem (s @ (b + " " + _) b _ s) saver-names)] (pin c 'saver s)
             ('entry . (e && string? <e && string? <>e))
               (pin c 'rows (c 'rows + [[<e <>e (peep e 2 "") (peep e 3 ())]]))
             ('run . (e && string? <e && two? >e && every string? >e))
               (pin c 'rows (c 'rows + [[<e () >e ()]]))
             c)
       c (foldl add {'timeout 5 'default 0 'title "love boot" 'shell <bm-shell 'rows ()} (string? t ? (bm-forms t)))
       n #(c 'rows)
       (pins c 'rows (c 'rows + [(c 'shell . >bm-shell)]) 'default (c 'default < n ? (c 'default) 0)))

   ; the state: 'cur the row, 'until the timeout's clock or (), 'edit the line being edited or
   ; () and 'at its cursor, 'ew the width it was last wrapped to, 'pick [row cmd] once chosen
   ; or ['reset], 'msg the last boot's word, 'back 1 when the timeout reboots
   (bm-new c msg) {'cur (c 'default) 'until (0 < c 'timeout ? (clock 0 + 1000 * c 'timeout))
                   'edit () 'pick () 'msg msg 'shown ()}
   (bm-left st) (st 'until @ () () u (max 0 ((u - clock 0 + 999) // 1000)))

   (bm-fit s w) (#s <= w ? s (snip s 0 (max 0 w)))
   ; the line being edited as rows of w, each [text col], col the cursor's cell in it or -1;
   ; a cell past the end holds a cursor there. at most k rows, the cursor's among them
   (bm-wrap s at w k)
    (: t (s + " ") n (max 1 w) m ((#t + n - 1) // n) cr (at // n) k (max 1 k)
       (row i) [(snip t (i * n) (min #t (i * n + n))) (i = cr ? (at - i * n) -1)]
       i0 (max 0 (min (m - k) (cr - k + 1)))
       (map row (map (+ i0) ^(min k m))))
   ; the foot's rows, [text col] as bm-wrap's: the countdown, the help, or the line in hand
   (bm-foot st r w k)
    (? (string? (st 'edit))
        (: ew (max 8 w)
           (pin st 'ew ew,
            [["editing \(bm-fit <r (ew - 8)):" -1]] + bm-wrap (st 'edit) (st 'at) ew (k - 2)
              + [[(bm-fit "enter boots, esc leaves, arrows home end move, ^K ^U cut" ew) -1]]))
       (st 'until) [[(st 'back ? "a reboot in \(bm-left st)s, a key waits" "\(<r) in \(bm-left st)s, a key waits") -1]]
       [["arrows or a digit pick, enter boots, e edits the line" -1]])
   ; a row with its cursor's cell lit
   (bm-lit [t col]) (col < 0 ? t (snip t 0 col + sgr 7 (snip t col (col + 1)) + snip t (col + 1) #t))
   (bm-show c st w h) (c 'saver ? (bm-glass c st w h) (bm-plain c st w h))
   (bm-plain c st w h)
    (: rows (c 'rows) cur (st 'cur)
       (row i r) (: s "\(i + 1)  \(bm-fit <r (w - 8))" (i = cur ? (sgr 7 " \(s) ") "  \(s)"))
       (lines i l) (two? l ? (row i <l . lines (i + 1) >l) ())
       ed (string? (st 'edit))                                ; the line in hand has the screen
       foot (map bm-lit (bm-foot st (rows cur) (w - 1) (ed ? (h - 3) (h - 6 - #rows))))
       body ([(c 'title) ""] + (ed ? foot (lines 0 rows + ["" (st 'msg)] + foot)))
       ("\e[H" + catmap (l \ "\(l)\e[K\r\n") (take (h - 1) body) + "\e[J"))
   ; the saver for an h by w screen, made again when the size moves
   (bm-sv c st w h)
    (st 'sv @ (s && s 'r = h && s 'c = w) s
              _ (: s (saver-make (c 'saver) h w (clock 0) ()) (pins s 't0 (clock 0) 'next 0, pin st 'sv s, s)))
   ; the menu as a box at the middle of the saver, its row lit; the whole canvas each frame
   (bm-glass c st w h)
    (: rows (c 'rows) cur (st 'cur) s (bm-sv c st w h)
       ed (string? (st 'edit))
       foot (map ([t col] \ [t 0 col]) (bm-foot st (rows cur) (min 76 (w - 6)) (ed ? (h - 6) (h - 8 - #rows))))
       ls ([[(c 'title) 0 -1] ["" 0 -1]]
           + (ed ? foot (map (i \ ["\(i + 1)  \((rows i) 0)" (i = cur) -1]) ^#rows
                         + [["" 0 -1] [(st 'msg) 0 -1]] + foot)))
       bw (min w (4 + foldl (a \ l \ max a #<l) 0 ls)) bh (min h (#ls + 2))
       y0 ((h - bh) // 2) x0 ((w - bw) // 2)
       (lay put) (: blank (string (map (_ \ 32) ^bw))
                    _ (each ^bh (j \ put (y0 + j) x0 blank 252 236))
                    (each ^(bh - 2) (j \ ls j @ [t hi col]
                       (: u (bm-fit t (bw - 4))
                          (hi ? (put (y0 + 1 + j) (x0 + 1) (" " + u + snip blank 0 (bw - 3 - #u)) 236 252)
                              (: _ (put (y0 + 1 + j) (x0 + 2) u 252 236)
                                 (0 <= col < #u ? (put (y0 + 1 + j) (x0 + 2 + col) (snip u col (col + 1)) 236 252) 0)))))))
       (pin s 'all 1, saver-over s (clock 0 - s 't0) lay))

   ; the line in hand as s, the cursor at a, held to it
   (bm-ed st s a) (pins st 'edit s 'at (max 0 (min #s a)))
   ; a key; the first one stops the timeout. editing, the cursor moves by arrows, home and end
   ; (^A ^E), a row of the wrap by up and down; backspace and delete take a byte, ^K the rest,
   ; ^U what is before it
   (bm-step c st k)
    (: rows (c 'rows) n #rows cur (st 'cur) e (st 'edit) a (st 'at) ew (peep st 'ew 70)
       (go i) (pin st 'cur ((i % n + n) % n))
       (pick i cmd) (pin st 'pick [(rows i) cmd])
       (pin st 'until (),
        (? (string? e)
            (? (k = 13 || k = 10) (pick cur e)
               (k = 27) (pins st 'edit () 'at ())
               (k = 127 || k = 8) (? (0 < a) (bm-ed st (snip e 0 (a - 1) + snip e a #e) (a - 1)) st)
               (k = -4) (bm-ed st (snip e 0 a + snip e (min #e (a + 1)) #e) a)
               (k = 11) (bm-ed st (snip e 0 a) a)
               (k = 21) (bm-ed st (snip e a #e) 0)
               (k = -1) (bm-ed st e (a - 1))
               (k = -2) (bm-ed st e (a + 1))
               (k = -5 || k = 1) (bm-ed st e 0)
               (k = -6 || k = 5) (bm-ed st e #e)
               (k = -8) (bm-ed st e (a < ew ? a (a - ew)))
               (k = -9) (bm-ed st e (a + ew <= #e ? (a + ew) a))
               (32 <= k <= 126) (bm-ed st (snip e 0 a + string k + snip e a #e) (a + 1))
               st)
          (? (k = -8 || k = 107) (go (cur - 1))
             (k = -9 || k = 106) (go (cur + 1))
             (k = 13 || k = 10) (pick cur ((rows cur) 2))
             (k = 101 && !(nil? ((rows cur) 1))) ((rows cur) 2 @ l (bm-ed st l #l))
             (49 <= k <= 57 && k - 49 < n) (pick (k - 49) ((rows (k - 49)) 2))
             st))))
   ; the timeout picks the default, or after a boot that came back the reboot; a frame is
   ; wanted when the seconds shown move
   (bm-tick c st)
    (: s (bm-left st)
       (? (s = 0) (pin st 'pick (st 'back ? ['reset] [((c 'rows) (c 'default)) ((c 'rows) (c 'default) 2)]), 1)
          (s != st 'shown) (pin st 'shown s, 1)
          (bm-due st)))
   ; a saver's step due, at its own rate
   (bm-due st)
    (st 'sv @ () 0
              s (: now (clock 0) (s 'next <= now ? (pin s 'next (now + 1000 // peep (s 'd) 'fps 10), 1) 0)))

   ; the choice through the doors: 'read a path's bytes or (), 'boot path cmd initrd (()
   ; none) its status, 'shell argv a program on the console. answers the menu's next word
   (bm-boot d p)
    (: r <p cmd <>p t <r path (r 1) rd (r 3)
       (? (nil? path) ((d 'shell) cmd, "")
          (: bytes (string? rd ? ((d 'read) rd))
             (? (string? rd && nil? bytes) "\(t): no \(rd)"
                ((d 'boot) path cmd bytes @ s
                  (? (s <= -1000) "\(t): the firmware refused \(path), status \(-1000 - s)"
                     (s < 0) "\(t): \(path) failed, \(s)"
                     "\(t) returned \(s)"))))))

   ; a visit's state: the first runs the timeout to the default; one after a boot that came
   ; back runs it to a reboot, so a pc whose own loader chained here is back there unattended
   (bm-visit c msg first)
    (: st (bm-new c msg)
       (? first st (msg != "") (pin st 'back 1) (pin st 'until ())))
   ; the visit's choice through the doors: a reboot, or a boot and the next visit
   (bm-after c d st)
    (st 'pick @ ['reset] ((d 'reset) ())
                p (bm-run c d (bm-boot d p) 0))
   ; one visit to the menu, then its choice
   (bm-run c d msg first)
    (: st (bm-visit c msg first)
       (stage-run {'show (w \ h \ bm-show c st w h) 'step (bm-step c st) 'over? (_ \ two? (st 'pick))
                   'tick (_ \ bm-tick c st) 'every 100 'modes ['hide]},
        (two? (st 'pick) ? (bm-after c d st))))
   ; no boot.l, or one naming nothing, is the shell alone
   (bm-main d)
    (: c (bm-conf ((d 'read) "/boot.l"))
       (#(c 'rows) = 1 ? ((d 'shell) (bm-shell 2)) (bm-run c d "" 1)))
   (bm-words ws) (foldl (a \ x \ (a = "" ? x (a + " " + x))) "" ws)
   ; a row by the words of a shell's line: its digit, its title, or a start only one title has
   (bm-find c ws)
    (: rows (c 'rows) n #rows
       w (bm-words ws)
       k <(sound w)
       (pre r) (#w <= #<r && snip <r 0 #w = w)
       (? (charm? k && 1 <= k <= n && show k = w) (rows (k - 1))
          (w = "") ()
          (filter (r \ <r = w) rows @ (r . _) r
             (filter pre rows @ [r] r ()))))
   ; the verb boot: the menu again, no timeout, a key waits; with words, that row booted. a
   ; boot that comes back says why and answers 1
   (bm-verb d as)
    (: c (bm-conf ((d 'read) "/boot.l"))
       (? (atom? as) (bm-run c d "" 0, 0)
          (bm-find c as @
             () (say err "boot: no row \(bm-words as) among: \(catmap (r \ "\n  \(<r)") (c 'rows))\n", 1)
             r (bm-boot d [r (r 2)] @ m (m = "" ? 0 (say err "boot: \(m)\n", 1))))))
   (bm-enlist d) (cite 'verbs 'enlist 'boot (bm-verb d) ())

   ; LABEL:/PATH as [LABEL "/PATH"], else ()
   (bm-split p) (string? p ? (p @ ((l && 0 < #l && !(has? l "/")) + ":/" + r) [l ("/" + r)] ()))
   ; a file off the FAT partition labelled l, the first disk that has one -> [bytes uid] | (),
   ; uid the partition's own GUID, which tells the firmware where an image came from
   (bm-part-read l p)
    (: (go d) (d < 16 ?
                (: dev (fat-disk d)
                   q (two? dev ? (gpt-find dev l))
                   f (two? q ? (fat-mount (gpt-dev dev q)))
                   r (tablet? f ? (fat-read f p))
                   (two? r ? [<>r (q 4)] (go (d + 1)))))
       (go 0))
   (bm-doors _)
    {'read (p \ bm-split p @ [l q] <(bm-part-read l q) (efi-read p))
     'boot (p \ cmd \ rd \ (bm-split p @ [l q] (bm-part-read l q @ [img u] (kexec-image [img u q] cmd rd) _ -2)
                                (nil? rd ? (kexec p cmd) (kexec-initrd p cmd rd))))
     'reset (_ \ reset 0)
     'shell (argv \ k-prog argv @ pr (two? pr ? (trap (_ \ <pr >pr) () (a \ b \ 0))))})

(peep argv 1 "" @ (_ + "uefi/menu.l") (bm-doors () @ d (bm-enlist d, bm-main d)) 0)
