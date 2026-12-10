// air -- lore's sky from the air it crosses (sky.l): the light scattered toward the eye, laid
// in tables the way hillaire's are, and the cloud map read down many rays at once
// an air [rr rg rb rh  ms mx mh  or og ob oy oh  g alb]: rayleigh's scattering a km and its
// height, the dust's scattering, its extinction and height, what the ozone takes, its middle
// and half its depth, how far forward dust throws light, and the ground's share given back
// (air-lay air): the tables an air has whatever the sun, the light left by a path to the top
// and then the light scattered over and over, one tray
// (air-sky air lay w h sy): the sky's colour by the sun's height sy, [h w 3] its rows by the
// root of the ray's height, its columns by the sine of half its turn from the sun
// (air-rows air lay sky [w h sy j0 j1]): air-sky's rows j0 to j1 laid into sky, a tray of its size
// (air-seen sky [q gain noon p]): the table toned as the eye sees it, sky.l's air-seen
// (air-sun lay sy): the share of the sun's light left at the eye, [r g b], one each, the horizon's below it
// (air-look sky [w h sx sz t] [dx dy dz]): that table down rays, [r g b]; t as high below, and no
// lower than a fifth, so the two halves meet with no crease
// (cloud-thick map [x0 .. x5 f] u v [W0 W1 W2]): the thickness sky.l's thick-w answers
// (sky-march map [x0 .. x5 f] [u v dx dy dz] [W0 W1 W2] [ex ez sx sy sz edge deck tile n1 w1 .. n4 w4]):
// thick-by's [th od] off the deck, th at u v and od marched toward the sun
// (sky-rays-c dx dy dz [a ex ez deck tile fine]): rays-of's trays off the deck, rays a radians
// apart: [u v W0 W1 W2 sd dark0 dark1 dark2 hk fp]
// (sky-paint [dx dy dz hk sd th od] dark air q): paint-with's colour with no dye or veil, q its
// light and weather as sky.l lists them
// () where an argument is not as it says
#include "love.h"

enum { air_n = 14, ai_tw = 96, ai_th = 32, ai_mw = 24, ai_mh = 12, ai_side = 1024,
       ai_t = 3 * ai_tw * ai_th, ai_lay = ai_t + 3 * ai_mw * ai_mh, ai_band = 2048 };
#define ai_f(x) ((flo_t) (x))
#define ai_pi ai_f(3.14159265358979323846)
#define ai_rg ai_f(6360.0)
#define ai_rt ai_f(6460.0)
#define ai_eye ai_f(0.3)
static flo_t ai_sat(flo_t x) { return x < 0 ? 0 : x > 1 ? 1 : x; }
static flo_t ai_root(flo_t x) { return x > 0 ? love_sqrt(x) : 0; }
static flo_t ai_abs(flo_t x) { return x < 0 ? -x : x; }

// a table of colours at x y of its texels, between them
static void ai_bil(flo_t const *t, intptr_t w, intptr_t h, flo_t x, flo_t y, flo_t *o) {
 x = ai_sat(x / ai_f(w - 1)) * ai_f(w - 1), y = ai_sat(y / ai_f(h - 1)) * ai_f(h - 1);
 intptr_t i = (intptr_t) x, j = (intptr_t) y;
 if (i > w - 2) i = w - 2;
 if (j > h - 2) j = h - 2;
 flo_t const u = x - ai_f(i), v = y - ai_f(j), *a = t + 3 * (j * w + i), *b = a + 3 * w;
 for (int c = 0; c < 3; c++) {
  flo_t const p = a[c] + u * (a[c + 3] - a[c]), q = b[c] + u * (b[c + 3] - b[c]);
  o[c] = p + v * (q - p); } }

// how far from r out along mu the top is, and the ground, under 0 for a miss
static flo_t ai_top(flo_t r, flo_t mu) { return -r * mu + ai_root(r * r * (mu * mu - 1) + ai_rt * ai_rt); }
static flo_t ai_low(flo_t r, flo_t mu) {
 flo_t const d = r * r * (mu * mu - 1) + ai_rg * ai_rg;
 return mu < 0 && d >= 0 ? -r * mu - love_sqrt(d) : ai_f(-1); }

// at a height: what rayleigh and the dust scatter, and all that is lost
static void ai_med(flo_t const *a, flo_t y, flo_t *ray, flo_t *mie, flo_t *ext) {
 y = y < 0 ? 0 : y;
 flo_t const dr = love_exp(-y / a[3]), dm = love_exp(-y / a[6]), doz = ai_sat(1 - ai_abs(y - a[10]) / a[11]);
 *mie = a[4] * dm;
 for (int c = 0; c < 3; c++) ray[c] = a[c] * dr, ext[c] = ray[c] + a[5] * dm + a[7 + c] * doz; }

static flo_t const ai_hh = ai_f(1132.2543883774531);   // the root of the top's square less the ground's
static void ai_thru(flo_t const *t, flo_t r, flo_t mu, flo_t *o) {
 flo_t const rho = ai_root(r * r - ai_rg * ai_rg), lo = ai_rt - r, d = ai_top(r, mu);
 ai_bil(t, ai_tw, ai_th, (d - lo) / (rho + ai_hh - lo) * ai_f(ai_tw - 1), rho / ai_hh * ai_f(ai_th - 1), o); }
