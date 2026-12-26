# test/test.mk -- the test_* gates, included by ./Makefile; paths resolve from the root

# every gate is phony: one missing here stops running once a file of its name appears
.PHONY: test_psnap \
  moon-bzip2 moon-bzip2-a64 moon-bzip2-rv64 moon-gzip moon-gzip-a64 moon-gzip-rv64 \
  moon-bison moon-flex moon-perl moon-lua moon-lua-a64 moon-lua-rv64 moon-m4 moon-m4-a64 moon-m4-rv64 moon-sqlite \
  moon-sqlite-a64 moon-sqlite-rv64 moon-tar moon-tar-a64 moon-tar-rv64 mx nettest test \
  test_as test_asmops test_bakerep test_big test_boards test_cca64 test_cci386 test_cci386m16 test_cct32a test_ccrv64 test_ccrv32 test_ccxtensa test_ccmips test_ccavr test_ccwasm test_cct16 \
  test_cct32 test_ccport test_clay test_cli test_nest test_cookdiff test_cpio test_cts test_cts_a64 test_tfm test_caja test_gpic test_grap test_chem \
  test_cts_rv64 test_cts_wasm test_disk test_dist test_distboot test_doc test_drat test_drv test_dtb test_ffalloc \
  test_elf32 test_encver test_extra test_extract test_fat test_fat32 test_filemode test_fixpoint \
  test_forge test_dragonfly test_freebsd test_freebsd_a64 test_freebsd_rv64 test_front test_gcheck test_gcstress test_gcstress_full \
  test_gates test_glaze test_glaze2 test_glaze2_bake test_glazebench test_glazefuzz test_netfuzz test_gz test_standalone test_harp test_hearts test_hearts_boot test_hearts_objtool test_hearts_x64 test_sqfs test_ext4 test_hdiff test_ccwarn test_holo test_holofuzz test_holowasm test_hook \
  test_envimage test_host test_hostegg test_hostnif test_inle test_kboot test_kpier test_kernel_a64 test_kernel_rpi3 test_kernel_rv64 test_kernel_vmx test_kernel_wasm test_kore \
  test_kverb test_libc test_love0 test_love0_tco0 test_lux test_moon test_moonfuzz test_mps2 test_mps2_t1 \
  test_mps2_build test_mps2_wake test_netbsd test_netbsd_a64 test_netbsd_rv64 test_microbit test_nrf52840 test_nucleo446 test_nucleo446_smoke \
  test_objcopy test_playdate test_core test_raw test_raw_a64 test_raw_bake test_raw_rv64 test_love_a64 test_love_rv64 test_love_t32 \
  test_refuzz test_reloc32 test_rtall test_root test_roster test_sfdisk test_rp2040 test_rp2040_board test_rp2350 test_rp2350_board test_nucleo446_board test_microbit_board test_trinkey_board test_nrf52840_board test_teensy41_ram_board test_esp32 test_esp32_board test_esp32s3_board test_esp32c6 test_esp32c6_board test_ch32v203 test_ch32v203_board test_teensy41_board test_rvboot test_sat test_sb test_seat test_seed \
  test_dwarf test_dwarfcode test_nestwasm test_seedwasm test_selfhost test_slow test_softfp test_softfp128 test_spin test_stdinbuf test_stdincorpus test_tco0 test_prof test_teensy41 test_t16 \
  test_t32 test_t32sp test_xtensa test_mips test_avr test_avr328p_board test_mips_router test_tools test_uefi test_uefi_a64 test_uefi_stay test_uefi_stay_a64 test_ulp test_uugen \
  test_uuhomgen test_uukind test_uulean test_uumx test_uuproof test_uusplgen test_uuvallaw test_uuwm \
  test_vec test_vi test_virt test_virt_build test_wake test_walkroom test_hashrun test_xfixpoint uuhomgen uukind uumx uusplgen \
  uuvallaw uuwm vmret waits test_gcstress_bake test_kernel_uproc test_web test_wgetnet test_webgl

# the gates' laws read a closure made at run time as compiled when made; test/host/glazehot.l
# reads the default, a compile at its call past glaze.l's hot-calls
export LOVE_GLAZE_HOT = eager

# the three gates: test (fast), test_slow (merge), test_extra (qemu, cross-arch, boards)
test_phases = test_moontab test_host test_love0 test_love0_tco0
test:
	@$(MAKE) --no-print-directory $(test_phases)

test_slow: test_moontab test_host test_love0 test_love0_tco0 vmret test_bakerep test_stdinbuf test_stdincorpus test_seat test_cli test_nest test_spin test_cookdiff test_glazebench test_dist test_seed test_roster test_moon test_as test_links test_kernel_wasm test_harp

# the core's gate: test_extra's local, unheavy lanes
test_core: test_filemode test_lanesremote test_walkroom test_hashrun waits test_front test_uugen test_uulean test_uuwm test_uukind \
	test_extract test_big test_tools test_web test_doc test_glaze test_hook test_envimage test_sat test_sfdisk \
	test_holo test_holowasm test_as test_glazefuzz test_netfuzz test_encver test_refuzz test_vi test_clay \
	test_moonfuzz test_forge test_gates test_cts test_libc test_ulp test_softfp test_softfp128 test_reloc32 test_rtall \
	test_drv test_wake test_gz test_standalone test_sqfs test_ext4 test_cpio \
	test_fat32 test_root test_uuhomgen test_uusplgen test_uumx test_uuvallaw test_uuproof test_raw_bake test_drat \
	test_asmops test_dtb test_ffalloc test_elf32 test_objcopy test_fat test_cci386 test_cci386m16 test_cct32a test_cct16 test_cct32 \
	test_cts_rv64 test_cts_wasm test_t16 test_t32 test_t32sp

test_extra: test_filemode test_walkroom test_hashrun waits test_front test_uugen test_uulean test_uuwm \
	test_uukind test_gcheck test_gcstress test_extract test_big \
	test_tools test_web test_hostnif test_doc test_glaze test_hook test_sat test_sfdisk test_holo test_holowasm test_as \
	test_holofuzz test_glazefuzz test_netfuzz test_encver test_kore test_refuzz test_sb test_vi \
	test_clay test_moonfuzz test_forge test_gates test_kernel_vmx \
	test_cts test_libc test_ulp test_softfp test_softfp128 test_reloc32 test_rtall \
	test_drv test_hdiff test_ccwarn test_tco0 test_prof nettest test_wake test_gz test_standalone test_sqfs test_ext4 test_cpio test_tfm test_caja test_gpic test_grap test_chem test_fat32 test_root \
	test_uuhomgen test_uusplgen test_uumx test_uuvallaw test_uuproof \
	test_fixpoint test_xfixpoint test_raw_bake test_drat test_vec \
	test_asmops test_dtb test_ffalloc test_rvboot test_elf32 test_objcopy test_distboot test_fat \
	test_cca64 test_cci386 test_cci386m16 test_cct32a test_ccrv64 test_ccrv32 test_ccxtensa test_ccmips test_ccavr test_ccwasm test_cct16 test_cct32 test_ccport test_cts_a64 test_cts_rv64 test_cts_wasm \
	test_raw_a64 test_raw_rv64 test_love_a64 test_love_rv64 test_love_t32 \
	test_virt test_t16 test_t32 test_t32sp test_xtensa test_mips test_avr \
	test_mps2 test_mps2_t1 test_mps2_wake test_nucleo446_smoke test_rp2040_board test_rp2350_board test_nucleo446_board test_microbit_board test_trinkey_board test_nrf52840_board test_teensy41_ram_board test_esp32_board test_esp32s3_board test_esp32c6_board test_links \
	test_freebsd test_netbsd test_freebsd_a64 test_netbsd_a64 test_freebsd_rv64 test_netbsd_rv64 test_dragonfly \
	test_inle

# $m is the warm love (the baked image); an egg-boot gate sets LOVE_NO_IMAGE=1 itself

# love0 self-tests both compilers: two "tests pass". corpus.list is an input, not a stamp
test_love0: $(love0) out/lib/corpus.list
	@echo TEST $(love0)
	@{ $(love0) </dev/null; echo $$? > out/.test_love0.rc; } | tee out/.test_love0.out; \
	  s=$$(cat out/.test_love0.rc); \
	  [ $$s -eq 0 ] && [ `grep -c "tests pass" out/.test_love0.out` -eq 2 ]
# test_love0_tco0 -- the same of love0's trampoline twin
test_love0_tco0: out/00/love0 out/lib/corpus.list
	@echo TEST out/00/love0
	@{ out/00/love0 </dev/null; echo $$? > out/.test_love00.rc; } | tee out/.test_love00.out; \
	  s=$$(cat out/.test_love00.rc); \
	  [ $$s -eq 0 ] && [ `grep -c "tests pass" out/.test_love00.out` -eq 2 ]
# test_filemode -- file mode is terminal: a missing name errs and exits 1, and nothing after runs
test_filemode: $(ho)/love
	@echo TEST file mode is terminal
	@printf '(: _ (puts "reached\\n") _ (an-name-the-book-lacks 1) (puts "past\\n"))\n' > out/.test_filemode.l
	@$m out/.test_filemode.l > out/.test_filemode.out 2>&1; r=$$?; \
	  { [ $$r -eq 1 ] && grep -q "^reached$$" out/.test_filemode.out \
	      && grep -q "^;; missing an-name-the-book-lacks$$" out/.test_filemode.out \
	      && ! grep -q "^past$$" out/.test_filemode.out; } \
	    || { cat out/.test_filemode.out; echo "FAIL file mode not terminal (exit $$r)"; exit 1; }
# test_stdinbuf -- the 4096 bytes gulped off fd 0 stay there for an in-form and an exec'd
# child, seekable or pipe; and fd 0 is handed on blocking
test_stdinbuf: $(ho)/love
	@echo TEST stdin borrows a run
	@printf '(say out (+ "rest: [" (+ (slurp in) "]")))\n(say out "tail form")\n' > out/.test_stdinbuf1.l
	@printf '(exec ["cat"])\nHANDOFF-TAIL\n' > out/.test_stdinbuf2.l
	@for f in out/.test_stdinbuf1.l out/.test_stdinbuf2.l; do \
	   $m < $$f > $$f.seek 2>&1; cat $$f | $m > $$f.pipe 2>&1; \
	   cmp -s $$f.seek $$f.pipe \
	     || { echo "FAIL $$f: the buffered door differs from the bare one"; \
	          diff $$f.pipe $$f.seek; exit 1; }; done
	@grep -qF 'rest: [(say out "tail form")' out/.test_stdinbuf1.l.seek \
	  || { cat out/.test_stdinbuf1.l.seek; echo "FAIL an in-form (slurp in) lost the remainder"; exit 1; }
	@for w in seek pipe; do grep -qF HANDOFF-TAIL out/.test_stdinbuf2.l.$$w \
	  || { cat out/.test_stdinbuf2.l.$$w; echo "FAIL the exec'd child lost the fd position ($$w)"; exit 1; }; done
	@# past the first gulp the pumper splices the live pipe (200000 bytes against a 64K pipe)
	@{ printf '(exec ["cat"])\n'; yes HANDOFF-BULK | head -c 200000; } > out/.test_stdinbuf4.l
	@cat out/.test_stdinbuf4.l | $m 2>/dev/null | wc -c > out/.test_stdinbuf4.n
	@n=`cat out/.test_stdinbuf4.n`; [ $$n -eq 200000 ] \
	  || { echo "FAIL the pumper delivered $$n of 200000 -- the splice past the residue stopped short"; exit 1; }
	@printf '(exec ["cat" "/proc/self/fdinfo/0"])\n' > out/.test_stdinbuf3.l
	@cat out/.test_stdinbuf3.l | $m > out/.test_stdinbuf3.out 2>&1; \
	  fl=$$(sed -n 's/^flags:[[:space:]]*//p' out/.test_stdinbuf3.out); \
	  [ -n "$$fl" ] && [ $$(( $$fl & 04000 )) -eq 0 ] \
	    || { cat out/.test_stdinbuf3.out; \
	         echo "FAIL fd 0 handed on nonblocking (flags $$fl) -- stdin_give did not put the bit back"; exit 1; }
# ..and `unchug` puts drained bytes back in front of the inherited fd: all ten with, none without
	@printf 'abcdefghij' > out/.test_stdinbuf4.in
	@p='(: c (see in) _ (unsee in c) t (chug in)'; \
	  a=`$m -e "$$p k (unchug in 99) (exec [\"cat\"]))" < out/.test_stdinbuf4.in`; \
	  b=`$m -e "$$p (exec [\"cat\"]))" < out/.test_stdinbuf4.in`; \
	  { [ "$$a" = abcdefghij ] && [ -z "$$b" ]; } \
	    || { echo "FAIL unchug is not in the inherited fd offset (with=[$$a] without=[$$b])"; exit 1; }
# ctab.l is c.lex through our lex and cgram.l is c.y through our yacc: laid again, neither may move
test_moontab: $(ho)/love
	@echo LEX src/apps/moon/c.lex
	@$m lex -m moon -n clex-tab src/apps/moon/c.lex | cmp -s - src/apps/moon/ctab.l \
	  || { echo "ctab.l is not c.lex's: love lex -m moon -n clex-tab src/apps/moon/c.lex > src/apps/moon/ctab.l"; exit 1; }
	@echo YACC src/apps/moon/c.y
	@$m yacc -m moon -n cx-tab src/apps/moon/c.y | cmp -s - src/apps/moon/cgram.l \
	  || { echo "cgram.l is not c.y's: love yacc -m moon -n cx-tab src/apps/moon/c.y > src/apps/moon/cgram.l"; exit 1; }
# test_host cats the corpus to a file: faster than stdin, and one global scope
test_host: $(ho)/love $(uuvc)
	@echo TEST $m
	@cat $t > $(ho)/.test_host.l
	@{ $m $(ho)/.test_host.l </dev/null; echo $$? > $(ho)/.test_host.rc; } | tee $(ho)/.test_host.out; \
	  s=$$(cat $(ho)/.test_host.rc); \
	  [ $$s -eq 0 ] && grep -q "tests pass" $(ho)/.test_host.out
# test_hostegg -- the corpus down the egg boot. two asserts fewer than test_host: test/holo.l's
# holo laws need the glaze
test_hostegg: $(ho)/love.raw $(uuvc)
	@echo TEST $m "(egg)"
	@cat $t > $(ho)/.test_hostegg.l
	@{ env LOVE_NO_IMAGE=1 $(ho)/love.raw $(ho)/.test_hostegg.l </dev/null; echo $$? > $(ho)/.test_hostegg.rc; } | tee $(ho)/.test_hostegg.out; \
	  s=$$(cat $(ho)/.test_hostegg.rc); \
	  [ $$s -eq 0 ] && grep -q "tests pass" $(ho)/.test_hostegg.out
# test_stdincorpus -- the corpus by file, redirect and pipe, egg and baked: each must match
# the file door byte for byte past the duration
test_stdincorpus: $(ho)/love $(uuvc)
	@echo TEST the corpus down file, redirect and pipe -- egg and baked
	@cat $t > out/.test_sc.l
	@for L in "env LOVE_NO_IMAGE=1 $m" "$m"; do \
	 for d in file seek pipe; do \
	   case $$d in \
	     file) $$L out/.test_sc.l < /dev/null > out/.test_sc.$$d 2>&1;; \
	     seek) $$L < out/.test_sc.l > out/.test_sc.$$d 2>&1;; \
	     pipe) cat out/.test_sc.l | $$L > out/.test_sc.$$d 2>&1;; \
	   esac; \
	   r=$$?; \
	   [ $$r -eq 0 ] \
	     || { echo "FAIL [$$L] the $$d door exited $$r"; tail -4 out/.test_sc.$$d; exit 1; }; \
	   grep -q "tests pass" out/.test_sc.$$d \
	     || { echo "FAIL [$$L] the $$d door printed no summary"; tail -4 out/.test_sc.$$d; exit 1; }; \
	   ! grep -q "^;;" out/.test_sc.$$d \
	     || { echo "FAIL [$$L] the $$d door scared"; grep -m3 "^;;" out/.test_sc.$$d; exit 1; }; \
	   sed 's/in [0-9.]* seconds/in Xs/' out/.test_sc.$$d > out/.test_sc.$$d.n; \
	 done; \
	 for d in seek pipe; do \
	   cmp -s out/.test_sc.file.n out/.test_sc.$$d.n \
	     || { echo "FAIL [$$L] the $$d door read a different corpus than the file door"; \
	          diff out/.test_sc.file.n out/.test_sc.$$d.n | head -8; exit 1; }; \
	 done; \
	 done
	@echo "  ok   file, redirect and pipe read the corpus identically on both loves"
# test_front -- a frontend over liblove.a whose port vt would-blocks on cue; 97 on a deadlock
$(ho)/front: test/front/main.c $(S)/inle/bare.c $(S)/audio/horn.c $(love_h) $(ho)/liblove.a $(ho)/.hostcc out/lib/love_data.ld \
    out/lib/egg.h
	@echo 'CC	'$@
	@mkdir -p $(dir $@)
	@$(hcc) -o $@ test/front/main.c $(S)/inle/bare.c $(S)/audio/horn.c $(ho)/liblove.a $(data_ld)
# ..and with horn.c's seat door: the frontend's k_horn_* play the device over hornring.h
$(ho)/frontseat: test/front/main.c $(S)/inle/bare.c $(S)/audio/horn.c $(S)/audio/hornring.h $(love_h) $(ho)/liblove.a $(ho)/.hostcc out/lib/love_data.ld \
    out/lib/egg.h
	@echo 'CC	'$@
	@mkdir -p $(dir $@)
	@$(hcc) -D love_horn_seat=1 -o $@ test/front/main.c $(S)/inle/bare.c $(S)/audio/horn.c $(ho)/liblove.a $(data_ld)
