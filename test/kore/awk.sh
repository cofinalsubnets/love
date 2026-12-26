#!/bin/sh
# test/kore/awk.sh -- awk against gawk
. "$(dirname "$0")/common.sh"

# gawk is the oracle, byte-identical stdout over a small table
awkin=$ho/.kore-awkin
printf 'alice 30 engineer\nbob 25 baker\ncarol 41 engineer\n' > "$awkin"
aw() { n=$1; shift
       awk "$@" < "$awkin" > "$g" 2>/dev/null
       korerun awk "$@" < "$awkin" > "$o" 2>/dev/null
       same "awk $n"; }
aw fields   '{print $1, $3}'
aw nr-nf    '{print NR, NF, $NF}'
aw arith    'BEGIN{print 1+2, 7/2, 7%3, 2^10, -2^2, int(-3.7)}'
aw concat   'BEGIN{x="a"; y=1; print x y 2}'
aw numfmt   'BEGIN{print 1/3, 1e20, 0.00001, 100000, 3.0}'
aw strnum   '{if ($2 > 30) print $1}'
aw regex    '/engineer/{print $1}'
aw match    '{if ($0 ~ /^b/) print "b:" NR}'
aw rebuild  'BEGIN{OFS="-"}{$1=$1; print}'
aw setfield '{$2="X"; print}'
aw nf-set   '{NF=2; print; print NF}'
aw fs       -F' ' '{print NF}'
# -F and -v read awk's string escapes, so a backslash (-F'\t') survives
awktab=$ho/.kore-awktab
printf 'a\tb\tc\nd\te\tf\n' > "$awktab"
for spelling in '-F\t' '-F	'; do
  awk "$spelling" '{print $2}' < "$awktab" > "$g" 2>/dev/null
  korerun awk "$spelling" '{print $2}' < "$awktab" > "$o" 2>/dev/null
  same "awk $spelling"
