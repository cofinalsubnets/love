; `love play src/apps/lore/levels/roll.l`: a pink ball rolled over grey dunes under a black
; sky, the dunes a square that goes on round itself both ways, so they never end. no sky is
; said: the ambient lights it, a moonlight low across it shades the dunes' sides, and a cold
; mist closes round, the land fading into it and it into the gloom with no edge between,
; banks of it drifting low over the dunes. the ball starts at the bottom of a hollow whose sides
; it cannot climb straight, only by rocking back and forth up them. high overhead a bright
; circle sends down a beam whose spot searches the land, and keeps to the ball once it finds it
(borrow 'scenery)

(: lx 96.0 lz 96.0)                     ; the square, round each way
; the dunes: two long swells crossing and a short one on them, each a whole number of times
; round the square, so they meet themselves where it wraps
(: (wave a b o x z) (0.5 + 0.5 * sin (tau * (a * x / lx + b * z / lz) + o)))
(: (dune x z) (3.2 * wave 2 1 0.3 x z * wave -1 3 1.1 x z + 0.7 * wave 5 -4 0.0 x z))
(: sx (lx / 2) sz (lz / 2))
; the hollow in the middle: a valley pd deep, its sides steepening toward a rim about pr out,
; past what the ball can climb straight but not what it can rock its way up; the rim wavering
; round it, the floor lying off the plain's middle, the dunes going on through it lower;
; the wavering none at its own middle, so nothing creases there. each about the
; nearest hollow round the square
(: pd 7.0 pr 11.0)
(: (per d l) (d - l * floor (d / l + 0.5)))
(: (hollow x z) (: dx (per (x - sx + 1.5) lx) dz (per (z - sz - 1.0) lz) a (atan2 dz dx) d (sqrt (2 dx + 2 dz)) k (d / (d + 4.0))
   R (pr * (1.0 + k * (0.1 * sin (2.0 * a + 0.7) + 0.06 * sin (3.0 * a + 2.1) + 0.04 * sin (5.0 * a + 4.0))))
   u (min 1.0 (d / R)) c (cos (0.5 * pi * u))
   (0.0 - pd * (0.85 + 0.15 * k * sin (a + 1.3)) * c * c)))
(: (ground x z) (: dx (per (x - sx) lx) dz (per (z - sz) lz) r (sqrt (2 dx + 2 dz))
   (dune x z * (0.35 + 0.65 * ease r 6.0 24.0) + hollow x z)))
; ..laid half the square past each edge too, so from anywhere in it the eye sees them go on;
; every metre over the hollow, every two elsewhere
(: hm (lx / 2) (steps a b g) (map (i \ a + g * i) ^(int ((b - a) / g + 0.5)))
   (axis s l) (steps (0.0 - hm) (s - 24.0) 2.0 + steps (s - 24.0) (s + 24.0) 1.0 + steps (s + 24.0) (l + hm) 2.0 + [(l + hm)])
   xs (axis sx lx) zs (axis sz lz) X (gem-tray [#xs] xs))
(: (rows f) (map (z \ (: Y (f X z) (map (i \ [(xs i) (peep Y i 0.0) z]) ^#xs))) zs))
(: sand (feel 'sand (texture 8 8 3 '((fill (grey 0.55))))))

(level "the dunes"
  (surface 'plane lx lz)
  (textures {'wall sand 'floor sand 'ceiling sand 'door sand})
  (start [(sx - 1.5) (ground (sx - 1.5) (sz + 1.0)) (sz + 1.0)] 0 -18)
  (roller 0.35 (rgb 0.95 0.45 0.66) 0.25)
  (ambient (rgb 0.065 0.065 0.065)) (moonlight [-0.8 0.6 -0.5] (rgb 0.33 0.33 0.33))
  (mist (rgb 0.11 0.113 0.12) 2 28)
  (banks 40 14 (rgb 0.06 0.06 0.066) [0.6 0.25])
  (beam 60 3.5 1.5 (rgb 1.0 0.97 0.9))
  (void [(-4 - hm) (-3 - pd) (-4 - hm)] [(lx + hm + 4) 30 (lz + hm + 4)])
  (land sand (rows ground)))
