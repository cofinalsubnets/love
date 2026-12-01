#include "sf.h"

/* -1, 0, 1, or unord where either is a nan */
static int fcmp(u32 a, u32 b, int unord) {
  if ((a & ABS) > INF || (b & ABS) > INF) return unord;
  if (((a | b) & ABS) == 0) return 0;
  i32 ka = (a & SGN) ? -(i32)(a & ABS) : (i32)a, kb = (b & SGN) ? -(i32)(b & ABS) : (i32)b;
  return ka < kb ? -1 : ka > kb ? 1 : 0;
}

signed char SF(eqsf2)(float a, float b) { return fcmp(fb(a), fb(b), 1); }
signed char SF(nesf2)(float a, float b) { return fcmp(fb(a), fb(b), 1); }
signed char SF(ltsf2)(float a, float b) { return fcmp(fb(a), fb(b), 1); }
signed char SF(lesf2)(float a, float b) { return fcmp(fb(a), fb(b), 1); }
signed char SF(gtsf2)(float a, float b) { return fcmp(fb(a), fb(b), -1); }
signed char SF(gesf2)(float a, float b) { return fcmp(fb(a), fb(b), -1); }
signed char SF(unordsf2)(float a, float b) { return (fb(a) & ABS) > INF || (fb(b) & ABS) > INF; }
