; --- test/glaze-park.l: a deep group recursion beside a peer that allocates ---------------
; the love-stack group lane runs its frames below Sp and parks them at Hp for a waiting peer.
; each call and each resume must find its room before a word lands below Sp: the peer's 60000
; cells between a park and its resume leave the gap short of the segment. test_hook runs it
(: box {'stop 0 'junk ()}
   sm (ev '(: (sm n) (? (< n 1) 0 (+ 1 (sm (- n 1)))) sm))                     ; the group lane, not a tail call
   _ (twirl (_ \ (: (go k) (box 'stop ? () (pin box 'junk (map (+ k) ^60000), rest 0, go (k + 1))) (go 0))) ())
   _ (rest 0)
   ns [300000 300000 300000]
   rs (map sm ns)
   _ (pin box 'stop 1)
   (rs = ns ? (puts "glaze-park: ok\n") (puts ("glaze-park: " + show rs + "\n"))))
