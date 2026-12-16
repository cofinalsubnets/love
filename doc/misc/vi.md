# vi — the editor

src/apps/vi/ orients here; the laws live in test/law/vi.l, the gate is `make test_vi`, and every
doubt settles by feeding `vstep` bytes.

## the shape

Five files, over the seeds the repo already had (bao's port-driven editor discipline, the
regex door, post.l's re):

* **src/apps/vi/core.l** — the PURE engine. A state tablet stepped one byte at a time:
  `(vstep st byte) -> st`, `(vfeed st bytes)`, `(vframe st)` -> one full escape-sequence frame
  as text. No tty, no port, no file io — the ex commands leave a REQUEST on the state (`'dow`
  to write, `'doe` to read, both in uread's `(name)` shape) and flip `'quit`; whoever holds the
  state acts. That purity is the whole test story: the laws drive key sequences and read the
  tablet back, and the frame is lawed to the byte on a tiny screen.
* **src/apps/vi/vi.l** — the face. Keys off `in` one byte at a time (arrows ESC[A-D decode to kjlh
  with a one-byte pushback so a bare ESC still interleaves), frames onto `out`, the alternate
  screen (?1049) so scrollback survives, `raw` for the tty (cooked restores at exit), tty
  when there is one (80x24 on a pipe). It performs the engine's write/read requests. Port EOF
  quits — which is what makes `love vi` fully drivable from a pipe: the smokes script whole
  sessions (`printf 'ihello\033:wq\n' | love vi f`).
* **src/apps/vi/hue.l** — the .l syntax written down once, for two readers: the painter in core.l's
  `vframe`, and the vim syntax file, which src/tools/hue2vim.l generates from the same table, so the
  two readings cannot drift. `make syntax` builds it into `out/syntax.vim` and
  `make install` puts it in `~/.vim/syntax/love.vim`; it is never checked in, so there is no
  copy to keep up to date.
* **src/apps/vi/hues.l** — the paint for C, JS, awk, HTML (its `<style>` and `<script>` bodies as
  CSS and JS), CSS, sh, make (a recipe line reads as sh), JSON, diffs, roff, assembly (gas in
  AT&T or Intel, a64, rv64 and arm) and markdown (a fence naming a language is lexed as it).
  Each lexer answers what hue.l's does, so the painter, the carry and `%` take any of them.
  The file name picks one — `.c .h .js .mjs .awk .html .css .sh .mk .json .diff .patch .s .S
  .asm .md .man .1`–`.9`, `Makefile`, `Cookfile` — else a `#!` naming a shell or an awk; `:hl`
  on anything else paints it as .l.
* **src/apps/vi/config.l** — the themes as plain data, keyed by vim highlight group, so the
  generated syntax file can emit `hi def link` lines rather than hardcoded colours: molokai (the
  default, two hues our own, on the terminal's own background), nord, tokyo-night,
  solarized-light and paper (the tree's own light one, the web pages' palette). A theme with a
  `Normal` row owns the background and paints the selection with its `Visual` row.
* **test/law/vi.l** — the gate.

The pens are the face's to hand over: they want `$COLORTERM` and the user's theme file, and the
engine reads neither. The nest's `etc/hue.l` holds rows that override the theme's, and a bare theme
name in it picks the theme they fold over (`paper`, say). `:colorscheme NAME` (`:colo`) switches
while editing; bare, it names the theme in force.

Settings are salt's: the nest's `etc/vi.l`, then `./.vi.l` over it, one `:set` option a form by
its long name -- `(number 1)`, `(autoindent 0)`, `(shiftwidth 4)` -- read as data at the start.

## the dialect

Motions h j k l 0 ^ $ w b e f F t T ; G gg, all counted; the goal column survives j/k over short
lines. Operators d c y — doubled for lines, with j/k/G/gg linewise, charwise otherwise, and vi's
own cw-is-ce special case. x X D C s r J, i a I A o O, p P (both linewise and charwise registers),
u and ^R (whole-insert granularity), / ? n N (the BRE dialect of re.l, wrapping), ZZ, ^F ^B ^D ^U.

The ex line: `w [NAME]`, `q`, `q!`, `wq`, `x`, a bare line number, `$`, `e`/`o` (`e NAME`, `e!`,
`o NAME` — `:o` reads as `:e` here), `hl` (flip the syntax paint), `lint` (libra's scan over the
buffer), `fmt` (libra's reindenter, in place), `set` (`sw=N`, and `wrap`/`nowrap`).

Out of scope, deliberately: visual mode, named registers, `.`, macros, `:s` (sed exists), text
objects; tabs render at the terminal's stops, not ours (the cursor column drifts on tab-heavy
lines); no UTF-8 width awareness (bytes are columns).

A line too long for the view is shown one of two ways. `nowrap` is the default: the view slides
sideways to keep the cursor in it, half a screen at a time, and never further right than the
line's end. `:set wrap` folds the line onto as many screen rows as it needs instead; H M L then
stop at the last row the view really shows, and ^F ^B ^D ^U and zt zz zb step by screen rows.

## traps

* LISTS DO NOT INDEX BY APPLICATION — a list of numbers church-towers. Texts index; a line list
  wants an explicit walk (`vnth`) or diff.l's `dindex` trick.
* A find can land on column 0: test `charm?`, never truth (blue zero again).
* Deep `||` chains miscount parens invisibly — `member?` over a byte list reads better and cannot.

## not built

As need arises, in rough order: `.` (the repeat — record the last change's byte string, replay
it), visual mode (a span-selection over the same operators), `:s` ranges over re.l (sed's engine
is right there), named registers, tab-stop-aware rendering, and a pty smoke that drives the face
under a real terminal via src/love/sys/posix.c (as test/baoedit.l does for bao's line editor).
