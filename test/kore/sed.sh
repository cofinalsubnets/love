#!/bin/sh
# test/kore/sed.sh -- sed: every verb, address and flag it has, and the per-file model
. "$(dirname "$0")/common.sh"

printf 'abc\nxbz\nzzz\nq4\nw5\n' > "$ho/.sd1"
for sc in 's/b/X/' 's/z/Q/g' '2d' '/x/,/q/d' '$d' '2q' 's/x*/-/g' 's/\(b*\)z/[\1]/' \
          's/b/[&]/' 's|z|_|g' 's/a/1/; s/b/2/' 's/q\(.\)/<\1>/' \
          's/a\|z/Y/g' 's/[[:digit:]]/#/g' 's/b\{2\}/B/' '/a\|q/d' 's/\(a\|x\)b/@/' \
          '/x/!d' '2! d' '$!s/z/Q/g' '2,4!d' '/^q4$/!s/[a-z].*/_/' \
          'y/abz/ABZ/' 'y,b/,\n_,' '2y/z/\\/;s/z/y/'; do
  bothrc "sed '$sc'" sed "$sc" "$ho/.sd1"
done
# { } groups under an address, nested and negated; a bracket holds the delimiter as a byte
printf 'a/b]c:d\nxbz\nzzz\n' > "$ho/.sd2"
for sc in '/b/{s/b/X/;p}' '/b/!{p;p}' '2,3{/z/d;p}' '/a/{/b/{s/a/Q/};s/c/C/;p}' '$!{$!d};p' \
          '/x/,/z/{p;}' '{};p' 's/[/]/X/p' 's:[:]:X:p' 's/[]/]/X/gp' 's/[^]/]/X/gp' \
          's:[[:alpha:]]:Q:gp' '/[/]/s/a/A/p' '{p' 'p}' 's/[/X/'; do
  bothrc "sed -n '$sc'" sed -n "$sc" "$ho/.sd2"
done
# -f takes a commented script: whole-line comments, and one after a command
printf '#!/bin/sed -f\n# drop the b lines\n\n/b/d   # gone\ns/z/Z/g;# then this\n' > "$ho/.sd3"
sed -f "$ho/.sd3" "$ho/.sd2" > "$g"; korerun sed -f "$ho/.sd3" "$ho/.sd2" > "$o"; same "sed -f with # comments"
# a y whose sets differ in length, or with a tail, is refused: exit 1, nothing out
for sc in 'y/ab/c/' 'y/a/b/x'; do
  bothrc "sed '$sc'" sed "$sc" "$ho/.sd1"
done
# -E reaches both an address and an s
for sc in 's/(a|x)b/@/' 's/a|z/Y/g' 's/[[:digit:]]+/#/' '/a|q/d' 's/b{1,2}/B/'; do
  bothrc "sed -E '$sc'" sed -E "$sc" "$ho/.sd1"
done
# GNU's case escapes in a replacement, plain and over -E groups
for sc in 's/b.*/\U&/' 's/\(.\)\(.*\)/\u\1\U\2\E!/' 's/[a-z]*/\L\u&/' 's/z/\U\lZZ/g' 's/.*/x\Uy\Ez/'; do
  bothrc "sed '$sc'" sed "$sc" "$ho/.sd1"
done
bothrc "sed -E case" sed -E 's/^([a-z])([a-z]*)/\U\1\L\2/' "$ho/.sd1"
# GNU's \t \n \a \f \r \v in a pattern, a bracket and a replacement, as apparmor's tables spell them
printf 'a\tb\na\\b\nab\n' > "$ho/.sd2"
for sc in 's/a[ \t]+b/X/' 's/a\tb/Y/' 's/a[\\t]b/W/' 's/[\a]/V/' 's/b/\t\r&/'; do
  bothrc "sed -r '$sc'" sed -r "$sc" "$ho/.sd2"
done
rm -f "$ho/.sd2"
# each escape bare and in a bracket; \n a newline, not an n
printf 'p\aq\np\fq\np\rq\np\tq\np\vq\nanb\nab\n' > "$ho/.sd4"
for sc in 's/p\aq/X/' 's/p[\a]q/Y/' 's/p\fq/X/' 's/p[\f]q/Y/' 's/p\rq/X/' 's/p[\r]q/Y/' \
          's/p\tq/X/' 's/p[\t]q/Y/' 's/p\vq/X/' 's/p[\v]q/Y/' 's/a\n*b/X/' 's/a[\n]*b/Y/'; do
  bothrc "sed '$sc'" sed "$sc" "$ho/.sd4"
