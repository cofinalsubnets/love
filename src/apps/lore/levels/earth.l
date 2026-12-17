; `love play src/apps/lore/levels/earth.l`, and `love play edit` the same
(borrow scenery)
(borrow vec mesh horn (lore lace) (world fps eye-h eye-at go! placed feat-tex mine in-plan frame-at))   ; for the herald, the grav shafts, the hums

; the textures, their layers listed at the top of src/apps/lore/swatch.l. (tiles n m a b
; grout): square tiles, two a side in n texels m metres across, a and b by turns, in grout
(: (tiles n m a b grout) (: h (n // 2) (texture n n m [['fill a] ['checker h h b] ['noise 5 0.1] ['grid h h 1 grout]])))
; ..(octagons n m a b grout): octagons of a, one in n texels m metres across, and between
; their corners small squares of b, in grout
(: (octagons n m a b grout) (: N (1.0 * n) c (0.2 * N) g 1.0 d (c - 1.5)
     (texture n n m [['fill grout]
                     ['poly 0 0 d 0 0 d b] ['poly N 0 N d (N - d) 0 b] ['poly 0 N 0 (N - d) d N b] ['poly N N (N - d) N N (N - d) b]
                     ['poly c g (N - c) g (N - g) c (N - g) (N - c) (N - c) (N - g) c (N - g) g (N - c) g c a]
                     '(fbm 6 3 0.12) '(stain 16 3 0.3 0.4 (shade 0.9)) '(relief 1.5 2 0.1)])))
; ..the floor: light octagons half a metre across, dark squares between
(: hallfloor (octagons 32 0.5 '(rgb 0.34 0.34 0.36) '(rgb 0.22 0.23 0.25) 0.12))
; ..and the door: brushed steel in plates, a seam down the middle, a hazard band at its foot
(: steel (texture 64 128 1
          '((fill (rgb 0.5 0.52 0.56))
            (noise 30 0.77 0.08)
            (cols 30 34 0.2)
            (grid 0 32 1 0.25)
            (within 0 112 64 128
              (fill 0.08)
              (stripes 16 8 -1 (rgb 0.85 0.65 0.08))))))

;; ..the track: two rails on sleepers over ballast, along x, either side of the car's middle
; at z -5.94, the tile 4 m across z
(: rails (texture 32 128 1
           '((fill (rgb 0.2 0.19 0.18)) (noise 2 0.45)
             (within 0 26 32 106 (cols 4 12 (rgb 0.24 0.18 0.13)) (cols 20 28 (rgb 0.24 0.18 0.13)) (noise 3 1 0.3))
             (rows 41 45 (rgb 0.32 0.33 0.35)) (rows 87 91 (rgb 0.32 0.33 0.35))
             (rows 42 44 (rgb 0.62 0.63 0.66)) (rows 88 90 (rgb 0.62 0.63 0.66)))))
; ..the platform's floor: a grate of steel bars over the dark
(: grate (texture 64 64 1
          '((fill (rgb 0.03 0.03 0.04))
            (grid 16 16 4 (rgb 0.46 0.47 0.5))
            (grid 64 64 2 (rgb 0.3 0.31 0.33))
            (noise 6 0.2))))
; ..the car: pale steel, a red line along it under its glass and a dark skirt
(: carbody (texture 64 64 2.3
            '((fill (rgb 0.72 0.74 0.76))
              (noise 20 0.6 0.04) (fbm 16 3 0.06)
              (rows 46 49 (rgb 0.6 0.08 0.06))
              (rows 60 64 (rgb 0.2 0.21 0.23))
              (cols 0 1 0.35))))
;; ..glass, faintly green, smeared
(: glass (texture 64 64 2
          '((fill (rgb 0.6 0.74 0.7))
            (noise 24 8 0.12)
            (patches 10 0.2 (shade 1.08)))))
;; ..the bins: pale blue steel, and their sign, a figure dropping litter in a ring
(: binmetal (texture 32 64 0.6
             '((fill (rgb 0.62 0.67 0.74))
               (noise 12 0.5 0.07))))
(: binsign (fine 4 (texture 64 64 0.3
            '((fill hole)
              (disc 32 32 30 (grey 0.92)) (disc 32 32 26 hole)
              (disc 25 17 4 (grey 0.92))
              (rect 21 22 29 39 (grey 0.92)) (rect 28 24 38 28 (grey 0.92))
              (rect 21 39 24 51 (grey 0.92)) (rect 26 39 29 51 (grey 0.92))
              (rect 36 37 46 39 (grey 0.92)) (rect 37 39 45 51 (grey 0.92))
              (disc 39 32 2 (grey 0.92))))))
; ..the street: paving slabs a metre square, worn, in pale joints
(: paving (texture 64 64 2
           '((fill (rgb 0.29 0.29 0.3))
             (checker 32 32 (rgb 0.26 0.26 0.27))
             (fbm 8 4 0.18) (stain 16 3 0.3 0.3 (shade 0.85)) (relief 1.5 2 0.12)
             (grid 32 32 1 (rgb 0.36 0.36 0.37)))))
; ..the buildings: concrete storeys four metres, a band of dark glass along each
(: facade (texture 64 64 4
           '((fill (rgb 0.31 0.31 0.32))
             (fbm 16 4 0.2) (stain 16 3 0.35 0.3 (shade 0.8)) (relief 1.5 2 0.12)
             (within 0 18 64 44
               (fill (rgb 0.02 0.025 0.035)) (fbm 8 3 0.4)
               (cols 0 4 (rgb 0.26 0.26 0.27)) (cols 30 34 (rgb 0.26 0.26 0.27)) (cols 62 64 (rgb 0.26 0.26 0.27))
               (fbm 16 3 0.15))
             (rows 18 19 (rgb 0.12 0.12 0.13))
             (rows 44 46 (rgb 0.4 0.4 0.41)) (rows 46 47 (rgb 0.15 0.15 0.16)))))
;; the street and the recruitment office
; ..the road: steel plates, studded, in dark seams
(: roadmetal (texture 64 64 2
              '((fill (rgb 0.32 0.33 0.35)) (noise 20 0.6 0.08) (fbm 8 4 0.15)
                (dots 8 8 1.2 (shade 1.3))
                (stain 16 3 0.3 0.3 (shade 0.82)) (relief 1.5 2 0.1)
                (grid 32 32 1 (rgb 0.1 0.1 0.11)))))
