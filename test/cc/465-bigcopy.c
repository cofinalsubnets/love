/* struct copies on either side of sixteen words, with odd tails, packed and over-aligned:
   by assignment, by value in and out, between globals and locals */
struct w16 { long v[16]; };                          /* sixteen words on a 64-bit target */
struct w17 { long v[17]; char t; };                  /* past them, a byte's tail */
struct i16 { int v[16]; };                           /* sixteen words on a 32-bit one */
struct i15 { int v[15]; short t; };                  /* just under */
struct b137 { char v[137]; };                        /* a char's alignment, past sixteen words */
struct __attribute__((packed)) p139 { char c; long v[17]; short s; };
struct __attribute__((aligned(16))) a144 { int v[36]; };

static struct w17 gw;
static struct i16 gi;

static unsigned __attribute__((noinline)) sum(const void *p, int n)
{
  const unsigned char *b = p;
  unsigned s = 0;
  for (int i = 0; i < n; i++) s = s * 31 + b[i] + i;
  return s;
}

static void __attribute__((noinline)) fill(void *p, int n, int k)
{
  unsigned char *b = p;
  for (int i = 0; i < n; i++) b[i] = (unsigned char) (i * 7 + k);
}

static struct w17 __attribute__((noinline)) back(struct w17 x) { x.v[3] += 1; return x; }
static unsigned __attribute__((noinline)) byval(struct p139 x) { return sum(&x, sizeof x); }

int main(void)
{
  int r = 0;
  {
    struct w16 a, b;
    fill(&a, sizeof a, 1); b = a;
    r += sum(&a, sizeof a) == sum(&b, sizeof b);
  }
  {
    struct w17 a;
    fill(&gw, sizeof gw, 2); a = gw;
    r += sum(&a, sizeof a) == sum(&gw, sizeof gw);
    a = back(gw);
    gw.v[3] += 1;
    r += sum(&a, sizeof a) == sum(&gw, sizeof gw);
  }
  {
    struct i16 a;
    fill(&a, sizeof a, 3); gi = a;
    r += sum(&a, sizeof a) == sum(&gi, sizeof gi);
  }
  {
    struct i15 a, b;
    fill(&a, sizeof a, 4); b = a;
    r += sum(&a, sizeof a) == sum(&b, sizeof b);
  }
  {
    struct b137 a, b;
    fill(&a, sizeof a, 5); b = a;
    r += sum(&a, sizeof a) == sum(&b, sizeof b);
  }
  {
    struct p139 a, b;
    fill(&a, sizeof a, 6); b = a;
    r += sum(&a, sizeof a) == sum(&b, sizeof b);
    r += byval(a) == sum(&b, sizeof b);
  }
  {
    struct a144 a, b;
    fill(&a, sizeof a, 8); b = a;
    r += sum(&a, sizeof a) == sum(&b, sizeof b);
  }
  return r;                                          /* 9 */
}
