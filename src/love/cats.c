// cats.c -- the boot texts as rows of the book: love strings laid whole by src/tools/lcat.l,
// read in place, the big ones deflated. only a love with no image to wake reads them, and the
// texts pull their rows when done, so no image carries them
#include "love.h"
#include "cats.h"
// every build takes the whole registry: `cite` of an unregistered module answers (), silently
#include "baked.h"

// the rows; hosted adds start.l, the glaze where there is one, and whether this start bakes
static struct g *cats_book(struct g *g, int hosted, int bake) {
  struct def d[] = {
   {"cat-egg", {.x = (word) &cat_egg_s}, 0},
   {"cat-prel", {.x = (word) &cat_prel_s}, 0},     // prel carries ev's half spliced after its own
   {"cat-post", {.x = (word) &cat_post_s}, 0},     // post carries the arch's holo
   {"cat-hatch", {.x = (word) &cat_hatch_s}, 0}, };
  g = defn(g, d, countof(d));
  if (!hosted) return g;
  struct def h[] = {
   {"cat-start", {.x = (word) &cat_start_s}, 0},
   {"start-bake", {.x = putcharm(bake)}, 0},
#ifdef LvGlazed
   {"cat-glaze", {.x = (word) &src_glaze_s}, 0},
#endif
  };
  return defn(g, h, countof(h)); }

// the kernel's cold start: the egg alone, its mop at once
struct g *cats_egg(struct g *g) { return evals_(cats_book(g, 0, 0), cat_hatch_s.bytes); }
// a hosted cold start: start.l drives the egg, the glaze, the mop and the spawn doors
struct g *cats_start(struct g *g, int bake) { return evals_(cats_book(g, 1, bake), cat_start_s.bytes); }
