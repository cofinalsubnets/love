; test/host/nonest.l -- LOVE_NEST set and empty is no nest: /dev/null, where nothing is and nothing
; can be made. readers miss, the writers that keep something refuse out loud, and nothing is touched
;   cat test/00-init.l test/host/nonest.l | out/love
(borrow '(posix path))
(: s (cwd 0 + "/out/.nonest-" + show (getpid 0))
   me (selfpath 0)
   u (show (getuid 0)) ru ("/run/user/" + u)
   _ (hark ["rm" "-rf" s])
   ; a home with a whole nest in it, for a love told there is none to leave alone
   _ (map (d \ umkdirs (s + d) 493) '("/home/.love/etc/bee" "/home/.love/pack" "/home/.love/bin" "/t"))
   _ (uwrite (s + "/home/.love/etc/opens") "lush\n")
   _ (uwrite (s + "/home/.love/etc/bee/hosts") "name far\nreach ssh far\n")
   (seen _) (hark ["sh" "-c" ("cd " + s + " && find . | sort | xargs ls -ld --time-style=+%s | cksum")] @ r >r)
   before (seen 0)
   (in-env env as) (hark ["sh" "-c" ("env -u LOVE_RUN -u LOVE_CACHE -u LOVE_NEST -u XDG_DATA_HOME HOME=" + s + "/home TMPDIR=" + s + "/t "
                                   + env + " " + me + " " + as + " 2>&1; echo rc=$?")] @ r >r)
   (word env) (in-env env "-e \"(puts (show [(cite 'path 'nest 0) (cite 'path 'nonest? 0) (cite 'path 'cachedir 0) (getenv \\\"LOVE_NEST\\\")]), quit 0)\"")
   tmp (two? (stat ru) ? (ru + "/love") (s + "/t/love-" + u))
   a (word "LOVE_NEST=") b (word "LOVE_NEST=/dev/null") c (word "")
   d (in-env "LOVE_NEST=" "-e \"(puts (cite 'path 'rundir 0), quit 0)\"")
   ; a child is told the same
   e (in-env "LOVE_NEST=" ("-e \"(: _ (borrow 'posix) (hark [\\\"" + me + "\\\" \\\"-e\\\" \\\"(puts (show (cite 'path 'nonest? 0)), quit 0)\\\"] @ r (puts >r, quit 0)))\""))
   ; readers: the word kept is not seen, the registry names none
   f (in-env "LOVE_NEST=" "opens") f1 (in-env "" "opens")
   g (in-env "LOVE_NEST=" "bee --hosts") g1 (in-env "" "bee --hosts")
   ; writers that keep something: refused, by name
   h (in-env "LOVE_NEST=" "opens lush") i (in-env "LOVE_NEST=" "opens --default") j (in-env "LOVE_NEST=" "nest")
   after (seen 0)
   _ (hark ["rm" "-rf" s])
 (test (a = "(\"/dev/null\" 1 () \"/dev/null\")rc=0\n") (b = a)
       (c = "(\"\(s)/home/.love\" 0 \"\(s)/home/.love/cache\" \"\(s)/home/.love\")rc=0\n")
       (d = "\(tmp)rc=0\n") (e = "1rc=0\n")
       (f = "(the app's own)\nrc=0\n") (f1 = "lush\nrc=0\n")
       (g = "no hosts: no nest (LOVE_NEST is empty)\nrc=0\n") (g1 = "far 1\nrc=0\n" || 4 < #g1 && snip g1 0 3 = "far")
       (h = "opens: no nest (LOVE_NEST is empty)\nrc=1\n") (i = h)
       (j = ";; nest: no nest (LOVE_NEST is empty)\nrc=1\n")
       (before = after)))
(test_fin (), puts "nonest: ok -- no nest is nowhere: readers miss, keepers refuse, the home untouched\n")
