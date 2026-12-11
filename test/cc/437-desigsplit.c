/* a designator chain into a member, another member, then a chain into the first again:
 * the later chain keeps what the earlier laid (C11 6.7.9p19), as i915's device tables do with
 * .__runtime.ppgtt_type split around .memory_regions. statics, locals and a plain item after */

struct rt { struct { unsigned char ver; } g; unsigned ps; int t; unsigned s; };
struct info { int p; struct rt r; int q; };

#define OLD .r.g.ver = 7, .r.t = 1, .r.s = 31, .p = 3, .r.ps = 4096
#define NEW OLD, .q = 2, .r.t = 2, .r.s = 48, .r.g.ver = 9

static const struct info K = { NEW, .p = 5 };
static struct info E = { .r.t = 1, .p = 3, .r.s = 5 };
static struct info N = { .r.t = 1, .q = 4, .r.s = 5, 6 };   /* 6 goes on after r: q */
static int A[3][2] = { [0][0] = 1, [2][1] = 2, [0][1] = 3 };

int main(void)
{
	struct info l = { NEW, .p = 5 };
	int k = K.r.t + K.r.s + K.r.g.ver + (int)(K.r.ps >> 12) + K.p + K.q;       /* 2+48+9+1+5+2 = 67 */
	int e = E.r.t + E.p + E.r.s;                                                 /* 9 */
	int n = N.r.t + N.r.s + N.q;                                                 /* 12 */
	int a = A[0][0] + A[0][1] + A[2][1];                                         /* 6 */
	int m = l.r.t + l.r.s + l.r.g.ver + (int)(l.r.ps >> 12) + l.p + l.q;       /* 67 */
	return (k == 67) + (e == 9) * 2 + (n == 12) * 4 + (a == 6) * 8 + (m == 67) * 16;   /* 31 */
}
