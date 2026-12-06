; test/gate/knifs.l -- no knif (kmain.c's own words) is bound in the hosted book: a bake freezes
; any name it can resolve, so a hosted binding stands in for the kernel's in every baked caller.
; a word both sides answer is a door (love.h). tty, a hosted word laid in the same shape, holds
; the check to catching one
; usage: love test/gate/knifs.l src/inle/kmain.c
(borrow 'kore)
(: ls (uread <>argv @ r (two? r ? (split "\n" <>r) ()))
   (from l) (? (atom? l) () (0 <= subidx <l "section(\"knifs\")" 0) >l (from >l))
   (upto l) (? (atom? l) () (0 <= subidx <l "};" 0) [<l] (<l . upto >l))
   (word l) (l @ (a + "{\"" + n + "\"" + b) n "")
   ks (filter (n \ 0 < #n) (map word (upto (from ls))))
   bk (names ())
   (bound n) (elem (read n) bk)
   hit (filter bound ks)
   bad (? (#ks < 8) ("found " + show #ks + " knifs, the table's shape moved")
          !(bound (word "  {\"tty\", {.k = nif_tty}},")) "the check misses a bound word"
          (two? hit) ("bound in the hosted book: " + show hit)
          "")
   (puts (0 < #bad ? ("FAIL knifs: " + bad + "\n")
                     ("  knifs: ok -- " + show #ks + " kernel words, none bound in the hosted book\n")),
    quit (0 < #bad ? 1 0)))