// ..the sun's light there, none past the ground
static void ai_sun(flo_t const *t, flo_t r, flo_t mu, flo_t *o) {
 if (ai_low(r, mu) > 0) o[0] = o[1] = o[2] = 0;
 else ai_thru(t, r, mu, o); }
static void ai_ms(flo_t const *m, flo_t r, flo_t mu, flo_t *o) {
 ai_bil(m, ai_mw, ai_mh, (mu * ai_f(0.5) + ai_f(0.5)) * ai_f(ai_mw - 1), (r - ai_rg) / (ai_rt - ai_rg) * ai_f(ai_mh - 1), o); }

// a row of the first table
struct ai { flo_t const *a, *lay; flo_t *o; intptr_t w, h; flo_t sy; };
static void ai_trow(void *x, intptr_t j) {
 struct ai const *s = x;
 flo_t const rho = ai_hh * ai_f(j) / ai_f(ai_th - 1), r = love_sqrt(rho * rho + ai_rg * ai_rg), lo = ai_rt - r;
 for (intptr_t i = 0; i < ai_tw; i++) {
  flo_t const d = lo + (rho + ai_hh - lo) * ai_f(i) / ai_f(ai_tw - 1);
  flo_t mu = d <= 0 ? 1 : (ai_hh * ai_hh - rho * rho - d * d) / (2 * r * d), od[3] = {0, 0, 0};
  mu = mu < -1 ? -1 : mu > 1 ? 1 : mu;
  for (int k = 0; k < 24; k++) {
   flo_t const t = d * (ai_f(k) + ai_f(0.5)) / 24, y = love_sqrt(r * r + t * t + 2 * r * t * mu) - ai_rg;
   flo_t ray[3], mie, ext[3];
   ai_med(s->a, y, ray, &mie, ext);
   for (int c = 0; c < 3; c++) od[c] += ext[c] * d / 24; }
  for (int c = 0; c < 3; c++) s->o[3 * (j * ai_tw + i) + c] = love_exp(-od[c]); } }

// the light down a ray from r, its way's height mu, the sun's ms, the cosine between nu: n
// steps. with m the light scattered again added and each scattering by its phase, else every
// way alike, what it would scatter under light all round in f, the ground's light in too
static void ai_ray(flo_t const *a, flo_t const *t, flo_t const *m, flo_t r, flo_t mu, flo_t ms, flo_t nu, int n, flo_t *L, flo_t *f) {
 flo_t const lo = ai_low(r, mu), end = lo > 0 ? lo : ai_top(r, mu), iso = 1 / (4 * ai_pi), g = a[12],
             pr = 3 / (16 * ai_pi) * (1 + nu * nu), b = 1 + g * g - 2 * g * nu,
             pm = 3 / (8 * ai_pi) * (1 - g * g) * (1 + nu * nu) / ((2 + g * g) * b * love_sqrt(b));
 flo_t T[3] = {1, 1, 1}, at = 0;
 for (int c = 0; c < 3; c++) L[c] = f[c] = 0;
 for (int k = 0; k < n; k++) {
  flo_t const q = ai_f(k + 1) / ai_f(n), to = end * q * q, dt = to - at, x = at + dt / 2,
              rr = love_sqrt(r * r + x * x + 2 * r * x * mu), mm = (r * ms + x * nu) / rr;
  flo_t ray[3], mie, ext[3], su[3], ps[3] = {0, 0, 0};
  ai_med(a, rr - ai_rg, ray, &mie, ext), ai_sun(t, rr, mm, su);
  if (m) ai_ms(m, rr, mm, ps);
  for (int c = 0; c < 3; c++) {
   flo_t const sc = ray[c] + mie, st = love_exp(-ext[c] * dt), in = (1 - st) / ext[c],
               e = m ? su[c] * (ray[c] * pr + mie * pm) + sc * ps[c] : su[c] * sc * iso;
   L[c] += T[c] * e * in, f[c] += T[c] * sc * in, T[c] *= st; }
  at = to; }
 if (!m && lo > 0) {
  flo_t const gm = (r * ms + lo * nu) / ai_rg;
  flo_t su[3];
  if (gm > 0) {
   ai_thru(t, ai_rg, gm, su);
   for (int c = 0; c < 3; c++) L[c] += T[c] * su[c] * gm * a[13] / ai_pi; } } }

// ..a row of the second, its series summed
static void ai_mrow(void *x, intptr_t j) {
 struct ai const *s = x;
 flo_t const r = ai_rg + (ai_rt - ai_rg) * (ai_f(j) + ai_f(0.01)) / ai_f(ai_mh);
 for (intptr_t i = 0; i < ai_mw; i++) {
  flo_t const ms = 2 * ai_f(i) / ai_f(ai_mw - 1) - 1, sn = ai_root(1 - ms * ms);
  flo_t L[3] = {0, 0, 0}, F[3] = {0, 0, 0};
  for (int p = 0; p < 4; p++)
   for (int q = 0; q < 8; q++) {
    flo_t const mu = 2 * (ai_f(p) + ai_f(0.5)) / 4 - 1, ph = 2 * ai_pi * (ai_f(q) + ai_f(0.5)) / 8;
    flo_t l[3], f[3];
    ai_ray(s->a, s->lay, NULL, r, mu, ms, mu * ms + ai_root(1 - mu * mu) * sn * love_cos(ph), 16, l, f);
    for (int c = 0; c < 3; c++) L[c] += l[c] / 32, F[c] += f[c] / 32; }
  for (int c = 0; c < 3; c++) s->o[3 * (j * ai_mw + i) + c] = L[c] / (1 - F[c]); } }

