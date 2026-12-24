// cmsis-dap's commands over wire.h, a packet in and its reply out: swd only, no swo, no jtag, no
// queued or batched commands, each answered 0xff as one it does not have. the includer gives the
// pins (nrst_low nrst_in clk_in too), rate, take, release, now_us, usb_dap_abort (the host gave a
// transfer up) with usb_dap_go to clear it, usb_serial, and idle(p), the rest of the probe's turn
// while a transfer waits. a packet that says more than it holds, or asks more than a reply
// holds, fails where it stops
enum { dap_pkt = 64, dap_ok = 0, dap_err = 0xFF, ack_ok = 1, ack_wait = 2, ack_bad = 8, ack_miss = 0x10,
       req_ap = 1, req_rd = 2, req_match = 0x10, req_mask = 0x20, req_time = 0x80, rdbuff = 0xE };

// the turnaround and data phase of dap_swd_configure, idle cycles after a transfer, the retries
// of a wait and of a value match, and the match's mask
struct dap { uint32_t turn, data, idle, wait, match, mask; };

static uint32_t rd16(uint8_t const *b) { return b[0] | (uint32_t) b[1] << 8; }
static uint32_t rd32(uint8_t const *b) { return rd16(b) | rd16(b + 2) << 16; }
static void wr32(uint8_t *b, uint32_t v) { for (uint32_t i = 0; i < 4; i++) b[i] = (uint8_t) (v >> 8 * i); }

// one transfer on the wire, a wait tried again: its ack, ack_bad a read whose parity is wrong
static uint32_t dap_xfer(struct probe *p, struct dap *d, uint32_t q, uint32_t w, uint32_t *v) {
  uint32_t const rq = 0x81u | (q & 15u) << 1 | parity(q & 15u) << 5;
  uint32_t ack, par = 0, r = 0;
  for (uint32_t n = d->wait;; n--) {
    ack = xfer(p, rq, w, &r, &par);
    if (ack != ack_wait || !n || usb_dap_abort()) break;
    idle(p); }
  if (ack != ack_ok) return ack;
  if (q & req_rd) { if (parity(r) != par) return ack_bad; *v = r; }
  if (d->idle) {
    dio(0);
    for (uint32_t i = 0; i < d->idle; i++) cycle(p);
    dio(1); }
  return ack; }

// a read's own value: an ap's is posted, and rdbuff has it
static uint32_t dap_read(struct probe *p, struct dap *d, uint32_t q, uint32_t *v) {
  uint32_t const ack = dap_xfer(p, d, q, 0, v);
  return ack == ack_ok && q & req_ap ? dap_xfer(p, d, rdbuff, 0, v) : ack; }

static uint32_t dap_match(struct probe *p, struct dap *d, uint32_t q, uint32_t want) {
  for (uint32_t n = d->match;; n--) {
    uint32_t v = 0;
    uint32_t const ack = dap_read(p, d, q, &v);
    if (ack != ack_ok) return ack;
    if ((v & d->mask) == want) return ack;
    if (!n || usb_dap_abort()) return ack | ack_miss;
    idle(p); } }

