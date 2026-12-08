/* avr's bit helpers, the bodies avrbit.o calls under libgcc's names: an int in r25:r24, a long
 * in r25:r22, a long long as two longs, low first, in r25:r18. a zero's clz and ctz are its width */
/* each keeps every register but its answer, as the helpers promise their callers */
#define KEEP __attribute__((preserve_all))
typedef struct { unsigned long lo, hi; } u64;

static int pc(unsigned long x) { int n = 0; for (; x; x &= x - 1) n++; return n; }
static int cz(unsigned long x, int w) { int n = 0; while (n < w && !(x >> (w - 1 - n) & 1)) n++; return n; }
static int tz(unsigned long x, int w) { int n = 0; while (n < w && !(x >> n & 1)) n++; return n; }
static int fs(unsigned long x) { return x ? tz(x, 32) + 1 : 0; }

KEEP int __c_popcounthi2(unsigned x) { return pc(x); }
KEEP int __c_parityhi2(unsigned x) { return pc(x) & 1; }
KEEP int __c_clzhi2(unsigned x) { return cz(x, 16); }
KEEP int __c_ctzhi2(unsigned x) { return tz(x, 16); }
KEEP int __c_ffshi2(unsigned x) { return fs(x); }

KEEP int __c_popcountsi2(unsigned long x) { return pc(x); }
KEEP int __c_paritysi2(unsigned long x) { return pc(x) & 1; }
KEEP int __c_clzsi2(unsigned long x) { return cz(x, 32); }
KEEP int __c_ctzsi2(unsigned long x) { return tz(x, 32); }
KEEP int __c_ffssi2(unsigned long x) { return fs(x); }
KEEP unsigned long __c_bswapsi2(unsigned long x) { return x >> 24 | (x >> 8 & 0xff00) | (x & 0xff00) << 8 | x << 24; }

KEEP int __c_popcountdi2(u64 x) { return pc(x.lo) + pc(x.hi); }
KEEP int __c_paritydi2(u64 x) { return pc(x.lo ^ x.hi) & 1; }
KEEP int __c_clzdi2(u64 x) { return x.hi ? cz(x.hi, 32) : 32 + cz(x.lo, 32); }
KEEP int __c_ctzdi2(u64 x) { return x.lo ? tz(x.lo, 32) : 32 + tz(x.hi, 32); }
KEEP int __c_ffsdi2(u64 x) { return x.lo ? fs(x.lo) : x.hi ? 32 + fs(x.hi) : 0; }
KEEP u64 __c_bswapdi2(u64 x) { u64 r = { __c_bswapsi2(x.hi), __c_bswapsi2(x.lo) }; return r; }
