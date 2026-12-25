#!/bin/sh
# test/kore/fs.sh -- the fs tools, and the lane where an effect nif answers -errno
. "$(dirname "$0")/common.sh"

P=$ho/.fsplay
rm -rf "$P"; mkdir "$P"
korerun mkdir -p "$P/a/b/c" && [ -d "$P/a/b/c" ] || fail "kore mkdir -p"
printf 'hi there\n' > "$P/f1"
korerun cp "$P/f1" "$P/f2" && cmp -s "$P/f1" "$P/f2" || fail "kore cp"
korerun cp "$P/f1" "$P/a" && cmp -s "$P/f1" "$P/a/f1" || fail "kore cp into dir"
korerun cp -r "$P/a" "$P/copy" && cmp -s "$P/f1" "$P/copy/f1" && [ -d "$P/copy/b/c" ] || fail "kore cp -r"
korerun cp "$P/a" "$P/nope" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] && [ ! -e "$P/nope" ] || fail "kore cp of a dir without -r (rc $r)"
korerun mv "$P/f2" "$P/f3" && [ ! -e "$P/f2" ] && cmp -s "$P/f1" "$P/f3" || fail "kore mv"
# SRC.. DST: every source lands in the directory; a target that is not one refuses before anything moves
mkdir "$P/many"; printf 'two\n' > "$P/g2"
korerun cp "$P/f1" "$P/g2" "$P/many" && cmp -s "$P/f1" "$P/many/f1" && cmp -s "$P/g2" "$P/many/g2" \
  && [ "$(cat "$P/g2")" = two ] || fail "kore cp SRC.. DIR"
korerun cp "$P/f1" "$P/g2" "$P/f3" > /dev/null 2>&1; r=$?
[ $r -eq 1 ] && [ "$(cat "$P/g2")" = two ] || fail "kore cp SRC.. FILE must refuse (rc $r)"
korerun cp "$P/nosuch" "$P/g2" "$P/many/" > /dev/null 2>&1; r=$?
[ $r -eq 1 ] && [ -f "$P/many/g2" ] || fail "kore cp: a missing source costs the status, not the rest (rc $r)"
mkdir "$P/mdst"; printf 'a\n' > "$P/m1"; printf 'b\n' > "$P/m2"
korerun mv "$P/m1" "$P/m2" "$P/mdst" && [ -f "$P/mdst/m1" ] && [ -f "$P/mdst/m2" ] \
  && [ ! -e "$P/m1" ] && [ ! -e "$P/m2" ] || fail "kore mv SRC.. DIR"
printf 'c\n' > "$P/m3"; korerun mv "$P/m3" "$P/f3" "$P/f1" > /dev/null 2>&1; r=$?
[ $r -eq 1 ] && [ -f "$P/m3" ] && [ -f "$P/f3" ] || fail "kore mv SRC.. FILE must refuse (rc $r)"
korerun ln -s f1 "$P/l1" && [ "$(readlink "$P/l1")" = f1 ] || fail "kore ln -s"
korerun ln "$P/f1" "$P/h1" && [ "$P/h1" -ef "$P/f1" ] || fail "kore ln"
korerun touch "$P/new" "$P/.hidden" && [ -f "$P/new" ] && [ -f "$P/.hidden" ] || fail "kore touch"
korerun chmod 600 "$P/f1" && [ "$(stat -c %a "$P/f1")" = 600 ] || fail "kore chmod"
LC_ALL=C ls -1 "$P" > "$g"; korerun ls "$P" > "$o"; same "ls"
# -a carries . and .., -A leaves them out
LC_ALL=C ls -a -1 "$P" > "$g"; korerun ls -a "$P" > "$o"; same "ls -a"
LC_ALL=C ls -A -1 "$P" > "$g"; korerun ls -A "$P" > "$o"; same "ls -A"
[ "$(korerun pwd)" = "$(pwd)" ] || fail "kore pwd"
korerun rm "$P/f3" && [ ! -e "$P/f3" ] || fail "kore rm"
korerun rm -r "$P/a" && [ ! -e "$P/a" ] || fail "kore rm -r"
korerun mkdir "$P/empty" && korerun rmdir "$P/empty" && [ ! -e "$P/empty" ] || fail "kore rmdir"
korerun rm "$P/nope" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore rm miss exit"
korerun rm -f "$P/nope" > /dev/null 2>&1; r=$?; [ $r -eq 0 ] || fail "kore rm -f quiet"
# install lays parents and mode, cmp answers 0/1/2, readlink -f canonicalises
korerun install -D -m 644 "$P/f1" "$P/i/n/dst" && [ "$(stat -c %a "$P/i/n/dst")" = 644 ] \
  && cmp -s "$P/f1" "$P/i/n/dst" || fail "kore install -D -m"
