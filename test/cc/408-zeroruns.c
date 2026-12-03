// long runs of zeros in static images: a tail after an initializer, a short string in a long
// array, a bit-field unit inside a zero gap, pointers among the runs, an all-zero initializer
#include <stdio.h>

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

static unsigned sum(void const *p, unsigned n) {
  unsigned char const *b = p; unsigned s = 0;
  for (unsigned i = 0; i < n; i++) s = s * 31 + b[i];
  return s; }

int main(void) {
  printf("tail %u %d\n", sum(tail, sizeof tail), tail[2]);
  printf("words %u %s\n", sum(words, sizeof words), words);
  printf("sparse %d %d %d\n", sparse[5], sparse[40], sparse[63]);
  printf("bits %u %u %d %d\n", bf.a, bf.b, bf.z, bf.pad[39] + bf.after[0]);
  printf("bits0 %u\n", sum(&bf0, sizeof bf0));
  printf("gaps %d %d %u\n", gap1[0], gap1[49], sum(gap2, sizeof gap2));
  printf("ptrs %d %d %d\n", ptrs[1] == tail, ptrs[4] == words, ptrs[0] == 0 && ptrs[5] == 0);
  printf("mix %d %d %d %u\n", mix.k, *mix.p, *mix.q, sum(mix.run, sizeof mix.run));
  bf0.z = 1; gap2[3] = 2;
  return bf0.z + gap2[3] + tail[0]; }
