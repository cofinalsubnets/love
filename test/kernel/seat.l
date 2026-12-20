; test/kernel/seat.l -- a love process asks inle for the card and the paper as the kernel does:
; it gets what the kernel gets when both are free, EBUSY (no paper) while the kernel holds one,
; and what it holds at its end comes back. a seat with no card or no paper answers the same
; refusal on both sides
(borrow 'horn)
(: o "/tmp/seat.out"
   ; love -e x as a process, its stdout -> what it wrote, less the 0 its -e answers
   (inproc x) (: w (worn ())
                 q (open o "w")
                 _ (wear [<w q q])
                 _ (proc-main ["love" "-e" x])
                 _ (wear w)
                 _ (close q)
                 r (open o "r")
                 (slurp r @ t (close r, snip t 0 (#t - 2))))
   hopen "(borrow 'horn) (horn 48000 2 @ h (puts (nom? h ? (show h) \"port\")), 0)"
   popen "(puts (show (kpaper 1)), 0)"
   kh (horn 48000 2)
   card (!(nom? kh))
   _ (card ? (close kh) ())
   h1 (inproc hopen)                                   ; free: it opens, and ends holding it
   kb (horn 48000 2)                                   ; ..so the kernel's open comes back
   back (!(nom? kb))
   h2 (inproc hopen)                                   ; the kernel holding it
   _ (back ? (close kb) ())
   kp (kpaper 1)
   _ (kpaper 0)
   p1 (inproc popen)                                   ; free, ends holding the paper
   kp2 (kpaper 1)                                      ; given back at its end
   p2 (inproc popen)                                   ; the kernel holding it
   _ (kpaper 0)
   fails (? (card && h1 != "port") ("the card free: a process wrote " + show h1)
            (card && !back) "the card stayed with a process past its end"
            (card && h2 != "ebusy") ("the card held: a process wrote " + show h2)
            (!card && h1 != show kh) ("no card: the kernel " + show kh + ", a process " + show h1)
            (p1 != show kp) ("the paper free: the kernel " + show kp + ", a process " + show p1)
            (show kp2 != show kp) ("the paper after a process's end: " + show kp2 + ", not " + show kp)
            (p2 != show ()) ("the paper held: a process wrote " + show p2)
            ())
   _ (test (!(string? fails)))
 (puts (string? fails ? ("seat: failed: " + fails + "\n") "seat: ok\n")))
