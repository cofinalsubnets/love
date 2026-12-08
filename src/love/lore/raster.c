// raster -- triangles onto a frame of pixels as a ps1 drew them: vertex colours, nearest
// texels, a depth buffer, linear fog, the era's quirks on request
// (facets w h base mat verts tris texs opts) answers an [h w] tray of 0xrrggbb.
//  base   the ground: a tray of w*h colours, or one colour; or [ground cs ds], cs and ds a
//         smaller frame's colours and depths through the same mat, cw by ch, row by row:
//         each pixel the one over it, where that drew, else the ground
//  mat    16 numbers, row-major: clip = mat * [x y z 1], gl's clip box (-w <= x,y,z <= w)
//  verts  8 numbers a vertex: x y z  u v (texels)  r g b (1.0 the texel as it is)
//  tris   4 a triangle: three vertex indices and a texture's index, -1 none, -2 a glow
//         (added to what is behind, hiding nothing: drawn after what it lies over; on a bare
//         pixel kept as -1 less its colour, and added to what is drawn under it), -3 - t
//         glass of texture t (what is behind times its texel, its colour added, hiding nothing;
//         on a bare pixel its tint and sheen kept as -2^25 less tint + 2^24 sheen / 4, the sheen
//         a grey to 252, and what is drawn under it seen through them), 2^22 + n a round glow:
//         a glow falling from its middle to none n mm out, by its u v as metres from it;
//         verts and tris may be lists of batches, pairwise
//  texs   a list of textures, each an [h w] tray of colours (one below 0 is a hole) or a
//         list of them, each level half the last
//  opts   fog r g b, fog near, fog far (view depth), flags: 1 affine, 2 snap, 4 dither, 8 cull,
//         16 depth (the answer the depth buffer, [h w] floats, 2 where nothing was drawn),
//         32 under (drawn only where the base is bare, below 0: a sky after the scene),
//         64 flat (the colours answered as one row of w*h, not [h w]),
//         128 seen (a texture's index plus 2^24 drawn only behind the nearest lens, plus
//         2 * 2^24 only before it: through a pane the one, else the other; a lens a glass
//         less 2^24, the only glass that counts),
//         256 edge (an untextured triangle's u an edge: of its second colour it takes
//         0.5 + u, 0 to 1, in the sun's stead, so a cloud's edge is a pixel's however far
//         apart its corners);
//         and an exposure k, a colour c 0 to 255 shown as 255 (1 - e^(-k c / 255)), 0 none;
//         and a shadow's bias, in the sun's depth;
//         and the eye's right and up, its near and far, a lead and a soft (view depth): a batch
//         all glow then turned to face the eye, each vertex u along its right and v along its
//         up, and a glow seen as much as what is behind it lies past it less the lead, over
//         soft, none at all lead in front of it; and how far round a place the sun's view is
//         asked, in its texels, 0 the place alone; and a spread, 0 none, the texels that reach
//         widens by for each of the sun's depths between a place and what shades it, from soft
//         up to 8; and a spot, how strong, 0 for none, then 8 numbers taking the place in the sun's view to x
//         and z off its middle over its reach, the sun's shadows fading inside 1.25 to none
//         inside 0.75; and up to 4 balls, a count then each its middle in the sun's view and its
//         reach across and deep there, shading behind it
//         or a list (opts sun depth): the verts then 11 a vertex, the r g b of the light
//         from everywhere but the sun and then the sun's, which a pixel takes as much of as
//         sun, 16 numbers, and depth, a depth answer through sun, say it sees past
#include "love.h"

enum { rz_affine = 1, rz_snap = 2, rz_dither = 4, rz_cull = 8, rz_depth = 16, rz_under = 32, rz_flat = 64, rz_seen = 128, rz_edge = 256, rz_cb = 1 << 24, rz_vb = 1 << 25, rz_rg = 1 << 22, rz_lv = 8 * sizeof(word), rz_tn = 256,
       rz_na = 11,   // the riders: u v, r g b, the sun's r g b, and the place as the sun sees it
       rz_par = 32768, rz_band = 32, rz_pv = 9, rz_bk = 32768 };   // a frame big enough to share, in bands of rows;
                       // rz_bk: past any frame's count of bands, rz_side_max / rz_band
                       // rz_lv: a level halves, so a word's bits hold every chain
// a vertex in clip space and its riders; once projected x y are pixels and z ndc
struct rz_v { flo_t x, y, z, w, a[rz_na]; };
struct rz_tex { intptr_t const *px; intptr_t w, h, mw, mh; };   // m: a side less one, when a power of two
struct rz {
 intptr_t W, H, flags, stride, add, glass;
 flo_t rq;             // a round glow's one over its radius squared, 0 none
 flo_t const *m;
 flo_t lm[16], bias, soft;   // the sun's view, when there is one, and its depth answer; soft its taps' reach, in texels
 flo_t spread, sp[9], bl[4][5];   // how the soft widens behind what shades; a spot the sun is outshone in; balls
 intptr_t nb;
 flo_t const *sm;
 intptr_t SW, SH;
 flo_t fog[5], tone,
       eye[10],         // right, up, near, far, lead, soft: glows face the eye and fade, far past near
       *tl,             // the tone at k c / 255 = i / 32, 0 to 8, eased between
       *u8;             // a channel's byte over 255
 int32_t *out;           // the frame drawn four bytes a pixel, then laid into ans a word each
 float *depth,
       *gz;              // seen: the nearest lens's depth, a pixel each
 int cls, gzp;           // the triangle's class, 1 behind glass 2 before it; the glass pass
 void *ans;
 flo_t *tz;             // each 8 by 8 tile's farthest depth, then whether it was drawn on since
 intptr_t TW, TH,
          bx0, bx1, by0, by1;   // the box of tiles drawn on since last, rows by0 to by1
 flo_t *pv;              // the vertices once through m and lm, rz_pv a vertex: x y z w, the sun's x y z, bits, row
 intptr_t *bk,           // shared, each triangle's bands, first * rz_bk + last, or -1 none's
          nth, ylo, yhi; // the bands the frame is in, and this one's rows
 word base, vs, ts, tx;  // the ground, the batches, the textures
 intptr_t const *cc;     // a smaller frame laid first, cw by ch, its colours and depths
 flo_t const *cd;
 intptr_t cw, ch;
 struct rz_tex lv[rz_lv];
 int nlv; };

static love_inline intptr_t rz_ifloor(flo_t x) { intptr_t const i = (intptr_t) x; return i - (x < (flo_t) i); }
static love_inline flo_t rz_num(struct tray *v, uintptr_t i) { return tray_get_flo(v, i); }
static love_inline flo_t rz_unit(flo_t x) { return x < 0 ? 0 : x > 1 ? 1 : x; }

// texture t of the list: its levels, each a rank-2 tray of colours; none if it is not one
static int rz_level(word e, struct rz_tex *lv) {
 if (!galaxyp(e) || tray(e)->rank != 2 || tray(e)->type != love_Z || !tray(e)->shape[0] || !tray(e)->shape[1]) return 0;
 intptr_t const w = (intptr_t) tray(e)->shape[1], h = (intptr_t) tray(e)->shape[0];
 *lv = (struct rz_tex) { tray_data(tray(e)), w, h, w & (w - 1) ? 0 : w - 1, h & (h - 1) ? 0 : h - 1 };
 return 1; }
static int rz_levels(word texs, intptr_t t, struct rz_tex *lv) {
 for (; t > 0 && chainp(texs); t--) texs = B(texs);
 if (t < 0 || !chainp(texs)) return 0;
 word l = A(texs);
 if (!chainp(l)) return rz_level(l, lv);
 int n = 0;
 for (; chainp(l) && n < rz_lv && rz_level(A(l), lv + n); l = B(l)) n++;
 return n; }

// the ps1's ordered dither, offsets -4..3 before the drop to five bits a channel
static int const rz_bayer[16] = { -4, 0, -3, 1, 2, -2, 3, -1, -3, 1, -4, 0, 3, -1, 2, -2 };

static intptr_t rz_ch(flo_t c, int d) {
 intptr_t k = (intptr_t) (c + (flo_t) 0.5) + d;
 k = k < 0 ? 0 : k > 255 ? 255 : k;
 return d ? (k & 0xf8) | (k >> 5) : k; }

// how much sun a place gets: a sun depth against z; off the edge, all
static flo_t rz_lit(struct rz const *r, intptr_t i, intptr_t j, flo_t z) {
 return i < 0 || j < 0 || i >= r->SW || j >= r->SH || z <= r->sm[j * r->SW + i] ? 1 : 0; }
// ..four depths about sx sy eased between
static flo_t rz_tap(struct rz const *r, flo_t sx, flo_t sy, flo_t z) {
 flo_t const fi = love_floor(sx), fj = love_floor(sy), fx = sx - fi, fy = sy - fj;
 intptr_t const i = (intptr_t) fi, j = (intptr_t) fj;
 flo_t const a = rz_lit(r, i, j, z), t0 = a + (rz_lit(r, i + 1, j, z) - a) * fx,
             b = rz_lit(r, i, j + 1, z), t1 = b + (rz_lit(r, i + 1, j + 1, z) - b) * fx;
 return t0 + (t1 - t0) * fy; }
// ..one tap, or with a soft reach eight more round it, two rings; or, spread, a reach as wide
// as what shades the place lies behind it, soft at the least. the sun's view holds the faces
// turned from it, so a place lit is never in it and needs no plane to keep from shading itself
enum { rz_pr = 8 };   // the widest reach a spread has, in texels
static flo_t const rz_seek[26] = {   // where what shades is sought: the place, four a third out, eight all the way
 0, 0, 0.2357, 0.2357, -0.2357, 0.2357, 0.2357, -0.2357, -0.2357, -0.2357,
 1, 0, -1, 0, 0, 1, 0, -1, 0.7071, 0.7071, -0.7071, 0.7071, 0.7071, -0.7071, -0.7071, -0.7071 };
// ..the two rings, k texels round: the outer first, all lit or all dark, the place is too
static flo_t rz_rings(struct rz const *r, flo_t sx, flo_t sy, flo_t z, flo_t k) {
 flo_t const h = k * (flo_t) 0.5, d = k * (flo_t) 0.7071067811865476,
             c = rz_tap(r, sx + d, sy + d, z) + rz_tap(r, sx - d, sy + d, z) + rz_tap(r, sx + d, sy - d, z) + rz_tap(r, sx - d, sy - d, z);
 if (c == 4 || c == 0) return c / 4;
 return (c + rz_tap(r, sx, sy, z) + rz_tap(r, sx + h, sy, z) + rz_tap(r, sx - h, sy, z) + rz_tap(r, sx, sy + h, z) + rz_tap(r, sx, sy - h, z)) / 9; }
// ..how far behind what shades it a place lies, sought round it: none, lit; everywhere, dark
static flo_t rz_spread(struct rz const *r, flo_t sx, flo_t sy, flo_t z, flo_t k) {
 flo_t far = 0; int n = 0, m = 0;
 for (int i = 0; i < 13; i++) {
  intptr_t const a = (intptr_t) love_floor(sx + rz_seek[2 * i] * rz_pr + (flo_t) 0.5), b = (intptr_t) love_floor(sy + rz_seek[2 * i + 1] * rz_pr + (flo_t) 0.5);
  if (a < 0 || b < 0 || a >= r->SW || b >= r->SH) continue;
  flo_t const d = r->sm[b * r->SW + a];
  m++;
  if (d < z) far += z - d, n++; }
 if (!n) return 1;
 if (n == m) return 0;
 flo_t const w = r->spread * far / n;
 return rz_rings(r, sx, sy, z, w < k ? k : w > rz_pr ? rz_pr : w); }
