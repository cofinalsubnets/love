; roster -- the bake's roster by unit: which apps past kore's table this image bakes and which
; it leaves on /love, and a bake from the carried source that leaves some out or takes carried
; ones in. the provenance is the verbs module's, laid by the cat's marks; a left-out unit's
; verbs stay as stubs that raise it at the first call, and a verb miss on its name raises it,
; so leaving one out trades its start for its bytes. rt/ISA is the C runtime mooncc links for
; that isa: carried, a link takes it from the binary; left out, it compiles into the cache.
;   love bake --list                                   the units, baked, left out or part
;   love bake [--with U,..] [--without U,..] [-o OUT]
;   love bake --pick [-o OUT]                          the same bake, chosen on a checklist
; main.c hands these to the bake verb; a plain bake stays its own
; a unit's needs are the units whose modules its files borrowed as the bake read them
(module '(roster roster-main roster-units roster-needs roster-lay roster-map pick-new pick-step pick-flags pick-args pick-frame)
(borrow '(posix cli))
(: V (cite 'verbs)
   kore "src/apps/kore/kore.l"
   (fs _) (rev (V 'ros 'files))                     ; (path . baked) in cat order
   (unit x) (V 'unit <x)
   ; kore's table names every applet's main, so what it and the files ahead of it hold stays
   (cut l h) (l @ () [h ()]
                  (x . r) (<x = kore ? [(x . h) r] (cut r (x . h))))
   (roster-units _)
    (cut (fs ()) () @ [h t]
       (: H (foldl (s \ x \ pin s (unit x) 1) {} h)
          (foldl (a \ x \ (unit x @ u (H u || elem u a ? a (a + [u])))) () t)))
   (ufiles u) (filter (x \ unit x = u) (fs ()))
   ; carry: left out by default (the Makefile's carryfiles); part: some files baked
   (state u) (: fs (ufiles u)
                (? (all (f \ >f = 1) fs) "baked "
                   (all (f \ >f = 0) fs) (all (f \ V 'carried <f) fs ? "carry " "left  ")
                   "part  "))
   (named T u) (sort (filter (k \ (T k @ p (string? p && V 'unit p = u))) (keys T)))
   (slurp1 p) (open ("/love/" + p) "r" @ q (hot? q ? (slurp q @ t (close q, t)) ""))
   (roster-needs u us) (filter (w \ elem w us) (V 'need u))
   ; a left-out file's lazy args: path, verbs, modules, and on its unit's first file its needs
   (lazy-args seen nd md p) (: (q l) ("'" + show l) (ks T) (map show (sort (filter (k \ T k = p) (keys T))))
                               "\(show p) \(q (ks (V 'prov))) \(q (md p (ks (V 'mods)))) \(q (unit p @ u (seen u ? () (pin seen u 1, nd u))))")
   ; the cat: each file baked? keeps behind its mark, each other a lazy form. it ends as make's
   ; does, the glaze's recorded source dropped
   (roster-lay o baked? us)
    (: seen {}
       (one x) (baked? x ? (say o "\n(cite 'verbs 'mark \(show <x))\n", say o (slurp1 <x))
                  (say o "\n(cite 'verbs 'lazy \(lazy-args seen (u \ roster-needs u us) (p \ ms \ ms) <x))\n"))
       (each (fs ()) one,
        each (sort (keys (V 'carried))) (p \ say o "\n(pin (cite 'verbs 'carried) \(show p) 1)\n"),
        say o "\n(cite 'verbs 'mark ())\n",
        say o "\n(cite 'glaze 'srcdrop ())\n"))
   ; the whole roster left out, one form, for a run with no image (verbs' read-map): src/tools/roster.map.
   ; an open module, (module 'm ..) over several files, is the image's at its first, so a unit
   ; also needs each unit whose files open a module it borrows
   (opened t) (t @ (_ + "(module '" + r) (<(split ")" <(split "\n" <(split " " r))) @ n (0 < #n && n 0 != 40 ? (n . opened r) (opened r))) ())
   (roster-map o) (: us (uniq (map unit (fs ()))) seen {}
     op (foldl (\ t x (foldl (\ t n (pin t n (unit <x . peep t n ()))) t (opened (slurp1 <x)))) {} (fs ()))
     (nd u) (uniq (roster-needs u us + filter (w \ w != u && elem w us) (catmap (m \ peep op (show m) ()) (V 'uses u))))
     (say o "(: L (cite 'verbs 'lazy)\n   (\(join ",\n    " (map (x \ "L " + lazy-args seen nd (p \ ms \ sort (uniq (ms + opened (slurp1 p)))) <x) (fs ()))),\n    pins (cite 'verbs 'carried)\(join "" (map (p \ "\n      \(show p) 1") (sort (keys (V 'carried)))))))\n"))
   (die s) (say err ("bake: " + s + "\n"), 2)
   (commas s) (filter (w \ 0 < #w) (split "," s))
   ; --- the C runtimes: rt/ISA, carried or not, the table's packed bytes for each carried
   M (cite 'moon)
   (rt? u) (starts? u "rt/")
   rt-units (map (i \ "rt/" + i) (M 'rt-isas))
   (rt-isa u) (snip u 3 #u)
   (rt-now _) ((cite 'tree 'runtime-ar) 1 @ l (two? l ? l ()))
   (rt-has u) (any (e \ <e = rt-isa u) (rt-now ()))
   (rt-size u) (: (go l) (? (atom? l) 0 (<l 0 = rt-isa u) (<l 1) (go >l)) (go (rt-now ())))
   ; the isas a bake carries, the host's first when it is among them: it is the base
   (rt-order us) (: is (map rt-isa (filter (u \ elem u us) rt-units)) h (show love-arch)
                    (elem h is ? (h . filter (i \ i != h) is) is))
   ; a picked set unlike the carried one, laid to a file beside dst for --rt; () for none
   (rt-lay us dst)
    (: now (filter rt-has rt-units)
       (sort us = sort now ? ()
          (: f (dst + ".rt." + show (getpid 0))
             t (M 'rtpack (rt-order us))
             (? !(string? t) 'fail
                (: o (open f "w") (hot? o ? (say o t, close o, f) 'fail))))))
   (list-units _)
    (: us (roster-units ())
       w (foldl (a \ u \ max a #u) 0 (us + rt-units))
       (each us (u \ (: ns (roster-needs u us) vs (map show (named (V 'prov) u))
                        (puts (u + " " * (w + 1 - #u) + state u
                               + join " " vs + (two? ns ? "  (needs " + join " " ns + ")" "") + "\n")))),
        each rt-units (u \ puts (u + " " * (w + 1 - #u) + (rt-has u ? ("baked " + kb (rt-size u)) "left") + "\n")),
        flush out, 0))
   (bake as)
    (: us (roster-units ())
       (opts a t) (a @ () t
                     ("--with" . w . r)    (opts r (pin t 'with (t 'with + commas w)))
                     ("--without" . w . r) (opts r (pin t 'without (t 'without + commas w)))
                     ("-o" . o . r)        (opts r (pin t 'o o))
                     (x . _)               (pin t 'bad x))
       t (opts as {})
       odd (filter (u \ !(elem u (us + rt-units))) (t 'with + t 'without))
       ; a file stays as it is unless its unit is named
       (baked? x) (unit x @ u (elem u (t 'with) ? 1 (elem u (t 'without) ? 0 (>x = 1))))
       keep (filter (u \ any baked? (ufiles u)) us)
       miss (catmap (k \ map (d \ [k d]) (filter (d \ !(elem d keep)) (roster-needs k us))) keep)
       me (selfpath 0)
       dst (t 'o || me)
       cat (dst + ".roster." + show (getpid 0) + ".l")
       rts (filter (u \ elem u (t 'with) || (rt-has u && !(elem u (t 'without)))) rt-units)
       (? (t 'bad) (die "unknown option \(t 'bad)\nusage: love bake [--with U,..] [--without U,..] [-o OUT]")
          (two? odd) (die "no unit \(<odd): `love bake --list` lists them")
          (two? miss) (<miss @ [k d] (die "\(k) needs \(d): leave both out, or keep \(d)"))
          (: o (open cat "w")
             rf (rt-lay rts dst)
             (? !(hot? o) (die "cannot write \(cat)")
                (rf == 'fail) (unlink cat, die "the picked runtimes would not lay")
                (: _ (roster-lay o baked? us, close o)
                   r (spawn ([me "bake" "-l" cat] + (rf ? ["--rt" rf] ()) + (t 'o ? ["-o" (t 'o)] ())) @ p
                        (charm? p && 0 <= p ? (wait p) 127))
                   (unlink cat, rf && unlink rf, charm? r ? r 1))))))
   ; --- the picker: the units on a checklist, its answer the bake's flags. a unit is on (1),
   ; off (0), or 'p, a part unit as it stands. its cost: about its source, baked; a runtime's
   ; its packed bytes, known once carried
   (srcb x) (stat ("/love/" + <x) @ s (two? s ? <s 0))
   (now u) (rt? u ? (rt-has u) (state u @ "baked " 1 "part  " 'p 0))
   (pick-new _)
    (: fu (roster-units ())
       us (fu + rt-units)
       (each1 f) (foldl (t \ u \ pin t u (f u)) {} us)
       ; [unbaked baked] bytes
       (src u) (? (rt? u) [0 (rt-size u)]
                  (: fs (ufiles u) (bs b) (net (map srcb (filter (x \ >x = b) fs))) [(bs 0) (bs 1)]))
       (pins {} 'us us 'cur 0 'top 0 'msg "" 'go 0 'over 0
                'ns (each1 (u \ rt? u ? () (roster-needs u fu))) 'at (each1 now) 'on (each1 now) 'src (each1 src)))
   (kept pk u) (pk 'on u != 0)
   ; on takes along what it needs, off what needs it, each through the needs of the rest.
   ; a part unit turns whole, then off, then back as it stands
   (pick-flip pk u)
    (: c (pk 'on u) on (c = 0)
       (back w) (pk 'at w = 'p ? 'p 1)
       (next w) (on ? (pk 'ns w) (filter (k \ elem w (pk 'ns k)) (pk 'us)))
       (cl s w) (elem w s ? s (foldl cl (w . s) (next w)))
       more (filter (w \ w != u && (on ? !(kept pk w) (kept pk w))) (rev (cl () u)))
       (c = 'p ? (pins (pk 'on) u 1, pin pk 'msg "")
          (each (u . more) (w \ pin (pk 'on) w (on ? (back w) 0)),
           pin pk 'msg (two? more ? ("\(u) takes " + join " " more + (on ? " in" " out")) ""))))
   (pick-flags pk)
    (: (sel f) (filter f (pk 'us))
       [(sel (u \ pk 'on u = 1 && pk 'at u != 1)) (sel (u \ pk 'on u = 0 && pk 'at u != 0))])
   (pick-args f) ((two? <f ? ["--with" (join "," <f)] ()) + (two? <>f ? ["--without" (join "," <>f)] ()))
   ; the binary's move in bytes: the unbaked source a --with takes in, the baked a --without
   ; drops; a runtime taken in is unknown until laid
   (pick-delta pk) (: f (pick-flags pk) s (pk 'src)
                      (net (map (u \ <(s u)) <f) - net (map (u \ <>(s u)) <>f)))
   (pick-step pk c)
    (: n #(pk 'us) i (pk 'cur)
       (? (c = 106 || c = -9) (pin pk 'cur (min (n - 1) (i + 1)))
          (c = 107 || c = -8) (pin pk 'cur (max 0 (i - 1)))
          (c = 103 || c = -5) (pin pk 'cur 0)
          (c = 71 || c = -6) (pin pk 'cur (n - 1))
          (c = 32) (pick-flip pk (pk 'us i))
          (c = 13 || c = 10) (pins pk 'go 1 'over 1)
          (c = 113 || c = 27) (pin pk 'over 1)
          pk))
   (kb n) (show ((n + 512) // 1024) + "K")
   (lpad k s) (" " * max 0 (k - #s) + s)
   (pick-frame pk w h)
    (: us (pk 'us) n #us i (pk 'cur) b (max 1 (h - 4))
       top (? (i < pk 'top) i (pk 'top + b <= i) (i - b + 1) (pk 'top))
       _ (pin pk 'top top)
       nw (foldl (a \ u \ max a #u) 0 us)
       (cut s) (snip s 0 (min w #s))
       (row k) (: u (us k) c (pk 'on u) s (pk 'src u) ns (pk 'ns u)
                  t (" " + (c @ 1 "[x]" 0 "[ ]" "[~]") + (c = pk 'at u ? " " "*") + u
                     + " " * (nw + 1 - #u)
                     + (? !(rt? u) (lpad 6 (kb (<s + <>s)) + " src")
                          (0 < <>s) (lpad 6 (kb <>s) + " packed")
                          "     ? compiles once")
                     + (two? ns ? ("  needs " + join " " ns) ""))
                  (k = i ? ("\e[7m" + cut t + "\e[0m\e[K") (cut t + "\e[K")))
       ks (filter (k \ k < n) (map (+ top) ^b))
       rows (map row ks + map (_ \ "\e[K") ^(b - #ks))
       f (pick-flags pk)
       cmd (two? <f || two? <>f ? ("love bake " + join " " (pick-args f)) "the roster as it stands")
       d (pick-delta pk)
       nr #(filter (u \ rt? u && pk 'on u = 1 && pk 'at u != 1) us)
       foot ("the binary ~" + (d < 0 ? "-" "+") + kb (abs d) + " against this one"
             + (0 < nr ? (", and " + show nr + " runtime" + (nr = 1 ? "" "s") + " to pack") ""))
       ("\e[H\e[7m" + cut "love bake --pick: space flips, enter bakes, q leaves" + "\e[0m\e[K\r\n"
        + join "\r\n" rows + "\r\n" + cut cmd + "\e[K\r\n" + cut (pk 'msg) + "\e[K\r\n" + cut foot + "\e[K"))
   (pick as)
    (: o (as @ () () ("-o" x) x _ 'bad)
       (? (o = 'bad) (die "usage: love bake --pick [-o OUT]")
          (atom? (tty 1)) (die "--pick wants a terminal; --with and --without take the flags")
          (: pk (pick-new ())
             _ (stage (w \ h \ pick-frame pk w h) (pick-step pk) (_ \ pk 'over))
             f (pick-flags pk)
             (? !(pk 'go) 0
                !(two? <f || two? <>f) (puts "bake: the roster as it stands, nothing to bake\n", 0)
                (: args (pick-args f + (o ? ["-o" o] ()))
                   (puts ("love bake " + join " " args + "\n"), flush out, bake args))))))
   (roster-main as)
    (? (elem "--list" as) (as @ ("--list") (list-units ()) _ (die "usage: love bake --list"))
       (elem "--pick" as) (pick (filter (a \ a != "--pick") as))
       (bake as))
   _ (cite 'verbs 'enlist 'bake roster-main ())))
