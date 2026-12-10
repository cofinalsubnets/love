; gcc's -masm=att and -masm=intel of one program read to one value: labels, .globl and every
; instruction; other directives by name only (gcc quotes intel symbols). a file with no inline asm
; lays one object either way through gas-top, .intel_syntax and all. @PAIRS@: `att.s intel.s` lines.
(borrow 'holo)

(borrow 'posix)
(: (slurpf f) (open f "r" @ q (slurp q))
   (strip its) (map (it \ <it = 'dir ? ['dir <>it] it) its)
   (words s) (filter (w \ #w > 0) (xa-split s 32))
   ; inline asm lands verbatim in its author's dialect under both flags: drop #APP .. #NO_APP
   (noapp s) (: (go l in acc) (atom? l ? (rev acc)
                                 (xa-trim <l @ t
                                  (? (t = "#APP") (go >l 1 acc)
                                     (t = "#NO_APP") (go >l () acc)
                                     in (go >l in acc)
                                     (go >l in (<l . acc)))))
                (xa-join "\n" (go (xa-lines s) () ())))
   (report a i) ((: (g a i k)
                    (? (atom? a && atom? i) 0
                       (atom? a || atom? i || !(<a = <i))
                       (putx ["item" k (two? a ? <a ()) (two? i ? <i ())], puts "\n")
                       (g >a >i (k + 1)))) a i 0)
   ls (filter (l \ #l > 0) (xa-lines (slurpf "@PAIRS@")))
   (top s) (trap (gas-top 'x64) s (a \ b \ ['scare a b]))
   n {0 0} bad {0 0}
   ((each ls (l \ (: ws (words l) sa (slurpf <ws) si (slurpf <>ws)
                     a (strip (att-read (noapp sa)))
                     i (strip (intel-read (noapp si)))
                     (pin n 0 (peep n 0 0 + 1),
                      (a = i ? 0
                         (pin bad 0 (peep bad 0 0 + 1), puts ("DIFF " + <ws + "\n"),
                          report a i)),
                      (sa @ (x + "#APP" + y) 0
                         (pin n 1 (peep n 1 0 + 1),
                          (top sa @ ta (ta = top si ? 0
                             (pin bad 1 (peep bad 1 0 + 1), puts ("LAYS " + <>ws + "\n")))))))))),
    puts ("test/holo/dialect: " + show (peep n 0 0) + " pairs, " + show (peep bad 0 0) + " differ; "
          + show (peep n 1 0) + " objects, " + show (peep bad 1 0) + " differ\n"),
    flush out,
    (0 = peep bad 0 0 + peep bad 1 0 ? 0 (quit 1))))
