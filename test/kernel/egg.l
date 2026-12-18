; the egg lane: nothing woke and nothing is served at /proc/image, so the first love process
; bakes one (kstart.l's k-image), and a process after it wakes from that
(: img "/tmp/.love.img"
   _ (test (kwoke = 0) !(two? (stat "/proc/image")) !(two? (stat img)))
   _ (test (0 = proc-main ["love" "-e" "0"]) (two? (stat img)))
   _ (test (7 = proc-main ["love" "-e" "(quit 7)"]))
   0)
