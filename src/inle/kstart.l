; src/inle/kstart.l -- the kernel's boot: the posix words a host's OS answers, answered here,
; then the crew and the boot line's program, else pier (a process where the kernel runs them),
; else the console shell. kmain.c runs it in a fresh writable layer, on both lanes, kwoke
; saying which; the spawn family reaches the book through seat-doors. the tasks module under it
; rides the kore cat

; which kernel this is; kore's uname respells it through os-uname
(: love-os 'inle)

; bootargv: the boot line's words, quote-aware, past the k=v words that lead it (the
; kernel's, as on linux: the pi's firmware puts its own ahead of cmdline.txt). cmdline stays
; seatless: lush sits mid-cat, so a member's seat firing as it is read would miss kore's applets
(: bootwords
     (: (kw i w s acc)
          (#bootline <= i ? (rev (#w ? (w . acc) acc))
             (bootline i @ c
                ; a char joins a string as a string of one: w + c on mixed bands is w alone
                (? s (c = s ? (kw (i + 1) w 0 acc) (kw (i + 1) (w + string c) s acc))
                   (c = 32) (kw (i + 1) "" 0 (#w ? (w . acc) acc))
                   (c = 34 || c = 39) (kw (i + 1) w c acc)
                   (kw (i + 1) (w + string c) 0 acc))))
        (kw 0 "" 0 ()))
   bootargv (: (lead l) (two? l && has? <l "=" ? (lead >l) l) (lead bootwords))
   ; init=PROG among the k=v words: the program pid 1 runs, as linux's
   bootinit (: (init l) (two? l && has? <l "=" ? (<l @ "init=\(p)" (#p ? p (init >l)) (init >l)) ())
              (init bootwords))
   cmdline ["love"]
   argv cmdline)

; the kore cat, egg lane only: a woken image holds it, and loading it again re-pins every
; sealed verb. after cmdline, which keeps lush seatless as the cat reads it, and before the
; task words, since the cat brings tasks
(kwoke ? 0 (load (cats (map (p \ uread ("/love/" + p) @ [1 t] t "") (words korelist)))))

; a process here is a task. k-prog maps argv onto a love main: a registry verb, a tool's
; <name>-main, or a .l path evaled form by form in the session. the fs doors are taken by
; value: a splice would sit above the kernel's own shadows a host-written crew relies on
(: open (cite 'posix 'open) close (cite 'posix 'close) stat (cite 'posix 'stat)
   unlink (cite 'posix 'unlink)
   ; a process here is a task (src/inle/tasks.l), and the spawn doors below run them themselves
   task-slot (cite 'tasks 'task-slot) task-run (cite 'tasks 'task-run) task-still (cite 'tasks 'task-still)
   task-fdw (cite 'tasks 'task-fdw) task-map (cite 'tasks 'task-map) task-wait (cite 'tasks 'task-wait)
   _ (pin (cite 'tasks 'task-on) 0 1)
   k-held {}                                    ; a process's stand-in task -> the process
   k-bn (cite 'path 'pbase)
   (k-slurp p) (open p "r" @ q (port? q ? (slurp q @ t (close q, t))))
   (k-run-text t) (as \ ((: (go cl) (sound cl @ r (two? r ? (ev <r, go >r) 0))) t))
   (k-tool nm as) (elem nm (names ()) ? (ev nm . as))
   ; the crew load reads the roster's files off /love; it hangs off the registry's miss, since
   ; lush answers "not found" from its own lookup. `source` says the load is done
   (cload p) (open ("/love/" + p) "r" @ q
               (port? q ? (: t (slurp q) _ (close q)
                             (go cl) (sound cl @ r (two? r ? (ev <r, go >r) 0))
                             (go t))
                          0))
   (crewload _) (cite 'source ? 0 (each (words crewlist) cload, 0))
   ; the registry is the PATH; `word` makes a slashed word or a .l name a file, never a verb.
   ; a head (path . word) is a shell's PATH search already made, and the path runs
   (k-prog argv) (k-proga (two? <argv ? (<<argv . >argv) argv) 1)
   ; a script's reader: `#!` and its words, then this path and the args; the reader taken by
   ; basename (/bin/sh is sh), one hop
   (k-bangv t p as) ((cite 'path 'bang) t @ w (two? w ? (k-bn <w . (>w + (p . as))) ()))
   (k-proga argv h) (: a0 <argv b (k-bn a0) as >argv
                      v (cite 'verbs 'word a0)
                      (!(nil? v) ? (v . as)
                         (k-tool (intern (b + "-main")) as @ k
                            (? (two? k) k
                               (two? (stat a0)) (k-progf a0 as h)
                               ; a path the seat lacks is looked for under /love, so `love test/kernel/all.l` runs anywhere
                               (!(47 = peep a0 0 0) && two? (stat ("/love/" + a0)))
                                 (k-progf ("/love/" + a0) as h)
                               ()))))
   ; a wasm module or an ELF runs as a process by its path
   (k-code? t) (string? t && 3 < #t && (snip t 0 4 @ m (m = (string 0) + "asm" || m = (string 127) + "ELF")))
   (k-progf a0 as h) (: t (k-slurp a0)
                        g (0 < h ? (k-bangv t a0 as))
                        (? (two? g) (k-proga g (h - 1))
                           (k-code? t) ((v \ k-procrun ((elem 47 a0 ? a0 ("./" + a0)) . v)) . as)
                           (string? t) (k-run-text t . as)
                           ()))
   (k-slot w n) (task-slot w n)
   ; a task is a process (src/inle/tasks.l), the group's leader on the terminal. argv may be
   ; ['thunk f]: a shell's own stage, run as (f ()), for lush on this forkless seat
   (k-spawn1 argv f0 f1 f2 pg fg)
     (task-run (? (<argv = 'thunk) [<>argv] (k-prog argv)) argv f0 f1 f2 pg fg ttyfg)
   ; ..and a process's stand-in stilled ends the process too, which it holds by k-held
   (k-still p sig) (: ts ((cite 'tasks 'task-named) p) r (task-still p sig)
                    (r = 0 && sig != 0 ? (each ts (t \ k-held t @ k (charm? k ? (kstill k sig, pull k-held t 0) 0))) 0,
                     r))
   (k-fdw x) (task-fdw x)
   (k-spawn argv) (k-spawn1 argv -1 -1 -1 -1 0)
   ; exec: this task becomes the program and never comes back
   (k-exec argv) (k-prog argv @ pr
                 (two? pr ? (<pr >pr @ r (quit (charm? r ? r 0)))
                    (say err (<argv + ": not found"), put err 10, quit 127)))
   (k-spawnio argv i o e cl pg fg) (k-spawn1 argv (k-fdw i) (k-fdw o) (k-fdw e) pg fg)
   (k-spawnmap argv fdm cl pg fg) (task-map fdm (\ a b c (k-spawn1 argv a b c pg fg)))
   (k-wait p) (task-wait p)
   ; a child on a pty of its own, leading its own group; a watcher stills whichever group
   ; holds the terminal on a key's signal, and a closed master hangs up. -> (pid . master port)
   (k-tether argv) (openpty 0 @ fs
                   (!(two? fs) ? fs
                      (: m <fs sl <>fs sg <>>fs
                         w (worn ()) sp (cite 'posix 'fdopen (cite 'posix 'dup sl))
                         _ (wear [sp sp sp])
                         p (k-spawn1 argv sl sl sl 0 1)
                         (wear w, close sp, close sl, twirl (_ \ k-sigs (cite 'posix 'fdopen sg) p) 0, (p . cite 'posix 'fdopen m)))))
   ; a hangup reaches the child that holds the session as well as the group in front
   (k-sigs q p) (see q @ c
                  (c < 0 ? (close q)
                     (ttypg q @ g ((charm? g && 0 < g && g != getpgrp 0 ? (k-still -g c) 0),
                                   (c = 1 && !(g = p) ? (k-still -p c) 0),
                                   k-sigs q p))))
   ; hark and herald with no fork: the capture is a scratch file worn as stdout, herald's relay
   ; a dump at the end; stderr stays on the console
   hark-n {}
   ; an unknown word answers (), never a line on the console: `$(shell command -v cc)` asks
   (hark1 argv tee)
     (!(two? (k-prog argv)) ? ()
        (: w (worn ())
           k (1 + peep hark-n 0 0)
           _ (pin hark-n 0 k)
           p ("/tmp/.hark" + show k)
           q (open p "w")
           (!(port? q) ? ()
              (: z (open "/dev/null" "r")         ; the child reads nothing, as a hosted hark's
                 _ (wear [(port? z ? z (k-slot w 0)) q (k-slot w 2)])
                 d (k-spawn argv)
                 st (charm? d && 0 <= d ? (k-wait d) 127)
                 _ (wear w)
                 _ (close q)
                 _ (port? z ? (close z) 0)
                 r (open p "r")
                 t (port? r ? (slurp r @ b (close r, b)) "")
                 (unlink p, (tee ? (puts t) 0), ((charm? st ? st 0) . t))))))
   (k-hark argv) (hark1 argv 0)
   (k-herald argv) (hark1 argv 1))

; processes: programs in memory of their own (src/inle/sys.c). the starting task stands in
; for one and answers its status once the kernel's pipe reads to its end. one task pumps
; them all, a forked child as well as a started one: it starts with the first, and while
; every process waits on a call it heeds the bell (kbell), which whatever may let one go on
; rings, 10 ms standing in for what it misses. once kpump finds none it stands down and asks
; again, so a process started as it ends still has a pump. it wears /dev/null, not the stdio
; it was twirled with: a pipeline stage's pipe it wore would never end
(: k-nul (string 0)
   (k-words l) (foldl (\ s w (s + (w + k-nul))) "" l)
   k-pumping {}
   (k-pumps _) (k-pumping 0 ? () (pin k-pumping 0 1, twirl k-pumper 0, ()))
   (k-pumper _) (: z (open "/dev/null" "w")
                   _ (port? z ? (wear [z z z]) 0)
                   b ((cite 'posix 'fdopen) (kbell 0))
                   (k-pump b, close b, port? z ? (close z) 0))
   (k-pump b) (kpump 0 @ 0 (pin k-pumping 0 0, kpump 0 = 0 ? () (pin k-pumping 0 1, k-pump b))
                         2 (rest 0, k-pump b)
                         _ (heed b 10, k-pump b))
   ; love's own process wakes from /proc/image; where none stands, love bakes one there the
   ; first time, as a process, and kfs.c keeps it. bake and wake run bare. a bake that leaves
   ; no image says so: every love process after it reads its sources
   k-img "/proc/image"
   (k-image _) (two? (stat k-img) ? ()
                (k-procrun ["/proc/self/exe" "bake" k-img] @ s
                 (two? (stat k-img) ? ()
                  (say err ("love: no image baked (status " + show s + "): its processes read their sources"),
                   put err 10))))
   (k-procrun argv) (k-procrun1 kproc argv)
   ; ..by kproc, or kinit's pid 1
   (k-procrun1 start argv)
     (elem 47 <argv || elem <argv ["bake" "wake"] ? () (k-image 0),
      start (k-words argv) (k-words (environ 0)) @ r
        (!(two? r) ? (say err (<argv + ": " + show r), put err 10, 126)
           (: me (getpid 0) _ (pin k-held me <r) q (cite 'posix 'fdopen >r)
              (k-pumps 0, slurp q, close q, pull k-held me 0, kreap <r @ s (charm? s ? s 1)))))
   ; init: argv as pid 1, the kernel waiting on it, n starts at most (() none). an exit 0
   ; starts a fresh one; any other end is a blue screen and a fresh one, and a third in a minute
   ; keeps the screen up, asking: restart, reboot, or love's repl. -> the statuses, the last first
   (k-inits argv n) (k-inits1 argv n () ())
   (k-inits1 argv n ends sts)
     (n == 0 ? sts
      (: s (k-procrun1 kinit argv)
         now (clock 0)
         e (s = 0 ? ends (now . filter (t \ now - t < 60000) ends))
         ss (s . sts)
         m (charm? n ? (n - 1) n)
         (? (s = 0) (k-inits1 argv m e ss)
            (#e < 3) (k-blue argv s "restarting", rest 1000, k-plain 0, k-inits1 argv m e ss)
            (k-blue argv s "three times in a minute", k-ask 0 @
              'restart (k-plain 0, k-inits1 argv m () ss)
              'reboot (k-plain 0, (cite 'posix 'sync) 0, reset 0)
              _ (k-plain 0, ss)))))
   k-esc (string 27)
   (k-blue argv s why)
     (puts (k-esc + "[44;97m" + k-esc + "[2J" + k-esc + "[H"),
      puts ("\n  inle: init " + <argv + (s > 128 ? (" ended by signal " + show (s - 128)) (" exited " + show s))
            + ": " + why + "\n\n"))
   (k-plain _) (puts (k-esc + "[0m"), putc 10)
   ; a key from the console, the end of input love's repl
   (k-ask _) (puts "  r restart, b reboot, l love's repl: ",
              getc 0 @ c (? (c = 114) 'restart (c = 98) 'reboot (c = 108 || !(charm? c)) 'repl (k-ask 0)))
   ; `proc PROG ARGS ..`: love's PROG as a process, woken from the machine's own image
   (proc-main args) (k-procrun args)
   _ (pins (cite 'verbs 'tab) 'proc proc-main))

; a woken crew's seat-doors wrappers (main.c) read the door off the tablet: aim them here
(elem 'seat-doors (names ()) ?
   (pin seat-doors 0 k-spawn, pin seat-doors 1 k-spawnio, pin seat-doors 2 k-spawnmap,
    pin seat-doors 3 k-wait, pin seat-doors 4 k-tether, pin seat-doors 5 k-still,
    pin seat-doors 6 k-hark, pin seat-doors 7 k-herald, pin seat-doors 8 k-exec)
   0)

; the crew off the registry's miss, every boot: the load is idempotent, its source row the guard
((cite 'verbs 'fills) crewload)

; each verb a name in /usr/bin, a link to love, so another shell's PATH finds it as a hosted
; nest's links do: sys.c wakes a link to /proc/self/exe as the verb its name says
(each (keys (cite 'verbs 'tab)) (v \ (cite 'posix 'symlink) "/proc/self/exe" ("/usr/bin/" + show v)))
; who a process is, for a program that asks by name: root, at home, its shell sh
(: mkdir (cite 'posix 'mkdir)
   (lay p t) (open p "w" @ q (port? q ? (say q t, close q)))
   (mkdir "/etc" 493, lay "/etc/passwd" "root:x:0:0:root:/home:/bin/sh\n", lay "/etc/group" "root:x:0:\n"))

; a boot line's init=PROG is pid 1, and the kernel waits on it; love's repl once it is let go
(string? bootinit ? (k-inits [bootinit] (), (cite 'cli 'shell 0), quit 0) 0)

; the boot line is a hosted love's, here in the kernel: -l FILE loads FILE, the rest of the line
; its argv, and -e EXPR evals it; either then quits 0. else the program runs: a process where the
; kernel runs them (x64 a64 rv64 wasm), woken from the image, else a task. an empty line or a bare --:
; pier, lush in its first pane; once that ends or fails, the console shell, which a bare `love`
; asks for at once
(: cmdline ("love" . bootargv) argv cmdline)
(: (procs? m) (elem m ["x86_64" "aarch64" "riscv64" "wasm32"])
   up ((cite 'posix 'uname) 0 @ u (two? u && procs? (u 4)))
   (kfail a b) (== a 'leave ? (quit b) (say err ";; ", print err a, say err " ", print err b, put err 10, quit 1))
   ; a path the seat lacks is looked for under /love, so `-l test/kernel/all.l` runs anywhere
   (k-at p) (two? (stat p) || 47 = peep p 0 0 ? p ("/love/" + p))
   ; a loaded file's argv is love, itself, then the words after it
   (k-load f t) (k-slurp (k-at f) @ s
                (string? s ? (ev [': 'argv ['\ ("love" . f . t)]], trap (_ \ (k-run-text s) ()) () kfail)
                   (say err ("love: cannot open " + f), put err 10, quit 1)))
   (k-eval x) (sounds x @ 'torn (say err "love: -e: unfinished form", put err 10, quit 2)
                         (d @ (a . u)) (trap (_ \ (puts (show (ev 'ev (atom? u ? a d))), putc 10)) () kfail, quit 0))
   (flags l) (l @ ("-l" . f . t) (k-load f t, quit 0)
                  ("-e" . x . _) (k-eval x)
                  ("--" . t) t
                  l)
   ; a program's process argv: a verb or a love file is love's, a binary its own, a #! script
   ; its reader's, one hop
   (procv argv h) (: a0 <argv as >argv
                     (!(nil? (cite 'verbs 'word a0)) ? ("/proc/self/exe" . argv)
                        (: p (k-at a0) t (two? (stat p) ? (k-slurp p)) g (string? t && 0 < h ? (k-bangv t p as))
                           (? (two? g) (procv g (h - 1))
                              (k-code? t) ((elem 47 p ? p ("./" + p)) . as)
                              (string? t) ("/proc/self/exe" . p . as)
                              ()))))
   (gone w) (say err (w + ": not found"), put err 10, 127)
   prog (flags bootargv)
   here (prog @ ["love"] 1 _ 0)
   _ (two? prog && !here ?
        (: r (? up (procv prog 1 @ v (two? v ? (k-procrun v) (gone <prog)))
                (: _ (hear kfail) pr (k-prog prog) (two? pr ? (<pr >pr) (gone <prog))))
           (quit (charm? r ? r 0))))
   (? here 0
      up (k-procrun ["/proc/self/exe" "pier" "--here"] @ s
           (s = 127 ? (k-procrun ["/proc/self/exe" "lush"]) s))
      (: pp (k-prog ["pier" "--here"])
         pr (two? pp ? pp (k-prog ["lush"]))
         (two? pr ? (trap (_ \ <pr >pr) () (a \ b \ 0)) 0))))
(cite 'cli 'shell 0)
