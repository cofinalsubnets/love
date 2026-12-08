; test/host/uuearly.l -- test/uuearly.l's laid early-read rule against ev.l's and glaze.l's own
; rows, and its near against test/uubox.l's on prel.l's breads, read out of the source here, on
; seeded random lets. it answers (uuearly lets disagreeing early): every let agrees, more than one
; in 20 reads a name early and one in 10 near
(: ue-run (hark ["sh" "-c" "(cat test/00-init.l test/uu.l test/uubox.l test/uuearly.l; echo \"(borrow 'posix) (putx (er-diff 100))\") | out/love 2>&1"])
   (test (two? ue-run) (<ue-run = 0) (>ue-run @ (_ + "(uuearly 100 0 early)" + _) 1 0)
     ,
    test_fin (),
    puts "uuearly: ok\n"))
