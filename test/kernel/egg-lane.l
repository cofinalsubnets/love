; test/kernel/egg-lane.l -- test_kernel_egg's roster: booted with image=none, so the book is the
; egg's and the kore cat's off /love, and the first love process bakes the image the rest wake
(borrow 'posix)
(chdir "/love")
(: (feed p) (open ("/love/" + p) "r" @ q (port? q ? (load q, close q) (scare 'no-corpus-member p)))
 (each ["test/00-init.l" "test/kernel/egg.l" "test/zz-fin.l"] feed))
