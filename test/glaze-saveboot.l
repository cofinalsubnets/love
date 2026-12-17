; the t32 egg booted under LOVE_GLAZE_HOT=eager: natives laid and run before boot() returns must
; hand C back every callee-saved register (tsave), or boot() misreads a live local
(puts "glaze-saveboot: ok\n")