love_noinline static flo_t rz_vis(struct rz const *r, flo_t lx, flo_t ly, flo_t lz) {
 flo_t const sx = (lx * (flo_t) 0.5 + (flo_t) 0.5) * (flo_t) r->SW - (flo_t) 0.5,
             sy = ((flo_t) 0.5 - ly * (flo_t) 0.5) * (flo_t) r->SH - (flo_t) 0.5, k = r->soft, z = lz - r->bias;
 return r->spread > 0 ? rz_spread(r, sx, sy, z, k) : k > 0 ? rz_rings(r, sx, sy, z, k) : rz_tap(r, sx, sy, z); }

// ..and then the balls' shade, each a round shadow behind it; and the spot's light, where the
// sun counts for less and its shadows fade: sp how strong it is, 0 for none, then x and z off the spot's middle over
// its reach, each four along the sun's view, and bl a ball's middle and its reach across and deep
static flo_t rz_moon(struct rz const *r, flo_t lx, flo_t ly, flo_t lz, flo_t v) {
 for (intptr_t i = 0; i < r->nb && v > 0; i++) {
  flo_t const *b = r->bl[i], dx = (lx - b[0]) / b[3], dy = (ly - b[1]) / b[3], d = love_sqrt(dx * dx + dy * dy),
              t = (lz - b[2]) / b[4], w = (flo_t) 0.08 + (flo_t) 0.02 * t;
  if (d >= 1 + w || t <= 0) continue;   // ..beside it or before it: its own far side, lit none by the moon, as well
  flo_t const u = (d - (1 - w)) / (2 * w);
  v *= u <= 0 ? 0 : u * u * (3 - 2 * u); }
 if (r->sp[0] > 0) {
  flo_t const x = r->sp[1] * lx + r->sp[2] * ly + r->sp[3] * lz + r->sp[4], z = r->sp[5] * lx + r->sp[6] * ly + r->sp[7] * lz + r->sp[8],
              u = 2 * ((flo_t) 1.25 - love_sqrt(x * x + z * z)), k = u <= 0 ? 0 : u >= 1 ? 1 : u * u * (3 - 2 * u);
  v += (1 - v) * k * r->sp[0]; }
 return v; }

// the first row from y on that is this worker's
static love_inline intptr_t rz_own(struct rz const *r, intptr_t y) {
 return y < r->ylo ? r->ylo : y < r->yhi ? y : r->H; }

// whether a screen triangle may draw, asked of its places alone as rz_tri asks them: not
// edge on, facing the eye when culling, some pixel centre of this worker's in its box, and
// nearer than all drawn on some tile it covers
static int rz_may(struct rz const *r, struct rz_v const *const P[3]) {
 intptr_t X[3], Y[3];   // sixteenths inside the guard band, under 2^30 apart: only the area wants 64 bits
 for (int i = 0; i < 3; i++)
  X[i] = (intptr_t) love_floor(P[i]->x * 16 + (flo_t) 0.5), Y[i] = (intptr_t) love_floor(P[i]->y * 16 + (flo_t) 0.5);
 int64_t const A = (int64_t) (X[1] - X[0]) * (Y[2] - Y[0]) - (int64_t) (X[2] - X[0]) * (Y[1] - Y[0]);
 if (A == 0 || (A > 0 && (r->flags & rz_cull))) return 0;
 intptr_t xa = X[0], xb = X[0], ya = Y[0], yb = Y[0];
 for (int i = 1; i < 3; i++)
  xa = X[i] < xa ? X[i] : xa, xb = X[i] > xb ? X[i] : xb,
  ya = Y[i] < ya ? Y[i] : ya, yb = Y[i] > yb ? Y[i] : yb;
 intptr_t bx0 = (xa + 7) >> 4, bx1 = (xb + 8) >> 4, by0 = (ya + 7) >> 4, by1 = (yb + 8) >> 4;
 bx0 = bx0 < 0 ? 0 : bx0, by0 = by0 < 0 ? 0 : by0;
 bx1 = bx1 > r->W ? r->W : bx1, by1 = by1 > r->H ? r->H : by1;
 if (bx0 >= bx1 || by0 >= by1 || rz_own(r, (intptr_t) by0) >= (intptr_t) by1) return 0;
 flo_t const zn = P[0]->z < P[1]->z ? (P[0]->z < P[2]->z ? P[0]->z : P[2]->z) : (P[1]->z < P[2]->z ? P[1]->z : P[2]->z);
 intptr_t const ty1 = ((intptr_t) by1 < r->yhi ? (intptr_t) by1 - 1 : r->yhi - 1) >> 3, tx0 = (intptr_t) bx0 >> 3, tx1 = (intptr_t) (bx1 - 1) >> 3;
 for (intptr_t ty = rz_own(r, (intptr_t) by0) >> 3; ty <= ty1; ty++)
  for (intptr_t tx = tx0; tx <= tx1; tx++) if (r->tz[ty * r->TW + tx] > zn) return 1;
 return 0; }

// glass: what is there through its tint, its sheen on it; bare, its tint kept
love_noinline static void rz_glass(int32_t *o, flo_t const *c, flo_t const *tint) {
 int32_t const q = *o, v = q <= -rz_vb ? (-rz_vb - q) & 0xffffff : 0xffffff, sh = q <= -rz_vb ? ((-rz_vb - q) >> 24) * 4 : 0;
 if (q >= 0) *o = (int32_t) (rz_ch((flo_t) (q >> 16 & 255) * tint[0] + c[0], 0) << 16 | rz_ch((flo_t) (q >> 8 & 255) * tint[1] + c[1], 0) << 8
                             | rz_ch((flo_t) (q & 255) * tint[2] + c[2], 0));
 else if (q == -1 || q <= -rz_vb)
  *o = -rz_vb - (int32_t) (rz_ch((flo_t) (v >> 16 & 255) * tint[0], 0) << 16 | rz_ch((flo_t) (v >> 8 & 255) * tint[1], 0) << 8
                           | rz_ch((flo_t) (v & 255) * tint[2], 0)
                           | (rz_ch(((flo_t) sh * (tint[0] + tint[1] + tint[2]) + c[0] + c[1] + c[2]) / 3, 0) / 4) << 24); }
// a glow: onto what is there, the depth left as it was; bare, kept as -1 less it
love_noinline static void rz_glow(int32_t *o, flo_t const *c) {
 int32_t const q = *o, g = q >= 0 ? q : q <= -rz_vb ? 0 : -1 - q,
               s = (int32_t) (rz_ch(c[0] + (flo_t) (g >> 16 & 255), 0) << 16 | rz_ch(c[1] + (flo_t) (g >> 8 & 255), 0) << 8
                              | rz_ch(c[2] + (flo_t) (g & 255), 0));
 *o = q >= 0 ? s : -1 - s; }

// a triangle's planes and edges, and what a pixel asks of the frame, asked once
struct rz_plane {
 flo_t v0[2 + rz_na], vx[2 + rz_na], vy[2 + rz_na], x0f, y0f, fn, fs;
 int64_t ex[3], ey[3], ec[3];
 intptr_t x0, x1, y0, y1;
 int nk, persp, shade, zo; };

// the level of nlv where a pixel's step at u v crosses about a texel
static love_inline int rz_lod(flo_t const *vx, flo_t const *vy, int persp, int nlv, flo_t s, flo_t u, flo_t v) {
 int l = 0;
 flo_t const ux = (vx[2] - (persp ? u * vx[1] : 0)) * s, vxx = (vx[3] - (persp ? v * vx[1] : 0)) * s,
             uy = (vy[2] - (persp ? u * vy[1] : 0)) * s, vyy = (vy[3] - (persp ? v * vy[1] : 0)) * s;
 flo_t r2 = ux * ux + vxx * vxx, ry = uy * uy + vyy * vyy;
 r2 = ry > r2 ? ry : r2;
 while (r2 > 2 && l + 1 < nlv) r2 /= 4, l++;
 return l; }
// the texel at u v, wrapped: by a mask where a side is a power of two
static love_inline intptr_t rz_fetch(struct rz_tex const *tx, flo_t u, flo_t v) {
 intptr_t iu = rz_ifloor(u), iv = rz_ifloor(v);
 if (tx->mw) iu &= tx->mw;
 else if ((uintptr_t) iu >= (uintptr_t) tx->w) iu %= tx->w, iu += iu < 0 ? tx->w : 0;
 if (tx->mh) iv &= tx->mh;
 else if ((uintptr_t) iv >= (uintptr_t) tx->h) iv %= tx->h, iv += iv < 0 ? tx->h : 0;
 return tx->px[iv * tx->w + iu]; }

// a pixel's channels, each 0..255 as it rounds
static love_inline int32_t rz_rgb(flo_t r, flo_t g, flo_t b) { return (int32_t) (rz_ch(r, 0) << 16 | rz_ch(g, 0) << 8 | rz_ch(b, 0)); }

