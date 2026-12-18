; holo's xtensa objects through its own link: _start calls FN in another object (a slot0
; call0), FN jumps inside its own section (resolved in place), and _start reads VAL's
; address from an abs32 word. 5 + 7 + 30, exit 42. XT_OUT names the linux ELF it writes.
; a 600 KB object between them puts FN past call0's reach and _start's H past j's: each goes
; by a veneer the link lays after its section. FN's 5 is an l32r from b's .literal, laid
; behind b's code as gcc's literals are
(borrow 'posix)
(borrow 'holo)
(: a (objsecs 'xtensa
        [[".text" 1 6 4 [['label '_start] ['li 'r0 0] ['li 'r1 7] ['call 'FN] ['mov 'r9 'r2]
                         ['align 4] ['jmp 'L1] ['raw [0]] ['raw [['fix 4 'abs32 'VAL 0]]] ['label 'L1] ['lapool 'r1]
                         ['ld 'r1 'r1 0] ['add 'r4 'r9 'r1] ['li 'r0 119] ['sys]
                         ['align 4] ['label 'H] ['mov 'r2 'r0] ['add 'r2 'r2 'r1] ['ret]]]]
        '("_start" "H") () () ())
   pad (objsecs 'xtensa [[".text" 1 6 4 [['raw (map (_ \ 0) ^600000)]]]] () () () ())
   b (objsecs 'xtensa
        [[".literal" 1 6 4 [['align 4] ['label 'LIT] ['raw [5 0 0 0]]]]
         [".text" 1 6 4 [['align 4] ['label 'FN] ['l32r 'r0 'LIT] ['jmp 'G] ['trap] ['label 'G] ['jmp 'H] ['trap]]]
         [".data" 1 3 4 [['align 4] ['label 'VAL] ['raw [30 0 0 0]]]]]
        '("FN") '("VAL") () ())
   (ld-write (getenv "XT_OUT") (ldlink 'xtensa 0 () [["a.o" (string a)] ["pad.o" (string pad)] ["b.o" (string b)]] "love" () () ()),
    puts "xtlink: three objects linked, a call0 and a j by veneers, an l32r from .literal\n", 0))
