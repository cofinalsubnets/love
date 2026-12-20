; test/glaze2/door.l: the in-place fair by a hand-laid native. (door n) keeps a frame [n off entry0
; cell], asks the fair for n words and answers the bytes between Hp and Sp, halved, once back at
; its label: Sp is where it was, a waiting peer has had its turn, and the room is there
(: G2 (cite 'glaze2)  tctx (G2 'tctx)  tailA (G2 'tailA)
   nifx (cite 'glaze 'nifx)  tgt love-arch  row ((cite 'glaze 'targets) tgt)
   W (row 'word)  ro (reach-offset 0)
   lin (getenv "G2TAIL" = "lin")
   g (tctx tgt)  (mk _) (lin ? (mint 0) ((cite 'moon 'lomk) g))
   Gr (row 'g) Ir (row 'ip) Hr (row 'hp) Sr (row 'sp) Tr (row 'tmp)
   G (mk 0) H (mk 0) S (mk 0) I (mk 0)
   marks ([Gr Ir Hr Sr] + row 'keep)
   take [('cdef . marks) ['mov G Gr] ['mov H Hr] ['mov S Sr]]
   (leave ip sp) (: t (mk 0)
     [['ld t ip 0] ['mov Sr sp] ['mov Hr H] ['mov Gr G] ['mov Ir ip] ['mov Tr t] ('cuse . Tr . marks) '(ret)])
   t (mk 0) e (mk 0) b (mk 0) x (mk 0) ip (mk 0) q (mk 0) d (mk 0) sp (mk 0) i2 (mk 0)
   fs ([['label 'entry0]] + take + [['mov I Ir]
        ['lea t H (4 * W)] ['cmp S t] ['br 'below 'twin] ['add S S (-4 * W)]
        ['ld x S (4 * W)] ['st S 0 x] ['la e 'entry0] ['st S (2 * W) e] ['st S (3 * W) I]
        ['la b 'back] ['sub b b e] ['add b b b] ['add b b 1] ['st S W b]
        ['ld ip G (ro + 12 * W)] ['add ip ip (2 * W)]]
       + leave ip S
       + [['label 'back]] + take
       + [['ld i2 S (3 * W)] ['sub d S H] ['add d d 1] ['st S (4 * W) d] ['add i2 i2 (2 * W)] ['add sp S (4 * W)]]
       + leave i2 sp
       + [['label 'twin] ['ld q I W]] + leave q S)
   al (lin ? ((G2 'tailB) row fs) (tailA g () fs))
   _ (test (two? al))
   sw (map (f \ f @ ['ret] ['jmpr Tr] ['la d L] ['lar d L] _ f) al)
   door (nifx (cask ((cite 'glaze 'asmt) tgt sw)) (_ \ -1) 1 ())
   _ (test (nat? door))
   seen {'n 0}
   _ (twirl (_ \ pin seen 'n 1) ())
   _ (test (seen 'n = 0))
   r (door 4)
   _ (test (seen 'n = 1))
   _ (test (r * 2 >= 4 * W))
   ; a request no nursery has to hand: the fair collects, and the frame is found again
   _ (each '(64 4096 200000) (n \ (: r (door n) (test (r * 2 >= n * W)))))
   ; the fair's table, walked by a native that reads word i against word 5: a call's return cell
   ; is a resumen cell, those are word 5 and each sixth from word 12, and the last word is theirs
   ; but where LOVE_G2_COLLECT sends every return the interpreter's way
   slow (getenv "LOVE_G2_COLLECT" @ v (string? v && v != "2"))
   wx (mk 0) wt (mk 0) wa (mk 0) wb (mk 0) wr (mk 0) wi (mk 0)
   ws ([['label 'entry0]] + take + [['mov I Ir] ['ld wx S 0] ['sar wx 1]]
       + map (_ \ ['add wx wx wx]) (jot (W = 8 ? 3 2))
       + [['ld wt G (ro + 12 * W)] ['ld wb wt (5 * W)] ['add wt wt wx] ['ld wa wt 0]
          ['li wr 3] ['cmp wa wb] ['br 'eq 'same] ['li wr 1] ['label 'same] ['st S 0 wr] ['add wi I (2 * W)]]
       + leave wi S)
   wl (lin ? ((G2 'tailB) row ws) (tailA g () ws))
   _ (test (two? wl))
   walk (nifx (cask ((cite 'glaze 'asmt) tgt (map (f \ f @ ['ret] ['jmpr Tr] ['la d L] ['lar d L] _ f) wl))) (_ \ -1) 1 ())
   _ (test (nat? walk))
   _ (test (filter (i \ walk i = 1) (jot 53) = '(5 12 18 24 30 36 42 48) + (slow ? () '(52))))
   0)