// ..and of the sky: ai_ray's sums, the air down a row's way laid once and only the sun's
// light and the phases by column
static void ai_srow(void *x, intptr_t j) {
 enum { n = 32 };
 struct ai const *s = x;
 flo_t const *a = s->a, *t = s->lay, *m = s->lay + ai_t, r = ai_rg + ai_eye, ms = s->sy, g = a[12];
 flo_t const v = ai_f(j) / ai_f(s->h - 1), mu = v * v, ch = ai_root(1 - mu * mu), sh = ai_root(1 - ms * ms);
 flo_t const lo = ai_low(r, mu), end = lo > 0 ? lo : ai_top(r, mu);
 flo_t X[n], R[n], ray[n][3], mie[n], sc[n][3], T[n][3], in[n][3], Tc[3] = {1, 1, 1}, at = 0;
 for (int k = 0; k < n; k++) {
  flo_t const q = ai_f(k + 1) / ai_f(n), to = end * q * q, dt = to - at;
  flo_t ext[3];
  X[k] = at + dt / 2, R[k] = love_sqrt(r * r + X[k] * X[k] + 2 * r * X[k] * mu);
  ai_med(a, R[k] - ai_rg, ray[k], &mie[k], ext);
  for (int c = 0; c < 3; c++) {
   flo_t const st = love_exp(-ext[c] * dt);
   sc[k][c] = ray[k][c] + mie[k], in[k][c] = (1 - st) / ext[c], T[k][c] = Tc[c], Tc[c] *= st; }
  at = to; }
 for (intptr_t i = 0; i < s->w; i++) {
  flo_t const u = ai_f(i) / ai_f(s->w - 1), nu = mu * ms + ch * sh * (1 - 2 * u * u),
              pr = 3 / (16 * ai_pi) * (1 + nu * nu), b = 1 + g * g - 2 * g * nu,
              pm = 3 / (8 * ai_pi) * (1 - g * g) * (1 + nu * nu) / ((2 + g * g) * b * love_sqrt(b));
  flo_t *L = s->o + 3 * (j * s->w + i);
  L[0] = L[1] = L[2] = 0;
  for (int k = 0; k < n; k++) {
   flo_t const mm = (r * ms + X[k] * nu) / R[k];
   flo_t su[3], ps[3];
   ai_sun(t, R[k], mm, su), ai_ms(m, R[k], mm, ps);
   for (int c = 0; c < 3; c++) L[c] += T[k][c] * (su[c] * (ray[k][c] * pr + mie[k] * pm) + sc[k][c] * ps[c]) * in[k][c]; } } }

static bool ai_nums(word l, flo_t *o, uintptr_t n) {
 for (uintptr_t k = 0; k < n; k++, l = B(l)) {
  if (!chainp(l) || !isnum(A(l))) return 0;
  o[k] = toflo(A(l)); }
 return 1; }
static bool ai_air(word l, flo_t *o) {
 return ai_nums(l, o, air_n) && o[3] > 0 && o[5] > 0 && o[6] > 0 && o[11] > 0 && o[0] > 0 && o[1] > 0 && o[2] > 0; }
static bool ai_tray(word x) { return galaxyp(x) && tray(x)->type == love_R; }

love_noinline static struct g *host_air_lay(struct g *g) {
 flo_t a[air_n];
 if (!ai_air(g->sp[0], a)) return g->sp[0] = ZeroPoint, g;
 uintptr_t const w = b2w(tray_bytes(love_R, 1, ai_lay));
 if (!ok(g = have(g, w))) return g;
 struct tray *o = ini_tray(bump(g, w), love_R, 1);
 o->shape[0] = ai_lay;
 flo_t *t = tray_data(o);
 struct ai s = {a, t, t, 0, 0, 0};
 par_run(ai_th, ai_trow, &s);
 s.o = t + ai_t;
 par_run(ai_mh, ai_mrow, &s);
 return g->sp[0] = word(o), g; }
static lvm(lvm_air_lay) { LvmCallp(g, 0, host_air_lay) }
LvDef("air-lay", air_lay, 1, "lore");

love_noinline static struct g *host_air_sky(struct g *g) {
 flo_t a[air_n];
 if (!ai_air(g->sp[0], a) || !ai_tray(g->sp[1]) || tray_nelem(tray(g->sp[1])) != ai_lay
     || !charmp(g->sp[2]) || !charmp(g->sp[3]) || !isnum(g->sp[4])) return g->sp[0] = ZeroPoint, g;
 intptr_t const w = getcharm(g->sp[2]), h = getcharm(g->sp[3]);
 if (w < 2 || h < 2 || w > ai_side || h > ai_side) return g->sp[0] = ZeroPoint, g;
 flo_t const sy = toflo(g->sp[4]);
 uintptr_t const n = b2w(tray_bytes(love_R, 1, (uintptr_t) (3 * w * h)));
 if (!ok(g = have(g, n))) return g;
 struct tray *o = ini_tray(bump(g, n), love_R, 1);
 o->shape[0] = (uintptr_t) (3 * w * h);
 struct ai s = {a, tray_data(tray(g->sp[1])), tray_data(o), w, h, sy < -1 ? -1 : sy > 1 ? 1 : sy};
 par_run(h, ai_srow, &s);
 return g->sp[0] = word(o), g; }
