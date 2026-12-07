; hearts' build: kbuild's goals made by hearts (kbuild.l) in this directory, the output dir,
; from the kernel tree $HEARTS_SRC. each command runs through lush with kore's verbs ahead of
; PATH (sh, sed, cat, ..), so only the borrowed compiler and linker reach the host, and $(shell)
; is answered there too. `--sub ARGS` is the make a recipe's own
; script execs (link-vmlinux.sh's ${MAKE}), started from the environment.
;
; $HEARTS_GOALS  the goals, each made from a fresh read of the Makefile (default
;                "defconfig syncconfig Image": syncconfig is the included auto.conf that
;                make would remake and restart for)
; $HEARTS_ARCH   the kernel's ARCH (default arm64). x86 runs objtool, which hearts builds as
;                kbuild does, by its own Makefile under cook; its libelf comes from the unpacked
;                elfutils tree $HEARTS_ELFUTILS (libelf.l), and the host programs see the kernel's
;                uapi headers, the `headers` goal's, after moonlibc's own (a host's linux-api-headers)
; $HEARTS_JOBS   commands in flight at once (default 1); a filechk and a sub-make's script run
;                here, in order
; $HEARTS_PRIOR  1: an earlier build's .cmd files stand as the prior state (hk-make's " prior");
;                each target made writes its own, so a build is the next one's prior
; $KBUILD_BUILD_USER/HOST/VERSION/TIMESTAMP  the build's identity, handed in as the command
;                line's, so no clock or host name reaches the image
; $HEARTS_HOSTCC the compiler the host programs build with (kconfig's conf, fixdep, dtc, ..),
;                as `make HOSTCC=` names it; unset, mooncc through .hearts/bin/hk-hostcc, which
;                lays certs/extract-cert as ours (xcert.l) rather than link openssl's; their popen
;                and system run the commands' shell, through moonlibc's $LOVE_SH
; $HEARTS_LEX, $HEARTS_YACC  the flex and bison the build runs (`make LEX= YACC=`); unset, love's
;                lex and yacc, whose C back ends write what flex and bison would
; $HEARTS_PKG_CONFIG  the pkg-config the host programs ask (`make HOSTPKG_CONFIG=`): objtool's libelf
; $HEARTS_KGZIP  the gzip the build runs (`make KGZIP=`): the reference is given the same one
; $HEARTS_CC, $HEARTS_LD, $HEARTS_AR  the kernel's compiler, linker and archiver (`make CC= LD= AR=`);
;                unset, mooncc through .hearts/bin/hk-cc (kcc.l: a line mooncc refuses fails by name),
;                love's ld, the arm32 compat vdso's too, and love's ar
; $HEARTS_KCC_CLANG  1: a line mooncc refuses or never takes is clang's, each file it lays named in
;                .hearts/kcc.log (a gate that compares against clang); unset, clang is never run
; $HEARTS_SH     a shell to run the commands with instead of lush (/bin/sh, for a differential)
; $HEARTS_CONFIG a config fragment laid over defconfig as merge_config.sh lays one: appended to
;                .config, then olddefconfig made (pi.config, the pi boards')
; $HEARTS_FW     the fragment's CONFIG_EXTRA_FIRMWARE_DIR, appended after it: the firmware it builds in
; $HEARTS_ROOT   a .cpio the fragment's CONFIG_INITRAMFS_SOURCE names, appended after it: the root the
;                Image carries and unpacks (zimage.l root lays the zero 2 w's)
(: argv cmdline
   memo {}
   jobs {}
   pids {}
   cnt {}
   made {}
   (lastsl p) ((: (g i) (i < 0 ? -1 (p i = 47 ? i (g (i - 1))))) (#p - 1))
   (dir p) (lastsl p @ k (k <= 0 ? "." (snip p 0 k)))
   _ (borrow-of (dir (argv 1) + "/kbuild.l"))
   _ (borrow 'hearts-kbuild)
   _ (borrow 'posix)
   K (getenv "HEARTS_SRC" || "")
   here (cwd 0)
   hd (here + "/.hearts")
   njobs (getenv "HEARTS_JOBS" @ j (string? j ? (read j) 1))
   (chomp s) ((: (g i) (0 < i && s (i - 1) = 10 ? (g (i - 1)) (snip s 0 i))) #s)
   ; the wrappers' interpreter line: lush, as the commands run (a #!/bin/sh would be the host's)
   bang ("#!" + selfpath 0 + " lush\n")
   (shc cmd) (getenv "HEARTS_SH" @ h (string? h ? [h "-c" cmd] [(selfpath 0) "lush" "--auto" "-c" cmd]))
   (sh cmd) (peep memo cmd 0 @ a (string? a ? a
              (: r (hark (shc cmd))
                 a (two? r ? (join " " (lines (chomp >r))) "")
                 (pin memo cmd a, a))))
   (q s) ("'" + join "'\\''" (split "'" s) + "'")
   (ident? n) (0 < #n && all (c \ c = 95 || 65 <= c <= 90 || 97 <= c <= 122 || 48 <= c <= 57) (map n ^#n)
               && !(48 <= n 0 <= 57))
   ; a target's .cmd: dir/.name.cmd
   (cmdf tg) (: p (hk-path tg) k (lastsl p) ((k >= 0 ? (snip p 0 (k + 1)) "") + "." + snip p (k + 1) #p + ".cmd"))
   ; the prior build's saved command for a target: its .cmd, read as make reads it
   (prior tg) (: l (uread (cmdf tg) @ [1 s] <(lines s) "")
                 i (findsub l " := ")
                 (0 <= i ? ((cite 'cook 'cook-expand) (snip l (i + 4) #l) (pins {} "pound" "#")) ()))
   ; a made target's saved command, laid as kbuild's .cmd so a later HEARTS_PRIOR build reads it
   (savecmd tg text) (uwrite (cmdf tg) ("savedcmd_" + hk-path tg + " := "
                                        + join "$(pound)" (split "#" (join "$$" (split "$" text))) + "\n"))
   (appendf p t) (cite 'posix 'open p "a" @ f (hot? f ? (say f t, cite 'posix 'close f, 1)))
   (bump k) (pin cnt k (peep cnt k 0 + 1), peep cnt k 0)

   ; jobs in flight: target -> pid, pid -> [target output-file]. one lands when glean reaps
   ; it; a failure prints its output and stops the make, as make does once the running finish
   (land pid status)
    (peep pids pid 0 @ j
       (atom? j ? 0
          (: _ (pull pids pid 0, pin cnt 'live (peep cnt 'live 0 - 1))
             _ (peep jobs (j 0) 0 = pid ? (pull jobs (j 0) 0) 0)
             out (uread (j 1) @ [1 s] s "")
             _ (unlink (j 1))
             (status = 0 ? (string? (j 2) ? (savecmd (j 0) (j 2)) 0, 0)
                (puts ("FAILED " + j 0 + " (" + show status + ")\n" + out),
                 peep made " failed" 0 ? 0 (pin made " failed" (j 0)))))))
   (reap1 _) (glean 0 @ r (? (two? r) (land <r >r) (atom? r) (rest 2) 0))
   (waitfor tg) (peep jobs tg 0 ? (reap1 0, waitfor tg) 0)
   (slot _) (peep cnt 'live 0 >= njobs ? (reap1 0, slot 0) 0)
   (drain _) (0 < peep cnt 'live 0 ? (reap1 0, drain 0) 0)

   ; one command, under kbuild's set -e: its exports, a PATH where hk-make is this script, its
   ; target's directory first. a filechk ('out) writes through a tmp file and leaves an equal
   ; target alone ('same); a target's own lines run in order, so its earlier job lands first
   (run tg kind saved text env)
    (: ex (join "" (map (e \ "export " + e 0 + "=" + q (e 1) + "\n") (filter (e \ ident? (e 0)) env)))
       pre (ex + "set -e\nexport PATH=" + q (hd + "/bin") + ":\"$PATH\"\nexport MAKE=hk-make\n"
            + "mkdir -p " + q (dir tg) + " && ")
       _ (waitfor tg)
       _ (appendf (hd + "/commands") (tg + "\t" + show kind + "\t" + text + "\n"))
       (keep _) (saved ? (savecmd tg text) 0)
       (kind = 'out || njobs < 2
        ? (: line (pre + (kind = 'out
                           ? ("{ " + text + "\n} > " + q (tg + ".tmp") + " && if cmp -s " + q (tg + ".tmp") + " " + q tg
                              + "; then rm -f " + q (tg + ".tmp") + "; exit 3; else mv -f " + q (tg + ".tmp") + " " + q tg + "; fi")
                           text))
             r (hark (shc (line + " 2>&1")))
             (? (two? r && 0 = <r) (keep 0, 0)
                (kind = 'out && two? r && 3 = <r) (keep 0, 'same)
                (puts ("FAILED " + tg + " (" + show (two? r ? <r r) + ")\n" + text + "\n" + (two? r ? >r "") + "\n"), 1)))
          (: _ (slot 0)
             f (hd + "/job." + show (bump 'n))
             pid (spawn (shc ("{ " + pre + text + "\n} > " + q f + " 2>&1")))
             (pin pids pid [tg f (saved ? text ())], pin jobs tg pid, bump 'live, 0))))
   ; objtool's libelf, built once into .hearts/libelf with its pkg-config
   (objlib _)
    (: eu (getenv "HEARTS_ELFUTILS") out (hd + "/libelf")
       (? !(string? eu) (puts "hearts: x86 runs objtool, which wants libelf: name an unpacked elfutils tree in HEARTS_ELFUTILS\n", quit 1)
          (two? (stat (out + "/libelf.a"))) 0
          (hark [(selfpath 0) (dir (argv 1) + "/libelf.l") eu out] @ r
             (puts >r, <r = 0 || quit 1))))
   ; mooncc finds its headers and runtime at <its binary>/../lib/love/moon: a seat under .hearts,
   ; a copy of this love beside the tree's own src/apps/moon (build.l sits in src/apps/hearts)
   (seat _)
    (: sd (hd + "/seat") apps (dir (dir (argv 1)))
       moon ((apps 0 = 47 ? apps (here + "/" + apps)) + "/moon")
       (hark ["mkdir" "-p" (sd + "/bin") (sd + "/lib/love")],
        hark ["cp" "-f" (selfpath 0) (sd + "/bin/love")],
        hark ["ln" "-sfn" moon (sd + "/lib/love/moon")],
        uwrite (hd + "/bin/hk-hostcc")
               (bang + "# the host compiler: mooncc; extract-cert, which links openssl, is laid as ours instead\n"
                + "case \" $* \" in\n  *\" -o certs/extract-cert \"*) exec cp -f " + q (hd + "/bin/xcert") + " certs/extract-cert;;\n"
                + "esac\nexec " + q (sd + "/bin/love") + " mooncc \"$@\"\n"),
        uwrite (hd + "/bin/xcert") (bang + "exec " + q (sd + "/bin/love") + " " + q (dir (argv 1) + "/xcert.l") + " \"$@\"\n"),
        uwrite (hd + "/bin/hk-cc")
               (bang + "# the kernel's compiler: mooncc (kcc.l), clang only under HEARTS_KCC_CLANG; a unit takes love's\n"
                + "# own budget, not the driver's: one header-heavy unit's live set passes 800 MB\n"
                + "unset LOVE_BUDGET_MB\nexport HEARTS_KCC_LOG=" + q (hd + "/kcc.log") + " HEARTS_KCC_REFUSED=" + q (hd + "/kcc.refused")
                + "\nexport HEARTS_CLANG_VERSION=" + q (getenv "HEARTS_KCC_CLANG" = "1" ? (hark ["clang" "-dumpversion"] @ r (two? r && <r = 0 ? (chomp >r) "")) "") + "\nexec " + q (sd + "/bin/love") + " " + q (dir (argv 1) + "/kcc.l") + " \"$@\"\n"),
        hark ["chmod" "+x" (hd + "/bin/hk-cc")],
        hark ["chmod" "+x" (hd + "/bin/xcert")],
        hark ["chmod" "+x" (hd + "/bin/hk-hostcc")],
        ; perl: the one script the build runs is ported (oidreg.l, pinned by hash); any other refuses
        uwrite (hd + "/bin/perl")
               (bang + "# the build's perl: the ported script, nothing else\ncase \"$1\" in\n"
                + "  */build_OID_registry) exec " + q (sd + "/bin/love") + " " + q (dir (argv 1) + "/oidreg.l") + " \"$@\";;\n"
                + "esac\necho \"hearts: no perl here for $1\" >&2\nexit 1\n"),
        hark ["chmod" "+x" (hd + "/bin/perl")]))
   ; arm64's sha-256 and sha-512 are lib/crypto's generic c: their arch routines are perl
   ; (sha2-armv8.pl), which nothing here runs. the source's two defaults go, before any config
   (genericsha 0)
    (: f (K + "/lib/crypto/Kconfig")
       ls (uread f @ [1 s] (lines s) (puts ("hearts: cannot read " + f + "\n"), quit 1))
       (arch? c) (c = "config CRYPTO_LIB_SHA256_ARCH" || c = "config CRYPTO_LIB_SHA512_ARCH")
       (go l c) (atom? l ? () (<l @ x (: c2 (x @ ("config " + _) x c)
                                         (arch? c2 && x = "\tdefault y if ARM64" ? (go >l c2) (x . go >l c2)))))
       ks (go ls "")
       (#ks = #ls ? 0 (uwrite f (join "\n" ks + "\n"))))
   (after l) (atom? l ? () (<l = "--sub" ? >l (after >l)))
   sub (after argv)
   _ (pins made " prior" (getenv "HEARTS_PRIOR" = "1" ? prior ()) " wait" waitfor)
   (two? sub
    ? (: f (hk-envmake K sub sh run (made " prior")) (drain 0, quit (string? f ? 1 0)))
      (: t0 (clock 0)
         _ (hark ["mkdir" "-p" (hd + "/bin")])
         _ (uwrite (hd + "/kcc.refused") "")
         _ (uwrite (hd + "/bin/hk-make") (bang + "HEARTS_JOBS=1 exec " + q (argv 0) + " " + q (argv 1) + " --sub \"$@\"\n"))
         _ (hark ["chmod" "+x" (hd + "/bin/hk-make")])
         _ (seat 0)
         arch (getenv "HEARTS_ARCH" || "arm64")
         x86 (elem arch '("x86_64" "x86" "i386"))
         _ (x86 ? (objlib 0) (genericsha 0))
         id (filter (n \ string? (getenv n)) ["KBUILD_BUILD_USER" "KBUILD_BUILD_HOST" "KBUILD_BUILD_VERSION" "KBUILD_BUILD_TIMESTAMP"])
         ; no rust or pahole, and no libc to link a user program against, whatever the host has: their
         ; versions and CC_CAN_LINK land in .config, and so the image
         _ (hark ["mkdir" "-p" (hd + "/no-sysroot")])
         cl0 (foldl (a \ n \ pin a n (getenv n))
                    (pins {} "ARCH" arch "LLVM" "1" "RUSTC" "false" "HOSTRUSTC" "false" "BINDGEN" "false" "PAHOLE" "false"
                             "USERCFLAGS" ("--sysroot=" + hd + "/no-sysroot")) id)
         ; the host programs' popen and system (conf's $(shell)) run moonlibc's $LOVE_SH, the shell the commands run
         cl1 (pins cl0 "HOSTCC" (getenv "HEARTS_HOSTCC" @ h (string? h ? h (hd + "/bin/hk-hostcc")))
                       "LOVE_SH" (getenv "HEARTS_SH" @ h (string? h ? h (selfpath 0 + " lush --auto")))
                       "LEX" (selfpath 0 + " lex") "YACC" (selfpath 0 + " yacc")
                       "CC" (hd + "/bin/hk-cc") "LD" (selfpath 0 + " ld") "AR" (selfpath 0 + " ar")
                       "OBJCOPY" (selfpath 0 + " objcopy") "STRIP" (selfpath 0 + " strip") "NM" (selfpath 0 + " nm")
                       "OBJDUMP" (selfpath 0 + " objdump") "READELF" (selfpath 0 + " readelf")
                       ; the compat vdso's, elf32 arm
                       "LD_COMPAT" (selfpath 0 + " ld")
                       ; x86's objtool: tools/build links and archives with HOSTLD and HOSTAR
                       @ c (x86 ? (pins c "HOSTCFLAGS" ("-idirafter " + here + "/usr/include")
                                        "HOSTPKG_CONFIG" (hd + "/libelf/pkg-config")
                                        "HOSTLD" (selfpath 0 + " ld") "HOSTAR" (selfpath 0 + " ar")) c))
         cl (foldl (a \ kv \ (getenv (kv 0) @ v (string? v ? (pin a (kv 1) v) a))) cl1
                   [["HEARTS_LEX" "LEX"] ["HEARTS_YACC" "YACC"] ["HEARTS_KGZIP" "KGZIP"]
                    ["HEARTS_CC" "CC"] ["HEARTS_LD" "LD"] ["HEARTS_LD" "LD_COMPAT"] ["HEARTS_AR" "AR"] ["HEARTS_PKG_CONFIG" "HOSTPKG_CONFIG"]
                    ["HEARTS_OBJCOPY" "OBJCOPY"] ["HEARTS_STRIP" "STRIP"] ["HEARTS_NM" "NM"]
                    ["HEARTS_OBJDUMP" "OBJDUMP"] ["HEARTS_READELF" "READELF"]])
         goals (words (getenv "HEARTS_GOALS" || (x86 ? "defconfig syncconfig headers bzImage" "defconfig syncconfig Image")))
         frag (getenv "HEARTS_CONFIG")
         fw (getenv "HEARTS_FW")
         rt (getenv "HEARTS_ROOT")
         (lay 0) (uread frag @ [1 s]
                   (appendf (here + "/.config") (s + (string? fw ? "CONFIG_EXTRA_FIRMWARE_DIR=\"\(fw)\"\n" "")
                                                  + (string? rt ? "CONFIG_INITRAMFS_SOURCE=\"\(rt)\"\n" "")))
                   (puts "hearts: cannot read HEARTS_CONFIG \(frag)\n", quit 1))
         ; what kcc would not take, when a build fails: the count and the first line
         (refused _) (uread (hd + "/kcc.refused") @ [1 s]
                       (filter (l \ 0 < #l) (lines s) @ l
                         (two? l ? "hearts: \(#l) compiler lines were not mooncc's and clang was not asked (HEARTS_KCC_CLANG=1), the first:\n  \(<l)\n" ""))
                       "")
         (one g) (peep made " failed" 0 ? 0
                   (: top (hk-topgoal K here cl sh g)
                      (hk-make K top g made {} run, drain 0, puts ("made " + g + " in " + show (clock 0 - t0) + " ms\n"),
                       (g = "defconfig" && string? frag) ? (lay 0, one "olddefconfig") 0)))
         (each goals one,
          peep made " failed" 0 @ f (string? f ? (puts ("FAILED at " + f + "\n" + refused 0), quit 1) 0)))))
