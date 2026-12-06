R ?= .
include $(R)/common.mk
# a build's own choices (crewfiles, rt_isas), untracked: selfpack carries it, so every seed
# laid from this tree makes them again
-include $(R)/config.mk

# each $(shell) below forks once, into a := (common.mk's hosta); the ?= keeps the override
ccache_at := $(shell command -v ccache 2>/dev/null)
CCACHE ?= $(ccache_at)

ifneq ($(words $(CC)),1)
CCACHE :=
endif

# bootstrap interpreter
love0 = $(if $(LOVE),out/drive0,out/love0)

.PHONY: all install uninstall clean distclean host kernel kart_objs wasm wasm_seat love0 lint ulp fonts web \
  site serve site-serve valg disasm flame cat cata catav perf repl gdb bench cloc

# an unpacked release builds the product; a checkout keeps the fast gate
ifeq ($(in_vcs),)
.DEFAULT_GOAL := dist
else
.DEFAULT_GOAL := test
endif

# avoid creating empty artifacts with fresh mtime
.DELETE_ON_ERROR:

# love0's boot text: one header, one src0_<name>[] literal per file, laid by sed alone --
# love0 is what runs lcat, so nothing love-made can sit under it. every boot file rides, and
# the carried provers its corpus borrows; src/love/main0.c names the ones love0 evaluates.
sed_lit = sed \
  -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/^/"/' -e 's/$$/\\n"/'
boot0_l = $(wildcard src/love/boot/*.l) src/love/holo/holo.l src/love/holo/x64.l src/love/holo/a64.l src/apps/kanren.l src/apps/uu.l
out/lib/boot0.h: $(boot0_l)
	@echo '$(t_sed)	'$@
	@mkdir -p out/lib
	@for f in $(boot0_l); do n=$${f##*/}; printf 'static char const src0_%s[] =\n' $${n%.l}; \
	   LOVE_NO_IMAGE= $(sed_lit) $$f || exit 1; echo ';'; done > $@
