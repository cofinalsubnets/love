#include "../impl.h"

/* the float door of a link in which no file passes a float to print: nothing is laid */
__attribute__((weak)) void __fmt_fp(void (*put)(void *, int), void *ctx, void const *v, int ld, int conv,
                                    int prec, int width, int fl) {
  (void) put; (void) ctx; (void) v; (void) ld; (void) conv; (void) prec; (void) width; (void) fl; }
