// x64 C: CPU exceptions (mkvec.l's stubs, through exc_common), the COM1 console, the RTC
#include <stdint.h>
#include "asmops.h"
#include "k.h"
void k_halt(void);

// exc_common's frame from rsp up: the push15 registers, the stub's (vector, error), the iret frame
struct k_frame {
  uint64_t r15, r14, r13, r12, r11, r10, r9, r8,
           rdi, rsi, rdx, rcx, rbx, rax, rbp,
           vector, error, rip, cs, rflags, rsp, ss; };

// the panic path rides kputc/kputs/kputn, which need no love state

static char const *const exc_name[32] = {
  [0]  = "#DE", [1]  = "#DB", [2]  = "NMI", [3]  = "#BP", [4]  = "#OF",
  [5]  = "#BR", [6]  = "#UD", [7]  = "#NM", [8]  = "#DF", [10] = "#TS",
  [11] = "#NP", [12] = "#SS", [13] = "#GP", [14] = "#PF", [16] = "#MF",
  [17] = "#AC", [18] = "#MC", [19] = "#XM", [20] = "#VE", [21] = "#CP", };


// vectors 0..31; a __builtin_trap is #UD with rip at its ud2. the kernel's never resumed: it
// would only fault again. one from ring 3 goes to its process, which a write to a page a fork
// shares resumes
void k_proc_fault(struct k_frame *fr);   // x64/proc.c, whose struct k_xframe is this one
void k_exception(struct k_frame *fr) {
  if (fr->cs & 3) { k_proc_fault(fr); return; }
  k_cli();                             // no interrupts while reporting
  static int nested;
  if (nested) k_halt();                // faulted while reporting
  nested = 1;

  char const *name = fr->vector < 32 ? exc_name[fr->vector] : 0;
  kputs("\n*** CPU exception ");
  kputn(fr->vector, 10);
  kputs(" ("), kputs(name ? name : "?"), kputs(") rip=");
  kputn(fr->rip, 16);
  kputs(" err=");
  kputn(fr->error, 16);
  if (fr->vector == 14) {
    kputs(" cr2="), kputn(k_rd_cr2(), 16); }
  kputc('\n');
  fbdraw();

  k_halt();
}

// COM1, a 16550: a second console, the only one without a framebuffer, and the panic channel,
// touching nothing but I/O ports. input rides IRQ4 into kb_int's queue, bytes verbatim
#define COM1 0x3f8

// 115200 8N1 with the FIFO on, then ier
static void serial_line(uint8_t ier) {
  k_outb(COM1 + 1, 0x00);    // interrupts off while configuring
  k_outb(COM1 + 3, 0x80);    // DLAB: address the divisor latch
  k_outb(COM1 + 0, 0x01);    // divisor low  = 1  -> 115200 baud
  k_outb(COM1 + 1, 0x00);    // divisor high = 0
  k_outb(COM1 + 3, 0x03);    // 8 bits, no parity, 1 stop; DLAB off
  k_outb(COM1 + 2, 0xc7);    // FIFO: enable, clear, 14-byte threshold
  k_outb(COM1 + 4, 0x0b);    // DTR, RTS, OUT2 (OUT2 gates the IRQ line)
  k_outb(COM1 + 1, ier); }

// once from kmain, after archinit (the IDT is live): an interrupt when receive data arrives
void serial_init(void) { serial_line(0x01); }
// a firmware's guest: the same line, no interrupt, since the firmware owns them
void serial_guest(void) { serial_line(0x00); }

// the mc146818 RTC: no door answers a boot date, so (clock 0) is a date only through this.
// -> unix seconds, or 0 when the chip says nothing
static uint8_t cmos(uint8_t r) { return k_outb(0x70, r), k_inb(0x71); }
static uint32_t unbcd(uint32_t v) { return (v >> 4) * 10u + (v & 15); }

