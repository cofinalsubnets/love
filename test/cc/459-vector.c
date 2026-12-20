/* gnu vectors: __attribute__((vector_size)) in each place it may stand, elementwise arithmetic,
 * a scalar broadcast, comparisons to 0 and -1, subscripts read and written, compound assignment
 * through an lvalue read once, casts between vectors of a size, the convert and shuffle builtins,
 * and vectors by value where the target lays them */
#define NI __attribute__((noinline))
#define V(t) __attribute__((vector_size(4 * sizeof(t))))

typedef int vi V(int);
typedef unsigned vu V(unsigned);
typedef float vf V(float);
typedef signed char vc V(signed char);
typedef short vs V(short);
typedef __UINT32_TYPE__ vw V(__UINT32_TYPE__);
typedef int vi2 __attribute__((__vector_size__(2 * sizeof(int))));
typedef int vi8 V(int[2]);

struct sv { char c; vi v; vf w; };
union uv { vi v; int a[4]; };

vi gi = { 1, 2, 3, 4 };
vf gf = { 0.5f, 1.5f, -2.0f };                            /* the last element zero */
vi garr[3] = { { 1 }, { 0, 2 }, { 0, 0, 3 } };
int k;

NI int idx(void) { return k++; }
NI vi *pick(vi *p) { k++; return p; }

/* no vector crosses a call here: i386, mips and arm refuse one by value */
#define EQ4(e, x, y, z, w) ({ __typeof__(e) q_ = (e); q_[0] == (x) && q_[1] == (y) && q_[2] == (z) && q_[3] == (w); })
#define eqi EQ4
#define eqf EQ4

#if !defined(__i386__) && !defined(__mips__) && !defined(__arm__)
/* by value: an argument, an answer, one in a struct, past the registers */
NI vi addv(vi a, vi b) { return a + b; }
NI vf madd(vf a, vf b, float s) { return a * b + s; }
NI struct sv bump(struct sv s) { s.c++; s.v += 1; s.w *= 2; return s; }
NI vi last(vi a, vi b, vi c, vi d, vi e, vi f, vi g, vi h, vi i, vi j) { return a + b + c + d + e + f + g + h + i + j; }
NI vi2 swap2(vi2 a) { vi2 r = { a[1], a[0] }; return r; }
NI vc negc(vc a) { return -a; }
static int byval(void) {
  int a = 0;
  vi one = { 1, 1, 1, 1 };
  a += eqi(addv(gi, one), 2, 3, 4, 5);
  a += eqf(madd(gf, gf, 1), 1.25f, 3.25f, 5, 1);
  struct sv s = { 'a', { 1, 2, 3, 4 }, { 1, 2, 3, 4 } };
  s = bump(s);
  a += s.c == 'b' && eqi(s.v, 2, 3, 4, 5) && eqf(s.w, 2, 4, 6, 8);
  a += eqi(last(one, one, one, one, one, one, one, one, one, gi), 10, 11, 12, 13);
  vi2 p = { 7, 9 };
  p = swap2(p);
  a += p[0] == 9 && p[1] == 7;
  vc c = { 1, -2, 3, -4 };
  c = negc(c);
  a += c[0] == -1 && c[1] == 2 && c[3] == 4;
  return a;                                                /* 6 */
}
#else
static int byval(void) { return 6; }
#endif

int main(void) {
  int a = 0;
  a += sizeof(vi) == 4 * sizeof(int) && _Alignof(vs) <= sizeof(vs) && sizeof(vi8) == 8 * sizeof(int);
  a += __builtin_offsetof(struct sv, v) == _Alignof(vi) && sizeof(struct sv) % _Alignof(vi) == 0;
  vi x = gi, y = { 4, 3, 2, 1 };
  a += eqi(x + y, 5, 5, 5, 5) && eqi(x - y, -3, -1, 1, 3) && eqi(x * y, 4, 6, 6, 4);
  a += eqi(y / x, 4, 1, 0, 0) && eqi(y % x, 0, 1, 2, 1);
  a += eqi(x & y, 0, 2, 2, 0) && eqi(x | y, 5, 3, 3, 5) && eqi(x ^ y, 5, 1, 1, 5);
  a += eqi(x << 2, 4, 8, 12, 16) && eqi(y >> 1, 2, 1, 1, 0) && eqi(x << x, 2, 8, 24, 64);
  a += eqi(-x, -1, -2, -3, -4) && eqi(~x, -2, -3, -4, -5) && eqi(+x, 1, 2, 3, 4);
  a += eqi(x + 10, 11, 12, 13, 14) && eqi(10 - x, 9, 8, 7, 6) && eqi(2 * x, 2, 4, 6, 8);
  a += eqi(x < y, -1, -1, 0, 0) && eqi(x == y, 0, 0, 0, 0) && eqi(x >= 2, 0, -1, -1, -1);
  vf f = gf, g = { 2, 2, 2, 2 };
  a += eqf(f * g, 1, 3, -4, 0) && eqf(f / g, 0.25f, 0.75f, -1, 0) && eqf(f + 0.5f, 1, 2, -1.5f, 0.5f);
  a += (f < g)[0] == -1 && (f < g)[2] == -1 && (f > g)[1] == 0 && (f != f)[3] == 0;
  a += eqf(-f, -0.5f, -1.5f, 2, 0);
  vu u = { 1, 2, 0x80000000u >> 16, 3 };
  a += (u >> 1)[2] == 0x4000 && (u - 2)[0] > 2;              /* unsigned: shifts and wraps */
  x[2] = 30;
  a += x[2] == 30 && gi[2] == 3;
  k = 0;
  garr[0][1 + idx()] += 5;                                   /* the index read once */
  garr[idx()] += 1;
  a += k == 2 && garr[0][1] == 5 && garr[1][0] == 1;
  k = 0;
  *pick(&garr[1]) *= 3;
  a += k == 1 && eqi(garr[1], 3, 9, 3, 3);
  x = gi;
  x += y;
  x <<= 1;
  x -= 1;
  a += eqi(x, 9, 9, 9, 9);
  union uv w = { .v = { 1, 2, 3, 4 } };
  a += w.a[3] == 4;
  vf b = (vf)(vw){ 0x3f800000, 0x40000000, 0, 0 };           /* a cast keeps the bits */
  a += b[0] == 1 && b[1] == 2;
  vs s = (vs){ 1, 2, 3, 4 } * (short)3;
  a += s[3] == 12 && sizeof(s) == 4 * sizeof(short);
  vi *pv = &garr[2];
  a += (*pv)[2] == 3 && pv[0][1] == 0;
  vi8 big = { 1, 2, 3, 4, 5, 6, 7, 8 };
  big = big + big;
  a += big[7] == 16 && big[0] == 2;
  vf cf = __builtin_convertvector(gi, vf);
  vi ci = __builtin_convertvector(gf * 3, vi);              /* toward zero */
  a += eqf(cf, 1, 2, 3, 4) && eqi(ci, 1, 4, -6, 0);
  vi sh = __builtin_shufflevector(gi, y, 3, 4, 0, 7);
  vi2 lo = __builtin_shufflevector(gi, gi, 1, 2);
  vi8 cat = __builtin_shufflevector(gi, y, 0, 1, 2, 3, 4, 5, 6, 7);
  a += eqi(sh, 4, 4, 1, 1) && lo[0] == 2 && lo[1] == 3 && cat[4] == 4 && cat[7] == 1;
  a += byval();
  return a;                                                  /* 24 + 6 */
}
