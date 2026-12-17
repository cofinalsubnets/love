# qemu MPS2+ AN500 (Cortex-M7) build -- love compiled END TO END by mooncc. `make -C
# src/inle/mps2` from the project root. Every C file -- the runtime's seven, the lm math
# floor, libc, main.c -- goes through `mooncc -t t32`, start.o is laid from holo IR
# by mkstart.l, and mooncc's own -Ttext/-Tdata drive the link over holo's 32-bit lane:
# no arm-none-eabi anywhere.
#
# Boot it: qemu-system-arm -M mps2-an500 -semihosting -nographic -kernel love.elf
# (exit 42 = the egg hatched and the driver tail's laws held; `make test_mps2` at the root
# gates exactly that).
p_tgt  = t32
p_be   = t32
lib_h  = out/lib/egg.h out/lib/love_version.h
p_hdrs = out/lib/fat.h
include ../port.mk

mps2_cc = $(MOONCC) -t t32 -D tco=1 -D __STDC_HOSTED__=0 -I. -Isrc -Iout/lib
# our own link: -Ttext 0 is the board's origin, -nostdlib says an owed nom is a diagnostic
# rather than a hunt for a runtime this board would not want.
mps2_ld = $(MOONCC) -t t32 -Ttext 0 -Tdata 0x20000000 -nostdlib

# the faces share a skeleton and differ in main.o alone: the plain kernel, the BAKER that
# dumps a heap image through semihosting, the WAKER that boots one back, and the -pds twins
# carrying the playdate's stones.
skel = $(R)/$(o)/start.o $(love_o) $(R)/$(o)/lm.o $(R)/$(o)/lmf.o $(R)/$(o)/ucd.o $(libc_o) $(R)/$(o)/rt.o
objs        = $(skel) $(R)/$(o)/main.o
baker_objs  = $(skel) $(R)/$(o)/main-baker.o
waker_objs  = $(skel) $(R)/$(o)/main-waker.o

.PHONY: mps2 mps2t1 img imgpds
default: mps2
mps2: $(R)/$(o)/love.elf
mps2t1: $(R)/$(o)/love-t1.elf

$(foreach u,$(love_m),$(eval $(call p_obj,$u,src/$u.c,\
  $(S)/$u.c $(love_dep),$(mps2_cc))))
$(foreach m,$(libc_m),$(eval $(call p_obj,$m,src/apps/moon/lib/moonlibc/string/$m.c,\
  $(S)/apps/moon/lib/moonlibc/string/$m.c $(libc_dep),$(mps2_cc) -Isrc/apps/moon/include)))

# main.c, once per face -- the -D is the whole difference.
mainc = main.c $(S)/love.h $(S)/inle/bput.h $(S)/inle/ffalloc.h $(lib_hR) $(mc)
$(eval $(call p_obj,main,src/inle/mps2/main.c,$(mainc),$(mps2_cc)))
$(eval $(call p_obj,main-baker,src/inle/mps2/main.c,$(mainc) $(R)/out/lib/fat.h,$(mps2_cc) -D BAKER))
$(eval $(call p_obj,main-waker,src/inle/mps2/main.c,$(mainc),$(mps2_cc) -D WAKER))

# start.o: the vector table, the FPU gate and the semihosting trampoline, laid from holo IR
# -- no gas. src/inle/virt/mkstart.l is the same shape at rv64, test/boards/rp2040/mkboot2.l the
# named-section one.
$(eval $(call p_lay,start,mkstart,"$(o)/start.o"))

$(R)/$(o)/love.elf: $(objs)
	@echo MOON	$@
	@cd $(R) && $(mps2_ld) $(objs:$(R)/%=%) -o $(o)/love.elf
$(R)/$(o)/baker.elf: $(baker_objs)
	@echo MOON	$@
	@cd $(R) && $(mps2_ld) $(baker_objs:$(R)/%=%) -o $(o)/baker.elf
