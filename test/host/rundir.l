; test/host/rundir.l -- where love's run state goes (path's rundir): LOVE_RUN, else the nest's run,
; and not the nest when it is set and empty; the locks leave the box's root only with it
;   cat test/00-init.l test/host/rundir.l | out/love
(borrow '(posix path))
(: s (cwd 0 + "/out/.rundir-" + show (getpid 0))
   me (selfpath 0)
   u (show (getuid 0)) ru ("/run/user/" + u)
   _ (hark ["rm" "-rf" s])
   _ (map (d \ umkdirs (s + d) 493) '("/home" "/open" "/t"))
   _ (uwrite (s + "/file") "x") _ (symlink (s + "/open") (s + "/link"))
   ; a child's environment each time, and what it prints of a form
   (in-env env form) (hark (["env" "-u" "LOVE_RUN" "-u" "LOVE_NEST" "-u" "XDG_DATA_HOME" ("HOME=" + s + "/home") ("TMPDIR=" + s + "/t")] + env
                            + [me "-e" ("(: _ (puts (show " + form + ")) (quit 0))")]) @ r >r)
   (word env) (in-env env "(cite 'path 'rundir 0)")
   (locks env) (in-env env "(cite 'locks 'locks-root 0)")
   (hive env) (in-env env "(cite 'hive 'hive-root 0)")
   nr (s + "/home/.love/run")
   box (two? (stat ru) ? (ru + "/love-locks") (nr + "/locks"))     ; the locks every session shares
   tmp (two? (stat ru) ? (ru + "/love") (s + "/t/love-" + u))      ; where state goes with no nest
   a (word []) b (word ["LOVE_NEST=/n"]) c (word ["LOVE_RUN=/x/y"]) d (word ["LOVE_RUN=/x/y" "LOVE_NEST=/n"])
   e (word ["LOVE_RUN="])
   ; the nest's run by another spelling is still the nest's run
   _ (umkdirs nr 448) _ (symlink nr (s + "/alias"))
   f (locks []) g (locks [("LOVE_RUN=" + nr)]) h (locks ["LOVE_RUN=/x/y"]) i (locks ["LOVE_RUN="])
   g2 (locks [("LOVE_RUN=" + nr + "/")]) g3 (locks [("LOVE_RUN=" + s + "/alias")])
   j (hive []) k (hive ["LOVE_RUN=/x/y"])
   ; a love under a scratch nest, started by a love that names no run: its hive is the scratch's
   l (in-env [] ("(: _ (borrow 'posix) (hark [\"env\" \"LOVE_NEST=" + s + "/n\" \"" + me + "\" \"-e\" \"(: _ (puts (cite 'hive 'hive-root 0)) (quit 0))\"] @ r >r))"))
   ; the no-nest dir: made closed, and a link, a file or an open directory refused
   m (runsafe (s + "/mine")) mm (stat (s + "/mine") @ st (two? st && st 2 % 512))
   n (runsafe (s + "/link")) o (runsafe (s + "/file")) p (runsafe (s + "/open")) q (runsafe (s + "/none/deep"))
   ; a name no longer read says so, once, and the run goes on
   r (hark ["sh" "-c" ("BEE_HIVE=/z HOME=" + s + "/home " + me + " -e '(puts \"on\", quit 0)' 2>&1")] @ x >x)
   ; a socket past what a path holds: the server says so and leaves
   lg (s + "/" + foldl (a \ _ \ a + "x") "" ^100)
   (srv v) (hark ["sh" "-c" ("LOVE_RUN=" + lg + " HORN=none " + me + " " + v + " </dev/null 2>&1; echo rc=$?")] @ x >x)
   t (srv "pier --serve s") v (srv "player --serve")
   _ (hark ["rm" "-rf" s])
 (test (a = show nr) (b = "\"/n/run\"") (c = "\"/x/y\"") (d = "\"/x/y\"") (e = show tmp)
       (f = show box) (g = show box) (h = "\"/x/y/locks\"") (i = show (two? (stat ru) ? box (tmp + "/locks")))
       (g2 = show box) (g3 = show box)
       (j = show (nr + "/hive")) (k = "\"/x/y/hive\"")
       (l = show (s + "/n/run/hive"))
       (m = ()) (mm = 448)
       (n = "\(s)/link is not a directory") (o = "\(s)/file is not a directory")
       (p = "\(s)/open is open to others") (q = "\(s)/none/deep cannot be made")
       (r = "love: BEE_HIVE is no longer read; LOVE_RUN names the one run directory\non")
       (t = "pier: cannot listen on \(lg)/pier/s.sock\nrc=1\n")
       (v = "player: cannot listen on \(lg)/player/main.sock\nrc=1\n")))
(test_fin (), puts "rundir: ok -- the variable, the nest's run, not the nest when empty, and the locks' own rule\n")
