/* a local in one block spelled like a global another block's extern reads: the two stay
 * apart when the fn is copied into its caller */
int ge = 4;
static int nested(void) { int t = 0; { int ge = 1000; t += ge; } { extern int ge; t += ge; } return t; }
static int nested2(int n) { int t = 0; if (n) { extern int ge; t += ge; } { int ge = 20; t += ge; } { extern int ge; t += ge * 3; } return t; }

int main(void) { return (nested() == 1004) + 2 * (nested2(1) == 36); }
