; hook: LOVE_GLAZE=2's compile at each closure natjit sees, beside the old glaze. the surface
; (\ imports.. params.. body) goes through vcore and vlo, then through glaze2's 'frame where
; one is pinned: (frame r) answers [forms bytes] or 'bad. stage 1 keeps nothing yet, so the
; old glaze runs the closure; g2st counts. a compile's own closures come back through natjit,
; and busy turns them away
(module 'glaze2
(: g2st {'lam 0 'fs 0 'tf 0 'nb 0 'bad 0 'scare 0 'busy 0}
   (bump k n) (pin g2st k (g2st k + n))
   (g2hook s) (? (g2st 'busy) 0
     (: _ (pin g2st 'busy 1)
        _ (trap (_ \ (: r (vlo (vcore s))  f (peep (cite 'glaze2) 'frame 0)
                       _ (bump 'lam 1)  _ (bump 'fs #(r 'fs))
                       (f ? (f r @ 'bad (bump 'bad 1) [n b] (bump 'tf n, bump 'nb b)) 0)))
              0 (a \ b \ (bump 'scare 1, say err ("glaze2: " + snip (show [a b s]) 0 300 + "\n"))))
        (pin g2st 'busy 0, 0)))))