(: kerb (texture 32 32 1 '((fill (rgb 0.36 0.36 0.36)) (noise 4 0.1) (grid 32 0 1 0.4))))
; ..the short street's half court, painted on the plates five centimetres a texel from its
; baseline at the top: faded red, the key blue, white lines, and the paint worn through
(: courtred '(rgb 0.42 0.16 0.12))
(: courtblue '(rgb 0.14 0.22 0.42))
(: courtline '(grey 0.82))
(: court (fine 4 (texture 220 320 11
          ['(fill hole) ['rect 0 0 220 280 courtred]
           ['disc 110 31.5 136 courtline] ['disc 110 31.5 135 courtred]
           ['disc 110 116 37 courtline] ['disc 110 116 36 courtred]
           ['rect 61 0 159 116 courtblue]
           ['within 0 32 220 116 ['disc 110 31.5 26 courtline] ['disc 110 31.5 25 courtblue]]
           ['disc 110 280 37 courtline] ['within 0 0 220 280 ['disc 110 280 36 courtred]] ['within 0 280 220 320 ['disc 110 280 36 'hole]]
           ['rect 0 0 220 1 courtline] ['rect 0 0 1 280 courtline] ['rect 219 0 220 280 courtline] ['rect 0 279 220 280 courtline]
           ['rect 61 0 62 116 courtline] ['rect 158 0 159 116 courtline] ['rect 61 115 159 116 courtline]
           '(noise 6 0.15) '(patches 5 0.1 hole)])))
; ..its backboard: weathered white, a black edge and the box over the rim
(: boardface (fine 4 (texture 72 42 1.8
              '((fill hole) (rect 0 0 72 2 (grey 0.08)) (rect 0 40 72 42 (grey 0.08)) (rect 0 0 2 42 (grey 0.08)) (rect 70 0 72 42 (grey 0.08))
                (rect 24 18 48 20 (grey 0.08)) (rect 24 18 26 36 (grey 0.08)) (rect 46 18 48 36 (grey 0.08)) (rect 24 34 48 36 (grey 0.08))))))
(: boardwhite (texture 16 16 1 '((fill (grey 0.86)) (noise 5 0.12) (patches 4 0.2 (shade 0.85)))))
(: rimorange (texture 8 8 1 '((fill (rgb 0.85 0.32 0.06)) (noise 3 0.2))))
(: netcord (texture 16 16 0.3 '((fill hole) (grid 8 8 1 (grey 0.9)))))
; ..a hoop on the wall facing south at z w, the rim's middle x and 3.05 over the floor at y:
; a board on two arms, the rim on a short bracket, and a net hanging from it
(: (hoop x y w) (: r 0.225 rz (w - 1.975) ry (y + 3.05) (a k) (3.14159265 * k / 8.0) (rp k) [(x + r * sin (a k)) ry (rz + r * cos (a k))]
     [(skin {'all boardwhite} (solid (box [(x - 0.9) (y + 2.9) (w - 1.6)] [(x + 0.9) (y + 3.95) (w - 1.57)])))
      (decal [x (y + 3.425) (w - 1.605)] [0 0 -1] [0 1 0] 1.8 1.05 boardface)
      (map (d \ rod [(x + d) (y + 3.7) w] [(x + d) (y + 3.7) (w - 1.57)] 0.03 6 darkmetal) [-0.5 0.5])
      (map (d \ rod [(x + d) (y + 2.4) w] [(x + d) (y + 3.6) (w - 1.57)] 0.03 6 darkmetal) [-0.5 0.5])
      (rod [x ry (w - 1.6)] [x ry (rz + r)] 0.02 6 rimorange)
      (map (k \ rod (rp k) (rp (k + 1)) 0.01 6 rimorange) ^16)
      (drape netcord (map (j \ (: q (r - 0.07 * j / 3.0) h (ry - 0.42 * j / 3.0)
                                  (map (k \ [(x + q * sin (a k)) h (rz + q * cos (a k))]) ^17)))
                          ^4))]))
; ..the office: poured concrete, its storeys four and a half metres, a dark joint between
(: unnwall (texture 64 64 4.5
            '((fill (rgb 0.37 0.36 0.35)) (fbm 16 4 0.2) (stain 16 3 0.35 0.3 (shade 0.85)) (fbm 2 2 0.06) (relief 1.5 2 0.12)
              (rows 0 2 (rgb 0.2 0.2 0.21)))))
; ..poured concrete, smooth, stained broadly, a pour's line every three metres and the
; form ties' holes in rows between
(: concrete (texture 128 128 6
             '((fill (rgb 0.37 0.36 0.35)) (fbm 32 4 0.2) (stain 32 4 0.35 0.3 (shade 0.84)) (fbm 2 2 0.06) (relief 1.5 2 0.12)
               (rows 0 1 (shade 0.88)) (rows 64 65 (shade 0.88)) (dots 42.667 16 0.8 (shade 0.6)))))
; ..its doors: two leaves of blued steel, each a raised plate with its corners cut, a dark
; seam between, blue lights in the frame, a hazard band at the foot
(: unndoor (fine 4 (texture 64 56 3.4
            '((fill (rgb 0.42 0.45 0.5)) (noise 20 0.6 0.06)
              (poly 7 6 25 6 29 10 29 44 25 48 7 48 3 44 3 10 (shade 1.18))
              (poly 39 6 57 6 61 10 61 44 57 48 39 48 35 44 35 10 (shade 1.18))
              (rows 26 28 (shade 0.6))
              (rows 0 2 0.12) (cols 0 2 0.12) (cols 62 64 0.12)
              (cols 31 33 0.06)
              (rect 0 18 2 36 (rgb 0.3 0.75 1)) (rect 62 18 64 36 (rgb 0.3 0.75 1))
              (within 0 50 64 56 (fill 0.1) (stripes 8 4 -1 (rgb 0.85 0.65 0.1)))))))
; ..and its banner: on black, two red hands raised side by side, palms facing, fingers up,
; and over them the three stars they have let go, a triangle pointing down; UNN across
; the wrists
(: (star cx cy r c) ('poly . catmap (k \ (: a (3.14159265 * (k / 5.0 + 0.5)) q (k % 2 @ 0 r (0.4 * r))
                                             [(cx + q * cos a) (cy + q * sin a)]))
                                      ^10
                         + [c]))
; ..a hand seen from its thumb's side, its wrist at x y, its palm toward s: the forearm
; upright, the hand's edge from the back of it round the fingers' tips to the palm, the
; thumb in front with its nail
(: (hand x y s c nail) (: (part k ps) ('poly . catmap (p \ [(x + s * p 0) (y + p 1)]) ps + [k])
                          [(part c [[-4 0] [4 0] [4.5 40] [-4.5 40]])
                           (part c [[5 0] [6.5 -12] [6.5 -24] [5 -33] [2 -38] [-1.5 -37] [-3.5 -32] [-3 -26] [-1.5 -21] [-2 -16] [-4.5 -8] [-4.5 0]])
                           (part c [[-4.5 -2] [-6 -8] [-6.8 -16] [-6.3 -24] [-4 -24.5] [-3.2 -17] [-2.5 -10]])
                           (part nail [[-3.8 -19] [-6.1 -19] [-5.9 -23.4] [-4.2 -23.7]])
                           (part '(shade 0.6) [[-1.5 -21] [2 -33] [2.8 -33] [-0.6 -21]])]))
(: red '(rgb 0.78 0.07 0.05))
(: pink '(rgb 0.95 0.45 0.4))
(: white '(grey 0.95))
(: unnbanner (fine 4 (texture 96 128 3.6
              (cats ['((fill (rgb 0.025 0.025 0.03)) (noise 30 0.1))
                     [(star 34 36 9 white) (star 62 36 9 white) (star 48 56 9 white)]
                     (hand 39 100 -1 red pink) (hand 57 100 1 red pink)
                     '((rect 23 100 27 114 (grey 0.95)) (rect 33 100 37 114 (grey 0.95)) (rect 23 110 37 114 (grey 0.95))
                       (rect 41 100 45 114 (grey 0.95)) (rect 51 100 55 114 (grey 0.95)) (poly 41 100 45 100 55 114 51 114 (grey 0.95))
                       (rect 59 100 63 114 (grey 0.95)) (rect 69 100 73 114 (grey 0.95)) (poly 59 100 63 100 73 114 69 114 (grey 0.95)))]))))

;; the corner shop and the advertisements
; ..the shop's grimed render, its sign's dark steel
(: grime (texture 32 32 2 '((fill (rgb 0.3 0.28 0.27)) (fbm 8 4 0.2) (stain 8 3 0.35 0.35 (shade 0.8)) (fbm 2 2 0.06) (relief 1.5 2 0.12)
                            (rows 0 1 0.12))))
(: darkmetal (texture 16 16 1 '((fill (rgb 0.08 0.08 0.09)) (noise 4 0.3))))
; ..its sign: the shop's name, its last two small across under the four
; before them, down the middle; both faces the same but that f takes its 天
(: (shopsign x s f) [(f (neon [x 17.95 21.35] [s 0 0] 0.85 "天" (rgb 1 0.2 0.55)))
                   (neon [x 16.85 21.35] [s 0 0] 0.85 "然" (rgb 1 0.2 0.55))
                   (neon [x 15.75 21.35] [s 0 0] 0.85 "食" (rgb 1 0.2 0.55))
                   (neon [x 14.65 21.35] [s 0 0] 0.85 "品" (rgb 1 0.2 0.55))
                   (neon [x 13.75 21.35] [s 0 0] 0.55 "中心" (rgb 0.3 0.85 1))])
; ..the board a security monitor: what the eye saw a frame before, framed as a camera's
; picture is, its brackets and the hour stamped on it in a pixel font three by
; five, s texels a dot. before the first frame, no signal
(: dots {48 "111101101101111" 49 "010110010010111" 50 "111001111100111" 51 "111001111001111" 52 "101101111001001"
         53 "111100111001111" 54 "111100111101111" 55 "111001001001001" 56 "111101111101111" 57 "111101111001111"
         65 "010101111101101" 67 "111100100100111" 69 "111100111100111" 71 "111100101101111" 73 "111010010010111"
         76 "100100100100111" 77 "101111111101101" 78 "110101101101101" 79 "111101101101111" 82 "110101110101101"
         83 "111100111001111" 80 "110101110100100" 89 "101101010010010" 58 "000010000010000" 45 "000000111000000"})
(: (type x y s text c) (catmap (k \ (: g (peep dots (text k) "")
                                    (catmap (i \ (g i = 49 ? [['rect (x + (4 * k + i % 3) * s) (y + (i // 3) * s) (x + (4 * k + i % 3 + 1) * s) (y + (i // 3 + 1) * s) c]] ()))
                                            ^#g)))
                         ^#text))
(: camwhite '(grey 0.92))
(: (corner x y dx dy) [['rect (min x (x + 18 * dx)) (min y (y + 2 * dy)) (max x (x + 18 * dx)) (max y (y + 2 * dy)) camwhite]
                       ['rect (min x (x + 2 * dx)) (min y (y + 12 * dy)) (max x (x + 2 * dx)) (max y (y + 12 * dy)) camwhite]])
(: camover (texture 192 104 13
                  ([['fill 'hole]] + corner 6 6 1 1 + corner 186 6 -1 1 + corner 6 98 1 -1 + corner 186 98 -1 -1)))
(: nosignal ([['fill '(rgb 0.2 0.23 0.26)] ['noise 2 0.25]] + type 60 46 2 "NO SIGNAL" '(grey 0.75)))
(: streetcam (texture 192 104 13 (nosignal + [['view 'eye] ['gain] ['scan] ['cycle [camover] 1] ['clock [120 12] 2 dots (rgb 0.92 0.92 0.92)]])))
; ..a black board, a radio mast on it in neon green: two legs braced across and crossed, a
; mast and its tip
(: admast (fine 4 (texture 128 128 9
           '((fill (rgb 0.02 0.02 0.025))
             (poly 44 88 50 88 63 40 60 40 (rgb 0.35 1 0.35)) (poly 78 88 84 88 68 40 65 40 (rgb 0.35 1 0.35))
             (rect 52 76 76 79 (rgb 0.35 1 0.35)) (rect 56 64 72 67 (rgb 0.35 1 0.35)) (rect 59 52 69 55 (rgb 0.35 1 0.35))
             (poly 56 67 59 67 74 76 71 76 (rgb 0.35 1 0.35)) (poly 70 67 73 67 57 76 54 76 (rgb 0.35 1 0.35))
             (poly 60 55 62.4 55 70.4 64 68 64 (rgb 0.35 1 0.35)) (poly 67.6 55 70 55 60 64 57.6 64 (rgb 0.35 1 0.35))
             (rect 62.6 24 65.4 40 (rgb 0.35 1 0.35)) (disc 64 24 3.2 (rgb 0.8 1 0.8)) (rect 36 88 92 91 (rgb 0.35 1 0.35))))))
; ..the spinner's four faces, each painted afresh every frame from its texels' places and
; the time: 80 by 56 texels, their middle 40 28. a colour packed from three of 0 to 1
(: (packed r g b) (: (ch v) (max 0 (min 255 (int (v * 255.0)))) ((ch r << 16) | (ch g << 8) | ch b)))
; ..plasma: four waves summed, one of them rings round a wandering middle, through a palette
(: plasma-pal (: a (iota 256 * (pi / 128.0)) (packed (0.5 + 0.5 * sin a) (0.5 + 0.5 * sin (a + 2.1)) (0.5 + 0.5 * sin (a + 4.2)))))
(: (plasma X Y t) (: x (X * 0.11) y (Y * 0.11) cx (4.4 + 2.5 * sin (0.37 * t)) cy (3.1 + 1.8 * cos (0.29 * t))
   v (sin (x + t) + sin (1.3 * y - 0.9 * t) + sin (0.6 * (x + y) + 0.7 * t) + sin (1.4 * sqrt ((x - cx) ** 2 + (y - cy) ** 2) - 1.6 * t))
   (plasma-pal (int ((v + 4.0) * 32.0) % 256))))
; ..a tunnel flown down: each texel's way in and way round a checker, dark at the far end
(: (tunnel X Y t) (: dx (X - 40.0) dy (Y - 28.0) d (sqrt (dx * dx + dy * dy) + 0.5)
   u (int (700.0 / d + 24.0 * t)) v (int (atan2 dy dx * (32.0 / pi) + 3.0 * t))
   k (((u >> 3) ^ (v >> 2)) & 1) f (min 1.0 (d / 30.0))
   (packed (f * (0.2 + 0.7 * k)) (f * (0.15 + 0.25 * k)) (f * (0.95 - 0.5 * k)))))
; ..a checker turned and zoomed, shaded along its rows
(: (roto X Y t) (: a (0.4 * t) s (1.2 + 0.8 * sin (0.5 * t)) x (X - 40.0) y (Y - 28.0)
   u ((x * cos a - y * sin a) * s + 30.0 * t) v ((x * sin a + y * cos a) * s)
   k ((floor (u / 10.0) + floor (v / 10.0)) & 1) g (0.5 + 0.5 * sin (0.06 * u))
   (packed (0.95 * k + 0.1 * g) (0.25 + 0.55 * k * g) (0.35 + 0.6 * (1 - k) * g))))
; ..bars of copper rising and falling over a dark sky, each wavering along
(: bar-cs [[1.0 0.25 0.2] [1.0 0.7 0.15] [0.3 1.0 0.35] [0.2 0.6 1.0] [0.8 0.3 1.0]])
(: (copper X Y t) (: y (Y * 1.0) w (2.5 * sin (X * 0.1 + 2.0 * t))
   (bar k) (: c (bar-cs k) b (max 0.0 (1.0 - abs (y - 28.0 - 21.0 * sin (1.7 * t + 0.75 * k) - w) / 3.5)) (j \ b * c j))
   bs (map bar ^5) (sum j) (foldl (\ a b (a + b j)) (y * 0.0) bs)
   (packed (sum 0 + 0.03) (sum 1 + 0.03) (sum 2 + 0.08 + y / 280.0))))
(: (spin-face f l) (texture 80 56 5 [l ['paint f]]))
(: spins [(spin-face plasma '(fill (rgb 0.6 0.4 0.6))) (spin-face tunnel '(fill (rgb 0.35 0.2 0.6)))
          (spin-face roto '(fill (rgb 0.6 0.45 0.4))) (spin-face copper '(fill (rgb 0.3 0.25 0.3)))])
; ..a nest of aerials on a roof at y, each mast [dx dz h] up from x z: a bar across near its
; top, every other one a second lower and turned, a red beacon at each tip flashing at a
; pace and a step of its own, thrown from where it stands, and a blue light at the end of
; every other top bar. none lights anything: from the street they are points of colour over
; the parapet
(: (jit a b) (: s (43758.5453 * sin (12.9898 * a + 78.233 * b)) (abs (s - int s))))
(: (aerials x y z ms) (: (mast i m) (: px (x + m 0) pz (z + m 1) h (m 2) t (y + h) per (1.3 + 0.7 * jit px pz)
      (bar f l ax) (: b (y + f * h) (rod [(px - l * (1 - ax)) b (pz - l * ax)] [(px + l * (1 - ax)) b (pz + l * ax)] 0.025 4 mastgrey))
      [(rod [px y pz] [px t pz] 0.055 4 mastgrey) (bar 0.88 0.45 (i % 2))
       (i % 2 = 0 ? [(bar 0.6 0.7 1)] [(unlit (bulb [(px + 0.45 * (1 - i % 2)) (y + 0.88 * h) (pz + 0.45 * (i % 2))] (rgb 0.15 0.35 1)))])
       (ripple per 0.3 (per * jit pz px) (unlit (bulb [px (t + 0.06) pz] (rgb 1 0.08 0.04))))])
   (map (i \ mast i (ms i)) ^#ms)))
; ..the street sweeper: yellow paint scuffed, a dark cab, the drums' worn
; steel, and caution bars; the garage it came out of, ribbed, a bar of the same at its top
; and its foot
(: sweepyellow (texture 32 32 1.5 '((fill (rgb 0.86 0.64 0.06)) (fbm 8 3 0.12) (stain 8 3 0.25 0.3 (shade 0.75)) (grid 32 0 1 (shade 0.5)))))
(: cabglass (texture 32 32 1 '((fill (rgb 0.04 0.07 0.1)) (noise 8 0.3) (rows 0 4 (rgb 0.36 0.37 0.39)))))
(: drumsteel (texture 32 32 1 '((fill (rgb 0.22 0.22 0.23)) (noise 3 12 0.35) (cols 0 2 (shade 0.5)))))
(: grille (texture 32 8 1 '((fill (grey 0.05)) (cols 0 2 (rgb 0.86 0.64 0.06)) (cols 30 32 (rgb 0.86 0.64 0.06)) (grid 3 0 1 (grey 0.2)))))
(: hazard (fine 4 (texture 32 8 1 '((fill (rgb 0.95 0.72 0.04)) (stripes 12 6 1 (grey 0.04))))))
(: garage (fine 4 (texture 64 64 4.6
           '((fill (rgb 0.32 0.33 0.34)) (fbm 16 4 0.18) (bevel 64 5 1 (shade 1.18) (shade 0.5))
             (stain 16 3 0.3 0.3 (shade 0.8)) (relief 1.5 2 0.08)
             (within 0 0 64 6 (fill (rgb 0.95 0.72 0.04)) (stripes 12 6 1 (grey 0.04)))
             (within 0 58 64 64 (fill (rgb 0.95 0.72 0.04)) (stripes 12 6 1 (grey 0.04)))))))
;; the memorial at the office's door
; ..wax, brown and the one purple, and a candle: its four sides and its top as pictures
(: wax (texture 8 16 0.1 '((fill (rgb 0.36 0.21 0.11)) (noise 2 6 0.2) (rows 0 1 (rgb 0.5 0.32 0.17)))))
(: purplewax (texture 8 16 0.1 '((fill (rgb 0.24 0.06 0.4)) (noise 2 6 0.2) (rows 0 1 (rgb 0.36 0.14 0.52)))))
(: (candle x y z h t) (: w 0.07 r 0.035 m (y + 0.5 * h)
   [(decal [(x + r) m z] [1 0 0] [0 1 0] w h t) (decal [(x - r) m z] [-1 0 0] [0 1 0] w h t)
    (decal [x m (z + r)] [0 0 1] [0 1 0] w h t) (decal [x m (z - r)] [0 0 -1] [0 1 0] w h t)
    (decal [x (y + h) z] [0 1 0] [0 0 1] w w t)]))
; ..a wreath: laurel round, white and red and yellow blooms on it, a black ribbon at its foot
(: wreath (texture 64 64 1
           '((fill hole) (disc 32 32 30 (rgb 0.1 0.26 0.1)) (disc 32 32 17 hole) (noise 3 0.45) (patches 3 0.35 (shade 0.55))
             (disc 54.09 31.221 4.111 (grey 0.95)) (disc 54.827 38.159 3.712 (rgb 0.82 0.07 0.1)) (disc 51.29 45.474 3.252 (rgb 1 0.86 0.25)) (disc 43.139 50.715 3.327 (grey 0.95)) (disc 36.676 56.363 3.373 (rgb 0.95 0.55 0.7)) (disc 29.145 55.839 4.527 (grey 0.95)) (disc 20.15 51.813 4.567 (rgb 0.82 0.07 0.1)) (disc 14.429 49.691 3.605 (rgb 1 0.86 0.25)) (disc 11.94 40.963 3.632 (grey 0.95)) (disc 9.821 30.596 4.014 (rgb 0.95 0.55 0.7)) (disc 10.624 23.54 3.967 (grey 0.95)) (disc 14.191 19.534 3.488 (rgb 0.82 0.07 0.1)) (disc 21.127 11.494 3.64 (rgb 1 0.86 0.25)) (disc 28.345 8.976 3.62 (grey 0.95)) (disc 37.62 8.363 3.542 (rgb 0.95 0.55 0.7)) (disc 44.103 11.739 4.425 (grey 0.95)) (disc 50.002 18.251 4.572 (rgb 0.82 0.07 0.1)) (disc 53.107 22.436 4.26 (rgb 1 0.86 0.25))
             (poly 27 46 37 46 42 64 32 57 22 64 (grey 0.03)))))
; ..bouquets, in their paper
(: posies (texture 32 32 0.5 '((fill hole) (poly 15.2 26 16.8 26 11.681 12 10.081 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 21.664 12 20.064 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 20.493 12 18.893 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 13.371 12 11.771 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 16.736 12 15.136 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 16.093 12 14.493 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 18.922 12 17.322 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 20.842 12 19.242 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 11.114 12 9.514 12 (rgb 0.16 0.42 0.12)) (disc 6.567 13.193 2.806 (grey 0.95)) (disc 19.917 6.93 3.323 (rgb 0.6 0.3 0.85)) (disc 24.905 13.916 2.243 (grey 0.95)) (disc 18.991 4.101 3.434 (rgb 0.6 0.3 0.85)) (disc 10.332 8.643 2.241 (grey 0.95)) (disc 21.274 14.331 2.974 (rgb 1 0.86 0.25)) (disc 10.617 6.407 2.843 (rgb 1 0.86 0.25)) (disc 24.53 8.578 3.483 (rgb 0.6 0.3 0.85)) (disc 8 10.923 3.213 (rgb 1 0.86 0.25)) (disc 8.418 7.66 3.21 (rgb 0.6 0.3 0.85)) (disc 16.016 14.639 2.911 (rgb 0.6 0.3 0.85)) (disc 9.797 7.126 3.563 (rgb 1 0.86 0.25)) (poly 8 18 24 18 18 32 14 32 (rgb 0.86 0.84 0.78)) (poly 8 18 24 18 23 20 9 20 (rgb 0.7 0.68 0.62)))))
(: lilies (texture 32 32 0.5 '((fill hole) (poly 15.2 26 16.8 26 23.184 12 21.584 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 23.07 12 21.47 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 10.592 12 8.992 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 10.988 12 9.388 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 21.497 12 19.897 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 20.104 12 18.504 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 19.176 12 17.576 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 14.114 12 12.514 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 18.283 12 16.683 12 (rgb 0.16 0.42 0.12)) (disc 18.136 10.393 2.422 (grey 0.9)) (disc 18.769 12.84 3.404 (rgb 1 0.95 0.7)) (disc 24.988 9.986 2.823 (grey 0.9)) (disc 24.024 13.581 2.71 (grey 0.9)) (disc 24.155 8.66 3.438 (grey 0.97)) (disc 17.21 6.597 2.233 (grey 0.9)) (disc 9.472 9.612 2.704 (rgb 1 0.95 0.7)) (disc 19.49 6 3.451 (grey 0.9)) (disc 20.688 13.973 3.268 (rgb 1 0.95 0.7)) (disc 13.076 14.791 3.547 (grey 0.97)) (disc 25.099 8.398 3.234 (rgb 1 0.95 0.7)) (disc 16.607 9.39 3.495 (rgb 1 0.95 0.7)) (poly 8 18 24 18 18 32 14 32 (rgb 0.86 0.84 0.78)) (poly 8 18 24 18 23 20 9 20 (rgb 0.7 0.68 0.62)))))
(: roses (texture 32 32 0.5 '((fill hole) (poly 15.2 26 16.8 26 13.132 12 11.532 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 17.419 12 15.819 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 14.979 12 13.379 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 18.255 12 16.655 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 18.56 12 16.96 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 10.717 12 9.117 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 9.984 12 8.384 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 21.525 12 19.925 12 (rgb 0.16 0.42 0.12)) (poly 15.2 26 16.8 26 13.431 12 11.831 12 (rgb 0.16 0.42 0.12)) (disc 10.687 14.952 2.858 (rgb 0.95 0.55 0.7)) (disc 15.527 11.03 2.411 (rgb 0.95 0.55 0.7)) (disc 9.032 14.184 2.746 (rgb 0.75 0.05 0.08)) (disc 19.428 4.704 3.262 (rgb 0.95 0.55 0.7)) (disc 6.856 12.581 3.353 (rgb 0.9 0.15 0.2)) (disc 15.455 11.907 3.43 (rgb 0.95 0.55 0.7)) (disc 21.762 8.696 3.219 (rgb 0.95 0.55 0.7)) (disc 14.892 14.291 3.43 (rgb 0.75 0.05 0.08)) (disc 6.718 9.444 2.561 (rgb 0.95 0.55 0.7)) (disc 14.723 10.893 2.621 (rgb 0.95 0.55 0.7)) (disc 22.67 10.314 2.948 (rgb 0.9 0.15 0.2)) (disc 17.685 13.946 3.155 (rgb 0.75 0.05 0.08)) (poly 8 18 24 18 18 32 14 32 (rgb 0.86 0.84 0.78)) (poly 8 18 24 18 23 20 9 20 (rgb 0.7 0.68 0.62)))))
;; ..heaped flowers, drifted like snow, the blooms close as a carpet
(: heapwarm (texture 64 64 0.9
           '((fill (rgb 0.1 0.24 0.08)) (noise 3 0.4) (dots 4 5 1.5 (rgb 0.16 0.38 0.12))
             (disc 8.6 54.2 3.2 (rgb 0.82 0.07 0.1)) (disc 7.5 48.7 2.8 (rgb 0.95 0.55 0.7)) (disc 50.5 6.0 2.0 (rgb 0.95 0.55 0.7)) (disc 27.7 48.8 2.0 (rgb 0.95 0.55 0.7)) (disc 17.0 51.3 2.9 (grey 0.95)) (disc 57.7 2.0 2.0 (rgb 1 0.86 0.25)) (disc 57.7 66.0 2.0 (rgb 1 0.86 0.25)) (disc 0.6 56.4 3.1 (rgb 0.95 0.55 0.7)) (disc 64.6 56.4 3.1 (rgb 0.95 0.55 0.7)) (disc 46.5 33.8 3.2 (rgb 0.95 0.55 0.7)) (disc 35.4 22.1 3.1 (rgb 0.95 0.55 0.7)) (disc 60.9 59.3 2.7 (rgb 1 0.86 0.25)) (disc 59.0 6.4 3.0 (rgb 0.82 0.07 0.1)) (disc 7.7 21.3 3.2 (rgb 1 0.86 0.25)) (disc 59.9 27.0 3.3 (rgb 0.82 0.07 0.1)) (disc 19.4 37.6 3.4 (rgb 1 0.86 0.25)) (disc 25.2 54.6 2.8 (rgb 0.95 0.55 0.7)) (disc 26.5 11.1 2.9 (rgb 0.55 0.03 0.06)) (disc 5.5 42.5 2.2 (rgb 1 0.95 0.75)) (disc 33.3 25.2 2.8 (grey 0.95)) (disc 30.0 19.7 3.4 (rgb 1 0.55 0.15)) (disc 38.0 25.2 2.3 (rgb 1 0.86 0.25)) (disc 14.5 0.8 2.3 (rgb 1 0.86 0.25)) (disc 14.5 64.8 2.3 (rgb 1 0.86 0.25)) (disc 14.9 32.9 3.5 (rgb 1 0.55 0.15)) (disc 22.6 58.2 3.1 (rgb 1 0.55 0.15)) (disc -2.7 0.4 3.3 (rgb 1 0.86 0.25)) (disc -2.7 64.4 3.3 (rgb 1 0.86 0.25)) (disc 61.3 0.4 3.3 (rgb 1 0.86 0.25)) (disc 61.3 64.4 3.3 (rgb 1 0.86 0.25)) (disc 51.8 33.2 2.9 (rgb 0.95 0.55 0.7)) (disc 60.8 30.8 2.6 (rgb 1 0.86 0.25)) (disc 22.8 22.1 2.9 (rgb 1 0.55 0.15)) (disc 50.3 21.2 3.0 (rgb 0.82 0.07 0.1)) (disc 40.7 35.2 2.3 (grey 0.95)) (disc 51.1 51.0 3.3 (rgb 0.82 0.07 0.1)) (disc 2.1 60.4 2.1 (grey 0.95)) (disc 66.1 60.4 2.1 (grey 0.95)) (disc 18.6 10.7 2.4 (rgb 1 0.95 0.75)) (disc 42.0 41.5 2.5 (rgb 0.55 0.03 0.06)) (disc 31.8 7.3 2.5 (rgb 0.55 0.03 0.06)) (disc 57.6 32.6 2.3 (rgb 1 0.55 0.15)) (disc 27.6 -1.6 2.4 (rgb 0.95 0.55 0.7)) (disc 27.6 62.4 2.4 (rgb 0.95 0.55 0.7)) (disc 9.4 46.0 2.3 (rgb 1 0.86 0.25)) (disc -1.6 51.1 2.8 (rgb 0.82 0.07 0.1)) (disc 62.4 51.1 2.8 (rgb 0.82 0.07 0.1)) (disc 33.5 2.0 3.1 (rgb 0.55 0.03 0.06)) (disc 33.5 66.0 3.1 (rgb 0.55 0.03 0.06)) (disc 42.2 27.3 3.2 (rgb 1 0.95 0.75)) (disc 54.9 19.9 3.5 (rgb 1 0.95 0.75)) (disc 26.6 16.2 2.0 (grey 0.95)) (disc 37.8 13.9 3.4 (rgb 0.95 0.55 0.7)) (disc 22.2 13.2 3.1 (rgb 0.95 0.55 0.7)) (disc 37.9 31.5 3.5 (rgb 0.95 0.55 0.7)) (disc 18.9 32.0 2.5 (rgb 0.95 0.55 0.7)) (disc 21.0 -0.8 3.3 (rgb 0.55 0.03 0.06)) (disc 21.0 63.2 3.3 (rgb 0.55 0.03 0.06)) (disc 24.3 35.0 3.5 (rgb 1 0.86 0.25)) (disc 31.0 -0.9 2.4 (grey 0.95)) (disc 31.0 63.1 2.4 (grey 0.95)) (disc 5.4 10.9 3.5 (rgb 0.82 0.07 0.1)) (disc 17.2 21.3 2.8 (rgb 0.82 0.07 0.1)) (disc 55.5 38.7 3.5 (rgb 0.95 0.55 0.7)) (disc 8.7 35.3 2.2 (grey 0.95)) (disc 9.4 8.0 2.2 (rgb 1 0.55 0.15)) (disc 14.3 5.2 2.4 (rgb 0.82 0.07 0.1)) (disc 36.1 59.2 2.7 (rgb 0.82 0.07 0.1)) (disc 6.9 2.9 2.5 (rgb 1 0.55 0.15)) (disc 42.9 5.9 2.2 (grey 0.95)) (disc 12.0 50.3 2.9 (rgb 1 0.95 0.75)) (disc 18.8 16.2 2.8 (grey 0.95)) (disc 13.3 20.3 2.0 (rgb 0.82 0.07 0.1)) (disc 46.5 20.5 2.6 (rgb 0.95 0.55 0.7)) (disc 39.5 -1.3 2.9 (rgb 0.95 0.55 0.7)) (disc 39.5 62.7 2.9 (rgb 0.95 0.55 0.7)) (disc 42.4 16.6 2.9 (rgb 0.82 0.07 0.1)) (disc 50.7 37.1 3.5 (rgb 0.82 0.07 0.1)) (disc 55.2 9.9 2.8 (rgb 0.55 0.03 0.06)) (disc 4.9 60.8 2.3 (rgb 1 0.95 0.75)) (disc 18.8 57.2 2.2 (grey 0.95)) (disc -0.8 13.1 2.5 (rgb 1 0.86 0.25)) (disc 63.2 13.1 2.5 (rgb 1 0.86 0.25)) (disc 54.5 29.0 2.6 (rgb 0.55 0.03 0.06)) (disc 11.0 31.1 3.3 (rgb 0.95 0.55 0.7)) (disc 37.1 38.0 2.2 (rgb 0.82 0.07 0.1)) (disc 25.5 25.7 3.0 (rgb 0.82 0.07 0.1)) (disc 31.1 11.4 2.5 (rgb 0.95 0.55 0.7)) (disc 59.5 40.9 2.4 (rgb 0.55 0.03 0.06)) (disc 31.7 30.6 2.4 (rgb 0.95 0.55 0.7)) (disc 59.0 48.8 3.0 (rgb 0.55 0.03 0.06)) (disc 20.0 44.3 3.4 (rgb 0.55 0.03 0.06)) (disc 5.8 16.3 2.2 (grey 0.95)) (disc 58.2 61.4 2.2 (rgb 1 0.55 0.15)) (disc 26.9 7.8 2.3 (rgb 0.95 0.55 0.7)) (disc 1.5 36.4 2.0 (rgb 0.82 0.07 0.1)) (disc 65.5 36.4 2.0 (rgb 0.82 0.07 0.1)) (disc 50.1 43.7 2.8 (rgb 0.95 0.55 0.7)) (disc 40.7 46.2 3.2 (rgb 1 0.86 0.25)) (disc 12.7 59.1 3.0 (rgb 1 0.86 0.25)) (disc 47.7 41.0 3.0 (grey 0.95)) (disc 26.0 40.3 3.0 (rgb 0.95 0.55 0.7)) (disc 34.8 9.7 3.3 (rgb 0.95 0.55 0.7)) (disc 6.3 37.8 2.1 (grey 0.95)) (disc 42.0 1.3 2.8 (rgb 1 0.95 0.75)) (disc 42.0 65.3 2.8 (rgb 1 0.95 0.75)) (disc 32.7 47.2 2.3 (rgb 1 0.86 0.25)) (disc -2.3 45.2 3.4 (grey 0.95)) (disc 61.7 45.2 3.4 (grey 0.95)) (disc 54.5 55.6 2.6 (rgb 0.95 0.55 0.7)) (disc 59.7 15.9 2.4 (grey 0.95)) (disc 28.4 58.4 3.2 (rgb 1 0.55 0.15)) (disc 49.8 57.2 2.7 (rgb 0.82 0.07 0.1)) (disc 48.1 15.4 3.1 (rgb 0.82 0.07 0.1)) (disc 51.8 1.5 3.2 (grey 0.95)) (disc 51.8 65.5 3.2 (grey 0.95)) (disc 14.2 14.9 2.7 (rgb 1 0.95 0.75)) (disc 50.0 27.7 2.3 (rgb 0.95 0.55 0.7)) (disc 54.1 42.4 2.6 (rgb 0.82 0.07 0.1)) (disc 58.8 54.7 3.4 (grey 0.95)) (disc 40.8 58.4 2.8 (rgb 1 0.86 0.25)) (disc 34.0 28.4 2.2 (rgb 0.95 0.55 0.7)) (disc 16.7 24.3 2.2 (rgb 0.82 0.07 0.1)) (disc 35.8 54.0 2.9 (rgb 1 0.86 0.25)) (disc 41.7 20.1 2.5 (rgb 0.55 0.03 0.06)) (disc 0.6 7.8 2.5 (rgb 0.55 0.03 0.06)) (disc 64.6 7.8 2.5 (rgb 0.55 0.03 0.06)) (disc 47.5 24.4 3.4 (grey 0.95)) (disc 33.5 36.8 3.6 (rgb 0.82 0.07 0.1)) (disc 45.0 47.8 2.6 (rgb 0.55 0.03 0.06)) (disc 25.8 29.7 3.6 (rgb 1 0.86 0.25)) (disc 14.2 8.5 2.2 (rgb 0.95 0.55 0.7)) (disc 13.9 53.6 2.8 (rgb 0.95 0.55 0.7)) (disc 1.4 23.6 3.4 (rgb 0.82 0.07 0.1)) (disc 65.4 23.6 3.4 (rgb 0.82 0.07 0.1)) (disc -0.4 18.1 2.7 (rgb 1 0.86 0.25)) (disc 63.6 18.1 2.7 (rgb 1 0.86 0.25)) (disc 35.2 -1.5 2.3 (grey 0.95)) (disc 35.2 62.5 2.3 (grey 0.95)) (disc 29.7 50.9 2.6 (rgb 0.95 0.55 0.7)) (disc 46.7 6.6 2.2 (grey 0.95)) (disc 32.5 57.9 2.2 (rgb 0.95 0.55 0.7)) (disc 48.6 53.9 2.4 (rgb 0.82 0.07 0.1)) (disc 48.7 -0.7 2.3 (rgb 1 0.55 0.15)) (disc 48.7 63.3 2.3 (rgb 1 0.55 0.15)) (disc 9.0 16.4 2.1 (rgb 1 0.86 0.25)) (disc 14.1 47.6 2.4 (rgb 0.55 0.03 0.06)) (disc 22.2 5.9 3.6 (rgb 0.82 0.07 0.1)) (disc 3.5 32.5 2.3 (rgb 0.82 0.07 0.1)) (disc 43.3 52.9 2.8 (rgb 0.55 0.03 0.06)) (disc 23.4 18.7 2.2 (rgb 0.95 0.55 0.7)) (disc 47.8 60.3 2.2 (grey 0.95)) (disc 45.1 0.0 2.1 (grey 0.95)) (disc 45.1 64.0 2.1 (grey 0.95))
             (noise 2 0.25) (patches 5 0.25 (shade 0.75)))))
(: heappale (texture 64 64 0.9
           '((fill (rgb 0.1 0.24 0.08)) (noise 3 0.4) (dots 4 5 1.5 (rgb 0.16 0.38 0.12))
             (disc 61.2 60.7 2.1 (grey 0.95)) (disc 23.1 10.8 3.3 (rgb 1 0.86 0.25)) (disc 16.1 13.6 2.1 (grey 0.95)) (disc -0.0 40.9 3.3 (rgb 0.95 0.55 0.7)) (disc 64.0 40.9 3.3 (rgb 0.95 0.55 0.7)) (disc 60.8 34.8 2.7 (rgb 1 0.86 0.25)) (disc 57.7 55.7 2.6 (rgb 1 0.86 0.25)) (disc 58.1 27.1 3.4 (grey 0.95)) (disc 35.9 15.1 2.0 (rgb 1 0.86 0.25)) (disc 11.1 32.7 2.6 (rgb 0.95 0.55 0.7)) (disc 43.2 11.6 3.4 (rgb 0.6 0.3 0.85)) (disc 47.0 58.0 3.2 (rgb 0.82 0.07 0.1)) (disc 22.6 -1.2 3.5 (grey 0.95)) (disc 22.6 62.8 3.5 (grey 0.95)) (disc 41.9 16.0 2.4 (rgb 0.6 0.3 0.85)) (disc 32.1 53.2 2.6 (rgb 0.6 0.3 0.85)) (disc 58.9 46.3 2.8 (rgb 1 0.95 0.75)) (disc 60.2 52.1 3.3 (rgb 0.82 0.07 0.1)) (disc 17.2 58.3 2.5 (rgb 0.95 0.55 0.7)) (disc 36.0 32.5 3.0 (rgb 0.6 0.3 0.85)) (disc 20.0 13.3 2.8 (rgb 0.82 0.07 0.1)) (disc 56.5 50.2 2.5 (grey 0.95)) (disc 58.1 12.2 3.2 (grey 0.95)) (disc 36.8 3.1 2.9 (grey 0.95)) (disc 48.3 8.7 2.4 (rgb 1 0.95 0.75)) (disc 60.4 3.9 3.4 (grey 0.95)) (disc 3.6 23.1 2.4 (grey 0.95)) (disc 5.3 61.1 2.0 (grey 0.95)) (disc 47.0 33.5 2.0 (rgb 0.82 0.07 0.1)) (disc 2.8 -0.6 2.2 (grey 0.95)) (disc 2.8 63.4 2.2 (grey 0.95)) (disc 47.9 18.3 2.8 (rgb 1 0.86 0.25)) (disc 28.7 49.0 3.2 (rgb 1 0.86 0.25)) (disc 30.3 14.4 3.1 (rgb 1 0.86 0.25)) (disc 53.7 1.5 3.3 (grey 0.95)) (disc 53.7 65.5 3.3 (grey 0.95)) (disc 33.2 50.0 2.8 (rgb 1 0.86 0.25)) (disc 9.2 61.4 2.4 (rgb 0.82 0.07 0.1)) (disc 8.4 10.9 2.7 (rgb 1 0.95 0.75)) (disc 32.5 -1.1 3.5 (rgb 1 0.95 0.75)) (disc 32.5 62.9 3.5 (rgb 1 0.95 0.75)) (disc 14.9 28.5 2.4 (rgb 0.82 0.07 0.1)) (disc 14.6 50.7 3.0 (rgb 1 0.86 0.25)) (disc 0.3 2.3 2.7 (grey 0.95)) (disc 0.3 66.3 2.7 (grey 0.95)) (disc 64.3 2.3 2.7 (grey 0.95)) (disc 64.3 66.3 2.7 (grey 0.95)) (disc 32.8 5.6 2.2 (grey 0.95)) (disc 11.6 14.8 2.3 (rgb 0.95 0.55 0.7)) (disc 42.8 29.0 2.9 (rgb 0.6 0.3 0.85)) (disc 46.7 27.8 2.8 (rgb 0.82 0.07 0.1)) (disc 37.8 56.4 3.5 (rgb 0.82 0.07 0.1)) (disc 11.6 6.0 3.3 (rgb 1 0.86 0.25)) (disc 23.5 44.2 3.5 (rgb 1 0.86 0.25)) (disc 19.6 53.8 3.1 (grey 0.95)) (disc 29.7 56.9 3.0 (grey 0.95)) (disc 18.2 23.9 3.5 (grey 0.95)) (disc 14.0 31.4 2.2 (rgb 1 0.86 0.25)) (disc 25.1 29.6 3.2 (rgb 0.6 0.3 0.85)) (disc 56.8 16.3 2.2 (rgb 0.82 0.07 0.1)) (disc 54.4 41.0 3.5 (grey 0.95)) (disc 51.5 59.7 3.3 (rgb 1 0.86 0.25)) (disc 35.1 44.5 3.1 (grey 0.95)) (disc 37.5 52.3 2.2 (rgb 1 0.86 0.25)) (disc 43.6 51.8 2.1 (rgb 1 0.86 0.25)) (disc 27.1 21.0 2.4 (rgb 0.95 0.55 0.7)) (disc 50.1 36.7 2.2 (rgb 0.6 0.3 0.85)) (disc 26.4 41.5 2.6 (rgb 0.95 0.55 0.7)) (disc 21.2 47.7 3.1 (rgb 1 0.95 0.75)) (disc 34.1 12.0 3.3 (rgb 0.6 0.3 0.85)) (disc 52.2 49.1 2.3 (rgb 0.82 0.07 0.1)) (disc -1.8 48.7 2.6 (rgb 0.6 0.3 0.85)) (disc 62.2 48.7 2.6 (rgb 0.6 0.3 0.85)) (disc 16.3 40.0 3.3 (grey 0.95)) (disc 3.5 32.0 3.6 (rgb 1 0.86 0.25)) (disc 67.5 32.0 3.6 (rgb 1 0.86 0.25)) (disc 10.0 18.1 2.7 (grey 0.95)) (disc 23.5 34.4 2.6 (rgb 0.6 0.3 0.85)) (disc 13.1 43.3 2.8 (grey 0.95)) (disc 31.0 34.5 3.5 (grey 0.95)) (disc 16.5 20.0 2.5 (rgb 1 0.86 0.25)) (disc 41.8 25.1 3.3 (grey 0.95)) (disc 54.3 9.6 2.8 (grey 0.95)) (disc 7.2 52.4 2.6 (rgb 1 0.86 0.25)) (disc 13.7 22.8 2.5 (rgb 1 0.86 0.25)) (disc 10.7 28.3 2.5 (grey 0.95)) (disc 59.5 20.9 2.2 (rgb 1 0.95 0.75)) (disc 17.2 35.2 2.6 (rgb 1 0.86 0.25)) (disc 40.5 -2.0 3.1 (rgb 0.95 0.55 0.7)) (disc 40.5 62.0 3.1 (rgb 0.95 0.55 0.7)) (disc 39.8 42.9 2.6 (rgb 0.6 0.3 0.85)) (disc 28.2 5.6 3.5 (rgb 1 0.86 0.25)) (disc 61.5 8.1 2.0 (rgb 1 0.86 0.25)) (disc 46.9 41.7 2.0 (rgb 1 0.86 0.25)) (disc 20.2 59.3 2.2 (grey 0.95)) (disc 50.2 21.2 2.2 (rgb 1 0.86 0.25)) (disc 54.1 21.6 3.2 (rgb 0.82 0.07 0.1)) (disc 61.3 14.6 2.1 (rgb 0.6 0.3 0.85)) (disc 39.8 5.8 2.8 (rgb 0.6 0.3 0.85)) (disc 26.4 33.6 2.1 (grey 0.95)) (disc 28.9 37.8 2.2 (rgb 0.95 0.55 0.7)) (disc 12.8 58.8 3.3 (rgb 0.95 0.55 0.7)) (disc 20.1 19.2 2.2 (grey 0.95)) (disc 47.5 45.0 2.8 (grey 0.95)) (disc 44.0 55.6 3.0 (rgb 1 0.95 0.75)) (disc 54.4 33.2 2.1 (rgb 0.6 0.3 0.85)) (disc 42.7 2.2 2.5 (grey 0.95)) (disc 42.7 66.2 2.5 (grey 0.95)) (disc 40.7 47.0 3.5 (grey 0.95)) (disc 50.3 28.7 2.7 (rgb 1 0.86 0.25)) (disc 37.2 28.5 3.2 (rgb 0.82 0.07 0.1)) (disc 21.6 4.5 2.6 (rgb 0.6 0.3 0.85)) (disc 0.8 55.7 2.3 (rgb 1 0.86 0.25)) (disc 64.8 55.7 2.3 (rgb 1 0.86 0.25)) (disc 30.1 45.5 2.5 (rgb 0.82 0.07 0.1)) (disc 58.5 41.3 2.8 (rgb 1 0.95 0.75)) (disc 4.0 42.6 2.2 (rgb 0.82 0.07 0.1)) (disc 46.9 52.8 2.2 (rgb 0.6 0.3 0.85)) (disc 52.3 5.8 3.5 (grey 0.95)) (disc 6.5 35.7 2.1 (grey 0.95)) (disc 22.7 21.8 3.5 (rgb 0.82 0.07 0.1)) (disc 23.0 39.0 2.6 (rgb 1 0.86 0.25)) (disc 25.8 58.2 2.2 (rgb 0.82 0.07 0.1)) (disc 6.6 44.3 2.1 (rgb 1 0.86 0.25)) (disc -0.2 58.9 2.7 (grey 0.95)) (disc 63.8 58.9 2.7 (grey 0.95)) (disc 52.6 55.6 2.7 (rgb 0.6 0.3 0.85)) (disc 40.8 36.5 2.4 (rgb 0.6 0.3 0.85)) (disc 33.4 39.6 3.5 (rgb 1 0.95 0.75)) (disc 38.3 40.0 2.7 (rgb 0.6 0.3 0.85)) (disc 45.7 -1.9 2.4 (rgb 1 0.86 0.25)) (disc 45.7 62.1 2.4 (rgb 1 0.86 0.25)) (disc 11.4 53.3 2.5 (grey 0.95)) (disc 41.7 39.3 2.0 (rgb 0.6 0.3 0.85)) (disc 39.2 10.6 2.5 (rgb 0.6 0.3 0.85)) (disc 46.2 14.4 2.9 (rgb 1 0.95 0.75)) (disc 25.5 17.0 2.3 (grey 0.95)) (disc 23.0 7.4 2.1 (rgb 1 0.86 0.25)) (disc 29.1 61.5 2.1 (grey 0.95)) (disc 5.0 58.3 2.3 (rgb 1 0.86 0.25)) (disc 19.2 27.3 2.0 (rgb 0.6 0.3 0.85)) (disc 0.1 6.1 2.1 (rgb 0.6 0.3 0.85)) (disc 64.1 6.1 2.1 (rgb 0.6 0.3 0.85)) (disc 17.0 16.4 2.4 (rgb 0.95 0.55 0.7)) (disc 17.8 -2.2 2.6 (grey 0.95)) (disc 17.8 61.8 2.6 (grey 0.95)) (disc 57.5 35.0 2.5 (grey 0.95))
             (noise 2 0.25) (patches 5 0.25 (shade 0.75)))))
; ..a drift of them: a sheet over x a to b and z c to d, a point every e, (hf x z) above the
; ground (fl x z h), and none past where hf has sunk well under it
(: (drift t a b c d e hf fl)
   (: nx (int (floor ((b - a) / e + 0.5))) nz (int (floor ((d - c) / e + 0.5)))
      (pt x z) (: h (hf x z) (h < -0.2 ? () [x (fl x z h + h - 0.06) z]))
      (drape t (map (j \ (: z (c + (d - c) * j / nz) (map (i \ pt (a + (b - a) * i / nx) z) ^(nx + 1)))) ^(nz + 1)))))
(: (sm v) (: u (max 0.0 (min 1.0 v)) (2 u * (3.0 - 2.0 * u))))
; ..a heap h high against a wall, out d from it reaching r, and sinking under past r
(: (heap h r d) (: s (max 0.0 d / r) (h * (1.0 - s ** 1.6) - 0.25 * s)))
; ..the higher of two heaps, rounded where they meet as a drift fills a corner
(: (smax a b) (0.5 * (a + b + sqrt (2 (a - b) + 0.5))))
; ..lumps on a heap, more the deeper it is
(: (lumpy h x z) (h + sm (h / 0.5) * (0.2 * sin (3.1 * x + 1.7 * z) * sin (2.3 * z - 1.3 * x + 0.7)
                                      + 0.1 * sin (7.3 * x + 0.4) * sin (6.1 * z + 1.9))))
; ..bouquets and wreaths stood in a drift, n tried by seed sd over its x a to b and z c to
; d; each bouquet a picture turned roughly to the street, leaning by s, each wreath leant
; back into the heap
(: rnd hash01)
(: blooms [posies lilies roses])
(: (strew x y z s sd) (: t (rnd (sd + 0.61)) b (blooms (int (floor (2.99 * rnd (sd + 0.29)))))
   (? (t < 0.12) [(decal [x (y + 0.4) z] [0 0.45 -0.89] [0 0.89 0.45] 0.95 0.95 wreath)]
      [(decal [x (y + 0.24) z] [(rnd (sd + 0.53) - 0.5 + s) 0 -1] [0 1 0] 0.42 0.48 b)])))
(: (plant n sd a b c d hf fl)
   (catmap (i \ (: x (a + (b - a) * rnd (sd + i)) z (c + (d - c) * rnd (sd + i + 0.37)) h (hf x z)
                      (h < 0.15 ? () (strew x (fl x z h + h - 0.22) z -(0.15 * x) (sd + i))))) ^n))
; ..the office's ground: the pavement, the steps up from it, the landing, and over the
; steps under a deep drift their nosings' slope; the bays' floor, its sunken foot
(: (stepy x z) (? (z < 28.6) 9.0 (min 9.6 (9.15 + 0.15 * floor ((z - 28.6) / 0.5)))))
(: (stairg x z h) (: g (stepy x z) r (min 9.6 (max 9.0 (9.0 + 0.3 * (z - 28.1)))) (g + sm (h / 0.3) * (r - g))))
(: (bayg x z h) (z < 33 ? 9.0 8.85))
; ..the heaps: either side of the doors high on the wall, less before them, up the steps'
; sides, and none round the candles; in a bay against its back and its buttresses; in an
; outer bay the same, gone toward its open end at x o
(: (stairh x z) (: ax (abs x) k (sm ((ax - 1.3) / 0.6))
   wall (heap (1.4 + 1.2 * k) (2.2 + 1.2 * k) (36.9 - z)) side (heap (2.0 * sm ((z - 29.0) / 2.2)) 1.9 (3.2 - ax))
   cl (sm ((sqrt (2 x + 2 (z - 33.3)) - 0.95) / 0.75))
   (lumpy ((smax wall side + 0.25) * cl - 0.25) x z)))
(: (bayh a b) (\ x z (lumpy (smax (heap 2.4 3.4 (35.0 - z)) (heap (1.8 * sm ((z - 29.4) / 2.4)) 1.8 (min (x - a) (b - x)))) x z)))
(: (outh w o) (\ x z (: h (smax (heap 2.2 3.0 (35.0 - z)) (heap (1.6 * sm ((z - 29.4) / 2.4)) 1.6 (abs (x - w))))
                       (lumpy ((h + 0.25) * sm ((abs (o - w) - abs (x - w) + 0.2) / 1.2) - 0.25) x z))))
; ..a wreath on its easel: two dark legs and a bar
(: (easel x y z) [(decal [x (y + 1.25) z] [0 0 -1] [0 1 0] 1.15 1.15 wreath)
                  (whole (skin {'all darkmetal} (solid (box [(x - 0.42) y (z + 0.02)] [(x - 0.38) (y + 1.5) (z + 0.06)]))))
                  (whole (skin {'all darkmetal} (solid (box [(x + 0.38) y (z + 0.02)] [(x + 0.42) (y + 1.5) (z + 0.06)]))))
                  (whole (skin {'all darkmetal} (solid (box [(x - 0.42) (y + 0.6) (z + 0.02)] [(x + 0.42) (y + 0.64) (z + 0.06)]))))])
;; the block across from the shop: its windows' dark glass
(: darkpane (texture 16 16 1.6 '((fill (rgb 0.02 0.025 0.035)) (noise 4 0.35) (cols 0 1 (grey 0.1)) (rows 0 1 (grey 0.1)))))
; ..a window 1.6 wide and 1.8 tall sunk half a metre into its south face at x, or its east
; face at z, its sill at y
(: (slot c y ax) (? (ax = 'z) [(skin {'all concrete} (air (box [(c - 1.9) y 32.9] [(c + 1.9) (y + 2) 34])))
                               (decal [c (y + 1) 33.99] [0 0 -1] [0 1 0] 3.8 2 darkpane)]
                    [(skin {'all concrete} (air (box [-34 y (c - 1.9)] [-32.9 (y + 2) (c + 1.9)])))
                     (decal [-33.99 (y + 1) c] [1 0 0] [0 1 0] 3.8 2 darkpane)]))
; ..a narrow window sunk half a metre into the office, a metre wide and two tall, its sill
; at y: in its south face at z f, or in a side at x f looking along o
(: (unnslot c y f o) (: i (o = 0 ? 1.0 (-1.0 * o)) e (f + 0.5 * i) d (f + 0.49 * i) a (f - 0.1 * i) n (o = 0 ? [0 0 -1] [o 0 0])
     (? (o = 0) [(skin {'all concrete} (air (box [(c - 0.5) y a] [(c + 0.5) (y + 2) e])))
                 (decal [c (y + 1) d] n [0 1 0] 1 2 darkpane)]
        [(skin {'all concrete} (air (box [(min a e) y (c - 0.5)] [(max a e) (y + 2) (c + 0.5)])))
         (decal [d (y + 1) c] n [0 1 0] 1 2 darkpane)])))
;; the road: steel ribs across it down its middle, a dark gutter each side
(: roadribs (texture 32 8 1.6 '((fill (rgb 0.15 0.15 0.16)) (stripes 4 2 0 (rgb 0.21 0.21 0.22)) (fbm 8 3 0.15) (relief 1.5 2 0.1))))
(: gutter (texture 32 32 1.6 '((fill (rgb 0.11 0.11 0.12)) (fbm 8 3 0.2) (stain 8 3 0.3 0.3 (shade 0.8)) (relief 1.5 2 0.1))))
;; the street's other buildings: grey precast panels, a tan render, corrugated steel, and
; dark metal panels
(: precast (texture 64 64 3 '((fill (rgb 0.31 0.32 0.31)) (fbm 16 4 0.18) (stain 16 3 0.35 0.3 (shade 0.82)) (fbm 2 2 0.06)
                              (relief 1.5 2 0.1) (grid 64 32 1 (rgb 0.17 0.17 0.17)))))
(: render (texture 64 64 3.8 '((fill (rgb 0.52 0.46 0.38)) (fbm 16 4 0.18) (stain 16 3 0.35 0.3 (shade 0.8)) (fbm 2 2 0.06)
                               (relief 1.5 2 0.12) (rows 0 1 (shade 0.7)))))
(: corrugated (texture 64 64 3 '((fill (rgb 0.38 0.39 0.38)) (fbm 16 4 0.15) (bevel 4 1000 1 (shade 1.2) (shade 0.6))
                                 (stain 16 3 0.3 0.35 (mix (rgb 0.42 0.22 0.1) 0.6)) (relief 1.5 2 0.06))))
(: panels (texture 64 64 3 '((fill (rgb 0.24 0.27 0.31)) (fbm 16 4 0.15) (stain 16 3 0.3 0.3 (shade 0.82)) (relief 1.5 2 0.08)
                             (grid 32 64 1 (rgb 0.12 0.13 0.15)) (rows 0 1 (rgb 0.35 0.38 0.42)))))
; ..a window of dark glass sunk d into a face of m: one looking north at z f, x0 to x1 across;
; one looking west at x f, z0 to z1 across; y0 to y1 up
(: (nwin x0 x1 y0 y1 f d m) [(skin {'all m} (air (box [x0 y0 (f - d)] [x1 y1 (f + 0.1)])))
                             (decal [(0.5 * (x0 + x1)) (0.5 * (y0 + y1)) (f - d + 0.01)] [0 0 1] [0 1 0] (x1 - x0) (y1 - y0) darkpane)])
(: (wwin z0 z1 y0 y1 f d m) [(skin {'all m} (air (box [(f - 0.1) y0 z0] [(f + d) y1 z1])))
                             (decal [(f + d - 0.01) (0.5 * (y0 + y1)) (0.5 * (z0 + z1))] [-1 0 0] [0 1 0] (z1 - z0) (y1 - y0) darkpane)])
;; ..the grav shafts: walls of dark cabling bound in clamps, a plate floor and ceiling,
; and on each a steel ring round a triangle of three glowing blue lamps, all painted finer
; than they are drawn, so their edges are smooth
(: cabling (texture 64 64 1.2
            '((fill (rgb 0.04 0.04 0.05))
              (cols 2 7 (rgb 0.1 0.1 0.12)) (cols 9 12 (rgb 0.07 0.08 0.1)) (cols 14 20 (rgb 0.12 0.12 0.13))
              (cols 23 26 (rgb 0.05 0.08 0.13)) (cols 28 34 (rgb 0.1 0.1 0.11)) (cols 37 40 (rgb 0.13 0.06 0.05))
              (cols 42 48 (rgb 0.11 0.11 0.12)) (cols 51 54 (rgb 0.08 0.08 0.1)) (cols 56 62 (rgb 0.12 0.12 0.14))
              (cols 4 5 (shade 1.6)) (cols 16 17 (shade 1.6)) (cols 30 31 (shade 1.6)) (cols 44 45 (shade 1.6)) (cols 58 59 (shade 1.6))
              (noise 2 12 0.3)
              (rows 28 34 (rgb 0.2 0.2 0.22)) (rows 28 29 (rgb 0.3 0.3 0.33)) (rows 33 34 0.08))))
(: shaftplate (fine 4 (texture 32 32 1 '((fill (rgb 0.15 0.16 0.18)) (noise 4 0.2) (grid 32 32 1 0.07)))))
(: gravring (fine 4 (texture 64 64 1.6 '((fill hole) (disc 32 32 31 (rgb 0.55 0.58 0.63)) (disc 32 32 27 (rgb 0.3 0.32 0.36)) (noise 6 0.15)))))
(: gravlamps (fine 4 (texture 64 64 1.6
              '((fill hole)
                (disc 32 18 8 (rgb 0.25 0.6 1)) (disc 20 39 8 (rgb 0.25 0.6 1)) (disc 44 39 8 (rgb 0.25 0.6 1))
                (disc 32 18 4 (rgb 0.75 0.95 1)) (disc 20 39 4 (rgb 0.75 0.95 1)) (disc 44 39 4 (rgb 0.75 0.95 1))))))
(: (shaft-pane x y) (window [(x - 0.7) y 15.9] [(x + 0.7) (y + 1.3) 16.4] glass @ (a p) [(skin {'all concrete} a) p]))
(: (shaft x) [(skin {'walls cabling 'floor shaftplate 'ceiling shaftplate} (room [(x - 1) -9 16.3] [(x + 1) 12 18.3]))
              (decal [x -8.99 17.3] [0 1 0] [0 0 1] 1.6 1.6 gravring) (glow (decal [x -8.98 17.3] [0 1 0] [0 0 1] 1.6 1.6 gravlamps))
              (decal [x 11.99 17.3] [0 -1 0] [0 0 1] 1.6 1.6 gravring) (glow (decal [x 11.98 17.3] [0 -1 0] [0 0 1] 1.6 1.6 gravlamps))
              (shaft-pane x -3.9) (shaft-pane x -1.78) (shaft-pane x 0.34) (shaft-pane x 2.46)])
;; ..a window in a wall across x, its corners cut c off: the air carved to an octagon and
; the pane set back into the wall, its own corners hidden there
(: (octwin lo hi c t) (: x0 (lo 0) x1 (hi 0) y0 (lo 1) y1 (hi 1) z0 (lo 2) z1 (hi 2)
   (cr y z dy dz) (cut [x0 (y + dy) z] [x0 y (z + dz)] [x1 (y + dy) z])
   [(skin {'all concrete} (cr y0 z0 c c (cr y0 z1 c (0 - c) (cr y1 z0 (0 - c) c (cr y1 z1 (0 - c) (0 - c) (air (box lo hi)))))))
    (window [(x0 + 0.2) y0 z0] [(x1 - 0.15) y1 z1] t @ (a p) p)]))
;; ..a screen on a wall, 0.9 wide from 0.85 over the floor to 2.6, a window's head, in a
; thin dark bezel 6 cm off the wall: the floor under its middle at x y z,
; facing n along x or z; on its face this file, from the line that put it there, then
; love's others
(: bezel (texture 16 16 1 '((fill (rgb 0.1 0.1 0.11)) (noise 4 0.2))))
(: (screenface at) (texture 512 1024 0.82 ['(fill (rgb 0.07 0.07 0.07)) ['code at]]))
(: (wallscreen at n) (: x (at 0) y (at 1) z (at 2) nx (n 0) nz (n 2)
   a [(x + nz * 0.45) (y + 0.85) (z - nx * 0.45)] b [(x - nz * 0.45 + nx * 0.06) (y + 2.6) (z + nx * 0.45 + nz * 0.06)]
   [(skin {'all bezel} (solid (box (map (i \ min (a i) (b i)) ^3) (map (i \ max (a i) (b i)) ^3))))
    (glow (decal [(x + nx * 0.065) (y + 1.725) (z + nz * 0.065)] n [0 1 0] 0.82 1.67 (screenface at)))]))
;; ..a buttress the width of a back block's face about x: flying up from that face at z 8,
; level with the head of the lowest shaft pane, south two thirds across, then 4 deep under
; the ceiling to the front block's face at z 4
(: (buttress x) (: a (x - 1.7) b (x + 1.7)
   [(skin {'all concrete} (solid (box [a 1 4] [b 5 5.33])))
    (skin {'all concrete} (cut [a -2.6 8] [a 1 5.33] [b -2.6 8] (cut [a 1.4 8] [a 5 5.33] [b 1.4 8] (solid (box [a -2.6 5.33] [b 5 8])))))]))
;; ..a lintel x0 to x1 wide, z0 to z1 deep, its soffit at y and its top at the ceiling, its
; edge at z1 rounded off r in n flats up into its face
(: (lintel x0 x1 y z0 z1 top r n) (: cy (y + r) cz (z1 - r)
   (foldl (\ b i (: t (3.14159265 * (i + 0.5) / (2 * n)) py (cy - r * cos t) pz (cz + r * sin t)
              (cut [x0 py pz] [x0 (py + sin t) (pz + cos t)] [x1 py pz] b)))
          (solid (box [x0 y z0] [x1 top z1])) ^n)))
;; ..a vent's grille: a pale frame round dark slats; and a floor's band of ribbed rubber
(: vent (texture 16 16 0.6 '((fill (rgb 0.05 0.05 0.06)) (rows 3 5 (rgb 0.3 0.31 0.33)) (rows 7 9 (rgb 0.3 0.31 0.33))
                             (rows 11 13 (rgb 0.3 0.31 0.33)) (rows 0 1 (rgb 0.42 0.43 0.45)) (rows 15 16 (rgb 0.42 0.43 0.45))
                             (cols 0 1 (rgb 0.42 0.43 0.45)) (cols 15 16 (rgb 0.42 0.43 0.45)))))
(: floorstrips (texture 54 8 5.4 '((fill (rgb 0.13 0.13 0.14)) (stripes 3 2 0 (rgb 0.16 0.16 0.17)) (fbm 8 3 0.15) (relief 1.5 2 0.1))))
; ..the station's lamps: steel fittings, three-sided, on the walls
(: sconcemetal (texture 16 16 0.5 '((fill (rgb 0.42 0.43 0.45)) (noise 4 0.15))))
(: (lamp at n d) (sconce at n d 1.4 sconcemetal))
; ..the sweeper's roller about x, r round, an octagon across the road's way
(: (roller x r) (: a (x - r) b (x + r) y0 8.85 y1 (8.85 + 2.0 * r) k (0.586 * r) p 23.2 q 26.8
   (whole (skin {'all drumsteel}
           (cut [(a + k) y0 p] [a (y0 + k) p] [(a + k) y0 q] (cut [a (y1 - k) p] [(a + k) y1 p] [a (y1 - k) q]
            (cut [b (y0 + k) p] [(b - k) y0 p] [b (y0 + k) q] (cut [(b - k) y1 p] [b (y1 - k) p] [(b - k) y1 q]
             (solid (box [a y0 p] [b y1 q]))))))))))
; ..an office beam level over the street, its end cut to a wedge
(: (beam x) (skin {'all concrete}
             (cut [(x + 1.3) 22.6 22.5] [(x - 1.3) 22.6 22.5] [x 21.6 21]
               (cut [(x - 1.3) 20.6 22.5] [(x + 1.3) 20.6 22.5] [x 21.6 21]
                 (solid (box [(x - 1.3) 20.6 21] [(x + 1.3) 22.6 30.5]))))))

; ..a block between two corners, its upright edges at each corner [x z] in cs cut 0.3 off
(: (block lo hi cs) (: mx (0.5 * (lo 0 + hi 0)) mz (0.5 * (lo 2 + hi 2)) c 0.3
     (foldl (\ b q (: x (q 0) z (q 1) sx (mx > x ? 1.0 -1.0) sz (mz > z ? 1.0 -1.0)
                    (cut [(x + sx * c) (lo 1) z] [x (lo 1) (z + sz * c)] [(x + sx * c) (hi 1) z] b)))
            (solid (box lo hi)) cs)))

;; the natural food center: its floor, walls and stands, the produce on them, the counter's
;; top, the hot bar's wells and the register's screen
(: woodfloor (texture 64 64 2 '((fill (rgb 0.42 0.29 0.17)) (rows 0 1 (rgb 0.25 0.16 0.09)) (rows 16 17 (rgb 0.25 0.16 0.09))
                                (rows 32 33 (rgb 0.25 0.16 0.09)) (rows 48 49 (rgb 0.25 0.16 0.09)) (noise 12 2 0.18) (patches 5 0.2 (shade 0.85)))))
(: shopwall (texture 32 32 2 '((fill (rgb 0.78 0.72 0.58)) (noise 8 0.06))))
(: crate (texture 32 32 0.6 '((fill (rgb 0.55 0.4 0.24)) (rows 9 11 (rgb 0.3 0.2 0.11)) (rows 20 22 (rgb 0.3 0.2 0.11)) (noise 10 2 0.2))))
(: apples (pile-skin 'apple 1 0))
(: potatoes (pile-skin 'potato 1 0))
(: onions (pile-skin 'onion 1 0))
(: cabbages (pile-skin 'cabbage 1 0))
(: countertop (texture 32 32 1 '((fill (rgb 0.2 0.32 0.26)) (noise 6 0.12))))
; ..the hot bar a tile two full hotel pans deep and four along, their foods
(: hotbar (texture 64 24 2 '((fill (rgb 0.6 0.62 0.64))
                             (rect 1 1 15 11 (rgb 0.78 0.55 0.12)) (rect 17 1 31 11 (rgb 0.3 0.5 0.15))
                             (rect 33 1 47 11 (rgb 0.55 0.18 0.08)) (rect 49 1 63 11 (rgb 0.85 0.78 0.55))
                             (rect 1 13 15 23 (rgb 0.92 0.88 0.72)) (rect 17 13 31 23 (rgb 0.62 0.2 0.12))
                             (rect 33 13 47 23 (rgb 0.45 0.32 0.16)) (rect 49 13 63 23 (rgb 0.7 0.6 0.18)) (noise 1 0.25))))
(: regscreen (texture 32 16 0.36 '((fill (rgb 0.05 0.2 0.12)) (rows 3 4 (rgb 0.3 0.95 0.55)) (rows 7 8 (rgb 0.3 0.95 0.55))
                                   (rect 20 10 30 14 (rgb 0.6 1 0.7)))))
;; ..and the cashier's: the sale's lines, its total, the keys under
(: cashscreen (texture 32 24 0.36 '((fill (rgb 0.06 0.08 0.14)) (rows 2 3 (rgb 0.85 0.88 0.95)) (rows 5 6 (rgb 0.85 0.88 0.95))
                                    (rows 8 9 (rgb 0.85 0.88 0.95)) (rect 18 11 30 13 (rgb 1 0.85 0.3))
                                    (rect 2 15 9 19 (rgb 0.3 0.6 0.9)) (rect 11 15 18 19 (rgb 0.3 0.6 0.9)) (rect 20 15 30 22 (rgb 0.3 0.8 0.4))
                                    (rect 2 20 18 22 (rgb 0.8 0.3 0.25)))))
;; ..its kitchen: steel, a quarry tile floor, white tile walls, the range's grates
(: steelk (texture 32 32 1 '((fill (rgb 0.66 0.68 0.7)) (noise 20 1 0.08) (cols 0 1 (shade 0.85)))))
(: quarry (texture 32 32 0.6 '((fill (rgb 0.52 0.2 0.12)) (grid 16 16 1 (rgb 0.3 0.28 0.25)) (noise 4 0.12))))
(: whitetile (texture 32 32 0.6 '((fill (rgb 0.86 0.87 0.85)) (grid 8 8 1 (rgb 0.66 0.67 0.66)) (noise 6 0.04))))
(: burners (texture 64 32 0.8 '((fill (rgb 0.08 0.08 0.09)) (disc 16 16 11 (rgb 0.22 0.22 0.24)) (disc 16 16 8 (rgb 0.08 0.08 0.09))
                                (disc 48 16 11 (rgb 0.22 0.22 0.24)) (disc 48 16 8 (rgb 0.08 0.08 0.09)) (grid 32 32 2 (rgb 0.2 0.2 0.22)))))
;; ..its kitchen: the counter's back in stained boards, black rubber mats holed against
;; slipping, the staff door's brushed steel, and on the shop's side of it its sign
(: counterwood (texture 32 32 0.8 '((fill (rgb 0.42 0.27 0.15)) (grain 8 1 1 10 (shade 0.78)) (rows 0 1 (shade 0.6)) (noise 4 0.12))))
(: kitchmat (feel 'soft (texture 32 32 0.4 '((fill (grey 0.06)) (dots 4 4 1 (grey 0.012)) (bevel 32 32 1 (grey 0.13) (grey 0.03))))))
(: brushed (texture 32 64 1 '((fill (rgb 0.7 0.71 0.72)) (noise 32 1 0.07) (noise 1 64 0.02))))
(: staffsign (texture 80 40 0.6 ([['fill '(grey 0.95)] ['rect 2 2 78 38 '(grey 0.1)] ['rect 4 4 76 36 '(grey 0.95)]]
                                 + type 6 8 2 "EMPLOYEES" '(grey 0.1) + type 24 24 2 "ONLY" '(rgb 0.75 0.08 0.06))))
(: tubwhite (texture 8 8 0.3 '((fill (rgb 0.86 0.87 0.83)) (noise 2 0.05))))
(: lidred (texture 8 8 0.3 '((fill (rgb 0.62 0.1 0.08)))))
(: lidblue (texture 8 8 0.3 '((fill (rgb 0.12 0.24 0.55)))))
(: lidgreen (texture 8 8 0.3 '((fill (rgb 0.16 0.45 0.2)))))
(: lidyellow (texture 8 8 0.3 '((fill (rgb 0.85 0.7 0.12)))))
(: bustub (texture 8 8 0.3 '((fill (grey 0.32)) (noise 2 0.08))))
; ..its drop ceiling, washable tiles on a 0.6 metre grid
(: kitchceil (texture 64 64 1.2 '((fill (grey 0.88)) (noise 1 0.04) (dots 4 4 0.5 (shade 0.93)) (grid 32 32 1 (grey 0.62)))))
(: binlid (texture 8 8 0.3 '((fill (rgb 0.7 0.74 0.76)) (noise 2 0.05))))
(: maple (texture 32 32 0.8 '((fill (rgb 0.8 0.64 0.42)) (grain 8 1 1 10 (shade 0.9)) (noise 4 0.08))))
(: kraft (texture 8 8 0.3 '((fill (rgb 0.66 0.52 0.34)) (noise 2 0.1))))
; ..a muffin tin's cup a tile, so a tin laid on the tiles' lines shows its cups whole
(: muffintin (texture 8 8 0.09 '((fill (rgb 0.6 0.61 0.62)) (disc 4 4 3 (rgb 0.2 0.2 0.21)) (disc 4 4 2 (rgb 0.3 0.3 0.31)))))
(: lettuce (texture 8 8 0.2 '((fill (rgb 0.35 0.62 0.2)) (noise 3 0.3))))
(: tomato (texture 8 8 0.2 '((fill (rgb 0.78 0.15 0.1)) (noise 3 0.2))))
(: cheese (texture 8 8 0.2 '((fill (rgb 0.92 0.75 0.2)) (noise 3 0.15))))
(: onion (texture 8 8 0.2 '((fill (rgb 0.9 0.86 0.8)) (noise 3 0.15))))
(: ham (texture 8 8 0.2 '((fill (rgb 0.85 0.5 0.5)) (noise 3 0.15))))
(: olive (texture 8 8 0.2 '((fill (rgb 0.12 0.1 0.08)) (noise 3 0.3))))
; ..a frame R [x z ux uz dx dz]: a corner of a thing's front, its length along u, its depth
; along d; a point [u y d] in it, a box and a rod across it
(: (rk R p) [(R 0 + p 0 * R 2 + p 2 * R 4) (p 1) (R 1 + p 0 * R 3 + p 2 * R 5)])
(: (rbox R a b) (: p (rk R a) q (rk R b) (box (map (j \ min (p j) (q j)) ^3) (map (j \ max (p j) (q j)) ^3))))
(: (rrod R a b r n t) (rod (rk R a) (rk R b) r n t))
; ..wire shelving in R, len by dep: its posts from bot to top, and a shelf of wire at each y
(: (wire-rack R len dep bot ys top)
   [(map (q \ rrod R [(q 0) bot (q 1)] [(q 0) top (q 1)] 0.012 4 steelk) [[0 0] [len 0] [0 dep] [len dep]])
    (map (y \ [(rrod R [0 y 0] [len y 0] 0.008 4 steelk) (rrod R [0 y dep] [len y dep] 0.008 4 steelk)
               (map (j \ rrod R [(0.05 + 0.17 * j) y 0] [(0.05 + 0.17 * j) y dep] 0.005 4 steelk) ^(int (len / 0.17)))])
         ys)])
; ..a drain standing up out of the floor at x z, r round, its open mouth at y
(: (standpipe x z r y) [(rod [x 8 z] [x y z] r 10 steelk) (rod [x (y - 0.03) z] [x y z] (r + 0.012) 10 steelk)
                        (rod [x y z] [x (y + 0.002) z] (r - 0.01) 10 darkmetal)])
;; ..and its walk-in: black, gridded as a training booth is, its lines astride a tile's edges
;; and laid half a metre on so they meet in its corners; a steel shelf, the cartons; and
;; the pink orb hanging there, mottled and banded so its turning shows, as the others are
(: holotex (texture 64 64 1 '((fill (rgb 0.01 0.012 0.016)) (grid 64 64 1 (rgb 0.12 0.95 0.75))
                              (rows 63 64 (rgb 0.12 0.95 0.75)) (cols 63 64 (rgb 0.12 0.95 0.75))))
   holo (laid holotex 0 [0.5 0.5]) holowall (laid holotex 0 [0.5 0.25]))
(: pinkorb (texture 128 64 8 '((fill (rgb 0.96 0.46 0.7)) (patches 8 0.35 (shade 0.8)) (patches 4 0.2 (rgb 1 0.78 0.9))
                               (noise 6 0.08) (rows 30 34 (shade 0.86)))))
(: shelfsteel (texture 16 16 0.5 '((fill (rgb 0.5 0.52 0.55)) (noise 4 0.15))))
(: cardboard (texture 32 32 0.5 '((fill (rgb 0.62 0.46 0.28)) (noise 8 0.1) (rows 13 19 (rgb 0.5 0.3 0.16)) (disc 26 6 3 (rgb 0.3 0.45 0.15)))))
(: cardtop (texture 32 32 0.5 '((fill (rgb 0.66 0.5 0.31)) (cols 15 17 (rgb 0.82 0.74 0.56)) (noise 8 0.1))))
; ..a produce stand from x0 z0 to x1 z1, sloping down toward face ('n 's 'e or 'w) under a
; pile of KIND
(: (stand x0 z0 x1 z1 face k s) (: at [(0.5 * (x0 + x1)) 8 (0.5 * (z0 + z1))] dx (x1 - x0) dz (z1 - z0)
     deg (face @ 's 0 'n 180 'e 270 'w 90) w (elem face ['s 'n] ? dx dz) d (elem face ['s 'n] ? dz dx)
     [(furnish 'stand at deg {'w w 'd d}) (pile k at deg s {'w w 'd d})]))
; ..a shelf's cartons at y from z 6.78 on, under top: widths and heights by turns, some open
(: (cartons y top k) (: ws [0.5 0.42 0.55 0.46 0.5 0.44 0.52 0.48] hs [0.32 0.4 0.28 0.45 0.36 0.3 0.42 0.34]
     tops [cardtop apples cardtop potatoes cardtop cardtop onions cardtop cabbages cardtop]
     (go z i acc) (: w (ws ((i + k) % 8)) h (min (hs ((3 * i + k) % 8)) (top - y - 0.04))
       (z + w > 10.27 ? acc
          (go (z + w + 0.03) (i + 1) ((whole (skin {'walls cardboard 'floor (tops ((i + 2 * k) % 10))} (solid (box [-26.07 y z] [-25.57 (y + h) (z + w)])))) . acc))))
     (go (6.78 + 0.04 * k) 0 ())))

;; the office tower on the street's north side, east of the office: it comes apart as it
;; rises, its top floors drifting off into slabs and furniture hung in the air, a way up
;; across them to a pink orb over it all; the higher, the lighter the pull
; ..the roofs round it, seen from the climb: gravel
(: gravel (feel 'gravel (texture 32 32 2 '((fill (grey 0.4)) (noise 1 0.35) (noise 6 0.1) (patches 4 0.2 (shade 0.85))))))
; ..the tower: pale panels outside, poured concrete where it is broken
(: cladding (texture 64 64 4 '((fill (rgb 0.66 0.67 0.69)) (noise 6 0.06) (rows 0 2 (shade 0.8)) (cols 0 2 (shade 0.85)) (cols 32 33 (shade 0.9)))))
(: cast (texture 128 128 6
             '((fill (rgb 0.45 0.44 0.43)) (fbm 32 4 0.2) (stain 32 4 0.35 0.3 (shade 0.84)) (fbm 2 2 0.06) (relief 1.5 2 0.12)
               (rows 0 1 (shade 0.88)) (rows 64 65 (shade 0.88)) (dots 42.667 16 0.8 (shade 0.6)))))
; ..the offices: blue-grey carpet, off-white walls, ceiling tiles in a grid
(: carpet (feel 'soft (texture 64 64 2 '((fill (rgb 0.3 0.33 0.39)) (noise 1 0.25) (noise 8 0.1) (patches 5 0.2 (shade 0.9))))))
(: paint (texture 32 32 3 '((fill (rgb 0.8 0.78 0.73)) (noise 6 0.05) (rows 30 32 (shade 0.75)))))
(: ceiltile (texture 32 32 1.2 '((fill (grey 0.84)) (noise 2 0.08) (dots 4 4 0.5 (shade 0.82)) (grid 32 32 1 (grey 0.6)))))
; ..and what is in them: wood desks and doors, grey steel, black screens, dark cloth
(: wood (feel 'wood (texture 32 32 1.6 '((fill (rgb 0.56 0.39 0.23)) (noise 2 12 0.2) (rows 0 1 (shade 0.85))))))
(: greysteel (feel 'metal (texture 16 16 1 '((fill (rgb 0.46 0.48 0.51)) (noise 3 0.12)))))
(: drawers (feel 'metal (texture 32 64 1.3 '((fill (rgb 0.46 0.48 0.51)) (noise 3 0.12) (rows 0 1 (shade 0.6)) (rows 16 17 (shade 0.6))
                                (rows 32 33 (shade 0.6)) (rows 48 49 (shade 0.6)) (rect 12 7 20 9 (grey 0.2)) (rect 12 23 20 25 (grey 0.2))
                                (rect 12 39 20 41 (grey 0.2)) (rect 12 55 20 57 (grey 0.2))))))
(: screen (texture 16 16 0.5 '((fill (rgb 0.04 0.04 0.05)) (noise 4 0.2))))
;; ..the mast the tower was built round: galvanised steel, and red and white high up
(: mastgrey (feel 'metal (texture 32 32 1 '((fill (rgb 0.6 0.62 0.62)) (noise 2 0.1) (patches 4 0.25 (rgb 0.52 0.55 0.5)) (rows 0 1 (shade 0.8))))))
(: mastred (feel 'metal (texture 32 32 1 '((fill (rgb 0.78 0.16 0.1)) (noise 2 0.08) (patches 4 0.2 (shade 0.85))))))
(: mastwhite (feel 'metal (texture 32 32 1 '((fill (grey 0.88)) (noise 2 0.06) (patches 4 0.2 (shade 0.9))))))
(: cloth (feel 'soft (texture 16 16 0.5 '((fill (rgb 0.16 0.17 0.22)) (noise 1 0.3)))))
; ..inside the tower's orb, darker, and at its middle a smiling face that makes for whoever comes in
(: pinkin (texture 128 64 8 '((fill (rgb 0.72 0.24 0.5)) (patches 8 0.35 (shade 0.75)) (patches 5 0.25 (rgb 0.9 0.42 0.68))
                              (noise 6 0.1) (grid 16 16 1 (shade 0.7)))))
(: smiley (texture 64 64 1 '((fill hole) (disc 32 32 30 (rgb 1 0.86 0.2)) (disc 32 36 20 (rgb 0.2 0.12 0.08)) (disc 32 31 20 (rgb 1 0.86 0.2))
                             (disc 22 24 5 (rgb 0.2 0.12 0.08)) (disc 42 24 5 (rgb 0.2 0.12 0.08)))))
; ..the face a herald: once the eye comes within its reach it makes for the eye, faster and
; faster, and meeting it goes on to FILE at ENTRY. drawn flat, facing the eye, both sides. the
; level's own, met by world through its feat's hooks
(: herald-feat
   (: accel 14.0 meet 0.45
      ; ..each still till the eye is within its reach, then after it
      (step st) (: hs (placed st 'herald) dt (peep st 'dt (1.0 / fps)) e (eye-at st)
        ss (peep st 'herald () @ () (: l (map (h \ {'p (h 'at) 'on 0 'v 0.0 'tex (feat-tex st (h 'data 'tex))}) hs) (pin st 'herald l, l)) l l)
        (one i) (: h (hs i 'data) q (ss i) d (c- e (q 'p)) n (sqrt (dot d d))
          (? (st 'done) st
             (n < meet && q 'on) (go! st (h 'file) (h 'entry))
             (!(q 'on)) (n < h 'reach ? (pin q 'on 1) q)
             (: v (q 'v + accel * dt) (pins q 'v v 'p (c+ (q 'p) (c* (min 1.0 (v * dt / n)) d))))))
        (#hs = #ss ? (each ^#hs one) (pin st 'herald ()), st))
      ; ..and those on their way drawn
      (frame st) (: hs (placed st 'herald) ss (peep st 'herald ()) th (st 'th) ph (st 'ph)
        r [(cos th) 0.0 -(sin th)] u [-(sin th * sin ph) (cos ph) -(cos th * sin ph)]
        (one i) (: q (ss i) t (q 'tex) z (0.5 * hs i 'data 'size) p (q 'p) W (t 1) H (t 2)
          (at a b x y) (c+ p (c+ (c* (a * z) r) (c* (b * z) u)) @ c [(c 0) (c 1) (c 2) x y 0.0 1.0 0.0 1.0 1.0 1.0])
          (mesh-shine (mesh-pack (mesh [(at -1.0 1.0 0.0 0.0) (at 1.0 1.0 W 0.0) (at 1.0 -1.0 W H) (at -1.0 -1.0 0.0 H)]
                                       [[0 1 2 (t 0)] [0 2 3 (t 0)] [0 2 1 (t 0)] [0 3 2 (t 0)]]))
                      1.0))
        (#hs = #ss ? (map one (filter (i \ ss i 'on) ^#ss)) ()))
      {'key 'herald 'step step 'frame frame}))
; ..one placed: size across, waiting at at till the eye is within reach
(: (herald-at at size reach t file nm) (play herald-feat at {'size (1.0 * size) 'reach (1.0 * reach) 'tex t 'file file 'entry nm}))

; --- a grav shaft: a column of air over the plan between two corners, from the lower's floor
;     to a room's height over the upper's, lit from foot, middle and head, motes of light
;     streaming through it; who stands in it is carried 'up to the upper floor or 'down to
;     the lower, gathering speed and easing in ---
(: grav-feat
   (: speed 2.8 n 60 mr 0.06                ; how fast it carries, its motes, a mote's radius
      (box q) (q 'data)
      (carry st dt) (: x (st 'px) z (st 'pz) fl (st 'py - eye-h) q (mine st 'grav) v (peep q 'v 0.0)
        in (filter (g \ in-plan g x z) (map box (placed st 'grav)))
        (two? in
         ? (: g <in d ((g 'dir @ 'up (g 'hi 1) (g 'lo 1)) - fl)
              want ((d < 0.0 ? -1.0 1.0) * speed * sat (mag d / 0.8 + 0.08)) v2 (v + (want - v) * sat (3.0 * dt))
              m (v2 * dt) step (mag m > mag d ? d m)
              (pins (pin q 'v v2, st) 'py (fl + step + eye-h) 'held 1 'aloft (g 'lo 1 + 0.05 < fl + step ? 1 0)))
           (pin q 'v 0.0, st)))
      ; ..its motes: each a round glow turned to face the eye, a square round it that facets
      ; lights as a bell from its middle; its own height, speed, and turn about the middle,
      ; from its number
      (motes-of g) (: vs [[-1.0 -1.0] [1.0 -1.0] [1.0 1.0] [-1.0 1.0]] m #vs rg (4194304 + int (1000 * mr))   ; a round glow, its radius in mm
        lo (g 'lo) hi (g 'hi) R (0.4 * min (hi 0 - lo 0) (hi 2 - lo 2))
        (r k) (gem-tray [n] (map (i \ hash01 (i + 101 * k)) ^n))
        C (iota (m * n)) ci (C // n)
        (cor k) (gem-tray [m] (map (c \ c k) vs) ci)
        ts (catmap (t \ map (i \ [(t 0 * n + i) (t 1 * n + i) (t 2 * n + i) rg]) ^n) [[0 1 2] [0 2 3]])
        {'x (0.5 * (lo 0 + hi 0)) 'z (0.5 * (lo 2 + hi 2)) 'y0 (lo 1) 'H (hi 1 + 2.8 - lo 1) 'up (g 'dir @ 'up 1.0 -1.0)
         'h (r 0) 'rad (R * sqrt (r 1)) 'a (tau * r 2) 'sp (0.6 + 0.8 * r 3) 'w (0.3 + 0.6 * r 4)
         'ix (C % n) 'u (mr * cor 0) 'v (mr * cor 1) 'tris (star-tray [(4 * #ts)] (cats ts))})
      ; ..where they have got to at mt, brightest midway along the shaft
      (motes-at m mt) (: u (m 'h + m 'up * m 'sp * speed * mt / m 'H) f (u - floor u)
        an (m 'a + m 'w * mt) X (m 'x + m 'rad * cos an) Z (m 'z + m 'rad * sin an) Y (m 'y0 + m 'H * f)
        b (2.2 * sin (pi * f)) ix (m 'ix) (g t) (t ix) B (g b)
        [(lace [(g X) (g Y) (g Z) (m 'u) (m 'v) (0.45 * B) (0.75 * B) B]) (m 'tris)])
      (frame st) (: q (mine st 'grav)
        ms (peep q 'motes () @ () (: l (map (motes-of * box) (placed st 'grav)) (pin q 'motes l, l)) l l)
        (map (m \ motes-at m (st 'mt)) ms))
      {'key 'grav 'carry carry 'frame frame}))
(: (grav lo hi dir) (: a (map (k \ min (lo k) (hi k)) ^3) b (map (k \ max (lo k) (hi k)) ^3)
     x (0.5 * (a 0 + b 0)) z (0.5 * (a 2 + b 2)) c [0.3 0.65 1.0]
   [(room a [(b 0) (b 1 + 3.0) (b 2)])
    (light-from [x (a 1 + 0.05) z] [0 1 0] c 5.0 0.4)
    (light-from [x (0.5 * (a 1 + b 1 + 3.0)) z] () c (0.5 * (b 1 - a 1) + 2.5) 0.6)
    (light-from [x (b 1 + 2.9) z] [0 -1 0] c 5.0 0.4)
    (play grav-feat a {'lo a 'hi b 'dir dir})
    (shape 'grav "pp_" 'square)]))

; the pieces, each standing with its top at y: a floor slab w by d, and the furniture
(: (slab x y z w d) (skin {'floor carpet 'walls cast 'ceiling cast}
                      (solid (box [(x - 0.5 * w) (y - 0.3) (z - 0.5 * d)] [(x + 0.5 * w) y (z + 0.5 * d)]))))
(: (desk x y z) (furnish 'desk [x (y - 0.75) z] 0 {'skin {'top wood 'frame wood}}))
(: (cabinet x y z) (furnish 'cabinet [x (y - 1.3) z] 0 {'drawers 0 'skin {'body {'walls drawers 'floor greysteel 'ceiling greysteel}}}))
(: (officedoor x y z) (fit {'all wood} (box [(x - 0.45) (y - 0.05) (z - 1.0)] [(x + 0.45) y (z + 1.0)])))
(: (copier x y z) [(fit {'all greysteel} (box [(x - 0.5) (y - 1.0) (z - 0.35)] [(x + 0.5) (y - 0.06) (z + 0.35)]))
                   (fit {'all screen} (box [(x - 0.45) (y - 0.06) (z - 0.3)] [(x + 0.45) y (z + 0.3)]))])
; ..a swivel chair facing deg
(: (chair x y z deg) (furnish 'chair [x (y - 0.45) z] deg {'w 0.5 'd 0.5 'h 0.95 'top 0.08 'leg 0.03 'legs 'star
                                                       'skin {'soft cloth 'frame greysteel 'feet screen}}))
(: (tile x y z) (fit {'all ceiltile} (box [(x - 0.3) (y - 0.02) (z - 0.3)] [(x + 0.3) y (z + 0.3)])))
(: (monitor x y z) [(fit {'all screen} (box [(x - 0.26) y (z - 0.03)] [(x + 0.26) (y + 0.34) (z + 0.03)]))
                    (fit {'all greysteel} (box [(x - 0.1) (y - 0.02) (z - 0.1)] [(x + 0.1) y (z + 0.1)]))])
; ..a piece by its name, turned deg about its middle
(: (piece p) (: k (p 0) x (p 1) y (p 2) z (p 3)
   (turn (p 4) [x z] [(k @ 'slab (slab x y z 3.2 3.2) 'desk (desk x y z) 'cabinet (cabinet x y z) 'door (officedoor x y z)
                          'copier (copier x y z) 'chair (chair x y z 180) 'tile (tile x y z) (monitor x y z))])))

; ..a chair at the desk at x z on the floor at y, turned to it as one was left, a little askew and pulled out
(: (sat x y z) (: k (sin (1.7 * x + 0.91 * y + 0.3 * z)) (chair (x + 0.12 * k) (y + 0.453) (z - 0.9 - 0.1 * k * k) (24.0 * k))))
; the tower's floors, four metres each, the offices between [-9.7 -9.7] and [9.7 9.7], the
; ground floor's south window parted for the door; the furniture a hair over the carpet, so
; it does not cut the floor
(: (storey k) (: y (4 * k)
   [(skin {'floor carpet 'walls paint 'ceiling ceiltile} (room [-9.7 y -9.7] [9.7 (y + 3.7) 9.7]))
    (k = 0 ? [(window [-8 0.9 -10] [-2 2.9 -9.7] glass) (window [2 0.9 -10] [8 2.9 -9.7] glass)]
             (window [-8 (y + 0.9) -10] [8 (y + 2.9) -9.7] glass))
    (window [-8 (y + 0.9) 9.7] [8 (y + 2.9) 10] glass)
    (window [-10 (y + 0.9) -8] [-9.7 (y + 2.9) 8] glass) (window [9.7 (y + 0.9) -8] [10 (y + 2.9) 8] glass)
    (strip-light [-7.5 (y + 3.7) 0]) (strip-light [3 (y + 3.7) -7.5])
    (desk -6 (y + 0.753) 7.5) (sat -6 y 7.5) (monitor -6 (y + 0.756) 7.7)
    (desk -2 (y + 0.753) 7.5) (sat -2 y 7.5)
    (desk -6 (y + 0.753) -7.5) (sat -6 y -7.5) (cabinet -9.2 (y + 1.303) -4) (cabinet -9.2 (y + 1.303) -3.4)]))
; ..the stairs up from floor k: twenty-two treads of 4/22 m up and a quarter along, by turns
; north up against the east wall and south beside it, clear of the mast, through a hole in the floor over them; skip
; the steps left out
(: (stair k skip) (: y (4 * k) up (k % 2 = 0) x0 (up ? 7.7 5.6) x1 (up ? 9.6 7.5) rise (4.0 / 22.0)
   (z i) (up ? (-3 + 0.25 * i) (2.5 - 0.25 * i - 0.25))
   [(skin {'floor carpet 'walls paint 'ceiling ceiltile} (air (box [x0 (y + 3.6) -3] [x1 (y + 4.05) 2.5])))
    (map (i \ (skin {'floor carpet 'walls cast} (solid (box [x0 (y + rise * i) (z i)] [x1 (y + rise * (i + 1)) (z i + 0.25)]))))
         (filter (i \ !(elem i skip)) ^22))]))

;; the mast the tower was built round, as the sign has it, GTX's: four legs from the ground
;; floor's carpet to a walk under the orb, nearer as they rise, the floors pierced where they
;; pass; a cross of bars on each face of each storey. over the roof a level each a jump apart
;; at the pull there, a beam set in from each face by turns, so they wind up the mast and one
;; is climbed from the next where they cross, and girders round the faces by turns;
;; braces there seen and never in the way. over the walk a mast into the orb, steps round it
(: orb-at [0 112 0])
(: tower-pull [[33 9.8] [53 5.0] [79 2.6] [109 1.4]])
(: mast-top 88.0)
; ..the legs' half width at height y
(: (mast-w y) (5.0 - 4.1 * y / mast-top))
; ..the pull at height y in the tower, held past the table's ends
(: (pull-at y) (: w (y + 9.0) g tower-pull n #g
   (seg p q) (w < p 0 ? [] (w >= q 0 ? [] [(p 1 + (q 1 - p 1) * (w - p 0) / (q 0 - p 0))]))
   hit (catmap (i \ seg (g i) (g (i + 1))) ^(n - 1))
   (two? hit ? <hit (w < (g 0 0) ? (g 0 1) (g (n - 1) 1)))))
; ..from level to level: under what a jump and a pull up reach there, jump-v 4.4 a second, and
; never so far apart that a jump runs under the next before it is high enough
(: (rung y) (min 2.4 (0.8 * (9.68 / pull-at y + 0.6))))
(: (rungs y top) (y > top ? [] ([y] + rungs (y + rung y) top)))
; ..the levels on the mast, and over its top the steps on to under the orb
(: mast-ys (rungs (24.0 + rung 24.0) (mast-top - 0.5)))
(: step-ys (rungs (mast-ys (#mast-ys - 1) + rung (mast-ys (#mast-ys - 1))) (orb-at 1 - 6.5)))
; ..a level's steel: grey low, red and white by turns over 60
(: (mast-skin i y) (y < 60.0 ? mastgrey (i % 2 = 0 ? mastred mastwhite)))
; ..level i at y: a beam 0.8 m wide set in from a face, north, east, south, west by turns, face
; to face, so they wind up the mast crossing one another, one over another only four levels
; up; and its girders, 0.6 m wide, along two opposite faces between the legs, short of them, so
; neither cuts the other
(: (level-at i y) (: w (mast-w y) t (mast-skin i y) a (max 0.35 (min (0.6 * w) (w - 0.75))) b (w + 0.3) f (i % 4) s (f < 2 ? 1 -1)
   [(whole (skin {'all t} (solid (f % 2 = 0 ? (box [(0.0 - b) (y - 0.3) (s * a - 0.4)] [b y (s * a + 0.4)])
                                              (box [(s * a - 0.4) (y - 0.3) (0.0 - b)] [(s * a + 0.4) y b])))))
    (map (s \ whole (skin {'all t} (solid (i % 2 = 0
                                            ? (box [(0.4 - w) (y - 0.25) (s * w - 0.3)] [(w - 0.4) y (s * w + 0.3)])
                                            (box [(s * w - 0.3) (y - 0.25) (0.4 - w)] [(s * w + 0.3) y (w - 0.4)])))))
         [-1 1])]))
; ..a face's corners at height y, the face on side s of x (e 1) or of z (e 0), going across it
(: (face-at e s y a) (: w (mast-w y) (e = 1 ? [(s * w) y (a * w)] [(a * w) y (s * w)])))
; ..a bar's square of points about c, crossways to the face e
(: (bar-ring c e d r) (: n (e = 1 ? [1.0 0.0 0.0] [0.0 0.0 1.0]) l (sqrt (d 0 * d 0 + d 1 * d 1 + d 2 * d 2))
   u [(d 0 / l) (d 1 / l) (d 2 / l)] m [(u 1 * n 2 - u 2 * n 1) (u 2 * n 0 - u 0 * n 2) (u 0 * n 1 - u 1 * n 0)]
   (at a b) [(c 0 + r * (a * n 0 + b * m 0)) (c 1 + r * (a * n 1 + b * m 1)) (c 2 + r * (a * n 2 + b * m 2))]
   [(at 1 1) (at -1 1) (at -1 -1) (at 1 -1) (at 1 1)]))
; ..the two bars crossing face e side s between heights y0 and y1, as a drape's rows
(: (cross-rows e s y0 y1) (: (bar a b) (: p (face-at e s y0 a) q (face-at e s y1 b) d [(q 0 - p 0) (q 1 - p 1) (q 2 - p 2)]
                                         [(bar-ring p e d 0.07) (bar-ring q e d 0.07) [() () () () ()]])
   (bar -1 1 + bar 1 -1)))
; ..or solid, where the offices are walked round them: short of the legs, and the two a hair
; apart across the face, so none cuts another
(: (cross-rods e s y0 y1) (map (a \ (: p (face-at e s y0 a) q (face-at e s y1 (0 - a)) d (map (k \ q k - p k) ^3)
                                     t (0.35 / sqrt (d 0 * d 0 + d 1 * d 1 + d 2 * d 2)) o (0.09 * a) n (e = 1 ? [o 0.0 0.0] [0.0 0.0 o])
                                     (at u) (map (k \ p k + u * d k + n k) ^3)
                                     (rod (at t) (at (1.0 - t)) 0.08 6 mastgrey)))
                               [-1 1]))
; ..the legs in pieces from level to level, each piece's box close about it, so a girder by a leg
; cuts none of it
(: leg-ys ([0.05] + map (k \ 4.0 * k + 4.0) ^6 + mast-ys + [mast-top]))
(: mast [(map (c \ map (i \ (: y0 (leg-ys i) y1 (leg-ys (i + 1))
                                (rod [(c 0 * mast-w y0) y0 (c 1 * mast-w y0)] [(c 0 * mast-w y1) y1 (c 1 * mast-w y1)] 0.22 6 mastgrey)))
                    ^(#leg-ys - 1))
              [[-1 -1] [1 -1] [1 1] [-1 1]])
         ; ..the storeys' crosses, from floor to ceiling
         (catmap (k \ catmap (e \ catmap (s \ cross-rods e s (4.0 * k + 0.05) (4.0 * k + 3.65)) [-1 1]) [0 1]) ^6)
         (map (i \ level-at i (mast-ys i)) ^#mast-ys)
         ; ..each face's bars from girder to the next on it
         (wrapped 2 (drape mastgrey (catmap (i \ catmap (s \ cross-rows (i % 2) s (mast-ys i) (mast-ys (i + 2))) [-1 1]) ^(#mast-ys - 2))))
         ; ..the walk round the top outside the legs, its beacons at the corners
         (: a (mast-w mast-top + 0.35) b (mast-w mast-top + 1.5) y mast-top
            [(map (s \ whole (skin {'all mastgrey} (solid (box [(0.0 - b) (y - 0.25) (s > 0 ? a (0.0 - b))] [b y (s > 0 ? b (0.0 - a))])))) [-1 1])
             (map (s \ whole (skin {'all mastgrey} (solid (box [(s > 0 ? a (0.0 - b)) (y - 0.25) (0.0 - a)] [(s > 0 ? b (0.0 - a)) y a])))) [-1 1])
             (map (c \ blink (bulb [(c 0 * (b - 0.1)) (y + 0.15) (c 1 * (b - 0.1))] (rgb 1 0.06 0.03))) [[-1 -1] [1 -1] [1 1] [-1 1]])])
         (rod [0 mast-top 0] [0 (orb-at 1 + 2.0) 0] 0.3 8 mastwhite)
         ; ..the steps round it, a quarter turn each
         (map (i \ (: a (1.5708 * i) y (step-ys i)
                     (whole (skin {'all (i % 2 = 0 ? mastred mastwhite)} (solid (box [(1.1 * cos a - 0.45) (y - 0.15) (1.1 * sin a - 0.45)]
                                                                                     [(1.1 * cos a + 0.45) y (1.1 * sin a + 0.45)]))))))
              ^#step-ys)])

(: route [['slab 1.84 36.75 8.81 13.58]
          ['slab -3.27 37.52 9.35 6.52]
          ['copier -6.26 38.31 6.47 52.45]
          ['copier -8.48 39.13 3.02 7.74]
          ['cabinet -8.95 39.98 -0.92 8.16]
          ['cabinet -7.66 40.86 -4.72 50.89]
          ['slab -4.13 41.77 -8.87 52.47]
          ['slab 1.24 42.73 -10.17 35.7]
          ['slab 5.84 43.73 -6.84 77.26]
          ['slab 8.77 44.77 -2.01 48.66]
          ['slab 8.6 45.83 3.71 61.38]
          ['slab 5.18 46.91 8.38 57.5]
          ['desk 0.09 48.02 9 64.09]
          ['slab -5.71 49.15 7.86 44.68]
          ['copier -8.46 50.31 3.81 28.27]
          ['door -8.86 51.51 -1.59 22.36]
          ['slab -6.92 52.73 -7.48 21.97]
          ['slab -1.41 53.99 -10.25 78.76]
          ['door 4.01 55.29 -8.14 88.22]
          ['slab 8.42 56.64 -3.57 14.85]
          ['desk 8.75 58.03 2.13 44.01]
          ['slab 7.46 59.47 9.11 6.99]
          ['copier 2.47 60.98 11.96 78.79]
          ['slab -4.31 62.55 10.39 31.52]
          ['door -9.67 64.2 6.64 41.06]
          ['slab -14.39 65.93 0.45 42.67]
          ['slab -9.99 67.78 -6.2 63.13]
          ['door -3.62 69.74 -9.82 34.72]
          ['slab 4.22 71.8 -7.95 41.55]
          ['slab 9.5 73.93 -1.8 44.43]
          ['slab 9.13 76.14 6.61 11.64]
          ['slab 1.55 78.45 10.55 82.51]
          ['door -5.88 80.85 6.81 40.43]
          ['copier -8.99 83.38 -0.49 12.32]
          ['desk -6.66 86.04 -8.98 25.06]
          ['desk 1.32 88.87 -14.04 61.45]
          ['desk 11.17 91.89 -12.61 13.58]
          ['slab 14.62 95.09 -1.97 59.27]])
(: adrift [['chair 2.55 43.49 -4.56 1.47]
          ['tile -8.83 71.91 9.49 248.58]
          ['chair -10.94 80.04 -9.96 164.39]
          ['cabinet 20.57 80.36 -6.42 143.31]
          ['monitor -12.4 59.63 1.45 24.25]
          ['chair 4.69 55.16 7.64 36.86]
          ['chair -15.35 100.22 -3.6 25.31]
          ['desk -6.38 76.95 6.28 216.82]
          ['door 10.49 66.12 9.29 172.94]
          ['chair 6.74 85.48 8.6 172.3]
          ['desk -18.05 45.19 -1.86 52.78]
          ['tile 15.1 69.08 2.59 250.63]
          ['monitor -6.67 42.36 7.4 191.73]
          ['monitor -9.5 46.51 17.37 290.19]
          ['door -1.31 46.78 -20.51 128]
          ['chair 5.47 50.68 0.97 69.71]
          ['desk -9.21 89.83 13.69 343.8]
          ['desk 11.9 65.48 -18.63 287.87]
          ['monitor -3.52 97.32 -5.59 172.09]
          ['cabinet 19.9 59.29 -3.58 267.61]
          ['chair 3.58 103.49 5.56 54.41]
          ['door 7.71 40.82 -20.81 236.62]])

; where the orb hangs, and the platform with the telescope trained on it
(: scope-at [19 97.6 6])
(: (aim a) (: dx (orb-at 0 - scope-at 0) dz (orb-at 2 - scope-at 2) dy (orb-at 1 - scope-at 1 - 1.3)
   (a @ 'deg (atan2 dx dz * 180 / 3.14159265) (atan2 dy (sqrt (2 dx + 2 dz)) * 180 / 3.14159265))))

;; the blocks round the street and the climb, solid to their own roofs over air open to the
;; sky: [x0 z0 x1 z1 top skin], those behind a street's building at its height and in its
;; stuff, the rest a storey or more apart from each other, those under the climb to catch
;; a fall at heights of their own; the air's edge stops a body on them as a void's does
(: near-lo [-65.0 -10.0] near-hi [80.0 90.0] city-low 8.85)
(: near-skin {'walls facade 'floor gravel})
(: near
   [; ..south of the street, behind its buildings, and a row behind them
    [-65 0 -45 8.2 36.85 near-skin] [-45 0 -33 8.2 22.5 {'all grime}] [-33 0 -20 8.2 22.5 {'all concrete}]
    [-20 0 -5.5 8.2 28.6 {'all concrete}] [-5.5 0 12 8.2 15.5 {'all concrete}] [12 0 27 8.2 26.2 {'all concrete}]
    [27 0 42 8.2 21.2 {'all darkmetal}] [42 0 45 8.2 30.5 {'all darkmetal}] [45 0 60 8.2 40.85 near-skin]
    [60 0 80 8.2 24.85 near-skin]
    [-65 -10 -40 0 28.85 near-skin] [-40 -10 -20 0 40.85 near-skin] [-20 -10 0 0 20.85 near-skin]
    [0 -10 20 0 36.85 near-skin] [20 -10 40 0 32.85 near-skin] [40 -10 60 0 44.85 near-skin] [60 -10 80 0 32.85 near-skin]
    ; ..west of it, behind the food center, the yard's far wall and the block north
    [-65 8.2 -45 20.5 22.5 {'all grime}] [-65 20.5 -55 33 45.0 {'all facade}] [-65 33 -45 47 26.0 {'all concrete}]
    ; ..east of it, behind the dark block, then fronting the street's end and under the climb
    [45 8.2 60 20.5 30.5 {'all panels}] [45 20.5 60 33 36.85 near-skin] [45 33 60 47 24.85 near-skin]
    [60 8.2 80 28 44.85 near-skin] [60 28 80 47 28.85 near-skin]
    ; ..north of it, behind the food center's neighbour, the court's wall and the office
    [-65 47 -45 56 40.85 near-skin] [-45 47 -33 56 26.0 {'all concrete}] [-33 47 -18 56 33.0 {'all concrete}]
    [-18 47 18 56 31.5 {'all concrete}] [45 47 60 56 40.85 near-skin] [60 47 80 56 20.85 near-skin]
    [-65 56 -45 70 28.85 near-skin] [-45 56 -25 70 36.85 near-skin] [-25 56 -5 70 24.85 near-skin]
    [-5 56 5 70 40.85 near-skin] [5 56 18 70 36.85 near-skin] [18 56 32 70 24.85 near-skin]
    [32 56 45 70 32.85 near-skin] [45 56 60 70 28.85 near-skin] [60 56 80 70 36.85 near-skin]
    [-65 70 -40 90 24.85 near-skin] [-40 70 -15 90 40.85 near-skin] [-15 70 10 90 28.85 near-skin]
    [10 70 35 90 44.85 near-skin] [35 70 60 90 20.85 near-skin] [60 70 80 90 32.85 near-skin]])
; ..the air over them all, laid under everything in the street so its own carves what it
; must, then the blocks
(: near-air (skin {'floor roadmetal} (void [(near-lo 0) city-low (near-lo 1)] [(near-hi 0) 45 (near-hi 1)])))
(: near-blocks (map (q \ skin (q 5) (solid (box [(q 0) city-low (q 1)] [(q 2) (q 4) (q 3)]))) near))
; ..their faces on the air's edge, where no air meets them, laid as drapes for the eye
(: (near-edge q) (: x0 (q 0) z0 (q 1) x1 (q 2) z1 (q 3) y0 city-low y1 (q 4)
   (side a b) (drape facade [[[(a 0) y0 (a 1)] [(b 0) y0 (b 1)]] [[(a 0) y1 (a 1)] [(b 0) y1 (b 1)]]])
   (filter two? [(z0 = near-lo 1 ? (side [x0 z0] [x1 z0]) ()) (x1 = near-hi 0 ? (side [x1 z0] [x1 z1]) ())
                 (z1 = near-hi 1 ? (side [x1 z1] [x0 z1]) ()) (x0 = near-lo 0 ? (side [x0 z1] [x0 z0]) ())])))

;; the city round about, for the eye alone: the ground at the street's, a street round the
;; blocks by it, and blocks standing up off it out past where the haze takes them. drapes,
;; not brushes: nothing to walk on, nothing lit apart
(: city-lot 20.0 city-n 20 city-at [7.5 40.0] city-gap 10.0)
(: (city-u i j k) (sin (i * 12.9898 + j * 78.233 + k * 37.719) * 43758.5453 @ v (v - floor v)))
; ..a lot's block, or () for bare ground: its plan inset off the lot's edges, two storeys of
; four metres and up to ten more, now and then a tower
(: (city-block i j) (: x (city-at 0 + city-lot * i) z (city-at 1 + city-lot * j) r (0.5 * city-lot) u (city-u i j 0)
   (u < 0.1 ? ()
      (: a (2.0 + 4.0 * city-u i j 1) b (2.0 + 4.0 * city-u i j 2) c (2.0 + 4.0 * city-u i j 3) e (2.0 + 4.0 * city-u i j 4)
         h (4.0 * (2 + int (u * u * 11.0) + (u > 0.95) * int (200.0 * (u - 0.95))))
         [(x - r + a) (z - r + b) (x + r - c) (z + r - e) (city-low + h)]))))
(: (city-clear? q) (q 2 < near-lo 0 - city-gap || near-hi 0 + city-gap < q 0 || q 3 < near-lo 1 - city-gap || near-hi 1 + city-gap < q 1))
(: city-blocks (filter (q \ two? q && city-clear? q)
                 (catmap (i \ map (j \ city-block (i - city-n) (j - city-n)) ^(2 * city-n + 1)) ^(2 * city-n + 1))))
; ..each block four walls of storeys and a gravel roof, its foot a hair under the ground
(: (city-walls q) (: y0 (city-low - 0.1) y1 (q 4) (ring y) [[(q 0) y (q 1)] [(q 2) y (q 1)] [(q 2) y (q 3)] [(q 0) y (q 3)] [(q 0) y (q 1)]]
   [(drape facade [(ring y0) (ring y1)])
    (drape gravel [[[(q 0) y1 (q 1)] [(q 2) y1 (q 1)]] [[(q 0) y1 (q 3)] [(q 2) y1 (q 3)]]])]))
; ..and the ground, every tile on one set of lines so no corner of one falls along the edge
; of the next to open a crack, tiles three lots across, none over the blocks by the street
(: city-edge (city-lot * (city-n + 0.5)))
(: (city-span a b) (: n (int ((b - a) / (3.0 * city-lot)) + 1) (map (i \ a + (b - a) * i / n) ^n)))
(: (city-lines l) (cat (catmap (i \ city-span (l i) (l (i + 1))) ^(#l - 1)) [(l (#l - 1))]))
(: city-xs (city-lines [(city-at 0 - city-edge) (near-lo 0) (near-hi 0) (city-at 0 + city-edge)]))
(: city-zs (city-lines [(city-at 1 - city-edge) (near-lo 1) (near-hi 1) (city-at 1 + city-edge)]))
(: (city-pairs l) (map (i \ [(l i) (l (i + 1))]) ^(#l - 1)))
(: city-ground (catmap (a \ catmap (b \ near-lo 0 <= a 0 && a 1 <= near-hi 0 && near-lo 1 <= b 0 && b 1 <= near-hi 1 ? ()
                                          [(drape gravel [[[(a 0) city-low (b 0)] [(a 1) city-low (b 0)]] [[(a 0) city-low (b 1)] [(a 1) city-low (b 1)]]])])
                                (city-pairs city-zs)) (city-pairs city-xs)))
(: city [city-ground (map near-edge near) (map city-walls city-blocks)])



; ..far traffic, and a music box now and then: the level's own hums, each keeping its memory
(: town-feat
   (:
    car-slot 1.7 car-odds 0.75 car-reach 6 car-far 0.04 traffic-k 0.5
    tune-notes [12.0 15.0 17.0 19.0 24.0 27.0] tune-slot 90.0 tune-start 20.0 tune-odds 0.7 tune-gap 0.9
    tune-ring 2.6 tune-k 0.09
    tune-space (gem-tray [16] [(1.0 * song-rate) 0.0 0.0 0.004 0.23 0.0 0.0 0.42 0.55 0.35 1.0 0.7 4.0 1.6 0.45 0.0])
    ; ..traffic a street or two off: cars going by, no engine nor horn, each a swell of the air
    ; it pushes and its tyres on the road as it nears and passes, softer and slower the further
    ; off, quicker the faster, brighter coming than going; heard alike wherever it is. a car in a
    ; slot of car-slot seconds by its slot's die, as [when speed off loud]; noise through a
    ; lowpass for the air and a bandpass for the tyres, mem their memory, a hair more traffic
    ; further still under it
    (car k) (: nz (cite 'play 'vnoise) (u j) (0.5 + 0.5 * nz (k * 8 + 4099 + j)) d (14.0 + 22.0 * u 3)
      (u 0 < car-odds ? [((k + u 1) * car-slot) (10.0 + 9.0 * u 2) d ((0.5 + 0.5 * u 4) * 14.0 / d)] ()))
    (traffic-at t mem) (: ks (cite 'dsp 'sweep) nz (cite 'play 'vnoise) k0 (int (t 0 / car-slot)) mid (t (#t // 2))
      cs (filter two? (map (j \ car (k0 - car-reach + j)) ^(2 * car-reach + 1)))
      (x c u) ((u - c 0) * c 1 / c 2)
      (e c u) (c 3 / (1.0 + 2 (x c u)))
      E (foldl (\ a c (a + e c t)) (t * 0.0 + car-far) cs)
      w (foldl (\ a c (a + e c mid)) car-far cs)
      b (foldl (\ a c (: xm (x c mid) (a + e c mid * (0.5 - 0.4 * xm / (1.0 + abs xm))))) (0.5 * car-far) cs / w)
      m (two? mem ? mem [() ()]) src (nz (frame-at t)) f0 (1.0 * frame-at (t 0))
      (fl s c q bd) (ks src s (gem-tray [8] [(1.0 * song-rate) f0 c 0.0 0.0 0.0 q bd]))
      (? !ks ((t * 0.0) . mem)
         (: a (fl (m 0) (110.0 + 380.0 * b) 0.7 0.0) r (fl (m 1) (900.0 + 1300.0 * b) 1.1 1.0)
            ((traffic-k * E * (<a + 0.2 * <r)) . [>a >r]))))
    ; ..a music box now and then, in a reverb: in one tune-slot in tune-odds the first four to six
    ; of tune-notes tune-gap apart, the last held longer, begun in the slot's first tune-start
    ; seconds at a time its die picks, so a minute and more lies between one and the next. mem
    ; [the reverb's memory, the voices struck, by their frame]
    (tune-at t mem) (: mk (cite 'play 'mkvoice) nz (cite 'play 'vnoise) sp (cite 'dsp 'space)
      ix (frame-at t) i0 (ix 0) i1 (ix (#ix - 1)) k0 (int (t 0 / tune-slot))
      (u k j) (0.5 + 0.5 * nz (k * 16 + 9001 + j))
      (notes k) (? (k < 0 || tune-odds <= u k 0) ()
                   (: n (4 + int (2.999 * u k 2)) s (k * tune-slot + tune-start * u k 1)
                      (map (i \ [(frame-at (s + i * tune-gap)) (tune-notes i) (i = n - 1 ? 1.6 1.0) 0.7]) ^n)))
      ns (filter (q \ q 0 <= i1 && i0 < q 0 + int (q 2 * tune-ring * song-rate) + 2) (notes (k0 - 1) + notes k0))
      vs (two? mem ? (mem 1) {}) was (foldl (\ a q (pin a (q 0) (peep vs (q 0) () @ () (mk (q 0) {'s "box" 'note (q 1) 'gain (q 3) 'legato (q 2 * tune-ring)} song-rate) v v))) {} ns)
      y (foldl (\ a q (was (q 0) @ v (two? v ? (a + v 1 ix) a))) (t * 0.0) ns)
      (wet m k) (sp y y m tune-space @ r (? (charm? r && k) (wet (cask r) 0) (two? r) [r m] [(y . y) m]))   ; asked twice, then dry
      (? !sp ((tune-k * y) . [() was]) (wet (two? mem ? (mem 0) ()) 1 @ w ((tune-k * <(w 0) . tune-k * >(w 0)) . [(w 1) was]))))
    {'key 'town 'hums {'traffic [traffic-at (\ st 1.0) 'kept] 'musicbox [tune-at (\ st 1.0) 'kept]}}))

(level "the station"
  (textures {'wall concrete 'floor concrete 'ceiling concrete 'door steel 'train carbody})
  ; the start inside the car, facing its door
  (start [0 -9 -5.9] 0 0)
  ; first a second of a clear noon sky, broken cloud, looking up; then the car
  (shot 1 (sky 13 'partly) 30 55)
  ; a dim light everywhere, the lamps' thrown back off the concrete
  (ambient (rgb 0.15 0.15 0.16))
  ; the hall, 38 metres across, fourteen high and 16 long
  (skin {'floor hallfloor} (room [-19 -9 0] [19 5 16]))
  ; the platform, its floor a grate, its ends in line with the hallways' outer walls, and
  ; the track a metre below it running on into the tunnels, under the car's floor, cabling
  ; on the walls up to the platform
  (skin {'floor grate} (room [-11 -9 -4.52] [11 2 0]))
  ; ..the tunnels either side a little wider than the track along the platform: a pair of
  ; pilasters every car's length, their faces in line with the platform's walls; between
  ; each pair a recess of cabling in the ceiling and a footlight low on the south wall, and
  ; under every other recess a strip across
  (mirror-x 0
   [(skin {'all concrete} (room [-70 -10 -7.9] [-11 -4 -4.22]))
    (map (j \ (: x (-20 - (9 * j))
                [(skin {'all concrete} (solid (box [(x - 0.3) -10 -7.9] [(x + 0.3) -4 -7.6])))
                 (skin {'all concrete} (solid (box [(x - 0.3) -10 -4.52] [(x + 0.3) -4 -4.22])))])) ^6)
    (map (j \ (: a (-19.7 - (9 * j)) b (j = 0 ? -11 (-11.3 - (9 * j))) m (-15.5 - (9 * j))
                [(skin {'all cabling} (air (box [a -4 -7.6] [b -3.6 -4.52])))
                 (dim 0.35 (lamp [m -9.6 -7.9] [0 0 1] [0 -1 0]))
                 (j % 2 = 0 ? [(dim 0.35 (strip-light [m -3.7 -6.06]))] ())])) ^6)])
  ; ..and on the first stretch of each one's south wall a red beacon: the east's dark but for
  ; a flash once a second, the west's lit but for a moment every four
  (beacon 1.0 0.12 (bulb [15.5 -6.5 -7.8] (rgb 1 0.06 0.03)))
  (beacon 4.0 3.7 (bulb [-15.5 -6.5 -7.8] (rgb 1 0.06 0.03)))
  (skin {'walls cabling 'floor rails} (room [-70 -10 -7.6] [70 -9 -4.52]))
  (room [-11 -9 -7.6] [11 2 -4.52])
  (room [-70 -9 -7.6] [70 -4 -4.52])
  ; solid blocks standing in from the side walls, mirrored about x 0, their corners out in
  ; the air chamfered; the hallway between them and each wing's chamber south open onto
  ; the platform
  (mirror-x 0
   [(block [-19 -9 0] [-11 5 4] [[-11 4]])
    (block [-7 -9 0] [-3 5 4] [[-7 0] [-3 0] [-7 4] [-3 4]])
    (block [-15 -9 8] [-11 5 10] [[-15 8] [-11 8]])
    (block [-7 -9 8] [-3 5 10] [[-7 8] [-3 8]])
    (solid (box [-19 -9 16] [-3 5 10]))
    ; ..buttresses from the back blocks over to the front ones, a lamp under each foot
    ; looking down the wall and one across from it on the front block
    (buttress -13) (buttress -5)
    (lamp [-13 -3.1 8] [0 0 -1] [0 -1 0]) (lamp [-5 -3.1 8] [0 0 -1] [0 -1 0])
    (lamp [-13 -3.1 4] [0 0 1] [0 -1 0]) (lamp [-5 -3.1 4] [0 0 1] [0 -1 0])
    ; ..and on the platform side of the middle pillar, two thirds as high
    (lamp [-5 -5.07 0] [0 0 -1] [0 -1 0])
    ; ..and either side of the shafts' alcove one looking at its north wall, midway up
    ; between the doorways' heads and the lowest panes
    (lamp [-3 -5.15 13] [1 0 0] [0 0 1])
    ; ..the railing along the platform's edge, open across the car's door: a plinth, posts
    ; and a rail
    (skin {'floor sconcemetal} (solid (box [-11 -9 -4.52] [-1 -8.6 -4.36])))
    (repeat 8 [-1.41 0 0] [(skin {'all sconcemetal} (solid (box [-1.06 -8.6 -4.47] [-1 -8.0 -4.41])))])
    (skin {'all sconcemetal} (solid (box [-11 -8.0 -4.48] [-1 -7.94 -4.4])))
    ; ..vents low on the front blocks' north faces
    (decal [-16.5 -8.5 4.005] [0 0 1] [0 1 0] 0.6 0.6 vent) (decal [-13.5 -8.5 4.005] [0 0 1] [0 1 0] 0.6 0.6 vent)
    (decal [-5 -8.5 4.005] [0 0 1] [0 1 0] 0.6 0.6 vent)])
  ; a band of ribbed rubber along the floor from the platform's edge to the shafts' wall
  (decal [0 -8.99 5.74] [0 1 0] [0 0 1] 5.4 20.52 floorstrips)
  ; a low steel bench in the alcove east of the shafts, three seats on one beam, against its
  ; north wall
  (map (x \ skin {'all steelk} (solid (box [(x - 0.475) -8.6 9.5] [(x + 0.475) -8.55 9.95]))) [8 9 10])
  (skin {'all steelk} (solid (box [7.6 -8.75 9.65] [10.4 -8.6 9.8])))
  (map (x \ skin {'all steelk} (solid (box [(x - 0.04) -9 9.62] [(x + 0.04) -8.75 9.83]))) [7.6 9 10.4])
  ; the platform's ceiling: over the track a tunnel's roof, from its edge sloping down to
  ; the pillars, but for the way out from the car's door between the middle ones, whose
  ; ceiling dips less, runs on level between them and rounds up into their north faces
  (skin {'all concrete} (solid (box [-11 -4 -7.6] [11 2 -4.52])))
  (skin {'all concrete} (cut [-11 -4.7 0] [-11 -4 -4.52] [-3 -4.7 0] (solid (box [-11 -4.7 -4.52] [-3 2 0]))))
  (skin {'all concrete} (cut [3 -4.7 0] [3 -4 -4.52] [11 -4.7 0] (solid (box [3 -4.7 -4.52] [11 2 0]))))
  (skin {'all concrete} (cut [-3 -4.6 0] [-3 -4 -4.52] [3 -4.6 0] (solid (box [-3 -4.6 -4.52] [3 2 0]))))
  (skin {'all concrete} (lintel -3 3 -4.6 0 4 5 1.2 6))
  ; the car at the platform, its door on the hallway, a hand clear of the edge; it leaves west
  (glazed glass (train [-3 -9 -7.24] [3 -6.5 -4.64] (door [0 -9 -4.64] 1.4 2.0) -55))
  ; ..a bare mattress along the car's floor at its east end, gone with it
  (mattress [0.9 -9 -6.3] 90)
  ; a telescope in the west wing's north corner, looking out across it
  (telescope [-17.2 -9 8.9] 150 25 (rgb 0.9 0.9 0.87))
  ; the street over the hall, under a smoggy purple dusk's broken cloud: a narrow pavement on the
  ; station's side, a narrow steel road, and off it north by the shop a short street that
  ; ends at a blank wall, painted a half court with its hoop on the wall
  (sky 18.35 'mostly)
  (smog 0.9)
  (dye (rgb 0.5 0.22 0.72))
  ; ..pink where it breaks
  (gradient [(rgb 0.62 0.26 0.17) (rgb 0.32 0.13 0.17) (rgb 0.13 0.06 0.11)])
  ; ..and all through it far traffic, and a music box now and then
  (play town-feat [0 0 0] {}) (hum 'traffic [-1000 -1000 -1000] [1000 1000 1000])
  (hum 'musicbox [-1000 -1000 -1000] [1000 1000 1000])
  (skin {'floor roadmetal 'walls facade} (street [-45 8.85 8.2] [45 45 47]))
  ; ..the air over the blocks round about, and the blocks
  near-air near-blocks
  (skin {'all paving} (solid (box [-45 8.85 8.2] [45 9 22])))
  (skin {'all paving} (solid (box [-45 8.85 32.2] [-31 9 33])))
  (skin {'all paving} (solid (box [-33 8.85 33] [-31 9 47])))
  (skin {'all paving} (solid (box [-20 8.85 28] [45 9 33])))
  (skin {'all paving} (solid (box [-20 8.85 33] [-18 9 47])))
  (skin {'all concrete} (solid (box [-33 8.85 46.6] [-18 33 47])))
  (skin {'all kerb} (solid (box [-45 8.85 21.8] [45 9 22])))
  ; ..the road: ribs down its middle half, a gutter each side, red lights low in the kerbs
  (skin {'all gutter} (solid (box [-45 8.85 22] [45 8.86 23.5])))
  (skin {'all gutter} (solid (box [-45 8.85 26.5] [45 8.86 28])))
  (skin {'all roadribs} (solid (box [-45 8.85 23.5] [45 8.86 26.5])))
  (map (k \ unlit (neon [(-43.5 + 3 * k) 8.88 22.01] [0 0 1] 0.11 "---" (rgb 1 0.05 0.03))) ^30)
  (map (k \ unlit (neon [(-18.5 + 3 * k) 8.88 27.99] [0 0 -1] 0.11 "---" (rgb 1 0.05 0.03))) ^21)
  (skin {'all kerb} (solid (box [-45 8.85 32.2] [-31 9 32.4])))
  (skin {'all kerb} (solid (box [-20 8.85 28] [45 9 28.2])))
  (skin {'all kerb} (solid (box [-31.2 8.85 32.4] [-31 9 47])))
  (skin {'all kerb} (solid (box [-20 8.85 28.2] [-19.8 9 47])))
  (decal [-25.5 8.86 38.2] [0 1 0] [0 0 1] 11 16 court)
  (hoop -25.5 8.85 46.6)
  (lamp [-25.5 14.6 46.6] [0 0 -1] [0 -1 0])
  (ball [-23.4 8.85 41.2])
  ; the south side: east of the billboard's block a narrow alley, then five storeys
  ; of precast panels, an arcade under them between three buttresses, two deep windows a bay a storey
  (skin {'all precast} (solid (box [-18 8.85 8.2] [-5.5 28.6 12])))
  (skin {'all concrete} (solid (box [-18.2 27.8 8.2] [-5.3 28.6 12.4])))
  (skin {'all concrete} (solid (box [-18.1 12.6 8.2] [-5.4 13 12.25])))
  (map (k \ (: a (-17.7 + 3.125 * k) b (-15.175 + 3.125 * k)
              [(skin {'all precast} (air (box [a 8.85 10.4] [b 12.4 12.1])))
               (decal [(0.5 * (a + b)) 10.4 10.41] [0 0 1] [0 1 0] (b - a - 0.6) 2.6 darkpane)])) ^4)
  (map (x \ skin {'all concrete} (cut [(x + 0.3) 8.85 13.4] [(x - 0.3) 8.85 13.4] [x 16.4 12] (solid (box [(x - 0.3) 8.85 10] [(x + 0.3) 16.4 13.4]))))
       [-14.875 -11.75 -8.625])
  (map (q \ nwin (q 0 - 0.5) (q 0 + 0.5) (q 1) (q 1 + 2) 12 0.4 precast)
       (catmap (y \ catmap (k \ (: c (-16.4375 + 3.125 * k) [[(c - 0.7) y] [(c + 0.7) y]])) ^4) [13.9 17.7 21.5 25.3]))
  ; ..east of the station a tan office: concrete fins up its face between tall windows, its
  ; top storey set back with a row of windows, its door sunk under a steel canopy
  (skin {'all render} (solid (box [12 8.85 8.2] [27 26 12.5])))
  (skin {'all render} (solid (box [12.5 26 8.2] [26.5 31 10.5])))
  (skin {'all concrete} (solid (box [11.8 25.7 8.2] [27.2 26.2 12.8])))
  (map (k \ skin {'all concrete} (solid (box [(13.13 + 2.5 * k) 12.6 12.5] [(13.37 + 2.5 * k) 25.7 13.2]))) ^6)
  (map (q \ nwin (q 0 - 0.8) (q 0 + 0.8) (q 1) (q 1 + 3) 12.5 0.5 render) (catmap (y \ map (k \ [(14.5 + 2.5 * k) y]) ^5) [13.2 17.4 21.6]))
  (map (k \ nwin (13.1 + 2.2 * k) (15.1 + 2.2 * k) 27.6 29.8 10.5 0.4 render) ^6)
  (skin {'all render} (air (box [17.2 8.85 11] [21.3 12.2 12.6])))
  (decal [19.25 10.35 11.01] [0 0 1] [0 1 0] 3.5 3 darkpane)
  (skin {'all darkmetal} (solid (box [16.6 12.2 12.5] [21.9 12.4 14.6])))
  (nwin 12.6 16.6 9.6 12 12.5 0.3 render) (nwin 21.9 26.4 9.6 12 12.5 0.3 render)
  ; ..then a works in corrugated steel: a loading bay sunk in it, steel struts down to the
  ; pavement, a row of high windows, a duct and a stack on its roof
  (skin {'all corrugated} (solid (box [27 8.85 8.2] [42 21 11.2])))
  (skin {'all darkmetal} (solid (box [26.9 20.8 8.2] [42 21.2 11.35])))
  (skin {'all corrugated} (air (box [32 8.85 9.9] [35.6 12.7 11.3])))
  (decal [33.8 10.775 9.91] [0 0 1] [0 1 0] 3.6 3.85 garage)
  (bulb [33.8 13 11.5] (rgb 1 0.7 0.35))
  (nwin 36.3 37.4 8.85 11.1 11.2 0.5 corrugated)
  (map (x \ skin {'all darkmetal} (cut [(x + 0.15) 8.85 13.4] [(x - 0.15) 8.85 13.4] [x 15.5 11.2] (solid (box [(x - 0.15) 8.85 9.2] [(x + 0.15) 15.5 13.4]))))
       [29.5 38.6 40.8])
  (map (k \ nwin (28 + 1.75 * k) (29.5 + 1.75 * k) 17 18.8 11.2 0.35 corrugated) ^8)
  (skin {'all darkmetal} (solid (box [29 21.2 8.6] [31.5 23 10.4])))
  (skin {'all darkmetal} (solid (box [39 21.2 9] [39.6 26 9.6])))
  ; ..and at the east end a block of dark panels, a loggia on columns at the pavement and
  ; tall narrow windows over it
  (skin {'all panels} (solid (box [42 8.85 8.2] [45 30.5 20.5])))
  (skin {'all darkmetal} (solid (box [41.6 29.8 8.2] [45 30.5 20.8])))
  (skin {'all panels} (air (box [41.9 8.85 11.8] [43.3 12.4 19.9])))
  (map (z \ skin {'all darkmetal} (solid (box [41.95 8.85 (z - 0.2)] [42.35 12.4 (z + 0.2)]))) [14.5 17.2])
  (map (z \ decal [43.29 10.6 z] [-1 0 0] [0 1 0] 2.3 2.8 darkpane) [13.15 15.85 18.55])
  (map (q \ wwin (q 0 - 0.45) (q 0 + 0.45) (q 1) (q 1 + 5) 42 0.5 panels) (catmap (y \ map (z \ [z y]) [12.6 14.2 15.8 17.4 19]) [13.6 20.4]))
  ; ..the garage at the west end in a wall of its own between the food center and the block
  ; north of it, half again its gate's height, capped; a yard open behind it, a taller
  ; building across the yard
  (skin {'walls concrete 'floor concrete} (street [-55 14.9 20.5] [-45 45 33]))
  (skin {'all facade} (solid (box [-55.1 14.9 20.5] [-54.9 45 33])))
  (skin {'all grime} (solid (box [-55 14.9 20.4] [-45 22.5 20.5])))
  (skin {'all concrete} (solid (box [-45 8.85 20.5] [-44.7 14.6 33])))
  (skin {'all concrete} (solid (box [-45 14.6 20.5] [-44.55 14.9 33])))
  ; ..across it from the office a great column, the third of its beams reaching over to it,
  ; and either side of the column a wing, upright at the pavement, rising, then level to
  ; meet it, the pavement going on round behind them; the shafts come up in the west wing,
  ; a doorway north from each, its top chamfered; the east an arch to walk under, its leg
  ; near eye high to pull up onto, a slope up from it to walk, and a level top
  (skin {'all concrete} (solid (box [3 9 15.8] [6 26 19.5])))
  (skin {'all concrete} (cut [-5.5 12.4 19] [-5.5 12.4 15.8] [-4.7 13.2 15.8] (solid (box [-5.5 9 15.8] [3 13.2 19]))))
  (skin {'all concrete} (cut [12 10.4 16] [12 10.4 19.3] [8 13.2 16] (cut [11 9 16] [11 9 19.3] [6 12.3 16] (solid (box [6 9 16] [12 13.2 19.3])))))
  ; ..behind it, against the south wall, the station's vent house, louvres in its face
  (skin {'all concrete} (solid (box [-5.5 8.85 8.2] [12 15.5 13])))
  (map (x \ decal [x 11.2 13.01] [0 0 1] [0 1 0] 1.4 1.4 vent) [-3 0 9.5])
  ; ..the station's sign on the wing, a room of the street's air before it to hang it on
  (skin {'all concrete} (room [-5.5 9 19] [3 13 19.6]))
  (buzz (sign [-0.0 12.2 19] 0.5 "STATION" (rgb 0.3 0.75 1)))
  (bin [-7.5 9 20.4] 0.55 0.55 0.95 binmetal binsign)
  (bin [8.5 9 20.4] 0.55 0.55 0.95 binmetal binsign)
  ; the way out north: two grav shafts behind the hall's north wall; facing them, up on the
  ; right and down on the left, each a doorway at its foot and one at its head out of the
  ; wing, three windows up over each doorway into its glow
  (grav [0.7 -9 16.3] [2.7 9 18.3] 'up)
  (grav [-2.7 -9 16.3] [-0.7 9 18.3] 'down)
  (shaft 1.7) (shaft -1.7)
  ; ..a lamp between the lowest panes, under them, looking down the wall
  (lamp [0 -4.15 16] [0 0 -1] [0 -1 0])
  (air (box [0.9 -9 15.9] [2.5 -6.4 16.4]))
  (air (box [-2.5 -9 15.9] [-0.9 -6.4 16.4]))
  (skin {'all concrete} (air (box [0.9 9 18.2] [2.5 11.6 19.1])))
  (skin {'all concrete} (air (box [-2.5 9 18.2] [-0.9 11.6 19.1])))
  ; the natural food center at the street's west end, three storeys, its floor a step below
  ; the pavement: a window onto the street, steps down from the east to its door, a sign
  ; standing out from its front, and a spinner on its roof
  (skin {'all grime} (solid (box [-45 8.85 8.2] [-33 22.5 20.5])))
  ; ..east of it a block out from the south wall to the food center's height, before the
  ; rooms behind them that carve it, and on its front by its east corner a screen
  (skin {'all concrete} (solid (box [-33 8.85 8.2] [-20 22.5 11.8])))
  (wallscreen [-21.2 9 11.8] [0 0 1])
  (skin {'floor woodfloor 'walls shopwall} (room [-44.5 8 12] [-33.5 12 20]))
  (across (strip-light [-39 12 17.2]))
  (across (strip-light [-39 12 13.8]))
  (window [-42 9.85 19.95] [-35.5 11.6 20.55] glass)
  ; ..and west of the window a screen on its front
  (wallscreen [-43.5 9 20.5] [0 0 1])
  (skin {'all concrete} (street [-33 8 17.6] [-28.4 9.2 20.3]))
  (repeat 5 [-0.6 -0.1667 0] [(skin {'all concrete} (solid (box [-29 7 17.6] [-28.4 8.833 20.3])))])
  ; ..a sliding glass door, opening as one comes up the steps
  (glazed glass (door [-33.25 8 18.3] 1.0 2.2))
  ; ..in from the door between the stands, apples on the right against the north wall,
  ; potatoes and onions on the left; along the west wall carrots, radishes and cabbages
  (stand -37 19.1 -34.6 20 's 'apple 1)
  (stand -37 16.6 -35.9 17.5 'n 'potato 2)
  (stand -35.7 16.6 -34.6 17.5 'n 'onion 3)
  (stand -44.5 18.1 -43.6 19.6 'e 'carrot 4)
  (stand -44.5 16.4 -43.6 17.9 'e 'radish 5)
  (stand -44.5 14.4 -43.6 16.2 'e 'cabbage 6)
  ; ..across from the window the counter, wall to wall of the kitchen behind it: the hot bar
  ; under its glass, and the register, its screens to the shop and the cashier
  (skin {'walls crate 'floor countertop} (solid (box [-44.5 8 12] [-36.5 8.95 12.8])))
  (whole (skin {'walls steelk 'floor hotbar} (solid (box [-42 8.95 12] [-40 9.2 12.75]))))
  (window [-42 9.6 12.02] [-40 9.64 12.75] glass)
  (rod [-41.95 9.2 12.72] [-41.95 9.62 12.72] 0.012 6 steelk)
  (rod [-40.05 9.2 12.72] [-40.05 9.62 12.72] 0.012 6 steelk)
  (whole (skin {'all darkmetal} (solid (box [-39.6 8.95 12.25] [-38.9 9.1 12.7]))))
  (whole (skin {'all darkmetal} (solid (box [-39.45 9.1 12.5] [-39.05 9.4 12.56]))))
  (glow (decal [-39.25 9.25 12.565] [0 0 1] [0 1 0] 0.34 0.24 regscreen))
  (glow (decal [-39.25 9.25 12.495] [0 0 -1] [0 1 0] 0.34 0.24 cashscreen))
  ; ..behind it the kitchen: along the west wall the range, a tilt skillet and the ovens
  ; under one hood, and a sandwich station by the counter; an island over fridges; along the
  ; east wall from the hand sink a rack of tins, a pastry table under shelves, a rack of
  ; stores and a counter over fridges; then a row of reach-in fridges across it, racks along
  ; their backs, a way round their east end, and behind them the dish pit; a doorway in the
  ; east wall to the corridor off their aisle, a hand sink north of it
  (skin {'floor quarry 'walls whitetile 'ceiling kitchceil} (room [-42.5 8 2.85] [-36.5 12 12]))
  ; ..the counter's back in boards and the hot bar's in steel, laid after the room that
  ; would carve them
  (whole (skin {'all counterwood} (solid (box [-42.5 8 11.96] [-36.5 8.95 12]))))
  (whole (skin {'all steelk} (solid (box [-42 8.95 11.96] [-40 9.2 12]))))
  (map (q \ troffer (strip-light [(q 0) 12 (q 1)])) [[-40.5 9.6] [-38.7 9.6] [-39.9 6.6] [-39.9 4.2]])
  ; ..the range, four burners by two, its two ovens under them, a handle along each and its
  ; knobs along the front; the hood over it, the skillet and the ovens
  (whole (skin {'walls steelk 'floor (laid burners 0 [0.1 0])} (solid (box [-42.5 8 6.8] [-41.7 8.9 8.4]))))
  (map (z \ [(whole (skin {'all darkmetal} (solid (box [-41.7 8.12 z] [-41.68 8.68 (z + 0.72)]))))
             (rod [-41.64 8.62 (z + 0.06)] [-41.64 8.62 (z + 0.66)] 0.012 6 steelk)])
       [6.86 7.62])
  (map (j \ rod [-41.7 8.8 (6.9 + 0.2 * j)] [-41.65 8.8 (6.9 + 0.2 * j)] 0.022 8 darkmetal) ^8)
  (whole (skin {'all steelk} (cut [-41.2 10.95 6.7] [-41.2 10.95 10.7] [-41.55 10.7 6.7] (solid (box [-42.5 10.7 6.7] [-41.2 11.4 10.7])))))
  ; ..the tilt skillet: its pan on a leg and its column, the lid up against the wall, the
  ; hand wheel that tips it on the column's face and a lip to pour from
  (whole (skin {'all steelk} (solid (box [-42.45 8 9.3] [-41.75 9.05 9.6]))))
  (whole (skin {'all darkmetal} (solid (box [-41.75 8.9 9.33] [-41.74 9.02 9.57]))))
  (rod [-41.75 8.6 9.45] [-41.7 8.6 9.45] 0.13 12 darkmetal)
  (rod [-41.7 8.7 9.45] [-41.62 8.7 9.45] 0.014 6 steelk)
  (whole (skin {'all steelk} (solid (box [-42.45 8.5 8.5] [-41.75 8.95 9.28]))))
  (whole (skin {'all steelk} (air (box [-42.38 8.6 8.57] [-41.82 8.95 9.21]))))
  (whole (skin {'all steelk} (solid (box [-41.75 8.88 8.8] [-41.68 8.95 8.98]))))
  (map (x \ rod [x 8 8.56] [x 8.5 8.56] 0.025 6 steelk) [-42.38 -41.82])
  (whole (skin {'all steelk} (solid (box [-42.5 8.95 8.5] [-42.46 9.75 9.28]))))
  (rod [-42.43 9.65 8.7] [-42.43 9.65 9.08] 0.014 6 steelk)
  ; ..the ovens stacked on their stand: each a dark door, its window and handle, and its
  ; controls in a panel at the side
  (map (q \ rod [(q 0) 8 (q 1)] [(q 0) 8.3 (q 1)] 0.02 6 steelk) [[-42.4 9.77] [-41.65 9.77] [-42.4 10.62] [-41.65 10.62]])
  (whole (skin {'all steelk} (solid (box [-42.45 8.12 9.72] [-41.6 8.15 10.67]))))
  (map (y \ [(whole (skin {'all steelk} (solid (box [-42.5 y 9.7] [-41.55 (y + 0.8) 10.7]))))
             (whole (skin {'all darkmetal} (solid (box [-41.55 (y + 0.08) 9.77] [-41.53 (y + 0.72) 10.37]))))
             (whole (skin {'all cabglass} (solid (box [-41.53 (y + 0.25) 9.85] [-41.525 (y + 0.58) 10.29]))))
             (rod [-41.47 (y + 0.66) 9.82] [-41.47 (y + 0.66) 10.32] 0.012 6 steelk)
             (whole (skin {'all darkmetal} (solid (box [-41.55 (y + 0.08) 10.42] [-41.535 (y + 0.72) 10.65]))))
             (rod [-41.535 (y + 0.55) 10.535] [-41.5 (y + 0.55) 10.535] 0.028 8 steelk)
             (rod [-41.535 (y + 0.33) 10.535] [-41.5 (y + 0.33) 10.535] 0.028 8 steelk)])
       [8.3 9.1])
  ; ..the sandwich station by the counter: a cold cabinet, its board along the front, two
  ; rows of fillings in their pans behind and the lid over them up against the wall
  (whole (skin {'all steelk} (solid (box [-42.5 8 10.8] [-41.75 8.86 11.95]))))
  (whole (skin {'all darkmetal} (solid (box [-41.75 8 10.8] [-41.74 8.14 11.95]))))
  (whole (skin {'all darkmetal} (solid (box [-41.75 8.18 11.37] [-41.74 8.82 11.38]))))
  (map (z \ rod [-41.71 8.4 z] [-41.71 8.75 z] 0.012 6 steelk) [11.3 11.45])
  (whole (skin {'all tubwhite} (solid (box [-42 8.86 10.82] [-41.75 8.88 11.93]))))
  (whole (skin {'all steelk} (solid (box [-42.5 8.86 10.8] [-42 8.96 11.95]))))
  (map (k \ (: r (k // 6) c (k % 6)
             (whole (skin {'all ([lettuce tomato cheese onion ham olive] ((k + 3 * r) % 6))}
                          (solid (box [(-42.45 + 0.21 * r) 8.96 (10.84 + 0.185 * c)] [(-42.27 + 0.21 * r) 8.965 (11.0 + 0.185 * c)]))))))
       ^12)
  (whole (skin {'all steelk} (solid (box [-42.5 8.96 10.8] [-42.47 9.42 11.95]))))
  ; ..the island: a worktop over three fridge doors to the line, a board on it, and over it
  ; two shelves on posts, squeeze bottles and a tub on the lower and bowls on the upper
  (whole (skin {'all steelk} (solid (box [-40.3 8 8.2] [-39.1 8.86 10.4]))))
  (whole (skin {'all steelk} (solid (box [-40.35 8.86 8.18] [-39.05 8.92 10.42]))))
  (whole (skin {'all darkmetal} (solid (box [-40.31 8 8.2] [-40.3 8.12 10.4]))))
  (map (z \ whole (skin {'all darkmetal} (solid (box [-40.31 8.16 z] [-40.3 8.82 (z + 0.01)])))) [8.93 9.66])
  (map (z \ rod [-40.34 8.74 z] [-40.34 8.74 (z + 0.5)] 0.012 6 steelk) [8.31 9.05 9.78])
  (whole (skin {'all tubwhite} (solid (box [-40.15 8.92 8.6] [-39.6 8.935 9.15]))))
  (map (z \ rod [-39.7 8.92 z] [-39.7 9.95 z] 0.015 6 steelk) [8.3 10.3])
  (map (y \ whole (skin {'all steelk} (solid (box [-40.0 y 8.22] [-39.4 (y + 0.03) 10.38])))) [9.45 9.9])
  (map (j \ rod [-39.7 9.48 (8.45 + 0.1 * j)] [-39.7 9.68 (8.45 + 0.1 * j)] 0.03 8 ([lidred lidyellow tubwhite] (j % 3))) ^8)
  (whole (skin {'all tubwhite} (solid (box [-39.85 9.48 9.4] [-39.55 9.7 9.75]))))
  (whole (skin {'all lidblue} (solid (box [-39.86 9.7 9.39] [-39.54 9.72 9.76]))))
  (map (z \ [(rod [-39.7 9.93 z] [-39.7 10.0 z] 0.15 12 steelk) (rod [-39.7 10.0 z] [-39.7 10.05 z] 0.11 12 steelk)]) [8.6 9.0 9.9])
  ; ..the fridges, three of two doors each, their fronts to the prep side: a seam down each,
  ; a handle by it either side, a grille along the foot and a plate along the top
  (map (x \ [(whole (skin {'all steelk} (solid (box [x 8 5.2] [(x + 1.58) 10 6]))))
             (whole (skin {'all darkmetal} (solid (box [(x + 0.785) 8.18 6] [(x + 0.795) 9.82 6.01]))))
             (whole (skin {'all darkmetal} (solid (box [x 8 6] [(x + 1.58) 8.16 6.02]))))
             (whole (skin {'all darkmetal} (solid (box [x 9.84 6] [(x + 1.58) 10 6.015]))))
             (rod [(x + 0.7) 8.75 6.05] [(x + 0.7) 9.45 6.05] 0.012 6 steelk)
             (rod [(x + 0.88) 8.75 6.05] [(x + 0.88) 9.45 6.05] 0.012 6 steelk)])
       [-42.5 -40.92 -39.34])
  ; ..the dish pit along the back wall: by the west wall a dishwasher under the counter, a
  ; small rack drying on it; the sink of three basins on legs under a splash, each its
  ; gooseneck tap and two handles and its tailpiece into a pipe that drops from the middle,
  ; clear of the drain standing up out of the floor; the pre-rinse spray on its spring at
  ; its east end, the grease trap under it; and east of it a short counter. down the aisle
  ; from the doorway, knives on a magnet strip on the west wall
  (whole (skin {'all steelk} (solid (box [-42.45 8 2.85] [-41.85 8.86 3.55]))))
  (whole (skin {'all darkmetal} (solid (box [-42.4 8.15 3.55] [-41.9 8.8 3.56]))))
  (rod [-42.35 8.72 3.6] [-41.95 8.72 3.6] 0.012 6 steelk)
  (whole (skin {'all steelk} (solid (box [-42.5 8.86 2.85] [-41.8 8.9 3.55]))))
  (wire-rack [-42.42 3.47 1 0 0 -1] 0.55 0.5 8.9 [8.93 9.22] 9.45)
  (map (x \ whole (skin {'all tubwhite} (solid (box [x 8.94 3.05] [(x + 0.15) 9.06 3.25])))) [-42.37 -42.18 -41.99])
  (map (q \ whole (skin {'all (q 1)} (solid (box [-42.37 9.23 (q 0)] [-41.9 9.43 ((q 0) + 0.02)])))) [[3.07 steelk] [3.21 lidgreen] [3.35 tubwhite]])
  (whole (skin {'all steelk} (solid (box [-41.8 8.55 2.85] [-39.1 8.9 3.55]))))
  (map (q \ rod [(q 0) 8 (q 1)] [(q 0) 8.55 (q 1)] 0.02 6 steelk) [[-41.75 2.91] [-39.15 2.91] [-41.75 3.49] [-39.15 3.49]])
  (map (j \ rod [(-41.325 + 0.9 * j) 8.55 3.22] [(-41.325 + 0.9 * j) 8.45 3.22] 0.03 8 steelk) ^3)
  (rod [-41.355 8.45 3.22] [-39.495 8.45 3.22] 0.035 8 steelk)
  (rod [-40.425 8.45 3.22] [-40.425 8.36 3.22] 0.035 8 steelk)
  (standpipe -40.425 3.22 0.07 8.2)
  (whole (skin {'all steelk} (solid (box [-42.5 8.9 2.85] [-38.1 9.45 2.91]))))
  (repeat 3 [0.9 0 0] [(whole (skin {'all steelk} (air (box [-41.7 8.62 2.97] [-40.95 8.9 3.47]))))
                       (rod [-41.325 8.9 2.97] [-41.325 9.32 2.97] 0.014 6 steelk)
                       (rod [-41.325 9.32 2.97] [-41.325 9.32 3.21] 0.012 6 steelk)
                       (rod [-41.325 9.32 3.21] [-41.325 9.22 3.21] 0.012 6 steelk)
                       (rod [-41.445 9.05 2.93] [-41.445 9.05 3.01] 0.015 6 steelk)
                       (rod [-41.205 9.05 2.93] [-41.205 9.05 3.01] 0.015 6 steelk)])
  (rod [-39.2 8.9 2.93] [-39.2 10.05 2.93] 0.014 6 steelk)
  (rod [-39.2 10.05 2.93] [-39.2 10.05 3.2] 0.01 6 steelk)
  (rod [-39.2 10.05 3.2] [-39.2 9.65 3.2] 0.022 6 darkmetal)
  (rod [-39.2 9.65 3.2] [-39.2 9.5 3.2] 0.03 6 steelk)
  (whole (skin {'all steelk} (solid (box [-41.6 8 2.97] [-40.8 8.32 3.45]))))
  (whole (skin {'all darkmetal} (solid (box [-41.62 8.32 2.95] [-40.78 8.34 3.47]))))
  (map (x \ rod [x 8.34 3.21] [x 8.38 3.21] 0.025 6 steelk) [-41.5 -40.9])
  (rod [-40.95 8.2 2.97] [-40.95 8.2 2.85] 0.035 8 steelk)
  (whole (skin {'all steelk} (solid (box [-39.1 8.86 2.85] [-38.1 8.9 3.55]))))
  (map (q \ rod [(q 0) 8 (q 1)] [(q 0) 8.86 (q 1)] 0.02 6 steelk) [[-39.05 2.91] [-38.15 2.91] [-39.05 3.49] [-38.15 3.49]])
  (whole (skin {'all darkmetal} (solid (box [-42.5 9.36 3.75] [-42.47 9.41 4.6]))))
  (map (j \ (: z (3.81 + 0.11 * j) l ([0.22 0.16 0.26 0.12 0.2 0.24 0.14] j)
             [(whole (skin {'all steelk} (solid (box [-42.47 (9.38 - l) z] [-42.465 9.4 (z + 0.035)]))))
              (whole (skin {'all darkmetal} (solid (box [-42.475 9.4 (z + 0.005)] [-42.455 9.52 (z + 0.03)]))))]))
       ^7)
  ; ..racks along the fridges' backs, end to end. the first: stockpots and nested hotel
  ; pans, pans on edge, lidded tubs, bowls upturned and cutting boards on edge, ladles
  ; hung from the top shelf's front
  (: D [-42.45 4.75 1 0 0 1]
     [(wire-rack D 1.75 0.4 8 [8.3 8.85 9.4 9.95] 10.1)
      (map (u \ [(rrod D [u 8.31 0.2] [u 8.63 0.2] 0.16 12 steelk) (rrod D [(u - 0.19) 8.58 0.2] [(u + 0.19) 8.58 0.2] 0.012 4 steelk)]) [0.23 0.65])
      (whole (skin {'all steelk} (solid (rbox D [0.95 8.31 0.03] [1.67 8.46 0.37]))))
      (map (k \ whole (skin {'all darkmetal} (solid (rbox D [0.94 (8.34 + 0.035 * k) -0.02] [1.68 (8.35 + 0.035 * k) 0.38])))) ^4)
      (map (j \ (: u (0.1 + 0.18 * j) (whole (skin {'all steelk} (solid (rbox D [u 8.86 0.03] [(u + (j % 2 @ 0 0.065 _ 0.025)) (j % 2 @ 0 9.13 _ 9.19) 0.37])))))) ^9)
      (map (q \ (: u (q 0) h (9.41 + q 1) [(whole (skin {'all tubwhite} (solid (rbox D [u 9.41 0.05] [(u + 0.36) h 0.35]))))
                                         (whole (skin {'all (q 2)} (solid (rbox D [(u - 0.01) h 0.04] [(u + 0.37) (h + 0.02) 0.36]))))]))
           [[0.07 0.22 lidred] [0.48 0.28 lidblue] [0.89 0.18 lidgreen] [1.3 0.24 lidyellow]])
      (map (u \ [(rrod D [u 9.96 0.2] [u 10.04 0.2] 0.17 12 steelk) (rrod D [u 10.04 0.2] [u 10.1 0.2] 0.13 12 steelk)
                 (rrod D [u 10.1 0.2] [u 10.13 0.2] 0.08 12 steelk)]) [0.25 0.65])
      (map (j \ whole (skin {'all ([tubwhite lidgreen lidred lidyellow lidblue] j)} (solid (rbox D [(1.0 + 0.13 * j) 9.96 0.05] [(1.02 + 0.13 * j) 10.4 0.35])))) ^5)
      (map (j \ [(rrod D [(0.15 + 0.25 * j) 9.94 -0.03] [(0.15 + 0.25 * j) 9.7 -0.03] 0.006 4 steelk)
                 (rrod D [(0.15 + 0.25 * j) 9.7 -0.03] [(0.15 + 0.25 * j) 9.64 -0.03] 0.04 10 steelk)]) ^6)])
  ; ..the second: bus tubs, nested tubs, hotel pans and cases of paper
  (wire-rack [-40.65 4.75 1 0 0 1] 1.4 0.4 8 [8.3 8.85 9.4 9.95] 10.1)
  (map (x \ [(whole (skin {'all bustub} (solid (box [x 8.31 4.8] [(x + 0.6) 8.62 5.12]))))
             (map (k \ whole (skin {'all darkmetal} (solid (box [(x - 0.005) (8.4 + 0.1 * k) 4.795] [(x + 0.605) (8.41 + 0.1 * k) 5.125])))) ^3)])
       [-40.6 -39.93])
  (map (x \ [(whole (skin {'all tubwhite} (solid (box [x 8.86 4.8] [(x + 0.36) 9.2 5.12]))))
             (map (k \ whole (skin {'all binlid} (solid (box [(x - 0.005) (8.92 + 0.07 * k) 4.795] [(x + 0.365) (8.93 + 0.07 * k) 5.125])))) ^4)])
       [-40.6 -40.15 -39.7])
  (map (x \ [(whole (skin {'all steelk} (solid (box [x 9.41 4.8] [(x + 0.6) 9.56 5.12]))))
             (map (k \ whole (skin {'all darkmetal} (solid (box [(x - 0.01) (9.44 + 0.035 * k) 4.79] [(x + 0.61) (9.45 + 0.035 * k) 5.13])))) ^4)])
       [-40.6 -39.93])
  (map (x \ whole (skin {'all kraft} (solid (box [x 9.96 4.79] [(x + 0.42) 10.26 5.12])))) [-40.6 -40.13 -39.7])
  ; ..the third, at the fridges' end: cases of towels, cleaners, cloths and a bucket, tubs
  (wire-rack [-39.2 4.75 1 0 0 1] 1.42 0.4 8 [8.3 8.85 9.4 9.95] 10.1)
  (map (x \ whole (skin {'all kraft} (solid (box [x 8.31 4.79] [(x + 0.62) 8.7 5.12])))) [-39.15 -38.47])
  (map (j \ (: x (-39.08 + 0.17 * j) [(rod [x 8.86 4.95] [x 9.12 4.95] 0.04 8 ([lidblue lidgreen lidyellow lidred] (j % 4)))
                                      (rod [x 9.12 4.95] [x 9.18 4.95] 0.015 6 tubwhite)]))
       ^8)
  (map (k \ whole (skin {'all ([tubwhite lidblue] (k % 2))} (solid (box [-39.1 (9.41 + 0.04 * k) 4.82] [-38.7 (9.45 + 0.04 * k) 5.1])))) ^5)
  (rod [-38.3 9.41 4.95] [-38.3 9.68 4.95] 0.14 12 lidred)
  (map (q \ (: x (q 0) h (9.96 + q 1) [(whole (skin {'all tubwhite} (solid (box [x 9.96 4.8] [(x + 0.36) h 5.1]))))
                                     (whole (skin {'all (q 2)} (solid (box [(x - 0.01) h 4.79] [(x + 0.37) (h + 0.02) 5.11]))))]))
       [[-39.1 0.2 lidgreen] [-38.65 0.26 lidblue] [-38.2 0.18 lidred]])
  ; ..black mats where the cooks and the dishwasher stand
  (map (q \ whole (skin {'all kitchmat} (solid (box [(q 0) 8 (q 1)] [(q 2) 8.015 (q 3)]))))
       [[-41.6 6.85 -40.8 9.65] [-41.65 10.8 -40.95 11.9] [-42.45 3.62 -39.15 4.45] [-37.45 5.4 -36.98 6.1] [-38.05 7.7 -37.3 11.9]])
  ; ..along the east wall from the doorway, set 1.5 metres south of where they are written:
  (move [0 0 -1.5] [
  ; ..the hand sink on the east wall north of the doorway, its soap and its towels over it, its
  ; drain dropping clear into one standing up from the floor
  (whole (skin {'all steelk} (solid (box [-36.95 8.72 6.95] [-36.5 8.95 7.55]))))
  (whole (skin {'all steelk} (air (box [-36.88 8.78 7.02] [-36.58 8.95 7.48]))))
  (rod [-36.76 8.72 7.25] [-36.76 8.3 7.25] 0.026 8 steelk)
  (standpipe -36.76 7.25 0.05 8.16)
  (whole (skin {'all steelk} (solid (box [-36.62 8.3 7.15] [-36.5 8.72 7.35]))))
  (rod [-36.56 8.95 7.25] [-36.56 9.18 7.25] 0.012 6 steelk)
  (rod [-36.56 9.18 7.25] [-36.75 9.18 7.25] 0.01 6 steelk)
  (whole (skin {'all darkmetal} (solid (box [-36.6 9.3 7.1] [-36.5 9.5 7.25]))))
  (whole (skin {'all steelk} (solid (box [-36.64 9.55 7.3] [-36.5 9.9 7.62]))))
  ; ..north of it a rack of sheet trays and muffin tins
  (wire-rack [-37.25 7.7 0 1 1 0] 0.6 0.7 8 [8.15 8.6 9.05 9.5 9.95] 10.1)
  (map (y \ [(whole (skin {'all steelk} (solid (box [-37.2 (y + 0.01) 7.75] [-36.55 (y + 0.13) 8.25]))))
             (map (k \ whole (skin {'all darkmetal} (solid (box [-37.21 (y + 0.025 + 0.02 * k) 7.74] [-36.54 (y + 0.03 + 0.02 * k) 8.26])))) ^6)])
       [8.15 8.6 9.95])
  (map (y \ map (q \ [(whole (skin {'walls steelk 'floor muffintin} (solid (box [(q 0) (y + 0.01) 7.74] [(q 1) (y + 0.13) 8.1]))))
                      (map (k \ whole (skin {'all darkmetal} (solid (box [(q 0) (y + 0.035 + 0.03 * k) 7.735] [(q 1) (y + 0.04 + 0.03 * k) 8.105])))) ^4)])
                [[-37.17 -36.9] [-36.9 -36.63]])
       [9.05 9.5])
  ; ..the pastry table, its maple top on steel legs, a stand mixer and a rolling pin on it,
  ; three bins of flour under it on their casters, and two shelves over it on the wall:
  ; bowls and a scale, and lidded tubs
  (whole (skin {'all (laid maple 90 [0 0])} (solid (box [-37.25 8.84 8.4] [-36.5 8.92 9.9]))))
  (map (q \ rod [(q 0) 8 (q 1)] [(q 0) 8.84 (q 1)] 0.02 6 steelk) [[-37.2 8.45] [-36.55 8.45] [-37.2 9.85] [-36.55 9.85]])
  (map (z \ [(whole (skin {'all tubwhite} (solid (box [-37.18 8.06 z] [-36.56 8.66 (z + 0.42)]))))
             (whole (skin {'all binlid} (solid (box [-37.19 8.66 (z - 0.01)] [-36.55 8.7 (z + 0.43)]))))
             (map (x \ rod [x 8 (z + 0.06)] [x 8.06 (z + 0.06)] 0.03 6 darkmetal) [-37.1 -36.64])])
       [8.47 8.94 9.41])
  (rod [-36.95 8.955 9.1] [-36.95 8.955 9.55] 0.035 10 maple)
  (rod [-36.95 8.955 8.97] [-36.95 8.955 9.68] 0.014 6 maple)
  (whole (skin {'all lidred} (solid (box [-37 8.92 8.48] [-36.6 8.97 8.68]))))
  (whole (skin {'all lidred} (solid (box [-36.72 8.97 8.51] [-36.6 9.38 8.65]))))
  (whole (skin {'all lidred} (solid (box [-37.08 9.26 8.51] [-36.6 9.4 8.65]))))
  (rod [-36.92 8.97 8.58] [-36.92 9.18 8.58] 0.1 12 steelk)
  (map (y \ [(whole (skin {'all steelk} (solid (box [-36.85 y 8.45] [-36.5 (y + 0.03) 9.85]))))
             (map (z \ whole (skin {'all darkmetal} (solid (box [-36.54 (y - 0.15) z] [-36.5 y (z + 0.03)])))) [8.55 9.72])])
       [9.55 10.05])
  (map (z \ [(rod [-36.68 9.58 z] [-36.68 9.66 z] 0.14 12 steelk) (rod [-36.68 9.66 z] [-36.68 9.71 z] 0.1 12 steelk)]) [8.65 9.0])
  (whole (skin {'all steelk} (solid (box [-36.8 9.58 9.35] [-36.55 9.63 9.7]))))
  (whole (skin {'all darkmetal} (solid (box [-36.81 9.59 9.42] [-36.8 9.62 9.55]))))
  (map (q \ (: z (q 0) h (10.08 + q 1) [(whole (skin {'all tubwhite} (solid (box [-36.8 10.08 z] [-36.55 h (z + 0.3)]))))
                                      (whole (skin {'all (q 2)} (solid (box [-36.81 h (z - 0.01)] [-36.54 (h + 0.02) (z + 0.31)]))))]))
       [[8.5 0.2 lidgreen] [8.95 0.26 lidred] [9.4 0.16 lidyellow]])
  ; ..a rack of stores: sacks, lidded tubs, jars and bulk tubs
  (wire-rack [-37.25 10 0 1 1 0] 0.9 0.65 8 [8.15 8.7 9.25 9.8] 10)
  (whole (skin {'all kraft} (solid (box [-37.17 8.16 10.05] [-36.68 8.48 10.43]))))
  (whole (skin {'all kraft} (solid (box [-37.15 8.16 10.47] [-36.7 8.42 10.85]))))
  (map (q \ (: z (q 0) h (8.71 + q 1) [(whole (skin {'all tubwhite} (solid (box [-37.17 8.71 z] [-36.75 h (z + 0.36)]))))
                                     (whole (skin {'all (q 2)} (solid (box [-37.18 h (z - 0.01)] [-36.74 (h + 0.02) (z + 0.37)]))))]))
       [[10.05 0.26 lidred] [10.47 0.2 lidblue]])
  (map (k \ (: x (-37.12 + 0.2 * (k // 4)) z (10.12 + 0.22 * (k % 4)) h (0.14 + 0.03 * (k % 3))
             [(rod [x 9.26 z] [x (9.26 + h) z] 0.055 10 tubwhite) (rod [x (9.26 + h) z] [x (9.29 + h) z] 0.058 10 ([lidred lidgreen lidyellow lidblue] (k % 4)))]))
       ^8)
  (map (z \ [(rod [-36.92 9.81 z] [-36.92 10.05 z] 0.16 12 tubwhite) (rod [-36.92 10.05 z] [-36.92 10.08 z] 0.165 12 lidyellow)]) [10.2 10.65])])
  ; ..and a long counter over three fridges by the front counter
  (whole (skin {'all steelk} (solid (box [-37.25 8 9.5] [-36.5 8.86 11.95]))))
  (whole (skin {'all steelk} (solid (box [-37.3 8.86 9.48] [-36.5 8.92 11.96]))))
  (whole (skin {'all darkmetal} (solid (box [-37.26 8 9.5] [-37.25 8.12 11.95]))))
  (map (z \ whole (skin {'all darkmetal} (solid (box [-37.26 8.16 z] [-37.25 8.82 (z + 0.01)])))) [10.31 11.13])
  (map (z \ rod [-37.29 8.74 z] [-37.29 8.74 (z + 0.6)] 0.012 6 steelk) [9.6 10.42 11.24])
  ; ..the doorway to the corridor at the end of the dish pit's aisle, its jambs and head the
  ; corridor's, each faced in one
  ; panel lit at its corners, the kitchen's light and the corridor's meeting smoothly across
  (skin {'walls shopwall} (air (box [-36.5 8 3.6] [-36.2 10.2 4.7])))
  (decal [-36.35 9.1 3.603] [0 0 1] [0 1 0] 0.3 2.2 shopwall)
  (decal [-36.35 9.1 4.697] [0 0 -1] [0 1 0] 0.3 2.2 shopwall)
  (decal [-36.35 10.197 4.15] [0 -1 0] [0 0 1] 0.3 1.1 shopwall)
  ; ..the corridor east of it, north from the doorway, on its east wall a heavy door into
  ; the walk-in and at its end a swinging door out onto the shop floor, signed for the staff:
  ; brushed steel, a porthole, a black kick plate, and swung open by itself either way
  (skin {'walls shopwall} (room [-36.2 8 3.45] [-34.8 10.6 11.8]))
  (bulb [-35.5 10.45 4.4] (rgb 1 0.92 0.8))
  (bulb [-35.5 10.45 7.7] (rgb 1 0.92 0.8))
  (bulb [-35.5 10.45 10.9] (rgb 1 0.92 0.8))
  (kick 0.3 (porthole 0.15 glass (clad brushed (by-self (door [-35.5 8 11.9] 0.9 2.1)))))
  (decal [-35.5 10.45 12.01] [0 0 1] [0 1 0] 0.6 0.3 staffsign)
  (door [-34.65 8 8.6] 1.4 2.3)
  ; ..the walk-in, deep and high, its floor in three bands from the door: the kitchen's height
  ; either side of a sunken path in, a sunken band across with the mattress lying in it
  ; foot to the door, and the kitchen's height again before one long shelf of cartons on the
  ; back wall; each fall between them a quarter metre down a slope of two in one, the path's
  ; from the door's sill. on the left of the path in, the telescope looking up at the orb over
  ; the path's end; an open diary and its pencils on the floor beside the bed; the orb turning
  ; fast, its pixels twice the world's
  (: wi {'floor holo 'ceiling holo 'walls holowall}
     (raised lo hi) (skin wi (solid (box lo hi)))
    [(skin wi (room [-34.5 7.75 5.5] [-25.5 12 11.5]))
     (cut [-34.5 8 7.3] [-29.775 8 7.3] [-34.5 7.75 7.425] (cut [-29.9 8 5.5] [-29.9 8 7.425] [-29.775 7.75 5.5] (raised [-34.5 7.75 5.5] [-29.775 8 7.425])))
     (cut [-34.5 8 9.9] [-29.775 8 9.9] [-34.5 7.75 9.775] (cut [-29.9 8 9.775] [-29.9 8 11.5] [-29.775 7.75 9.775] (raised [-34.5 7.75 9.775] [-29.775 8 11.5])))
     (cut [-34.5 8 7.3] [-34.5 8 9.9] [-34.375 7.75 7.3] (raised [-34.5 7.75 7.3] [-34.375 8 9.9]))
     (cut [-26.7 8 5.5] [-26.7 8 11.5] [-26.825 7.75 5.5] (raised [-26.825 7.75 5.5] [-25.5 8 11.5]))])
  (strip-light [-33 12 8.5])
  (strip-light [-30 12 8.5])
  (strip-light [-27 12 8.5])
  (map (z \ whole (skin {'all shelfsteel} (solid (box [-26.1 8 z] [-25.5 10.45 (z + 0.04)])))) [6.7 8.5 10.31])
  (map (y \ whole (skin {'all shelfsteel} (solid (box [-26.1 y 6.7] [-25.5 (y + 0.03) 10.35])))) [8.12 8.72 9.32 9.92 10.42])
  (map (k \ cartons (8.15 + 0.6 * k) (8.72 + 0.6 * k) k) ^4)
  (wake-bed 'walk-in [-29.25 7.75 8.6] 90)   ; woken in, come back from the ring
  (telescope [-31.8 8 6.4] 45 26 (rgb 0.18 0.22 0.5))
  (book [-28.0 7.75 7.6] -110)
  (pencil [-28.15 7.75 7.77] 70 (rgb 0.95 0.75 0.1))
  (pencil [-28.13 7.75 7.85] 82 (rgb 0.2 0.45 0.8))
  (coarse 8 (glow (orb [-29.6 10.63 8.6] 0.6 pinkorb 1.5)))
  (skin {'all darkmetal} (solid (box [-34.4 12 20.5] [-34.1 19.8 22.2])))
  (shopsign -34.09 1 stammer)
  (shopsign -34.41 -1 1)
  (skin {'all darkmetal} (solid (box [-39.2 22.5 16.8] [-38.8 25 17.2])))
  (capped darkmetal (spinner [-39 25 17] 5 3.5 spins))
  ; ..and two nests of aerials, the bigger at its back east corner
  (aerials -35.4 22.5 10.4 [[0 0 5.5] [0.9 0.5 3.8] [-0.7 0.9 2.6] [0.3 -0.8 4.4]])
  (aerials -43.6 22.5 19.4 [[0 0 3.2] [0.6 -0.5 2.2]])
  ; ..across that block's face a security monitor showing the street what the eye sees
  (glow (decal [-26.5 19 11.83] [0 0 1] [0 1 0] 13 7 streetcam))
  ; ..and high on the east wall over the road a square black board, a green radio mast on it sending three
  ; rings of magenta waves out each side in turn, GTX in orange neon under it
  (glow (decal [44.97 28 25] [-1 0 0] [0 1 0] 9 9 admast))
  (map (i \ (: r (0.7 + 0.55 * i) h (1.6 * r) e (r - h / 6.0) y (30.81 - 0.5 * h)
              [(ripple 1.5 0.45 (0.25 * i) (neon [44.95 y (25 + e)] [-1 0 0] h "(" (rgb 1 0.15 0.85)))
               (ripple 1.5 0.45 (0.25 * i) (neon [44.95 y (25 - e)] [-1 0 0] h ")" (rgb 1 0.15 0.85)))])) ^3)
  (neon [44.95 24.5 25] [-1 0 0] 1.3 "GTX" (rgb 1 0.5 0.08))
  ; ..a street sweeper out of the garage, in the middle of the road before it, nose east,
  ; headlights on: a big four-by-four's body, its hood sloping to the nose, a raked
  ; windscreen and a cabin narrowing to its roof, all yellow, on a steel roller each end
  (roller -35.5 0.75) (roller -39.2 0.75)
  (whole (skin {'all sweepyellow}
          (cut [-34.4 11 23.275] [-35.6 11.3 23.275] [-34.4 11 26.725]
           (cut [-40.2 11 23.275] [-40.2 11 26.725] [-39.9 11.3 23.275]
            (cut [-34.4 9 23.725] [-34.75 9 23.275] [-34.4 12 23.725]
             (cut [-34.75 9 26.725] [-34.4 9 26.275] [-34.75 12 26.725]
              (solid (box [-40.2 9.9 23.275] [-34.4 11.3 26.725]))))))))
  (whole (skin {'all sweepyellow}
          (cut [-35.55 11.3 23.5] [-36.35 12.4 23.5] [-35.55 11.3 26.5]
           (cut [-40.1 11.3 23.5] [-40.1 11.3 26.5] [-39.8 12.4 23.5]
            (cut [-36 11.3 23.425] [-40 11.3 23.425] [-36 12.4 23.675]
             (cut [-36 11.3 26.575] [-40 11.3 26.575] [-36 12.4 26.325]
              (solid (box [-40.1 11.25 23.425] [-35.5 12.4 26.575]))))))))
  (whole (skin {'all sweepyellow} (solid (box [-34.4 9.95 23.2] [-34.22 10.25 26.8]))))
  (whole (skin {'all sweepyellow} (solid (box [-38.2 12.4 24.775] [-37.8 12.55 25.225]))))
  (decal [-34.21 10.1 25] [1 0 0] [0 1 0] 3.6 0.27 hazard)
  (decal [-34.39 10.48 25] [1 0 0] [0 1 0] 1.95 0.45 grille)
  (decal [-35.94 11.857 25] [0.809 0.588 0] [-0.588 0.809 0] 2.6 1.05 cabglass)
  (decal [-39.948 11.903 25] [-0.965 0.263 0] [0.263 0.965 0] 2.3 0.7 cabglass)
  (decal [-37.03 11.853 23.538] [0 0.222 -0.975] [0 0.975 0.222] 0.85 0.7 cabglass)
  (decal [-38.7 11.853 23.538] [0 0.222 -0.975] [0 0.975 0.222] 2 0.7 cabglass)
  (decal [-37.03 11.853 26.462] [0 0.222 0.975] [0 0.975 -0.222] 0.85 0.7 cabglass)
  (decal [-38.7 11.853 26.462] [0 0.222 0.975] [0 0.975 -0.222] 2 0.7 cabglass)
  (decal [-37.3 10.6 23.265] [0 0 -1] [0 1 0] 5 0.22 hazard)
  (decal [-37.3 10.6 26.735] [0 0 1] [0 1 0] 5 0.22 hazard)
  (bulb [-34.37 10.75 23.875] (rgb 1 0.95 0.82))
  (bulb [-34.37 10.75 26.125] (rgb 1 0.95 0.82))
  ; ..the garage it came out of, shut, a strip over it
  (decal [-44.69 10.75 25] [1 0 0] [0 1 0] 4.6 3.8 garage)
  (strip-light [-44.5 12.9 25])
  ; the UNN recruitment office across the road: five storeys of concrete, four broad
  ; buttresses sloping down from the top of the first to the pavement; from high on the
  ; second each reaches out a beam, braced steeply at its root, level over the street;
  ; between the middle two, steps up to its doors, shut, and its banner over them
  ; ..its three upper storeys over the two below, which stand back between the buttresses,
  ; the middle bay deepest and bare but for the doors and the banner
  (skin {'all concrete 'walls unnwall} (solid (box [-18 8.85 35] [18 18 47])))
  (skin {'all concrete 'walls unnwall} (solid (box [-18 18 33] [18 31.5 47])))
  (air (box [-3.2 9 34.9] [3.2 18 37]))
  (skin {'all concrete} (solid (box [-3.2 8.85 36.9] [3.2 18 37.1])))
  (repeat 4 [9 0 0]
   [(skin {'all concrete} (solid (box [-14.8 9 31.8] [-12.2 32.2 37.1])))
    (skin {'all concrete} (cut [-14.8 9 29] [-12.2 9 29] [-13.5 13.5 31.8] (solid (box [-14.8 9 29] [-12.2 13.5 33]))))
    (skin {'all concrete} (cut [-14.8 18.2 33] [-12.2 18.2 33] [-13.5 20.6 30.4] (solid (box [-14.8 18.2 30.4] [-12.2 22.6 33]))))])
  (beam -13.5) (beam -4.5) (beam 13.5)
  ; ..its windows: narrow and deep, three to a broad bay and one to an end, on each storey
  ; over the doors' two; and down each side
  (map (q \ unnslot (q 0) (q 1) 33 0) (catmap (y \ map (x \ [x y]) [-16.4 -11 -9 -7 -2 0 2 7 9 11 16.4]) [19.3 23.8 28.3]))
  (map (x \ unnslot x 14.8 35 0) [-16.4 -11 -9 -7 7 9 11 16.4])
  (map (q \ unnslot (q 0) (q 1) (q 2) (q 3)) (catmap (y \ catmap (z \ [[z y -18 -1.0] [z y 18 1.0]]) [37 41 45]) [14.8 19.3 23.8 28.3]))
  ; ..the third beam deeper and the column's width, a walkway along its top railed both sides
  ; from the column to the buttress, and either side of the column a red beacon, a little
  ; quicker than the girder's
  (skin {'all concrete} (solid (box [3 20 19.4] [6 22.6 31.8])))
  (skin {'floor grate 'walls darkmetal} (solid (box [3 22.6 19.5] [6 22.68 31.8])))
  (map (x \ [(map (j \ skin {'all sconcemetal} (solid (box [(x - 0.03) 22.68 (19.6 + 1.5 * j)] [(x + 0.03) 23.7 (19.66 + 1.5 * j)]))) ^9)
             (skin {'all sconcemetal} (solid (box [(x - 0.04) 23.62 19.5] [(x + 0.04) 23.7 31.8])))
             (skin {'all sconcemetal} (solid (box [(x - 0.02) 23.12 19.5] [(x + 0.02) 23.18 31.8])))]) [3.1 5.9])
  (beacon 1.3 0.45 (bulb [2.9 21.2 17.65] (rgb 1 0.06 0.03)))
  (beacon 1.3 0.45 (bulb [6.1 21.2 17.65] (rgb 1 0.06 0.03)))
  (repeat 4 [0 0.15 0.5] [(skin {'all concrete} (solid (box [-3.2 9 28.6] [3.2 9.15 37])))])
  (air (box [-1.7 9.6 36.8] [1.7 12.6 37.5]))
  (decal [0 11.1 37.49] [0 0 -1] [0 1 0] 3.4 3 unndoor)
  (decal [0 15.3 36.88] [0 0 -1] [0 1 0] 3.6 4.8 unnbanner)
  (bulb [0 12.9 36.4] (rgb 1 0.85 0.6))
  ; ..a lamp looking up from each buttress beside the doors where its slope meets its upright,
  ; and one looking down from each side of the doors' bay half a metre over them
  (lamp [-4.5 13.8 31.8] [0 0 -1] [0 1 0]) (lamp [4.5 13.8 31.8] [0 0 -1] [0 1 0])
  (lamp [-3.2 14.3 35.5] [1 0 0] [0 -1 0]) (lamp [3.2 14.3 35.5] [-1 0 0] [0 -1 0])
  ; ..and at its door a memorial: wreaths on easels either side and one on the doors,
  ; bouquets heaped along the wall and up the steps' ends, and on the landing eight candles
  ; round, seven brown and lit, the purple one far left unlit
  (easel -2.1 9.6 34.4) (easel 2.1 9.6 34.4)
  ; ..drifts of them against the walls, deepest either side of the doors, down the stairs'
  ; sides to the pavement, and in the bays either side
  (drift heapwarm -3.25 3.25 28.2 36.95 0.25 stairh stairg)
  (plant 420 100 -3.2 3.2 28.4 36.9 stairh stairg)
  (drift heappale -12.25 -5.75 28.4 35.05 0.25 (bayh -12.2 -5.8) bayg)
  (drift heappale 5.75 12.25 28.4 35.05 0.25 (bayh 5.8 12.2) bayg)
  (drift heapwarm -18.0 -14.75 28.4 35.05 0.25 (outh -14.8 -18.0) bayg)
  (drift heapwarm 14.75 18.0 28.4 35.05 0.25 (outh 14.8 18.0) bayg)
  (plant 260 1100 -12.2 -5.8 28.6 35 (bayh -12.2 -5.8) bayg) (plant 260 1300 5.8 12.2 28.6 35 (bayh 5.8 12.2) bayg)
  (plant 130 1500 -18.0 -14.8 28.6 35 (outh -14.8 -18.0) bayg) (plant 130 1600 14.8 18.0 28.6 35 (outh 14.8 18.0) bayg)
  (decal [0 11.6 37.47] [0 0 -1] [0 1 0] 0.8 0.8 wreath)
  (candle 0.21 9.6 33.808 0.32 wax) (candle 0.508 9.6 33.51 0.26 wax)
  (candle 0.508 9.6 33.09 0.3 wax) (candle 0.21 9.6 32.792 0.22 wax)
  (candle -0.21 9.6 32.792 0.28 wax) (candle -0.508 9.6 33.09 0.34 wax)
  (candle -0.508 9.6 33.51 0.24 wax) (candle -0.21 9.6 33.808 0.3 purplewax)
  (flames (rgb 1 0.62 0.25) [[0.21 9.925 33.808] [0.508 9.865 33.51] [0.508 9.905 33.09] [0.21 9.825 32.792] [-0.21 9.885 32.792] [-0.508 9.945 33.09] [-0.508 9.845 33.51]])
  ; ..across from the shop, on the far corner of the short street, a block of bare
  ; poured concrete, a storey over it: blind below, its top two storeys each a pair
  ; of broad dark panes sunk deep in each face, a heavy lip round its roof
  (skin {'all concrete} (solid (box [-45 8.85 33] [-33 26 47])))
  (skin {'all concrete} (solid (box [-45 24.4 32.3] [-32.3 26.6 47])))
  ; ..aerials on its roof, a nest by the corner over the shop and another at the back
  (aerials -35.2 26.6 35.2 [[0 0 6] [1 0.6 4.5] [-0.8 0.5 3.2] [0.4 1.2 2.4]])
  (aerials -42.6 26.6 44.2 [[0 0 4.2] [0.7 -0.4 2.8] [-0.5 -0.7 3.5]])
  (map (q \ slot (q 0) (q 1) 'z) (catmap (y \ map (x \ [x y]) [-42.4 -38]) [16.9 20.5]))
  (map (q \ slot (q 0) (q 1) 'x) (catmap (y \ map (z \ [z y]) [38.5 43.5]) [16.9 20.5]))
  ; ..and a steel girder from its corner near the shop's roof, out to the office's first
  ; beam, along through the points of all four and through the one on the column, and back
  ; the same way to the building east; a red beacon flashing under it at each free point, the
  ; girder laid in pieces meeting over each so a corner of its underside takes the light
  (mirror-x 0 [(whole (skin {'all darkmetal} (solid (prism 0.8 [[-33.855 21.2 34.418] [-14.361 21.2 21.314] [-15.142 21.2 20.152] [-34.636 21.2 33.256]]))))])
  (: xs [-15.2 -14.5 -13.5 -12.5 -5.5 -4.5 -3.5 12.5 13.5 14.5 15.2]
    (map (i \ map (q \ whole (skin {'all darkmetal} (solid (box [(xs i) 21.2 (q 0)] [(xs (i + 1)) 22 (q 1)])))) [[20.2 20.9] [20.9 21.6]]) ^10))
  (map (x \ blink (bulb [x 21.08 20.9] (rgb 1 0.06 0.03))) [-13.5 -4.5 13.5])
  ; the office tower east of the office, its door on the pavement, alleys either side of it
  ; and behind; over the roofs the sky open to the top of the climb, a fall from it caught
  ; by the roofs under it
  (skin {'floor paving 'walls facade} (street [18 8.85 47] [45 45 56]))
  (skin {'all paving} (solid (box [18 8.85 33] [45 9 56])))
  (skin {'floor gravel} (void [5 45 20] [60 140 70]))
  ; ..and the city round about it
  city
  ; ..the pull, a whole one through the offices, easing above them to a seventh at the top
  (gravity tower-pull)
  (move [32.5 9 43]
   [; ..six whole floors and the stairs through them
    (skin {'walls cladding 'floor carpet 'ceiling cast} (solid (box [-10 0 -10] [10 24 10])))
    (map storey ^6)
    (air (box [-1.5 0 -10.05] [1.5 3 -9.65]))
    (map (k \ stair k ()) ^6)
    mast
    ; ..its roof the first floor come apart: the stairs on up, columns, stubs of wall
    (stair 6 ())
    (map (c \ (skin {'all cast} (solid (box [(c 0 - 0.25) 24 (c 1 - 0.25)] [(c 0 + 0.25) (c 2) (c 1 + 0.25)]))))
         [[7.5 7.5 27.7] [-7.5 7.5 27.7] [-7.5 -7.5 27.7] [2.5 -7.5 25.5] [-2.5 2.5 26.2]])
    (map (w \ (skin {'all cladding} (solid (box (w 0) (w 1)))))
         [[[-10 24 -10] [-4 26.2 -9.7]] [[-10 24 9.7] [-2 25.4 10]] [[9.7 24 -10] [10 27.7 -6]] [[-10 24 1] [-9.7 25 6]]])
    (desk -5 24.75 -6) (chair -4.4 24.45 -5.2 160) (cabinet 1 25.3 8.5)
    ; ..the next floor in three plates, its stairs with steps gone
    (slab 6.5 28 6.25 7 7.5) (slab -5.5 28 6 9 8) (slab -5.75 28 -5.25 7.5 8.5)
    (stair 7 [7 8 15])
    (desk 6 28.95 7) (chair -6 28.6 5 180) (tile 4 28.4 4)
    ; ..the next drifted apart, and rubble up from it
    (slab 5.8 32 -6.3 7.2 6.6) (slab -5.4 32.2 -7.35 8.8 5.7) (slab -4.75 31.8 6.6 6.5 7.2)
    (map (b \ (skin {'all cast} (solid (box [(b 0 - 0.6) (b 2 - 0.8) (b 1 - 0.6)] [(b 0 + 0.6) (b 2) (b 1 + 0.6)]))))
         [[8 -1.8 32.85] [7.2 0.2 33.7] [8.2 2.1 34.55] [5.6 1.9 35.4]])
    ; ..and the last, a few slabs adrift
    (slab 6.5 36 6.5 6 6) (slab -6.25 36.4 1 6.5 6) (turn 12 [0 -8] [(slab 0 35.6 -8 8 4)])
    (cabinet 8 37.6 8) (monitor 5 36.2 4.5)
    ; ..the way up, and the furniture adrift off it
    (map piece route)
    (map piece adrift)
    ; ..at the top the orb, turning, and on its own platform the telescope looking up at it
    (slab (scope-at 0) (scope-at 1) (scope-at 2) 4 4)
    (telescope scope-at (aim 'deg) (aim 'pitch) (rgb 0.9 0.9 0.87))
    (coarse 4 (glow (orb orb-at 6 pinkorb 0.06)))
    (coarse 4 (glow (inward (orb orb-at 5.95 pinkin 0.06))))
    (herald-at orb-at 1.6 5.9 smiley "ring.l" ())])
  (poster [-4.7 -7.8 6.4] 0.7 1.0 ())
  ; inside the easternmost block, a room no one can reach: a window in its west face onto the
  ; chamber beside it, and a door in its east wall
  (room [11.3 -9 -4] [18.7 -5.8 3.7])
  (octwin [10.9 -8.1 -3.7] [11.4 -6.4 1.23] 0.3 glass)
  ; ..and beside the window a screen, facing the platform's end
  (wallscreen [11 -9 2.51] [-1 0 0])
  ; ..two in the first alcove west of the shafts' way, on its back wall
  (wallscreen [-9.82 -9 10] [0 0 -1])
  (wallscreen [-8.18 -9 10] [0 0 -1])
  (door [18.7 -9 2] 1.2 2.2)
  ; the bins: on the platform against the blocks either side of the hallway and at its
  ; ends, and in each wing against the front block
  (mirror-x 0
   [(bin [-5 -9 -0.4] 0.55 0.55 0.95 binmetal binsign)
    (bin [-10.5 -9 -1.0] 0.55 0.55 0.95 binmetal binsign)
    (bin [-15 -9 4.4] 0.55 0.55 0.95 binmetal binsign)]))
