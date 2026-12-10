; test/host/swatch.l -- src/apps/lore/swatch.l: textures painted from a recipe of layers
; host-side: a crew module. run: cat test/00-init.l test/host/swatch.l | out/love
(borrow 'swatch) (borrow 'mesh) (borrow 'lore)

(: (at l x y) (swatch-texel 32 32 l x y)
   red [1.0 0.0 0.0] (g v) [v v v]
   (on? l x y) (at ('(fill 0.0) . l) x y = red)
   (paint1 s) (\ x y (on? [s] x y))
   rows (paint1 '(rows 2 4 (rgb 1 0 0))) grid (paint1 '(grid 8 0 2 (rgb 1 0 0)))
   chk (paint1 '(checker 4 4 (rgb 1 0 0))) str (paint1 '(stripes 8 2 -1 (rgb 1 0 0)))
   dots (paint1 '(dots 8 8 1.5 (rgb 1 0 0))) disc (paint1 '(disc 4 4 2 (rgb 1 0 0)))
   bev '((fill 0.5) (bevel 16 16 2 1.0 0.0))
   inw '((fill 0.0) (within 0 0 8 8 (fill (rgb 1 0 0)) (shade 0.5)))
   nz (map (i \ at '((fill 1.0) (noise 4 0.2)) (i % 16) (i // 16) 0) ^256)
   tri (paint1 '(poly 0 0 8 0 0 8 (rgb 1 0 0))) ring (paint1 '(poly 0 0 8 0 8 8 0 8 0 0 2 2 2 6 6 6 6 2 2 2 (rgb 1 0 0)))
   pic (swatch 8 4 '((fill 0.25) (cols 6 8 hole))) t0 (pic 0)
   ; painted in C as the texels are in love: every shape, nested boxes, odd sides, holes in the levels
   (sw-same w h l) (show (swatch w h l) = show (mesh-pic w h (swatch-texel w h l)))
   sw-all '((fill (rgb 0.2 0.4 0.6)) (rows 1 5 (grey 0.9)) (cols 2 3 (tint (rgb 1 0.5 0.25)))
            (rect 4 1 9 6 (mix (rgb 0 1 0) 0.3)) (disc 6 5 3.5 (shade 0.7)) (grid 5 7 1 (rgb 0.1 0.1 0.1))
            (checker 3 2 (noise 2 3 0.4)) (stripes 6 2 1 (shade 1.2)) (dots 4 4 1.2 hole)
            (patches 3 0.4 (rgb 1 1 0)) (cracks 4 5 1 1.5 (rgb 0.3 0.2 0.1)) (within 1 1 11 9 (within 2 0 8 20 (bevel 5 4 1 (grey 0.95) (grey 0.05)) (noise 3 0.2)))
            (poly 1 1 10 2 6 9 (rgb 0 0 1)) (rows 0 1 hole))
 ; finer: lengths k times as long, ratios and seeds as they were; the old texels' corners the same
 _ (test (swatch-fine 2 '((rows 1 2 (noise 3 4 0.1)) (stripes 4 2 1 hole) (poly 0 0 1 0 1 1 1) (oval 1 2 3 4 5 0.5) (patches 5 0.1 hole) (seed 7) (fbm 4 3 0.2) (stain 2 3 0.4 0.5 (shade 0.9)) (within 1 2 3 4 (fill 1) (disc 1 1 1 0)))
         = '((rows 2 4 (noise 6 8 0.1)) (stripes 8 4 1 hole) (poly 0 0 2 0 2 2 1) (oval 2 4 6 8 5 0.5) (patches 10 0.1 hole) (seed 7) (fbm 8 3 0.2) (stain 4 3 0.4 0.5 (shade 0.9)) (within 2 4 6 8 (fill 1) (disc 2 2 2 0))))
       (: l '((fill (rgb 0.9 0.7 0.1)) (stripes 12 6 1 (grey 0.1)) (grid 8 8 1 0.5) (noise 4 0.3) (fbm 8 3 0.2) (patches 5 0.4 hole))
          p (swatch 16 8 l 0) q (swatch 64 32 (swatch-fine 4 l) 0)
          (all (i \ peep p [(i // 16) (i % 16)] 0 = peep q [(4 * (i // 16)) (4 * (i % 16))] 9) ^128))
       (swatch-fine 2 '((art drip 1)) = ())
       ; a nested recipe past a layer's lengths is made finer whatever its net
       (swatch-fine 2 '((within 1 2 3 4 (disc -300 -300 1 0))) = '((within 2 4 6 8 (disc -600 -600 2 0)))))
 ; starts grey; the later layer wins; a number is a grey
 (test (at () 0 0 = g 0.5) (at '((fill 0.2) (rows 0 1 0.7)) 3 0 = g 0.7) (at '((fill 0.2) (rows 0 1 0.7)) 3 1 = g 0.2)
       (at '((grey 0.3)) 0 0 = g 0.3) (at '((rgb 1 0 0)) 5 5 = red)
       ; each shape's texels and none beside them; rows from up to but not to
       (rows 0 2 && rows 0 3 && !(rows 0 1) && !(rows 0 4))
       (grid 0 5 && grid 9 5 && !(grid 2 5) && grid 16 0)
       (!(chk 0 0) && chk 4 0 && chk 0 4 && !(chk 4 4))
       (str 0 0 && str 1 0 && !(str 2 0) && str 1 1 && str 2 1 && !(str 1 2))
       (dots 4 4 && dots 12 4 && !(dots 0 0) && !(dots 7 4))
       (disc 4 4 && disc 3 3 && !(disc 0 0) && !(disc 6 6))
       ; bevel: light top and left, dark bottom and right
       (at bev 0 5 = g 1.0) (at bev 5 0 = g 1.0) (at bev 15 5 = g 0.0) (at bev 5 14 = g 0.0)
       (at bev 15 0 = g 0.0) (at bev 5 5 = g 0.5)
       ; paints over what is there; a hole stays a hole
       (at '((fill 0.8) (shade 0.5)) 0 0 = g 0.4) (at '((fill 0.5) (tint (rgb 1 0 0.5))) 0 0 = [0.5 0.0 0.25])
       (at '((fill 0.0) (mix (rgb 1 1 1) 0.25)) 0 0 = g 0.25)
       (at '((fill 0.5) (rows 0 1 hole)) 0 0 = ()) (at '((fill 0.5) hole (shade 0.5)) 0 0 = ())
       (at '((fill 0.5) hole (noise 2 0.5)) 0 0 = ()) (at '(hole (fill 0.3)) 0 0 = g 0.3)
       ; noise darkens by up to its amount
       (all (v \ 0.8 - 1e-9 <= v <= 1.0 + 1e-9) nz) (any (v \ v < 0.95) nz) (any (v \ v > 0.95) nz)
       (at inw 7 7 = [0.5 0.0 0.0]) (at inw 8 7 = g 0.0) (at inw 3 8 = g 0.0)
       ; a polygon: inside its corners, a hole left in it where its edges go round twice
       (tri 1 1 && tri 6 0 && !(tri 6 6) && !(tri 4 4)) (ring 0 0 && ring 7 7 && !(ring 4 4))
       (swatch-fault '((poly 0 0 1 1 0.5)) 1 = "(poly x y x y x y .. PAINT)")
       ; deterministic
       (at '((patches 4 0.5 (rgb 1 0 0))) 9 9 = at '((patches 4 0.5 (rgb 1 0 0))) 9 9)
       ; faults: the layer not understood, and what it takes
       (swatch-fault '((fill 1) (rows 0 4 (shade 0.5)) (within 0 0 2 2 (noise 3 0.1))) = ())
       (swatch-fault '((fill 1) (rows 1 (grey 2))) = ['(rows 1 (grey 2)) "(rows from to PAINT)"])
       (swatch-fault '((fill purple)) 1 = "(fill PAINT)")
       (has? (swatch-fault '((stripe 4 2 0 1)) 1) "stripes")
       (swatch-fault '((within 0 0 4 4 (fill 1) (disc 1 1 1))) 0 = '(disc 1 1 1))
       (swatch-fault '((within 0 0 4 4)) 0 = '(within 0 0 4 4))
       ; 8 by 4 with its mips, holes clear
       (shape t0 = [4 8]) (#pic = 3) (peep t0 [0 6] 0 = -1) (peep t0 [0 0] 0 != -1)
       (sw-same 13 11 sw-all) (sw-same 16 16 sw-all) (sw-same 1 7 sw-all) (sw-same 8 4 '((fill 0.25) (cols 6 8 hole)))
       (sw-same 5 5 ()) (sw-same 6 6 '((fill 1) (rows 1 (grey 2))))
       ; the plan not as it says, and sides out of reach
       (swatch-pic 4 4 '((() 12 () 0 (1 0.0 0.0 0.0 0.0) ())) = ()) (swatch-pic 4 4 '(junk) = ())
       (swatch-pic 0 4 () = ()) (swatch-pic 4 4.5 () = ())
       ; a seed past a fixnum, its low 64 bits: none refused where words are 32
       (two? (swatch-pic 4 4 [[() 12 [3.0 3.0 1.0 2.0] 3450932619 [1 0.2 0.3 0.45 0.0] ()]]))
       (swatch-pic 4 4 [[() 12 [3.0 3.0 1.0 2.0] (64 2 + 5) [1 0.2 0.3 0.45 0.0] ()]] = swatch-pic 4 4 [[() 12 [3.0 3.0 1.0 2.0] 5 [1 0.2 0.3 0.45 0.0] ()]])))
; an oval and a ball painted in C as in love: the oval its turned shape, the ball brighter toward
; its light, only inside itself and over no hole
(: (at l x y) (swatch-texel 32 32 l x y) red [1.0 0.0 0.0]
   rc '((fill 0.0) (oval 16 8 5 3 90 (rgb 1 0 0)))
   bl '((fill 0.6) (ball 16 16 10 10 0 -0.6 0 0.2))
   nt '((fill 0.5) (oval 12 10 8 5 33 (rgb 0.7 0.2 0.1)) (oval 20 8 6 2 -70 (shade 0.8)) (ball 14 10 9 6 33 0.3 -0.4 0.3)
        (within 2 2 28 8 (ball 8 4 5 5 0 0 0.5 0.1)) (rect 0 12 8 16 hole) (ball 4 13 4 4 0 0 0 0.5))
 (test (show (swatch 32 16 nt) = show (mesh-pic 32 16 (swatch-texel 32 16 nt)))
       (at rc 16 12 = red) (at rc 16 1 != red) (at rc 20 8 != red) (at rc 18 8 = red)
       (at bl 10 16 0 > at bl 22 16 0) (at bl 0 16 0 = 0.6) (at bl 10 16 1 = at bl 10 16 2)
       (at '((fill hole) (ball 4 4 4 4 0 0 0 0.5)) 4 4 = ())
       (swatch-fault '((oval 1 2 3 4 (shade 0.7))) 1 = "(oval x y rx ry deg PAINT)")
       (swatch-fault '((ball 1 2 3 4 5 6 7 (shade 0.7))) 1 = "(ball x y rx ry deg lx ly shine)")
       (swatch-fault '((ball 1 2 3 4 5 6 7)) 1 = "(ball x y rx ry deg lx ly shine)")
       (swatch-fault '((ball 1 2 3 4 5 6 7 8)) = ())))
; grain, cells and seed: painted in C as in love; a (seed 0) changes nothing, another the
; noise after it alone; grain's rows wander, cells' borders part the texels
(: (at l x y) (swatch-texel 32 32 l x y) red [1.0 0.0 0.0]
   (sw-same w h l) (show (swatch w h l) = show (mesh-pic w h (swatch-texel w h l)))
   nat '((fill 0.4) (grain 6 2 2 9 (shade 0.7)) (patches 4 0.4 (rgb 0.8 0.6 0.3)) (cells 7 0.3 (grey 0.1))
         (noise 3 0.2) (within 2 2 20 14 (seed 4) (cells 5 0.2 hole) (noise 2 0.3)))
   pa '((fill 0.0) (patches 4 0.5 (rgb 1 0 0)))
   (texels l) (map (i \ at l (i % 24) (i // 24)) ^(24 * 16))
   gr (map (i \ at '((fill 0.0) (grain 8 3 2 6 (rgb 1 0 0))) (i % 32) (i // 32) = red) ^(32 * 32))
   ce (map (i \ at '((fill 0.0) (cells 6 0.3 (rgb 1 0 0))) (i % 32) (i // 32) = red) ^(32 * 32))
   ro (map (i \ at '((fill 0.0) (rows 0 3 (rgb 1 0 0)) (rows 8 11 (rgb 1 0 0)) (rows 16 19 (rgb 1 0 0)) (rows 24 27 (rgb 1 0 0))) (i % 32) (i // 32) = red) ^(32 * 32))
 (test (sw-same 24 16 nat) (sw-same 7 13 nat) (sw-same 16 16 ('(seed 999999) . nat))
       (texels ('(seed 0) . pa) = texels pa) (texels ('(seed 3) . pa) != texels pa)
       (texels ['(fill 0.0) '(rows 0 2 (grey 0.5)) '(seed 3) '(patches 4 0.5 (rgb 1 0 0))]
         != texels ['(fill 0.0) '(rows 0 2 (grey 0.5)) '(patches 4 0.5 (rgb 1 0 0))])
       (texels ['(fill 0.0) '(patches 4 0.5 (rgb 1 0 0)) '(seed 3)] = texels pa)
       ; a grain's share of rows as its rows', but not the same rows; cells' borders a share
       (abs (+gr - +ro) < 80) (gr != ro) (50 < +ce < 700)
       (swatch-fault '((seed 1.5)) 1 = "(seed n)") (swatch-fault '((seed 1000000)) 1 = "(seed n)")
       (swatch-fault '((grain 6 2 2 (shade 0.7))) 1 = "(grain every w warp size PAINT)")
       (swatch-fault '((cells 6 (shade 0.7))) 1 = "(cells size w PAINT)")
       (swatch-fault ['(fill 1) '(seed 2) '(cells 6 0.3 (shade 0.7))] = ())))
; fbm, relief and stain: painted in C as in love; fbm darkens by up to its amount and wraps
; at the picture's edges, so a texel past the right edge is the left edge's
(: (at l x y) (swatch-texel 16 16 l x y) (g v) [v v v]
   (sw-same w h l) (show (swatch w h l) = show (mesh-pic w h (swatch-texel w h l)))
   oct '((fill (rgb 0.5 0.45 0.4)) (fbm 4 3 0.3) (relief 6 4 0.8) (stain 5 3 0.4 0.2 (rgb 0.1 0.2 0.3))
         (stain 3 2 0.2 0.1 hole) (rows 2 3 hole) (stain 4 2 0.5 0.3 (rgb 1 1 1)) (relief 2 1 0.5))
   fb (map (i \ at '((fill 1.0) (fbm 4 3 0.4)) (i % 16) (i // 16) 0) ^256)
   (wrapped l w h) (: t (swatch-texel w h l) (all (y \ (: a (t 0 y) b (t w y) (all (k \ abs (a k - b k) < 1e-9) ^3))) ^h))
 (test (sw-same 16 16 oct) (sw-same 13 9 oct) (sw-same 1 5 oct)
       (all (v \ 0.6 - 1e-9 <= v <= 1.0 + 1e-9) fb) (any (v \ v < 0.85) fb) (any (v \ v > 0.9) fb)
       (wrapped '((fill 1.0) (fbm 5 3 0.5)) 16 12) (wrapped '((fill 0.6) (relief 4 3 1.0)) 16 16)
       (at '((fill 0.5) (relief 4 2 0.0)) 3 3 = g 0.5) (at '((fill 0.5) (stain 4 2 0.0 0.1 0.0)) 3 3 = g 0.5)
       (at '((fill 0.5) (stain 4 2 1.0 0.01 0.0)) 3 3 = g 0.0)
       (swatch-fault '((relief 0 2 1)) 1 = "(relief size octaves depth)")
       (swatch-fault '((stain 4 2 0.5 0 0.1)) 1 = "(stain size octaves cover soft PAINT)")
       (swatch-fault '((fill 1) (fbm 4 13 0.2)) 0 = '(fbm 4 13 0.2))))
;; art from its templates: each kind a whole picture, no holes and more than one colour, the
;; same within a run as painted and as read texel by texel; a kind it lacks refused
(: (pic k) ((swatch 48 32 [['art k 3]]) 0 (iota (48 * 32)))
   ps (map pic ['drip 'fields 'grid 'discs 'any])
   (sw-same w h l) (show (swatch w h l) = show (mesh-pic w h (swatch-texel w h l)))
 (test (all (p \ amin p >= 0 && amax p != amin p) ps) (show (pic 'any) = show (pic 'any))
       (sw-same 24 16 '((art drip 5))) (sw-same 16 24 '((art fields 6)))
       (swatch-fault '((art grid 1) (shade 0.9)) = ()) (swatch-fault '((art blob 1)) 0 = '(art blob 1))
       (swatch-fault '((art drip x)) 0 = '(art drip x))))
(test_fin ())
(puts "swatch: ok\n")
