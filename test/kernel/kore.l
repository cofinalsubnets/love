; kore's fs tools on the rung-2 tree -- the rung-2 gate: ls, cp, mv, rm,
; mkdir, touch, pwd smoke on the kernel. src/apps/kore/{text,core,fs}.l load
; just before this file (test/kernel/all.l's roster), with kore0.l's identity `quit` pinned
; ahead of them, so a main answers its exit code instead of leaving; every effect
; is then proved on the tree itself, and unmade at the foot. (The tools print
; their usual output to the console mid-corpus; that is the smoke, not a mess.)

(borrow 'kore) ; the applets ride module 'kore -- the cat's kore files above just registered it

(: (rd p) (open p "r" @ q (port? q ? (slurp q @ s (close q, s)) ()))
   (wr p s) (open p "w" @ q (port? q ? (say q s, close q, 1) 0))
   d "/tmp/l-kore"
 (test
   (0 = pwd-main ())                          ; prints the seat, answers 0
   (nil? (signal 2 1))                        ; tee -i's: the posix word answers here too
   (0 = mkdir-main ["-p" (d + "/a/b")])
   (udirp (d + "/a/b"))
   (wr (d + "/f") "hi kore")
   (0 = ls-main [d])
   (2 = ls-main ["/tmp/l-kore-ghost"])        ; a miss says so and exits 2, GNU's status
   (0 = cp-main [(d + "/f") (d + "/a")])      ; a dir destination pulls the name in
   ("hi kore" = rd (d + "/a/f"))
   (0 = touch-main [(d + "/t")])              ; be there, and be now
   (two? (stat (d + "/t")))
   (0 = mv-main [(d + "/t") (d + "/t2")])
   (stat (d + "/t") = 'enoent)
   (two? (stat (d + "/t2")))
   (0 = rm-main [(d + "/t2")])
   (stat (d + "/t2") = 'enoent)
   (0 = rm-main ["-r" d])                     ; the tree walks out bottom-up
   (stat d = 'enoent)))