// 5: index, count, then each a request and its word: the count done, the last ack, the values
// read. an ap read's value comes with the next ap read, else from rdbuff, and it is done when it
// has; a last write's own fault shows on the read after it
static uint32_t dap_transfer(struct probe *p, struct dap *d, uint8_t const *in, uint32_t n, uint8_t *out) {
  uint32_t const count = n < 3 ? 0 : in[2];
  uint32_t i = 3, o = 3, done = 0, ack = count ? ack_ok : 0, end = ack, post = 0, wrote = 0, v;
  usb_dap_go();
  for (uint32_t k = 0; k < count; k++) {
    uint32_t const q = i < n ? in[i++] : req_time, rd = q & req_rd, word = !rd || q & req_match, ap = !word && q & req_ap;
    if (q & req_time || (word && i + 4 > n) || (!word && o + 4 * post + 4 > dap_pkt)) { end = ack_bad; break; }
    uint32_t const w = word ? rd32(in + i) : 0;
    if (word) i += 4;
    if (post) {
      if ((ack = dap_xfer(p, d, ap ? q : rdbuff, 0, &v)) != ack_ok) break;
      wr32(out + o, v), o += 4, done++;
      if (ap) continue;
      post = 0; }
    wrote = !rd && !(q & req_mask);
    if (wrote) ack = dap_xfer(p, d, q, w, &v);
    else if (!rd) d->mask = w;
    else if (word) ack = dap_match(p, d, q, w);
    else if ((ack = dap_xfer(p, d, q, 0, &v)) == ack_ok && !(post = ap)) wr32(out + o, v), o += 4;
    if (ack != ack_ok) break;
    done += !post; }
  if (ack == ack_ok && (post || wrote)) {
    ack = dap_xfer(p, d, rdbuff, 0, &v);
    if (ack == ack_ok && post) wr32(out + o, v), o += 4, done++; }
  out[1] = (uint8_t) done, out[2] = (uint8_t) (ack == ack_ok ? end : ack);
  return o; }

// 6: index, count (two bytes), one request for all of them, the words to write
static uint32_t dap_block(struct probe *p, struct dap *d, uint8_t const *in, uint32_t n, uint8_t *out) {
  uint32_t const count = n < 5 ? 0 : rd16(in + 2), q = n < 5 ? 0 : in[4], rd = q & req_rd;
  uint32_t o = 4, done = 0, ack = count ? ack_ok : 0, v;
  usb_dap_go();
  if (count > (rd ? dap_pkt - 4u : n - 5u) / 4u) ack = ack_bad;
  if (ack == ack_ok && rd && q & req_ap) ack = dap_xfer(p, d, q, 0, &v);
  for (; done < count && ack == ack_ok; done += ack == ack_ok)
    if (!rd) ack = dap_xfer(p, d, q, rd32(in + 5 + 4 * done), &v);
    else if ((ack = dap_xfer(p, d, q & req_ap && done + 1 == count ? rdbuff : q, 0, &v)) == ack_ok) wr32(out + o, v), o += 4;
  if (ack == ack_ok && !rd) ack = dap_xfer(p, d, rdbuff, 0, &v);
  out[1] = (uint8_t) done, out[2] = (uint8_t) (done >> 8), out[3] = (uint8_t) ack;
  return o; }

// 0x1d: runs of 1 to 64 bits, each out or in, as a targetsel wants
static uint32_t dap_sequence(struct probe *p, uint8_t const *in, uint32_t n, uint8_t *out) {
  uint32_t i = 2, o = 2, k = n < 2 ? 0 : in[1];
  take(p);
  for (; k && i < n; k--) {
    uint32_t const h = in[i++], bits = h & 63u ? h & 63u : 64u, m = (bits + 7u) / 8u;
    if (h & 0x80u ? o + m > dap_pkt : i + m > n) break;
    dio_out(!(h & 0x80u));
    if (h & 0x80u) {
      for (uint32_t j = 0; j < m; j++) out[o + j] = 0;
      for (uint32_t j = 0; j < bits; j++) out[o + j / 8u] |= (uint8_t) (rbit(p) << j % 8u);
      o += m; }
    else {
      for (uint32_t j = 0; j < bits; j++) wbit(p, (uint32_t) in[i + j / 8u] >> j % 8u);
      i += m; } }
  dio_out(1);
  out[1] = k ? dap_err : dap_ok;
  return k ? 2 : o; }

