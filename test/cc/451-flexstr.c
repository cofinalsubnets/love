/* a string literal initializing a flexible array lays its bytes and NUL past the struct, as a
 * brace list does; `const` after a tag head still makes the object read-only data */
struct s { void *ap; unsigned long len; char b[]; };
struct s const a = { 0, 3, "\001\002\003" };
struct s const b = { 0, 3, { 4, 5, 6 } };
struct s c = { 0, 3, "xyz" };
static struct s const d = { 0, 3, "pqr" };
struct s const *pa = &a, *pd = &d;

int main(void)
{
	int r = 0;
	if (pa->b[0] != 1 || pa->b[2] != 3 || pa->b[3]) r |= 1;
	if (b.b[2] != 6) r |= 2;
	if (c.b[0] != 'x' || c.b[2] != 'z' || c.b[3]) r |= 4;
	if (pd->b[1] != 'q' || pd->b[3]) r |= 8;
	return r + 40;
}
