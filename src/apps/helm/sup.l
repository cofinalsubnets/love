#!/usr/bin/env -S love -l
; src/apps/helm/sup.l -- the supervisor: the tree becomes processes, and stays processes.
;
; perceive is a park on a signalfd, never a poll: SIGCHLD and SIGTERM queue to an fd,
; so TERM is a graceful event, and the scheduler folds that fd into one wait with the
; moor's accept loop. neither spins.
;
; every child leads its own process group, so one signal to -pid stops its whole tree.
;
; a death is decided where it happens: the dead node's restart kind says whether it comes
; back, its sup's strategy says who comes back with it, and the sup's intensity says how often.
; a sup over its intensity stops its children and dies itself, a death its own sup decides.
; the root over its intensity ends helm.
;
; all live state is one book, `helm-cell` (one supervisor per process):
;   'root    the config's tree      'conf    the path it was read from
;   'byname  name -> node           'parent  name -> its sup's name
;   'st      name -> a status tablet (state pid tries code since hist rfd)
;   'pids    pid -> name, the reverse the reaper needs
;   'events  recent event lines, newest first: helm's journal
;   'gaveup  1 once the root has given up
(module 'helm
(borrow 'posix)
(: helm-cell {}
   (hcell k d) (peep helm-cell k d)
   (hput k v)  (pin helm-cell k v)

   sig-hup 1  sig-int 2  sig-kill 9  sig-term 15  sig-chld 17

   ; --- the live state ---
   (hindex root)
    (: by {} par {}
       _ (tablet? root ?
            (each (hall root)
                  (n \ (pin by (n 'name) n,
                        each (peep n 'kids []) (k \ pin par (k 'name) (n 'name))))) 0)
       (hput 'byname by, hput 'parent par, root))
   (helm-reset root)
    (hput 'root root, hput 'st {}, hput 'pids {}, hput 'gaveup 0, hput 'shutting 0, hindex root)
   (hroot _)      (hcell 'root ())
   (hnode nm)     (peep (hcell 'byname {}) nm ())
   (hparent nm)   (peep (hcell 'parent {}) nm ())
   (hpids _)      (hcell 'pids () @ t (tablet? t ? t ({} @ n (hput 'pids n, n))))
   (hstat nm)
    (: t (hcell 'st ())
       b (tablet? t ? t ({} @ n (hput 'st n, n)))
       s (b nm)
       (s ? s
          ((pins {} 'name nm 'state 'down 'pid 0 'tries 0 'code () 'since (clock 0) 'hist []) @ n
             (pin b nm n, n))))
   (hstate nm)    (peep (hstat nm) 'state 'down)
   (hmark nm k v) (pin (hstat nm) k v)
   (hup? nm)      (hstate nm @ s (s == 'up || s == 'done || s == 'starting))

   ; --- the narrator: a bounded ring the moor reads, and stderr unless quiet ---
   (htake l n) (n < 1 || atom? l ? () (<l . htake >l (n - 1)))
   (hnote s)
    (hput 'events (htake (s . hcell 'events []) 200),
     hcell 'quiet 0 ? 0 (say err ("helm: " + s + "\n"), flush err),
     s)

   ; --- the child's environment ---
   ; set before the fork, put back after; spawnmap never parks, so no task sees the gap.
   ; no unsetenv nif: an invented name goes back as empty.
   (henv-pairs l) (atom? l || atom? >l ? []
                     (: k <l v <>l ([k v] . henv-pairs >>l)))
   (henv-with l f)
    (: ps  (henv-pairs l)
       old (map (\ [k v] [k (getenv k)]) ps)
       _   (each ps (\ [k v] (setenv k v)))
       r   (f 0)
       (each old (\ [k v] (setenv k (string? v ? v ""))),
        r))

   ; --- act: make the process ---
   ; stdin /dev/null, stdout and stderr to the node's log (appended) or ours. a ready fd is a
   ; pipe's write end in the child; the read end stays here -> [pid rfd|-1]
   (hspawn u)
    (: argv (peep u 'exec [])
       lp   (u 'log)
       lfd  (string? lp ? (openfd lp 2) -1)
       nfd  (openfd "/dev/null" 0)
       rf   (u 'ready)
       pp   (charm? rf ? (pipe 0) ())
       rw   (two? pp ? pp ())
       i    (0 <= nfd ? nfd 0)
       o    (0 <= lfd ? lfd 1)
       e    (0 <= lfd ? lfd 2)
       fm   ([(0 . i) (1 . o) (2 . e)] + (rw ? [(rf . >rw)] []))
       cl   (filter (f \ 2 < f) ([lfd nfd] + (rw ? [>rw] [])))
       d    (u 'dir)
       old  (cwd 0)
       _    (string? d ? (chdir d) 0)
       pid  (henv-with (peep u 'env []) (_ \ (spawnmap argv fm cl 0 0)))
       (string? d ? (chdir old) 0,
        each cl close,
        rw && !(charm? pid && 0 < pid) ? (close <rw) 0,
        [pid (rw && charm? pid && 0 < pid ? <rw -1)]))

   ; --- waiting, by draining: a death seen mid-wait is decided at once ---
   ; drain every dead child: SIGCHLD coalesces
   (hdrain _) (glean 0 @ e (two? e ? (hreaped <e >e, hdrain 0) 0))
   ; until p answers true, or ms pass -> 1 | 0. `rest` yields, so other tasks keep running
   (huntil p ms)
    (: t0 (clock 0)
       (go _) (hdrain 0, (? (p 0) 1 (clock 0 - t0 > ms) 0 (rest 5, go 0)))
       (go 0))
   ; a node's recorded pid gone
   (hwait nm pid ms) (huntil (_ \ peep (hstat nm) 'pid 0 != pid) ms)

   ; --- act: one node up ---
   ; a sup is up once each child has been started in order. a oneshot holds its later
   ; siblings until it exits or its start time passes; a ready worker until it says so
   (hstart-node n)
    (: nm (n 'name) kind (n 'kind)
       (? (kind == 'sup)
            (hmark nm 'state 'up, hmark nm 'since (clock 0),
             hnote ("sup " + string nm + " up"),
             each (n 'kids) hstart-node, 1)
          (hspawn n @ [pid rfd]
             (? !(charm? pid && 0 < pid)
                  (hmark nm 'state 'down, hmark nm 'pid 0,
                   hnote ("cannot spawn " + string nm + ": errno " + show (0 - pid)),
                   hdied nm 'spawn)
                (: rd (0 <= rfd)
                   (pin (hpids 0) pid nm,
                    hmark nm 'pid pid, hmark nm 'since (clock 0),
                    hmark nm 'state (rd ? 'starting 'up),
                    hnote (string kind + " " + string nm + " pid " + show pid),
                    (? (kind == 'oneshot) (hwait nm pid (n 'start))
                       rd (hready nm pid rfd (n 'start))
                       1)))))))
   ; a line on the ready fd, or its end, from a child still running: up. not by its start
   ; time: stopped, and a failure
   (hready nm pid rfd ms)
    (: said {}
       p (fdopen rfd)
       _ (twirl (_ \ (see p @ c (c == -1 ? 0 (pin said 0 1)), close p)) 0)
       ok (huntil (_ \ peep said 0 0 || peep (hstat nm) 'pid 0 != pid) ms)
       (? (peep (hstat nm) 'pid 0 != pid) 0                   ; died first: decided already
          ok (hmark nm 'state 'up, hnote (string nm + " ready"), 1)
          (hnote (string nm + " not ready after " + show ms + " ms"),
           hstop1 nm, hmark nm 'code 'unready, hdied nm 'unready)))

   ; --- perceive: a child died ---
   ; every dead pid comes here, ours or not: pid 1 reaps reparented orphans.
   (hreaped pid st)
    (: pids (hpids 0)
       nm   (pids pid)
       (!nm ? (hnote ("reaped orphan pid " + show pid + " status " + show st))
          (pull pids pid 0,
           hmark nm 'code st, hmark nm 'pid 0,
           hnote (string nm + " exited " + show st),
           (: s (hstate nm)
              (s == 'stopping || hcell 'shutting 0 ? (hmark nm 'state 'down) (hdied nm st))))))

   ; --- decide: a death ---
   (hwants? n st) (n 'restart @ r (r == 'permanent || r == 'transient && st != 0))
   (hdied nm st)
    (: n (hnode nm)
       (? !n (hmark nm 'state 'down)                          ; a reload dropped it
          (n 'kind == 'oneshot) (hmark nm 'state (st == 0 ? 'done 'failed))
          !(hwants? n st) (hmark nm 'state (st == 0 ? 'done 'failed))
          (hmark nm 'state 'down, hrestart nm)))
   ; a restart is its sup's to make: counted against the sup's intensity, then by its strategy
   (hrestart nm)
    (hparent nm @ p
       (!p ? (hgaveup-root nm)
          (: sp (hnode p) ps (hstat p) now (clock 0)
             iv (sp 'intensity) win (1000 * <>iv)
             hist (filter (t \ now - t < win) (now . peep ps 'hist []))
             _ (hmark p 'hist hist)
             (#hist > <iv ? (hgiveup p)
                (: ks (sp 'kids) st (sp 'strategy)
                   after (? (st == 'one-for-all) ks
                            (st == 'rest-for-one) (hfrom ks nm)
                            [(hnode nm)])
                   ; who comes back: the dead one, and those its strategy took down that would
                   ; come back on their own death
                   back (filter (k \ k 'name == nm || hback? k) after)
                   (hmark nm 'tries (peep (hstat nm) 'tries 0 + 1),
                    hnote ("restart " + string nm + " #" + show (hstat nm 'tries)
                           + (st == 'one-for-one ? "" (" (" + string st + " in " + string p + ")"))),
                    each (rev after) (k \ k 'name == nm ? 0 (hstop-node k)),
                    each back hstart-node,
                    1))))))
   (hback? k) (k 'kind == 'sup || k 'kind == 'worker && k 'restart != 'temporary)
   (hfrom l nm) (? (atom? l) [] (<l 'name == nm) l (hfrom >l nm))
   ; a sup over its intensity: its children down, newest first, then its own death decided
   (hgiveup p)
    (: sp (hnode p) iv (sp 'intensity)
       (hnote ("sup " + string p + " gave up: more than " + show <iv + " restarts in "
               + show <>iv + " s"),
        each (rev (sp 'kids)) hstop-node,
        hmark p 'hist [],
        hmark p 'code 'gaveup,
        hdied p 1))
   ; the root's death ends helm: everything stops, and the loop leaves
   (hgaveup-root nm)
    (hnote ("root " + string nm + " gave up -- stopping"),
     hput 'gaveup 1, hput 'shutting 1, hstop-node (hroot 0), hmark nm 'state 'failed, 0)

   ; --- act: one node down ---
   ; 'stopping suspends the restart policy for one exit; -pid takes the group whole. a sup's
   ; children go newest first
   (hstop-node n)
    (? (n 'kind == 'sup) (each (rev (n 'kids)) hstop-node, hmark (n 'name) 'state 'down, 1)
       (hstop1 (n 'name)))
   (hstop1 nm)
    (: s   (hstat nm)
       pid (peep s 'pid 0)
       ms  (hnode nm @ n (tablet? n ? (n 'shutdown) 3000))
       (? !(charm? pid && 0 < pid) (hmark nm 'state 'down, 1)
          (hmark nm 'state 'stopping,
           still (0 - pid) sig-term,
           hnote ("term " + string nm + " pid " + show pid),
           hwait nm pid ms @ ok
             (ok ? 1 (still (0 - pid) sig-kill, hnote ("kill " + string nm),
                      hwait nm pid ms)))))

   (hbounce nm) (hnode nm @ n (tablet? n ? (hstop-node n, hmark nm 'tries 0, hstart-node n) 0))

   ; shutdown walks the tree newest first: what started later stops first. the flag suspends
   ; restarts for the walk
   (hshutdown _)
    (hput 'shutting 1, hroot 0 @ r (tablet? r ? (hstop-node r) 0), hnote "all stopped", 1)

   ; --- reload: re-read the config and adopt it; nothing restarts ---
   (hreload _)
    (: r  (hconf (hcell 'conf "/etc/helm.l"))
       (each <>r (g \ hnote ("config: " + g)),
        tablet? <r ? (hput 'root <r, hindex <r, hnote ("config: " + show #(hall <r) + " nodes")) 0,
        tablet? <r ? #(hall <r) 0))

   ; --- the loop: park on the signal source -> 0 after a TERM, 1 once the root gave up ---
   (hloop sig)
    (hcell 'gaveup 0 ? 1
       (await sig,
        (: ev (sigtake sig)
           s  (two? ev ? <ev 0)
           (? (s == sig-chld) (hdrain 0, hloop sig)
              (s == sig-hup)  (hreload 0, hloop sig)
              (s == sig-term || s == sig-int)
                (hnote ("signal " + show s + " -- shutting down"), hshutdown 0, 0)
              (hloop sig)))))

   ; --- introspection ---
   (hpad s n) (n <= #s ? s (hpad (s + " ") n))
   (hstatus-line nm d)
    (hstat nm @ s
       (hpad (hindent d + string nm) 20 + hpad (string (peep s 'state 'down)) 10
        + "pid " + hpad (show (peep s 'pid 0)) 8
        + "restarts " + show (peep s 'tries 0)
        + (s 'code @ c (charm? c || name? c ? (" last " + show c) ""))))
   ; the tree as lines, a sup's children under it
   (hstatus-tree n d)
    ((hstatus-line (n 'name) d) . foldl (a \ k \ a + hstatus-tree k (d + 1)) [] (peep n 'kids []))))