.PHONY: lib
lib: out/lib/boot0.h out/lib/baked.h
lcat_love = $(love0)
# A FORCED WITNESS KEEPS ITS MTIME, and that is the whole point: make cannot depend on a
# variable's VALUE, so a roster change has to be noticed some other way. Depending on the
# Makefile instead was measured at 90 s and 42 targets for a bare `touch Makefile` -- the
# .mooncc-cat.l -> mooncc0.image -> every moon object chain. Do not simplify this away.
note = if cmp -s $$tf $@ 2>/dev/null; then rm -f $$tf; else mv $$tf $@; echo '$(t_sh)	'$@; fi
# every header below is written straight to $@. .DELETE_ON_ERROR (above) takes the
# half-written one away when a generator dies, which is the whole of the guarantee.
# the baked source: one header, one love0 run. src/tools/lcat.l carries the roster -- which
# files, in which blobs, with what glue -- so a roster change edits a file this depends on.
baked_l = $(wildcard src/love/boot/*.l) src/love/holo/holo.l src/love/holo/x64.l src/love/holo/a64.l src/love/holo/rv64.l src/love/holo/t32.l
out/lib/baked.h: $(baked_l) src/tools/lcat.l $(love0)
	@echo 'LOVE	'$@
	@mkdir -p out/lib
	@$(lcat_love) src/tools/lcat.l > $@
# one file as one literal: the ports and test/front paste these in expression position
lib_h = $(patsubst src/love/boot/%.l,out/lib/%.h,$(wildcard src/love/boot/*.l))
holo_h = out/lib/holo.h out/lib/x64.h out/lib/a64.h out/lib/rv64.h out/lib/t32.h
$(lib_h): out/lib/%.h: src/love/boot/%.l src/tools/lcat.l $(love0)
	@echo 'LOVE	'$@
	@mkdir -p out/lib
	@$(lcat_love) src/tools/lcat.l $< > $@
$(holo_h): out/lib/%.h: src/love/holo/%.l src/tools/lcat.l $(love0)
	@echo 'LOVE	'$@
	@mkdir -p out/lib
	@$(lcat_love) src/tools/lcat.l $< > $@
# the boards carry module 'fat alone: 'fatcmd borrows posix
out/lib/fat.h: src/apps/fat.l src/tools/lcat.l $(love0)
	@echo 'LOVE	'$@
	@mkdir -p out/lib
	@sed -n "1,/^) ; module 'fat/p" $< > out/lib/fatcore.l
	@$(lcat_love) src/tools/lcat.l out/lib/fatcore.l > $@
.PHONY: force_corpus_list
force_corpus_list: ;
# love0 reads this at runtime to find the corpus. $t is a glob, so it is written
# every run; only the phony test_love0 wants it, so the moving mtime costs nothing.
out/lib/corpus.list: force_corpus_list $(uuvc)
	@mkdir -p out/lib
	@echo '$t' > $@

out/lib/love_version.h: $(R)/VERSION
	@mkdir -p out/lib
	@printf '#define LvVersion "%s"\n' "$$(cat $(R)/VERSION)" > $@
	@echo '$(t_sh)	'$@

ho = out$(hsuf)
# the link the profiles are taken of: love.raw less the hot.prof and hot.calls it carries, so
# each is a function of the rest of the tree, never of itself, and one pass is its fixed point. an eager
# build (HCC) records no profile, and profiles its own link only to say so
ifneq ($(HCC),)
prof_raw = $(ho)/love.raw
else
prof_raw = $(ho)/love.praw
endif
h_o = $(love_c:$(S)/%.c=$(ho)/o/%.o)
host_o = $(host_c:$(S)/%.c=$(ho)/o/%.o)
# what a LINK names rather than the directory: src/love/noblob.c the carried archives where no
# laid object brings them. the OS word is src/love/love.c's weak one wherever moonlibc's os.c
# is not in the link. the HCC flavour is gcc and glibc alone, so it takes both.
seat_o = $(ho)/o/love/noblob.o
hcc = LOVE_NO_IMAGE= $(CC) $(cflags) $(GCDBG) -Dtco=$(htco) -fpic -I$(ho) -I. -Isrc/love -Isrc/inle -Iout/lib
image_ldflags = -Wl,--section-start=.love.image=0x2000000
.PHONY: force_hostcc
force_hostcc: ;
$(ho)/.hostcc: force_hostcc
	@mkdir -p $(ho)
	@tf=$@.$$$$.tmp; printf '%s\n' '$(CC) $(image_ldflags) tco=$(htco)' > $$tf; \
	 $(note)
host: $(ho)/love $(ho)/love.1 $(ho)/cook.1
love0: $(love0)

# the two states of one binary, as two files: the link lays the raw one, and the bake
# writes the artifact beside it. `bake -o` is what lets these be separate targets at all --
# an in-place bake leaves make no file to name, which is what the old .baked stamp stood in for.
# the bake is hot-first: it lays what short runs touch ahead, by the hot.prof the raw carries,
# and glazes a leaf only where the hot.calls it carries calls it often. `make hotprof` writes
# both again after a change to anything baked (test_bakerep says when), by src/tools/hotbake.sh.
$(ho)/love $(ho)/love.cand: $(ho)/%: $(ho)/%.raw $(ho)/.dist-cat.l src/tools/hot.prof src/tools/hot.calls
	@echo 'BAKE	'$@
	@LOVE_NO_IMAGE=1 $< bake -o $@ -l $(ho)/.dist-cat.l

.PHONY: hotprof
hotprof: $(prof_raw) $(ho)/.dist-cat.l
	@sh src/tools/hotbake.sh -c $(prof_raw) src/tools/hot.calls $(ho)/.dist-cat.l
	@sh src/tools/hotbake.sh -p $(prof_raw) src/tools/hot.prof $(ho)/.dist-cat.l

.PHONY: rostermap
# the roster a run with no image reads (verbs' read-map), every file left out; test_bakerep fails while it is stale
rostermap: $(ho)/love
	@$(ho)/love -e '((cite (quote roster) (quote roster-map)) out, flush out, quit 0)' > src/tools/roster.map.tmp && mv src/tools/roster.map.tmp src/tools/roster.map

.PHONY: candidate
candidate: $(ho)/love.cand

$(ho)/liblove.a: $(h_o)
	@echo '$(t_ar)	'$@
	@mkdir -p $(dir $@)
	@rm -f $@; ar rcs $@ $^

# pinned to out/0, never $(ho)/0: love0 is one binary whatever HCC and tco say
# love0 takes the whole hosted surface less the crew catalog, PLUS its own seat --
# src/love/main0.c, which host_c holds back because only this link has a use for it.
love0_o = $(patsubst $(S)/%.c,out/0/%.o,$(filter-out $(S)/love/cats.c,$(host_c)) $(S)/love/main0.c $(S)/love/noblob.c $(love_c))
out/0/love/main0.o out/00/love/main0.o out/gcs0/love/main0.o: out/lib/boot0.h
out/0/love/cb.o out/00/love/cb.o out/gcs0/love/cb.o: src/love/quay/quay.c src/love/quay/nif.c src/love/quay/quay.h src/love/quay/cp437.h src/love/quay/paint.c src/love/quay/cga_8x8.c src/love/quay/cleat_8x16.c
# love0's cc: the plain build's. an HCC build is a differential over the hosted vm, and love0,
# pinned to out/0 and shared, keeps the compiler it was built with (L0CC, cc unless given)
ifeq ($(HCC),)
l0cc = $(CC)
else
L0CC ?= cc
l0cc = $(L0CC)
endif
# tail-threaded where that cc has musttail, else the trampoline; the twins out/00/love0 and
# out/gcs0/love0, for the gates, are the trampoline under any cc
l0tco := $(shell printf 'int f(int);\nint g(int x) { __attribute__((musttail)) return f(x); }\n' | $(l0cc) -Werror -x c -c -o /dev/null - 2>/dev/null && echo 1 || echo 0)
boot_as = $(CCACHE) $(l0cc) $(cflags) -fPIE -DLove0 -Dtco=$(1) -Ddata_section=0 -DLvVersion='"$(love_base)+bootstrap"' -I. -Isrc/love -Isrc/inle -Iout/lib
boot_cc = $(call boot_as,$(l0tco))
boot_cc0 = $(call boot_as,0)
.PHONY: force_love0cc
force_love0cc: ;
out/0/.love0cc: force_love0cc
	@mkdir -p $(dir $@)
	@tf=$@.$$$$.tmp; printf '%s\n' '$(boot_cc)' > $$tf; \
	 $(note)
out/0/%.o: $(S)/%.c $(love_h) out/0/.love0cc
	@echo '$(t_cc)	'$@
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= $(boot_cc) -c $< -o $@
# love0 at tco=0, for test_love0_tco0: its objects beside out/0's and its link the same
love00_o = $(patsubst out/0/%,out/00/%,$(love0_o))
out/00/%.o: $(S)/%.c $(love_h) out/0/.love0cc
	@echo '$(t_cc)	'$@
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= $(boot_cc0) -c $< -o $@
out/00/love0: $(love00_o)
	@echo '$(t_ld)	'$@
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= $(l0cc) $(cflags) -pie -o $@ $(love00_o)
# love0 under LvGcStress, for test_gcstress: boot_cc carries no GCDBG, so the stress lane's
# bootstrap is this twin, its objects beside out/0's and its link the same
love0s_o = $(patsubst out/0/%,out/gcs0/%,$(love0_o))
out/gcs0/%.o: $(S)/%.c $(love_h) out/0/.love0cc
	@echo '$(t_cc)	'$@
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= $(boot_cc0) -DLvGcStress -c $< -o $@
out/gcs0/love0: $(love0s_o)
	@echo '$(t_ld)	'$@
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= $(l0cc) $(cflags) -pie -o $@ $(love0s_o)
# src/love/love.c -> out/o/love/love.o: the mirror under o/, since out/love is the binary
$(ho)/o/%.o: $(S)/%.c $(love_h) $(ho)/.hostcc
	@echo '$(t_cc)	'$@
	@mkdir -p $(dir $@)
	@$(hcc) -c $< -o $@

# l.o carries the version string; recompile it when the id changes. love0's twin is
# deliberately not here -- see the -DLvVersion note on boot_cc.
# the baked source rides src/love/cats.c; main.c bakes the dist roster a bare `love bake` reads
$(ho)/o/love/cats.o: out/lib/baked.h
$(ho)/o/love/main.o: out/lib/distlist.h out/lib/tasks.h
$(ho)/o/love/love.o: out/lib/love_version.h
# the carried tree's reader, and the ustar walk under it and the kernel's rootfs
$(ho)/o/love/main.o $(ho)/o/love/archive/ustar.o $(ho)/o/love/archive/srctree.o: $(S)/love/archive/ustar.h
$(ho)/o/love/main.o $(ho)/o/love/archive/srctree.o $(ho)/o/love/lovefs.o $(ho)/o/love/posix.o \
  $(ho)/o/love/src.o: $(S)/love/archive/srctree.h
# src/love/cb.c rides the src/love/quay sources by unity include -- recompile when they move.
$(ho)/o/love/cb.o: src/love/quay/quay.c src/love/quay/nif.c src/love/quay/quay.h src/love/quay/cp437.h src/love/quay/paint.c src/love/quay/cga_8x8.c src/love/quay/cleat_8x16.c

moon0 = $(love0) wake $(ho)/mooncc0.image mooncc $(GCDBG)
moon0_dep = $(ho)/mooncc0.image
# A DRIVING LOVE (`love doom` names itself in LOVE): the artifact IS the bootstrap. love0
# becomes a two-line script onto it at out/drive0 (image awake: every cat a recipe preloads
# reopens modules the image carries, the kernel verb's own shape), its own mooncc is the
# moon, the mooncc image is never baked and no love0 is compiled -- the tree builds with
# nothing but the binary that carried it. A PATH APIECE: each love0 is one kind of file
# for good, so neither is remade when the other is asked for and nothing has to tell them
# apart. lcat runs on it bare: the prel is already there. rtlove is the love that runs a
# moon-side tool (mkrt) either way.
# the cat that hands an UNBAKED love holo: love0 carries no assembler and mksrc, mkblob and
# mksys all want one. a baked love finds it itself, so a driving LOVE takes none -- and $m
# never did: laying the source archive is 830 MB through the preload and 56 MB without it.
holocat = -l out/.mksys-cat.l
holocat_dep = out/.mksys-cat.l
ifdef LOVE
moon0 = $(LOVE) mooncc $(GCDBG)
moon0_dep =
rtlove = $(LOVE)
rtlove_dep =
lcat_love = $(LOVE)
holocat =
holocat_dep =
# ..and the tool lane with them: a rule that RUNS a love-written tool (the man pages, the
# fonts, the page) wants a working love, not this tree's. naming one says which, and mdep
# is the prerequisite that goes with it -- there is nothing to wait for.
m = $(LOVE)
mdep =
$(love0): force_src
	@mkdir -p $(dir $@)
	@tf=$@.$$$$.tmp; printf '#!/bin/sh\nexec %s "$$@"\n' '$(LOVE)' > $$tf; chmod 755 $$tf; \
	 $(note)
else
mdep = $(ho)/love
rtlove = $(love0) wake out/mooncc0.image
rtlove_dep = out/mooncc0.image
$(love0): $(love0_o)
	@echo '$(t_ld)	'$@
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= $(l0cc) $(cflags) -pie -o $@ $(love0_o)
endif
# love's objects take linux's predefines on every host: moonlibc picks the running kernel at
# run time, so a mac's or a BSD's rebuild compiles the same objects. a link still names its own
moonc = $(moon0) -os linux
# THE MOONCC OBJECT LANE: love's own C compiled by mooncc into one odir, worn twice -- at
# the host's arch, and at the cross arch $(xa) names. $(call moonlane,NAME,DIRVAR,CCVAR,
# ARCHVAR), every argument but the first a variable NAME so the body stays deferred; the
# kart shape below is the same idiom. Answers $(1)_love_o, _host_o and $(1)_o; the math is
# moonlibc's, and the link pulls what it reaches.
# EVERY OBJECT SITS AT ITS SOURCE'S PATH under the odir, as out/0 and $(k_odir) already
# lay theirs. The sets take different flags, so each rule names its own list and the odir
# needs no prefix to keep src/love/ev.o and inle/ev.o apart -- the tree does that.
define moonlane
$(1)_love_o = $$(love_tu_c:$$(S)/%.c=$$($(2))/%.o)
$(1)_host_o = $$(host_c:$$(S)/%.c=$$($(2))/%.o)
$(1)_o = $$($(1)_love_o) $$($(1)_host_o) $$($(2))/sys.o
# ..and the one this lane's own LINK owes: the fixpoint gates relink these objects without
# out/src.o, so they carry src/love/noblob.c's empty archives instead. deliberately NOT in $(1)_o
# -- the artifact link takes the laid object and would collide.
$(1)_seat_o = $$($(2))/love/noblob.o
$$($(1)_love_o): $$($(2))/%.o: $$(S)/%.c $$(love_h) $$(moon0_dep)
	@echo 'MOON	'$$@
	@mkdir -p $$(dir $$@)
	@$$($(3)) -D tco=$$(tco) -D LvHaveVersionH -I$$(ho) -I. -Isrc/love -Isrc/inle -Iout/lib -c $$< $$@
$$($(2))/love/love.o: out/lib/love_version.h   # only this TU carries the version id
$$($(1)_host_o) $$($(1)_seat_o): $$($(2))/%.o: $$(S)/%.c $$(love_h) $$(moon0_dep)
	@echo 'MOON	'$$@
	@mkdir -p $$(dir $$@)
	@$$($(3)) -D tco=$$(tco) -I$$(ho) -I. -Isrc/love -Isrc/inle -Iout/lib -c $$< $$@
$$($(2))/love/main.o: out/lib/distlist.h out/lib/tasks.h
$$($(2))/love/cats.o: out/lib/baked.h
$$($(2))/love/cb.o: src/love/quay/quay.c src/love/quay/nif.c src/love/quay/quay.h src/love/quay/cp437.h src/love/quay/paint.c src/love/quay/cga_8x8.c src/love/quay/cleat_8x16.c
# the machine tail rides the host's own cat, one cut for every consumer; only the entry
# names the arch.
$$($(2))/sys.o: $$(holocat_dep) $$(love0)
	@echo 'HOLO	'$$@
	@mkdir -p $$(dir $$@)
	@LOVE_NO_IMAGE= $$(love0) $$(holocat) -q -e "((cite 'moon 'mksys-$$($(4))) \"$$@\")" && test -s $$@
endef

moon_d = $(ho)/moon
$(eval $(call moonlane,moon,moon_d,moonc,hosta))
mksys_l = src/apps/kore/text.l src/apps/kore/u.l src/apps/kore/asbook.l \
          src/love/holo/x64.l src/love/holo/a64.l src/love/holo/rv64.l src/love/holo/t32.l \
          src/love/holo/elf.l src/love/holo/obj.l src/apps/moon/lib/mksys.l
.PHONY: force_dist_list
force_dist_list: ;
out/.mksys-cat.list: force_dist_list
	@mkdir -p $(dir $@)
	@tf=$@.$$$$.tmp; echo '$(mksys_l)' > $$tf; \
	 $(note)
out/.mksys-cat.l: $(mksys_l) out/.mksys-cat.list
	@echo '$(t_cat)	'$@
	@mkdir -p $(dir $@)
	@cat $(mksys_l) > $@
ifneq ($(HCC),)
$(ho)/love.raw $(ho)/love.cand.raw: $(host_o) $(seat_o) $(ho)/liblove.a $(ho)/.hostcc $(S)/love/love_data.ld
	@echo '$(t_ld)	'$@
	@mkdir -p $(dir $@)
	@$(hcc) -o $@ $(host_o) $(seat_o) $(ho)/liblove.a $(image_ldflags) $(data_ld)
else
moonlibc_src = $(wildcard src/apps/moon/lib/moonlibc/*.c src/apps/moon/lib/moonlibc/*.h \
                        src/apps/moon/lib/moonlibc/*/*.c src/apps/moon/lib/moonlibc/*/*.h)
# out/moonlibc.o LEADS: a job pool fills in prerequisite order, and its groups are the long
# pole (six ISAs' runtime members, ~200 s of cpu cold) -- behind the TU list they start as
# they finish and run alone. ahead of them they ride beside them, and -j loses that time.
# linked whole: a kernel transposed from love links against its symbols, rootfs's among them
$(ho)/love.raw $(ho)/love.cand.raw: out/moonlibc.o $(moon_o) out/src.o out/rootfs.o $(moonlibc_src)
	@echo 'MOON	'$@
	@mkdir -p $(dir $@)
	@$(moon0) -rt out/rt -pie -Wl,--no-gc-sections $(moon_o) $(kart_doom_o) out/src.o out/rootfs.o out/moonlibc.o -o $@
# love for macos: love.raw's objects in its order, as dyld's mach-o (the horn reaches AudioToolbox through
# libSystem's dlopen), so the code is the same bytes in both. unbaked -- the image is its own binary's,
# so the bake runs on the box (test_macos_love)
$(ho)/love-macos.raw: out/moonlibc.o $(moon_o) $(kart_doom_o) out/src.o out/rootfs.o $(moonlibc_src)
	@echo 'MOON	'$@
	@mkdir -p $(dir $@)
	@$(moon0) -rt out/rt -os macos -pie $(moon_o) $(kart_doom_o) out/src.o out/rootfs.o out/moonlibc.o -o $@
# prof_raw: love.raw less the hot.prof and hot.calls it carries
$(ho)/love.praw: out/moonlibc.o $(moon_o) out/prof/src.o out/rootfs.o $(moonlibc_src)
	@echo 'MOON	'$@
	@mkdir -p $(dir $@)
	@$(moon0) -rt out/rt -pie -Wl,--no-gc-sections $(moon_o) $(kart_doom_o) out/prof/src.o out/rootfs.o out/moonlibc.o -o $@
endif

$(ho)/love.1 $(ho)/cook.1 $(ho)/lush.1: $(ho)/%.1: doc/%.md src/tools/mkman.l src/apps/lapiz.l out/lib/love_version.h $(mdep)
	@echo 'LOVE	'$@
	@mkdir -p $(dir $@)
	@$m src/tools/mkman.l doc/$*.md out/lib/love_version.h > $@

lushfiles = src/apps/lush.l
# THE CATS, IN PARTS. three rosters cover almost the same ground -- what kore carries,
# what mooncc carries, what the artifact bakes -- and spelling each out in full is how
# the three drift. the parts are named once here; each roster below is the order it
# wants them in, and a new file joins one part rather than three lists.
kore_head = src/apps/kore/text.l src/apps/kore/u.l src/apps/kore/core.l src/apps/kore/fs.l src/apps/kore/sum.l src/apps/kore/re.l src/apps/kore/lex.l src/apps/kore/yacc.l \
  src/apps/kore/sed.l src/apps/kore/awk.l src/apps/kore/expr.l src/apps/kore/bc.l src/apps/kore/proc.l src/apps/kore/top.l src/apps/kore/less.l \
  src/apps/libra/lint.l src/apps/vi/config.l src/apps/vi/hue.l src/apps/vi/hues.l src/apps/vi/core.l src/apps/vi/vi.l src/apps/kore/ed.l \
  src/apps/kore/diff.l src/apps/kore/patch.l src/apps/dns.l src/apps/nc.l $(lushfiles) \
  src/apps/kore/find.l src/apps/cook.l src/apps/kore/asbook.l src/apps/kore/man.l src/apps/kore/lens.l
# the backends: one file per ISA, then the text faces they share
holo_be = src/love/holo/x64.l src/love/holo/a64.l src/love/holo/t32.l src/love/holo/rv64.l \
  src/love/holo/t16.l src/love/holo/i386.l src/love/holo/reach.l src/love/holo/wasm.l src/love/holo/wasmfn.l src/love/holo/xtensa.l \
  src/love/holo/mips.l src/love/holo/avr.l src/love/holo/text.l src/love/holo/dialect.l
# the object floor every reader of a backend goes out through
holo_obj = src/love/holo/elf.l src/love/holo/obj.l src/love/holo/lds.l src/love/holo/link.l src/love/holo/macho.l
# the kernel's link: kore's alone, mooncc never reads it
holo_ld = src/love/holo/ld.l
# the compiler over them
moon_mid = src/apps/moon/floor.l src/apps/moon/ctab.l src/apps/moon/lex.l src/apps/moon/cpp.l src/apps/moon/parse.l src/apps/moon/cgram.l \
  src/apps/moon/val.l src/apps/moon/gen.l src/apps/moon/ra.l src/apps/moon/nm.l src/apps/moon/lo.l src/apps/moon/lib/mksys.l src/apps/moon/moon.l
# the archives: the codec, then the two containers over it. a kore member rather than
# a crew one because the distro's /bin IS the kore cat -- a userland that cannot open
# a tarball is not one, and these are the tools that open every tarball there is.
# tar before xz and zstd: they read a stream through tar's source
kore_arc = src/apps/gz.l src/apps/tar.l src/apps/xz.l src/apps/bz2.l src/apps/zstd.l src/apps/cpio.l
# the tls stack and the multi-call door that ends kore's cat
kore_net = src/apps/tls/bytes.l src/apps/tls/verify.l src/apps/tls/client.l src/apps/tls/p256.l src/apps/tls/cert.l \
  src/apps/ssh/sha512.l src/apps/ssh/ed25519.l src/apps/ssh/aes.l src/apps/ssh/bcrypt.l src/apps/ssh/client.l \
  src/apps/ssh/server.l src/apps/ssh/cli.l \
  src/apps/png.l src/apps/jpeg.l src/apps/gif.l src/apps/webp.l src/apps/pnm.l src/apps/bmp.l src/apps/qoi.l src/apps/kore/wget.l src/apps/kore/openssl.l src/apps/kore/im.l src/apps/kore/www.l src/apps/kore/net.l src/apps/kore/kore.l
# the crew the artifact carries past kore and mooncc
crewfiles ?= src/apps/json.l src/apps/sb/merge.l src/apps/sb/http.l src/apps/sb/sb.l src/apps/kiosko/kiosko.l \
  src/apps/fat.l \
  src/apps/source.l src/apps/lapiz.l \
  src/apps/libra/salt.l src/apps/libra/spans.l src/apps/libra/libra.l src/apps/vi/hueweb.l src/apps/kiosko/site.l \
  src/apps/harp/harp.l src/apps/harp/ops.l src/apps/harp/play.l src/apps/harp/opl.l src/apps/harp/mus.l src/apps/harp/score.l \
  src/apps/harp/just.l src/apps/harp/drift.l src/apps/harp/tonnetz.l src/apps/harp/phrases.l src/apps/harp/horn.l \
  src/apps/x11.l src/apps/lux/wire.l src/apps/window.l src/apps/lore/lore.l src/apps/mitty/wharf.l src/apps/mitty/slip.l src/apps/stow.l src/apps/harp/synth.l src/apps/wav.l src/apps/flac.l src/apps/icy.l src/apps/ogg.l src/apps/mp3.l src/apps/av.l src/apps/player/bus.l src/apps/player/core.l \
  src/apps/seek.l src/apps/player/tui.l src/apps/mitty/limn.l src/apps/mitty/mooring.l src/apps/font.l src/apps/mitty/mitty.l src/apps/mitty/pier.l src/apps/doom.l src/apps/droid/droid.l src/apps/open.l src/apps/hexedit.l src/apps/mc.l src/apps/help.l \
  src/apps/torrent/benc.l src/apps/torrent/metainfo.l src/apps/torrent/tracker.l src/apps/torrent/peerwire.l src/apps/torrent/swarm.l src/apps/torrent/torrent.l src/apps/pom.l src/apps/crypt.l src/apps/login.l src/apps/opens.l src/apps/tuner.l src/apps/locks.l src/apps/hosts.l src/apps/lanemap.l src/apps/hive.l src/apps/beeverb.l src/apps/roster.l
korefiles = $(kore_head) $(holo_obj) src/love/holo/copy.l $(holo_ld) $(kore_arc) $(kore_net)
# the KERNEL's crew: the host's, and the compiler ahead of it. a metal seat has no
# ambient toolchain, so the one it carries is the only one there is -- `love seed` and
# `cc` on inle are this line. the backends ride because the baked set is x64/a64/rv64.
kcrewfiles = $(holo_be) src/love/holo/gas.l $(moon_mid) $(crewfiles)
moonfiles = src/apps/kore/text.l src/apps/kore/u.l src/apps/kore/asbook.l $(holo_be) src/love/holo/decode.l src/love/holo/gas.l $(holo_obj) $(moon_mid)
# the plain tree's cat and image beside this tree's: out/rt and moonlibc.o are pinned to out/
# as love0 is, and take its image whatever hsuf says
mcc_trees = $(sort out $(ho))
$(addsuffix /.mooncc-cat.list,$(mcc_trees)): force_dist_list
	@mkdir -p $(dir $@)
	@tf=$@.$$$$.tmp; echo '$(moonfiles)' > $$tf; \
	 $(note)
$(addsuffix /.mooncc-cat.l,$(mcc_trees)): %/.mooncc-cat.l: $(moonfiles) %/.mooncc-cat.list
	@echo '$(t_cat)	'$@
	@mkdir -p $(dir $@)
	@cat $(moonfiles) > $@
sbfiles = src/apps/kore/text.l src/apps/kore/diff.l src/apps/dns.l src/apps/sb/merge.l src/apps/sb/http.l src/apps/sb/sb.l
# helm the supervisor -- a prototype init, catted the same way. member order is the
# scope: the unit language, the supervisor over it, the socket over that, the driver last.
helmfiles = src/apps/helm/unit.l src/apps/helm/sup.l src/apps/helm/moor.l src/apps/helm/helm.l
# the sat solver, one module: the reference engines, the dimacs reader, the flat engine, the verb
satfiles = src/apps/sat/sat.l src/apps/sat/dimacs.l src/apps/sat/flat.l src/apps/sat/cli.l
$(ho)/sb: $(sbfiles)
$(ho)/helm: $(helmfiles)
$(ho)/sb $(ho)/helm:
	@echo '$(t_cat)	'$@
	@mkdir -p $(dir $@)
	@{ echo '#!/usr/bin/env -S love'; cat $^; } > $@
	@chmod 755 $@
# each tree its own, baked by the one love0 from that tree's cat: a variant never stales the
# plain tree's moon objects
$(addsuffix /mooncc0.image,$(mcc_trees)): %/mooncc0.image: %/.mooncc-cat.l $(love0)
	@echo 'BAKE	'$@
	@$(love0) -l $< -e '(? ((cite (quote image) (quote bake) "$@") = 1) (quit 0) (quit 1))'

distfiles = $(kore_head) $(holo_be) src/love/holo/decode.l src/love/holo/gas.l \
            $(holo_obj) src/love/holo/copy.l $(holo_ld) $(moon_mid) $(kore_arc) $(kore_net) $(crewfiles)
# carried, not baked: each a carry row in the cat, raised off /love at its unit's first call;
# `love bake --with UNIT` bakes it (src/apps/roster.l). distlist.h lists them after a +
# the spreadsheet
manifestfiles = src/apps/manifest/manifest.l
# the mail reader: mime, the mailbox, smtp and imap under it
chuchofiles = src/apps/chucho/mime.l src/apps/chucho/box.l src/apps/chucho/smtp.l src/apps/chucho/imap.l src/apps/chucho/chucho.l
# classic pic and the preprocessors ahead of it, one module: grap's reader is pic's
picfiles = src/apps/pic/grap.l src/apps/pic/gpic.l src/apps/pic/chem.l src/apps/pic/cli.l
# caja, TeX's engine, and the font metrics under it; mouth, build and exec open caja-tex in that order
cajafiles = src/apps/tfm.l src/apps/caja/box.l src/apps/caja/par.l src/apps/caja/page.l src/apps/caja/doc.l src/apps/caja/cell.l src/apps/caja/mouth.l src/apps/caja/build.l src/apps/caja/exec.l
# kanren and uu: the provers, which only tests, tools and the bench borrow. bee: beeverb.l holds its verb
# lore's engine and games, a unit a file, and the greeter that borrows its saver. lore.l, the
# door and the registry, stays baked: it grows boot's lore module, so no carry row could raise it
lorefiles = src/apps/lore/rove.l src/apps/lore/console.l src/apps/lore/view.l src/apps/lore/flicker.l src/apps/lore/walk.l src/apps/lore/mixer.l src/apps/lore/gamelan.l src/apps/lore/vec.l src/apps/lore/gesture.l src/apps/lore/starmap.l src/apps/lore/sky.l src/apps/lore/said.l src/apps/lore/gpu.l src/apps/lore/mesh.l src/apps/lore/swatch.l src/apps/lore/neon.l src/apps/lore/brush.l src/apps/lore/grove.l src/apps/lore/meadow.l src/apps/lore/tower.l src/apps/lore/story.l src/apps/lore/design.l src/apps/lore/slop.l src/apps/lore/grass.l src/apps/lore/grass99.l src/apps/lore/wade.l src/apps/lore/apartment.l src/apps/lore/dusk.l src/apps/lore/garage.l src/apps/lore/shaft.l src/apps/lore/court.l src/apps/lore/bough.l src/apps/lore/decay.l src/apps/lore/scenery.l src/apps/lore/stones.l src/apps/lore/toys.l src/apps/lore/tumble.l src/apps/lore/world.l src/apps/lore/wad.l src/apps/lore/saver.l src/apps/lore/roll.l src/apps/greet.l
carryfiles = src/apps/kanren.l src/apps/uu.l src/apps/bee.l src/apps/sfdisk.l $(lorefiles) $(helmfiles) $(satfiles) $(manifestfiles) $(chuchofiles) $(picfiles) $(cajafiles) $(filter-out src/apps/lux/wire.l,$(luxfiles))
$(ho)/.dist.list: force_dist_list
	@mkdir -p $(dir $@)
	@tf=$@.$$$$.tmp; echo '$(distfiles)' > $$tf; \
	 $(note)
$(ho)/.carry.list: force_dist_list
	@mkdir -p $(dir $@)
	@tf=$@.$$$$.tmp; echo '$(carryfiles)' > $$tf; \
	 $(note)
$(ho)/.dist-cat.l: $(distfiles) $(ho)/.dist.list $(ho)/.carry.list
	@echo '$(t_cat)	'$@
	@mkdir -p $(dir $@)
	@for f in $(distfiles); do printf '\n(cite (quote verbs) (quote mark) "%s")\n' $$f; cat $$f; done > $@
	@for f in $(carryfiles); do printf '\n(cite (quote verbs) (quote carry) "%s")\n' $$f; done >> $@
	@printf '\n(cite (quote verbs) (quote mark) ())\n' >> $@
	@printf '\n(cite (quote glaze) (quote srcdrop) ())\n' >> $@
# the kore set alone, the cat a small kernel bakes (src/inle/teensy41's): what kmain's own egg
# lane loads, the crew left to /love. the lush cat is kore's head with no door: the shell, its
# builtins and love, for a kernel that lives in its own ram
out/.kore-cat.l: $(korefiles)
out/.lush-cat.l: $(kore_head)
out/.kore-cat.l out/.lush-cat.l: out/lib/korelist.h
	@echo '$(t_cat)	'$@
	@for f in $(filter %.l,$^); do printf '\n(cite (quote verbs) (quote mark) "%s")\n' $$f; cat $$f; done > $@
	@printf '\n(cite (quote verbs) (quote mark) ())\n' >> $@
	@printf '\n(cite (quote glaze) (quote srcdrop) ())\n' >> $@
out/lib/distlist.h: Makefile
	@mkdir -p out/lib
	@tf=$@.$$$$.tmp; printf '"%s"\n' '$(distfiles) + $(carryfiles)' > $$tf; \
	 $(note)
.PHONY: dist dist-seed

dist_ver  := $(love_base)
dist_stamp ?= 0
src_tree = out/src.tree
ifneq ($(HCC),)
dist-seed:
	$(error dist: the HCC flavor is a differential, not the artifact -- drop HCC=)
else
dist-seed: $(ho)/love
endif
dist: dist-seed   # the binary, carrying its own source

# what a release is not: the benches and the board seats. the wasm seat rides -- a
# laid tree serves its own page (`love site`) -- and the page's generated files are
# .sbignore's to drop, which selfpack reads too. each nom is matched as a path prefix
# at a segment boundary (src/tools/selfpack.l).
dist_drop = bench
# the codec of each src.tree section (selfpack -c): deflate where every mooncc or tls run reads
# (index, moon, seat), lzma2 where one read a bake or a full lay pays for is worth the bytes
tree_codecs = bake=lzma2,lisp=lzma2,c=lzma2,rest=lzma2
.PHONY: force_src
force_src: ;
# force_src: the artifact packs the tree as it is, so make cannot know the prerequisites;
# selfpack rewrites the container only when the content moved, and says so only then.
# the roster is the bake section, what a carried-source bake decodes alone (main.c).
$(src_tree): force_src $(love0) $(ho)/.dist.list
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= LOVE_BUDGET_MB=256 $(love0) src/tools/selfpack.l -c $(tree_codecs) $@ love-$(dist_ver) $(dist_stamp) $(ho)/.dist.list $(dist_drop)

out/src.o: $(src_tree) src/tools/mksrc.l $(holocat_dep) $(love0)
	@echo 'HOLO	'$@
	@$(love0) $(holocat) src/tools/mksrc.l $(src_tree) $@ $(hosta)
out/prof/src.tree: force_src $(love0) $(ho)/.dist.list
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= LOVE_BUDGET_MB=256 $(love0) src/tools/selfpack.l -c $(tree_codecs) $@ love-$(dist_ver) $(dist_stamp) $(ho)/.dist.list $(dist_drop) src/tools/hot.prof src/tools/hot.calls
out/prof/src.o: out/prof/src.tree src/tools/mksrc.l $(holocat_dep) $(love0)
	@echo 'HOLO	'$@
	@$(love0) $(holocat) src/tools/mksrc.l out/prof/src.tree $@ $(hosta)
# the machine's own files (src/inle/rootfs/): a second initrd, walked at the root of every inle
# boot where the tree's is walked under /love. one tar, carried under rootfs
# beside the source blob on every link that carries one.
rootfs_files = $(wildcard src/inle/rootfs/* src/inle/rootfs/*/* src/inle/rootfs/*/*/*)
out/rootfs.tar: $(rootfs_files) src/tools/mkrootfs.l $(love0)
	@echo 'LOVE	'$@
	@mkdir -p $(dir $@)
	@LOVE_NO_IMAGE= $(love0) src/tools/mkrootfs.l src/inle/rootfs $@