done
rm -f "$ho/.sd4"
# a character by number, in the pattern, a bracket, an address and the replacement; a nul is a
# character as any other there and in the text
printf 'ab\0\0\0\na\0b\n\0\nA^b*\nab\n' > "$ho/.sd4"
for sc in 's/\x00\+$/\x00/g' 's/\x00/N/g' 's/a\x00*/[&]/' 's/\x00*$//' 's/^\x00$/e/' 's/b/\x00/g' 's/b/<\x00&\x00>/' \
          's/[\x00b]/N/g' 's/[^\x00]/N/g' 's/[\x00-\x01]/N/g' 's/\(\x00\)\1/<\1>/' 's/\x00\{2\}/T/' 's/b\|\x00/N/g' \
          's/\o0/N/g' 's/\d000/N/g' 's/\c@/N/g' 's/a.b/D/' 's/[^a]/N/g' 's/[[:cntrl:]]/N/g' 's/\W/N/g' 's/\S/N/g' \
          's/\w/N/g' 's/\s/N/g' 's/\x00/N/I' '/\x00/d' '/a\x00b/!d' '/^\x00$/,$d' 'y/\x00b/N\x00/' 's/$/\x00/;l' \
          's/\x61/X/' 's/\x41/\x42/' 's/\x5e/X/' 's/\x2a/X/' 's/b/\x26/' 's/b/\x5c/' 's/[\x5ea]/X/g' 's/a/\x0/' 's/a/\xg/'; do
  bothrc "sed '$sc' over nuls" sed "$sc" "$ho/.sd4"
  ( export LC_ALL=C.UTF-8; bothrc "sed '$sc' over nuls, utf-8" sed "$sc" "$ho/.sd4" ) || exit 1
done
for sc in 's/\x00+$/\x00/' 's/(a|\x00)+/<&>/g' 's/\x00{2,}/T/' 's/\x00?b/N/'; do
  bothrc "sed -E '$sc' over nuls" sed -E "$sc" "$ho/.sd4"
done
rm -f "$ho/.sd4"
# and past ascii: a whole character, as GNU's in a utf-8 locale
printf 'élan ÀÉ straße ǆ\n' > "$ho/.sdu"
( export LC_ALL=C.UTF-8
  for sc in 's/.*/\U&/' 's/.*/\L&/' 's/\(.\)/\u\1/' 's/[[:upper:]]/\l&/g'; do
    bothrc "sed '$sc' past ascii" sed "$sc" "$ho/.sdu"
  done ) || exit 1
rm -f "$ho/.sdu"
for sc in 's/ *$/"\n/' 's/b/\t&\t/g'; do
  bothrc "sed '$sc'" sed "$sc" "$ho/.sd1"
done
# options after an operand, in GNU order, as kbuild's apparmor recipe spells them
sed "$ho/.sd1" -r -n -e '/x/d' -e 's/(b|q)/\U\1/p' > "$g"
korerun sed "$ho/.sd1" -r -n -e '/x/d' -e 's/(b|q)/\U\1/p' > "$o"; same "sed FILE -r -n -e .."
# -e stacks in order and clusters (-ne)
sed -n -e 1p -e 3p "$ho/.sd1" > "$g"; korerun sed -n -e 1p -e 3p "$ho/.sd1" > "$o"
same "sed -e stacking"
sed -ne 2p "$ho/.sd1" > "$g"; korerun sed -ne 2p "$ho/.sd1" > "$o"; same "sed -ne clustered"
sed -e 's/a/1/' -e 's/b/2/' "$ho/.sd1" > "$g"
korerun sed -e 's/a/1/' -e 's/b/2/' "$ho/.sd1" > "$o"; same "sed -e twice"
# -i makes each file its own stream: line numbers restart and $ is per file; two files tell
for t in 's/b/X/g' '1d' '$d' 's/[[:digit:]]/#/g'; do
  cp "$ho/.sd1" "$ho/.sdg"; cp "$ho/.sd1" "$ho/.sdo"
  sed -i "$t" "$ho/.sdg"; korerun sed -i "$t" "$ho/.sdo"
  cmp -s "$ho/.sdg" "$ho/.sdo" || fail "kore sed -i '$t' vs GNU"
