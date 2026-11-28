; test/borrow.l -- borrow with names: a module whole, only the members named, one under
; another name, the rest left to what was borrowed before; a member or a module missing
; scares; a quoted name still borrowed; and nothing evaluated, a module chosen as the
; program runs borrow-of's, a form given to borrow read as names

(module (bwone bw-uno bw-dos bw-tres) (: bw-uno 1 bw-dos 2 bw-tres 3))
(module (bwtwo bw-cuatro) (: bw-cuatro 4))
(module (bwthree bw-cinco) (: bw-cinco 5))
(module (bwfour bw-seis) (: bw-seis 6))
(module (bwfive bw-dos bw-tres) (: bw-dos 22 bw-tres 33))
(borrow bwfive)
(borrow (bwone bw-uno (bw-dos bw-two)) bwtwo)
(borrow 'bwthree)
(borrow-of (cite 'bwfour))
(: (miss f) (trap f 0 (a \ b \ [a b]))
   (test (bw-uno = 1) (bw-two = 2) (bw-cuatro = 4) (bw-cinco = 5) (bw-seis = 6) (bw-dos = 22) (bw-tres = 33)
         (miss (_ \ borrow (bwone bw-nada)) = ['no-member ['bwone 'bw-nada]])
         (miss (_ \ borrow (bwnada bw-uno)) = ['no-module 'bwnada])
         (miss (_ \ ev ['borrow ['cite ['\ 'bwfour]]]) = ['no-module 'cite])
         (<(miss (_ \ ev ['borrow ['quote 'bwfour]])) = 'no-module)))
