/* callee-saved registers kept across calls to fns that save many of them: one exit and several,
 * a run of calls each leaving the caller's values whole, and a fn with a frame between. on avr at
 * -Os the saves ride __csave and __crestL. main answers 0 */
typedef __UINT32_TYPE__ u32;

__attribute__((noinline)) static u32 mix(u32 a, u32 b, u32 c, u32 d)
{
	u32 x = a * 3, y = b ^ 5, z = c + 7, w = d >> 1;
	for (int i = 0; i < 5; i++) { x += y; y ^= z; z += w; w -= x; }
	return x + y + z + w;
}

/* several exits, each restoring */
__attribute__((noinline)) static u32 pick(u32 a, u32 b, u32 c, u32 d)
{
	u32 x = a * b, y = c ^ d, z = a + d;
	if (x == y) return z;
	if (x < y) return mix(x, y, z, a) ^ z;
	return mix(y, x, z, b) + z;
}

/* a frame: an array the calls see */
__attribute__((noinline)) static u32 framed(u32 n)
{
	volatile u32 t[6];
	for (int i = 0; i < 6; i++) t[i] = mix(n, i, n ^ i, 3);
	return t[0] + t[5] + pick(n, 2, 3, n);
}

int main(void)
{
	volatile u32 s = 9;
	u32 a = s * 5, b = s ^ 0x55, c = s + 1000, d = s << 3;
	u32 r1 = mix(a, b, c, d), r2 = pick(a, b, c, d), r3 = pick(2, 3, 6, 0), r4 = framed(s);
	/* the caller's own values outlive every call */
	if (a != 45 || b != 0x5c || c != 1009 || d != 72) return 1;
	if (r1 != mix(45, 0x5c, 1009, 72) || r2 != pick(45, 0x5c, 1009, 72)) return 2;
	if (r3 != 2) return 3;
	if (r4 != framed(9)) return 4;
	return 0;
}
