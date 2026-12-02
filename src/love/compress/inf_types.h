// inf_types.h -- inflate's structs, for inf_run_gen.h after the roots it lays. inf.l's specs read
// their arrays, and the generated headers hold each length to the spec's
#pragma once

// one block's decode tables, 7 KB on inf_run's frame (see inf_rund): the kernel's 64 KiB boot
// stack inflates with it
struct inf_tabs {
 uint16_t ltab[1 << LROOT], dtab[1 << DROOT], ctab[1 << CROOT], lsym[288], dsym[32], csym[19];
 struct inf_code lit, dst, cl; };
// a stream being read, and where its bytes go: bc bits of bb buffered, ip read so far;
// dic the preset dictionary behind the output, nd 0 for none
struct inf_rd {
 const uint8_t *in, *dic;
 uint8_t *out;
 struct inf_tabs *t;
 uintptr_t n, ip, op, cap, nd;
 uint64_t bb;
 unsigned bc; };

// what a stop keeps of a block in the reading: the mode and where in it
struct inf_ms {
 unsigned mode, last, rem, hlit, hdist, hclen, i, prev, stage, sy, len, dist;
 uint8_t lens[320], cl[19];
 uintptr_t hlen;                  // hist's bytes, of which the last 32 KiB are the window
 uint8_t hist[1 << 16]; };
// a stream between feeds. its pointers go stale when the state moves: a feed lays them again
struct inf_st {
 uint64_t magic;
 struct inf_rd r;
 struct inf_tabs t;
 struct inf_ms m; };
