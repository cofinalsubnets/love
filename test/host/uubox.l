; test/host/uubox.l -- test/uubox.l's laid boxset against prel.l's on seeded random lets. a baked
; image mops boxset, so the file runs in an unbaked LOVE_NO_MOP boot, where it is on the book.
; it answers (uubox lets disagreeing boxes): every let agrees, and more than 100 of 400 box
(: ub-run (hark ["sh" "-c" "cat test/00-init.l test/uu.l test/uubox.l | env LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 out/love 2>&1"])
   (test (two? ub-run) (<ub-run = 0) (>ub-run @ (_ + "(uubox 400 0 boxes)" + _) 1 0)
     ,
    test_fin (),
    puts "uubox: ok\n"))
