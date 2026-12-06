/* binary32 soft float under libgcc's names, round to nearest even, safe under a 16-bit int.
 * each op its own member, so a link pulls only what it calls. SF() renames them for a host to
 * hold them to its hardware (test/avr/sfhw.c) */

#pragma once
#ifndef SF
#define SF(n) __##n
#endif
typedef __UINT32_TYPE__ u32;
typedef __INT32_TYPE__ i32;
#define QNAN 0x7fc00000UL
#define INF 0x7f800000UL
#define SGN 0x80000000UL
#define ABS 0x7fffffffUL

/* the bit casts lay no code, so they go in place at every size */
static inline __attribute__((always_inline)) u32 fb(float f) { union { float f; u32 u; } x; x.f = f; return x.u; }
static inline __attribute__((always_inline)) float bf(u32 u) { union { float f; u32 u; } x; x.u = u; return x.f; }

/* m: implicit bit at 26 when normal, three guard bits under; the value m * 2^(e - 153) */
u32 __sfpack(u32 s, i32 e, u32 m);
/* a finite nonzero magnitude's significand with its implicit bit at 23, and its exponent */
u32 __sfunpack(u32 a, i32 *e);
#define pack __sfpack
#define unpack __sfunpack
