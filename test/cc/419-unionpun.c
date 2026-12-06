/* a union read as another member than the one written: float and word bits each way, a two-byte
 * one, an eight-byte one, a member stepped in a loop, and the ones that must stay in memory (a member's address taken,
 * the whole union copied). main answers 0 */
typedef __UINT32_TYPE__ u32;
typedef unsigned short u16;

static u32 bits(float f) { union { float f; u32 u; } x; x.f = f; return x.u; }
static float flt(u32 u) { union { float f; u32 u; } x; x.u = u; return x.f; }
static u16 swap(u16 v) { union { u16 w; short s; } x; x.w = v; x.s = (short) (x.w << 8 | x.w >> 8); return x.w; }
static long long wide(unsigned long long v) { union { unsigned long long u; long long s; } x; x.u = v; x.s = -x.s; x.u ^= 0xff00ull << 40; return x.s >> 4; }
static u32 steps(int n) { union { u32 u; float f; } x; x.u = 0; for (int i = 0; i < n; i++) x.u += 3; x.f = x.f * 2.0f; return x.u; }
static u32 viaaddr(float f) { union { float f; u32 u; } x; float *p = &x.f; *p = f; return x.u; }
static u32 whole(float f) { union U { float f; u32 u; } x, y; x.f = f; y = x; return y.u; }

int main(void) {
	volatile float h = 1.5f;
	if (bits(h) != 0x3fc00000u) return 1;
	if (flt(0x40490fdbu) != 3.14159274f) return 2;
	if (bits(flt(0xc2280000u)) != 0xc2280000u) return 3;
	if (swap(0x1234) != 0x3412) return 4;
	if (wide(0x100) != (long long) ((0xffffffffffffff00ull ^ 0xff00ull << 40)) >> 4) return 8;
	if (steps(4) != 24u) return 5;                   /* 12 is denormal: doubled, its bits double */
	if (viaaddr(-2.0f) != 0xc0000000u) return 6;
	if (whole(0.25f) != 0x3e800000u) return 7;
	return 0;
}
