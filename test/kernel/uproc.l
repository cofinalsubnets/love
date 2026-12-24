; test/kernel/uproc.l -- a C program as an x64 process: the ELF the lane hands in at /proc/initrd
; (test/kernel/c/hello.c, the host's mooncc's) runs in ring 3, in an address space of its own, its
; calls through the kernel -- started by the kernel and by the kernel's own shell. its words, cwd,
; environment and status are its own; the kernel's memory is not, to read or to hand over. all of
; it beside a process that computes without a call, which only the timer stops: love's tasks keep
; their turns, a C cat in a pipe waits on its writer, and lush as a process keeps answering, a C
; program on its PATH. a C fork's child runs on a copy of its parent, a mapping's pages shared
; till one side writes, a fault goes to its own handler and back, groups and sessions hold as
; posix's, a signal sent runs its handler wherever the process is, a stop holds it till a
; SIGCONT, a group orphaned stopped is hung up, a pty's ^C, size and end reach the group in
; front, as the console's keys do, lush stops, resumes and ends a pipeline of processes, two
; trading bytes wake at once, the monotonic clocks count from boot, a sleep and a select wait as
; long as asked, a signal ending one early, a shell's questions get unix's answers, a process
; holds fds up to linux's 1024, a child outliving its parent runs on, init as pid 1 adopts
; an orphan and outlives others' signals, its crash a blue screen and a fresh one, a named pipe opens as
; posix's does, a process puts a program on a pty of its own, posix_spawn makes a session that
; takes its pty and a group in its parent's, and an ELF whose offsets wrap
; past 2**64 is refused.
; a seat with no /proc/initrd skips
(stat "/proc/initrd" @ st
 (!(two? st) ? (puts "uproc: no /proc/initrd here, laws skipped", putc 10, ())
  (: o "/tmp/uproc.out"
     chdir (cite 'posix 'chdir) mkdir (cite 'posix 'mkdir) was ((cite 'posix 'cwd) 0)
     (cp a b) (: i (open a "r") t (slurp i) _ (close i) q (open b "w") _ (say q t) (close q))
     ; f run with its stdout and stderr on a file -> (status . what it wrote)
     (onto f) (: w (worn ())
                q (open o "w")
                _ (wear [<w q q])
                st (f ())
                _ (wear w)
                _ (close q)
                r (open o "r")
                (st . (slurp r @ t (close r, t))))
     _ (mkdir "/tmp/c" 493)
     _ (cp "/proc/initrd" "/tmp/c/hello")
     ; hello with an offset moved past 2**64 - 16, so an unchecked sum wraps back inside it
     rdle (cite 'bytes 'rdle) wrle (cite 'bytes 'wrle)
     elf (open "/proc/initrd" "r" @ i (slurp i @ t (close i, t)))
     ph (rdle elf 32 8)
     ld (: (go k) (rdle elf (ph + 56 * k) 4 = 1 ? (ph + 56 * k) (go (k + 1))) (go 0))
     (wrap name at) (open ("/tmp/c/" + name) "w" @ q
                     (say q (snip elf 0 at + wrle -16 8 + snip elf (at + 8) #elf), close q))
     _ (wrap "wrapseg" (ld + 8))
     _ (wrap "wrapph" 32)
     _ (chdir "/tmp")
     _ (setenv "HELLO" "hi")
     ; lush as a process, a C program found on its PATH -> (ms . (status . wrote))
     (lush _) (: u0 (clock 0)
                 h (onto (_ \ proc-main ["sh" "-c" "export PATH=/tmp/c:$PATH; hello three 4"]))
                 ((clock 0 - u0) . h))
     ; twice alone, then twice beside the spinner, close together so the box's load holds
     n0 (lush 0)
     n1 (lush 0)
     s (spawn ["proc" "/tmp/c/hello" "spin" "/tmp/go"])
     t0 (clock 0)
     _ (rest 30)
     t (clock 0 - t0)
     h (lush 0)
     h2 (lush 0)
     a (onto (_ \ proc-main ["/tmp/c/hello" "one" "7"]))
     b (onto (_ \ spawn ["sh" "-c" "cd c && ./hello two 0; echo st $?"] @ p (wait p)))
     c (onto (_ \ proc-main ["/tmp/c/hello" "peek"]))
     d (onto (_ \ proc-main ["/tmp/c/hello" "poke"]))
     k (onto (_ \ proc-main ["/tmp/c/hello" "fork"]))
     cw (onto (_ \ proc-main ["/tmp/c/hello" "cow"]))
     sg (onto (_ \ proc-main ["/tmp/c/hello" "sig"]))
     pg (onto (_ \ proc-main ["/tmp/c/hello" "pg"]))
     ss (onto (_ \ proc-main ["/tmp/c/hello" "sigs"]))
     jc (onto (_ \ proc-main ["/tmp/c/hello" "jc"]))
     ; hello on a pty of its own: ^C, then a new size, then the master's close -> (status . its note)
     jt (openpty 0 @ fs
         (: m <fs sl <>fs w (worn ()) sp ((cite 'posix 'fdopen) ((cite 'posix 'dup) sl))
            _ (wear [sp sp sp])
            p (spawn ["proc" "/tmp/c/hello" "jt"])
            _ (wear w)
            (: (upto c) (see m @ k (k < 0 || k = c ? k (upto c)))
               _ (upto 114)                    ; its r: the handlers are in
               _ (put m 3)
               _ (settty m 30 100)
               d (upto 100)
               _ (close m)
               st (wait p)
               _ (close sp, close sl, close <>>fs)
               (st . (d = 100 ? (open "/tmp/jt.out" "r" @ q (slurp q @ t (close q, t))) "")))))
     jk (onto (_ \ proc-main ["/tmp/c/hello" "jk"]))
     og (onto (_ \ proc-main ["/tmp/c/hello" "orph"]))
     ; init, pid 1: an orphan its own, the others' signals dropped; a crash is a blue screen and
     ; a fresh one -> (the statuses, last first . what it wrote)
     it (onto (_ \ k-inits ["/tmp/c/hello" "init"] 1))
     ic (onto (_ \ k-inits ["/tmp/c/hello" "one" "7"] 2))
     ws (onto (_ \ proc-main ["/tmp/c/wrapseg"]))
     wp (onto (_ \ proc-main ["/tmp/c/wrapph"]))
     e (onto (_ \ spawn ["sh" "-c" "cd /tmp; echo three four | ./c/hello cat | wc -w; ./c/hello x 0 | ./c/hello cat"] @ p (wait p)))
     l0 (clock 0)
     ; lush as a process on a pty beside the spinner, a pipeline of two in front: ^Z stops it,
     ; bg and fg let it go, ^C ends it, $? says so -> (status . (each mark seen, 1 or 0 . its text))
     jl (openpty 0 @ fs
         (: m <fs sl <>fs w (worn ()) sp ((cite 'posix 'fdopen) ((cite 'posix 'dup) sl))
            _ (wear [sp sp sp])
            p (spawn ["proc" "lush"])
            _ (wear w)
            tr {}
            (occ a s i c) (i + #s > #a ? c (occ a s (i + 1) (snip a i (i + #s) = s ? (c + 1) c)))
            ; what the master wrote so far, read on till s is in it n times
            (upto s n) (: (go a) (occ a s 0 0 >= n ? (pin tr 0 a, 1)
                                    (see m @ k (k < 0 ? (pin tr 0 a, 0) (go (a + string k)))))
                          (go (tr 0 || "")))
            (type t) (say m t, flush m)
            r1 (type "echo A\"\"B\r", upto "AB" 1)
            r2 (type "/tmp/c/hello rcat | /tmp/c/hello cat\r", upto "rdy!" 1)
            r3 (type "wv\r", upto "wv" 2)
            r4 (put m 26, flush m, upto "stopped" 1)
            r5 (type "bg\r", upto "running" 1)
            r6 (type "fg\r", upto "go!" 2)
            r7 (type "xy\r", upto "xy" 2)
            r8 (put m 3, flush m, type "echo st$?\r", upto "st130" 1)
            _ (type "exit\r")
            st (wait p)
            _ (close m, close sp, close sl, close <>>fs)
            (st . ([r1 r2 r3 r4 r5 r6 r7 r8] . tr 0))))
     lt (clock 0 - l0)
     _ (open "/tmp/go" "w" @ q (close q))
     g (wait s)
     ck (onto (_ \ proc-main ["/tmp/c/hello" "clk"]))
     ; a child that outlives its parent, nothing else running, still has its turns: it writes
     ; its file once the parent has ended -> (status . the file, or () after 5 s)
     dm (onto (_ \ proc-main ["/tmp/c/hello" "daemon" "/tmp/dmn"]) @ r
         (: f "/tmp/dmn"
            (look i) (? (two? (stat f)) (open f "r" @ q (slurp q @ t (close q, t)))
                        (i < 50) (rest 100, look (i + 1))
                        ())
            (<r . look 0)))
     ; two processes trading a byte, nothing computing: each waits on the other, and the bell
     ; wakes the pump -> (status . its ms)
     pn (onto (_ \ proc-main ["/tmp/c/hello" "pong" "200"]) @ r
         (<r . (>r @ "pong: 200 in \(ms) ms\n" (read ms) -1)))
     wt (onto (_ \ proc-main ["/tmp/c/hello" "wait"]))
     ux (onto (_ \ proc-main ["/tmp/c/hello" "unix"]))
     fx (onto (_ \ proc-main ["/tmp/c/hello" "fds"]))
     ff (onto (_ \ proc-main ["/tmp/c/hello" "fifo"]))
     sw (onto (_ \ proc-main ["/tmp/c/hello" "spawn"]))
     ; a process puts a program on a pty of its own, as pier does: it names its terminal the slave
     tp (onto (_ \ proc-main ["/proc/self/exe" "-e" "(: md (tether [\"tty\"]) t (slurp >md) (puts t, quit (wait <md)))"]))
     fails (? (<a != 7) ("by the kernel: status " + show <a + ", not 7")
              (>a != "hello from C: one 7 in /tmp, HELLO=hi\n") ("by the kernel: wrote " + show >a)
              (<b != 0) ("by its shell: status " + show <b + ", not 0")
              (>b != "hello from C: two 0 in /tmp/c, HELLO=hi\nst 0\n") ("by its shell: wrote " + show >b)
              (<c != 139) ("a read of the kernel: status " + show <c + ", not 139")
              (<d != 3) ("the kernel handed to write: status " + show <d + ", not 3")
              (>e != "2\nhello from C: x 0 in /tmp, HELLO=hi\n") ("pipes: wrote " + show >e)
              (<e != 0) ("pipes: status " + show <e + ", not 0")
              (<k != 0) ("fork: status " + show <k + ", not 0")
              (>k != "forked: kid 9 mark 1 heap P\n") ("fork: wrote " + show >k)
              (<cw != 0) ("cow: status " + show <cw + ", not 0")
              (>cw != "cow: 9 inplace 1 copied 1 mine 1\n") ("cow: wrote " + show >cw)
              (<sg != 0) ("a fault's own handler: status " + show <sg + ", not 0")
              (>sg != "sig: hits 1 alt 1 efault 1 z 6 kept 1 unblocked 1\n") ("a fault's own handler: wrote " + show >sg)
              (<pg != 0) ("groups and sessions: status " + show <pg + ", not 0")
              (>pg != "pg: lead 1 nosid 1 grp 1 other 1 sent 1 reaped 1 gone 1 session 9\n") ("groups and sessions: wrote " + show >pg)
              (<ss != 0) ("signals sent: status " + show <ss + ", not 0")
              (>ss != "sigs: restart 10 eintr 20 late 30 exec 40 tick 50 chld 1\n") ("signals sent: wrote " + show >ss)
              (<jc != 0) ("stops: status " + show <jc + ", not 0")
              (>jc != "jc: stop 1 told 1 once 1 cont 1 ran 1 bg 9\n") ("stops: wrote " + show >jc)
              (<jt != 70) ("a pty's signals: status " + show <jt + ", not 70")
              (>jt != "jt: int 1 winch 1 size 30 100\n") ("a pty's signals: wrote " + show >jt)
              (<jk != 0) ("the console's keys: status " + show <jk + ", not 0")
              (>jk != "jk: int 1 quit 1 tstp 1 next y\n") ("the console's keys: wrote " + show >jk)
              (<dm != 0 || >dm != "daemon: done\n") ("a child outliving its parent: status " + show <dm + ", its file " + show >dm)
              (<ck != 0 || >ck != "clk: ok 0\n") ("the clocks: status " + show <ck + ", wrote " + show >ck)
              (<pn != 0 || >pn < 0 || >pn > 500) ("200 round trips over pipes: status " + show <pn + ", " + show >pn + " ms")
              (<wt != 0 || >wt != "wait: ok 0\n") ("sleeps and selects: status " + show <wt + ", wrote " + show >wt)
              (<ux != 0 || >ux != "unix: ok 0\n") ("what a shell asks: status " + show <ux + ", wrote " + show >ux)
              (<fx != 0 || >fx != "fds: ok 0\n") ("a thousand fds: status " + show <fx + ", wrote " + show >fx)
              (<ff != 0 || >ff != "fifo: ok 0\n") ("a named pipe: status " + show <ff + ", wrote " + show >ff)
              (<sw != 0 || >sw != "spawn: ok 0\n") ("posix_spawn's session and group: status " + show <sw + ", wrote " + show >sw)
              (<tp != 0 || !(has? >tp "/dev/pts/")) ("a pty from a process: status " + show <tp + ", wrote " + show >tp)
              (<og != 0 || >og != "orph: hup 1 cont 1\n") ("an orphaned group: status " + show <og + ", wrote " + show >og)
              (<it != [0] || >it != "init: ok 0\n") ("init as pid 1: statuses " + show <it + ", wrote " + show >it)
              (<ic != [7 7] || !(has? >ic "inle: init /tmp/c/hello exited 7: restarting")) ("init's restarts: statuses " + show <ic + ", wrote " + show >ic)
              (lt > 30000) ("lush's jobs beside the spinner took " + show lt + " ms")
              (<jl != 0 || <>jl != [1 1 1 1 1 1 1 1]) ("lush's jobs: status " + show <jl + ", marks " + show <>jl + " in " + show >>jl)
              (<ws != 126) ("a segment's offset wrapping: status " + show <ws + ", not 126")
              (<wp != 126) ("the program headers' offset wrapping: status " + show <wp + ", not 126")
              (t > 2000) ("beside the spinner, a rest of 30 ms took " + show t)
              (g != 5) ("the spinner: status " + show g + ", not 5")
              (<>h != 4) ("lush as a process: status " + show <>h + ", not 4")
              (>>h != "hello from C: three 4 in /tmp, HELLO=hi\n") ("lush as a process: wrote " + show >>h)
              ; beside the spinner it shares the machine with it and the tasks, about 4x alone;
              ; the best of each pair, and a few ticks for a coarse clock
              (min <h <h2 > 6 * min <n0 <n1 + 250)
               ("lush beside the spinner took " + show [<h <h2] + " ms, alone " + show [<n0 <n1])
              ())
     _ (chdir was)
     _ (test (!(string? fails)))
   (puts (string? fails ? ("uproc: failed: " + fails + "\n") "uproc: ok\n")))))
