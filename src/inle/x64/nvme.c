// nvme -- an NVMe drive, polled, one command in flight: the admin pair, one I/O pair, namespace 1.
// the firmware's driver may have left the controller running on queues in memory now ours, so
// it is reset before anything else. DMA addresses are physical (va - khhdm), true only of heap
// memory: queues, the identify page and the PRP list are carved from the caller's block
#include "k.h"
#include "asmops.h"
#include "mmio.h"
#include "bput.h"
#include <stdint.h>

static void bputs(char const *s) { bput_s(serial_putc, s); }
static void bputn(uintptr_t v) { bput_n(serial_putc, v, 10); }

// per command: 64K, so the PRP list is one page's 17 entries at most
#define k_nvme_chunk 128
#define k_nvme_qn 8                            // entries in each queue
// bound on any wait, in tsc cycles: 30 s at 5 GHz, longer on a slower clock. a busy host's
// drive may lag for seconds; only a dead one refuses
#define k_nvme_wait ((uint64_t) 150000000000)

static struct {
  uint64_t sectors;                            // in 512-byte units; 0 = no drive
  uint32_t lbs;                                // the namespace's block, in 512-byte units
  volatile uint8_t *r;                         // the registers, through the direct map
  uint32_t dstrd;                              // doorbell stride, in bytes
  volatile uint8_t *asq, *acq, *iosq, *iocq, *idp, *prp;
  uint16_t at, ah, it, ih, cid;                // tails, heads, the command id
  uint8_t aph, iph;                            // the phase a fresh completion carries
} knv;

// one command into queue q (0 admin, 1 i/o), its completion awaited -> 0 ok, -1 failed or dead
static int nv_go(int q, uint8_t op, uint32_t nsid, uint64_t prp1, uint64_t prp2,
                 uint32_t c10, uint32_t c11, uint32_t c12) {
  volatile uint8_t *sq = q ? knv.iosq : knv.asq, *cq = q ? knv.iocq : knv.acq;
  uint16_t *t = q ? &knv.it : &knv.at, *h = q ? &knv.ih : &knv.ah;
  uint8_t *ph = q ? &knv.iph : &knv.aph;
  volatile uint8_t *e = sq + 64 * *t;
  for (int i = 0; i < 64; i += 4) w32(e + i, 0);
  uint16_t cid = ++knv.cid;
  w32(e + 0, op | (uint32_t) cid << 16);
  w32(e + 4, nsid);
  w64(e + 24, prp1); w64(e + 32, prp2);
  w32(e + 40, c10); w32(e + 44, c11); w32(e + 48, c12);
  *t = (uint16_t) ((*t + 1) % k_nvme_qn);
  w32(knv.r + 0x1000 + (2 * q) * knv.dstrd, *t);          // the submission tail's doorbell
  volatile uint8_t *c = cq + 16 * *h;
  uint64_t const t0 = k_rdtsc();
  while ((r32(c + 12) >> 16 & 1) != *ph)
    if (k_rdtsc() - t0 > k_nvme_wait) return knv.sectors = 0, bputs("disk: nvme stopped answering, dropped\r\n"), -1;
  uint32_t st = r32(c + 12) >> 17;
  *h = (uint16_t) ((*h + 1) % k_nvme_qn);
  if (!*h) *ph ^= 1;
  w32(knv.r + 0x1000 + (2 * q + 1) * knv.dstrd, *h);      // the completion head's doorbell
  return (st & 0x7ff) ? -1 : 0; }

// CSTS.RDY to r, bounded
static int nv_rdy(uint32_t r) {
  for (uint64_t const t0 = k_rdtsc(); k_rdtsc() - t0 <= k_nvme_wait;) {
    uint32_t s = r32(knv.r + 0x1c);
    if (s & 2) return 0;                                   // CFS: the controller is fatal
    if ((s & 1) == r) return 1; }
  return 0; }

// a memory BAR's address, 0 when empty or io
static uint64_t nv_bar(uint32_t bdf) {
  uint32_t lo = pci_r32(bdf, 0x10);
  if (lo & 1) return 0;
  uint64_t a = lo & ~(uint64_t) 0xf;
  if ((lo & 6) == 4) a |= (uint64_t) pci_r32(bdf, 0x14) << 32;
  return a; }

