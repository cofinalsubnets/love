/* a block-scope static hides a file-scope enum constant or typedef of its name, as an
   automatic does, to its block's end */
enum e { a, d };
typedef int T;
static int f(void) { static int d = 5; return d; }
static int g(void) { static int *d = 0; d = 0; return d == 0; }
static int h(void) { static int T = 2; T++; return T; }
static int k(void) { { static int d = 7; if (d != 7) return 0; } return d; }
int main(void)
{
  T t = 1;
  return f() + g() + h() + k() + t;     /* 5 + 1 + 3 + 1 + 1 = 11 */
}
