; the fs nifs: an effect op answers () ok, an errno nom, or 'badarg; a value op the value, (), or a nom.
; hosted only: inle's ramfs keeps no such metadata
(!hosted ? 0
(: d ("out/.fs-nif-smoke." + show (getpid 0))        ; per process: shards run at once
   a (d + "/a") b (d + "/b") l (d + "/l")
   (mkdir d 493,                                    ; EEXIST from a prior run is fine
    unlink a, unlink b, unlink l,
    (open a "w" @ p (say p "five!", close p)),

    ; rename: old gone, new the same size
    (test
      !(rename a b)
      ((stat a) = 'enoent) (5 = <(stat b))
      ('enoent = (rename a (d + "/x")))
      ('badarg = (rename 7 b))),         ; misuse: a non-string path

    ; symlink: the target resolves from the link's dir, readlink answers it verbatim, stat follows
    (test
      !(symlink "b" l)
      (readlink l = "b")
      (5 = <(stat l)) (32768 = (& 61440 <>>(stat l)))
      ((readlink b) = 'einval) ((readlink (d + "/nope")) = 'enoent)),

    ; chmod: 0600 = 384; utime: milliseconds, a non-charm is "now"
    (test
      !(chmod b 384)
      (384 = (<>>(stat b) - 32768))
      !(utime b 1600000000000)
      (1600000000000 = <>(stat b))
      !(utime b -1500)                       ; a fraction before 1970
      (-1500 = <>(stat b))
      !(utime b ())
      (1600000000000 < <>(stat b))           ; "now" is later than the pinned past
      ('enoent = (chmod (d + "/nope") 384))
      ('badarg = (chmod b "rw"))),           ; misuse: a non-charm mode

    ; chown -1 -1 leaves both ids alone
    (test
      !(chown b -1 -1)
      ('badarg = (chown b "x" 0))),

    ; umask answers the previous mask
    (umask 18 @ m0
     (test (charm? m0) (18 = umask m0) (m0 = umask m0))),

    ; setids refuses a bad id before any call, and a user's own drop is refused at setgroups
    (test ('badarg = (setids -1 0 ())) ('badarg = (setids 0 "x" ())) ('badarg = (setids 0 0 '(x)))
          (getuid 0 = 0 || 'eperm = setids (getuid 0) (getgid 0) ())),

    ; rmdir: full is a live errno, empty goes
    ((d + "/sub") @ e
     (mkdir e 493,
      (test
        ('enotempty = (rmdir d))                   ; d holds b and l still
        !(rmdir e)
        ((stat e) = 'enoent)
        ('enoent = (rmdir e))
        ('badarg = (rmdir 7))))),

    ; hardlink: the survivor keeps the file when the first unlinks
    ((d + "/h") @ h
     (unlink h,
      (test
        !(hardlink b h)
        (5 = <(stat h))
        ('eexist = (hardlink b h))
        (unlink b, (5 = <(stat h)))
        !(unlink h)))),

    ; copyfile: an empty source answers a falsy 0
    (: c (d + "/c") z (d + "/z")
       ((open c "w" @ p (say p "five!", close p)),
        (open z "w" @ p (close p)),
        (test
          (5 = copyfile c (d + "/c2"))
          (5 = <(stat (d + "/c2")))
          (0 = copyfile z (d + "/z2"))            ; 0 is the count
          ('enoent = (copyfile (d + "/nope") (d + "/c3")))
          ('badarg = (copyfile 7 c))
          !(unlink c) !(unlink z)
          !(unlink (d + "/c2")) !(unlink (d + "/z2"))))),

    ; selfpath: absolute, a regular file
    (selfpath 0 @ s
     (test
       (string? s)
       (47 = peep s 0 0)
       (32768 = (& 61440 <>>(stat s)))         ; s_ifreg: a file, not the /proc link
       (0 < <(stat s)))),

    ; the os lane is compiled in, not its stub ('enosys)
    (mount "" "/" "no-such-fs" @ e
     (test (nom? e) !(e = 'enosys))),
    (mountd "" "/" "no-such-fs" 0 "x=1" @ e
     (test (nom? e) !(e = 'enosys))),
    (test ((umountf 7 2) = 'badarg) ((umountf "/" 'x) = 'badarg)),
    (umountf (d + "/not-a-mount") 2 @ e
     (test (nom? e) !(e = 'enosys))),

    ; insmod: a file not there is refused before the kernel is asked; a seat without it, enosys
    (cite 'linux 'insmod @ f
     (lit? f ? (test (elem (f (d + "/none.ko") "") '(enoent enosys))) 0)),

    ; reboot refuses what is neither a how nor a text, before any syscall; no law sends one
    (test ((reboot 'x) = 'badarg) ((reboot 3) = 'badarg)),

    ; fchdir: back to a directory held open, even one removed meanwhile; a file is no directory
    (: here (cwd 0) e (here + "/" + d + "/e")       ; whole: the rmdir runs from /
       _ (mkdir e 493) _ (chdir e)
       fd (openfd "." 0)
       _ (chdir "/") _ (rmdir e)
       r (fchdir fd) _ (close fd)
       gone (cwd 0)
       _ (chdir here)
       f (here + "/" + d + "/f")
       _ (open f "w" @ p (close p))
       bf (openfd f 0)
       nd (fchdir bf) _ (close bf) _ (unlink f)
       (test (charm? fd) !r (nom? gone) (here = cwd 0)
             ('enotdir = nd) ('badarg = (fchdir "x")) ('badarg = (fchdir -1)))),

    ; ioctl by a string: the call fills a copy of its bytes, the string handed in left as it was.
    ; FIONREAD (21531) on a file: the bytes left to read, written past an empty string's end
    ; unseen; TCGETS (21505) is no file's; FS_IOC_GETFLAGS (0x80086601) says 8 bytes, s holds 4
    (: f (d + "/io") _ (open f "w" @ p (say p "five!", close p))
       fd (openfd f 0) s (string [9 9 9 9])
       r (ioctl fd 21531 s) n (ioctl fd 21531 0) e (ioctl fd 21531 "") t (ioctl fd 21505 (string ^60))
       k (ioctl fd 0x80086601 s)
       _ (close fd) _ (unlink f)
       (test (r = string [5 0 0 0]) (s = string [9 9 9 9]) (5 = n) ("" = e) ('enotty = t)
             ('badarg = k) ('badarg = (ioctl -1 21531 "abcd")) ('badarg = (ioctl "x" 21531 "abcd")))),

    ; a NUL in a path is misuse: the kernel would stop at it
    ((d + string 0 + "x") @ z
     (test ('badarg = (open z "r")) ('badarg = (stat z)) ('badarg = (lstat z))
           ('badarg = (openfd z 0)) ('badarg = (readdir z)) ('badarg = (unlink z))
           ('badarg = (chdir z)) ('badarg = (mkdir z 493)) ('badarg = (copyfile z (d + "/c4")))
           ('badarg = (setenv ("LOVE_FS" + string 0 + "X") "v"))
           ('badarg = (setenv "LOVE_FS" ("v" + string 0)))
           ('badarg = (spawn ["true" ("a" + string 0)]))
           (two? (stat d)))),

    unlink l, unlink b, rmdir d,
    test_fin ())))
