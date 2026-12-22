; src/apps/lanemap.l -- the lanes a change owes, as data: which paths owe which lanes, how each
; lane runs beside the others, and AGENTS.md's table laid from them.
;
;   lanes-rules     [[label globs lanes tail] ..]: a change touching a glob owes the lanes. label is
;                   the table's words for the paths ("" lays the globs), tail follows the lanes there
;   lanes-heavy     the lanes that wait for a heavy ticket (locks.l)
;   lanes-cost      lane -> its wall seconds on a shared box, measured; it only orders lanes
;   lanes-chains    the lanes that share scratch or sub-build one tree, each chain run in its order
;   lanes-alone     the lanes that rebuild love0 under another cc or run their own fleet: alone
;   lanes-early     the lanes that start before the others and run beside them, one at a time:
;                   the long ones whose scratch is their own and which only read out/
;   lanes-byname    the lanes no path owes: each writes a board's flash or wants a person by it,
;                   so it runs when a gate's list names it and never by a plan
;   lanes-place     lane -> where it may run: "source" or "exact" (one that reads love's own bytes),
;                   either on a lanes host of this box's isa running this box's build, then the
;                   isas it is held to, if any; unnamed is local, here only. a lane is named once
;                   it has answered there as here
;   (lanes-doc _)   AGENTS.md's table, its lines (love bee --lanes-doc)
;   (lanes-map _)   lanes.sh's chains, alone and early sets, places and costs: `chain A,B,..`,
;                   `alone A B ..`, `early A ..`, `place LANE CLASS` and `cost LANE SECS` lines
;                   (love bee --lanes-map)
;   (lanes-covers mk) test/test.mk's text -> lane -> the lanes it runs: its prerequisites and the
;                   targets of its recipe's $(MAKE) lines, read as written; and a path in the tree
;                   a recipe names (src/, test/, bench/, doc/, web/) -> the lanes whose recipe it is
;   (lanes-plan paths baked covers)  the lanes a change owes, in run order: [[lane heavy? cost
;                   why] ..]. light before heavy, cheap first, a lane another runs dropped, test
;                   always and test_slow last. why is the paths that owed it: a rule's, or a
;                   recipe's that names the path
;   (lanes-held paths baked covers)  the by-name lanes that change would owe, left out of its
;                   plan: [[lane why] ..] by name
;   (lanes-lines plan)  the plan as `lane light|heavy cost why` lines (love bee --lanes)
;
; a glob's `*` crosses `/`; "baked" is the crew roster ($(ho)/.dist.list), and "corpus" a file
; directly in test/ ending .l, not globs; `love:G` is the glob src/G over love's own tree, src/
; less apps/, tools/ and inle/. every
; change owes `make test` besides, and test_slow runs last on the tree that lands
(module (lanemap lanes-rules lanes-heavy lanes-cost lanes-chains lanes-alone lanes-early lanes-byname lanes-place lanes-doc lanes-map
                 lanes-covers lanes-plan lanes-held lanes-lines)

(: moon-lanes ["test_moon" "test_clay" "test_cca64" "test_cci386" "test_cci386m16" "test_cct32a" "test_ccrv64" "test_ccrv32" "test_ccxtensa" "test_ccmips" "test_ccavr"
               "test_ccwasm" "test_cct16" "test_cct32" "test_ccport" "test_fixpoint" "test_moonfuzz" "test_libc"]
   lanes-rules
    [["" ["src/apps/kore/*"] ["test_kore" "test_hostnif"] ""]
     ["" ["test/kore/*"] ["test_kore"] ", whose recipe names its scripts by a loop's variable"]
     ["" ["src/apps/lush.l" "src/apps/cook.l" "src/apps/bee.l" "src/apps/lanemap.l" "src/apps/hosts.l"] ["test_hostnif"] ""]
     ["" ["test/host/*" "test/gate/lanes.sh"] ["test_hostnif"]
      "; a path a lane's recipe in `test/test.mk` names owes that lane, a source as well as a test (`test/gate/gcshard.sh` -> `test_gcstress` `test_gcstress_bake`, `src/apps/vi/core.l` -> `test_vi`)"]
     ["" ["test/gate/lanes.sh"] ["test_lanesremote"] ""]
     ["" ["src/image.c" "Makefile" "common.mk" "src/tools/hotbake.sh"] ["test_ccwarn" "test_hdiff" "test_inle"] ""]
     ["" ["src/image.c"] ["test_boards"] ", whose links bake their own images through it"]
     ["`src/prof.c`, `test/gate/prof.sh`, and the `love-prof` arms in `src/boot/ev.l`" ["src/prof.c" "test/gate/prof.sh"] ["test_prof"] ""]
     ["" ["test/boards/*" "src/inle/port.mk"] ["test_boards"] ""]
     ["" ["src/apps/caja/*" "test/caja/*" "test/gate/caja.sh"] ["test_caja"] ""]
     ["" ["src/apps/tfm.l" "test/gate/tfm.sh" "test/gate/tfm.l"] ["test_tfm" "test_caja"] ", which caja borrows for its fonts"]
     ["" ["src/apps/moon/lib/moonlibc/math/tf.c" "test/gate/softfp128.*"] ["test_softfp128"] ""]
     ["" ["src/apps/pic/*" "test/gate/fzgen.l"] ["test_gpic" "test_grap" "test_chem"] ""]
     ["" ["src/apps/lore/glhelp.c" "src/apps/lore/gpu.l" "test/host/gpu.l" "src/inle/wasm/gl.mjs" "src/inle/wasm/proc.mjs" "test/gate/webgl.*"] ["test_webgl"]
      ", lore's gpu in headless chromium's webgl 2 aboard inle"]
     ["the rest of the core, a `.c` of love's own tree (`src/` less `apps/`, `tools/` and `inle/`), inle's API `src/inle/{fd,lvfs,screen,posix,load}.c`, and `src/boot/*.l`"
      ["love:*.c" "src/inle/fd.c" "src/inle/lvfs.c" "src/inle/screen.c" "src/inle/posix.c" "src/inle/load.c" "src/boot/*.l"] ["test_core"] ""]
     ["the C core, a `.c` or `.h` of love's own tree, inle's API `src/inle/{fd,lvfs,screen,posix,load}.c` `src/inle/{fdrow,lvfs}.h`, `src/apps/moon/lib/moonlibc/*`"
      ["love:*.c" "love:*.h" "src/inle/fd.c" "src/inle/lvfs.c" "src/inle/screen.c" "src/inle/posix.c" "src/inle/load.c"
       "src/inle/fdrow.h" "src/inle/lvfs.h" "src/apps/moon/lib/moonlibc/*"] ["test_gcstress"]
      ", in the queue's union; a `Makefile` or `common.mk` change owes it only by judgment, when it changes how the C core compiles (name it in the row); a `.l`, doc, app or test diff never owes it"]
     ["what the bake runs, `src/{gc,image,ev,io,love,map,tablet}.c` and the glaze"
      ["src/gc.c" "src/image.c" "src/ev.c" "src/io.c" "src/love.c"
       "src/map.c" "src/tablet.c" "src/boot/glaze.l"] ["test_gcstress_bake"]
      ", which runs test_gcstress's shards as well: owing both runs it alone"]
     ["" ["src/boot/glaze.l"] ["test_inle"] ", whose kernels run the glaze too"]
     ["the corpus, a `.l` directly in `test/`" ["corpus"]
      ["test_raw" "test_raw_a64" "test_raw_rv64" "test_love_rv64" "test_love_t32" "test_love_a64" "test_inle" "test_kernel_rpi3"]
      ", whose recipes read it as common.mk's `$t`, the kernels' through `test/kernel/all.l`"]
     ["" ["test/kernel/*"] ["test_inle" "test_kernel_rpi3"] ""]
     ["a crewfiles member, or anything else baked" ["baked"] ["test_fixpoint" "test_bakerep"]
      ", and `make hotprof` to write `src/tools/hot.prof` and `src/tools/hot.calls` again, and `make rostermap` for `src/tools/roster.map` when a file's verbs, modules or borrows change (bakerep fails while either is stale)"]
     ["" ["src/boot/*.l" "src/holo/holo.l" "src/holo/x64.l" "src/holo/a64.l" "src/holo/rv64.l" "src/holo/t32.l"] ["test_fixpoint" "test_bakerep"] ""]
     ["" ["src/boot/glaze.l"] ["test_glaze"] ""]
     ["" ["src/boot/glaze.l" "src/boot/ev.l" "src/glaze2/*" "test/glaze2/*" "test/gate/glaze2.sh"] ["test_glaze2" "test_glaze2_bake"] ", glaze2's laws on four targets and the egg baked under LOVE_GLAZE=2"]
     ["" ["src/boot/*.l"] ["test_mps2_wake"] ", whose bare baker runs the boot files with no getenv"]
     ["" ["src/apps/moon/*"] moon-lanes ""]
     ["" ["src/holo/*"] ["test_holo" "test_as" "test_holofuzz"] ""]
     ["what lays the x64, a64 and rv64 kernels' code, `src/apps/moon/{lex,ctab,cpp,parse,cgram,floor,val,gen,lo,nm,ra,moon}.l` `c.lex` `c.y` `lib/*` `include/*`, `src/holo/{x64,a64,rv64,holo,gas,dialect,decode,text,obj,elf,link,lds,pe}.l`"
      ["src/apps/moon/lex.l" "src/apps/moon/ctab.l" "src/apps/moon/c.lex" "src/apps/moon/cpp.l" "src/apps/moon/parse.l" "src/apps/moon/cgram.l" "src/apps/moon/c.y"
       "src/apps/moon/floor.l" "src/apps/moon/val.l" "src/apps/moon/gen.l" "src/apps/moon/lo.l" "src/apps/moon/nm.l" "src/apps/moon/ra.l" "src/apps/moon/moon.l"
       "src/apps/moon/lib/*" "src/apps/moon/include/*"
       "src/holo/x64.l" "src/holo/a64.l" "src/holo/rv64.l" "src/holo/holo.l" "src/holo/gas.l" "src/holo/dialect.l"
       "src/holo/decode.l" "src/holo/text.l" "src/holo/obj.l" "src/holo/elf.l" "src/holo/link.l" "src/holo/lds.l" "src/holo/pe.l"]
      ["test_inle"] ""]
     ["moon's codegen, `src/apps/moon/{floor,val,gen,lo,nm,ra}.l`"
      ["src/apps/moon/floor.l" "src/apps/moon/val.l" "src/apps/moon/gen.l" "src/apps/moon/lo.l" "src/apps/moon/nm.l" "src/apps/moon/ra.l"]
      ["test_hostnif"] ", which runs love's own C as mooncc lays it"]
     ["what `-g` lays, `src/apps/moon/{gen,lo,nm,ra,moon}.l`, `src/holo/{obj,link}.l`, `test/gate/dwarf.sh`, `test/gate/dwarfcode.sh`, `test/law/ehwalk.l`"
      ["src/apps/moon/gen.l" "src/apps/moon/lo.l" "src/apps/moon/nm.l" "src/apps/moon/ra.l" "src/apps/moon/moon.l"
       "src/holo/obj.l" "src/holo/link.l" "test/gate/dwarf.sh" "test/gate/dwarfcode.sh" "test/law/ehwalk.l"] ["test_dwarf" "test_dwarfcode"] ""]
     ["what moon emits through, `src/holo/{x64,holo,gas,dialect,text,obj,elf,link,lds}.l`"
      ["src/holo/x64.l" "src/holo/holo.l" "src/holo/gas.l" "src/holo/dialect.l"
       "src/holo/text.l" "src/holo/obj.l" "src/holo/elf.l" "src/holo/link.l" "src/holo/lds.l"] moon-lanes ""]
     ["calls between compilers on x64, i386, a64, rv64, t32, t16, rv32, mips and xtensa, `src/apps/moon/*`, `src/holo/{x64,holo,gas,dialect,text,obj,elf,link,lds}.l`, `test/cc/abi/*`, `test/gate/abi.sh`"
      ["src/apps/moon/*" "src/holo/x64.l" "src/holo/holo.l" "src/holo/gas.l" "src/holo/dialect.l" "src/holo/text.l"
       "src/holo/obj.l" "src/holo/elf.l" "src/holo/link.l" "src/holo/lds.l" "test/cc/abi/*" "test/gate/abi.sh"] ["test_abi" "test_abi_i386" "test_abi_a64" "test_abi_rv64" "test_abi_t32" "test_abi_t16" "test_abi_t32sp" "test_abi_rv32" "test_abi_mips" "test_abi_xtensa"] ""]
     ["" ["src/holo/a64.l"] ["test_moon" "test_cca64" "test_abi_a64"] ""]
     ["" ["test/gate/a64run.sh"] ["test_abi_a64"] ""]
     ["" ["src/holo/rv64.l"] ["test_moon" "test_ccrv64" "test_ccrv32" "test_abi_rv64" "test_abi_rv32"] ""]
     ["" ["src/holo/i386.l"] ["test_moon" "test_cci386" "test_cci386m16" "test_abi_i386"] ""]
     ["" ["src/holo/t16.l"] ["test_moon" "test_cct16" "test_abi_t16"] ""]
     ["" ["src/holo/t32.l"] ["test_moon" "test_cct32" "test_cct32a" "test_abi_t32" "test_abi_t16" "test_abi_t32sp"] ""]
     ["" ["src/holo/wasm.l" "src/holo/wasmfn.l"] ["test_moon" "test_ccwasm"] ""]
     ["" ["src/holo/xtensa.l" "test/holo/xtrun.l" "test/holo/xtlink.l" "test/holo/xtdata.c"] ["test_xtensa" "test_ccxtensa"] ""]
     ["" ["src/holo/avr.l" "src/holo/decode.l" "test/holo/avrrun.l" "test/holo/avrlaw.l" "test/holo/avrcodec.l" "test/holo/avrqemu.l" "test/holo/avrobj.l" "test/gate/avr.sh" "src/apps/moon/lib/avr/*" "test/avr/*"] ["test_avr" "test_ccavr"] ""]
     ["" ["test/gate/avruno.sh"] ["test_ccavr"] ""]
     ["" ["src/holo/mips.l" "src/holo/decode.l" "test/holo/mipsrun.l" "test/holo/mipscodec.l" "test/holo/mipslink.l" "test/holo/mipsrel.c" "test/holo/mipsrela.s" "test/holo/mipsrelg.s" "test/holo/mipsrelb.c" "test/holo/mipsrelm.c" "test/holo/mipstp.c" "test/gate/mips.sh"] ["test_mips" "test_ccmips" "test_abi_mips"] ""]
     ["" ["src/apps/sb/*"] ["test_sb"] ""]
     ["" ["src/apps/roster.l"] ["test_roster"] ""]
     ["" ["src/apps/uu.l" "test/proof/uu/*" "src/boot/prel.l" "src/tools/spec2uu.l" "test/spec.l"] ["test_uuproof"] ""]
     ["" ["src/apps/hearts/*" "test/gate/hearts-objtool.sh"] ["test_hearts" "test_hearts_boot" "test_hearts_objtool" "test_hearts_x64"] ""]
     ["" ["src/inle/a64/*" "src/inle/mkboot.l" "src/tools/kflat.l"] ["test_kernel_rpi3"] ""]
     ["" ["src/inle/x64/vmx.c" "test/kernel/vmx.l"] ["test_kernel_vmx"] ", which boots on a `vt-x` host"]
     ["the kernel's own code, `src/inle/k*` `src/inle/{sys,blk,hda,efi}.c` `src/inle/{uproc,upage}.h` `src/inle/tasks.l`, `src/inle/{x64,a64,rv64,wasm}/*`"
      ["src/inle/k*" "src/inle/sys.c" "src/inle/blk.c" "src/inle/hda.c" "src/inle/efi.c" "src/inle/uproc.h" "src/inle/upage.h" "src/inle/tasks.l"
       "src/inle/x64/*" "src/inle/a64/*" "src/inle/rv64/*" "src/inle/wasm/*"] ["test_inle" "test_kernel_rpi3"] ""]
     ["a process's calls into inle, `src/inle/{sys.c,uproc.h,upage.h,kface.h}`, `src/inle/{x64,a64,rv64}/proc.c`, `test/kernel/c/*` and the uproc roster"
      ["src/inle/sys.c" "src/inle/uproc.h" "src/inle/upage.h" "src/inle/kface.h" "src/inle/x64/proc.c" "src/inle/a64/proc.c" "src/inle/rv64/proc.c"
       "test/kernel/c/*" "test/kernel/uproc-lane.l" "test/kernel/uproc.l" "test/kernel/proc.l" "test/kernel/spawn.l" "test/kernel/seat.l"]
      ["test_kernel_uproc" "test_kernel_uproc_a64" "test_kernel_uproc_rv64"] ""]
     ["" ["src/audio/horn.c" "src/inle/mps2/*" "src/inle/playdate/*" "src/inle/teensy41/*" "src/inle/virt/*" "src/inle/arm/*"] ["test_boards"]
      ", whose mps2 and playdate links carry horn.c's seat path"]]
   lanes-heavy ["test_slow" "test_extra" "test_inle" "test_kernel_%" "test_gcstress" "test_gcstress_bake" "test_gcstress_full" "test_boards"
                "test_hearts" "test_hearts_boot" "test_hearts_x64" "moon-flex" "moon-bison"]
   lanes-cost {"test" 195 "test_uuproof" 155 "test_core" 409 "test_hostnif" 380 "test_ccwarn" 165 "test_fixpoint" 266 "test_bakerep" 730 "test_glaze2_bake" 824 "test_libc" 190 "test_abi" 76 "test_abi_i386" 124 "test_abi_a64" 70 "test_abi_rv64" 70
               "test_hdiff" 1421 "test_vec" 1679 "test_xfixpoint" 2365}
   lanes-chains
    [["test_extract" "test_big" "test_encver"]
     ["test_inle" "test_kernel_vmx" "test_disk" "test_uefi" "test_kboot" "test_kpier" "test_kverb" "test_kernel_uproc"
      "test_kernel_a64" "test_kernel_rpi3" "test_uefi_a64" "test_uefi_stay_a64" "test_kernel_rv64" "test_kernel_wasm" "test_seedwasm" "test_nestwasm"]
     ["test_hearts" "test_hearts_boot"]
     ["test_elf32" "test_mps2_build" "test_virt_build" "test_mps2" "test_mps2_t1" "test_mps2_wake" "test_virt"
       "test_nucleo446" "test_nucleo446_smoke" "test_nucleo446_board" "test_nrf52840" "test_microbit" "test_microbit_board" "test_teensy41" "test_teensy41_board" "test_playdate" "test_rp2040" "test_rp2040_board" "test_esp32" "test_esp32_board" "test_esp32s3_board" "test_esp32c6" "test_esp32c6_board" "test_ch32v203" "test_ch32v203_board" "test_boards"
      "test_objcopy" "test_links"]
     ["test_freebsd" "test_netbsd" "test_freebsd_a64" "test_netbsd_a64" "test_freebsd_rv64" "test_netbsd_rv64" "test_dragonfly"]]
   ; test_inle's rv64 corpus nears its tcg ceiling beside any other boot; gcheck and tco0 build whole variant trees
   lanes-alone ["test_hdiff" "test_ccwarn" "test_gcheck" "test_tco0" "test_gcstress" "test_gcstress_full" "test_inle" "test_kernel_rv64"]
   lanes-early ["test_gcstress_bake"]
   lanes-byname ["test_teensy41_board" "test_ch32v203_board" "test_mips_router" "test_avr328p_board"]

   lanes-place {"test_roster" "source" "test_holofuzz" "source" "test_moon" "source"
                "test_cct32a" "source" "test_ccwasm" "source" "test_ccport" "source"
                "test_cts_wasm" "source" "test_as" "source" "test_sb" "source"
                "test_cct16" "source" "test_cct32" "source" "test_cca64" "source"
                "test_ccrv64" "source" "test_tools" "source" "test_moonfuzz" "source"
                "test_refuzz" "source" "test_clay" "source"
                "test_bakerep" "exact" "test_envimage" "exact" "test_wake" "exact"}
   ; test_hostnif stays local: its gpu.l holds gpu-facets to facets on the box's own gpu

   (lm-tick s) ("`" + s + "`")
   (lanes-doc _)
    (map (r \ r @ [label globs ls tail]
                ("- " + (#label > 0 ? label (join ", " (map lm-tick globs))) + " -> " + join " " (map lm-tick ls) + tail))
         lanes-rules
     + [("- " + join " " (map lm-tick lanes-byname) + " run by name only, when a gate's list names one: each writes a board's flash or wants a person by it, and no path owes them")])
   (lanes-map _)
    (map (c \ "chain " + join "," c) lanes-chains + [("alone " + join " " lanes-alone) ("early " + join " " lanes-early)]
     + map (l \ "place " + l + " " + lanes-place l) (sort (keys lanes-place))
     + map (l \ "cost " + l + " " + show (lanes-cost l)) (sort (keys lanes-cost)))

   ; a glob's stars cross `/`: the first piece a prefix, the last a suffix, the rest in order between
   (lm-from s p i) (? (#s < i + #p) -1 (snip s i (i + #p) = p) i (lm-from s p (i + 1)))
   (lm-mid s ps i lim)
    (? (atom? ps) 1
       (: j (lm-from s <ps i) (? ((j < 0) || (lim < j + #<ps)) 0 (lm-mid s >ps (j + #<ps) lim))))
   (lm-glob? g s)
    (: ps (split "*" g) a <ps z (ps (#ps - 1))
       (? (#ps = 1) (g = s)
          (#s < #a + #z || !(starts? s a) || !(ends? s z)) 0
          (lm-mid s (take (#ps - 2) >ps) #a (#s - #z))))
   (lm-hit? baked p g) (? (g = "baked") (elem p baked)
                          (g = "corpus") (starts? p "test/" && ends? p ".l" && #(split "/" p) = 2)
                          (g @ ("love:" + r) (lm-love? p && lm-glob? ("src/" + r) p) _ (lm-glob? g p)))
   (lm-love? p) (starts? p "src/" && !(starts? p "src/apps/" || starts? p "src/tools/" || starts? p "src/inle/"))

   (lm-tests s) (filter (w \ starts? w "test_") (words s))
   ; a recipe's word as a path in the tree: quotes and a shell's punctuation off its ends, and
   ; none a make variable, a brace list or a glob is read as one
   (lm-trim w) (: (cut? c) (elem c [34 39 40 41 59 96])
                  (lo i) (? (i < #w && cut? (w i)) (lo (i + 1)) i)
                  (hi i) (? (0 < i && cut? (w (i - 1))) (hi (i - 1)) i)
                  a (lo 0)
                  (snip w a (max a (hi #w))))
   (lm-path w) (: v (lm-trim w)
                  (? (any (c \ elem c [36 37 42 123]) (map v ^#v)) ()
                     (any (d \ starts? v (d + "/")) ["src" "test" "bench" "doc" "web"]) v
                     ()))
   (lm-joined ls)
    (rev (foldl (\ acc l (? (two? acc && ends? <acc "\\") ((snip <acc 0 (#<acc - 1) + " " + l) . >acc) (l . acc)))
                () ls))
   (lanes-covers mk)
    (: (add t ns s) (foldl (\ t n (pin t n (peep t n () + lm-tests s))) t ns)
       ; a path in the tree a recipe line names, to the lanes it is the recipe of
       (named t ns s) (foldl (\ t w (: o (peep t w ()) (pin t w (o + filter (n \ !(elem n o)) ns))))
                             t (filter string? (map lm-path (words s))))
       ; a target's name as written: letters, digits, _ - and a pattern's %
       (tname? n) (all (c \ 47 < c < 58 || 96 < c < 123 || elem c [37 45 95]) (map n ^#n))
       ; d keeps the words each target names a helper by, its prerequisites and its recipe's
       ; $(MAKE) lines, as written
       (dadd d ns ws) (foldl (\ d n (pin d n (peep d n () + ws))) d ns)
       (step st l)
        (st @ [t cur d]
         (? (starts? l "\t")
            (? !(two? cur) st
               (0 <= lm-from l "$(MAKE)" 0) [(named (add t cur l) cur l) cur (dadd d cur (words l))]
               [(named t cur l) cur d])
            (#l = 0 || starts? l "#") st
            (: i (lm-from l ":" 0) ns (words (snip l 0 (i < 0 ? 0 i)))   ps (words (snip l (i + 1) #l))
               (? ((i < 0) || !(two? ns) || !(all tname? ns) || (0 <= lm-from l "=" 0)) [t () d]
                  [(add t ns (snip l (i + 1) #l)) ns (dadd d ns ps)]))))
       st (foldl step [{} () {}] (lm-joined (lines mk)))   cv0 <st   deps (st 2)
       ; a helper target's recipe (waits, vmret, hostnif-%) is owed through the lanes that name
       ; it, a pattern by its stem; one no lane names (mx, a generator) owes nothing. test_extra
       ; is the opt-in gate before a merge, never a lane a change owes
       lanes (filter (k \ starts? k "test" && k != "test_extra") (keys deps))
       (users h) (: k (lm-from h "%" 0)   g (snip h 0 (max 0 k))
                    (filter (L \ any (w \ w = h || (0 < k && 0 <= lm-from w g 0)) (peep deps L ())) lanes))
       (via ns) (foldl (\ a n (: us (starts? n "test" ? [n] (users n))
                                  (a + filter (u \ !(elem u a)) us)))
                       () ns)
       cv1 (foldl (\ t k (0 <= lm-from k "/" 0 ? (pin t k (via (t k))) t)) cv0 (keys cv0))
       ; ..and what a recipe runs through a script, where no $(MAKE) says so: gcshard.sh under
       ; GCS_BAKE runs test_gcstress's shards, so owing both runs the bake alone
       b (peep cv1 "test_gcstress_bake" ())
       (pin cv1 "test_gcstress_bake" (elem "test_gcstress" b ? b (b + ["test_gcstress"]))))
   ; every lane l runs, through its members' members too
   (lm-under covers l)
    (:- (go [l] ()) (go todo seen)
        (? (atom? todo) seen
           (elem <todo seen) (go >todo seen)
           (go (peep covers <todo () + >todo) (<todo . seen))))
   (lm-heavy? l) (any (h \ h = l || (ends? h "%" && starts? l (snip h 0 (#h - 1)))) lanes-heavy)
   ; lane -> the paths that owe it, by a rule or by a recipe that names the path
   (lm-owed paths baked covers)
    (foldl (\ t p (foldl (\ t r (r @ [_ globs ls _]
                                          (? (any (lm-hit? baked p) globs)
                                             (foldl (\ t l (: o (peep t l ()) (pin t l (elem p o ? o (o + [p]))))) t ls) t)))
                                 t lanes-rules))
                   (foldl (\ t p (foldl (\ t l (: o (peep t l ()) (pin t l (elem p o ? o (o + [p]))))) t (peep covers p ())))
                          {} paths)
           paths)
   (lanes-held paths baked covers)
    (: owed (lm-owed paths baked covers)
       (map (l \ [l (owed l)]) (sort (filter (l \ elem l lanes-byname) (keys owed)))))
   (lanes-plan paths baked covers)
    (: owed (lm-owed paths baked covers)
       ls (filter (l \ l != "test" && l != "test_slow" && !(elem l lanes-byname)) (keys owed))
       under (map (l \ [l (filter (m \ m != l) (lm-under covers l))]) ls)
       kept (filter (l \ !(any (u \ <u != l && elem l (u 1)) under)) ls)
       row (\ l why [l (lm-heavy? l) (peep lanes-cost l ()) why])
       by (sort (map (l \ [(lm-heavy? l) (peep lanes-cost l 900) l]) kept))
       ([(row "test" ["every change"])] + (map (k \ k @ [_ _ l] (row l (owed l))) by)
        + [(row "test_slow" ["last, on the tree that lands"])]))
   (lanes-lines plan)
    (map (r \ r @ [l h c why]
                (l + " " + (h ? "heavy" "light") + " " + (charm? c ? (show c + "s") "?") + " "
                 + join " " (take 3 why) + (#why > 3 ? (" +" + show (#why - 3)) "")))
         plan))
) ; module lanemap
