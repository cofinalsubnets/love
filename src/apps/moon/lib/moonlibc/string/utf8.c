#include "../impl.h"

/* one whole utf-8 character at s[0..n) whatever the locale -> its length, -1 for none */
int __utf8(char const *s, size_t n, unsigned *w) {
  unsigned c = n ? (unsigned char) *s : 0, v, len;
  if (!n) return -1;
  if (c < 128) { *w = c; return 1; }
  if (!(len = __mblead(c, &v)) || n < len) return -1;
  for (unsigned k = 1; k < len; k++) {
    if (!__mbtail(len, len - k, v, (unsigned char) s[k])) return -1;
    v = v << 6 | ((unsigned char) s[k] & 0x3f); }
  *w = v;
  return (int) len; }
