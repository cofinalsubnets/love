/* _Atomic on a struct or union of 1, 2, 4 or 8 bytes: aligned to its size, read and written whole, as an
   object, a member, an element and through a pointer, and by the generic builtins, which clang refuses here */
#if defined __STDC_NO_ATOMICS__ || !defined __GCC_HAVE_SYNC_COMPARE_AND_SWAP_4 || defined __clang__
int main(void) { return 17; }
#else
typedef struct { int a, b; } s8; typedef struct { short a, b; } s4; typedef struct { char c; } s1; typedef struct { char c[2]; } s2;
typedef union { int i; float f; } u4; typedef _Atomic s4 as4;
struct box { char x; _Atomic s4 m; char y; as4 arr[2]; };
_Static_assert(sizeof(_Atomic s4) == 4 && _Alignof(_Atomic s4) == 4 && _Alignof(s4) == 2, "4");
_Static_assert(__builtin_offsetof(struct box, m) == 4 && __builtin_offsetof(struct box, arr) == 12 && sizeof(struct box) == 20, "box");
_Static_assert(_Alignof(_Atomic(s2)) == 2 && _Alignof(_Atomic s1) == 1, "2");
char pad; _Atomic s4 g = {1, 2}; char pad2; _Atomic s1 g1; _Atomic(s2) g2; _Atomic u4 gu;
_Static_assert(_Generic(&g, _Atomic s4 *: 1, default: 0) && _Generic(g, s4: 1, default: 0), "gen");
#define AT4(p) (((unsigned long) (p) & 3) == 0)
s4 mk(int a, int b) { return (s4) {a, b}; }
s4 rd(_Atomic s4 *p) { return *p; }
void wr(_Atomic s4 *p, s4 v) { *p = v; }
int swap(_Atomic s4 *p, s4 *e, s4 v) { return __atomic_compare_exchange(p, e, &v, 0, 5, 5); }
int main(void) {
  int r = 0;
  s4 v = g; r += v.a == 1 && v.b == 2;
  g = mk(-3, 4); v = g; r += v.a == -3 && v.b == 4;
  struct box b; b.x = 1; b.y = 7; b.m = g; b.arr[1] = b.m = mk(8, 9); v = b.arr[1]; r += v.a == 8 && v.b == 9 && b.y == 7 && b.x == 1;
  wr(&b.arr[0], mk(5, 6)); v = rd(b.arr); r += v.a == 5 && v.b == 6; v = b.arr[1]; r += v.a == 8;
  g1 = (s1) {100}; s1 w = g1; r += w.c == 100; g2 = (s2) {{1, 2}}; s2 x = g2; r += x.c[0] == 1 && x.c[1] == 2;
  gu = (u4) {.f = 1.0f}; u4 y = gu; r += y.i == 0x3f800000;
  as4 loc = {3, 4}; __atomic_load(&loc, &v, 5); r += v.a == 3 && v.b == 4; r += AT4(&loc) && AT4(&g);
  s4 e = {3, 4}; r += swap(&loc, &e, mk(7, 7)) && !swap(&loc, &e, mk(1, 1)) && e.a == 7;
  v = mk(2, 2); __atomic_exchange(&loc, &v, &e, 5); r += e.b == 7; v = (g = loc); r += v.a == 2 && v.b == 2;
  __typeof__(g) t2; r += __alignof__(t2) == 4 && __alignof__(g) == 4; __typeof__(((void) 0, g)) t3 = g; r += t3.b == 2;
  static _Atomic s4 z; v = z; r += v.a == 0 && sizeof g == 4;
#if __SIZEOF_LONG__ == 8
  _Atomic s8 k = {1, 2}; s8 q = k; k = (s8) {q.b, q.a}; q = k; r += q.a == 2 && q.b == 1 && _Alignof(_Atomic s8) == 8;
#else
  r++;
#endif
  return r; }
#endif
