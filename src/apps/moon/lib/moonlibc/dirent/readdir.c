#include "../impl.h"
struct dirent *readdir(DIR *d) {
  if (d->pos >= d->len) {
    /* the 4th arg is a BSD's basep, which macos writes unasked; linux ignores it */
    long long base;
    long n = sc4(NR_getdents64, d->fd, (long) d->buf, sizeof d->buf, __love_osv == 4 ? (long) &base : 0);
    if (n <= 0) { if (n < 0) errno = (int) -n; return 0; }
    d->len = (int) n; d->pos = 0; }
  if (__love_osv == 2) {
    struct __fb_dirent *fe = (struct __fb_dirent *) (d->buf + d->pos);
    unsigned l = fe->d_namlen;
    if (l > 255) l = 255;
    d->pos += fe->d_reclen;
    d->ent.d_ino = fe->d_ino;
    d->ent.d_off = fe->d_off;
    d->ent.d_reclen = sizeof d->ent;
    d->ent.d_type = fe->d_type;
    memcpy(d->ent.d_name, fe->d_name, l);
    d->ent.d_name[l] = 0;
    return &d->ent; }
  if (__love_osv == 4) {
    /* macos's getdirentries64 record: namlen before type, a 1024-byte name */
    struct __mac_dirent *me = (struct __mac_dirent *) (d->buf + d->pos);
    unsigned l = me->namlen;
    if (l > 255) l = 255;
    d->pos += me->reclen;
    d->ent.d_ino = me->ino;
    d->ent.d_off = (long) me->seekoff;
    d->ent.d_reclen = sizeof d->ent;
    d->ent.d_type = me->type;
    memcpy(d->ent.d_name, me->name, l);
    d->ent.d_name[l] = 0;
    return &d->ent; }
  if (__love_osv == 3) {
    /* netbsd's __getdents30 record has no d_off */
    struct __nb_dirent *ne = (struct __nb_dirent *) (d->buf + d->pos);
    unsigned l = ne->namlen;
    if (l > 255) l = 255;
    d->pos += ne->reclen;
    d->ent.d_ino = ne->fileno;
    d->ent.d_off = 0;
    d->ent.d_reclen = sizeof d->ent;
    d->ent.d_type = ne->type;
    memcpy(d->ent.d_name, ne->name, l);
    d->ent.d_name[l] = 0;
    return &d->ent; }
  if (__love_osv == 5) {
    /* dragonfly's record: no reclen, its length the name's rounded to 8 past the head */
    struct __df_dirent *de = (struct __df_dirent *) (d->buf + d->pos);
    unsigned l = de->namlen;
    if (l > 255) l = 255;
    d->pos += (int) ((16 + de->namlen + 1 + 7) & ~7u);
    d->ent.d_ino = de->ino;
    d->ent.d_off = 0;
    d->ent.d_reclen = sizeof d->ent;
    d->ent.d_type = de->type;
    memcpy(d->ent.d_name, de->name, l);
    d->ent.d_name[l] = 0;
    return &d->ent; }
  struct dirent *e = (struct dirent *) (d->buf + d->pos);
  d->pos += e->d_reclen;
  return e; }
