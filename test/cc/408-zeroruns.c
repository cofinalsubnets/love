/* long runs of zeros in static images: a tail after an initializer, a short string in a long
 * array, a bit-field unit inside a zero gap, pointers among the runs, an all-zero initializer.
 * 0 is agreement */

static char tail[200] = {1, 2, 3};
static char words[96] = "hi";
static int sparse[64] = {[5] = 7, [40] = 9};
struct bits { char pad[40]; unsigned a : 3, b : 5; char after[40]; int z; };
static struct bits bf = {.a = 5, .b = 17, .z = 3};
static struct bits bf0 = {{0}, 0, 0, {0}, 0};
static char gap1[50] = {4};
static char *ptrs[6] = {0, tail, 0, 0, words, 0};
static char gap2[50];
static struct { int k; char *p; char run[33]; char *q; } mix = {1, tail + 2, {0}, words + 1};

/* the count of nonzero bytes in [p, p + n) */
static int nz(void const *p, int n) {
  unsigned char const *b = p; int c = 0;
  for (int i = 0; i < n; i++) c += b[i] != 0;
  return c; }

int main(void) {
  int bad = 0;
  if (tail[0] != 1 || tail[2] != 3 || nz(tail, sizeof tail) != 3) bad |= 1;
  if (words[0] != 'h' || words[1] != 'i' || nz(words, sizeof words) != 2) bad |= 2;
  if (sparse[5] != 7 || sparse[40] != 9 || nz(sparse, sizeof sparse) != 2) bad |= 4;
  if (bf.a != 5 || bf.b != 17 || bf.z != 3 || nz(bf.pad, sizeof bf.pad) || nz(bf.after, sizeof bf.after)) bad |= 8;
  if (nz(&bf0, sizeof bf0)) bad |= 16;
  if (gap1[0] != 4 || nz(gap1, sizeof gap1) != 1 || nz(gap2, sizeof gap2)) bad |= 32;
  if (ptrs[1] != tail || ptrs[4] != words || ptrs[0] || ptrs[2] || ptrs[3] || ptrs[5]) bad |= 64;
  if (mix.k != 1 || *mix.p != 3 || *mix.q != 'i' || nz(mix.run, sizeof mix.run)) bad |= 128;
  bf0.z = 1; gap2[3] = 2;                       /* written at run time: a zero image stays writable */
  if (bf0.z + gap2[3] != 3) bad |= 16;
  return bad; }