out/rootfs.o: out/rootfs.tar src/tools/mkblob.l $(holocat_dep) $(love0)
	@echo 'HOLO	'$@
	@LOVE_NO_IMAGE= $(love0) $(holocat) src/tools/mkblob.l $< $@ rootfs $(hosta)

# this roster must cover what mcsrctext walks (src/apps/moon/moon.l): the carried archives are
# stamped with an identity hashed over include/ and lib/ ENTIRE, so a source file the roster
# misses leaves a stamp no link can match, and every link falls to member-compiling.
rt_slice = $(wildcard src/apps/moon/include/*.h src/apps/moon/include/*/*.h \
                      src/apps/moon/lib/*.l src/apps/moon/lib/*.c src/apps/moon/lib/avr/*.c src/apps/moon/lib/avr/*.h \
                      src/apps/moon/lib/moonlibc/*.c src/apps/moon/lib/moonlibc/*.h \
                      src/apps/moon/lib/moonlibc/*/*.c src/apps/moon/lib/moonlibc/*/*.h \
                      src/apps/moon/lib/moonlibc/math/*.c)
# the members compile in groups, one archive per (isa, group) under out/rt -- a directory
# of moonlibc, or a letter range of sys/, so a file never changes group. each group
# parses impl.h once; one process per member would pay it 630 times. the join lays them
# in roster order, whichever object arch it is for.
rt_lib = src/apps/moon/lib/moonlibc
rt_h = $(wildcard src/apps/moon/include/*.h src/apps/moon/include/*/*.h $(rt_lib)/*.h $(rt_lib)/*/*.h)
# the one roster: mkrt.l lays a frame per isa its groups name, and runtime-ar finds it by name.
# wasm alone lays no mksys leaves: its jumps are wasmfn's
rt_all = x64 a64 rv64 i386 t32a rv32 mips wasm t16 t32 t32sp xtensa
# the isas out/love carries: its own. the rest a lane takes off out/rt by -rt, and a user's
# link from the cache, compiled at its first use
rt_isas ?= $(hosta)
rt_nosys = wasm
rt_groups = sys-af sys-gl sys-mr sys-sz top net string signal fmt stdio math ctype mem proc dirent env search
rt_sysrange = $(filter $(foreach c,$(1),$(rt_lib)/sys/$c%),$(wildcard $(rt_lib)/sys/*.c))
rt_src_sys-af = $(call rt_sysrange,a b c d e f)
rt_src_sys-gl = $(call rt_sysrange,g h i j k l)
rt_src_sys-mr = $(call rt_sysrange,m n o p q r)
rt_src_sys-sz = $(call rt_sysrange,s t u v w x y z)
rt_src_top = $(wildcard $(rt_lib)/*.c) src/apps/moon/lib/mksys.l
rt_src = $(if $(rt_src_$(1)),$(rt_src_$(1)),$(wildcard $(rt_lib)/$(1)/*.c))
# the 32-bit isas have no 64-bit divide: their rosters carry rt.c's helpers too
rt_src_rt = src/apps/moon/lib/rt.c
$(foreach i,i386 t32a rv32 mips t16 t32 t32sp xtensa,$(eval rt_groups_$i = $$(rt_groups) rt))
rt_gs = $(if $(rt_groups_$(1)),$(rt_groups_$(1)),$(rt_groups))
rt_isa_a = $(foreach g,$(call rt_gs,$(1)),out/rt/$(1)/$g.a)
rt_a = $(foreach i,$(rt_isas),$(call rt_isa_a,$i))
rt_all_a = $(foreach i,$(rt_all),$(call rt_isa_a,$i))
define rtgroup
out/rt/$(1)/$(2).a: $$(call rt_src,$(2)) $$(rt_h) src/tools/mkrt.l $$(rtlove_dep) $$(love0)
	@echo 'MOON	'$$@
	@mkdir -p $$(dir $$@)
	@$$(rtlove) src/tools/mkrt.l -m $$@ $(1) $$(patsubst %/mksys.l,$(if $(filter $(rt_nosys),$(1)),,mksys),$$(call rt_src,$(2)))
endef
$(foreach i,$(rt_all),$(foreach g,$(call rt_gs,$i),$(eval $(call rtgroup,$i,$g))))
# the lanes link every isa: each runtime built here, which their -rt names
host: $(rt_all_a)
# hosted t32's, for a port whose own linker pulls members (teensy41's kernel)
rt_t32a_a = $(foreach g,$(rt_groups_t32a),out/rt/t32a/$g.a)
out/rt/t32a.list: force_dist_list $(rt_t32a_a)
	@mkdir -p out/rt; tf=$@.$$$$.tmp; echo '$(rt_t32a_a)' > $$tf; \
	 $(note)
# the roster as a noted list, so a config.mk that drops an isa lays the join again
out/rt/.isas.list: force_dist_list
	@mkdir -p out/rt; tf=$@.$$$$.tmp; echo '$(rt_isas)' > $$tf; \
	 $(note)
out/moonlibc.o: $(rt_a) $(rt_slice) src/tools/mkrt.l $(rtlove_dep) $(love0) out/rt/.isas.list
	@echo 'HOLO	'$@
	@$(rtlove) src/tools/mkrt.l $@ $(hosta) $(rt_a)

xqemu_x64  = qemu-x86_64
xqemu_a64 = qemu-aarch64
xqemu_rv64 = qemu-riscv64
# a kernel built for another arch on the roster is that arch's lane: its love is the one
# transposed. wasm is no lane's
xa ?= $(if $(filter x64 a64 rv64 t32,$(filter-out $(hosta),$a)),$a,$(if $(filter a64,$a),x64,a64))
# arm is t32's old spelling
override xa := $(patsubst arm,t32,$(xa))
xqemu  = $(xqemu_$(xa))
ifeq ($(filter $(xa),x64 a64 rv64 t32),)
$(error x-lane: no such arch `$(xa)' -- the roster carries x64 a64 rv64 t32)
endif
xd = out/x-$(xa)
# the objects mirror the source tree, and this lane links its binary to $(xd)/love --
# which src/love/*.c would land on. they get a root of their own, as the host lane's out/o is
xod = $(xd)/o
# the OS the cross lay is for. empty is this machine's, which mooncc reads off love-os --
# the answer on every hosted seat, and no answer at all on inle, where we ARE the kernel.
# a seed from such a seat names one (src/apps/source.l) and it rides in here.
xos ?=
# a lane's love is hosted: t32's objects are its hosted key's, and the tools below take the key
xkey = $(if $(filter t32,$(xa)),t32a,$(xa))
moonx = $(moon0) -t $(xkey) $(if $(xos),-os $(xos))
$(eval $(call moonlane,x,xod,moonx,xa))

$(xd)/src.o: $(src_tree) src/tools/mksrc.l $(holocat_dep) $(love0)
	@echo 'HOLO	'$@
	@$(love0) $(holocat) src/tools/mksrc.l $(src_tree) $@ $(xkey)
$(xd)/rootfs.o: out/rootfs.tar src/tools/mkblob.l $(holocat_dep) $(love0)
	@echo 'HOLO	'$@
	@LOVE_NO_IMAGE= $(love0) $(holocat) src/tools/mkblob.l $< $@ rootfs $(xkey)
# a lane's love carries its own isa's runtime, as the host's does
$(xd)/moonlibc.o: $(call rt_isa_a,$(xkey)) $(rt_slice) src/tools/mkrt.l $(rtlove_dep) $(love0)
	@echo 'HOLO	'$@
	@$(rtlove) src/tools/mkrt.l $@ $(xkey) $(call rt_isa_a,$(xkey))
$(xd)/love: $(x_o) $(xd)/src.o $(xd)/rootfs.o $(xd)/moonlibc.o
	@echo 'MOON	'$@
	@$(moonx) -rt out/rt $(if $(filter t32,$(xa)),,-pie) -Wl,--no-gc-sections $(x_o) $(xd)/src.o $(xd)/rootfs.o $(xd)/moonlibc.o -o $@
# baked where it runs, so a kernel transposed from it wakes as the host lane's does
$(xd)/love.baked: $(xd)/love $(ho)/.dist-cat.l src/tools/xbake.sh $(ho)/love
	@echo 'BAKE	'$@
	@sh src/tools/xbake.sh $(ho)/love $(xa) $(xqemu) $< $(ho)/.dist-cat.l $@
# the lane's objects by name, for a port that links them (src/inle/teensy41's kernel face)
$(xd)/o.list: force_dist_list $(x_o)
	@tf=$@.$$$$.tmp; echo '$(x_o)' > $$tf; \
	 $(note)
fat = out/dist/love-fat
.PHONY: dist-fat
dist-fat: $(ho)/love $(xd)/love src/tools/fatpack.l
	@mkdir -p out/dist
	@$(love0) src/tools/fatpack.l $(fat) $a $(ho)/love $(xa) $(xd)/love
	@chmod +x $(fat)

huefiles = src/apps/vi/config.l src/apps/vi/hue.l src/tools/hue2vim.l
$(ho)/syntax.vim: $(huefiles) $(m)
	@echo 'LOVE	'$@
	@mkdir -p $(dir $@); t=$@.$$$$.tmp; \
	  cat $(huefiles) | env -u LOVE_NO_IMAGE $(m) > $$t && test -s $$t && mv -f $$t $@ \
	    || { rm -f $$t; echo "FAIL: $@ empty (hue2vim.l failed)"; exit 1; }
.PHONY: syntax
syntax: $(ho)/syntax.vim
# --- the distro lane --------------------------------------------------------
# the love-native Linux distro: an initramfs where love is /init. The LFS
# toolchain phase is already solved elsewhere (a gcc-free static love, `make test_raw`), so
# a bootable system is just PACKAGING what is green: love as pid 1, kore as the
# busybox-style userland, lush as the console shell.
#
#   make distro-initramfs   -> out/distro/initramfs.cpio.gz
#   make distro-run         -> boot it under qemu on a stock kernel
#
# The kernel stays the one imported artifact (BZIMAGE, default the host's).

# THE CUT IS OURS END TO END NOW -- kore's find, src/apps/cpio.l and src/apps/gz.l where the
# host's find | cpio | gzip -9 stood. $(mabs) because the pack runs INSIDE a `cd`, and
# $m is spelled relative to the tree root.
mabs         = $(abspath $m)
distro_dir   = out/distro
distro_root  = $(distro_dir)/root
distro_img   = $(distro_dir)/initramfs.cpio.gz
# the base love MUST be static -- a bare initramfs has no ld.so or glibc. love-raw is it:
# gcc-free, our own linker over moonlibc, and 935K against the baked love's ~11M, which is
# what an initramfs wants carried into RAM. `make test_raw` lays it.
distro_love    = $(wildcard out/love-raw)
# kore applets to expose as argv[0] symlinks (kore dispatches on the basename).
distro_applets = ls cat head tail wc sort uniq grep sed awk find cut tr nl rev cp mv rm \
                 mkdir rmdir ln touch pwd chmod basename dirname seq yes true \
                 false env sleep kill xargs diff \
                 gzip gunzip zcat tar cpio \
                 dd xxd strings cal timeout which tty clear hostname

# The host kernel is the default imported artifact; override with `make BZIMAGE=...`.
BZIMAGE ?= /boot/vmlinuz-linux

.PHONY: distro-initramfs distro-run distro-smoke
distro-initramfs: $(distro_img)
$(distro_img): src/apps/init/boot.l $(lushfiles) $(korefiles) $(distro_love)
	@test -n "$(distro_love)" || { echo "distro: no out/love-raw -- run 'make test_raw' to lay it"; exit 1; }
	@echo 'LOVE	'$@
	@rm -rf $(distro_root)
	@mkdir -p $(distro_root)/bin $(distro_root)/lib $(distro_root)/proc $(distro_root)/sys $(distro_root)/dev $(distro_root)/tmp $(distro_root)/apps
	@cp src/apps/init/boot.l $(distro_root)/init && chmod 755 $(distro_root)/init
	@cp $(distro_love) $(distro_root)/bin/love && chmod 755 $(distro_root)/bin/love
	@cat $(lushfiles) > $(distro_root)/lib/sh.l
# src/apps/dns.l RIDES ALONG OR THE WHOLE TOOLBOX DIES: src/apps/nc.l, a korefiles member,
# probes for the `dial` nif at load and says (borrow 'dns) when it is absent -- which it is
# in love-raw -- and an initramfs with no /apps/dns.l answers that with a scare that takes
# the whole cat down. The symptom is every applet gone, not a quiet nc.
	@cp src/apps/dns.l $(distro_root)/apps/dns.l
	@{ echo '#!/bin/love'; cat $(korefiles); } > $(distro_root)/lib/kore.l && chmod 755 $(distro_root)/lib/kore.l
	@for a in $(distro_applets) sh lush; do ln -sf ../lib/kore.l $(distro_root)/bin/$$a; done
	@( cd $(distro_root) && $(mabs) find . | $(mabs) cpio -o --quiet ) | $(mabs) gzip > $@
	@echo "  packed $$($(mabs) gzip -l $@ | $(mabs) awk 'NR==2{print $$2}') bytes -> $@"

# Direct kernel boot, no bootloader: rdinit=/init makes love pid 1. KVM when the host
# offers it -- TCG is too slow to reach the console inside a smoke window.
distro_accel := $(shell test -e /dev/kvm && echo -enable-kvm -cpu host)
# 2G: love reserves a two-space GC heap at startup, so pid1 love PLUS a forked child
# each need one -- 512M overflows (execve -> ENOMEM). Override with QMEM=.
QMEM ?= 2048
distro_qemu = qemu-system-x86_64 -m $(QMEM) $(distro_accel) -kernel $(BZIMAGE) -initrd $(distro_img) \
              -append "console=ttyS0 earlyprintk=serial,ttyS0 rdinit=/init panic=-1" \
              -serial stdio -display none -no-reboot
distro-run: $(distro_img)
	@test -r "$(BZIMAGE)" || { echo "distro-run: no kernel at $(BZIMAGE) -- set BZIMAGE=..."; exit 1; }
	exec $(distro_qemu)

# Non-interactive smoke: boot, feed `ls /proc` to the console, prove love came up as pid 1
# with /proc mounted and the kore userland running, then kill qemu. the trailing sleep
# holds stdin open, keeping the shell out of an EOF-respawn loop.
distro-smoke: $(distro_img)
	@test -r "$(BZIMAGE)" || { echo "distro-smoke: no kernel at $(BZIMAGE)"; exit 1; }
	@echo "-- booting (10s capture) --"
	@( printf 'ls /proc\n'; sleep 8 ) | timeout 10 $(distro_qemu) 2>/dev/null | tee $(distro_dir)/boot.log || true
	@echo "-- checks --"
	@grep -q "love as PID 1" $(distro_dir)/boot.log && echo "  OK love is pid 1" || { echo "  FAIL not pid 1"; exit 1; }
	@grep -q "mount proc on /proc -> ok" $(distro_dir)/boot.log && echo "  OK /proc mounted" || { echo "  FAIL /proc"; exit 1; }
	@grep -q "start the console shell" $(distro_dir)/boot.log && echo "  OK reached shell handoff" || { echo "  FAIL no shell"; exit 1; }
	@grep -qE "ls /proc -> exit 0, [1-9]" $(distro_dir)/boot.log && echo "  OK kore userland runs (ls /proc, forked+captured)" || { echo "  FAIL userland self-check"; exit 1; }
	@echo "-- distro smoke passed --"

ko = out$(hsuf)

# the kernel's verbs; its gates are test/test.mk's.
.PHONY: kmain_o run run-$a run-sh run-headless init-container uefi

# love's own mooncc, and the artifact that answers it. the compiler IS the shipped
# binary, so nothing foreign builds the kernel and there is no second cc to name.
# LOVE_NO_IMAGE= leads: an egg-booted love has no verbs.
mooncc = LOVE_NO_IMAGE= $m mooncc
mooncc_dep = $(mdep)

# a board under the arch: kb=pi takes $a/pi/*.c over the same-named $a/*.c, defines k_pi,
# and names the odir, the elf and the boot stub $a$(kb)
ka = $a$(kb)
kb_c = $(if $(kb),$(wildcard $(S)/inle/$a/$(kb)/*.c),)
kcppflags += $(if $(kb),-Dk_$(kb),)
# this machine's metal files, and the three TUs only a kernel has a frontend for.
k_arch_c = $(filter-out $(addprefix $(S)/inle/$a/,$(notdir $(kb_c))),$(wildcard $(S)/inle/$a/*.c)) $(kb_c)
k_free_c = $S/inle/kmain.c $S/inle/blk.c $S/inle/hda.c $S/inle/sys.c $S/inle/efi.c
# ..and doom, named here and not in its lane below: a rule's targets and prerequisites
# are fixed where the rule is read, and every rule that links these is above that lane
ifdef DOOM
k_free_c += $S/inle/doom.c $S/inle/doomsnd.c
doom_d = $(dl)/doomgeneric/doomgeneric
doom_drop = $(wildcard $(doom_d)/doomgeneric_*.c $(doom_d)/i_allegro*.c $(doom_d)/i_sdl*.c)
doom_c = $(filter-out $(doom_drop),$(wildcard $(doom_d)/*.c))
endif
# the runtime slice moonlibc's own roster names, member by member -- the way a link with
# addresses names one. $a=wasm empties it: that link pulls a member when its defs meet an
# owed symbol, so spelling the set here would only compile what the ledger already answers.
k_libc_c = $(c_c)
# the whole kernel compile, in link order: the runtime and its math floor, moonlibc, the
# metal, the free trio -- and $(host_c) itself, because the kernel runs the same frontend the
# host does (the console's engine, painter and fonts ride src/love/cb.c). taking that roster
# rather than copying it is what lets a new src/inle/<app>.c reach the kernel with no rule edit.
k_c = $(love_c) \
  $(k_libc_c) $(k_arch_c) $(k_free_c) $(host_c)
k_h = $(love_h) $(S)/love/archive/ustar.h $(S)/love/archive/srctree.h $(wildcard $(S)/inle/*.h) $(wildcard $(S)/inle/$a/*.h)

k_odir = $(ko)/$(ka)
k_elf = $(ko)/love-$(ka).elf
k_pie = $(k_odir)/love.pie
# ..and the wasm seat's own end of the lane: one module, no elf to transpose it to,
# and one name -- wasm is nobody's arch, so the seat's letter is not in it
k_mod = $(ko)/love.wasm

# the lays and the machine tail live under $(k_odir)/$a/ so vec.o and sys.o do not
# collide with the core objects of the same name.
k_lay_o = $(k_odir)/$a/vec.o
k_boot_o = $(k_odir)/$a/boot.o
k_tail_o = $(k_odir)/$a/sys.o
# $(k_free_o) alone is named apart: `make kmain_o` is the ports' door to it.
k_free_o = $(k_free_c:$(S)/%.c=$(k_odir)/%.o)
# what a link WITH ADDRESSES carries beside the TUs: the vector lay, the machine tail,
# the roster runtime. a wasm module has none, so lay and resolve never see it and $a=wasm
# empties this too -- the source blob stays, the one object both lanes want.
k_doom_o = $(if $(DOOM),$(patsubst $(doom_d)/%.c,$(k_odir)/doom/%.o,$(doom_c)) $(k_odir)/doom/wad.o,)
k_mach_o = $(k_lay_o) $(k_tail_o) $(k_odir)/moonlibc.o $(k_doom_o)
k_o = $(k_c:$(S)/%.c=$(k_odir)/%.o) $(k_mach_o) $(k_odir)/src.o $(k_odir)/rootfs.o

kcppflags := \
  -I$(k_odir) \
  -I. -Isrc/love -Isrc/inle -Iout/lib -I$(S)/love/quay -I$(R) \
  -I$(S)/apps/moon/include \
  $(kcppflags)
kcc = $(mooncc) $(kcppflags) -t $a

kernel: $(k_elf)

$(k_odir)/love/cb.o: src/love/quay/quay.c src/love/quay/nif.c src/love/quay/quay.h src/love/quay/cp437.h src/love/quay/paint.c src/love/quay/cga_8x8.c src/love/quay/cleat_8x16.c
$(k_odir)/moonlibc.o: $(rt_a) $(rt_slice) src/tools/mkrt.l $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@$m src/tools/mkrt.l $@ $a $(rt_a)
$(k_odir)/src.o: $(src_tree) src/tools/mksrc.l $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@LOVE_NO_IMAGE= $m src/tools/mksrc.l $(src_tree) $@ $a
$(k_odir)/rootfs.o: out/rootfs.tar src/tools/mkblob.l $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@LOVE_NO_IMAGE= $m src/tools/mkblob.l $< $@ rootfs $a
$(k_pie): $(k_o) $(mdep)
	@echo 'MOON	'$@
	@mkdir -p "$(dir $@)"
	@$(mooncc) -pie -t $a $(k_o) -o $@

# THE WASM SEAT, and the whole of what it does differently: two rosters emptied above
# (the doom objects stay: they are C like any other, and the flag is a link input here
# as it is for the host), and this link in place of the -pie one -- everything up to
# `-t $a` is the lane the metal seats take. the module is where it ends; there is no
# address space for an elf, so $(k_elf) and its transpose have no wasm twin.
ifeq ($a,wasm)
k_libc_c =
k_mach_o = $(k_doom_o)
$(k_mod): $(k_o) $(mdep)
	@echo 'MOON	'$@
	@mkdir -p "$(dir $@)"
	@$(mooncc) -t $a -Wl,--export-all $(k_o) -o $@
endif
transpose_l = $S/apps/kore/text.l $S/apps/kore/u.l $S/apps/kore/asbook.l \
  $S/love/holo/elf.l $S/love/holo/obj.l $S/love/holo/lds.l $S/love/holo/link.l $S/tools/transpose.l
$(k_odir)/transpose.list: force_dist_list
	@mkdir -p "$(dir $@)"
	@tf=$@.$$$$.tmp; echo '$(transpose_l)' > $$tf; \
	 $(note)
$(k_odir)/transpose.l: $(transpose_l) $(k_odir)/transpose.list
	@echo '$(t_cat)	'$@
	@mkdir -p "$(dir $@)"
	@{ echo "(borrow 'holo)"; cat $S/apps/kore/text.l $S/apps/kore/u.l; \
	   echo "(borrow 'kore)"; cat $(filter-out $S/apps/kore/text.l $S/apps/kore/u.l,$(transpose_l)); } > $@

# at the host's own arch the elf is the shipped love transposed, with $(kart_o) laid
# past its data and bound to its doors, and it WAKES the image the binary carries. an arch
# whose processes run love (a src/inle/<arch>/proc.c) transposes the cross lane's love the
# same way, its hosted bodies the processes' own, baked on its arch (src/tools/xbake.sh); a
# board (kb=) too, with its own metal files (xbkart, below).
# $(k_pie) is the other lane -- a machine this one cannot run, built from source in one
# link, the kernel's bodies bound in. test_disk rides the transpose, test_kernel_rv64 the pie.
k_pie_in = $(k_pie)
k_pie_dep =
k_pie_o =
ifeq ($a,$(hosta))
k_pie_in = $(ho)/love
k_pie_dep = $(mooncc_dep)
k_pie_o = $(kart_ko)
else
ifneq ($(and $(filter $a,$(xa)),$(wildcard $S/inle/$a/proc.c)),)
# rv64 has no host to bake on: its raw love goes in, and the boot bakes (seat.l's k-image)
k_pie_in = $(if $(filter rv64,$a),$(xd)/love,$(xd)/love.baked)
k_pie_o = $(if $(kb),$(xbkart_o),$(xkart_o))
endif
endif
$(k_elf): $(k_odir)/transpose.l $(k_pie_in) $(k_pie_dep) $(k_boot_o) $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@$m $(k_odir)/transpose.l $(k_pie_in) $(k_boot_o) $@ $(ka) $(k_pie_o) && test -s $@

# the pi's firmware and qemu's raspi load a flat image, not an elf
$(ko)/love-$(ka).img: $(k_elf) $S/tools/kflat.l $(mdep)
	@echo 'HOLO	'$@
	@$m $S/tools/kflat.l $(k_elf) $@ && test -s $@

out/lib/korelist.h: Makefile
	@mkdir -p out/lib
	@tf=$@.$$$$.tmp; printf '"%s"\n' '$(korefiles)' > $$tf; \
	 $(note)

# the crew roster, the same one line: these files are NOT in the kernel's cat, so the
# order is all the kernel carries and the members come off /love when a verb is asked
# for. one line, because a name does not say which file holds it -- story lives in
# src/apps/lore/, xwire in src/apps/lux/wire.l, and sb spans three that must load in order.
out/lib/crewlist.h: Makefile
	@mkdir -p out/lib
	@tf=$@.$$$$.tmp; printf '"%s"\n' '$(kcrewfiles)' > $$tf; \
	 $(note)

# the seat text kmain.c runs on both lanes, one literal like the ports' prel and post; and
# the tasks text under it, which main.c bakes too
out/lib/seat.h out/lib/tasks.h: out/lib/%.h: src/inle/%.l src/tools/lcat.l $(love0)
	@echo 'LOVE	'$@
	@mkdir -p out/lib
	@$(lcat_love) src/tools/lcat.l $< > $@

# every $(k_c) source, wherever in the tree it lives, lands under $(k_odir) by its path.
# `test -s`: an empty object reaches the link as a shape error naming neither file, and
# no object of either flavour is ever legitimately empty.
$(k_odir)/%.o: $(S)/%.c $(k_h) $(mooncc_dep) out/lib/baked.h out/lib/distlist.h out/lib/korelist.h out/lib/crewlist.h out/lib/seat.h out/lib/tasks.h
	@echo 'MOON	'$@
	@mkdir -p "$(dir $@)"
	@$(kcc) -c $< -o $@ && test -s $@

# kmain_o -- the kernel frontend, COMPILED AND NOTHING MORE, at whatever arch the caller's
# `a=` says; the odir is spelled here so a caller never re-derives it.
kmain_o: $(k_free_o)

# THE SEAT: the metal objects a transpose lays beside the one binary; `love seed kernel` compiles
# them from the source it carries and transposes itself to a bootable elf. one shape,
# worn once per machine -- $(call kart,ROSTER,DIRVAR,CCVAR,ARCHVAR[,CVAR]), every argument but
# the first a variable NAME so the body stays deferred; CVAR names the metal files, else the
# arch's own. an arch with no src/inle/<arch>/ carries no seat and its roster is empty.
kart_inc = -I$(ho) -I. -Isrc/love -Isrc/inle -Iout/lib -I$R \
  -I$S/love/quay -I$S/apps/moon/include
# kmain.c's own bake is the two ROSTERS -- the kore cat's order, and the crew's, which it
# carries the order of and reads the members of off /love -- and the seat text. the egg
# and the module set are src/love/cats.c's, and that object rides the host lane above.
kart_bake = out/lib/korelist.h out/lib/crewlist.h out/lib/seat.h out/lib/tasks.h
define kart
$(1)_h = $$(love_h) $$S/inle/k.h $$S/inle/kboot.h $$S/love/archive/ustar.h $$S/love/archive/srctree.h $$(wildcard $$S/inle/$$($(4))/*.h)
$(1)_arch_o = $$(patsubst $$S/%.c,$$($(2))/%.o,$$(if $(5),$$($(5)),$$(wildcard $$S/inle/$$($(4))/*.c)))
$(1)_kern_o = $$(k_free_c:$$S/%.c=$$($(2))/%.o)
$(1)_o = $$(if $$($(1)_arch_o),$$($(1)_kern_o) \
  $$($(1)_arch_o) $$($(2))/kvec.o,)
$(1)_lay_l = $$S/apps/kore/text.l $$S/apps/kore/u.l $$S/apps/kore/asbook.l \
  $$S/love/holo/$$($(4)).l $$S/love/holo/elf.l $$S/love/holo/obj.l
# the kernel-only trio and the per-ISA seat take one flag set and one rule -- named
# lists, so the frontend's own %.o rule above cannot claim them.
$$($(1)_kern_o) $$($(1)_arch_o): $$($(2))/%.o: $$S/%.c $$($(1)_h) $$(kart_bake) $$(moon0_dep)
	@echo 'MOON	'$$@
	@mkdir -p "$$(dir $$@)"
	@$$($(3)) $$(kart_inc) -c $$< $$@
$$($(2))/mkvec.l: $$S/inle/mkvec.l $$($(1)_lay_l)
	@echo '$(t_cat)	'$$@
	@mkdir -p "$$(dir $$@)"
	@{ echo "(borrow 'holo)"; cat $$S/apps/kore/text.l $$S/apps/kore/u.l; \
	   echo "(borrow 'kore)"; cat $$(filter-out $$S/apps/kore/text.l $$S/apps/kore/u.l,$$($(1)_lay_l)) $$<; } > $$@
# the vector lay, under whatever love a fresh tree has (mksys's own idiom)
$$($(2))/kvec.o: $$($(2))/mkvec.l $$(love0)
	@echo 'HOLO	'$$@
	@mkdir -p "$$(dir $$@)"
	@LOVE_NO_IMAGE= $$(love0) -l $$< -q -e '(lay-vec "$$@" "$$($(4))")' && test -s $$@
endef
$(eval $(call kart,kart,moon_d,moonc,hosta))
$(eval $(call kart,xkart,xod,moonx,xa))
# a board: the cross lane's, its metal files the board's and k_$(kb) defined
ifdef kb
xbod = $(xod)/$(kb)
moonxb = $(moonx) -Dk_$(kb)
$(eval $(call kart,xbkart,xbod,moonxb,xa,k_arch_c))
endif
# the objects alone, for `love seed kernel`: it drives this from the carried tree
kart_objs: $(kart_o)
	@echo '$(kart_o)' > out/kart.list

ifdef DOOM
kcppflags += -I$(doom_d) -I$S/inle/doom -DFEATURE_SOUND
$(k_odir)/doom/%.o: $(doom_d)/%.c $(mooncc_dep)
	@echo 'DOOM	'$@
	@mkdir -p "$(dir $@)"
	@$(kcc) -c $< -o $@
$(k_odir)/doom/wad.o: $(dl)/doom1.wad src/tools/mkblob.l $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@LOVE_NO_IMAGE= $m src/tools/mkblob.l $< $@ doom_wad $a
# and the same set on the KART lane, which is where the host's own kernel is
# built (plan C2: the artifact carries it) -- so `make kernel DOOM=1` at $(hosta)
# rides these and the cross odir rides the rows above.
kart_inc += -I$(doom_d) -I$S/inle/doom -DFEATURE_SOUND
kart_doom_o = $(moon_d)/inle/doom.o $(moon_d)/inle/doomsnd.o \
  $(patsubst $(doom_d)/%.c,$(moon_d)/doom/%.o,$(doom_c)) $(moon_d)/doom/wad.o
$(moon_d)/doom/%.o: $(doom_d)/%.c $(moon0_dep)
	@echo 'DOOM	'$@
	@mkdir -p "$(dir $@)"
	@$(moonc) $(kart_inc) -c $< $@
$(moon_d)/doom/wad.o: $(dl)/doom1.wad src/tools/mkblob.l $(holocat_dep) $(love0)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@LOVE_NO_IMAGE= $(love0) $(holocat) src/tools/mkblob.l $< $@ doom_wad $(hosta)
endif

# doom's nifs ride the hosted link, their kernel names doors; the transpose lays the rest
kart_ko = $(filter-out $(kart_doom_o),$(kart_o))
$(ho)/love.raw $(ho)/love.cand.raw $(ho)/love.praw: $(kart_doom_o)
$(k_elf): $(k_pie_o)

$(k_odir)/love/love.o: out/lib/love_version.h
kcppflags += -DLvHaveVersionH      # only src/love/love.c reads it; cook has no target-specific variable

klay_l = $S/apps/kore/text.l $S/apps/kore/u.l $S/apps/kore/asbook.l \
  $S/love/holo/$a.l $S/love/holo/elf.l $S/love/holo/obj.l
$(k_odir)/mkvec.l $(k_odir)/mkboot.l: $(k_odir)/%.l: $S/inle/%.l $(klay_l)
	@echo '$(t_cat)	'$@
	@mkdir -p "$(dir $@)"
	@{ echo "(borrow 'holo)"; cat $S/apps/kore/text.l $S/apps/kore/u.l; \
	   echo "(borrow 'kore)"; cat $(filter-out $S/apps/kore/text.l $S/apps/kore/u.l,$(klay_l)) $<; } > $@


# `test -s`: an empty object is the failure this build cannot see -- it links, and the
# kernel boots into nothing.
$(k_lay_o): $(k_odir)/$a/%.o: $(k_odir)/mk%.l $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@$m -l $< -q -e '(lay-$* "$@" "$a")' && test -s $@
$(k_boot_o): $(k_odir)/$a/%.o: $(k_odir)/mk%.l $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@$m -l $< -q -e '(lay-$* "$@" "$(ka)")' && test -s $@

# the machine tail rides the host's own cat (flavour-neutral, one cut for every
# consumer); only the entry names the arch.
$(k_tail_o): $(mdep)
	@echo 'HOLO	'$@
	@mkdir -p "$(dir $@)"
	@$m -q -e "((cite 'moon 'mksys-$a) \"$@\")" && test -s $@

k_kvm = $(if $(and $(wildcard /dev/kvm),$(filter x64,$a),$(filter x64,$(hosta))),-enable-kvm -cpu host,)
# the sound card: an HDA controller with one output codec, on the host's own audio.
# QAUDIO names qemu's backend (`qemu-system-x86_64 -audiodev help`); none is silent.
QAUDIO ?= pipewire
k_qemu_x64 = -M q35 -serial stdio -device intel-hda -device hda-output,audiodev=snd \
  -audiodev $(QAUDIO),id=snd
k_qemu_a64 = -M virt,gic-version=2 -cpu cortex-a72 -serial stdio -semihosting \
  -device ramfb -device qemu-xhci -device usb-kbd -device usb-mouse
k_qemu_rv64 = -M virt -serial stdio -display none
k_qemu = qemu-system-$(uname_$a) -m 256M $(k_qemu_$a) $(k_kvm)
k_fw = -drive if=pflash,unit=0,format=raw,file=$(dl)/edk2-ovmf/ovmf-code-$(uname_$a).fd,readonly=on

# the emulator is asked for FIRST: a missing qemu refuses before the kernel is built, not
# after. a prerequisite, so every run door shares the one question.
.PHONY: qemu-present
qemu-present:
	@command -v qemu-system-$(uname_$a) >/dev/null 2>&1 || \
	  { echo "run: needs qemu-system-$(uname_$a) on PATH"; exit 1; }
ifeq ($a,x64)
run: run-$a
run-$a: qemu-present $(ko)/esp-$a/EFI/BOOT/$(k_efiname) $(ko)/esp-$a/love.elf $(dl)/edk2-ovmf/ovmf-code-$(uname_$a).fd
	exec $(k_qemu) $(k_fw) -drive format=raw,file=fat:rw:$(ko)/esp-$a
else
run: run-$a
run-$a: qemu-present $(k_elf)
	exec $(k_qemu) -kernel $<
endif
# the serial doors: no firmware, nothing downloaded, and a command line.
run-sh: qemu-present $(k_elf)
	exec $(k_qemu) -kernel $< -append "sh"
run-headless: qemu-present $(k_elf)
	exec $(k_qemu) -kernel $< -display none -no-reboot

init-container: host
	@command -v unshare >/dev/null || { echo "init-container: needs unshare (util-linux)"; exit 1; }
	@echo "-- love as PID 1 in a pid+user+mount namespace --"
	unshare --pid --fork --mount-proc --user --map-root-user -- $m -l src/apps/init/init.l -e "(pid1 0)"

uefi_l = $S/apps/kore/text.l $S/apps/kore/u.l $S/apps/kore/asbook.l \
  $S/love/holo/elf.l $S/love/holo/obj.l $S/love/holo/lds.l $S/love/holo/link.l $S/love/holo/pe.l \
  $S/inle/uefi/mkefi.l
# the removable-media path firmware looks for, per arch -- it is the FILENAME that
# picks the loader, so the two ESPs differ in nothing else.
k_efiname_x64 = BOOTX64.EFI
k_efiname_a64 = BOOTAA64.EFI
k_efiname = $(k_efiname_$a)
k_uefid = $(ko)/uefi-$a
k_espd = $(ko)/esp-$a
$(k_uefid)/loader.o: $S/inle/uefi/loader.c $(ho)/love
	@echo 'MOON	'$@
	@mkdir -p $(dir $@)
	@$(mooncc) -t $a -c $< $@
$(k_uefid)/$(k_efiname): $(k_uefid)/loader.o $(uefi_l) $(mdep)
	@echo 'LOVE	'$@
	@mkdir -p $(dir $@)
	@{ echo "(borrow 'holo)"; cat $(uefi_l); echo '(mkboot "$@" "$a" (list "$<"))'; } | $m
# the ESP: the loader at that path, and the kernel beside it (the loader opens
# "love.elf" on its own volume).
$(k_espd)/EFI/BOOT/$(k_efiname): $(k_uefid)/$(k_efiname)
$(k_espd)/love.elf: $(ko)/love-$a.elf
$(k_espd)/EFI/BOOT/$(k_efiname) $(k_espd)/love.elf:
	@echo '$(t_cp)	'$@
	@mkdir -p $(dir $@)
	@cp $< $@
# the boot line an ESP carries: a firmware door has no -append, so the loader reads
# this file beside love.elf. only the gates ask for one -- `make uefi` ships an ESP
# that comes up in the console shell, which is what a person wants off a usb stick.
$(k_espd)/love.cmd:
	@echo '$(t_sh)	'$@
	@mkdir -p $(dir $@)
	@echo 'test/kernel/all.l' > $@
# test_uefi_stay's ESP: love.stay keeps the firmware, love.cmd runs test/kernel/stay.l, and
# boot.l names efihello.efi for the menu to start
k_stayd = $(ko)/esp-stay-$a
k_stay = $(k_stayd)/EFI/BOOT/$(k_efiname) $(k_stayd)/love.elf $(k_stayd)/love.stay $(k_stayd)/love.cmd \
  $(k_stayd)/boot.l $(k_stayd)/efihello.efi
$(k_uefid)/efihello.o: test/kernel/c/efihello.c $(ho)/love
	@echo 'MOON	'$@
	@mkdir -p $(dir $@)
	@$(mooncc) -t $a -c $< $@
$(k_uefid)/efihello.efi: $(k_uefid)/efihello.o $(uefi_l) $(mdep)
	@echo 'LOVE	'$@
	@{ echo "(borrow 'holo)"; cat $(uefi_l); echo '(mkboot "$@" "$a" (list "$<"))'; } | $m
$(k_stayd)/EFI/BOOT/$(k_efiname): $(k_uefid)/$(k_efiname)
$(k_stayd)/love.elf: $(ko)/love-$a.elf
$(k_stayd)/boot.l: test/kernel/boot.l
$(k_stayd)/efihello.efi: $(k_uefid)/efihello.efi
$(k_stayd)/EFI/BOOT/$(k_efiname) $(k_stayd)/love.elf $(k_stayd)/boot.l $(k_stayd)/efihello.efi:
	@echo '$(t_cp)	'$@
	@mkdir -p $(dir $@)
	@cp $< $@
$(k_stayd)/love.stay:
	@echo '$(t_sh)	'$@
	@mkdir -p $(dir $@)
	@echo stay > $@
$(k_stayd)/love.cmd:
	@echo '$(t_sh)	'$@
	@mkdir -p $(dir $@)
	@echo 'test/kernel/stay.l' > $@
uefi: $(ko)/esp-$a/EFI/BOOT/$(k_efiname) $(ko)/esp-$a/love.elf
	@echo "uefi: $(ko)/esp-$a is an ESP -- copy it to a FAT32 partition, or"
	@echo "      qemu-system-$(uname_$a) -drive format=raw,file=fat:rw:$(ko)/esp-$a ..."

# --- downloads -------------------------------------------------------
$(dl)/edk2-ovmf/ovmf-code-%.fd:
	@DL=$(dl) sh test/gate/dl.sh edk2-ovmf && test -f $@
$(dl)/doom1.wad:
	@DL=$(dl) sh test/gate/dl.sh doom1.wad && test -f $@

include $(R)/test/test.mk
#
# THE NEST: the default install is the nest (src/tools/nest.sh, post.l's rule), and what lands in it
# is the BINARY and the things a person reads -- man pages and the vim files. nothing
# else needs to: the loader resolves modules out of the baked image (the modules arc,
# rung 3) and mooncc carries its own headers and runtime (the bare cc door), so a nest
# holding copies of either would be serving nobody.
# ~/.local/bin gets a compat SYMLINK per bin, since PATH already knows it.

# --- install / uninstall --------------------------------------------
# PREFIX unset is the nest; a distro names one, under DESTDIR
PREFIX ?=
VIMPREFIX ?= .vim/
DESTDIR ?= $(HOME)/
# BIN -- the name the interpreter installs under, and the ONE knob for the LÖVE collision
# (Arch's extra/love owns /usr/bin/love and man1/love.1 outright). Nothing below hardcodes
# the command name, so `make install BIN=lovelang` moves the binary, both shims, every
# shebang and the man page together. the PROJECT is still love: lib/love/, liblove,
# src/love/love.h and src/love/boot/*.l keep the name -- data paths, not PATH entries.
BIN ?= love
BINUP := $(shell echo '$(BIN)' | tr '[:lower:]' '[:upper:]')
nest_at := $(shell sh $(S)/tools/nest.sh)
d = $(if $(PREFIX),$(DESTDIR)/$(PREFIX),$(nest_at))
v = $(DESTDIR)/$(VIMPREFIX)

# A shebang-carrying source tool installs as a SYMLINK to the source under the default
# name, so edits land without a reinstall. Under a renamed BIN its own
# `#!/usr/bin/env -S love -l` would re-exec the wrong interpreter, so it installs as a COPY
# with line 1 rewritten -- which is what a package wants anyway. The pattern matches both
# shebang forms, leaving a trailing ` -l` alone.
# the sed these recipes spawn is OURS: kore's tools are the installed binary's own verbs
# (the layered bake). LOVE_NO_IMAGE= (empty = UNSET) leads,
# for $(hcc)'s reason: the root exports it=1 for the corpus, and an egg-booted love has
# no verbs -- `sed` would read as a filename.
korecmd = LOVE_NO_IMAGE= $(ho)/love
ifeq ($(BIN),love)
# the chmod repairs the target when the source came through svalbard, which does not carry
# the executable bit -- without it the link resolves to a 644 file and every exec EACCESes.
instool = ln -sf $(abspath $1) $2 && chmod 755 $(abspath $1)
instag = LN
else
instool = $(korecmd) sed '1s|env -S love|env -S $(BIN)|' $1 > $2 && chmod 755 $2
instag = CP
endif

# ONE roster each: the compat-symlink block below reads the same two names, and two
# spellings of a list is how they drift.
binnames = $(BIN) sb mooncc cook libra lux bao lush
mannames = $(BIN) cook lush
# the default nest is the one install: `love nest` (src/apps/source.l) copies the binary
# in and links lush, which runs every other verb by name. a real PREFIX,
# DESTDIR or BIN keeps the whole roster as files
nestnames = $(BIN) lush
ifeq ($(BIN)|$(PREFIX)|$(DESTDIR),love||$(HOME)/)
nested = 1
endif
rulenames = $(if $(nested),,$(binnames))
installs = $(patsubst %,$d/bin/%,$(rulenames)) \
  $(patsubst %,$d/share/man/man1/%.1,$(mannames)) \
  $v/ftdetect/love.vim $v/syntax/love.vim $v/ftplugin/love.vim

# the plain data install, spelled once -- a dozen rules below wear it.
inst644 = @echo '$(t_cp)	'$(abspath $@); install -D -m 644 $< $@

# the PATH door, nest-only: each bin and man page gets a ~/.local compat symlink, since
# those are already on PATH and manpath. A real PREFIX (a distro) skips them.
ifeq ($(PREFIX),)
compat = $(DESTDIR)/.local
installs += $(patsubst %,$(compat)/bin/%,$(rulenames)) \
  $(patsubst %,$(compat)/share/man/man1/%.1,$(mannames))
inln = @echo '$(t_ln)	'$(abspath $@); mkdir -p $(@D); ln -sf $(abspath $<) $@
$(compat)/bin/%: $d/bin/%
	$(inln)
$(compat)/share/man/man1/%.1: $d/share/man/man1/%.1
	$(inln)
endif

# what nest lays, for uninstall to take back
nestlaid = $(if $(nested),$(patsubst %,$d/bin/%,$(nestnames)) $(patsubst %,$(compat)/bin/%,$(nestnames)))
install: $(installs) $(if $(nested),nest-self)
.PHONY: nest-self
nest-self: $(ho)/love
	@LOVE_NO_IMAGE= $(ho)/love nest
uninstall:
	@echo '$(t_rm)	'$(abspath $(installs) $(nestlaid))
	@rm -f $(installs) $(nestlaid)

# UNSTRIPPED deliberately: stripping drops the symbol table holo lays on purpose, for ~2%
# of a baked binary. binutils strip IS safe on our ELF (every loaded byte has a covering
# section header), so a user who wants it smaller can strip their own.
$d/bin/$(BIN): $(ho)/love
	@echo '$(t_cp)	'$(abspath $@)
	@install -D -m 755 $< $@
# the boot image travels INSIDE the binary (.image is an allocated PROGBITS section, the
# layered crew chain riding it), so the plain-copy install keeps the warm wake and every verb.

# the single-file shebang tools, one shape: the `#!/usr/bin/env -S love -l` line re-execs
# the installed interpreter, and each file's own SEAT fires on its name. libra borrows
# its siblings by name rather than being -l'd beside them -- two tool files cannot both be
# -l'd, since each one's seat would fire on the other's command line -- ((borrow 'lint),
# (borrow 'spans), (borrow 'salt), and (borrow 'lapiz) on the doc verb alone), and they ride the baked image.
# each source sits FIRST on its own line: instool reads $<, and a prerequisite added on
# the grouped line below lands ahead of it -- which installs the kore shim as `cook`.
$d/bin/cook:    src/apps/cook.l    $(ho)/love
$d/bin/libra:   src/apps/libra/libra.l  $(ho)/love
$d/bin/cook $d/bin/libra:
	@echo $(instag)	$(abspath $@)
	@mkdir -p $(@D)
	@$(call instool,$<,$@)

# sb 🌱 and lush 🐚 ride the binary, which starts each by the name it is run under: a link
# beside it, as the nest lays them
$d/bin/sb $d/bin/lush: $d/bin/$(BIN)
	@echo '$(t_ln)	'$(abspath $@)
	@ln -sf $(BIN) $@

# mooncc: the same verb-shim shape -- the compiler is the installed binary's own verb,
# its layer woken by the picker (~ms, the whole-cat re-eval long gone). the home comes
# off the CHASED path (readlink -f): invoked through a ~/.local compat symlink, $0's own
# dir has no $(BIN) sibling -- the nest does.
$d/bin/mooncc: $(MAKEFILE_LIST)
	@echo '$(t_cat)	'$(abspath $@)
	@install -d $(dir $@)
	@{ echo '#!/bin/sh'; \
	   echo 'h=$$(CDPATH= cd -- "$$(dirname -- "$$(readlink -f -- "$$0")")" && pwd)'; \
	   echo 'LOVE_NO_IMAGE= exec "$$h/$(BIN)" mooncc "$$@"'; } > $@
	@chmod 755 $@

# lux, the window manager: its modules catted into one shebang script. Settings ride salt
# (the nest's etc/lux.l then ./.lux.l), which also names the display and the cookie when
# DISPLAY/XAUTHORITY will not do; mod+q restarts in place by exec'ing this script.
luxfiles = src/apps/lux/core.l src/apps/lux/layout.l src/apps/lux/wire.l src/apps/lux/ewmh.l src/apps/lux/manage.l src/apps/lux/keys.l src/apps/lux/config.l src/apps/lux/lux.l
$d/bin/lux: $(luxfiles)
	@echo '$(t_cat)	'$(abspath $@)
	@install -d $(dir $@)
	@{ echo '#!/usr/bin/env -S $(BIN) -l'; cat $(luxfiles); } > $@
	@chmod 755 $@

# bao, the interactive shell. Unlike cook, src/love/boot/post.l is DEFINE-ONLY -- main.c
# fires `(shell 0)` on a tty -- so the bin is a tiny launcher that fires it. the module
# rides the binary, so there is nothing to -l and no nest path to get wrong.
$d/bin/bao: $(MAKEFILE_LIST)
	@echo '$(t_cat)	'$(abspath $@)
	@install -d $(dir $@)
	@{ echo '#!/bin/sh'; \
	   echo 'h=$$(CDPATH= cd -- "$$(dirname -- "$$(readlink -f -- "$$0")")" && pwd)'; \
	   echo 'exec "$$h/$(BIN)" -e "((cite '\''cli '\''shell) 0)" "$$@"'; } > $@
	@chmod 755 $@

# the .TH command name follows BIN too (`man lovelang` should not head LOVE(1));
# the other `love`s on that line are the PROJECT and the version string, so they stay.
$d/share/man/man1/$(BIN).1: $(ho)/love.1 $(ho)/love
	@echo '$(t_cp)	'$(abspath $@)
	@install -d $(@D)
	@$(korecmd) sed '1s|"LOVE"|"$(BINUP)"|' $< > $@
	@chmod 644 $@

# the man pages BIN does not rename, and the two hand-written vim files. static
# patterns: an implicit rule would make these intermediate.
$d/share/man/man1/cook.1 $d/share/man/man1/lush.1: $d/share/man/man1/%.1: $(ho)/%.1
	$(inst644)
$v/ftdetect/love.vim $v/ftplugin/love.vim: $v/%/love.vim: vim/%.vim
	$(inst644)
# the syntax is GENERATED (the Makefile) out of src/apps/vi/hue.l's class table and the
# vocabulary this host answers to, so it is installed from out/ like any other artifact.
$v/syntax/love.vim: $(ho)/syntax.vim
	$(inst644)

all: host kernel wasm dist

# the tree's own listing (selfpack -l, sb's law), never a vcs tool's; an empty one is a refusal
lint: $(mdep)
	@fs=$$($m $S/tools/selfpack.l -l | grep '\.l$$'); [ -n "$$fs" ] || { echo "FAIL lint: no .l files listed"; exit 1; }; \
	 $m $S/apps/libra/libra.l $$fs && echo "lint: parens balance"


crewtools = $(wildcard src/apps/*.l) $(foreach d,$(wildcard src/apps/*),$(wildcard $d/$(notdir $d).l))
sitetools = $(foreach f,$(crewtools),\
  $(if $(wildcard doc/$(notdir $(basename $f)).md doc/misc/$(notdir $(basename $f)).md),,$f))
out/toolmd.stamp: $(sitetools) src/apps/libra/libra.l $(mdep)
	@rm -rf out/toolmd && mkdir -p out/toolmd
	@for f in $(sitetools); do n=$${f##*/}; n=$${n%.l}; \
	   { $m $S/apps/libra/libra.l doc $$f && echo && echo "[the source]($$n.src.html)"; } \
	     > out/toolmd/$$n.md || exit 1; done
	@echo "  toolmd: $(words $(sitetools)) crew headers -> out/toolmd/"
	@touch $@
# the source pages and their stylesheet, written into the site papel just built
huesrc = $(crewtools) src/apps/vi/hue.l src/apps/vi/config.l src/tools/hue2web.l $(ho)/love
site: host out/toolmd.stamp
	@$(ho)/love -l src/apps/papel.l -t love -o out/site README.md doc out/toolmd
	@$(MAKE) --no-print-directory out/site/hue.css
out/site/hue.css: $(huesrc)
	@env -u LOVE_NO_IMAGE $(ho)/love $S/tools/hue2web.l css > $@
	@for f in $(crewtools); do n=$${f##*/}; n=$${n%.l}; \
	   env -u LOVE_NO_IMAGE $(ho)/love $S/tools/hue2web.l src $$f > out/site/$$n.src.html \
	     || exit 1; done
	@echo "  hue2web: $(words $(crewtools)) sources painted -> out/site/*.src.html"
SITEPORT ?= 8080
site-serve: host out/toolmd.stamp
	@$(ho)/love -l src/apps/papel.l -t love -o out/site -s $(SITEPORT) README.md doc out/toolmd
# ..and `make serve` is the TREE in a browser: kiosko under love's own painter, a .l
# served syntax-coloured and a .md rendered. it lays the page first through this same
# make -- web/ and the wasm pair -- and its reply carries the two isolation
# headers, which is what lets the page's machine run without a service worker.
SERVEPORT ?= 8080
serve: host
	@$(ho)/love site -p $(SERVEPORT) $R

# `make wasm` is the machine: the kernel module, and the heap image beside it. the module
# is the KERNEL LANE at $a=wasm -- one roster, one flag set, per-TU objects under out/wasm/
# the way every other seat lays them -- so this target is a recursion and nothing else, and
# the seat parts from the metal only where the link does. an arch is how the tree asks for
# a second machine, and wasm is one; the split really is at `-t $a`.
wasm:
	@$(MAKE) -s a=wasm $(if $(LOVE),LOVE=$(LOVE),) $(if $(DOOM),DOOM=$(DOOM),) wasm_seat
# ..and that seat, spelled where NODE is known: the module always, the image when there is
# a node to bake it under. the loader (src/inle/wasm/loader.js) is the runtime under a bare module.
wasm_seat: $(k_mod) $(if $(NODE),$(ko)/wasm/love.image,)
# by hand: bytes every C edit would otherwise churn. ONE PAIR IS COPIED OUT to web/ beside
# the fonts -- generated files committed for one reason, that github pages serves what it
# is given and builds nothing.
# ..copied under a second make, whose stat of the module is after the seat laid it
site-wasm: wasm
	@$(MAKE) -s web/wasm/love.wasm.gz $(if $(NODE),web/wasm/love.image.gz,)
# ..and each gzipped beside itself, for kiosko to send; never in a commit
sitegz = $(if $(LOVE),$(LOVE),out/love) gzip -c -9 $< > $@.tmp && mv $@.tmp $@
%.wasm.gz: %.wasm
	@$(sitegz)
%.image.gz: %.image
	@$(sitegz)
.PHONY: site-doom
# ..and doom for `love site` alone, renamed into place whole. under out/, so never in a commit
site-doom:
	@{ DL=$(dl) sh test/gate/dl.sh doomgeneric doom1.wad && $(MAKE) -s wasm DOOM=1 && \
	   cp out/doom/wasm/love.image out/doom/site.image.tmp && mv out/doom/site.image.tmp out/doom/site.image && \
	   cp out/doom/love.wasm out/doom/site.wasm.tmp && mv out/doom/site.wasm.tmp out/doom/site.wasm && \
	   $(MAKE) -s $(if $(LOVE),LOVE=$(LOVE),) out/doom/site.image.gz out/doom/site.wasm.gz; } \
	   > out/site-doom.log 2>&1 || echo 'site-doom: no prebuilt doom, see out/site-doom.log'
web/wasm/love.wasm: $(ko)/love.wasm
	@mkdir -p web/wasm; echo '$(t_cp)	'$@; cp $< $@
web/wasm/love.image: $(ko)/wasm/love.image
	@echo '$(t_cp)	'$@; cp $< $@
# the heap image, one for the kernel and every process: hosted love's, baked off the same cat
# the host's own bake reads. the kernel boots once under node, and a process on it -- the egg,
# no image to wake -- bakes the cat through the kernel's /mnt/host, which is a directory here.
# processes wake it as it is; the kernel wakes it and runs its seat text over it. the page
# fetches it beside the module; a stale one is refused and the egg bakes, the host's own law.
# the bake's own RAM: the cat warm plus the image being written is more than the terminal's
# default span.
$(ko)/wasm/love.image: $(ko)/love.wasm $(ho)/.dist-cat.l src/inle/wasm/cpu.mjs src/inle/wasm/inle.mjs \
                       src/inle/wasm/proc.mjs src/inle/wasm/procbox.mjs
	@echo 'BAKE	'$@
	@rm -rf $(ko)/wasm/bake && mkdir -p $(ko)/wasm/bake && cp $(ho)/.dist-cat.l $(ko)/wasm/bake/cat.l
	@INLE_RAM=1024 $(NODE) src/inle/wasm/inle.mjs --host $(ko)/wasm/bake $(ko)/love.wasm proc bake -l /mnt/host/cat.l /mnt/host/love.image \
	   < /dev/null > $(ko)/wasm/bake.log 2>&1 && test -s $(ko)/wasm/bake/love.image \
	   || { cat $(ko)/wasm/bake.log; exit 1; }
	@mv $(ko)/wasm/bake/love.image $@ && rm -rf $(ko)/wasm/bake

clean:
	rm -rf out
	@rm -f test/proof/rocq/*.vo test/proof/rocq/*.vok test/proof/rocq/*.vos test/proof/rocq/*.glob test/proof/rocq/.*.aux
distclean: clean
	rm -rf dl
valg: host $(uuvc)
	@cat $t > $(ho)/.valg-corpus.l
	valgrind --error-exitcode=1 --suppressions=$S/tools/valgrind.supp $m $(ho)/.valg-corpus.l </dev/null
# the site's face, laid and checked in: github pages serves the tree as it is, so a
# generated file still has to be committed. the front page, index.html, and its
# stylesheet, web/style.css, are written by hand; the page's island is the markup
# machine.js drives
web: web/favicon.png
# the favicon: cp437's heart off the 8x8 face, in the palette's red
web/favicon.png: src/love/quay/cga_8x8.c src/tools/mkicon.l src/apps/vi/config.l $(mdep)
	@mkdir -p $(dir $@)
	@env -u LOVE_NO_IMAGE $m src/tools/mkicon.l $< 3 32 $@
.PHONY: ulp
ulp:
	@mkdir -p out
	@$(CC) -O2 -o out/ulp $S/tools/ulp.c $S/apps/moon/lib/moonlibc/math/lm.c $S/apps/moon/lib/moonlibc/math/lmf.c -lm
	@out/ulp
out/perf.data: host $(uuvc)
	cat $t | perf record -o $@ $m
perf: out/perf.data
	exec perf report -i $<
flame: out/flamegraph.svg
out/flamegraph.svg: out/perf.data
	flamegraph -o $@ --perfdata $<
repl: host
	@exec $m
cloc:
	cloc --by-file src test web bench
cat: clean all test
cata: clean all test_slow
# full clean rebuild, every frontend, all tests, then the corpus under valgrind
catav: clean all test_slow valg

disasm: host
	exec rizin -A $m
gdb: host
	exec gdb $m

bench: host
	$(MAKE) -C bench bench