static lvm(lvm_air_sky) { LvmCallp(g, 4, host_air_sky) }
LvDef("air-sky", air_sky, 5, "lore");

// ..its rows j0 to j1 only, into o, a table so laid a few rows at a time
struct ar { struct ai const *s; intptr_t j0; };
static void ai_srows(void *x, intptr_t j) { struct ar const *r = x; ai_srow((void*) r->s, r->j0 + j); }
love_noinline static struct g *host_air_rows(struct g *g) {
 flo_t a[air_n], p[5];
 if (!ai_air(g->sp[0], a) || !ai_tray(g->sp[1]) || tray_nelem(tray(g->sp[1])) != ai_lay
     || !ai_tray(g->sp[2]) || !ai_nums(g->sp[3], p, 5)) return g->sp[0] = ZeroPoint, g;
 intptr_t const w = (intptr_t) p[0], h = (intptr_t) p[1], j0 = (intptr_t) p[3], j1 = (intptr_t) p[4];
 flo_t const sy = p[2];
 if (w < 2 || h < 2 || w > ai_side || h > ai_side || tray_nelem(tray(g->sp[2])) != (uintptr_t) (3 * w * h)
     || j0 < 0 || j1 > h || j0 > j1) return g->sp[0] = ZeroPoint, g;
 struct ai s = {a, tray_data(tray(g->sp[1])), tray_data(tray(g->sp[2])), w, h, sy < -1 ? -1 : sy > 1 ? 1 : sy};
 struct ar r = {&s, j0};
 par_run(j1 - j0, ai_srows, &r);
 return g->sp[0] = g->sp[2], g; }
static lvm(lvm_air_rows) { LvmCallp(g, 3, host_air_rows) }
LvDef("air-rows", air_rows, 4, "lore");

// a sky's table as the eye sees it, by [q gain noon p]: each texel by its light to the -q, and
// all by the table's mean light over noon to the -p
struct as { flo_t const *t; flo_t *o; uintptr_t n; flo_t q, k; };  // n texels
static void ai_seen(void *x, intptr_t b) {
 struct as const *s = x;
 for (uintptr_t j = (uintptr_t) b * ai_band; j < s->n && j < (uintptr_t) (b + 1) * ai_band; j++) {
  uintptr_t const i = 3 * j;
  flo_t const *t = s->t + i, m0 = ai_f(0.3) * t[0] + ai_f(0.6) * t[1] + ai_f(0.1) * t[2],
              m = m0 < ai_f(1e-9) ? ai_f(1e-9) : m0, f = love_pow(m, s->q) * s->k;
  for (int c = 0; c < 3; c++) s->o[i + c] = t[c] * f; } }
love_noinline static struct g *host_air_seen(struct g *g) {
 flo_t a[4];
 if (!ai_tray(g->sp[0]) || !ai_nums(g->sp[1], a, 4)) return g->sp[0] = ZeroPoint, g;
 uintptr_t const n = tray_nelem(tray(g->sp[0]));
 if (n % 3 || n > ai_band * ai_band) return g->sp[0] = ZeroPoint, g;
 uintptr_t const w = b2w(tray_bytes(love_R, 1, n));
 if (!ok(g = have(g, w))) return g;
 struct tray *o = ini_tray(bump(g, w), love_R, 1);
 o->shape[0] = n;
 flo_t const *t = tray_data(tray(g->sp[0]));
 flo_t a0 = 0, a1 = 0, a2 = 0, a3 = 0; uintptr_t i = 0;
 for (; i + 4 <= n; i += 4) a0 += t[i], a1 += t[i + 1], a2 += t[i + 2], a3 += t[i + 3];
 for (; i < n; i++) a0 += t[i];
 flo_t const l = ((a0 + a1) + (a2 + a3)) / ai_f(n), lm = l < ai_f(1e-9) ? ai_f(1e-9) : l;
 struct as s = {t, tray_data(o), n / 3, -a[0], a[1] * love_pow(lm / a[2], -a[3])};
 par_run((intptr_t) ((s.n + ai_band - 1) / ai_band), ai_seen, &s);
 return g->sp[0] = word(o), g; }
static lvm(lvm_air_seen) { LvmCallp(g, 1, host_air_seen) }
LvDef("air-seen", air_seen, 2, "lore");

