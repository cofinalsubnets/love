; test/gate/proberun.l -- the love swd probe's own image: one for its sram, run in place of the
; probe's until a reset brings the flash's back, or the rom's usb boot, which takes a new one.
;   love proberun.l TTY IMAGE   run IMAGE (a flat image for sram's base) from the probe's sram
;   love proberun.l TTY boot    the probe into the rom's usb boot
; either way the probe leaves the bus, so nothing more is said to it
(borrow "swd.l")
(: (fail m) (say err ("proberun: " + m + "\n"), quit 1)
   as >argv
   _ (#as < 2 ? (fail "usage: love proberun.l TTY IMAGE|boot") 0)
   w (probe-wire (as 0))
   _ (? (as 1 = "boot") (w 'boot 0)
        (: s (uread (as 1) @ [1 s] s (fail ("cannot read " + as 1)))
           (w 'load s ? (say out ("proberun: " + show #s + " bytes running from sram\n"))
              (fail "the probe refused the image (too long, summed wrong, or no sram entry)"))))
   0)