test_front: $(ho)/front $(ho)/frontseat
	@echo TEST $(ho)/front
	@sh test/gate/run.sh -a front "$(ho)/front" "front: ok" test/front/io.l
	@echo TEST $(ho)/front "(src/audio/horn.c's sink, read back through the tap)"
	@sh test/gate/run.sh -a horn "env HORN=none $(ho)/front" "horn: ok" test/front/horn.l
	@echo TEST $(ho)/frontseat "(src/audio/horn.c's seat door, over the device's own ring)"
	@sh test/gate/run.sh -a hornseat "$(ho)/frontseat" "hornseat: ok" test/front/hornseat.l
# standalone smoke tests kept out of the corpus: each wants a crew module, is not idempotent
# (love0 evaluates twice), or can hang. gate = exit 0 and "<name>: ok"
hostnif_tests = test/host/gcpause.l test/host/gcage.l test/host/gcroom.l test/host/gcbudget.l test/host/mop.l test/host/stow.l test/host/deepeq.l test/host/wharf.l test/host/slip.l test/host/cb.l test/host/rune.l test/host/pty.l test/host/loader.l test/host/rdiff.l test/host/run.l test/host/luxui.l test/host/sh.l test/host/pier.l test/host/vi.l test/host/overlay.l test/host/bake.l test/host/rove.l test/host/tty.l test/host/lapiz.l test/host/papel.l test/host/kiosko.l test/host/site.l test/host/sbhttp.l test/host/salt.l test/host/libra.l test/host/clay.l test/host/tls.l test/host/tlsc.l test/host/ssh.l test/host/sshd.l test/host/gz.l test/host/gzc.l test/host/png.l test/host/imgenc.l test/host/jpeg.l test/host/webp.l test/host/pnm.l test/host/bmp.l test/host/qoi.l test/host/im.l test/host/font.l test/host/story.l test/host/design.l test/host/slop.l test/host/score.l test/host/grass.l test/host/grass99.l test/host/wade.l test/host/dusk.l test/host/court.l test/host/saver.l test/host/stones.l test/host/world.l test/host/brush.l test/host/swatch.l test/host/gpu.l test/host/flicker.l test/host/walk.l test/host/gesture.l test/host/mesh.l test/host/lore.l test/host/synth.l test/host/opl.l test/host/ops.l test/host/aplay.l test/host/flac.l test/host/icy.l test/host/ogg.l test/host/mp3.l test/host/opus.l test/host/player.l test/host/hexedit.l test/host/seek.l test/host/ptui.l test/host/mc.l test/host/torrent.l test/host/pom.l test/host/tuner.l test/host/helm.l test/host/wget.l test/host/www.l test/host/smallweb.l test/host/net.l test/host/netstack.l test/host/netsock.l test/host/netduct.l test/host/netstream.l test/host/ed.l test/host/cook.l test/host/x11.l test/host/window.l test/host/lorewin.l test/host/mittywin.l test/host/kitpng.l test/host/bee.l test/host/beeq.l test/host/locks.l test/host/hosts.l test/host/showbig.l test/host/bigprint.l test/host/lovefs.l test/host/droid.l test/host/imgcheck.l test/host/sshkeys.l test/host/uubox.l test/host/uuearly.l test/host/uusound.l
hostnif_tests += test/host/manifest.l   # the spreadsheet, raised off /love
hostnif_tests += test/host/thumbkeys.l   # the arm family's questions, by a hand table
hostnif_tests += test/host/chucho.l   # the mail reader, headless, likewise
hostnif_tests += test/host/pack.l   # directory packs: a verb runs, the table wins, a bad manifest refused
hostnif_tests += test/host/grap.l test/host/chem.l   # grap and chem without plan 9 or groff
hostnif_tests += test/host/tumble.l   # rigid bodies: rest, roll, friction, energy
# test/host/sh.l drives lush through out/love, not PATH's love
hostnif_tests += test/host/deflate.l   # deflate streams off the format's description, through every decoder
hostnif_tests += test/host/xz.l test/host/bz2.l test/host/zstd.l   # the xz, bzip2 and zstd pulls against their whole-string reads
hostnif_tests += test/host/crypt.l   # the shadow hashes, against drepper's vectors and libxcrypt
hostnif_tests += test/host/login.l   # love login over a fake root: accounts, groups, the utmp record
hostnif_tests += test/host/greet.l test/host/opens.l   # love greet headless: its keys, its box, laid over a saver
hostnif_tests += test/host/cachedir.l   # where the caches go: LOVE_CACHE, the nest's, or none
hostnif_tests += test/host/rundir.l     # where run state goes: LOVE_RUN, the nest's run, or not the nest
hostnif_tests += test/host/nonest.l     # LOVE_NEST= is no nest: readers miss, keepers refuse
hostnif_tests += test/host/sky.l    # lore's sky: the air's tables, the clouds and the light off them
hostnif_tests += test/host/pool.l   # the thread pool: widths, LOVE_THREADS and love.l, a fork's child
hostnif_tests += test/host/init.l   # init's mounts: () is ok, an error says its name
hostnif_tests += test/host/lazyglaze.l   # LOVE_LAZY_GLAZE: first-call compiles, tasks on a compile in flight
hostnif_tests += test/host/glazehot.l    # a run-time closure compiles at its call past hot-calls
hostnif_tests += test/host/quit.l   # quit drains the ports; a scare gives a piped stdin back blocking
hostnif_tests += test/host/gcleak.l   # love0 under valgrind: the collector loses no block
hostnif_tests += test/host/zimage.l   # the zero 2 w card from stand-in parts, read back by our fat and cpio
hostnif_tests += test/host/seed.l   # love seed where a file it lays cannot be run
hostnif_tests += test/host/spans.l   # libra's slow reader: offsets and notes, stripped equal to sound over the tree
hostnif_tests += test/host/casks.l   # a state at any word, moved by majors: the sound nifs, in children
hostnif_tests += test/host/selfpack.l   # the source container: an empty or all-ignored directory packs as none
hostnif_tests += test/host/netlink.l   # netlink and packet sockets, and the wifi station's pmk, rsn and dhcp frames
hostnif_tests += test/host/wchisp.l   # wch's usb isp: a flash session's bulk requests to the byte, the key by hand
hostnif_tests += test/host/edln.l   # lush's tab on a pty: keys typed, a quay screen's cells read
hostnif_tests += test/host/avrprog.l   # the avr programmer against bootloaders played on a pty
hostnif_tests += test/host/halfkay.l   # halfkay's reports to the byte, and its device argument
hostnif_tests += test/host/heed.l   # heed: a port's input or a deadline, whichever first, alone and beside a peer
# hostnif_j gates at once, longest first, a log shown only on failure; a parent's jobserver wins
hostnif_j = 4
hostnif_first = test/host/sh.l test/host/bee.l test/host/cook.l test/host/beeq.l test/host/court.l
test_hostnif: host
	@rm -rf out$(hsuf)/hostnif && mkdir -p out$(hsuf)/hostnif
	@$(MAKE) -s $(if $(findstring jobserver,$(MAKEFLAGS)),,-j$(hostnif_j)) hsuf=$(hsuf) \
	   $(patsubst test/host/%.l,hostnif-%,$(filter $(hostnif_tests),$(hostnif_first)) $(filter-out $(hostnif_first),$(hostnif_tests)))
	@echo "test_hostnif: $(words $(hostnif_tests)) gates"
hostnif-%:
	@s=test/host/$*.l; t0=`date +%s`; \
	 cat test/00-init.l test/host/00-host.l $$s | DL=$(dl) $(gsh) test/gate/run.sh hostnif-$* "$m" ": ok" \
	   > out$(hsuf)/hostnif/$*.log 2>&1 \
	   || { cat out$(hsuf)/hostnif/$*.log; echo "  (the gate above is $$s)"; exit 1; }; \
	 echo "TEST $$s ($$((`date +%s` - t0))s)"
# pure-love design models; they leak helpers into the global scope, so run standalone
doc_tests = test/proto/dest.l test/proto/spl.l
test_doc: host
	@for s in $(doc_tests); do echo "TEST $$s"; \
	  cat test/00-init.l $$s | $(gsh) test/gate/run.sh doc "$m" ": ok" \
	    || { echo "  (the gate above is $$s)"; exit 1; }; \
	done
# the glaze's x86-64 emitter and auto recognizer, holo backends catted ahead; x64 only
ifeq ($a,x64)
test_glaze: host $(love0)
	@echo TEST test/glaze-x86.l "(emit + auto)"
	@{ echo "(borrow 'holo)"; cat src/holo/x64.l src/holo/a64.l src/holo/rv64.l test/glaze-x86.l; } \
	  | $(gsh) test/gate/run.sh glaze "env LOVE_NO_IMAGE=1 $m" "test/glaze-x86:"
	@echo TEST test/gate/rebind.sh "(a rebinding, glazed, unglazed and in love0)"
	@$(gsh) test/gate/rebind.sh "$m" $(love0)
else
test_glaze:
	@sh test/gate/skip.sh gate-skip "test_glaze: skipped (host arch $a is not x64)"
endif
# test_hook -- the creation-hook laws, baked and egg. never cat hook.l in: a woken image lacks `nif`
ifneq ($(filter $a,x64 a64 rv64),)
test_hook: host
	@echo TEST test/glaze-hook.l "(the baked image)"
	@$(gsh) test/gate/run.sh -a hook "$m" "glaze-hook: ok" test/glaze-hook.l
	@echo TEST test/glaze-hook.l "(egg boot, hook.l out of the tree)"
	@$(gsh) test/gate/run.sh -a hook "env LOVE_NO_IMAGE=1 $m" "glaze-hook: ok" test/glaze-hook.l
	@echo TEST test/glaze-tail.l "(a native's tail call holds no frame, under a 64 MB budget)"
	@$(gsh) test/gate/run.sh -a hook "env LOVE_BUDGET_MB=64 $m" "glaze-tail: ok" test/glaze-tail.l
	@echo TEST test/glaze-yield.l "(a native loop yields to a waiting peer, every lane)"
	@$(gsh) test/gate/run.sh -a hook "$m" "glaze-yield: ok" test/glaze-yield.l
	@echo TEST test/glaze-park.l "(a deep group recursion parks and resumes beside an allocating peer, 384 MB)"
	@$(gsh) test/gate/run.sh -a hook "env LOVE_BUDGET_MB=384 $m" "glaze-park: ok" test/glaze-park.l
	@echo TEST test/glaze-callout.l "(the call-out and fold lanes resume, guard and test as the interpreter, hot and eager)"
	@$(gsh) test/gate/run.sh -a hook "timeout 120 $m" "glaze-fold: ok|glaze-callout: ok" test/glaze-callout.l
	@$(gsh) test/gate/run.sh -a hook "env LOVE_GLAZE_HOT=eager timeout 120 $m" "glaze-fold: ok|glaze-callout: ok" test/glaze-callout.l
	@echo TEST test/glaze-group.l "(the group lane answers what the interpreter does)"
	@$(gsh) test/gate/run.sh -a hook "$m" "glaze-group: ok" test/glaze-group.l
	@echo TEST test/glaze-saveboot.l "(the t32 egg under eager glaze: every native keeps C's callee-saved registers)"
	@if ! command -v qemu-arm >/dev/null 2>&1; then \
	   sh test/gate/skip.sh gate-skip "test_hook: no qemu-arm for the t32 egg, skipped"; exit $$?; fi; \
	  $(MAKE) -s xa=t32 out/x-t32/love && \
	  $(gsh) test/gate/run.sh -a hook "env LOVE_GLAZE_HOT=eager LOVE_NO_IMAGE=1 timeout 600 qemu-arm out/x-t32/love" "glaze-saveboot: ok" test/glaze-saveboot.l
# test_glazebench -- each bench, by stdin and by file, beats LOVE_NO_GLAZE=1 by a floor ratio
test_glazebench: host
	@echo TEST test/gate/glazebench.sh "(the benches glaze through the driver)"
	@$(gsh) test/gate/glazebench.sh $m $a
# test_glaze2 -- the rewrite's core over the corpus: printed back and run by ev, and its
# captures against ev's imports; the frame's laws here and, under qemu-user, on each cross love;
# test/gate/glaze2.sh
g2x = $(filter-out $(hosta),x64 a64 rv64 t32)
test_glaze2: host $(uuvc)
	@echo TEST test/gate/glaze2.sh "(glaze rewrite: core vs ev over the corpus)"
	@for a in $(g2x); do $(MAKE) -s xa=$$a out/x-$$a/love || exit 1; done
	@G2X="$(g2x)" $(gsh) test/gate/glaze2.sh $m out$(hsuf) $t
# test_glaze2_bake -- the egg baked under LOVE_GLAZE=2, by the call profile and as a counting image:
# the closures met before the glaze2 module drain to natives, the corpus passes on the image, and
# a queued word counts from zero; two bakes, minutes each; test/gate/g2bake.sh
test_glaze2_bake: host $(ho)/love.raw $(ho)/.dist-cat.l $(uuvc)
	@echo TEST test/gate/g2bake.sh "(an egg bake under LOVE_GLAZE=2: the queue, the keep rule, the counting cells)"
	@$(gsh) test/gate/g2bake.sh $(ho)/love.raw $(ho) $(ho)/.dist-cat.l $t
# test_glazefuzz -- 3000 random closures, glazed vs LOVE_NO_GLAZE=1; `fires=` proves work;
# a budget makes a runaway corpus die ;; oom (peak ~95 MB). glazed twice: compiled when made, and
# compiled at a later call through hotcell as a run past the ceiling is (LOVE_GLAZE_HOT=2)
test_glazefuzz: host
	@echo TEST test/gate/glazefuzz.l "(glaze differential fuzz: glazed when made and when hot, vs interpreted)"
	@off=out/.gfuzz_off.out; \
	  LOVE_NO_IMAGE=1 LOVE_NO_GLAZE=1 LOVE_BUDGET_MB=400 $m test/gate/glazefuzz.l > $$off 2>/dev/null \
	    || { echo "FAIL glazefuzz: the INTERPRETED run died"; exit 1; }; \
	  foff=`sed -n 's/^fires=//p' $$off`; \
	  [ "$$foff" = 0 ] || { echo "FAIL glazefuzz: LOVE_NO_GLAZE=1 fired or stopped early (fires=$$foff)"; exit 1; }; \
	  sed '$$d' $$off > $$off.body; \
	  for hot in eager 2; do \
	    on=out/.gfuzz_$$hot.out; \
	    LOVE_GLAZE_HOT=$$hot LOVE_NO_IMAGE=1 LOVE_BUDGET_MB=400 $m test/gate/glazefuzz.l > $$on 2>/dev/null \
	      || { echo "FAIL glazefuzz: the GLAZED run died (LOVE_GLAZE_HOT=$$hot)"; exit 1; }; \
	    fon=`sed -n 's/^fires=//p' $$on`; \
	    [ -n "$$fon" ] || { echo "FAIL glazefuzz: no fires= trailer, the run stopped early (LOVE_GLAZE_HOT=$$hot)"; exit 1; }; \
	    [ "$$fon" -gt 0 ] \
	      || { echo "FAIL glazefuzz: the glazed run native-backed NOTHING (fires=0, LOVE_GLAZE_HOT=$$hot)"; exit 1; }; \
	    sed '$$d' $$on > $$on.body; \
	    cmp -s $$on.body $$off.body \
	      || { echo "FAIL glazefuzz: the glaze DISAGREES with the interpreter (LOVE_GLAZE_HOT=$$hot)"; \
	           echo "  first differing case:"; \
	           cmp $$on.body $$off.body 2>&1 | head -1; \
	           n=`cmp $$on.body $$off.body 2>/dev/null | sed -n 's/.*line \([0-9]*\).*/\1/p'`; \
	           [ -n "$$n" ] && { echo "  glazed: `sed -n $${n}p $$on.body`"; \
	                             echo "  interp: `sed -n $${n}p $$off.body`"; }; \
	           exit 1; }; \
	    echo "  LOVE_GLAZE_HOT=$$hot: $$fon closures native-backed, `wc -l < $$on.body` cases, all agree"; \
	  done
else
test_hook:
	@sh test/gate/skip.sh gate-skip "test_hook: skipped (the hook emits for x64 / a64 / rv64; host arch is $a)"
test_glazebench test_glazefuzz:
	@sh test/gate/skip.sh gate-skip "$@: skipped (the glaze emits for x64 / a64 / rv64; host arch is $a)"
endif
# the SAT solver's laws over the sources, then `love sat` raised off /love
test_sat: host
	@echo TEST test/law/sat.l + love sat
	@cat $(filter-out src/apps/sat/cli.l,$(satfiles)) test/law/sat.l \
	  | $(gsh) test/gate/run.sh sat "$m" "sat: Stages 1-3 ok|src/apps/sat/dimacs: ok|src/apps/sat/flat: ok"
	@$(gsh) test/gate/satverb.sh $m
# `love sfdisk` raised off /love: dumps, round trips, refusals, and util-linux sfdisk's bytes where it is
test_sfdisk: host
	@echo TEST src/apps/sfdisk.l + love sfdisk
	@$(gsh) test/gate/sfdisk.sh $m
# flat.l's refutations checked by drat-trim (fetched into out/drat; skips offline)
test_drat: host
	@cd src/apps/sat && ./dratcheck.sh || { echo "FAIL drat"; exit 1; }
# lux's pure core: the StackSet with xmonad's QuickCheck laws and a seeded fuzz
test_lux: host
	@$m test/gate/gates.l lux < /dev/null
# harp: the pattern algebra as queries, plus one cycle to .wav and one second out horn=none
test_harp: host
	@$m test/gate/gates.l harp < /dev/null
# test_gates -- the app-law rows in one love; each row also runs by its own target
test_gates: host
	@echo TEST test/gate/gates.l "(the app-law rows, one love)"
	@$m test/gate/gates.l < /dev/null
# test_seat: an app fired by its file name, the dispatch door no other gate reaches; a seat
# answering () fails silently
gate_m += test_seat
gate_m += test_hashrun   # a hash across processes
gate_m += test_walkroom   # a walk past the gap, and past the budget
gate_m += test_cli   # exit status: 0 working, 1 unopenable, 2 malformed, a verb's own charm
gate_m += test_nest   # love nest, in a HOME of its own
gate_m += test_spin   # a waiting machine spends nothing
gate_m += test_lanesremote   # lanes.sh --remote over stand-in hosts, one dropping its lanes

