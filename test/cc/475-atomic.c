/* _Atomic: a plain read, write, op= and step of an atomic object is one whole access, a float's and a
   bool's by a compare-exchange loop; the qualifier rides pointers, members, arrays and typedefs */
#if defined __STDC_NO_ATOMICS__ || !defined __GCC_HAVE_SYNC_COMPARE_AND_SWAP_4
int main(void) { return 13; }
#else
_Atomic int i; _Atomic(char) c; _Atomic float d; _Atomic _Bool b; int arr[4]; int *_Atomic pp = arr; _Atomic float fa[3];
struct s { int x; _Atomic unsigned short h; _Atomic(int) l; } s, *sp = &s;
typedef _Atomic int ai; ai t = 5; static _Atomic int zz = 7;
_Static_assert(_Generic(i, int: 1, default: 0), "g");
_Static_assert(_Generic(&i, _Atomic int *: 1, default: 0), "p");
_Static_assert(sizeof i == sizeof(int), "s");
#if defined __arm__ && !defined __mooncc__
void __atomic_feraiseexcept(int e) {}   /* libatomic's, which a bare arm gcc has none of */
#endif
#ifdef __clang__   /* it takes no += on an atomic pointer */
#define PP2 (pp++, pp++)
#else
#define PP2 (pp += 2)
#endif
int f(int x) { return i = x; }
int main(void) {
  int r = 0; _Atomic int loc = 3; volatile _Atomic int *q = &i;
  r += f(4) == 4 && i == 4;
  r += i++ == 4 && ++i == 6 && i-- == 6 && --i == 4;
  r += (i += 3) == 7 && (i -= 2) == 5 && (i *= 6) == 30 && (i /= 4) == 7 && (i %= 4) == 3 && (i <<= 4) == 48 && (i >>= 1) == 24;
  r += (i |= 1) == 25 && (i &= 17) == 17 && (i ^= 1) == 16 && (i += 1.5) == 17;
  r++;
  d = 1.5; r += (d *= 2) == 3 && d++ == 3 && d == 4 && (d -= .5) == 3.5;
  r++;
  pp++; PP2; r += pp == arr + 3 && *(pp - 1) == 0 && pp-- == arr + 3 && pp == arr + 2;
  fa[1] = 2; fa[1] += .5f; r += fa[1] == 2.5f && fa[0] == 0;
  sp->h = 65535; sp->h = 0; s.l = 1 << 20; s.l |= 1; r += s.h == 0 && sp->l == (1 << 20 | 1);
  loc += t; *q += loc; r += *q == 25 && loc == 8 && zz == 7;
  *&i = 1; (i) = i ? 2 : 3; r += i == 2 && !(i == 3) && (i, 5) == 5;
  pp = &arr[1]; *pp = 9; pp[1] = 4; r += arr[1] == 9 && arr[2] == 4;
  return r;
}
#endif
