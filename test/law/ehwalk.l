; test/law/ehwalk.l -- mips's frame walk past the first branch, over words: mips has no inline
; asm, so test/gate/dwarf.sh's cases for the other isas are laid here by hand. s7 is r23
(borrow 'holo)
(: (I op a b v) ((op << 26) | (a << 21) | (b << 16) | (v & 65535))
   (R a b d f) ((a << 21) | (b << 16) | (d << 11) | f)
   (be w) [(w >> 24 & 255) (w >> 16 & 255) (w >> 8 & 255) (w & 255)]
   ; what the state at pc keeps of r23
   (at23 ws pc) (@ (o-ehsts 'mips (string (catmap be ws)) 0 (4 * #ws) () {} 'f) [sts _]
                   (filter (p \ <p = 23) ((o-ehvis (sts pc)) 2)))
   (beq k) (I 4 4 0 k) nop 0 (sp v) (I 9 29 29 v) (sw o) (I 43 29 23 o) (lw o) (I 35 29 23 o)
   mv (R 4 0 23 33) (sb o) (I 40 29 0 o) jr (R 31 0 0 8)
   _ (test (at23 [(beq 6) nop (sp -16) (sw 8) mv (lw 8) (sp 16) jr nop] 16 = [[23 -8]]))      ; a save past the branch
   _ (test (at23 [(beq 6) nop mv (sp -16) (sw 8) (lw 8) (sp 16) jr nop] 20 = [[23 'u]]))      ; written, then stored: no save
   _ (test (at23 [(beq 2) nop mv (sp -16) (sw 8) (lw 8) (sp 16) jr nop] 20 = [[23 'u]]))      ; written on one path
   _ (test (at23 [(beq 9) nop (sp -16) (sw 8) mv (lw 8) (sw 0) mv (lw 0) (sp 16) jr nop] 16 = [[23 -8]]))  ; saved, restored,
   _ (test (at23 [(beq 9) nop (sp -16) (sw 8) mv (lw 8) (sw 0) mv (lw 0) (sp 16) jr nop] 32 = [[23 -16]])) ; saved again elsewhere
   _ (test (at23 [(sp -16) (beq 3) nop (sw 8) mv (sp 16) jr nop] 20 = [[23 'u]]))             ; saved on one path only
   _ (test (at23 [(beq 6) nop (sp -16) (sw 8) mv (sb 8) (sp 16) jr nop] 24 = [[23 'u]]))      ; a byte over its save
   _ (test (at23 [(beq 8) nop (sp -16) (sw 8) mv (lw 8) mv (lw 8) (sp 16) jr nop] 28 = [[23 -8]])) ; restored, written again: the slot
   (test_fin (), say err "test/law/ehwalk: mips saves past the branch, writes, merges, restores, stores over ok", put err 10, 0))
