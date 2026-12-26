#!/bin/sh
# test/gate/glass.sh -- the framebuffer console's grid, end to end. a size in REAL pixels and
# a scale go into the machine (src/inle/wasm/arch.c's k_start), and rows and columns come back
# out of tty (test/kernel/glass.l) after kmain has settled them. what each boot should
# answer is worked out HERE and not read off the kernel, so the law gets two readings: an
# 8x16 font at `scale` pixels a glyph pixel, and the scale itself either the door's or the
# largest that still leaves 80 columns and 24 rows.
# it also asks what the console does to its TEXT when the grid is re-made under it: two
# boots print the same line, the second re-scaling the glyphs after it, and test/gate/ink.l
# weighs the two pictures against each other.
# skips whole without node. NOT set -e: each boot reports its own failure with context.
#
# usage: glass.sh NODE MODULE IMAGE LOG LOVE
set -u

node=$1
wasm=$2
image=$3
log=$4
love=$5
out=$(dirname "$log")
name=test_glass
bad=0

# one boot: glass FB SCALE WANT. an empty FB is headless -- no framebuffer, no grid, and
# tty answers the same nom a host gives for an fd that is not a terminal.
glass() {
  fbarg=""
  [ -n "$1" ] && fbarg="--fb $1"
  scarg=""
  [ -n "$2" ] && scarg="--scale $2"
  INLE_RAM=256 "$node" src/inle/wasm/inle.mjs $fbarg $scarg --image "$image" "$wasm" \
    -l test/kernel/glass.l < /dev/null > "$log" 2>&1
  got=$(grep '^glass ' "$log" | head -n 1)
  if [ "$got" = "$3" ]; then
    echo "  ${1:-headless}${2:+ scale $2}: $3"
  else
    echo "FAIL $name: ${1:-headless}${2:+ scale $2} answered '$got', wanted '$3'" >&2
    tail -n 5 "$log" >&2
    bad=1
  fi
}

# 1280x800: scale 2 is the largest that still leaves 80 columns (1280/16) and 24 rows
# (800/32 = 25), so the console is the 80x25 a 640x400 screen used to be -- at twice the
# pixels, which is the whole of "sharp".
glass 1280x800 "" "glass 25 80"
# ..and the door may say otherwise: scale 1 is the bitmap as drawn, four times the cells.
glass 1280x800 1 "glass 50 160"
# a 4K screen: scale 5, the last that keeps 24 rows (2160/80 = 27), for 3840/40 = 96
# columns. the old law would have answered 480x135 cells of 8x16 text -- a screen nobody
# can read, and what every metal seat on a dense framebuffer got.
glass 3840x2160 "" "glass 27 96"
glass "" "" "glass 0 0"

# THE TEXT SURVIVES THE GRID. the same line onto the same 640x400 paper twice, the second
# boot re-making the grid at scale 2 under it (/proc/vt/scale); the picture that comes back
# should be the first with every pixel doubled both ways. a console that blanked itself on
# the re-make answers a bare cursor instead.
ink() {
  INLE_RAM=256 "$node" src/inle/wasm/inle.mjs --fb 640x400 --scale 1 --dump "$2" \
    --image "$image" "$wasm" -l test/kernel/ink.l $1 < /dev/null > "$log" 2>&1
}
ink "" "$out/ink-plain.ppm"
ink 2 "$out/ink-scaled.ppm"
"$love" test/gate/ink.l 2 "$out/ink-plain.ppm" "$out/ink-scaled.ppm" || bad=1

# A LOADED FACE DRAWS WHAT THE BUILT-IN ONE LACKS. two boots print 世 and Ā, their glyphs
# solid in the first font written to /proc/vt/font and empty in the second; the pictures
# differ by exactly those glyphs, 世 two cells wide.
font() {
  INLE_RAM=256 "$node" src/inle/wasm/inle.mjs --fb 640x400 --scale 1 --dump "$2" \
    --image "$image" "$wasm" -l test/kernel/font.l $1 < /dev/null > "$log" 2>&1
}
font full "$out/font-full.ppm"
font empty "$out/font-empty.ppm"
"$love" test/gate/lit.l font 384 "$out/font-full.ppm" "$out/font-empty.ppm" || bad=1   # 16x16 + 8x16

# A SIXEL PICTURE PAINTS OFF THE STORE, A PIXEL A PIXEL. a 16x16 square, white then black
# (the console's ground): the pictures differ by exactly its 256 pixels, two tiles wide.
six() {
  INLE_RAM=256 "$node" src/inle/wasm/inle.mjs --fb 640x400 --scale 1 --dump "$2" \
    --image "$image" "$wasm" -l test/kernel/six.l $1 < /dev/null > "$log" 2>&1
}
six full "$out/six-full.ppm"
six empty "$out/six-empty.ppm"
"$love" test/gate/lit.l sixel 256 "$out/six-full.ppm" "$out/six-empty.ppm" || bad=1
# ..AND COMES ACROSS A NEW GRID: the same square with the grid re-made at scale 2 under it,
# a picture pixel now four -- 1024 between them where a store left behind answers 0
six full2 "$out/six-full2.ppm"
six empty2 "$out/six-empty2.ppm"
"$love" test/gate/lit.l sixel-regrid 1024 "$out/six-full2.ppm" "$out/six-empty2.ppm" || bad=1

# A KITTY PICTURE PAINTS THE SAME WAY: 16x16, white then black, 256 pixels between them.
kit() {
  INLE_RAM=256 "$node" src/inle/wasm/inle.mjs --fb 640x400 --scale 1 --dump "$2" \
    --image "$image" "$wasm" -l test/kernel/kit.l $1 < /dev/null > "$log" 2>&1
}
kit full "$out/kit-full.ppm"
kit empty "$out/kit-empty.ppm"
"$love" test/gate/lit.l kitty 256 "$out/kit-full.ppm" "$out/kit-empty.ppm" || bad=1

[ $bad = 0 ] || exit 1
echo "  glass: ok -- real pixels in, rows and columns out, the text and a picture across a new grid, a loaded font, and sixel and kitty pictures"