// n rays a share
struct al { flo_t const *t, *x[3], *p, *m; flo_t *o[3]; uintptr_t n; intptr_t w, h; flo_t wv[3]; flo_t const *wt[3]; };
static void ai_look(void *x, intptr_t b) {
 struct al const *s = x;
 flo_t const sx = s->p[2], sz = s->p[3], sl = ai_root(sx * sx + sz * sz);
 for (uintptr_t i = (uintptr_t) b * ai_band; i < s->n && i < (uintptr_t) (b + 1) * ai_band; i++) {
  flo_t const dx = s->x[0][i], dz = s->x[2][i], y = s->x[1][i], dy = s->p[4] > 0 ? love_sqrt(y * y + ai_f(0.04)) : y,
              q = ai_root(dx * dx + dz * dz) * sl, c = q > ai_f(1e-9) ? (dx * sx + dz * sz) / q : 1;
  flo_t k[3];
  ai_bil(s->t, s->w, s->h, ai_root((1 - c) / 2) * ai_f(s->w - 1), ai_root(dy) * ai_f(s->h - 1), k);
  for (int j = 0; j < 3; j++) s->o[j][i] = k[j]; } }

// an answer of n trays of m, newest first into o
static word ai_list(struct g *g, uintptr_t n, uintptr_t m, flo_t **o) {
 word r[11], l = ZeroPoint;
 for (uintptr_t k = 0; k < n; k++) {
  struct tray *t = ini_tray(bump(g, b2w(tray_bytes(love_R, 1, m))), love_R, 1);
  t->shape[0] = m, o[k] = tray_data(t), r[k] = word(t); }
 if (n == 1) return r[0];
 for (uintptr_t k = n; k--; ) l = word(ini_chain(bump(g, chain_req), (intptr_t) r[k], (intptr_t) l));
 return l; }
love_noinline static struct g *host_air_sun(struct g *g) {
 if (!ai_tray(g->sp[0]) || tray_nelem(tray(g->sp[0])) != ai_lay || !isnum(g->sp[1])) return g->sp[0] = ZeroPoint, g;
 flo_t const sy = toflo(g->sp[1]);
 flo_t c[3], *o[3];
 ai_thru(tray_data(tray(g->sp[0])), ai_rg + ai_eye, sy < -1 ? -1 : sy > 1 ? 1 : sy, c);
 if (!ok(g = have(g, 3 * (b2w(tray_bytes(love_R, 1, 1)) + chain_req)))) return g;
 word const l = ai_list(g, 3, 1, o);
 for (int k = 0; k < 3; k++) o[k][0] = c[k];
 return g->sp[0] = l, g; }
static lvm(lvm_air_sun) { LvmCallp(g, 1, host_air_sun) }
LvDef("air-sun", air_sun, 2, "lore");

static bool ai_three(word l, uintptr_t *n, flo_t const **x) {
 for (int k = 0; k < 3; k++, l = B(l)) {
  if (!chainp(l) || !ai_tray(A(l)) || (k && tray_nelem(tray(A(l))) != *n)) return 0;
  *n = tray_nelem(tray(A(l))), x[k] = tray_data(tray(A(l))); }
 return 1; }

love_noinline static struct g *host_air_look(struct g *g) {
 struct al s;
 flo_t p[5];
 if (!ai_tray(g->sp[0]) || !ai_nums(g->sp[1], p, 5) || !ai_three(g->sp[2], &s.n, s.x)
     || !(p[0] >= 2 && p[0] <= ai_side && p[1] >= 2 && p[1] <= ai_side)
     || tray_nelem(tray(g->sp[0])) != (uintptr_t) (3 * (intptr_t) p[0] * (intptr_t) p[1])) return g->sp[0] = ZeroPoint, g;
 if (!ok(g = have(g, 3 * (b2w(tray_bytes(love_R, 1, s.n)) + chain_req)))) return g;
 ai_three(g->sp[2], &s.n, s.x);   // re-read: the ask may have moved them
 s.t = tray_data(tray(g->sp[0])), s.p = p, s.w = (intptr_t) p[0], s.h = (intptr_t) p[1];
 word const l = ai_list(g, 3, s.n, s.o);
 par_run((intptr_t) ((s.n + ai_band - 1) / ai_band), ai_look, &s);
 return g->sp[0] = l, g; }
static lvm(lvm_air_look) { LvmCallp(g, 2, host_air_look) }
LvDef("air-look", air_look, 3, "lore");

// the map at x z of its texels, wrapping; its side n
static flo_t ai_map(flo_t const *m, intptr_t n, flo_t x, flo_t z) {
 flo_t const fx = love_floor(x), fz = love_floor(z), u = x - fx, v = z - fz;
 int64_t const i = flo_i64(fx), j = flo_i64(fz);
 intptr_t const x0 = (intptr_t) ((i % n + n) % n), x1 = (x0 + 1) % n, z0 = (intptr_t) ((j % n + n) % n) * n, z1 = (z0 + n) % (n * n);
 flo_t const a = m[z0 + x0], b = m[z1 + x0], lo = a + u * (m[z0 + x1] - a), hi = b + u * (m[z1 + x1] - b);
 return lo + v * (hi - lo); }
// ..the three layers mixed at u v, each toward its middle by W
static flo_t ai_cloud(flo_t const *m, intptr_t n, flo_t const *p, flo_t u, flo_t v, flo_t const *W) {
 flo_t const f = p[6], h = ai_f(0.5),
  q = ai_map(m, n, (u + p[0]) * 16, (v + p[1]) * 16), r = ai_map(m, n, (u + p[2]) * 37 + ai_f(11.3), (v + p[3]) * 37 - ai_f(5.1)),
  w = ai_map(m, n, (u + p[4]) * 3 + 40, (v + p[5]) * 3 + 17);
 return (1 - f) * (h + W[0] * (q - h)) + f * (h + W[1] * (r - h)) + ai_f(0.18) * W[2] * (w - h); }
