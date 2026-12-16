/* strtod's answers to the bit: the exact case (15 digits or fewer, a power of ten within
 * 22) and its edges, then every field of korebench's 8 MB corpus folded into one hash.
 * the system libc rounds correctly, so equal output is the same bits as the slow path. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
#include "say.h"

static uint64_t bitsof(double d) { uint64_t u; memcpy(&u, &d, sizeof u); return u; }

static void hex(char const *k, uint64_t u) {
  char b[17];
  for (int i = 15; i >= 0; i--, u >>= 4) b[i] = "0123456789abcdef"[u & 15];
  b[16] = 0;
  say_s(k, b); }

/* the bits and how far the parse went */
static void one(char const *s) {
  char *e;
  double d = strtod(s, &e);
  hex(s, bitsof(d));
  say_n("  end", (long) (e - s)); }

static uint64_t h = 14695981039346656037ull;          /* fnv-1a over bits and ends */
static long nf;
static void fold(char const *s) {
  char *e;
  uint64_t u = bitsof(strtod(s, &e)) ^ ((uint64_t) (e - s) << 56);
  for (int i = 0; i < 8; i++, u >>= 8) h = (h ^ (u & 255)) * 1099511628211ull;
  nf++; }

int main(void) {
  static char const *edge[] = {
    "0", "-0", "1", "0.1", "0.3", "2.5", "-2.5", "0.05", "1.5e-5", "47936", "000123",
    "1e22", "1e23", "1e-22", "1e-23", "3.0e-22", "9e22",
    "123456789012345", "1234567890123456", "123456789012345e22", "123456789012345e-22",
    "123456789012345e23", "123456789012345e-23", "999999999999999e22", "0.000000000000001",
    "9007199254740991", "9007199254740993", "4503599627370497.5",
    "1.7976931348623157e308", "2.2250738585072014e-308", "4.9e-324", "5e-324",
    "28e800", "3b1f00", "000e12", "1e", "1e+", ".5", "5.", "-.5e1", "+7", "12345678901234567890" };
  for (size_t i = 0; i < sizeof edge / sizeof *edge; i++) one(edge[i]);

  /* bench/korebench.sh's gen mixed 8: awk's doubles, so the walk is in doubles too */
  static char const *P[] = { "alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf",
    "hotel", "india", "juliet", "kilo", "lima", "mike", "november", "oscar", "papa", "quebec",
    "romeo", "sierra", "tango" };
  double s = 12345, n = 0, want = 8 * 1048576.0;
  char f[16];
  long nl = 0;
  while (n < want) {
    s = fmod(s * 1103515245 + 12345, 2147483648.0); int a = (int) fmod(floor(s / 65536), 20);
    s = fmod(s * 1103515245 + 12345, 2147483648.0); int b = (int) fmod(floor(s / 65536), 20);
    s = fmod(s * 1103515245 + 12345, 2147483648.0);
    int l = snprintf(f, sizeof f, "%d", (int) fmod(s, 100000));
    fold(f); fold(P[a]); fold(P[b]);
    snprintf(f, sizeof f, "%06x", (unsigned) fmod(s, 16777216));
    fold(f);
    n += l + 1 + strlen(P[a]) + 1 + strlen(P[b]) + 1 + 6 + 1;
    nl++; }
  say_n("corpus lines", nl);
  say_n("corpus fields", nf);
  hex("corpus hash", h);
  return 0; }
