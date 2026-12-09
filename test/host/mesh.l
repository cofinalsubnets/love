; test/host/mesh.l -- src/apps/lore/mesh.l: camera, faces, textures, sun, sky, lamps, and the
; frame as half blocks and as kitty pixels read back off a quay screen.
; not in the corpus: a crew module. run: cat test/00-init.l test/host/mesh.l | out/love
(borrow 'quay)
(borrow 'mesh)
(borrow 'view)     ; pi
(borrow 'lore)     ; deep-text
(borrow '(sky json lore))
(: W 40 H 24 white [1.0 1.0 1.0]
   (mh-cat l) (foldr (+) () l)
   (mh-q v) (int (min 1.0 (max 0.0 v) * 255.0 + 0.5))
   (mh-word c) ((mh-q (c 0) << 16) | (mh-q (c 1) << 8) | mh-q (c 2))
   (mh-count n s) (:- (go 0 0) (go i k) (i + #n <= #s ? (go (i + 1) (k + (n = snip s i (i + #n)))) k))
   lt {'sun [0.0 1.0 0.0] 'amb [0.2 0.2 0.2] 'sunk 1.0 'sunc [1.0 1.0 1.0] 'expo 1.0}
   (lit m) (mesh-bake (mesh-pack m) lt mesh-open 1.0)
   (vw e th ph) (mesh-view W H e th ph 1.4 0.1 100.0)
   (draw m e th ph fl) (mesh-frame (vw e th ph) (lit m) () [0 0 0 0.0 0.0] fl 0.0 7)
   (at f x y) (peep f (y * W + x) 0)
   mid (W // 2) cen (H // 2)
   ; a small box 5 ahead of the origin, and the eye stepped round it
   bx (mesh-box [0.0 0.0 5.0] [0.5 0.5 0.5] 0.0 -1 white 1.0)
   (round k) (: a (k * pi / 2.0) (at (draw bx [(0.0 - 5.0 * sin a) 0.0 (5.0 - 5.0 * cos a)] a 0.0 8) mid cen))
   ; a box off to the right of the eye lands right of the middle; looking up drops it
   rb (mesh-box [2.0 0.0 5.0] [0.3 0.3 0.3] 0.0 -1 white 1.0)
   (cols f) (filter (x \ any (y \ at f x y != 7) ^H) ^W)
   (rows f) (filter (y \ any (x \ at f x y != 7) ^W) ^H)
   right (draw rb [0.0 0.0 0.0] 0.0 0.0 8)
   up (draw rb [0.0 0.0 0.0] 0.0 0.3 8)
   ; a lathe round the eye shows its inside; a sheet below shows its top
   bowl (mesh-lathe [[6.0 -1.0] [6.0 3.0]] 16 -1 white 1.0)
   sheet (mesh-grid 4 4 (\ i j [(2.0 * i - 4.0) -1.0 (2.0 * j - 4.0) 0.0 0.0]) -1 white)
   ; the sun overhead: a top face is lit, a side is the ambient alone, unshaded or shaded
   cube (mesh-pack (mesh-box [0.0 0.0 0.0] [1.0 1.0 1.0] 0.0 -1 white 1.0))
   tops (mesh-bake cube lt mesh-open 1.0)
   shd (mesh-bake cube lt (\ c [0.0 (0.6 + 0.4 * c 6) ()]) 1.0)
   glo (mesh-bake cube lt (\ c [0.0 0.0 [0.5 0.5 0.5]]) 1.0)
   (bright sc) (amax (peep (sc 0) (iota 24 * 8 + 5) 0.0))
   ; a texture's levels: 8, 4, 2, 1 across; holes past half a cell's four
   tx (mesh-tex 8 (\ x y (x < 4 ? [1.0 0.0 0.0] [0.0 0.0 1.0])))
   hx (mesh-tex 4 (\ x y (y < 2 && x < 3 ? () white)))
   ; joined, the second's triangles count past the first's vertices
   jn (mesh-join [bx rb])
   mv (mesh-move bx [1.0 2.0 3.0] (pi / 2.0))
   ; out: half blocks, 24-bit and the cube; and kitty's, 80 by 64 over 10 by 4 cells
   f0 (draw bx [0.0 0.0 0.0] 0.0 0.0 8)
   big (mesh-frame (mesh-view 80 64 [0.0 0.0 0.0] 0.0 0.0 1.4 0.1 100.0) (lit bx) () [0 0 0 0.0 0.0] 0 0.0 1193046)
   scr (screen 4 10)
   _ (scribe scr (mesh-kitty big 80 64 10 4 3))
   back (map (i \ (: x (i % 80) y (i // 80) (tilepx scr (y // 16 * 10 + x // 8) (x % 8) (y % 16)))) ^(80 * 64))
   wx (sky-weather 0) noon (1.0 * 1790812800 + 12.0 * 3600.0)
   sl (sky-light (sky-sun noon 0.0 0.65) wx noon)
   ; the sky where the box leaves the screen bare, and the same sky asked alone
   v0 (vw [0.0 0.0 0.0] 0.0 0.0)
   skf (mesh-sky (sky-stars noon 0.0 0.65) sl wx [0.0 0.0 0.0] noon 0.0 1 ())
   sk (skf v0 (iota (W * H)))
   fs (mesh-frame v0 (lit bx) () [0 0 0 0.0 0.0] 8 0.0 skf)
   ; by night, looking up: the stars change at most one pixel each
   night (1.0 * 1790812800 + 1.0 * 3600.0) nl (sky-light (sky-sun night 0.0 0.65) wx night) ns (sky-stars night 0.0 0.65)
   vu (mesh-view W H [0.0 0.0 0.0] 0.0 1.5 1.4 0.1 100.0)
   zen (mesh-frame vu (lit bx) () [0 0 0 0.0 0.0] 8 0.0 (mesh-sky ns nl wx [0.0 0.0 0.0] night 0.0 1 ()))
   bare (mesh-frame vu (lit bx) () [0 0 0 0.0 0.0] 8 0.0
                    (\ v S (: d (mesh-dirs v S) (mh-word (sky-tone nl (sky-colour-at nl wx (mesh-step v 1) (d 0) (d 1) (d 2) 0.0 0.0 night))))))
   seen (net (-1 < mesh-spot vu (ns 'x) (ns 'y) (ns 'z)))
   ; ..of them on the open sky, the rest under a cloud's breath of the clear sky
   open (net ((-1 < mesh-spot vu (ns 'x) (ns 'y) (ns 'z)) * (sky-cloud wx (ns 'x) (ns 'y) (ns 'z) 0.0 0.0 night < 0.5)))
   lit-m (zen != bare) hot (iota lit-m)
   ; the sky asked every 4 pixels and shaded between: near the sky asked at each, the box
   ; the same; by night still a pixel per star in view
   fg (mesh-frame v0 (lit bx) () [0 0 0 0.0 0.0] 8 0.0 (mesh-sky (sky-stars noon 0.0 0.65) sl wx [0.0 0.0 0.0] noon 0.0 4 ()))
   (gap a b) (: p (mesh-flat a) q (mesh-flat b) (+(map (k \ net (max (p k - q k) (q k - p k))) ^3) / (3.0 * #a)))
   ; a box over a sheet, the sun overhead: the sheet shadowed under the box by the sun's
   ; view, lit away from it; without the view, lit throughout
   shs (mesh-bake-sun (mesh-pack sheet) lt mesh-open 1.0)
   cb (mesh-bake-sun (mesh-pack (mesh-box [0.0 0.0 0.0] [0.5 0.5 0.5] 0.0 -1 white 1.0)) lt mesh-open 1.0)
   sv (mesh-sun-view lt [0.0 0.0 0.0] 5.0 5.0) mp (mesh-sun-map sv cb 64)
   vd (mesh-view W H [0.0 5.0 0.0] 0.0 -1.5 1.4 0.1 100.0)
   fsh (mesh-frame vd [(shs 0) (shs 1) [sv mp 0.02]] () [0 0 0 0.0 0.0] 0 0.0 7)
   fno (mesh-frame vd [(shs 0) (shs 1) ()] () [0 0 0 0.0 0.0] 0 0.0 7)
   gk (mesh-sky ns nl wx [0.0 0.0 0.0] night 0.0 4 ())
   gk0 (mesh-sky (pins ns 'y (ns 'y * 0.0 - 1.0)) nl wx [0.0 0.0 0.0] night 0.0 4 ())
   hot4 (iota (mesh-frame vu (lit bx) () [0 0 0 0.0 0.0] 8 0.0 gk != mesh-frame vu (lit bx) () [0 0 0 0.0 0.0] 8 0.0 gk0))
   ; ..and by day none: the sky shaded between as it is, under a partly cloudy sky
   wp (sky-weather 1) lp (sky-light (sky-sun noon 0.0 0.65) wp noon)
   (dk s) (mesh-frame vu (lit bx) () [0 0 0 0.0 0.0] 8 0.0 (mesh-sky s lp wp [0.0 0.0 0.0] noon 0.0 4 ()))
   ds (sky-stars noon 0.0 0.65) ds0 (: u (sky-stars noon 0.0 0.65) (pins u 'y (u 'y * 0.0 - 1.0)))
 (test (all (k \ round k != 7) ^4)
       (mid < <(cols right))
       (#(rows up) = 0 || <(rows up) > <(rows right))
       (at (draw bowl [0.0 0.0 0.0] 0.0 0.0 8) mid cen != 7)
       (at (draw bowl [0.0 0.0 0.0] 1.0 0.0 8) mid cen != 7)
       (at (draw sheet [0.0 1.0 0.0] 0.0 -0.8 8) mid cen != 7)
       (at (draw sheet [0.0 -3.0 0.0] 0.0 0.8 8) mid cen = 7)
       (1.1 < bright tops) (bright shd < 0.3) (bright glo = 0.5)
       (#((mesh-keep bx (\ x y z (x < -0.4))) 1) = 2) (#((mesh-keep bx (\ x y z 1)) 1) = 12)
       (map shape tx = [[8 8] [4 4] [2 2] [1 1]])
       (peep (tx 0) [0 0] 0 = 16711680) (peep (tx 2) [0 0] 0 = 16711680) (peep (tx 2) [0 1] 0 = 255)
       (peep (hx 0) [0 0] 0 = -1) (peep (hx 1) [0 0] 0 = -1) (peep (hx 1) [0 1] 0 = -1) (peep (hx 1) [1 0] 0 != -1)
       (#(jn 0) = 48) (#(jn 1) = 24) (jn 1 12 0 = 24) (amax (gem-tray [72] (mh-cat (map (take 3) (jn 1)))) = 47)
       (mv 0 0 1 = bx 0 0 1 + 2.0)
       (has? (mesh-cells f0 W H 1 0 {}) "38;2;") (has? (mesh-cells f0 W H 0 (view-bayer W H) {}) "38;5;")
       (mh-count "\r\n" (mesh-cells f0 W H 1 0 {}) = H // 2 - 1)
       (back = map (i \ 4278190080 | peep big i 0) ^(80 * 64))
       (shape sk = [(W * H)]) (0 < amin sk)
       (at fs mid cen = at f0 mid cen) (at fs 0 0 = peep sk 0 0) (at fs (W - 1) 0 = peep sk (W - 1) 0)
       (0 < open) (0.9 * open <= #hot) (#hot <= seen)
       (at fg mid cen = at f0 mid cen) (two? gk) (gap fg fs < 0.01) (0.9 * open <= #hot4) (#hot4 <= seen)
       (0 < net (-1 < mesh-spot vu (ds 'x) (ds 'y) (ds 'z))) (net (dk ds != dk ds0) = 0)
       (shape mp = [64 64]) (at fsh mid cen < at fno mid cen) (at fsh (mid + 6) cen = at fno (mid + 6) cen)))
; --- a picture's texture: levels halved down to a side of one; from rgba bytes, each texel the
; mean under it, a hole where mostly clear
(: white [1.0 1.0 1.0]
   pc (mesh-pic 8 4 (\ x y (x < 4 ? [1.0 0.0 0.0] [0.0 0.0 1.0])))
   px "\xff\x00\x00\xff\x00\xff\x00\xff\x00\x00\xff\xff\x00\x00\x00\x00"
   r2 (mesh-rgba 2 2 px 2 2) r1 (mesh-rgba 2 2 px 1 1)
   ; ..a sheet faces where it is told, either way its sides are given
   (up? m) (all (v \ v 6 > 0.99) (m 0))
   sa (mesh-sheet [0.0 0.0 0.0] [1.0 0.0 0.0] [0.0 0.0 1.0] 2 2 [0.0 1.0 0.0] (p \ [0.0 0.0]) -1 white)
   sb (mesh-sheet [0.0 0.0 0.0] [0.0 0.0 1.0] [1.0 0.0 0.0] 2 2 [0.0 1.0 0.0] (p \ [0.0 0.0]) -1 white)
   ; ..lamps over a 4 by 4 floor: brightest under, none past reach, facing away, or kept from
   fl (mesh-pack (mesh-sheet [-2.0 0.0 -2.0] [4.0 0.0 0.0] [0.0 0.0 4.0] 4 4 [0.0 1.0 0.0] (p \ [0.0 0.0]) -1 white))
   mid 12                             ; the vertex at the middle, under the lamp
   lp {'at [[0.0 1.0 0.0]] 'c [1.0 1.0 1.0] 'r 2.5}
   ch (mesh-lamp fl lp)
   away (mesh-lamp fl {'at [[0.0 1.0 0.0]] 'c [1.0 1.0 1.0] 'r 2.5 'n [0.0 1.0 0.0]})
   short (mesh-lamp fl {'at [[0.0 1.0 0.0]] 'c [1.0 1.0 1.0] 'r 1.2})
   kept (mesh-lamp fl {'at [[0.0 1.0 0.0]] 'c [1.0 1.0 1.0] 'r 2.5 'keep [-9.0 -9.0 9.0 0.5]})
   ; ..lights summed onto a base, light by light; a lamp out of reach adds the numbers 0.0
   far (mesh-lamp fl {'at [[9.0 1.0 9.0]] 'c [1.0 1.0 1.0] 'r 2.5})
   both (lamp-lights (fl 'cols) [1.0 1.0 1.0] [[(mesh-lamp-row lp)] [(mesh-lamp-row lp) (mesh-lamp-row {'at [[9.0 1.0 9.0]] 'c [1.0 1.0 1.0] 'r 2.5})]])
   (texs t) (peep t (iota (#t // 4) * 4 + 3) 0)
   ; ..lit by them, per channel; what shines its colour alone
   lm (mesh-lamps fl [0.0 0.0 0.0] [ch] [2.0] 1.0)
   sh (mesh-shine fl 0.5)
   gl (mesh-glow sh)
   ; ..relit in place: one vat, colours the latest, so each answer read as it comes
   (now b) (mesh-copy (b 0)) (mv b) (peep (b 0) (mid * 8 + 5) 0.0)
   b1 (mesh-lamps! fl [0.0 0.0 0.0] [ch] [1.0] 1.0) c1 (mv b1)
   b2 (mesh-lamps! fl [0.0 0.0 0.0] [ch] [3.0] 1.0)
   ; ..a lamp out of its reach changing rewrites nothing, and is not in what names it
   fl2 (mesh-pack (mesh-sheet [-2.0 0.0 -2.0] [4.0 0.0 0.0] [0.0 0.0 4.0] 4 4 [0.0 1.0 0.0] (p \ [0.0 0.0]) -1 white))
   b3 (mesh-lamps! fl2 [0.0 0.0 0.0] [ch far] [1.0 1.0] 1.0) _ (mesh-lamps! fl2 [0.0 0.0 0.0] [ch far] [1.0 1.0] 1.0)
   c3 (mv b3) b4 (mesh-lamps! fl2 [0.0 0.0 0.0] [ch far] [1.0 5.0] 1.0) k4 (mesh-lit-ks fl2 [1.0 5.0]) l4 (fl2 'live 'ks)
   t4 (now b4) c4 (mv b4)
   b5 (mesh-lamps! fl2 [0.0 0.0 0.0] [ch far] [2.0 5.0] 1.0) t5 (now b5) c5 (mv b5)
   ; ..its one pin lays what a pin a colour did, a strength past all number too, in the one vat
   l5 (fl2 'live) nan (1.0 / 0.0)
   (three v ks) (foldl (\ v j (pin v (l5 'ix + 5 + j) (1.0 * l5 'c8 j * foldl (\ a i (a + ks i * l5 'chs i j)) (l5 'base j) ^#(l5 'chs)))) v ^3)
   e5 (three t4 [2.0 5.0])
   b7 (mesh-lamps! fl2 [0.0 0.0 0.0] [ch far] [nan 5.0] 1.0) e7 (three t5 [nan 5.0]) t7 (now b7)
   _ (test (show t5 = show e5) (show t5 != show t4) (show t7 = show e7) (has? (show t7) "infinity")
           (b7 0 == b4 0) (kind (b7 0) = 'vat) (show (mesh-copy t4) = show t4))
   ; ..its lamps' slots for a gpu: each slot's light where that lamp is, 0 past them and where none reaches
   fl3 (mesh-pack (mesh-sheet [-2.0 0.0 -2.0] [4.0 0.0 0.0] [0.0 0.0 4.0] 4 4 [0.0 1.0 0.0] (p \ [(p 0) (3.0 + p 2)]) -1 [0.5 1.0 0.25]))
   cd (mesh-lamp fl3 {'at [[-2.0 1.0 -2.0]] 'c [0.2 0.7 0.4] 'r 2.0}) cu (mesh-lamp fl3 {'at [[0.0 1.0 0.0]] 'c [1.0 0.5 0.3] 'r 1.5})
   b6 (mesh-lamps! fl3 [0.1 0.2 0.3] [cu far cd] [1.0 1.0 1.0] 1.0) sl (mesh-lamp-slots fl3) ln (fl3 'n)
   tint (j \ fl3 'cols (8 + j))
   slot (k \ j \ c \ tint j * c j = peep (sl 2) (iota ln * 24 + 3 * k + j) 9.0)
   bare (j \ peep (sl 0) (fl3 'live 'ix + 5 + j) 9.0 = peep (tint j * [0.1 0.2 0.3] j) (fl3 'live 'ix // 8) 8.0)
 (test (map shape pc = [[4 8] [2 4] [1 2]]) (peep (pc 1) [0 0] 0 = 16711680) (peep (pc 1) [0 3] 0 = 255)
       (map shape r2 = [[2 2] [1 1]]) (peep (r2 0) [1 1] 0 = -1) (peep (r2 0) [0 1] 0 = 65280) (peep (r1 0) [0 0] 0 = 5592405)
       (up? sa) (up? sb)
       (amax (ch 0) = peep (ch 0) mid 0.0) (0.9 < peep (ch 0) mid 0.0) (peep (ch 0) 0 1.0 = 0.0)
       (amax (away 0) = 0.0) (peep (short 0) 6 1.0 = 0.0) (0.0 < peep (ch 0) 6 0.0)
       (peep (kept 0) 14 1.0 = 0.0) (0.0 < peep (ch 0) 14 0.0) (peep (kept 0) mid 0.0 = peep (ch 0) mid 0.0)
       (far = [0.0 0.0 0.0]) (all id (both 1 = 1.0 + ch 1 + ch 1))
       (peep (lm 0) (mid * 8 + 5) 0.0 = 2.0 * peep (ch 0) mid 0.0) (peep (lm 0) (mid * 8) 1.0 = 0.0)
       (amin (peep (sh 0) (iota 25 * 8 + 6) 0.0) = 0.5)
       (amax (texs (sh 1)) = -1) (amax (texs (gl 1)) = -2) (gl 0 = sh 0)
       (c1 = peep (lm 0) (mid * 8 + 5) 0.0 / 2.0) (peep (b2 0) (mid * 8 + 5) 0.0 = 3.0 * c1)
       (b2 0 == b1 0) (lm 0 = mesh-lamps fl [0.0 0.0 0.0] [ch] [2.0] 1.0 0)
       (l4 = [1.0]) (c4 = c3) (k4 = [1.0]) (mesh-lit-ks fl [2.0] = [2.0])
       (c5 = 2.0 * c3)
       (#(b6 0) = 8 * ln) (all (k \ all id (fl3 'cols k = peep (b6 0) (iota ln * 8 + k) 9.0)) ^5)
       (all (j \ all id (tint j * ([0.1 0.2 0.3] j + cu j + far j + cd j) = peep (b6 0) (iota ln * 8 + 5 + j) 9.0)) ^3)
       (sl 1 = [0 2 0 0 0 0 0 0]) (#(sl 2) = 24 * ln) (0 < #(fl3 'live 'ix) < ln)
       (all (j \ all id (slot 0 j cu) && all id (slot 1 j cd) && all id (bare j) && amax (cu j) > 0.0 && amax (cd j) > 0.0) ^3)
       (amax (peep (sl 2) (iota (18 * ln) // 18 * 24 + 6 + iota (18 * ln) % 18) 1.0) = 0.0)))
; --- batches: each starts with no texture, whatever the batch before it last used
(: W 40 H 24 white [1.0 1.0 1.0]
   v (mesh-view W H [0.0 0.0 0.0] 0.0 0.0 1.4 0.1 100.0)
   grey (mesh-tex 4 (\ x y [0.25 0.25 0.25]))
   far (mesh-bake (mesh-pack (mesh-box [0.0 0.0 9.0] [4.0 4.0 0.1] 0.0 0 white 1.0)) {'sun [0.0 1.0 0.0] 'amb [1.0 1.0 1.0] 'sunk 0.0 'sunc [0.0 0.0 0.0]} mesh-open 1.0)
   near (mesh-shine (mesh-pack (mesh-box [0.0 0.0 5.0] [0.5 0.5 0.1] 0.0 -1 white 1.0)) 1.0)
   f (mesh-frame v [[(far 0) (near 0)] [(far 1) (near 1)]] [grey] [0 0 0 0.0 0.0] 0 0.0 7)
 (test (peep f (12 * W + 20) 0 = 16777215) (peep f (2 * W + 2) 0 != 16777215)))
; a mesh as a .glb and back: the same triangles, its corners, normals and colours within a
; float's reach; a node's place laid on, its x the other way; a text that is no glb is nothing
(: gm (mesh-box [0.5 1.0 2.0] [0.5 0.25 1.0] 0.3 -1 [0.9 0.2 0.1] 1.0)
   g (mesh-glb-of gm "box") gb (mesh-glb g)
   (le v) (string [(v & 255) (v >> 8 & 255) (v >> 16 & 255) (v >> 24 & 255)])
   (u32 s i) (s i | s (i + 1) << 8 | s (i + 2) << 16 | s (i + 3) << 24)
   jl (u32 g 12) j (json-read (snip g 20 (20 + jl)) 1)
   _ (pins (j "nodes" 0) "translation" [1.0 2.0 3.0] "scale" [2.0 2.0 2.0])
   j2 (json-show j) jp (j2 + string (map (_ \ 32) ^((4 - #j2 % 4) % 4))) bin (snip g (20 + jl) #g)
   gt (mesh-glb ("glTF" + le 2 + le (20 + #jp + #bin) + le #jp + "JSON" + jp + bin))
   (gd a b) (foldl max 0.0 (map (k \ abs (a k - b k)) [0 1 2 5 6 7 8 9 10]))
   (moved a b) (abs (b 0 - (2.0 * a 0 - 1.0)) < 1e-5 && abs (b 1 - (2.0 * a 1 + 2.0)) < 1e-5 && abs (b 2 - (2.0 * a 2 + 3.0)) < 1e-5)
 (test (#(gm 0) = #(gb 0)) (gb 1 = gm 1) (foldl max 0.0 (map (i \ gd (gm 0 i) (gb 0 i)) ^#(gm 0)) < 1e-6)
       (all (i \ moved (gm 0 i) (gt 0 i)) ^#(gm 0)) (gt 1 = gm 1)
       (mesh-glb "glTF" = ()) (mesh-glb (snip g 0 100) = ())
       ; ..its corners in two bytes each, and one triangle's six padded to a word
       (j "accessors" 3 "componentType" = 5123) (: m1 [(gm 0) [(gm 1 0)]] g1 (mesh-glb-of m1 "one") (#g1 % 4 = 0 && mesh-glb g1 1 = m1 1))))
;; the sky asked every 4 pixels is fixed to the sky: looking up and turned, each direction
;; seen both ways shows the same, but for where the pixels fall across a cloud's edge
(: nw (1.0 * 1790812800 + 12.0 * 3600.0) nq (sky-rest 20727 43200.0) wq (pin (sky-weather 1) 'base (nw - nq)) lq (sky-light (sky-sun nw 0.0 0.65) wq nq)
   (sky v) (mesh-frame v [[] []] () [0 0 0 0.0 0.0] 8 0.0 (mesh-sky (sky-stars nq 0.0 0.65) lq wq [0.0 0.0 0.0] nq 0.0 4 ()))
   va (mesh-view 160 100 [0.0 0.0 0.0] 0.0 0.7 1.5 0.1 100.0) vb (mesh-view 160 100 [0.0 0.0 0.0] 0.35 0.7 1.5 0.1 100.0)
   fa (sky va) fb (sky vb) ix (iota (160 * 100)) d (mesh-dirs va ix) sp (mesh-spot vb (d 0) (d 1) (d 2))
   both (iota (sp >= 0)) a (peep fa (peep ix both 0) 0) b (peep fb (peep sp both 0) 0)
   gap (+(map (k \ norm ((a >> k & 255) - (b >> k & 255))) [0 8 16]) / (3.0 * #both))
 (test (#both > 8000) (gap < 0.04)))
;; ..and its mesh for a gpu names no corner it lacks, cut and fanned quads and all, or the
;; gpu's helper refuses it
(: _ (setenv "LORE_SKY_PX" "0") wq (sky-weather 1) nq (1.0 * 1790812800 + 12.0 * 3600.0) lq (sky-light (sky-sun nq 0.0 0.65) wq nq)
   v (mesh-view 640 400 [0.0 0.0 0.0] 0.35 0.3 1.5 0.1 100.0)
   m (mesh-sky (sky-stars nq 0.0 0.65) lq wq [0.0 0.0 0.0] nq 0.0 4 {} 2 0 v) nv (#(m 0) // 11)
   t (m 1) J (iota (#t // 4)) (c k) (t (4 * J + k)) _ (setenv "LORE_SKY_PX" "1")
 (test (nv > 0) (all (k \ 0 <= amin (c k) && amax (c k) < nv) ^3)))
;; ..and seen only through glass, the sky still drawn behind it: a clear pane all round the
;; eye leaves no pixel bare, each the sky's through it
(: nr (1.0 * 1790812800 + 12.0 * 3600.0) wr (sky-weather 1) lr (sky-light (sky-sun nr 0.0 0.65) wr nr)
   wh [1.0 1.0 1.0] pn (mesh-bake (mesh-pack (mesh-lathe [[6.0 -6.0] [6.0 6.0]] 16 -3 wh 1.0)) {'sun [0.0 1.0 0.0] 'amb [0.2 0.2 0.2] 'sunk 1.0 'sunc wh 'expo 1.0} mesh-open 1.0)
   (gl k) (mesh-frame (mesh-view 40 24 [0.0 0.0 0.0] 0.0 0.0 1.4 0.1 100.0) pn [(mesh-tex 4 (\ x y wh))] [0 0 0 0.0 0.0] 8 0.0 (mesh-sky (sky-stars nr 0.0 0.65) lr wr [0.0 0.0 0.0] nr 0.0 k ()))
   g1 (gl 1) g4 (gl 4)
 (test (0 <= amin g1) (0 <= amin g4) (+(map (k \ net (abs ((g1 >> k & 255) - (g4 >> k & 255)))) [0 8 16]) / (3.0 * #g1) < 8.0)))
;; under a light with 'turn the sky is all round: by deep night each way below the eye's
;; horizon shows as its mirror above, but where a cloud is; a star under it is lit
(: nt (1.0 * 1790812800 + 1.0 * 3600.0) wt (sky-weather 0) ltf (sky-light (sky-sun nt 0.0 0.65) wt nt)
   ltt (pin (sky-light (sky-sun nt 0.0 0.65) wt nt) 'turn [[1.0 0.0 0.0] [0.0 1.0 0.0] [0.0 0.0 1.0]])
   n 2000 i (iota n) y (0.1 + 0.8 * (i + 0.5) / n) r (sqrt (1.0 - y * y)) dx (r * cos (i * 2.39996)) dz (r * sin (i * 2.39996))
   (col lt dy) (sky-colour-of lt wt dx dy dz 0.0 0.0 nt)
   (d2 p q) ((p - q) * (p - q)) (same a b) (net (d2 (a 0) (b 0) + d2 (a 1) (b 1) + d2 (a 2) (b 2) < 1e-12) / (1.0 * n))
   ss {'x @(0.6) 'y @(-0.6) 'z @(0.53) 'b @(1.0) 'ph @(0.0) 'tint [1.0 1.0 1.0]}
   (lit lt) (: c (sky-stars! ss [@(0.0) @(0.0) @(0.0)] lt wt 0.0 0.0 nt 0.0 @(0)) (c 0 0))
 (test (0.9 < same (col ltt y) (col ltt (0.0 - y))) (same (col ltf y) (col ltf (0.0 - y)) < 0.1)
       (0.5 < lit ltt)))
;; the air's flicker: a low star's deeper than one overhead, and none under an airless sky
(: tw-nw (1.0 * 1790812800 + 1.0 * 3600.0) (tw-ww q) (pin (sky-weather 0) 'twinkle q) tw-lw (sky-light (sky-sun tw-nw 0.0 0.65) (tw-ww 1.0) tw-nw)
   (tw-one v) (gem-tray [1] [v]) (tw-star y) {'x (tw-one 0.0) 'y (tw-one y) 'z (tw-one (sqrt (1.0 - y * y))) 'b (tw-one 1.0) 'ph (tw-one 0.4) 'tint [1.0 1.0 1.0]}
   (tw-at y q t) (: c (sky-stars! (tw-star y) [@(0.0) @(0.0) @(0.0)] tw-lw (tw-ww q) 0.0 0.0 tw-nw t @(0)) (c 0 0))
   (tw-spread y q) (: vs (map (k \ tw-at y q (0.07 * k)) ^60) (foldl max 0.0 vs - foldl min 9.0 vs))
 (test (0.0 < tw-spread 0.9 1.0) (2.0 * tw-spread 0.9 1.0 < tw-spread 0.12 1.0)
       (tw-spread 0.12 0.0 < 1e-9) (tw-spread 0.9 0.0 < 1e-9) (0.0 < tw-at 0.12 1.0 0.3)))
; a picture on a window's paper at a whole scale: 2 by 1 doubled on 5 by 3, the column and
; row past it black where they held something before
(: P (frame-paint (iota 15 * 0 + 7) 5 1 (cask 60) 5) (wd v) (string [v 0 0 0])
   _ (mesh-paint (gem-tray [2] [1 2]) 2 1 P 5 3)
   (test (string P = foldr (+) "" (map wd [1 1 2 2 0  1 1 2 2 0  0 0 0 0 0]))))
; a far wall's texture behind a near post: what the post leaves shown is drawn as with no post
; there, its level the one the open wall has
(: lt {'sun [0.0 1.0 0.0] 'amb [1.0 1.0 1.0] 'sunk 0.0 'sunc [1.0 1.0 1.0] 'expo 1.0}
   (lit m) (mesh-bake (mesh-pack m) lt mesh-open 1.0)
   W 80 H 48 v (mesh-view W H [0.0 0.0 0.0] 0.0 0.0 1.4 0.1 100.0)
   ck (mesh-tex 16 (\ x y (x % 2 = 0 ? [0.0 0.0 0.0] [1.0 1.0 1.0])))
   wall (mesh-sheet [-30.0 -20.0 20.0] [60.0 0.0 0.0] [0.0 40.0 0.0] 1 1 [0.0 0.0 -1.0] (p \ [(p 0 * 4.0) (p 1 * 4.0)]) 0 [1.0 1.0 1.0])
   post (mesh-box [-0.3 0.0 2.0] [0.25 3.0 0.1] 0.0 -1 [0.0 1.0 0.0] 1.0)
   (draw m) (mesh-frame v (lit m) [ck] [0 0 0 0.0 0.0] 0 0.0 7)
   open (draw wall) hid (draw (mesh-join [post wall])) g (hid (24 * W + 30))
 (test (g = 39168) (#(filter (i \ hid i = g) ^(W * H)) > 400)
       (all (i \ hid i = g || hid i = open i) ^(W * H))))

; a ball over the sheet, the sun overhead: its round shade on the sheet under it, darker there
; and nowhere else; and in a spot about it, gone, the frame as with no ball
(: lt {'sun [0.0 1.0 0.0] 'amb [0.2 0.2 0.2] 'sunk 1.0 'sunc [1.0 1.0 1.0] 'expo 1.0}
   sheet (mesh-grid 4 4 (\ i j [(2.0 * i - 4.0) -1.0 (2.0 * j - 4.0) 0.0 0.0]) -1 [1.0 1.0 1.0])
   shs (mesh-bake-sun (mesh-pack sheet) lt mesh-open 1.0) sv (mesh-sun-view lt [0.0 0.0 0.0] 5.0 5.0)
   mp (mesh-sun-map sv (mesh-bake-sun (mesh-pack (mesh-box [0.0 0.0 0.0] [0.5 0.5 0.5] 0.0 -1 [1.0 1.0 1.0] 1.0)) lt mesh-open 1.0) 64)
   vd (mesh-view 40 24 [0.0 5.0 0.0] 0.0 -1.5 1.4 0.1 100.0)
   ; ..x z taken from the sun's view as x 5 lx and z -5 ly; the ball at 2 -0.3 0, half a metre
   none (map (_ \ 0.0) ^9) ball [1 0.4 0.0 0.06 0.1 0.1] spot [1.0 6.25 0.0 0.0 -2.5 0.0 -6.25 0.0 0.0]
   (fr xs) (mesh-frame vd [(shs 0) (shs 1) [sv mp 0.02 0.0 0.0 xs]] () [0 0 0 0.0 0.0] 0 0.0 7)
   fno (fr (none + [0])) fb (fr (none + ball)) fsp (fr (spot + ball))
   dk (filter (i \ fb i != fno i) ^(40 * 24))
 (test (dk != ()) (all (i \ fb i < fno i) dk) (all (i \ (i % 40) > 20) dk) (all (i \ fsp i = fno i) ^(40 * 24))))

; the pens in C as in love: the 256 palette's, colours over and under 0 to 1, greys, each
; dither; and 24-bit ones off a frame's words, a bare pixel's -1 among them
(: n 4000 (fr x) (x - floor x) i (iota n)
   c [(fr (i * 0.6180339) * 1.4 - 0.2) (fr (i * 0.4142135) * 1.4 - 0.2) (fr (i * 0.7320508) * 1.4 - 0.2)]
   gr (fr (i * 0.3819660)) g3 [gr gr (gr + 0.01)] bay (view-bayer 80 50)
   (test (all id (view-cube-pens c bay = cube-pens-l c bay)) (all id (view-cube-pens c 0.5 = cube-pens-l c 0.5))
         (all id (view-cube-pens g3 bay = cube-pens-l g3 bay))
         (: fr (i * 2654435761 % 16777216 - (i % 7 = 0)) (all id (view-deep-frame-pens fr = view-deep-pens (mesh-flat fr))))
         (all id (view-cube-pens [(i % 2) (i % 3 * 0.0) (i * 0.0)] bay = cube-pens-l [(i % 2) (i % 3 * 0.0) (i * 0.0)] bay))))
; ..and the 24-bit text in C as in love: runs of one pen, either half alone changing, a band's
; ascii over a row and one past its edge, an odd height, and a band of more than ascii left to love
(: w 37 h 11 i (iota (w * h)) px (i * 7919 % 9 // 3 * 70001 % 262144)
   bs {1 [3 "hud 12:00" 5 262143] 4 [30 "past the edge" 0 4095]} bu {2 [1 "café" 1 2]}
   (test (view-deep-frame w h px {} = view-deep-frame-l w h px {}) (view-deep-frame w h px bs = view-deep-frame-l w h px bs)
         (view-deep-frame w h px bu = view-deep-frame-l w h px bu)
         (deep-text w h px (map (y \ bs y) ^(h // 2)) = view-deep-frame-l w h px bs)
         (deep-text w h px (map (y \ bu y) ^(h // 2)) = ()) (deep-text w h (i * 1.0) [] = ())))
; ..and glows laid in C as in love: plain glows, tints past 33554431, a lit pixel among them,
; colours one word or a tray, and indices off the frame left to love
(: n 3000 i (iota n) f (i * 2654435761 % 100663296 - 67108864) t (i * 40503 % 16777216)
   S (iota (f < 0)) s (S * 69069 % 16777216) G (peep f S 0 @ F ((F < 0) * (-1 - F)))
   (test (all id (glow-into t f S s = pin t S (mesh-glowed s G))) (all id (glow-into f f S 1193046 = pin f S (mesh-glowed (S * 0 + 1193046) G)))
         (all id (glow-into t f (iota 9) 4660 = pin t (iota 9) (mesh-glowed (iota 9 * 0 + 4660) (peep f (iota 9) 0 @ F ((F < 0) * (-1 - F))))))
         (glow-into t f (abut [S (gem-tray [1] [n])]) s = ()) (glow-into t f S 0.5 = ())))
; ..and the sky's pixels in C as in love: their directions through a turned and tilted eye,
; their tone as words, and stars found among them by search
(: v (mesh-eye 97 61 [1.0 1.6 -2.0] 0.7 0.3 0.1 1.1 0.05 100.0) w (v 'w) h (v 'h) n (w * h)
   ix (iota ((iota n * 7 % 5) < 2)) foc (w / 2.0 / tan (v 'fov / 2.0)) r (v 'r) u (v 'u) f (v 'f)
   U ((ix % w + 0.5 - w / 2.0) / foc) V ((h / 2.0 - (ix // w + 0.5)) / foc)
   x (f 0 + U * r 0 + V * u 0) y (f 1 + U * r 1 + V * u 1) z (f 2 + U * r 2 + V * u 2) l (sqrt (2 x + 2 y + 2 z))
   d (mesh-dirs v ix) c [(ix * 0.0013) (ix % 17 * 0.11) (ix % 5 * 0.7 - 0.2)]
   (q j) (int (min 1.0 (max 0.0 (1.0 - exp -(2.1 * c j))) * 255.0 + 0.5))   ; vec's sat
   sp (iota 200 * 37 - 900 @ t (int t))
   (test (all id (d 0 = x / l)) (all id (d 1 = y / l)) (all id (d 2 = z / l))
         (all id (tone-words 2.1 c = ((q 0 << 16) | (q 1 << 8) | q 2)))
         (all id (rank-in ix sp = peep (pin (iota n * 0 - 1) ix (iota #ix)) sp -1)) (rank-in (rev ix) sp = ())))
(test_fin ())
(puts "mesh: ok\n")