korerun install -d "$P/i/d1/d2" && [ -d "$P/i/d1/d2" ] || fail "kore install -d"
korerun cmp -s "$P/f1" "$P/i/n/dst"; [ $? -eq 0 ] || fail "kore cmp same"
printf 'other\n' > "$P/i/o"
korerun cmp -s "$P/f1" "$P/i/o"; [ $? -eq 1 ] || fail "kore cmp differ"
korerun cmp -s "$P/f1" "$P/i/nope" 2> /dev/null; [ $? -eq 2 ] || fail "kore cmp trouble"
[ "$(korerun readlink "$P/l1")" = "$(readlink "$P/l1")" ] || fail "kore readlink"
ln -sf l1 "$P/l2"
[ "$(korerun readlink -f "$P/l2")" = "$(readlink -f "$P/l2")" ] || fail "kore readlink -f"
# realpath: a miss's message is gnu's too, and a missing last component still answers
for q in "$P/l2" "$P/../$(basename "$P")/f1" "$P/i/../i/n" "$P/nosuch"; do
  [ "$(korerun realpath "$q")" = "$(realpath "$q")" ] || fail "kore realpath $q"
done
korerun realpath "$P/nope/x" > "$o" 2> "$ho/.rp-e"; r=$?
realpath "$P/nope/x" > "$g" 2> "$ho/.rp-g"; rg=$?
[ $r -eq $rg ] && cmp -s "$ho/.rp-e" "$ho/.rp-g" || fail "kore realpath miss (rc $r vs $rg)"
[ "$(korerun realpath -m "$P/nope/x")" = "$(realpath -m "$P/nope/x")" ] || fail "kore realpath -m"
korerun realpath -e "$P/nosuch" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore realpath -e"
korerun link "$P/f1" "$P/hard1" && [ "$(stat -c %h "$P/hard1")" -ge 2 ] || fail "kore link"
korerun unlink "$P/hard1" && [ ! -e "$P/hard1" ] || fail "kore unlink"
korerun unlink "$P/hard1" 2>/dev/null; r=$?; [ $r -eq 1 ] || fail "kore unlink miss (rc $r)"
# the failure lane: () and -errno both net falsey, so a tool must ask the kind, not truth-test.
# one row per tool, since the mistake is per call site
korerun mkdir "$P/f1/x" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore mkdir under a file (rc $r)"
korerun rmdir "$P/nosuchdir" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore rmdir miss (rc $r)"
korerun chmod 600 "$P/nosuchfile" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore chmod miss (rc $r)"
korerun touch "$P/f1/x" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore touch under a file (rc $r)"
korerun ln -s a "$P/f1/x" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore ln -s under a file (rc $r)"
korerun link "$P/nosuchfile" "$P/n2" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore link miss (rc $r)"
korerun mv "$P/nosuchfile" "$P/n2" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore mv miss (rc $r)"
# mv across devices: rename answers -EXDEV and mv copies then unlinks. only where /tmp is its own fs
if [ "$(stat -c %d /tmp 2>/dev/null)" != "$(stat -c %d "$P" 2>/dev/null)" ]; then
  printf 'xdev\n' > /tmp/.kore-xdev
  chmod 640 /tmp/.kore-xdev; touch -d @1000000000 /tmp/.kore-xdev
  korerun mv /tmp/.kore-xdev "$P/xdev" && [ -f "$P/xdev" ] && [ ! -e /tmp/.kore-xdev ] \
    && [ "$(stat -c '%a %Y' "$P/xdev")" = "640 1000000000" ] || fail "kore mv cross-device"
  # a tree goes whole: times, a link as a link, a fifo unread
  X=$(mktemp -d /tmp/.kore-xdevXXXXXX); mkdir -p "$X/d/s"; printf 'f\n' > "$X/d/s/f"; ln -s s/f "$X/d/l"; mkfifo "$X/d/p"
  touch -d @1000000000 "$X/d/s/f" "$X/d/s" "$X/d"
  LOVE_NO_IMAGE= timeout 20 "$m" mv "$X/d" "$P/xtree" && [ ! -e "$X/d" ] && [ -p "$P/xtree/p" ] && [ "$(readlink "$P/xtree/l")" = s/f ] \
    && [ "$(stat -c %Y "$P/xtree" "$P/xtree/s" "$P/xtree/s/f" | sort -u)" = 1000000000 ] || fail "kore mv of a tree cross-device"
  # what is there is replaced, never written through; a directory that is not empty, or a file under one's name, stays
  printf 'keep\n' > "$P/xkeep"; ln -s xkeep "$P/xl"; printf 'new\n' > "$X/n"
  korerun mv "$X/n" "$P/xl" && [ ! -L "$P/xl" ] && [ "$(cat "$P/xkeep")" = keep ] && [ "$(cat "$P/xl")" = new ] || fail "kore mv cross-device onto a link"
  mkdir "$X/xtree" "$X/xkeep"; printf 'q\n' > "$X/xtree/q"
  korerun mv "$X/xtree" "$X/xkeep" "$P" > /dev/null 2>&1; r=$?
  [ $r -eq 1 ] && [ -f "$X/xtree/q" ] && [ -d "$X/xkeep" ] && [ -f "$P/xtree/s/f" ] && [ -f "$P/xkeep" ] || fail "kore mv cross-device onto what must stay (rc $r)"
  rm -r "$X"
