; bench/held.l -- N tasks parked on pipes beside one client: ms for M round trips through an
; echo task, the scheduler's cost of holding idle tasks. N=400 out/love bench/held.l
(borrow 'posix)
(: (num s d) (string? s ? (: (dg i n) (i < #s ? (dg (i + 1) (n * 10 + s i - 48)) n) (dg 0 0)) d)
   N (num (getenv "N") 400)  M 20000
   (mk k acc) (k = 0 ? acc (mk (k - 1) (. (pipe 0) acc)))
   ps (mk N ())
   _ (each ps (p \ (twirl (_ \ (fdopen <p @ r (see r))) ())))
   a (pipe 0) b (pipe 0)
   ar (fdopen <a) aw (fdopen >a) br (fdopen <b) bw (fdopen >b)
   _ (twirl (_ \ (: (go _) (see ar @ c (c < 0 ? () (say bw "y", flush bw, go 0))) (go 0))) ())
   t0 (clock 0)
   (trip k) (k = 0 ? 0 (say aw "x", flush aw, see br, trip (k - 1)))
   _ (trip M)
   t1 (clock 0)
   (putx ['held N 'trips M 'ms (t1 - t0)], putc 10, (cite 'posix 'exit) 0))
