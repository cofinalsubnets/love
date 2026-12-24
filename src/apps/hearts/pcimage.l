; src/apps/hearts/pcimage.l -- hearts on a pc's own disk, beside what it already boots: a FAT
; part labelled HEARTS that the pc's loader chainloads (EFI/BOOT/BOOTX64.EFI, love's boot menu,
; src/inle/uefi), the bzImage it starts with the root built in (CONFIG_INITRAMFS_SOURCE), and
; the mutable dirs overlaid from a btrfs when there is one (rw-l)
;   love .. pcimage.l root OUT LOVE [STAMP [SITE [MODS]]]   writes OUT/root.cpio, the kernel's input
;   love .. pcimage.l fat OUT KERNEL EFI KELF SECTORS [AT [STAMP [INITRD]]]   writes OUT/fat.img
;   love .. pcimage.l dir OUT KERNEL EFI KELF [INITRD]      writes the same files into OUT, a
;     directory to lay on a FAT already there (/hearts on an ESP), the loader as hearts.efi
; (load with -l src/apps/tar.l -l src/apps/cpio.l -l src/apps/sqfs.l)
;   LOVE is a baked x64 love, KERNEL the bzImage, EFI love's BOOTX64.EFI, KELF the love.elf it
;   starts, SECTORS the FAT's size and AT its part's first sector (the boot sector's hidden
;   sectors, 0 by default), STAMP the one time every file carries (seconds, default 0): the same
;   inputs give the same bytes on any host. INITRD a cpio the menu hands a kernel that carries
;   no root of its own. SITE a directory laid into /etc, this pc's own: hostname and
;   ssh/authorized_keys, or - for none. MODS a directory of .ko files: /lib/modules, loaded at boot
;   by the devices present (mods-l)
; a root: love as /bin/love and /bin/sh, helm's script as init (/bin/helm), a shell on tty1,
; dhcp on the first wire (src/apps/wifi's -w), sshd, their state in /root and /var
(borrow '(bytes posix fat tar cpio sqfs hashes))
(: ; its words are the ones after its own name, whatever loaded ahead of it
   (after l) (atom? l ? () (<l @ (_ + "pcimage.l") >l (after >l)))
   as (after cmdline)
   (gone s) (say err ("hearts-pcimage: " + s + "\n"), quit 1)
   (rd f) (uread f @ r (two? r ? <>r (gone ("cannot read " + f))))
   (le v n) (wrle v n)

   ; --- FAT, laid in memory ----------------------------------------------------
   ; the label in both boot sectors and as the root's first entry, where a loader looks for
   ; it by name; the hidden sectors its part's start
   (fatimg at lab nsec files)
    (: im (cask (nsec * 512))
       dev [(lba \ k \ (cask (k * 512) @ b (pour b 0 im (lba * 512) (k * 512), string b)))
            (lba \ s \ (pour im (lba * 512) s 0 #s, #s // 512)) nsec (stamp * 1000)]
       _ (fat-mkfs dev || gone "fat-mkfs refused")
       f (fat-mount dev)
       nm (snip (lab + "           ") 0 11)
       _ (each [0 6] (k \ (pour im (k * 512 + 28) (le at 4) 0 4, pour im (k * 512 + 71) nm 0 11)))
       _ ((dev 1) (f 7) (nm + string [8] + zbytes 500))
       (dirs path) (: ws (split "/" path)
                     (go acc l) (two? >l ? (fat-mkdir f (acc + <l), go (acc + <l + "/") >l) 0)
                     (go "" ws))
       _ (each files (x \ x @ [path b] (dirs path, fat-write f path b || gone ("fat-write " + path))))
       (string im))

   ; --- a root -------------------------------------------------------------------
   helm-conf """
     (worker app (exec "/bin/love" "/app/run.l") (restart temporary))
     (oneshot rw (exec "/bin/love" "/app/rw.l"))
     (oneshot mods (exec "/bin/love" "/app/mods.l"))
     ; each service under a sup of its own, temporary: one that keeps failing gives up alone
     ; the console's own session, so a ^C there reaches what runs there; -w keeps one shell:
     ; helm starts a group leader, so setsid forks, and a parent gone is a restart
     (sup shell (restart temporary)
       (worker console
         (exec "/bin/love" "sh" "-c" "exec /bin/love setsid -cw /bin/love sh < /dev/tty1 > /dev/tty1 2>&1")
         (env "HOME" "/root")))
     (oneshot host (exec "/bin/love" "/app/host.l"))
     (sup network (restart temporary)
       (worker net
         (exec "/bin/love" "-l" "/app/wifi/netlink.l" "-l" "/app/wifi/dhcp.l" "/app/wifi/wifi.l" "-w" "*")
         (log "/var/log/net.log")))
     (sup remote (restart temporary)
       (worker sshd
         (exec "/bin/love" "sshd" "-o" "AuthorizedKeysFile=/etc/ssh/authorized_keys")
         (env "HOME" "/root") (log "/var/log/sshd.log")))
     (oneshot boot (exec "/bin/love" "/app/boot.l"))
     """
   ; a part by its gpt name, its device's name in /dev once the kernel has seen it. a oneshot
   ; has 3 s of helm's patience before what comes after it starts: 2.5 s of looking
   part-l """
     (borrow 'posix)
     (: (part n k) (: bs (filter (b \ uread ("/sys/class/block/" + b + "/uevent") @ [1 s] (has? s ("PARTNAME=" + n + "\n")) 0)
                                 (sort (readdir "/sys/class/block")))
                      (? (two? bs) ("/dev/" + <bs) (k > 0) (rest 500, part n (k - 1)) ()))
     """
   ; the mutable dirs, each an overlay on the image's own: the uppers on a btrfs at /rw, then
   ; detached, named
   ; by hearts.rw=PART[,OPTS] (a gpt name or a /dev path, then btrfs's options: subvol=hearts)
   ; or else a part named hearts-rw; with neither, or a refusal, a tmpfs, gone at each boot
   rw-l (part-l + """
        (tell s) (say err ("rw: " + s + "\n"))
        (tmp s) (tell (s + ", a tmpfs instead"), mount "tmpfs" "/rw" "tmpfs")
        spec (uread "/proc/cmdline" @ [1 s] (foldl (a \ w \ w @ ("hearts.rw=" + v) v a) () (words s)) ())
        sp (spec = () ? () (split "," spec))
        (path n k) (? (two? (stat n)) n (k > 0) (rest 500, path n (k - 1)) ())
        d (? (atom? sp) (part "hearts-rw" 0) ((<sp) 0 = 47) (path <sp 10) (part <sp 10))
        _ (? (d = ()) (tmp (atom? sp ? "no part named hearts-rw" ("no " + <sp)))
             (mountd d "/rw" "btrfs" 0 (join "," >sp) @ r
                (nom? r ? (tmp ("btrfs on " + d + " refused (" + show r + ")")) (tell (d + " on /rw")))))
        (lay n) (: u ("/rw/" + n) _ (umkdirs (u + "/upper") 493, umkdirs (u + "/work") 493)
                   (mountd "overlay" ("/" + n) "overlay" 0 ("lowerdir=/" + n + ",upperdir=" + u + "/upper,workdir=" + u + "/work")
                    @ r (nom? r ? (tell ("overlay on /" + n + " refused (" + show r + ")")) 0)))
        _ (each ["etc" "root" "var" "home"] lay)
        ; the overlays hold the uppers' fs themselves: /rw leaves the tree, so nothing writes
        ; under an overlay's back
        _ (umountf "/rw" 2 @ r (nom? r ? (tell ("/rw stays (" + show r + ")")) 0))
        (umkdirs "/root/.ssh" 448, umkdirs "/var/log" 493, 0))
     """)
   ; the modules a device here asks for, ahead of the console so a gpu's driver takes the screen
   ; before the shell draws there: each /lib/modules/*.ko whose .modinfo alias globs a device's
   ; modalias, what it depends on first, each once
   mods-l """
     (borrow '(bytes posix linux))
     (: md "/lib/modules"
        (tell s) (say err ("mods: " + s + "\n"))
        (rd f) (uread f @ [1 s] s "")
        ; .modinfo's key=value texts, off an ELF64's section table
        (info b)
         (? (#b < 64) ()
            (: so (rdle b 40 8) se (rdle b 58 2) sn (rdle b 60 2)
               (sh i k n) (rdle b (so + i * se + k) n)
               st (sh (rdle b 62 2) 24 8)
               (nm i) (: p (st + sh i 0 4) (z j) (b j = 0 ? j (z (j + 1))) (snip b p (z p)))
               ms (filter (i \ nm i = ".modinfo") ^sn)
               (atom? ms ? () (: o (sh <ms 24 8) (split (string [0]) (snip b o (o + sh <ms 32 8)))))))
        (vals kv k) (: p (k + "=") (map (x \ snip x #p #x) (filter (x \ starts? x p) kv)))
        (us s) (string (map (i \ (s i @ 45 95 c c)) ^#s))
        ; (name file depends aliases)
        ms (map (f \ : kv (info (rd (md + "/" + f))) n (vals kv "name")
                    [(us (two? n ? <n (snip f 0 (#f - 3)))) f   ; - and _ are one in a module's name
                     (vals kv "depends" @ [d] (map us (filter (x \ x != "") (split "," d))) ())
                     (vals kv "alias")])
                (filter (f \ f @ (_ + ".ko") 1 0) (readdir md @ (l && two? l) (sort l) ())))
        ; each bus's devices' modaliases
        (kids d) (readdir d @ (l && two? l) l ())
        devs (foldl (a \ bus \ : d ("/sys/bus/" + bus + "/devices/")
                      (foldl (a2 \ x \ rd (d + x + "/modalias") @ "" a2 s ((s @ (t + "\n") t s) . a2)) a (kids d)))
                    () (kids "/sys/bus"))
        (want m) (any (p \ any (d \ fnmatch p d) devs) (m 3))
        tab (foldl (t \ m \ pin t <m m) {} ms)
        done {}
        (load n) (? (peep done n 0) 0
                    (: m (tab n) _ (pin done n 1)
                       (atom? m ? (tell ("no module " + n))
                          (each (m 2) load,
                           insmod (md + "/" + m 1) "" @ r
                             (nom? r ? (tell (m 1 + " refused (" + show r + ")")) (tell ("loaded " + n)))))))
        (each (filter want ms) (m \ load <m), 0))
     """
   ; the FAT on /boot, read-write: an update writes there
   boot-l (part-l + """
        d (part "hearts" 5)
        (? (d = ()) (say err "boot: no part named hearts\n", 1)
           (mount d "/boot" "vfat" @ r (nom? r ? (say err ("boot: vfat refused (" + show r + ")\n"), 1) 0))))
     """)
   ; the kernel's name, /etc/hostname's line: dhcp sends it
   host-l """
     (borrow 'posix)
     (uread "/etc/hostname" @ [1 s] (uwrite "/proc/sys/kernel/hostname" (snip s 0 (#s - 1))) 0)
     """
   ; the app: the machine as its firmware names it, on the console
   app-l """
     (borrow 'posix)
     (: (id f) (uread ("/sys/class/dmi/id/" + f) @ [1 s] (s @ (t + "\n") t s) "?")
        (say err ("hearts: " + id "sys_vendor" + " " + id "product_version" + "\n")))
     """
   (dir kids) ['dir 493 kids]
   (fil mode b) ['file mode b]
   (link t) ['link t]
   app-wifi (map (f \ [f (fil 420 (rd ("src/apps/wifi/" + f)))]) ["dhcp.l" "netlink.l" "wifi.l"])
   (root love ver site mods)
    (dir [["app" (dir [["boot.l" (fil 420 boot-l)] ["host.l" (fil 420 host-l)] ["run.l" (fil 420 app-l)]
                       ["mods.l" (fil 420 mods-l)]
                       ["rw.l" (fil 420 rw-l)] ["wifi" (dir app-wifi)]])]
        ["bin" (dir [["helm" (fil 493 helm)] ["love" (fil 493 love)] ["sh" (link "love")]])]
        ["boot" (dir ())] ["dev" (dir [["console" ['chr 384 [5 1]]]])]
        ["etc" (dir (sort (site + [["helm.l" (fil 420 helm-conf)] ["version" (fil 420 (ver + "\n"))]
                                   ["passwd" (fil 420 "root:x:0:0:root:/root:/bin/sh\n")]
                                   ["resolv.conf" (link "/run/resolv.conf")]])))]
        ["home" (dir ())] ["lib" (dir [["modules" (dir (map (m \ m @ [n b] [n (fil 420 b)]) mods))]])] ["proc" (dir ())] ["root" ['dir 448 ()]] ["run" (dir ())] ["rw" (dir ())]
        ["sys" (dir ())] ["tmp" (dir ())] ["usr" (dir [["bin" (dir ())] ["src" (dir ())]])]
        ["var" (dir ())]])
   ; the tree as cpio entries, each directory ahead of what it holds
   (walk pre t acc) (t @ ['dir _ ks] (foldl (a \ k \ k @ [n x] (: p (pre + n) (walk (p + "/") x (ent1 p x . a)))) acc ks)
                         _ acc)
   (ent1 p x) (: e (tar-entry p <x (x @ ['file _ b] b ""))
                 (pins e 'mode (x 1) 'mtime stamp,
                  x @ ['link t] (pins e 'mode 511 'to t) ['chr _ d] (pin e 'rdev d) _ e))
   ; helm is four files catted into one script, run by love as the kernel's init
   helm ("#!/bin/love\n" + join "" (map rd ["src/apps/helm/unit.l" "src/apps/helm/sup.l"
                                            "src/apps/helm/moor.l" "src/apps/helm/helm.l"]))

   ; --- the boot files -----------------------------------------------------------
   ; a panic reboots, and the pc's loader then boots what it boots by default. the screen is
   ; the console; the first serial port, where there is one, hears the kernel too. lush is
   ; inle's shell on the console alone, the inle row pier. love wakes its image by faults it
   ; takes itself, which linux reports for pid 1 as unhandled: not on the screen
   cmd "rdinit=/bin/helm console=ttyS0,115200 console=tty0 panic=10 sysctl.debug.exception-trace=0"
   (bootl initrd) ("(timeout 3)\n(default 0)\n(title \"hearts boot\")\n(shell \"inle\")\n"
                   + "(entry \"hearts linux\" \"/bzImage\" \"" + cmd + "\"" + (initrd ? " \"/root.cpio\"" "") + ")\n"
                   + "(run \"lush\" \"lush\")\n")

   verb (as 0)
   odir (as 1)
   ; root's words: OUT LOVE STAMP SITE; fat's: OUT KERNEL EFI KELF SECTORS AT STAMP INITRD;
   ; dir's: OUT KERNEL EFI KELF INITRD
   (opt i d) (#as > i ? (as i) d)
   stamp (read (opt (verb = "root" ? 3 7) "0"))
   ; the boot files beside their loader, wherever it sits: inle reads them from its own directory
   (boots efi ird kernel) [[efi (rd (as 3))] ["love.elf" (rd (as 4))]
                                ["love.cmd" "-l src/inle/uefi/menu.l\n"] ["boot.l" (bootl ird)] ["bzImage" kernel]]
   (mkroot _)
    (: love (rd (as 2))
       site (#as > 4 && as 4 != "-" ? (sqfs-tree (as 4) @ ['dir _ ks] ks ()) ())
       ; MODS: a directory of .ko files, laid flat in /lib/modules
       mods (#as > 5 ? (: d (as 5) (map (f \ [f (rd (d + "/" + f))]) (filter (f \ f @ (_ + ".ko") 1 0) (sort (readdir d))))) ())
       (uwrite (odir + "/root.cpio") (cpio-pack (rev (walk "" (root love "v1" site mods) ()))),
        say err "hearts-pcimage: root.cpio\n"))
   (mkfat _)
    (: kernel (rd (as 2))
       ird (#as > 8 ? (rd (as 8)) ())
       nsec (read (as 5))
       at (read (opt 6 "0"))
       _ (2 * #kernel + #(ird || "") + 16 * 1048576 < nsec * 512 || gone "the FAT holds no second bzImage")
       fs (boots "EFI/BOOT/BOOTX64.EFI" ird kernel)
       (uwrite (odir + "/fat.img") (fatimg at "HEARTS" nsec (fs + (ird ? [["root.cpio" ird]] ()))),
        say err "hearts-pcimage: fat.img\n"))
   (mkdir_ _)
    (: kernel (rd (as 2))
       ird (#as > 5 ? (rd (as 5)) ())
       fs (boots "hearts.efi" ird kernel + (ird ? [["root.cpio" ird]] ()))
       (each fs (x \ x @ [n b] (uwrite (odir + "/" + n) b)),
        say err "hearts-pcimage: \(#fs) files in \(odir)\n"))
   (? (verb = "root" && 2 < #as) (mkroot 0)
      (verb = "fat" && 5 < #as) (mkfat 0)
      (verb = "dir" && 4 < #as) (mkdir_ 0)
      (gone "usage: pcimage.l root OUT LOVE [STAMP [SITE [MODS]]] | fat OUT KERNEL EFI KELF SECTORS [AT [STAMP [INITRD]]] | dir OUT KERNEL EFI KELF [INITRD]")))
