/* _Atomic on a struct of 3, 5, 6 or 7 bytes: laid at the next power of two as clang has it, its padding always
   zero so a compare-exchange holds, its value the plain struct's own bytes. ours alone: gcc keeps the size, and
   clang takes neither a braced initializer nor the generic builtins on one */
#if defined __STDC_NO_ATOMICS__ || !defined __mooncc__
int main(void) { return 0; }
#else
typedef struct { char c[3]; } s3; typedef struct { char c[5]; } s5; typedef struct { short a, b, c; } s6; typedef struct { char c[7]; } s7;
typedef _Atomic s3 as3;
struct box { char x; _Atomic s3 m; char y; as3 arr[3]; };
_Static_assert(sizeof(as3) == 4 && _Alignof(as3) == 4 && sizeof(s3) == 3, "3");
_Static_assert(__builtin_offsetof(struct box, m) == 4 && __builtin_offsetof(struct box, y) == 8 && __builtin_offsetof(struct box, arr) == 12 && sizeof(struct box) == 24, "box");
_Atomic s3 g; char after = 77; as3 ga[2]; as3 gi = (s3) {{4, 5, 6}}, gj[2] = {{{1}}, {{2, 3}}};
_Static_assert(sizeof g == 4 && sizeof ga == 8 && _Generic(&g, _Atomic s3 *: 1, default: 0) && _Generic(g, s3: 1, default: 0), "g");
static int bad;
#define CHECK(b, c) (bad |= !(c) << (b))
#define PAD(p) (((unsigned char *) (p))[3])
#define IS(v, x, y, z) ((v).c[0] == x && (v).c[1] == y && (v).c[2] == z)
s3 mk(int a, int b, int c) { return (s3) {{a, b, c}}; }
s3 rd(_Atomic s3 *p) { return *p; }
void wr(_Atomic s3 *p, s3 v) { *p = v; }
int swap(_Atomic s3 *p, s3 *e, s3 v) { return __atomic_compare_exchange(p, e, &v, 0, 5, 5); }
int main(void) {
  s3 v; struct { s3 v; char guard[5]; } h = {{{0}}, {90, 90, 90, 90, 90}};
  g = mk(1, 2, 3); v = g; CHECK(0, IS(v, 1, 2, 3) && PAD(&g) == 0 && after == 77);
  h.v = g; CHECK(0, IS(h.v, 1, 2, 3) && h.guard[0] == 90);
  wr(&ga[1], mk(4, 5, 6)); v = rd(ga + 1); CHECK(1, IS(v, 4, 5, 6)); v = ga[0]; CHECK(1, IS(v, 0, 0, 0));
  _Atomic s3 loc = mk(7, 8, 9); CHECK(2, PAD(&loc) == 0); as3 l2 = loc; v = l2; CHECK(2, PAD(&l2) == 0 && IS(v, 7, 8, 9));
  struct box b = {1, v, 2, {v, loc, v}}; CHECK(2, PAD(&b.m) == 0 && PAD(&b.arr[1]) == 0 && b.y == 2); v = b.arr[2]; CHECK(2, IS(v, 7, 8, 9));
  h.v = mk(7, 8, 9); CHECK(3, swap(&loc, &h.v, mk(1, 1, 1)) && h.guard[0] == 90 && IS(h.v, 7, 8, 9));
  CHECK(3, !swap(&loc, &h.v, mk(2, 2, 2)) && IS(h.v, 1, 1, 1) && h.guard[0] == 90);
  v = mk(3, 3, 3); __atomic_exchange(&loc, &v, &h.v, 5); CHECK(4, IS(h.v, 1, 1, 1) && h.guard[0] == 90 && PAD(&loc) == 0);
  __atomic_load(&loc, &h.v, 5); CHECK(4, IS(h.v, 3, 3, 3) && h.guard[0] == 90);
  v = mk(4, 4, 4); __atomic_store(&loc, &v, 5); v = (g = loc); CHECK(4, IS(v, 4, 4, 4));
  __typeof__(g) t2; _Atomic s3 *q = &ga[0]; q++; CHECK(5, sizeof t2 == 4 && __alignof__(t2) == 4 && q == &ga[1]);
  as3 i = {{1, 2, 3}}; v = i; CHECK(5, PAD(&i) == 0 && IS(v, 1, 2, 3));
  v = gi; CHECK(6, IS(v, 4, 5, 6) && PAD(&gi) == 0); v = gj[1]; CHECK(6, IS(v, 2, 3, 0));
#if __SIZEOF_LONG__ == 8
  _Static_assert(sizeof(_Atomic s5) == 8 && sizeof(_Atomic s6) == 8 && _Alignof(_Atomic s7) == 8, "8");
  _Atomic s6 k; s6 w = {1, -2, 3}; k = w; w = (s6) {0}; w = k; CHECK(7, w.a == 1 && w.b == -2 && w.c == 3 && ((short *) &k)[3] == 0);
  _Atomic s5 f; s5 fv = {{1, 2, 3, 4, 5}}; f = fv; fv = f; _Atomic s7 e; s7 ev = {{1, 2, 3, 4, 5, 6, 7}}; e = ev; ev = e;
  CHECK(7, fv.c[4] == 5 && fv.c[0] == 1 && ev.c[6] == 7);
#endif
  return bad; }
#endif
