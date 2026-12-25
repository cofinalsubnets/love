// an swd probe on any rp2040 board (the xiao rp2040's d8 d9 d10, a pico's gp2 gp4 gp3), mooncc
// -t t16, or an rp2350's (-D RP2350, t32sp), no sdk: src/apps/swd.l's transfer-level wire, over usb.c's cdc-acm. the core
// clocks the bits on sio; the host batches commands and reads each answer at a length it
// can predict. every multi-byte field is little-endian
//   'T' rq [w32]   a transfer, w32 when rq's RnW bit is clear: answers ack, then on a read
//                  with ack 1 the w32 read and its parity bit as a byte. after an ack not 1
//                  the batch's later transfers are not clocked and answer ack 0, until 'E'
//   'N' rq w32     a write whose ack no target drives (dpv2's targetsel): answers nothing
//   'B' n16 bytes  n raw bits out, lsb first: line resets, the jtag switch, dormant wakes
//   'R' b          1 holds nrst low, 0 lets it go
//   'Q' b          the same for aux (a pico's gp5), a second open-drain line such as a boot
//                  button: no pull of its own, so a released aux is the target's
//   'C' hz32       the clock: answers the rate it set
//   'Z'            every line let go, aux too, the target's alone again
//   'E'            the batch's end: answers 'e'
//   'I'            answers "lovswd1\n"
//   'P'            the wiring: four bytes of the three lines' levels (bit 0 swclk, 1 nrst, 2 swdio),
//                  all pulled up, all pulled down, then swclk and then swdio driven low with
//                  the others pulled up. nrst is never driven; every line is let go after
//   'L' n32 bytes sum32  an image for sram's base, below the probe's own ram: answers 'g' and
//                  runs it, entered through its reset word, or 'x' (too long, summed wrong, half
//                  a second's silence inside it, no sram entry, or no room under this probe).
//                  the rp2040's only
//   'U'            the rom's usb boot, its drive and picoboot: answers nothing
// beside it a second usb port is a serial adapter: uart0 on gp0 tx and gp1 rx (the xiao's d6
// d7) at the line coding the host sets on that port, its bytes both ways between commands. and
// the same pins are a cmsis-dap's (dap.h), its v1 a hid interface and its v2 a bulk one, a command
// of theirs run between two of these
#include <stdint.h>
#ifdef RP2350
#include "../rp2350/rp2350.h"
enum { sys_hz = 150000000 };
#else
#include "rp2040.h"
enum { sys_hz = 125000000 };
#endif

enum { swclk = 2, nrst = 3, swdio = 4, aux = 5 };

void usb_init(void);
void usb_poll(void);
int usb_rx_ready(void);
int usb_getc(void);
void usb_putc(int c);
void usb_flush(void);
uint32_t usb_uart_codings(void);
void usb_uart_coding(uint8_t lc[7]);
int usb_uart_ready(void);
int usb_uart_getc(void);
void usb_uart_putc(int c);
void usb_uart_push(void);
void usb_off(void);
uint32_t usb_dap_take(uint32_t k, uint8_t *b);
void usb_dap_put(uint32_t k, uint8_t const *b, uint32_t n);
int usb_dap_abort(void);
void usb_dap_go(void);
char const *usb_serial(void);
#ifdef RP2350
void serial_putc(int c) { usb_putc(c); }   // rp2350.c's fault report, out the usb port
#endif

// bit and loop are a bit's cycles without delay and 64 of its delay turns', as gauge finds them
struct probe { uint32_t half, on, stop, codings, turn, data, bit, loop; };

static void spin(uint32_t n) { for (; n; n--) __asm__ volatile ("nop"); }

#define PIN(p) (1u << (p))
static void clk(int hi) { REG(hi ? SIO_GPIO_OUT_SET : SIO_GPIO_OUT_CLR) = PIN(swclk); }
static void dio(int hi) { REG(hi ? SIO_GPIO_OUT_SET : SIO_GPIO_OUT_CLR) = PIN(swdio); }
static uint32_t dio_in(void) { return (REG(SIO_GPIO_IN) >> swdio) & 1u; }
static uint32_t now_us(void) { return REG(TIMER_TIMELR); }
static void dio_out(int on) { REG(on ? SIO_GPIO_OE_SET : SIO_GPIO_OE_CLR) = PIN(swdio); }

