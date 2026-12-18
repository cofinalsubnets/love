; the egg lane: nothing woke and nothing stands at /proc/image, so the first love process
; bakes one there (kstart.l's k-image), a process after it wakes from that, and it stays
(: img "/proc/image"
   (wr p s) (open p "w" @ q (port? q ? (say q s, close q, 1) 0))
   _ (test (kwoke = 0) !(two? (stat img)) !(wr img "no"))
   _ (test (0 = proc-main ["love" "-e" "0"]) (two? (stat img)))
   _ (test (7 = proc-main ["love" "-e" "(quit 7)"]))
   _ (test !(wr img "no") ('erofs = unlink img) ('erofs = rename img "/tmp/i")
           (wr "/tmp/i" "no" && 'erofs = rename "/tmp/i" img))
   0)