fi
# cp -r of a directory into itself is refused, not chased
mkdir -p "$P/self/in"; korerun cp -r "$P/self" "$P/self/in/x" > /dev/null 2>&1; r=$?
[ $r -eq 1 ] && [ ! -e "$P/self/in/x" ] || fail "kore cp -r into itself (rc $r)"
# chgrp: a group we are in by name and number; an unknown name refuses before any file moves
printf 'g\n' > "$P/cg"
korerun chgrp "$(id -gn)" "$P/cg" && [ "$(stat -c %G "$P/cg")" = "$(id -gn)" ] || fail "kore chgrp NAME"
korerun chgrp -R "$(id -g)" "$P/many" || fail "kore chgrp -R GID"
korerun chgrp no-such-group-here "$P/cg" > /dev/null 2>&1; r=$?; [ $r -eq 1 ] || fail "kore chgrp bad group (rc $r)"
# test -ef/-nt/-ot, a missing file the older; answers spelled out, since `test` here may be kore's
T=$P/rel; mkdir "$T"; : > "$T/old"; sleep 1; printf 'a\n' > "$T/a"; printf 'b\n' > "$T/b"
ln "$T/a" "$T/h"; ln -s a "$T/s"
for c in "0 a -ef h" "0 a -ef s" "1 a -ef b" "1 a -ef none" "0 a -nt old" "1 old -nt a" \
         "0 a -nt none" "1 none -nt a" "0 old -ot a" "1 a -ot old" "0 none -ot a" \
         "1 a -ot none" "0 ! a -ef b" "0 -h s" "0 -L s" "1 -h a" "1 -h none" "0 -c /dev/null" \
         "1 -b /dev/null" "1 -p a" "1 -S a" "1 -u a" "1 -k a"; do
  (cd "$T" && eval "$K test ${c#? }"); k=$?
  [ "$k" = "${c%% *}" ] || fail "kore test ${c#? } (got $k, want ${c%% *})"
