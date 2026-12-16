; egg -- every cold start: lcat lays this applied to prel's forms, ev.l's form and post's forms,
; deflated, as the book's egg. on C's own evaluator, so prefix forms only: prel runs, then again
; on the ev it makes, and that ev runs post, which ends with the glaze where there is one and the mop
(\ prel eval post
   (: (sit e z x) (? (two? x) (sit e (e (cap x)) (cup x)) z)
      _ (sit ev () prel)
      ev1 (ev eval)
      _ (sit ev1 () prel)
      ev2 (ev1 eval)
      _ (pin book 'ev ev2)
      (sit ev2 () post)))