# the checked-in icon must be what src/tools/mkicon.l lays
test_web: host
	@echo TEST src/tools/mkicon.l
	@mkdir -p out/.w
	@env -u LOVE_NO_IMAGE $m src/tools/mkicon.l src/quay/cga_8x8.c 3 32 out/.w/favicon.png 2>/dev/null
	@cmp -s out/.w/favicon.png web/favicon.png \
	  || { echo "  FAIL: a committed web asset is behind web/ -- run make web and commit"; exit 1; }
	@echo "  web: ok -- the icon is what web/ lays"
test_sb: host out$(hsuf)/sb
	@echo TEST src/apps/sb/sb.l + test/host/sb.l
	@cat test/00-init.l test/host/sb.l | $(gsh) test/gate/run.sh sb "$m" "sb: ok"
# the kore smokes run through the crew layer, warm per spawn
korerun = $m
# spelled, as common.sh is dotted, never run. `make test_kore_sed` runs one
kore_parts = laws diff toolchain line sort ls grep field column encode fs sed proc \
  procfs sh fork awk find record sum expr bc stat time patch pager top lapiz archive \
  misc ed openssl prop-seams prop-door prop-status
test_kore: host
	@for p in $(kore_parts); do $(gsh) test/kore/$$p.sh $(ho) $m || exit 1; done
$(kore_parts:%=test_kore_%): test_kore_%: host
	@$(gsh) test/kore/$*.sh $(ho) $m
# the fuzz lanes run capped: a heap budget, so a runaway corpus dies ;; oom, and a clock, since
# near the budget the collector slows quadratically before it gives up
fuzzlate = [ $$? -ne 124 ] || echo "  (it ran out its clock)"
# test/fuzz.l's net law over a wider seed range: every net a star, a tray's net its list's
test_netfuzz: host
	@echo TEST test/gate/netfuzz.l "(net is a star: every kind, nested, and a tray against its list)"
	@cat test/00-init.l test/fuzz.l test/gate/netfuzz.l | LOVE_BUDGET_MB=400 timeout 300 $(gsh) test/gate/run.sh netfuzz "$m" "netfuzz: ok" \
	  || { $(fuzzlate); exit 1; }
# grep + sed against GNU over seeded random patterns; skips without GNU (`grep` may be ugrep).
# each tool run peaks ~15 MB, the lane ~2 min
test_refuzz: host
	@echo TEST test/gate/refuzz.sh
	@LOVE_BUDGET_MB=200 timeout 900 $(gsh) test/gate/refuzz.sh $m \
	  || { $(fuzzlate); echo "FAIL refuzz -- grep or sed parted from GNU, or died"; exit 1; }
# cook against GNU make differentially (an unknown builtin expands empty in silence); skips without
gate_m += test_cookdiff
# test_dist smokes the baked binary's verb rail, cc door, image chain and in-image lane
test_dist: $(ho)/love
	@$(gsh) test/gate/dist.sh smoke $(ho)/love
# test_roster -- a bake that leaves units out: their verbs raised off /love, then baked back
test_roster: $(ho)/love
	@echo TEST test/gate/roster.sh
	@$(gsh) test/gate/roster.sh $(ho)/love
# test_seed -- the artifact rebuilds itself byte for byte; -g defers to an ambient cc, test_distboot poisons them all
test_seed: $(ho)/love
	@echo TEST love seed "(the fixpoint)"
	@rm -rf $(ho)/.seedtest && mkdir -p $(ho)/.seedtest
	@$(ho)/love seed -g $(ho)/.seedtest > $(ho)/.test_seed.out 2>&1 \
	  || { tail -20 $(ho)/.test_seed.out; echo "FAIL love seed"; exit 1; }
	@tail -1 $(ho)/.test_seed.out
	@rm -rf $(ho)/.seedtest
# vi: the modal engine's laws, then scripted `love vi` sessions over a pipe
test_vi: host
	@echo TEST src/apps/{vi/hue,vi/hues,vi/core}.l test/law/{stage,vi}.l
	@cat test/00-init.l src/apps/kore/text.l src/apps/kore/u.l src/apps/kore/core.l src/apps/kore/re.l src/apps/kore/sed.l src/apps/libra/lint.l \
	    test/law/stage.l \
	    src/apps/vi/config.l src/apps/vi/hue.l src/apps/vi/hues.l src/apps/vi/core.l test/law/vi.l \
	  | $(gsh) test/gate/run.sh vi "$m" "test/law/vi:"
	@export LOVE_NEST=$(abspath $(ho))/.vi-nest; rm -rf $$LOVE_NEST; mkdir -p $$LOVE_NEST/etc; \
	  rm -f $(ho)/.vi1; \
	  printf 'ihello world\033:wq\n' | $(korerun) vi $(ho)/.vi1 > /dev/null 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && [ "$$(cat $(ho)/.vi1)" = "hello world" ]; } \
	    || { echo "FAIL kore vi create+write (exit $$r)"; exit 1; }; \
	  printf 'ddZZ' | $(korerun) vi $(ho)/.vi1 > /dev/null 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && [ "$$(cat $(ho)/.vi1)" = "" ]; } \
	    || { echo "FAIL kore vi dd+ZZ (exit $$r)"; exit 1; }; \
	  printf 'ix\033:q!\n' | $(korerun) vi $(ho)/.vi1 > /dev/null 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && [ "$$(cat $(ho)/.vi1)" = "" ]; } \
	    || { echo "FAIL kore vi q! holds fire (exit $$r)"; exit 1; }; \
	  printf 'AX\033u:wq\n' | $(korerun) vi $(ho)/.vi1 > /dev/null 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && [ "$$(cat $(ho)/.vi1)" = "" ]; } \
	    || { echo "FAIL kore vi undo (exit $$r)"; exit 1; }; \
	  printf 'ione\ntwo\nthree\033:1,$$s/o/0/g\n:2,3m0\n:wq\n' \
	    | $(korerun) vi $(ho)/.vi1 > /dev/null 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && [ "$$(tr '\n' ' ' < $(ho)/.vi1)" = "tw0 three 0ne " ]; } \
	    || { echo "FAIL kore vi ex :s + :m (exit $$r)"; exit 1; }; \
	  rm -f $(ho)/.vi2 $(ho)/.vi3; \
	  printf 'ione\033:wn\nitwo\033:w\n:N\nAx\033:w\n:q\n:q\n' \
	    | $(korerun) vi $(ho)/.vi2 $(ho)/.vi3 > /dev/null 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && [ "$$(cat $(ho)/.vi2 $(ho)/.vi3 | tr '\n' ' ')" = "onex two " ]; } \
	    || { echo "FAIL kore vi arglist (exit $$r)"; exit 1; }; \
	  rm -f $(ho)/.vi1; printf '(shiftwidth 4)\n(autoindent 0)\n' > $$LOVE_NEST/etc/vi.l; \
	  printf 'ix\033>>o  y\033:wq\n' | $(korerun) vi $(ho)/.vi1 > /dev/null 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && [ "$$(tr '\n' '|' < $(ho)/.vi1)" = "    x|  y|" ]; } \
	    || { echo "FAIL kore vi etc/vi.l: shiftwidth 4, autoindent off (exit $$r): $$(tr '\n' '|' < $(ho)/.vi1)"; exit 1; }; \
	  rm -rf $$LOVE_NEST; \
	  echo "kore: vi (laws + piped create/dd/q!/undo/ex/arglist end-to-end + etc/vi.l) ok"
# mooncc: the pipeline's goldens, then compile-and-run against a gcc -O0 differential
moonrun = $m mooncc
# love0 for the inline-asm checks: the bootstrap lane binds its own `post`
test_moon: host $(love0) $(ho)/mooncc0.image test_psnap $(call rt_for,x64 a64 rv64 rv32 i386)
	@$(gsh) test/gate/moon.sh $(ho) $m $(love0)
# the parser's prefix memo: its laws, then its oracle -- each runtime group of an isa compiled
# with every unit parsed whole is the archive the build laid. psnap_isas="$(rt_isas)" runs them all
psnap_isas ?= x64
psnap_legs = $(foreach i,$(psnap_isas),$(foreach g,$(call rt_gs,$i),psnap-$i-$g))
define psnapleg
.PHONY: psnap-$(1)-$(2)
psnap-$(1)-$(2): out/rt/$(1)/$(2).a
	@MOON_NOSNAP=1 $$(rtlove) src/tools/mkrt.l -m $$(ho)/.psnap-$(1)-$(2).a $(1) $$(patsubst %/mksys.l,$(if $(filter $(rt_nosys),$(1)),,mksys),$$(call rt_src,$(2))) && cmp $$(ho)/.psnap-$(1)-$(2).a $$< && rm -f $$(ho)/.psnap-$(1)-$(2).a || { echo "  psnap: FAIL -- $$< is not its whole parse"; exit 1; }
endef
$(foreach i,$(psnap_isas),$(foreach g,$(call rt_gs,$i),$(eval $(call psnapleg,$i,$g))))
test_psnap: $(love0) $(ho)/mooncc0.image $(psnap_legs)
	@echo 'TEST test/gate/psnap.sh (the prefix memo against the whole parse)'
	@$(gsh) test/gate/psnap.sh $(love0) wake $(ho)/mooncc0.image
	@echo '  psnap: ok -- $(words $(psnap_legs)) runtime groups ($(psnap_isas)) are their whole parse'
# the generated headers, dest:source:value:check, written by `make mx` and diffed by test_clay;
# a refresh is gated by `make test`
mx_gen = src/mx.h:src/tools/mx.l:mx-h:mx-ok src/kinds.h:src/tools/mx.l:kinds-h:mx-ok src/nifs.h:src/tools/nifs.l:nifs-h:nifs-ok \
         src/quay/cp437.h:src/quay/quay.l:q-437:q-437-ok \
         src/compress/inf.h:src/compress/inf.l:inf-h:inf-ok src/compress/inf_run.h:src/compress/inf.l:inf-rh:inf-ok src/compress/inf_st.h:src/compress/inf.l:inf-sh:inf-ok \
         src/compress/bz.h:src/compress/bz.l:bz-h:bz-ok \
         src/compress/lz.h:src/compress/lz.l:lz-h:lz-ok \
         src/mag.h:src/tools/mag.l:mag-h:mag-ok
# the obligations vc.l lays beside the headers, common.mk's uuvc: the corpus reads them out of
# out/, never the tree, since the carried specs lay them again. love0 lays them, so no lane waits
# on the bake; test_clay holds love to the same bytes
uu_gen = $(uuvc_d)/uuinfvc.l:src/compress/inf.l:inf-vc:inf-ok $(uuvc_d)/uuzbvc.l:src/compress/bz.l:bz-vc:bz-ok \
         $(uuvc_d)/uuzxvc.l:src/compress/lz.l:lz-vc:lz-ok $(uuvc_d)/uumagvc.l:src/tools/mag.l:mag-vc:mag-ok
