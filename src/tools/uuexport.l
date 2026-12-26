; uuexport: the uu corpus loaded and certified once, then written for two more kernels: lean's
; modules under DIR (uu2lean.l) and rocq's uugen.v on stdout (uu2coq.l). one run serves both
; lanes, test_uulean and test_uugen.
; Run: out/love src/tools/uuexport.l DIR > uugen.v

(borrow 'posix)
; stdout is an artifact, so the files' `test` laws run as assert: silent, a false one stops
(:: 'test (l \ (. 'assert l)))
(: ; the texts vc.l lays: the build's out/uu, or $UUVC
   uuvcd (getenv "UUVC" @ d ((string? d && 0 < #d ? d "out/uu") + "/"))
   _ (each
     ["test/uu.l" "test/uuhom.l" "test/uuhomgen.l" "test/uuhomlaw.l" "test/uuinf.l"
      (uuvcd + "uuinfvc.l") "test/uuzb.l" (uuvcd + "uuzbvc.l") "test/uumag.l" (uuvcd + "uumagvc.l")
      "test/uuzx.l" (uuvcd + "uuzxvc.l") "test/uusplgen.l" "test/uuspllaw.l" "test/uulay.l"
      "test/uuel.l" "test/uugc.l" "test/uuind.l" "test/proof/uu/patch.l" "test/uuwm.l" "test/uuwmlaw.l"
      "test/uukind.l" "test/uumx.l" "test/uumxlaw.l" "test/uuval.l" "test/uuvalband.l"
      "test/uuvallaw.l" "test/uuenc.l" "test/uuencmem.l" "test/uuencli.l" "test/proof/uu/pull.l"
      "test/proof/uu/lin.l" "test/proof/uu/gcsize.l" "test/proof/uu/ring.l" "test/proof/uu/spec.l"
      "test/proof/uu/zbin.l" (uuvcd + "uuspecgen.l") "test/uukindlaw.l"]
     (f \ load (open f "r")))
   ; the same files as data, in the order the declarations are laid
   uuforms (catmap (f \ reads (open f "r"))
     ["test/uu.l" "test/uuind.l" "test/uuhom.l" "test/uuhomgen.l" "test/uuhomlaw.l" "test/uuinf.l"
      (uuvcd + "uuinfvc.l") "test/uuzb.l" (uuvcd + "uuzbvc.l") "test/uumag.l" (uuvcd + "uumagvc.l") "test/uuzx.l"
      (uuvcd + "uuzxvc.l") "test/uusplgen.l" "test/uuspllaw.l" "test/uulay.l" "test/uugc.l" "test/proof/uu/patch.l"
      "test/uuwm.l" "test/uuwmlaw.l" "test/uukind.l" "test/uukindlaw.l" "test/uumx.l" "test/uumxlaw.l"
      "test/uuval.l" "test/uuvalband.l" "test/uuvallaw.l" "test/uuenc.l" "test/uuencmem.l" "test/uuencli.l"
      "test/proof/uu/pull.l" "test/proof/uu/lin.l" "test/proof/uu/gcsize.l" "test/proof/uu/ring.l"
      "test/proof/uu/spec.l" "test/proof/uu/zbin.l" (uuvcd + "uuspecgen.l")]))
(load (open "src/tools/uu2lean.l" "r"))
(load (open "src/tools/uu2coq.l" "r"))
(quit 0)