// days since 1970-01-01; the year starts in March, so the leap day lands at its end
static int64_t civil_days(int64_t y, uint32_t m, uint32_t d) {
  y -= m <= 2;
  int64_t era = (y >= 0 ? y : y - 399) / 400;
  uint32_t yoe = (uint32_t) (y - era * 400),                          // 0..399
           doy = (153 * (m + (m > 2 ? -3u : 9u)) + 2) / 5 + d - 1,    // 0..365
           doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;               // 0..146096
  return era * 146097 + (int64_t) doe - 719468; }

uint64_t k_rtc(void) {
  // wait an update out, or a read across the tick tears; bounded, as an absent chip reads 0xff
  for (int i = 0; i < 100000 && cmos(0x0a) & 0x80; i++) {}
  uint32_t st = cmos(0x0b), s = cmos(0), mi = cmos(2), h = cmos(4),
           d = cmos(7), mo = cmos(8), y = cmos(9),
           pm = !(st & 2) && (h & 0x80);        // 12-hour mode flags the afternoon
  h &= 0x7f;
  if (!(st & 4)) s = unbcd(s), mi = unbcd(mi), h = unbcd(h), d = unbcd(d),
                 mo = unbcd(mo), y = unbcd(y);  // BCD unless bit 2 says binary
  if (!(st & 2)) h = pm ? h % 12 + 12 : h % 12;
  // no chip, or one nobody set: nothing rather than a plausible wrong date
  if (!mo || mo > 12 || !d || d > 31 || h > 23 || mi > 59 || s > 60) return 0;
  return (uint64_t) (civil_days(2000 + (int64_t) y, mo, d) * 86400
                     + h * 3600 + mi * 60 + s); }

// a port that once never came ready is left alone: each byte would wait the bound out
static bool serial_dead;
void serial_putc(int c) {
  if (serial_dead) return;
  if (c == '\n') serial_putc('\r');
  // bounded, so an absent or wedged port cannot hang output
  int i = 0;
  while (i < 100000 && !(k_inb(COM1 + 5) & 0x20)) i++;
  if (i == 100000) { serial_dead = true; return; }
  k_outb(COM1, (uint8_t) c); }

// IRQ4, from uart_isr: one interrupt can cover several bytes, so drain the FIFO
void k_uart(void) {
  while (k_inb(COM1 + 5) & 0x01)        // LSR bit 0: receive data ready
    kq(k_inb(COM1)); }

// the 8042: every byte it holds, the keyboard's to kb_int and a mouse's dropped. IRQ1 is an edge,
// so a byte left unread is the last one ever heard. bounded, as an absent chip reads 0xff
void kb_int(uint8_t);
void k_kbd(void) {
  for (int i = 0; i < 32; i++) {
    uint8_t const st = k_inb(0x64);
    if (st == 0xff || !(st & 1)) return;
    uint8_t const b = k_inb(0x60);
    if (!(st & 0x20)) kb_int(b); } }

// the reader's poll takes what came with no edge: a byte from before the PIC was ours
void k_kb_board(int room) {
  uint64_t fl;
  asm volatile ("pushfq; popq %0; cli" : "=r"(fl));
  k_kbd();
  if (fl & 0x200) asm volatile ("sti"); }

// the mouse's half off, no driver reads it; what the firmware left unread goes
void k_kbd_init(void) {
  if (k_inb(0x64) == 0xff) return;
  for (int i = 0; i < 100000 && k_inb(0x64) & 2; i++) {}
  k_outb(0x64, 0xa7);
  for (int i = 0; i < 32 && k_inb(0x64) & 1; i++) k_inb(0x60); }

// a guest of the firmware runs no timer of its own: the ticks follow the tsc
void k_tick_sync(void) {
  if (kboot.efi_st && kboot.tsc_khz)
    kticks = (k_rdtsc() - kboot.tsc0) / (kboot.tsc_khz * 10); }   // k_tick_ms

