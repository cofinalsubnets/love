; the code arena under churn: (arena 0) is [mapped bumped free spans], the bytes of the chunks
; installs own, how far their bump has run, the free list's bytes and its length. rounds of
; glazed lambdas of varied size, the last 40 kept live, each round's dead finalized by a major:
; a fit takes a span's front, so the free list gains a span only at a live blob, and once every
; one is dead the arena is where it began
; -- each span handed back whole, merged with its neighbours, the bump retracted. a churn that
; outruns the bump chunk maps another, and the old one's tail joins the free list: the live bytes
; are where they began, with one span more. which churn outruns it rides on where mmap lays the
; chunks, so the law runs again with the chunk left less room than its peak: a peak the free list
; held, or a fill that maps a chunk, leaves no such room, and the second run stands down. where a
; lambda does not compile when made (love0, LOVE_NO_GLAZE, a hot-calls count) this stands down.
(: (arz-src k i) (: (go j b) (j = 0 ? b (go (j - 1) ['+ b ['* 'x (i + j)]])) ['\ 'x (go k 'x)])
   (arz-mk i) (ev (arz-src (1 + (i * 7) % 13) i))
   (arz-round r live) (: (go i l) (i = 120 ? l (: f (arz-mk (r * 1000 + i)) (go (i + 1) (f 1, take 40 (f . l))))) (go 0 live))
   ; m folds a figure from each round's end, before its dead are collected
   (arz-churn r live acc m) (r = 4 ? acc (: l (arz-round r live) a (m acc) _ (please 1) (arz-churn (r + 1) l a m)))
   (arz-live a) (a 1 - a 2)                                  ; bumped less free: what blobs hold
   ; answers [spans-bounded back-where-it-began peak-over-the-bump chunks-mapped]
   (arz-law _) (: _ (arz-churn 3 () 0 (a \ a))                  ; a round first, so a first-call compile of these lands before a0
                  _ (please 1) _ (please 1) a0 (arena 0)
                  most (arz-churn 0 () [0 0] (a \ [(max (a 0) (arena 0 3)) (max (a 1) (arena 0 1 - a0 1))]))
                  _ (please 1) _ (please 1) e (arena 0)
                  k ((e 0 - a0 0) // 1048576)
                  [(most 0 <= a0 3 + 41)                     ; merged, a new span ends at a live blob: the 40 kept, and one past them
                   (k = 0 ? (a0 = e) (k = 1 && arz-live a0 = arz-live e && e 3 <= a0 3 + 1))
                   (most 1) k])
   (arz-now? _) (: b (arz-live (arena 0)) f (arz-mk 1) (nat? f && b < arz-live (arena 0)))
   ; live fillers to just under g of room: big ones to near the mark, then small ones; 'miss
   ; when one maps a chunk
   (arz-gap _) (arena 0 0 - arena 0 1)
   (arz-fill g m keep) (: d (arz-gap 0 - g)
                          (arena 0 0 > m ? 'miss (d <= 0 ? keep (arz-fill g m (ev (arz-src (d > 4096 ? 60 1) #keep) . keep)))))
   (test (4 = tally (arena 0))
         (arz-now? 0 ? (: r (arz-law 0) keep (r 2 > 1024 ? (arz-fill (r 2 - 64) (arena 0 0) ()) 'miss)
                          (r 0 && r 1 && (keep = 'miss || (arz-law 0 @ t (t 0 && t 1 && keep != 'miss)))))
            1)))
