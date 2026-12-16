#!/bin/sh
# test/gate/roster.sh -- a bake by roster: units left out of the image stay verbs, raised off
# /love at their first call, and a carried unit bakes in; a configured binary reseeds to its
# own bytes and bakes them back. takes the love binary.
set -u
love=${1:-out/love}
[ -x "$love" ] || { echo "roster: no $love"; exit 1; }
case $love in /*) ;; *) love=$PWD/$love ;; esac
w=$(mktemp -d) || exit 1
trap 'rm -rf "$w"' EXIT
fail() { echo "FAIL roster: $*"; exit 1; }

"$love" bake --list > "$w/units" 2>&1 || fail "love bake --list: $(cat "$w/units")"
grep -q '^torrent  *baked torrent torrent-show$' "$w/units" || fail "torrent is not listed baked: $(cat "$w/units")"
grep -q '^harp .*(needs window mitty' "$w/units" || fail "harp's needs miss window: $(grep '^harp ' "$w/units")"
# lore's door bakes; its engine and games are carried, a unit a file, needs and all
grep -q '^lore  *baked lore play$' "$w/units" || fail "lore is not listed baked: $(grep '^lore ' "$w/units")"
grep -q '^lore/gamelan  *carry .*(needs .*harp' "$w/units" || fail "lore/gamelan's needs miss harp: $(grep '^lore/gamelan ' "$w/units")"
grep -q '^helm  *carry helm$' "$w/units" || fail "helm is not listed carried"
# the C runtimes: the host's carried, the rest left to compile
h=$("$love" -e "(: _ (puts (show love-arch)) (quit 0))")
grep -q "^rt/$h  *baked [0-9]*K$" "$w/units" || fail "rt/$h is not listed baked: $(grep '^rt/' "$w/units")"
grep -q '^rt/xtensa  *left$' "$w/units" || fail "rt/xtensa is not listed left: $(grep '^rt/' "$w/units")"
o=a64; [ "$h" = a64 ] && o=x64
# a carried unit answers its name off /love. a module's presence is asked of the registry:
# a cite of a left-out one raises it
(cd "$w" && "$love" helm --help) > "$w/h0" 2>&1
grep -q '^usage: helm' "$w/h0" || fail "helm did not raise: $(head -5 "$w/h0")"
# lux bakes its wire and carries the rest
grep -q '^lux  *part ' "$w/units" || fail "lux is not listed part: $(grep '^lux ' "$w/units")"
(cd "$w" && "$love" lux --help) > "$w/x0" 2>&1
grep -q '^usage: love lux' "$w/x0" || fail "lux did not raise: $(head -5 "$w/x0")"
# the picker's model: a flip writes the bake's flags, off takes along what needs the unit,
# on what it needs (harp needs window), and enter leaves to bake
cat > "$w/pick.l" <<'EOF'
(borrow 'roster)
(: pk (pick-new ())
   (at u) (pin pk 'cur (<(filter (k \ (pk 'us k) = u) ^#(pk 'us))))
   (fl u) (: _ (at u) _ (pick-step pk 32) (join " " (pick-args (pick-flags pk))))
   a (fl "torrent") b (fl "helm") _ (fl "window") h0 (pk 'on "harp") _ (fl "harp") h1 (pk 'on "window")
   f (pick-frame pk 120 40)
   _ (pick-step pk 13)
   (each [a b (show [h0 h1 (1 < #(split "love bake --with helm" f)) (pk 'go)])]
         (s \ say out (s + "\n"))))
EOF
"$love" "$w/pick.l" > "$w/pick" 2>&1
[ "$(cat "$w/pick")" = "--without torrent
--with helm --without torrent
(0 1 1 1)" ] || fail "the picker: $(cat "$w/pick")"
# a plain bake's own flags stay the C bake's
"$love" bake --nosuch > "$w/u0" 2>&1 && fail "bake took an unknown flag"
grep -q -- '--list' "$w/u0" || fail "bake's usage: $(cat "$w/u0")"

# a kept unit's needs stay
"$love" bake --without window -o "$w/no" > "$w/refuse" 2>&1 && fail "a bake left out window under harp"
grep -q 'needs window' "$w/refuse" || fail "the refusal: $(cat "$w/refuse")"
"$love" bake --without nosuch -o "$w/no" > "$w/refuse" 2>&1 && fail "a bake took an unknown unit"
[ -e "$w/no" ] && fail "a refused bake wrote its binary"

"$love" bake --with helm,lux,rt/$o --without torrent,hexedit -o "$w/l1" > "$w/b1" 2>&1 || fail "the bake: $(tail -5 "$w/b1")"
"$w/l1" bake --list > "$w/u1" 2>&1 || fail "love bake --list on the configured binary"
# the picked runtime rides the binary: listed, served, and linked from it with no cache
grep -q "^rt/$o  *baked " "$w/u1" || fail "rt/$o is not baked in: $(grep '^rt/' "$w/u1")"
grep -q "^rt/$h  *baked " "$w/u1" || fail "rt/$h left unasked"
rq="(: _ (puts (join \" \" ((cite 'tree 'runtime-ar) 0))) (quit 0))"
[ "$("$w/l1" -e "$rq")" = "$h $o" ] || fail "runtime-ar 0: $("$w/l1" -e "$rq")"
printf 'int main(void){return 7;}\n' > "$w/m.c"
(cd "$w" && LOVE_CACHE="$w/cache" "$w/l1" cc -t $o m.c -o m.$o) > "$w/c1" 2>&1 || fail "cc -t $o off the carried runtime: $(tail -3 "$w/c1")"
[ -n "$(find "$w/cache" -name '*.a' 2>/dev/null)" ] && fail "cc -t $o compiled a runtime: $(find "$w/cache" -name '*.a' | head -3)"
# a roster bake drops the glaze's recorded source as make's bake does
q="(: r ((cite 'glaze) 'srcreg) (tally (filter (k \\ peep r k 0 != 0) (keys r))))"
[ "$("$w/l1" -e "$q" 2>&1)" = "$("$love" -e "$q" 2>&1)" ] \
  || fail "the configured binary kept recorded source: $("$w/l1" -e "$q" 2>&1) against $("$love" -e "$q" 2>&1)"
grep -q '^helm  *baked helm$' "$w/u1" || fail "helm is not baked in: $(cat "$w/u1")"
[ "$("$w/l1" -e "(? (elem 'helm (cite ())) 1 0)")" = 1 ] || fail "helm's module is not baked"
grep -q '^lux  *baked lux ' "$w/u1" || fail "lux is not baked in: $(grep '^lux ' "$w/u1")"
[ "$("$w/l1" -e "(? (elem 'lux (cite ())) 1 0)")" = 1 ] || fail "lux's module is not baked"
grep -q '^torrent  *left  torrent torrent-show$' "$w/u1" || fail "torrent is not left out: $(cat "$w/u1")"
grep -q '^hexedit  *left ' "$w/u1" || fail "hexedit is not left out"
"$w/l1" verbs | grep -qw torrent-show || fail "the left-out verbs are not listed"
[ "$("$w/l1" -e "(? (elem 'benc (cite ())) 1 0)")" = 0 ] || fail "torrent's modules were baked"
"$w/l1" torrent-show > "$w/r1" 2>&1
grep -q '^usage: love torrent-show' "$w/r1" || fail "torrent-show did not raise: $(cat "$w/r1")"
"$w/l1" hexedit < /dev/null > "$w/r2" 2>&1
grep -q '^usage: hexedit' "$w/r2" || fail "hexedit did not raise: $(head -5 "$w/r2")"
# raising bee, carried by default, keeps the verbs of the kept units it needs (pier)
[ "$("$w/l1" -e "(: V (cite 'verbs) _ ((V 'get 'bee) [\"--help\"]) [(lit? (V 'tab 'pier)) (lit? (V 'tab 'bee))])" 2>/dev/null | tail -1)" = "(1 1)" ] \
  || fail "raising bee lost a kept unit's verb"

# the roster rides the image, so a configured binary reseeds to its own bytes
"$w/l1" seed -g "$w/s" > "$w/seed" 2>&1 || fail "the seed: $(tail -20 "$w/seed")"
grep -q "baking the roster: --with helm,lux,rt/$o --without hexedit,torrent" "$w/seed" || fail "the seed baked no roster: $(tail -5 "$w/seed")"
grep -q '^;; fixpoint ok' "$w/seed" || fail "no fixpoint: $(tail -5 "$w/seed")"
rm -rf "$w/s"

# back in, from the configured binary's own roster
"$w/l1" bake --with torrent -o "$w/l2" > "$w/b2" 2>&1 || fail "the bake back: $(tail -5 "$w/b2")"
"$w/l2" bake --list > "$w/u2" 2>&1
grep -q '^torrent  *baked ' "$w/u2" || fail "torrent did not come back: $(cat "$w/u2")"
grep -q '^hexedit  *left ' "$w/u2" || fail "hexedit came back unasked"
grep -q '^helm  *baked ' "$w/u2" || fail "helm left unasked"
grep -q "^rt/$o  *baked " "$w/u2" || fail "rt/$o left unasked"
# and out: no runtime carried
"$w/l2" bake --without rt/$h,rt/$o -o "$w/l3" > "$w/b3" 2>&1 || fail "the bake without runtimes: $(tail -5 "$w/b3")"
[ -z "$("$w/l3" -e "$rq")" ] || fail "l3 still carries a runtime: $("$w/l3" -e "$rq")"
"$w/l3" bake --list | grep -q "^rt/$h  *left$" || fail "rt/$h is not listed left"
[ "$("$w/l2" -e "(? (elem 'benc (cite ())) 1 0)")" = 1 ] || fail "torrent's modules are not baked"
# an egg lays the carried roster: a verb runs from its left-out unit, and an open module (tls
# over five files and a C half, ssh likewise) answers as the image's, every file of it raised
raw=${love%/*}/love.raw
if [ -x "$raw" ]; then
  [ "$(cd "$w" && LOVE_NO_IMAGE=1 "$raw" echo hi 2>&1)" = hi ] || fail "an egg's echo: $(cd "$w" && LOVE_NO_IMAGE=1 "$raw" echo hi 2>&1 | head -3)"
  q='(: S (cite (quote ssh)) T (cite (quote tls)) (puts (show [(tally (S (quote ed-pub) ((T (quote bytes)) 32 (i \ i)))) (T (quote p25519)) (tally (keys T)) (tally (keys S))])))'
  e=$(LOVE_NO_IMAGE=1 "$raw" -e "$q" 2>&1) i=$("$love" -e "$q" 2>&1)
  [ "$e" = "$i" ] || fail "an egg's tls and ssh are not the image's: egg $e, image $i"
  case $e in "(32 5789"*) ;; *) fail "ed-pub or p25519: $e" ;; esac
fi
# ..and the map names each file opening a module with it
for f in bytes verify client p256 cert; do
  grep -q "\"src/apps/tls/$f.l\" '[^ ]* '([^)]*\"tls\"" src/tools/roster.map || fail "roster.map: tls/$f.l opens no tls"
done
echo "roster: a unit left out, raised, and baked back; a carried one baked in; a runtime picked, linked from, and left out; a configured binary reseeded; an egg lays the roster, open modules whole"
