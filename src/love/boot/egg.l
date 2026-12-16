(\ egg post (:
 ; a text read form by form, each after the one before it has run; the first sound lays
 ; the residue as a charlist, each later one answers its tail
 (sit e z t) (: r (sound t) (? (two? r) (sit e (e (cap r)) (cup r)) (== r 'torn) (scare 'unfinished-form ()) z))
 ev' (sit (sit ev () egg) () egg)
 _ (pin book 'ev ev')
 _ (sit ev' () post)
 _ (ev' '(cpkindfill 0))          ; ev's kind table again, show bound now
 ; the internals move off the book into the guts module. compiled code holds its own
 ; references, so after the boot the module keeps only `kept`; the rest leave for good.
 ; nomop keeps them all. a start that loads more first finds `mop` under latemop
 (ev' '(:
   m '(cellread seal-hook stack setstack lib enter leave gv trim peek poke pick place seek stem span
       dis disp discell opname opnames nifop spin thrun lamthr lamform threadir nifnom yield ci-vt to-vt macros boxfix boxfix-es prebox pbody boxlet bodyless? bpr breads boxfix-core boxset cellbinds cellnew glob? dsug lambp lp ln lnl w wl mkcs hashtx feels napof cres cana csrc cbind? cbm cbname cbkind cbout cbfn apx iop letc ev-lower ev-run g2sw gone jotfuse numfn nfa nfq nfnest powg fpow ipow tray atype asum aprod aall aany tdec tcell allc anyc alen a-dim a-emax a-rank a-shape a-type pureset cheapset cpkinds cpkindfill operators seqx lidx ldel ear kreg inhand turnf _)
   n (filter (\ k (? (nom? k) (= "lvm_" (snip (string k) 0 4)))) (keys book))
   M (lib ())
   ; the module may already hold rows bound from C at boot: join them, don't replace
   F (: e (M 'guts) (tablet? e ? e (tablet 0)))
   miss (mint 0)                       ; a roster name that never bound answers this, and is skipped
   (p k) (: v (peep book k miss) (? (== v miss) 0 (pin F k v)))
   _ (each m p)
   _ (each n p)
   _ (pin M 'guts F)
   ; what a run may still cite: none reaches a word by address or writes a cell it did not lay
   kept '(peepw pinw peepv pinv pinf pind peepd threadir aall aany par-width par-cpus)
   ; a book name goes only while it is still the one moved: a later file may bind its own
   (off k) (: v (peep F k miss) (? (== v miss) 0 (== v (peep book k miss)) (pull book k k) 0))
   (mop _) (: _ (pull book 'latemop 0)
              (? (book 'nomop) ()
                 (: _ (each m off) _ (each n off)
                    _ (each (filter (\ k (? (elem k kept) 0 1)) (keys F)) (\ k (pull F k k)))
                    ; raw code addresses: natives read them through g->reach
                    _ (each '(calloutdrive calloutresume) (\ k (pull book k k)))
                    ())))
   (? (book 'latemop) (pin book 'latemop mop) (mop ()))))))
