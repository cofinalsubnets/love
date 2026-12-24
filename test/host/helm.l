; helm, the supervisor: the tree, checks, strategies, intensity, readiness, the control
; socket, underlay, extract; not mounts
; helm is not baked, so its crew files load by path
; run: cat test/00-init.l test/host/helm.l | out/love
(borrow "src/apps/helm/unit.l")
(borrow "src/apps/helm/sup.l")
(borrow "src/apps/helm/moor.l")
(borrow "src/apps/helm/helm.l")
(borrow 'helm)

(test
 (elem 'helm (cite ()))
 (elem 'hconf (keys (cite 'helm)))
 (lit? (cite 'helm 'helm-main)))

(: (spill path text) (open path "w" @ q (say q text, flush q, close q))
   ; paths carry the pid, so two runs over one out/ keep apart
   me (show (getpid 0))
   conf ("out/.helm-test-" + me + ".l")
   log  ("out/.helm-log-" + me)
   (sh s) ["/bin/sh" "-c" s]
   (q s) (show s)
   ; a worker that notes its name in the log, then sleeps as itself
   (w nm more) ("(worker " + nm + " (exec \"/bin/sh\" \"-c\" \"echo " + nm + " >> " + log
                + "; exec sleep 100\")" + more + ")")
   (said _) (uread log @ [1 t] (split "\n" t @ l (filter (x \ 0 < #x) l)) [])
   ; a config laid, read, and started by hand: no hloop, hdrain is its own call
   (boot text) (: _ (unlink log, spill conf text)
                  r (hconf conf)
                  _ (helm-reset <r, hput 'quiet 1, hput 'events [])
                  (hstart-node <r, <>r))
   (pid nm) (peep (hstat nm) 'pid 0)
   (until p ms) (huntil p ms)
   (crash nm) (still (pid nm) 9)
   ; a crash, then the restart it should bring: the pid moved on
   (crashed nm) (: p0 (pid nm) _ (crash nm)
                   (until (_ \ 0 < pid nm && pid nm != p0) 3000))
   (down _) (hshutdown 0)
   (heard? t) ((: (go l) (? (atom? l) 0 (has? <l t) 1 (go >l))) (hcell 'events []))

   ; --- the language ---
   r  (hconf "src/apps/helm/sample.l")
   rt <r
   _ (test
      (atom? <>r)
      (['root 'clock 'pair 'ticker 'reader 'flaky 'flapper 'announcer] = hnames rt)
      (== 'rest-for-one (peep (hby rt 'pair) 'strategy ()))
      ([3 10] = peep (hby rt 'pair) 'intensity [])
      ([5 30] = peep rt 'intensity [])
      (== 'permanent (peep (hby rt 'ticker) 'restart ()))
      (== 'temporary (peep (hby rt 'flaky) 'restart ()))
      (1000 = peep (hby rt 'reader) 'shutdown 0)
      (3 = peep (hby rt 'announcer) 'ready ())
      (2000 = peep (hby rt 'announcer) 'start 0)
      ; a file of loose forms is root's children
      (hconf "src/apps/hearts/seat.l" @ [s gs]
         (atom? gs && ['root 'mounts 'greet] = hnames s
          && ["/bin/love" "greet" "tty1"] = peep (hby s 'greet) 'exec []))
      ; an exec prints as a command line, sh's one word quoted
      (any (l \ has? l "exec /bin/sh -c 'exit 1'") (htree-lines rt 0)))

   ; the configs the hearts images lay read clean
   (laid f) (uread f @ [1 t] (t @ "\(a)helm-conf \"\"\"\(b)\"\"\"\(c)" b "") "")
   _ (each ["src/apps/hearts/image.l" "src/apps/hearts/pcimage.l" "src/apps/hearts/zimage.l"]
       (f \ (spill conf (laid f), hconf conf @ [s gs] (test (tablet? s) (atom? gs)))))

   ; every complaint at once, the systemd words told where they went
   _ (spill conf "(service a (after b) (exec \"/bin/true\") (tries 2))
(target t (wants a))
(worker a (exec \"/bin/true\") (restart sometimes) (ready 2) (strategy one-for-one))
(sup s (strategy most) (intensity 0 5) (worker k (exec 7)))
(widget w (exec \"/bin/true\"))
(worker b (worker c (exec \"/bin/true\")))
(oneshot o (exec \"/bin/true\") (restart permanent))
")
   gs <>(hconf conf)
   (says? t) (any (g \ has? g t) gs)
   _ (test
      (says? "service is now worker")
      (says? "a target is now a sup")
      (says? "unknown kind")
      (says? "is not permanent|transient|temporary")
      (says? "ready wants an fd of 3 or more")
      (says? "a worker takes no (strategy)")
      (says? "a oneshot takes no (restart)")
      (says? "strategy most is not")
      (says? "intensity wants N SECONDS")
      (says? "(exec ..) wants strings")
      (says? "a worker holds no children")
      (says? "no (exec ..) -- nothing to run"))

   ; --- start order, and stop order ---
   _ (boot ("(oneshot o (exec \"/bin/sh\" \"-c\" \"echo o >> " + log + "\"))\n"
            + w "a" "" + "\n(sup s " + w "b" "" + " " + w "c" "" + ")\n" + w "d" ""))
   _ (until (_ \ 5 = #(said 0)) 3000)
   ; spawned in order; the oneshot ran out before any after it was spawned
   (spawns _) (map (e \ split " " e 1) (filter (e \ has? e " pid ") (rev (hcell 'events []))))
   _ (test (["o" "a" "b" "c" "d"] = spawns 0) ("o" = <(said 0)) (["a" "b" "c" "d"] = sort >(said 0))
           (== 'done (hstate 'o)) (== 'up (hstate 's)) (== 'up (hstate 'd)))
   _ (down 0)
   ; what started later stopped first
   (terms _) (filter (e \ has? e "term ") (rev (hcell 'events [])))
   _ (test (terms 0 @ [x y z v] ((has? x "term d") && (has? y "term c") && (has? z "term b") && (has? v "term a")) 0)
           (all (n \ hstate n == 'down) ['a 'b 'c 'd]))

   ; --- the three strategies ---
   (three st) ("(sup s (strategy " + st + ") " + w "a" "" + " " + w "b" "" + " " + w "c" "" + ")")
   (pids _) (map pid ['a 'b 'c])
   _ (boot (three "one-for-one"))
   p0 (pids 0)
   _ (test (crashed 'b) (pids 0 @ [a b c] (a = p0 0 && b != p0 1 && c = p0 2)) (1 = peep (hstat 'b) 'tries 0))
   _ (down 0)
   _ (boot (three "rest-for-one"))
   p0 (pids 0)
   _ (test (crashed 'b) (until (_ \ 0 < pid 'c && pid 'c != p0 2) 3000)
           (pids 0 @ [a b c] (a = p0 0 && b != p0 1 && c != p0 2)))
   _ (down 0)
   _ (boot (three "one-for-all"))
   p0 (pids 0)
   _ (test (crashed 'b) (until (_ \ all id (map (n \ 0 < pid n) ['a 'b 'c])) 3000)
           (pids 0 @ [a b c] (a != p0 0 && b != p0 1 && c != p0 2))
           (heard? "one-for-all in s"))
   _ (down 0)

   ; --- restart kinds: transient back only after a failure, temporary never ---
   _ (boot "(worker t0 (exec \"/bin/sh\" \"-c\" \"sleep 0.2; exit 0\") (restart transient))
(worker t1 (exec \"/bin/sh\" \"-c\" \"sleep 0.2; exit 1\") (restart transient))
(worker tt (exec \"/bin/sh\" \"-c\" \"sleep 0.2; exit 1\") (restart temporary))")
   _ (until (_ \ hstate 't0 == 'done && hstate 'tt == 'failed && 0 < peep (hstat 't1) 'tries 0) 3000)
   _ (test (== 'done (hstate 't0)) (== 'failed (hstate 'tt)) (0 < peep (hstat 't1) 'tries 0)
           (0 = peep (hstat 'tt) 'tries 0))
   _ (down 0)

   ; --- intensity: a temporary sup over it gives up alone; a sibling is untouched ---
   _ (boot ("(sup inner (restart temporary) (intensity 2 30)
  (worker bad (exec \"/bin/sh\" \"-c\" \"exit 1\")))
" + w "calm" ""))
   _ (until (_ \ hstate 'inner == 'failed) 3000)
   _ (test (== 'failed (hstate 'inner)) (heard? "sup inner gave up") (== 'up (hstate 'calm))
           (0 = hcell 'gaveup 0))
   _ (down 0)
   ; ..and a permanent one climbs: its sup restarts it, until that sup is over its own, and the
   ; root's giving up ends helm with every node stopped
   _ (boot ("(sup root (intensity 1 30)
  " + w "calm" "" + "
  (sup inner (intensity 1 30) (worker bad (exec \"/bin/sh\" \"-c\" \"exit 1\"))))"))
   _ (until (_ \ hcell 'gaveup 0) 5000)
   _ (test (1 = hcell 'gaveup 0) (heard? "sup inner gave up") (heard? "root root gave up")
           (== 'down (hstate 'calm)) (0 = pid 'calm))
   _ (down 0)

   ; --- readiness: a later sibling waits for the line; one never said is a failure ---
   _ (boot ("(worker slow (exec \"/bin/sh\" \"-c\" \"sleep 0.3; echo slow >> " + log
            + "; echo up >&3; exec sleep 100\") (ready 3))\n" + w "next" ""))
   _ (until (_ \ 2 = #(said 0)) 3000)
   _ (test (["slow" "next"] = said 0) (heard? "slow ready") (== 'up (hstate 'slow)))
   _ (down 0)
   _ (boot "(sup quiet (restart temporary) (intensity 1 30)
  (worker mute (exec \"/bin/sh\" \"-c\" \"exec sleep 100\") (ready 3) (start 300)))")
   _ (until (_ \ hstate 'quiet == 'failed) 5000)
   _ (test (heard? "mute not ready after 300 ms") (== 'failed (hstate 'quiet)) (0 = pid 'mute))
   _ (down 0)

   ; --- shutdown: a child deaf to TERM is KILLed after its time ---
   _ (boot "(worker deaf (exec \"/bin/sh\" \"-c\" \"trap '' TERM; while :; do sleep 0.05; done\") (shutdown 300))")
   _ (rest 200)
   t0 (clock 0)
   _ (down 0)
   _ (test (heard? "kill deaf") (clock 0 - t0 < 2000) (0 = pid 'deaf))

   ; --- an orphan is reaped and noted, no policy; reload adopts without restarting ---
   _ (hreaped 999999 0)
   _ (test (heard? "reaped orphan pid 999999"))
   _ (boot (w "a" ""))
   pa (pid 'a)
   _ (hput 'conf conf)
   _ (spill conf (w "a" "" + "\n" + w "z" ""))
   _ (test (3 = hreload 0) (pid 'a = pa) (== 'down (hstate 'z)) (tablet? (hnode 'z)))
   _ (down 0)
   ; the moor runs against the sample's tree, never started
   _ (helm-reset rt)

   ; moor, an eval server: the moor twirled, the client here, one process
   sock ("out/.helm-" + me + ".sock")
   _ (twirl (_ \ (helm-moor sock)) 0)
   _ (rest 50)
   c (connect ['unix sock])
   _ (test (lit? c))
   ; `string` joins the charlist; `+ ""` would leave a list of charms
   (rdline _) (: (go acc) (see c @ ch
                             (? (ch == -1) (string (rev acc))
                                (ch == 10) (string (rev acc))
                                (go (ch . acc))))
                 (go ()))
   _ (say c "(+ 2 3)\n")
   _ (flush c)
   _ (test ("5" = rdline 0))
   _ (say c "(status 'clock)\n")
   _ (flush c)
   l (rdline 0)
   _ (test (has? l "clock") (has? l "down"))
   ; the machine's end is pid 1's alone, and the word is never posix's raw one
   _ (test (= "helm is not pid 1 here" (say c "(reboot 0)\n", flush c, rdline 0))
           (= "helm is not pid 1 here" (say c "(off 0)\n", flush c, rdline 0)))
   _ (say c "(units 0)\n")
   _ (flush c)
   _ (test (has? (rdline 0) "oneshot"))
   _ (close c)
   _ (unlink sock)

   ; ctl's plain words are a call, a form goes up as typed
   _ (test ("(status 0)" = hctl-line ["status"]) ("(stop 'clock)" = hctl-line ["stop" "clock"])
           ("(logs 5)" = hctl-line ["logs" "5"]) ("(status 0)" = hctl-line ["(status 0)"])
           ("status 'a" = hctl-line ["status 'a"]))
   ; the mounts a shutdown takes down: the disks' and the overlays, newest first
   _ (test (["/home" "/etc" "/boot"] = hmounts "rootfs / rootfs rw 0 0
proc /proc proc rw 0 0
/dev/sda1 /boot vfat rw 0 0
tmpfs /run tmpfs rw 0 0
overlay /etc overlay rw 0 0
overlay /home overlay rw 0 0
") ([] = hmounts ""))
   ; as pid 1 of a namespace: linux ends it by SIGHUP for a restart, SIGINT for a power-off, and
   ; unshare dies by the same. skipped with no unshare, or namespaces off
   hdir ("out/.helm-bin-" + me)
   hcat (hdir + "/helm")
   _ (mkdir hdir 493)
   _ (spill hcat (foldl (a \ f \ uread ("src/apps/helm/" + f + ".l") @ [1 t] (a + t) a) ""
                        ["unit" "sup" "moor" "helm"]))
   (as-pid1 w)
    (: _ (spill conf ("(worker a (exec \"/bin/sh\" \"-c\" \"exec sleep 100\"))
(oneshot go (exec " + q (selfpath 0) + " " + q hcat + " \"ctl\" " + q w + "))"))
       (<(hark ["/bin/sh" "-c" ("unset XDG_RUNTIME_DIR; unshare -Urmpf --mount-proc " + selfpath 0
                                + " " + hcat + " -q -c " + conf + " 2>/dev/null")])))
   ns? (0 = <(hark ["/bin/sh" "-c" "unshare -Urmpf --mount-proc true 2>/dev/null"]))
   _ (ns? ? (test (129 = as-pid1 "reboot") (130 = as-pid1 "off")) (puts "helm: no namespaces, pid 1's end skipped\n"))
   _ (unlink hcat, rmdir hdir)

   ; underlay: a link per registered verb, counted from the registry, not a roster here
   ubd ("out/.helm-underlay-" + me)
   n   (hunderlay ubd)
   ws  (keys (cite 'verbs 'tab))
   _   (test (n = 1 + tally ws))
   _   (test (readlink (ubd + "/ls") = selfpath 0))
   _   (test (elem 'ls ws) (string? (readlink (ubd + "/love"))))
   r'   (hark [(ubd + "/sh") "-c" ("PATH=" + ubd + "; ls " + ubd + "/ls")])
   _   (test (0 = <r') (has? <>r' "ls"))
   _   (each ws (w \ (unlink (ubd + "/" + string w))))
   _   (unlink (ubd + "/love"))
   _   (rmdir ubd)

   ; extract: the blob inle boots on, laid as a checkout
   scd ("out/.helm-extract-" + me)
   k   (hextract scd)
   (test (0 < k),
    test (two? (stat (scd + "/src/apps/helm/helm.l"))),
    test (atom? (stat (scd + "/love-0.1"))),
    test (uread (scd + "/.love-build") = [1 (love-build 0 + "\n")]),
    test (hextract scd = 'held),
    hark [(selfpath 0) "rm" "-rf" scd],

    unlink conf, unlink log,
    test_fin (),
    0))

(puts "helm: ok\n")
