/* each enum is a type of its own, compatible with the integer type it lays as and with nothing
   else: two enums differ, through pointers too, and _Generic tells them apart. the type it lays
   as is the target's: unsigned int, or the smallest under short enums */
enum a { A0, A1 };
enum b { B0, B1 };
enum fw;                                 /* named before its definition */
enum fw *pf;
enum fw { F0, F1, F2 };
typedef enum a TA;
typedef enum { U0 = 3 } TU;              /* untagged: a type of its own too */
typedef enum { V0 = 3 } TV;
struct s { enum a k : 2; enum b j; };

enum a va = A1;
enum b vb = B1;
enum fw vf = F2;
TU vu = U0;

static int inner(void)
{
  enum a { I0 = 7 };                     /* a new enum a, hiding the outer one */
  enum a x = I0;
  return __builtin_types_compatible_p(__typeof__(x), __typeof__(va)) ? 0 : x;
}

int main(void)
{
  struct s t = { A1, B1 };
  int r = 0;
  r += !__builtin_types_compatible_p(enum a, enum b);
  r += __builtin_types_compatible_p(enum a, unsigned char) + __builtin_types_compatible_p(enum a, unsigned short)
       + __builtin_types_compatible_p(enum a, unsigned int) == 1;     /* the one it lays as */
  r += __builtin_types_compatible_p(enum a, TA);
  r += !__builtin_types_compatible_p(enum a *, enum b *);
  r += __builtin_types_compatible_p(enum fw *, __typeof__(pf));
  r += !__builtin_types_compatible_p(TU, TV);
  r += __builtin_types_compatible_p(__typeof__(vu), TU);
  r += _Generic(va, enum b: 0, enum a: 1, default: 0);
  r += _Generic(vb, unsigned char: 1, unsigned short: 1, unsigned int: 1, default: 0);
  r += _Generic(vu, TV: 0, TU: 1, default: 0);
  r += _Generic(&vf, enum fw *: 1, default: 0);
  r += sizeof(va + 1) == sizeof(int);
  r += (va + vb + vf) == 4 && t.k == A1 && t.j == B1;
  r += inner() == 7;
  return r;                              /* 14 */
}
