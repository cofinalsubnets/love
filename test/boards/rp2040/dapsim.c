// the probe's cmsis-dap (wire.h, dap.h) on this host, its pins a modelled sw-dp's: each packet's
// reply checked by the bytes a dap host reads. the port moves its line on swclk's rising edge and
// counts what it is clocked, so a turnaround or a data phase of the wrong length loses the next
// request. test_rp2040 runs it
#include <stdint.h>
#include <stdio.h>
#include <string.h>

struct probe { uint32_t half, on, turn, data; };

// --- the port: an idcode, ctrl/stat, select, rdbuff, and a mem-ap's csw, tar, drw over 1 KB
static struct {
  int ck, d, oe, nrst;                    // the probe's lines
  int st, n, out, ones;                   // where in a transfer, its bit, the line driven (-1 not)
  uint32_t rq, w, ack, turn, owed, sh;    // the request, its word, dlcr's turnaround, orundetect
  uint32_t ctrl, sel, rdb, csw, tar, sticky, waits, badpar, targetsel, idles;
  uint32_t mem[256];
} t;
enum { s_reset, s_idle, s_req, s_trn, s_ack, s_rd, s_rtrn, s_wtrn, s_wr, s_dead };

static uint32_t par32(uint32_t v) { uint32_t p = 0; for (; v; v &= v - 1) p ^= 1; return p; }

static uint32_t dp_read(void) {
  uint32_t const a = t.rq >> 3 & 3, ap = t.rq >> 1 & 1;
  uint32_t v = t.rdb;
  if (ap) {
    t.rdb = a == 0 ? t.csw : a == 1 ? t.tar : a == 3 ? t.mem[t.tar / 4 & 255] : 0;
    if (a == 3) t.tar += 4;
    return v; }
  return a == 0 ? 0x2BA01477u : a == 1 ? t.ctrl | t.sticky << 5 : a == 3 ? t.rdb : 0; }

static void dp_write(uint32_t v) {
  uint32_t const a = t.rq >> 3 & 3, ap = t.rq >> 1 & 1;
  if (!ap) { if (a == 0) t.sticky = 0; else if (a == 1) t.ctrl = v; else if (a == 2) t.sel = v; else t.targetsel = v; return; }
  if (a == 0) t.csw = v;
  else if (a == 1) t.tar = v;
  else if (a == 3) { if (t.tar >= 1024) t.sticky = 1; else t.mem[t.tar / 4] = v; t.tar += 4; } }

static void edge(void) {
  int const in = t.oe ? t.d : 1;
  t.ones = t.oe && in ? t.ones + 1 : 0;
  if (t.ones >= 50) { t.st = s_reset, t.out = -1; return; }
  switch (t.st) {
  case s_reset: if (!in) t.st = s_idle; break;
  case s_idle: if (in && t.oe) t.st = s_req, t.rq = 1, t.n = 1; else t.idles++; break;
  case s_req:
    t.rq |= (uint32_t) in << t.n;
    if (++t.n < 8) break;
    if ((t.rq & 0xC0) != 0x80 || par32(t.rq >> 1 & 15) != (t.rq >> 5 & 1)) { t.st = s_dead; break; }
    if (t.rq == 0x99) { t.st = s_trn, t.n = -1000; t.targetsel = 0; break; }   // targetsel: no ack driven
    t.st = s_trn, t.n = 0; break;
  case s_trn:
    if (t.n < 0) {                                           // 1 + 3 + 1 cycles, then the word
      if (++t.n == -995) t.st = s_wr, t.n = 0, t.ack = 1, t.w = 0;
      break; }
    if (++t.n < (int) t.turn) break;
    t.ack = t.waits && t.waits-- ? 2 : t.sticky && (t.rq >> 1 & 1 || (t.rq >> 3 & 3) == 3) ? 4 : 1;
    t.st = s_ack, t.n = 0, t.out = t.ack & 1; break;
  case s_ack:
    if (++t.n < 3) { t.out = t.ack >> t.n & 1; break; }
    t.n = 0;
    if (t.rq & 4) {
      if (t.ack == 1) t.sh = dp_read(), t.st = s_rd, t.out = t.sh & 1;
      else if (t.owed) t.sh = 0, t.st = s_rd, t.out = 0;
      else t.st = s_rtrn, t.out = -1; }
    else t.st = t.ack == 1 || t.owed ? s_wtrn : s_rtrn, t.out = -1, t.w = 0;
    break;
  case s_rd:
    t.n++;
    if (t.n < 32) t.out = t.sh >> t.n & 1;
    else if (t.n == 32) t.out = par32(t.sh) ^ (t.badpar && t.badpar-- ? 1 : 0);
    else t.st = s_rtrn, t.n = 0, t.out = -1;
    break;
  case s_rtrn: if (++t.n == (int) t.turn) t.st = s_idle; break;
  case s_wtrn: if (++t.n == (int) t.turn) t.st = s_wr, t.n = 0; break;
  case s_wr:
    if (t.n < 32) t.w |= (uint32_t) in << t.n;
    else {
      if (t.ack == 1 && par32(t.w) == (uint32_t) in) dp_write(t.w);
      t.st = s_idle; }
    t.n++; break; } }

