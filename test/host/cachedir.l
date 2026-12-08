; test/host/cachedir.l -- where love's caches go (path's cachedir): LOVE_CACHE, else the nest's
; cache made on first write, and none at all when LOVE_CACHE or LOVE_NEST is set and empty
;   cat test/00-init.l test/host/cachedir.l | out/love
(borrow '(posix path))
(: s (cwd 0 + "/out/.cachedir-" + show (getpid 0))
   me (selfpath 0)
   _ (hark ["rm" "-rf" s])
   _ (map (d \ umkdirs (s + d) 493) '("/w/out" "/home" "/ro"))
   _ (uwrite (s + "/w/hi.c") "#include <stdio.h>\nint main(void) { printf(\"hi\\n\"); return 0; }\n")
   _ (hark ["chmod" "555" (s + "/ro")])
   ; the word by itself, a child's environment each time
   (word env) (hark (["env" "-u" "LOVE_CACHE" "-u" "LOVE_NEST" "-u" "XDG_DATA_HOME" ("HOME=" + s + "/home")] + env
                     + [me "-e" "(: _ (puts (show (cite 'path 'cachedir 0))) (quit 0))"]) @ r >r)
   ; love cc, then what stands under the scratch but the source, the exe and the dirs laid above.
   ; from the tree (dir "") the runtime is the tree's own, which is what gets cached; from a bare
   ; cwd holding an out/ the carried archives answer and nothing is kept anywhere
   (cc dir env) (hark ["sh" "-c" ("rm -f " + s + "/w/a.out; " + dir + "env -u LOVE_CACHE -u LOVE_NEST -u XDG_DATA_HOME HOME=" + s + "/home "
                              + env + " " + me + " cc " + s + "/w/hi.c -o " + s + "/w/a.out 2>&1 && " + s + "/w/a.out; echo rc=$?; cd " + s
                              + " && find . -mindepth 1 | grep -v -e '^./w/hi.c$' -e '^./w/a.out$' -e '^./w$' -e '^./w/out$' -e '^./home$' -e '^./ro$'"
                              + " | sed 's,/moon/.*,/moon/*,' | sort -u | tr '\\n' ' '; rm -rf " + s + "/c " + s + "/home/.love")] @ r >r)
   bare ("cd " + s + "/w && ")
   a (word ["LOVE_CACHE=/x/y"])
   b (word ["LOVE_CACHE="])
   c (word [])
   d (word ["LOVE_NEST=/n"])
   e (word ["LOVE_NEST="])
   f (word ["LOVE_NEST=" "LOVE_CACHE=/x/y"])
   g (cc "" ("LOVE_CACHE=" + s + "/c"))
   h (cc "" "LOVE_CACHE=")
   i (cc "" "")
   j (cc "" "LOVE_NEST=")
   k (cc "" ("LOVE_CACHE=" + s + "/ro/c"))
   l (cc "" "LOVE_CACHE=/dev/null/c")
   m (cc bare "")
   n (cc bare ("LOVE_CACHE=" + s + "/c"))
   ; what a child is handed: no name the user did not set; no nest reaches it by LOVE_NEST
   (kid env) (hark (["env" "-u" "LOVE_CACHE" "-u" "LOVE_NEST" "-u" "XDG_DATA_HOME" ("HOME=" + s + "/home")] + env
                    + [me "-e" "(: _ (borrow 'posix) (hark [\"sh\" \"-c\" \"echo ${LOVE_CACHE-unset}\"] @ r (puts >r, quit 0)))"]) @ r >r)
   p (kid []) q (kid ["LOVE_NEST=/n"]) r (kid ["LOVE_CACHE=/x/y"]) t (kid ["LOVE_NEST="])
   _ (hark ["chmod" "755" (s + "/ro")]) _ (hark ["rm" "-rf" s])
 (test (a = "\"/x/y\"") (b = "()") (c = show (s + "/home/.love/cache")) (d = "\"/n/cache\"") (e = "()") (f = "\"/x/y\"")
       (g = "hi\nrc=0\n./c ./c/moon ./c/moon/* ")
       (h = "hi\nrc=0\n")
       (i = "hi\nrc=0\n./home/.love ./home/.love/cache ./home/.love/cache/moon ./home/.love/cache/moon/* ")
       (j = "hi\nrc=0\n")
       (k = "hi\nrc=0\n")
       (l = "hi\nrc=0\n") (m = "hi\nrc=0\n") (n = "hi\nrc=0\n")
       (p = "unset\n") (q = "unset\n") (r = "/x/y\n") (t = "unset\n")))
(test_fin (), puts "cachedir: ok -- the variable, the nest's own, none when one is empty, and a link without it\n")
