/* literals carried through locals and folded where they meet: an unsigned answer wraps at its
 * width, and a compare reads the wrapped value, on a 16-bit word as on a 64-bit one. 0 is agreement */

static unsigned id(unsigned x) { return x; }

int main(void) {
  int bad = 0;
  unsigned m = -1, k = m;
  k = k * 3 + 5;                                    /* 3 * 2^n + 2 */
  if (k != 2 || id(k) != 2) bad |= 1;
  if (!(k < 3)) bad |= 2;
  unsigned h = m / 2 + 1;                           /* the top bit alone */
  unsigned t = h + h;
  if (t != 0 || !(t < 1)) bad |= 4;
  int s = (int) (h | 1);                            /* the top bit set: negative */
  if (!(s < 0) || (s < 0 ? -(s + 1) : s) != (int) (h - 2)) bad |= 8;
  unsigned short u = 65535;
  unsigned w = u + 1u;                              /* past a 16-bit unsigned: 0 */
  if (w != (m == 65535 ? 0 : 65536)) bad |= 16;
  return bad;
}