done
awk -F '\t' '{print NF}' < "$awktab" > "$g" 2>/dev/null
korerun awk -F '\t' '{print NF}' < "$awktab" > "$o" 2>/dev/null
same "awk -F spaced"
aw vesc     -v 'x=a\tb' 'BEGIN{print x}'
aw vplain   -v x=3 'BEGIN{print x+1}'
aw substr   'BEGIN{print substr("hello",2,3), substr("hello",0,3), substr("hello",4)}'
aw strfns   'BEGIN{print index("hello","ll"), length("hello"), toupper("aBc"), tolower("aBc")}'
aw split    'BEGIN{n=split("a:b:c",A,":"); print n, A[1], A[3]}'
aw gsub     '{n=gsub(/e/,"3"); print n, $0}'
aw subamp   'BEGIN{s="abc"; sub(/b/,"[&]",s); print s}'
aw matchfn  'BEGIN{print match("hello","l+"), RSTART, RLENGTH}'
aw printf   'BEGIN{printf "%s|%d|%5.2f|%-4s|%05d|%+d|%e|%g|%c|%x\n","a",42,3.14159,"b",42,7,1234.5,0.0000123,65,255}'
aw bignum   'BEGIN{print 1e20, 1e23, 2^60; printf "%d|%.0f\n", 1e20, 1e20}'
aw nearpow  'BEGIN{printf "%.17g %.17g %.30g %.17e %.17g %.17g %.17g %g\n", 1e23, 1e29, 1e23, 1e23, 1e-7, 1e-300, 4.9406564584124654e-324, 1e23}'
aw inf      'BEGIN{x=1e330; print x, -x; printf "%g|%e|%f|%d|%G|%E|%6g|%-6g|%05g|%x|%X\n",x,x,x,x,x,x,x,x,x,x,x; printf "%g\n",-x}'
aw math     'BEGIN{printf "%.6f %.6f %.6f %.6f %.6f\n", atan2(1,1), atan2(1,-1), sin(1), cos(1), exp(2)}'
aw arrays   'BEGIN{a["x"]=1; a["y"]=2; n=0; for(k in a) n++; print n, ("x" in a), ("z" in a)}'
aw delete   'BEGIN{a[1]=1;a[2]=2; delete a[1]; print (1 in a), (2 in a), length(a)}'
aw subsep   'BEGIN{a[1,2]=5; print ((1,2) in a), ((1,3) in a)}'
aw loops    'BEGIN{for(i=0;i<6;i++){if(i==2)continue; if(i==4)break; printf "%d",i}; print ""}'
aw doloop   'BEGIN{i=0; do{printf "%d",i;i++}while(i<3); print ""}'
aw func     'function f(a,b){return a+b} BEGIN{print f(2,3)}'
aw funcarr  'function g(arr){arr["k"]=9} BEGIN{g(A); print A["k"]}'
aw funcloc  'function h(n,  i,s){for(i=1;i<=n;i++)s=s i; return s} BEGIN{print h(4)}'
aw recurse  'function fac(n){return n<=1?1:n*fac(n-1)} BEGIN{print fac(6)}'
aw next     '{if(NR==1) next; print "kept", $1}'
aw range    '/alice/,/bob/{print "R:" NR}'
aw uninit   'BEGIN{print x+0, "["x"]", length(x), !x}'
aw ofmt     'BEGIN{OFMT="%.2f"; print 3.14159, 3}'
aw convfmt  'BEGIN{CONVFMT="%.2g"; x=3.14159; print (x "")}'
aw vflag    -v x=7 'BEGIN{print x, x+1}'
aw dynre    'BEGIN{r="^b"; if("bob" ~ r) print "dyn-ok"}'
aw endonly  'END{print NR, $0}'
# pipes: out, in, several at once, closed for their status, stdout flushed ahead of each
aw pipeout  'BEGIN{print "h"; print "z" | "sort"; print "a" | "sort"; close("sort"); print "tail"}'
aw pipeord  '{print $1 | "cat >/dev/null; echo " NR}'
aw pipecat  'BEGIN{s="sort"; print "b\na" | s " -r"; close(s " -r"); print "end"}'
aw pipefmt  '{printf "%s-%d\n", $1, $2 | "sort -r"}'
aw closest  'BEGIN{print 1 | "cat >/dev/null; exit 3"; print close("cat >/dev/null; exit 3"), close("nope"); "exit 4" | getline; print close("exit 4"), system("exit 5")}'
aw fflush   'BEGIN{c="cat >/dev/null"; print "x" | c; print fflush(c), fflush("none"), fflush()}'
aw devout   'BEGIN{print "b"; print "a" > "/dev/stdout"; print "e" > "/dev/stderr"; print "c"}'
aw glcmd    '{"echo x y z" | getline; print NR, NF, $2, $0}'
aw glcmdv   'BEGIN{while (("echo 1; echo 007" | getline l) > 0) print l, (l == 7); "echo " "hi" | getline q; print q}'
aw glrerun  'BEGIN{"echo a; echo b" | getline x; close("echo a; echo b"); "echo a; echo b" | getline y; print x y}'
aw glmain   'NR==1{getline; print "after", $0, NR; next} {print "rest", $0} END{print getline, $0}'
aw glmainv  'BEGIN{print getline x, x, NR, $0 "."; while (getline > 0) n++; print n, NR, $0; print getline}'
aw glfile   -v f="$awkin" 'BEGIN{while ((getline l < f) > 0) n++; print n, l; close(f); getline < f; print $1, NF, NR; print (getline y < "/nonexistent"), (getline y < "/")}'
aw glmixed  '{"echo " $1 | getline v; getline w < "-"; print v, NR}'
aw glcond   'BEGIN{if ("echo 5" | getline > 0) print $0 + 1; a["k"]; "echo q" | getline a["k"]; print a["k"]}'
# a command run per record leaves the input alone, across a gulp
seq 1 3000 | awk 'NR % 1000 == 0 {"echo c" NR | getline v; print v} END{print NR}' > "$g"
seq 1 3000 | korerun awk 'NR % 1000 == 0 {"echo c" NR | getline v; print v} END{print NR}' > "$o"; same "awk getline over a gulp"
# strftime: every letter, the flags, a zone and utc
for z in UTC0 XYZ-9:30 EST5EDT,M3.2.0,M11.1.0; do
  for s in 0 17357760 1700000000 1609459199 1230768000 -1; do
    c='BEGIN{print strftime("%a %A %b %B %c %C %d %D %e %F %g %G %h %H %I %j %k %l %m %M %n %p %r %R %s %S %t %T %u %U %V %w %W %x %X %y %Y %z %Z %%", '$s')
             print strftime("%-d %_m %05e %^a %#Z %#p %10Y %12B %Od %-H", '$s'), strftime("%F %T %Z", '$s', 1)}'
    TZ=$z LC_ALL=C awk "$c" > "$g"; TZ=$z korerun awk "$c" > "$o"; same "awk strftime $s, TZ=$z"
  done
