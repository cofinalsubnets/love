#!/usr/bin/env -S love -l
; src/apps/helm/unit.l -- the unit language: what a helm config says.
;
; a config is DATA, read with `sound` and never evaluated. it is a tree, as erlang's
; supervisors are: a sup starts its children in order, each up before the next, stops them in
; reverse, and decides by its strategy what a child's death costs the others.
;
;   (sup net (strategy rest-for-one) (intensity 5 30)
;     (worker dhcp (exec "/bin/love" "dhcp.l" "eth0"))
;     (worker sshd (exec "/bin/love" "sshd") (restart transient) (shutdown 5000)))
;   (oneshot hostname (exec "/bin/hostname" "moon"))
;
; a file of several forms, or of one that is not a sup, is the children of a sup named root.
; the kinds:
;
;   worker    a long-running process, restarted by its restart kind
;   oneshot   runs to completion; up once it exits, or after its start time; never restarted
;   sup       its children, in order
;
; the clauses:
;
;   (exec ARG ..)          worker, oneshot: the argv, execvp'd
;   (restart R)            worker, sup: permanent (always back), transient (back after a
;                          failure), temporary (never). default permanent
;   (shutdown MS)          worker, oneshot: TERM, then KILL after MS. default 3000
;   (ready FD)             worker: up only once it writes a line on fd FD (3 or more)
;   (start MS)             worker, oneshot: how long a start is waited on. a worker not ready
;                          by then is stopped and counts as failed; a oneshot's later
;                          siblings start anyway. default 3000
;   (log PATH)             worker, oneshot: stdout and stderr, appended
;   (dir PATH)             worker, oneshot: the working directory
;   (env K V ..)           worker, oneshot: environment pairs for the child alone
;   (strategy S)           sup: one-for-one restarts the child that died; rest-for-one, it and
;                          every child after it; one-for-all, every child. default one-for-one
;   (intensity N SECONDS)  sup: more than N restarts in SECONDS and the sup gives up: its
;                          children stop and its parent counts it a death. default 5 30
;
; a node is a TABLET keyed by those clause names plus 'name, 'kind and, for a sup, 'kids.
; complaints are collected, not raised: `helm check` reports them all.
(module 'helm
(borrow 'posix)
(: hkinds      ['worker 'oneshot 'sup]
   hrestarts   ['permanent 'transient 'temporary]
   hstrategies ['one-for-one 'rest-for-one 'one-for-all]
   ; clause -> how its tail folds: 'all the whole tail, 'one the first operand
   hkeys {'exec 'all 'env 'all 'intensity 'all
          'restart 'one 'shutdown 'one 'ready 'one 'start 'one 'log 'one 'dir 'one 'strategy 'one}
   ; which kind takes which clause
   hallow {'worker  ['exec 'env 'restart 'shutdown 'ready 'start 'log 'dir]
           'oneshot ['exec 'env 'shutdown 'start 'log 'dir]
           'sup     ['restart 'strategy 'intensity]}
   ; what the systemd-shaped language said, and what says it now
   hgone {'service "service is now worker" 'target "a target is now a sup, its wants its children"
          'after "(after ..) is gone: a node starts after its elder siblings"
          'wants "(wants ..) is gone: a sup's children are what it wants"
          'tries "(tries N) is gone: a sup's (intensity N SECONDS) bounds restarts"}

   ; --- reading ---------------------------------------------------------------
   (hslurp path) (uread path @ [1 t] t ())
   ; text -> [forms torn?]. a dropped paren hides every unit under it, so it is answered
   (hforms t)
    (: (go x acc) (sound x @ r
                     (? (two? r)     (go >r (<r . acc))
                        (r == 'torn) [(rev acc) 1]
                        [(rev acc) 0]))
       (go t ()))

   ; --- one node --------------------------------------------------------------
   (hgripe g gs) (g . gs)
   (hclause u c gs)
    (: k <c v >c m (hkeys k)
       (? !m          (hgripe (peep hgone k ("unknown clause " + show k)) gs)
          (nelem k (hallow (u 'kind))) (hgripe ("a " + string (u 'kind) + " takes no (" + string k + ")") gs)
          (m == 'one) (atom? v ? (hgripe ("(" + string k + ") wants an operand") gs)
                         (pin u k <v, gs))
          (pin u k v, gs)))

   ; a node of every default
   (hblank kind nm) (pins {} 'name nm 'kind kind 'exec [] 'env [] 'kids []
                             'restart 'permanent 'shutdown 3000 'start 3000
                             'strategy 'one-for-one 'intensity [5 30])
   ; (KIND NAME item..) -> [node gripes]. in a sup an item is a clause or a child, told by its head
   (hnode-of f gs)
    (? (atom? f)              [() (hgripe ("not a node: " + show f) gs)]
       (peep hgone <f ())     [() (hgripe (hgone <f) gs)]
       (nelem <f hkinds)      [() (hgripe ("unknown kind " + show <f) gs)]
       (atom? >f)             [() (hgripe ("a " + string <f + " wants a name") gs)]
       !(name? <>f)           [() (hgripe ("a node's name is a name, not " + show <>f) gs)]
       (: kind <f
          u (hblank kind <>f)
          (go is gs kids)
           (atom? is ? [(pin u 'kids (rev kids)) gs]
              (<is @ c
                 (? (atom? c) (go >is (hgripe ("a clause is a form, not " + show c) gs) kids)
                    (elem <c hkinds || (peep hgone <c () && nelem <c ['after 'wants 'tries]))
                      (kind == 'sup ? (hnode-of c gs @ [n gs'] (go >is gs' (n ? (n . kids) kids)))
                         (go >is (hgripe ("a " + string kind + " holds no children") gs) kids))
                    (go >is (hclause u c gs) kids))))
          (go >>f gs ())))

   ; --- a whole config --------------------------------------------------------
   ; forms -> [root gripes]. one sup is the root; anything else is root's children
   (hroot-of fs)
    (: (go fs ns gs)
        (atom? fs ? [(rev ns) gs]
           (hnode-of <fs gs @ [n gs'] (go >fs (n ? (n . ns) ns) gs')))
       r (go fs () ())
       ns <r
       (? (atom? ns) [() <>r]
          (atom? >ns && <ns 'kind == 'sup) [<ns <>r]
          [(pin (hblank 'sup 'root) 'kids ns) <>r]))

   ; --- walking ---------------------------------------------------------------
   ; every node, a parent before its children, in start order
   (hall n) (n . (foldl (a \ k \ a + hall k) [] (peep n 'kids [])))
   (hby root nm) (filter (n \ n 'name == nm) (tablet? root ? (hall root) []) @ l (two? l ? <l ()))
   (hnames n) (map (u \ u 'name) (tablet? n ? (hall n) []))

   ; --- what is wrong with it -------------------------------------------------
   ; every check answers a list of complaints; nothing here raises
   (happend a b) (foldl (l \ x \ (x . l)) b (rev a))
   (hdedup l seen) (atom? l ? (rev seen)
                      (elem <l seen ? (hdedup >l seen) (hdedup >l (<l . seen))))
   (hstrings? l) (atom? l ? 1 (string? <l ? (hstrings? >l) 0))
   (hpos? n) (charm? n && 0 < n)

   (hcheck1 u)
    (: nm  (u 'name)  kind (u 'kind)
       ex  (peep u 'exec [])
       tag ("node " + string nm + ": ")
       iv  (peep u 'intensity [])
       (filter string?
         [(nelem (u 'restart) hrestarts && (tag + "restart " + show (u 'restart) + " is not permanent|transient|temporary"))
          (nelem (u 'strategy) hstrategies && (tag + "strategy " + show (u 'strategy) + " is not one-for-one|rest-for-one|one-for-all"))
          (!(two? iv && two? >iv && atom? >>iv && hpos? <iv && hpos? <>iv) && (tag + "intensity wants N SECONDS, both positive"))
          (!(hpos? (u 'shutdown)) && (tag + "shutdown wants a positive count of ms"))
          (!(hpos? (u 'start)) && (tag + "start wants a positive count of ms"))
          (peep u 'ready () @ r (? (r == ()) 0 (charm? r && 2 < r) 0 (tag + "ready wants an fd of 3 or more")))
          (kind != 'sup && atom? ex && (tag + "no (exec ..) -- nothing to run"))
          (kind != 'sup && two? ex && !(hstrings? ex) && (tag + "(exec ..) wants strings"))]))

   (hcheck root)
    (: ns  (hnames root)
       dup (hdedup (filter (n \ 1 < tally (filter (m \ (m == n)) ns)) ns) [])
       (happend (map (n \ "duplicate node " + string n) dup)
                (foldl (g \ u \ happend g (hcheck1 u)) () (tablet? root ? (hall root) []))))

   ; --- the door --------------------------------------------------------------
   ; path -> [root gripes]. an unreadable file is one gripe and no root
   (hconf path)
    (hslurp path @ t
       (!t ? [() [("cannot read " + path)]]
          (: r (hforms t)
             p (hroot-of <r)
             root <p
             torn (<>r ? [(path + ": a form is unfinished -- a dropped paren")] ())
             [root (happend (rev <>p) (happend torn (hcheck root)))])))

   ; --- showing ---------------------------------------------------------------
   ; a name list is joined; an argv goes through sh-show (`sh -c "date > f"` spaced out
   ; would read as a redirect)
   (hargv-line l) (? (atom? l) "" (atom? >l) <l (<l + " " + hargv-line >l))
   hargv-show (cite 'lush 'sh-show)
   (hindent d) (d < 1 ? "" ("  " + hindent (d - 1)))
   (hunit-line u)
    (: kind (u 'kind)
       iv (peep u 'intensity [])
       head (string kind + " " + string (u 'name))
       body (? (kind == 'sup)
                (" " + string (u 'strategy) + " intensity " + show <iv + "/" + show <>iv + "s"
                 + " restart " + string (u 'restart))
               (kind == 'worker)
                (" restart " + string (u 'restart)
                 + (peep u 'ready () @ r (charm? r ? (" ready fd " + show r) "")))
               "")
       run (two? (peep u 'exec []) ? ("\n    exec " + hargv-show (u 'exec)) "")
       (head + body + run))
   ; the tree, one node a line (and its exec), children indented under their sup
   (htree-lines n d)
    ((hindent d + hunit-line n) . foldl (a \ k \ a + htree-lines k (d + 1)) [] (peep n 'kids []))))
