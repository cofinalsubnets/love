/* packed on a member, as gcc and clang lay it: after a declarator, among the specifiers (every
 * declarator of the line), after the type; one declarator of two; under an aligned ask; on an
 * array, a struct, a pointer, a union and a bitfield. _Alignas outranks it, a nested packed
 * struct keeps its own, and a packed typedef is ignored. a double _Complex aligns as its double
 * does (4 on i386). the answer folds sizes, alignments, offsets and the bytes of each struct after
 * stores through its members */
#include <stddef.h>
#define P __attribute__((packed))
typedef unsigned long long u64;
struct a { char c; int x P; };
struct b { char c; P int x; };
struct d { char c; int P x; };
struct e { char c; int x P, y; };
struct f { char c; P int x, y; };
struct g { char c; int x P __attribute__((aligned(2))); };
struct h { char c; int x[3] P; };
struct i { char c; int b:20 P; int d:20 P; };
struct j { char c; struct { int q; } x P; };
struct k { char c; int *x P; };
struct l { char c; union { int q; char r; } x P; long long z; };
struct m { char c; _Alignas(4) int x P; };
struct n { char c; __attribute__((__packed__)) short x; };
struct o { char c; struct __attribute__((packed)) { char r; int q; } x; };
struct p { char c; struct { int q; } x[2] P; };
struct q { int x:7; int y:25 P; int z:4 P; };
typedef int pi P; struct r { char c; pi x; };
struct s { char c; long long x P; short y; double z P; };
union u { char c; int x P; };
struct cz { char c; double _Complex z; float _Complex f; };

static u64 h;
static void mix(u64 v) { h = h * 1000003 + v; }
static void bytes(const void *p, unsigned n) { const unsigned char *b = p; for (unsigned i = 0; i < n; i++) mix(b[i]); }
#define Z(s, f) mix(sizeof(struct s)), mix(_Alignof(struct s)), mix(offsetof(struct s, f))
#define S(s) mix(sizeof(struct s)), mix(_Alignof(struct s))

int main(void)
{
	Z(a, x); Z(b, x); Z(d, x); Z(e, y); Z(f, y); Z(g, x); Z(h, x); S(i); Z(j, x); Z(k, x);
	Z(l, x); Z(l, z); Z(m, x); Z(n, x); Z(o, x); Z(p, x); S(q); Z(r, x); Z(s, y); Z(s, z);
	mix(sizeof(union u)); mix(_Alignof(union u)); Z(cz, z); Z(cz, f); mix(_Alignof(double _Complex));
	mix(__alignof__(((struct a *) 0)->x)); mix(__alignof__(((struct g *) 0)->x));
	{ struct a v; __builtin_memset(&v, 0, sizeof v); v.c = 1; v.x = 0x11223344; v.x += 1; bytes(&v, sizeof v); mix(v.x); }
	{ struct f v; __builtin_memset(&v, 0, sizeof v); v.x = -2; v.y = v.x * 3; bytes(&v, sizeof v); mix(v.y); }
	{ struct h v; __builtin_memset(&v, 0, sizeof v); for (int k = 0; k < 3; k++) v.x[k] = k * 0x01010101; bytes(&v, sizeof v); }
	{ struct i v; __builtin_memset(&v, 0, sizeof v); v.b = 0x54321; v.d = -7; bytes(&v, sizeof v); mix(v.b); mix((u64) v.d); }
	{ struct q v; __builtin_memset(&v, 0, sizeof v); v.x = 9; v.y = 0x123456; v.z = -1; bytes(&v, sizeof v); mix((u64) v.z); }
	{ struct s v; __builtin_memset(&v, 0, sizeof v); v.c = 3; v.x = 0x0102030405060708ll; v.y = 9; v.z = 2.5; bytes(&v, sizeof v); mix((u64) (v.z * 4)); }
	{ struct p v; __builtin_memset(&v, 0, sizeof v); v.x[1].q = 77; bytes(&v, sizeof v); }
	{ struct l v; __builtin_memset(&v, 0, sizeof v); v.x.q = 5; v.z = 6; bytes(&v, sizeof v); }
	return (int) (h % 251);
}
