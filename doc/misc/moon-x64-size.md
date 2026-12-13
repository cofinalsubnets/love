# moon-x64-size — mooncc's x64 code against gcc's, by size

A living ledger for the arc that shrinks mooncc's x64 `.text`. The unit is the opus decoder,
src/love/audio/{opus,celt,silk,opusdec,rdec,fft}.c, all codegen. Rows go when they land.

## the measure

```
for f in opus celt silk opusdec rdec fft; do
  out/love mooncc -D tco=1 -Iout -I. -Isrc/love -Isrc/inle -Iout/lib -Isrc/love/audio \
    -c src/love/audio/$f.c -o $f.o; done
size -A *.o; objdump -d -M intel *.o
```

against `gcc -O2 -fno-inline -fno-ipa-cp -fno-ipa-sra -fno-partial-inlining`, alignment off:
64460 B, 15.4k instructions. mooncc: 68287 B, 16.5k (+5.9%). gcc calls 655 times to mooncc's
320: mooncc's inliner lays bodies gcc calls, so by count the gap is narrower than by bytes.

## where it stands, mooncc against gcc

| form | mooncc | gcc |
|---|---|---|
| `[rsp]`/`[rbp]` | 2884 | 2933 |
| lea | 822 | 1030 |
| imul | 331 | 145 |
| movsxd | 1196 (418 register to register) | 195 (87) |
| movsx | 291 | 179 |
| `mov r32,r32` | 98 | 559 |
| `mov r,0` | 42 | 4 |

## open, biggest first

1. movsxd: an int kept sign-extended in its 64-bit register owes one after each add, sub and
   mul whose answer a reader takes whole: a compare, an index, a shift, the return register, an
   argument. a for's counter its bound holds no longer pays (lo.l `loivok`). what is left wants a
   32-bit compare form, so nm.l's `nmlow` can count a compare among the low-half readers, and the
   loads of an int as `mov r32` where only the low half is read
2. imul: 234 register by register; a multiply by a constant as shift or lea for the rest
3. `mov r,0` for a zero is `xor r,r` where the flags are free, and before a cmov the xor can go
   ahead of the compare
