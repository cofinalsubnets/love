; test/kernel/disk.l -- the disks' raw door, then src/apps/fat.l mounted on one. the gate's scratch
; disk is the one of 70000 sectors, virtio's own or, for a guest of the firmware, among its media:
; nothing else is written. a bus that hides it skips with a word. the raw probe writes sector 16,
; inside FAT32's reserved region: src/tools/ktest.l boots this corpus twice on one image and greps
; the second log for "disk: fat kept", the reset-persistence gate.
(borrow "src/apps/fat.l")
(: (scratch d) (d < 16 ? (disk d = 70000 ? d (scratch (d + 1))))
   sd (scratch 0)
   (sd = () ? (puts "disk: none here, laws skipped", putc 10, ())
      (: dn (disk sd)
         pat ((: (go b i) (i < 512 ? (pin b i (i * 7 % 256), go b (i + 1))
                           (string b)))
              (cask 512) 0)
         _ (test (1 = disk-write sd 16 pat)
                 (pat = disk-read sd 16 1)
                 (1024 = #(disk-read sd 16 2))
                 !(disk-read sd dn 1)                ; past the end: absence
                 !(disk-write sd 3 "abc")            ; not whole sectors: refused
                 !(disk-read sd 0 0)
                 (0 = disk 99)                       ; no such disk
                 !(disk-read 99 0 1)
                 !(disk-read 'x 0 1))
         (fat-disk sd @ dev
            (atom? dev ? ()
             (: f0 (fat-mount dev)
                seen (tablet? f0 ? (fat-read f0 "boot.txt"))
                f (tablet? f0 ? f0 (fat-mkfs dev, fat-mount dev))
                ((two? seen ?
                    (test ("the machine remembers" = <>seen),
                     puts "disk: fat kept across the reset", putc 10)
                    (puts "disk: fat born", putc 10, ())),
                 test (tablet? f),
                 test (1 = fat-write f "boot.txt" "the machine remembers"),
                 test (1 = fat-write f "scratch.txt" "abc")
                        ("abc" = <>(fat-read f "scratch.txt"))
                        (two? <>(fat-ls f ""))
                        (1 = fat-rm f "scratch.txt")
                        !(fat-stat f "scratch.txt"),
                 ())))))))