done
(cd "$T" && "$K" [ a -ef h ]) || fail "kore [ a -ef h ]"
# test's connectives: posix's word counts, the grammar past them, == < >, owner, group, -t
for c in "0 \\( x \\)" "1 \\( '' \\)" "0 ! ''" "1 ! x" "0 x -a y" "1 x -a ''" "0 '' -o y" \
         "0 ! \\( a = b \\)" "0 \\( a = a \\) -a \\( b = b \\)" "0 a = a -o b = c -a c = d" \
         "1 ! a = b -a c = d" "0 1 -eq 1 -a 2 -eq 3 -o 4 -eq 4" "0 a == a" "0 a \\< b" \
         "1 a \\> b" "0 -f a -a -s a" "1 -f old -a -s old" "1 -e none -o -d none" \
         "0 -O a" "0 -G a" "1 -O none" "1 -t 0" "1 -t 9" "2 -t x" "2 \\( x" "2 a = a -a"; do
  (cd "$T" && eval "$K test ${c#? }" < /dev/null); k=$?
  [ "$k" = "${c%% *}" ] || fail "kore test ${c#? } (got $k, want ${c%% *})"
done
# truncate: each size form against gnu where it has one; -c makes no file; refusals answer 1
T2=$HO/.trunc; rm -rf "$T2"; mkdir "$T2"
for v in "-s 5" "-s +5" "-s -3" "-s -100" "-s <4" "-s >40" "-s /5" "-s %5" "-s 2K" "-s 1KB" \
         "-r $T2/ref" "-r $T2/ref -s +2" "-o -s 1"; do
  printf 'hello world\n' > "$T2/f"; printf 0123456789 > "$T2/ref"
  korerun truncate $v "$T2/f" || fail "kore truncate $v"
  k=$(wc -c < "$T2/f")
  if command -v truncate >/dev/null 2>&1; then
    printf 'hello world\n' > "$T2/f"; truncate $v "$T2/f"
    [ "$k" -eq "$(wc -c < "$T2/f")" ] || fail "kore truncate $v vs GNU ($k)"
  fi
done
printf 'hello world\n' > "$T2/f"; korerun truncate -s %5 "$T2/f"; [ "$(wc -c < "$T2/f")" -eq 15 ] || fail "kore truncate -s %5"
korerun truncate -c -s 7 "$T2/none"; [ ! -e "$T2/none" ] || fail "kore truncate -c made a file"
korerun truncate -s 9 "$T2/new"; [ "$(wc -c < "$T2/new")" -eq 9 ] || fail "kore truncate made the file"
for v in "" "-s 5" "-s abc $T2/f" "-s /0 $T2/f" "-r $T2/ref -s 3 $T2/f"; do
  korerun truncate $v 2>/dev/null; r=$?; [ $r -eq 1 ] || fail "kore truncate $v is 1 (got $r)"
done
# pathchk: each mode's verdict, sentence and status against gnu
PC=$HO/.pathchk; rm -rf "$PC"; mkdir "$PC"; : > "$PC/f"
long=$(printf '%0300d' 0)
pc() { LC_ALL=C pathchk "$@" > "$g" 2>&1; rg=$?; korerun pathchk "$@" > "$o" 2>&1; ro=$?
       same "pathchk $*"; [ "$rg" -eq "$ro" ] || fail "kore pathchk $* exit ($ro vs $rg)"; }
if command -v pathchk >/dev/null 2>&1; then
  pc "$PC/f/x"; pc "$PC/nope/x"; pc "nope/x"; pc "$long"; pc "nope/$long"; pc ""
  pc -p 'a b/c'; pc -p xxxxxxxxxxxxxxxxxxxx; pc -p ''; pc -p "a'b"; pc -p "$(printf 'x\303\251')"
  pc -p "$(printf '%0300d' 0 | sed 's/0000000000/abcdefghi\//g')"
  pc -P -- -x ''; pc -P a//b a/-b; pc -P -; pc --portability /a/b; pc -pP ok/name; pc; pc -q
fi
# mountpoint: util-linux's verdicts off the same mount table
mp() { mountpoint "$@" > "$g" 2>&1; rg=$?; korerun mountpoint "$@" > "$o" 2>&1; ro=$?
       same "mountpoint $*"; [ "$rg" -eq "$ro" ] || fail "kore mountpoint $* exit ($ro vs $rg)"; }
if command -v mountpoint >/dev/null 2>&1 && [ -r /proc/self/mountinfo ]; then
  mp /; mp /proc; mp -d /proc; mp -d /; mp "$PC"; mp -d "$PC"; mp "$PC/f"; mp "$PC/nope"
  mp -q /; mp -q "$PC"; mp --nofollow /; mp -x /dev/null; mp -x "$PC/f"; mp; mp / /proc
  for d in /dev/nvme0n1 /dev/sda /dev/vda; do [ -b "$d" ] && { mp -x "$d"; break; }; done
