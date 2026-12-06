#!/bin/sh
# test/gate/sfdisk.sh -- `love sfdisk` and `love fdisk`, the carried unit raised off /love, on sparse
# images: dumps and listings as util-linux prints them, a dump laid back to the same bytes, refusals,
# fdisk's keystrokes as the docs type them, a damaged gpt read from its other half and laid again;
# and where util-linux is on the box, the same script or keystrokes through both to the same
# table and the same words. takes the love binary.
set -u
love=${1:-out/love}
case $love in /*) ;; *) love=$PWD/$love ;; esac   # the checks run in a scratch dir
w=$(mktemp -d) || exit 1
trap 'rm -rf "$w"' EXIT
cd "$w" || exit 1
fail() { echo "FAIL sfdisk: $*"; exit 1; }
img() { rm -f "$1"; truncate -s "$2" "$1" || fail "truncate $1"; }
ends() { { head -c 1048576 "$1"; tail -c 1048576 "$1"; } | sha256sum; }
G='label: gpt\nlabel-id: 11111111-2222-3333-4444-555555555555\n'
U1='uuid=AAAAAAAA-0000-0000-0000-000000000001'; U2='uuid=AAAAAAAA-0000-0000-0000-000000000002'
U3='uuid=AAAAAAAA-0000-0000-0000-000000000003'
gpt1="${G}start=2048, size=40960, type=U, $U1, name=\"boot\"\nsize=+, type=L, $U2, name=\"root\"\n"
pi='label: dos\nlabel-id: 0xabcdef01\nstart=8192, size=512M, type=c, bootable\nstart=1056768, type=83\n'

# a gpt and a pi's card, laid and dumped
img g.img 64M
printf "$gpt1" | "$love" sfdisk -q g.img || fail "laying a gpt answered $?"
[ "$("$love" sfdisk -d g.img)" = "label: gpt
label-id: 11111111-2222-3333-4444-555555555555
device: g.img
unit: sectors
first-lba: 2048
last-lba: 131038
sector-size: 512

g.img1 : start=        2048, size=       40960, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, uuid=AAAAAAAA-0000-0000-0000-000000000001, name=\"boot\"
g.img2 : start=       43008, size=       86016, type=0FC63DAF-8483-4772-8E79-3D69D8477DE4, uuid=AAAAAAAA-0000-0000-0000-000000000002, name=\"root\"" ] \
  || fail "the gpt's dump: $("$love" sfdisk -d g.img)"
img p.img 16G
printf "$pi" | "$love" sfdisk -q p.img || fail "laying a dos table answered $?"
[ "$("$love" sfdisk -d p.img)" = "label: dos
label-id: 0xabcdef01
device: p.img
unit: sectors
sector-size: 512

p.img1 : start=        8192, size=     1048576, type=c, bootable
p.img2 : start=     1056768, size=    32497664, type=83" ] || fail "the dos dump: $("$love" sfdisk -d p.img)"
# the entries as the card holds them: chs as 255/63, and 1023/254/63 past cylinder 1023
[ "$(od -An -tx1 -j 446 -N 32 p.img | tr -d ' \n')" = "808203000cc70641002000000000100000c7074183feffff0020100000e0ef01" ] || fail "the entries: $(od -An -tx1 -j 446 -N 32 p.img)"
"$love" sfdisk -l p.img | grep -q '^p.img1 *\* *8192 *1056767 *1048576 *512M  c W95 FAT32 (LBA)$' || fail "the listing: $("$love" sfdisk -l p.img)"

# fdisk: a pi's card as the docs type it, and a gpt by type number
keys() { printf "$2" | "$love" fdisk "$1" > "$1.out" 2>&1 || fail "fdisk $1 answered $?"; }
parts() { "$love" sfdisk -d "$1" 2> /dev/null | sed -n '/^[^ ]* : /{s/^[^ ]* : //;s/, uuid=[^,]*//;p;}'; }
img f.img 64M
keys f.img 'o\nn\np\n1\n\n+20M\nt\nc\na\nn\np\n2\n\n\nw\n'
[ "$(parts f.img)" = "start=        2048, size=       40960, type=c, bootable
start=       43008, size=       88064, type=83" ] || fail "fdisk's dos table: $(parts f.img)"
grep -q "^Created a new partition 2 of type 'Linux' and of size 43 MiB\.$" f.img.out || fail "fdisk's words: $(cat f.img.out)"
img h.img 64M
keys h.img 'g\nn\n\n\n+20M\nt\n1\nn\n\n\n\nt\n2\n19\nw\n'
[ "$(parts h.img)" = "start=        2048, size=       40960, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B
start=       43008, size=       86016, type=0657FD6D-A4AB-43C4-84E5-0933C84B4F4F" ] || fail "fdisk's gpt: $(parts h.img)"
# q, and the end of the keys, leave the disk as it was
img z.img 64M
keys z.img 'o\nn\n\n\n\n\nq\n'
keys z.img 'g\nn\n\n'
[ -z "$(tr -d '\0' < z.img | head -c 1)" ] || fail "fdisk wrote without w"

# a damaged gpt: either half read from the other, said, and w lays both again
for at in 542 1034 67108382 67091998; do
  cp g.img d.img; printf XX | dd of=d.img bs=1 seek=$at conv=notrunc 2> /dev/null
  "$love" sfdisk -d d.img 2> d.err | sed '3d; s/^[^ ]* :/P :/' > d.dump
  "$love" sfdisk -d g.img | sed '3d; s/^[^ ]* :/P :/' | cmp -s - d.dump || fail "the gpt damaged at byte $at read otherwise"
  grep -q 'GPT table is corrupt, but the .* appears OK, so that will be used\.$' d.err || fail "the gpt damaged at byte $at was not said"
  keys d.img 'w\n'
  [ "$(ends d.img)" = "$(ends g.img)" ] || fail "fdisk's w left the gpt damaged at byte $at other than it was"
done

# a dump lays the bytes it came from
for i in g:64M p:16G; do
  sz=${i#*:}; i=${i%%:*}
  img r.img $sz
  "$love" sfdisk -d $i.img | "$love" sfdisk -q r.img || fail "laying $i's dump answered $?"
  [ "$(ends r.img)" = "$(ends $i.img)" ] || fail "$i's dump laid other bytes"
done
# -n writes nothing
img n.img 64M
printf "$gpt1" | "$love" sfdisk -n n.img > /dev/null || fail "-n answered $?"
[ -z "$(tr -d '\0' < n.img | head -c 1)" ] || fail "-n wrote"

# refusals: each answers 1 and leaves the disk as it was
for sc in 'label: dos\nsize=1M\nsize=1M\nsize=1M\nsize=1M\nsize=1M\n' 'label: dos\nstart=2048, size=10M\nstart=4096, size=1M\n' \
          'label: gpt\ntype=Q\n' 'label: gpt\nstart=200000\n' 'label: dos\nsize=1Q\n' 'label: zfs\n'; do
  img e.img 64M
  printf "$sc" | "$love" sfdisk -q e.img 2> e.err; rc=$?
  [ $rc = 1 ] || fail "a refused script answered $rc: $sc"
  [ -z "$(tr -d '\0' < e.img | head -c 1)" ] || fail "a refused script wrote: $sc"
done
"$love" sfdisk -x g.img > /dev/null 2>&1; [ $? = 2 ] || fail "a bad option answered other than 2"

# against util-linux: the same script through both, the same bytes
if command -v sfdisk > /dev/null 2>&1; then
  both() {   # NAME SIZE SCRIPT [BASE]
    if [ $# = 4 ]; then cp "$4" "$1.a"; cp "$4" "$1.b"; else img "$1.a" "$2"; img "$1.b" "$2"; fi
    printf "$3" | sfdisk -q "$1.a" > /dev/null 2>&1 || fail "$1: util-linux sfdisk refused it"
    printf "$3" | "$love" sfdisk -q "$1.b" || fail "$1: love sfdisk answered $?"
    [ "$(ends $1.a)" = "$(ends $1.b)" ] || fail "$1: other bytes than util-linux sfdisk's"
  }
  both gpt1 64M "$gpt1"
  both pi 16G "$pi"
  both bare 64M 'label: dos\nlabel-id: 0x1\n,20M,c,*\n,,L\n'
  both attrs 64M "${G}size=10M, type=L, $U1, attrs=\"RequiredPartition LegacyBIOSBootable GUID:63\"\ntype=S, $U2\n"
  both gap 64M "${G}start=20480, size=10M, type=L, $U1\nsize=5M, type=L, $U2\nsize=12M, type=L, $U3\n"
  both follow 64M "${G}start=20480, size=10M, $U1\n$U2\nsize=1M, $U3\n"
  both dosgap 64M 'label: dos\nlabel-id: 0x9\nstart=8192, size=10M\nsize=5M\nsize=1M\n'
  both tlen 64M "${G}table-length: 8\nfirst-lba: 34\nstart=34, size=1000, type=L, $U1\n"
  both units 2G 'label: dos\nlabel-id: 0x7\nsize=1MiB\nsize=3M\nsize=1G\nsize=2048\n'
  both big 3T "${G}size=1T, $U1\n$U2\n"
  # boot code before the table: kept under a new dos table and under gpt's protective mbr
  img c.img 64M; printf 'label: dos\nlabel-id: 0x3\ntype=c\n' | sfdisk -q c.img > /dev/null 2>&1
  { head -c 440 /dev/urandom; tail -c +441 c.img; } > code.img
  both keepcode 64M 'label: dos\nlabel-id: 0x5\ntype=83\n' code.img
  both gptoverdos 64M "${G}type=L, $U1\n" code.img
  both dosovergpt 64M 'label: dos\nlabel-id: 0x6\ntype=c\n' gpt1.a
  # the listings, one disk and three
  for i in pi gpt1 attrs tlen dosgap; do
    [ "$(sfdisk -l $i.a)" = "$("$love" sfdisk -l $i.a)" ] || fail "$i: a listing other than util-linux's"
  done
  [ "$(fdisk -l pi.a gpt1.a dosgap.a)" = "$("$love" fdisk -l pi.a gpt1.a dosgap.a)" ] || fail "three disks listed other than util-linux's"
  # fdisk: the same keystrokes, the same table and words; ids are drawn, so masked
  mask() { sed -E 's/0x[0-9a-f]{8}/0xID/g; s/[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}/GUID/g; s/util-linux [0-9.]*/love/'; }
  fd2() {   # NAME SIZE KEYS [BASE]
    if [ $# = 4 ]; then cp "$4" "$1.a"; cp "$4" "$1.b"; else img "$1.a" "$2"; img "$1.b" "$2"; fi
    printf "$3" | fdisk "$1.a" 2>&1 | sed "s/$1\.a/D/g" | mask > "$1.ta"
    printf "$3" | "$love" fdisk "$1.b" 2>&1 | sed "s/$1\.b/D/g" | mask > "$1.tb"
    cmp -s "$1.ta" "$1.tb" || fail "$1: fdisk's words other than util-linux's: $(diff "$1.ta" "$1.tb" | head -6)"
    [ "$(parts $1.a)" = "$(parts $1.b)" ] || fail "$1: fdisk laid another table than util-linux's"
  }
  fd2 fpi 64M 'o\nn\np\n1\n\n+20M\nt\nc\na\nn\np\n2\n\n\np\nw\n'
  fd2 fgpt 2G 'g\nn\n\n\n+512M\nt\n1\nn\n\n\n+1G\nt\n2\n19\nn\n\n\n\nt\n3\n23\np\ni\n2\nF\nw\n'
  fd2 fsizes 64M 'g\nn\n\n\n+1000\nn\n\n\n40000\nn\n\n\n-10M\np\nw\n'
  fd2 fbusy 64M 'o\nn\np\n1\n8192\n+1M\nn\np\n2\n9000\n\n+1M\nn\np\n\n\n\np\nw\n'
  fd2 fdel 64M 'o\nn\np\n\n\n+10M\nn\np\n\n\n+10M\nd\n2\nF\ni\nn\np\n\n\n\nw\n'
  fd2 fopen 16G 'p\nd\n1\nn\np\n\n\n+100M\nt\n2\nL\nb\np\nw\n' pi.a
  fd2 fattrs 64M 'p\ni\n1\nt\n1\n4\nd\n2\nn\n\n\n\np\nw\n' attrs.a
  fd2 frelabel 64M 'o\nw\n' gpt1.a
  fd2 fodd 67506688 'g\nn\n\n\n+5M\nn\n\n\n\nF\nw\n'
  fd2 feof 64M 'o\nn\np\n'
  cp g.img d.img; printf XX | dd of=d.img bs=1 seek=542 conv=notrunc 2> /dev/null
  fd2 fdamaged 64M 'w\n' d.img
  # an extended partition and its logicals: read through the chain, listed and dumped as util-linux
  # does, left as they are by fdisk, kept whole by a write
  img x.img 64M
  printf 'label: dos\nlabel-id: 0x5\nsize=10M,type=83\ntype=5\nsize=10M,type=83\nsize=10M,type=82\n' | sfdisk -q x.img
  [ "$(sfdisk -d x.img)" = "$("$love" sfdisk -d x.img)" ] || fail "logicals dumped other than util-linux's"
  [ "$(sfdisk -l x.img)" = "$("$love" sfdisk -l x.img)" ] || fail "logicals listed other than util-linux's"
  cp x.img xw.img
  keys xw.img 'd\n2\nd\n5\nt\n6\na\n5\nt\n1\nc\nw\n'
  [ $(grep -c 'is a logical partition\|holds logical partitions' xw.img.out) = 4 ] || fail "fdisk changed a logical: $(cat xw.img.out)"
  [ "$(sfdisk -d xw.img | grep -E '^xw.img[256] :')" = "$(sfdisk -d x.img | grep -E '^x.img[256] :' | sed 's/^x\.img/xw.img/')" ] || fail "a write lost the logicals"
  img f4.img 64M; printf 'label: dos\nsize=5M\nsize=5M\nsize=5M\nsize=5M\n' | sfdisk -q f4.img
  fd2 ffull 64M 'n\nq\n' f4.img
  echo "sfdisk: love sfdisk and fdisk raised off /love; dumps, listings, round trips, refusals and gpt repair hold; 13 scripts lay util-linux sfdisk's bytes, 12 keystroke runs util-linux fdisk's table and words, logicals read and kept"
else
  echo "sfdisk: love sfdisk and fdisk raised off /love; dumps, listings, round trips, refusals and gpt repair hold (no util-linux here to compare)"
fi
