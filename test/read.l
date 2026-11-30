; read: a text's first form, parsed and never run; reads: every form; load: every form run
(: (zs s) ((: (g i) (? (i < tally s) (. (s i) (g (1 + i))))) 0)   ; string -> chars
   (run x) (ev 'ev x)
 (test
  ('(+ 1 2) = read (zs "(+ 1 2)"))           ; the plain lane, as data
  ('(1 + 2) = read "(1 + 2)")                ; infix stays as written: opfix is eval's
  (3 = run (read "(1 + 2)"))                 ; ..and runs to the sum
  (7 = run (read (zs "(1 + 2 * 3)")))        ; right-assoc, same as ev
  (197 = run (read (zs "($\"ab\" + 2)")))    ; one binds tightest, same as ev
  (1 = run (read (zs "(!0)")))               ; sigils factor mid-form; a bare "!0" is two datums
  ('x = run (read (zs "'x")))                ; quote is the reader's
  ('! = caup (run (read (zs "'(a ! b)"))))   ; quoted operators stay data
  !(lit? (read "(\\ x (x + 1))"))            ; a lambda read is its source, not a closure
  (5 = run (read (zs "(\\ x (x + 2))")) 3)   ; ..which runs to one
  ('zq = read "zq")                          ; a name read is the name, never its value
  !(read (zs ""))                            ; nothing readable is nothing
  !(read (zs "(+ 1"))                        ; an unfinished shape is nothing
  (1 = read (zs "1"))
  (-16 = read "-0x10") (1.5 = read "1.5")    ; numerals read as their numbers
  ; reads: every form of a port, parsed, none run
  ('((: zr 41) (zr + 1)) = reads (tap (zs "(: zr 41) (zr + 1)")))
  !(reads (tap (zs "")))
  ; load: every form of a port runs, the last answers
  (42 = load (tap (zs "(: zq 41) (zq + 1)")))   ; defines land: the second form sees the first's
  !(load (tap (zs "")))
  (7 = load (tap (zs "1 2 (3 + 4)")))        ; forms run in order; the last one answers
  ; a text in place of a port, for all three
  ('(1 + 2) = read "(1 + 2) 3")
  ('((1 + 2) 3) = reads "(1 + 2) 3")
  (7 = load "1 (3 + 4)")
  !(reads "") !(load "")))

; load runs a form and reads does not: a form that pins a global as it runs
(: zran {})
(: s "(pin zran 'ran 1)"
   (zs s) ((: (g i) (? (i < tally s) (. (s i) (g (1 + i))))) 0)
 (test
  (reads (tap (zs s)), !(peep zran 'ran ()))
  (load (tap (zs s)), peep zran 'ran ())))

; read takes chars (above), a port, or a hand-built charms
(: (zs2 s) ((: (g i) (i < #s ? (s i . g (1 + i)))) 0)
 (test
  ('(* 2 3) = (read (tap (zs2 "(* 2 3)"))))      ; a port: read lifts the hot charms
  (1 = (read (49 . (_ \ ()))))))              ; a hand-built one-cell charms: "1"