done
aw strfnow  'BEGIN{print length(strftime()), (systime() - strftime("%s") < 2), strftime("", 0) "."; "date +%s" | getline t; print (systime() - t < 2)}'
# mktime: fields carried over, the DST word, a skipped hour and one told twice, run after run
cat > "$ho/.kore-mk" <<'E'
2024 02 30 25 61 -5
2024 1 1 0 0 0
2024 13 1 0 0 0
2024 0 0 0 0 0
1969 12 31 23 59 59
2024 11 3 1 30 0
2024 3 10 2 30 0
2024 11 3 1 30 0
2024 7 1 0 0 0
2024 11 3 1 30 0 0
2024 11 3 1 30 0 1
2024 3 10 2 30 0 0
2024 3 10 2 30 0 1
2024 7 1 0 0 0 0
2024 1 1 0 0 0 1
2024 10 27 1 30 0
2024 3 31 2 30 0
  2024  1 2 3 4 5.7 x
2024 1 1
a b c d e f
2024 -14 -40 -30 -70 -100
E
for z in UTC0 America/New_York Europe/Paris Europe/Dublin Australia/Lord_Howe EST5EDT,M3.2.0,M11.1.0 XYZ-9:30; do
  TZ=$z awk '{print $0 ":", mktime($0), mktime($0, 1)} END{print mktime("")}' "$ho/.kore-mk" > "$g"
  TZ=$z korerun awk '{print $0 ":", mktime($0), mktime($0, 1)} END{print mktime("")}' "$ho/.kore-mk" > "$o"; same "awk mktime, TZ=$z"
done
# ENVIRON, and ARGV as the input is walked by it
export KORE_AWK_E=007 KORE_AWK_F='a=b c'
aw environ  'BEGIN{e = ENVIRON["KORE_AWK_E"]; print e, (e == 7), ENVIRON["KORE_AWK_F"], ("KORE_NONE" in ENVIRON), (length(ENVIRON) > 2)}'
aw envout   'function f(a) {a["KORE_Q"] = "ref"}
             BEGIN{ENVIRON["KORE_A"] = "x"; system("echo $KORE_A $KORE_AWK_E"); print "in" | "cat; echo $KORE_A"; close("cat; echo $KORE_A")
             "echo $KORE_A" | getline v; print v; f(ENVIRON); system("echo $KORE_Q"); ENVIRON["KORE_B"]; system("echo ${KORE_B-unset}")
             delete ENVIRON["KORE_AWK_E"]; ENVIRON["a=b"] = 1 ""; system("echo ${KORE_AWK_E-gone}; env | grep -c ^a=b")}'