// (fault n): raise exception vector n; k_exception reports and halts
void k_fault_trigger(intptr_t n) {
  switch (n) {
    case 0:   // #DE: integer divide by zero
      k_divzero();
      break;
    case 3:   // #BP: breakpoint
      k_int3();
      break;
    case 13:  // #GP: write through a non-canonical address
      *(volatile int*) 0xdeadbeefdeadbeefULL = 0;
      break;
    case 14:  // #PF: write to a canonical but unmapped address
      *(volatile int*) 0x600000000000ULL = 0;
      break;
    default:  // #UD: invalid opcode
      k_ud2();
      break; } }

// the clock the firmware left: an intel cpu it parks low runs the menu and the shell at a crawl,
// so the top ratio is asked, by hwp's request where the firmware turned hwp on, else eist's
// perf_ctl. a hypervisor's cpu, or one with neither, is left as found
static uint32_t k_cpu_was, k_cpu_ask, k_cpu_nom;    // ratios: found, asked (0 untouched), nominal
static void k_cpuid4(uint32_t l, uint32_t r[4]) {
  asm volatile ("cpuid" : "=a"(r[0]), "=b"(r[1]), "=c"(r[2]), "=d"(r[3]) : "0"(l), "2"(0)); }
void k_cpu_fast(void) {
  uint32_t r[4], six[4];
  k_cpuid4(0, r);
  if (r[0] < 6 || r[1] != 0x756e6547 || r[3] != 0x49656e69 || r[2] != 0x6c65746e) return;   // GenuineIntel
  k_cpuid4(1, r);
  if ((r[0] >> 8 & 15) != 6 || r[2] >> 31 || !(r[2] >> 7 & 1)) return;   // family 6, no hypervisor, eist
  k_cpuid4(6, six);
  if (!(six[2] & 1)) return;                          // aperf/mperf, for the report
  k_cpu_nom = k_rdmsr(0xce) >> 8 & 0xff;              // platform_info: the nominal ratio
  k_cpu_was = k_rdmsr(0x198) >> 8 & 0xff;             // perf_status
  if (six[0] >> 7 & 1 && k_rdmsr(0x770) & 1) {        // hwp on: min = max = its highest, epp 0
    uint32_t hi = k_rdmsr(0x771) & 0xff;
    if (hi) k_wrmsr(0x774, hi | hi << 8), k_cpu_ask = hi;
    return; }
  uint64_t misc = k_rdmsr(0x1a0);
  if (!(misc >> 16 & 1)) {                            // eist off: on, unless the firmware locked it
    if (misc >> 20 & 1) return;
    k_wrmsr(0x1a0, misc |= 1ull << 16); }
  uint32_t top = k_cpu_nom;
  if (!(misc >> 38 & 1)) {                            // turbo allowed: the one-core limit
    uint32_t t = k_rdmsr(0x1ad) & 0xff;
    if (t > top) top = t; }
  if (top) k_wrmsr(0x199, (k_rdmsr(0x199) & ~0xffffull) | top << 8), k_cpu_ask = top; }

// (cpu-clock ()): the clock as it runs, measured over 20 ms of spin -> (mhz found asked nominal) | ()
long k_cpu_state(uint32_t out[4]) {
  if (!k_cpu_nom) return -1;
  uint64_t const t = k_rdtsc(), a = k_rdmsr(0xe8), m = k_rdmsr(0xe7);
  uint64_t const span = kboot.tsc_khz ? kboot.tsc_khz * 20 : (uint64_t) k_cpu_nom * 2000000;
  while (k_rdtsc() - t < span) asm volatile ("pause");
  uint64_t const da = k_rdmsr(0xe8) - a, dm = k_rdmsr(0xe7) - m;
  out[0] = dm ? (uint32_t) (da * 100 * k_cpu_nom / dm) : 0;   // mperf runs at the nominal ratio, 100 MHz a step
  out[1] = k_cpu_was, out[2] = k_cpu_ask, out[3] = k_cpu_nom;
  return 0; }
