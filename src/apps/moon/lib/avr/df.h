/* binary64 soft float under libgcc's names, avr-gcc's long double: round to nearest even, safe
 * under a 16-bit int. a compare answers its truth, as avr-gcc's double comparison is built. DF()
 * and DFT rename them and their type for a host to hold them to its hardware (test/avr/dfhw.c) */

#pragma once
#ifndef DF
#define DF(n) __##n
#endif
#ifndef DFT
#define DFT long double
#endif
typedef unsigned long long u64;
typedef long long i64;
typedef __UINT32_TYPE__ u32;
typedef __INT32_TYPE__ i32;
#define DQNAN 0x7ff8000000000000ULL
#define DINF 0x7ff0000000000000ULL
#define DSGN 0x8000000000000000ULL
#define DABS 0x7fffffffffffffffULL
#define DHID 0x0010000000000000ULL

static inline __attribute__((always_inline)) u64 db(DFT f) { union { DFT f; u64 u; } x; x.f = f; return x.u; }
static inline __attribute__((always_inline)) DFT bd(u64 u) { union { DFT f; u64 u; } x; x.u = u; return x.f; }

/* m: implicit bit at 55 when normal, three guard bits under; the value m * 2^(e - 1078) */
u64 __dfpack(u64 s, i32 e, u64 m);
/* a finite nonzero magnitude's significand with its implicit bit at 52, and its exponent */
u64 __dfunpack(u64 a, i32 *e);
#define dpack __dfpack
#define dunpack __dfunpack
