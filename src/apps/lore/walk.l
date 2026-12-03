; walk -- a body walking in first person. a state holds 'px 'pz where it stands, 'th its
; bearing (radians from north toward east) and 'ph how far it looks up.
;   (walk-key st a g put)    view's turn, step and look actions, as far as g {'turn 'walk 'tilt
;                            'up 'down} says; (put st x z) moves it. () for any other action
;   (walk-look st dx dy g)   the mouse's dx dy pixels: turned g 'mouse radians a pixel right,
;                            looked up as far down, within g 'up and 'down
;   (walk-slide st x z free?)  to x z where free?, else along x alone, else z alone, else nowhere
;   (walk-dt st)             'dt the seconds since the last frame, 0.02..0.25, 'wall its clock
;   (walk-rail st a facing move)  on a rail: turns within facing of ahead, 'forward by
;                            (move st d), never back; 'stroll toggles 'walk; none once 'done
(module (walk walk-key walk-look walk-slide walk-dt walk-rail walk-binds walk-listed
         walk-body walk-ring walk-press walk-run? walk-afoot? walk-jump? walk-jump walk-move walk-ground walk-land walk-dip
         walk-hoist walk-hoisting? walk-pull-up walk-substeps walk-pace
         walk-moves walk-held walk-acts walk-push walk-lean walk-hop)
(borrow view)                          ; wrap, clamp
(:
 (walk-key st a g put) (: th (st 'th)
   (step d) (put st (st 'px + d * sin th) (st 'pz + d * cos th))
   (a @ 'turn-left (pin st 'th (wrap (th - g 'turn)))
        'turn-right (pin st 'th (wrap (th + g 'turn)))
        'forward (step (g 'walk))
        'back (step -(g 'walk))
        'look-up (pin st 'ph (min (g 'up) (st 'ph + g 'tilt)))
        'look-down (pin st 'ph (max (g 'down) (st 'ph - g 'tilt)))
        ()))
 (walk-look st dx dy g) (: k (g 'mouse)
   (pins st 'th (wrap (st 'th + k * dx)) 'ph (clamp (st 'ph - k * dy) (g 'down) (g 'up))))
 (walk-slide st x z free?) (? (free? st x z) (pins st 'px x 'pz z)
                              (free? st x (st 'pz)) (pin st 'px x)
                              (free? st (st 'px) z) (pin st 'pz z)
                              st)
 (walk-dt st) (clock 0 @ now (pins st 'dt (clamp ((now - peep st 'wall now) / 1000.0) 0.02 0.25) 'wall now))
 ; --- a body on its feet, over a game's ground: bd its pace, and at a place (bd 'at st x z) the
 ; floor near fl (bd 'floor p fl), the first on the way down from a to n (bd 'landing p a n),
 ; a height or (); the head blocked at y (bd 'head? p y); a body fitting (bd 'free st x z);
 ; 'put 'grav as the names say, and world's own hooks, defaulted. the feet's grip, what a
 ; state's 'tread may say instead: seconds from rest to full speed (0 at once), to a stop on the
 ; ground and in the air, and how far out the feet reach (0 the middle alone)
 walk-tread0 {'accel 0.1 'stop 0.06 'air-stop 0.4 'feet 0.12}
 walk-body0 {'walk-v 3.4 'run-k 1.65 'eye-h 1.6 'body-r 0.25 'jump-v 4.237 'coyote-t 0.12 'jq-t 0.15
             'stride 1.3 'mantle-h 0.6 'hoist-s 0.35 'climb-v 2.5 'fall-max 40.0 'head-h 1.75
             'land-min 2.2 'land-k 0.008 'land-dip 0.18 'dip-t 0.07
             'head? (\ p y 0) 'grav (\ st y 9.8) 'surf (\ st d d) 'surfed? (_ \ 0) 'kick (_ \ ())
             'ward (\ st x z dt st) 'thump (\ st s st) 'pinned? (st \ peep st 'held 0 = 1)
             'tread (\ st k (peep (peep st 'tread {}) k (walk-tread0 k)))}
 (walk-body o) (: (put t u) (foldl (\ t k (pin t k (u k))) t (keys u)) (put (put {} walk-body0) o))
 ; ..eight points r round x z
 (walk-ring x z r) (map (k \ (: a (k * pi / 4.0) [(x + r * cos a) (z + r * sin a)])) ^8)
 ; ..the actions a body on its feet takes: ways for the frame's walk, [action ahead right
 ; sprint], each repeating as held, and a jump
 walk-moves [['forward 1 0 0] ['back -1 0 0] ['sprint 1 0 1] ['sprint-back -1 0 1] ['sprint-left 0 -1 1]
             ['sprint-right 0 1 1] ['strafe-left 0 -1 0] ['strafe-right 0 1 0]]
 walk-held (map (m \ m 0) walk-moves)
 walk-acts (walk-held + ['jump])
 ; ..a's way in moves added to the frame's walk; () where moves has none
 (walk-push st a moves) (filter (m \ m 0 = a) moves @ () ()
   l (: m <l _ (m 3 = 1 ? (pin st 'run-at (st 'mt))) (pins st 'mf (peep st 'mf 0 + m 1) 'ms (peep st 'ms 0 + m 2))))
 ; ..a walking key's way for the frame, or a jump, at once or kept for the landing; else ()
 (walk-press st a bd) (a = 'jump ? (walk-jump? st bd ? (walk-jump st bd) (pin st 'jq (st 'mt))) (walk-push st a walk-moves))
 ; ..a touch's stick as it leans: x right and y ahead, 1 a key's; past its rim a sprint
 (walk-lean st x y run) (pins st 'mf (peep st 'mf 0 + y) 'ms (peep st 'ms 0 + x), run ? (pin st 'run-at (st 'mt)) st)
 ; ..a jump by a touch, p whether one could be had as it came down: good yet though a ledge
 ; was run off since, but for a jump made since
 (walk-hop st p bd) (p && !(walk-hoisting? st) && peep st 'held 0 = 0 && peep st 'gt -9.0 > -9.0 ? (walk-jump st bd) (walk-press st 'jump bd))
 (walk-run? st) (st 'mt - peep st 'run-at -9.0 < 0.2)
 ; ..the frame's strides, the feet on: 'gv the speed over the ground, 'sw the stride's phase, pi
 ; a step, and 'foot 1 as a foot comes down
 (walk-pace st dt on bd) (: v (on ? (sqrt (2 (peep st 'vx 0.0) + 2 (peep st 'vz 0.0))) 0.0) sw0 (peep st 'sw 0.0) sw (sw0 + pi * v * dt / bd 'stride)
   (pins st 'gv v 'sw sw 'foot (floor (sw / pi) > floor (sw0 / pi) ? 1 0)))
 ; ..the feet down: neither rising, falling nor pulled up onto a ledge
 (walk-afoot? st) (peep st 'fv 0.0 = 0.0 && !(walk-hoisting? st))
 ; ..a jump from the ground, or a moment after leaving it
 (walk-jump? st bd) (!(walk-hoisting? st) && peep st 'held 0 = 0 && st 'mt - peep st 'gt -9.0 <= bd 'coyote-t)
 (walk-jump st bd) (pins st 'fv (bd 'jump-v) 'gt -9.0 'jq -9.0)
 ; ..in the air against a ledge no more than 'mantle-h over the feet, a pull up onto it where
 ; a body fits: the ledge looked for a body's breadth on the way, and stood on as far in
 (walk-hoist st x z bd) (: eh (bd 'eye-h) br (bd 'body-r) mh (bd 'mantle-h)
   fl (st 'py - eh) dx (x - st 'px) dz (z - st 'pz) d (max 1e-9 (sqrt (2 dx + 2 dz)))
   cx (x + br * dx / d) cz (z + br * dz / d) t (bd 'floor (bd 'at st cx cz) (fl + mh)) y0 (st 'py)
   (? (!(charm? t || gem? t) || t <= fl + 0.001 || t > fl + mh + 0.001) 0
      (: _ (pin st 'py (t + eh)) ok (bd 'free st cx cz) _ (pin st 'py y0)
         (ok ? (: _ (pins st 'fv 0.0 'hoist {'y0 y0 'y1 (t + eh) 'x0 (st 'px) 'z0 (st 'pz) 'x1 cx 'z1 cz 'k 0.0}) 1) 0))))
 ; ..the pull up under way: up first, then in over the edge, eased at both ends
 (walk-pull-up st dt bd) (: h (st 'hoist) k (min 1.0 (h 'k + dt / bd 'hoist-s)) (e a b u) (a + (b - a) * u * u * (3.0 - 2.0 * u))
   a (min 1.0 (k / 0.7)) b (max 0.0 ((k - 0.4) / 0.6))
   _ (pins st 'py (e (h 'y0) (h 'y1) a) 'px (e (h 'x0) (h 'x1) b) 'pz (e (h 'z0) (h 'z1) b) 'fv 0.0 'mf 0 'ms 0 'vx 0.0 'vz 0.0)
   (pin st 'hoist (k >= 1.0 ? () (pin h 'k k))))
 (walk-hoisting? st) (tablet? (st 'hoist))
 ; ..the frame's walk: the ways summed, no faster for two at once, and how fast it went; while
 ; a kick off a wall lasts, none of the walk into the wall, and the kick's own way
 (walk-move st dt bd) (: f (peep st 'mf 0) s (peep st 'ms 0) n (sqrt (2 f + 2 s)) th (st 'th) x0 (st 'px) z0 (st 'pz)
   wv (bd 'walk-v) rk (walk-run? st ? (bd 'run-k) 1.0)
   k (wv * dt / max 1.0 n * rk) dx (k * (f * sin th + s * cos th)) dz (k * (f * cos th - s * sin th)) b (bd 'kick st)
   ; ..the velocity drawn to the wish's, which the feet take
   acc (bd 'tread st 'accel) top (wv * rk) air (peep st 'fv 0.0 != 0.0) h0 (peep st 'hv [0.0 0.0])
   h1 (acc <= 0.0 ? [0.0 0.0]
       (: w [(dx / dt) (dz / dt)] e [(w 0 - h0 0) (w 1 - h0 1)] l (sqrt (2 (e 0) + 2 (e 1)))
          r (top * dt / max 1e-3 (n > 0 ? acc (bd 'tread st (air ? 'air-stop 'stop))))
          (l <= r ? w [(h0 0 + e 0 * r / l) (h0 1 + e 1 * r / l)])))
   mv (acc > 0.0 ? [(0.5 * dt * (h0 0 + h1 0)) (0.5 * dt * (h0 1 + h1 1))] [dx dz]) dx' (mv 0) dz' (mv 1)
   d (bd 'surf st (atom? b ? [dx' dz'] (: e (min 0.0 (dx' * b 0 + dz' * b 1)) w (e - b 2 * dt) [(dx' - w * b 0) (dz' - w * b 1)])))
   x (x0 + d 0) z (z0 + d 1)
   _ (? (n > 0 || two? b || dx' != 0.0 || dz' != 0.0) (: _ (peep st 'fv 0.0 != 0.0 && !(bd 'free st x z) && walk-hoist st x z bd ? st (bd 'put st x z))
                             (st 'px != x || st 'pz != z ? (bd 'ward st x z dt) st)))
   ; ..and what it met takes of the velocity
   _ (? (acc > 0.0) (pin st 'hv (atom? b && abs (st 'px - x) + abs (st 'pz - z) > 1e-9 ? (bd 'surfed? st ? [0.0 0.0] [((st 'px - x0) / dt) ((st 'pz - z0) / dt)]) h1)))
   (pins st 'mf 0 'ms 0 'vx ((st 'px - x0) / dt) 'vz ((st 'pz - z0) / dt)))
 ; ..what the feet stand on: a step up climbed, a step down or an edge fallen from to what is
 ; under, a jump flown till it comes down on something; not while they are held
 (walk-ground st dt bd) (: x (st 'px) z (st 'pz) eh (bd 'eye-h) fl (st 'py - eh)
   (? (bd 'pinned? st) (pins st 'fv 0.0 'gt (st 'mt))
      (: r (bd 'tread st 'feet) ps (map (q \ bd 'at st (q 0) (q 1)) ([x z] . (r > 0.0 ? (walk-ring x z r) ()))) p0 <ps
         ; ..the floor under the middle, or under the feet's edge where that is a step higher
         (num? y) (charm? y || gem? y)
         (top l) (: m <l r (foldl (\ a y (num? y && !(num? a && a >= y) ? y a)) () >l)
                   (num? r && !(num? m && r <= m + 0.05) ? r m))
         f (top (map (p \ bd 'floor p fl) ps)) v (peep st 'fv 0.0) got (num? f)
         (? (got && v <= 0.0 && f > fl + 0.001) (pins st 'py (min f (fl + bd 'climb-v * dt) + eh) 'fv 0.0 'gt (st 'mt))
            (got && v <= 0.0 && f >= fl - 0.001) (pins st 'fv 0.0 'gt (st 'mt))
            (: v2 (max -(bd 'fall-max) (v - bd 'grav st fl * dt)) n (fl + 0.5 * (v + v2) * dt)   ; the step's mean speed: the arc the same at any step
               ; ..rising, the head stops at what is over it; falling, the feet at the first
               ; floor on the way
               g (v2 < 0.0 && !(got && n <= f) ? (top (map (p \ bd 'landing p fl n) ps)) ())
               (? (v2 > 0.0 && bd 'head? p0 (n + bd 'head-h)) (pin st 'fv 0.0)
                  (got && n <= f) (walk-land (pin st 'py (f + eh)) v2 bd)
                  (num? g) (walk-land (pin st 'py (g + eh)) v2 bd)
                  (pins st 'py (n + eh) 'fv v2)))))))
 ; ..come down at v: the eye sunk as hard as it hit and sprung back, a thump, and a jump kept
 ; for it taken
 (walk-land st v bd) (: s -v _ (pins st 'fv 0.0 'gt (st 'mt)) a (min (bd 'land-dip) (bd 'land-k * s))
   _ (? (s >= bd 'land-min) (bd 'thump (a > 0.0 - walk-dip st bd ? (pin st 'dip [a (st 'mt)]) st) s))
   (st 'mt - peep st 'jq -9.0 <= bd 'jq-t ? (walk-jump st bd) st))
 ; ..how far the eye is sunk: down to the dip's depth at 'dip-t, and eased back
 (walk-dip st bd) (st 'dip @ () 0.0 d (: u ((st 'mt - d 1) / bd 'dip-t) (u > 8.0 ? 0.0 -(d 0 * u * exp (1.0 - u)))))
 ; ..a slow frame moved in steps no longer than sd, each the frame's ways
 (walk-substeps st sd d0 go) (: dt (peep st 'dt d0) m (max 1 (int (ceil (dt / sd - 1e-6))))
   f (peep st 'mf 0) s (peep st 'ms 0) u (peep st 'mu 0)
   (? (m = 1) (go st)
      (: _ (pin st 'dt (dt / m)) _ (each ^m (_ \ (pins st 'mf f 'ms s 'mu u, go st))) (pin st 'dt dt))))
 walk-binds {32 'stroll}
 walk-listed ['forward 'turn-left 'turn-right 'look-up 'look-down 'stroll 'help 'quit]
 (walk-rail st a facing move) (: turn (a @ 'turn-left -0.08 'turn-right 0.08 0.0)
   mv (a @ 'forward 0.35 0.0)
   h (st 'h) tilt (a @ 'look-up (h // 16) 'look-down -(h // 16) 0)
   (? (st 'done) st
      (turn != 0.0) (pin st 'th (clamp (st 'th + turn) -facing facing))
      (tilt != 0) (view-hz st (st 'hz + tilt) 4)
      (mv != 0.0) (move st mv)
      (a = 'stroll) (pin st 'walk (st 'walk ? 0 1))
      st))))
