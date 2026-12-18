; test/kernel/all.l -- the kernel corpus, fed off the ramfs through `reads`. the roster is an
; ordering: 00-init, spec and uu first as common.mk's `t` has them, each kernel file after what
; it depends on (kore0.l pins `quit`)

; layers only the corpus asserts on: borrowed here, not spliced at boot
(borrow kanren)

; the driver reads the roster before it feeds 00-init.l, so the corpus's splice is not standing yet
(borrow 'posix)

; a member that will not open scares: a roster typo would drop a file's laws and stay green.
; paths are from the tree's top, mounted at /love
(chdir "/love")
; each member is named as it starts, with the clock, so a boot that stalls says where
(: (feed p) (puts "\n[roster \(p) \(clock 0)]\n",
             (elem p vcn ? (vct p @ s (string? s ? (load s) (scare 'no-lay p)))
                (open p "r" @ q (port? q ? (load q, close q) (scare 'no-corpus-member p)))))
   ; the texts vc.l lays ride no tree: the build lays them in out/, and here the specs under /love
   ; lay them. a spec is one let with no body, so it and the files it borrows by path nest inside
   ; one function, and none of their names reach the corpus
   (form p) (open p "r" @ q (port? q ? (: f <(reads q) _ (close q) f) (scare 'no-corpus-member p)))
   (path? r) (two? r && two? >r && <r = '_ && (r 1 @ b (two? b && <b = 'borrow && string? (b 1))))
   (nest rows seen body) (? (atom? rows) [body]
                            (path? rows) (rows 1 1 @ f (elem f seen ? (nest >>rows seen body)
                                                          [(form f + nest >>rows (f . seen) body)]))
                            (<rows . (rows 1 . nest >>rows seen body)))
   ; a part word last on the line boots a third of the roster: laws, the host corpus but uu's;
   ; uu, spec and the uu files; kernel, the kernel's own. a pi of 512M holds one at a time. none
   ; boots the whole
   part (: (fin l) (two? >l ? (fin >l) <l) (fin argv))
   all? (nelem part ["laws" "uu" "kernel"])
   laws? (all? || part = "laws") uu? (all? || part = "uu") kern? (all? || part = "kernel")
   (uu-file? p) ("test/uu" = snip p 0 7)
   vcn ["test/uuinfvc.l" "test/uumagvc.l" "test/uuzbvc.l" "test/uuzxvc.l"]
   vcs ["src/love/compress/inf.l" "src/love/mag.l" "src/love/compress/bz.l" "src/love/compress/lz.l"]
   vcb '(list (? inf-ok inf-vc ()) (? mag-ok mag-vc ()) (? bz-ok bz-vc ()) (? lz-ok lz-vc ()))
   vcl (uu? ? (ev [['\ '_ (': . nest (foldr (\ f a (>(form f) + a)) () vcs) () vcb)] 0]) ())
   vct (foldl (\ t i (pin t (vcn i) (vcl i))) {} ^#vcn)
   ; the host corpus is common.mk's `t`, held back where `t` holds back, plus zz-fin.l at the foot.
   ; a file a kernel cannot run guards itself in its own text, never in this roster
   apart '("00-init.l" "spec.l" "uu.l" "glaze-x86.l" "glaze-hook.l" "glaze-tail.l" "zz-fin.l")
   (law? n) (#n @ k (2 < k && ".l" = snip n (k - 2) k && nelem n apart))
   host (map (n \ ("test/" + n)) (filter law? (sort (readdir "test" + map (n \ snip n 5 #n) vcn))))
   roster (["test/00-init.l"] + (uu? ? ["test/spec.l" "test/uu.l"] ())
           + filter (p \ (uu-file? p ? uu? laws?)) host + (kern? ?
           ["test/kernel/ramfs.l" "test/kernel/fs.l" "test/kernel/wfs.l" "test/kernel/hostfs.l"
            "test/kernel/kore0.l"
            "src/apps/kore/text.l" "src/apps/kore/u.l" "src/apps/kore/core.l" "src/apps/kore/fs.l"
            "test/kernel/kore.l" "test/kernel/pipe.l" "test/kernel/pty.l" "test/kernel/pane.l"
            "test/kernel/sh0.l"
            "src/apps/lush.l"
            "test/kernel/sh.l"
            "test/kernel/disk.l" "test/kernel/svm.l" "test/kernel/vmx.l" "test/kernel/vecirq.l" "test/kernel/glaze.l"] ()))
   ; the free list after the busiest run: ffalloc's walk is linear, so its length matters
   (frees p) (open p "r" @ q (port? q ? (slurp q @ s (close q,
     each (filter (l \ "free-" = snip l 0 5) (split "\n" s)) (l \ puts (l + "\n"))))))
   (each roster feed, frees "/proc/meminfo", feed "test/zz-fin.l"))