done
cp "$ho/.sd1" "$ho/.sdga"; cp "$ho/.sd1" "$ho/.sdgb"
cp "$ho/.sd1" "$ho/.sdoa"; cp "$ho/.sd1" "$ho/.sdob"
sed -i '1d;$d' "$ho/.sdga" "$ho/.sdgb"
korerun sed -i '1d;$d' "$ho/.sdoa" "$ho/.sdob"
cmp -s "$ho/.sdga" "$ho/.sdoa" && cmp -s "$ho/.sdgb" "$ho/.sdob" \
  || fail "kore sed -i over TWO files (the per-file model) vs GNU"
for sc in '2,4p' '/z/p' 's/b/X/p' '/x/,/q/p'; do
  sed -n "$sc" "$ho/.sd1" > "$g"
  korerun sed -n "$sc" "$ho/.sd1" > "$o"
  cmp -s "$g" "$o" || fail "kore sed -n '$sc' vs GNU"
done
pipe "sed stdin" 'ab
'                sed 's/a/1/'
printf 'a\n' | sed 's/a' > /dev/null 2>&1; a=$?
printf 'a\n' | korerun sed 's/a' > /dev/null 2>&1; b=$?
[ $a -eq 1 ] && [ $b -eq 1 ] || fail "kore sed bad-script exit (gnu $a ours $b)"
sed p "$ho/.sd-nope" "$ho/.sd1" > "$g" 2>&1; a=$?
korerun sed p "$ho/.sd-nope" "$ho/.sd1" > "$o" 2>&1; b=$?
cmp -s "$g" "$o" && [ $a -eq 2 ] && [ $b -eq 2 ] || fail "kore sed missing file vs GNU"
# a missing final newline is data: dropped after the last write only, so -n 'p;p' keeps the
# inner one; sed, rev and the clips share this
printf 'a\nx' > "$ho/.nonl"
for sc in '' 'p' 's/a/A/' 's/x/Y/'; do
  sed "$sc" "$ho/.nonl" > "$g"; korerun sed "$sc" "$ho/.nonl" > "$o"
  same "sed '$sc' on a source with no final newline"
done
for sc in 'p' 'p;p'; do
  sed -n "$sc" "$ho/.nonl" > "$g"; korerun sed -n "$sc" "$ho/.nonl" > "$o"
  same "sed -n '$sc' on a source with no final newline"
done
for t in "rev" "head -n 5" "tail -n 5" "head -n 1" "head -1" "tail -1" "head -2"; do
  # shellcheck disable=SC2086
  $t "$ho/.nonl" > "$g"; korerun $t "$ho/.nonl" > "$o"
  same "$t on a source with no final newline"
done
rm -f "$ho/.nonl"
# -f among -e in either order and clustered, --file, -r, -s, -i's suffix glued or long
# (-in is suffix n), -f of no file answering 4
S=$ho/.sedf; rm -rf "$S"; mkdir "$S"; printf 's/a/X/\n2d\n' > "$S/sc"; printf 'abc\nbbb\nabab\n' > "$S/in"; printf 'a1\na2\n' > "$S/in2"
for c in "-f $S/sc" "-n -f $S/sc -e p" "-e s/b/Q/ -f $S/sc" "-f $S/sc -e s/b/Q/" "-nf $S/sc" "--file=$S/sc" "-r s/(a)+/<\1>/" "-s 1d $S/in2" "-s \$d $S/in2"; do
  # shellcheck disable=SC2086
  sed $c "$S/in" > "$g" 2>&1; korerun sed $c "$S/in" > "$o" 2>&1; same "sed $c"
done
for i in -i.bak --in-place=.orig -i -ni; do
  rm -f "$S"/w*; cp "$S/in" "$S/w"; sed $i 's/a/Z/p' "$S/w"; cp "$S/w" "$S/gw"; (cd "$S" && ls w*) > "$g"
  rm -f "$S"/w*; cp "$S/in" "$S/w"; korerun sed $i 's/a/Z/p' "$S/w"; (cd "$S" && ls w*) > "$o"
  same "sed $i leaves"; cmp -s "$S/w" "$S/gw" || fail "kore sed $i vs GNU"
