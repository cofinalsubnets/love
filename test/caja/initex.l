; test/caja/initex.l -- caja as tex -ini -interaction=batchmode, tripman's line lengths:
; each DIR holds NAME.tex for its basename NAME, and the job runs there as tex would; a
; NAME-2.tex beside it runs next as `&NAME NAME-2', on the format the first wrote.
;   love test/caja/initex.l TFMDIRS DIR..   TFMDIRS :-separated, paths absolute
(: _ (borrow posix caja-tex)
   (base d) (: (go k) (k < 0 || d k = 47 ? (snip d (k + 1) #d) (go (k - 1))) (go (#d - 1)))
   (split s) (: (go k a acc) (? (k >= #s) (rev (snip s a k . acc))
                                  (s k = 58) (go (k + 1) (k + 1) (snip s a k . acc))
                                  (go (k + 1) a acc))
                (go 0 0 ()))
   tfms ("./" . map (\ d (d + "/")) (split (argv 1)))
   (run l)
    (tex-run {'line l 'interaction 0 'max-print-line 72 'error-line 64 'half-error-line 32
              'tex-inputs ["./"] 'tfm-dirs tfms})
   (job d)
    (: n (base d)
       (chdir d, run (n + ".tex"),
        open (n + "-2.tex") "r" @ q (hot? q ? (close q, run ("&" + n + " " + n + "-2")))))
   _ (map job >>argv)
   0)