aw envtz    'BEGIN{ENVIRON["TZ"] = "XYZ-3"; print strftime("%Z %H", 0), mktime("1970 1 1 3 0 0"); ENVIRON["TZ"] = "UTC0"; print strftime("%Z %H", 0)}'
aw envnone  'BEGIN{delete ENVIRON; system("/usr/bin/env | /usr/bin/grep -c KORE")}'
aw argv     'BEGIN{for (i = 1; i < ARGC; i++) print i, ARGV[i], (ARGV[i] == 7); print ARGC}' a b=1 007
aw argvadd  'BEGIN{ARGV[1] = ""; ARGV[ARGC++] = "'"$awkin"'"; ARGV[ARGC++] = "v=3"} {print FILENAME, FNR, $1} END{print v}' /nonexistent
aw argvdel  'BEGIN{delete ARGV[1]; ARGC = 5; ARGV[4] = "'"$awkin"'"} {print $1, ARGC}' /nonexistent
aw argvcut  'BEGIN{ARGC = 1} {print FILENAME "|" $1}' /nonexistent
aw argvlive 'FNR == 1 {n++; if (n < 3) ARGV[ARGC++] = FILENAME} END{print NR, n, ARGC}' "$awkin"
aw argvget  'BEGIN{while (getline > 0) n++; print n, NR, FILENAME}' x=1 "$awkin" "$awkin"
aw argvstd  '{print x, FILENAME} END{print FILENAME}' x=1 - x=2
# the exit code is awk's, and exit outside END still runs END
korerun awk '{exit 3} END{print "end ran"}' < "$awkin" > "$o" 2>/dev/null; r=$?
[ $r -eq 3 ] && [ "$(cat "$o")" = "end ran" ] || fail "kore awk exit (exit $r): $(cat "$o")"
# a bad program is a diagnosed refusal, not a crash and not silence
korerun awk 'BEGIN{' < /dev/null > "$o" 2>"$g"; r=$?
[ $r -eq 2 ] && [ -s "$g" ] || fail "kore awk syntax error (exit $r)"
# -f takes the program off a file, and several concatenate
printf 'BEGIN{x=1}\n' > "$ho/.kore-awk1"; printf 'BEGIN{print x+1}\n' > "$ho/.kore-awk2"
awk -f "$ho/.kore-awk1" -f "$ho/.kore-awk2" < "$awkin" > "$g" 2>/dev/null
korerun awk -f "$ho/.kore-awk1" -f "$ho/.kore-awk2" < "$awkin" > "$o" 2>/dev/null
same "awk -f"
# case by character: gawk's utf-8 answers spelled out; a byte no character wears passes as is
ac() { want=$1; got=$(printf '%s\n' "$2" | korerun awk "{print $3}")
       [ "$got" = "$want" ] || fail "kore awk $3 on $2: got [$got] want [$want]"; }
ac 'ÉAßÉ日X ǄSIİ ΣΣΣΩ' 'éaßÉ日x ǅſıİ ΣσςΩ' 'toupper($0)'
ac 'éaßé日x ǆſıi σσςω' 'éaßÉ日x ǅſıİ ΣσςΩ' 'tolower($0)'
ac '8 é語' 'héllo 語x' 'length($0), substr($0, 2, 1) substr($0, 7, 1)'
ac '3 7 0' 'héllo 語x' 'index($0, "l"), index($0, "語"), index($0, "q")'
ac '7 7 2' 'héllo 語xx' 'match($0, /語x/) " " RSTART " " RLENGTH'
ac '[ 日本][é  ][ é][語]' '日本語' 'sprintf("[%3.2s][%-3s][%3c][%c]", $0, "é", 233, 35486)'
ac '2 -é-' 'éa' 'gsub(/a*/, "-") " " $0'
ac '3 XaXcX' 'abc' 'gsub(/b*/, "X") " " $0'
ac "3 $(printf '\377')" "$(printf 'a\377b')" 'length($0), substr($0, 2, 1)'
echo "kore: awk (99 checks byte-identical to gawk, the exit code, -f, the refusal) ok"
