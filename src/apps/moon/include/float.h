#pragma once
/* ieee-754 binary32 and binary64; a long double laid as a double restates DBL_, a binary128, x87
 * or avr's binary64 one takes the predefines */
#define FLT_RADIX        2
#define FLT_ROUNDS       1     /* round to nearest */
#define FLT_EVAL_METHOD  0     /* each type at its own width */
#define DECIMAL_DIG      17    /* long double -> decimal round-trip */

#define FLT_MANT_DIG     24
#define DBL_MANT_DIG     53
#define LDBL_MANT_DIG    53

#define FLT_DIG          6
#define DBL_DIG          15
#define LDBL_DIG         15

#define FLT_MIN_EXP      (-125)
#define DBL_MIN_EXP      (-1021)
#define LDBL_MIN_EXP     (-1021)

#define FLT_MAX_EXP      128
#define DBL_MAX_EXP      1024
#define LDBL_MAX_EXP     1024

#define FLT_MIN_10_EXP   (-37)
#define DBL_MIN_10_EXP   (-307)
#define LDBL_MIN_10_EXP  (-307)

#define FLT_MAX_10_EXP   38
#define DBL_MAX_10_EXP   308
#define LDBL_MAX_10_EXP  308

#define FLT_MAX          3.40282346638528859812e+38F
#define DBL_MAX          1.79769313486231570815e+308
#define LDBL_MAX         1.79769313486231570815e+308L

#define FLT_MIN          1.17549435082228750797e-38F
#define DBL_MIN          2.22507385850720138309e-308
#define LDBL_MIN         2.22507385850720138309e-308L

#define FLT_EPSILON      1.19209289550781250000e-7F
#define DBL_EPSILON      2.22044604925031308085e-16
#define LDBL_EPSILON     2.22044604925031308085e-16L

#ifdef __AVR__
/* avr's double is binary32, and so its long double under -mlong-double=32: DBL_ and LDBL_ restate FLT_ */
#undef DBL_MANT_DIG
#undef LDBL_MANT_DIG
#undef DBL_DIG
#undef LDBL_DIG
#undef DBL_MIN_EXP
#undef LDBL_MIN_EXP
#undef DBL_MAX_EXP
#undef LDBL_MAX_EXP
#undef DBL_MIN_10_EXP
#undef LDBL_MIN_10_EXP
#undef DBL_MAX_10_EXP
#undef LDBL_MAX_10_EXP
#undef DBL_MAX
#undef LDBL_MAX
#undef DBL_MIN
#undef LDBL_MIN
#undef DBL_EPSILON
#undef LDBL_EPSILON
#define DBL_MANT_DIG    FLT_MANT_DIG
#define LDBL_MANT_DIG   FLT_MANT_DIG
#define DBL_DIG         FLT_DIG
#define LDBL_DIG        FLT_DIG
#define DBL_MIN_EXP     FLT_MIN_EXP
#define LDBL_MIN_EXP    FLT_MIN_EXP
#define DBL_MAX_EXP     FLT_MAX_EXP
#define LDBL_MAX_EXP    FLT_MAX_EXP
#define DBL_MIN_10_EXP  FLT_MIN_10_EXP
#define LDBL_MIN_10_EXP FLT_MIN_10_EXP
#define DBL_MAX_10_EXP  FLT_MAX_10_EXP
#define LDBL_MAX_10_EXP FLT_MAX_10_EXP
#define DBL_MAX         ((double) FLT_MAX)
#define LDBL_MAX        ((long double) FLT_MAX)
#define DBL_MIN         ((double) FLT_MIN)
#define LDBL_MIN        ((long double) FLT_MIN)
#define DBL_EPSILON     ((double) FLT_EPSILON)
#define LDBL_EPSILON    ((long double) FLT_EPSILON)
#undef DECIMAL_DIG
#define DECIMAL_DIG      9
#endif

#if __LDBL_MANT_DIG__ == 113 || __LDBL_MANT_DIG__ == 64 || defined __AVR__ && __LDBL_MANT_DIG__ == 53
#undef LDBL_MANT_DIG
#undef LDBL_DIG
#undef LDBL_MIN_EXP
#undef LDBL_MAX_EXP
#undef LDBL_MIN_10_EXP
#undef LDBL_MAX_10_EXP
#undef LDBL_MAX
#undef LDBL_MIN
#undef LDBL_EPSILON
#undef DECIMAL_DIG
#define LDBL_MANT_DIG    __LDBL_MANT_DIG__
#define LDBL_DIG         __LDBL_DIG__
#define LDBL_MIN_EXP     __LDBL_MIN_EXP__
#define LDBL_MAX_EXP     __LDBL_MAX_EXP__
#define LDBL_MIN_10_EXP  __LDBL_MIN_10_EXP__
#define LDBL_MAX_10_EXP  __LDBL_MAX_10_EXP__
#define LDBL_MAX         __LDBL_MAX__
#define LDBL_MIN         __LDBL_MIN__
#define LDBL_EPSILON     __LDBL_EPSILON__
#define DECIMAL_DIG      __DECIMAL_DIG__
#endif
