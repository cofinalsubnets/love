; cli's stage helpers: the window follow and the whole frame, pure, so no tty. one scope with
; vi's laws, so every helper is prefixed.
(borrow 'cli)

(: (sl-in? cur top rows) (top <= cur < top + rows)

; --- settle: the window moves only far enough to hold the cursor ---
   ((test
     (3 = stage-settle 3 7 5)                         ; above the window: the cursor becomes the top
     (6 = stage-settle 10 4 5)                        ; below it: the cursor lands on the last row
     (4 = stage-settle 5 4 5)                         ; inside: nothing moves
     (4 = stage-settle 4 4 5)                         ; the top row itself is inside
     (4 = stage-settle 8 4 5)                         ; and so is the last
     (5 = stage-settle 9 4 5)                         ; one past it scrolls by exactly one
     (7 = stage-settle 7 7 1)                         ; a one-row window still holds its cursor
     (0 = stage-settle 0 0 1)),
    ; the law the three branches exist for, over a spread rather than by cases
    (test
     (: (row c t r) (stage-settle c t r @ t2 (sl-in? c t2 r && 0 <= t2)))
      (foldl (a \ c \ foldl (a2 \ t \ foldl (a3 \ r \ a3 && row c t r) a2 [1 2 3 7 24])
                            a ^30)
             1 ^30)),

; --- text: rows from home, each erased first, the status on its own row, the cursor last ---
    (test
     ("\e[H\e[Kone\r\n\e[Ktwo\r\n\e[3;1H\e[Kst\e[3;2H" = stage-text 3 ["one" "two"] "st" 3 2)
     ("\e[H\e[2;1H\e[K\e[1;1H" = stage-text 2 () "" 1 1))))
