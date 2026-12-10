#!/bin/sh
# test/gate/prof.sh -- make prof=1's sampler: its ev names threads, a LOVE_PROF run reports them
# by name, and the real love has neither the word nor the flag
# usage: prof.sh PROFLOVE REALLOVE OUTDIR
set -u
p=$1 r=$2 d=$3/profgate
mkdir -p "$d"
fail=0
cat > "$d/names.l" <<'EOF'
(: (foo x) (x + 1)
   (outer x) (: (inner y) (y + x) (lamname inner)))
(putx [love-prof (lamname foo) (outer 1) (lamname map) (lamname (x \ x)) (lamname 3)])
EOF
got=$("$p" "$d/names.l" 2>&1)
want='(1 (foo) (inner outer) (map) (1) 0)'
[ "$got" = "$want" ] || { echo "test_prof: names: got $got want $want"; fail=1; }

echo '(putx love-prof)' > "$d/flag.l"
got=$("$r" "$d/flag.l" 2>&1)
[ "$got" = 0 ] || { echo "test_prof: the real love's love-prof: got $got want 0"; fail=1; }
echo '(putx (lamname 1))' > "$d/word.l"
got=$("$r" "$d/word.l" 2>&1)
[ "$got" = ';; missing lamname' ] || { echo "test_prof: the real love's lamname: got $got want ;; missing lamname"; fail=1; }

cat > "$d/spin.l" <<'EOF'
(: (spin n a) (n = 0 ? a (spin (n - 1) (a + n)))
   (putx (spin 3000000 0)))
EOF
rm -f "$d/spin.txt"
got=$(LOVE_PROF="$d/spin.txt" "$p" "$d/spin.l" 2>&1)
[ "$got" = 4500001500000 ] || { echo "test_prof: sampled run answered $got"; fail=1; }
grep -q '^[0-9]* spin$' "$d/spin.txt" 2>/dev/null || { echo "test_prof: no spin row in the report"; fail=1; }
[ $fail = 0 ] && echo "test_prof: names, report, and nothing in the real love"
exit $fail
