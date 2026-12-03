/* __builtin_mul_overflow over long long at the edges of 2^63 and 2^64, signed, unsigned
 * and mixed, into a long long, an unsigned one and an int. a table a family, so a 32 KB part
 * holds it. exit-code only: a bit per family */
typedef long long i64;
typedef unsigned long long u64;

#define MN (-9223372036854775807LL - 1)
#define UMAX 18446744073709551615ULL

static const struct { i64 a, b, r; int o; } ss[] = {
	{ 3037000499LL, 3037000499LL, 9223372030926249001LL, 0 },
	{ 3037000501LL, 3037000499LL, -9223372036709301617LL, 1 },
	{ -3037000499LL, 3037000499LL, -9223372030926249001LL, 0 },
	{ MN, -1, MN, 1 },
	{ MN, 1, MN, 0 },
	{ 4294967296LL, -2147483648LL, MN, 0 },
	{ 4294967296LL, 2147483648LL, MN, 1 },
};
static const struct { u64 a, b, r; int o; } uu[] = {
	{ 4294967295ULL, 4294967295ULL, 18446744065119617025ULL, 0 },
	{ 4294967296ULL, 4294967296ULL, 0, 1 },
	{ UMAX, 1, UMAX, 0 },
	{ UMAX, 2, UMAX - 1, 1 },
};
/* unsigned into signed, signed into unsigned */
static const struct { u64 a, b; i64 r; int o; } us[] = {
	{ 4294967295ULL, 3, 12884901885LL, 0 },
	{ UMAX, 1, -1, 1 },
};
static const struct { i64 a, b; u64 r; int o; } su[] = {
	{ 6074000998LL, 3, 18222002994ULL, 0 },
	{ 4611686018427387904LL, 3, 13835058055282163712ULL, 0 },
	{ -3037000499LL, 1, 18446744070672551117ULL, 1 },
	{ 0, -5, 0, 0 },
};

static volatile int i = -3, z;

int main(void)
{
	int bad = 0, n, k;
	i64 r;
	u64 q;

	for (k = 0; k < (int) (sizeof ss / sizeof *ss); k++)
		bad |= (__builtin_mul_overflow(ss[k].a + z, ss[k].b, &r) != ss[k].o || r != ss[k].r) << 0;
	for (k = 0; k < (int) (sizeof uu / sizeof *uu); k++)
		bad |= (__builtin_mul_overflow(uu[k].a + z, uu[k].b, &q) != uu[k].o || q != uu[k].r) << 1;
	for (k = 0; k < (int) (sizeof us / sizeof *us); k++)
		bad |= (__builtin_mul_overflow(us[k].a + z, us[k].b, &r) != us[k].o || r != us[k].r) << 2;
	for (k = 0; k < (int) (sizeof su / sizeof *su); k++)
		bad |= (__builtin_mul_overflow(su[k].a + z, su[k].b, &q) != su[k].o || q != su[k].r) << 3;
	/* an int by a long long, and long longs into an int */
	bad |= (__builtin_mul_overflow(i, 4294967296LL + z, &r) != 0 || r != -12884901888LL) << 4;
	bad |= (__builtin_mul_overflow(4294967296LL + z, 2LL, &n) != 1) << 5;
	bad |= (__builtin_mul_overflow(i, 2LL + z, &n) != 0 || n != -6) << 5;
	return bad;
}
