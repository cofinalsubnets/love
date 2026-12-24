#!/usr/bin/env -S love -l
; src/apps/helm/helm.l -- the driver: helm's command line, and helm's own boot as pid 1.
; src/apps/helm/sample.l shows the whole config language. run from the tree:
;   love -l src/apps/helm/unit.l -l src/apps/helm/sup.l -l src/apps/helm/moor.l \
;        -l src/apps/helm/helm.l -e '(helm-main ["-c" "src/apps/helm/sample.l"])'
(module 'helm
(borrow '(tar tree cli))

(borrow '(path posix))
(: helm-usage "helm -- a service supervisor, and a love shell over its socket
usage: helm [-c CONF] [-s SOCK] [-q]     supervise (pid 1 lays the machine first)
       helm check [-c CONF]              read the config and report on it
       helm ctl [WORDS ..]               one command, or a session, over the socket
       helm extract DIR                  lay the carried source under DIR, once a build
  -c, --config PATH   the unit file (default /etc/helm.l)
  -s, --socket PATH   the control socket (default $XDG_RUNTIME_DIR/helm.sock, or /run)
  -q, --quiet         keep the journal, but do not narrate to stderr
"
   (hdie c m) (udie c ("helm: " + m))

   ; --- helm ctl: the client --------------------------------------------------
   ; a pipe, not a protocol: the words go up as one line, whatever comes back is written out.
   ; a session is the same pipe, a reader task parked on the socket, a writer on the terminal
   (hdown c)  (see c @ ch (ch == -1 ? 0 (putc ch, flush out, hdown c)))
   (hup c)    (see in @ ch (ch == -1 ? (seal c 1)
                              (put c ch, ch == 10 ? (flush c) 0, hup c)))
   ; plain words are a call: `status` is (status 0), `stop clock` (stop 'clock), `logs 5`
   ; (logs 5). anything else goes up as it is typed
   (hplain? w) (0 < #w && all (c \ 96 < c && c < 123 || c = 45) w)
   (hdigits? w) (0 < #w && all (c \ 47 < c && c < 58) w)
   (hword? w) (0 < #w && all (c \ 96 < c && c < 123 || 47 < c && c < 58 || c = 45 || c = 95) w)
   (hctl-line as)
    (? !(hplain? <as && all hword? >as) (hargv-line as)
       ("(" + <as + (two? >as ? (foldl (a \ w \ a + (hdigits? w ? " " " '") + w) "" >as) " 0") + ")"))
   (helm-ctl sock as)
    (connect ['unix sock] @ c
       (? !(lit? c) (say err ("helm: no moor at " + sock + "\n"), 1)
          (two? as)
            (say c (hctl-line as + "\n"), flush c, seal c 1, hdown c, close c, 0)
          (twirl (_ \ (hdown c)) 0 @ t
             (hup c, catch t, close c, 0))))

   ; --- helm check ------------------------------------------------------------
   (helm-check conf)
    (: r  (hconf conf)
       _  (tablet? <r ? (each (htree-lines <r 0) (l \ puts (l + "\n"))) 0)
       _  (flush out)
       gs <>r
       (each gs (g \ say err ("helm: " + g + "\n")),
        flush err,
        two? gs ? 1 0))

   ; --- pid 1's own bringup ---------------------------------------------------
   ; only as pid 1, root in our own namespace; elsewhere helm touches nothing
   (hmount1 src tgt typ)
    (mkdir tgt 493,
     mount src tgt typ @ r
       (hnote ("mount " + typ + " on " + tgt + (r ? (" -> errno " + show r) " -> ok"))))
   ; --- the underlay: /usr/bin, laid from the verb table ----------------------
   ; this binary answers to every verb through argv[0], so a directory of links onto selfpath
   ; is the userland of a diskless machine. names come from the registry, never a roster.
   ; inle wants none: k-prog reads the registry itself
   ; one link, laid over whatever stands there: a second boot meets its own last pass
   (hlink1 exe dir nm)
    (dir + "/" + string nm @ p
       (unlink p, nom? (symlink exe p) ? 0 1))
   (hunderlay dir)
    (selfpath 0 @ exe
       (? !(string? exe) (hnote "underlay: this seat cannot say where it lives", 0)
          (umkdirs dir 493,
           (: r  (mount "tmpfs" dir "tmpfs")
             _  (hnote ("underlay " + dir + (nom? r ? (" -> " + string r + ", laid in place")
                                                      " -> tmpfs")))
             ; `love` is no verb, it is the seat every name wears
             ws (sort ("love" . map string (keys (cite 'verbs 'tab))))
             n  (net (map (hlink1 exe dir) ws))
             (hnote ("underlay " + show n + " names on " + exe),
              n)))))
   ; --- the extract: the carried tree, laid once on a disk ----------------------
   ; `helm extract DIR`, a oneshot of its own, so the unpack's heap goes with its process.
   ; paths re-home below the tar's top, as a checkout reads; a love linked without its source
   ; carries none. DIR/.love-build names the tree laid, written last: the same build answers
   ; 'held, a new one clears what it laid (never /) and lays again
   ; the tar's top dropped: the top entry has no slash and re-homes to nothing
   (hbelow nom)
    (nom @ (_ + "/" + b) b "")
   (hextract root)
    (: st (root + "/.love-build")
       b  (love-build 0)
       (? (uread st @ [1 s] (s = b + "\n") 0) (hnote ("extract: " + root + " holds " + b), 'held)
          (tree-tar 0 @ a
             (? !(string? a) (hnote "extract: this love carries no source", 0)
                (tar-unpack a @ t
                   (atom? t ? (hnote "extract: the carried tree is torn", 0)
                      (: es (filter (e \ (0 < #(tar-get e 'nom "")))
                                    (map (e \ pin e 'nom (hbelow (tar-get e 'nom ""))) <>t))
                         _  (two? (lstat st) && root != "/" ? (hark [(selfpath 0) "rm" "-rf" root]) 0)
                         _  (umkdirs root 493)
                         w  (tar-extract root es)
                         (atom? w ? (hnote ("extract: can't write " + root), 0)
                            (uwrite st (b + "\n"),
                             hnote ("extract " + show <>w + " files under " + root),
                             <>w)))))))))
   (helm-pid1 _)
    (getpid 0 @ me
       (me != 1 ? 0
          (hnote "pid 1 -- the early filesystems",
           hmount1 "proc"     "/proc" "proc",
           hmount1 "sysfs"    "/sys"  "sysfs",
           hmount1 "devtmpfs" "/dev"  "devtmpfs",
           hmount1 "tmpfs"    "/tmp"  "tmpfs",
           hmount1 "tmpfs"    "/run"  "tmpfs",
           hunderlay "/usr/bin",
           1)))

   ; --- pid 1's end: the machine goes down with it ------------------------------
   ; ctrl-alt-del is linux's own restart, unsynced, until 0 here makes it a SIGINT to pid 1
   (hcad _)
    (: f "/proc/sys/kernel/ctrl-alt-del"
       (? (getpid 0 != 1 || atom? (stat f)) 0 (uwrite f "0\n")))
   ; what still runs beside pid 1: a kernel thread's cmdline is empty, and a zombie's
   (hothers _)
    (filter (p \ hdigits? p && p != "1" && (uread ("/proc/" + p + "/cmdline") @ [1 s] (0 < #s) 0))
            (readdir "/proc" @ (l && two? l) l ()))
   ; a signal to all but us, and up to ms for them to go
   (hsweep s ms) (atom? (hothers 0) ? 1 (still -1 s, huntil (_ \ atom? (hothers 0)) ms))
   ; the mounts on a disk or over one, the newest first; memory's own have nothing to write
   (hmounts text)
    (foldl (a \ l \ words l @ (_ . t . k . _)
              (t = "/" || elem k ["proc" "sysfs" "devtmpfs" "devpts" "tmpfs" "rootfs"] ? a (t . a)) a)
           [] (lines text))
   ; this mount alone read-only (1 ro, 32 remount, 4096 bind), never the fs under it: a
   ; container's pid 1 may hold the host's
   (hread-only t) (mountf "none" t "" 4129)
   ; off the tree, or read-only when something holds it
   (hunmount t)
    (umountf t 0 @ r
       (nom? r ? (hnote ("umount " + t + " -> " + string r + ", read-only instead"),
                  hread-only t) 0))
   ; how is reboot(2)'s, 0 a restart, 1 off. answers only when the kernel refuses
   (hmachine how)
    (hnote (how == 1 ? "powering off" "restarting the machine"),
     hsweep sig-term 2000, hsweep sig-kill 1000,
     sync 0,
     each (uread "/proc/self/mounts" @ [1 s] (hmounts s) []) hunmount,
     hread-only "/",
     sync 0,
     (cite 'posix 'reboot) how @ r
       (hnote ("the kernel refused: " + show r), r))

   ; --- helm run --------------------------------------------------------------
   ; the splice first: the moor evaluates in the session's book, so helm's vocabulary
   ; must be that book for (status 0) to mean anything at a prompt
   (helm-run conf sock quiet)
    (cite 'helm ? (borrow 'helm), hput 'conf conf, hput 'quiet quiet, helm-pid1 0,
     (: r  (hconf conf)
       root <r
       _   (each <>r (g \ hnote ("config: " + g)))
       _   (helm-reset root)
       sig (sigfd [sig-chld sig-term sig-int sig-hup])
       ((!(lit? sig) ? (udie 1 "helm: no signal source -- cannot supervise")),
        hput 'sig sig,
        string? sock ? (twirl (_ \ (helm-moor sock)) 0) 0,
        hnote ("up with " + show (tablet? root ? #(hall root) 0) + " nodes"),
        hcad 0,
        tablet? root ? (hstart-node root) 0,
        hloop sig @ code
          (getpid 0 == 1 ? (hmachine (hcell 'how 0)) 0, code))))

   ; --- the command line ------------------------------------------------------
   ; the flags in ws into t, answering the words behind them; walked ahead of the verb and
   ; behind it (`helm check -c CONF`), one tablet for both
   ; the walk stops at the first non-flag, so `helm --nosuch` arrives here
   (hbad w) (hdie 2 ((1 < #w && w 0 = 45 ? "unknown option " "not a command: ") + w))
   (hopts t ws)
    (: o (uopt ws t '(99 115) () {"config" 99 "socket" 115 "quiet" 113})
       _ (two? o ? 0 (hdie 2 (last ws + " needs an argument")))
       un (uoptun t '(99 115 113))
       (!un ? 0 (hdie 2 ("unknown option -" + string un)),
        <>>o))
   (helm-main as)
    (cite 'helm ? (borrow 'helm),
     (: t {}
       r (hopts t as)
       w (two? r ? <r "")
       _ (w = "" || w = "run" || w = "check" || w = "ctl" || w = "extract" ? 0 (hbad w))
       verb (? (w = "check") 'check (w = "ctl") 'ctl (w = "extract") 'extract 'run)
       ; ctl is where our flags end: the words behind it are the remote command's
       words (verb = 'ctl ? >r (hopts t >r))
       _ (? (verb = 'ctl) 0 (verb = 'extract) (#words = 1 || hdie 2 "extract takes one DIR")
            (two? words) (hbad <words) 0)
       conf (uoptv t 99 @ v (!v ? "/etc/helm.l" v))
       sock (uoptv t 115 @ v (!v ? (helm-sock 0) v))
       (? (verb == 'check) (helm-check conf)
          (verb == 'ctl)   (helm-ctl sock words)
          (verb == 'extract) (hextract <words @ 0 1 _ 0)
          (helm-run conf sock (peep t 113 0))))))

; the seat, its own form so the binder above stays body-less: fire helm-main iff `helm`
; is the program word. the file name is not a seat word, or -l helm.l would supervise
; mid-load
(: door (udoor 'helm (urun helm-main) helm-usage 1 1)
   _ (cite 'verbs 'enlist 'helm door ())
   s (cite 'verbs 'fire ["helm"])
   (two? s ? (quit (door >s)))))
