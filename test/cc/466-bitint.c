/* C23's _BitInt up to 64 bits: unsigned wrapping at its width, the usual conversions by width
 * with no promotion, signed values sign-extended from bit n-1, the wb and uwb literals, casts,
 * compound assignment and steps, sizeof and _Generic, members, calls and returns */
#define NI __attribute__((noinline))

typedef _BitInt(17) s17;
typedef unsigned _BitInt(17) u17;
typedef unsigned _BitInt(3) u3;
typedef _BitInt(5) s5;
typedef unsigned _BitInt(7) u7;
typedef _BitInt(40) s40;
typedef unsigned _BitInt(40) u40;
typedef unsigned _BitInt(64) u64;
typedef _BitInt(2) s2;

struct rec { char c; s5 a; u40 b; u3 d; };

NI u17 inc17(u17 x) { return x + 1; }
NI s5 neg5(s5 x) { return -x; }
NI s40 mul40(s40 a, s40 b) { return a * b; }
NI int pick(u3 a, s17 b, u7 c) { return (int)a + (int)b + (int)c; }
NI s17 back(int v) { return v; }

static u3 gu3 = 9;
static s5 gs5 = 17;

int main(void) {
  int r = 0;
  u17 a = 131071; a = a + 1;                     r += a == 0;
  u3 c = 7; c += 2;                              r += c == 1;
  u3 d = 0; d--;                                 r += d == 7;
  u3 e = 5; u3 f = e++;                          r += e == 6 && f == 5;
  u3 g = 6; ++g; ++g;                            r += g == 0;
  s5 x = -1; u7 y = 1;                           r += !(x < y);             /* both as u7: 127 < 1 is false */
  s5 m = 15; m = m + 1;                          r += m == -16;
  s17 n = (s17)65536;                            r += n == -65536;
  u3 h = (u3)13;                                 r += h == 5;
  r += sizeof(s17) == 4 && sizeof(u3) == 1 && sizeof(s40) == 8 && _Alignof(s40) == _Alignof(long long);
  r += _Generic(x + y, u7: 1, default: 0);
  r += _Generic(x + 1, int: 1, default: 0);
  r += _Generic(5wb, _BitInt(4): 1, default: 0) && _Generic(5uwb, unsigned _BitInt(3): 1, default: 0);
  r += _Generic(-1wb, _BitInt(2): 1, default: 0);
  u40 big = 0xffffffffffuwb; big += 2;           r += big == 1;
  s40 sb = -549755813888wb; sb -= 1;             r += sb == 549755813887wb;
  r += mul40(1 << 20, 1 << 19) == -549755813888wb;
  r += inc17(131071) == 0 && neg5(-16) == -16 && neg5(7) == -7;
  r += pick(3, -2, 100) == 101;
  r += back(70000) == -61072;
  struct rec s = { 1, -3, 5, 2 };
  s.a = s.a * 6; s.d = s.d + 7; s.b = s.b - 6;
  r += s.a == 14 && s.d == 1 && s.b == 0xffffffffff;
  r += gu3 == 1 && gs5 == -15;
  u64 w = 0; w -= 1;                             r += w == 18446744073709551615uwb;
  s2 t = 1; t = t + 1;                           r += t == -2;
  u7 sh = 1; sh = sh << 7;                       r += sh == 0;
  u7 q = 100; q = q * 3;                         r += q == 44;
  r += (u17)~(u17)0 == 131071 && (s17)~(s17)0 == -1;
  s17 dv = -7;                                   r += dv / 2 == -3 && dv >> 1 == -4 && dv % 4 == -3;
  r += (double)(u40)-1 == 1099511627775.0;
  switch ((u3)10) { case 2: r += 1; break; default: break; }
  return r;                                      /* 30 */
}
