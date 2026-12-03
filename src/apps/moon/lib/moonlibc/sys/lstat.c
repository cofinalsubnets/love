#include "../impl.h"

int lstat(char const *p, struct stat *st) {
#ifdef __ILP32__
  return __love_statx(AT_FDCWD, p, AT_SYMLINK_NOFOLLOW, st);
#else
  if (__love_osv == 2) {
    struct __fb_stat f;
    long r = er(sc4(NR_newfstatat, AT_FDCWD, (long) p, (long) &f, 0x200));   /* AT_SYMLINK_NOFOLLOW, both BSDs' bit */
    if (r >= 0) __love_fbstat(&f, st);
    return (int) r; }
#ifdef LvMac
  if (__love_osv == 4) {
    struct __mac_stat f;
    long r = er(sc4(NR_newfstatat, AT_FDCWD, (long) p, (long) &f, 0x200));
    if (r >= 0) __love_macstat(&f, st);
    return (int) r; }
#endif
  if (__love_osv == 3) {
    struct __nb_stat f;
    long r = er(sc4(NR_newfstatat, AT_FDCWD, (long) p, (long) &f, 0x200));
    if (r >= 0) __love_nbstat(&f, st);
    return (int) r; }
  if (__love_osv == 5) {
    struct __df_stat f;
    long r = er(sc4(NR_newfstatat, AT_FDCWD, (long) p, (long) &f, 0x200));
    if (r >= 0) __love_dfstat(&f, st);
    return (int) r; }
  return (int) er(sc4(NR_newfstatat, AT_FDCWD, (long) p, (long) st, AT_SYMLINK_NOFOLLOW));
#endif
}
