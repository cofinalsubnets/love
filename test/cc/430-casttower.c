/* a tower of integer casts, as nested kernel macros lay one, compiles in time linear in its
   height: 64 casts over a variable and over a float constant. no libc */
#define C1(x) ((int)(long)(x))
#define C2(x) C1(C1(x))
#define C4(x) C2(C2(x))
#define C8(x) C4(C4(x))
#define C16(x) C8(C8(x))
#define C32(x) C16(C16(x))

static volatile int v = 7;

int main(void)
{
	int a = v;
	if (C32(a) != 7) return 1;
	if (C32(2.5 * 4) != 10) return 2;
	if (C32(a + C32(-2.75)) != 5) return 3;
	return 0;
}