fi
# shred: overwritten in place at gnu's size, and its -v sentences
SH=$HO/.shred; rm -rf "$SH"; mkdir -p "$SH/g" "$SH/o"
printf 'hello\n' > "$SH/a"; cp "$SH/a" "$SH/b"
korerun shred -n 1 "$SH/a" || fail "kore shred"
cmp -s "$SH/a" "$SH/b" && fail "kore shred left the bytes"
if command -v shred >/dev/null 2>&1; then
  shred -n 1 "$SH/b"; [ "$(wc -c < "$SH/a")" -eq "$(wc -c < "$SH/b")" ] || fail "kore shred's size vs GNU's"
  for v in "-v" "-vz" "-vzu" "-vu -n 2" "-vzu -n 0" "-vx -n 1"; do
    printf 'hello\n' > "$SH/g/abc"; printf 'hello\n' > "$SH/o/abc"
    # shellcheck disable=SC2086
    (cd "$SH/g" && LC_ALL=C shred $v abc) 2> "$g"; (cd "$SH/o" && "$K" shred $v abc) 2> "$o"
    same "shred $v"
    { [ -e "$SH/g/abc" ] && [ -e "$SH/o/abc" ]; } || { [ ! -e "$SH/g/abc" ] && [ ! -e "$SH/o/abc" ]; } \
      || fail "kore shred $v: the file's fate differs"
  done
  LC_ALL=C shred "$SH/nope" 2> "$g"; rg=$?; korerun shred "$SH/nope" 2> "$o"; ro=$?
  same "shred of no file"; [ "$rg" -eq "$ro" ] || fail "kore shred of no file exit ($ro vs $rg)"
fi
printf 'hello\n' > "$SH/z"; korerun shred -x -z "$SH/z"
[ "$(od -An -tx1 "$SH/z" | tr -d ' \n')" = 000000000000 ] || fail "kore shred -xz is six zeros"
# 30 passes: random first, last, and evenly between
[ "$(korerun shred -v -n 30 "$SH/z" 2>&1 | grep -n random | cut -d: -f1 | tr '\n' ' ')" = "1 11 21 30 " ] \
  || fail "kore shred -n 30's random passes"
head -c 100 /dev/zero > "$SH/s"; korerun shred -x -s 10 -n 1 "$SH/s"
[ "$(tail -c 90 "$SH/s" | od -An -v -tx1 | tr -d ' \n' | tr -d 0)" = "" ] && [ "$(wc -c < "$SH/s")" -eq 100 ] \
  || fail "kore shred -s 10 reached past its ten bytes"
# dircolors: gnu's database for both shells under several terminals, and a file's quoting and complaints
if command -v dircolors >/dev/null 2>&1; then
  DC=$HO/.dircolors; mkdir -p "$DC"
  printf "TERM xterm*\nCOLOR tty\nDIR 01;34\nLINK 01;36 # x\n.tar 01;31\n*.gz 01;31\n*README 00;33\n*# 1\nEXEC 01;32\nOTHER_WRITABLE 34;42\nnormal 0\n.a'b 1\n*x=y 1:2\n" > "$DC/good"
  printf 'TERM xterm\nBOGUS 3\nDIR\n' > "$DC/bad"
  for tm in xterm dumb linux screen-256color; do
    for v in "-b" "-c" "--print-ls-colors" "-b $DC/good" "-c $DC/good" "--print-ls-colors $DC/good" "-b $DC/bad"; do
      # shellcheck disable=SC2086
      TERM=$tm COLORTERM= LC_ALL=C dircolors $v > "$g" 2>&1; rg=$?; TERM=$tm COLORTERM= korerun dircolors $v > "$o" 2>&1; ro=$?
      same "dircolors $v (TERM=$tm)"; [ $rg -eq $ro ] || fail "kore dircolors $v exit ($ro vs $rg)"
    done
  done
  dircolors -p > "$g"; korerun dircolors -p > "$o"; same "dircolors -p"
  COLORTERM=truecolor TERM=dumb dircolors -b > "$g"; COLORTERM=truecolor TERM=dumb korerun dircolors -b > "$o"; same "dircolors under COLORTERM"