done
korerun sed -f "$S/nosuch" "$S/in" > /dev/null 2>&1; r=$?; [ $r -eq 4 ] || fail "kore sed -f of no file (rc $r)"
rm -rf "$S"
# the rest of the verbs over six lines, the last unterminated in .sd6: the hold space, the many-line
# pattern space, branches, text, files read and written, and what is refused
seq 1 6 > "$ho/.sd5"; printf 'a\nb a\nab\nx' > "$ho/.sd6"; printf 'r1\nr2' > "$ho/.sdr"
for sc in '1!G;h;$!d' '$!N;$!D' '$!N;P;D' 'N;N;s/\n/-/g' ':a;$!{N;ba};s/\n/,/g' 'H;$!d;x;s/\n/,/g' 'x;1d;G' \
          '$!N;/^\(.*\)\n\1$/!P;D' '/2/{x;p;x;}' 'n;d' '$!{h;d};x;G' '2{h;d};5G' '/4/{g;p};h' 'z;s/^$/E/' \
          's/1/X/;n;t;d' 'ta;s/1/X/;ta;d;:a' 's/1/X/;T;d' '{:a;n;ba}' '/1/{:l;n;/4/q;bl}' 'b nope' ':' 'b}' \
          '2q5' '2Q7' '2,3Q' '$=' '=;d' '2l;3l 1' '0,/1/d' '1,/1/d' '0,3p' '0p' '2~3d' '0~3!d' '3,+1d' '+2d' \
          '\,3,d' '/2/,/3/Id' '5,2d' '/5/,2d' '/2/,4{N;N;N;s/\n/-/g;p}' '/2/{s//Y/}' 's//Y/' '2!!d' '2pp' '2{p}p' \
          'a foo' 'a\  foo\nbar' 'a' 'i\' '2,3c X' '2,3!c X' '$!c X' '1{a foo}' '1a foo;p' "$(printf '2{a A\nn;p}')" \
          "$(printf '2{a A\nQ}')" "$(printf 'a\\\n  one\\\ntwo')" "$(printf '2a A\n2r %s' "$ho/.sdr")" \
          "2r $ho/.sdr" "R $ho/.sdr" "R $ho/.sdr
R $ho/.sdr" "r $ho/.sd-none" r "$(printf '/B/!{1{s/$/\\nB/;a A\nD\n}};p')" 'y/12/\n3/;N;P;D' 's/3/a\x26b/' "$(printf '#n\np')"; do
  for f in "$ho/.sd5" "$ho/.sd6"; do bothrc "sed '$sc'" sed "$sc" "$f"; done
done
printf 'aXbXcX\nab\n' > "$ho/.sd5"
for sc in 's/X/Y/2' 's/X/Y/2g' 's/X/Y/3p' 's/x/Y/Ig' 's/X/Y/0' 's/X/Y/gg' 's/a\|b/<\0>/2' 's/b*/-/2' 's/\x41/q/;s/\d097/q/' \
          's/X/\n/g;l' 's&X&[\&]&' 's/X/Y/ ; p' "$(printf 's/X/a\nb/')"; do
  bothrc "sed '$sc'" sed "$sc" "$ho/.sd5"
done
sw='s/X/Y/w .sdw1
/a/w .sdw2
$!{N;W /dev/stdout
}'
bothrc -C "$ho" "sed w, W and s///w" sed -n "$sw" .sd5
( cd "$ho" && cat .sdw1 .sdw2 > .kore-o && rm -f .sdw1 .sdw2
  sed -n "$sw" .sd5 > /dev/null; cat .sdw1 .sdw2 > .kore-g ) && [ -s "$g" ] && same "sed's w files" || fail "sed's w files"
for f in -z "-z -s" "-s" "-n -s" "-l 5"; do for sc in '$=' 'N;s/\n/,/' 'l' '1i x' 'H;$!d;x' 'R '"$ho/.sdr"; do
  # shellcheck disable=SC2086
  bothrc "sed $f '$sc'" sed $f "$sc" "$ho/.sd6" "$ho/.sdr"
done; done
for f in 3q 3Q '$!N;s/\n/ /' '1!G;h;$!d' '$a z'; do
  for s in g o; do printf 'a\nb\nc\nd\n' > "$ho/.sdi$s"; printf 'e\nx' > "$ho/.sdj$s"; done
  sed -i "$f" "$ho/.sdig" "$ho/.sdjg"; korerun sed -i "$f" "$ho/.sdio" "$ho/.sdjo"
  cmp -s "$ho/.sdig" "$ho/.sdio" && cmp -s "$ho/.sdjg" "$ho/.sdjo" || fail "kore sed -i '$f' vs GNU"
done
rm -f "$ho"/.sd5 "$ho"/.sd6 "$ho"/.sdr "$ho"/.sdw? "$ho"/.sd[ij][go]
echo "kore: sed (every verb but e F v, s's flags, the addresses, -E/-e/-f/-i/-s/-z, GNU-identical, exits) ok"
echo "kore: the missing final newline is data (sed/rev/head/tail, and head -N) ok"