$(R)/$(o)/waker.elf: $(waker_objs)
	@echo MOON	$@
	@cd $(R) && $(mps2_ld) $(waker_objs:$(R)/%=%) -o $(o)/waker.elf

# the BAKED HEAP IMAGE (love.img): main.c's -D BAKER face bakes the corpus on qemu's M7 and
# dumps the image through semihosting -- the bake as a build-time event (the teensy embeds
# the blob and wakes from it). No qemu -> an empty image, and the device's egg lane bakes
# from source as always.
img: $(R)/$(o)/love.img
$(R)/$(o)/love.img: $(R)/$(o)/baker.elf
	@echo LOVE	$@ "(qemu M7)"
	@if command -v qemu-system-arm >/dev/null 2>&1; then \
	   cd $(R) && timeout 300 qemu-system-arm -M mps2-an500 -semihosting -nographic \
	     -kernel $(o)/baker.elf </dev/null && test -s $(o)/love.img; \
	 else : > $@; echo "img: no qemu-system-arm -- empty image (device egg-boots)"; fi

# the playdate's STONES image (love-pds.img): the lore libraries and the glue as one text,
# and the tones + horn.c + raster.c + lamp.c + air.c + pool.c beside the core, rt.c under them, as the device links
# them, so the land is drawn and lit at bake and the image's nif rows line up with the device's
imgpds: $(R)/$(o)/love-pds.img
pds_o = $(R)/$(o)/raster.o $(R)/$(o)/lamp.o $(R)/$(o)/air.o $(R)/$(o)/pool.o
pds_tones = $(R)/$(o)/audio/tones.o $(R)/$(o)/audio/tonerun.o
pds_skel = $(R)/$(o)/start.o $(filter-out %/bare.o %/nohorn.o,$(love_o)) $(pds_tones) $(R)/$(o)/inle/bare.o $(R)/$(o)/horn.o $(pds_o) $(R)/$(o)/lm.o $(R)/$(o)/lmf.o $(R)/$(o)/ucd.o $(libc_o) $(R)/$(o)/rt.o
$(foreach u,raster lamp air,$(eval $(call p_obj,$u,src/apps/lore/$u.c,$(S)/apps/lore/$u.c $(love_dep),$(mps2_cc))))
$(foreach u,pool audio/tones audio/tonerun,$(eval $(call p_obj,$u,src/$u.c,$(S)/$u.c $(love_dep),$(mps2_cc))))
$(eval $(call p_obj,horn,src/audio/horn.c,$(S)/audio/horn.c $(love_dep),$(mps2_cc) -D love_horn_seat=1 -D love_horn_rate=11025))
FORCE:
$(R)/out/playdate/stones.h: FORCE
	@$(MAKE) --no-print-directory -C $(S)/inle/playdate ../../../out/playdate/stones.h
pdsmainc = main.c $(S)/love.h $(S)/inle/bput.h $(S)/inle/ffalloc.h $(addprefix $(R)/,$(lib_h)) $(R)/out/playdate/stones.h $(mc)
$(eval $(call p_obj,main-baker-pds,src/inle/mps2/main.c,$(pdsmainc),$(mps2_cc) -D BAKER -D BAKER_STONES -Iout/playdate))
$(eval $(call p_obj,main-waker-pds,src/inle/mps2/main.c,$(pdsmainc),$(mps2_cc) -D WAKER -D BAKER_STONES -Iout/playdate))
$(R)/$(o)/baker-pds.elf: $(pds_skel) $(R)/$(o)/main-baker-pds.o
	@echo MOON	$@
	@cd $(R) && $(mps2_ld) $(^:$(R)/%=%) -o $(o)/baker-pds.elf
$(R)/$(o)/waker-pds.elf: $(pds_skel) $(R)/$(o)/main-waker-pds.o
	@echo MOON	$@
	@cd $(R) && $(mps2_ld) $(^:$(R)/%=%) -o $(o)/waker-pds.elf
