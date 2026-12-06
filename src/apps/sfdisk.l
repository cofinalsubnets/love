; src/apps/sfdisk.l -- `love sfdisk` and `love fdisk`: a disk's partition table, dos (mbr) or gpt,
; on a device or an image file, 512-byte sectors. sfdisk reads and writes util-linux sfdisk's script
; form; fdisk edits the table in memory at util-linux fdisk's prompts and writes it on w.
; a gpt whose primary or backup is damaged is read from the other half, and laid whole on a write.
; a script as sfdisk takes it: header lines (label, label-id, first-lba, last-lba) and a partition
; a line, fields start= size= type= uuid= name= attrs= bootable, or start,size,type,bootable bare.
; a missing start takes the first free gap (gpt: right after the part before, when it fits), a
; missing size the rest of it, its end at the 1 MiB grain; a size given is laid exactly, where
; sfdisk bends a size that is not whole MiB toward the grain
; dos holds four primaries, no extended; CHS as 255 heads and 63 sectors, 1023/254/63 past it
(module 'sfdisk
(borrow '(bytes posix gz cli))
(: sf-usage "usage: love sfdisk [-n] [-q] DEV < SCRIPT   lay DEV's table from a script
       love sfdisk -d DEV                       the table as a script (--dump)
       love sfdisk -l DEV..                     the table, to read (--list)
  -n, --no-act   lay the table and print it, write nothing
  -q, --quiet    print nothing after a write
"
   grain 2048
   find fsub
   whom {'nm "sfdisk"}
   (oops m) (udie 1 (whom 'nm + ": " + m))
   (dig? s) (0 < #s && all (c \ 48 <= c <= 57) (map s ^#s))
   (digits s) (dig? s ? (read s) (oops "\(s): not a number"))
   (lead p l) (? (two? l) (? (p <l) (<l . lead p >l)))
   (pad w s) (#s < w ? (pad w (" " + s)) s)
   (hexs v w) (upper (zpad w (radix v 16)))

   ; --- the device: its size, and sectors at an lba ---
   (dev-bytes p)
    (stat p @ st
       (? !(two? st) (oops "\(p): cannot stat")
          (0 < <st) <st
          (openfd p 0 @ fd (? (charm? fd && 0 <= fd)
                                (: n (ioctl fd 0x80081272 0) _ (close fd) (charm? n ? n 0))  ; BLKGETSIZE64
                                0))))
   (rd p lba n) (uread-at p (lba * 512) (n * 512) @ r (two? r && #(r 1) = n * 512 ? (r 1) (oops "\(p): cannot read sector \(lba)")))
   (wr p lba t) (uwrite-at p (lba * 512) t ? 1 (oops "\(p): cannot write sector \(lba)"))

   ; --- guids: text in sfdisk's case, the disk's bytes with the first three fields little-endian ---
   (rvb b) (foldl (a \ i \ string (b i) + a) "" ^#b)
   (guidb s) (split "-" s @ [a b c d e] (rvb (hex2b a) + rvb (hex2b b) + rvb (hex2b c) + hex2b d + hex2b e)
                            _ (oops "\(s): not a guid"))
   (guids b) (upper (b2hex (rvb (snip b 0 4)) + "-" + b2hex (rvb (snip b 4 6)) + "-" + b2hex (rvb (snip b 6 8))
                     + "-" + b2hex (snip b 8 10) + "-" + b2hex (snip b 10 16)))
   (guid? s) (#s = 36 && #(split "-" s) = 5)
   (uuid4 _) (: r (uread-at "/dev/urandom" 0 16 @ x (two? x ? (x 1) (oops "no /dev/urandom")))
                h (b2hex r)
                (upper (snip h 0 8 + "-" + snip h 8 12 + "-4" + snip h 13 16 + "-"
                        + radix (8 + (r 8 & 3)) 16 + snip h 17 20 + "-" + snip h 20 32)))

   ; --- types: sfdisk's aliases, else a guid (gpt) or a hex byte (dos) ---
   gpt-types {"L" "0FC63DAF-8483-4772-8E79-3D69D8477DE4" "linux" "0FC63DAF-8483-4772-8E79-3D69D8477DE4"
              "S" "0657FD6D-A4AB-43C4-84E5-0933C84B4F4F" "swap" "0657FD6D-A4AB-43C4-84E5-0933C84B4F4F"
              "H" "933AC7E1-2EB4-4F13-B844-0E14E2AEF915" "home" "933AC7E1-2EB4-4F13-B844-0E14E2AEF915"
              "U" "C12A7328-F81F-11D2-BA4B-00A0C93EC93B" "uefi" "C12A7328-F81F-11D2-BA4B-00A0C93EC93B"
              "R" "A19D880F-05FC-4D3B-A006-743F0F84911E" "raid" "A19D880F-05FC-4D3B-A006-743F0F84911E"
              "V" "E6D6D379-F507-44C2-A23C-238F2A3DF928" "lvm" "E6D6D379-F507-44C2-A23C-238F2A3DF928"
              "xbootldr" "BC13C2FF-59E6-4262-A352-B275FD6F7172"}
   dos-types {"L" 0x83 "linux" 0x83 "S" 0x82 "swap" 0x82 "U" 0xEF "uefi" 0xEF "R" 0xFD "raid" 0xFD
              "V" 0x8E "lvm" 0x8E "H" 0x83 "home" 0x83}
   ; the types util-linux lists, in its order and its spelling
   gpt-list (map (l \ [(snip l 0 36) (snip l 37 #l)]) (filter (l \ 0 < #l) (lines """
      C12A7328-F81F-11D2-BA4B-00A0C93EC93B EFI System
      024DEE41-33E7-11D3-9D69-0008C781F39F MBR partition scheme
      D3BFE2DE-3DAF-11DF-BA40-E3A556D89593 Intel Fast Flash
      21686148-6449-6E6F-744E-656564454649 BIOS boot
      F4019732-066E-4E12-8273-346C5641494F Sony boot partition
      BFBFAFE7-A34F-448A-9A5B-6213EB736C22 Lenovo boot partition
      9E1A2D38-C612-4316-AA26-8B49521E5A8B PowerPC PReP boot
      7412F7D5-A156-4B13-81DC-867174929325 ONIE boot
      D4E6E2CD-4469-46F3-B5CB-1BFF57AFC149 ONIE config
      E3C9E316-0B5C-4DB8-817D-F92DF00215AE Microsoft reserved
      EBD0A0A2-B9E5-4433-87C0-68B6B72699C7 Microsoft basic data
      5808C8AA-7E8F-42E0-85D2-E1E90434CFB3 Microsoft LDM metadata
      AF9B60A0-1431-4F62-BC68-3311714A69AD Microsoft LDM data
      DE94BBA4-06D1-4D40-A16A-BFD50179D6AC Windows recovery environment
      37AFFC90-EF7D-4E96-91C3-2D7AE055B174 IBM General Parallel Fs
      E75CAF8F-F680-4CEE-AFA3-B001E56EFC2D Microsoft Storage Spaces
      75894C1E-3AEB-11D3-B7C1-7B03A0000000 HP-UX data
      E2A1E728-32E3-11D6-A682-7B03A0000000 HP-UX service
      0657FD6D-A4AB-43C4-84E5-0933C84B4F4F Linux swap
      0FC63DAF-8483-4772-8E79-3D69D8477DE4 Linux filesystem
      3B8F8425-20E0-4F3B-907F-1A25A76F98E8 Linux server data
      44479540-F297-41B2-9AF7-D131D5F0458A Linux root (x86)
      4F68BCE3-E8CD-4DB1-96E7-FBCAF984B709 Linux root (x86-64)
      6523F8AE-3EB1-4E2A-A05A-18B695AE656F Linux root (Alpha)
      D27F46ED-2919-4CB8-BD25-9531F3C16534 Linux root (ARC)
      69DAD710-2CE4-4E3C-B16C-21A1D49ABED3 Linux root (ARM)
      B921B045-1DF0-41C3-AF44-4C6F280D3FAE Linux root (ARM-64)
      993D8D3D-F80E-4225-855A-9DAF8ED7EA97 Linux root (IA-64)
      77055800-792C-4F94-B39A-98C91B762BB6 Linux root (LoongArch-64)
      37C58C8A-D913-4156-A25F-48B1B64E07F0 Linux root (MIPS-32 LE)
      700BDA43-7A34-4507-B179-EEB93D7A7CA3 Linux root (MIPS-64 LE)
      1AACDB3B-5444-4138-BD9E-E5C2239B2346 Linux root (HPPA/PARISC)
      1DE3F1EF-FA98-47B5-8DCD-4A860A654D78 Linux root (PPC)
      912ADE1D-A839-4913-8964-A10EEE08FBD2 Linux root (PPC64)
      C31C45E6-3F39-412E-80FB-4809C4980599 Linux root (PPC64LE)
      60D5A7FE-8E7D-435C-B714-3DD8162144E1 Linux root (RISC-V-32)
      72EC70A6-CF74-40E6-BD49-4BDA08E8F224 Linux root (RISC-V-64)
      08A7ACEA-624C-4A20-91E8-6E0FA67D23F9 Linux root (S390)
      5EEAD9A9-FE09-4A1E-A1D7-520D00531306 Linux root (S390X)
      C50CDD70-3862-4CC3-90E1-809A8C93EE2C Linux root (TILE-Gx)
      8DA63339-0007-60C0-C436-083AC8230908 Linux reserved
      933AC7E1-2EB4-4F13-B844-0E14E2AEF915 Linux home
      A19D880F-05FC-4D3B-A006-743F0F84911E Linux RAID
      E6D6D379-F507-44C2-A23C-238F2A3DF928 Linux LVM
      4D21B016-B534-45C2-A9FB-5C16E091FD2D Linux variable data
      7EC6F557-3BC5-4ACA-B293-16EF5DF639D1 Linux temporary data
      75250D76-8CC6-458E-BD66-BD47CC81A812 Linux /usr (x86)
      8484680C-9521-48C6-9C11-B0720656F69E Linux /usr (x86-64)
      E18CF08C-33EC-4C0D-8246-C6C6FB3DA024 Linux /usr (Alpha)
      7978A683-6316-4922-BBEE-38BFF5A2FECC Linux /usr (ARC)
      7D0359A3-02B3-4F0A-865C-654403E70625 Linux /usr (ARM)
      B0E01050-EE5F-4390-949A-9101B17104E9 Linux /usr (ARM-64)
      4301D2A6-4E3B-4B2A-BB94-9E0B2C4225EA Linux /usr (IA-64)
      E611C702-575C-4CBE-9A46-434FA0BF7E3F Linux /usr (LoongArch-64)
      0F4868E9-9952-4706-979F-3ED3A473E947 Linux /usr (MIPS-32 LE)
      C97C1F32-BA06-40B4-9F22-236061B08AA8 Linux /usr (MIPS-64 LE)
      DC4A4480-6917-4262-A4EC-DB9384949F25 Linux /usr (HPPA/PARISC)
      7D14FEC5-CC71-415D-9D6C-06BF0B3C3EAF Linux /usr (PPC)
      2C9739E2-F068-46B3-9FD0-01C5A9AFBCCA Linux /usr (PPC64)
      15BB03AF-77E7-4D4A-B12B-C0D084F7491C Linux /usr (PPC64LE)
      B933FB22-5C3F-4F91-AF90-E2BB0FA50702 Linux /usr (RISC-V-32)
      BEAEC34B-8442-439B-A40B-984381ED097D Linux /usr (RISC-V-64)
      CD0F869B-D0FB-4CA0-B141-9EA87CC78D66 Linux /usr (S390)
      8A4F5770-50AA-4ED3-874A-99B710DB6FEA Linux /usr (S390X)
      55497029-C7C1-44CC-AA39-815ED1558630 Linux /usr (TILE-Gx)
      D13C5D3B-B5D1-422A-B29F-9454FDC89D76 Linux root verity (x86)
      2C7357ED-EBD2-46D9-AEC1-23D437EC2BF5 Linux root verity (x86-64)
      FC56D9E9-E6E5-4C06-BE32-E74407CE09A5 Linux root verity (Alpha)
      24B2D975-0F97-4521-AFA1-CD531E421B8D Linux root verity (ARC)
      7386CDF2-203C-47A9-A498-F2ECCE45A2D6 Linux root verity (ARM)
      DF3300CE-D69F-4C92-978C-9BFB0F38D820 Linux root verity (ARM-64)
      86ED10D5-B607-45BB-8957-D350F23D0571 Linux root verity (IA-64)
      F3393B22-E9AF-4613-A948-9D3BFBD0C535 Linux root verity (LoongArch-64)
      D7D150D2-2A04-4A33-8F12-16651205FF7B Linux root verity (MIPS-32 LE)
      16B417F8-3E06-4F57-8DD2-9B5232F41AA6 Linux root verity (MIPS-64 LE)
      D212A430-FBC5-49F9-A983-A7FEEF2B8D0E Linux root verity (HPPA/PARISC)
      98CFE649-1588-46DC-B2F0-ADD147424925 Linux root verity (PPC)
      9225A9A3-3C19-4D89-B4F6-EEFF88F17631 Linux root verity (PPC64)
      906BD944-4589-4AAE-A4E4-DD983917446A Linux root verity (PPC64LE)
      AE0253BE-1167-4007-AC68-43926C14C5DE Linux root verity (RISC-V-32)
      B6ED5582-440B-4209-B8DA-5FF7C419EA3D Linux root verity (RISC-V-64)
      7AC63B47-B25C-463B-8DF8-B4A94E6C90E1 Linux root verity (S390)
      B325BFBE-C7BE-4AB8-8357-139E652D2F6B Linux root verity (S390X)
      966061EC-28E4-4B2E-B4A5-1F0A825A1D84 Linux root verity (TILE-Gx)
      8F461B0D-14EE-4E81-9AA9-049B6FB97ABD Linux /usr verity (x86)
      77FF5F63-E7B6-4633-ACF4-1565B864C0E6 Linux /usr verity (x86-64)
      8CCE0D25-C0D0-4A44-BD87-46331BF1DF67 Linux /usr verity (Alpha)
      FCA0598C-D880-4591-8C16-4EDA05C7347C Linux /usr verity (ARC)
      C215D751-7BCD-4649-BE90-6627490A4C05 Linux /usr verity (ARM)
      6E11A4E7-FBCA-4DED-B9E9-E1A512BB664E Linux /usr verity (ARM-64)
      6A491E03-3BE7-4545-8E38-83320E0EA880 Linux /usr verity (IA-64)
      F46B2C26-59AE-48F0-9106-C50ED47F673D Linux /usr verity (LoongArch-64)
      46B98D8D-B55C-4E8F-AAB3-37FCA7F80752 Linux /usr verity (MIPS-32 LE)
      3C3D61FE-B5F3-414D-BB71-8739A694A4EF Linux /usr verity (MIPS-64 LE)
      5843D618-EC37-48D7-9F12-CEA8E08768B2 Linux /usr verity (HPPA/PARISC)
      DF765D00-270E-49E5-BC75-F47BB2118B09 Linux /usr verity (PPC)
      BDB528A5-A259-475F-A87D-DA53FA736A07 Linux /usr verity (PPC64)
      EE2B9983-21E8-4153-86D9-B6901A54D1CE Linux /usr verity (PPC64LE)
      CB1EE4E3-8CD0-4136-A0A4-AA61A32E8730 Linux /usr verity (RISC-V-32)
      8F1056BE-9B05-47C4-81D6-BE53128E5B54 Linux /usr verity (RISC-V-64)
      B663C618-E7BC-4D6D-90AA-11B756BB1797 Linux /usr verity (S390)
      31741CC4-1A2A-4111-A581-E00B447D2D06 Linux /usr verity (S390X)
      2FB4BF56-07FA-42DA-8132-6B139F2026AE Linux /usr verity (TILE-Gx)
      5996FC05-109C-48DE-808B-23FA0830B676 Linux root verity sign. (x86)
      41092B05-9FC8-4523-994F-2DEF0408B176 Linux root verity sign. (x86-64)
      D46495B7-A053-414F-80F7-700C99921EF8 Linux root verity sign. (Alpha)
      143A70BA-CBD3-4F06-919F-6C05683A78BC Linux root verity sign. (ARC)
      42B0455F-EB11-491D-98D3-56145BA9D037 Linux root verity sign. (ARM)
      6DB69DE6-29F4-4758-A7A5-962190F00CE3 Linux root verity sign. (ARM-64)
      E98B36EE-32BA-4882-9B12-0CE14655F46A Linux root verity sign. (IA-64)
      5AFB67EB-ECC8-4F85-AE8E-AC1E7C50E7D0 Linux root verity sign. (LoongArch-64)
      C919CC1F-4456-4EFF-918C-F75E94525CA5 Linux root verity sign. (MIPS-32 LE)
      904E58EF-5C65-4A31-9C57-6AF5FC7C5DE7 Linux root verity sign. (MIPS-64 LE)
      15DE6170-65D3-431C-916E-B0DCD8393F25 Linux root verity sign. (HPPA/PARISC)
      1B31B5AA-ADD9-463A-B2ED-BD467FC857E7 Linux root verity sign. (PPC)
      F5E2C20C-45B2-4FFA-BCE9-2A60737E1AAF Linux root verity sign. (PPC64)
      D4A236E7-E873-4C07-BF1D-BF6CF7F1C3C6 Linux root verity sign. (PPC64LE)
      3A112A75-8729-4380-B4CF-764D79934448 Linux root verity sign. (RISC-V-32)
      EFE0F087-EA8D-4469-821A-4C2A96A8386A Linux root verity sign. (RISC-V-64)
      3482388E-4254-435A-A241-766A065F9960 Linux root verity sign. (S390)
      C80187A5-73A3-491A-901A-017C3FA953E9 Linux root verity sign. (S390X)
      B3671439-97B0-4A53-90F7-2D5A8F3AD47B Linux root verity sign. (TILE-Gx)
      974A71C0-DE41-43C3-BE5D-5C5CCD1AD2C0 Linux /usr verity sign. (x86)
      E7BB33FB-06CF-4E81-8273-E543B413E2E2 Linux /usr verity sign. (x86-64)
      5C6E1C76-076A-457A-A0FE-F3B4CD21CE6E Linux /usr verity sign. (Alpha)
      94F9A9A1-9971-427A-A400-50CB297F0F35 Linux /usr verity sign. (ARC)
      D7FF812F-37D1-4902-A810-D76BA57B975A Linux /usr verity sign. (ARM)
      C23CE4FF-44BD-4B00-B2D4-B41B3419E02A Linux /usr verity sign. (ARM-64)
      8DE58BC2-2A43-460D-B14E-A76E4A17B47F Linux /usr verity sign. (IA-64)
      B024F315-D330-444C-8461-44BBDE524E99 Linux /usr verity sign. (LoongArch-64)
      3E23CA0B-A4BC-4B4E-8087-5AB6A26AA8A9 Linux /usr verity sign. (MIPS-32 LE)
      F2C2C7EE-ADCC-4351-B5C6-EE9816B66E16 Linux /usr verity sign. (MIPS-64 LE)
      450DD7D1-3224-45EC-9CF2-A43A346D71EE Linux /usr verity sign. (HPPA/PARISC)
      7007891D-D371-4A80-86A4-5CB875B9302E Linux /usr verity sign. (PPC)
      0B888863-D7F8-4D9E-9766-239FCE4D58AF Linux /usr verity sign. (PPC64)
      C8BFBD1E-268E-4521-8BBA-BF314C399557 Linux /usr verity sign. (PPC64LE)
      C3836A13-3137-45BA-B583-B16C50FE5EB4 Linux /usr verity sign. (RISC-V-32)
      D2F9000A-7A18-453F-B5CD-4D32F77A7B32 Linux /usr verity sign. (RISC-V-64)
      17440E4F-A8D0-467F-A46E-3912AE6EF2C5 Linux /usr verity sign. (S390)
      3F324816-667B-46AE-86EE-9B0C0C6C11B4 Linux /usr verity sign. (S390X)
      4EDE75E2-6CCC-4CC8-B9C7-70334B087510 Linux /usr verity sign. (TILE-Gx)
      BC13C2FF-59E6-4262-A352-B275FD6F7172 Linux extended boot
      773f91ef-66d4-49b5-bd83-d683bf40ad16 Linux user's home
      516E7CB4-6ECF-11D6-8FF8-00022D09712B FreeBSD data
      83BD6B9D-7F41-11DC-BE0B-001560B84F0F FreeBSD boot
      516E7CB5-6ECF-11D6-8FF8-00022D09712B FreeBSD swap
      516E7CB6-6ECF-11D6-8FF8-00022D09712B FreeBSD UFS
      516E7CBA-6ECF-11D6-8FF8-00022D09712B FreeBSD ZFS
      516E7CB8-6ECF-11D6-8FF8-00022D09712B FreeBSD Vinum
      48465300-0000-11AA-AA11-00306543ECAC Apple HFS/HFS+
      7C3457EF-0000-11AA-AA11-00306543ECAC Apple APFS
      55465300-0000-11AA-AA11-00306543ECAC Apple UFS
      52414944-0000-11AA-AA11-00306543ECAC Apple RAID
      52414944-5F4F-11AA-AA11-00306543ECAC Apple RAID offline
      426F6F74-0000-11AA-AA11-00306543ECAC Apple boot
      4C616265-6C00-11AA-AA11-00306543ECAC Apple label
      5265636F-7665-11AA-AA11-00306543ECAC Apple TV recovery
      53746F72-6167-11AA-AA11-00306543ECAC Apple Core storage
      69646961-6700-11AA-AA11-00306543ECAC Apple Silicon boot
      52637672-7900-11AA-AA11-00306543ECAC Apple Silicon recovery
      6A82CB45-1DD2-11B2-99A6-080020736631 Solaris boot
      6A85CF4D-1DD2-11B2-99A6-080020736631 Solaris root
      6A898CC3-1DD2-11B2-99A6-080020736631 ZFS pool member
      6A87C46F-1DD2-11B2-99A6-080020736631 Solaris swap
      6A8B642B-1DD2-11B2-99A6-080020736631 Solaris backup
      6A8EF2E9-1DD2-11B2-99A6-080020736631 Solaris /var
      6A90BA39-1DD2-11B2-99A6-080020736631 Solaris /home
      6A9283A5-1DD2-11B2-99A6-080020736631 Solaris alternate sector
      6A945A3B-1DD2-11B2-99A6-080020736631 Solaris reserved 1
      6A9630D1-1DD2-11B2-99A6-080020736631 Solaris reserved 2
      6A980767-1DD2-11B2-99A6-080020736631 Solaris reserved 3
      6A96237F-1DD2-11B2-99A6-080020736631 Solaris reserved 4
      6A8D2AC7-1DD2-11B2-99A6-080020736631 Solaris reserved 5
      49F48D32-B10E-11DC-B99B-0019D1879648 NetBSD swap
      49F48D5A-B10E-11DC-B99B-0019D1879648 NetBSD FFS
      49F48D82-B10E-11DC-B99B-0019D1879648 NetBSD LFS
      2DB519C4-B10F-11DC-B99B-0019D1879648 NetBSD concatenated
      2DB519EC-B10F-11DC-B99B-0019D1879648 NetBSD encrypted
      49F48DAA-B10E-11DC-B99B-0019D1879648 NetBSD RAID
      FE3A2A5D-4F32-41A7-B725-ACCC3285A309 ChromeOS kernel
      3CB8E202-3B7E-47DD-8A3C-7FF2A13CFCEC ChromeOS root fs
      2E0A753D-9E48-43B0-8337-B15192CB1B5E ChromeOS reserved
      CAB6E88E-ABF3-4102-A07A-D4BB9BE3C1D3 ChromeOS firmware
      09845860-705F-4BB5-B16C-8A8A099CAF52 ChromeOS miniOS
      3F0F8318-F146-4E6B-8222-C28C8F02E0D5 ChromeOS hibernate
      85D5E45A-237C-11E1-B4B3-E89A8F7FC3A7 MidnightBSD data
      85D5E45E-237C-11E1-B4B3-E89A8F7FC3A7 MidnightBSD boot
      85D5E45B-237C-11E1-B4B3-E89A8F7FC3A7 MidnightBSD swap
      0394EF8B-237E-11E1-B4B3-E89A8F7FC3A7 MidnightBSD UFS
      85D5E45D-237C-11E1-B4B3-E89A8F7FC3A7 MidnightBSD ZFS
      85D5E45C-237C-11E1-B4B3-E89A8F7FC3A7 MidnightBSD Vinum
      45B0969E-9B03-4F30-B4C6-B4B80CEFF106 Ceph Journal
      45B0969E-9B03-4F30-B4C6-5EC00CEFF106 Ceph Encrypted Journal
      4FBD7E29-9D25-41B8-AFD0-062C0CEFF05D Ceph OSD
      4FBD7E29-9D25-41B8-AFD0-5EC00CEFF05D Ceph crypt OSD
      89C57F98-2FE5-4DC0-89C1-F3AD0CEFF2BE Ceph disk in creation
      89C57F98-2FE5-4DC0-89C1-5EC00CEFF2BE Ceph crypt disk in creation
      AA31E02A-400F-11DB-9590-000C2911D1B8 VMware VMFS
      9D275380-40AD-11DB-BF97-000C2911D1B8 VMware Diagnostic
      381CFCCC-7288-11E0-92EE-000C2911D0B2 VMware Virtual SAN
      77719A0C-A4A0-11E3-A47E-000C29745A24 VMware Virsto
      9198EFFC-31C0-11DB-8F78-000C2911D1B8 VMware Reserved
      824CC7A0-36A8-11E3-890A-952519AD3F61 OpenBSD data
      CEF5A9AD-73BC-4601-89F3-CDEEEEE321A1 QNX6 file system
      C91818F9-8025-47AF-89D2-F030D7000C2C Plan 9 partition
      5B193300-FC78-40CD-8002-E86C45580B47 HiFive FSBL
      2E54B353-1271-4842-806F-E436D6AF6985 HiFive BBL
      42465331-3BA3-10F1-802A-4861696B7521 Haiku BFS
      6828311A-BA55-42A4-BCDE-A89BB5EDECAE Marvell Armada 3700 Boot partition
      9D087404-1CA5-11DC-8817-01301BB8A9F5 DragonFlyBSD Label32
      9D58FDBD-1CA5-11DC-8817-01301BB8A9F5 DragonFlyBSD Swap
      9D94CE7C-1CA5-11DC-8817-01301BB8A9F5 DragonFlyBSD UFS1
      9DD4478F-1CA5-11DC-8817-01301BB8A9F5 DragonFlyBSD Vinum
      DBD5211B-1CA5-11DC-8817-01301BB8A9F5 DragonFlyBSD CCD
      3D48CE54-1D16-11DC-8696-01301BB8A9F5 DragonFlyBSD Label64
      BD215AB2-1D16-11DC-8696-01301BB8A9F5 DragonFlyBSD Legacy
      61DC63AC-6E38-11DC-8513-01301BB8A9F5 DragonFlyBSD HAMMER
      5CBB9AD1-862D-11DC-A94D-01301BB8A9F5 DragonFlyBSD HAMMER2
      3DE21764-95BD-54BD-A5C3-4ABE786F38A8 U-Boot environment
      734E5AFE-F61A-11E6-BC64-92361F002671 Atari TOS basic data
      35540011-B055-499F-842D-C69AECA357B7 Atari TOS raw data (XHDI)
      481B2A38-0561-420B-B72A-F1C4988EFC16 Minix filesystem
      """)))
   dos-list (map (l \ [(read ("0x" + snip l 0 2)) (snip l 3 #l)]) (filter (l \ 0 < #l) (lines """
      00 Empty
      01 FAT12
      02 XENIX root
      03 XENIX usr
      04 FAT16 <32M
      05 Extended
      06 FAT16
      07 HPFS/NTFS/exFAT
      08 AIX
      09 AIX bootable
      0a OS/2 Boot Manager
      0b W95 FAT32
      0c W95 FAT32 (LBA)
      0e W95 FAT16 (LBA)
      0f W95 Ext'd (LBA)
      10 OPUS
      11 Hidden FAT12
      12 Compaq diagnostics
      14 Hidden FAT16 <32M
      16 Hidden FAT16
      17 Hidden HPFS/NTFS
      18 AST SmartSleep
      1b Hidden W95 FAT32
      1c Hidden W95 FAT32 (LBA)
      1e Hidden W95 FAT16 (LBA)
      24 NEC DOS
      27 Hidden NTFS WinRE
      39 Plan 9
      3c PartitionMagic recovery
      40 Venix 80286
      41 PPC PReP Boot
      42 SFS
      4d QNX4.x
      4e QNX4.x 2nd part
      4f QNX4.x 3rd part
      50 OnTrack DM
      51 OnTrack DM6 Aux1
      52 CP/M
      53 OnTrack DM6 Aux3
      54 OnTrackDM6
      55 EZ-Drive
      56 Golden Bow
      5c Priam Edisk
      61 SpeedStor
      63 GNU HURD or SysV
      64 Novell Netware 286
      65 Novell Netware 386
      70 DiskSecure Multi-Boot
      75 PC/IX
      80 Old Minix
      81 Minix / old Linux
      82 Linux swap / Solaris
      83 Linux
      84 OS/2 hidden or Intel hibernation
      85 Linux extended
      86 NTFS volume set
      87 NTFS volume set
      88 Linux plaintext
      8e Linux LVM
      93 Amoeba
      94 Amoeba BBT
      9f BSD/OS
      a0 IBM Thinkpad hibernation
      a5 FreeBSD
      a6 OpenBSD
      a7 NeXTSTEP
      a8 Darwin UFS
      a9 NetBSD
      ab Darwin boot
      af HFS / HFS+
      b7 BSDI fs
      b8 BSDI swap
      bb Boot Wizard hidden
      bc Acronis FAT32 LBA
      be Solaris boot
      bf Solaris
      c1 DRDOS/sec (FAT-12)
      c4 DRDOS/sec (FAT-16 < 32M)
      c6 DRDOS/sec (FAT-16)
      c7 Syrinx
      da Non-FS data
      db CP/M / CTOS / ...
      de Dell Utility
      df BootIt
      e1 DOS access
      e3 DOS R/O
      e4 SpeedStor
      ea Linux extended boot
      eb BeOS fs
      ee GPT
      ef EFI (FAT-12/16/32)
      f0 Linux/PA-RISC boot
      f1 SpeedStor
      f4 SpeedStor
      f2 DOS secondary
      f8 EBBR protective
      fb VMware VMFS
      fc VMware VMKCORE
      fd Linux raid autodetect
      fe LANstep
      ff BBT
      """)))
   type-names (foldl (t \ e \ pin t (upper <e) (e 1)) (foldl (t \ e \ pin t <e (e 1)) {} dos-list) gpt-list)
   (hexv s) (: t (lower (s @ ("0x" + r) r s))
               (0 < #t && all (c \ (48 <= c <= 57) || (97 <= c <= 102)) (map t ^#t) ? (rdbe (hex2b (zpad (#t + #t % 2) t)) 0 ((#t + 1) // 2)) ()))
   (gpt-type s) (gpt-types s || gpt-types (lower s) || (guid? s ? (upper s) (oops "\(s): no such gpt type")))
   (dos-type s) (dos-types s || dos-types (lower s) || hexv s @ v (charm? v && 0 < v < 256 && !(elem v [5 0xF 0x85]) ? v
                   (oops "\(s): no such dos type (extended partitions are not laid)")))

   ; --- gpt attributes: the names sfdisk spells, bits 48-63 as GUID:n ---
   attr-names [[0 "RequiredPartition"] [1 "NoBlockIOProtocol"] [2 "LegacyBIOSBootable"]]
   (attrs-text a) (join " " (map (b \ (filter (x \ <x = b) attr-names @ x (two? x ? (<x 1) ("GUID:" + show b))))
                                 (filter (b \ (a >> b) & 1) ^64)))
   (attrs-val s) (foldl (a \ w \ a | (1 << (w @ ("GUID:" + n) (digits n)
                                            _ (filter (x \ x 1 = w) attr-names @ x (two? x ? <<x (oops "\(w): no such attribute"))))))
                        0 (words s))

   ; --- a table: {'label 'id 'first 'last 'parts}, a part {'n 'start 'size 'type 'uuid 'name 'boot 'attrs} ---
   (u16 s) (join "" (map (c \ wrle c 2) (map s ^#s)))
   (un16 b) (: (go i a) (? (#b <= i + 1) a (rdle b i 2 @ c (c = 0 ? a (go (i + 2) (a + string c)))))
              (go 0 ""))
   (read-table p)
    (: s0 (rd p 0 1)
       (? (s0 510 != 0x55 || s0 511 != 0xAA) ()
          (s0 450 = 0xEE) (read-gpt p || read-dos p s0)
          (read-dos p s0)))
   ext-types [5 0xF 0x85]
   (read-dos p s0)
    (: ps (filter (q \ q 'type != 0)
                  (map (i \ (: e (snip s0 (446 + 16 * i) (462 + 16 * i))
                              {'n (i + 1) 'type (e 4) 'start (rdle e 8 4) 'size (rdle e 12 4) 'boot (e 0 = 0x80)}))
                       ^4))
       x (filter (q \ elem (q 'type) ext-types) ps)
       {'label "dos" 'id (rdle s0 440 4) 'parts (ps + (two? x ? (logicals p (<x 'start) (<x 'size)) ()))})
   ; the logicals in an extended partition at x of xs sectors, numbered from 5: each ebr's first
   ; entry a partition from that ebr, its second the next ebr from x, onward only
   (logicals p x xs)
    (: tot (dev-bytes p // 512) lim (min (x + xs) tot)
       (go e n acc) (? (e < x || lim <= e) (rev acc)
                       (: s (rd p e 1) a (snip s 446 462) b (snip s 462 478)
                          (? (s 510 != 0x55 || s 511 != 0xAA) (rev acc)
                             (: q (a 4 = 0 ? () {'n n 'type (a 4) 'start (e + rdle a 8 4) 'size (rdle a 12 4) 'boot (a 0 = 0x80)})
                                acc2 (tablet? q ? (q . acc) acc)
                                nx (x + rdle b 8 4)
                                (b 4 = 0 || nx <= e ? (rev acc2) (go nx (tablet? q ? (n + 1) n) acc2))))))
       (go x 5 ()))
   ; one half of a gpt, its header at lba k of tot: the table, or () when its signature, a crc
   ; or where it points is wrong
   (gpt-half p k tot)
    (: h (k < tot ? (rd p k 1) (zbytes 512)) hs (rdle h 12 4)
       (? (snip h 0 8 != "EFI PART" || hs < 92 || 512 < hs || rdle h 24 8 != k
           || gz-crc32 (snip h 0 16 + zbytes 4 + snip h 20 hs) != rdle h 16 4) ()
          (: n (rdle h 80 4) es (rdle h 84 4)
             (? (n < 1 || 4096 < n || es < 128 || 4096 < es || tot < rdle h 72 8 + (n * es + 511) // 512) ()
                (: ents (rd p (rdle h 72 8) ((n * es + 511) // 512))
                   (ent i) (: e (snip ents (i * es) (i * es + es))
                              (? (e = zbytes es || snip e 0 16 = zbytes 16) ()
                                 {'n (i + 1) 'type (guids (snip e 0 16)) 'uuid (guids (snip e 16 32))
                                  'start (rdle e 32 8) 'size (rdle e 40 8 - rdle e 32 8 + 1) 'attrs (rdle e 48 8)
                                  'name (un16 (snip e 56 es))}))
                   (? (gz-crc32 (snip ents 0 (n * es)) != rdle h 88 4) ()
                      {'label "gpt" 'id (guids (snip h 56 72)) 'first (rdle h 40 8) 'last (rdle h 48 8) 'len n
                       'alt (rdle h 32 8) 'parts (filter tablet? (map ent ^n))}))))))
   ; the primary, else the backup at the disk's end; a bad half is said, and marked for w to lay again
   (read-gpt p)
    (: tot (dev-bytes p // 512)
       a (gpt-half p 1 tot)
       b (gpt-half p (a ? (a 'alt) (tot - 1)) tot)
       (? (a && b) a
          a (say err "The backup GPT table is corrupt, but the primary appears OK, so that will be used.\n", pin a 'fixed 1)
          b (say err "The primary GPT table is corrupt, but the backup appears OK, so that will be used.\n", pin b 'fixed 1)
          ()))

   ; --- the script sfdisk dumps, and reads ---
   (pname dev n) (dev + (dev (#dev - 1) @ c (48 <= c <= 57 ? "p" "")) + show n)
   (dump-text t dev)
    (: g (t 'label = "gpt")
       hd (g ? ["label: gpt" ("label-id: " + t 'id) ("device: " + dev) "unit: sectors"
                ("first-lba: " + show (t 'first)) ("last-lba: " + show (t 'last))]
               ["label: dos" ("label-id: 0x" + lower (hexs (t 'id) 8)) ("device: " + dev) "unit: sectors"])
       ln (\ q (pname dev (q 'n) + " : start=" + pad 12 (show (q 'start)) + ", size=" + pad 12 (show (q 'size))
                + ", type=" + (g ? (q 'type) (lower (radix (q 'type) 16)))
                + (g ? (", uuid=" + q 'uuid) "")
                + (g && 0 < #(q 'name) ? (", name=\"" + q 'name + "\"") "")
                + (g && 0 < q 'attrs ? (", attrs=\"" + attrs-text (q 'attrs) + "\"") "")
                + (!g && q 'boot ? ", bootable" "")))
       (join "\n" (hd + (g && t 'len != 128 ? ["table-length: \(t 'len)"] ()) + ["sector-size: 512" ""] + map ln (t 'parts)) + "\n"))
   ; a field list split at commas outside quotes, each stripped
   (fields s) (: (go i q cur acc)
                  (? (#s <= i) (rev (strip cur . acc))
                     (s i = 34) (go (i + 1) !q (cur + "\"") acc)
                     (!q && s i = 44) (go (i + 1) 0 "" (strip cur . acc))
                     (go (i + 1) q (cur + string (s i)) acc))
                (go 0 0 "" ()))
   (unq s) (s @ ("\"" + r) (r @ (x + "\"") x r) s)
   ; a size: sectors, or K M G T P with an optional iB/B, in bytes -> sectors; () when it is none
   (size-of s)
    (: t (strip (s @ ("+" + r) r s))
       ds (lead (c \ 48 <= c <= 57) (map t ^#t))
       u (upper (snip t #ds #t))
       k (u @ "" 1 ("K" || "KIB" || "KB") 1024 ("M" || "MIB" || "MB") 1048576 ("G" || "GIB" || "GB") 1073741824
              ("T" || "TIB" || "TB") 1099511627776 ("P" || "PIB" || "PB") 1125899906842624 _ 0)
       (? (#ds = 0 || k = 0) () (k = 1) (dig? t ? (read t) ()) (read (snip t 0 #ds) * k // 512)))
   (sectors s) (size-of s @ v (v = () ? (oops "\(s): not a size") v))
   hdr-keys ["label" "label-id" "first-lba" "last-lba" "device" "unit" "sector-size" "table-length" "grain"]
   (parse-script text)
    (: ls (filter (l \ 0 < #l) (map (l \ strip (find l "#" 0 @ k (k < 0 ? l (snip l 0 k)))) (lines text)))
       (hdr? l) (find l ":" 0 @ k (0 < k && elem (strip (snip l 0 k)) hdr-keys && (find l "=" 0 @ e (e < 0 || k < e))))
       hs (foldl (t \ l \ find l ":" 0 @ k (pin t (strip (snip l 0 k)) (strip (snip l (k + 1) #l)))) {} (filter hdr? ls))
       ; a partition line, its device name cut: `NAME : fields`
       (body l) (find l ":" 0 @ k (k < 0 || (find l "=" 0 @ e (0 <= e && e < k)) ? l (strip (snip l (k + 1) #l))))
       (part l)
        (: fs (fields (body l))
           kv (filter (f \ 0 <= find f "=" 0) fs)
           pos (filter (f \ find f "=" 0 < 0) fs)
           (named t f) (find f "=" 0 @ k (pin t (strip (snip f 0 k)) (unq (strip (snip f (k + 1) #f)))))
           t (foldl named {} kv)
           ; bare fields: start size type bootable, a - or nothing the default
           bare (? (two? kv) (filter (f \ f = "bootable" || f = "*") pos) pos)
           _ (? (two? kv) 0
                (each (zip ["start" "size" "type" "bootable"] bare)
                      (x \ x @ (k . v) (0 < #v && v != "-" ? (pin t k (k = "bootable" ? 1 v)) 0))))
           _ (elem "bootable" bare || elem "*" bare ? (pin t "bootable" 1) 0)
           t)
       [hs (map part (filter (l \ !(hdr? l)) ls))])

   ; --- laying: each part placed against the ones before it, in script order ---
   (lay hs ps total)
    (: label (hs "label" || "dos")
       _ (elem label ["dos" "gpt"] ? 0 (oops "label \(label): dos or gpt"))
       g (label = "gpt")
       _ (hs "unit" && hs "unit" != "sectors" ? (oops "unit \(hs "unit"): sectors only") 0)
       _ (hs "sector-size" && hs "sector-size" != "512" ? (oops "sector-size \(hs "sector-size"): 512 only") 0)
       _ (!g && 4 < #ps ? (oops "dos lays four partitions") 0)
       len (g ? (hs "table-length" @ v (v ? (digits v) 128)) 4)
       _ (len < #ps ? (oops "\(#ps) partitions over a table of \(len)") 0)
       ents (g ? ((len * 128 + 511) // 512) 0)
       first (hs "first-lba" @ v (v ? (digits v) grain))
       last (hs "last-lba" @ v (v ? (digits v) (g ? (total - 2 - ents) (min (total - 1) 4294967295))))
       _ (first <= last && (!g || (2 + ents <= first && last < total - 1 - ents)) ? 0 (oops "first-lba \(first) and last-lba \(last) do not fit the disk"))
       (up x) ((x + grain - 1) // grain * grain)
       (busy us x) (any (u \ <u <= x <= u 1) us)
       (next us x) (foldl (a \ u \ (x < <u && <u < a) ? <u a) (last + 1) us)
       (place us i q)
        (: st (q "start" @ v (v ? (sectors v) ()))
           sz (q "size" @ v (v && v != "+" ? (sectors v) ()))
           ; the first aligned free sector that holds sz, from first and after each part;
           ; gpt tries right after the part before first, as sfdisk does
           gaps (sort (map up (first . map (u \ u 1 + 1) us)))
           cand (g && two? us ? (up (<us 1 + 1) . gaps) gaps)
           s (? st st (<(filter (x \ x <= last && !(busy us x) && (!sz || x + sz - 1 < next us x)) cand) || (oops "no room for partition \(i + 1)")))
           lim (next us s)
           e (? sz (s + sz - 1) (lim // grain * grain @ a (s < a ? (a - 1) (lim - 1))))
           _ (s < first || last < e || e < s ? (oops "partition \(i + 1): \(s)..\(e) is off the disk's \(first)..\(last)") 0)
           _ (any (u \ !(e < <u || u 1 < s)) us ? (oops "partition \(i + 1): \(s)..\(e) overlaps another") 0)
           ty (q "type" @ v (g ? (gpt-type (v || "L")) (dos-type (v || "L"))))
           {'n (i + 1) 'start s 'size (e - s + 1) 'type ty 'boot (q "bootable" @ b (b ? 1 0))
            'uuid (g ? (q "uuid" @ u (u ? (upper u) (uuid4 ()))) ()) 'name (q "name" || "")
            'attrs (q "attrs" @ a (a ? (attrs-val a) 0))})
       (go us i l acc) (atom? l ? (rev acc) (place us i <l @ q (go ([(q 'start) (q 'start + q 'size - 1)] . us) (i + 1) >l (q . acc))))
       id (hs "label-id" @ v (? g (v ? (upper v) (uuid4 ())) v (hexv v || oops "label-id \(v): not hex")
                               (rdle (uread-at "/dev/urandom" 0 4 @ x (x 1)) 0 4)))
       {'label label 'id id 'first first 'last last 'len len 'parts (go () 0 ps ())})

   ; --- writing ---
   (chs lba) (: c (lba // 16065) r (lba % 16065)
               (1023 < c ? (string 0xFE + string 0xFF + string 0xFF)
                  (string (r // 63) + string ((r % 63 + 1) | (c >> 2 & 0xC0)) + string (c & 255))))
   (dos-sector old t)
    (: (ent i) (filter (q \ q 'n = i + 1) (t 'parts) @ q
                 (? (atom? q) (zbytes 16)
                    (: q <q e (q 'start + q 'size - 1)
                       (string (q 'boot ? 0x80 0) + chs (q 'start) + string (q 'type) + chs e
                        + wrle (q 'start) 4 + wrle (q 'size) 4))))
       (snip old 0 440 + wrle (t 'id) 4 + zbytes 2 + join "" (map ent ^4) + string 0x55 + string 0xAA))
   (gpt-ents t)
    (: (ent q) (guidb (q 'type) + guidb (q 'uuid) + wrle (q 'start) 8 + wrle (q 'start + q 'size - 1) 8
                + wrle (q 'attrs) 8 + (u16 (q 'name) @ w (snip (w + zbytes 72) 0 72)))
       e (join "" (map (i \ filter (q \ q 'n = i + 1) (t 'parts) @ q (two? q ? (ent <q) (zbytes 128))) ^(t 'len)))
       (e + zbytes (padk #e 512)))
   (gpt-head t me alt elba ents total)
    (: (fn c) ("EFI PART" + wrle 0x10000 4 + wrle 92 4 + wrle c 4 + wrle 0 4 + wrle me 8 + wrle alt 8
                + wrle (t 'first) 8 + wrle (t 'last) 8 + guidb (t 'id) + wrle elba 8 + wrle (t 'len) 4 + wrle 128 4
                + wrle (gz-crc32 (snip ents 0 (t 'len * 128))) 4)
       (fn (gz-crc32 (fn 0)) @ h (h + zbytes (512 - #h))))
   ; the protective mbr keeps the boot code before it
   (pmbr old total) (snip old 0 440 + zbytes 6 + string 0 + string 0 + string 2 + string 0 + string 0xEE
                 + string 0xFF + string 0xFF + string 0xFF + wrle 1 4 + wrle (min (total - 1) 4294967295) 4
                 + zbytes 48 + string 0x55 + string 0xAA)
   (write-table p t total)
    (? (t 'label = "gpt")
       (: e (gpt-ents t) n (#e // 512)
          (wr p 0 (pmbr (rd p 0 1) total), wr p 1 (gpt-head t 1 (total - 1) 2 e total), wr p 2 e,
           wr p (total - 1 - n) e, wr p (total - 1) (gpt-head t (total - 1) 1 (total - 1 - n) e total)))
       (: old (rd p 0 1)
          ; a gpt laid before loses the signature of both its headers
          (each [1 (total - 1)] (k \ snip (rd p k 1) 0 8 = "EFI PART" ? (uwrite-at p (k * 512) (zbytes 8)) 0),
           wr p 0 (dos-sector old t))))
   ; the kernel told to read a device's table again; a file has none to tell
   (reread p) (openfd p 0 @ fd (charm? fd && 0 <= fd ?
                (ioctl fd 0x125F 0 @ r (close fd, nom? r && !(elem (lower (show r)) ["enotty" "einval"]) ?
                   (say err "sfdisk: \(p): the kernel keeps its old table (\(show r)) until it reads it again\n") 0))))

   ; --- the table to read, as fdisk -l and sfdisk -l print it ---
   ; bytes as fdisk shows them: 512M, 1.5G; spelled out, 512 MiB
   (human n) (: us ["B" "K" "M" "G" "T" "P"]
               (tenths v) (int (v * 10 + 0.5) @ t (t % 10 = 0 ? (show (t // 10)) (show (t // 10) + "." + show (t % 10))))
               (go v i) (? (i < 5 && 1024 <= v) (go (v / 1024) (i + 1)) (tenths v + us i))
               (go n 0))
   (human-i n) (human n @ s (snip s 0 (#s - 1) @ x (s (#s - 1) = 66 ? (x + " B") (x + " " + string (s (#s - 1)) + "iB"))))
   (spaces n) (cats (map (_ \ " ") ^n))
   (rpad w s) (s + spaces (w - #s))
   ; columns as wide as their header, or once a cell is wider, as that cell or the column's
   ; hint h; rt's flush right, and a last column flush left not padded
   (grid hdr rt h rows)
    (: ws (map (i \ foldl (a \ r \ max a #(r i)) 0 rows @ w (w <= #(hdr i) ? #(hdr i) (max w (h i)))) ^#hdr)
       (row r) (join " " (map (i \ (? (rt i) (pad (ws i) (r i)) (i = #r - 1) (r i) (rpad (ws i) (r i)))) ^#r))
       (map row (hdr . rows)))
   (disk-head what dev n) ["\(what) \(dev): \(human-i (n * 512)), \(n * 512) bytes, \(n) sectors"
                           "Units: sectors of 1 * 512 = 512 bytes" "Sector size (logical/physical): 512 bytes / 512 bytes"]
   (type-name t q) (type-names (q 'type) || (t 'label = "gpt" ? (q 'type) "unknown"))
   (list-text t dev total)
    (: g (t 'label = "gpt") ps (t 'parts)
       hd (disk-head "Disk" dev total + ["I/O size (minimum/optimal): 512 bytes / 512 bytes" ("Disklabel type: " + t 'label)
                                         ("Disk identifier: " + (g ? (t 'id) ("0x" + lower (hexs (t 'id) 8))))])
       (row q) (: r [(show (q 'start)) (show (q 'start + q 'size - 1)) (show (q 'size)) (human (q 'size * 512))]
                  (g ? ([(pname dev (q 'n))] + r + [(type-name t q)])
                     ([(pname dev (q 'n)) (q 'boot ? "*" "")] + r + [(lower (radix (q 'type) 16)) (type-name t q)])))
       hdr (g ? ["Device" "Start" "End" "Sectors" "Size" "Type"] ["Device" "Boot" "Start" "End" "Sectors" "Size" "Id" "Type"])
       ss (map (q \ q 'start) ps)
       (join "\n" (hd + (two? ps ? ("" . grid hdr (g ? [0 1 1 1 1 0] [0 0 1 1 1 1 1 0]) (g ? [10 5 5 5 5 0] [10 1 5 5 5 5 2 0]) (map row ps)) ())
                   + (ss = sort ss ? () ["" "Partition table entries are not in disk order."])) + "\n"))

   ; --- fdisk: the table edited in memory, written by w ---
   fd-usage "usage: love fdisk DEV          edit DEV's table; w writes it, q leaves it as it was
       love fdisk -l DEV..      the table, to read (--list)
"
   (align x) ((x + grain - 1) // grain * grain)
   ; partition numbers as fdisk offers them: [1 2 3 5 6] -> "1-3,5,6"
   (runs ns) (: (end x l) (two? l && <l = x + 1 ? (end <l >l) [x l])
                (go l acc) (? (atom? l) (join "," (rev acc))
                              (end <l >l @ [b r] (go r ((b - <l < 2 ? (b = <l ? (show b) (show <l + "," + show b)) (show <l + "-" + show b)) . acc))))
                (go ns ()))
   ; the free runs [s e] between the table's first and last sectors
   (frees t) (: us (sort (map (q \ [(q 'start) (q 'start + q 'size - 1)]) (t 'parts)))
                (go x us acc) (? (atom? us) (rev (x <= t 'last ? ([x (t 'last)] . acc) acc))
                                 (go (max x (<us 1 + 1)) >us (x < <(<us) ? ([x (<(<us) - 1)] . acc) acc)))
                (go (t 'first) us ()))
   gpt-aliases [["linux" "0FC63DAF-8483-4772-8E79-3D69D8477DE4"] ["swap" "0657FD6D-A4AB-43C4-84E5-0933C84B4F4F"]
                ["home" "933AC7E1-2EB4-4F13-B844-0E14E2AEF915"] ["uefi" "C12A7328-F81F-11D2-BA4B-00A0C93EC93B"]
                ["raid" "A19D880F-05FC-4D3B-A006-743F0F84911E"] ["lvm" "E6D6D379-F507-44C2-A23C-238F2A3DF928"]
                ["xbootldr" "BC13C2FF-59E6-4262-A352-B275FD6F7172"]]
   dos-aliases [["linux" "83"] ["swap" "82"] ["extended" "05"] ["uefi" "EF"] ["raid" "FD"] ["lvm" "8E"] ["linuxex" "85"]]
   (alias-text l) (join "" (map (a \ "   " + rpad 15 <a + "- " + a 1 + "\n") l))
   ; l: gpt a numbered list, dos four columns down as fdisk lays them
   (types-text g)
    (? g (join "" (map (i \ gpt-list i @ [u nm] (pad 3 (show (i + 1)) + " " + rpad 30 nm + " " + u + "\n")) ^#gpt-list)
          + "\nAliases:\n" + alias-text gpt-aliases)
       (: n #dos-list
          ls (foldl (a \ i \ a + [(a (i - 1) + (n + 3 - i) // 4)]) [((n + 3) // 4)] [1 2 3])
          bs [0 (ls 0) (ls 1) (ls 2)]
          (cell k) (dos-list k @ [v nm] (lower (zpad 2 (radix v 16)) + " " + rpad 15 (snip nm 0 (min 15 #nm))))
          (row r) (: (go c acc) (? (c < 4 && bs c + r < ls c) (go (c + 1) (cell (bs c + r) . acc)) (join "  " (rev acc)))
                     (go 0 ()))
          (join "" (map (r \ "\n" + row r) ^(ls 0)) + "\n\nAliases:\n" + alias-text dos-aliases)))

   ; stdin a line at a time, the bytes after it held in r; () at the end
   (line-in r) (: h (r 'h) i (subidx h 10 0)
                  (? (0 <= i) (pin r 'h (snip h (i + 1) #h), snip h 0 i)
                     (see in @ -1 (pin r 'h "", 0 < #h ? h ())
                               c (unsee in c, pin r 'h (h + chug in), line-in r))))
   ; an answer: a line after the prompt, stripped; the end of stdin leaves
   (fd-ask st pr) (: _ (say out pr, flush out) l (line-in (st 'rd))
                     (string? l ? (strip l) (scare 'fd-eof 0)))
   ; a number in ok, or nothing for d
   (fd-num st pr ok d) (fd-ask st pr @ a (? (a = "") d (dig? a && ok (read a)) (read a)
                                            (say out "Value out of range.\n", fd-num st pr ok d)))
   (fd-part st n) <(filter (q \ q 'n = n) (st 't 'parts))
   ; a message after a command's answers; once a partition number was asked, a blank line first
   (fd-say st m) (say out ((st 'nl ? "\n" "") + m))
   (ins q l) (? (atom? l) [q] (q 'n < <l 'n) (q . l) (<l . ins q >l))
   ; a partition to act on: the only one, else asked for, the highest offered; 0 when none
   (fd-pick st) (: ns (map (q \ q 'n) (st 't 'parts)) hi <(rev ns)
                   (? (atom? ns) (say out "No partition is defined yet!\n", 0)
                      (atom? >ns) (say out "Selected partition \(hi)\n", hi)
                      (fd-num st "Partition number (\(runs ns), default \(hi)): " (n \ elem n ns) hi @ n (pin st 'nl 1, n))))
   (fd-label st g)
    (: total (st 'total)
       t (g ? {'label "gpt" 'id (uuid4 ()) 'first grain 'last (total - 34) 'len 128 'parts ()}
              {'label "dos" 'id (rdle (uread-at "/dev/urandom" 0 4 @ x (x 1)) 0 4) 'first grain
               'last (min (total - 1) 4294967295) 'len 4 'parts ()})
       _ (pin st 't t)
       b (total * 512)
       _ (!g && 2199023255040 < b ? (say out "The size of this disk is \(human-i b) (\(b) bytes). DOS partition table format cannot be used on drives for volumes larger than 2199023255040 bytes for 512-byte sectors. Use GUID partition table format (GPT).\n\n") 0)
       _ (say out (label-said t))
       w (st 'was)
       (w && w != t 'label ? (say out "The device contains a '\(w)' signature in the first sector; it will not be wiped unless you create a new partition table. Alternatively, use wipefs(8).\n") 0))

   ; a dos partition fdisk leaves as it is: a logical, or an extended holding logicals; the why, or ()
   (fd-held st q)
    (: ps (st 't 'parts)
       (? (st 't 'label != "dos") ()
          (4 < q 'n) "Partition \(q 'n) is a logical partition; changing those is not laid here.\n"
          (elem (q 'type) ext-types && any (r \ 4 < r 'n) ps) "Partition \(q 'n) holds logical partitions; changing it is not laid here.\n"
          ()))
   ; n: dos asks primary or extended first; a size given is laid exactly
   (fd-select st ps)
    (: x #(filter (q \ q 'n <= 4 && elem (q 'type) ext-types) ps)
       k (#(filter (q \ q 'n <= 4) ps) - x)
       kinds ("   p   primary (\(k) primary, \(x) extended, \(4 - k - x) free)\n"
              + (0 < x ? "   l   logical (numbered from 5)\n" "   e   extended (container for logical partitions)\n"))
       _ (say out ("Partition type\n" + kinds))
       (go _) (fd-ask st "Select (default p): " @ "" (say out "\nUsing default response p.\n", 1)
                                                  "p" 1
                                                  "e" (say out "Extended partitions are not laid here.\n", 0)
                                                  "l" (say out "Logical partitions are not laid here.\n", 0)
                                                  _ (say out ("Value out of range.\n" + kinds), go 0))
       (go 0))
   ; the first sector, from the free runs fs: any free sector, the first aligned one offered;
   ; a taken one moves the offer past its partition
   (fd-first st fs)
    (: ok (filter (r \ align <r <= r 1) fs)
       (? (atom? ok) ()
          (: lo <(<fs) hi (<(rev fs) 1) d (align <(<ok))
             a (fd-num st "First sector (\(lo)-\(hi), default \(d)): " (x \ lo <= x <= hi) d)
             in (filter (r \ <r <= a <= r 1) fs)
             (? (two? in) [a (<in 1)]
                (: q (filter (q \ q 'start <= a < q 'start + q 'size) (st 't 'parts))
                   nx (two? q ? (<q 'start + <q 'size) (a + 1))
                   _ (fd-say st "Sector \(a) is already allocated.\n")
                   (fd-first st (map (r \ [(max nx <r) (r 1)]) (filter (r \ nx <= r 1) fs))))))))
   ; a last sector: nothing for the default, N, +N sectors more, +size, or -size short of the end
   (fd-end a s re d)
    (: unit (0 < #a && !(48 <= a (#a - 1) <= 57))
       (? (a = "") d
          (a 0 = 43) (size-of a @ v (v = () ? () (unit ? (s + v - 1) (s + v))))
          (a 0 = 45) (size-of (snip a 1 #a) @ v (v = () ? () (unit ? (align (re - v + 1) - 1) (re - v))))
          (dig? a) (read a)
          ()))
   (fd-last st g s re)
    (: d (g ? ((re + 1) // grain * grain - 1 @ a (s < a ? a re)) re)
       pr "Last sector, +/-sectors or +/-size{K,M,G,T,P} (\(s)-\(re), default \(d)): "
       (go _) (fd-end (fd-ask st pr) s re d @ e (charm? e && s <= e <= re ? e (say out "Value out of range.\n", go 0)))
       (go 0))
   (fd-new st)
    (: t (st 't) g (t 'label = "gpt")
       used (map (q \ q 'n) (t 'parts))
       ns (filter (n \ !(elem n used)) (map (+ 1) ^(t 'len)))
       fs (filter (r \ align <r <= r 1) (frees t))
       (? (atom? ns) (say out (? g "No free partition numbers.\n"
                                 (any (q \ elem (q 'type) ext-types) (t 'parts)) "All primary partitions are in use.\nLogical partitions are not laid here.\n"
                                 "To create more partitions, first replace a primary with an extended partition.\n"))
          (atom? fs) (say out (g ? "No free sectors available.\n" "\nAll space for primary partitions is in use.\n"))
          (!g && !(fd-select st (t 'parts))) 0
          (: n (fd-num st "Partition number (\(runs ns), default \(<ns)): " (n \ elem n ns) <ns)
             _ (pin st 'nl 1)
             se (fd-first st (frees t))
             (? (atom? se) 0
                (: e (fd-last st g <se (se 1))
                   q {'n n 'start <se 'size (e - <se + 1) 'type (g ? (gpt-types "L") 0x83) 'boot 0
                      'uuid (g ? (uuid4 ()) ()) 'name "" 'attrs 0}
                   _ (pin t 'parts (ins q (t 'parts)))
                   (fd-say st (part-said t q)))))))
   (fd-del st) (fd-pick st @ n (n = 0 ? 0 (: t (st 't) h (fd-held st (fd-part st n))
                 (? h (fd-say st h)
                    (pin t 'parts (filter (q \ q 'n != n) (t 'parts)), fd-say st "Partition \(n) has been deleted.\n")))))
   ; t: a type by its number in l, an alias, or a guid (gpt) or hex code (dos); () asks again
   (type-of g a)
    (? g (? (dig? a) (read a @ k (1 <= k <= #gpt-list ? (upper <(gpt-list (k - 1))) ()))
            (gpt-types a || gpt-types (lower a) || (guid? a ? (upper a) ())))
       (dos-types a || dos-types (lower a) || hexv a @ v
        (? !(charm? v && v < 256) ()
           (elem v ext-types) (say out "Extended partitions are not laid here.\n", ())
           v)))
   (fd-type st)
    (: t (st 't) g (t 'label = "gpt") n (fd-pick st)
       (? (n = 0) 0
          (fd-held st (fd-part st n)) (fd-say st (fd-held st (fd-part st n)))
          (: q (fd-part st n) old (type-name t q)
             pr (g ? "Partition type or alias (type L to list all): " "Hex code or alias (type L to list all): ")
             (go _) (fd-ask st pr @ a
                      (? (a = "") (fd-say st "Type of partition \(n) is unchanged: \(old).\n")
                         (a = "L" || a = "l") (say out (types-text g), go 0)
                         (type-of g a @ v
                          (? (v = ()) (say out "Failed to parse '\(a)' partition type.\n", go 0)
                             (: _ (!g && v = 0 ? (say out "Type 0 means free space to many systems. Having partitions of type 0 is probably unwise.\n") 0)
                                _ (pin q 'type v)
                                (fd-say st "Changed type of partition '\(old)' to '\(type-name t q)'.\n"))))))
             (go 0))))
   (fd-boot st)
    (? (st 't 'label = "gpt") (say out "a: unknown command\n")
       (fd-pick st @ n (n = 0 ? 0 (: q (fd-part st n) on !(q 'boot) w (on ? "enabled" "disabled")
                                    (? (4 < n) (fd-say st (fd-held st q))
                                       (pin q 'boot (on ? 1 0), fd-say st "The bootable flag on partition \(n) is \(w) now.\n"))))))
   (fd-info st)
    (: t (st 't) g (t 'label = "gpt") n (fd-pick st)
       (? (n = 0) 0
          (: q (fd-part st n) s (q 'start) e (s + q 'size - 1)
             (chs3 x) (: c (x // 16065) r (x % 16065) "\(c)/\(r // 63)/\(r % 63 + 1)")
             top [["Device" (pname (st 'dev) n)]]
             mid [["Start" (show s)] ["End" (show e)] ["Sectors" (show (q 'size))]]
             rows (g ? (top + mid + [["Size" (human (q 'size * 512))] ["Type" (type-name t q)] ["Type-UUID" (q 'type)] ["UUID" (q 'uuid)]]
                        + (0 < #(q 'name) ? [["Name" (q 'name)]] ()) + (0 < q 'attrs ? [["Attrs" (attrs-text (q 'attrs))]] ()))
                       (top + (q 'boot ? [["Boot" "*"]] ()) + mid
                        + [["Cylinders" (show (e // 16065 - s // 16065 + 1))] ["Size" (human (q 'size * 512))]
                           ["Id" (lower (radix (q 'type) 16))] ["Type" (type-name t q)] ["Start-C/H/S" (chs3 s)] ["End-C/H/S" (chs3 e)]]
                        + (q 'boot ? [["Attrs" "80"]] ())))
             (fd-say st (join "" (map (r \ pad 15 <r + ": " + r 1 + "\n") rows))))))
   ; F: the free runs a partition could start in, from their aligned sector
   (fd-free st)
    (: rs (map (r \ [(align <r) (r 1)]) (filter (r \ grain <= r 1 - align <r + 1) (frees (st 't))))
       (len r) (r 1 - <r + 1)
       _ (say out (join "\n" (disk-head "Unpartitioned space" (st 'dev) (foldl (a \ r \ a + len r) 0 rs)) + "\n"))
       (two? rs ? (say out ("\n" + join "\n" (grid ["Start" "End" "Sectors" "Size"] [1 1 1 1] [5 5 5 5]
                                               (map (r \ [(show <r) (show (r 1)) (show (len r)) (human (len r * 512))]) rs)) + "\n")) 0))
   ; I and O: the table from an sfdisk script, or to one
   (fd-file st) (fd-ask st "\nEnter script file name: " @ f (say out "\n", f))
   (label-said t) (t 'label = "gpt" ? "Created a new GPT disklabel (GUID: \(t 'id)).\n"
                     ("Created a new DOS (MBR) disklabel with disk identifier 0x" + lower (hexs (t 'id) 8) + ".\n"))
   (part-said t q) "Created a new partition \(q 'n) of type '\(type-name t q)' and of size \(human-i (q 'size * 512)).\n"
   (fd-load st) (: f (fd-file st)
                   (uread f @ r (? !(two? r) (say out "Cannot open \(f).\n")
                                 (trap (_ \ (: s (parse-script (r 1)) (lay <s (s 1) (st 'total)))) 0
                                       (a \ b \ (a = 'leave ? () (scare a b))) @ tb
                                  (tb ? (pin st 't tb, say out (label-said tb + join "" (map (part-said tb) (tb 'parts))
                                                                + "Script successfully applied.\n")) 0)))))
   (fd-save st) (: f (fd-file st)
                   (uwrite f (dump-text (st 't) (st 'dev)) ? (say out "Script successfully saved.\n") (say out "Cannot open \(f).\n")))
   (fd-write st) (: d (st 'dev)
                    _ (write-table d (st 't) (st 'total))
                    _ (say out ((st 'was = "gpt" && st 't 'label = "dos" || st 't 'fixed ? "\n" "") + "The partition table has been altered.\n"))
                    (stat d @ s (two? s && <s = 0 ? (say out "Calling ioctl() to re-read partition table.\n", reread d, say out "Syncing disks.\n") (say out "\n"))))
   (fd-menu g) (say out (join "\n" (["" "Help:" ""] + (g ? () ["  DOS (MBR)" "   a   toggle a bootable flag" ""])
                   + ["  Generic" "   d   delete a partition" "   F   list free unpartitioned space" "   l   list known partition types"
                      "   n   add a new partition" "   p   print the partition table" "   t   change a partition type"
                      "   i   print information about a partition" "" "  Misc" "   m   print this menu" ""
                      "  Script" "   I   load disk layout from sfdisk script file" "   O   dump disk layout to sfdisk script file" ""
                      "  Save & Exit" "   w   write table to disk and exit" "   q   quit without saving changes" ""
                      "  Create a new label" "   g   create a new empty GPT partition table"
                      "   o   create a new empty MBR (DOS) partition table" "" ""])))
   (fd-loop st)
    (: _ (pin st 'nl 0)
       c (fd-ask st ((st 'cut ? "" "\n") + "Command (m for help): "))
       _ (pin st 'cut 0)
       g (st 't 'label = "gpt")
       (? (c = "") (say out "\n", fd-loop st)
          (c 0 = 113) (say out "\n")
          (c 0 = 119) (fd-write st)
          (: _ (trap (_ \ (c 0 @ 109 (fd-menu g) 112 (say out (list-text (st 't) (st 'dev) (st 'total))) 110 (fd-new st)
                                100 (fd-del st) 116 (fd-type st) 97 (fd-boot st) 108 (say out (types-text g))
                                111 (fd-label st 0) 103 (fd-label st 1) 70 (fd-free st) 105 (fd-info st)
                                73 (fd-load st) 79 (fd-save st)
                                k (say out (string k + ": unknown command\n")))) 0
                     (a \ b \ (a = 'fd-eof ? (say out "\n", pin st 'cut 1) (scare a b))))
             (fd-loop st))))
   (fd-main as)
    (: t {}
       o (uoptp as t () () {"list" 108})
       _ (pin whom 'nm "fdisk")
       un (uoptun t '(108))
       _ (un ? (udie 2 ("fdisk: unknown option -" + string un + "\n" + fd-usage)) 0)
       ops (o 2)
       _ (two? ops ? 0 (udie 2 fd-usage))
       (? (t 108) (: _ (say out (join "\n\n" (map (d \ read-table d @ r (r ? (list-text r d (dev-bytes d // 512)) (oops "\(d): no partition table"))) ops))) 0)
          (: dev <ops total (dev-bytes dev // 512)
             _ (total < 64 ? (oops "\(dev): \(total) sectors is too small for a table") 0)
             st {'dev dev 'total total 'rd {'h ""}}
             _ (say out "\nWelcome to fdisk (love).\nChanges will remain in memory only, until you decide to write them.\nBe careful before using the write command.\n\n")
             r (read-table dev)
             _ (pin st 'was (r ? (r 'label) ()))
             _ (? r (pin st 't (r 'label = "gpt" ? r (pins r 'first grain 'last (min (total - 1) 4294967295) 'len 4)))
                  (say out "Device does not contain a recognized partition table.\n", fd-label st 0))
             _ (trap (_ \ fd-loop st) 0 (a \ b \ (a = 'fd-eof ? (say out "\n") (scare a b))))
             (flush out, 0))))

   (sf-main as)
    (: t {}
       o (uoptp as t () () {"dump" 100 "list" 108 "no-act" 110 "quiet" 113})
       un (uoptun t '(100 108 110 113))
       _ (un ? (udie 2 ("sfdisk: unknown option -" + string un + "\n" + sf-usage)) 0)
       ops (o 2)
       _ (two? ops ? 0 (udie 2 sf-usage))
       dev <ops
       total (dev-bytes dev // 512)
       _ (total < 64 ? (oops "\(dev): \(total) sectors is too small for a table") 0)
       (? (t 100) (read-table dev @ r (r ? (say out (dump-text r dev), 0) (oops "\(dev): no partition table")))
          (t 108) (: _ (say out (join "\n\n" (map (d \ read-table d @ r (r ? (list-text r d (dev-bytes d // 512)) (oops "\(d): no partition table"))) ops))) 0)
          (: s (parse-script (slurp in + ""))
             tb (lay <s (s 1) total)
             _ (t 110 ? 0 (write-table dev tb total, reread dev))
             (t 113 && !(t 110) ? 0 (say out (dump-text tb dev))), 0))))

; the seats, their own form so the binder above stays body-less: fire sf-main or fd-main
; iff `sfdisk` or `fdisk` is the program word; a raise off /love runs it by name
(: door (udoor 'sfdisk (urun sf-main) sf-usage 1 1)
   _ (cite 'verbs 'enlist 'sfdisk door ())
   s (cite 'verbs 'fire ["sfdisk"])
   _ (two? s ? (quit (door >s)) 0)
   fdoor (udoor 'fdisk (urun fd-main) fd-usage 1 1)
   _ (cite 'verbs 'enlist 'fdisk fdoor ())
   s2 (cite 'verbs 'fire ["fdisk"])
   (two? s2 ? (quit (fdoor >s2))))
) ; module sfdisk
