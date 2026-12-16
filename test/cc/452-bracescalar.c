/* a scalar's initializer may sit in one brace (C11 6.7.9p11): an array's element, a struct's member
 * or bitfield, behind a designator or a range, nested in a brace that was elided, globals, statics
 * and locals. bits name the failing check, 0 passes */
struct s { int a; int b; };
struct t { struct s s; int c[2]; };
struct bf { int a:3; unsigned b:5; _Bool c; };
int g1[2] = { 1, {4} };
struct t g2 = { { {3}, 4 }, { {5}, 6 } };
double g3[2] = { {1.5}, 2 };
char *g4[2] = { {"hi"}, 0 };
struct bf g5 = { {-2}, {9}, {1} };
int g6[4] = { [2] = {7}, {8} };
int g7[3] = { [0 ... 2] = {6} };
long g8[2][2] = { { {1}, 2 }, { 3, {4} } };
int g9[2][2] = { {1}, 2, {3} };
int main(void) {
  static int s1[2] = { 1, {4} };
  int l1[2] = { 1, {4} };
  struct t l2 = { { {3}, 4 }, { {5}, 6 } };
  double l3[2] = { {1.5}, 2 };
  struct bf l5 = { {-2}, {9}, {1} };
  int l6[4] = { [2] = {7}, {8} };
  long l8[2][2] = { { {1}, 2 }, { 3, {4} } };
  int x = 3;
  int l9[2] = { {x}, {x + 1} };
  int r = 0;
  r |= !(g1[0] == 1 && g1[1] == 4) << 0;
  r |= !(g2.s.a == 3 && g2.s.b == 4 && g2.c[0] == 5 && g2.c[1] == 6) << 1;
  r |= !(g3[0] == 1.5 && g3[1] == 2) << 2;
  r |= !(g4[0][1] == 'i' && !g4[1]) << 3;
  r |= !(g5.a == -2 && g5.b == 9 && g5.c == 1) << 4;
  r |= !(g6[2] == 7 && g6[3] == 8 && !g6[0]) << 5;
  r |= !(g7[0] == 6 && g7[2] == 6) << 6;
  r |= !(g8[0][0] == 1 && g8[0][1] == 2 && g8[1][0] == 3 && g8[1][1] == 4) << 7;
  r |= !(g9[0][0] == 1 && !g9[0][1] && g9[1][0] == 2 && g9[1][1] == 3) << 8;
  r |= !(s1[1] == 4) << 9;
  r |= !(l1[0] == 1 && l1[1] == 4) << 10;
  r |= !(l2.s.a == 3 && l2.s.b == 4 && l2.c[0] == 5 && l2.c[1] == 6) << 11;
  r |= !(l3[0] == 1.5 && l3[1] == 2) << 12;
  r |= !(l5.a == -2 && l5.b == 9 && l5.c == 1) << 13;
  r |= !(l6[2] == 7 && l6[3] == 8 && !l6[0]) << 14;
  r |= !(l8[0][0] == 1 && l8[0][1] == 2 && l8[1][0] == 3 && l8[1][1] == 4) << 15;
  r |= !(l9[0] == 3 && l9[1] == 4) << 16;
  return r;
}
