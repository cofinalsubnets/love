; test/caja/trip.l -- one of tripman's two runs of caja in DIR, which holds trip.tex and trip.tfm:
; pass 1 is `\input trip', which dumps trip.fmt, and pass 2 `&trip  trip', at tripman's line lengths
;   love test/caja/trip.l DIR PASS   DIR absolute
(: _ (borrow posix caja-tex)
   (run l)
    (tex-run {'line l 'max-print-line 72 'error-line 64 'half-error-line 32
              'tex-inputs ["./"] 'tfm-dirs ["./"]})
   _ (chdir (argv 1))
   _ (run (argv 2 = "1" ? "\\input trip" "&trip  trip "))
   0)