# love0's other lays, the Makefile's rules: test_clay holds love to them as to uu_gen's
l0_gen = out/lib/gpark.h:src/tools/gpark.l:gpark-h:gpark-ok out/lib/love_data.ld:src/tools/mx.l:mx-ld:mx-ok
# \# is load-bearing: a bare # in a make variable starts a comment
mxsplit = d=$${s%%:*}; r=$${s\#*:}; l=$${r%%:*}; r=$${r\#*:}; v=$${r%%:*}; k=$${r\#*:}; o=out/.`basename $$d`
# the egg lane: the crew in the warm book shadows names these generators use
mxlay   = LOVE_NO_IMAGE=1 $m -l $$l -e "(: _ (? $$k 0 (quit 1)) _ (puts $$v) (quit 0))"
mx: host
	@echo 'LOVE	'src/mx.h src/kinds.h src/nifs.h cp437.h inf.h inf_run.h inf_st.h bz.h lz.h mag.h "(src/tools/mx.l + src/tools/nifs.l + quay.l + inf.l + bz.l + lz.l + mag.l on $m)"
	@for s in $(mx_gen); do $(mxsplit); $(mxlay) > $$o || exit 1; done
	@for s in $(mx_gen); do $(mxsplit); mv $$o $$d; done
# each header depends on its table alone ($(m) would close a loop); with no love it stands
define mx_dep
$(word 1,$(subst :, ,$(1))): $(word 2,$(subst :, ,$(1)))
	@if test -x $$(m); then \
	   $$(m) -l $$< -e "(: _ (? $(word 4,$(subst :, ,$(1))) 0 (quit 1)) _ (puts $(word 3,$(subst :, ,$(1)))) (quit 0))" > out/.$$(@F) || exit 1; \
	   cmp -s out/.$$(@F) $$@ || echo "LOVE	$$@ (relaid -- $$< moved)"; \
	   mv out/.$$(@F) $$@; \
	 else touch $$@; fi
endef
$(foreach s,$(mx_gen),$(eval $(call mx_dep,$(s))))
src/compress/inf.h src/compress/inf_run.h src/compress/inf_st.h src/compress/bz.h src/compress/lz.h src/mag.h $(uuvc): src/compress/vc.l
src/mag.h $(uuvc_d)/uumagvc.l: src/compress/ring.l
src/compress/inf.h src/compress/inf_run.h src/compress/inf_st.h $(uuvc_d)/uuinfvc.l: src/compress/deflate.l
# a laid text follows its spec and what the spec borrows, clay.l among them
$(uuvc): src/apps/moon/clay.l
define uu_dep
$(word 1,$(subst :, ,$(1))): $(word 2,$(subst :, ,$(1))) | $$(love0)
	@echo 'LOVE	'$$@
	@mkdir -p $$(@D)
	@LOVE_NO_IMAGE= $$(love0) -l $$< -e "(: _ (? $(word 4,$(subst :, ,$(1))) 0 (quit 1)) _ (puts $(word 3,$(subst :, ,$(1)))) (quit 0))" > $$@.tmp < /dev/null \
	   && mv $$@.tmp $$@ || { rm -f $$@.tmp; echo "FAIL $$@: $$< does not lay"; exit 1; }
endef
$(foreach s,$(uu_gen),$(eval $(call uu_dep,$(s))))
.PHONY: uuvc
uuvc: $(uuvc)
# test/spec.l's closed asserts as uu laws over test/proof/uu/zbin.l, out of the corpus: the
# uu lanes read it, and uu2coq and uu2lean carry it to rocq and lean
uuspec = $(uuvc_d)/uuspecgen.l
$(uuspec): src/tools/spec2uu.l test/spec.l | $(love0)
	@echo 'LOVE	'$@
	@mkdir -p $(@D)
	@LOVE_NO_IMAGE= $(love0) src/tools/spec2uu.l > $@.tmp 2> out/.spec2uu.err < /dev/null \
	   && mv $@.tmp $@ || { rm -f $@.tmp; cat out/.spec2uu.err; echo "FAIL $@: spec2uu does not lay"; exit 1; }
# the corpus certified once by $m and laid for both kernels (src/tools/uuexport.l): lean's modules
# and rocq's uugen.v. test_uulean and test_uugen read it, whichever runs first lays it
uuexp = $(ho)/uuexp
$(uuexp)/.built: $(ho)/love $(uuvc) $(uuspec) src/tools/uuexport.l src/tools/uu2lean.l src/tools/uu2coq.l \
                 $(wildcard test/uu*.l test/proof/uu/*.l)
	@echo 'LOVE	'$(uuexp) "(src/tools/uuexport.l on $m)"
	@rm -rf $(uuexp); mkdir -p $(uuexp)/lean
	@UUVC=$(uuvc_d) $m src/tools/uuexport.l $(uuexp)/lean > $(uuexp)/uugen.v || { tail -3 $(uuexp)/uugen.v; exit 1; }
	@touch $@
# test_clay -- (cparse (clay-show ast)) == ast over test/cc, the headers regenerate, and mooncc parses
# their includers to the clay vc.l laid (test/gate/clayeq.l)
test_clay: host $(uuvc) out/lib/gpark.h out/lib/love_data.ld
	@echo TEST test/gate/clay.l "(clay G1: (cparse (clay-show c)) == c over test/cc)"
	@$m -l test/gate/clay.l < /dev/null
	@for s in $(mx_gen); do $(mxsplit); $(mxlay) > $$o; \
	   cmp -s $$o $$d || { echo "FAIL $$d is not what $$l lays -- run: make mx"; \
	                       diff -u $$d $$o | head -20; exit 1; }; done
	@for s in $(uu_gen) $(l0_gen); do $(mxsplit); $(mxlay) > $$o; \
	   cmp -s $$o $$d || { echo "FAIL $$d, love0's lay, is not what $$l lays on $m"; \
	                       diff -u $$d $$o | head -20; exit 1; }; done
	@echo "clay-mx: src/mx.h, src/kinds.h, src/nifs.h, cp437.h, inf.h, inf_run.h, inf_st.h, bz.h, lz.h and mag.h regenerate identically; uuinfvc.l, uuzbvc.l, uuzxvc.l, uumagvc.l, gpark.h and love_data.ld lay the same on love0 and $m"
	@for s in $(mx_gen) $(uu_gen) $(l0_gen); do $(mxsplit); rm -f $$o; done
	@echo TEST test/gate/clayeq.l "(moon-uu rung 1: mooncc's parse of gz.c, bz2.c, xz.c and big.c holds the clay vc.l laid)"
	@$m -l src/compress/inf.l -l test/gate/clayeq.l -e '(ceq-run "inf" "src/compress/gz.c" ["inf.h" "inf_run.h" "inf_st.h"] inf-specs)' < /dev/null
	@$m -l src/compress/bz.l -l test/gate/clayeq.l -e '(ceq-run "bz" "src/compress/bz2.c" ["bz.h"] bz-specs)' < /dev/null
	@$m -l src/compress/lz.l -l test/gate/clayeq.l -e '(ceq-run "lz" "src/compress/xz.c" ["lz.h"] lz-specs)' < /dev/null
	@$m -l src/tools/mag.l -l test/gate/clayeq.l -e '(ceq-run "mag" "src/big.c" ["mag.h"] mag-specs)' < /dev/null
# test_moonfuzz -- each test/cc file mutated eight ways: no scare, no hang, G1 where it parses.
# mooncc runs in this process, so the budget reaches it (peak ~215 MB, passes at 60; ~1 min)
test_moonfuzz: host
	@echo TEST test/gate/moonfuzz.l "(moon refusal fuzz: 8 mutants per file over test/cc)"
	@LOVE_BUDGET_MB=400 timeout 600 $m -l test/gate/moonfuzz.l < /dev/null || { $(fuzzlate); exit 1; }
# calls between mooncc and gcc, clang on x64, i386, a64 (an a64 host, else qemu) and rv64 (qemu), drawn from a seed. ABI_N=2000 ABI_SEED=7 for more
test_abi: host $(call rt_for,x64)
	@$(gsh) test/gate/abi.sh $(ho) $m x64 $${ABI_N:-200} $${ABI_SEED:-1}
test_abi_i386: host $(call rt_for,i386)
	@$(gsh) test/gate/abi.sh $(ho) $m i386 $${ABI_N:-200} $${ABI_SEED:-1}
test_abi_a64: host $(call rt_for,a64)
	@$(gsh) test/gate/abi.sh $(ho) $m a64 $${ABI_N:-200} $${ABI_SEED:-1}
test_abi_rv64: host $(call rt_for,rv64)
	@$(gsh) test/gate/abi.sh $(ho) $m rv64 $${ABI_N:-200} $${ABI_SEED:-1}
# t32a (hosted thumb2, AAPCS-VFP), rv32 and mips under qemu-user, every pairing linked by ours with moonlibc
test_abi_t32: host $(call rt_for,t32a)
	@$(gsh) test/gate/abi.sh $(ho) $m t32a $${ABI_N:-200} $${ABI_SEED:-1}
test_abi_rv32: host $(call rt_for,rv32)
	@$(gsh) test/gate/abi.sh $(ho) $m rv32 $${ABI_N:-200} $${ABI_SEED:-1}
# t16 (v6-M, soft float) and t32sp (v7E-M, a single's VFP) with a t32a report and runtime, their
# objects calling it only by integers
test_abi_t16: host $(call rt_for,t32a)
	@$(gsh) test/gate/abi.sh $(ho) $m t16 $${ABI_N:-200} $${ABI_SEED:-1}
test_abi_t32sp: host $(call rt_for,t32a)
	@$(gsh) test/gate/abi.sh $(ho) $m t32sp $${ABI_N:-200} $${ABI_SEED:-1}
test_abi_mips: host $(call rt_for,mips)
	@$(gsh) test/gate/abi.sh $(ho) $m mips $${ABI_N:-200} $${ABI_SEED:-1}
# xtensa's CALL0 with esp gcc the judge, found on PATH (skipped without it), bare under qemu-xtensa
test_abi_xtensa: host
	@$(gsh) test/gate/abi.sh $(ho) $m xtensa $${ABI_N:-200} $${ABI_SEED:-1}
# test_forge -- love-written nifs via holo agree with the C nif they deopt into; none fitted fails
test_forge: host
	@echo TEST test/gate/forge.l "(forge: love IR -> holo -> nif -> differential)"
	@LOVE_NO_IMAGE=1 $m -l test/gate/forge.l < /dev/null
# every test/cc/*.c by `mooncc -t $*`, plain and -Os, held to its references; the table is in ccbat.sh
test_cca64 test_ccrv64 test_ccrv32 test_ccxtensa test_ccmips test_ccavr test_cci386 test_cci386m16 test_ccwasm test_cct16 test_cct32 test_cct32a: test_cc%: host
	@$(gsh) test/gate/ccbat.sh $* $(ho) $m
# the runtimes each links; avr's and real mode's are their own
$(foreach i,a64 rv64 rv32 xtensa mips i386 wasm t16 t32a,$(eval test_cc$i: $(call rt_for,$i)))
test_cct32: $(call rt_for,t32 t16 t32sp)
# rv32's and mips's hosted legs are held to a t32 linux build
test_ccrv32 test_ccmips: $(call rt_for,t32)
# c-testsuite held to its shipped stdout, misses rostered in cts.sh
test_cts: host $(call rt_for,x64)
	@DL=$(dl) $(gsh) test/gate/cts.sh x64 $(ho) $m
test_cts_a64 test_cts_rv64 test_cts_wasm: test_cts_%: host $(call rt_isa_a,%)
	@DL=$(dl) $(gsh) test/gate/cts.sh $* $(ho) $m
# the tests fetch their pinned, hash-checked inputs into dl/ themselves, once (test/gate/dl.sh
# holds the pins; `make clean` keeps dl/); a failed fetch skips loudly
# test_ccport -- tcc and chibicc built by mooncc, held to their gcc builds (test/gate/ccport.sh)
test_ccport: host
	@DL=$(dl) $(gsh) test/gate/ccport.sh $(ho) $m
# test_libc -- test/libc/*.c built by mooncc and by gcc, outputs compared
gate_hm += test_libc
test_libc: $(call rt_for,x64 a64 rv64 rv32 t32a wasm i386)
# test_ulp -- the math floor built by both compilers must agree bit for bit
gate_hm += test_ulp
# test_softfp -- rt.c's soft fpu/umull/clz against hardware, system cc and mooncc's backends
gate_hm += test_softfp
test_softfp: $(call rt_for,x64 a64 rv64)
# test_softfp128 -- moonlibc's binary128 helpers (tf.c) against a native binary128, and mooncc's
# builds of them on five targets against those answers
gate_hm += test_softfp128
# test_reloc32 -- arm32 --emit-relocs: linked 64K apart, the table is the words that moved;
# MOVW/MOVT absolutes refuse
gate_hm += test_reloc32
# test_rtall -- every header name links on every carried isa, from the carried archive alone
gate_hm += test_rtall
# every love C file and moonlibc by mooncc, the system linker binding; opt-in, x64 only
test_selfhost: host $(uuvc) out/lib/love_data.ld
	@echo TEST $(ho)/love-selfhost
	@$(raw_env) $(gsh) test/gate/selfhost.sh $(ho) $m $t
# the gcc-free fixpoint: test_selfhost plus our libc, lm.c, sys.o and linker. raw_env is shared
# with the cross twins
raw_env = gate_love_c='$(love_tu_c)' gate_host_c='$(host_c)' gate_arch_c='$(hosta_c)' gate_hosta='$(hosta)' gate_seat_c='$(S)/archive/noblob.c'
test_raw: host $(uuvc)
	@$(raw_env) $(gsh) test/gate/raw.sh x64 $(ho) $m $t
# test_tco0 -- love at tco=0 (love0 never reaches the glaze's lvm shape): build, bake, corpus in
# its own hsuf'd tree. no vmret: at tco=0 an lvm returns
test_tco0: host $(love0) $(ho)/mooncc0.image
	@$(MAKE) --no-print-directory tco=0 host
	@$(MAKE) --no-print-directory tco=0 test_host
	@echo "test_tco0: the trampoline builds, bakes and passes the host corpus"
# test_prof -- make prof=1's sampler: its ev names threads, LOVE_PROF reports them, the real
# love carries neither. its own tree, out/profile
test_prof: host
	@$(MAKE) --no-print-directory prof=1 host
	@$(gsh) test/gate/prof.sh out/profile/love $(ho)/love $(ho)
# test_hdiff -- gcc and clang each link the whole vm at tco=1: build, answer, quick suite, ret-free
gate_cc += test_hdiff
# test_ccwarn -- gcc and clang build love0 and the vm with -Werror
gate_cc += test_ccwarn
# the `CC=mooncc` driver: $(cflags) through -c, libc pulled by need, -shared and -nostdlib loud
test_drv: host
	@$(gsh) test/gate/drv.sh $(ho) $(cflags)
# src/inle/<a>/asmops.h compiled by mooncc and clang, compared op by op; skips without llvm-objdump
gate_ho += test_asmops
# host cc only. test_dtb: src/inle/dtb.h on built trees: the other cell width, non-memory reg,
# banks, clamps, long cmdline, torn magic. test_ffalloc: ffalloc.h's free list, checked every step
test_dtb test_ffalloc: test_%:
	@echo TEST test/gate/$*.c
	@$(CC) -I$S/inle -I$S -I$R -o $(ho)/.$*gate $R/test/gate/$*.c
	@$(ho)/.$*gate
# test_rvboot -- the rv64 boot stub and dtb door under qemu virt + OpenSBI, linked by ldkern (a
# machine enters at the load address, not crt0). exit 42
rvboot_o = $(ko)/rv64/rv64/boot.o $(ko)/rv64/inle/rv64/dtb.o $(ko)/rv64/rvboot.o
$(ko)/rv64/rvboot.o: test/gate/rvboot.c $(love_h) $(S)/inle/k.h $(S)/inle/dtb.h $(mooncc_dep)
	@echo 'MOON	'$@
	@mkdir -p "$(dir $@)"
	@$(mooncc) -I$(ko)/rv64 -I. -Isrc -Isrc/inle -I$(ho) -Iout/lib -I$R -I$S/apps/moon/include \
	  -t rv64 -c $< -o $@
$(ko)/rv64/rvboot.elf: $(rvboot_o) test/gate/rvboot.l $m
	@echo 'RVLINK	'$@
	@LOVE_NO_IMAGE= $m test/gate/rvboot.l $(rvboot_o) $@
test_rvboot: host
	@$(MAKE) -s a=rv64 $(ko)/rv64/rv64/boot.o $(ko)/rv64/inle/rv64/dtb.o
	@$(MAKE) -s $(ko)/rv64/rvboot.elf
	@sh test/gate/boot.sh rvboot "$(MAKE)"
# test_vec -- real CPU exceptions and their reports. kvec.o: $(moon_d) at the host arch, else the
# cross lane's. two ifeqs, never an else-ifeq
kvec_x64  = out/x-x64/o/kvec.o
kvec_a64 = out/x-a64/o/kvec.o
kvec_rv64 = out/x-rv64/o/kvec.o
ifeq ($(hosta),x64)
kvec_x64  = $(moon_d)/kvec.o
endif
ifeq ($(hosta),a64)
kvec_a64 = $(moon_d)/kvec.o
endif
test_vec: host
	@$(MAKE) -s $(src_tree) out/rootfs.tar
	@rm -rf out/vec && mkdir -p out/vec
	@$(MAKE) -s $(if $(findstring jobserver,$(MAKEFLAGS)),,-j3) vec-x64 vec-a64 vec-rv64
vec-%:
	@{ $(MAKE) -s a=$* kernel && $(gsh) test/gate/vec.sh $* out/love-$*.elf $(kvec_$*); } \
	   > out/vec/$*.log 2>&1; r=$$?; cat out/vec/$*.log; exit $$r
# the fixpoint: love1 rebuilds every TU into love2, byte-identical; the link list is make's
# objects, never a glob. test_extra only
test_fixpoint: host $(moon_seat_o) $(love0) $(ho)/mooncc0.image
	@gate_love_c='$(love_tu_c)' gate_host_c='$(host_c)' gate_seat_c='$(S)/archive/noblob.c' \
	  $(gsh) test/gate/fixpoint.sh $(ho) $(love0) $(hosta) $(moon_d) $(moon_o) $(moon_seat_o)
# the cross fixpoint under qemu-user; opt-in (`make xa=rv64 test_xfixpoint`), skips without qemu
test_xfixpoint: $(x_o) $(x_seat_o) $(love0) $(ho)/mooncc0.image
	@gate_love_c='$(love_tu_c)' gate_host_c='$(host_c)' gate_seat_c='$(S)/archive/noblob.c' \
	  sh test/gate/xfixpoint.sh $(ho) $(love0) $(xqemu) $(xa) mksys-$(xa) $(tco) $(xod) $(xa) $(x_o) $(x_seat_o)
# test_fat -- the fat container: native answer, deterministic pack, foreign member under qemu-user
test_fat: dist-fat
	@sh test/gate/fat.sh $(fat) $a $(xa) $(xqemu) "$(love0)" $(ho) $(xd) $(uname_$(xa))
# one binary answers every kernel alike, on a bee host with cap freebsd-x64/netbsd-x64 (-a64, -rv64,
# -arm, -i386 likewise) or dragonfly-x64 (or FBSD_SSH/NBSD_SSH/DFLY_SSH); skips without. FBSD_SEED=1/NBSD_SEED=1
# adds `love seed` there
.PHONY: test_dragonfly test_freebsd test_netbsd test_freebsd_a64 test_netbsd_a64 test_freebsd_rv64 test_netbsd_rv64 test_freebsd_t32 test_netbsd_t32 test_freebsd_i386 test_netbsd_i386
# test_OS_ISA: the local half under qemu-user; rv64 hosts are riscv64 guests (the doors are each
# kernel's number register: linux a7, freebsd t0, netbsd t6), arm and i386 the 64-bit boxes' 32-bit lanes
test_freebsd test_netbsd test_freebsd_a64 test_netbsd_a64 test_freebsd_rv64 test_netbsd_rv64 test_dragonfly \
test_freebsd_t32 test_netbsd_t32 test_freebsd_i386 test_netbsd_i386: host $(love0) $(ho)/mooncc0.image
	@$(gsh) test/gate/osbox.sh $(ho) $(love0) $(subst _, ,$(@:test_%=%))
# test_raw_bake -- the mooncc PIE bakes and wakes its own image; x64 only, opt-in
test_raw_bake: test_raw $(uuvc)
	@sh test/gate/raw-bake.sh $(ho) $t
# test_raw's rv64 twin under qemu-riscv64, whole corpus over the egg; skips without qemu
test_raw_rv64: host $(uuvc)
	@$(raw_env) $(gsh) test/gate/raw.sh rv64 $(ho) $m $t
# test_raw's a64 twin under qemu-user. $t stays in C byte order (uu.l before uukindlaw.l);
# callout.l only an a64 love may read, gate_sentinel proves it was
test_raw_a64: host $(uuvc)
	@$(raw_env) gate_sentinel='test/a64/callout:.* ok' \
	  $(gsh) test/gate/raw.sh a64 $(ho) $m $t test/a64/callout.l
# test_love_rv64, test_love_t32 -- the cross-built artifact under qemu-user
test_love_rv64 test_love_t32: host $(ho)/.dist-cat.l $(uuvc)
	@$(MAKE) -s xa=$(@:test_love_%=%) out/x-$(@:test_love_%=%)/love
	@$(gsh) test/gate/qlove.sh $(@:test_love_%=%) $(ho) out/x-$(@:test_love_%=%)/love $(ho)/.dist-cat.l $t
# test_envimage -- an unbaked love keeping its image at LOVE_IMAGE, as an android app does
test_envimage: host
	@sh test/gate/envimage.sh $(ho)/love.raw $(ho)/envimage
# test_love_a64 -- the cross-built a64 artifact on a64 (else qemu-user): corpus, bake, corpus.
# on an a64 box test_host is this lane
ifeq ($(xa),a64)
test_love_a64: host $(xd)/love $(ho)/.dist-cat.l $(uuvc)
	@$(gsh) test/gate/a64love.sh $(ho) $m $(xd)/love $(ho)/.dist-cat.l $t
else
test_love_a64:
	@echo "test_love_a64: this box is $(a); test_host is the native lane here"
endif
# the ELF32/EM_ARM writer and 32-bit model: cross-object BL, soft divide, `la`, a gcc struct,
# a pointer table in a named section; ld32.l reads it back.
#   t32sp the SP-only FPU: f64 softens, qemu's mps2-an386 faults on any that slip
# holo's xtensa backend, its law laid as one linux program on qemu-xtensa
test_xtensa: host
	@$(gsh) test/gate/xtensa.sh "$m" $(ho)
# holo's mips backend: its law as one big-endian linux program on qemu-mips, its table against llvm
test_mips: host
	@$(gsh) test/gate/mips.sh "$m" $(ho)
# holo's avr: its table against llvm, its interpreter by the manual's flags and qemu's uno
test_avr: host
	@$(gsh) test/gate/avr.sh "$m" $(ho)
# ..by name, not in test_extra: test/avr's rt.c and isr.c written into an atmega328p's flash through its
# optiboot, on a host with avr328p-uart, and read off its uart
test_avr328p_board: host
	@echo TEST test/avr "(on an atmega328p)"
	@$(gsh) test/gate/avr328pboard.sh $(ho)/love $(ho)
# ..by hand, not in test_extra: test_ccmips's hosted programs on a mips-exec box, a router, held to qemu-mips
test_mips_router: test_ccmips
	@$(gsh) test/gate/mipsrouter.sh $(ho)/love $(ho)
# lane j links the leaves and longjmp out of the isa's own archives
test_t16 test_t32 test_t32sp: test_%: host out/rt/%/top.a out/rt/%/proc.a
	@$(gsh) test/gate/thumb.sh $* $(ho)
# a port's make, told the lane's host prerequisite already built out/love
pmake = $(MAKE) lv_ready=1
# a board object is laid again under a newer compiler: a dry make over a fresh stand-in for
# out/love names it. $1 the port's folder, $2 its goal, $3 the object's stem
lvdep = : > out/.lvdep-$3 && $(pmake) -n -C $1 lv=$(CURDIR)/out/.lvdep-$3 $2 | grep -q "MOON.*/$3\.o" || { echo "FAIL $3.o is not laid again under a newer compiler"; exit 1; }
# love on the metal by mooncc and our linker; exit 42 = laws held, 98 = a trap.
#   virt the bare rv64 hart; mps2 the M7, -t t32; mps2_t1 the same at -t t16
#   mps2_wake a differently offset arena wakes the baked heap
#   nucleo446_smoke the QSMOKE twin on qemu's M4, the only lane running crt0 and the fault
#             vectors. qemu only: a bkpt with no debugger locks up silicon
test_virt test_mps2 test_mps2_t1 test_mps2_wake test_nucleo446_smoke: test_%: host
	@$(gsh) test/gate/boot.sh $* "$(pmake)"
# test_playdate -- mooncc -t t32sp and ldbare32, nothing foreign; the SDK gives headers and pdc
test_playdate: host
	@$(gsh) test/gate/playdate.sh "$(pmake)" $m
# test_teensy41 -- the inle kernel: kmain over the board's drivers and the t32 love's objects (-t t32 -os linux), the lib image baked under qemu-arm, tlink.l, mkimg.l, ocopy.l, the boot image verified;
# beside it the flash's loader and the same kernel linked for the psram, each layout verified
test_teensy41: host
	@echo TEST out/teensy41/love.hex
	@if ! command -v qemu-arm >/dev/null 2>&1; then \
	   sh test/gate/skip.sh gate-skip "test_teensy41: no qemu-arm to bake the kernel's image, skipped"; exit $$?; fi; \
	  $(pmake) -C src/inle/teensy41 kernel loader ram || { echo "FAIL teensy41 kernel build (the boot-image verifies are inside)"; exit 1; }; \
	  $(call lvdep,src/inle/teensy41,kernel,kmain); \
	  echo "test_teensy41: the inle kernel (all-mooncc thumb-2), its image baked under qemu-arm, OUR linker -- nothing foreign"
# test_nucleo446 -- mooncc, nlink.l, ocopy.l; arm-none-eabi-gcc only for its libgcc.a
test_nucleo446: host
	@echo TEST out/nucleo446/firm.hex
	@if ! command -v arm-none-eabi-gcc >/dev/null 2>&1; then \
	   sh test/gate/skip.sh gate-skip "test_nucleo446: no arm-none-eabi toolchain, skipped"; exit $$?; fi; \
	  $(pmake) -C test/boards/nucleo446 || { echo "FAIL nucleo446 build (the boot-image verify is inside)"; exit 1; }; \
	  echo "test_nucleo446: firmware (all-mooncc t32sp), OUR linker and flatten, no linker script, boot image verified"
# test_nrf52840 -- the xiao nrf52840: mooncc, xlink.l, ocopy.l, uf2.l; the flash's loader and the sram battery
test_nrf52840: host
	@echo TEST out/nrf52840/loader.uf2 out/nrf52840/firm-ram.pkt
	@$(pmake) -C test/boards/nrf52840 || { echo "FAIL nrf52840 build (the image verifies are inside)"; exit 1; }
	@echo "test_nrf52840: the loader and the sram battery (all-mooncc t32sp, its usb cdc ours), OUR linker, flatten and uf2, both verified"
test_nrf52840_board: test_nrf52840
	@echo TEST out/nrf52840/firm-ram.bin "(on silicon, from sram)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ nrf52840-loader out/nrf52840/firm-ram.bin
# test_microbit -- the micro:bit v2: mooncc, xlink.l, ocopy.l; arm-none-eabi-gcc only for its libgcc.a
test_microbit: host
	@echo TEST out/microbit/firm.hex
	@if ! command -v arm-none-eabi-gcc >/dev/null 2>&1; then \
	   sh test/gate/skip.sh gate-skip "test_microbit: no arm-none-eabi toolchain, skipped"; exit $$?; fi; \
	  $(pmake) -C test/boards/microbit || { echo "FAIL microbit build (the boot-image verify is inside)"; exit 1; }; \
	  echo "test_microbit: firmware (all-mooncc t32sp), OUR linker and flatten, boot image verified"
# test_rp2040 -- the Pico, no .S: boot2 by mkboot2.l, verified; builds only, test_mps2_t1 runs its isa.
# the swd probe (probe.c, usb.c) beside it, packed as a uf2, its cmsis-dap run here on a modelled port
test_rp2040: host
	@echo TEST out/rp2040/love.bin
	@$(pmake) -C test/boards/rp2040 || { echo "FAIL rp2040 build (the boot-image verify is inside)"; exit 1; }
	@$(call lvdep,test/boards/rp2040,bin,main)
	@$(mooncc) test/boards/rp2040/dapsim.c -o out/rp2040/dapsim && out/rp2040/dapsim
	@echo "test_rp2040: firmware and swd probe (all-mooncc t16, boot2 laid by holo, no .S), OUR linker, flatten, runtime and uf2 -- no foreign file, flash R|X, boot surface verified"
# the boards' batteries on silicon, run from sram on a host with the board's cap: the flash untouched
test_rp2040_board: test_rp2040
	@echo TEST out/rp2040/love-ram.bin "(on silicon, from sram)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ rp2040-swd out/rp2040/love-ram.bin
# test_trinkey -- the neokey trinkey m0 (samd21), all-mooncc t16, two sram stages, their layout verified
test_trinkey: host
	@echo TEST out/trinkey/firm-ram.bin
	@$(pmake) -C test/boards/trinkey || { echo "FAIL trinkey build (the layout verify is inside)"; exit 1; }
	@echo "test_trinkey: firmware (all-mooncc t16, its usb cdc ours), OUR linker and flatten, two sram stages laid around the bootloader's, verified"
test_trinkey_board: test_trinkey
	@echo TEST out/trinkey/firm-ram.bin "(on silicon, from sram)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ trinkey-samba out/trinkey/firm-ram.bin
# test_rp2350 -- the pico 2 (arm), all-mooncc t32sp: its battery and the swd probe, image defs verified
test_rp2350: host
	@echo TEST out/rp2350/firm.uf2
	@$(pmake) -C test/boards/rp2350 || { echo "FAIL rp2350 build (the boot-image verify is inside)"; exit 1; }
	@echo "test_rp2350: battery and swd probe (all-mooncc t32sp, the image definition laid by holo, no sdk), OUR linker, flatten and uf2 -- boot surface verified"
test_rp2350_board: test_rp2350
	@echo TEST out/rp2350/firm-ram.uf2 "(on silicon, from sram)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ rp2350-uf2 out/rp2350/firm-ram.uf2
# test_esp32 -- the esp32 classic's and the s3's battery: mooncc -t xtensa compiles and links each,
# code at iram and data at dram, nothing foreign
test_esp32: host
	@echo TEST out/esp32/firm.elf out/esp32/firm-s3.elf
	@$(pmake) -C test/boards/esp32 || { echo "FAIL esp32 build (the image verify is inside)"; exit 1; }
	@echo "test_esp32: the esp32's and the s3's firmware (all-mooncc xtensa call0, soft float), linked by mooncc at iram and dram, images verified"
test_esp32_board: test_esp32
	@echo TEST test/holo/xtrun.l out/esp32/firm.elf "(on the esp32, from ram)"
	@MAKE="$(MAKE)" $(gsh) test/gate/esp32board.sh $(ho)/love out/esp32/firm.elf $(ho)
test_esp32s3_board: test_esp32
	@echo TEST test/holo/xtrun.l out/esp32/firm-s3.elf "(on the esp32-s3, from ram)"
	@$(gsh) test/gate/esp32s3board.sh $(ho)/love out/esp32/firm-s3.elf $(ho)
# test_esp32c6 -- the esp32-c6's battery: mooncc -t rv32 compiles and links it at hp sram, nothing foreign
test_esp32c6: host
	@echo TEST out/esp32c6/firm.elf
	@$(pmake) -C test/boards/esp32c6 || { echo "FAIL esp32c6 build (the image verify is inside)"; exit 1; }
	@echo "test_esp32c6: firmware (all-mooncc rv32imac, soft float), linked by mooncc at hp sram, image verified"
test_esp32c6_board: test_esp32c6
	@echo TEST out/esp32c6/firm.elf "(on the esp32-c6, from ram)"
	@$(gsh) test/gate/esp32c6board.sh $(ho)/love out/esp32c6/firm.elf $(ho)
# test_ch32v203 -- the qt py ch32v203's blink: mooncc -t rv32 compiles and links it at flash 0
test_ch32v203: host
	@echo TEST out/ch32v203/firm.bin
	@$(pmake) -C test/boards/ch32v203 || { echo "FAIL ch32v203 build (the image verify is inside)"; exit 1; }
	@echo "test_ch32v203: the blink (all-mooncc rv32imac), linked by mooncc at flash 0, image verified"
# ..by hand, not in test_extra: each run wants a person holding BOOT over a reset
test_ch32v203_board: test_ch32v203
	@echo TEST out/ch32v203/firm.bin "(into the ch32v203's flash, by its usb isp)"
	@$(gsh) test/gate/ch32v203board.sh $(ho)/love out/ch32v203/firm.bin $(ho)
test_nucleo446_board: test_nucleo446
	@echo TEST out/nucleo446/firm-ram.bin "(on silicon, from sram)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ nucleo446-swd out/nucleo446/firm-ram.bin
test_microbit_board: test_microbit
	@echo TEST out/microbit/firm-ram.bin "(on silicon, from sram)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ microbit-swd out/microbit/firm-ram.bin
# test_teensy41_board -- that kernel on a teensy 4.1, flashed over its usb on a host with teensy41-usb
# ..by name, not in test_extra: it writes the flash, over the loader the psram lane wants
test_teensy41_board: test_teensy41
	@echo TEST out/teensy41/love.bin "(on silicon)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ teensy41-usb out/teensy41/love.bin
# test_teensy41_ram_board -- the psram kernel on the same board, through the loader its flash holds on
# a host with teensy41-loader: nothing written
test_teensy41_ram_board: test_teensy41
	@echo TEST out/teensy41/love-ram.pkt "(on silicon)"
	@$(gsh) test/gate/mcuboard.sh $(ho) $@ teensy41-loader out/teensy41/love-ram.bin
# test_boards -- the ports still compile; prerequisites, so a wide make runs them at once
test_boards: test_mps2_build test_virt_build test_rp2040 test_rp2350 test_nucleo446 test_nrf52840 test_microbit test_esp32 test_esp32c6 test_ch32v203 test_teensy41 test_playdate test_trinkey
	@echo "test_boards: thirteen ports build and link -- mooncc and our linker, no emulator"
test_mps2_build test_virt_build: test_%_build: host
	@echo TEST out/$*/love.elf '(build)'
	@$(pmake) -C src/inle/$* || { echo "FAIL $* build"; exit 1; }
# test_links -- every link topology, nothing run, plus test/gate/lay.l's law over what a loader maps
.PHONY: test_links
test_links: host $(ho)/front $(ho)/frontseat $(love0)
	@$(MAKE) -s $(ko)/love-x64.elf
	@$(MAKE) -s a=a64 $(ko)/love-a64.elf
	@$(MAKE) -s a=rv64 $(ko)/love-rv64.elf
	@$(MAKE) -s a=wasm $(ko)/love.wasm
	@$(MAKE) -s test_boards
	@$m test/gate/lay.l $(ho)/love $(ho)/front $(ho)/frontseat || { echo "FAIL lay"; exit 1; }
	@echo "test_links: hosted, bootstrap, front and its seat-horn twin, the wasm machine, three kernels, six boards"

# userland packages by mooncc + moonlibc + holo linker, held to their own suites; opt-in by
# the SRC var. the sqlite cross lanes read moon-sqlite's x64 answers
moon_arch_a64 = a64
moon_arch_rv64 = rv64
# $1 package, $2 its source-tree var, $3 what the two cross lanes wait on
define moon_pkg
moon-$1: host
moon-$1-a64 moon-$1-rv64: $3
moon-$1 moon-$1-a64 moon-$1-rv64:
	@$2="$$($2)" ./src/tools/moon-$1.sh $$(moon_arch_$$(patsubst moon-$1-%,%,$$@))
endef
$(eval $(call moon_pkg,tar,TARSRC,host))
$(eval $(call moon_pkg,m4,M4SRC,host))
$(eval $(call moon_pkg,lua,LUASRC,host))
$(eval $(call moon_pkg,sqlite,SQLSRC,moon-sqlite))
$(eval $(call moon_pkg,gzip,GZIPSRC,host))
$(eval $(call moon_pkg,bzip2,BZIP2SRC,host))
# perl's miniperl, held to its own minitest suite; x64 only
moon-perl: host
	@PERLSRC="$(PERLSRC)" ./src/tools/moon-perl.sh
# flex and bison on m4, built with CC=mooncc, held byte-identical to the host's flex and bison
moon-flex moon-bison: host
	@./src/tools/$@.sh
# test_bakerep -- a bake is a function of the tree; seconds, so it rides test_slow
test_bakerep: host $(prof_raw)
	@echo TEST test/gate/bakerep.sh
	@$(gsh) test/gate/bakerep.sh $(ho) $(prof_raw)
# test_distboot -- the carried source rebuilt two ways, every cc poisoned in one; then `love seed`
# with no compiler (not test_seed's default seed)
test_distboot: dist
	@echo TEST test/gate/distboot.sh
	@sh test/gate/distboot.sh $(ho)/love
# test_hearts -- the arm64 defconfig Image by mooncc, booted to init under qemu; heavy, opt-in
gate_love += test_hearts
# test_hearts_boot -- hearts under qemu virt: love's boot menu starts linux, helm as pid 1. heavy
hb_love = $(if $(filter a64,$a),$(ho)/love,out/x-a64/love)
test_hearts_boot: host $(hb_love) $(ho)/.dist-cat.l
	@$(MAKE) -s a=a64 $(ko)/love-a64.elf
	@echo TEST test/gate/hearts-boot.sh
	@DL=$(dl) $(gsh) test/gate/hearts-boot.sh $(ho)/love $(hb_love) $(ho)/.dist-cat.l $(ko)/love-a64.elf
# test_hearts_x64 -- the x86_64 defconfig bzImage by mooncc, started by OVMF as its own EFI program and
# booted to init under q35; heavy, opt-in
test_hearts_x64: host
	@echo TEST test/gate/hearts-x64.sh
	@DL=$(dl) $(gsh) test/gate/hearts-x64.sh $(ho)/love
# test_hearts_objtool -- x86's objtool by mooncc on elfutils' libelf, its vmlinux.o pass the host's; opt-in
test_hearts_objtool: host
	@echo TEST test/gate/hearts-objtool.sh
	@$(gsh) test/gate/hearts-objtool.sh $(ho)/love
# test_sqfs -- src/apps/sqfs.l against mksquashfs over four trees, byte for byte; skips without
gate_love += test_sqfs
# test_ext4 -- src/apps/ext4.l against mke2fs, byte for byte, five sizes; skips without
gate_love += test_ext4
# test_gz -- tar.l + gz.l against the system tools; skips without
test_gz: host
	@echo TEST test/gate/targz.sh
	@$(gsh) test/gate/targz.sh $(ho)/love
# test_standalone -- zstd.c, bz2.c, xz.c outside love (_STANDALONE), built by mooncc, their streams and love's both ways
gate_love += test_standalone
# test_root -- the privileged verbs refuse as a user, then run in a user namespace (skipped
# with namespaces off)
gate_hol += test_root
# test_fat32 -- `love fat` + `love mkfs.vfat` against mtools both ways; skips without
gate_hol += test_fat32
# test_cpio -- src/apps/cpio.l against GNU cpio, both ways over newc
gate_love += test_cpio
# test_tfm -- src/apps/tfm.l against tftopl and TeX, damaged copies too; skips without TeX Live
gate_love += test_tfm
# test_caja -- caja against TeX: DVI byte for byte, -ini logs line for line; skips without TeX Live
gate_love += test_caja
# pic, grap and chem against their references, byte for byte; test/TOOL/open counted, skips without one
test_gpic test_grap test_chem: test_%: host
	@echo TEST test/gate/pictool.sh $*
	@$(gsh) test/gate/pictool.sh $* $(ho)/love
# holo's encoder goldens, objdump-checked (every backend catted in: the host bakes only its own),
# the kernel link's laws, and the ELF byte order (beorder.sh)
test_holo: host
	@echo TEST test/holo/golden.l
	@cat src/holo/holo.l src/holo/x64.l src/holo/a64.l src/holo/t32.l \
	    src/holo/rv64.l src/holo/t16.l src/holo/i386.l src/holo/text.l src/holo/dialect.l src/holo/gas.l src/holo/elf.l \
	    src/holo/reach.l src/holo/wasm.l src/holo/wasmfn.l test/holo/golden.l | $(gsh) test/gate/run.sh holo "$m" ", 0 failed"
	@cat test/00-init.l test/law/lds.l | $(gsh) test/gate/run.sh lds "$m" "test/law/lds:"
	@cat test/00-init.l src/holo/reach.l test/law/reach.l | $(gsh) test/gate/run.sh reach "$m" "test/law/reach:"
	@cat test/00-init.l test/law/ld.l | $(gsh) test/gate/run.sh ld "$m" "test/law/ld:"
	@cat test/00-init.l test/law/ldgc.l | $(gsh) test/gate/run.sh ldgc "$m" "test/law/ldgc:"
	@$(gsh) test/gate/beorder.sh $m $(ho)
# the x86-64 assembler (dialect.l's lay over x64.l's table): goldens from /usr/bin/as; asrefuse, dialect, decode, objdump, the x86-64,
# riscv and aarch64 tables both ways (x64codec, rvcodec, a64codec) and gas reading each of the
# last two against llvm-mc (rvgas, a64gas) alongside
test_as: host
	@echo TEST test/holo/as.l
	@cat src/holo/holo.l src/holo/x64.l src/holo/dialect.l src/holo/decode.l test/holo/as.l \
	  | $(gsh) test/gate/run.sh as "$m" ", 0 failed"
	@$(gsh) test/gate/asrefuse.sh "$m"
	@$(gsh) test/gate/dialect.sh "$m" $(ho)
	@$(gsh) test/gate/decode.sh "$m" $(ho)
	@$(gsh) test/gate/x64codec.sh "$m" $(ho)
	@$(gsh) test/gate/objdump.sh "$m" $(ho)
	@$(gsh) test/gate/codec.sh "$m" $(ho) rv64
	@$(gsh) test/gate/codec.sh "$m" $(ho) a64
	@$(gsh) test/gate/rvgas.sh "$m" $(ho)
	@$(gsh) test/gate/a64gas.sh "$m" $(ho)
# test_elf32 -- holo's ELF32 writer judged by Linux under qemu-arm: thumb write+exit returns 42
gate_ho += test_elf32
# test_objcopy -- src/holo/copy.l byte-compared with objcopy, both formats; skips without
gate_ho += test_objcopy
# test_dwarf -- mooncc -g through the link, by llvm-dwarfdump --verify and gdb; a leg skips without its oracle
gate_ho += test_dwarf
# test_dwarfcode -- -g leaves the code of love's C alone
gate_ho += test_dwarfcode
# nc over real TCP on 127.0.0.1, both directions; `make nettest PORT=N`
PORT ?= 7390
nettest: host
	@echo TEST $m "(127.0.0.1:$(PORT))"
	@sh $R/test/net/loopback.sh $m $(PORT)
# the tool gates (src/tools/Makefile)
test_tools: host
	@$(MAKE) -C src/tools
# test_gcheck: LvGcCheck traps a re-driven minor that copies again. GCDBG, not EXTRA_CFLAGS; shared
# prerequisites named here so two sub-makes never race to write them
test_gcheck: host $(love0) $(ho)/mooncc0.image
	@$(MAKE) --no-print-directory hsuf=/gck GCDBG=-DLvGcCheck test_host
	@$(MAKE) --no-print-directory hsuf=/gck GCDBG=-DLvGcCheck test_hostegg
	@# the parked ring's refill bit: a missed set traps under the check, a hang without it
	@timeout 20 out/gck/love test/host/parked.l | grep -q "parked: ok"
	@cat test/00-init.l test/host/nifpark.l | timeout 20 out/gck/love | grep -q "nifpark: ok"
	@N=40 timeout 60 out/gck/love bench/held.l | grep -q "held 40"
# test_gcstress: LvGcStress collects every time and poisons the nursery, the corpus in GCS_SHARDS
# shards; _bake bakes
# under stress too, _full runs it whole plus the stress love0 (hours)
GCS_SHARDS ?= 4
test_gcstress: host $(love0) $(ho)/mooncc0.image $(uuvc)
	@MAKE='$(MAKE)' sh test/gate/gcshard.sh . $(GCS_SHARDS)
test_gcstress_bake: host $(love0) $(ho)/mooncc0.image $(uuvc)
	@GCS_BAKE=1 MAKE='$(MAKE)' sh test/gate/gcshard.sh . $(GCS_SHARDS)
test_gcstress_full: host $(love0) out/gcs0/love0 out/lib/corpus.list $(ho)/mooncc0.image
	@$(MAKE) --no-print-directory hsuf=/gcs GCDBG=-DLvGcStress test_host
	@$(MAKE) --no-print-directory hsuf=/gcs GCDBG=-DLvGcStress test_hostegg
	@sh test/gate/l0stress.sh .
# --- the machine-checked half: test/proof/rocq/ + test/proof/lean/ ---
# each gate skips, saying so, when its checker is missing
coqc_at     := $(shell command -v coqc 2>/dev/null)
ocamlopt_at := $(shell command -v ocamlopt 2>/dev/null)
lean_at     := $(shell command -v lean 2>/dev/null)
COQC     ?= $(coqc_at)
OCAMLOPT ?= $(ocamlopt_at)
LEAN     ?= $(lean_at)
# the scratch coqc strews beside a .v, and what an extracted ocaml ref leaves
vclean = rm -f $(foreach n,$1,test/proof/rocq/$n.vo test/proof/rocq/$n.vok test/proof/rocq/$n.vos test/proof/rocq/$n.glob test/proof/rocq/.$n.aux)

ifeq ($(COQC),)
test_uugen:
	@sh test/gate/skip.sh gate-skip "$@: skipped (needs rocq/coqc)"
else
# the built stdlib depends on a witness rewritten only when coqc --version changes
.PHONY: force_coqc
force_coqc: ;
rocq_ver = $(ho)/.coqc-version
$(rocq_ver): force_coqc
	@mkdir -p $(ho)
	@tf=$@.$$$$.tmp; $(COQC) --version > $$tf 2>&1; \
	 $(note)
# the stdlib the proofs import, built by this coqc from its own .v: a packaged stdlib's .vo
# refuse a coqc of another version. coqc carries it
rocq_std = $(ho)/rocq
rocq_srcs = $(addprefix test/proof/rocq/,extract.v big.v) src/tools/uu2coq.l
$(rocq_std)/.built: $(rocq_ver) test/gate/rocqstd.sh $(rocq_srcs)
	@sh test/gate/rocqstd.sh "$(COQC)" $(rocq_std) $(rocq_srcs)
coqc = $(COQC) -R $(abspath $(rocq_std))/Stdlib Stdlib
# src/tools/uu2coq.l: a proof term checked by uu's kernel, re-checked by coqc
test_uugen: host $(rocq_std)/.built $(uuexp)/.built
	@cp $(uuexp)/uugen.v test/proof/rocq/uugen.v
	@echo TEST test/proof/rocq/uugen.v "(coqc)"
	@$(coqc) -q test/proof/rocq/uugen.v
	@$(call vclean,uugen)
endif

# x86-64 encoders proved in uu to invert a decoder: reg-direct (test/uuenc.l), base+disp
# (test/uuencmem.l) and the immediate load (test/uuencli.l), laid by uu2l. on every case the
# kernel, the laid code and holo agree, and llvm-mc's decoder reads the laid bytes back
# each: its sweep's name, its count, and its llvm line's name; test/gate/encver.l runs all three
encver_uu = encver:1792:encllvm encmem:10240:encmemllvm encli:512:enclillvm
test_encver: host
	@echo TEST test/gate/encver.l "(the laid uu encoders: kernel, holo, llvm-mc)"
	@command -v llvm-mc >/dev/null 2>&1 && n= || n=1; \
	 cat test/00-init.l test/uu.l test/uuenc.l test/uuencmem.l test/uuencli.l test/gate/encver.l \
	   | ENCVER_NOLLVM=$$n $m > out/.encver.out 2>&1; r=$$?; \
	 for s in $(encver_uu); do k=$${s%%:*}; s=$${s#*:}; c=$${s%%:*}; v=$${s#*:}; \
	   { [ $$r -eq 0 ] && grep -q "$$k: $$c / $$c PASS" out/.encver.out \
	     && { [ -n "$$n" ] || grep -q "$$v: $$c / $$c PASS" out/.encver.out; }; } \
	     || { echo "FAIL the laid $$k encoder (exit $$r):"; grep -v '^\.*$$' out/.encver.out | tail -20; exit 1; }; \
	 done; \
	 grep -o "enc[a-z]*:.*" out/.encver.out; rm -f out/.encver.out out/.encllvm.txt out/.encmemllvm.txt out/.enclillvm.txt; \
	 if [ -n "$$n" ]; then . test/gate/skip.sh; gate_partly "  (encllvm, encmemllvm, enclillvm skipped: no llvm-mc)"; fi

ifeq ($(and $(COQC),$(OCAMLOPT)),)
test_extract test_big:
	@sh test/gate/skip.sh gate-skip "$@: skipped (needs coqc + ocamlopt)"
else
# extract.v's normalizer, extracted to OCaml and fuzzed against ev. run the oracle once into a file
test_extract: host $(rocq_std)/.built
	@echo TEST test/proof/rocq/extract.v "(coqc extraction -> ocaml ref vs ev)"
	@cd test/proof/rocq && $(coqc) -R . "" extract.v >/dev/null \
	  && rm -f normalizer.mli && $(OCAMLOPT) -w -a normalizer.ml oracle_drive.ml -o oracle_drive
	@test/proof/rocq/oracle_drive 2000 6 1 > out/.extract_oracle.l
	@$m out/.extract_oracle.l > out/.extract_oracle.out 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && grep -q "2000 / 2000 PASS" out/.extract_oracle.out; } \
	    || { echo "FAIL the extract oracle (exit $$r):"; cat out/.extract_oracle.out; exit 1; }
	@cat out/.extract_oracle.out
	@$(call vclean,extract)
	@rm -f test/proof/rocq/normalizer.ml test/proof/rocq/normalizer.mli test/proof/rocq/oracle_drive \
	  test/proof/rocq/*.cmi test/proof/rocq/*.cmx test/proof/rocq/*.o out/.extract_oracle.l out/.extract_oracle.out
# big.v: the decimal codec roundtrip and quot-rem/gcd, extracted Z against love's bignums
test_big: host $(rocq_std)/.built
	@echo TEST test/proof/rocq/big.v "(coqc codec proof + extracted Z ref vs the limb lane)"
	@cd test/proof/rocq && $(coqc) -q big.v >/dev/null \
	  && rm -f bigref.mli && $(OCAMLOPT) -w -a bigref.ml big_drive.ml -o big_drive
	@test/proof/rocq/big_drive 2000 1 > out/.big_oracle.l
	@$m out/.big_oracle.l > out/.big_oracle.out 2>&1; r=$$?; \
	  { [ $$r -eq 0 ] && grep -q "2000 / 2000 PASS" out/.big_oracle.out; } \
	    || { echo "FAIL the big oracle (exit $$r):"; cat out/.big_oracle.out; exit 1; }
	@cat out/.big_oracle.out
	@$(call vclean,big)
	@rm -f test/proof/rocq/bigref.ml test/proof/rocq/bigref.mli test/proof/rocq/big_drive \
	  test/proof/rocq/*.cmi test/proof/rocq/*.cmx test/proof/rocq/*.o out/.big_oracle.l out/.big_oracle.out
endif

# src/tools/uu2lean.l: the uu corpus re-checked by Lean 4, a second kernel
ifeq ($(LEAN),)
test_uulean:
	@sh test/gate/skip.sh gate-skip "test_uulean: skipped (needs lean)"
else
test_uulean: host $(uuexp)/.built
	@echo TEST $(uuexp)/lean "(lean: the chain a module at a time, then the leaves' shards side by side)"
	@sh test/gate/uulean.sh "$(LEAN)" $(uuexp)/lean
endif

# random IR via holo against objdump and llvm-mc, and the x86-64 encoder against itself
# (x64enc); a missing disassembler skips its lane. peaks ~120 MB, rvc ~310 MB and ~13 min; the disassemblers are not love and take no budget
test_holofuzz: host
	@echo TEST test/holo/fuzz/fuzz.l "(holo x64+a64+riscv encoder differential fuzz)"
	@FUZZ_N=8 FUZZ_SEED=20250717 LOVE_BUDGET_MB=400 timeout 300 $m test/holo/fuzz/fuzz.l \
	  || { $(fuzzlate); echo "FAIL holofuzz -- a holo encoding disagrees with its disassembler"; exit 1; }
	@if command -v llvm-mc >/dev/null 2>&1; then \
	   LOVE_BUDGET_MB=400 timeout 120 $m test/holo/fuzz/sysdiff.l \
	     || { $(fuzzlate); echo "FAIL sysdiff -- a holo SYSTEM encoding disagrees with llvm-mc"; exit 1; }; \
	 else . test/gate/skip.sh; gate_partly "  (sysdiff skipped: no llvm-mc)"; fi
	@LOVE_BUDGET_MB=400 timeout 2700 $m test/holo/fuzz/rvc.l \
	  || { $(fuzzlate); echo "FAIL rvc -- an RVC squeeze changes what the word means"; exit 1; }
	@echo TEST test/holo/fuzz/x64enc.l "(the x86-64 encoder's caches against its search, targets, emitter keys)"
	@for p in order targets cached1 cached2 keyed; do \
	   cat $(S)/holo/holo.l $(S)/holo/x64.l $(S)/holo/dialect.l $(S)/holo/decode.l test/holo/fuzz/x64enc.l \
	     | X64ENC_PART=$$p LOVE_BUDGET_MB=400 timeout 300 $m \
	     || { echo "FAIL x64enc $$p -- a cached lay disagrees with the search, a target, or the other order"; exit 1; }; \
	 done
# generated uu corpora: a design's code as uu terms for its *law.l. `make <stem>` refreshes,
# test_<stem> diffs
# $1 the stem, $2 its generator under src/tools/, $3 the source it reads
define uu_corpus
$1: host
	@echo 'LOVE	'test/$1.l "(src/tools/$2.l on $$m)"
	@$$m src/tools/$2.l > test/$1.l
test_$1: host
	@echo TEST test/$1.l "(regenerate + diff)"
	@$$m src/tools/$2.l > out/.$1.l.tmp
	@cmp -s out/.$1.l.tmp test/$1.l \
	  || { echo "FAIL: test/$1.l is stale ($3 moved?) -- run: make $1"; exit 1; }
	@rm -f out/.$1.l.tmp
endef
$(eval $(call uu_corpus,uuwm,uuwmgen,src/apps/lux/core.l))   # lux's zipper ops
$(eval $(call uu_corpus,uukind,kinds2uu,test/proto/kinds.l))   # the kinds-lattice join
$(eval $(call uu_corpus,uuhomgen,dest2uu,test/proto/dest.l))   # dest.l's code generators
$(eval $(call uu_corpus,uusplgen,spl2uu,test/proto/spl.l))   # spl.l's call-site compilers
$(eval $(call uu_corpus,uumx,mx2uu,src/tools/mx.l))   # the +/* dispatch matrices
$(eval $(call uu_corpus,uuvallaw,law2uu,test/law.l))   # test/law.l's rows, where they stand
# uu proofs too slow for the corpus, each file over the corpus's uu chain and the ones before
test_uuproof: host $(uuspec)
	@echo TEST test/proof/uu/hoist.l test/proof/uu/sound.l test/proof/uu/keep.l test/proof/uu/cells.l test/proof/uu/cellsok.l test/proof/uu/box.l test/proof/uu/gen.l test/proof/uu/patch.l test/proof/uu/pull.l test/proof/uu/lin.l test/proof/uu/gcsize.l test/proof/uu/ring.l test/proof/uu/spec.l test/proof/uu/zbin.l test/proof/uu/form.l test/proof/uu/pdlay.l test/proof/uu/fmsd.l test/proof/uu/fmres.l $(uuspec) "(the let law's soundness, the hoist keeps answers, what boxset leaves out needs no cell, prel.l lays the proved boxset, monadic factoring and pattern dag, test/patch.l's laws, the patch model's pull, lin's arithmetic, the pools stay bounded, nlin's ring, test/spec.l's headline laws, its closed asserts on binary integers, the shared form model and its run against ev, the pattern dag laid as forms answers the flat chain, the box laws of forms, ev's core as forms answers as the form)"
	@{ cat test/00-init.l test/uu.l test/uubox.l test/uumono.l test/uupat.l test/uuearly.l test/uusound.l test/proof/uu/hoist.l test/proof/uu/sound.l test/proof/uu/keep.l \
	  test/proof/uu/cells.l test/proof/uu/cellsok.l test/proof/uu/box.l src/tools/boxgen.l test/proof/uu/gen.l test/uulay.l test/uumx.l test/proof/uu/patch.l test/uuval.l test/uuvalband.l; \
	  for f in pull lin gcsize ring spec zbin form pdlay fmsd; do cat test/proof/uu/$$f.l; echo "(puts \"$$f: ok\") (putc 10)"; done; \
	  cat $(uuspec); echo '(puts "uuspecgen: ok") (putc 10)'; } \
	  | $(gsh) test/gate/run.sh uuproof "$m" "uuproof: ok|cells: ok|cellsok: ok|pull: ok|lin: ok|gcsize: ok|ring: ok|spec: ok|zbin: ok|form: ok|pdlay: ok|fmsd: ok|uuspecgen: ok"
	@{ cat test/00-init.l test/uu.l test/uubox.l test/uumono.l test/uupat.l test/uuval.l test/proof/uu/form.l test/proof/uu/fmres.l; \
	  echo '(puts "fmres: ok") (putc 10)'; } | $(gsh) test/gate/run.sh uuproof-egg "env LOVE_NO_IMAGE=1 LOVE_NO_MOP=1 $m" "fmres: ok"
# prel.l's generated sections laid again from test/uubox.l, test/uumono.l and test/uupat.l, then a rebuild; test_uuproof fails while one is stale
.PHONY: boxgen
boxgen: host
	@echo 'LOVE	'src/boot/prel.l "(src/tools/boxgen.l)"
	@(cat test/00-init.l test/uu.l test/uubox.l test/uumono.l test/uupat.l src/tools/boxgen.l; echo '(boxgen-write "src/boot/prel.l")') \
	  | $m > out/.boxgen.out 2>&1 || { cat out/.boxgen.out; exit 1; }
# test_wake: bake then wake a copy; a fresh image checks uu in ~1s, a storming one >90s, so the
# timeout is the assertion
test_wake: $(ho)/love
	@echo TEST wake "(the woken-image lane)"
	@cp $(ho)/love $(ho)/love.wake && $(ho)/love.wake bake
	@# a refused image boots the egg, as fast and crewless: the crew is the tell
	@if ! $(ho)/love.wake -q -e "(quit (nil? (cite 'cook)))"; \
	  then echo "test_wake: the baked image was REFUSED -- this is an egg boot"; \
	       rm -f $(ho)/love.wake; exit 1; fi
	@cat test/00-init.l test/uu.l > $(ho)/wake-corpus.l
	@if timeout 60 $(ho)/love.wake $(ho)/wake-corpus.l > /dev/null 2>&1; \
	  then echo "test_wake: green (the woken image checks uu at speed)"; rm -f $(ho)/love.wake $(ho)/wake-corpus.l; \
	  else echo "test_wake: FAILED -- the woken image storms"; rm -f $(ho)/love.wake $(ho)/wake-corpus.l; exit 1; fi
	@$(ho)/love bake -l test/gate/wakekeys.l $(ho)/wakekeys.image > /dev/null
	@if $(ho)/love wake $(ho)/wakekeys.image -q -e "(quit (wakekeys 0 ? 0 1))"; \
	  then echo "test_wake: green (serial keys found after the wake)"; rm -f $(ho)/wakekeys.image; \
	  else echo "test_wake: FAILED -- a serial key is lost across the bake"; rm -f $(ho)/wakekeys.image; exit 1; fi

# --- the metal gates; kernel build rules stay in the root Makefile ---

ifeq ($a,x64)

test_disk: host $(S)/tools/ktest.l
	@$(MAKE) -s $(k_elf)
	@rm -f $(k_elf).disk
	@echo TEST $(k_elf) "(the WAKE lane: two boots, one disk, the reset-persistence gate)"
	@$m $(S)/tools/ktest.l $(k_elf) - $a
	@$m $(S)/tools/ktest.l $(k_elf) - $a "disk: fat kept across the reset"
	@echo "test_disk: the machine remembered"

# wget against a live https peer: opt-in, it needs the internet (test/host/wgetnet.l)
test_wgetnet: host
	@echo TEST test/host/wgetnet.l "(wget over TLS 1.3 to a live peer)"
	@cat test/00-init.l test/host/wgetnet.l | $(gsh) test/gate/run.sh wgetnet "$m" "wgetnet: ok"

test_kverb: host
	@echo TEST test/gate/listhdr.sh "(the kernel's file lists follow the file list, not the Makefile)"
	@sh test/gate/listhdr.sh "$(MAKE)"
	@$(MAKE) -s $(k_elf)
	@echo TEST love seed kernel "(the transpose; byte-identical to make's)"
	@rm -rf $(ko)/.kverb
	@cd $(ko) && $(abspath $m) seed kernel .kverb > /dev/null
	@cmp $(ko)/.kverb/love-$a.elf $(k_elf)
	@rm -rf $(ko)/.kverb

test_kboot: host $(S)/tools/kboot.l
	@$(MAKE) -s $(k_elf)
	@echo TEST $(k_elf) "(the kore cat off cmdline, a process; -e in the kernel; 6 boots, ceiling 420s each)"
	@$m $(S)/tools/kboot.l $(k_elf) "ls /love/src/apps/kore" "kore.l"
	@$m $(S)/tools/kboot.l $(k_elf) "wc /love/src/apps/json.l" "/love/src/apps/json.l" $$(wc -c < $(S)/apps/json.l)
	@$m $(S)/tools/kboot.l $(k_elf) "sh -c \"cd /love/src/apps/kore; pwd\"" "/love/src/apps/kore"
	@$m $(S)/tools/kboot.l $(k_elf) "sh -c \"ls /love/src/apps/kore | wc -l\"" $$(ls $(S)/apps/kore | wc -l)
	@$m $(S)/tools/kboot.l $(k_elf) "sh -c 'echo pid \$$\$$'" "pid 2"
	@$m $(S)/tools/kboot.l $(k_elf) "-e \"(6 * 7)\"" "42"

# the vmx laws boot on a bee host with cap vt-x (kvm, -cpu host); test_extra only
test_kernel_vmx: host $(S)/tools/ktest.l
	@if ! $m bee --on vt-x --probe; then \
	   sh test/gate/skip.sh gate-skip "test_kernel_vmx: skipped (no host with vt-x answers, a VT-x box to boot on)"; exit $$?; fi; \
	 $(MAKE) -s $(k_elf) && \
	 echo TEST $(k_elf) "(the vmx lane: kvm and -cpu host on a vt-x host)" && \
	 KTEST_CAP=vt-x KTEST_CORPUS="-l test/kernel/vmx-lane.l" \
	   $m $(S)/tools/ktest.l $(k_elf) - $a "vmx: guest ran, cpuid exited"

# a mooncc-built C program at /proc/initrd run in ring 3, then love itself as processes
test_kernel_uproc: host $(S)/tools/ktest.l
	@$(MAKE) -s $(k_elf)
	@mkdir -p $(ko)/uproc && $(ho)/love mooncc test/kernel/c/hello.c -o $(ko)/uproc/hello
	@echo TEST $(k_elf) "(C programs and love as x64 processes: ring 3, address spaces of their own)"
	@KTEST_CORPUS="-l test/kernel/uproc-lane.l" KTEST_INITRD=$(ko)/uproc/hello \
	   $m $(S)/tools/ktest.l $(k_elf) - $a "uproc: ok"

# image=none: no image woke or served, so the kernel stands on the egg and the tree, and its
# first love process bakes the image the next one wakes. a bare bake peaks near 450 MB, beside a
# book read from source
test_kernel_egg: host $(S)/tools/ktest.l
	@$(MAKE) -s $(k_elf)
	@echo TEST $(k_elf) "(the egg lane: no image, a book from the egg and the tree, then a bake)"
	@KTEST_CORPUS="image=none -l test/kernel/egg-lane.l" KTEST_CEIL=1800 KTEST_MEM=3072M \
	   $m $(S)/tools/ktest.l $(k_elf) - $a

# an empty boot line is a pier on the console: keys by qemu's monitor, lush, exit, reset
test_kpier: host test/gate/kpier.l
	@$(MAKE) -s $(k_elf)
	@echo TEST $(k_elf) "(the console a pier: an empty boot line, keys by sendkey)"
	@$m test/gate/kpier.l $(k_elf)
else
test_disk test_kboot test_kernel_vmx test_kernel_uproc test_kpier:
	@sh test/gate/skip.sh gate-skip "$@: skipped (host arch $a is not x64)"
endif

# the firmware is fetched into dl/ by the lane itself; a failed fetch skips
ifneq ($a,x64)
test_uefi:
	@sh test/gate/skip.sh gate-skip "test_uefi: skipped (host arch $a is not x64)"
else
test_uefi: host $(S)/tools/ktest.l
	@DL=$(dl) sh test/gate/dl.sh edk2-ovmf || exit 1; fw=$(dl)/edk2-ovmf/ovmf-code-x86_64.fd; \
	 if [ ! -f $$fw ]; then sh test/gate/skip.sh gate-skip "test_uefi: skipped (no dl/edk2-ovmf: could not fetch it)"; else \
	 $(MAKE) -s $(ko)/esp-x64/EFI/BOOT/BOOTX64.EFI $(ko)/esp-x64/love.elf $(ko)/esp-x64/love.cmd \
	 && echo TEST $(ko)/esp-x64 "(serial, headless, our own BOOTX64.EFI; ~64s, ceiling 420s)" \
	 && $m $(S)/tools/ktest.l $(ko)/esp-x64 $$fw x64; fi
endif

# the kernel as the firmware's guest, and the boot menu on it starting an image
ifneq ($a,x64)
test_uefi_stay:
	@sh test/gate/skip.sh gate-skip "test_uefi_stay: skipped (host arch $a is not x64)"
else
test_uefi_stay: host $(S)/tools/ktest.l
	@DL=$(dl) sh test/gate/dl.sh edk2-ovmf || exit 1; fw=$(dl)/edk2-ovmf/ovmf-code-x86_64.fd; \
	 if [ ! -f $$fw ]; then sh test/gate/skip.sh gate-skip "test_uefi_stay: skipped (no dl/edk2-ovmf: could not fetch it)"; else \
	 $(MAKE) -s $(k_stay) \
	 && echo TEST $(k_stayd) "(serial, headless, the firmware's guest and the boot menu)" \
	 && $m $(S)/tools/ktest.l $(k_stayd) $$fw x64 "efihello: one two"; fi
endif

qemu_a64_at := $(shell command -v qemu-system-aarch64 2>/dev/null)
QEMU_A64 ?= $(qemu_a64_at)
ifeq ($(QEMU_A64),)
test_uefi_a64:
	@sh test/gate/skip.sh gate-skip "test_uefi_a64: skipped (qemu-system-aarch64 needed)"
else
test_uefi_a64: host $(S)/tools/ktest.l
	@DL=$(dl) sh test/gate/dl.sh edk2-ovmf || exit 1; fw=$(dl)/edk2-ovmf/ovmf-code-aarch64.fd; \
	 if [ ! -f $$fw ]; then sh test/gate/skip.sh gate-skip "test_uefi_a64: skipped (no dl/edk2-ovmf: could not fetch it)"; else \
	 $(MAKE) -s a=a64 $(ko)/esp-a64/EFI/BOOT/BOOTAA64.EFI $(ko)/esp-a64/love.elf $(ko)/esp-a64/love.cmd \
	 && echo TEST $(ko)/esp-a64 "(serial, headless, our own BOOTAA64.EFI; kvm on a kvm-a64 host, else TCG, ceiling 900s)" \
	 && $m $(S)/tools/ktest.l $(ko)/esp-a64 $$fw a64; fi
endif

ifeq ($(QEMU_A64),)
test_uefi_stay_a64:
	@sh test/gate/skip.sh gate-skip "test_uefi_stay_a64: skipped (qemu-system-aarch64 needed)"
else
test_uefi_stay_a64: host $(S)/tools/ktest.l
	@DL=$(dl) sh test/gate/dl.sh edk2-ovmf || exit 1; fw=$(dl)/edk2-ovmf/ovmf-code-aarch64.fd; \
	 if [ ! -f $$fw ]; then sh test/gate/skip.sh gate-skip "test_uefi_stay_a64: skipped (no dl/edk2-ovmf: could not fetch it)"; else \
	 $(MAKE) -s a=a64 $(addprefix $(ko)/esp-stay-a64/,EFI/BOOT/BOOTAA64.EFI love.elf love.cmd boot.l efihello.efi) \
	 && echo TEST $(ko)/esp-stay-a64 "(serial, headless, the firmware's guest and the boot menu; TCG, ceiling 900s)" \
	 && $m $(S)/tools/ktest.l $(ko)/esp-stay-a64 $$fw a64 "efihello: one two"; fi
endif

# rv64's tcg corpus nears its ceiling beside anything, so it boots alone first; then the rest
# at once, an arch's lanes in turn (they share its disk). the tree first: selfpack writes it
inle_rv64 = test_kernel_rv64 test_kernel_uproc_rv64
inle_x64 = test_disk test_uefi test_uefi_stay test_kboot test_kernel_uproc test_kernel_egg test_kpier test_kverb
inle_wasm = test_kernel_wasm
inle_a64 = test_kernel_a64 test_kernel_uproc_a64 test_uefi_a64 test_uefi_stay_a64
test_inle: host
	@echo TEST test/gate/knifs.l "(the kernel's own words: none bound in the hosted book)"
	@$m test/gate/knifs.l src/inle/kwords.c
	@$(MAKE) -s $(src_tree) out/rootfs.tar
	@rm -rf out/inle && mkdir -p out/inle
	@$(MAKE) -s inle-rv64
	@$(MAKE) -s $(if $(findstring jobserver,$(MAKEFLAGS)),,-j4) inle-x64 inle-wasm inle-a64
	@echo "test_inle: boot, disk, command line, firmware -- the three arches and the wasm seat"
inle-%:
	@for l in $(inle_$*); do $(MAKE) -s $$l || { echo "FAIL $$l"; exit 1; }; done > out/inle/$*.log 2>&1; \
	 r=$$?; cat out/inle/$*.log; exit $$r

ifeq ($(QEMU_A64),)
test_kernel_a64 test_kernel_uproc_a64:
	@sh test/gate/skip.sh gate-skip "$@: skipped (need qemu-system-aarch64)"
else
test_kernel_a64: host $(S)/tools/ktest.l
	@$(MAKE) -s a=a64 $(ko)/love-a64.elf
	@echo TEST $(ko)/love-a64.elf "(the WARM lane: serial, headless, -kernel; kvm on a kvm-a64 host, else TCG, ceiling 900s)"
	@$m $(S)/tools/ktest.l $(ko)/love-a64.elf - a64

# test_kernel_uproc's laws on a64: its own mooncc-built C program, EL0, address spaces of their own
test_kernel_uproc_a64: host $(S)/tools/ktest.l
	@$(MAKE) -s a=a64 $(ko)/love-a64.elf
	@mkdir -p $(ko)/uproc-a64 && $(ho)/love mooncc -rt out/rt -t a64 test/kernel/c/hello.c -o $(ko)/uproc-a64/hello
	@echo TEST $(ko)/love-a64.elf "(C programs and love as a64 processes: EL0, address spaces of their own)"
	@KTEST_CEIL=1800 KTEST_CORPUS="-l test/kernel/uproc-lane.l" KTEST_INITRD=$(ko)/uproc-a64/hello \
	   $m $(S)/tools/ktest.l $(ko)/love-a64.elf - a64 "uproc: ok"
endif
ifeq ($(QEMU_A64),)
test_kernel_rpi3:
	@sh test/gate/skip.sh gate-skip "test_kernel_rpi3: skipped (need qemu-system-aarch64)"
else
test_kernel_rpi3: host $(S)/tools/ktest.l
	@$(MAKE) -s a=a64 kb=pi $(ko)/love-a64pi.img
	@echo TEST $(ko)/love-a64pi.img "(the pi under qemu raspi3ap: the mini uart, headless, TCG, ceiling 3600s; three boots, laws, uu, kernel)"
	@KTEST_CORPUS="-l test/kernel/all.l laws" $m $(S)/tools/ktest.l $(ko)/love-a64pi.img - a64pi
	@KTEST_CORPUS="-l test/kernel/all.l uu" $m $(S)/tools/ktest.l $(ko)/love-a64pi.img - a64pi
	@KTEST_CORPUS="-l test/kernel/all.l kernel" $m $(S)/tools/ktest.l $(ko)/love-a64pi.img - a64pi
endif

qemu_rv64_at := $(shell command -v qemu-system-riscv64 2>/dev/null)
QEMU_RV64 ?= $(qemu_rv64_at)
ifeq ($(QEMU_RV64),)
test_kernel_rv64 test_kernel_uproc_rv64:
	@sh test/gate/skip.sh gate-skip "$@: skipped (need qemu-system-riscv64)"
else
test_kernel_rv64: host $(S)/tools/ktest.l
	@$(MAKE) -s a=rv64 $(ko)/love-rv64.elf
	@echo TEST $(ko)/love-rv64.elf "(the WARM lane: serial, headless, TCG, -kernel; ceiling 3600s)"
	@$m $(S)/tools/ktest.l $(ko)/love-rv64.elf - rv64

# test_kernel_uproc's laws on rv64: its own mooncc-built C program, U-mode, address spaces of their own.
# its love processes wake from the kernel's own image (/proc/image): ~90 s of tcg quiet
test_kernel_uproc_rv64: host $(S)/tools/ktest.l
	@$(MAKE) -s a=rv64 $(ko)/love-rv64.elf
	@mkdir -p $(ko)/uproc-rv64 && $(ho)/love mooncc -rt out/rt -t rv64 test/kernel/c/hello.c -o $(ko)/uproc-rv64/hello
	@echo TEST $(ko)/love-rv64.elf "(C programs and love as rv64 processes: U-mode, address spaces of their own)"
	@KTEST_CORPUS="-l test/kernel/uproc-lane.l" KTEST_INITRD=$(ko)/uproc-rv64/hello KTEST_CEIL=900 \
	   $m $(S)/tools/ktest.l $(ko)/love-rv64.elf - rv64 "uproc: ok"
endif

node_at := $(shell command -v node 2>/dev/null)
wasmopt_at := $(shell command -v wasm-opt 2>/dev/null)
NODE ?= $(node_at)
WASMOPT ?= $(wasmopt_at)
wasmopt_flags = --enable-memory64 --enable-bulk-memory --enable-nontrapping-float-to-int
holo_wasm = out/.holo.wasm out/.holo2.wasm out/.holo3.wasm
ifeq ($(NODE),)
test_kernel_wasm test_seedwasm test_nestwasm test_holowasm:
	@sh test/gate/skip.sh gate-skip "$@: skipped (needs node)"
else
# test_kernel_wasm -- the kernel corpus on out/love.wasm's woken image, the (reset) read as the exit.
# INLE_RAM is fixed at boot, and the default 256 is short
test_kernel_wasm: host
	@$(MAKE) -s wasm
	@echo TEST out/love.wasm "(node: the kernel corpus on the woken image, serial, headless; /mnt/host a fresh directory)"
	@rm -rf $(ko)/wasm/host && mkdir -p $(ko)/wasm/host
	@INLE_RAM=768 $(NODE) $(S)/inle/wasm/inle.mjs --host $(R)/$(ko)/wasm/host --image $(ko)/wasm/love.image $(R)/$(ko)/love.wasm -l test/kernel/all.l \
	   < /dev/null > $(ko)/wasm/kernel.log 2>&1; \
	 grep -q "image awake" $(ko)/wasm/kernel.log \
	   && grep -qx "the seat keeps this" $(ko)/wasm/host/kept.txt \
	   && grep -q "tests pass" $(ko)/wasm/kernel.log && ! grep -q "failed:" $(ko)/wasm/kernel.log \
	   && ! grep -q "^0 tests pass" $(ko)/wasm/kernel.log \
	   || { tail -20 $(ko)/wasm/kernel.log; echo "FAIL test_kernel_wasm"; exit 1; }
	@grep "tests pass" $(ko)/wasm/kernel.log
	@echo TEST test/kernel/glass.l "(the console's grid, and its text across a re-made one)"
	@$(gsh) $(R)/test/gate/glass.sh $(NODE) $(R)/out/love.wasm out/wasm/love.image out/wasm/glass.log $m
	@echo TEST test/gate/glass.mjs "(the page's half of the grid, asked without a page)"
	@$(NODE) $(R)/test/gate/glass.mjs || { echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST test/gate/wall.mjs "(what a link and a guest may ask of the page, asked without a page)"
	@$(NODE) $(R)/test/gate/wall.mjs || { echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST test/gate/worklet.mjs "(the page's speaker, asked without a page)"
	@$(NODE) $(R)/test/gate/worklet.mjs || { echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST test/gate/echo.mjs "(a keystroke reaches the glass, not just the guest)"
	@$(NODE) $(R)/test/gate/echo.mjs $(R)/out/love.wasm out/wasm/love.image out/wasm/echo \
	   || { echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST test/gate/point.mjs "(the page's pointer and clipboard: select, copy, paste, the wheel)"
	@$(NODE) $(R)/test/gate/point.mjs $(R)/out/love.wasm out/wasm/love.image out/wasm/point.log \
	   || { echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST test/gate/grab.mjs "(a window's grab: the page's lock, motions, a warp)"
	@$(NODE) $(R)/test/gate/grab.mjs $(R)/out/love.wasm out/wasm/love.image out/wasm/grab.log \
	   || { echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST test/kernel/winrun.l "(a window on the paper: its pixels shown, keys by place, the pointer, the text)"
	@rm -f out/wasm/winrun.ppm
	@printf 'hi\033[A!' | INLE_RAM=256 $(NODE) $(S)/inle/wasm/inle.mjs --fb 640x400 --dump out/wasm/winrun.ppm \
	   --after "winrun: paper" --press "KeyA ArrowUp KeyQ" --click 100,50 --for 120 \
	   --image out/wasm/love.image $(R)/out/love.wasm -l test/kernel/winrun.l > out/wasm/winrun.log 2>&1; \
	 grep -q "winrun: paper 640x400 shown 400" out/wasm/winrun.log \
	   && grep -q 'winrun: (text "hi!")' out/wasm/winrun.log \
	   && grep -q "winrun: (down 30)" out/wasm/winrun.log && grep -q "winrun: (up 30)" out/wasm/winrun.log \
	   && grep -q "winrun: (down 328)" out/wasm/winrun.log && grep -q "winrun: (up 16)" out/wasm/winrun.log \
	   && grep -q "winrun: (press 1 100 50)" out/wasm/winrun.log \
	   && grep -q "winrun: (release 1 100 50)" out/wasm/winrun.log \
	   && $(NODE) $(R)/test/gate/ppmcolor.mjs out/wasm/winrun.ppm 255,128,0 \
	   || { tail -12 out/wasm/winrun.log; echo "FAIL test_kernel_wasm (the window)"; exit 1; }
	@echo TEST test/kernel/winproc.l "(the same window from a process)"
	@rm -f out/wasm/winproc.ppm
	@printf 'hi\033[A!' | INLE_RAM=256 $(NODE) $(S)/inle/wasm/inle.mjs --fb 640x400 --dump out/wasm/winproc.ppm \
	   --after "winrun: paper" --press "KeyA ArrowUp KeyQ" --click 100,50 --for 120 \
	   --image out/wasm/love.image $(R)/out/love.wasm -l test/kernel/winproc.l > out/wasm/winproc.log 2>&1; \
	 grep -q "winrun: paper 640x400 shown 400" out/wasm/winproc.log \
	   && grep -q 'winrun: (text "hi!")' out/wasm/winproc.log \
	   && grep -q "winrun: (down 328)" out/wasm/winproc.log && grep -q "winrun: (up 16)" out/wasm/winproc.log \
	   && grep -q "winrun: (release 1 100 50)" out/wasm/winproc.log \
	   && grep -q "winproc: status 0" out/wasm/winproc.log \
	   && $(NODE) $(R)/test/gate/ppmcolor.mjs out/wasm/winproc.ppm 255,128,0 \
	   || { tail -12 out/wasm/winproc.log; echo "FAIL test_kernel_wasm (the window from a process)"; exit 1; }
	@echo TEST test/gate/idle.mjs "(the machine still sleeps once it has been typed at)"
	@$(NODE) $(R)/test/gate/idle.mjs $(R)/out/love.wasm out/wasm/love.image out/wasm/idle.log \
	   || { tail -5 out/wasm/idle.log; echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST test/kernel/horn.l "(the horn: a ramp through the port and out of the machine)"
	@INLE_RAM=256 $(NODE) $(S)/inle/wasm/inle.mjs --horn out/wasm/horn.raw --image out/wasm/love.image \
	   $(R)/out/love.wasm -l test/kernel/horn.l < /dev/null > out/wasm/horn.log 2>&1; \
	 grep -q "horn wrote 80000" out/wasm/horn.log \
	   || { tail -20 out/wasm/horn.log; echo "FAIL test_kernel_wasm (the horn refused the machine)"; exit 1; }
	@$m $(R)/test/gate/horn.l out/wasm/horn.raw || { echo "FAIL test_kernel_wasm"; exit 1; }
	@echo TEST "the fetch door (wget aboard, off --origin, the tree standing in for the page)"
	@INLE_RAM=256 $(NODE) $(S)/inle/wasm/inle.mjs --origin $(R) --image out/wasm/love.image $(R)/out/love.wasm \
	   -l test/kernel/ksh.l 'mkdir -p /s; wget -O /s/v /VERSION && cmp /s/v /love/VERSION && echo fetch: ok; wget -q -O /s/no /no-such-file; echo missing: $$?' \
	   < /dev/null > out/wasm/fetch.log 2>&1; \
	 grep -q "fetch: ok" out/wasm/fetch.log && grep -q "missing: 4" out/wasm/fetch.log \
	   || { tail -8 out/wasm/fetch.log; echo "FAIL test_kernel_wasm (the fetch door)"; exit 1; }
	@echo TEST test/kernel/horn.l "(--deaf: the machine outlives a speaker that stopped taking)"
	@timeout 120 $(NODE) $(S)/inle/wasm/inle.mjs --deaf --image out/wasm/love.image \
	   $(R)/out/love.wasm -l test/kernel/horn.l < /dev/null > out/wasm/deaf.log 2>&1; \
	 grep -q "horn wrote 80000" out/wasm/deaf.log \
	   || { tail -5 out/wasm/deaf.log; echo "FAIL test_kernel_wasm (a dead speaker stopped the machine)"; exit 1; }
	@echo "  deaf: ok -- the ring fills, nobody empties it, and the walk goes on"
	@echo TEST test/kernel/lift.l "(the lift: a path written to /proc/lift, and the file lands outside)"
	@rm -f out/wasm/lifted.txt; INLE_RAM=256 $(NODE) $(S)/inle/wasm/inle.mjs --lifts out/wasm \
	   --image out/wasm/love.image $(R)/out/love.wasm -l test/kernel/lift.l < /dev/null > out/wasm/lift.log 2>&1; \
	 grep -q "lift asked" out/wasm/lift.log && grep -q "carried out of the machine, whole" out/wasm/lifted.txt \
	   || { tail -5 out/wasm/lift.log; echo "FAIL test_kernel_wasm (the lift did not land)"; exit 1; }
	@echo "  lift: ok -- the file came out under its own name"
	@echo TEST test/gate/seatwall.sh "(what the seat refuses a guest: host files past --origin, lifts nobody asked for)"
	@$(gsh) $(R)/test/gate/seatwall.sh $(NODE) $(R)/out/love.wasm out/wasm/love.image out/wasm/seatwall \
	   || { echo "FAIL test_kernel_wasm (the seat's wall)"; exit 1; }
	@echo TEST test/kernel/pkcheck.l "(harp's pack: the two arms answer the same bytes HERE)"
	@$(NODE) $(S)/inle/wasm/inle.mjs --image out/wasm/love.image $(R)/out/love.wasm \
	   -l test/kernel/pkcheck.l < /dev/null > out/wasm/pack.log 2>&1; \
	 grep -q "gain 20000     1" out/wasm/pack.log && grep -q "gain 900000    1" out/wasm/pack.log \
	   && grep -q "gain 100       1" out/wasm/pack.log \
	   || { cat out/wasm/pack.log; echo "FAIL test_kernel_wasm (pack differs on this seat)"; exit 1; }
	@echo "  pack: ok -- pinv and the byte loop agree where the float-to-int is not the host's"
	@echo TEST test/kernel/proc.l "(a process: love in memory of its own, its calls through the kernel)"
	@INLE_RAM=512 $(NODE) $(S)/inle/wasm/inle.mjs --image out/wasm/love.image $(R)/out/love.wasm \
	   -l test/kernel/proc.l < /dev/null > out/wasm/proc.log 2>&1; \
	 grep -qx "proc: ok" out/wasm/proc.log || { tail -5 out/wasm/proc.log; echo "FAIL test_kernel_wasm (proc)"; exit 1; }
	@echo "  proc: ok -- its own cwd and environment, its stdio, and its status back"
	@echo TEST test/kernel/spawn.l "(a process starts processes: spawn, wait, kill, the shell's pipelines)"
	@INLE_RAM=768 $(NODE) $(S)/inle/wasm/inle.mjs --image out/wasm/love.image $(R)/out/love.wasm \
	   -l test/kernel/spawn.l < /dev/null > out/wasm/spawn.log 2>&1; \
	 grep -qx "spawn: ok" out/wasm/spawn.log || { tail -5 out/wasm/spawn.log; echo "FAIL test_kernel_wasm (spawn)"; exit 1; }
	@echo "  spawn: ok -- a pipeline of love processes, the shell's own stages, kill and wait"
	@echo TEST test/kernel/cprog.l "(a C program is a process: mooncc's wasm, by path and on PATH, in a pipeline)"
	@rm -rf out/wasm/cprog && mkdir -p out/wasm/cprog
	@for c in hello cat; do $(ho)/love mooncc -t wasm test/kernel/c/$$c.c -o out/wasm/cprog/$$c.wasm || exit 1; done
	@INLE_RAM=768 $(NODE) $(S)/inle/wasm/inle.mjs --host $(R)/out/wasm/cprog --image out/wasm/love.image $(R)/out/love.wasm \
	   -l test/kernel/cprog.l < /dev/null > out/wasm/cprog.log 2>&1; \
	 grep -qx "cprog: ok" out/wasm/cprog.log || { tail -5 out/wasm/cprog.log; echo "FAIL test_kernel_wasm (cprog)"; exit 1; }
	@echo "  cprog: ok -- a C hello and a C cat, as the process shell and the kernel's run them"

# test_seedwasm -- `love seed x64` on wasm, nothing under it. the collector gets an eighth of
# INLE_RAM; selfpack needs 768. ~6 minutes, opt-in
test_seedwasm: host
	@$(MAKE) -s wasm
	@echo TEST "love seed x64 (the wasm seat, nothing under it)"
	@rm -f out/wasm/love-x64
	@INLE_RAM=1024 $(NODE) $(S)/inle/wasm/inle.mjs --lifts out/wasm \
	   --image out/wasm/love.image $(R)/out/love.wasm seed x64 /s \
	   < /dev/null > out/wasm/seed.log 2>&1; \
	 grep -q "a raw egg for x64" out/wasm/seed.log \
	   && grep -q "carried out of the machine" out/wasm/seed.log && test -s out/wasm/love-x64 \
	   || { tail -20 out/wasm/seed.log; echo "FAIL test_seedwasm"; exit 1; }
	@chmod +x out/wasm/love-x64
	@$(if $(filter x64,$(hosta)),sh test/gate/seedegg.sh out/wasm/love-x64,echo "  the egg is x64 and this box is $(hosta): laid, not run")

# test_nestwasm -- the wasm module rebuilt aboard the wasm kernel (LOVE=love on cook's line: a
# task shares no environment). ~15 minutes, opt-in
test_nestwasm:
	@$(MAKE) -s wasm
	@echo TEST test/kernel/nest.l "(the wasm module rebuilt aboard the wasm seat)"
	@INLE_RAM=1024 $(NODE) $(S)/inle/wasm/inle.mjs --for 2400 \
	   --image out/wasm/love.image $(R)/out/love.wasm -l test/kernel/nest.l \
	   < /dev/null > out/wasm/nest.log 2>&1; \
	 grep -q "nest: cook wasm answered 0, the module stands" out/wasm/nest.log \
	   || { tail -20 out/wasm/nest.log; echo "FAIL test_nestwasm"; exit 1; }
	@echo "  nestwasm: ok -- laid, built and linked aboard"

# holo's wasm writer: three modules, wasm-opt if present, run by node, and the fuzz vs its model
test_holowasm: host
	@echo TEST test/holo/wasm.l
	@cat src/holo/holo.l src/holo/reach.l src/holo/wasm.l src/holo/wasmfn.l test/holo/wasm.l | $m
	@$(if $(WASMOPT),for w in $(holo_wasm); do $(WASMOPT) $(wasmopt_flags) $$w -o /dev/null 2>/dev/null || exit 1; done && echo "  wasm-opt: all valid",echo "  wasm-opt: absent, node alone validates")
	@$(NODE) test/holo/wasm.mjs out/.holo.wasm out/.holo2.wasm
	@$(NODE) test/holo/loader.mjs out/.holo3.wasm
	@echo TEST test/gate/wasmdrop.sh "(the wasm link's drop)"
	@$(gsh) test/gate/wasmdrop.sh $(ho) $m $(NODE)
	@echo TEST test/gate/wasmsw.sh "(a dense switch is a br_table)"
	@$(gsh) test/gate/wasmsw.sh $(ho) $m $(NODE)
	@echo TEST test/gate/nofp.sh "(printf's float door)"
	@$(gsh) test/gate/nofp.sh $(ho) $m $(NODE)
	@echo TEST test/gate/mem32.sh "(a 32-bit memory under -mmemory32)"
	@$(gsh) test/gate/mem32.sh $(ho) $m $(NODE)
	@echo TEST test/holo/fuzz/wasm.l "(the wasm lane's second opinion: v8 against the model)"
	@cat src/holo/holo.l src/holo/reach.l src/holo/wasm.l src/holo/wasmfn.l test/holo/fuzz/wasm.l | $m
	@$(NODE) test/holo/fuzz/wasm.mjs out/.wasmfuzz.wasm out/.wasmfuzz.json
endif

# test_webgl -- test/host/gpu.l aboard inle in headless chromium and firefox (test/gate/webgl.mjs):
# lore's glhelp built by the machine's own mooncc, its gl the page's webgl 2 in software
chromium_at := $(shell command -v chromium 2>/dev/null || command -v chromium-browser 2>/dev/null || command -v google-chrome 2>/dev/null)
CHROMIUM ?= $(chromium_at)
FIREFOX ?= $(shell command -v firefox 2>/dev/null)
test_webgl: host
ifneq ($(and $(NODE),$(CHROMIUM)),)
	@$(MAKE) -s wasm
	@echo TEST test/gate/webgl.l "(chromium: lore's gpu on webgl 2, aboard the page's machine)"
	@$(NODE) test/gate/webgl.mjs . $(ko)/love.wasm $(ko)/wasm/love.image $(CURDIR)/$(ko)/wasm/chromium $(CHROMIUM) 1200 \
	   > $(ko)/wasm/webgl.log 2>&1 || { tail -30 $(ko)/wasm/webgl.log; echo "FAIL test_webgl"; exit 1; }
	@grep -a "gpu: drawn" $(ko)/wasm/webgl.log
	@grep -a "served web/wasm/glhelp.wasm" $(ko)/wasm/webgl.log
	@echo TEST test/gate/webgl.l "(chromium on the box's gpu: glass in one draw, where the gpu has two colours)"
	@WEBGL_ANGLE=vulkan $(NODE) test/gate/webgl.mjs . $(ko)/love.wasm $(ko)/wasm/love.image $(CURDIR)/$(ko)/wasm/chromium $(CHROMIUM) 1200 \
	   > $(ko)/wasm/webgl-gpu.log 2>&1 || { tail -30 $(ko)/wasm/webgl-gpu.log; echo "FAIL test_webgl (gpu)"; exit 1; }
	@h=`grep -a "^gpu: how" $(ko)/wasm/webgl-gpu.log`; echo "$$h"; case "$$h" in \
	   *"two passes"*) case "$$h" in *SwiftShader*|*llvmpipe*) echo "test_webgl: no gpu here, its leg drew in software";; \
	                            *) echo "FAIL test_webgl: a gpu, its glass in two passes"; exit 1;; esac;; \
	   *"gpu: how none"*) echo "test_webgl: no gpu here";; esac
	@echo TEST test/gate/webgl.l "(firefox: the same, on a display of its own where it has none)"
	@if [ -z "$(FIREFOX)" ] || { [ -z "$$DISPLAY" ] && ! command -v Xvfb >/dev/null; }; then \
	   . test/gate/skip.sh; gate_partly "  (firefox skipped: needs firefox, and a display or Xvfb)"; \
	 else $(NODE) test/gate/webgl.mjs . $(ko)/love.wasm $(ko)/wasm/love.image $(CURDIR)/$(ko)/wasm/firefox $(FIREFOX) 1200 \
	   > $(ko)/wasm/webgl-ff.log 2>&1 || { tail -30 $(ko)/wasm/webgl-ff.log; echo "FAIL test_webgl (firefox)"; exit 1; }; \
	   grep -a "^gpu: how" $(ko)/wasm/webgl-ff.log; grep -a "served web/wasm/glhelp.wasm" $(ko)/wasm/webgl-ff.log; fi
else
	@sh test/gate/skip.sh gate-skip "$@: skipped (needs node and chromium)"
endif

# --- the two binary-shape gates, both skipping when their tool is absent ---

OBJDUMP_ANY := $(shell command -v objdump 2>/dev/null || command -v llvm-objdump 2>/dev/null)
ifeq ($(OBJDUMP_ANY),)
vmret: host
	@sh test/gate/skip.sh gate-skip "vmret: skipped (needs objdump or llvm-objdump)"
else
vmret: host
	@$m src/tools/vmret.l $m
endif

# the .c files from the tree's own listing (selfpack -l); an empty one is a refusal, never a pass
waits: host
	@fs=$$($m src/tools/selfpack.l -l | grep '\.c$$'); [ -n "$$fs" ] || { echo "FAIL waits: no .c files listed"; exit 1; }; \
	 $m src/tools/waits.l $$fs

# a gate script run whole by name: test_X runs test/gate/X.sh
$(gate_love): test_%: host
	@echo TEST test/gate/$*.sh
	@$(gsh) test/gate/$*.sh $(ho)/love
$(gate_m): test_%: host
	@echo TEST test/gate/$*.sh
	@$(gsh) test/gate/$*.sh $m
$(gate_hol): test_%: host
	@echo TEST test/gate/$*.sh
	@$(gsh) test/gate/$*.sh $(ho) $(ho)/love
$(gate_cc): test_%: host
	@echo TEST test/gate/$*.sh
	@$(gsh) test/gate/$*.sh gcc clang
$(gate_hm): test_%: host
	@$(gsh) test/gate/$*.sh $(ho) $m
$(gate_ho): test_%: host
	@$(gsh) test/gate/$*.sh $(ho)
