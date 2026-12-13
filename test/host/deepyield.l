; test/host/deepyield.l -- a task deep in a recursion, working at its foot, beside a peer that
; rests and times each rest. a switch copies the stack, so the deep task passes over most of its
; fairness yields: the peer still has its turns, and they are few against the yields. run by
; test/host/run.l on the interpreter, where the counts are the same each run; D the depth, W the
; work, and the line it prints is the measure (ms, the peer's turns and longest wait, collections)
(: (num s d) (string? s ? (: (dg i n) (i < #s ? (dg (i + 1) (n * 10 + s i - 48)) n) (dg 0 0)) d)
   D (num (getenv "D") 100000)  W (num (getenv "W") 300000)
   box {'stop 0 'n 0 'max 0}
   (work k) (? (< k 1) 0 (work (- k 1)))
   (sm n) (? (< n 1) (work W) (+ 1 (sm (- n 1))))
   _ (twirl (_ \ (: (go _) (box 'stop ? ()
        (: t (clock 0) _ (rest 0) d (clock 0 - t)
           (pin box 'n (box 'n + 1), (d > box 'max ? (pin box 'max d) 0), go 0)))
      (go 0))) ())
   _ (rest 0)
   _ (pins box 'n 0 'max 0)
   t0 (clock 0) g0 (gauge 0) r (sm D) g1 (gauge 0) t1 (clock 0)
   turns (box 'n)  fair (g1 16 - g0 16)
   _ (putx ['depth D 'ms (t1 - t0) 'peer-turns turns 'peer-max-wait-ms (box 'max) 'gcs (g1 3 - g0 3) 'fair fair], putc 10)
   _ (pin box 'stop 1)
   (assert (r = D), assert (turns > 0), assert (turns * 8 < fair)))
