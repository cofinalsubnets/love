; test/host/mop.l -- what the mop takes off a baked image, and what nomop keeps
; a baked run holds no door that reads or writes a word by address, lays a thread cell,
; or swaps the scope stack or a core hook: the boot's compiled code keeps its own
; references and the names leave the `guts` module for good (src/love/boot/egg.l). the
; bounded byte doors and threadir stay; the glaze cited what it reads before the mop ran.
; an unbaked boot under LOVE_NO_MOP keeps every one, on the book and in the module.
;   cat test/00-init.l test/host/mop.l | out/love
(: mop-G (cite 'guts)
   mop-gone '(peek poke pick place seek spin stem span trim cellread stack setstack
              seal-hook lib enter leave yield dis disp discell opname nifnom ci-vt to-vt
              numfn nfq nfa lamform macros boxset lvm_ret lvm_quote
              gv nifop letc opfixed jotfuse defercell deferpatch kreg inhand turnf)
   mop-kept '(peepw pinw peepv pinv pinf pind peepd threadir)
   (mop-has k) (mop-G k !== ())
   (mop-on-book k) (elem k (names ()))

   _ (test (tablet? mop-G)
           (all (k \ !(mop-has k)) mop-gone)
           (all (k \ !(mop-on-book k)) mop-gone)
           (all mop-has mop-kept)
           (sort (filter nom? (keys mop-G)) = sort mop-kept)
           !(mop-on-book 'calloutdrive) !(mop-on-book 'calloutresume) !(mop-on-book 'latemop))

   ; a love module over a C one joins its rows: gif.l exports gif-frame and not gif-clear, and
   ; both stay in the module, on the image (its crew) and on an egg boot that reads it
   gq "_ (putx [(? (cite 'gif 'gif-clear) 1 0) (? (cite 'gif 'gif-frame) 1 0) (? (cite 'gif 'gif-encode) 1 0)]) (quit 0))"
   gw (hark ["out/love" "-e" ("(: " + gq)])
   ge (hark ["env" "LOVE_NO_IMAGE=1" "out/love" "-e" ("(: _ (borrow \"src/apps/gif.l\") " + gq)])
   _ (test (two? gw) (<gw = 0) (>gw = "(1 1 1)") (two? ge) (<ge = 0) (>ge = "(1 1 1)"))

   ; a dropped door answers (), as any missing name does
   _ (test (() = (cite 'guts 'peek) 100000000000 "abc")
           (() = (cite 'guts 'poke) 100000 7 "abc")
           (() = (cite 'guts 'place) 0 1 "abc"))

   ; the glaze's deferred cells, under nomop: a bad operand answers (), never a fault, and a
   ; good cell forwards to its twin while nothing of its shape and arity patches it
   dq "(: dc (cite 'guts 'defercell) dp (cite 'guts 'deferpatch) L (dc (+) 2) M (dc (x \\ x * 2) 1) _ (putx [(dp 1 2) (dc 5 1) (dc (+) 3) (dc (x \\ x) 0) (dp (+) (+)) (? (L == dp L (-)) 1 0) (? (L == dp L 7) 1 0) (L 3 4) (? (M == dp M L) 1 0) (map M [1 2])]) (quit 0))"
   dl (hark ["env" "LOVE_NO_IMAGE=1" "LOVE_NO_MOP=1" "out/love" "-e" dq])
   _ (test (two? dl) (<dl = 0) (>dl = "(() () () () () 1 1 7 1 (2 4))"))

   _ (: c (cask 16) pinw (mop-G 'pinw) peepw (mop-G 'peepw)
        (test (c = pinw c 1 77) (77 = peepw c 1)
              (() = peepw c 2) (() = peepw c 2305843009213693953) (() = pinw c -1 5)))

   ; c0's boxfix, kept under nomop: an inner let's value row reads x past its own later x, so the
   ; outer x it reads is a later row a lambda reads, and it boxes
   bq "(: bf (cite 'guts 'boxfix) fs '((f a) (: z (a + x) x 9 z) x 5 (f 1)) r (bf fs) _ (putx [(? (r = fs) 0 1) (ev (': . r))]) (quit 0))"
   bl (hark ["env" "LOVE_NO_IMAGE=1" "LOVE_NO_MOP=1" "out/love" "-e" bq])
   _ (test (two? bl) (<bl = 0) (>bl = "(1 6)"))

   ; unbaked: LOVE_NO_MOP keeps the doors, and without it they mop as baked
   ask "(: G (cite 'guts) _ (putx [(? (G 'peek) 1 0) (? (G 'setstack) 1 0) (? (elem 'poke (names ())) 1 0) (? (elem 'calloutdrive (names ())) 1 0)]) (quit 0))"
   kept (hark ["env" "LOVE_NO_IMAGE=1" "LOVE_NO_MOP=1" "out/love" "-e" ask])
   mopped (hark ["env" "LOVE_NO_IMAGE=1" "out/love" "-e" ask])
   (test (two? kept) (<kept = 0) (>kept = "(1 1 1 1)")
         (two? mopped) (<mopped = 0) (>mopped = "(0 0 0 0)"),

    test_fin (),
    puts "mop: ok\n"))