fi
# a stray letter, or a flag after an operand, refuses before anything is done
F=$ho/.fsflags; rm -rf "$F"; mkdir "$F"; printf 'keep\n' > "$F/x"
for c in "rm -x $F/x" "rm $F/x -f" "cp -Z $F/x $F/y" "mv -Z $F/x $F/y" "ln -Z $F/x $F/y" "mkdir -Z $F/y" "rmdir -Z $F" "touch -Z $F/y"; do
  # shellcheck disable=SC2086
  korerun $c > /dev/null 2>&1; r=$?; [ $r -eq 2 ] && [ -f "$F/x" ] && [ ! -e "$F/y" ] || fail "kore $c must refuse (rc $r)"
done
# chmod: symbolic modes on a file and a directory; a word that is no mode changes nothing
for st in 644 755 4750 1777 0; do
  for md in u+x go-w a=rX u=rwx,g=rx,o= +x =r o+t g+s ug=rw o=u g=u-w u+rw,go-rwx 750 +X =; do
    for k in f d; do
      rm -rf "$F/a" "$F/b"; if [ $k = f ]; then : > "$F/a"; : > "$F/b"; else mkdir "$F/a" "$F/b"; fi
      chmod "$st" "$F/a" "$F/b"; chmod -- "$md" "$F/a"; korerun chmod -- "$md" "$F/b"
      [ "$(stat -c %a "$F/a")" = "$(stat -c %a "$F/b")" ] || fail "kore chmod $md on a $st $k: $(stat -c %a "$F/b"), GNU $(stat -c %a "$F/a")"
    done
  done
done
chmod 644 "$F/x"; korerun chmod u+q "$F/x" 2> /dev/null; r=$?
[ $r -eq 1 ] && [ "$(stat -c %a "$F/x")" = 644 ] || fail "kore chmod of no mode (rc $r, $(stat -c %a "$F/x"))"
mkdir -p "$F/t/s" "$F/out"; chmod 755 "$F/out"; ln -s ../../out "$F/t/s/l"
korerun chmod -R go-rwx "$F/t" && [ "$(stat -c %a "$F/t/s")" = 700 ] && [ "$(stat -c %a "$F/out")" = 755 ] || fail "kore chmod -R through a link"
# rm -r never walks through a link: the link goes, its target stays
printf 'p\n' > "$F/out/precious"
korerun rm -r "$F/t" && [ ! -e "$F/t" ] && [ -f "$F/out/precious" ] || fail "kore rm -r through a link"
ln -s out "$F/lo"; korerun rm -r "$F/lo" && [ ! -e "$F/lo" ] && [ -f "$F/out/precious" ] || fail "kore rm -r of a link to a directory"
: > "$F/i1"; : > "$F/i2"; printf 'n\ny\n' | korerun rm -i "$F/i1" "$F/i2" 2> /dev/null
[ -e "$F/i1" ] && [ ! -e "$F/i2" ] || fail "kore rm -i"
korerun rm -r "$F/." > /dev/null 2>&1; [ -d "$F/out" ] || fail "kore rm -r ."
mkdir "$F/e"; korerun rm -d "$F/e" && [ ! -e "$F/e" ] || fail "kore rm -d"
# cp -a keeps mode, time and a link as a link; -n leaves what is there
mkdir "$F/s"; printf 'hi\n' > "$F/s/f"; chmod 640 "$F/s/f"; ln -s f "$F/s/l"; touch -d @1000000000 "$F/s/f"
korerun cp -a "$F/s" "$F/d" && [ "$(stat -c '%a %Y' "$F/d/f")" = "640 1000000000" ] && [ "$(readlink "$F/d/l")" = f ] || fail "kore cp -a"
# without -p a new file takes the bits the umask leaves, never setuid; one already there keeps its mode
printf 'su\n' > "$F/su"; chmod 4777 "$F/su"; printf 'x\n' > "$F/ex"; chmod 604 "$F/ex"
mkdir "$F/sd" "$F/sg" "$F/xd"; chmod 3777 "$F/sd"; chmod 2755 "$F/sg"; mkdir "$F/xd/sd"; chmod 700 "$F/xd/sd"
(umask 027; korerun cp "$F/su" "$F/su1" && korerun cp "$F/su" "$F/ex" && korerun cp -r "$F/sd" "$F/sd1" \
  && korerun cp -r "$F/sd" "$F/sg/sd" && korerun cp -r "$F/sd" "$F/xd") || fail "kore cp under a umask"