// dma: 24K, page-aligned: admin sq and cq, i/o sq and cq, the identify page, the PRP list
static int nv_up(uint32_t bdf, uint8_t *dma) {
  uint64_t bar = nv_bar(bdf);
  if (!bar) return 0;
  if (bar >> 32) return bputs("disk: nvme BAR above 4G, skipped\r\n"), 0;   // the direct map ends at 4G
  pci_w32(bdf, 4, pci_r32(bdf, 4) | 6 | 1 << 10);         // memory, bus master, INTx off
  knv.r = (volatile uint8_t*) (khhdm + bar);
  uint64_t cap = r32(knv.r) | (uint64_t) r32(knv.r + 4) << 32;
  if (cap >> 48 & 0xf) return bputs("disk: nvme wants pages over 4K, skipped\r\n"), 0;
  if (!(cap >> 37 & 1) || (cap & 0xffff) < k_nvme_qn - 1) return 0;   // no NVM set, or short queues
  knv.dstrd = 4u << (cap >> 32 & 0xf);
  w32(knv.r + 0x14, r32(knv.r + 0x14) & ~1u);              // CC.EN off: the controller resets
  if (!nv_rdy(0)) return bputs("disk: nvme did not reset\r\n"), 0;
  for (int i = 0; i < 6 * 4096; i++) dma[i] = 0;
  knv.asq = dma, knv.acq = dma + 4096, knv.iosq = dma + 8192, knv.iocq = dma + 12288;
  knv.idp = dma + 16384, knv.prp = dma + 20480;
  knv.at = knv.ah = knv.it = knv.ih = 0, knv.aph = knv.iph = 1;
  w32(knv.r + 0x24, (k_nvme_qn - 1) << 16 | (k_nvme_qn - 1));   // AQA
  w64(knv.r + 0x28, vtop(knv.asq));
  w64(knv.r + 0x30, vtop(knv.acq));
  // CC: 64-byte submissions, 16-byte completions, 4K pages, the NVM set, round robin; on
  w32(knv.r + 0x14, 4u << 20 | 6u << 16 | 1);
  if (!nv_rdy(1)) return bputs("disk: nvme did not come up\r\n"), 0;
  // identify namespace 1: its size and its block's size
  if (nv_go(0, 0x06, 1, vtop(knv.idp), 0, 0, 0, 0)) return 0;
  uint64_t nsze = r32(knv.idp) | (uint64_t) r32(knv.idp + 4) << 32;
  uint32_t lbads = r32(knv.idp + 128 + 4 * (knv.idp[26] & 0xf)) >> 16 & 0xff;
  if (lbads < 9 || lbads > 16) return 0;
  // the i/o pair: completions first, physically contiguous, interrupts off
  if (nv_go(0, 0x05, 0, vtop(knv.iocq), 0, (k_nvme_qn - 1) << 16 | 1, 1, 0)
      || nv_go(0, 0x01, 0, vtop(knv.iosq), 0, (k_nvme_qn - 1) << 16 | 1, 1u << 16 | 1, 0)) return 0;
  knv.lbs = 1u << (lbads - 9);
  knv.sectors = nsze * knv.lbs;
  return 1; }

// the first NVMe function on any bus, brought up
void k_nvme_init(void *dma) {
  if (!dma) return;
  for (uint32_t bus = 0; bus < 256; bus++)
    for (uint32_t dev = 0; dev < 32; dev++) {
      uint32_t fns = pci_r32(bus << 8 | dev << 3, 0) == 0xffffffffu ? 0
                   : pci_r8(bus << 8 | dev << 3, 14) & 0x80 ? 8 : 1;
      for (uint32_t fn = 0; fn < fns; fn++) {
        uint32_t bdf = bus << 8 | dev << 3 | fn;
        if (pci_r32(bdf, 0) == 0xffffffffu || pci_r32(bdf, 8) >> 8 != 0x010802) continue;
        if (nv_up(bdf, dma)) {
          bputs("disk: nvme, "), bputn(knv.sectors), bputs(" sectors\r\n");
          return; } } } }

uint64_t k_nvme_sectors(void) { return knv.sectors; }

// wr 0 read, 1 write; buf is heap memory. a namespace of blocks over 512 bytes takes whole
// blocks only. -> 0 ok, -1 refused
int k_nvme_rw(uint64_t lba, uint32_t n, void *buf, int wr) {
  if (!knv.sectors || lba + n < lba || lba + n > knv.sectors || lba % knv.lbs || n % knv.lbs) return -1;
  uintptr_t pa = vtop(buf);
  while (n) {
    uint32_t c = n > k_nvme_chunk ? k_nvme_chunk : n, bytes = c * 512;
    // PRP1 the first page, maybe mid-page; then the second page, or a list of the rest
    uintptr_t first = 4096 - (pa & 4095), p2 = 0;
    if (bytes > first) {
      uintptr_t rest = bytes - first, next = pa + first;
      if (rest <= 4096) p2 = next;
      else {
        for (uint32_t i = 0; i * 4096 < rest; i++) w64(knv.prp + 8 * i, next + (uintptr_t) i * 4096);
        p2 = vtop(knv.prp); } }
    uint64_t b = lba / knv.lbs;
    if (nv_go(1, wr ? 0x01 : 0x02, 1, pa, p2, (uint32_t) b, (uint32_t) (b >> 32), c / knv.lbs - 1))
      return -1;
    lba += c, pa += bytes, n -= c; }
  return wr && nv_go(1, 0x00, 1, 0, 0, 0, 0, 0) ? -1 : 0; }
