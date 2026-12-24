// swd over four pins the includer gives: clk(hi), dio(hi), dio_out(on), dio_in(), with spin(n)
// a delay, take(p) the lines driven, and struct probe's half (a half period's delay), turn (a
// turnaround's cycles) and data (a wait or fault has its data phase too)
// the host drives swdio while the target samples it on the rising edge, and reads it just
// before the edge the target moves it on
static void wbit(struct probe *p, uint32_t b) {
  dio(b & 1u);
  clk(0), spin(p->half), clk(1), spin(p->half); }

static uint32_t rbit(struct probe *p) {
  clk(0), spin(p->half);
  uint32_t const b = dio_in();
  clk(1), spin(p->half);
  return b; }

static void cycle(struct probe *p) { clk(0), spin(p->half), clk(1), spin(p->half); }

static uint32_t parity(uint32_t v) { v ^= v >> 16, v ^= v >> 8, v ^= v >> 4, v ^= v >> 2, v ^= v >> 1; return v & 1u; }

static void wword(struct probe *p, uint32_t v) {
  for (uint32_t i = 0; i < 32; i++) wbit(p, v >> i);
  wbit(p, parity(v)); }

// the line's owner changes: one cycle, or as many as the port's dlcr asks
static void turn(struct probe *p) { for (uint32_t i = 0; i < p->turn; i++) cycle(p); }

static void request(struct probe *p, uint32_t rq) {
  take(p);
  for (uint32_t i = 0; i < 8; i++) wbit(p, rq >> i);
  dio_out(0), turn(p); }

// a whole transfer: request, turnaround, ack, then the data phase an ok ack owes. a wait or
// fault skips it, unless the port owes it always (ctrl/stat's overrun detection, p->data), and no
// answer at all clocks past where it would have been
static uint32_t xfer(struct probe *p, uint32_t rq, uint32_t w, uint32_t *r, uint32_t *par) {
  request(p, rq);
  uint32_t ack = rbit(p);
  ack |= rbit(p) << 1;
  ack |= rbit(p) << 2;
  if (ack == 1u && rq & 4u) {
    uint32_t v = 0;
    for (uint32_t i = 0; i < 32; i++) v |= rbit(p) << i;
    *r = v, *par = rbit(p);
    turn(p), dio_out(1);
    return ack; }
  if (ack == 1u) { turn(p), dio_out(1), wword(p, w); return ack; }
  if (ack == 2u || ack == 4u) {
    if (p->data && rq & 4u) for (uint32_t i = 0; i < 33; i++) cycle(p);
    turn(p), dio_out(1);
    if (p->data && !(rq & 4u)) for (uint32_t i = 0; i < 33; i++) wbit(p, 0);
    return ack; }
  for (uint32_t i = 0; i < 33; i++) cycle(p);
  dio_out(1);
  return ack; }

static void noack(struct probe *p, uint32_t rq, uint32_t w) {
  request(p, rq);
  for (uint32_t i = 0; i < 3; i++) cycle(p);
  turn(p), dio_out(1), wword(p, w); }