r=$(stat -c %a "$F/su1" "$F/ex" "$F/sd1" "$F/sg/sd" "$F/xd/sd" | tr '\n' ' ')
[ "$r" = "750 604 1750 3750 700 " ] || fail "kore cp's modes ($r)"
korerun cp -p "$F/su" "$F/su2" && [ "$(stat -c %a "$F/su2")" = 4777 ] || fail "kore cp -p of a setuid file of ours"
printf 'new\n' > "$F/n1"; printf 'old\n' > "$F/n2"; korerun cp -n "$F/n1" "$F/n2"; [ "$(cat "$F/n2")" = old ] || fail "kore cp -n"
korerun cp -t "$F/d" "$F/n1" && [ -f "$F/d/n1" ] || fail "kore cp -t"
# ln into a directory, and -sfn over a link to one
mkdir "$F/ld"; korerun ln -s ../n1 "$F/ld" && [ "$(readlink "$F/ld/n1")" = ../n1 ] || fail "kore ln TARGET DIR"
ln -s s "$F/ls"; korerun ln -sfn n2 "$F/ls" && [ "$(readlink "$F/ls")" = n2 ] || fail "kore ln -sfn"
korerun mkdir -m 700 "$F/m7" && [ "$(stat -c %a "$F/m7")" = 700 ] || fail "kore mkdir -m"
korerun mkdir -p "$F/p/q/r" && korerun rmdir -p "$F/p/q/r" 2> /dev/null; [ ! -e "$F/p" ] || fail "kore rmdir -p"
korerun touch -c "$F/nothere"; [ ! -e "$F/nothere" ] || fail "kore touch -c"
korerun touch -r "$F/s/f" "$F/tr" && [ "$(stat -c %Y "$F/tr")" = 1000000000 ] || fail "kore touch -r"
korerun touch -d @1234567890 "$F/tr" && [ "$(stat -c %Y "$F/tr")" = 1234567890 ] || fail "kore touch -d @"
rm -rf "$F"
# pwd -L is $PWD when it names this directory; -P and a stale $PWD answer the link-free path
P2=$PWD/$ho/.pwdl; rm -rf "$P2"; mkdir -p "$P2/real"; ln -s real "$P2/lnk"
M=$PWD/$m
(cd "$P2/lnk" && [ "$(PWD="$P2/lnk" LOVE_NO_IMAGE= "$M" pwd -L)" = "$P2/lnk" ] \
  && [ "$(PWD="$P2/lnk" LOVE_NO_IMAGE= "$M" pwd -P)" = "$(PWD="$P2/lnk" /bin/pwd -P)" ] \
  && [ "$(PWD=/ LOVE_NO_IMAGE= "$M" pwd -L)" = "$(PWD="$P2/lnk" /bin/pwd -P)" ]) || fail "kore pwd -L/-P"
rm -rf "$P2"
# cmp's report: char and line, -b, -l in octal, eof on the shorter, -n -i and skips; LC_ALL=C
Q=$ho/.cmpq; printf 'abc\ndef\nghi\n' > "$Q.a"; printf 'abc\ndXf\nghZ\n' > "$Q.b"; printf 'abc\nd' > "$Q.c"; : > "$Q.e"; cp "$Q.a" "$Q.d"
for c in "$Q.a $Q.b" "$Q.a $Q.d" "-s $Q.a $Q.b" "-l $Q.a $Q.b" "-b $Q.a $Q.b" "$Q.a $Q.c" "$Q.c $Q.a" "$Q.a $Q.e" "-l $Q.a $Q.c" \
         "-n 4 $Q.a $Q.b" "-n 6 $Q.a $Q.b" "-i 5 $Q.a $Q.b" "-i 2:2 $Q.a $Q.b" "$Q.a $Q.b 5 5" "-bl $Q.a $Q.b"; do
  # shellcheck disable=SC2086
  (LC_ALL=C cmp $c > "$g" 2>&1; echo "rc=$?" >> "$g"); (korerun cmp $c > "$o" 2>&1; echo "rc=$?" >> "$o"); same "cmp $c"