// one row of a triangle: its run inside all three edges, each pixel shaded
love_noinline static void rz_row(struct rz *r, struct rz_plane const *t, struct rz_tex const *lv, int nlv, intptr_t y) {
 flo_t const *const v0 = t->v0, *const vx = t->vx, *const vy = t->vy, x0f = t->x0f, y0f = t->y0f, fn = t->fn, fs = t->fs, *const fog = r->fog;
 int64_t const *const ex = t->ex, *const ey = t->ey, *const ec = t->ec;
 intptr_t const x0 = t->x0, x1 = t->x1;
 int const nk = t->nk, persp = t->persp, shade = t->shade, zo = t->zo;
 int const cls = r->cls, gzp = r->gzp, dith = (r->flags & rz_dither) != 0, under = r->flags & rz_under, edge = !nlv && (r->flags & rz_edge);
 intptr_t const glass = r->glass, add = r->add;
 flo_t const tone = r->tone, *const u8 = r->u8, *const tl = r->tl;
 // the row's run inside all three edges, found by exact division: the box outside is never walked
 intptr_t xs = x0, xe = x1;
 for (int i = 0; i < 3; i++) {
  int64_t const c = ec[i] + ey[i] * (int64_t) y;
  if (ex[i] > 0) { int64_t const m = c >= 0 ? 0 : (-c + ex[i] - 1) / ex[i]; xs = m > xs ? (intptr_t) m : xs; }
  else if (ex[i] < 0) { int64_t const m = c < 0 ? 0 : c / -ex[i] + 1; xe = m < xe ? (intptr_t) m : xe; }
  else if (c < 0) xe = xs; }
 if (xs >= xe) return;
 flo_t const py = (flo_t) y + (flo_t) 0.5, px0 = (flo_t) xs + (flo_t) 0.5;
 flo_t a[2 + rz_na];
 for (int k = 0; k < 2 + rz_na; k++) a[k] = v0[k] + vx[k] * (px0 - x0f) + vy[k] * (py - y0f);
 int L = 0, lq = 0;   // the texture's level, asked again every eighth pixel, and its texels one of the first's
 flo_t us = 1, e[3] = { 1, 0, 0 };   // ..as that pixel has it, hidden or not, by the first shown of its eight
 int32_t *o = r->out + y * r->W;
 float *dz = r->depth + y * r->W, *gz = r->gz ? r->gz + y * r->W : 0;
 flo_t *td = r->tz + r->TW * r->TH + (y >> 3) * r->TW;
 if (zo) {   // a depth alone: its one plane walked, nothing shaded
  flo_t za = a[0];
  flo_t const zx = vx[0];
  for (intptr_t x = xs; x < xe; x++, za += zx) {
   float const z = (float) za;
   if (!(za >= -1 && za <= 1)) continue;
   if (gzp) { if (z < gz[x]) gz[x] = z; }
   else if (z < dz[x] && !(under && o[x] >= 0) && (!cls || (cls == 1 ? gz && z > gz[x] : !gz || z < gz[x])))
    dz[x] = z, td[x >> 3] = 1; }
  return; }
 int const plain = !under && !cls && !glass && !add && !fs && !(tone > 0) && !dith && !shade && !edge;   // none of those asked a pixel
 if (plain && !nlv) {
  for (intptr_t x = xs; x < xe; x++) {
   float const z = (float) a[0];
   if (a[0] >= -1 && a[0] <= 1 && z < dz[x]) {
    flo_t const s = persp ? 1 / a[1] : 1;
    o[x] = rz_rgb((a[4] + a[7]) * s * 255, (a[5] + a[8]) * s * 255, (a[6] + a[9]) * s * 255), dz[x] = z, td[x >> 3] = 1; }
   for (int k = 0; k < 7; k++) a[k] += vx[k];
   if (nk > 7) for (int k = 7; k < 10; k++) a[k] += vx[k];
   if (nk > 10) for (int k = 10; k < 2 + rz_na; k++) a[k] += vx[k]; }
  return; }
 if (plain) {
  for (intptr_t x = xs; x < xe; x++) {
   float const z = (float) a[0];
   if (nlv > 1 && !((x - xs) & 7)) e[0] = a[1], e[1] = a[2], e[2] = a[3], lq = 1;
   if (a[0] >= -1 && a[0] <= 1 && z < dz[x]) {
    flo_t const s = persp ? 1 / a[1] : 1, u = a[2] * s, v = a[3] * s;
    if (lq) {
     flo_t const s0 = !((x - xs) & 7) ? s : persp ? 1 / e[0] : 1;
     L = rz_lod(vx, vy, persp, nlv, s0, e[1] * s0, e[2] * s0), us = (flo_t) 1 / (flo_t) ((intptr_t) 1 << L), lq = 0; }
    intptr_t const t = rz_fetch(lv + L, u * us, v * us);
    if (t >= 0)
     o[x] = rz_rgb((a[4] + a[7]) * s * 255 * u8[t >> 16 & 255], (a[5] + a[8]) * s * 255 * u8[t >> 8 & 255],
                   (a[6] + a[9]) * s * 255 * u8[t & 255]), dz[x] = z, td[x >> 3] = 1; }
   for (int k = 0; k < 7; k++) a[k] += vx[k];
   if (nk > 7) for (int k = 7; k < 10; k++) a[k] += vx[k];
   if (nk > 10) for (int k = 10; k < 2 + rz_na; k++) a[k] += vx[k]; }
  return; }
 for (intptr_t x = xs; x < xe; x++) {
  float const z = (float) a[0];
  if (nlv > 1 && !((x - xs) & 7)) e[0] = a[1], e[1] = a[2], e[2] = a[3], lq = 1;
  if (a[0] >= -1 && a[0] <= 1   // inside all three edges: the run is exact
      && z < dz[x] && !(under && o[x] >= 0) && (!cls || (cls == 1 ? gz && z > gz[x] : !gz || z < gz[x]))) {
  flo_t const w = 1 / a[1], s = persp ? w : 1,
              sun = shade ? rz_moon(r, a[10] * s, a[11] * s, a[12] * s, rz_vis(r, a[10] * s, a[11] * s, a[12] * s)) : edge ? rz_unit((flo_t) 0.5 + a[2] * s) : 1;
  flo_t c[3] = { (a[4] + a[7] * sun) * s * 255, (a[5] + a[8] * sun) * s * 255, (a[6] + a[9] * sun) * s * 255 };
  int hole = 0;
  flo_t tint[3] = { 1, 1, 1 };
  if (nlv) {
   flo_t const u = a[2] * s, v = a[3] * s;
   if (lq) {
    flo_t const s0 = !((x - xs) & 7) ? s : persp ? 1 / e[0] : 1;
    L = rz_lod(vx, vy, persp, nlv, s0, e[1] * s0, e[2] * s0), us = (flo_t) 1 / (flo_t) ((intptr_t) 1 << L), lq = 0; }
   intptr_t const t = rz_fetch(lv + L, u * us, v * us);
   if (t < 0) hole = 1;
   else if (glass) tint[0] = u8[t >> 16 & 255], tint[1] = u8[t >> 8 & 255], tint[2] = u8[t & 255];
   else c[0] *= u8[t >> 16 & 255], c[1] *= u8[t >> 8 & 255], c[2] *= u8[t & 255]; }
  if (!hole) {
   if (fs) {   // glass fades clear, what is behind it fogged already
    flo_t f = (w - fn) * fs;
    f = f < 0 ? 0 : f > 1 ? 1 : f;
    for (int k = 0; k < 3; k++)
     if (glass) c[k] -= c[k] * f, tint[k] += (1 - tint[k]) * f;
     else if (add) c[k] -= c[k] * f;   // a glow fades to nothing, the fog behind it already there
     else c[k] += (fog[k] - c[k]) * f; }
   if (tone > 0) for (int k = 0; k < 3; k++) {
    flo_t const x = tone * c[k] * (flo_t) 0.12549019607843137;
    intptr_t const i = x <= 0 ? 0 : x >= rz_tn ? rz_tn : (intptr_t) x;
    flo_t const f = x <= 0 ? 0 : x - (flo_t) i;
    c[k] = tl[i] + (tl[i + 1] - tl[i]) * (f > 1 ? 1 : f); }
   int const d = dith ? rz_bayer[(y & 3) * 4 + (x & 3)] : 0;
   if (glass) rz_glass(o + x, c, tint);
   else if (add) {
    flo_t const *e = r->eye, n = e[6], fa = e[7], ndc = dz[x];
    if (fa > n && ndc > -1 && ndc < 1) {   // ..less as what is behind it comes near
     flo_t f = (2 * n * fa / (fa + n - ndc * (fa - n)) - w + e[8]) / e[9];
     f = f < 0 ? 0 : f > 1 ? 1 : f;
     for (int k = 0; k < 3; k++) c[k] *= f; }
    if (r->rq > 0) {   // ..and a round one falls from its middle to none at its rim
     flo_t const u = a[2] * s, v = a[3] * s, q = 1 - (u * u + v * v) * r->rq, f = q > 0 ? q * q * q * q : 0;
     for (int k = 0; k < 3; k++) c[k] *= f; }
    rz_glow(o + x, c); }
   else {   // ..and drawn under, onto a glow kept there, or through a tint
    int32_t const q = o[x], g = under && q < -1 && q > -rz_vb ? -1 - q : 0;
    if (under && q <= -rz_vb) {
     int32_t const v = -rz_vb - q;
     for (int k = 0; k < 3; k++) c[k] = c[k] * (flo_t) (v >> (16 - 8 * k) & 255) / 255 + (flo_t) ((v >> 24) * 4); }
    o[x] = (int32_t) (rz_ch(c[0] + (flo_t) (g >> 16 & 255), d) << 16 | rz_ch(c[1] + (flo_t) (g >> 8 & 255), d) << 8
                      | rz_ch(c[2] + (flo_t) (g & 255), d)), dz[x] = z, td[x >> 3] = 1; } } }
  for (int k = 0; k < 7; k++) a[k] += vx[k];
  if (nk > 7) for (int k = 7; k < 10; k++) a[k] += vx[k];
  if (nk > 10) for (int k = 10; k < 2 + rz_na; k++) a[k] += vx[k]; } }

// the attribute planes: value at p0, step a pixel right, step a row down
love_noinline static void rz_planes(struct rz_plane *t, struct rz_v const *p0, struct rz_v const *p1, struct rz_v const *p2,
                                    flo_t dx1, flo_t dy1, flo_t dx2, flo_t dy2, flo_t Af) {
 int const persp = t->persp;
 flo_t *const v0 = t->v0, *const vx = t->vx, *const vy = t->vy, e1[2 + rz_na], e2[2 + rz_na];
 v0[0] = p0->z, e1[0] = p1->z, e2[0] = p2->z;
 v0[1] = 1 / p0->w, e1[1] = 1 / p1->w, e2[1] = 1 / p2->w;
 for (int k = 0; k < rz_na; k++)
  v0[2 + k] = p0->a[k] * (persp ? v0[1] : 1),
  e1[2 + k] = p1->a[k] * (persp ? e1[1] : 1),
  e2[2 + k] = p2->a[k] * (persp ? e2[1] : 1);
 for (int k = 0; k < 2 + rz_na; k++) {
  flo_t const d1 = e1[k] - v0[k], d2 = e2[k] - v0[k];
  vx[k] = (d1 * dy2 - d2 * dy1) / Af, vy[k] = (d2 * dx1 - d1 * dx2) / Af; } }

// edge i runs P[i] to P[i+1] and is above 0 on the inside; a top or a left edge owns the
// pixels on it, the rest lose them by the bias of one
love_noinline static void rz_edges(struct rz_plane *t, intptr_t const *X, intptr_t const *Y) {
 for (int i = 0; i < 3; i++) {
  int const j = (i + 1) % 3;
  intptr_t const dx = X[j] - X[i], dy = Y[j] - Y[i];
  t->ex[i] = (int64_t) -dy * 16, t->ey[i] = (int64_t) dx * 16;
  t->ec[i] = (int64_t) dx * (8 - Y[i]) - (int64_t) dy * (8 - X[i]) - (dy < 0 || (dy == 0 && dx > 0) ? 0 : 1); } }

