; `love play roll`: a ball rolled over grey dunes under a black
; sky, the dunes a square that goes on round itself both ways, so they never end. no sky is
; said: the ambient lights it, a moonlight low across it shades the dunes' sides, and a cold
; mist closes round, the land fading into it and it into the gloom with no edge between,
; banks of it drifting low over the dunes. the ball starts at the bottom of a hollow whose sides
; it cannot climb straight, only by rocking back and forth up them. high overhead a bright
; circle sends down a beam whose spot searches the land. the ball shows its colour, a new one
; each time, only in the light; and the longer it is in the spot the more the beam heeds it,
; till it holds the ball, and the circle becomes a sun or a moon over a land the colours
; across from the ball's. under it all four tones: a minor seventh in the hollow, the minor
; triad and its octave out of it, going major as the colours come
(borrow scenery horn (vec sq c+ c- c* dot hash01 smooth) (world placed mine player-of land-under near-to wrapped cloud-through note-hz))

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

; --- a mist's banks: each a glow facing the eye, an oval twice as wide as tall, thickest in
;     its middle and gone at its rim; laid where it has drifted to round the surface, the
;     copy nearest the eye, on the land under it, and thinning as the eye comes into it;
;     the land behind met over a quarter of one's breadth, not a hair ---
(: banks-feat
   (:
     bank-k 12
     (bank-tris n) (: k bank-k m (1 + 2 * k)
       (one i) (: o (i * m) (r j) (1 + j % k) (s j) (1 + k + j % k)
         (catmap (j \ [[o (o + r j) (o + r (j + 1)) -2] [(o + r j) (o + s j) (o + s (j + 1)) -2] [(o + r j) (o + s (j + 1)) (o + r (j + 1)) -2]]) ^k))
       (star-tray [(4 * 3 * k * n)] (cats (catmap one ^n))))
     (frame st) (: b (placed st 'banks @ () () q (q 0 'data)) sf (st 'sc 'surf)
       (? (!(tablet? b) || !(tablet? sf)) ()
          (: n (b 'n) r (b 'r) w (b 'wind) t (st 'mt) lx (sf 'lx) lz (sf 'lz) k bank-k
             e [(st 'px) (st 'py) (st 'pz)] (ground x z) (land-under st x z)
             rows (map (i \ (: X (near-to (hash01 (i + 7) * lx + w 0 * t) (e 0) lx) Z (near-to (hash01 (i + 31) * lz + w 1 * t) (e 2) lz)
                               s (0.6 + 0.8 * hash01 (i + 57)) R (r * s) Y (ground X Z + 0.15 * R)
                               d (sqrt (sq (X - e 0) + sq (Y - e 1) + sq (Z - e 2))) u (min 1.0 (max 0.0 ((d - 0.3 * R) / (0.7 * R)))) a (s * 2 u * (3.0 - 2.0 * u)) c (b 'c)
                               (ring q f) (map (j \ (: an (tau * j / k) [X Y Z (q * 0.5 * R * cos an) (q * 0.25 * R * sin an) (f * a * c 0) (f * a * c 1) (f * a * c 2)])) ^k)
                               ([[X Y Z 0.0 0.0 (a * c 0) (a * c 1) (a * c 2)]] + ring 0.5 0.6 + ring 1.0 0.0)))
                       ^n)
             vs (cats rows)
             [[(gem-tray [(8 * #vs)] (cats vs)) (mine st 'banks @ m (peep m 'tris () @ () (: q (bank-tris n) (pin m 'tris q, q)) q q))]])))
     {'key 'banks 'frame frame}))
; ..n banks r metres across, that colour added where they are thickest, drifting x z metres a
; second, what is behind them met over a quarter of one's breadth
(: (banks n r c w) [(play banks-feat [0 0 0] {'n n 'r (1.0 * r) 'c c 'wind (map (* 1.0) w)}) (glows-soft (0.25 * r))])

; --- a beam: a bright circle high over its spot, searching the land along a slow figure round
;     the square until the roller rolls into it. each moment the roller spends in the spot it
;     gains the beam's heed, which it never loses and which creeps up while it hunts: once
;     heeded the spot goes after the roller, faster the more it heeds it, from a walk after a
;     brush to at once past nine tenths. then it holds it: over half a minute the beam and its
;     spot fade, the circle grows into a sun or a moon, thrown, whose light comes from where it
;     hung, and the land and the mist turn to colours across the wheel from the roller's.
;     its spot a moving light ---
(: beam-feat
   (:
     ; ..the heed a second wholly in the spot gains, and a second's creep while it hunts; how
     ;   fast the spot goes after the roller at a heed h, beam-chase h^1.5; the heed it holds at
     beam-heed 0.2 beam-creep 0.01 beam-chase 15.0 beam-lock 0.9 beam-drift 0.6
     (search h) (beam-chase * h * sqrt h)
     ; ..the seconds the fall from beam to sun or moon takes
     beam-fall 30.0
     ; ..how far into the spot a place d from its middle is, 1 well in it and 0 out past its rim
     (in-spot r d) (smooth ((1.25 * r - d) / (0.5 * r)))
     ; ..a colour of hue h round the wheel, s of it the hue's and the rest grey, as bright as v
     (tint h s v) (map (j \ v * (1.0 - s + s * (0.5 + 0.5 * cos (tau * (h - j / 3.0))))) ^3)
     ; ..the roller's colour, as it shows in the light, of a hue h
     (hue! st h) (player-of st @ () () b (pin b 'hue (tint h 0.9 1.0)))
     ; ..the fall, thrown when the beam holds the roller from a spot at P: a sun or a moon, its
     ;   way up from P to the circle, the land's own colour and the mist's about the hue across
     ;   from the roller's, its light near white: a sun's bright and warm, a moon's dim and cold
     (fall! st s P) (: bm (placed st 'beam 0 'data) sf (st 'sc 'surf) lx (sf 'lx) lz (sf 'lz) O (peep s 'o P)
       a (c- [(near-to (O 0) (P 0) lx) (bm 'h) (near-to (O 1) (P 1) lz)] [(P 0) (land-under st (P 0) (P 1)) (P 1)]) u (c* (1.0 / sqrt (dot a a)) a)
       g (clock 0 % 1000003) day (hash01 (g + 3) < 0.5) hc (s 'hue + 0.5)
       hs (hc + 0.16 * (hash01 (g + 5) - 0.5)) hl (hc + 0.1 * (hash01 (g + 9) - 0.5))
       ; ..and the sky over it of a hue of its own off the land's, across, a third or a quarter
       ;   round, or beside it: by day bright, paler low down, its clouds near white; by night
       ;   dark, its clouds that hue; clouds as thrown, and as they lie at an hour thrown
       hk (hs + [0.5 0.3333 -0.3333 0.25 -0.25 0.0833 -0.0833] (int (7.0 * hash01 (g + 13))))
       cv (['clear 'partly 'partly 'mostly] (int (4.0 * hash01 (g + 17)))) hr (24.0 * hash01 (g + 21))
       (pin s 'fall {'t (s 't) 'day day 'd u
                     'mist (day ? (tint hs 0.7 0.65) (tint hs 0.9 0.14)) 'land (tint hl 0.85 1.74)
                     'amb (day ? [0.2 0.2 0.2] [0.04 0.045 0.05]) 'c (day ? [0.74 0.7 0.63] [0.3 0.33 0.37])
                     'mid (day ? (tint hk 0.35 1.1) (tint hk 0.5 0.1)) 'top (day ? (tint hk 0.65 0.85) (tint hk 0.7 0.05))
                     'cloud (day ? (tint hk 0.1 1.0) (tint hk 0.5 1.0)) 'cover cv 'hour hr}))
     ; ..how far through its fall the beam is, 0 before
     (fallen s) (peep s 'fall () @ () 0.0 f (smooth ((s 't - f 't) / beam-fall)))
     ; ..across the shaft, as far out as it goes and as bright, falling softly to nothing at its rims
     bell [[-1.0 0.0] [-0.7 0.08] [-0.4 0.4] [0.0 1.0] [0.4 0.4] [0.7 0.08] [1.0 0.0]]
     ; ..each triangle laid both ways round, so the cull keeps it from either side
     (two-faced ts) (ts + map ([a b c t] \ [a c b t]) ts)
     (move st dt) (: bm (placed st 'beam @ () () q (q 0 'data)) sf (st 'sc 'surf)
       (? (!(tablet? bm) || !(tablet? sf)) st
          (: lx (sf 'lx) lz (sf 'lz) s (peep st 'beam () @ () (: h (hash01 (clock 0 % 1000003)) s {'t 0.0 'heed 0.0 'hue h 'p [(0.5 * lx) (0.84 * lz)]} _ (hue! st h) (pin st 'beam s, s)) s s)
             t (s 't + dt) _ (pin s 't t) r (bm 'r) b (player-of st) h (s 'heed)
             u (t * bm 'v / (2.5 * lx))
             p (? (h > 0.0 && tablet? b)
                  (: q (s 'p) dx (near-to (b 'p 0) (q 0) lx - q 0) dz (near-to (b 'p 2) (q 1) lz - q 1) d (sqrt (2 dx + 2 dz)) m (min 1.0 (search h * dt / max 1e-6 d))
                     [(q 0 + m * dx) (q 1 + m * dz)])
                  [(lx * (0.5 + 0.42 * sin (tau * 0.7 * u))) (lz * (0.5 + 0.42 * sin (tau * u + 1.0)))])
             pw [(wrapped (p 0) lx) (wrapped (p 1) lz)] _ (pin s 'p pw)
             ; ..the circle drifting after the spot, so the beam leans as it hurries and stands as it rests
             o (peep s 'o pw) k (min 1.0 (beam-drift * dt))
             _ (pin s 'o [(wrapped (o 0 + k * (near-to (pw 0) (o 0) lx - o 0)) lx) (wrapped (o 1 + k * (near-to (pw 1) (o 1) lz - o 1)) lz)])
             (? (!(tablet? b)) st
                (: d (sqrt (2 (near-to (b 'p 0) (pw 0) lx - pw 0) + 2 (near-to (b 'p 2) (pw 1) lz - pw 1)))
                   h' (min 1.0 (h + beam-heed * dt * in-spot r d + (h > 0.0 ? (beam-creep * dt) 0.0)))
                   _ (pin s 'heed h') _ (pins b 'shown (fallen s) 'pk ())
                   (h' >= beam-lock && peep s 'fall () = () ? (fall! st s pw, st) st))))))
     (frame st) (: bm (placed st 'beam @ () () q (q 0 'data)) sf (st 'sc 'surf) s (peep st 'beam ())
       (? (!(tablet? bm) || !(tablet? sf) || !(tablet? s)) ()
          (: lx (sf 'lx) lz (sf 'lz) e [(st 'px) (st 'py) (st 'pz)] r (bm 'r) h (bm 'h) rd (0.04 * h)
             ; ..fallen as far as fk: the shaft gone, the circle grown into the sun or the moon, its colour
             fk (fallen s) fl (peep s 'fall ()) c (fk = 0.0 ? (bm 'c) (: lc (fl 'c) m (max (lc 0) (max (lc 1) (lc 2))) (map (j \ bm 'c j + fk * (lc j / m - bm 'c j)) ^3)))
             S (: x (near-to (s 'p 0) (e 0) lx) z (near-to (s 'p 1) (e 2) lz) [x (land-under st x z) z])
             O (peep s 'o (s 'p)) D [(near-to (O 0) (S 0) lx) h (near-to (O 1) (S 2) lz)]
             hd (sqrt (2 (D 0 - e 0) + 2 (D 2 - e 2))) kd (1.0 - min 1.0 (max 0.0 ((hd - 30.0) / 16.0)))
             (vx p u v k) [(p 0) (p 1) (p 2) u v (k * c 0) (k * c 1) (k * c 2)]
             ; ..the circle, a hole in the dark the sky shows through, laid two metres off along its way so
             ;   the mist never takes it, as big as it looks; falling, it swings to the way the light comes
             ;   from, and grows, a sun more than a moon
             dv (c- D e) L (sqrt (dot dv dv)) u0 (c* (1.0 / L) dv) uf (fk = 0.0 ? u0 (c+ u0 (c* fk (c- (fl 'd) u0))))
             Q (c+ e (c* (2.0 / sqrt (dot uf uf)) uf)) rr (rd * 2.0 / L * (1.0 + fk * (fk = 0.0 ? 0.0 (fl 'day ? 1.5 0.6)))) n 24
             kc (kd + fk * (1.0 - kd))
             (ring q f) (map (j \ (: a (tau * j / n) [(q * rr * cos a) (q * rr * sin a) f])) ^n)
             os ([[0.0 0.0 0.9]] + ring 0.8 0.9 + ring 0.95 0.6 + ring 1.05 0.2 + ring 1.2 0.0)
             ; ..each point of it through what cloud lies over it as the sky's own sun is, its disc
             ;   and its rim the glow, so a cloud's edge crosses it and thin cloud only veils it
             ax (peep st 'eye-ru ())
             tr (? (fk = 0.0 || !(two? ax)) (map (_ \ [1.0 1.0]) os) (cloud-through st (map (o \ c+ (c- Q e) (c+ (c* (o 0) (ax 0)) (c* (o 1) (ax 1)))) os)))
             dvs (map (i \ (: o (os i) (vx Q (o 0) (o 1) (o 2 * kc * tr i (? (o 2 >= 0.6) 0 1))))) ^(#os))
             (fan o i) [o (1 + o + i) (1 + o + (i + 1) % n) -2]
             (band a b i) [[(a + i) (b + i) (b + (i + 1) % n) -2] [(a + i) (b + (i + 1) % n) (a + (i + 1) % n) -2]]
             dts (map (fan 0) ^n + catmap (j \ catmap (band (1 + j * n) (1 + (j + 1) * n)) ^n) ^3)
             ; ..the shaft down to the spot, brightest along its middle; what of it lies deep in the
             ;   mist drawn no farther off than bd, as big as it looks, and brighter by what the mist
             ;   takes there, so the mist dims it, not hides it; and gone by the time it comes to the land,
             ;   so it meets no slope edge on, its rows closer the lower
             ms (peep (st 'lvl) 'mist ()) mn (tablet? ms ? (ms 'near) 30.0) mf (tablet? ms ? (ms 'far) 60.0) bd (0.7 * mf)
             (fogged l) (min 0.75 (max 0.0 ((l - mn) / (mf - mn))))
             m 24 svs (catmap (i \ (: f (1.0 - 2 (1.0 - i / (m - 1.0))) P (c+ D (c* f (c- S D))) lo (min 1.0 (max 0.0 ((P 1 - S 1 - 0.3) / 3.5))) w (rd * 0.9 + f * (0.8 * r - rd * 0.9))
                                       o (c- P e) l (sqrt (dot o o)) q (min 1.0 (bd / max 1e-3 l)) P' (c+ e (c* q o)) w' (q * w)
                                       a ((1.0 - fk) * smooth lo * (0.025 + 0.05 * f) * exp (-0.015 * max 0.0 (l - bd)) / (1.0 - fogged (q * l)))
                                      (map ([x y] \ vx P' (x * w') 0.0 (y * a)) bell)))
                           ^m)
             k #bell (quad a b) [[a b (b + 1) -2] [a (b + 1) (a + 1) -2]]
             sts (two-faced (catmap (i \ catmap (j \ quad (k * i + j) (k * i + k + j)) ^(k - 1)) ^(m - 1)))
             (bt vs ts) [(gem-tray [(8 * #vs)] (cats vs)) (star-tray [(4 * #ts)] (cats ts))]
             (fk < 1.0 ? [(bt svs sts) (bt dvs dts)] [(bt dvs dts)]))))
     ; ..its light a spot from the circle down onto its spot, full within three quarters of its
     ;   breadth and gone past a quarter more, as bright on what is under it however high
     (lights st) (: bm (placed st 'beam @ () () q (q 0 'data)) s (peep st 'beam ()) sf (st 'sc 'surf)
       (? (!(tablet? bm) || !(tablet? s) || !(tablet? sf) || fallen s >= 1.0) ()
          (: lx (sf 'lx) lz (sf 'lz) r (bm 'r) x (s 'p 0) z (s 'p 1) O (peep s 'o (s 'p)) fk (fallen s)
             D [(near-to (O 0) x lx) (bm 'h) (near-to (O 1) z lz)] a (c- [x (land-under st x z) z] D) L (sqrt (dot a a))
             [{'at D 'fade (1.0 - fk) 'c (c* ((1.0 - fk) * 1.36 * L * L) (bm 'c)) 'r (2.0 * L) 'aim a 'cone [(atan (0.75 * r / L)) (atan (1.25 * r / L))]}])))
     ; ..the air as far through the fall as it is, from the level's own to the fall's; the sky
     ;   coming out from behind the mist's colour in steps, its foot the mist's so the land
     ;   meets it; its sun where the light comes from, kept down for a moon so the stars come
     ;   out; no disc of its own, the circle being the sun
     sky-steps 32.0
     (env st) (: s (peep st 'beam ()) fl (tablet? s ? (peep s 'fall ()) ())
       (? (!(tablet? fl)) ()
          (: lv (st 'lvl) k (fallen s) ml (lv 'moonlight) (mix a b) (map (j \ a j + k * (b j - a j)) ^3)
             q (floor (sky-steps * k) / sky-steps)
             m0 (lv 'mist 'c) d (fl 'd) mm (mix m0 (fl 'mist)) foot (map (j \ -(log (1.0 - min 0.99 (fl 'mist j))) / 1.5) ^3)
             {'mist mm 'ambient (mix (peep lv 'ambient [0.0 0.0 0.0]) (fl 'amb)) 'land (mix [1.0 1.0 1.0] (fl 'land))
              'moon [(mix (ml 'd) d) (mix (ml 'c) (fl 'c))]
              'sky {'sun (fl 'day ? d [(d 0) -0.25 (d 2)]) 'cover (fl 'cover) 'dye (fl 'cloud)
                    'gradient [foot (fl 'mid) (fl 'top)] 'disc 0.0 'veil (1.0 - k) 'hour (fl 'hour)}})))
     ; ..four tones over a root thrown once, justly: in the hollow a minor seventh, 10:12:15:18;
     ;   out of it the seventh glides up to the octave, 10:12:15:20; and as the land takes its
     ;   colours the third goes major with it, 4:5:6:8. each tone's phase run on from the last
     ;   chunk's, so a glide is a glide
     tone-k 0.03 tone-in 4.0 tone-glide 0.6 tone-w [1.0 0.8 0.8 0.7]
     (in-bowl st) (player-of st @ () 0 b (hollow (b 'p 0) (b 'p 2) < -0.15))
     (bus st n) (: s (peep st 'beam ())
       (? (!(tablet? s)) ()
          (: m (peep s 'tones () @ () (: m {'n 0 'root (note-hz (-15 + int (12.0 * hash01 (clock 0 % 1000003 + 29)))) 'ph [0.0 0.0 0.0 0.0] 'f () 'g 0.0 'up 0.0}
                                          _ (pin s 'tones m) m) m m)
             dt (n / (1.0 * song-rate)) up (max 0.0 (min 1.0 (m 'up + (in-bowl st ? (0.0 - dt) dt) / tone-glide)))
             k (fallen s) R (m 'root)
             f1 (map (* R) [1.0 (1.2 * exp (k * log (25.0 / 24.0))) 1.5 (1.8 * exp (smooth up * log (10.0 / 9.0)))])
             f0 (m 'f @ () f1 f f) g0 (m 'g) g1 (min 1.0 (g0 + dt / tone-in))
             j (iota n * 1.0) r (j / n) t ((m 'n + j) / song-rate) w (tau / song-rate)
             (ph i) (m 'ph i + w * (f0 i * j + (f1 i - f0 i) * j * j / (2.0 * n)))
             (end i) (m 'ph i + w * 0.5 * (f0 i + f1 i) * n @ x (x - tau * floor (x / tau)))
             (voice i) (: p (ph i) (tone-w i * (sin p + 0.25 * sin (2.0 * p)) * (0.85 + 0.15 * sin (tau * 0.23 * t + i))))
             y (tone-k * (g0 + (g1 - g0) * r) * foldl (\ a i (a + voice i)) (j * 0.0) ^4)
             _ (pins m 'n (m 'n + n) 'ph (map end ^4) 'f f1 'g g1 'up up)
             (y . y))))
     {'key 'beam 'move move 'frame frame 'lights lights 'env env 'bus bus}))
; ..h metres up, its spot r across, searching at speed metres a second
(: (beam h r v c) (play beam-feat [0 0 0] {'h (1.0 * h) 'r (1.0 * r) 'v (1.0 * v) 'c c}))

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