// swclk and swdio taken on the first bit after a 'Z', swdio parked high
static void take(struct probe *p) {
  if (p->on) return;
  REG(SIO_GPIO_OUT_SET) = PIN(swclk) | PIN(swdio);
  REG(SIO_GPIO_OE_SET) = PIN(swclk) | PIN(swdio);
  p->on = 1; }

static void release(struct probe *p) {
  REG(SIO_GPIO_OE_CLR) = PIN(swclk) | PIN(swdio) | PIN(nrst) | PIN(aux);
  p->on = 0; }

static uint32_t levels(void) {
  spin(8000);
  uint32_t const v = REG(SIO_GPIO_IN);
  return (v >> swclk & 1u) | (v >> nrst & 1u) << 1 | (v >> swdio & 1u) << 2; }

static void pulls(uint32_t up) {
  unsigned const pins[3] = { swclk, nrst, swdio };
  for (unsigned i = 0; i < 3; i++) {
    REG(PADS_BANK0_GPIO(pins[i]) + REG_CLR) = up ? PADS_PDE : PADS_PUE;
    REG(PADS_BANK0_GPIO(pins[i]) + REG_SET) = up ? PADS_PUE : PADS_PDE; } }

static void wiring(struct probe *p) {
  release(p);
  usb_putc((int) levels());
  pulls(0), usb_putc((int) levels()), pulls(1);
  REG(SIO_GPIO_OUT_CLR) = PIN(swclk) | PIN(swdio);
  REG(SIO_GPIO_OE_SET) = PIN(swclk), usb_putc((int) levels()), REG(SIO_GPIO_OE_CLR) = PIN(swclk);
  REG(SIO_GPIO_OE_SET) = PIN(swdio), usb_putc((int) levels()), REG(SIO_GPIO_OE_CLR) = PIN(swdio); }

#include "wire.h"

// 256 bits timed with the lines let go, without delay and with 64 turns each half: the cost is
// the compiler's and the memory's the code runs from, so it is not written down here
static void gauge(struct probe *p) {
  uint32_t us[2];
  for (uint32_t k = 0; k < 2; k++) {
    p->half = 64 * k;
    uint32_t const t = now_us();
    for (uint32_t i = 0; i < 256; i++) wbit(p, i);
    us[k] = now_us() - t; }
  p->bit = us[0] * (sys_hz / 1000000u) / 256u;
  p->loop = (us[1] - us[0]) * (sys_hz / 1000000u) / 256u / 2u; }

// the half period in delay turns for a rate, never past it, and the rate those turns make
static uint32_t rate(struct probe *p, uint32_t hz) {
  uint32_t const want = hz ? (sys_hz + hz - 1u) / hz : 0xFFFFFFu;
  p->half = want > p->bit ? ((want > 0xFFFFFFu ? 0xFFFFFFu : want) - p->bit) * 32u / p->loop : 0;
  if (p->half && p->bit + p->half * p->loop / 32u < want) p->half++;
  return sys_hz / (p->bit + p->half * p->loop / 32u); }

// uart0 on gp0 and gp1, rx pulled up so an open line idles; clk_peri on clk_sys, so the
// divisor reaches past the crystal's 750 kbaud
static void uart_init(void) {
  for (unsigned i = 0; i < 2; i++) {
    REG(IO_BANK0_GPIO_CTRL(i)) = IO_FUNC_UART;
    REG(PADS_BANK0_GPIO(i) + REG_CLR) = PADS_OD | PADS_PDE;
    REG(PADS_BANK0_GPIO(i) + REG_SET) = PADS_IE | PADS_PUE;
#ifdef PADS_ISO
    REG(PADS_BANK0_GPIO(i) + REG_CLR) = PADS_ISO;
#endif
  }
  REG(CLK_PERI_CTRL) = 0;
  spin(256);
  REG(CLK_PERI_CTRL) = CLK_PERI_ENABLE; }   // auxsrc 0, clk_sys

