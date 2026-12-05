; test/law/ldgc.l -- holo's link under --gc-sections: a section no root reaches leaves with its
; symbols; a reached one keeps what its relocations name, a global at its strong definition;
; a debug section naming a dropped one still links

(borrow 'holo)
(: (ob secs fs gs ws) (string (objsecs 'x64 secs fs gs ws ()))
   a (ob [[".text" 1 6 16 [['label '_start] '(call keep) '(call wk) '(call ini) '(ret)]]
          [".text.ini" 1 6 16 [['label 'ini] '(ret)]]]
         '("_start" "ini") () '("ini"))
   b (ob [[".text.keep" 1 6 16 [['label 'keep] ['raw [['fix 8 'abs64 'lvar 0]]] '(ret)]]
          [".text.dead" 1 6 16 [['label 'dead] '(call dead2) '(ret)]]
          [".text.dead2" 1 6 16 [['label 'dead2] '(ret)]]
          [".text.wk" 1 6 16 [['label 'wk] '(ret)]]
          [".data.live" 1 3 8 [['label 'lvar] ['raw [1 2 3 4 5 6 7 8]]]]
          [".data.dead" 1 3 8 [['label 'dvar] ['raw [9 9 9 9 9 9 9 9]]]]
          [".debug_info" 1 0 1 [['raw [['fix 8 'abs64 'dead 0] ['fix 8 'abs64 'dead2 0]]]]]]
         '("keep" "dead" "dead2" "wk") '("lvar" "dvar") '("wk"))
   c (ob [[".text.wk" 1 6 16 [['label 'wk] '(nop) '(ret)]]
          [".text.ini" 1 6 16 [['label 'ini] '(nop) '(ret)]]]
         '("wk" "ini") () ())
   ins [["a.o" a] ["b.o" b] ["c.o" c]]
   (link gc) (cats (map (p \ string? p ? p (string p)) (ldlink 'x64 0 () ins "love" () () gc)))
   (syms s) (filter (e \ 0 < #<e) (ld-syms "out" s))
   (names s) (sort (map cap (syms s)))
   (addr s n) (filter (e \ <e = n) (syms s) @ l (two? l ? (<l 4) 0))
   on (link 1) off (link ())
   (test
      ; the dead pair and the dead datum leave, the rest stays
      (all (n \ elem n (names on)) ["_start" "keep" "lvar" "wk"])
      (all (n \ nelem n (names on)) ["dead" "dead2" "dvar"])
      (all (n \ elem n (names off)) ["dead" "dead2" "dvar"])
      (#on < #off)
      ; and their bytes with them: wk, past them without the pass, moves down
      (addr on "wk" < addr off "wk")
      ; the weak wk gave way to c's strong one: kept whole without the pass, gone with it
      (elem "wk.lost" (names off))
      (nelem "wk.lost" (names on))
      ; the first object's own weak ini gives way to c's strong one, as crt0's __love_start does
      (elem "ini" (names on))
      (addr on "ini" > addr on "keep")))

(test_fin (), say err "test/law/ldgc: ok", put err 10, 0)