// a screen triangle's plane, edges exact in sixteenths so a shared edge's pixels fall to one
// side, riders over w unless affine; 0 if it draws nothing
love_noinline static int rz_setup(struct rz *r, struct rz_plane *t, struct rz_v const *p0, struct rz_v const *p1, struct rz_v const *p2) {
 struct rz_v const *P[3] = { p0, p1, p2 };
 intptr_t X[3], Y[3];
 for (int i = 0; i < 3; i++)
  X[i] = (intptr_t) love_floor(P[i]->x * 16 + (flo_t) 0.5), Y[i] = (intptr_t) love_floor(P[i]->y * 16 + (flo_t) 0.5);   // in the guard band: a word
 int64_t A = (int64_t) (X[1] - X[0]) * (Y[2] - Y[0]) - (int64_t) (X[2] - X[0]) * (Y[1] - Y[0]);
 if (A == 0) return 0;
 if (A > 0 && (r->flags & rz_cull)) return 0;   // anticlockwise in gl's y-up faces the eye,
 if (A < 0) {                                  // and is clockwise on the screen's y-down
  struct rz_v const *t = P[1]; P[1] = P[2], P[2] = t;
  intptr_t u = X[1]; X[1] = X[2], X[2] = u;
  u = Y[1], Y[1] = Y[2], Y[2] = u, A = -A; }
 p0 = P[0], p1 = P[1], p2 = P[2];
 // the pixels whose centres the box holds: none, and done before any plane
 intptr_t xa = X[0], xb = X[0], ya = Y[0], yb = Y[0];
 for (int i = 1; i < 3; i++)
  xa = X[i] < xa ? X[i] : xa, xb = X[i] > xb ? X[i] : xb,
  ya = Y[i] < ya ? Y[i] : ya, yb = Y[i] > yb ? Y[i] : yb;
 intptr_t bx0 = (xa + 7) >> 4, bx1 = (xb + 8) >> 4, by0 = (ya + 7) >> 4, by1 = (yb + 8) >> 4;
 bx0 = bx0 < 0 ? 0 : bx0, by0 = by0 < 0 ? 0 : by0;
 bx1 = bx1 > r->W ? r->W : bx1, by1 = by1 > r->H ? r->H : by1;
 if (bx0 >= bx1 || by0 >= by1 || rz_own(r, (intptr_t) by0) >= (intptr_t) by1) return 0;   // ..or none of them this worker's
 { // ..or behind all that is drawn on every tile it covers, as near as its nearest corner
  flo_t const zn = p0->z < p1->z ? (p0->z < p2->z ? p0->z : p2->z) : (p1->z < p2->z ? p1->z : p2->z);
  intptr_t const ty1 = ((intptr_t) by1 < r->yhi ? (intptr_t) by1 - 1 : r->yhi - 1) >> 3, tx0 = (intptr_t) bx0 >> 3, tx1 = (intptr_t) (bx1 - 1) >> 3;
  intptr_t const ty0 = rz_own(r, (intptr_t) by0) >> 3;
  int seen = 0;
  for (intptr_t ty = ty0; ty <= ty1 && !seen; ty++)
   for (intptr_t tx = tx0; tx <= tx1 && !seen; tx++) seen = r->tz[ty * r->TW + tx] > zn;
  if (!seen) return 0;
  r->bx0 = tx0 < r->bx0 ? tx0 : r->bx0, r->bx1 = tx1 > r->bx1 ? tx1 : r->bx1,
  r->by0 = ty0 < r->by0 ? ty0 : r->by0, r->by1 = ty1 > r->by1 ? ty1 : r->by1; }
 flo_t const x0f = (flo_t) (intptr_t) X[0] / 16, y0f = (flo_t) (intptr_t) Y[0] / 16,
             dx1 = (flo_t) (intptr_t) (X[1] - X[0]) / 16, dy1 = (flo_t) (intptr_t) (Y[1] - Y[0]) / 16,
             dx2 = (flo_t) (intptr_t) (X[2] - X[0]) / 16, dy2 = (flo_t) (intptr_t) (Y[2] - Y[0]) / 16, Af = (flo_t) A / 256;
 t->persp = !(r->flags & rz_affine);
 rz_planes(t, p0, p1, p2, dx1, dy1, dx2, dy2, Af);
 rz_edges(t, X, Y);
 flo_t const fn = r->fog[3], ff = r->fog[4];
 t->x0f = x0f, t->y0f = y0f, t->x0 = (intptr_t) bx0, t->x1 = (intptr_t) bx1, t->y0 = (intptr_t) by0, t->y1 = (intptr_t) by1;
 t->fn = fn, t->fs = ff > fn ? 1 / (ff - fn) : 0;
 int lit = 0;   // the sun's view is asked only where some of the sun falls
 for (int i = 0; i < 3; i++) lit |= P[i]->a[5] != 0 || P[i]->a[6] != 0 || P[i]->a[7] != 0;
 t->shade = lit && r->sm;
 // ..and a pixel steps only the planes it reads: a depth alone, its own
 t->zo = r->gzp || (r->flags & rz_depth);
 t->nk = t->shade ? 2 + rz_na : lit ? 10 : 7;
 return 1; }

// one screen triangle, set up before its rows, so no row stands on the setup's frame
static void rz_tri(struct rz *r, struct rz_v const *p0, struct rz_v const *p1, struct rz_v const *p2,
                   struct rz_tex const *lv, int nlv) {
 struct rz_plane t;
 if (!rz_setup(r, &t, p0, p1, p2)) return;
 for (intptr_t y = rz_own(r, t.y0); y < t.y1; y = rz_own(r, y + 1)) rz_row(r, &t, lv, nlv, y); }

// clip space to pixels into v's place, its w and riders left; snapped to whole ones on request
static love_inline void rz_place(struct rz const *r, flo_t x, flo_t y, flo_t z, flo_t w, struct rz_v *v) {
 flo_t const q = 1 / w;
 x = (x * q * (flo_t) 0.5 + (flo_t) 0.5) * (flo_t) r->W, y = ((flo_t) 0.5 - y * q * (flo_t) 0.5) * (flo_t) r->H;
 if (r->flags & rz_snap) x = love_floor(x + (flo_t) 0.5), y = love_floor(y + (flo_t) 0.5);
 v->x = x, v->y = y, v->z = z * q; }
static love_inline void rz_project(struct rz const *r, struct rz_v *v) { rz_place(r, v->x, v->y, v->z, v->w, v); }

static struct rz_v rz_lerp(struct rz_v const *a, struct rz_v const *b, flo_t t) {
 struct rz_v o;
 o.x = a->x + (b->x - a->x) * t, o.y = a->y + (b->y - a->y) * t;
 o.z = a->z + (b->z - a->z) * t, o.w = a->w + (b->w - a->w) * t;
 for (int k = 0; k < rz_na; k++) o.a[k] = a->a[k] + (b->a[k] - a->a[k]) * t;
 return o; }

// cut planes, d = (x y z w) . p >= 0: near, and a guard band that keeps sixteenths in an int64
#define rz_guard 64
#define rz_side_max ((intptr_t) 1 << 20)   // a frame's side: the edge sums, near 2^21 side^2, stay in reach
static flo_t rz_side(struct rz_v const *v, int k) {
 switch (k) {
  case 0: return v->z + v->w;
  case 1: return rz_guard * v->w - v->x;
  case 2: return rz_guard * v->w + v->x;
  case 3: return rz_guard * v->w - v->y;
  default: return rz_guard * v->w + v->y; } }

// a batch's vertices through the view and the sun's, once each, into pv: outside planes as
// bits, 64 once inside every cut, then its screen row
static void rz_verts(struct rz const *r, struct tray *vt, intptr_t nv, flo_t *pv, int bb) {
 flo_t const *m = r->m, *l = r->lm, *e = r->eye;
 for (intptr_t i = 0; i < nv; i++) {
  uintptr_t const b = (uintptr_t) (i * r->stride);
  flo_t const su = bb ? rz_num(vt, b + 3) : 0, sv = bb ? rz_num(vt, b + 4) : 0,
              X = rz_num(vt, b) + su * e[0] + sv * e[3], Y = rz_num(vt, b + 1) + su * e[1] + sv * e[4], Z = rz_num(vt, b + 2) + su * e[2] + sv * e[5];
  flo_t *o = pv + rz_pv * i;
  flo_t const x = m[0] * X + m[1] * Y + m[2] * Z + m[3], y = m[4] * X + m[5] * Y + m[6] * Z + m[7],
              z = m[8] * X + m[9] * Y + m[10] * Z + m[11], w = m[12] * X + m[13] * Y + m[14] * Z + m[15];
  o[0] = x, o[1] = y, o[2] = z, o[3] = w;
  o[4] = l[0] * X + l[1] * Y + l[2] * Z + l[3];
  o[5] = l[4] * X + l[5] * Y + l[6] * Z + l[7];
  o[6] = l[8] * X + l[9] * Y + l[10] * Z + l[11];
  struct rz_v const v = { .x = x, .y = y, .z = z, .w = w };
  int in = w > 0;
  for (int k = 0; k < 5; k++) in &= rz_side(&v, k) >= 0;
  o[7] = (flo_t) ((x < -w) | (x > w) << 1 | (y < -w) << 2 | (y > w) << 3 | (z < -w) << 4 | (z > w) << 5 | in << 6);
  o[8] = in ? ((flo_t) 0.5 - y / w * (flo_t) 0.5) * (flo_t) r->H : 0; } }

// one triangle of the list: its vertices from rz_verts, cut at the planes, then a fan
static void rz_draw(struct rz *r, struct tray *vt, intptr_t const ix[3], struct rz_tex const *lv, int nlv) {
 flo_t const *P[3] = { r->pv + rz_pv * ix[0], r->pv + rz_pv * ix[1], r->pv + rz_pv * ix[2] };
 int const o0 = (int) P[0][7], o1 = (int) P[1][7], o2 = (int) P[2][7];
 if (o0 & o1 & o2 & 63) return;   // all outside one plane
 if (r->nth > 1 && o0 & o1 & o2 & 64) {   // ..or, uncut, on no row of this worker's, a row's slack either side
  flo_t lo = P[0][8], hi = P[0][8];
  for (int i = 1; i < 3; i++) lo = P[i][8] < lo ? P[i][8] : lo, hi = P[i][8] > hi ? P[i][8] : hi;
  intptr_t const y0 = lo > 1 ? (intptr_t) lo - 1 : 0;
  if ((flo_t) rz_own(r, y0) > hi + 1) return; }
 struct rz_v p[8], q[8];
 for (int i = 0; i < 3; i++) p[i].x = P[i][0], p[i].y = P[i][1], p[i].z = P[i][2], p[i].w = P[i][3];
 // a triangle inside every plane passes the cuts unchanged, so it skips them, and is turned
 // away on its places before its riders are read
 int n = 3, in = (o0 & o1 & o2 & 64) != 0;
 if (in) {
  struct rz_v s[3];
  for (int i = 0; i < 3; i++) rz_place(r, P[i][0], P[i][1], P[i][2], P[i][3], s + i);
  struct rz_v const *const S[3] = { s, s + 1, s + 2 };
  if (!rz_may(r, S)) return; }
 flo_t const *vd = vt->type == love_R ? tray_data(vt) : 0;
 int const na = r->stride - 3 < 8 ? (int) r->stride - 3 : 8;
 for (int i = 0; i < 3; i++) {
  uintptr_t const b = (uintptr_t) (ix[i] * r->stride) + 3;
  for (int k = 0; k < 8; k++) p[i].a[k] = k >= na ? 0 : vd ? vd[b + (uintptr_t) k] : rz_num(vt, b + (uintptr_t) k);
  p[i].a[8] = P[i][4], p[i].a[9] = P[i][5], p[i].a[10] = P[i][6]; }
 for (int k = 0; k < 5 && n >= 3 && !in; k++) {
  int m = 0;
  for (int i = 0; i < n; i++) {
   struct rz_v const *a = p + i, *b = p + (i + 1) % n;
   flo_t const da = rz_side(a, k), db = rz_side(b, k);
   if (da >= 0) q[m++] = *a;
   if ((da >= 0) != (db >= 0)) q[m++] = rz_lerp(a, b, da / (da - db)); }
  for (int i = 0; i < m; i++) p[i] = q[i];
  n = m; }
 if (n < 3) return;
 for (int i = 0; i < n; i++) {
  if (p[i].w <= 0) return;
  rz_project(r, p + i); }
 for (int i = 1; i + 1 < n; i++) rz_tri(r, p, p + i, p + i + 1, lv, nlv); }

static flo_t rz_opt(word o, uintptr_t i, flo_t d) {
 return galaxyp(o) && i < tray_nelem(tray(o)) ? tray_get_flo(tray(o), i) : d; }

// a batch's verts, a numeric tray or a vat's; else 0
static struct tray *rz_vt(word v) { struct tray *t = tray_of(v); return t && t->type != love_O ? t : 0; }

// a batch: verts and tris both trays, or lists of them pairwise
static int rz_ok(word v, word t, uintptr_t st) {
 return rz_vt(v) && galaxyp(t) && !(tray_nelem(rz_vt(v)) % st) && !(tray_nelem(tray(t)) % 4); }

static int rz_batches(word v, word t, uintptr_t st) {
 if (rz_ok(v, t, st)) return 1;
 for (; chainp(v) && chainp(t); v = B(v), t = B(t)) if (!rz_ok(A(v), A(t), st)) return 0;
 return v == ZeroPoint && t == ZeroPoint; }

