; test/kernel/uproc-lane.l -- test_kernel_uproc's roster: the harness, uproc.l, the process laws
; the wasm lane boots one at a time, and the summary, booted with hello at /proc/initrd
(borrow 'posix)
(chdir "/love")
; whole paths: a law may leave the cwd where it ran
; a love process first: where /proc/image is none, it bakes one (kstart.l), before any law
; times a process
(: (feed p) (open ("/love/" + p) "r" @ q (port? q ? (load q, close q) (scare 'no-corpus-member p)))
   _ (proc-main ["love" "-e" "0"])
 (each ["test/00-init.l" "test/kernel/uproc.l" "test/kernel/proc.l" "test/kernel/spawn.l" "test/kernel/seat.l"
        "test/zz-fin.l"] feed))