// --- the probe's pins
static uint32_t us;
static int aborted, polls, abort_at;
static void spin(uint32_t n) { (void) n; }
static void clk(int hi) { if (hi && !t.ck) edge(); t.ck = !!hi; }
static void dio(int hi) { t.d = !!hi; }
static void dio_out(int on) { t.oe = on; }
static uint32_t dio_in(void) { return t.oe ? (uint32_t) t.d : t.out >= 0 ? (uint32_t) t.out : 1; }
static void take(struct probe *p) { if (!p->on) t.ck = t.d = t.oe = p->on = 1; }
static void release(struct probe *p) { t.oe = 0, t.nrst = 1, p->on = 0; }
static void nrst_low(int on) { t.nrst = !on; }
static uint32_t nrst_in(void) { return (uint32_t) t.nrst; }
static uint32_t clk_in(void) { return (uint32_t) t.ck; }
static uint32_t now_us(void) { return us += 1; }
static uint32_t rate(struct probe *p, uint32_t hz) { return p->half = 0, hz; }
static int usb_dap_abort(void) { return aborted; }
static void usb_dap_go(void) { aborted = 0; }
static char const *usb_serial(void) { return "0123"; }
static void idle(struct probe *p) { (void) p; if (++polls == abort_at) aborted = 1; }
#include "wire.h"
static void unused(struct probe *p) { noack(p, 0, 0); }
#include "dap.h"

// --- the checks
static struct probe p = { 0, 0, 1, 0 };
static struct dap d = { 1, 0, 0, 100, 0, 0 };
static uint8_t in[64], out[80];
static int bad, laws;

static int hex(char c) { return c <= '9' ? c - '0' : c - 'a' + 10; }

// a command in hex and the whole reply it answers
static void law(char const *what, char const *cmd, char const *want) {
  char got[200];
  uint32_t n = 0;
  for (; *cmd; cmd++) if (*cmd != ' ') in[n++] = (uint8_t) (hex(cmd[0]) << 4 | hex(cmd[1])), cmd++;
  memset(out, 0xA5, sizeof out);
  uint32_t const m = dap_run(&p, &d, in, n, out);
  int k = 0;
  got[0] = 0;
  for (uint32_t i = 0; i < m; i++) k += sprintf(got + k, "%02x", out[i]);
  char w[200]; int j = 0;
  for (; *want; want++) if (*want != ' ') w[j++] = *want;
  w[j] = 0, laws++;
  if (strcmp(got, w)) bad++, printf("; %s: %s, not %s\n", what, got, w);
  if (m > 64 || out[64] != 0xA5) bad++, printf("; %s: past its packet\n", what); }

static void is(char const *what, uint32_t a, uint32_t b) {
  laws++;
  if (a != b) bad++, printf("; %s: %x, not %x\n", what, (unsigned) a, (unsigned) b); }

static void connect(void) {
  law("connect", "02 01", "02 01");
  law("line reset", "12 40 ff ff ff ff ff ff ff 00", "12 00"); }