// a cdc line coding on the uart: baud, stop bits (1.5 taken as 2), parity (mark and space by
// the stick bit), data bits. the fifos empty across it
static void uart_coding(uint8_t const lc[7]) {
  uint32_t const baud = lc[0] | lc[1] << 8 | lc[2] << 16 | (uint32_t) lc[3] << 24, par = lc[5];
  if (!baud) return;
  uint32_t const div = 8u * sys_hz / baud, bits = lc[6] < 5 || lc[6] > 8 ? 8u : lc[6];
  uint32_t ib = div >> 7, fb = ((div & 0x7Fu) + 1u) >> 1;
  if (!ib) ib = 1, fb = 0;
  if (ib > 0xFFFFu) ib = 0xFFFFu, fb = 0;
  uint32_t h = (bits - 5u) << 5 | UART_LCR_H_FEN | (lc[4] ? UART_LCR_H_STP2 : 0);
  if (par) h |= UART_LCR_H_PEN | (par == 2 || par == 4 ? UART_LCR_H_EPS : 0) | (par >= 3 ? UART_LCR_H_SPS : 0);
  // from the block's reset: a uart turned off with bytes still to send stays busy for good
  REG(RESETS_RESET + REG_SET) = RST_UART0;
  REG(RESETS_RESET + REG_CLR) = RST_UART0;
  while (!(REG(RESETS_RESET_DONE) & RST_UART0)) {}
  REG(UART_IBRD) = ib, REG(UART_FBRD) = fb, REG(UART_LCR_H) = h;   // lcr_h's write latches the divisor
  REG(UART_CR) = UART_CR_UARTEN | UART_CR_TXE | UART_CR_RXE; }

// the serial port's turn: a new coding, the uart's bytes up, the host's down as the fifo takes them
static void bridge(struct probe *p) {
  uint32_t const k = usb_uart_codings();
  if (k != p->codings) {
    uint8_t lc[7];
    usb_uart_coding(lc), uart_coding(lc), p->codings = k; }
  for (uint32_t n = 0; n < 32 && !(REG(UART_FR) & UART_FR_RXFE); n++) usb_uart_putc((int) (REG(UART_DR) & 0xFFu));
  while (usb_uart_ready() && !(REG(UART_FR) & UART_FR_TXFF)) REG(UART_DR) = (uint32_t) usb_uart_getc();
  usb_uart_push(); }

// cmsis-dap on the same pins
static void nrst_low(int on) { REG(on ? SIO_GPIO_OE_SET : SIO_GPIO_OE_CLR) = PIN(nrst); }
static uint32_t nrst_in(void) { return (REG(SIO_GPIO_IN) >> nrst) & 1u; }
static uint32_t clk_in(void) { return (REG(SIO_GPIO_IN) >> swclk) & 1u; }
static void idle(struct probe *p) { usb_poll(), bridge(p); }
#include "dap.h"

// a command waiting on either interface, run once its last reply has gone
static void dap_turn(struct probe *p, struct dap *d) {
  uint8_t in[64], out[64];
  for (uint32_t k = 0; k < 2; k++) {
    uint32_t const n = usb_dap_take(k, in), m = n ? dap_run(p, d, in, n, out) : 0;
    if (m) usb_dap_put(k, out, m); } }

// the answers go out when the host has nothing more waiting; the uart has its turn at every byte
static int get(struct probe *p) {
  bridge(p);
  if (!usb_rx_ready()) usb_flush();
  while (!usb_rx_ready()) usb_poll(), bridge(p);
  return usb_getc(); }

// a command's first byte; the daps have their turn while none comes
static int next(struct probe *p, struct dap *d) {
  bridge(p);
  if (!usb_rx_ready()) usb_flush();
  while (!usb_rx_ready()) idle(p), dap_turn(p, d);
  return usb_getc(); }

static uint32_t get32(struct probe *p) {
  uint32_t v = 0;
  for (uint32_t i = 0; i < 4; i++) v |= (uint32_t) get(p) << 8 * i;
  return v; }

static void put32(uint32_t v) { for (uint32_t i = 0; i < 4; i++) usb_putc((int) (v >> 8 * i & 0xFFu)); }

static void puts_(char const *s) { for (; *s; s++) usb_putc(*s); }

#ifndef RP2350
extern uint8_t __data_start__[];
extern void *const vectors[];
enum { sram = 0x20000000u, sram_top = 0x20042000u };

// a byte, or -1 after half a second's silence
static int tget(struct probe *p) {
  uint32_t const t = clock_ms();
  bridge(p);
  while (!usb_rx_ready()) {
    if (clock_ms() - t > 500u) return -1;
    usb_poll(), bridge(p); }
  return usb_getc(); }

static uint32_t tget32(struct probe *p, int *quiet) {
  uint32_t v = 0;
  for (uint32_t i = 0; i < 4; i++) { int const c = *quiet ? -1 : tget(p); if (c < 0) *quiet = 1; v |= (uint32_t) (c & 0xFF) << 8 * i; }
  return v; }

