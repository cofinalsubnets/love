#include "../impl.h"

/* a memory stream's write: buf keeps room for the nul past len */
static int __msput(FILE *f, void const *p, size_t n) {
  if ((size_t) (f->cap - f->len) <= n) {
    size_t c = (size_t) f->cap * 2;
    if (c <= f->len + n) c = f->len + n + 1;
    unsigned char *b = realloc(f->buf, c);
    if (!b) { f->err = 1; return EOF; }
    f->buf = b; f->cap = (int) c; }
  memcpy(f->buf + f->len, p, n);
  f->len += (int) n;
  f->buf[f->len] = 0;
  *f->mp = (char *) f->buf; *f->ms = (size_t) f->len;
  return 0; }
/* a write-only stream into a growing heap buffer; *bp and *sp follow every write, and the
 * buffer outlives fclose, the caller's to free */
FILE *open_memstream(char **bp, size_t *sp) {
  FILE *f = malloc(sizeof(FILE));
  unsigned char *b = malloc(64);
  if (!f || !b) { free(f); free(b); return 0; }
  memset(f, 0, sizeof(FILE));
  f->fd = -1;
  f->wr = 1;
  f->heap = 1;
  f->buf = b; f->cap = 64; b[0] = 0;
  f->mp = bp; f->ms = sp; f->put = __msput;
  *bp = (char *) b; *sp = 0;
  __love_fopened(f);
  return f; }