// 0x10: the lines in sel put at out's levels, then up to us for them to read so. bit 0 swclk,
// 1 swdio, 7 nrst, which is let go for high
static uint32_t dap_pins(struct probe *p, uint32_t to, uint32_t sel, uint32_t us) {
  if (sel & 3u) take(p);
  if (sel & 1u) clk(to & 1u);
  if (sel & 2u) dio(to >> 1 & 1u);
  if (sel & 0x80u) nrst_low(!(to & 0x80u));
  sel &= 0x83u;
  if (us > 3000000u) us = 3000000u;
  for (uint32_t const t = now_us();; idle(p)) {
    uint32_t const v = clk_in() | dio_in() << 1 | nrst_in() << 7;
    if (!((v ^ to) & sel) || now_us() - t >= us) return v; } }

static uint32_t dap_info(uint32_t id, uint8_t *out) {
  char const *s = id == 1 ? "love" : id == 2 ? "love swd probe CMSIS-DAP" : id == 3 ? usb_serial() : id == 4 ? "2.1.0" : 0;
  uint32_t n = 0;
  if (s) do out[2 + n] = (uint8_t) *s, n++; while (*s++);
  else if (id == 0xF0) out[2] = 1, n = 1;                    // swd
  else if (id == 0xFE) out[2] = 4, n = 1;                    // packets held: usbcdc.h's udap_n
  else if (id == 0xFF) out[2] = dap_pkt, out[3] = 0, n = 2;
  out[1] = (uint8_t) n;
  return 2 + n; }

// a command's reply in out, its length the answer
static uint32_t dap_cmd(struct probe *p, struct dap *d, uint8_t const *in, uint32_t n, uint8_t *out) {
  static uint8_t const least[] = { 2, 3, 2, 1, 6, 3, 5, 1, 6, 3, 1, 0, 0, 0, 0, 0, 7, 5, 2, 2 };
  uint32_t const c = in[0];
  out[0] = (uint8_t) c, out[1] = dap_ok;
  if (c < sizeof least && n < least[c]) { out[1] = dap_err; return 2; }
  switch (c) {
  case 0x00: return dap_info(in[1], out);
  case 0x01: return 2;                                       // the host's lights: none here
  case 0x02:
    out[1] = in[1] < 2;                                      // the default port, or swd
    if (out[1]) take(p);
    return 2;
  case 0x03: release(p); return 2;
  case 0x04: d->idle = in[1], d->wait = rd16(in + 2), d->match = rd16(in + 4); return 2;
  case 0x05: return dap_transfer(p, d, in, n, out);
  case 0x06: return dap_block(p, d, in, n, out);
  case 0x08: { uint32_t v; if (dap_xfer(p, d, 0, rd32(in + 2), &v) != ack_ok) out[1] = dap_err; return 2; }
  case 0x09: for (uint32_t const t = now_us(), us = rd16(in + 1); now_us() - t < us;) idle(p); return 2;
  case 0x0A: out[2] = 0; return 3;                           // no reset sequence of a device's own
  case 0x10: out[1] = (uint8_t) dap_pins(p, in[1], in[2], rd32(in + 3)); return 2;
  case 0x11: if (rd32(in + 1)) rate(p, rd32(in + 1)); else out[1] = dap_err; return 2;
  case 0x12: {
    uint32_t const bits = in[1] ? in[1] : 256u;
    if (2 + (bits + 7u) / 8u > n) { out[1] = dap_err; return 2; }
    take(p);
    for (uint32_t i = 0; i < bits; i++) wbit(p, (uint32_t) in[2 + i / 8u] >> i % 8u);
    return 2; }
  case 0x13: d->turn = (in[1] & 3u) + 1u, d->data = in[1] >> 2 & 1u; return 2;
  case 0x1D: return dap_sequence(p, in, n, out); }
  out[0] = dap_err;
  return 1; }

// the wire set as this dap was configured, then as the probe's own commands have it
static uint32_t dap_run(struct probe *p, struct dap *d, uint8_t const *in, uint32_t n, uint8_t *out) {
  p->turn = d->turn, p->data = d->data;
  uint32_t m = dap_cmd(p, d, in, n, out);
  p->turn = 1, p->data = 0;
  return m; }