done
rm -f "$Q".?
# readlink -f -e -m, chains, dangling, a loop, -n -z, many operands; each with its status
R2=$PWD/$ho/.rlk; rm -rf "$R2"; mkdir -p "$R2/d/e"; : > "$R2/d/f"
(cd "$R2" && ln -s d/f l1 && ln -s l1 l2 && ln -s nowhere dang && ln -s ../d d/up && ln -s cyc2 cyc1 && ln -s cyc1 cyc2)
for c in "l2" "l1 l2" "d/f" "-f l2" "-f dang" "-e dang" "-m dang" "-f d/nope" "-e d/nope" "-m d/nope/x" "-f d/up/e" "-n l1" "-z l1 l2" "-f cyc1" "-m cyc1" "-e l2 dang"; do
  # shellcheck disable=SC2086
  (cd "$R2" && { readlink $c; echo "rc=$?"; }) > "$g" 2>&1
  (cd "$R2" && { LOVE_NO_IMAGE= "$PWD/../../$m" readlink $c; echo "rc=$?"; }) > "$o" 2>&1
  same "readlink $c"
done
rm -rf "$R2"
# install -m -v -p -d -D -t -T and SRC.. DIR: what it says, its status, and the tree it leaves
I2=$PWD/$ho/.inst; rm -rf "$I2"; mkdir -p "$I2"; echo a > "$I2/s1"; echo b > "$I2/s2"; touch -d @1000000000 "$I2/s1"
ilay() { (cd "$I2/G" && find . -printf '%p %m %s\n' | sort); }
for c in "../s1 x" "-m 640 ../s1 x" "-m u=rw,go=r ../s1 x" "-v ../s1 x" "-d a/b c" "-dv a/b" "-D ../s1 p/q/x" "-Dv ../s1 p/q/x" \
         "-t . ../s1 ../s2" "../s1 ../s2 ." "-T ../s1 y"; do
  rm -rf "$I2/G"; mkdir "$I2/G"
  # shellcheck disable=SC2086
  { (cd "$I2/G" && install $c; echo "rc=$?"); ilay; } > "$g" 2>&1
  rm -rf "$I2/G"; mkdir "$I2/G"
  # shellcheck disable=SC2086
  { (cd "$I2/G" && LOVE_NO_IMAGE= "$PWD/../../../$m" install $c; echo "rc=$?"); ilay; } > "$o" 2>&1
  same "install $c"
done
rm -rf "$I2/G"; mkdir "$I2/G"; (cd "$I2/G" && LOVE_NO_IMAGE= "$PWD/../../../$m" install -p ../s1 x) && [ "$(stat -c %Y "$I2/G/x")" = 1000000000 ] || fail "kore install -p"
rm -rf "$I2"
# realpath --relative-to/--relative-base, -L/-P through .., -q, -z, -s; each with its status
R3=$PWD/$ho/.rpt; rm -rf "$R3"; mkdir -p "$R3/a/b/c" "$R3/x"; ln -s a/b "$R3/lb"; : > "$R3/a/b/c/f"
for c in "--relative-to=x a/b/c/f" "--relative-to=a a/b/c/f" "--relative-to=a/b/c/f a" "--relative-base=a a/b/c/f x" \
         "--relative-base=a --relative-to=a/b a/b/c/f" "-L lb/.." "-P lb/.." "lb/.." "-q nosuch/x" "-e -q nope" "-z a x" "--relative-to=. ." "-s lb"; do
  # shellcheck disable=SC2086
  (cd "$R3" && { realpath $c; echo "rc=$?"; }) > "$g" 2>&1; (cd "$R3" && { LOVE_NO_IMAGE= "$PWD/../../$m" realpath $c; echo "rc=$?"; }) > "$o" 2>&1; same "realpath $c"
done
rm -rf "$R3"
echo "kore: fs tools (mkdir/cp/mv/ln/touch/chmod/ls/pwd/rm/rmdir/install/cmp/readlink/realpath/link/test/chgrp/truncate/pathchk/mountpoint/shred/dircolors) ok"
