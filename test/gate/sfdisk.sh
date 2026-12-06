#!/bin/sh
# test/gate/sfdisk.sh -- `love sfdisk`, the carried unit raised off /love, on sparse images: its
# dumps as sfdisk prints them, a dump laid back to the same bytes, its refusals, and where util-linux
# sfdisk is on the box, the same script through both to the same bytes. takes the love binary.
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
"$love" sfdisk -l p.img | grep -q '^p.img1 *\* *8192 *1056767 *1048576 *512M W95 FAT32 (LBA)$' || fail "the listing: $("$love" sfdisk -l p.img)"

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
  echo "sfdisk: love sfdisk raised off /love; dumps, round trips and refusals hold, and 13 scripts lay util-linux sfdisk's bytes"
else
  echo "sfdisk: love sfdisk raised off /love; dumps, round trips and refusals hold (no util-linux sfdisk here to compare)"
fi
