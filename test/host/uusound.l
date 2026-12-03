; test/host/uusound.l -- test/uusound.l's laid run of a `:` against love's own, and prel.l's
; boxset, read out of the source here, against every name the run reads empty, on seeded random
; lets. it answers (uusound lets disagreeing unboxed checks): every let agrees, every name read
; empty is boxed, and more than one in 5 lets checks one
(: us-run (hark ["sh" "-c" "(cat test/00-init.l test/uu.l test/uubox.l test/uuearly.l test/uuhoist.l test/uusound.l; echo \"(borrow 'posix) (putx (sd-diff 100))\") | out/love 2>&1"])
   (test (two? us-run) (<us-run = 0) (>us-run @ (_ + "(uusound 200 0 0 0 0 checks)" + _) 1 0)
     ,
    test_fin (),
    puts "uusound: ok\n"))
