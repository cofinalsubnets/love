/* a typedef's alignment rides every pointer to it, whatever the declarator's scope: the
   exit is a mask of the positions that answer short of 16, so 0 */
#include <stddef.h>

typedef int ai __attribute__((aligned(16)));
typedef ai bi;
typedef ai *aip;

ai *gp; bi *gq; ai **gpp; ai *ga[2]; aip gt;
static ai *sp;
extern ai *ep;
ai *ep, *gp2;
ai (*gpar);
struct m { ai *p; } gm;
struct s { char c; ai x; };

ai *rf(void) { return 0; }
size_t par(ai *p) { return __alignof__(*p); }
size_t kr(p) ai *p; { return __alignof__(*p); }

int main(void)
{
	ai *lp = 0; aip lt = 0; void *v = 0;
	size_t a[] = {
		__alignof__(*gp), __alignof__(*gq), __alignof__(**gpp), __alignof__(*ga[1]), __alignof__(*gt),
		__alignof__(*sp), __alignof__(*ep), __alignof__(*gp2), __alignof__(*gpar), __alignof__(gp[1]),
		__alignof__(*gm.p), __alignof__(*rf()), par(0), kr(0), __alignof__(*lp), __alignof__(*lt),
		__alignof__(*(ai *)v), __alignof__(struct s), offsetof(struct s, x), sizeof(struct s) / 2,
	};
	int r = 0;
	for (size_t i = 0; i < sizeof a / sizeof *a; i++)
		r |= (a[i] != 16) << (i % 7);
	return r;
}
