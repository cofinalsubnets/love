#!/bin/sh
# wasmsw.sh -- a dense switch on wasm is a br_table, on the structured lane and the dispatch loop.
#   wasmsw.sh HO LOVE NODE
set -u
ho=$1 m=$2 node=$3
w=$ho/.wasmsw
rm -rf "$w"; mkdir -p "$w"
fail() { echo "FAIL wasmsw: $*"; exit 1; }
cc() { LOVE_NO_IMAGE= "$m" mooncc -t wasm "$@"; }
runs() { "$node" src/inle/wasm/loader.js "$1" > /dev/null 2>&1; }
s=test/cc/424-swtab.c
cc -o "$w/t.wasm" $s || fail "the table lane does not build"
runs "$w/t.wasm" || fail "the table lane answers wrong ($?)"
MOON_ABLATE=reloop cc -o "$w/d.wasm" $s || fail "the dispatch loop does not build"
runs "$w/d.wasm" || fail "a table jump in the dispatch loop answers wrong ($?)"
MOON_ABLATE=jtab cc -o "$w/c.wasm" $s || fail "the compare chain does not build"
runs "$w/c.wasm" || fail "the compare chain answers wrong ($?)"
[ "$(wc -c < "$w/t.wasm")" -lt "$(wc -c < "$w/c.wasm")" ] || fail "a table lays no fewer bytes than its compare chain"
echo "  wasmsw: ok -- table, dispatch loop and chain agree"