int main(void) {
  (void) unused;
  t.nrst = 1, t.out = -1, t.turn = 1, t.st = s_dead;
  law("info, swd", "00 f0", "00 01 01");
  law("info, a packet", "00 ff", "00 02 40 00");
  law("info, the serial", "00 03", "00 05 30 31 32 33 00");
  law("info, none", "00 fd", "00 00");
  law("no jtag", "02 02", "02 00");
  law("a command it lacks", "1a 00", "ff");
  law("queued commands", "7e 01 03", "ff");
  law("a short packet", "04 00", "04 ff");
  law("no port answers", "05 00 01 02", "05 00 07");
  connect();
  law("idcode", "05 00 01 02", "05 01 01 77 14 a0 2b");
  law("configure", "04 00 40 00 00 00", "04 00");
  // the mem-ap: csw, tar, three words written, then read back each way
  law("ap writes", "05 00 05 01 12 00 00 23 05 10 00 00 00 0d 78 56 34 12 0d 01 00 00 00 0d ff ff ff ff", "05 05 01");
  is("the words", t.mem[4] ^ t.mem[5] ^ t.mem[6], 0x12345678u ^ 1u ^ 0xFFFFFFFFu);
  law("ap reads", "05 00 04 05 10 00 00 00 0f 0f 07", "05 04 01 78 56 34 12 01 00 00 00 18 00 00 00");
  is("each read once", t.tar, 0x18);
  law("a read mid-run", "05 00 05 05 10 00 00 00 0f 02 0f 0f", "05 05 01 78 56 34 12 77 14 a0 2b 01 00 00 00 ff ff ff ff");
  law("a read then a write", "05 00 03 05 10 00 00 00 0f 05 14 00 00 00", "05 03 01 78 56 34 12");
  law("a read kept past a bad packet", "05 00 02 0f 0d 0a", "05 01 08 01 00 00 00");
  law("tar", "05 00 01 05 10 00 00 00", "05 01 01");
  law("a block read", "06 00 03 00 0f", "06 03 00 01 78 56 34 12 01 00 00 00 ff ff ff ff");
  is("no word read past it", t.tar, 0x1C);
  law("tar again", "05 00 01 05 40 00 00 00", "05 01 01");
  law("a block write", "06 00 02 00 0d 0a 00 00 00 0b 00 00 00", "06 02 00 01");
  is("its words", t.mem[16] << 8 | t.mem[17], 0xA0B);
  law("a dp block", "06 00 02 00 02", "06 02 00 01 77 14 a0 2b 77 14 a0 2b");
  // more than a packet holds
  law("a block past its reply", "06 00 10 00 0f", "06 00 00 08");
  law("a block past its words", "06 00 02 00 0d 0a 00 00 00", "06 00 00 08");
  law("a transfer past its words", "05 00 02 02 0d 0a", "05 01 08 77 14 a0 2b");
  law("a transfer past its reply", "05 00 10 02 02 02 02 02 02 02 02 02 02 02 02 02 02 02 02",
      "05 0f 08 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b 7714a02b");
  law("a timestamp", "05 00 01 82", "05 00 08");
  // a value match, its mask set by a masked write
  law("a match", "05 00 03 20 ff 00 00 00 12 77 00 00 00 02", "05 03 01 77 14 a0 2b");
  law("a miss", "05 00 02 12 78 00 00 00 02", "05 00 11");
  // waits: tried again, given up on, aborted
  t.waits = 5;
  law("waits", "05 00 01 02", "05 01 01 77 14 a0 2b");
  law("two retries", "04 00 02 00 00 00", "04 00");
  t.waits = 3;
  law("a wait kept", "05 00 02 02 02", "05 00 02");
  law("after it", "05 00 01 02", "05 01 01 77 14 a0 2b");
  law("many retries", "04 00 ff ff 00 00", "04 00");
  t.waits = 1000, polls = 0, abort_at = 10;
  law("an abort", "05 00 01 02", "05 00 02");
  t.waits = 0;
  // a bad parity, and a fault: a last write's own, found by the read behind it, then cleared
  t.badpar = 1;
  law("a bad parity", "05 00 02 02 02", "05 00 08");
  law("a fault", "05 00 02 05 00 10 00 00 0d 01 00 00 00", "05 02 04");
  law("not done", "05 00 02 07 07", "05 00 04");
  law("it sticks", "05 00 01 07", "05 00 04");
  law("abort clears", "08 00 1e 00 00 00", "08 00");
  law("a block's fault", "05 00 01 05 00 10 00 00", "05 01 01");
  law("found behind it", "06 00 01 00 0d 01 00 00 00", "06 01 00 04");
  law("abort again", "08 00 1e 00 00 00", "08 00");
  law("clear", "05 00 01 06", "05 01 01 00 00 00 00");
  // the data phase always owed, both ways, and a longer turnaround
  t.owed = 1, t.waits = 2;
  law("the data phase", "13 04", "13 00");
  law("a wait's, read", "05 00 01 02", "05 01 01 77 14 a0 2b");
  t.waits = 2;
  law("a wait's, write", "05 00 02 08 f0 00 00 00 02", "05 02 01 77 14 a0 2b");
  is("select", t.sel, 0xF0);
  t.owed = 0;
  for (t.turn = 1; t.turn < 5; t.turn++) {
    char c[] = "13 00";
    c[4] = (char) ('0' + t.turn - 1);
    law("a turnaround", c, "13 00");
    law("a read over it", "05 00 01 02", "05 01 01 77 14 a0 2b");
    law("a write over it", "05 00 02 08 0f 00 00 00 02", "05 02 01 77 14 a0 2b");
    is("the probe's own", p.turn << 1 | p.data, 2); }
  t.turn = 1;
  law("one again", "13 00", "13 00");
  law("idle cycles", "04 08 40 00 00 00", "04 00");
  t.idles = 0;
  law("over them", "05 00 02 02 02", "05 02 01 77 14 a0 2b 77 14 a0 2b");
  is("counted", t.idles, 16);
  // sequences: openocd's targetsel, then the idcode's transfer read as bits
  law("a targetsel", "1d 03 08 99 85 21 27 29 00 01 00", "1d 00 1f");
  is("the word", t.targetsel, 0x01002927u);
  law("a transfer by bits", "1d 04 08 a5 84 a0 82", "1d 00 03 77 14 a0 2b 02");
  law("a sequence past its bits", "1d 01 10 ff", "1d ff");
  // the pins: reset low then let go, a level that never comes timed out
  law("nrst low", "10 00 80 00 00 00 00", "10 03");
  is("held", (uint32_t) t.nrst, 0);
  law("nrst high", "10 80 80 0a 00 00 00", "10 83");
  law("a clock", "11 40 42 0f 00", "11 00");
  law("no clock", "11 00 00 00 00", "11 ff");
  law("disconnect", "03", "03 00");
  is("let go", p.on | (uint32_t) t.oe, 0);
  connect();
  law("idcode again", "05 00 01 02", "05 01 01 77 14 a0 2b");
  if (bad) return printf("; dapsim: %d of %d laws red\n", bad, laws), 1;
  return printf("; dapsim: %d laws green\n", laws), 0; }