static void ai_thick(void *x, intptr_t b) {
 struct al const *s = x;
 for (uintptr_t i = (uintptr_t) b * ai_band; i < s->n && i < (uintptr_t) (b + 1) * ai_band; i++) {
  flo_t W[3];
  for (int k = 0; k < 3; k++) W[k] = s->wt[k] ? s->wt[k][i] : s->wv[k];
  s->o[0][i] = ai_cloud(s->m, s->w, s->p, s->x[0][i], s->x[1][i], W); } }
static bool ai_args(struct g *g, struct al *s) {
 if (!ai_tray(g->sp[0]) || !ai_tray(g->sp[2]) || !ai_tray(g->sp[3])) return 0;
 s->n = tray_nelem(tray(g->sp[2]));
 if (tray_nelem(tray(g->sp[3])) != s->n) return 0;
 s->m = tray_data(tray(g->sp[0])), s->x[0] = tray_data(tray(g->sp[2])), s->x[1] = tray_data(tray(g->sp[3]));
 word l = g->sp[4];
 for (int k = 0; k < 3; k++, l = B(l)) {
  if (!chainp(l)) return 0;
  word const q = A(l);
  s->wt[k] = NULL, s->wv[k] = 0;
  if (isnum(q)) s->wv[k] = toflo(q);
  else if (ai_tray(q) && tray_nelem(tray(q)) == s->n) s->wt[k] = tray_data(tray(q));
  else return 0; }
 return 1; }
love_noinline static struct g *host_cloud_thick(struct g *g) {
 struct al s;
 flo_t p[7];
 if (!ai_nums(g->sp[1], p, 7) || !ai_args(g, &s)) return g->sp[0] = ZeroPoint, g;
 uintptr_t const nm = tray_nelem(tray(g->sp[0]));
 for (s.w = 1; (uintptr_t) (s.w * s.w) < nm && s.w < 4096; s.w++);
 if ((uintptr_t) (s.w * s.w) != nm) return g->sp[0] = ZeroPoint, g;
 if (!ok(g = have(g, b2w(tray_bytes(love_R, 1, s.n))))) return g;
 ai_args(g, &s), s.p = p;   // re-read: the ask may have moved them
 word const l = ai_list(g, 1, s.n, s.o);
 par_run((intptr_t) ((s.n + ai_band - 1) / ai_band), ai_thick, &s);
 return g->sp[0] = l, g; }
static lvm(lvm_cloud_thick) { LvmCallp(g, 4, host_cloud_thick) }
LvDef("cloud-thick", cloud_thick, 5, "lore");

// a number or a tray of n, read alike
struct ai_sv { flo_t const *t; flo_t s; };
#define ai_at(v, i) ((v).t ? (v).t[i] : (v).s)
static bool ai_svs(word l, uintptr_t n, struct ai_sv *v, int k) {
 for (int j = 0; j < k; j++, l = B(l)) {
  if (!chainp(l)) return 0;
  word const x = A(l);
  if (isnum(x)) v[j].t = NULL, v[j].s = toflo(x);
  else if (ai_tray(x) && tray_nelem(tray(x)) == n) v[j].t = tray_data(tray(x)), v[j].s = 0;
  else return 0; }
 return 1; }
// ..the first of l a tray, its length
static bool ai_lead(word l, uintptr_t *n) { return chainp(l) && ai_tray(A(l)) && (*n = tray_nelem(tray(A(l))), 1); }

struct sm { flo_t const *m, *p, *q; struct ai_sv r[5], W[3]; flo_t *o[3]; uintptr_t n; intptr_t w; };
static void ai_march(void *x, intptr_t b) {
 struct sm const *s = x;
 flo_t const *q = s->q, ex = q[0], ez = q[1], ed = q[5], deck = q[6], tile = q[7];
 for (uintptr_t i = (uintptr_t) b * ai_band; i < s->n && i < (uintptr_t) (b + 1) * ai_band; i++) {
  flo_t W[3];
  for (int k = 0; k < 3; k++) W[k] = ai_at(s->W[k], i);
  flo_t const dx = ai_at(s->r[2], i), dy = ai_at(s->r[3], i), dz = ai_at(s->r[4], i);
  flo_t od = 0;
  for (int k = 0; k < 4; k++) {
   flo_t const n = q[8 + 2 * k], X = dx + n * q[2], Y = dy + n * q[3], Z = dz + n * q[4],
    l = love_sqrt(love_pow(X, 2) + love_pow(Y, 2) + love_pow(Z, 2)), ux = X / l, uy = Y / l, uz = Z / l,
    e = ai_f(0.025) + ai_f(0.025) * love_exp(((uy < ai_f(0.05) ? uy : ai_f(0.05)) - ai_f(0.05)) / ai_f(0.025)),
    tc = deck / (uy < ai_f(0.05) ? uy + (e - uy) : uy),
    th = ai_cloud(s->m, s->w, s->p, (ex + ux * tc) / tile, (ez + uz * tc) / tile, W);
   od = od + q[9 + 2 * k] * ai_sat((th - ed) * 5); }
  s->o[0][i] = ai_cloud(s->m, s->w, s->p, ai_at(s->r[0], i), ai_at(s->r[1], i), W), s->o[1][i] = od; } }
