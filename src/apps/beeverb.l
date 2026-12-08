; src/apps/beeverb.l -- the verb bee. what hooks and gates call often is answered here, from the
; image; any other word raises bee.l, which is carried (doc/bee.md)
;   (bee-fast? as)       a call this file answers
;   (bee-fast as)        it, answered -> its status
;   (bee-salt-of _)      the nest's etc/bee.l, and the tree's ./.bee.l for bee-tree-keys
;   (bee-heavy-why dir)  "" when a heavy ticket may go, else why not
;   (bee-ppid p)         a process's parent off /proc, 0 where there is none
;   (bee-ancestors p)    p's parents, outermost first
(module (beeverb bee-fast? bee-fast bee-salt-of bee-heavy-why bee-ppid bee-ancestors)
(borrow '(posix json cli))

(: bee-tree-keys ['queue-watch 'stall-minutes 'gone-minutes 'queue-home]
   (bee-salt-of _)
    (: sf (cite 'salt 'salt-file)
       u (sf (cite 'path 'nest 0 + "/etc/bee.l") {})
       t (sf ".bee.l" {})
       (foldl (c \ k \ pin c k (t k)) u (filter (k \ elem k bee-tree-keys) (keys t))))
   (cwd _) (getenv "PWD" @ d (string? d && 0 < #d ? d "."))
   (slurp-file p) (uread p @ [1 s] s)
   (digits s) (cite 'kore 'wg-digits s)
   ; argv's stdout, stdin and stderr shut
   (argv-out argv)
    (: pp (pipe 0) nul (openfd "/dev/null" 0)
       p (spawnio argv nul >pp nul [<pp] -1 0)
       _ (close >pp) _ (? (0 <= nul) (close nul) 0)
       q (fdopen <pp)
       (go acc) (see q @ c (? (c < 0) acc (unsee q c, go (acc + chug q))))
       t (go "")
       _ (close q)
       _ (? (charm? p && 0 <= p) (wait p) 0)
       t)
   (chomp s) (#s @ n (0 < n && s (n - 1) = 10 ? (snip s 0 (n - 1)) s))
   (git dir as) (chomp (argv-out (["git" "-C" dir] + as)))

   ; a queue's rows, position -> its first six words
   (q-rows text)
    (foldl (t \ l \ (words l @ w (5 < #w && 0 < #<w && 48 <= <w 0 <= 57 ? (pin t <w (take 6 w)) t)))
           {} (lines text))
   ; a heavy ticket belongs to a queue row carrying the tree's branch or HEAD. only a work tree's
   ; top is asked, and a tree with no queue is not
   (bee-heavy-why dir)
    (: qs (filter (l \ 0 < #l) (lines (git dir ["for-each-ref" "--format=%(refname)" "refs/queue"])))
       pre (git dir ["rev-parse" "--show-prefix"])
       br (git dir ["rev-parse" "--abbrev-ref" "HEAD"]) h (git dir ["rev-parse" "--verify" "-q" "HEAD"])
       (has? q) (: rs (q-rows (git dir ["cat-file" "-p" q]))
                   (any (p \ rs p @ r (r 2 = br || r 4 = h)) (keys rs)))
       (? (!(two? qs) || #h = 0 || 0 < #pre || any has? qs) ""
          ("no row of " + join " " qs + " carries " + br + " or " + snip h 0 9 + ": heavy lanes run only in the "
           + "queue, once in a union at its head. join, write the row gating with this head, or pass --no-row "
           + "REASON (lock_acquire's no_row)")))

   ; --lock: the command under its out/'s lock, and a heavy ticket with --heavy; released however it ends
   (lock-cmd as)
    (: lk (cite 'locks)
       salt (bee-salt-of 0)
       (num k ok? d) (peep salt k () @ v (two? v && ok? <v ? <v d))
       floor [(num 'mem-floor charm? ())
              (num 'heavy-load numeric? (sysconf () @ (_ . c . _) (charm? c && 0 < c ? c ()) ()))]
       hmax (num 'heavy-max charm? 2)
       here (cwd 0)
       dd (findsub as ["--"] @ k (k >= 0 ? (drop (k + 1) as)))
       od (findsub as ["--out"] @ k (0 <= k && k + 1 < #as ? (as (k + 1)) ""))
       out (? (0 < #od) (od 0 = 47 ? od (here + "/" + od))
              (two? (stat (here + "/out"))) (here + "/out") "")
       reqs ((0 < #out ? [[out 'exclusive]] ()) + (elem "--heavy" as ? [["heavy" 'heavy]] ()))
       nr (findsub as ["--no-row"] @ k (0 <= k && k + 1 < #as && k < findsub as ["--"] ? (as (k + 1)) ""))
       why (elem "--heavy" as && #nr = 0 ? (bee-heavy-why (0 < #out ? (out + "/..") here)) "")
       (? !(two? dd) (say err "usage: love bee --lock [--heavy [--no-row REASON]] [--out DIR] -- CMD ..\n", 2)
          !(lit? (lk 'locks-acquire)) (say err "bee: locks are not in this binary\n", 1)
          (0 < #why) (say err ("bee: " + why + "\n"), 1)
          (lk 'locks-run (lk 'locks-root 0) reqs ((0 < #nr ? ("[no row: " + nr + "] ") "") + join " " dd)
             floor hmax dd)))

   (bee-ppid p)
    (slurp-file "/proc/\(p)/stat" @ s
     (? !(string? s) 0
        (: (go i k) (#s <= i ? k (go (i + 1) (s i @ 41 i k)))   ; the last ), past the comm
           k (go 0 -1) w (0 <= k ? (words (snip s (k + 1) #s)) ())
           (#w > 1 ? (digits (w 1)) 0))))
   (bee-ancestors p) (: (go p acc n) (? (p <= 1 || n <= 0) acc (go (bee-ppid p) (p . acc) (n - 1))) (go p () 32))
   ; the state and turn lines of a card rewritten, the rest kept, through a rename
   (card-state nm st)
    (: d (cite 'hive 'hive-cell nm) s (slurp-file "\(d)/card")
       (? !(string? s) 0
          (: ls (filter (l \ 0 < #l && !(starts? l "state ") && !(starts? l "turn ")) (lines s))
             t "\(d)/.card-\(getpid 0)"
             _ (uwrite t (unlines (ls + ["state \(st)" "turn \(clock 0 // 1000)"])))
             (rename t "\(d)/card"))))
   ; --state STATE [--pid P]: a claude code session's hooks say busy or idle. the session is the
   ; one whose card names P or an ancestor of it as its parent, else BEE_NAME's, else the one
   ; claude code session in this directory. it says nothing, and the card's state and turn move
   (state-cmd as)
    (: st (two? >as ? <>as "")
       pk (findsub as ["--pid"]) p0 (? (0 <= pk && pk + 1 < #as) (digits (as (pk + 1))) (getpid 0))
       anc (bee-ancestors p0) e (getenv "BEE_NAME") here (cwd 0)
       ps (filter (p \ peep (p 1) "model" "" = "claude-code") (cite 'hive 'hive-settled 0))
       a (filter (p \ elem (digits (peep (p 1) "parent" "0")) anc) ps)
       b (filter (p \ string? e && <p = e) ps)
       c (filter (p \ peep (p 1) "cwd" "" = here) ps)
       hit (? (two? a) <<a (two? b) <<b (1 = #c) <<c ())
       (? (string? hit && elem st ["busy" "idle"]) (card-state hit st) 0))

   ; --cards: this host's own cards, for a peer's relay; never one it relays itself
   (cards-json _)
    (: H (cite 'hive) cell (H 'hive-cell)
       dr (string? (slurp-file (H 'hive-root 0 + "/.drain")))
       (card nm) (slurp-file (cell nm + "/card"))
       (json-show {"host" (H 'hive-host 0)
                   "cards" (map (p \ {"name" <p "card" (card <p + (dr ? "drain 1\n" ""))})
                                (filter (p \ !(H 'hive-remote? (p 1)) && string? (card <p)) (H 'hive-settled 0)))}))

   (bee-fast? as) (two? as && elem <as ["--lock" "--state" "--cards" "--on" "--hosts" "--lanes-doc" "--lanes-map"])
   (bee-fast as)
    (<as @
     "--lock" (lock-cmd as)
     "--state" (state-cmd as, 0)
     "--cards" (puts (cards-json 0 + "\n"), 0)
     ("--on" || "--hosts") (cite 'hosts 'hosts-on as)
     ; the lanes a change owes (src/apps/lanemap.l): AGENTS.md's table, lanes.sh's chains
     _ (puts (unlines (cite 'lanemap (<as = "--lanes-doc" ? 'lanes-doc 'lanes-map) 0)), 0))
   _ (pins (cite 'verbs 'tab) 'bee (as \ (bee-fast? as ? (bee-fast as) (cite 'bee 'bee-door as)))))
) ; module beeverb