// the tiles of this worker's rows drawn on since last, each its farthest depth again; only
// the box they fall in is walked
static void rz_tiles(struct rz *r) {
 intptr_t const TW = r->TW, TH = r->TH, W = r->W, H = r->H, yhi = r->yhi, tx1 = r->bx1, ty1 = r->by1;
 flo_t *const tz = r->tz, *const td = tz + TW * TH;
 float const *const dp = r->depth;
 intptr_t const own = rz_own(r, 0) >> 3;
 for (intptr_t ty = r->by0 > own ? r->by0 : own; ty <= ty1 && ty < TH && ty * 8 < yhi; ty++)
  for (intptr_t tx = r->bx0; tx <= tx1; tx++) {
   if (!td[ty * TW + tx]) continue;
   td[ty * TW + tx] = 0;
   flo_t m = -2;
   intptr_t const x1 = tx * 8 + 8 < W ? tx * 8 + 8 : W, y1 = ty * 8 + 8 < H ? ty * 8 + 8 : H;
   for (intptr_t y = ty * 8; y < y1; y++) {
    float const *const row = dp + y * W;
    for (intptr_t x = tx * 8; x < x1; x++) { flo_t const d = row[x]; m = d > m ? d : m; } }
   tz[ty * TW + tx] = m; }
 r->bx0 = TW, r->bx1 = -1, r->by0 = TH, r->by1 = -1; }

static void rz_batch(struct rz *r, struct tray *vt, struct tray *tt, word texs) {
 intptr_t const nv = (intptr_t) tray_nelem(vt) / r->stride;
 uintptr_t const nt = tray_nelem(tt) / 4;
 intptr_t ct = -1;   // the texture the last triangle used, its levels still in r->lv
 intptr_t const *ti = tt->type == love_R ? 0 : tray_data(tt);   // ..the triangles as words, but a float tray's
 r->nlv = 0, r->add = 0, r->glass = 0, r->cls = 0, r->rq = 0;   // not the last batch's
 intptr_t const me = r->ylo / rz_band;
 for (uintptr_t i = 0; i < nt; i++) {
  if (r->bk && (r->bk[i] < 0 || r->bk[i] / rz_bk > me || r->bk[i] % rz_bk < me)) continue;   // none of this band's
  intptr_t const ix[3] = { ti ? ti[4 * i] : tray_get_int(tt, 4 * i), ti ? ti[4 * i + 1] : tray_get_int(tt, 4 * i + 1), ti ? ti[4 * i + 2] : tray_get_int(tt, 4 * i + 2) },
                 t0 = ti ? ti[4 * i + 3] : tray_get_int(tt, 4 * i + 3), lens = t0 <= -3 - rz_cb, c = t0 >= rz_cb - 1 ? (t0 + 1) / rz_cb : 0,
                 t = lens ? t0 + rz_cb : c ? (t0 + 1) % rz_cb - 1 : t0;
  if (ix[0] < 0 || ix[1] < 0 || ix[2] < 0 || ix[0] >= nv || ix[1] >= nv || ix[2] >= nv) continue;
  if (r->gzp && !lens) continue;   // the lens pass: only the lenses
  int const rg = t > rz_rg && t < rz_rg + 1000000;
  if (t0 != ct) ct = t0, r->cls = (int) c, r->glass = t <= -3, r->add = t == -2 || rg,
                r->rq = rg ? (flo_t) 1e6 / (flo_t) ((t - rz_rg) * (t - rz_rg)) : 0,
                r->nlv = r->gzp || rg ? 0 : rz_levels(texs, r->glass ? -3 - t : t, r->lv);
  rz_draw(r, vt, ix, r->lv, r->nlv);
  if ((i & 255) == 255) rz_tiles(r); }
 rz_tiles(r); }

// whether the eye turns a batch to face it: one with a glow alone, when it is given
static int rz_faces(struct rz const *r, struct tray *tt) {
 uintptr_t const nt = tray_nelem(tt) / 4;
 if (!(r->eye[7] > r->eye[6]) || !nt) return 0;
 for (uintptr_t i = 0; i < nt; i++) { intptr_t const t = tray_get_int(tt, 4 * i + 3); if (t != -2 && !(t > rz_rg && t < rz_rg + 1000000)) return 0; }
 return 1; }

// each batch's vertices put through, one after another in pv
static void rz_prep(struct rz const *r) {
 flo_t *pv = r->pv;
 if (rz_vt(r->vs)) rz_verts(r, rz_vt(r->vs), (intptr_t) tray_nelem(rz_vt(r->vs)) / r->stride, pv, rz_faces(r, tray(r->ts)));
 else for (word v = r->vs, t = r->ts; chainp(v); v = B(v), t = B(t)) {
  intptr_t const nv = (intptr_t) tray_nelem(rz_vt(A(v))) / r->stride;
  rz_verts(r, rz_vt(A(v)), nv, pv, rz_faces(r, tray(A(t)))), pv += rz_pv * nv; } }

// a worker's share of the frame: its rows laid with the ground, then every batch drawn on them,
// then laid out a word a pixel. drawn under, a pixel not bare stands nearest of all, so a tile
// with none bare turns every triangle away before its rows are walked
static void rz_run(struct rz *r) {
 int const bt = galaxyp(r->base) && tray_nelem(tray(r->base)) >= (uintptr_t) (r->W * r->H), under = (r->flags & rz_under) != 0;
 intptr_t const bc = charmp(r->base) ? getcharm(r->base) : 0;
 intptr_t const W = r->W, H = r->H, cw = r->cw, ch = r->ch;
 int32_t *const out = r->out;
 float *const depth = r->depth;
 intptr_t const *const cc = r->cc;
 flo_t const *const cd = r->cd;
 struct tray *const bv = bt ? tray(r->base) : 0;
 for (intptr_t y = rz_own(r, 0); y < H; y = rz_own(r, y + 1)) {
  intptr_t const cj = cc ? y * ch / H * cw : 0;
  for (intptr_t x = 0, i = y * W; x < W; x++, i++) {
   int32_t o = (int32_t) (bv ? tray_get_int(bv, (uintptr_t) i) : bc);
   float d = 2;
   if (cc) {
    intptr_t const j = cj + x * cw / W;
    if (cd[j] < 2) o = (int32_t) cc[j], d = (float) cd[j]; }
   if (under && o >= 0) d = -2;
   out[i] = o, depth[i] = d; } }
 int const laid = under || r->cc;   // ..the tiles' farthest asked of what was laid, else all far
 r->bx0 = 0, r->bx1 = r->TW - 1, r->by0 = 0, r->by1 = r->TH - 1;
 for (intptr_t ty = rz_own(r, 0) >> 3; ty < r->TH && ty * 8 < r->yhi; ty++)
  for (intptr_t tx = 0; tx < r->TW; tx++) r->tz[ty * r->TW + tx] = 2, r->tz[r->TW * r->TH + ty * r->TW + tx] = laid;
 if (laid) rz_tiles(r);
 flo_t *const pv = r->pv;
 intptr_t *const bk = r->bk;
 // ..seen, the glass's depths first, alone, then everything
 float *const gz = r->gz;
 if (gz) for (intptr_t y = rz_own(r, 0); y < H; y = rz_own(r, y + 1))
  for (intptr_t i = y * W, e = i + W; i < e; i++) gz[i] = 2;
 for (r->gzp = r->gz != 0; r->gzp >= 0; r->gzp--) {
  if (rz_vt(r->vs)) rz_batch(r, rz_vt(r->vs), tray(r->ts), r->tx);
  else for (word v = r->vs, t = r->ts; chainp(v); v = B(v), t = B(t))
   rz_batch(r, rz_vt(A(v)), tray(A(t)), r->tx), r->pv += rz_pv * (intptr_t) tray_nelem(rz_vt(A(v))) / r->stride,
  r->bk = r->bk ? r->bk + tray_nelem(tray(A(t))) / 4 : 0;
  r->pv = pv, r->bk = bk; }
 r->gzp = 0;
 flo_t *const fa = r->flags & rz_depth ? r->ans : 0;
 intptr_t *const ia = r->ans;
 for (intptr_t y = rz_own(r, 0); y < H; y = rz_own(r, y + 1))
  if (fa) for (intptr_t i = y * W, e = i + W; i < e; i++) fa[i] = depth[i] < -1 ? 2 : (flo_t) depth[i];
  else for (intptr_t i = y * W, e = i + W; i < e; i++) ia[i] = out[i]; }

// each triangle's bands, as rz_draw would keep it: none outside one plane, else the rows its
// vertices fall on a row's slack either side, or every band where it is cut
static void rz_bin(struct rz const *r, struct tray *vt, struct tray *tt, flo_t const *pv, intptr_t *bk, intptr_t nb) {
 uintptr_t const nt = tray_nelem(tt) / 4;
 intptr_t const nv = (intptr_t) tray_nelem(vt) / r->stride;
 for (uintptr_t i = 0; i < nt; i++) {
  intptr_t const a = tray_get_int(tt, 4 * i), b = tray_get_int(tt, 4 * i + 1), c = tray_get_int(tt, 4 * i + 2);
  bk[i] = nb - 1;   // every band: a bad index is rz_batch's to turn away, a cut one rz_draw's
  if (a < 0 || b < 0 || c < 0 || a >= nv || b >= nv || c >= nv) continue;
  flo_t const *P[3] = { pv + rz_pv * a, pv + rz_pv * b, pv + rz_pv * c };
  int const o0 = (int) P[0][7], o1 = (int) P[1][7], o2 = (int) P[2][7];
  if (o0 & o1 & o2 & 63) { bk[i] = -1; continue; }
  if (!(o0 & o1 & o2 & 64)) continue;
  flo_t lo = P[0][8], hi = P[0][8];
  for (int k = 1; k < 3; k++) lo = P[k][8] < lo ? P[k][8] : lo, hi = P[k][8] > hi ? P[k][8] : hi;
  intptr_t const y0 = lo > 1 ? (intptr_t) lo - 1 : 0, y1 = hi + 1 < (flo_t) r->H ? (intptr_t) (hi + 1) : r->H - 1,
                 b0 = y0 / rz_band < nb ? y0 / rz_band : nb - 1, b1 = y1 / rz_band;
  bk[i] = b0 * rz_bk + (b1 < b0 ? b0 : b1); } }

static void rz_bins(struct rz *r, intptr_t nb) {
 flo_t const *pv = r->pv;
 intptr_t *bk = r->bk;
 if (rz_vt(r->vs)) { rz_bin(r, rz_vt(r->vs), tray(r->ts), pv, bk, nb); return; }
 for (word v = r->vs, t = r->ts; chainp(v); v = B(v), t = B(t))
  rz_bin(r, rz_vt(A(v)), tray(A(t)), pv, bk, nb), pv += rz_pv * (intptr_t) tray_nelem(rz_vt(A(v))) / r->stride, bk += tray_nelem(tray(A(t))) / 4; }

// a band of rows, drawn on its own copy of the frame's state
static void rz_bandrun(void *c, intptr_t i) {
 struct rz w = *(struct rz const*) c;
 w.ylo = i * rz_band, w.yhi = w.ylo + rz_band < w.H ? w.ylo + rz_band : w.H;
 rz_run(&w); }
// the frame shared out in bands over the pool, its vertices put through first: a band writes
// only its own rows and reads only what facets was given, nothing the heap could move while
// they run. a frame too small to pay, or a width of one, is drawn whole
static void rz_share(struct g *g, struct rz *r) {
 rz_prep(r);
 intptr_t const nb = (r->H + rz_band - 1) / rz_band;
 if (r->W * r->H < rz_par || par_width(nb) < 2) { r->nth = 1, r->ylo = 0, r->yhi = r->H, r->bk = 0, rz_run(r); return; }
 r->nth = nb;
 if (r->bk) rz_bins(r, nb);
 par_run(nb, rz_bandrun, r); }