static bool ai_marchs(struct g *g, struct sm *s) {
 if (!ai_tray(g->sp[0]) || !ai_lead(g->sp[2], &s->n) || !ai_svs(g->sp[2], s->n, s->r, 5) || !ai_svs(g->sp[3], s->n, s->W, 3)) return 0;
 s->m = tray_data(tray(g->sp[0]));
 return 1; }
love_noinline static struct g *host_sky_march(struct g *g) {
 struct sm s;
 flo_t p[7], q[16];
 if (!ai_nums(g->sp[1], p, 7) || !ai_nums(g->sp[4], q, 16) || !ai_marchs(g, &s)) return g->sp[0] = ZeroPoint, g;
 uintptr_t const nm = tray_nelem(tray(g->sp[0]));
 for (s.w = 1; (uintptr_t) (s.w * s.w) < nm && s.w < 4096; s.w++);
 if ((uintptr_t) (s.w * s.w) != nm) return g->sp[0] = ZeroPoint, g;
 if (!ok(g = have(g, 2 * (b2w(tray_bytes(love_R, 1, s.n)) + chain_req)))) return g;
 ai_marchs(g, &s), s.p = p, s.q = q;   // re-read: the ask may have moved them
 word const l = ai_list(g, 2, s.n, s.o);
 par_run((intptr_t) ((s.n + ai_band - 1) / ai_band), ai_march, &s);
 return g->sp[0] = l, g; }
static lvm(lvm_sky_march) { LvmCallp(g, 4, host_sky_march) }
LvDef("sky-march", sky_march, 5, "lore");

struct sr { flo_t const *x[3], *q; flo_t *o[11]; uintptr_t n; };
static flo_t sr_seen(flo_t fp, flo_t q) { return 1 / (1 + love_pow(fp * q, 2)); }
static flo_t sr_lost(flo_t fp, flo_t q, flo_t w) { return love_pow(w, 2) * (1 - love_pow(sr_seen(fp, q), 2)); }
static void ai_rays(void *x, intptr_t b) {
 struct sr const *s = x;
 flo_t const a = s->q[0], ex = s->q[1], ez = s->q[2], deck = s->q[3], tile = s->q[4], f = s->q[5],
  K0[3] = {ai_f(0.012), ai_f(0.016), ai_f(0.04)}, K1[3] = {ai_f(0.6), ai_f(0.45), ai_f(0.3)};
 for (uintptr_t i = (uintptr_t) b * ai_band; i < s->n && i < (uintptr_t) (b + 1) * ai_band; i++) {
  flo_t const dx = s->x[0][i], dy = s->x[1][i], dz = s->x[2][i], up = ai_sat(dy),
   e = ai_f(0.025) + ai_f(0.025) * love_exp(((dy < ai_f(0.05) ? dy : ai_f(0.05)) - ai_f(0.05)) / ai_f(0.025)),
   low = dy < ai_f(0.05) ? dy + (e - dy) : dy, fp = a * deck / (low * tile), tc = deck / low;
  s->o[0][i] = (ex + dx * tc) / tile, s->o[1][i] = (ez + dz * tc) / tile;
  s->o[2][i] = sr_seen(fp, 2), s->o[3][i] = sr_seen(fp, ai_f(4.6)), s->o[4][i] = sr_seen(fp, ai_f(0.4));
  s->o[5][i] = ai_f(0.2) * love_sqrt(sr_lost(fp, 2, 1 - f) + sr_lost(fp, ai_f(4.6), f) + sr_lost(fp, ai_f(0.4), ai_f(0.18)));
  for (int c = 0; c < 3; c++) s->o[6 + c][i] = K0[c] + ai_f(0.06) * (1 - up) * K1[c];
  s->o[9][i] = ai_sat(1 - dy / ai_f(0.06)), s->o[10][i] = fp; } }
static bool ai_rayss(struct g *g, struct sr *s) {
 for (int k = 0; k < 3; k++) {
  if (!ai_tray(g->sp[k]) || (k && tray_nelem(tray(g->sp[k])) != s->n)) return 0;
  s->n = tray_nelem(tray(g->sp[k])), s->x[k] = tray_data(tray(g->sp[k])); }
 return 1; }
love_noinline static struct g *host_sky_rays(struct g *g) {
 struct sr s;
 flo_t q[6];
 if (!ai_nums(g->sp[3], q, 6) || !ai_rayss(g, &s)) return g->sp[0] = ZeroPoint, g;
 if (!ok(g = have(g, 11 * (b2w(tray_bytes(love_R, 1, s.n)) + chain_req)))) return g;
 ai_rayss(g, &s), s.q = q;   // re-read: the ask may have moved them
 word const l = ai_list(g, 11, s.n, s.o);
 par_run((intptr_t) ((s.n + ai_band - 1) / ai_band), ai_rays, &s);
 return g->sp[0] = l, g; }
static lvm(lvm_sky_rays) { LvmCallp(g, 3, host_sky_rays) }
LvDef("sky-rays-c", sky_rays, 4, "lore");