$(R)/$(o)/love-pds.img: $(R)/$(o)/baker-pds.elf $(R)/$(o)/waker-pds.elf
	@echo LOVE	$@ "(qemu M7 + wake-check)"
	@cd $(R) && timeout 1800 qemu-system-arm -M mps2-an500 -semihosting -nographic \
	   -kernel $(o)/baker-pds.elf </dev/null && test -s $(o)/love-pds.img \
	 && { timeout 300 qemu-system-arm -M mps2-an500 -semihosting -nographic \
	        -kernel $(o)/waker-pds.elf </dev/null; [ $$? -eq 42 ] \
	      || { echo "FAIL pds image wake-check"; rm -f $(o)/love-pds.img; exit 1; }; }

# --- the t16 face: the SAME port compiled `mooncc -t t16` (ARMv6-M, the RP2040's
# ISA). v6-M code is a strict subset of ARMv7E-M, so qemu's M7 runs it natively -- no
# RP2040 machine exists in qemu; the microbit differential legs prove the v6-M encoding
# floor, this proves the whole runtime. tco=0: v6-M has no sibcalls (the pop-pc
# epilogue), so the VM rides the trampoline -- the lane the clang rp2040 build uses. The
# __aeabi soft-float/64-bit helpers are rt-t1.o, the tree's own.
mps2t1_cc = $(MOONCC) -t t16 -D tco=0 -D __STDC_HOSTED__=0 -I. -Isrc -Iout/lib
t1_libc_o = $(addprefix $(R)/$(o)/,$(addsuffix -t1.o,$(libc_m)))
t1_love_o = $(addprefix $(R)/$(o)/,$(addsuffix -t1.o,$(love_m)))
t1_objs = $(R)/$(o)/start.o $(t1_love_o) $(R)/$(o)/lm-t1.o $(R)/$(o)/lmf-t1.o $(R)/$(o)/ucd-t1.o $(R)/$(o)/rt-t1.o $(t1_libc_o) \
  $(R)/$(o)/main-t1.o

$(foreach u,$(love_m),$(eval $(call p_obj,$u-t1,src/$u.c,\
  $(S)/$u.c $(love_dep),$(mps2t1_cc))))
$(foreach m,$(libc_m),$(eval $(call p_obj,$m-t1,src/apps/moon/lib/moonlibc/string/$m.c,\
  $(S)/apps/moon/lib/moonlibc/string/$m.c $(libc_dep),$(mps2t1_cc) -Isrc/apps/moon/include)))
$(eval $(call p_obj,main-t1,src/inle/mps2/main.c,$(mainc),$(mps2t1_cc)))
$(foreach u,lm lmf,$(eval $(call p_obj,$u-t1,src/apps/moon/lib/moonlibc/math/$u.c,$(S)/apps/moon/lib/moonlibc/math/$u.c $(mc),\
  $(MOONCC) -t t16 -Isrc/apps/moon/lib/moonlibc/math -Isrc/apps/moon/include)))
$(eval $(call p_obj,ucd-t1,src/apps/moon/lib/moonlibc/ctype/ucd.c,$(S)/apps/moon/lib/moonlibc/ctype/ucd.c $(mc),\
  $(MOONCC) -t t16 -Isrc/apps/moon/lib/moonlibc/ctype -Isrc/apps/moon/include))
$(eval $(call p_obj,rt-t1,src/apps/moon/lib/rt.c,$(S)/apps/moon/lib/rt.c $(mc),\
  $(MOONCC) -t t16 -Isrc/apps/moon/include))

# our linker binds this one too, and every object on the line is ours: no foreign file
# rides any boot image in this tree.
$(R)/$(o)/love-t1.elf: $(t1_objs)
	@echo MOON	$@
	@cd $(R) && $(MOONCC) -t t16 -Ttext 0 -Tdata 0x20000000 -nostdlib $(t1_objs:$(R)/%=%) -o $(o)/love-t1.elf
