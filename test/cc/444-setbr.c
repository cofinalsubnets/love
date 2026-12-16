/* a branch on a compare's answer kept in a variable: on the answer and on its negation, for every
   ordering, signed and unsigned, the variable read again after or not */
#define N __attribute__((noinline))
#define T(name, ty, op) \
  N int name(ty a, ty b, int *q) { int t = a op b; int r = 0; if (t) r |= 1; if (!t) r |= 2; \
    int u = a op b; if (!u) r |= 4; *q = u; return r; }
T(slt, int, <) T(sle, int, <=) T(sgt, int, >) T(sge, int, >=) T(seq, int, ==) T(sne, int, !=)
T(ult, unsigned, <) T(ule, unsigned, <=) T(ugt, unsigned, >) T(uge, unsigned, >=)
T(llt, long long, <) T(ulge, unsigned long long, >=)
N int dead(int a, int b) { int t = a <= b; if (t) return 3; return 9; }
N int deadn(unsigned a, unsigned b) { int t = a > b; if (!t) return 3; return 9; }
typedef int (*cmpf)(int, int, int *);
typedef int (*cmpu)(unsigned, unsigned, int *);
int main(void) {
	static const int sv[] = { -2147483647 - 1, -5, -1, 0, 1, 7, 2147483647 };
	static const unsigned uv[] = { 0, 1, 5, 0x7fffffffu, 0x80000000u, 0xffffffffu };
	cmpf sf[] = { slt, sle, sgt, sge, seq, sne };
	cmpu uf[] = { ult, ule, ugt, uge };
	unsigned h = 0;
	for (int f = 0; f < 6; f++)
		for (int i = 0; i < 7; i++)
			for (int j = 0; j < 7; j++) { int q; h = h * 31 + sf[f](sv[i], sv[j], &q); h = h * 7 + q; }
	for (int f = 0; f < 4; f++)
		for (int i = 0; i < 6; i++)
			for (int j = 0; j < 6; j++) { int q; h = h * 31 + uf[f](uv[i], uv[j], &q); h = h * 7 + q; }
	for (int i = 0; i < 7; i++) {
		int q; h = h * 31 + llt(sv[i], -1LL, &q) + q + ulge(sv[i], 5ULL, &q) + q;
		h = h * 31 + dead(sv[i], 0) + deadn(uv[i % 6], 5u);
	}
	return h % 251;
}