love_noinline static struct g *host_raster(struct g *g) {
 word *a = g->sp;
 // (facets w h base mat verts tris texs opts)
 uintptr_t const st = chainp(a[7]) ? 11 : 8;
 if (!(a[0] & a[1] & 1) || !galaxyp(a[3]) || tray_nelem(tray(a[3])) < 16 || !rz_batches(a[4], a[5], st)) {
  a[0] = ZeroPoint; return g; }
 intptr_t const W = getcharm(a[0]), H = getcharm(a[1]);
 if (W < 1 || H < 1 || W > rz_side_max || H > rz_side_max) { a[0] = ZeroPoint; return g; }
 uintptr_t nv = 0, nt = 0;   // the vertices and the triangles of all the batches
 if (rz_vt(a[4])) nv = tray_nelem(rz_vt(a[4])) / st, nt = tray_nelem(tray(a[5])) / 4;
 else for (word v = a[4], t = a[5]; chainp(v); v = B(v), t = B(t)) nv += tray_nelem(rz_vt(A(v))) / st, nt += tray_nelem(tray(A(t))) / 4;
 word const o0 = chainp(a[7]) ? A(a[7]) : a[7];
 intptr_t const fl = (intptr_t) rz_opt(o0, 5, 0),
                TW = (W + 7) / 8, TH = (H + 7) / 8;
 uintptr_t const fr1 = (fl & rz_flat) && !(fl & rz_depth) ? 1 : 2,   // the answer's rank
                 n = mulsat((uintptr_t) W, (uintptr_t) H),   // past every heap: have refuses it
                 sb = fl & rz_seen ? 12 : 8,   // a colour and a depth, four bytes each, and seen the glass's
                 fw = b2w(tray_bytes(fl & rz_depth ? love_R : love_Z, fr1, n)),
                 dw = b2w(tray_bytes(love_Z, 1, mulsat(n, sb) / sizeof(word))),
                 pw = b2w(tray_bytes(love_R, 1, rz_pv * nv + 1)),
                 tw = b2w(tray_bytes(love_R, 1, (uintptr_t) (2 * TW * TH))),
                 bw = b2w(tray_bytes(love_Z, 1, nt + 1)),
                 lw = b2w(tray_bytes(love_R, 1, rz_tn + 2 + 256));
 if (!ok(g = have(g, fw + dw + pw + tw + bw + lw))) return g;
 a = g->sp;
 struct tray *fr = ini_tray(bump(g, fw), fl & rz_depth ? love_R : love_Z, fr1), *sc = ini_tray(bump(g, dw), love_Z, 1),
             *pt = ini_tray(bump(g, pw), love_R, 1), *tt = ini_tray(bump(g, tw), love_R, 1), *bt = ini_tray(bump(g, bw), love_Z, 1),
             *lt = ini_tray(bump(g, lw), love_R, 1);
 pt->shape[0] = rz_pv * nv + 1, tt->shape[0] = (uintptr_t) (2 * TW * TH), bt->shape[0] = nt + 1, lt->shape[0] = rz_tn + 2 + 256;
 sc->shape[0] = mulsat(n, sb) / sizeof(word);
 if (fr1 == 2) fr->shape[0] = (uintptr_t) H, fr->shape[1] = (uintptr_t) W;
 else fr->shape[0] = n;
 struct rz r = { .W = W, .H = H, .stride = (intptr_t) st, .out = tray_data(sc), .depth = (float*) tray_data(sc) + n,
                 .gz = fl & rz_seen ? (float*) tray_data(sc) + 2 * n : 0, .ans = tray_data(fr), .pv = tray_data(pt),
                 .tz = tray_data(tt), .bk = tray_data(bt), .tl = tray_data(lt), .u8 = (flo_t*) tray_data(lt) + rz_tn + 2, .TW = TW, .TH = TH, .nth = 1, .yhi = H, .base = a[2], .vs = a[4], .ts = a[5], .tx = a[6] };
 // a smaller frame under it, and the ground under that
 word const b = a[2];
 if (chainp(b) && chainp(B(b)) && chainp(B(B(b)))) {
  word const cs = A(B(b)), ds = A(B(B(b)));
  r.base = A(b);
  if (galaxyp(cs) && galaxyp(ds) && tray(cs)->type == love_Z && tray(ds)->type == love_R && tray(ds)->rank == 2
      && tray_nelem(tray(cs)) == tray_nelem(tray(ds)) && tray(ds)->shape[1] <= (uintptr_t) W && tray(ds)->shape[0] <= (uintptr_t) H)
   r.cc = tray_data(tray(cs)), r.cd = tray_data(tray(ds)), r.cw = (intptr_t) tray(ds)->shape[1], r.ch = (intptr_t) tray(ds)->shape[0]; }
 // the opts, read after the allocation, which may move them
 word o = a[7], sv = ZeroPoint, sd = ZeroPoint;
 if (chainp(o)) {
  word const l = B(o);
  sv = chainp(l) ? A(l) : ZeroPoint, sd = chainp(l) && chainp(B(l)) ? A(B(l)) : ZeroPoint, o = A(o); }
 if (galaxyp(sv) && tray_nelem(tray(sv)) >= 16 && galaxyp(sd) && tray(sd)->rank == 2 && tray(sd)->type == love_R) {
  for (uintptr_t i = 0; i < 16; i++) r.lm[i] = tray_get_flo(tray(sv), i);
  r.sm = tray_data(tray(sd)), r.SH = (intptr_t) tray(sd)->shape[0], r.SW = (intptr_t) tray(sd)->shape[1]; }
 r.soft = rz_opt(o, 18, 0);
 r.spread = rz_opt(o, 19, 0);
 for (uintptr_t i = 0; i < 9; i++) r.sp[i] = rz_opt(o, 20 + i, 0);
 r.nb = (intptr_t) rz_opt(o, 29, 0), r.nb = r.nb < 0 ? 0 : r.nb > 4 ? 4 : r.nb;
 for (intptr_t i = 0; i < r.nb; i++) for (uintptr_t j = 0; j < 5; j++) r.bl[i][j] = rz_opt(o, 30 + 5 * (uintptr_t) i + j, 1);
 flo_t m[16];
 for (uintptr_t i = 0; i < 16; i++) m[i] = tray_get_flo(tray(a[3]), i);
 r.m = m;
 for (uintptr_t i = 0; i < 5; i++) r.fog[i] = rz_opt(o, i, 0);
 r.flags = (intptr_t) rz_opt(o, 5, 0), r.tone = rz_opt(o, 6, 0), r.bias = rz_opt(o, 7, 0);
 for (uintptr_t i = 0; i < 10; i++) r.eye[i] = rz_opt(o, 8 + i, 0);
 if (!(r.eye[9] > 0)) r.eye[6] = r.eye[7] = 0;
 for (int i = 0; i < 256; i++) r.u8[i] = (flo_t) i / 255;
 if (r.tone > 0) for (int i = 0; i < rz_tn + 2; i++)
  r.tl[i] = 255 * (1 - love_exp(-(flo_t) (i < rz_tn ? i : rz_tn) / 32));
 rz_share(g, &r);
 a[0] = word(fr);
 return g; }
static lvm(lvm_raster) { LvmCallp(g, 7, host_raster) }

