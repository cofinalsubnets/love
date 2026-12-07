/* a macro whose name one expansion pastes, with its arguments read past that expansion, may
   use the pasting macro again: its expansion ended at its last token */
#define CAT(a, b) a##b
#define CC(a, b) CAT(a, b)
#define P_1(x) CC(R_, x)
#define P_2(x, y) CC(R_, x) + P_1(y)
#define FE(n, args) CC(P_, n) args
#define R_y 40
#define R_z 2
/* C11 6.10.3.4's own: f(2)(9) is 2*9*g, the second g left painted */
#define f(a) a*g
#define g(a) f(a)
int main(void)
{
	if (FE(1, (y)) != 40) return 1;
	if (FE(2, (y, z)) != 42) return 2;
	{
		int g = 5;
		if (f(2)(9) != 90) return 3;
	}
	return 0;
}