// the room is sram's base up to this probe's own ram, or its code when that is in sram too. the
// probe takes no interrupts, so the image needs only the usb let go: its crt0 moves the vectors
static void load(struct probe *p) {
  uint8_t *const at = (uint8_t *) sram;
  uintptr_t const code = (uintptr_t) vectors, data = (uintptr_t) __data_start__;
  uint32_t const room = (uint32_t) ((code >> 28 == 2u && code < data ? code : data) - sram);
  int quiet = 0;
  uint32_t const n = tget32(p, &quiet);
  uint32_t sum = 0;
  for (uint32_t i = 0; i < n && !quiet; i++) {
    int const c = tget(p);
    if (c < 0) { quiet = 1; break; }
    if (i < room) at[i] = (uint8_t) c;
    sum += (uint32_t) c; }
  uint32_t const want = tget32(p, &quiet);
  uint32_t const *const v = (uint32_t const *) at;
  if (quiet || n > room || n < 8u || want != sum || v[0] <= sram || v[0] > sram_top || !(v[1] & 1u)
      || v[1] <= sram || v[1] >= sram + n) { usb_putc('x'); return; }
  usb_putc('g');
  usb_flush();
  for (uint32_t t = clock_ms(); clock_ms() - t < 20u; ) usb_poll();   // the 'g' out
  usb_off();
  for (uint32_t t = clock_ms(); clock_ms() - t < 20u; ) {}            // the host sees it go
  ((void (*)(void)) (uintptr_t) v[1])(); }
#endif

int main(void) {
  struct probe p = { 0, 0, 0, 0, 1, 0, 0, 0 };
  struct dap d = { 1, 0, 0, 100, 0, 0 };
  unsigned const pins[3] = { swclk, nrst, swdio };
  // the blocks it uses from their reset, whatever the rom left them in
  uint32_t const blk = RST_IO_BANK0 | RST_PADS_BANK0 | RST_TIMER | RST_UART0;
  REG(RESETS_RESET + REG_SET) = blk;
  REG(RESETS_RESET + REG_CLR) = blk;
  while ((REG(RESETS_RESET_DONE) & blk) != blk) {}
  for (unsigned i = 0; i < 3; i++) gpio_init(pins[i]);
  pulls(1);
  gpio_init(aux);
  REG(PADS_BANK0_GPIO(aux) + REG_CLR) = PADS_PUE | PADS_PDE;
  REG(SIO_GPIO_OUT_CLR) = PIN(nrst) | PIN(aux);
  gauge(&p), rate(&p, 1000000u);
  uart_init();
  { uint8_t lc[7]; usb_uart_coding(lc), uart_coding(lc); }
  usb_init();
  for (;;) {
    int const c = next(&p, &d);
    if (c == 'T') {
      uint32_t const rq = (uint32_t) get(&p), w = rq & 4u ? 0 : get32(&p);
      uint32_t r = 0, par = 0, ack = 0;
      if (!p.stop) ack = xfer(&p, rq, w, &r, &par), p.stop = ack != 1u;
      usb_putc((int) ack);
      if (ack == 1u && rq & 4u) put32(r), usb_putc((int) par); }
    else if (c == 'N') { uint32_t const rq = (uint32_t) get(&p), w = get32(&p); if (!p.stop) noack(&p, rq, w); }
    else if (c == 'B') {
      uint32_t n = (uint32_t) get(&p);
    n |= (uint32_t) get(&p) << 8;
      take(&p);
      for (uint32_t i = 0; i < n; i += 8) {
        uint32_t const b = (uint32_t) get(&p);
        for (uint32_t k = 0; k < 8 && i + k < n; k++) wbit(&p, b >> k); } }
    else if (c == 'R') REG(get(&p) ? SIO_GPIO_OE_SET : SIO_GPIO_OE_CLR) = PIN(nrst);
    else if (c == 'Q') REG(get(&p) ? SIO_GPIO_OE_SET : SIO_GPIO_OE_CLR) = PIN(aux);
    else if (c == 'C') put32(rate(&p, get32(&p)));
    else if (c == 'Z') release(&p);
    else if (c == 'E') p.stop = 0, usb_putc('e');
    else if (c == 'I') puts_("lovswd1\n");
    else if (c == 'P') wiring(&p);
#ifndef RP2350
    else if (c == 'L') load(&p);
#endif
    else if (c == 'U') usb_flush(), rom_bootsel();
    else usb_putc('?'); } }
