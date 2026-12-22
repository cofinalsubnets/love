// load.c -- what the box can spare the pool (pool.c), in thousandths of a cpu: what it left idle
// over the window since the last read (/proc/stat's idle and iowait, a BSD's kern.cp_time idle)
// plus what we took ourselves; one cpu whenever /proc/pressure/cpu says tasks waited for one over
// more than LoadPsi of the window, and every cpu where the load cannot be read (android denies an
// app /proc/stat, and there one app has the screen). and the physical cores, from linux's topology
#include "love.h"
#if PoolThreads
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/sysctl.h>
#include <time.h>
#include <unistd.h>

// the share of a window (in thousandths) tasks may wait for a cpu before we take none: an idle
// box shows well under 1%, and past 5% someone already queues, so a thread of ours would
// lengthen a queue rather than fill a gap
enum { LoadPsi = 50 };

uint64_t load_ns(void) {
 struct timespec t;
 clock_gettime(CLOCK_MONOTONIC, &t);
 return (uint64_t) t.tv_sec * 1000000000u + (uint64_t) t.tv_nsec; }
// the first unsigned number after `at` in fd's text from its start, or 0 with *ok cleared
static uint64_t load_num(int fd, char const *at, int skip, int *ok) {
 char b[256];
 if (fd < 0 || lseek(fd, 0, SEEK_SET) != 0) return *ok = 0, 0;
 long k = read(fd, b, sizeof b - 1);
 if (k <= 0) return *ok = 0, 0;
 b[k] = 0;
 char *s = strstr(b, at);
 if (!s) return *ok = 0, 0;
 s += strlen(at);
 uint64_t v = 0;
 for (int f = 0; ; f++) {                      // past `skip` numbers to the one wanted
  while (*s == ' ') s++;
  if (*s < '0' || *s > '9') return *ok = 0, 0;
  for (v = 0; *s >= '0' && *s <= '9'; s++) v = v * 10 + (uint64_t) (*s - '0');
  if (f == skip) return v; } }
// /proc/stat's first line: the idle and iowait jiffies, and all of them through steal
static int load_stat(int fd, uint64_t *idle, uint64_t *tot) {
 char b[256];
 if (fd < 0 || lseek(fd, 0, SEEK_SET) != 0) return 0;
 long k = read(fd, b, sizeof b - 1);
 if (k <= 4 || strncmp(b, "cpu ", 4)) return 0;
 b[k] = 0;
 char *s = b + 4;
 uint64_t v[8] = {0};
 for (int f = 0; f < 8; f++) {
  while (*s == ' ') s++;
  if (*s < '0' || *s > '9') return 0;
  while (*s >= '0' && *s <= '9') v[f] = v[f] * 10 + (uint64_t) (*s++ - '0'); }
 *idle = v[3] + v[4], *tot = 0;
 for (int f = 0; f < 8; f++) *tot += v[f];
 return 1; }
// ..and a BSD's kern.cp_time: user nice sys intr idle, in ticks. netbsd's mib is fixed,
// freebsd's found by name (sysctl.name2oid), and its words are longs
static int load_cptime(uint64_t *idle, uint64_t *tot) {
 uint64_t v[5] = {0};
 size_t n = sizeof v;
 if (__love_osv == 3) {
  int mib[2] = {1, 51};                         // CTL_KERN, KERN_CP_TIME
  if (sysctl(mib, 2, v, &n, 0, 0) || n != sizeof v) return 0; }
 else {
  int q[2] = {0, 3}, mib[8];
  long fv[5];
  size_t m = sizeof mib;
  char const nm[] = "kern.cp_time";
  if (sysctl(q, 2, mib, &m, nm, sizeof nm - 1)) return 0;
  n = sizeof fv;
  if (sysctl(mib, (unsigned) (m / sizeof *mib), fv, &n, 0, 0) || n != sizeof fv) return 0;
  for (int i = 0; i < 5; i++) v[i] = (uint64_t) fv[i]; }
 *idle = v[4], *tot = v[0] + v[1] + v[2] + v[3] + v[4];
 return 1; }
static uint64_t load_self(void) {
 struct rusage u;
 if (getrusage(RUSAGE_SELF, &u)) return 0;
 return (uint64_t) (u.ru_utime.tv_sec + u.ru_stime.tv_sec) * 1000000u + (uint64_t) (u.ru_utime.tv_usec + u.ru_stime.tv_usec); }

void load_open(struct load *l) {
 l->fd = open("/proc/stat", O_RDONLY | O_CLOEXEC);
 l->fp = open("/proc/pressure/cpu", O_RDONLY | O_CLOEXEC); }

// the spare over the window from `at` (0 never) to t; one cpu at the first read
uint64_t load_spare(struct load *l, int ncpu, uint64_t t, uint64_t at) {
 uint64_t idle, tot, self = load_self(), psi, spare = 1000;
 int ok = 1;
 if (!(__love_osv == 1 ? load_stat(l->fd, &idle, &tot) : __love_osv >= 2 && load_cptime(&idle, &tot))) return (uint64_t) ncpu * 1000;
 psi = load_num(l->fp, "total=", 0, &ok);   // the first line is "some": its total, us of stall
 if (l->tot0 && tot > l->tot0 && t > at) {
  uint64_t win = (t - at) / 1000;              // us
  spare = (idle - l->idle0) * 1000 * (uint64_t) ncpu / (tot - l->tot0) + (self - l->self0) * 1000 / (win ? win : 1);
  if (ok && l->fp >= 0 && l->psi0 && (psi - l->psi0) * 1000 > LoadPsi * win) spare = 1000; }
 l->idle0 = idle, l->tot0 = tot, l->self0 = self, l->psi0 = ok ? psi : 0;
 return spare; }

// the physical cores: the cpus online over the cpus sharing cpu0's core
int load_cores(int ncpu) {
 char b[128];
 int fd = open("/sys/devices/system/cpu/cpu0/topology/core_cpus_list", O_RDONLY | O_CLOEXEC);
 if (fd < 0) fd = open("/sys/devices/system/cpu/cpu0/topology/thread_siblings_list", O_RDONLY | O_CLOEXEC);
 if (fd < 0) return ncpu;
 long k = read(fd, b, sizeof b - 1);
 close(fd);
 if (k <= 0) return ncpu;
 b[k] = 0;
 int n = 0;
 for (char *s = b; *s >= '0' && *s <= '9'; ) {   // "0-1" or "0,8": count the cpus it names
  long a = strtol(s, &s, 10), z = a;
  if (*s == '-') z = strtol(s + 1, &s, 10);
  n += (int) (z - a + 1);
  if (*s != ',') break;
  s++; }
 return n > 0 && ncpu / n > 0 ? ncpu / n : ncpu; }
#endif