// (frame-bytes f kind s): a frame of colours as bytes, each pixel an s by s square --
// kind 0 r g b, 1 b g r x (an xrgb word, little-endian), 2 the r g b in base64
static uintptr_t rz_out(struct tray *f, intptr_t kind, intptr_t s, uint8_t *o) {
 static char const abc[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
 uintptr_t const H = f->rank == 2 ? f->shape[0] : 1, W = f->rank == 2 ? f->shape[1] : f->shape[0],
                 per = kind == 1 ? 4 : 3, raw = W * H * per * (uintptr_t) (s * s);
 if (!o) return kind == 2 ? (raw + 2) / 3 * 4 : raw;
 uint32_t acc = 0, got = 0;
 uintptr_t at = 0;
 for (uintptr_t y = 0; y < H * (uintptr_t) s; y++)
  for (uintptr_t x = 0; x < W * (uintptr_t) s; x++) {
   uint32_t const c = (uint32_t) tray_get_int(f, y / (uintptr_t) s * W + x / (uintptr_t) s);
   uint8_t const b[4] = { (uint8_t) (c >> 16), (uint8_t) (c >> 8), (uint8_t) c, 0 },
                 x4[4] = { (uint8_t) c, (uint8_t) (c >> 8), (uint8_t) (c >> 16), 0 };
   for (uintptr_t k = 0; k < per; k++) {
    uint8_t const v = kind == 1 ? x4[k] : b[k];
    if (kind != 2) { o[at++] = v; continue; }
    acc = acc << 8 | v;
    if (++got == 3) {
     o[at++] = (uint8_t) abc[acc >> 18 & 63], o[at++] = (uint8_t) abc[acc >> 12 & 63];
     o[at++] = (uint8_t) abc[acc >> 6 & 63], o[at++] = (uint8_t) abc[acc & 63], acc = got = 0; } } }
 if (got) {
  acc <<= 8 * (3 - got);
  o[at++] = (uint8_t) abc[acc >> 18 & 63], o[at++] = (uint8_t) abc[acc >> 12 & 63];
  o[at++] = got == 2 ? (uint8_t) abc[acc >> 6 & 63] : '=', o[at++] = '='; }
 return at; }

static lvm(lvm_frame_bytes) {
 if (!galaxyp(Sp[0]) || tray(Sp[0])->rank > 2 || !(Sp[1] & Sp[2] & 1)) love_musttail return Answerp(2, ZeroPoint);
 intptr_t const kind = getcharm(Sp[1]), s = getcharm(Sp[2]);
 if (kind < 0 || kind > 2 || s < 1 || s > 16) love_musttail return Answerp(2, ZeroPoint);
 uintptr_t const n = rz_out(tray(Sp[0]), kind, s, 0);
 uintptr_t const req = str_width(n);
 Have(req);
 struct str *o = ini_str(str(Hp), n);
 Hp += req;
 rz_out(tray(Sp[0]), kind, s, (uint8_t*) txt(o));
 love_musttail return Answerp(2, word(o)); }

// (frame-paint f w s P W): a frame w pixels wide onto the cask P, W 32-bit xrgb pixels a
// row, each of the frame's an s by s square from the corner, clipped to P; answers P
static lvm(lvm_frame_paint) {
 word const f = Sp[0], P = Sp[3];
 if (galaxyp(f) && caskp(P) && (Sp[1] & Sp[2] & Sp[4] & 1)) {
  struct tray *t = tray(f);
  struct str *d = cask(P)->str;
  intptr_t const w = getcharm(Sp[1]), s = getcharm(Sp[2]), W = getcharm(Sp[4]);
  if (w > 0 && s > 0 && W > 0) {
   intptr_t const h = (intptr_t) tray_nelem(t) / w, H = (intptr_t) len(d) / 4 / W,
                  cw = w * s < W ? w * s : W, rows = h * s < H ? h * s : H;
   uint8_t *o = (uint8_t*) txt(d);
   for (intptr_t y = 0; y < rows; y++) {
    uint8_t *row = o + 4 * y * W;
    if (y % s) { memcpy(row, row - 4 * W, (size_t) (4 * cw)); continue; }   // a square's rows alike
    for (intptr_t i = y / s * w, x = 0; x < cw; i++) {
     uint32_t const c = (uint32_t) tray_get_int(t, (uintptr_t) i);
     for (intptr_t k = 0; k < s && x < cw; k++, x++)
      row[4 * x] = (uint8_t) c, row[4 * x + 1] = (uint8_t) (c >> 8), row[4 * x + 2] = (uint8_t) (c >> 16), row[4 * x + 3] = 0; } } } }
 love_musttail return Answerp(4, P); }

// (lace cols): columns laced into one float tray, row i the i-th of each (facets's verts); a
// column is a tray, or a number in every row; () when lengths differ or a column is neither
static lvm(lvm_lace) {
 uintptr_t k = 0, n = 0;
 int seen = 0;
 for (word l = Sp[0]; chainp(l); l = B(l), k++) {
  word const c = A(l);
  if (galaxyp(c)) {
   uintptr_t const m = tray_nelem(tray(c));
   if (seen && m != n) love_musttail return Answer(ZeroPoint);
   n = m, seen = 1; }
  else if (!isnum(c)) love_musttail return Answer(ZeroPoint); }
 uintptr_t const w = b2w(tray_bytes(love_R, 1, k * n));
 Have(w);
 struct tray *o = ini_tray((struct tray*) Hp, love_R, 1); Hp += w;
 o->shape[0] = k * n;
 flo_t *d = tray_data(o);
 uintptr_t j = 0;
 for (word l = Sp[0]; chainp(l); l = B(l), j++) {
  word const c = A(l);
  if (galaxyp(c)) for (uintptr_t i = 0; i < n; i++) d[i * k + j] = tray_get_flo(tray(c), i);
  else { flo_t const v = toflo(c); for (uintptr_t i = 0; i < n; i++) d[i * k + j] = v; } }
 love_musttail return Answer(word(o)); }

// (abut l): the trays of the list l laid one after another, as one float tray; () when one
// is not a tray
static lvm(lvm_abut) {
 uintptr_t n = 0;
 for (word l = Sp[0]; chainp(l); l = B(l)) {
  if (!galaxyp(A(l))) love_musttail return Answer(ZeroPoint);
  n += tray_nelem(tray(A(l))); }
 uintptr_t const w = b2w(tray_bytes(love_R, 1, n));
 Have(w);
 struct tray *o = ini_tray((struct tray*) Hp, love_R, 1); Hp += w;
 o->shape[0] = n;
 flo_t *d = tray_data(o);
 for (word l = Sp[0]; chainp(l); l = B(l)) {
  struct tray *const t = tray(A(l));
  uintptr_t const m = tray_nelem(t);
  for (uintptr_t i = 0; i < m; i++) *d++ = tray_get_flo(t, i); }
 love_musttail return Answer(word(o)); }

// (mix-quads x C W q): x at the n points of each quad q names, one after another: point j
// of quad i the sum over t of W t j times x at C t (q i), taken in t's order; C a list of
// trays over all the quads, W one of trays n long; () when they are not, or a name is past
// them or x
static lvm(lvm_mix_quads) {
 word const x = Sp[0], q = Sp[3];
 if (!galaxyp(x) || !galaxyp(q)) love_musttail return Answerp(3, ZeroPoint);
 uintptr_t const nx = tray_nelem(tray(x)), nq = tray_nelem(tray(q));
 uintptr_t n = 0, nc = (uintptr_t) -1;
 int seen = 0;
 word c = Sp[1], w = Sp[2];
 for (; chainp(c) && chainp(w); c = B(c), w = B(w)) {
  if (!galaxyp(A(c)) || !galaxyp(A(w))) love_musttail return Answerp(3, ZeroPoint);
  uintptr_t const m = tray_nelem(tray(A(w))), l = tray_nelem(tray(A(c)));
  if (seen && m != n) love_musttail return Answerp(3, ZeroPoint);
  n = m, seen = 1, nc = l < nc ? l : nc;
  for (uintptr_t i = 0; i < l; i++)
   if ((uintptr_t) tray_get_int(tray(A(c)), i) >= nx) love_musttail return Answerp(3, ZeroPoint); }
 if (chainp(c) || chainp(w)) love_musttail return Answerp(3, ZeroPoint);
 for (uintptr_t i = 0; i < nq; i++)
  if ((uintptr_t) tray_get_int(tray(q), i) >= nc) love_musttail return Answerp(3, ZeroPoint);
 uintptr_t const sz = b2w(tray_bytes(love_R, 1, n * nq));
 Have(sz);
 struct tray *o = ini_tray((struct tray*) Hp, love_R, 1); Hp += sz;
 o->shape[0] = n * nq;
 flo_t *d = tray_data(o);
 for (uintptr_t p = 0; p < n * nq; p++) d[p] = 0;
 struct tray *const v = tray(Sp[0]), *const tq = tray(Sp[3]);
 for (c = Sp[1], w = Sp[2]; chainp(c); c = B(c), w = B(w)) {
  struct tray *const tc = tray(A(c)), *const tw = tray(A(w));
  for (uintptr_t i = 0; i < nq; i++) {
   flo_t const a = tray_get_flo(v, (uintptr_t) tray_get_int(tc, (uintptr_t) tray_get_int(tq, i)));
   for (uintptr_t j = 0; j < n; j++) d[i * n + j] += tray_get_flo(tw, j) * a; } }
 love_musttail return Answerp(3, word(o)); }

// (cube-pens [r g b] bay [sq lo hi]): view.l's view-cube-pens in one pass, the same pens. r g b
// trays a pixel each, 0 to 1; bay a tray as long or one number, each pixel's dither; sq the
// cube's six steps' lights squared, lo and hi the grey ramp's 24 below and above
static flo_t cp_sat(flo_t v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
static intptr_t cp_floor(flo_t x) { intptr_t f = (intptr_t) x; return (flo_t) f > x ? f - 1 : f; }
static intptr_t cp_dith(flo_t a2, flo_t b2, flo_t v, flo_t bay) { return bay < (love_pow(v, 2) - a2) / (b2 - a2); }
static intptr_t cp_ix(flo_t const *sq, flo_t v, flo_t bay) {
 flo_t const u = cp_sat(v), x = (flo_t) 95.0 / (flo_t) 255.0 <= u ? 1 + (u * 255 - 95) / 40 : u * 255 / 95;
 intptr_t lo = cp_floor(x);
 lo = lo > 4 ? 4 : lo, lo = lo < 0 ? 0 : lo;
 return lo + cp_dith(sq[lo], sq[lo + 1], u, bay); }
static word cp_at(word l, int k) { while (k--) l = B(l); return A(l); }
static bool cp_flos(word l, struct tray **o, int n, uintptr_t const *len) {
 for (int k = 0; k < n; k++, l = B(l)) {
  if (!chainp(l) || !galaxyp(A(l)) || tray(A(l))->type != love_R || tray_nelem(tray(A(l))) < len[k]) return 0;
  o[k] = tray(A(l)); }
 return 1; }
static lvm(lvm_cube_pens) {
 struct tray *c[3], *t[3];
 word const b = Sp[1];
 uintptr_t const n = chainp(Sp[0]) && galaxyp(A(Sp[0])) ? tray_nelem(tray(A(Sp[0]))) : 0, lc[3] = {n, n, n}, lt[3] = {6, 24, 24};
 if (!cp_flos(Sp[0], c, 3, lc) || !cp_flos(Sp[2], t, 3, lt) || !(isnum(b) || (galaxyp(b) && tray_nelem(tray(b)) >= n)))
  love_musttail return Answerp(2, ZeroPoint);
 uintptr_t const sz = b2w(tray_bytes(love_Z, 1, n));
 Have(sz);
 for (int k = 0; k < 3; k++) c[k] = tray(cp_at(Sp[0], k)), t[k] = tray(cp_at(Sp[2], k));   // re-read past the Have
 struct tray *o = ini_tray((struct tray*) Hp, love_Z, 1); Hp += sz;
 o->shape[0] = n;
 intptr_t *d = tray_data(o);
 flo_t const *r = tray_data(c[0]), *g0 = tray_data(c[1]), *bl = tray_data(c[2]),
             *sq = tray_data(t[0]), *glo = tray_data(t[1]), *ghi = tray_data(t[2]);
 bool const one = isnum(Sp[1]);
 flo_t const b1 = one ? toflo(Sp[1]) : 0;
 flo_t const *bt = one ? NULL : tray_data(tray(Sp[1]));
 for (uintptr_t i = 0; i < n; i++) {
  flo_t const ba = one ? b1 : bt[i], R = r[i], G = g0[i], B_ = bl[i],
              mx = R > (G > B_ ? G : B_) ? R : (G > B_ ? G : B_), mn = R < (G < B_ ? G : B_) ? R : (G < B_ ? G : B_);
  if (mx - mn < (flo_t) 0.08) {
   flo_t const y = cp_sat((flo_t) 0.299 * R + (flo_t) 0.587 * G + (flo_t) 0.114 * B_);
   intptr_t gl = cp_floor((y * 255 - 8) / 10);
   gl = gl > 22 ? 22 : gl, gl = gl < -1 ? -1 : gl;
   intptr_t const dd = cp_dith(glo[gl + 1], ghi[gl + 1], y, ba);
   d[i] = gl + dd < 0 ? 16 : 232 + gl + dd; }
  else d[i] = 16 + 36 * cp_ix(sq, R, ba) + 6 * cp_ix(sq, G, ba) + cp_ix(sq, B_, ba); }
 love_musttail return Answerp(2, word(o)); }

// (deep-pens f): a frame's 0xrrggbb words as view.l's 24-bit pens, six bits a channel, its
// shape kept: mesh-flat then view-deep-pens in one pass
static intptr_t dp_q(intptr_t c) { return (intptr_t) (cp_sat((flo_t) c / (flo_t) 255.0) * 63 + (flo_t) 0.5); }
static lvm(lvm_deep_pens) {
 word const x = Sp[0];
 if (!galaxyp(x) || tray(x)->type != love_Z) love_musttail return Answer(ZeroPoint);
 uintptr_t const n = tray_nelem(tray(x)), rk = tray(x)->rank, sz = b2w(tray_bytes(love_Z, rk, n));
 Have(sz);
 struct tray *const f = tray(Sp[0]), *o = ini_tray((struct tray*) Hp, love_Z, rk); Hp += sz;
 for (uintptr_t k = 0; k < rk; k++) o->shape[k] = f->shape[k];
 intptr_t const *a = tray_data(f);
 intptr_t *d = tray_data(o);
 for (uintptr_t i = 0; i < n; i++)
  d[i] = dp_q(a[i] >> 16 & 255) * 4096 + dp_q(a[i] >> 8 & 255) * 64 + dp_q(a[i] & 255);
 love_musttail return Answer(word(o)); }

// (deep-text w h px rows): view.l's view-deep-frame, the text of a frame of 24-bit pens
// px w wide, two rows a cell; rows each cell row's band, () or [x0 text f b], its text ascii;
// () where any is not as it says
static uintptr_t dt_dec(char *o, intptr_t v) {
 char t[24];
 int n = 0;
 do t[n++] = (char) ('0' + v % 10), v /= 10; while (v);
 if (o) for (int k = 0; k < n; k++) o[k] = t[n - 1 - k];
 return (uintptr_t) n; }
static uintptr_t dt_put(char *o, char const *s, uintptr_t n) { if (o) memcpy(o, s, n); return n; }
static uintptr_t dt_tint(char *o, intptr_t c) {
 uintptr_t n = 0;
 for (int k = 12; k >= 0; k -= 6) {
  if (k < 12) n += dt_put(o ? o + n : 0, ";", 1);
  n += dt_dec(o ? o + n : 0, (c >> k & 63) * 255 / 63); }
 return n; }
// ..a row's band, or 0 for none
static bool dt_band(word e, intptr_t *x0, struct str **t, intptr_t *f, intptr_t *b) {
 word q[4];
 for (int k = 0; k < 4; k++, e = B(e)) {
  if (!chainp(e)) return 0;
  q[k] = A(e); }
 if (!(q[0] & q[2] & q[3] & 1) || !strp(q[1])) return 0;
 return *x0 = getcharm(q[0]), *t = str(q[1]), *f = getcharm(q[2]), *b = getcharm(q[3]), 1; }
static intptr_t dt_text(char *o, intptr_t w, intptr_t h, struct tray *px, word rows) {
 intptr_t const *a = tray_data(px), n = (intptr_t) tray_nelem(px);
 uintptr_t m = 0;
 char const esc = 27;
 #define DT(s, l) (m += dt_put(o ? o + m : 0, (s), (l)))
 for (intptr_t y = 0; y < h / 2; y++, rows = B(rows)) {
  if (!chainp(rows)) return -1;
  intptr_t x0 = 0, bf = 0, bb = 0, f = -1, b = -1, i = 2 * y * w;
  struct str *t = NULL;
  bool const bd = chainp(A(rows)) && dt_band(A(rows), &x0, &t, &bf, &bb);
  if (chainp(A(rows)) && !bd) return -1;
  if (bd) for (uintptr_t k = 0; k < t->len; k++) if ((uint8_t) txt(t)[k] >= 128) return -1;
  for (intptr_t x = 0; x < w; x++) {
   bool const tx = bd && x0 <= x && x < x0 + (intptr_t) t->len;
   intptr_t const f2 = tx ? bf : i + x < n ? a[i + x] : 0, b2 = tx ? bb : i + w + x < n ? a[i + w + x] : 0;
   if (f2 < 0 || f2 >= 1 << 18 || b2 < 0 || b2 >= 1 << 18) return -1;
   if (f2 != f || b2 != b) {
    DT(&esc, 1);
    if (f2 == f) DT("[48;2;", 6), m += dt_tint(o ? o + m : 0, b2);
    else if (b2 == b) DT("[38;2;", 6), m += dt_tint(o ? o + m : 0, f2);
    else DT("[38;2;", 6), m += dt_tint(o ? o + m : 0, f2), DT(";48;2;", 6), m += dt_tint(o ? o + m : 0, b2);
    DT("m", 1); }
   if (tx) DT(txt(t) + (x - x0), 1);
   else DT("\xe2\x96\x80", 3);
   f = f2, b = b2; }
  DT(&esc, 1), DT("[0m", 3);
  if (y + 1 < h / 2) DT("\r\n", 2); }
 #undef DT
 return (intptr_t) m; }
static lvm(lvm_deep_text) {
 word const p = Sp[2];
 if (!(Sp[0] & Sp[1] & 1) || getcharm(Sp[0]) < 1 || getcharm(Sp[1]) < 0 || !galaxyp(p) || tray(p)->type != love_Z)
  love_musttail return Answerp(3, ZeroPoint);
 intptr_t const w = getcharm(Sp[0]), h = getcharm(Sp[1]), n = dt_text(NULL, w, h, tray(p), Sp[3]);
 if (n < 0) love_musttail return Answerp(3, ZeroPoint);
 uintptr_t const req = str_width((uintptr_t) n);
 Have(req);
 struct str *o = ini_str(str(Hp), (uintptr_t) n);
 Hp += req;
 dt_text(txt(o), w, h, tray(Sp[2]), Sp[3]);
 love_musttail return Answerp(3, word(o)); }

// (glow-into t f S s): t with each pixel S's colour s laid on f's glow there, mesh.l's glowed:
// f under 0 a glow -1 - f, past 33554431 a tint; s a word or a tray of S's; () where any is not
static intptr_t gi_ch(intptr_t s, intptr_t g, int k) {
 intptr_t const c = s >> k & 255;
 if (g >= 33554431) {
  intptr_t const v = g - 33554431, x = c * (v >> k & 255) / 255 + 4 * (v >> 24);
  return x < 255 ? x : 255; }
 intptr_t const x = c + (g >> k & 255);
 return x < 255 ? x : 255; }
static bool gi_z(word x, uintptr_t n) { return galaxyp(x) && tray(x)->type == love_Z && (n == (uintptr_t) -1 || tray_nelem(tray(x)) == n); }
static lvm(lvm_glow_into) {
 word const t = Sp[0], f = Sp[1], S = Sp[2], s = Sp[3];
 if (!gi_z(t, -1) || !gi_z(f, -1) || !gi_z(S, -1) || tray(S)->rank != 1 || !((s & 1) || gi_z(s, tray_nelem(tray(S)))))
  love_musttail return Answerp(3, ZeroPoint);
 uintptr_t const n = tray_nelem(tray(t)), nf = tray_nelem(tray(f)), m = tray_nelem(tray(S));
 intptr_t const *ix = tray_data(tray(S));
 for (uintptr_t i = 0; i < m; i++) if (ix[i] < 0 || (uintptr_t) ix[i] >= n) love_musttail return Answerp(3, ZeroPoint);
 uintptr_t const rk = tray(t)->rank, sz = b2w(tray_bytes(love_Z, rk, n));
 Have(sz);
 struct tray *const a = tray(Sp[0]), *o = ini_tray((struct tray*) Hp, love_Z, rk); Hp += sz;
 for (uintptr_t k = 0; k < rk; k++) o->shape[k] = a->shape[k];
 intptr_t *d = tray_data(o);
 intptr_t const *fa = tray_data(tray(Sp[1])), *sa = Sp[3] & 1 ? NULL : tray_data(tray(Sp[3])), s1 = Sp[3] & 1 ? getcharm(Sp[3]) : 0;
 ix = tray_data(tray(Sp[2]));
 memcpy(d, tray_data(a), n * sizeof(intptr_t));
 for (uintptr_t i = 0; i < m; i++) {
  intptr_t const j = ix[i], F = (uintptr_t) j < nf ? fa[j] : 0, g = F < 0 ? -1 - F : 0, c = sa ? sa[i] : s1;
  d[j] = gi_ch(c, g, 16) << 16 | gi_ch(c, g, 8) << 8 | gi_ch(c, g, 0); }
 love_musttail return Answerp(3, word(o)); }

// (pix-dirs ix [w h foc r0 r1 r2 u0 u1 u2 f0 f1 f2]): mesh.l's mesh-dirs, the unit directions
// through pixels ix of a view w by h, [x y z] trays
static bool pd_nums(word l, flo_t *o, int n) {
 for (int k = 0; k < n; k++, l = B(l)) {
  if (!chainp(l) || !isnum(A(l))) return 0;
  o[k] = toflo(A(l)); }
 return 1; }
static lvm(lvm_pix_dirs) {
 flo_t q[12];
 if (!galaxyp(Sp[0]) || tray(Sp[0])->type != love_Z || tray(Sp[0])->rank != 1 || !pd_nums(Sp[1], q, 12)
     || !(A(Sp[1]) & 1) || !(A(B(Sp[1])) & 1) || getcharm(A(Sp[1])) < 1)
  love_musttail return Answerp(1, ZeroPoint);
 uintptr_t const n = tray_nelem(tray(Sp[0])), sz = b2w(tray_bytes(love_R, 1, n));
 Have(3 * (sz + chain_req));
 struct tray *o[3];
 word l = ZeroPoint;
 for (int k = 3; k--; ) {
  o[k] = ini_tray((struct tray*) Hp, love_R, 1), Hp += sz, o[k]->shape[0] = n;
  l = word(ini_chain((struct chain*) Hp, (intptr_t) word(o[k]), (intptr_t) l)), Hp += chain_req; }
 intptr_t const *ix = tray_data(tray(Sp[0])), w = (intptr_t) q[0];
 flo_t const hw = q[0] / 2, hh = q[1] / 2, foc = q[2], *r = q + 3, *u = q + 6, *f = q + 9;
 flo_t *X = tray_data(o[0]), *Y = tray_data(o[1]), *Z = tray_data(o[2]);
 for (uintptr_t i = 0; i < n; i++) {
  flo_t const U = ((flo_t) (ix[i] % w) + (flo_t) 0.5 - hw) / foc, V = (hh - ((flo_t) (ix[i] / w) + (flo_t) 0.5)) / foc,
   x = f[0] + U * r[0] + V * u[0], y = f[1] + U * r[1] + V * u[1], z = f[2] + U * r[2] + V * u[2],
   m = love_sqrt(love_pow(x, 2) + love_pow(y, 2) + love_pow(z, 2));
  X[i] = x / m, Y[i] = y / m, Z[i] = z / m; }
 love_musttail return Answerp(1, l); }

// (tone-words k [r g b]): sky.l's sky-tone under the gain k, each pixel as mesh.l's word
static intptr_t tw_q(flo_t c, flo_t k) { return (intptr_t) (cp_sat(1 - love_exp(-(k * c))) * 255 + (flo_t) 0.5); }
static lvm(lvm_tone_words) {
 struct tray *c[3];
 uintptr_t const n = chainp(Sp[1]) && galaxyp(A(Sp[1])) ? tray_nelem(tray(A(Sp[1]))) : 0, lc[3] = {n, n, n};
 if (!isnum(Sp[0]) || !cp_flos(Sp[1], c, 3, lc)) love_musttail return Answerp(1, ZeroPoint);
 for (int k = 0; k < 3; k++) if (tray_nelem(c[k]) != n) love_musttail return Answerp(1, ZeroPoint);
 uintptr_t const sz = b2w(tray_bytes(love_Z, 1, n));
 Have(sz);
 for (int k = 0; k < 3; k++) c[k] = tray(cp_at(Sp[1], k));   // re-read past the Have
 struct tray *o = ini_tray((struct tray*) Hp, love_Z, 1); Hp += sz;
 o->shape[0] = n;
 intptr_t *d = tray_data(o);
 flo_t const k = toflo(Sp[0]), *R = tray_data(c[0]), *G = tray_data(c[1]), *Bl = tray_data(c[2]);
 for (uintptr_t i = 0; i < n; i++) d[i] = tw_q(R[i], k) << 16 | tw_q(G[i], k) << 8 | tw_q(Bl[i], k);
 love_musttail return Answerp(1, word(o)); }

// (rank-in S x): where each of x stands in S, ascending, else -1
static lvm(lvm_rank_in) {
 word const S = Sp[0], x = Sp[1];
 if (!galaxyp(S) || tray(S)->type != love_Z || tray(S)->rank != 1 || !galaxyp(x) || tray(x)->type != love_Z)
  love_musttail return Answerp(1, ZeroPoint);
 uintptr_t const m = tray_nelem(tray(S)), n = tray_nelem(tray(x)), rk = tray(x)->rank;
 intptr_t const *s = tray_data(tray(S));
 for (uintptr_t i = 1; i < m; i++) if (s[i - 1] >= s[i]) love_musttail return Answerp(1, ZeroPoint);
 uintptr_t const sz = b2w(tray_bytes(love_Z, rk, n));
 Have(sz);
 struct tray *const a = tray(Sp[1]), *o = ini_tray((struct tray*) Hp, love_Z, rk); Hp += sz;
 for (uintptr_t k = 0; k < rk; k++) o->shape[k] = a->shape[k];
 intptr_t const *v = tray_data(a);
 intptr_t *d = tray_data(o);
 s = tray_data(tray(Sp[0]));
 for (uintptr_t i = 0; i < n; i++) {
  uintptr_t lo = 0, hi = m;
  while (lo < hi) { uintptr_t const md = lo + (hi - lo) / 2; if (s[md] < v[i]) lo = md + 1; else hi = md; }
  d[i] = lo < m && s[lo] == v[i] ? (intptr_t) lo : -1; }
 love_musttail return Answerp(1, word(o)); }

// FIXME namespace these
LvDef("facets", raster, 8, "lore");
LvDef("frame-bytes", frame_bytes, 3, "lore");
LvDef("frame-paint", frame_paint, 5, "lore");
LvDef("lace", lace, 1, "lore");
LvDef("abut", abut, 1, "lore");
LvDef("mix-quads", mix_quads, 4, "lore");
LvDef("cube-pens", cube_pens, 3, "lore");
LvDef("deep-pens", deep_pens, 1, "lore");
LvDef("deep-text", deep_text, 4, "lore");
LvDef("glow-into", glow_into, 4, "lore");
LvDef("pix-dirs", pix_dirs, 2, "lore");
LvDef("tone-words", tone_words, 2, "lore");
LvDef("rank-in", rank_in, 2, "lore");