// q: sx sy sz hi day tw bare disc far cover edge smog fall haze cover3 turn, then amb sunc
// the sunc's roots and the smog's two ends, three each
enum { sp_q = 31 };
struct sp { flo_t const *q; struct ai_sv r[7], d[3], a[3]; flo_t *o[3]; uintptr_t n; };
static void ai_paint(void *x, intptr_t b) {
 struct sp const *s = x;
 flo_t const *q = s->q, sx = q[0], sy = q[1], sz = q[2], hi = q[3], day = q[4], tw = q[5], bare = q[6], wd = q[7],
  far = q[8], oc = q[9], ed = q[10], sm = q[11], fk = q[12], S = q[13], *amb = q + 16, *sunc = q + 19, *ss = q + 22,
  *h0 = q + 25, *h1 = q + 28, up = ai_sat((hi + ai_f(0.005)) / ai_f(0.05)),
  P = up * (1 - ai_f(0.6) * oc) * (ai_f(0.75) + ai_f(0.3) * hi), fb = fk * (1 - ai_f(0.45) * sm),
  K1[3] = {ai_f(0.5), ai_f(0.22), ai_f(0.14)}, K2[3] = {ai_f(0.06), ai_f(0.05), ai_f(0.045)};
 bool const c3 = q[14] > 0, tq = q[15] > 0;
 for (uintptr_t i = (uintptr_t) b * ai_band; i < s->n && i < (uintptr_t) (b + 1) * ai_band; i++) {
  flo_t const dx = ai_at(s->r[0], i), dy = ai_at(s->r[1], i), dz = ai_at(s->r[2], i), hk = ai_at(s->r[3], i),
   sd = ai_at(s->r[4], i), th = ai_at(s->r[5], i), od = ai_at(s->r[6], i),
   gg = ai_sat(ai_f(0.5) + (th - ed) / love_sqrt(ai_f(0.0016) + ai_f(2.0) * love_pow(sd, 2))),
   mu = dx * sx + dy * sy + dz * sz,
   disc = wd * ai_sat((mu - ai_f(0.9995)) * 4000) * (tq ? 1 : ai_sat(ai_f(0.5) + 300 * dy)),
   kd = 3 * far * disc * bare,
   core = ai_sat((th - ed) * 5), own = od + ai_f(0.6) * core,
   lit = ai_f(0.65) * love_exp(-(ai_f(0.9) * own)) + ai_f(0.35) * love_exp(-(ai_f(0.25) * own))
         + ai_f(0.9) * (1 - core) * love_exp((mu - 1) * 9),
   body = fb * (1 - ai_f(0.6) * sm * ai_sat((th - ai_f(0.3)) * ai_f(2.2)) + ai_f(0.5) * sm * ai_sat((ai_f(0.4) - th) * 3)),
   a1 = ai_f(0.95) - ai_f(0.35) * core - ai_f(0.2) * oc * core, a2 = lit * P, a3 = tw * (ai_f(0.3) + ai_f(0.7) * lit),
   a4 = ai_f(0.8) * (1 - day), xx = th - ed < 0 ? 0 : th - ed,
   tk = bare * (3 * far * disc * love_exp(-(18 * xx)) + wd * up * ai_f(0.6) * love_exp(-(8 * xx)) * love_exp((mu - 1) * 120)),
   hz = gg + ai_f(0.85) * hk * (S - gg), m = c3 && hz < ai_f(0.93) ? ai_f(0.93) : hz;
  flo_t col[3];
  for (int c = 0; c < 3; c++) {
   flo_t const k0 = (1 - day) * ai_at(s->d[c], i) + ai_at(s->a[c], i) + kd * ss[c],
    cd = body * (a1 * amb[c] + a2 * sunc[c] + (a3 * K1[c] + a4 * K2[c])) + tk * ss[c];
   col[c] = k0 + m * (cd - k0); }
  if (sm != 0) {
   flo_t const l = (col[0] + col[1] + col[2]) / 3, sl = ai_sat(ai_f(1.6) * l);
   for (int c = 0; c < 3; c++) col[c] = col[c] + sm * ((h0[c] + sl * (h1[c] - h0[c])) * l - col[c]); }
  for (int c = 0; c < 3; c++) s->o[c][i] = col[c]; } }
static bool ai_paints(struct g *g, struct sp *s) {
 return ai_lead(g->sp[0], &s->n) && ai_svs(g->sp[0], s->n, s->r, 7) && ai_svs(g->sp[1], s->n, s->d, 3) && ai_svs(g->sp[2], s->n, s->a, 3); }
love_noinline static struct g *host_sky_paint(struct g *g) {
 struct sp s;
 flo_t q[sp_q];
 if (!ai_nums(g->sp[3], q, sp_q) || !ai_paints(g, &s)) return g->sp[0] = ZeroPoint, g;
 if (!ok(g = have(g, 3 * (b2w(tray_bytes(love_R, 1, s.n)) + chain_req)))) return g;
 ai_paints(g, &s), s.q = q;   // re-read: the ask may have moved them
 word const l = ai_list(g, 3, s.n, s.o);
 par_run((intptr_t) ((s.n + ai_band - 1) / ai_band), ai_paint, &s);
 return g->sp[0] = l, g; }
static lvm(lvm_sky_paint) { LvmCallp(g, 3, host_sky_paint) }
LvDef("sky-paint", sky_paint, 4, "lore");
