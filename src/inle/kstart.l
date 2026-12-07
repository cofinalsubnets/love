; src/inle/kstart.l -- the kernel's boot after kposix.l, in a fresh writable layer: the words a
; cat names that this machine lacks, the kore cat (egg lane), the crew, then the boot line's
; program, else pier, else the console shell. kmain.c runs it last, kwoke saying which lane

; one absent nif the cat mentions would raise missing and bao's file-help quits the machine:
; a no-op for each the book and the posix module lack, retiring as the real nif lands.
; signal ignores; a duct is the only port here that half-closes
(: (signal n h) ())
(: (seal p how) (duct-seal p how))
(map (\ n (? (elem n (names ())) () (lit? (cite 'posix n)) () (ev [': [n 'x] ()])))
     '(hardlink spawn spawnmap fork exec herald wait still
       getpid getuid ttyfg setpg umask rusage rlimit setrlimit glean pipe fdopen dup dup2 connect listen
       bind accept recv send farend hark tty))

; the kore cat through the stream shell, seatless so the whole userland lands. egg lane only:
; re-loading over a woken image re-pins every sealed verb. the fs doors by value, as kposix.l's
(? kwoke 0
   (: (kwords s i j acc)
        (? (< j (tally s))
           (? (= 32 (peep s j 0))
              (? (< i j) (kwords s (+ j 1) (+ j 1) (. (snip s i j) acc)) (kwords s (+ j 1) (+ j 1) acc))
              (kwords s i (+ j 1) acc))
           (? (< i j) (rev (. (snip s i j) acc)) (rev acc)))
      open (cite 'posix 'open) close (cite 'posix 'close)
      (kslurp p) (: h (open (+ "/love/" p) "r") s (slurp h) _ (close h) s)
      (kcat l) (? (two? l) (+ (kslurp (cap l)) (kcat (cup l))) "")
      korecat (kcat (kwords korelist 0 0 ()))
      (load (tap ((: (g i) (? (< i (tally korecat)) (. (peep korecat i 0) (g (+ 1 i))))) 0)))))

; the crew off the registry's miss, every boot: the load is idempotent, its source row the guard
((cite 'verbs 'fills) crewload)

; the program word dispatches off the registry. an empty line is a pier, lush in its first
; pane; once that ends or fails, the console shell
(: cmdline (. "love" bootargv) argv cmdline)
(? (two? bootargv)
   (: _ (hear (\ a b (? (== a 'leave) (quit b)
                        (: _ (say err ";; ") _ (print err a) _ (say err " ") _ (print err b)
                           _ (put err 10) (quit 1)))))
      pr (k-prog bootargv)
      r (? (two? pr) ((cap pr) (cup pr))
           (: _ (say err (+ (cap bootargv) ": not found")) _ (put err 10) 127))
      (quit (? (charm? r) r 0)))
   0)
; a machine with no pier: lush on the console
(: pp (k-prog (. "pier" (. "--here" ())))
   pr (? (two? pp) pp (k-prog (. "lush" ())))
   (? (two? pr) (trap (\ _ ((cap pr) (cup pr))) () (\ a b 0)) 0))
(cite 'cli 'shell 0)
