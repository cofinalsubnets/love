#include "df.h"

/* -1, 0, 1, or 2 where either is a nan */
static int dcmp(u64 a, u64 b) {
  if ((a & DABS) > DINF || (b & DABS) > DINF) return 2;
  if (((a | b) & DABS) == 0) return 0;
  i64 ka = (a & DSGN) ? -(i64)(a & DABS) : (i64)a, kb = (b & DSGN) ? -(i64)(b & DABS) : (i64)b;
  return ka < kb ? -1 : ka > kb ? 1 : 0;
}

signed char DF(eqdf2)(DFT a, DFT b) { return dcmp(db(a), db(b)) == 0; }
signed char DF(nedf2)(DFT a, DFT b) { return dcmp(db(a), db(b)) != 0; }
signed char DF(ltdf2)(DFT a, DFT b) { return dcmp(db(a), db(b)) == -1; }
signed char DF(ledf2)(DFT a, DFT b) { int c = dcmp(db(a), db(b)); return c == -1 || c == 0; }
signed char DF(gtdf2)(DFT a, DFT b) { return dcmp(db(a), db(b)) == 1; }
signed char DF(gedf2)(DFT a, DFT b) { int c = dcmp(db(a), db(b)); return c == 1 || c == 0; }
signed char DF(unorddf2)(DFT a, DFT b) { return dcmp(db(a), db(b)) == 2; }
