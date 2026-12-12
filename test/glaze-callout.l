; --- test/glaze-callout.l: the call-out and counted-fold lanes answer as the interpreter ---------
; a call's answer that is not a fixnum, or a sum past a fixnum, resumes the loop where it stands,
; so no call runs twice; a bound not a fixnum takes the interpreter; the loop's own test is the one
; laid. each row is [answer calls]. test_hook runs it hot and eager, and eager each of the six is
; native as it is made
(cite 'posix ? (borrow 'posix))
; the counted fold's bound, alone in its form as a program writes it
(: fold (\ n ((: (go i a) (i < n ? (go (i + 1) (a + i)) a)) 0 0))
   w (foldl (\ a i (a + fold i)) 0 ^1100)
   got [w (fold 3.5) (fold -2.5) (fold 'x)]
   (puts ("glaze-fold: " + (got = [221228700 6 0 0] ? "ok" (show got)) + "\n")))
(: L {} (pf i) (pin L 'f (1 + peep L 'f 0), (i = 5 ? 1.5 i))
   (pb i) (pin L 'b (1 + peep L 'b 0), (i = 3 ? 4611686018427387903 i))
   (pg i) (pin L 'g (1 + peep L 'g 0), i * 10)
   (id1 i) i)
(: (calls k t) (: n0 (peep L k 0) r (t ()) [r (peep L k 0 - n0)])
   fr (ev '(\ f n ((: (go i a) (? (< i n) (go (+ i 1) (+ a (f i))) a)) 0 0)))
   frm (ev '(\ f n ((: (go i a) (? (< i n) (go (+ i 1) (* a (f (+ i 1)))) a)) 0 1)))
   frle (ev '(\ f n ((: (go i a) (? (<= i n) (go (+ i 1) (+ a (f i))) a)) 0 0)))
   gl (ev '(\ n ((: (go i a) (? (< i n) (go (+ i 1) (+ a (pf i))) a)) 0 0)))
   gb (ev '(\ n ((: (go i a) (? (< i n) (go (+ i 1) (+ a (pb i))) a)) 0 0)))
   gle (ev '(\ n ((: (go i a) (? (<= i n) (go (+ i 1) (+ a (pg i))) a)) 0 0)))
   _ (foldl (\ a i (a + fr id1 2 + frm id1 2 + frle id1 2 + gl 2 + gb 2 + gle 2)) 0 ^1100)
   got [(calls 'f (_ \ fr pf 10)) (calls 'b (_ \ fr pb 6)) (calls 'b (_ \ frm pb 4)) (calls 'g (_ \ frle pg 4))
        (calls 'f (_ \ gl 10)) (calls 'f (_ \ gl 3.5)) (calls 'b (_ \ gb 6)) (calls 'g (_ \ gle 4))]
   want [[41.5 10] [4611686018427387915 6] [36893488147419103224 4] [100 5]
         [41.5 10] [6 4] [4611686018427387915 6] [100 5]]
   nats (map nat? [fr frm frle gl gb gle])
   eager (elem 'getenv (names ()) ? (getenv "LOVE_GLAZE_HOT" = "eager") 0)
   (puts ("glaze-callout: " + (got = want && (!eager || all id nats) ? "ok" (show [got nats])) + "\n")))
