/* gnu's `, ## __VA_ARGS__` pastes its arguments in unexpanded, as any ## operand: WRITE stays
   WRITE until a later paste names M_WRITE. the kernel's nouveau NVDEF counts its arguments so */
#define WRITE 1
#define FALSE (1 == 0)
#define M_WRITE 7
#define M_FALSE 9
#define M_1 100
#define H(z, v) M_##v
#define G(A...) H(0, ##A)
#define GV(...) H(0, ## __VA_ARGS__)
#define PICK(X, _1, _2, IMPL, ...) IMPL
#define D2(X, a, v) M_##v
#define D1(X, v) M_##v
#define D(A...) PICK(X, ##A, D2, D1)(X, ##A)
int main(void)
{
	if (G(WRITE) != 7 || GV(WRITE) != 7 || G(FALSE) != 9) return 1;
	if (D(WRITE) != 7 || D(0, WRITE) != 7 || D(0, FALSE) != 9) return 2;
	return 0;
}
