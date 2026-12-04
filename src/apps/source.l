; a module of its own, so `borrow` splices tar into this layer, not the dist cat's
(module 'source
(borrow '(tar tree cli))

(borrow 'posix)
(: (src-die m) (udie 1 ";; \(m)")

   ; a leading dash is never the positional directory, so a mistyped flag lays nothing
   (src-dash? w) (#w @ n (0 < n && w 0 = 45))
   (src-help? ("-h" || "--help" || "-help" || "help")) 1
   (src-vers? ("-v" || "--version")) 1
   (src-vers m) (puts "\(uvers m)\n", quit 0)
   (src-not-dir m w)
    (src-die "\(w) is not a directory -- `love \(m) help` for usage")

   (src-head nom) (: n #nom
                     (go i) (? (n <= i) nom (nom i = 47) (snip nom 0 i) (go (i + 1)))
                     (go 0))

   (src-top es) (atom? es ? ""
    (src-head (tar-get <es 'nom "") @ ("." || "") (src-top >es) c c))

   ; the carried tree whole, every section joined: the tar it was cut to
   (src-lay dir)
    (: a (tree-tar 0)
       _ (!(string? a) ? (src-die "this love carries no source"))
       t (tar-unpack a)
       _ (atom? t ? (src-die "the carried source is torn"))
       es <>t
       top (src-top es)
       _ (0 >= #top ? (src-die "the carried source names no top directory"))
       w (tar-extract dir es)
       _ (atom? w ? (src-die "can't write \(dir)"))
       root (dir = "." ? top "\(dir)/\(top)")
       ; no love is laid beside the source: the driver names the compiler in CC
       [1 root <>w])

   ; love-<version> under dir, laid once and shared by every verb that builds. the lay
   ; runs in a child where it can: the unpack leaves heap no collection gives back.
   (src-root dir) "\(dir = "." ? "" "\(dir)/")love-\(love-version)"
   (src-nest dir)
    (: root (src-root dir)
       exe (src-me 0)
       (two? (stat "\(root)/Makefile") ? root
          (: _ (say err ";; laying the source under \(dir)\n")
             st (string? exe ? (spawn [exe "source" dir] @ p (charm? p && 0 <= p ? (wait p) 1))
                   (two? (src-lay dir) ? 0 1))
             ((0 = st && two? (stat "\(root)/Makefile") ? 0
               (src-die "the source did not lay under \(dir)")),
              root))))

   (src-usage _)
    (puts "usage: love source [DIR]\n  lay this binary's carried source tree under DIR (default .)\n")

   (source-main as)
    (: d (two? as ? <as ".")
       _ (src-help? d ? (src-usage 0, quit 0))
       _ (src-vers? d ? (src-vers "source"))
       _ (src-dash? d ? (src-not-dir "source" d))
       r (src-lay d)
     (puts ";; wrote \(<>r)\n", 0))

   (src-dirs _)
    (: p ("" + getenv "PATH") n #p
       (go k st acc) (? (n <= k) (rev (snip p st k . acc))
                        (p k = 58) (go (k + 1) (k + 1) (snip p st k . acc))
                        (go (k + 1) st acc))
       (go 0 0 ()))
   (src-foreign? p) (: a (stat p) b (stat (selfpath 0)) (two? a ? !(a = b) 0))
   ; a candidate's complaints are not the caller's news: both streams to /dev/null, status only
   (src-ccworks? cc dir)
    (: c "\(dir)/.ccprobe.c" o "\(dir)/.ccprobe.o"
       q (open c "w")
       (!(hot? q) ? 0
          (: _ (say q "int main(void){return 0;}\n")
             _ (close q)
             nul (openfd "/dev/null" 1)
             p (spawnio [cc "-c" "-o" o c] -1 nul nul () -1 0)
             st (0 <= p ? (wait p) 1)
             ((0 <= nul ? (close nul) 0),
              unlink c, unlink o,
              0 = st))))
   (src-cc dir)
    (: (try (w . x))
     (: (go ds) (atom? ds ? (try x)
              (: d (#<ds ? <ds ".") p "\(d)/\(w)"
               (src-foreign? p && src-ccworks? p dir ? [1 p] (go >ds))))
      (go (src-dirs ())))
     (try '("cc" "gcc" "clang")))
   (src-farm root exe)
    (d : "\(root)/out/.seedbin"
       ; a laid tree carries no out/, and mkdir makes one directory: the parent first
       (mkdir "\(root)/out" 493, mkdir d 493,
        each (keys (cite 'verbs 'tab))
             (k \ ("\(d)/\(string k)" @ p (unlink p, symlink exe p))),
        d))
   ; this binary as a path, or () where there is none (on inle the artifact is the kernel)
   (src-me _) (selfpath 0 @ p (string? p ? p ()))
   ; run a verb: exec this binary where it has a path, else spawn a task
   (src-run exe as)
    (string? exe ? (herald (exe . as) @ s (two? s ? <s s))
       (spawn as @ p (charm? p && 0 <= p ? (wait p) 127)))
   ; the autonomous build: our verbs first on PATH, lush autonomous, CC our mooncc.
   ; objects from our mooncc and the ambient cc do not link together.
   (src-arm root exe)
    (src-farm root exe @ farm
       (setenv "PATH" (farm + ":" + getenv "PATH"),
        setenv "LUSHFLAGS" "-a",
        setenv "CC" "\(exe) mooncc",
       ; says the arm out loud for common.mk's tags; a person may set LUSHFLAGS themselves
        setenv "LOVE_ARMED" "1",
        farm))
   src-needs '("cc" "make" "sh" "sed" "grep" "tr" "cat" "mkdir" "mv" "rm" "ln"
               "test" "uname" "printf" "install" "cmp" "chmod" "touch" "echo")
   ; kore's ujoin is not in this layer, so the join is local, like src-dirs' split
   (src-words l) (? (atom? l) "" (atom? >l) <l "\(<l) \(src-words >l)")
   (src-ours ns) (:- (go ns ())
    (go l acc) (atom? l ? (rev acc)
                (: w <l
                   (any ds) (two? ds ?
                             (: d (#<ds ? <ds ".") p "\(d)/\(w)"
                              (src-foreign? p ? 1 (any >ds))))
                 (go >l (any (src-dirs ()) ? acc (w . acc))))))
   ; compare two files in chunks, not whole: slurping two binaries holds their heap for good.
   ; a short read rides as a leftover, so the streams line up however the reads fall.
   (src-chunk q b) (swig q b @ k (charm? k && 0 < k ? (snip b 0 k) ""))
   (src-same? p1 p2)
    (: q1 (open p1 "r")
       q2 (open p2 "r")
       ((!(hot? q1 && hot? q2)) ? (hot? q1 ? (close q1) 0, hot? q2 ? (close q2) 0, 0)
          (: b1 (cask 65536)
             b2 (cask 65536)
             (go r1 r2)
              (: r1' (#r1 ? r1 (src-chunk q1 b1))
                 r2' (#r2 ? r2 (src-chunk q2 b2))
                 n1 #r1'
                 n2 #r2'
                 m (n1 < n2 ? n1 n2)
                 (? (0 = m) (n1 + n2 @ 0 1 0)      ; both ended, same place
                    (n1 = n2) (r1' = r2' ? (go "" "") 0)   ; the even case: no snip at all
                    (snip r1' 0 m != snip r2' 0 m) 0
                    (go (snip r1' m n1) (snip r2' m n2))))
             v (go "" "")
             (close q1,
              close q2,
              v))))

   ; inside a guest, ask the outside to carry the file out, as `lift` does; hosted, a no-op
   (src-lift p)
    (open "/proc/lift" "w" @ q
       (hot? q ? (say q p, close q, 1) 0))

   ; a cross lay is an unbaked egg: no fixpoint, since it cannot be this binary. the first
   ; word of its .love.image stub goes 1 -> 2, which src/love/main.c reads as `bake in
   ; place, then run again`. answers 1, or () where made is not an egg we can mark
   (seed-mark made dst)
    (: (rd o n) (uread-at made o n @ [1 t] t "")
       at ((cite 'holo 'elf-sec-at) rd ".love.image")
       (two? at && 16 <= at 1 && rd (at 0) 1 = string [1] && 0 <= copyfile made dst ?
          (uwrite-at dst (at 0) (string [2]))))
   (seed-cross root xa dst) (:- 0
    made "\(root)/out/x-\(nom xa)/love"
    m (seed-mark made dst)
    e (m = 1 ? 0 (copyfile made dst))
    _ (e < 0 ? (src-die "can't write \(dst)"))
    _ (chmod dst 493)
    out? (src-lift dst)
    _ (puts (";; laid \(dst) -- a raw egg for \(xa). on that machine\n"
             + (m = 1 ? ";; its first run bakes it in place, then goes on.\n"
                         ";; `love bake` lays its crew from the source it carries.\n")
             + (out? ? ";; carried out of the machine. the x bit does not travel: chmod +x it there.\n" "")
             + ";; no fixpoint claimed here: a cross lay cannot BE this binary --\n"
             + ";; `love seed` on the \(xa) machine proves it.\n")))

   ; can a file made here be run? android, and a noexec mount, refuse. a copy of this binary is
   ; asked, and only a refusal is a no: any other trouble is the build's own to say
   (seed-denied? exe)
    (: p "out/.seedprobe"
       _ (mkdir "out" 493)
       c (copyfile exe p)
       _ (chmod p 493)
       r (c < 0 ? 0 (hark [p "true"]))
       _ (unlink p)
       (r = 'eacces))
   ; where it is refused make takes this binary for its love0 and mooncc, and runs nothing it lays.
   ; the bytes are the same where the laid tree is this binary's own
   (seed-drive exe)
    (? (string? (getenv "LOVE") || !(seed-denied? exe)) 0
       (puts ";; files made here can't be run: building with this binary instead\n",
        setenv "LOVE" exe))
   ; run in a fresh exec, since the lay's heap is never unmapped; PATH and CC ride the
   ; environment. with no path to exec, seed-lay calls this directly and keeps the heap
   (seed-wait root xa dst)
    (: exe (src-me 0)
       here (cwd 0)
       _ (!(chdir root) ? 0 (src-die "can't enter \(root)"))
       _ (? !(string? exe) 0
            (string? xa) (seed-drive exe)
            (seed-denied? exe)
             (src-die "seed: files made in \(root) can't be run, so this binary can't be rebuilt there. a seed for another machine can: `love seed \(seed-other 0)`")
            0)
       xm (string? xa ? (show (nom xa)))     ; make's word for it
       os (seed-os 0 @ o (nom? o ? ["xos=\(o)"] ()))
       ; -j with no count: cook reads this machine's width, and answers 1 where it
       ; cannot -- so the seed is as wide as the box and never wider.
       s (src-run exe (string? xa ? (["make" "-j" "xa=\(xm)"] + os + ["out/x-\(xm)/love"])
                                    ["make" "-j" "dist"]))
       st (two? s ? <s s)
       (chdir here,
        (0 != st ? (src-die "the build failed (exit \(st))")),
        (string? xa ? (seed-cross root xa dst)
           ; the rebuild must be this binary, byte for byte
           (: out "\(root)/out/love"
              (seed-roster out, seed-fix exe out)))))

   ; the roster this image took against the default, which bakes what it does not carry:
   ; the units it baked in (b 1) or left out (b 0) past that. the rebuild bakes the same roster
   (seed-units b)
    (: V (cite 'verbs)
       (off f) (>f = b && b = (V 'carried <f ? 1 0))
       (foldl (a \ f \ (V 'unit <f @ u (off f && !(elem u a) ? (a + [u]) a))) () (rev (V 'ros 'files))))
   (seed-roster out)
    (: w (seed-units 1)
       wo (seed-units 0)
       as ((two? w ? ["--with" (join "," w)] ()) + (two? wo ? ["--without" (join "," wo)] ()))
       (two? as ?
          (: _ (puts ";; baking the roster: \(join " " as)\n")
             r (spawn ([out "bake"] + as + ["-o" out]) @ p
                  (charm? p && 0 <= p ? (wait p) 127))
             (0 != r ? (src-die "the roster bake failed (exit \(r))")))))

   ; a binary without its image, written beside p. a binary carrying no image
   ; is its own, which is how seed-fix reads either side's state.
   (seed-bare exe p)
    (: _ (unlink p)
       r (hark [exe "bake" "-n" "-o" p])
       (two? r && <r = 0 ? p ()))

   ; like with like: two baked or two bare sides compare whole, a mixed pair stripped.
   ; an image is a deterministic function of its binary, so differing images still fail
   (seed-fix exe out)
    (: a (seed-bare exe "\(out).bare0")
       b (seed-bare out "\(out).bare1")
       ; neither side strips where there is no bake (wasm): both are bare already.
       ; every predicate parenthesised: a bare infix one swallows the arm beside it
       v (? (!(string? a) && !(string? b))          (src-same? exe out ? 'yes 'no)
            (!(string? a) || !(string? b))          'nostrip
            (!(src-same? a b))                      'no
            (src-same? a exe != src-same? b out)    'bare
            (src-same? exe out)                     'yes
                                                    'image)
       ((string? a ? (unlink a) 0),
        (string? b ? (unlink b) 0),
        (v @ 'yes   (puts ";; fixpoint ok -- \(out)\n", 0)
             'bare  (puts ";; fixpoint ok -- \(out), imageless: one side carries no image\n", 0)
             'image (say err ";; fixpoint failed: the code matches, the images do not\n", 1)
             'nostrip (say err ";; fixpoint: can't lay an imageless copy\n", 1)
             (say err ";; fixpoint failed\n", 1))))

   ; a seed can lay for another machine: every love carries every ISA's runtime
   seed-arches '(x64 a64 rv64)
   ; the words a seed reads, in any order, each to the slots it sets: an ISA itself (any
   ; spelling archof knows), an OS its container, the metal an ELF. two values for one slot
   ; refuse; a word naming none is the directory, and a path is never a word: `./a64`
   seed-words {'elf [['cont 'elf]]  'macho [['cont 'macho]]  'mach-o [['cont 'macho]]
               'kernel [['cont 'elf] ['kind 'kernel]]
               'apk [['pkg "apk"]]  'aab [['pkg "aab"]]}
   (seed-sets w) (: n (name w) a (archof n) o (osof n)
                  (? (nom? a) [['arch a]]
                     (o = 'inle) [['cont 'elf] ['kind 'kernel]]
                     (nom? o) [['cont (o = 'macos ? 'macho 'elf)]]
                     (seed-words n)))
   seed-says {'arch "machines" 'cont "containers" 'kind "kinds" 'pkg "packages"}
   ; t holds each slot as [value word], for the refusal to name both words
   (seed-pin t w kv) (: k <kv v <>kv old (t k)
                      (two? old && <old != v ?
                       (src-die "seed: \(<>old) and \(w) are two different \(seed-says k)")
                       (pin t k [v w])))
   ; -> [slots leftovers]; past a package's directory the rest are love apk's, unread
   (seed-reduce ws)
    (:- (go ws {} ())
       (go ws t rest)
        (? (!(two? ws)) [t (rev rest)]
           (string? <(t 'pkg) && two? rest) [t (rev rest + ws)]
           (seed-sets <ws @ s
              (two? s ? (map (seed-pin t <ws) s, go >ws t rest) (go >ws t (<ws . rest))))))
   ; this machine's arch: love-arch is already canonical, which is seed-arches' spelling.
   (seed-native _) love-arch
   ; another machine it can seed for, for a refusal to name
   (seed-other _) (<(filter (!= (seed-native 0)) seed-arches))
   ; this machine's own container
   (seed-cont _) (elem 'love-os (names ()) && (ev 'love-os = 'macos) ? 'macho 'elf)
   ; the OS a cross lay is for, named only where this machine is not a hosted OS (inle): linux
   (seed-os _) (elem 'love-os (names ()) && ev 'love-os @ n
                  (nom? n && !(elem n '(linux freebsd netbsd dragonfly)) ? 'linux ()))

   ; a format: android's one app for both abis, raw, so each phone bakes its image on first run
   seed-formats '("apk" "aab")
   (seed-app root fmt dst flags)
    (: exe (src-me 0)
       here (cwd 0)
       _ (!(chdir root) ? 0 (src-die "can't enter \(root)"))
       _ (string? exe ? (seed-drive exe) 0)
       (lane x) (: s (src-run exe ["make" "-j" "xa=\(x)" "out/x-\(x)/love"]) st (two? s ? <s s)
                   (0 != st ? (src-die "the \(x) build failed (exit \(st))")))
       _ (lane "t32") _ (lane "a64")
       made "out/love.\(fmt)"
       s (src-run exe ([fmt "-n" "love" "-p" "pics.salt.love" "-s" "-P" "RECORD_AUDIO" "-o" made
                        "-L" "out/x-t32/love" "-L" "out/x-a64/love"]
                       + flags + ["src/apps/droid/lush.l"]))
       st (two? s ? <s s)
       _ (0 != st ? (src-die "the \(fmt) did not pack (exit \(st))"))
       ; dst is the caller's path, so the copy runs back where it was named
       _ (chdir here)
       e (copyfile "\(root)/\(made)" dst)
       (e < 0 ? (src-die "can't write \(dst)"), puts ";; laid \(dst)\n"))

   (seed-usage _) (puts """
    usage: love seed [-g] [WORD..] [DIR]
           love seed [-g] apk|aab [DIR [FLAG..]]
    lay this binary's source under DIR (default .) and rebuild it, byte for byte.
    the words go in any order, and only two that disagree refuse
      ARCH   x64 | a64 | rv64, or any spelling of one (x86_64, aarch64, riscv64 ..): build
             for that machine instead, as DIR/love-ARCH
      OS     linux | freebsd | netbsd | elf, macos | macho: the container, an ELF or a mach-o.
             another container is this binary transposed, its image and all, as DIR/love
      kernel this binary transposed onto the metal, as DIR/love-ARCH.elf: a reformat, its
             code the running binary's, its own objects compiled from the carried tree (inle)
      apk | aab  android's app for both abis, as DIR/love.FORMAT, its FLAGs love apk's
      -g     build with the system cc and tools, ours filling the gaps

    """)

   (seed-lay as0)
    (: _ (two? as0 && src-help? <as0 ? (seed-usage 0, quit 0))
       _ (two? as0 && src-vers? <as0 ? (src-vers "seed"))
       f0 (two? as0 ? <as0 "")
       greg? (f0 = "-g")
       as1 (greg? || f0 = "-a" ? >as0 as0)     ; -a is the default, still eaten
       r (seed-reduce as1)
       (slot k) <(<r k)
       xa0 (slot 'arch) cont (slot 'cont) fmt (slot 'pkg)
       as <>r
       _ (!(string? fmt) && two? as && two? >as ? (src-die "seed: \(<as) and \(<>as) are two directories"))
       _ (string? fmt && (nom? xa0 || nom? cont) ?
          (src-die "seed: \(fmt) is android's app for both its abis, beside no machine or container"))
       _ (nom? xa0 && !(elem xa0 seed-arches) ?
          (src-die "seed: no seed for \(xa0) -- the machines: \(src-words (map show seed-arches))"))
       ; naming this machine's own arch is a native seed, fixpoint and all
       xa (nom? xa0 && xa0 = seed-native 0 ? () xa0)
       _ (slot 'kind = 'kernel ?
          (nom? xa ? (src-die "seed: the kernel is this binary transposed, for its own machine only")
             (quit (kern-seed as))))
       _ (nom? cont && cont != seed-cont 0 ?
          (cont = 'macho && !(nom? xa) ? (quit (macho-seed as))
             (src-die "seed: a \(cont) seed \(nom? xa ? "for \(xa) " "")is not built yet")))
       dir (two? as ? <as ".")
       _ (src-dash? dir ? (src-not-dir "seed" dir))
       exe (src-me 0)
       ; with no path to itself there is no binary to hold a native seed to: cross only.
       ; said bare, it lists the machines it can lay for
       _ (!(string? exe) && !(nom? xa) && !(string? fmt) ?
          (two? as ? (src-die "this seat has no path to itself -- name a machine: `love seed x64`")
             (puts "seed for a machine: \(src-words (map show seed-arches))\n", quit 0)))
       root (src-nest dir)
       farm (string? exe ? (src-farm root exe) "")
       path ("" + getenv "PATH")
       ; ours lead PATH, or with -g trail it to fill the gaps; lush reads the same
       ; choice off LUSHFLAGS
       _ (string? exe ? (setenv "PATH" (greg? ? "\(path):\(farm)" "\(farm):\(path)")) 0)
       _ (setenv "LUSHFLAGS" (greg? ? "-g" "-a"))
       ; with no path to name, the Makefile reaches this binary by the verb `love`
       _ (string? exe ? 0 (setenv "LOVE" "love"))
       env (getenv "CC")
       ; the probe writes into the laid tree's root: it is the one directory a lay
       ; is known to have made, and the two scratch files go straight back out
       amb (greg? && string? exe && !(string? env) ? (src-cc root))
       ; CC is always named: an env CC wins, then with -g a working ambient cc, else our
       ; mooncc (the verb `cc` where there is no path to exec)
       _ (string? env ? 0
          (two? amb ? (setenv "CC" <>amb)
           (setenv "CC" (string? exe ? "\(exe) mooncc" "cc"))))
       _ (!greg? ? (puts ";; using own tools throughout\n")
            (src-ours src-needs @ ours
               (two? ours ? (puts ";; using own tools: \(src-words ours)\n") 0)))
       cc (? (string? env) env (two? amb) <>amb "this binary")
       ; the OS rides the word where we had to pick one, because nothing else here says it
       tgt (? (string? fmt) " \(fmt)" (nom? xa) (seed-os 0 @ o " \(xa)\(nom? o ? "-\(o)" "")") "")
       _ (puts ";; seeding\(tgt) -- the compiler is \(cc)\n")
       dst (? (string? fmt) "\(dir)/love.\(fmt)" (nom? xa) "\(dir)/love-\(xa)" ())
       flags (two? as ? >as)
       _ (string? exe ? 0 (quit (string? fmt ? (seed-app root fmt dst flags) (seed-wait root (show xa) dst))))   ; nothing to exec: wait here
       e (? (string? fmt) (exec ([exe "seed" "-wait" root fmt dst] + flags))
            (nom? xa) (exec [exe "seed" "-wait" root (show xa) dst])
            (exec [exe "seed" "-wait" root]))
       (src-die "can't wait for the build (exec: \(show e))"))

   (seed-main as0)
    (atom? as0 || <as0 != "-wait" ? (seed-lay as0)
       (: a1 >as0
          root (two? a1 ? <a1 ".")
          a2 (two? a1 ? >a1)
          xa (two? a2 ? <a2)
          a3 (two? a2 ? >a2)
          dst (two? a3 ? <a3)
          (elem xa seed-formats ? (seed-app root xa dst (two? a3 ? >a3)) (seed-wait root xa dst))))

   ; --- `love seed kernel [DIR]` -- this binary transposed onto the metal ------
   ; the boot stub is laid, not stored: the cat below evals off the carried tree in the
   ; Makefile's order. the arch is this binary's own, read off e_machine
   ; the kernel's objects come from the carried source, by its own Makefile, in a tree
   ; laid beside OUT and gone after: answers each object as [path bytes]
   (kern-objs out exe)
    (: d "\(out).src"
       _ (mkdir d 493)
       root (src-nest d)
       here (cwd 0)
       _ (!(chdir root) ? 0 (src-die "can't enter \(root)"))
       _ (src-arm "." exe)
       st (src-run exe ["make" "-s" "-j" "LOVE=\(exe)" "kart_objs"])
       _ (0 != st ? (src-die "the kernel's objects did not build (exit \(st))"))
       obs (map (p \ uread p @ [1 s] [p (s + "")] (src-die "no object \(p)"))
                (words (uread "out/kart.list" @ [1 s] (s + "") "")))
       _ (chdir here)
       _ (src-run exe ["rm" "-rf" d])
       obs)
   (kern-pick nm)
    (uread "/love/\(nm)" @ [1 s] (s + "") (src-die "the carried tree has no \(nm)"))
   (kern-b16 s i) (s i + 256 * s (i + 1))
   ; --- `love seed macho [DIR]` -- this binary as dyld's mach-o, its image and all -------
   ; the code is the same bytes in either container, so nothing is built: the ELF transposes
   ; (holo's macho-of-elf). the signature names it love.raw, as a mac's own link does
   (macho-seed as)
    (: dir (two? as ? <as ".")
       _ (two? (stat dir) ? 0 (mkdir dir 493))
       exe (selfpath 0)
       _ (string? exe ? 0 (src-die "can't read the seed path"))
       _ (love-arch = 'x64 ? 0 (src-die "seed: a mach-o is x64's alone so far"))
       pie (open exe "r" @ h
             (hot? h ? (slurp h @ s (close h, s))
                (src-die "can't read this binary")))
       out "\(dir)/love"
       vt (cite 'verbs 'tab)
       _ (pin vt 'macho-in (pins {} 'pie pie 'out out))
       cat ("(borrow 'holo)"
            + "(: kb (peep (cite 'verbs 'tab) 'macho-in 0)"
            + "   (write-bytes (peep kb 'out 0) (macho-of-elf (peep kb 'pie 0) \"love.raw\")))")
       (load (tap ((: (g i) (i < #cat ? (peep cat i 0 . g (1 + i)))) 0)),
        pull vt 'macho-in 0,
        chmod out 493,
        puts ";; wrote \(out), this binary as a mach-o: run `love seed` on the mac to prove it\n",
        0))

   (kern-seed as)
    (: _ (two? as && src-help? <as ? (seed-usage 0, quit 0))
       dir (two? as ? <as ".")
       _ (src-dash? dir ? (src-not-dir "seed" dir))
       _ (two? (stat dir) ? 0 (mkdir dir 493))
       exe (selfpath 0)
       _ (string? exe ? 0 (src-die "can't read the seed path"))
       pie (open exe "r" @ h
             (hot? h ? (slurp h @ s (close h, s))
                (src-die "can't read this binary")))
       m (kern-b16 pie 18)
       arch (m @ 62 "x64" 183 "a64" 243 "rv64"
             (src-die "no boot door for this machine"))
       out "\(dir)/love-\(arch).elf"
       ; the stream evals in its own layer, so the inputs cross on the verb table,
       ; the one tablet every layer reaches, under a key pulled back off after
       box (pins {} 'pie pie 'out out 'arch arch 'kobs (kern-objs out exe))
       vt (cite 'verbs 'tab)
       _ (pin vt 'kern-in box)
       cat ("(borrow 'holo)"
            + kern-pick "src/apps/kore/text.l"
            + kern-pick "src/apps/kore/u.l"
            + "(borrow 'kore)"
            + kern-pick "src/apps/kore/asbook.l"
            + kern-pick "src/inle/mkboot.l"
            + kern-pick "src/tools/transpose.l"
            + "(: kb (peep (cite 'verbs 'tab) 'kern-in 0)"
            + "   bb (string (cask (lay-boot-bytes (peep kb 'arch 0))))"
            + "   (transpose (peep kb 'pie 0) bb (peep kb 'out 0) (peep kb 'arch 0) (peep kb 'kobs 0)))")
       (load (tap ((: (g i) (i < #cat ? (peep cat i 0 . g (1 + i)))) 0)),
        pull vt 'kern-in 0,
        puts ";; wrote \(out) (\(arch))\n",
        0))

   ; -- nest: this binary laid as the user's love in the nest's bin/, lush linked to it --
   (nest-read p) (uread p @ [1 s] (s + "") ())
   ; the one tool linked to love by its own name, the argv[0] door: lush, autonomous by
   ; default, runs every other verb by name (`lush -c 'mooncc ..'`), PATH or no PATH
   nest-tools ["lush"]
   ; ~/.local/bin is already on PATH where the nest's bin/ is not; a name there that is not
   ; ours already is left alone
   (nest-compat home bin nm)
    (: d "\(home)/.local/bin" p "\(d)/\(nm)" to "\(bin)/\(nm)"
       (!(two? (stat d)) || string? (readlink p) || two? (stat p) ? 0 (symlink to p)))
   ; lays new as dst unless it is there already: 'laid or 'same
   (nest-lay bin dst new)
    (? (nest-read dst = new) 'same
       (: tmp "\(bin)/.love.new"
          q (open tmp "w")
          _ (hot? q ? (say q new, close q) (src-die "nest: cannot write \(tmp)"))
          _ (chmod tmp 493)
          ; the copy runs before it takes the name: a binary cut short, or one a
          ; gate left half-built, never becomes the love on PATH
          ok (hark [tmp "-e" "1 + 1"])
          _ (<ok = 0 && >ok = "2\n" ? 0
               (unlink tmp, src-die "nest: the copy does not run; nothing replaced"))
          (!(rename tmp dst) ? 'laid (unlink tmp, src-die "nest: cannot rename over \(dst)"))))
   nest-usage "usage: love nest
install this binary as bin/love in the nest (LOVE_NEST, else XDG_DATA_HOME/love,
else ~/.love), with lush beside it
"
   (nest-main as)
    (: _ (two? as ?
            (? (src-help? <as) (puts nest-usage, quit 0)
               (src-vers? <as) (src-vers "nest")
               (say err "love nest: unknown option \(<as)\n", say err nest-usage, quit 2))
            0)
       _ (cite 'path 'nonest? 0 ? (src-die "nest: no nest (LOVE_NEST is empty)") 0)
       home (getenv "HOME")
       _ (string? home && #home ? 0 (src-die "nest: no HOME"))
       me (selfpath 0)
       _ (string? me ? 0 (src-die "nest: cannot find this binary"))
       new (nest-read me)
       _ (string? new ? 0 (src-die "nest: cannot read \(me)"))
       nd (cite 'path 'nest 0) bin (nd + "/bin")
       ; XDG_DATA_HOME may not be there yet: its parents first
       _ (each (cite 'path 'pprefixes nd + [nd bin]) (d \ mkdir d 493))
       shown ("\(bin)/love" @ p (starts? p "\(home)/" ? "~\(snip p #home #p)" p))
       r (nest-lay bin "\(bin)/love" new)
       _ (each nest-tools (nm \ "\(bin)/\(nm)" @ p (readlink p = "love" ? 0 (unlink p, symlink "love" p))))
       _ (each ("love" . nest-tools) (nest-compat home bin))
       (puts (r = 'same ? "love nest: \(shown) is already this build (\(love-build 0))\n"
                          "love nest: installed \(shown) (\(love-build 0))\n"),
        0))

   ; a binding, not a body: the letrec stays body-less, so every name above is the
   ; module's -- (cite 'source 'src-arm) for serve and doom -- and the pins still run at load
   _ (pins (cite 'verbs 'tab)
      'source source-main
      'src    source-main
      'seed   seed-main
      'nest   nest-main))

) ; module 'source
