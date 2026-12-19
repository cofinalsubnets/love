// upage.h -- a process's pages: each counted by the entries pointing at it, so a fork shares
// them till written and the last to let go frees it; an anonymous page is filled at its first
// touch. the same on each arch whose proc.c includes it; the includer gives k_pa, k_va,
// k_usync, k_utlb, k_ucow, k_ushared and an entry's bits (k_epa k_ewith k_euser k_ewr ..)
#pragma once
#include <stdint.h>
#include <stdbool.h>

// an entry left to its first touch: not present, k_ucow set, its prot kept in the rest
#define k_elazy(e) (((e) & ~1ull) | k_ucow)
#define k_islazy(e) (!((e) & 1) && (e) & k_ucow)

// pages come in runs of k_urun off the kernel's heap, aligned to the run, each run going back
// with its last page. k_fn: how many entries hold each frame of ram; k_fr: each run's free
// pages and its place on the list of runs with room, k_fpart its head
#define k_urun 32
struct k_ufrun { uint32_t free; int32_t prev, next; };
static uint16_t *k_fn;
static struct k_ufrun *k_fr;
static uint64_t k_flo;
static int32_t k_fpart = -1;

// the tables, sized over ram once -> whether they stand
static bool k_finit(void) {
  if (k_fn) return true;
  uintptr_t lo, hi;
  k_ram_span(&lo, &hi);
  uint64_t const r = 4096ull * k_urun;
  lo &= ~(r - 1);
  if (hi <= lo) return false;
  uint64_t nr = (hi - lo + r - 1) / r, np = nr * k_urun;
  if (!(k_fr = kmallocw((uintptr_t) ((nr * sizeof *k_fr + 7) / 8)))) return false;
  if (!(k_fn = kmallocw((uintptr_t) ((np * sizeof *k_fn + 7) / 8)))) return kfree(k_fr), k_fr = NULL, false;
  memset(k_fn, 0, (size_t) (np * sizeof *k_fn));
  k_flo = lo;
  return true; }

static uint64_t k_fof(uint64_t pa) { return (pa - k_flo) >> 12; }

// how many entries hold e's page, a present one not lent
static uint16_t k_fheld(uint64_t e) { return k_fn[k_fof(k_epa(e))]; }

static void k_frunoff(int32_t i) {
  struct k_ufrun *u = &k_fr[i];
  if (u->prev >= 0) k_fr[u->prev].next = u->next; else k_fpart = u->next;
  if (u->next >= 0) k_fr[u->next].prev = u->prev; }

static void k_fruntop(int32_t i) {
  k_fr[i].prev = -1, k_fr[i].next = k_fpart;
  if (k_fpart >= 0) k_fr[k_fpart].prev = i;
  k_fpart = i; }

// a page for a process, held once -> its kernel address, zeroed with z; NULL out of room
static uint8_t *k_fget(bool z) {
  if (k_fpart < 0) {
    uint64_t const r = 4096ull * k_urun;
    void *b = k_finit() ? kmallocwa((uintptr_t) (r / 8), (uintptr_t) r) : NULL;
    if (!b) return NULL;
    int32_t i = (int32_t) ((k_pa(b) - k_flo) / r);
    k_fr[i].free = (uint32_t) ((1ull << k_urun) - 1);
    k_upfree += k_urun;
    k_fruntop(i); }
  int32_t i = k_fpart;
  struct k_ufrun *u = &k_fr[i];
  int b = 0;
  while (!(u->free >> b & 1)) b++;
  if (!(u->free &= ~(1u << b))) k_frunoff(i);
  k_upfree--;
  uint64_t pa = k_flo + ((uint64_t) i * k_urun + (uint64_t) b) * 4096;
  k_fn[k_fof(pa)] = 1;
  uint8_t *p = (uint8_t*) k_va(pa);
  if (z) memset(p, 0, 4096);
  return p; }

// an entry lets go of the page at pa: the last frees it, and its run with the run's last
static void k_fput(uint64_t pa) {
  uint64_t f = k_fof(pa);
  if (--k_fn[f]) return;
  int32_t i = (int32_t) (f / k_urun);
  struct k_ufrun *u = &k_fr[i];
  bool had = u->free;
  u->free |= 1u << (f % k_urun);
  k_upfree++;
  if (u->free != (uint32_t) ((1ull << k_urun) - 1)) { if (!had) k_fruntop(i); return; }
  k_frunoff(i);
  k_upfree -= k_urun;
  kfree(k_va(k_flo + (uint64_t) i * k_urun * 4096)); }

// entry e lets go of its page, if it holds one of the processes'
static void k_ulet(uint64_t e) { if (e & 1 && !(e & k_ushared)) k_fput(k_epa(e)); }

// the pages under table t at level sh let go, the root's lower half alone
static void k_uletall(uint64_t const *t, int sh) {
  for (int i = 0; i < (sh == k_ulvl0 ? 256 : 512); i++)
    if (sh == 12) k_ulet(t[i]);
    else if (t[i] & 1) k_uletall(k_va(k_epa(t[i])), sh - 9); }

// c's entry e, left to its first touch, filled with a zeroed page -> 0, or -ENOMEM
static long k_ufill(uint64_t *e) {
  uint8_t *p = k_fget(true);
  if (!p) return -ENOMEM;
  if (k_ex(*e)) k_usync(p, 4096);
  *e = k_ewith((*e | 1) & ~k_ucow, k_pa(p));
  k_utlb();
  return 0; }
