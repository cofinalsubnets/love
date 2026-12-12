; test/glaze2/tailA.l: tail A over vlo's answer, under a stand-in frame till frame.l: x64
; arguments in registers, a call by name, the pool and captures read off r4. g2tail answers
; each lambda's bytes, or 'bad where ra or holo refuses; G2TAIL names the passes (dce or nm)
(: tctx (cite 'glaze2 'tctx)  tailA (cite 'glaze2 'tailA)  lomk (cite 'moon 'lomk)  nlab (cite 'moon 'nlab)
   argr '(r6 r5 r2 r1 r7 r8)
   (stub g r) (:
     m {}
     (v x) (? (mint? x) (peep m x () @ () (: k (lomk g) (pin m x k, k)) k k) x)
     (lab x) (peep m x () @ () (: k (nlab g ".v") (pin m x k, k)) k k)
     (args as) (catmap (z \ (<z < 6 ? [['mov (argr <z) (v >z)]] [['st 'r4 (8 * <z) (v >z)]])) (zip ^#as as)
                + map (z \ ['cuse (argr <z)]) (take (min 6 #as) (zip ^#as as)))
     (cl d nm as) (args as + [['call nm]] + (d == () ? [] [['mov (v d) 'r0]]))
     (catmap (f \ f @
       ['vparam d i] [(i < 6 ? ['mov (v d) (argr i)] ['ld (v d) 'r4 (16 + 8 * i)])]
       ['vcap d i] [['ld (v d) 'r4 (-8 - 8 * i)]]
       ['vconst d k] [['ld (v d) 'r4 (4096 + 8 * k)]]
       ['vlate d n] (cl d 'vlo_late [])
       ['vcall d fn as] (cl d 'vlo_apply (fn . as))
       ['vtail fn as] (cl () 'vlo_apply (fn . as) + ['(ret)])
       ['vtruth d x] (cl d 'vlo_truth [x])
       ['vclos d i cs] (cl d 'vlo_clos (filter (c \ c != ()) cs))
       ['vcapset c i x] (cl () 'vlo_capset [c x])
       ['vdef n x] (cl () 'vlo_def [x])
       ['vret x] [['mov 'r0 (v x)] '(ret)]
       ['label L] [['label (lab L)]]
       ['br c L] [['br c (lab L)]]
       ['jmp L] [['jmp (lab L)]]
       ['cmp x k] [['cmp (v x) k]]
       ['mov d x] [['mov (v d) (v x)]]
       (scare 'stub f))
      (r 'fs)))
   asm (cite 'holo 'assemble)
   ; the stand-in's callees, each a bare ret, six bytes past the lambda's own
   trailer (catmap (n \ [['label n] '(ret)]) '(vlo_apply vlo_late vlo_truth vlo_clos vlo_capset vlo_def))
   passes (getenv "G2TAIL" = "nm" ? '(nm) ())
   (g2tail r) (: g (tctx 'x64)  a (tailA g passes (stub g r))
     (a == 'bad ? 'bad (peep (asm 'x64 (a + trailer)) 'bytes () @ () 'bad x [#a (#x - 6)])))
   ; the hook's frame, till frame.l pins its own
   _ (pin (cite 'glaze2) 'frame g2tail))
