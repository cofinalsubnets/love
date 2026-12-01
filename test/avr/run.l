; one avr image run in avrrun.l as the uno's chip: AVR_BIN the flash bytes, AVR_MAX the steps.
; prints the uart's bytes, and whether it stopped
(borrow 'holo)
(borrow '(posix bytes))
(: img (open (getenv "AVR_BIN") "r" @ q (slurp q))
   s (ar-run (ar-new 'atmega328p img) (read (getenv "AVR_MAX")))
   (puts ("avr: halt " + show (s 'halt) + " steps " + show (s 'n) + " out " + show (rev (s 'out)) + "\n")))
