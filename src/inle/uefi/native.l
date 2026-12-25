; src/inle/uefi/native.l -- a guest's way to a native boot: the loader again, through the
; firmware, with "native" and the rest of its own words as the loader's options. love.elf then
; boots without the firmware, those words its boot line. quits 1 if the loader refuses
;   love.cmd: -l src/inle/uefi/native.l [WORDS..]
(: words (drop 2 argv)
   cmd (join " " ("native" . words))
   ; each arch's removable path: the other's is refused by name
   (go l) (two? l ? (kexec <l cmd @ s (say err "native: \(<l): \(s)\n", go >l)) 1)
   (peep argv 1 "" @ (_ + "uefi/native.l") (quit (go ["/EFI/BOOT/BOOTX64.EFI" "/EFI/BOOT/BOOTAA64.EFI"])) 0))
