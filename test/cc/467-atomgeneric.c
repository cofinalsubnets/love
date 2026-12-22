/* gcc's generic __atomic forms: load, store, exchange and compare_exchange by address, over
   integers, a pointer, a float and a small aligned struct, read as the unsigned of their size;
   the exchanges keep to a word, where the target has a compare and swap */
struct pair { short a, b; } __attribute__((aligned(4)));
static int i = 5;
static char c = 'a';
static float f = 1.5f;
static struct pair pr = { 1, 2 };
static int *p;

int main(void)
{
  int r = 0, v, w;
  __atomic_load(&i, &v, __ATOMIC_SEQ_CST);
  r += v == 5;
  w = 9;
  __atomic_store(&i, &w, __ATOMIC_RELEASE);
  r += i == 9;
  char cv = 'b', co;
  __atomic_load(&c, &co, __ATOMIC_ACQUIRE);
  __atomic_store(&c, &cv, __ATOMIC_RELEASE);
  r += co == 'a' && c == 'b';
  int e = 9, d = 7, lo;
#if __GCC_HAVE_SYNC_COMPARE_AND_SWAP_4
  r += __atomic_compare_exchange(&i, &e, &d, 0, __ATOMIC_SEQ_CST, __ATOMIC_SEQ_CST) && i == 7;
  e = 3;
  r += !__atomic_compare_exchange(&i, &e, &d, 1, __ATOMIC_SEQ_CST, __ATOMIC_RELAXED) && e == 7;
#else
  __atomic_store(&i, &d, __ATOMIC_SEQ_CST);
  r += 2;
#endif
  __atomic_load(&i, &lo, __ATOMIC_ACQUIRE);
  r += lo == 7;
  float fv = 2.5f, fo;
  struct pair q = { 3, 4 }, o;
#if __GCC_HAVE_SYNC_COMPARE_AND_SWAP_4
  __atomic_exchange(&f, &fv, &fo, __ATOMIC_SEQ_CST);
  __atomic_exchange(&pr, &q, &o, __ATOMIC_SEQ_CST);
#else
  __atomic_load(&f, &fo, __ATOMIC_SEQ_CST);
  __atomic_store(&f, &fv, __ATOMIC_SEQ_CST);
  __atomic_load(&pr, &o, __ATOMIC_SEQ_CST);
  __atomic_store(&pr, &q, __ATOMIC_SEQ_CST);
#endif
  r += fo == 1.5f && f == 2.5f;
  r += o.a == 1 && o.b == 2 && pr.a == 3 && pr.b == 4;
  int *pp = &i, *po;
  __atomic_store(&p, &pp, __ATOMIC_SEQ_CST);
  __atomic_load(&p, &po, __ATOMIC_SEQ_CST);
  r += po == &i && *po == 7;
  return r;                              /* 9 */
}
