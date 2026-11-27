; world -- a level in first person (`love play LEVEL.l`), read from its file and read again
; whenever the file changes, so a level can be edited beside the running game, and its editor
; (`love play edit LEVEL.l`). a level is a love file in scenery.l's words, its last form
; (level NAME PART ..); a texture is made from its recipe (swatch.l), and a surface no texture
; names is a grid. every lamp (mesh.l) is baked once into a channel and summed each frame by
; how bright it is just then; a sky, if the level has one, lights what it reaches.
; world-read, -new, -at, -step, -move and -frame are pure; world-watch reads the disk, and only
; world-walk and world-run touch the tty. a walk may leave for another level's entry, a herald
; met or a bed slept in, and world-run walks on there in the same window.
(module (world scene-key scene-sweep scene-bound scene-made scene-by world-run world-walk world-main world-new world-at world-size world-step world-tap world-binds world-pick world-span world-scene
         edit-new edit-events edit-paint edit-lay edit-main edit-outline world-ray world-cast
         world-move near-bs column-at world-mouse world-winds? world-walks? world-lean world-hop world-poised world-frame world-whole? world-pens world-opts world-read world-reading world-load
         world-watch world-free? world-ks world-loop world-console world-sound hum-bus deep-hid? cells-seen motes-at fps eye-h body-r grav-n)
(borrow '(rove quay cli))
(borrow 'spans)                         ; the level's text read with where each form sits
(borrow 'horn)                          ; pad, for the bottom row
(borrow 'posix)                         ; open, close and stat, for the level and its pictures
(borrow 'view)                          ; the screen, the pens, the hash, the loop
(borrow 'window)                        ; the editor's own window
(borrow '(slip console))                ; and its panes
(borrow 'vec)                           ; triples
(borrow 'mesh)                          ; the triangles, the lamps, the frame
(borrow 'gpu)                           ; the frame on the system's gpu, with LORE_GPU=1
(borrow 'lore)                          ; lamp-open and its kin, lace and frame-paint, in C
(borrow 'neon)                          ; the signs, and the poster's letters
(borrow 'stow)                          ; a scene to bytes and back, for the scenes kept
(borrow 'zstd)                          ; and those bytes packed, a tenth the size
(borrow '(hashes path))                 ; sha256 and the nest, for their keys
(borrow 'brush)                         ; the world, carved and filled
(borrow 'swatch)                        ; the textures, from their recipes
(borrow 'flicker)                       ; how the lights stammer, buzz and breathe
(borrow 'walk)                          ; the keys, and a step slid along a wall
(borrow 'mixer)                         ; the sounds, mixed into the horn
(borrow 'sky)                           ; the sun, its light, the sky's colour
(borrow 'bough)                         ; a tree grown, its wood and leaves drawn
(borrow 'toys)                          ; the plushes, made
(borrow 'decay)                         ; the loop a deck plays
(borrow 'gesture)                       ; the eye kneeling at a grave, weeping, rising
(borrow 'tumble)                        ; a ball's fall, bounce and roll
(:
 fps 30
 eye-h 1.6 body-r 0.25
 mattress-w 0.99 mattress-l 1.905 mattress-h 0.25    ; scenery's
 walk-v 3.4 turn-v 2.0 tilt-v 1.2         ; metres, and radians, a second
 ; ..what a state's 'tread may say instead, each a console's word: the seconds from rest to full
 ; speed, 0 at once, to a stop on the ground and in the air, and how far the feet reach
 tread0 {'accel 0.1 'stop 0.06 'air-stop 0.4 'feet 0.12}
 (tread st k) (peep (peep st 'tread {}) k (tread0 k))
 run-k 1.65                               ; how much faster a sprint
 ball-r 0.12 ball-e 0.72 ball-kick 2.6    ; a ball: its radius, its bounce, the least kick
 wisp-r 0.13                              ; a wisp's radius
 plush-e 0.2                                         ; a plush's bounce
 door-v 1.4 door-near 2.4 door-t 0.03 swing-wide 1.75  ; the doors: their pace, how near opens one, half their thickness, how wide one by hand swings
 swing-v 0.6                              ; an iron gate's pace, the way open a second
 kneel-h 1.12 kneel-gap 0.85 dlg-pause 1.0  ; the eye kneeling at a grave, how far before it, the pause before its choices come back
 grav-v 2.8 grav-n 60                    ; a grav shaft: how fast it carries, its motes
 car-t 0.08 car-wait 0.6 car-hold 1.5 car-acc 1.2  ; a car: its walls' thickness, the seconds before its door
                                                  ; opens and after it shuts, how fast it gathers speed
 chunk-m 8.0 cell 0.25 cell-top 2.0                   ; how fine the surfaces are cut near a lamp, for the
                                          ; light, and how coarse far from every one
 lamp-cell 0.125 lamp-bow 0.03           ; ..and finer still where a lamp's light across a cell
                                          ; bows from straight by more than lamp-bow of itself
 watch-every 10                           ; frames between looks at the files
 the-level "src/apps/lore/levels/earth.l"
 ; --- the level, read: (world-read s) runs a level file's text into a tablet {'name 'start
 ;     'rooms 'doors 'strips 'bulbs 'posters 'signs 'brushes 'textures}, or a string saying why not ---
 ; ..a brush with no inside: a box flat in some direction, a prism no height
 (empty? r) (r 'land != () ? 0
   (: sh (r 'shape) (sh 'box @ () (: p (sh 'prism) (p 1 - p 0 < 1e-6)) b (any (k \ b 1 k - b 0 k < 1e-6) ^3))))
 ; ..a scare raised by a word given what it does not take says what it takes; any other is
 ; love's own
 (world-read s) (world-reading s (_ \ _ \ ()))
 ; ..told tick, as view-loading calls it, before each form
 (world-reading s tk) (: r (trap (_ \ (sounds s @ 'torn ['torn]
                                       ds (run-forms (src-last ds) tk)))
                             () (\ a b ['scare a b]))
   (? (tablet? r) (r 'kind @ 'level (check r) "the file's last form should be (level NAME PART ..)")
      (two? r && <r = 'scare) (r 1 @ 'level (r 2) ";; \(r 1) \(string? (r 2) ? (r 2) (show (r 2)))")
      (two? r && <r = 'torn) "a form is not finished: a ( without its )"
      "the file's last form should be (level NAME PART ..)"))
 ; ..a file's forms run in turn, scenery's words first put back as scenery has them, so
 ; none an earlier file named again stands in for them
 (run-forms ds tk) (: _ (ev 'ev '(borrow 'scenery)) m (cite 'scenery) colon <'(: _) q <''x
   ns (foldl (\ t k (pin t k 1)) {} (names ()))
   _ (each (keys m) (k \ peep ns k 0 && ev 'ev k != m k ? (ev 'ev [colon k ['cite [q 'scenery] [q k]]])))
   (foldl (\ a d (tk "reading" (), ev 'ev d)) () ds))
 ; ..the level's last form, each of its parts told its path down the source: the part's
 ; place in (level ..), and in a repeat's or mirror's list of parts the place there too
 (src-form p f) (: n (#f - 1) l (two? f ? (f n) ())
   (? (two? f && elem <f ['mirror-x 'mirror-z 'repeat] && two? l && <l = 'list)
      ['sourced ('list . p) (take n f + [('list . map (j \ src-form (p + [n j]) (l j)) (drop 1 ^#l))])]
      (two? f) ['sourced ('list . p) f]
      f))
 (src-last ds) (: r (rev ds) d (two? r ? <r ())
   (two? d && <d = 'level ? (rev ((take 2 d + map (k \ src-form [k] (d k)) (drop 2 ^#d)) . >r)) ds))
 ; ..a source path's text: [from to] in s, or () where s has no such form, as spans reads
 ; it; a [..]'s parts follow the head its bracket reads as. the last text's index is kept,
 ; each node by where it starts, the outermost of those that start there
 sx-memo {}
 (sx-lay ix n) (: sp (n 1) o (peep ix (sp 0) ())
   _ (? (atom? o || o 1 1 < sp 1) (pin ix (sp 0) n) 0)
   (two? (n 0) ? (map (sx-lay ix) (n 0)) 0))
 (sx-ix s) (? (peep sx-memo 't () = s) (sx-memo 'ix)
   (: tops (trap spans s (a \ b \ ())) ix {} _ (map (sx-lay ix) tops)
      _ (pin sx-memo 't s) _ (pin sx-memo 'tops tops) _ (pin sx-memo 'ix ix)
      ix))
 (sx-tops s) (: _ (sx-ix s) (map (n \ n 1) (sx-memo 'tops)))
 (sx-kids s i) (: n (peep (sx-ix s) i ()) f (two? n ? (n 0) ())
   ks (? !(two? f) () (elem (s i) [91 123]) (f 0 0 = 'tablet ? () >f) f)
   (map (k \ k 1) ks))
 (world-span s p) (: tops (sx-tops s) lv (two? tops ? <(rev tops) ())
   (kid f k) (: ks (sx-kids s (f 0)) j (s (f 0) @ 91 (k - 1) k) (0 <= j && j < #ks ? (ks j) ()))
   (go f l) (? (atom? l) f (atom? f) () (go (kid f <l) >l))
   (two? lv ? (go lv p) ()))
 (check lv) (: bs (lv 'brushes) hollow (filter (empty? * bs) ^#bs)
   (? (two? hollow) "a brush with no inside: \(bs <hollow 'shape)"
      (atom? (lv 'rooms)) "a level needs a room"
      (doors-of lv @ ds (string? ds ? ds (cars-of (pin lv 'doors ds))))))
 ; ..a door's place among the rooms: the two walls it passes, on axis ax -- 'z when it
 ; spans x in a wall across z -- its middle c along them, a and b the walls' places
 (hits r x z) [(? (r 0 <= x <= r 2) (filter (w \ mag (w - z) < 0.5) [(r 1) (r 3)]) ())
               (? (r 1 <= z <= r 3) (filter (w \ mag (w - x) < 0.5) [(r 0) (r 2)]) ())]
 (doors-of lv) (: (place d) (: x (d 0) z (d 1) hs (map (r \ hits r x z) (lv 'rooms))
                                 zs (catmap cap hs) xs (catmap caup hs)
                                 hd (#d > 5 ? (d 5) 0) gl (#d > 6 ? (d 6) ()) ln (#d > 7 ? (d 7) ())
                                 (? (#zs = 2) {'ax 'z 'c x 'a (min (zs 0) (zs 1)) 'b (max (zs 0) (zs 1)) 'w (d 2) 'h (d 3) 'y (d 4) 'hand hd 'glass gl 'lens ln}
                                    (#xs = 2) {'ax 'x 'c z 'a (min (xs 0) (xs 1)) 'b (max (xs 0) (xs 1)) 'w (d 2) 'h (d 3) 'y (d 4) 'hand hd 'glass gl 'lens ln}
                                    "a door must sit in the wall between two rooms: \(show ('door . d))"))
   ps (map (q \ string? q ? q (pin q 'out (outward lv q))) (map place (lv 'doors)))
   (any string? ps ? <(filter string? ps) ps))
 ; ..the way a door swings open: away from a dark room behind it, -1.0 toward its a side and
 ; 1.0 toward b; 0.0 where neither side is dark, so away from whoever opens it
 (outward lv q) (: ks (lv 'darks)
   (dark? ac) (: p (P (q 'ax) (q 'c) (q 'y + 1.0) ac) (any (k \ all (j \ k 0 j - 0.01 <= p j && p j <= k 1 j + 0.01) ^3) ks))
   (dark? (q 'b + 0.15) ? -1.0 (dark? (q 'a - 0.15) ? 1.0 0.0)))
 ; ..a car's shape on axis ax, as a door's: its inside a0 to a1 along and c0 to c1 across, y0
 ; to y1 up; its door's wall at 'side, 'out away from the inside, the door 'dc along, its
 ; leaves parting both ways
 (car-of c) (: lo (c 'lo) hi (c 'hi) ax ((hi 0 - lo 0) >= (hi 2 - lo 2) ? 'z 'x) d (c 'door)
   (al p) (ax @ 'z (p 0) (p 2)) (ac p) (ax @ 'z (p 2) (p 0))
   dal (ax @ 'z (d 0) (d 1)) dac (ax @ 'z (d 1) (d 0)) c0 (ac lo) c1 (ac hi) a0 (al lo) a1 (al hi)
   far1 (mag (dac - c1) < mag (dac - c0)) d0 (dal - 0.5 * d 2) d1 (dal + 0.5 * d 2)
   {'ax ax 'a0 a0 'a1 a1 'c0 c0 'c1 c1 'y0 (lo 1) 'y1 (hi 1) 'side (far1 ? c1 c0) 'out (far1 ? 1.0 -1.0)
    'dc dal 'dw (d 2) 'dh (d 3) 'leave (c 'leave)
    'props (c 'props) 'pboxes (map span-of (c 'props)) 'glass (peep c 'glass ())
    'ok (mag (dac - (far1 ? c1 c0)) < 0.5 && a0 <= d0 && d1 <= a1 && min (a1 - d1) (d0 - a0) >= 0.5 * d 2 - 0.05
         && d 3 <= hi 1 - lo 1)})
 ; ..a brush's box, by its shape before its cuts
 (span-of b) (: sh (b 'shape)
   (sh 'box @ () (: p (sh 'prism) xs (map cap (p 2)) zs (map (q \ q 1) (p 2))
                   [[(foldl min <xs >xs) (p 0) (foldl min <zs >zs)] [(foldl max <xs >xs) (p 1) (foldl max <zs >zs)]])
                bx bx))
 ; ..a car carries the brushes wholly inside its box, which go where it goes; the level's
 ; own keeps the rest
 (cars-of lv) (: c0 (lv 'cars) bs (lv 'brushes)
   (in? b c) (: q (span-of b) (all (k \ c 'lo k - 0.01 <= q 0 k && q 1 k <= c 'hi k + 0.01) ^3))
   ow (map (b \ foldl (\ a i (a = () && in? b (c0 i) ? i a)) () ^#c0) bs)
   _ (pin lv 'brushes (map bs (filter (j \ ow j = ()) ^#bs)))
   cs (map (i \ car-of (pin (c0 i) 'props (map bs (filter (j \ ow j = i) ^#bs)))) ^#c0) bad (filter (i \ !(cs i 'ok)) ^#cs)
   (two? bad ? "a car's door must sit in one of its long walls, under its roof, with wall either side for its leaves to slide into" (pin lv 'cars cs)))
 ; ..from a file: the level, or why not
 (slurp-file p) (: q (open p "r") (hot? q ? (slurp q @ s (close q, s)) ()))
 (world-load p) (slurp-file p @ () ("cannot read " + p) s (world-read s))
 (world-loading p tk) (slurp-file p @ () ("cannot read " + p) s (world-reading s tk))
 ; --- places: in a door's frame, along its wall, up, and across it ---
 (P ax al y ac) (ax @ 'z [al y ac] [ac y al])
 (along ax) (ax @ 'z [1.0 0.0 0.0] [0.0 0.0 1.0])
 (across ax) (ax @ 'z [0.0 0.0 1.0] [1.0 0.0 0.0])
 ; ..the room x z is in, or nearest: of rooms one inside another, the innermost
 (room-at lv x z) (: rs (lv 'rooms)
   (gap r) (sq (max 0.0 (max (r 0 - x) (x - r 2))) + sq (max 0.0 (max (r 1 - z) (z - r 3))))
   (area r) ((r 2 - r 0) * (r 3 - r 1))
   (foldl (\ b r (gap r < gap b || (gap r = gap b && area r < area b) ? r b)) <rs >rs))
 ; ..a room's box in plan, a little past its walls: what its lamps reach
 (inside r) [(r 0 - 0.11) (r 1 - 0.11) (r 2 + 0.11) (r 3 + 0.11)]
 ; ..and the room round x y z of those holding height y, where one does, and its box floor to
 ; ceiling as well
 (room-in lv x y z) (: rs (filter (r \ r 5 - 0.3 <= y && y <= r 4 + 0.3) (lv 'rooms))
   (atom? rs ? (room-at lv x z) (room-at (pin {} 'rooms rs) x z)))
 (inside-y r) (inside r + [(r 5 - 0.11) (r 4 + 0.11)])
 ; ..the wall of x z's room nearest it: [ax at lo hi n], n into the room
 (wall-near lv x z) (: r (room-at lv x z)
   ws [['x (r 0) (r 1) (r 3) [1.0 0.0 0.0]] ['x (r 2) (r 1) (r 3) [-1.0 0.0 0.0]]
       ['z (r 1) (r 0) (r 2) [0.0 0.0 1.0]] ['z (r 3) (r 0) (r 2) [0.0 0.0 -1.0]]]
   (d w) (mag ((w 0 @ 'x x z) - w 1))
   (foldl (\ b w (d w < d b ? w b)) <ws >ws))
 ; ..a thing hung on that wall at x z: its foot there, the way into the room, and its
 ; right as one faces the wall
 (hang lv x z) (: w (wall-near lv x z) n (w 4) r [-(n 2) 0.0 (n 0)]
   [(w 0 @ 'x [(w 1) 0.0 z] [x 0.0 (w 1)]) n r])
 ; --- the shapes ---
 white [1.0 1.0 1.0]
 (mag3 a) (sqrt (dot a a))
 (sheets o U V n uv tex col) (mesh-sheet o U V (max 1 (int (mag3 U / cell + 0.5))) (max 1 (int (mag3 V / cell + 0.5))) n uv tex col)
 (slab lo hi uv tex col) (: x0 (lo 0) y0 (lo 1) z0 (lo 2) x1 (hi 0) y1 (hi 1) z1 (hi 2)
   dx [(x1 - x0) 0.0 0.0] dy [0.0 (y1 - y0) 0.0] dz [0.0 0.0 (z1 - z0)]
   (mesh-join [(sheets lo dy dz [-1.0 0.0 0.0] uv tex col) (sheets [x1 y0 z0] dy dz [1.0 0.0 0.0] uv tex col)
               (sheets lo dx dz [0.0 -1.0 0.0] uv tex col) (sheets [x0 y1 z0] dx dz [0.0 1.0 0.0] uv tex col)
               (sheets lo dx dy [0.0 0.0 -1.0] uv tex col) (sheets [x0 y0 z1] dx dy [0.0 0.0 1.0] uv tex col)]))
 ; --- the world: the level's brushes in its order, and last each doorway carved through
 ;     its wall; the surfaces where air meets solid, textured by the way they face ---
 (brush-of r) (r 'land @
   () (: sh (r 'shape)
         b0 (sh 'box @ () (: p (sh 'prism) (brush-prism (r 'air) (p 0) (p 1) (p 2))) bx (brush-box (r 'air) (bx 0) (bx 1)))
         (pins (brush-cuts b0 (r 'cuts)) 'skin (r 'skin) 'whole (peep r 'whole 0) 'open (peep r 'open 0) 'sheer (peep r 'sheer 0)
               'opening (peep r 'opening 0)))
   rs (pins (brush-land rs) 'skin (r 'skin) 'sig (foldl (\ a q (a + q 0 + 3.1 * q 1 + 7.3 * q 2)) 0.0 (cats rs))))
 (doorway d) (: ax (d 'ax) p (P ax (d 'c - 0.5 * d 'w) (d 'y) (d 'a - 0.02)) q (P ax (d 'c + 0.5 * d 'w) (d 'y + d 'h) (d 'b + 0.02))
   (brush-box 1 [(min (p 0) (q 0)) (d 'y) (min (p 2) (q 2))] [(max (p 0) (q 0)) (d 'y + d 'h) (max (p 2) (q 2))]))
 ; ..a window's opening or a doorway with no skin of its own takes the skin of what it cuts:
 ; of the last brush before it its box overlaps more than a hair, a solid before an air
 (brushes-of lv) (: (over a b) (all (k \ a 'lo k + 1e-4 < b 'hi k && b 'lo k + 1e-4 < a 'hi k) ^3)
   (skinned bs b) (? (peep b 'opening 0 = 0 || two? (b 'skin)) b     ; bs the last first
                     (: os (filter (q \ two? (q 'skin) && q 'land = () && over q b) bs) s (filter (q \ q 'air = 0) os)
                        (two? os ? (pins b 'skin (<(two? s ? s os) 'skin)) b)))
   sw (foldl (\ a b (skinned a b . a)) () (map brush-of (lv 'brushes)))
   (rev sw + map (d \ skinned sw (pins (doorway d) 'opening 1)) (lv 'doors)))
 ; ..the texture on a face of brush b facing n, by its skin, and its texels as [tex U V]: tt the
 ; textures, each [name w h metres lay]; a floor's and ceiling's laid from x 0 z 0, a wall's
 ; along it and its foot on the brush's; then turned and shifted as the skin's entry, else
 ; the texture's own, lays it, [degrees [du dv]]
 (tix tt nm) (: (go l i a) (atom? l ? a (go >l (i + 1) (<l 0 = nm ? i a))) (go tt 0 0))
 (look tt) (\ n b (: c (? (0.7 < n 1) 'floor (n 1 < -0.7) 'ceiling 'wall)
                     e (foldl (\ a e (e 0 = c ? e a)) () (b 'skin))
                     i (tix tt (two? e ? (e 1) c)) t (tt i) k (t 1 / t 3) ly (two? e ? (e 2) (t 4))
                     uv (? (c = 'wall) (: d (unit [-(n 2) 0.0 (n 0)]) [[(k * d 0) 0.0 (k * d 2) 0.0] [0.0 -k 0.0 (t 2 + k * b 'lo 1)]])
                           [[k 0.0 0.0 0.0] [0.0 0.0 k 0.0]])
                     (? (!(two? ly)) [i (uv 0) (uv 1)]
                        (: a (ly 0 * pi / 180.0) co (cos a) si (sin a) U (uv 0) V (uv 1)
                           (mix p q s) (map (j \ p * U j + q * V j + (j @ 3 s 0.0)) ^4)
                           [i (mix co si (k * ly 1 0)) (mix -si co (k * ly 1 1))]))))
 ; ..the door itself, shut: a slab of steel in the middle of the wall, the texture once
 ; across each face
 ; ..a door's frame's corners turned an about its hinge, at its end toward lower x or z
 (swung b pk d an) (: A (d 'ax @ 'z 0 2) ix (iota (pk 'n) * 8) l0 (d 'c - 0.5 * d 'w) m (0.5 * (d 'a + d 'b))
   ca (cos an) sa (sin an) u (pk 'cols A - l0) v (pk 'cols (2 - A) - m)
   [(pin (pin (b 0) (ix + A) (l0 + u * ca - v * sa)) (ix + 2 - A) (m + u * sa + v * ca)) (b 1)])
 ; ..and a packed door swung so, its facings with it
 (swung-pk pk d an) (: A (d 'ax @ 'z 0 2) c (pk 'cols) l0 (d 'c - 0.5 * d 'w) m (0.5 * (d 'a + d 'b))
   ca (cos an) sa (sin an) u (c A - l0) v (c (2 - A) - m) nu (c (5 + A)) nv (c (7 - A))
   (col k) (? (k = A) (l0 + u * ca - v * sa) (k = 2 - A) (m + u * sa + v * ca) (k = 5 + A) (nu * ca - nv * sa) (k = 7 - A) (nu * sa + nv * ca) (c k))
   {'n (pk 'n) 'tris (pk 'tris) 'cols (map col ^#c)})
 ; ..one opened by hand a plain leaf, a knob either side of it away from its hinge; a glazed one
 ; a pane in a frame
 (door-mesh d tt) (: ax (d 'ax) m (0.5 * (d 'a + d 'b)) l0 (d 'c - 0.5 * d 'w) w (d 'w) h (d 'h)
   y0 (d 'y) p (P ax l0 y0 (m - door-t)) q (P ax (l0 + w) (y0 + h) (m + door-t)) i (tix tt 'door) t (tt i)
   leaf (slab p q (s \ [(t 1 / w * ((s $ ax @ 'z 0 2) - l0)) (t 2 / h * (y0 + h - s 1))]) i white)
   (knob s) (nub (P ax (l0 + w - 0.07) (y0 + 0.95) (m + s * (door-t + 0.03))) 0.025 [0.78 0.62 0.3])
   (? (d 'glass != ()) (glazed-mesh d tt) (d 'hand = 1) (mesh-join [leaf (knob 1.0) (knob -1.0)]) leaf))
 ; ..its frame door-fr wide in the door's texture, a sheet of glass each way across the middle,
 ; the one facing its lens's point a lens
 door-fr 0.05
 ; ..a glazed sliding door's track: a black band across the middle of each of its opening's four inner
 ; faces, as deep as the leaf's frame, which shut hides it; it stays as the door slides
 casing-in 0.006 casing-slip 0.002
 (casing-mesh d tt) (: ax (d 'ax) m (0.5 * (d 'a + d 'b)) t (door-t - casing-slip) l0 (d 'c - 0.5 * d 'w) l1 (l0 + d 'w) y0 (d 'y) y1 (y0 + d 'h)
   e casing-in i (tix tt 'door)
   (bar a0 a1 b0 b1) (: p (P ax a0 b0 (m - t)) q (P ax a1 b1 (m + t))
                        (slab (map (k \ min (p k) (q k)) ^3) (map (k \ max (p k) (q k)) ^3) (_ \ [0.0 0.0]) i [0.05 0.05 0.055]))
   (mesh-join [(bar l0 (l0 + e) y0 y1) (bar (l1 - e) l1 y0 y1) (bar l0 l1 (y1 - e) y1) (bar l0 l1 y0 (y0 + e))]))
 (cased? d) (d 'glass != () && d 'hand != 1)
 (glazed-mesh d tt) (: ax (d 'ax) m (0.5 * (d 'a + d 'b)) l0 (d 'c - 0.5 * d 'w) w (d 'w) h (d 'h) y0 (d 'y) e door-fr
   i (tix tt 'door) (bar a0 a1 b0 b1) (: p (P ax a0 b0 (m - door-t)) q (P ax a1 b1 (m + door-t))
                        (slab (map (k \ min (p k) (q k)) ^3) (map (k \ max (p k) (q k)) ^3) (_ \ [0.0 0.0]) i white))
   gi (tix tt (d 'glass)) t (tt gi) g0 (-3 - gi) o (P ax (l0 + e) (y0 + e) m) W (w - 2.0 * e) H (h - 2.0 * e)
   U (P ax W 0.0 0.0) V [0.0 H 0.0] n (P ax 0.0 0.0 1.0) al (ax @ 'z 0 2)
   (uv s) [(t 1 / W * (s al - (l0 + e))) (t 2 / H * (y0 + h - e - s 1))] g [0.14 0.15 0.15]
   L (peep d 'lens ()) (face s) (two? L && s * (L (2 - al) - m) > 0.0 ? (g0 - 16777216) g0)
   (mesh-join [(bar l0 (l0 + w) y0 (y0 + e)) (bar l0 (l0 + w) (y0 + h - e) (y0 + h))
               (bar l0 (l0 + e) y0 (y0 + h)) (bar (l0 + w - e) (l0 + w) y0 (y0 + h))
               (sheets o V U n uv (face 1.0) g) (sheets o V U (c* -1.0 n) uv (face -1.0) g)]))
 ; ..a car: a floor, a waist a little wider and longer a hand over it, a roof smaller than
 ; the floor, faces between them, so it is a hexagon along and across; glass above the
 ; waist on every side, the door set back in its long side as deep as the glass at its head
 (car-box c al0 y0 ac0 al1 y1 ac1 uv i) (: p (P (c 'ax) al0 y0 ac0) q (P (c 'ax) al1 y1 ac1)
   (slab [(min (p 0) (q 0)) (min (p 1) (q 1)) (min (p 2) (q 2))] [(max (p 0) (q 0)) (max (p 1) (q 1)) (max (p 2) (q 2))] uv i white))
 ; ..its faces, each four corners and the way out of it: 'solid below the waist, the ends'
 ; and the roof, 'glass above it; and the door's plane across, 'cd
 (car-hull c) (: A (c 'ax) a0 (c 'a0) a1 (c 'a1) c0 (c 'c0) c1 (c 'c1) y0 (c 'y0) H (c 'y1) o (c 'out)
   ma (0.5 * (a0 + a1)) mc (0.5 * (c0 + c1)) fa (0.5 * (a1 - a0)) fc (0.5 * (c1 - c0)) yw (y0 + 0.6)
   wa (fa + 0.3) wc (fc + 0.12) ra (fa - 0.6) rc (fc - 0.45)
   (cs y) (wc - (y - yw) * (wc - rc) / (H - yw)) dh (y0 + c 'dh) cd (mc + o * cs dh)
   d0 (c 'dc - 0.5 * c 'dw) d1 (c 'dc + 0.5 * c 'dw)
   (pt a ac y) (P A a y ac)
   ; ..a rect's corners round from low a low c, ha and hc its halves
   (rect ha hc y) [(pt (ma - ha) (mc - hc) y) (pt (ma + ha) (mc - hc) y) (pt (ma + ha) (mc + hc) y) (pt (ma - ha) (mc + hc) y)]
   F (rect fa fc y0) W (rect wa wc yw) R (rect ra rc H)
   ns [(P A 0.0 0.0 -1.0) (P A 1.0 0.0 0.0) (P A 0.0 0.0 1.0) (P A -1.0 0.0 0.0)] ds (o > 0.0 ? 2 0)
   (band L U j) [(L j) (L ((j + 1) % 4)) (U ((j + 1) % 4)) (U j) (ns j)]
   ; ..the door's side: below the waist and above it either side of the doorway, over it
   ; the glass from its head, and its jambs; either side the pocket its leaf slides into,
   ; walled outside, and in a hand inside the leaf's plane
   sd (o * fc) sw (o * wc) sr (o * rc) sh (o * cs dh) up (P A 0.0 1.0 0.0) N (ns ds)
   (lo a ac) (pt a (mc + ac) y0) (hi a ac) (pt a (mc + ac) yw)
   lows [[(lo (ma - fa) sd) (lo d0 sd) (hi d0 sw) (hi (ma - wa) sw) N] [(lo d1 sd) (lo (ma + fa) sd) (hi (ma + wa) sw) (hi d1 sw) N]]
   (top a) (pt a (mc + sr) H) (sh2 a) (pt a (mc + sh) dh)
   hw (0.5 * c 'dw) e0 (d0 - hw) e1 (d1 + hw)
   highs [[(hi (ma - wa) sw) (hi e0 sw) (top e0) (top (ma - ra)) N] [(sh2 d0) (sh2 d1) (top d1) (top d0) N]
          [(hi e1 sw) (hi (ma + wa) sw) (top (ma + ra)) (top e1) N]]
   pockets [[(hi e0 sw) (hi d0 sw) (top d0) (top e0) N] [(hi d1 sw) (hi e1 sw) (top e1) (top d1) N]]
   (jamb a n) [(pt a cd y0) (pt a (mc + sd) y0) (pt a (mc + sw) yw) (pt a cd dh) (P A n 0.0 0.0)]
   ci (mc + o * (cs dh - 0.06)) I (ns ((ds + 2) % 4)) (inner a b) [(pt a ci y0) (pt b ci y0) (pt b ci dh) (pt a ci dh) I]
   (reveal a) [(pt a ci y0) (pt a cd y0) (pt a cd dh) (pt a ci dh) (P A 1.0 0.0 0.0)]
   (ledge a b) [(pt a ci dh) (pt b ci dh) (pt b cd dh) (pt a cd dh) up]
   {'solid ((map (j \ band F W j) (filter (j \ j != ds) ^4)) + lows + [(jamb d0 1.0) (jamb d1 -1.0) (jamb e0 1.0) (jamb e1 -1.0)]
                + pockets + [(inner e0 d0) (inner d1 e1) (ledge e0 d0) (ledge d1 e1)] + map reveal [e0 d0 d1 e1]
                + [[(R 0) (R 1) (R 2) (R 3) up] [(F 0) (F 1) (F 2) (F 3) up]])
    'glass ((map (j \ band W R j) (filter (j \ j != ds) ^4)) + highs)
    'frame (catmap (j \ [[(W j) (W ((j + 1) % 4))] [(R j) (R ((j + 1) % 4))] [(W j) (R j)]]) ^4)
    'cd cd 'ma ma 'mc mc 'ra ra 'fa fa 'fc fc})
 ; ..a face of four corners f, front toward n, in cells; both ways when two
 (car-face f n uv tex col two) (: p (f 0) q (f 1) r (f 2) s (f 3)
   (lerp a b u) (c+ (c* (1.0 - u) a) (c* u b))
   (grid a b d e) (: nu (max 1 (int (mag3 (c- b a) / cell + 0.5))) nv (max 1 (int (mag3 (c- d a) / cell + 0.5)))
     (mesh-grid nu nv (\ i j (: w (lerp (lerp a b (1.0 * i / nu)) (lerp d e (1.0 * i / nu)) (1.0 * j / nv)) (w + uv w))) tex col))
   m1 (grid p q s r) m2 (grid p s q r) v (m1 0 0) fr (v 5 * n 0 + v 6 * n 1 + v 7 * n 2 >= 0.0)
   (two ? (mesh-join [m1 m2]) (fr ? m1 m2)))
 (car-mesh c tt) (: h (car-hull c) i (tix tt 'train) t (tt i) k (t 1 / t 3)
   (uv q) [(k * (q 0 + q 2)) (k * q 1)]
   (face f) (car-face f (f 4) uv i white 1)
   (rod e) (mesh-rod (e 0) (e 1) 0.035 white 6 i 1.0)
   fa (h 'fa) fc (h 'fc) y0 (c 'y0)
   (mesh-join (map face (h 'solid) + map rod (h 'frame)
               + [(car-box c (h 'ma - fa + 0.6) (y0 - 0.5) (h 'mc - fc + 0.5) (h 'ma + fa - 0.6) y0 (h 'mc + fc - 0.5) uv i)])))
 ; ..its glass, facing out only, so a look through the car meets one pane; drawn after what
 ; is seen through it; the train's own texture, and solid, where the car has no glass
 (car-glaze c tt fs) (: gl (c 'glass) gi (tix tt (gl = () ? 'train gl)) t (tt gi) k (t 1 / t 3)
   tex (gl = () ? gi (-3 - gi)) col (gl = () ? white [0.14 0.15 0.15]) (uv q) [(k * (q 0 + q 2)) (k * q 1)]
   (mesh-join (map (f \ car-face f (f 4) uv tex col 0) fs)))
 (car-pane c tt) (car-glaze c tt (car-hull c 'glass))
 ; ..a lift: its platform under the middle of its top, a post at each corner, rails along
 ; its sides toward z, and up its middle the post the tether runs through, a switch on each
 ; face of it toward x
 lift-h 1.05 lift-r 0.025 pole-h 1.1
 (lift-bar c tt col m e) (: i (tix tt (c 'tex)) (mesh-box m e 0.0 i col (tt i 1 / tt i 3)))
 (lift-mesh c tt) (: p (c 'at) x (p 0) y (p 1) z (p 2) h (0.5 * c 'w) r lift-r H lift-h w [1.0 1.0 1.0] (bar m e) (lift-bar c tt w m e)
   posts (map (q \ bar [(x + q 0 * (h - r)) (y + 0.5 * H) (z + q 1 * (h - r))] [r (0.5 * H) r]) [[-1 -1] [1 -1] [1 1] [-1 1]])
   rails (catmap (u \ [(bar [x (y + u) (z - h + r)] [h r r]) (bar [x (y + u) (z + h - r)] [h r r])]) [0.55 (H - r)])
   pole [(lift-bar c tt [0.4 0.4 0.42] [x (y + 0.5 * pole-h) z] [0.09 (0.5 * pole-h) 0.09])]
   switches (catmap (u \ [(lift-bar c tt [0.2 0.2 0.22] [(x + u * 0.095) (y + 1.02) z] [0.006 0.06 0.06])
                             (lift-bar c tt [1.0 0.16 0.1] [(x + u * 0.11) (y + 1.02) z] [0.012 0.03 0.03])]) [-1.0 1.0])
   (mesh-join ([(bar [x (y - 0.04) z] [h 0.04 h])] + posts + rails + pole + switches)))
 ; ..its gates across the sides toward x and away, each two leaves hung from the corner posts
 ; and meeting in the middle, shut; each [sx sz] its side and its post's, and where it hangs
 lift-leaves [[1 -1] [1 1] [-1 -1] [-1 1]]
 (leaf-hinge c q) (: p (c 'at) h (0.5 * c 'w) [(p 0 + q 0 * (h - lift-r)) (p 2 + q 1 * (h - 3.0 * lift-r))])
 (lift-leaf c tt q) (: p (c 'at) y (p 1) z (p 2) r lift-r H lift-h g (leaf-hinge c q) x (g 0) a (g 1) b (z + q 1 * 0.015)
   m (0.5 * (a + b)) l (0.5 * mag (a - b)) (bar m e) (lift-bar c tt [1.0 0.78 0.2] m e)
   (mesh-join (map (u \ bar [x (y + u) m] [r r l]) [0.3 0.55 (H - r)] + map (v \ bar [x (y + 0.5 * H) v] [r (0.5 * H) r]) [a b])))
 ; ..a leaf's lit mesh b swung out about its hinge, w of the way open, and raised o
 (leaf-swung b pk c q w o) (: g (leaf-hinge c q) a (-0.5 * pi * q 0 * q 1 * w) cl (pk 'cols) X (cl 0 - g 0) Z (cl 2 - g 1) ca (cos a) sa (sin a) I (iota (pk 'n) * 8)
   [(pin (pin (pin (b 0) I (g 0 + ca * X + sa * Z)) (I + 1) (cl 1 + o)) (I + 2) (g 1 + ca * Z - sa * X)) (b 1)])
 ; ..an iron gate's leaf, shut: a stile at its hinge and its latch, two rails, pickets between
 ; them spiked; laid along x from its hinge's foot and swung round to its latch
 (gate-mesh g tt) (: a (g 'a) b (g 'b) dx (b 0 - a 0) dz (b 2 - a 2) L (sqrt (2 dx + 2 dz)) H (g 'h)
   i (tix tt (g 'tex)) k (tt i 1 / tt i 3) (bar x y e yw) (mesh-box [x y 0.0] e yw i [1.0 1.0 1.0] k)
   n (max 1 (int (L / 0.14 + 0.5))) xs (map (j \ L * (j + 1) / n) ^(n - 1))
   bars ([(bar 0.02 (0.5 * H) [0.02 (0.5 * H) 0.02] 0.0) (bar (L - 0.02) (0.5 * H) [0.02 (0.5 * H) 0.02] 0.0)]
         + map (y \ bar (0.5 * L) y [(0.5 * L) 0.014 0.014] 0.0) [0.14 (H - 0.1)]
         + catmap (x \ [(bar x (0.5 * (H + 0.06)) [0.011 (0.5 * (H - 0.06)) 0.011] 0.0) (bar x (H + 0.03) [0.016 0.03 0.016] (0.25 * pi))]) xs)
   (mesh-move (mesh-join bars) a (atan2 dx dz - 0.5 * pi)))
 ; ..an iron fence's run from its i-th foot to the next: a post at its start, and at its end
 ; the last, two rails, the pickets on them, each spiked; laid along x, sheared up the slope
 ; between its feet and swung round onto them
 (fence-mesh f i tt) (: a (f 'pts i) b (f 'pts (i + 1)) dx (b 0 - a 0) dz (b 2 - a 2) L (sqrt (2 dx + 2 dz)) H (f 'h)
   ti (tix tt (f 'tex)) k (tt ti 1 / tt ti 3) (bar x y e yw) (mesh-box [x y 0.0] e yw ti [1.0 1.0 1.0] k)
   (spear x y s) (: (c p q) [(x + p * s) y (q * s)] t [x (y + 3.0 * s) 0.0] uv [[0.0 0.0] [(k * s) 0.0] [(k * s) (k * s)] [0.0 (k * s)]]
     (mesh-join (map (q \ mesh-quad [(c (q 0) (q 1)) (c (q 2) (q 3)) t t] uv ti [1.0 1.0 1.0]) [[-1 -1 1 -1] [1 -1 1 1] [1 1 -1 1] [-1 1 -1 -1]])))
   (post x) [(bar x (0.5 * H - 0.075) [0.03 (0.5 * H + 0.125) 0.03] 0.0) (spear x (H + 0.05) 0.035)]
   n (max 1 (int (L / 0.14 + 0.5)))
   m (mesh-join (peep f 'wood 0 = 1 ? (picket L H (i + 2 = #(f 'pts)) bar)
                 (post 0.0 + (i + 2 = #(f 'pts) ? (post L) ()) + map (y \ bar (0.5 * L) y [(0.5 * L) 0.014 0.014] 0.0) [0.14 (H - 0.1)]
                  + catmap (j \ (: x (L * (j + 1) / n) [(bar x (0.5 * H - 0.075) [0.011 (0.5 * H + 0.075) 0.011] 0.0) (spear x H 0.018)])) ^(n - 1))))
   sl ((b 1 - a 1) / L)
   (mesh-move (mesh (map (v \ [(v 0) (v 1 + sl * v 0)] + drop 2 v) (m 0)) (m 1)) a (atan2 dx dz - 0.5 * pi)))
 ; ..a wooden one's: square posts, two rails, boards on them a finger apart
 (picket L H last bar) (: n (max 1 (int (L / 0.15 + 0.5)))
   (post x) (bar x (0.5 * H + 0.03) [0.045 (0.5 * H + 0.03) 0.045] 0.0)
   ([(post 0.0)] + (last ? [(post L)] ()) + map (y \ bar (0.5 * L) y [(0.5 * L) 0.035 0.008] 0.0) [0.3 (H - 0.25)]
    + map (j \ bar (L * (j + 0.5) / n) (0.5 * H) [(0.5 * L / n - 0.008) (0.5 * H) 0.01] 0.0) ^n))
 ; ..a vined tree's vines: strands from a little under the ground out from its foot, in to
 ; the bark and round it up to the fork, leaves along them out of the ground and flowers
 ; opening after; each piece at the seconds it has grown by, [mesh secs] the secs each
 ; triangle's, soonest first
 vine-n 5 vine-v 0.7 vine-r 0.028 vine-out 0.7 vine-st 0.06
 vine-stem [0.24 0.3 0.12] vine-leaf [0.2 0.45 0.13] vine-eye [1.0 0.82 0.3]
 vine-petals [[0.95 0.93 0.88] [0.95 0.58 0.72] [0.68 0.5 0.9] [1.0 0.86 0.42]]
 (vine-mesh t) (: tk (t 'trunk) f (t 'at) top (foldl (\ a s (max a (s 1 1))) 0.0 tk) y0 (f 1 + 1.0) sd (t 'seed)
   (h01 k) (: q (sin (k * 12.9898 + sd * 78.233 + 0.7) * 43758.5453) (q - floor q))
   (cen y) (filter (s \ s 0 1 <= y && y <= s 1 1) tk @ () () (q . _)
     (: a (q 0) b (q 1) k ((y - a 1) / max 1e-9 (b 1 - a 1)) [(a 0 + k * (b 0 - a 0)) (a 2 + k * (b 2 - a 2)) (q 2)]))
   (level v) (: n (max 1e-9 (sqrt (2 (v 0) + 2 (v 2)))) [(v 0 / n) 0.0 (v 2 / n)])
   (out p) (cen (p 1) @ () (level (c- p f)) c (level [(p 0 - c 0) 0.0 (p 2 - c 1)]))
   ; ..a fan about its first point ps 0, each point its colour, both sides
   (fan ps cs) (: n (unit (cross (c- (ps 2) (ps 0)) (c- (ps 1) (ps 0)))) k #ps
     (mesh (map (i \ ps i + [0.0 0.0] + n + cs i) ^k) (catmap (i \ [[0 (i + 1) (i + 2) -1] [0 (i + 2) (i + 1) -1]]) ^(k - 2))))
   ; ..a leaf out from p along o: rounded, widest a third along, lifted as it goes, darker at
   ; its stalk and lighter at its tip
   (leaf p o k) (: a (k % 2 @ 0 0.6 -0.6) L (0.13 + 0.06 * h01 (k + 300)) u [(o 0 * cos a + o 2 * sin a) 0.0 (o 2 * cos a - o 0 * sin a)]
     w [(u 2) 0.0 -(u 0)] b (c+ p (c* vine-r u)) c (c* (0.8 + 0.4 * h01 (k + 500)) vine-leaf)
     (at t s) (c+ b (c+ (c* (t * L) u) (c+ [0.0 (L * (t - 0.8 * t * t)) 0.0] (c* (s * L) w))))
     (fan [b (at 0.3 0.32) (at 0.65 0.26) (at 1.0 0.0) (at 0.65 -0.26) (at 0.3 -0.32)] [(c* 0.75 c) c c (c* 1.15 c) c c]))
   ; ..a flower facing out from p along o: five rounded petals round a yellow eye, a little
   ; proud, each darker toward the eye
   (flower p o k) (: w [(o 2) 0.0 -(o 0)] up [0.0 1.0 0.0] R (0.07 + 0.03 * h01 (k + 700)) m (c+ p (c* (vine-r + 0.012) o))
     pc (vine-petals (int (4.0 * h01 (k + 900)) % 4)) pb (c* 0.72 pc)
     (at a r) (c+ m (c+ (c* (r * cos a) w) (c* (r * sin a) up))) a0 (tau * h01 (k + 800)) e (0.012 + 0.2 * R)
     (mesh-join (map (j \ (: a (a0 + tau * j / 5.0) (fan [m (at (a - 0.5) (0.5 * R)) (at (a - 0.24) (0.95 * R)) (at (a + 0.24) (0.95 * R)) (at (a + 0.5) (0.5 * R))] [pb pc pc pc pc]))) ^5
                 + [(fan (map (j \ at (a0 + tau * j / 6.0) e) ^6) (map (_ \ vine-eye) ^6))])))
   (strand j) (: th0 (tau * (j + 0.4 * h01 j) / vine-n) tn (1.0 + 0.6 * h01 (j + 10)) dl (1.2 * h01 (j + 20))
     up (filter two? (map (i \ (: y (y0 + i * vine-st) (cen y @ () () c (: th (th0 + tau * tn * (y - y0) / (top - y0) + 0.3 * sin (2.7 * y + j)) r (c 2 + vine-r)
                                                                         [(c 0 + r * sin th) y (c 1 + r * cos th)]))))
                          ^(int ((top - 0.05 - y0) / vine-st) + 1)))
     p0 [(f 0 + vine-out * sin th0) (f 1) (f 2 + vine-out * cos th0)] p1 (up @ () p0 (q . _) q)
     m (max 1 (int (sqrt (dot (c- p1 p0) (c- p1 p0)) / vine-st))) ps (map (i \ c+ p0 (c* (i / (1.0 * m)) (c- p1 p0))) ^m + up)
     ss (rev (foldl (\ a i ((<a + sqrt (dot (c- (ps (i + 1)) (ps i)) (c- (ps (i + 1)) (ps i)))) . a)) [0.0] ^(#ps - 1)))
     (at i) (dl + ss i / vine-v)
     (map (i \ [(at (i + 1)) (mesh-rod (ps i) (ps (i + 1)) vine-r vine-stem 6 -1 1.0)]) ^(#ps - 1)
      + map (i \ [(at i + 0.3) (leaf (ps i) (out (ps i)) (j * 1000 + i))]) (filter (i \ i % 2 = 1 && ps i 1 > f 1 + 0.65) ^#ps)
      + map (i \ [(at i + 1.5) (flower (ps i) (out (ps i)) (j * 1000 + i))]) (filter (i \ i % 5 = 2 && ps i 1 > f 1 + 0.9) ^#ps)))
   ps (catmap strand ^vine-n) ms (map (q \ ps (q 1)) (sort (map (i \ [(ps i 0) i]) ^#ps)))
   [(mesh-join (map (q \ q 1) ms)) (catmap (q \ map (_ \ q 0) (q 1 1)) ms)])
 ; ..whether a tree may be climbed: a vined one once its vines have reached the fork
 (vine-up? st i) (: v (filter (q \ q 'tree = i) (st 'sc 'vines))
   (peep (st 'lvl 'trees i) 'vine 0 = 0 || two? v && st 'mt - peep st 'vined 1e9 >= <v 'end))
 ; ..its lit mesh b swung an clockwise from above about its hinge, eased as it goes
 (gate-an g s) (: u (s 'g) (g 'swing * pi / 180.0 * u * u * (3.0 - 2.0 * u)))
 (gate-swung b pk g an) (: h (g 'a) cl (pk 'cols) X (cl 0 - h 0) Z (cl 2 - h 2) ca (cos an) sa (sin an) I (iota (pk 'n) * 8)
   [(pin (pin (b 0) I (h 0 + ca * X + sa * Z)) (I + 2) (h 2 + ca * Z - sa * X)) (b 1)])
 ; ..and in the plan where it hangs, [x0 z0 x1 z1 top foot]
 (gate-seg g s) (: a (g 'a) b (g 'b) an (gate-an g s) ca (cos an) sa (sin an) X (b 0 - a 0) Z (b 2 - a 2)
   [(a 0) (a 2) (a 0 + ca * X + sa * Z) (a 2 + ca * Z - sa * X) (max (a 1) (b 1) + g 'h) (min (a 1) (b 1))])
 ; ..the pad at its foot, and the tether it climbs from under the pad up through its middle
 ; to its 'tether over its head
 (lift-tether c tt) (: p (c 'at) x (p 0) y (p 1) z (p 2) bot (y - 0.5) top (y + c 'rise + peep c 'tether 0.0)
   pad [(lift-bar c tt [0.5 0.5 0.5] [x (y - 0.29) z] [(0.5 * c 'w + 0.3) 0.21 (0.5 * c 'w + 0.3)])]
   (mesh-join (pad + (peep c 'tether 0.0 > 0.0 ? [(lift-bar c tt [0.55 0.55 0.6] [x (0.5 * (top + bot)) z] [0.03 (0.5 * (top - bot)) 0.03])] ()))))
 ; ..its door, two leaves parting from the middle in its plane set back from the side, each a
 ; window over a kick panel; e -1 the leaf toward a0, 1 the one toward a1
 leaf-st 0.07 leaf-kick 0.9
 (car-leaf c tt e) (: m (car-hull c 'cd) dc (c 'dc) w (c 'dw) d0 (dc - 0.5 * w) y0 (c 'y0) h (c 'dh)
   l0 (e < 0.0 ? d0 dc) l1 (e < 0.0 ? dc (dc + 0.5 * w)) i (tix tt 'door) t (tt i) s leaf-st k (y0 + leaf-kick)
   (uv q) (: al ((c 'ax @ 'z (q 0) (q 2)) - d0) [(t 1 / w * al) (t 2 / h * (y0 + h - q 1))])
   (bx a0 b0 a1 b1) (car-box c a0 b0 (m - door-t) a1 b1 (m + door-t) uv i)
   (mesh-join [(bx l0 y0 l1 k) (bx l0 (y0 + h - s) l1 (y0 + h)) (bx l0 k (l0 + s) (y0 + h - s)) (bx (l1 - s) k l1 (y0 + h - s))]))
 ; ..and its window, facing out, drawn with the car's glass
 (car-leaf-pane c tt e) (: A (c 'ax) m (car-hull c 'cd) dc (c 'dc) w (c 'dw) y0 (c 'y0) h (c 'dh) s leaf-st
   l0 ((e < 0.0 ? (dc - 0.5 * w) dc) + s) l1 ((e < 0.0 ? dc (dc + 0.5 * w)) - s) k (y0 + leaf-kick) u (y0 + h - s)
   (car-glaze c tt [[(P A l0 k m) (P A l1 k m) (P A l1 u m) (P A l0 u m) (P A 0.0 0.0 (c 'out))]]))
 ; ..what it carries, meshed in an air box just inside its walls, that box's own faces left out
 (props-mesh c tt) (: m 0.03 p (P (c 'ax) (c 'a0 - m) (c 'y0 - m) (c 'c0 - m)) q (P (c 'ax) (c 'a1 + m) (c 'y1 + m) (c 'c1 + m))
   lo (map (k \ min (p k) (q k)) ^3) hi (map (k \ max (p k) (q k)) ^3)
   pk (brush-mesh (pins (brush-box 1 lo hi) 'skin () . map brush-of (c 'props)) cell (look tt))
   T (pk 'tris) X (pk 'cols) (mid t k) ((X k (T (4 * t)) + X k (T (4 * t + 1)) + X k (T (4 * t + 2))) / 3.0)
   (wall? t) (any (k \ (: v (mid t k) (mag (v - lo k) < 1e-4 || mag (v - hi k) < 1e-4))) ^3)
   ks (filter (t \ !(wall? t)) ^(#T // 4))
   (pin pk 'tris (star-tray [(4 * #ks)] (catmap (t \ map (j \ T (4 * t + j)) ^4) ks))))
 ; ..its strip down the roof, and the lamp it is, lighting only the car
 (car-mask c) (: p (P (c 'ax) (c 'a0) 0.0 (c 'c0)) q (P (c 'ax) (c 'a1) 0.0 (c 'c1))
   (inside [(min (p 0) (q 0)) (min (p 2) (q 2)) (max (p 0) (q 0)) (max (p 2) (q 2))]))
 (car-bar c) (: h (car-hull c) m (h 'mc) y (c 'y1)
   (car-box c (h 'ma - h 'ra + 0.2) (y - 0.05) (m - 0.08) (h 'ma + h 'ra - 0.2) y (m + 0.08) (_ \ [0.0 0.0]) -1))
 (car-lamp c) (: m (0.5 * (c 'c0 + c 'c1)) y (c 'y1 - 0.06) n 6
   {'at (map (j \ P (c 'ax) (c 'a0 + (j + 0.5) / n * (c 'a1 - c 'a0)) y m) ^n) 'n [0.0 -1.0 0.0]
    'c [2.0 2.0 2.1] 'r 4.5 'soft 0.3 'keep (car-mask c)})
 ; --- the lights: {'lamps 'how 'shine 'glow} -- lamps summed as one channel, how it
 ;     behaves, and what shines and glows by it, [packed brightness] each ---
 (light ls how sh gl) {'lamps ls 'how how 'shine sh 'glow gl}
 (nub at s col) (slab (c+ at [-s -s -s]) (c+ at [s s s]) (_ \ [0.0 0.0]) -1 col)
 ; ..an unlit one's fitting alone, lit by the room as anything is, and bright enough by it to
 ; shine
 (strip-bar s) (strip-face s (c* 6.0 white))
 ; ..a ceiling's piece is split while it is coarser than half a metre and meets a troffer
 troffer-cut 0.5
 ; ..a box from y0 up to the face, half w across the strip and half l along it, its middle u
 ; across and v along from the strip's; open at the top, against the ceiling, and cut no finer
 ; than the ceiling round a troffer is, so it bends with it
 (strip-box s w l u v y0 col) (: ac (s 'across) x (s 'at 0 + (ac ? v u)) z (s 'at 1 + (ac ? u v)) a (ac ? l w) b (ac ? w l)
   (open-slab [(x - a) y0 (z - b)] [(x + a) (s 'y) (z + b)] col))
 (open-slab lo hi col) (: x0 (lo 0) y0 (lo 1) z0 (lo 2) x1 (hi 0) y1 (hi 1) z1 (hi 2)
   dx [(x1 - x0) 0.0 0.0] dy [0.0 (y1 - y0) 0.0] dz [0.0 0.0 (z1 - z0)] (n U) (max 1 (int (mag3 U / troffer-cut + 0.5)))
   (sh o U V nr) (mesh-sheet o U V (n U) (n V) nr (_ \ [0.0 0.0]) -1 col)
   (mesh-join [(sh lo dy dz [-1.0 0.0 0.0]) (sh [x1 y0 z0] dy dz [1.0 0.0 0.0]) (sh lo dx dz [0.0 -1.0 0.0])
               (sh lo dx dy [0.0 0.0 -1.0]) (sh [x0 y0 z1] dx dy [0.0 0.0 1.0])]))
 ; ..what shines: a bar hung under the face, or a troffer's diffuser a little up in its frame
 (strip-face s col) (peep s 'troffer 0 ? (strip-box s 0.275 0.575 0.0 0.0 (s 'y - 0.015) col)
                                         (strip-box s 0.08 0.6 0.0 0.0 (s 'y - 0.05) col))
 ; ..and the troffer's frame round it, two tiles of the ceiling's grid
 ; ..the room the troffer takes, the ceiling round it cut fine enough to keep off it
 (troffer-box s) (: x (s 'at 0) z (s 'at 1) h (s 'y) a (s 'across ? 0.65 0.35) b (s 'across ? 0.35 0.65)
   [[(x - a) (h - 0.1) (z - b)] [(x + a) (h + 0.05) (z + b)]])
 (troffer-frame s) (: y0 (s 'y - 0.025) f [0.86 0.86 0.84]
   (mesh-join [(strip-box s 0.0125 0.6 -0.2875 0.0 y0 f) (strip-box s 0.0125 0.6 0.2875 0.0 y0 f)
               (strip-box s 0.275 0.0125 0.0 -0.5875 y0 f) (strip-box s 0.275 0.0125 0.0 0.5875 y0 f)]))
 (strip-light lv s) (: x (s 'at 0) z (s 'at 1) h (s 'y) r (room-in lv x h z) fl (r 5) ac (s 'across) k (inside-y r)
   (spot i) (: o (0.3 * i - 0.6) (ac ? [(x + o) (h - 0.06) z] [x (h - 0.06) (z + o)]))
   bar (strip-face s white)
   ; ..a fitting as strong as its ceiling is high: the light on the floor the same
   g (max 0.5 ((h - fl) / 2.6)) g2 (2 g)
   (light [{'at (map spot ^5) 'n [0.0 -1.0 0.0] 'c (c* g2 [2.3 2.4 2.6]) 'r (7.5 * g) 'keep k}
           {'at [[x (fl + 0.02) z]] 'n [0.0 1.0 0.0] 'c (c* g2 [1.1 1.1 1.15]) 'r (6.0 * g) 'soft g 'keep k}]
          (s 'how) [[(mesh-pack bar) 3.0]] ()))
 ; ..a bulb: its glass white-hot and tinted, a glow round it, its light soft on what is near
 (bulb-light lv b) (: p (b 'at) c (b 'c) r (room-in lv (p 0) (p 1) (p 2)) top (max 0.01 (max (c 0) (max (c 1) (c 2))))
   tint (c* (1.0 / top) c)
   (light [{'at [p] 'c c 'r 6.0 'soft 0.35 'keep (inside-y r)}] (b 'how)
          [[(mesh-pack (nub p 0.04 (cmix tint white 0.55))) 4.0]] [[(mesh-pack (mesh-halo [p] 0.35 tint)) 0.9]]))
 ; ..a sconce: its face white-hot, standing out from the wall, its light thrown the way it looks
 (sconce-light lv q) (: a (q 'at) n (c+ (q 'np) (c* -1.0 a)) d (c+ (q 'up) (c* -1.0 a)) l (cross n d) L (q 'len) s 0.25
   (pt kn kd kl) (c+ a (c+ (c* kn n) (c+ (c* kd d) (c* kl l))))
   p0 (pt 0.02 0.0 (-0.5 * L + 0.04)) p1 (pt (s - 0.02) 0.012 (0.5 * L - 0.04)) m (pt (0.5 * s) 0.1 0.0)
   face (slab (map (i \ min (p0 i) (p1 i)) ^3) (map (i \ max (p0 i) (p1 i)) ^3) (_ \ [0.0 0.0]) -1 white)
   (light [{'at (map (j \ pt (0.5 * s) 0.06 ((j + 0.5) / 4.0 * L - 0.5 * L)) ^4) 'n d 'c [1.9 1.8 1.6] 'r 7.5 'soft 0.3
            'keep (inside (room-at lv (m 0) (m 2)))}]
          (q 'how) [[(mesh-pack face) 3.0]] ()))
 ; ..candle flames, each a little upright tongue and a glow, one lamp among them all
 (flame-light lv q) (: ps (q 'pts) c (q 'c) k (inside (room-at lv (ps 0 0) (ps 0 2)))
   (tip p) (c+ p [0.0 0.03 0.0])
   (tongue p) (mesh-join [(slab (c+ p [-0.009 0.0 -0.009]) (c+ p [0.009 0.04 0.009]) (_ \ [0.0 0.0]) -1 (cmix c white 0.5))
                          (slab (c+ p [-0.005 0.04 -0.005]) (c+ p [0.005 0.06 0.005]) (_ \ [0.0 0.0]) -1 c)])
   (light [{'at (map tip ps) 'c c 'r 3.5 'soft 0.2 'keep k}] (q 'how)
          [[(mesh-pack (mesh-join (map tongue ps))) 3.0]] [[(mesh-pack (mesh-halo (map tip ps) 0.12 c)) 0.7]]))
 ; ..the cuts' rims smouldering: a band of embers just in from each edge, glowing and breathing
 ember-c [1.0 0.36 0.08]
 (ember-light lv es) (: p (es 0 'qs 0 0) k (inside (room-at lv (p 0) (p 2)))
   (band e) (: qs (e 'qs) n (e 'n) (v x) (c+ x (c* 0.004 n) + [0.0 0.0] + n + ember-c)
     (mesh (catmap (map v) qs)
           (catmap (j \ (: a (4 * j) b (a + 1) ia (a + 2) ib (a + 3) [[a b ib -1] [a ib ia -1] [a ib b -1] [a ia ib -1]])) ^#qs)))
   (light [{'at (catmap (e \ map (j \ e 'qs j 0) (filter (j \ j % 12 = 0) ^#(e 'qs))) es) 'c ember-c 'r 2.2 'soft 0.3 'keep k}] ['breathe]
          [[(mesh-pack (mesh-join (map band es))) 2.5]] ()))
 (sign-light lv s) (: a (s 'at) sn (s 'n)
   hg (? (atom? sn) (hang lv (a 0) (a 1)) (: n (unit sn) [[(a 0) 0.0 (a 1)] n [-(n 2) 0.0 (n 0)]]))
   n (hg 1) rt (hg 2) h (a 3)
   w (h * (neon-strokes (s 'text) 1)) o (c+ (c+ (hg 0) [0.0 (a 2) 0.0]) (c* (-0.5 * w) rt))
   sg (neon-sign (s 'text) o rt [0.0 1.0 0.0] n h (c* 0.7 (s 'c)))
   (light (peep s 'unlit 0 ? () [(pin (sg 'lamp) 'keep (inside (room-at lv (a 0) (a 1))))]) (s 'how)
          [[(sg 'tube) 1.8]] [[(sg 'halo) 0.3]]))
 ; ..each door's lamps either side of it, red while it is shut and green once it opens; one
 ; opened by hand has none. and into a dark room behind a door the ambient past it as it
 ; opens, from the doorway on the other side
 (door-spill lv i d) (: ax (d 'ax) ks (lv 'darks) c (lv 'ambient)
   (dark-at ac) (: p (P ax (d 'c) 1.0 ac) (filter (q \ all (k \ q 0 k - 0.01 <= p k && p k <= q 1 k + 0.01) ^3) ks))
   (spill q ac) (: p (P ax (d 'c) (d 'y + 0.6 * d 'h) ac) e (P ax (d 'c) (d 'y + 0.2 * d 'h) ac)
     [(light [{'at [p e] 'c (c* 1.2 c) 'r 4.5 'soft 0.6 'keep [(q 0 0 - 0.11) (q 0 2 - 0.11) (q 1 0 + 0.11) (q 1 2 + 0.11)]}] [['open i]] () ())])
   (cats (map (q \ spill q (d 'a - 0.3)) (dark-at (d 'b + 0.15)) + map (q \ spill q (d 'b + 0.3)) (dark-at (d 'a - 0.15)))))
 (door-lights lv i d) (? (d 'hand = 1 || d 'glass != ()) (door-spill lv i d) (door-lit lv i d + door-spill lv i d))
 (door-lit lv i d) (: ax (d 'ax) at (d 'c + 0.5 * d 'w + 0.25)
   (side ac off) (: p (P ax at (d 'y + 1.5) (ac + off)) k (inside (room-at lv (p 0) (p 2)))
     [(light [{'at [p] 'c [0.08 0.006 0.003] 'r 1.6 'soft 0.2 'keep k}] [['shut i]]
             [[(mesh-pack (nub p 0.035 [1.0 0.1 0.05])) 2.5]] ())
      (light [{'at [p] 'c [0.006 0.07 0.015] 'r 1.6 'soft 0.2 'keep k}] [['open i]]
             [[(mesh-pack (nub p 0.035 [0.1 1.0 0.25])) 2.5]] ())])
   (side (d 'a) -0.01 + side (d 'b) 0.01))
 (lights-of lv) (map (strip-light lv) (filter (s \ !(peep s 'unlit 0)) (lv 'strips)) + map (bulb-light lv) (lv 'bulbs)
                 + map (sconce-light lv) (lv 'sconces)
                 + map (sign-light lv) (lv 'signs) + map (flame-light lv) (lv 'flames)
                 + catmap (i \ door-lights lv i (lv 'doors i)) ^#(lv 'doors)
                 + map (grav-light lv) (lv 'gravs)
                + (atom? (lv 'embers) ? () [(ember-light lv (lv 'embers))]))
 ; ..a grav shaft's glow, up from its foot, all round from its middle and down from its head
 (grav-light lv g) (: lo (g 'lo) hi (g 'hi) x (0.5 * (lo 0 + hi 0)) z (0.5 * (lo 2 + hi 2)) k (inside (room-at lv x z)) c [0.3 0.65 1.0]
   (light [{'at [[x (lo 1 + 0.05) z]] 'n [0.0 1.0 0.0] 'c c 'r 5.0 'soft 0.4 'keep k}
           {'at [[x (0.5 * (lo 1 + hi 1 + 3.0)) z]] 'c c 'r (0.5 * (hi 1 - lo 1) + 2.5) 'soft 0.6 'keep k}
           {'at [[x (hi 1 + 2.9) z]] 'n [0.0 -1.0 0.0] 'c c 'r 5.0 'soft 0.4 'keep k}] () () ()))
 ; ..how bright a light is at mt seconds, the doors open by ds: steady; a strip failing,
 ; mostly on and now and then stammering off; a tube's buzz; a bulb breathing; a beacon, every one in time; a door's
 ; lamp by its door; one the loop lights, on while mu is 1 or 2; one given a thing, as it is
 ; then or else; a screen's, on while sw says. sd keeps
 ; two failing lights out of step
 (bright how mt sd ds mu sw) ((two? how ? <how 'steady) @
  'stammer (flicker-stammer mt sd)
  'buzz (flicker-buzz mt)
  'breathe (flicker-pulse mt 0.7 0.3 1.7 sd)
  'blink (flicker-blink mt 1.5 0.5 0.06)
  'beacon (flicker-blink (mt - (#how > 3 ? (how 3) 0.0)) (how 1) (how 2) 0.06)
  'dim (how 1)
  'music (min 1.0 mu)
  'given (bright (how (mu > (how 1 = 'loop ? 0.0 1.0) ? 2 3)) mt sd ds mu sw)
  'switch (1.0 * peep sw (how 1) 0)
  (a . u) (peep ds <u 0.0 @ d (a @ 'shut (d < 0.02 ? 1.0 0.0) (d < 0.02 ? 0.0 1.0)))
  1.0)
 (world-ks sc mt ds mu sw) (map (i \ bright (sc 'lights i 'how) mt i ds mu sw) ^#(sc 'lights))
 amb [0.025 0.025 0.03]
 ; the sky's day, an equinox, and its latitude; asked every sky-k of kitty's pixels
 sky-day 20716.0
 lat 0.7103490055616922                  ; 40.7 degrees, a literal: a fold at bake reads it
 sky-k 2
 ; --- the textures: the level's, then a grid for any of wall floor ceiling door it has
 ;     not, and train where it has a car, then the posters' ---
 grid-layers '((fill 0.55) (grid 16 16 1 0.47) (grid 64 64 1 0.35))
 (textures lv) (: ts (lv 'textures) have (map (t \ t 'name) ts)
   want (['wall 'floor 'ceiling 'door] + (two? (lv 'cars) ? ['train] ()))
   (ts + map (nm \ {'name nm 'w 64 'h 64 'm 1.0 'layers grid-layers}) (filter (nm \ !(elem nm have)) want)))
 ; ..a poster drawn: a navy field, a pale ring round a star of four points, a red band
 ; across, and ENLIST in the letters the neon bends; a pale edge
 (poster-art _) (: w 48 h 72 sk (neon-strokes "ENLIST") k (40.0 / sk 1)
   segs (catmap (: (go l) (two? >l ? ([<l <>l] . go >l)) go) (sk 0))
   ; ..each letter's stroke in texels, from the bottom left at 4 8 and k a cap
   (tx p) [(4.0 + k * p 0) (h - 8.0 - k * p 1)]
   ts (map (g \ [(tx (g 0)) (tx (g 1))]) segs)
   (near px py) (any (g \ (: a (g 0) b (g 1) dx (b 0 - a 0) dy (b 1 - a 1) l2 (max 1e-9 (2 dx + 2 dy))
                            t (sat (((px - a 0) * dx + (py - a 1) * dy) / l2)) ex (a 0 + t * dx - px) ey (a 1 + t * dy - py)
                            (2 ex + 2 ey < 1.3))) ts)
   cream [0.9 0.85 0.7] navy [0.07 0.1 0.24] red [0.7 0.1 0.08]
   (mesh-pic w h (\ x y (: px (x + 0.5) py (y + 0.5) cx (px - 24.0) cy (py - 26.0) r (sqrt (2 cx + 2 cy))
     star (mag cx * mag cy < 9.0 && r < 13.0)
     (? (x < 2 || 45 < x || y < 2 || 69 < y) cream
        (near px py) cream
        (15.0 < r < 17.5 || star) cream
        (mag (py - 0.5 * px - 34.0) < 3.0) red
        navy)))))
 ; ..or a png's, 80 texels a metre up to 128 a side; drawn where there is none
 (poster-tex path w h) (: b (string? path ? (slurp-file path)) r (string? b ? (cite 'png 'png-decode b))
   (two? r && charm? (r 0)
    ? (mesh-rgba (r 0) (r 1) (r 2) (min 128 (max 2 (int (80.0 * w)))) (min 128 (max 2 (int (80.0 * h)))))
      (poster-art ())))
 ; ..a poster's sheet: on the wall nearest x z, a hair off it, its texture tex tw by th
 (poster-mesh lv p tex tw th) (: a (p 'at) hg (hang lv (a 0) (a 1)) n (hg 1) rt (hg 2) w (a 3) h (a 4)
   o (c+ (c+ (hg 0) (c* 0.006 n)) (c+ [0.0 (a 2) 0.0] (c* (-0.5 * w) rt)))
   (sheets o [0.0 h 0.0] (c* w rt) n (q \ (: d (c+ q (c* -1.0 o)) [(1.0 * tw / w * dot d rt) (1.0 * th / h * (h - d 1))])) tex white))
 ; ..whether a piece of surface c across is too coarse for the lamps lps: a lamp's light
 ; changes the more across a cell the nearer it is
 ; ..the lamps' points, each [p r keep lamp], numbered, and their places and reaches as trays
 (lamp-pts lps) (: l (catmap (lp \ map (p \ [p (lp 'r) (lp 'keep) lp]) (lp 'at)) lps) n #l
   (col j) (gem-tray [n] (map (q \ 1.0 * q 0 j) l)) (tab f) (foldl (\ t q (pin t #t (f q))) {} l)
   {'n n 'at (tab (q \ q)) 'ks (tab (q \ [(q 0) (q 1) (two? (q 2) ? 1 0)])) 'mk (tab (q \ two? (q 2)))
    'P (n @ 0 () (map col ^3))
    'R (n @ 0 () (min (gem-tray [n] (map (q \ 1.0 * q 1) l)) (6.0 * cell-top - 0.5)))})
 ; ..the numbers of those reaching face f, all weighed at once
 (reach-ix lp f) (: flo (map (k \ foldl (\ a p (min a (p k))) 1e9 f) ^3) fhi (map (k \ foldl (\ a p (max a (p k))) -1e9 f) ^3)
   (? (lp 'n = 0) ()
      (: (out k) (: P (lp 'P k) (max 0.0 (max (flo k - P) (P - fhi k)))) dx (out 0) dy (out 1) dz (out 2) R (lp 'R)
         I (iota (2 dx + 2 dy + 2 dz < 2 R))
         (map I ^#I))))
 ; ..what of the lamps a face's cut hangs on, as a key: wk too where one is masked, and the
 ; troffers it meets, tf their boxes and (tm lo hi) the numbers of those meeting a box
 (reach-of all-pts ks wi tf tm)
   (\ f (: ix (reach-ix all-pts f) [(map ks ix) (any (all-pts 'mk) ix ? wi ()) (map tf (tm (box-lo f) (box-hi f)))]))
 (box-lo ps) (map (k \ foldl (\ a p (min a (p k))) 1e9 ps) ^3)
 (box-hi ps) (map (k \ foldl (\ a p (max a (p k))) -1e9 ps) ^3)
 ; ..a box's numbers among boxes, all weighed at once: L and H their corners' trays
 (boxes-meeting n L H) (\ lo hi (? (n = 0) ()
   (: (on k) ((H k >= lo k - 1e-3) * (L k - 1e-3 <= hi k)) I (iota (on 0 * on 1 * on 2)) (map I ^#I))))
 ; ..and, with db the brushes end to end (world-new's DB), where the sky's light changes
 ; across it by sky-step
 sky-step 0.15
 ; ..the light lamp lp's point p throws on x of a face facing n, as lamp-light sums it
 (lamp-on lp p n x) (: l (c- p x) d2 (dot l l) d (sqrt (d2 + 1e-9)) w (peep lp 'wrap 0.0) r (lp 'r) q (d2 / (r * r))
   lam (sat ((dot n l / d + w) / (1.0 + w))) em (lp 'n @ () 1.0 m (sat (0.25 - dot m l / d))) f (sat (1.0 - q * q))
   c (lp 'c) (lam * em * f * f / (d2 + sq (peep lp 'soft 0.1)) * max (c 0) (max (c 1) (c 2)) / #(lp 'at)))
 (coarse? lps tf tm db) (: all-pts (lamp-pts lps)
  ; ..asked of a face first, so its pieces weigh only the lamps that reach it, and the open
  ; on it once
  (\ f n (: pts (map (all-pts 'at) (reach-ix all-pts f)) tx (map tf (tm (box-lo f) (box-hi f)))
     sk (db @ () () (sky-on-face f n db))
     (col j) (gem-tray [#pts] (map (q \ 1.0 * q 0 j) pts)) PX (col 0) PY (col 1) PZ (col 2) R (gem-tray [#pts] (map (q \ 1.0 * q 1) pts))
  (\ ps c (: lo (map (k \ foldl (\ a p (min a (p k))) 1e9 ps) ^3) hi (map (k \ foldl (\ a p (max a (p k))) -1e9 ps) ^3)
    (out k P) (max 0.0 (max (lo k - P) (P - hi k)))
    ; ..and only where the lamp's mask lets it shine on the piece somewhere
    (cl p) (map (k \ min (hi k) (max (lo k) (p k))) ^3)
    (lit? kp p) (kp @ () 1
      k (: q (cl p) (any (r \ k 0 < r 0 && r 0 < k 2 && k 1 < r 2 && r 2 < k 3)
                         [q [(lo 0) (q 1) (lo 2)] [(hi 0) (q 1) (lo 2)] [(lo 0) (q 1) (hi 2)] [(hi 0) (q 1) (hi 2)]
                          [(0.5 * (lo 0 + hi 0)) (q 1) (0.5 * (lo 2 + hi 2))]])))
    (meets? b) (all (k \ b 1 k >= lo k - 1e-3 && b 0 k - 1e-3 <= hi k) ^3)
    ; ..the open round the piece's own edges, among the brushes near the face
    (sky? _) (lamp-varies (flat ps) (sk 1) sky-step cell (sk 0))
    ; ..the lamps near enough, all at once, then their masks
    ; ..and past cell, where the light the lamps throw at its middle is not what its corners'
    ; light, drawn straight between them, says
    m (c* (1.0 / #ps) (foldl c+ [0.0 0.0 0.0] ps))
    (bow i) (: q (pts i) (g x) (lamp-on (q 3) (q 0) n x) a (g m) [(abs (a - net (map g ps) / #ps)) a])
    (? (c > troffer-cut && any meets? tx) 1 (two? sk && c > cell && sky? ()) 1
       (#pts = 0 || 6.0 * c - 0.5 <= 0.0) 0
       (: dx (out 0 PX) dy (out 1 PY) dz (out 2 PZ) L (min R (6.0 * c - 0.5))
          ix (iota (2 dx + 2 dy + 2 dz < 2 L)) on (filter (i \ lit? (pts i 2) (pts i 0)) (map ix ^#ix))
          (c > cell ? (two? on) (: bs (map bow on) (lamp-bow * (0.1 + net (map (b \ b 1) bs)) < net (map (b \ b 0) bs)))))))))))
 ; ..a hair out from face f facing n, where the open changes the light along its edges a cell
 ; apart and at its middle, as what meets a face is cut round: the brushes near it and the
 ; lift, else ()
 (flat ps) (: l (cats ps) (gem-tray [#l] (map (v \ 1.0 * v) l)))
 (sky-on-face f n db) (: lift (c* 0.05 n) e [0.1 0.1 0.1]
   (lamp-varies (flat f) lift sky-step cell db ? [(lamp-near db (c- (box-lo f) e) (c+ (box-hi f) e)) lift] ()))
 ; ..a pane: a sheet each way across the middle of its thin side, glass of its texture, the one
 ; facing its lens's point a lens, the light on it its sheen; upright, or lying flat when it is
 ; thinnest up
 (pane-mesh p tt) (: lo (p 'lo) hi (p 'hi) (ex k) (hi k - lo k)
   ax (ex 1 < min (ex 0) (ex 2) ? 1 (ex 0 < ex 2 ? 0 2)) ua (ax @ 1 0 (2 - ax)) va (ax @ 1 2 1) m (0.5 * (lo ax + hi ax))
   i (tix tt (p 'tex)) t (tt i) g0 (-3 - i) W (ex ua) H (ex va) g [0.14 0.15 0.15]
   (one k) (map (j \ j = k ? 1.0 0.0) ^3) o (map (k \ k = ax ? m (lo k)) ^3) n (one ax)
   (uv q) [(t 1 / W * (q ua - lo ua)) (t 2 / H * (hi va - q va))]
   L (p 'lens) (face s) (two? L && s * (L ax - m) > 0.0 ? (g0 - 16777216) g0)
   (mesh-join [(sheets o (c* H (one va)) (c* W (one ua)) n uv (face 1.0) g)
               (sheets o (c* H (one va)) (c* W (one ua)) (c* -1.0 n) uv (face -1.0) g)]))
 ; ..a packed mesh as its own light at brightness b, a glow when key says, kept on it while
 ; b holds
 (shine-at pk b key) (? (pk 'sb = b) (pk 'sv)
                        (: v (mesh-shine pk b) w (key @ 'glow (mesh-glow v) v) _ (pins pk 'sb b 'sv w) w))
 (mid3 vs) (c* (1.0 / #vs) (foldl (\ a v [(a 0 + v 0) (a 1 + v 1) (a 2 + v 2)]) [0.0 0.0 0.0] vs))
 ; ..a decal's sheet, its texture tex tw by th
 (decal-mesh d tt) (: a (d 'at) n (unit (c+ (d 'np) (c* -1.0 a))) u (unit (c+ (d 'up) (c* -1.0 a))) r (cross n u)
   w (d 'w) h (d 'h) i (tix tt (d 'tex)) t (tt i) o (c+ a (c+ (c* (-0.5 * w) r) (c* (-0.5 * h) u)))
   (sheets o (c* h u) (c* w r) n (q \ (: e (c+ q (c* -1.0 o)) [(t 1 / w * dot e r) (t 2 / h * (h - dot e u))])) i white))
 ; ..a drape drawn apart from the chunks: one seen through glass or not, clear, or flowing
 (sheet? d) (peep d 'seen 0 != 0 || peep d 'clear 0 = 1 || any (x \ x != 0.0) (peep d 'flow [0.0 0.0]))
 ; ..a drape's sheet: each cell whose four corners are there two triangles, its texels laid
 ; from the way it faces most, a floor's or a wall's; a corner's normal across its neighbours;
 ; one beyond or hither carries its class over its texture's index, as facets' seen takes it;
 ; one clear glass of its texture, half a pane's dim grey for the light to sheen
 (drape-mesh d tt) (: cl (peep d 'clear 0 = 1) i (cl ? (-3 - tix tt (d 'tex)) (tix tt (d 'tex) + 16777216 * peep d 'seen 0))
   rs (d 'rows) t (tt (tix tt (d 'tex))) k (t 1 / t 3) R #rs C #<rs hue (cl ? [0.07 0.075 0.08] white)
   wr (peep d 'wrap 0)
   (at r c) (? ((r < 0) || (r >= R)) () (wr > 0) (rs r ((c + C - 1) % (C - 1))) ((c < 0) || (c >= C)) () (rs r c))
   (or a b) (a @ () b a)
   (nrm r c p) (: dr (c+ (or (at (r + 1) c) p) (c* -1.0 (or (at (r - 1) c) p))) dc (c+ (or (at r (c + 1)) p) (c* -1.0 (or (at r (c - 1)) p)))
                  n (cross dr dc) (dot n n < 1e-12 ? [0.0 1.0 0.0] (unit n)))
   pn (foldl (\ m q (: p (rs (q 0) (q 1)) (p @ () m (pin m (q 0 * C + q 1) [p (nrm (q 0) (q 1) p)])))) {} (catmap (r \ map (c \ [r c]) ^C) ^R))
   (face ks) (: s (foldl (\ a q (c+ a (pn q 1))) [0.0 0.0 0.0] ks)
     (? (wr > 0) 1 (abs (s 1) >= max (abs (s 0)) (abs (s 2))) 1 (abs (s 0) > abs (s 2)) 0 2))
   qs (catmap (r \ catmap (c \ (: ks [(r * C + c) (r * C + c + 1) ((r + 1) * C + c + 1) ((r + 1) * C + c)]
                                        (all (q \ pn q != ()) ks ? [[ks (face ks)]] ()))) ^(C - 1)) ^(R - 1))
   ; ..a vertex to each corner and way it is laid
   ix (foldl (\ a q (foldl (\ a kk (: key (3 * kk + q 1) (a 0 key @ () [(pin (a 0) key (a 1)) (a 1 + 1) ([kk (q 1)] . a 2)] a)))
                           a (q 0))) [{} 0 ()] qs)
   (uv ax p) (ax @ 1 [(k * p 0) (k * p 2)] 0 [(k * p 2) -(k * p 1)] [(k * p 0) -(k * p 1)])
   ; ..or laid along: u how far the rows' middles have gone, v across the row from its middle
   al (d 'along)
   (gone a b) (sqrt (net (map (j \ sq (b j - a j)) ^3)))
   (mid r) (: q (filter (p \ p != ()) r) (q @ () () (c* (1.0 / #q) (foldl c+ [0.0 0.0 0.0] q))))
   (run a r) (: m (mid r) (? (m = ()) [(a 2 . a 0) (a 1) (a 2)] (a 1 = ()) [(al . a 0) m al] (: u (a 2 + gone (a 1) m) [(u . a 0) m u])))
   us (al @ () () (rev (foldl run [() () al] rs 0)))
   (wide t r) (: w (foldl (\ a c (: p (rs r c) (p @ () a (: g (a 1 @ () 0.0 (a 2 + gone (a 1) p)) [([c g] . a 0) p g])))) [() () 0.0] ^C)
     (foldl (\ t q (pin t (r * C + q 0) (q 1 - 0.5 * w 2))) t (w 0)))
   vs (al @ () {} (foldl wide {} ^R))
   ; ..or wrapped: its picture once round each thing, across the points and down its wr rows
   (round kk) [(1.0 * t 1 * (kk % C) / (C - 1)) (1.0 * t 2 * ((kk // C) % (wr + 1)) / (wr - 1))]
   (laid kk ax p) (? (wr > 0) (round kk) (al = ()) (uv ax p) [(k * us (kk // C)) (k * peep vs kk 0.0)])
   (id q j) (peep (ix 0) (3 * (q 0 j) + q 1) 0)
   ; ..its colour, the sheet's shade there where it has one
   sd (peep d 'shade ()) (tint kk) (sd = () ? hue (c* (sd (kk // C) (kk % C)) hue))
   (mesh (map (v \ (: e (pn (v 0)) (e 0 + laid (v 0) (v 1) (e 0) + e 1 + tint (v 0)))) (rev (ix 2)))
         (catmap (q \ [[(id q 0) (id q 1) (id q 2) i] [(id q 0) (id q 2) (id q 3) i]]) qs)))
 (file-of dir p) (p 'file @ () () f (f 0 @ 47 f (dir + f)))
 ; --- the advertisements: each its own light, bright, and a lamp before it in the colour
 ;     its picture comes to on the whole; a spinner four of them round a square, turning ---
 (avg-col txs nm) (: t <(filter (t \ t 'name = nm) txs) f (swatch-texel (t 'w) (t 'h) (t 'layers))
   (c* (1.0 / 64.0) (foldl (\ a i (: c (f (t 'w * (i % 8) // 8) (t 'h * (i // 8) // 8)) (c @ () a (c+ a c)))) [0.0 0.0 0.0] ^64)))
 ad-shine 1.3
 (ad-light lv txs tt d) (: a (d 'at) n (unit (c+ (d 'np) (c* -1.0 a))) p (c+ a (c* 0.8 n))
   (light [{'at [p] 'n n 'c (c* 2.2 (avg-col txs (d 'tex))) 'r (0.9 * max (d 'w) (d 'h) + 6.0) 'soft 1.5 'wrap 0.3
            'keep (inside (room-at lv (p 0) (p 2)))}]
          (peep d 'music 0 = 1 ? ['music] (screen-of d)) [[(mesh-pack (decal-mesh d tt)) ad-shine]] ()))
 ; ..a switched screen's key among the screens on, its place; else ()
 (screen-of d) (peep d 'switch 0 = 1 ? ['switch (show (d 'at))] ())
 (screen-on? st q) (q 'sw = () || peep (peep st 'screens {}) (q 'sw) 0 = 1)
 ; ..a feed: the eye's frame before laid on its ad's texture, cropped to the ad's shape,
 ; its gain set as a camera's own is to bring its mean up to a mid grey, up to eight times,
 ; scanned and vignetted, under its overlays a second each; every tray made once, and the
 ; frame's gather once for each size of frame; a stamp's dots each second. a gpu that keeps
 ; its frames on a window reads each one back while a feed is in view
 (feeds-of lv tt) (map (d \ (: i (tix tt (d 'tex)) {'i i 'w (tt i 1) 'h (tt i 2) 'a (d 'w / d 'h) 'over (map (nm \ tix tt nm) (d 'feed))
                                                     'stamp (d 'stamp) 'cam (peep d 'cam ()) 'home (peep d 'cam ()) 'missing (peep d 'missing ()) 'watch (peep d 'watch ()) 'memo {}
                                                     'sw (screen-of d @ () () k (k 1))
                                                     'cards (peep d 'cards () @ () () c [(map (nm \ tix tt nm) (c 0)) (c 1) (c 2)])
                                                     'mid (d 'at) 'rad (0.5 * sqrt (sq (d 'w) + sq (d 'h)))}))
                       (filter (d \ two? (peep d 'feed ())) (lv 'ads)))
 (feed-trays q tx) (: w (q 'w) h (q 'h) G (star-tray [h w] ^(w * h)) X (G % w) Y (G // w)
   dx ((2.0 * X - w) / w) dy ((2.0 * Y - h) / h)
   wt (int ((256.0 - 96.0 * (dx * dx + dy * dy)) * (0.7 + 0.3 * (Y % 2 = 0))))
   (fit t) (: o (tray? t ? t (t 0)) s (shape o) (s = [h w] ? o (o ((Y * s 0 // h) * s 1 + (X * s 1 // w)))))
   (pins q 'X X 'Y Y 'wt wt 'ov (map (k \ fit (tx k)) (q 'over)) 'cs (q 'cards @ () () c (map (k \ fit (tx k)) (c 0)))))
 (feed-ix q W H) (? (q 'at = [W H]) (q 'ix)
   (: a (q 'a) wide (W > a * H) cw (wide ? (int (a * H)) W) ch (wide ? H (int (W / a)))
      ix (((H - ch) // 2 + (q 'Y * ch // q 'h)) * W + (W - cw) // 2 + (q 'X * cw // q 'w))
      (pins q 'at [W H] 'ix ix, ix)))
 (feed-pic st q tx s ph) (: _ (tray? (peep q 'wt ()) ? 0 (feed-trays q tx))
   (? (ph = 'card) (carded q) (ph != 'cam) (snow st q) (shown st q (s 0) (s 1))))
 (shown st q e dm) (: c (max 0 (e (feed-ix q (dm 0) (dm 1))))
   y (((c >> 16 & 255) * 77 + (c >> 8 & 255) * 150 + (c & 255) * 29) >> 8)
   g ((min 2048 (max 256 (28000 * q 'w * q 'h // (net y + q 'w * q 'h)))) * q 'wt >> 8)
   (ch k) (min 255 ((c >> k & 255) * g >> 8))
   p ((ch 16 << 16) | (ch 8 << 8) | ch 0)
   o (q 'ov (int (st 'mt) % #(q 'ov))) m (o < 0)
   (stamped q (local-now q) (p * m + o * (1 - m))))
 ; ..the wall clock's seconds in the local zone, the zone read once a feed
 (local-now q) (: z (q 'zone @ () (: f ((cite 'kore 'tz-zone) 0) (pin q 'zone f, f)) f f) s (clock 0 // 1000)
   (s + <(z s)))
 ; ..the hour of a day s seconds in laid on a feed's picture f, as its stamp says
 (stamped q s f) (q 'stamp @ () f [at z font c]
   (: (two n) [(48 + n // 10) (48 + n % 10)] t (two (s // 3600 % 24) + [58] + two (s // 60 % 60) + [58] + two (s % 60))
      ix (? (q 'st = t) (q 'six)
            (: w (q 'w) h (q 'h)
               (dot k i) (: x (at 0 + (4 * k + i % 3) * z) y (at 1 + (i // 3) * z)
                           (catmap (j \ (: u (x + j % z) v (y + j // z) (u < w && v < h ? [(v * w + u)] ()))) ^(z * z)))
               l (catmap (k \ (: g (peep font (t k) "") (catmap (i \ (g i = 49 ? (dot k i) ())) ^#g))) ^#t)
               (pins q 'st t 'six (star-tray [#l] l), q 'six)))
      (b k) (int (255.0 * c k + 0.5))
      (#ix = 0 ? f (pin f ix ((b 0 << 16) | (b 1 << 8) | b 2)))))
 ; ..the textures with each feed's laid on its own: the eye's frame before, or its camera's
 ; last, while there is one
 (fed st tx) (: fs (filter (screen-on? st) (st 'sc 'feeds)) e0 (peep st 'framed ())
   (? (atom? fs) tx
      (: (src q) (q 'cam = () ? [e0 (mesh-dims st)] [(peep q 'framed ()) (peep q 'fdim ())])
         ps (foldl (\ t q (: s (src q) ph (feed-phase st q) (tray? (s 0) || ph != 'cam ? (pin t (q 'i) (feed-pic st q tx s ph)) t))) {} fs)
         (go l i) (atom? l ? () (peep ps i <l . go >l (i + 1)))
         (atom? (keys ps) ? tx (go tx 0)))))
 ; ..a camera's feed shot again from where it stands at half its texture's size, cam-dt
 ; seconds apart and only while it shows the camera or is about to
 cam-dt 0.25
 (cam-shot! st q) (: _ (q 'cam = () ? (watch-pick! st q) 0) _ (q 'missing = () ? 0 (pin q 'cam (q (dropped? st ? 'missing 'home)))) c (q 'cam) w (q 'w // 2) h (q 'h // 2)
   (? (st 'mt - peep q 'shot-t -1e9 < cam-dt || !(elem (peep q 'ph 'cam) ['cam 'out])) 0
      (: f (level-pens st {'at [(c 0 0) (c 0 1 - eye-h) (c 0 2)] 'deg (c 1) 'pitch (c 2) 'fov (peep c 3 fov) 'ro (peep c 4 0.0) 'w w 'h h 'memo (q 'memo)
                           'out (q 'watch != () ? 1 0)})
         (pins q 'framed f 'fdim [w h] 'shot-t (st 'mt)))))
 ; ..whether a plush is down a shadow's hole, out of the hands
 (dropped? st) (: ds (peep (st 'lvl) 'pits ())
   (in? p d) (d 0 0 <= p 0 && p 0 <= d 1 0 && d 0 2 <= p 2 && p 2 <= d 1 2 && p 1 < d 1 1 - 1.0)
   (any (b \ b 'kind = 'plush && peep b 'held 0 = 0 && any (in? (b 'p)) ds) (st 'balls)))
 ; ..a watching camera's place: near to far from its mark, within the cone about the world's
 ; up through it, even over its area, looking at it, turned any way about that; its eye as
 ; wide as puts the ball round the mark a sixth to a half of the picture high
 (watch-pick! st q) (: w (q 'watch) sf (st 'sc 'surf) n0 (peep q 'picks 0)
   (W p) (tablet? sf ? (sf 'at (p 0) (p 1) (p 2)) p) (L p) (tablet? sf ? (sf 'chart p) p)
   C (W (w 0)) (die k) (: r (sin (12.9898 * k + 78.233 * n0 + 0.5) * 43758.5453) (r - floor r))
   c0 (cos (w 4 * pi / 180.0)) u ((die 0 < 0.5 ? 1.0 -1.0) * (c0 + (1.0 - c0) * die 1)) a (tau * die 2) s (sqrt (1.0 - u * u))
   D (w 2 + (w 3 - w 2) * die 3) P (c+ C (c* D [(s * cos a) u (s * sin a)]))
   e (L P) B (tablet? sf ? (sf 'axes (e 0) (e 1) (e 2)) [[1.0 0.0 0.0] [0.0 1.0 0.0] [0.0 0.0 1.0]]) d (c- C P) (dk k) (dot d (B k))
   fv (2.0 * atan2 (w 1 * q 'w) ((1.0 / 6.0 + die 5 / 3.0) * D * q 'h))
   (pins q 'picks (n0 + 1) 'cam [e (atan2 (dk 0) (dk 2) * 180.0 / pi) (atan2 (dk 1) (sqrt (2 (dk 0) + 2 (dk 2))) * 180.0 / pi) fv (tau * die 4)]))
 ; ..a feed with cards: its picture for about every seconds, then a burst of snow, a card for
 ; hold seconds, the cards in turn, snow again, and back; a hiss with each burst
 snow-in 0.5 snow-out 0.3
 (feed-phase st q) (: c (q 'cards) t (st 'mt)
   (? (c = ()) 'cam
      (: ph (peep q 'ph 'cam) u (peep q 'till ()) k (peep q 'k -1)
         (? (u = ()) (pins q 'ph 'cam 'till (t + c 1) 'k -1, 'cam)
            (t < u) ph
            (: nx (ph @ 'cam 'in 'in 'card 'card 'out 'cam) k1 (nx = 'card ? ((k + 1) % #(c 0)) k)
               r (sin (17.0 * k1 + 3.1 * t) * 43758.5453)
               d (nx @ 'in snow-in 'card (c 2) 'out snow-out (c 1 * (0.7 + 0.6 * (r - floor r))))
               _ (pins q 'ph nx 'till (t + d) 'k k1)
               _ (nx = 'out && q 'watch != () ? (watch-pick! st q) 0)
               _ (elem nx ['in 'out] ? (mix-cry st "hiss" [(q 'mid 0) (q 'mid 2)]) st)
               nx)))))
 ; ..snow, scanned as the picture is
 (snow st q) (: n (sin (q 'X * 12.9898 + q 'Y * 78.233 + 91.7 * st 'mt) * 43758.5453) g ((int (255.0 * (n - floor n))) * q 'wt >> 8)
   ((g << 16) | (g << 8) | g))
 ; ..a card, scanned so
 (carded q) (: c (q 'cs (q 'k)) (ch k) ((c >> k & 255) * q 'wt >> 8) ((ch 16 << 16) | (ch 8 << 8) | ch 0))
 (spin-light lv txs s) (: p (c+ (s 'at) [0.0 (0.5 * s 'h) 0.0])
   (light [{'at [p] 'c (c* 1.25 (c+ (avg-col txs (s 't1)) (avg-col txs (s 't2)))) 'r (s 'w + 10.0) 'soft 2.0
            'keep (inside (room-at lv (p 0) (p 2)))}]
          () () ()))
 ; ..a glowing orb lights what is round it, far, in the colour it comes to
 orb-shine 10.0
 (orb-light txs o) (: r (o 'r)
   (light [{'at [(o 'at)] 'c (c* (orb-shine * r * r) (avg-col txs (o 'tex))) 'r (20.0 * r) 'soft r 'wrap 0.3}] () () ()))
 ; ..its four faces about its middle's foot, outward, the two pictures in turn
 (spin-mesh s tt) (: w (s 'w) h (s 'h)
   (face i) (: f (i * pi / 2.0) n [(sin f) 0.0 (cos f)] a [(0.5 * w * sin f) (0.5 * h) (0.5 * w * cos f)]
     (decal-mesh {'at a 'np (c+ a n) 'up (c+ a [0.0 1.0 0.0]) 'w w 'h h 'tex (i % 2 @ 0 (s 't1) (s 't2))} tt))
   (mesh-pack (mesh-join (map face ^4))))
 spin-v 0.35                              ; radians a second
 ; ..turned to where it has got to at mt, shining
 (spin-at s pk mt) (: c (pk 'cols) an (spin-v * mt) ca (cos an) sa (sin an) o (s 'at)
   [(mesh-shine {'n (pk 'n) 'tris (pk 'tris)
                 'cols [(o 0 + ca * c 0 + sa * c 2) (o 1 + c 1) (o 2 + ca * c 2 - sa * c 0) (c 3) (c 4)
                        (ca * c 5 + sa * c 7) (c 6) (ca * c 7 - sa * c 5) (c 8) (c 9) (c 10)]}
                ad-shine)])
 ; --- an orb: a ball of n by n/2 faces round its middle, west of north as they go so each
 ;     faces out, its texture twice round it and once pole to pole; lit once where it hangs, its turning only its texture sliding round ---
 (orb-mesh o tt) (: r (o 'r) c (o 'at) i (tix tt (o 'tex)) W (tt i 1) H (tt i 2) n 32 m 16 sg (peep o 'in 0 @ 1 -1.0 1.0)
   g (mesh-grid n m (\ a b (: t (tau * a / n) f (pi * (b / m - 0.5))
                            [(c 0 - sg * r * cos f * sin t) (c 1 + r * sin f) (c 2 + r * cos f * cos t) (2.0 * W * a / n) (H * (1.0 - b / m))]))
                i [1.0 1.0 1.0])
   ; ..each corner facing out from the middle, the poles too; an inward one's mirrored, facing in
   (mesh (map (v \ [(v 0) (v 1) (v 2) (v 3) (v 4) (sg * (v 0 - c 0) / r) (sg * (v 1 - c 1) / r) (sg * (v 2 - c 2) / r) (v 8) (v 9) (v 10)]) (g 0)) (g 1)))
 (orb-at o q mt) (: pk (q 'pk) c (pk 'cols) s (o 'turns * mt @ x (q 'round * (x - floor x)))
   [{'n (pk 'n) 'tris (pk 'tris) 'cols [(c 0) (c 1) (c 2) (c 3 - s) (c 4) (c 5) (c 6) (c 7) (c 8) (c 9) (c 10)]} (q 'lit)])
 ; ..a level's sky: its time, weather, light and stars, and k what scales its light to the
 ; world's gain; () when it has none
 (sky-of lv) (lv 'sky @ () ()
   s (: at (sky-day * 86400.0 + 3600.0 * s 'hour) sim (sky-rest (int sky-day) (3600.0 * s 'hour)) wx (pins (sky-weather (foldl (\ a i (sky-covers i = s 'cover ? i a)) 0 ^4)) 'smog (peep s 'smog 0.0) 'smog-hue (peep s 'smog-hue ()) 'dye (peep s 'dye ()) 'air (peep s 'air ()) 'sky (peep s 'sky ()) 'twinkle (peep s 'twinkle 1.0) 'base (at - sim))
        lt (sky-light (sky-sun at 0.0 lat) wx sim)
        {'sim sim 'wx wx 'lt lt 'ss (sky-stars at 0.0 lat) 'k (0.75 * lt 'expo)}))
 ; ..a sheared tree's plane about its foot, and its trunk kept to it; a tree's shadow under
 ; the level's sun a hole where it stands, each piece of its wood cast down along the sun: a
 ; thick one's to a slot hole-d deep, over a dark shaft deep enough to fall through, a thin
 ; one's to a black sheet on the ground
 hole-d 0.2 shaft-d 150.0 hole-r 0.12
 (plane-at c at) (: n0 (unit (cross (c- (c 1) (c 0)) (c- (c 2) (c 0)))) n (dot n0 (c- at (c 0)) > 0.0 ? (c* -1.0 n0) n0)
                   [n (dot n (c 0) - dot n at)])
 ; ..where a piece of radius r crossing the plane meets it, round its rim
 ; ..the cut's edge, each piece's segments [a b] where it meets the plane facing n, as bands
 ; [a b a' b'] in from it a little, where they lie within no other piece's cut, so where pieces
 ; cross the plane together only the edge of the wood they make smoulders
 (edges ps n) (: u (side n) v (cross n u) (fl p) [(dot p u) (dot p v)]
   fs (map (sg \ map (s \ map fl s) sg) ps)
   (in? p f) (#(filter (s \ (: a (s 0) b (s 1) ((a 1 > p 1) != (b 1 > p 1) && p 0 < a 0 + (p 1 - a 1) * (b 0 - a 0) / (b 1 - a 1)))) f) % 2 = 1)
   (wide f) (: (span k) (: l (catmap (s \ map (q \ q k) s) f) (foldl max -1e18 l - foldl min 1e18 l))
              (min 0.035 (0.2 * min (span 0) (span 1))))
   ; ..each segment's way in, and at each end the ways in of the segments meeting there, summed
   (key p) (show (map (k \ floor (p k * 1e5 + 0.5)) ^3))
   (band i) (: f (fs i) bw (wide f)
     ss (filter (s \ !(any (j \ j != i && in? (fl (lerp (s 0) (s 1) 0.5)) (fs j)) ^#fs)) (ps i))
     ws (map (s \ (: m (lerp (s 0) (s 1) 0.5) w0 (unit (cross n (c- (s 1) (s 0)))) (in? (fl (c+ m (c* 1e-3 w0))) f ? w0 (c* -1.0 w0)))) ss)
     acc (foldl (\ t j (: w (ws j) (foldl (\ t p (: k (key p) (pin t k (c+ w (peep t k [0.0 0.0 0.0]))))) t (take 2 (ss j))))) {} ^#ss)
     (in p) (c+ p (c* bw (unit (acc (key p)))))
     (map (s \ [(s 0) (s 1) (in (s 0)) (in (s 1))]) ss))
   {'qs (catmap band ^#ps) 'n n})
 (hole-of ss g sun) (: y0 (g - hole-d)
   (cast p) (c- p (c* ((p 1 - g) / sun 1) sun))
   (brush sh) {'air 1 'shape sh 'cuts () 'skin () 'whole 0 'open 0 'sheer 0 'src () 'xf [1.0 0.0 0.0 1.0 0.0 0.0]}
   ; ..each joint's radius between the pieces' that meet there, as the wood is swept
   (jk p) (show p) rin (foldl (\ t s (pin t (jk (s 1)) (s 2))) {} ss) rout (foldl (\ t s (pin t (jk (s 0)) (s 2))) {} ss)
   (at-a s) (0.5 * (s 2 + peep rin (jk (s 0)) (s 2))) (at-b s) (0.5 * (s 2 + peep rout (jk (s 1)) (s 2)))
   ; ..the hull of points in plan, round from the lowest
   (hull ps) (: (turn o a b) ((a 0 - o 0) * (b 1 - o 1) - (a 1 - o 1) * (b 0 - o 0))
               (half l) (foldl (\ h p (: (pop h) (two? h && two? >h && turn (>h 0) (h 0) p <= 0.0 ? (pop >h) h) (p . pop h))) () l)
               q (sort ps) lo (half q) hi (half (rev q))
               (rev (drop 1 lo) + rev (drop 1 hi)))
   ; ..a slot: the piece's ends cast, round them a rounded end of k steps, a square one for k 0,
   ; each as wide as the wood at that joint
   (slot k s) (: a (cast (s 0)) b (cast (s 1)) ra (at-a s) rb (at-b s) dx (b 0 - a 0) dz (b 2 - a 2) l (sqrt (2 dx + 2 dz))
     u (l > 1e-6 ? [(dx / l) (dz / l)] [1.0 0.0]) w [-(u 1) (u 0)]
     (pt p r su sw) [(p 0 + r * (su * u 0 + sw * w 0)) (p 2 + r * (su * u 1 + sw * w 1))]
     (end p r t0) (map (j \ pt p r (cos (t0 + pi * j / k)) (sin (t0 + pi * j / k))) ^(k + 1))
     (hull (k @ 0 [(pt a ra -1.0 -1.0) (pt b rb 1.0 -1.0) (pt b rb 1.0 1.0) (pt a ra -1.0 1.0)] (end b rb (-0.5 * pi) + end a ra (0.5 * pi)))))
   ps (map (slot 8) (filter (s \ s 2 >= hole-r) ss)) xs (catmap (q \ map (c \ c 0) q) ps) zs (catmap (q \ map (c \ c 1) q) ps)
   lo [(foldl min 1e9 xs) (y0 - shaft-d) (foldl min 1e9 zs)] hi [(foldl max -1e9 xs) (y0 + 0.02) (foldl max -1e9 zs)]
   ; ..dark up the slots' walls but not the ground beside them, a face tested a way out from it,
   ; and a land's cell's width round, its sheet cut only by the cell
   {'bs (map (q \ brush {'prism [y0 (g + 0.05) q]}) ps + [(brush {'box [lo hi]})])
    'dark [[(lo 0 - 2.5) (lo 1) (lo 2 - 2.5)] [(hi 0 + 2.5) (g - 0.075) (hi 2 + 2.5)]]
    'shade (map (slot 0) (filter (s \ s 2 < hole-r) ss))})
 ; ..the trees grown, once a level and as the scenes before grew them: each one's trunk,
 ; and a burnt one's cut, its embers and its shadow's hole
 (burn lv kept tick) (: (sun _) (sky-of lv @ () [0.0 1.0 0.0] k (k 'lt 'sun))
   (one o) (: at (o 'at) cs (o 'cuts) pl (two? cs ? (plane-at <cs at) ())
     g (kept ['grown (o 'seed) (peep o 'size ()) (peep o 'species ())] (_ \ bough-grow (tree-seed o))) _ (pin o 'grown g)
     c (o 'burnt || o 'hole ? (bough-sheared g pl) ())
     (mv s) [(c+ (s 0) at) (c+ (s 1) at) (s 2)]
     _ (pins o 'pl pl 'trunk (map mv (tablet? c ? (c 'trunk) (bough-solid g))))
     es (two? pl ? (edges (map (sg \ map (s \ map (c+ at) s) sg) (bough-edges g pl)) (pl 0) @ e (two? (e 'qs) ? [e] ())) ())
     h (o 'hole && tablet? c ? (: s (sun ()) (s 1 > 0.05 ? [(hole-of (map mv (c 'segs)) (at 1) s)] ())) ())
     _ (atom? h || pin o 'shade (map (q \ map (p \ [(p 0 - at 0) (p 1 - at 2)]) q) (<h 'shade)))
     [es h])
   (? (peep lv 'grown 0) lv
      (: _ (two? (lv 'trees) ? (tick 'trees ())) rs (map one (lv 'trees)) hs (catmap (q \ q 1) rs)
         (pins lv 'grown 1 'brushes (lv 'brushes + catmap (h \ h 'bs) hs) 'pits (map (h \ h 'dark) hs)
                  'embers (catmap (q \ q 0) rs)))))
 ; ..a tree as bough takes it: grown, else its seed with its size, and a plant's species
 (tree-seed o) (peep o 'grown () @ () (: z (o 'size @ () [1.0 1.0] z z) sp (peep o 'species ())
                                         (? (tablet? sp) [(o 'seed) (z 0) (z 1) sp] (o 'size @ () (o 'seed) [(o 'seed) (z 0) (z 1)]))) g g)
 (tree-mesh o i ts) (: m (? (peep o 'burnt 0) (bough-burnt (tree-seed o) i ts (o 'pl)) (bough-mesh (tree-seed o) i ts))
   (atom? (o 'shade) ? m (mesh-join [m (shade-mesh (o 'shade))])))
 ; ..thin wood's shadow: each slot a black quad a hair over the ground, seen from either side
 (shade-mesh qs) (mesh (catmap (q \ map (p \ [(p 0) 0.004 (p 1) 0.0 0.0 0.0 1.0 0.0 0.0 0.0 0.0]) q) qs)
                       (catmap (k \ (: a (4 * k) [[a (a + 1) (a + 2) -1] [a (a + 2) (a + 3) -1] [a (a + 2) (a + 1) -1] [a (a + 3) (a + 2) -1]])) ^#qs))
 ; --- the scene, built from a level: the meshes packed and each light's channel baked;
 ;     dir the level's folder, for its pictures; tk () or view-loading's tick, told as it goes ---
 (world-scene lv dir was) (scene lv dir was ())
 ; ..a part as a key says it: a tablet hashes as itself, so as its keys and values
 (vals x) (? (tablet? x) (map (k \ [k (vals (x k))]) (sort (keys x))) (two? x) (map vals x) x)
 ; ..what of the scene is deep under the ground: the land's lowest, its openings, the air
 ; brushes reaching up through it, and (deep? lo hi) for a box wholly under the land and
 ; further from every opening than a ray let in by one could reach, a fifth again over. a
 ; ray in at slope s past the buried air's top, h over its floor, the ground bending at
 ; least k away under it, runs at most 2h/s to the floor, or bottoms out above it and climbs
 ; back to the top, at most 2 sqrt (2h/k) on; s at least the opening's depth over its width
 (deep-of lv bs sf) (: ps (catmap (b \ cats (b 'land)) (filter (b \ two? (b 'land)) (lv 'brushes)))
   (col k) (gem-tray [#ps] (map (p \ 1.0 * p k) ps)) X (col 0) Y (col 1) Z (col 2)
   (under lo hi) (? (#ps = 0) -1e9
     (: m ((X >= lo 0 - 2.5) * (X <= hi 0 + 2.5) * (Z >= lo 2 - 2.5) * (Z <= hi 2 + 2.5)) (aany m ? (amin (Y + (1 - m) * 1e9)) -1e9)))
   air (map (b \ [(b 'lo) (b 'hi) (under (b 'lo) (b 'hi))]) (filter (b \ b 'air = 1 && !(peep b 'sheer 0) && b 'land = ()) bs))
   ports (filter (q \ q 1 1 > q 2 - 0.01 && q 0 1 < q 2) air) sunk (filter (q \ q 1 1 <= q 2 - 0.01) air)
   c (foldl (\ a q (max a (q 1 1))) -1e9 sunk) fl (foldl (\ a q (min a (q 0 1))) 1e9 sunk)
   (bend-at q) (? !(tablet? sf) 0.0 (: m (map (k \ 0.5 * (q 0 k + q 1 k)) ^3) b (sf 'bend (m 0) c (m 2)) (max 0.0 (min (b 0) (b 1)))))
   reach (map (q \ (: L (max (q 1 0 - q 0 0) (q 1 2 - q 0 2)) h (c - fl) sl (max 0.01 (q 2 - c) / L) k (bend-at q)
                      s1 (sqrt (2.0 * k * h)) (1.2 * (k > 0.0 && sl < s1 ? (2.0 * sqrt (2.0 * h / k)) (2.0 * h / sl)))))
              ports)
   lx (tablet? sf ? (sf 'lx) 0.0) lz (tablet? sf ? (sf 'lz) 0.0)
   (gap a0 a1 b0 b1 l) (: (d s) (max 0.0 (max (b0 + s - a1) (a0 - b1 - s))) (l > 0.0 ? (min (d 0.0) (min (d l) (d -l))) (d 0.0)))
   (far? lo hi q r) (: dx (gap (lo 0) (hi 0) (q 0 0) (q 1 0) lx) dz (gap (lo 2) (hi 2) (q 0 2) (q 1 2) lz) (2 dx + 2 dz > 2 r))
   {'g (#ps = 0 || atom? sunk ? 1e9 (amin Y)) 'ports (map (q \ [(q 0) (q 1)]) ports) 'under under
    'deep? (\ lo hi (#ps > 0 && two? sunk && hi 1 < under lo hi - 0.01 && all (i \ far? lo hi (ports i) (reach i)) ^#ports))})
 ; ..and from where the eye is, whether those are hidden: over the land's lowest, in no opening
 (deep-hid? sc e) (sc 'deep-g < e 1 && !(any (q \ all (k \ q 0 k - 0.3 < e k && e k < q 1 k + 0.3) ^3) (sc 'ports)))
 ; ..the air as cells, a brush each, so a frame draws only what a line of sight reaches: two
 ; cells meet where their boxes do, round where the world wraps too, and a way between them is
 ; kept as points over it laid in the world, a metre apart. a sheer brush is the sky, met where a
 ; cell reaches up out of the land or past it; each cell's chunks are those its box meets
 (cells-of bs dp sf ch) (: ca (filter (b \ b 'air = 1 && b 'land = ()) bs)
   cs (filter (b \ !(peep b 'sheer 0)) ca) sk (map (b \ [(b 'lo) (b 'hi)]) (filter (b \ peep b 'sheer 0) ca)) n #cs
   lx (tablet? sf ? (sf 'lx) 0.0) lz (tablet? sf ? (sf 'lz) 0.0) g 4.0
   ln (filter (b \ b 'land != ()) bs)
   (meet a b t) (: lo (map (k \ max (a 0 k) (b 0 k)) ^3) hi (map (k \ min (a 1 k) (b 1 k)) ^3) (all (k \ lo k <= hi k + t) ^3 ? [lo hi] ()))
   (moved q dx dz) [[(q 0 0 + dx) (q 0 1) (q 0 2 + dz)] [(q 1 0 + dx) (q 1 1) (q 1 2 + dz)]]
   ; ..each box, and a copy a world round where it starts at the wrap
   (copies q) (: xs (lx > 0.0 && q 0 0 < 0.5 ? [0.0 lx] [0.0]) zs (lz > 0.0 && q 0 2 < 0.5 ? [0.0 lz] [0.0])
     (catmap (dx \ map (dz \ [dx dz (moved q dx dz)]) zs) xs))
   (cols q) (: (r a b) (map (i \ a + i) ^(b - a + 1))
     (catmap (x \ map (z \ x * 65536 + z) (r (floor (q 0 2 / g)) (floor (q 1 2 / g)))) (r (floor (q 0 0 / g)) (floor (q 1 0 / g)))))
   (filed bx) (foldl (\ t i (foldl (\ t c (foldl (\ t q (pin t q ([i c] . t q))) t (cols (c 2)))) t (copies (bx i)))) {} ^#bx)
   bx (map (b \ [(b 'lo) (b 'hi)]) cs) T (filed bx)
   W (foldl (\ w c (: l (T c)
        (foldl (\ w a (foldl (\ w b (: i (a 0) j (b 0) ky [i j (a 1 0) (a 1 1) (b 1 0) (b 1 1)]
                         (? (i >= j || w ky != ()) w (meet (a 1 2) (b 1 2) 1e-3 @ () w p (pin w ky [i j p])))))
                       w l)) w l)))
        {} (keys T))
   ; ..a cell meets the sky where it stands up out of the land, or past its edge
   lb (atom? ln ? () [(foldl (\ a b (map (k \ min (a k) (b 'lo k)) ^3)) [1e9 1e9 1e9] ln) (foldl (\ a b (map (k \ max (a k) (b 'hi k)) ^3)) [-1e9 -1e9 -1e9] ln)])
   (up q) (? (atom? lb) q
     (any (k \ q 0 k < lb 0 k || lb 1 k < q 1 k) [0 2]) q
     (: u ((dp 'under) (q 0) (q 1) - 0.01) (q 1 1 > u ? [[(q 0 0) (max (q 0 1) u) (q 0 2)] (q 1)] ())))
   S (catmap (i \ catmap (s \ meet (bx i) s 0.0 @ () () p (up p @ () () q [[i -1 q]])) sk) ^n)
   ways (foldl (\ t w (pin (pin t (w 0) ([(w 1) (w 2)] . t (w 0))) (w 1) ([(w 0) (w 2)] . t (w 1))))
              (foldl (\ t w (pin t (w 0) ([-1 (w 2)] . t (w 0)))) {} S) (map W (sort (keys W))))
   (pts p d) (: (ax k) (: a (p 0 k) b (p 1 k) m (tablet? sf ? (min 9 (2 + int ((b - a) / d))) 2) (map (t \ a + (b - a) * t / (m - 1)) ^m))
     (catmap (x \ catmap (y \ map (z \ [x y z]) (ax 2)) (ax 1)) (ax 0)))
   ; ..and the chunks each cell's box meets, a hair over, and where
   cb (map (c \ [(c 'lo) (c 'hi)]) ch) C (filed cb)
   K (foldl (\ t c (: l (T c) m (C c)
        (foldl (\ t a (foldl (\ t b (meet (a 1 2) (b 1 2) 0.05 @ () t q (pin t (a 0) (pin (peep t (a 0) {}) (b 0) q)))) t m)) t l)))
        {} (keys T))
   (laid i) (: ws (ways i) kt (peep K i {}) ks (sort (keys kt))
     ps (map (w \ pts (w 1) 1.0) ws + map (k \ pts (kt k) 1.5) ks) m #(cats ps)
     (col k) (gem-tray [m] (map (p \ p k) (cats ps))) X (col 0) Y (col 1) Z (col 2)
     os (rev (foldl (\ a p (#p + <a . a)) [0] ps))
     (ix k) (: o (os k) (int (gem-tray [#(ps k)] (map (j \ 1.0 * (o + j)) ^#(ps k)))))
     {'P (tablet? sf ? (sf 'at X Y Z) [X Y Z]) 'ways (map (k \ [(ws k 0) (ix k)]) ^#ws) 'ks (map (k \ [(ks k) (ix (#ws + k))]) ^#ks)})
   (col k f) (gem-tray [n] (map (q \ 1.0 * f q k) bx))
   {'lo (map (k \ col k (q \ q 0)) ^3) 'hi (map (k \ col k (q \ q 1)) ^3) 'cells (map laid ^n)})
 ; ..from eye e, those chunks a line of sight could reach through the cells' ways: what is
 ; seen of a cell a few boxes on the screen, each way's points narrowing one to the box they
 ; span past it, a little over, and a chunk kept where its points in a cell meet one. () where
 ; the eye is in no cell, and once the sky is seen all that meet it
 (cells-seen sc v e) (: cl (sc 'cells)
   at (? (!(tablet? cl)) () (: L (cl 'lo) H (cl 'hi) (iota ((L 0 <= e 0) * (e 0 <= H 0) * (L 1 <= e 1) * (e 1 <= H 1) * (L 2 <= e 2) * (e 2 <= H 2)))))
   (? (at = () || #at = 0) ()
     (: cam (v 'cam) (row i) (map (j \ 1.0 * cam (4 * i + j)) ^4)
        V (gem-tray [16] (row 0 + row 1 + row 3 + [(8.0 / v 'w) (8.0 / v 'h) (1.0 * v 'near) (tablet? (sc 'surf) ? 1.0 0.0)]))
        (foldl (\ t c (pin t c 1)) {} (ways-seen (cells-flat cl (sc 'chunks)) V at)))))
 ; ..its cells end to end, as ways-seen takes them
 (cells-flat cl cks) (peep cl 'flat () @ () (: f (flat-of cl cks) (pin cl 'flat f, f)) f f)
 (flat-of cl cks) (: cs (cl 'cells) P (k \ cat-trays (map (c \ c 'P k) cs))
   ws (catmap (c \ c 'ways) cs) kl (catmap (c \ c 'ks) cs) (z n) (int (gem-tray [#n] (map (x \ 1.0 * x) n)))
   (ends l) (z (rev (foldl (\ a n (n + <a . a)) [0] l))) pb (ends (map (c \ #(c 'P 0)) cs))
   ; ..a cell's points' places made the whole's
   (at key) (cat-ints (catmap (i \ map (w \ w 1 + pb i) (cs i key)) ^#cs))
   (ball k) (gem-tray [#cks] (map (c \ 1.0 * (k = 3 ? (c 'rad) (c 'mid k))) cks))
   (map P ^3 + [pb (ends (map (c \ #(c 'ways)) cs)) (z (map (w \ w 0) ws)) (ends (map (w \ #(w 1)) ws)) (at 'ways)
                (ends (map (c \ #(c 'ks)) cs)) (z (map (w \ w 0) kl)) (ends (map (w \ #(w 1)) kl)) (at 'ks)]
    + map ball ^4))
 (cat-trays l) (foldl (\ a q (: n (q 0) t (q 1) (#t = 0 ? a (pin a (iota #t + n) t)))) (gem-tray [(net (map (t \ #t) l))] ()) (cat-at l))
 (cat-ints l) (int (cat-trays (map (t \ 1.0 * t) l)))
 (cat-at l) (rev (<(foldl (\ a t [([(a 1) t] . a 0) (a 1 + #t)]) [() 0] l)))
 ; ..the cells kept as the scenes before made them, while the brushes, the chunks and the
 ; surface are as they were
 (celled bs dp sf kp sc) (: ch (sc 'chunks)
   (pin sc 'cells (kp ['cells (map (b \ [(b 'lo) (b 'hi) (b 'air) (peep b 'sheer 0) (peep b 'sig 0)]) bs) (map (c \ [(c 'lo) (c 'hi)]) ch)]
                      (_ \ cells-of bs dp sf ch))))
 ; --- a scene's light, (lit pk) a packed mesh's {'base 'chs}, made of the level and the
 ;     scene's surface, sky, brushes and lights, which a scene keeps ---
 (scene-light lv sf sk bs ls) (:
   ; ..in its streets the sky's light and the sun's on what faces them, scaled to the gain the
   ; sky is seen through, and the level's skylight; its ambient off them. in a street or a void
   ; the brushes round a point decide in their order: the open air puts it out, a solid buries
   ; it, and a room carved where it is buried brings it in; open boxes a hair wider, so two that
   ; meet leave no seam
   la (peep lv 'ambient [0.0 0.0 0.0]) ls2 (peep lv 'skylight [0.0 0.0 0.0]) ob (map (b \ [(b 'lo) (b 'hi)]) (filter (b \ peep b 'open 0) bs))
   dks (lv 'darks) pts (lv 'pits)
   ; ..and end to end for lamp-open, each its kind, box and planes, or a land's low, its
   ; cells and in each the numbers of its triangles, then those
   (kind b) (b 'air + (peep b 'open 0 ? 2 0) + (b 'land @ () 0 4))
   (land-db b) (: L (b 'land) hs (L 'cells) ks (keys hs) X (map (k \ k // 8192 - 4096) ks) Z (map (k \ k % 8192 - 4096) ks)
     x0 (foldl min 4096 X) z0 (foldl min 4096 Z) nx (atom? ks ? 0 (foldl max -4096 X - x0 + 1)) nz (atom? ks ? 0 (foldl max -4096 Z - z0 + 1))
     cl (catmap (i \ map (j \ hs ((x0 + i + 4096) * 8192 + z0 + j + 4096)) ^nz) ^nx)
     ([(b 'low) land-g x0 z0 nx nz] + rev (foldl (\ a l (#l + <a . a)) [0] cl) + cats cl + catmap (cats * L 'tris) ^#(L 'tris)))
   (body b) (b 'land @ () (catmap (q \ q 0 + [(q 1)]) (b 'planes)) (land-db b))
   ; ..a thing made whole, as a cushion, buries nothing: its corners pressed into another are
   ; lit as its face is
   dbl (catmap (b \ body b @ q ([(kind b) #q] + b 'lo + b 'hi + q)) (filter (b \ !(peep b 'whole 0)) bs))
   DB (gem-tray [#dbl] (map (v \ 1.0 * v) dbl))
   ; ..cut finer where the sky's light changes only where a room stands up out of a land
   lnds (filter (b \ b 'land != ()) bs)
   (out-of b l) (b 'hi 1 > l 'low && all (k \ b 'lo k < l 'hi k && l 'lo k < b 'hi k) [0 2])
   up (any (b \ b 'air = 1 && b 'land = () && !(peep b 'open 0) && any (out-of b) lnds) bs)
   ; ..how open points X Y Z are, [m bo]: m the open's share, bo how buried where the open is
   ; round, as a thing's foot is
   (openness X Y Z)
    (: w (lamp-open X Y Z DB)
     m (min 1.0 (w 0 * (1 - w 1) + w 2))
     ; ..and buried where the open is round it: half the open's light, none of a room's
     [m (w 0 * w 1 * (1 - m))])
   ; ..each light's channel; the steady ones summed once with the ambient, so a frame adds
   ; only the lights that change
   dyn (filter (i \ two? (ls i 'how)) ^#ls) still (filter (i \ atom? (ls i 'how)) ^#ls)
   ; ..the lamps whose reach touches the mesh's box, the rest none
   LR (foldl (\ t l (pin t #t (map mesh-lamp-row (l 'lamps)))) {} ls)
   (ch pk i) (lamp-light (pk 'cols) (LR i))
   (daylit pk) (: c (pk 'cols) lt (sk 'lt) s (lt 'sun) X (c 0 + 0.05 * c 5) Y (c 1 + 0.05 * c 6) Z (c 2 + 0.05 * c 7)
     w (openness X Y Z) m (w 0) bo (w 1) o (m + 0.5 * bo)
     ; ..on a surface, the sun as high as it stands over each place, the eye's own light
     ; setting the frame's gain
     q (tablet? sf ? (sun-here sf sk (c 0) (c 1) (c 2)) [s (lt 'amb) (lt 'sunc) (lt 'sunk) (sk 'k)]) sl (q 0)
     a (o * (0.5 + 0.5 * c 6) * q 4) d (o * max 0.0 (c 5 * sl 0 + c 6 * sl 1 + c 7 * sl 2) * (q 3 * q 4))
     D ((1.0 - dark pk) * facing pk) K (1.0 - inks pts pk) _ (pin pk 'sun (tablet? sf || q 3 <= 0.0 ? () (map (j \ K * d * q 2 j) ^3))) (map (j \ K * (a * q 1 j + d * q 2 j + o * ls2 j + (1.0 - m - bo) * D * la j)) ^3))
   ; ..a dark room's faces and what faces into it, its doorways' sides too, none of the
   ; ambient: a corner a little way along its facing inside the room's box a wall's thickness over
   (inks ks pk) (? (atom? ks) 0.0 (: c (pk 'cols) X (c 0 + 0.1 * c 5) Y (c 1 + 0.1 * c 6) Z (c 2 + 0.1 * c 7) m 0.15
     (foldl (\ a b (max a ((b 0 0 - m < X) * (X < b 1 0 + m) * (b 0 1 - m < Y) * (Y < b 1 1 + m) * (b 0 2 - m < Z) * (Z < b 1 2 + m)))) (X * 0.0) ks)))
   (dark pk) (inks dks pk)
   ; ..the ambient by a face's facing, so planes part: all of it on a floor, three quarters on
   ; a wall across z, less across x, half on a ceiling
   (facing pk) (: c (pk 'cols) (0.75 + 0.25 * c 6 - 0.1 * c 5 * c 5))
   ; ..a moonlight's on what faces it, out of the dark rooms
   ml (peep lv 'moonlight ())
   (moonlit pk) (: c (pk 'cols) z (c 0 * 0.0) (? (tablet? ml) (: d (ml 'd) k ((1.0 - dark pk) * amax0 (c 5 * d 0 + c 6 * d 1 + c 7 * d 2)) (map (j \ k * ml 'c j) ^3)) [z z z]))
   (amax0 t) (t * (t > 0.0))
   ; ..and 'sun the sun's own of its base, () none
   (lit pk) (: b (lamp-lights (pk 'cols) (c+ (c+ amb (moonlit pk)) (tablet? sk && two? ob ? (daylit pk) (c+ (c* ((1.0 - dark pk) * facing pk) la) (c* 0.0 (pk 'cols 0 @ z [z z z]))))) (map LR still))
             {'base b 'chs (map (ch pk) dyn) 'sun (peep pk 'sun ()) 'moon (moonlit pk)})
   {'lit lit 'la la 'ob ob 'DB DB 'up up 'dyn dyn 'still still})
 ; a beam's pool's glass: what lies under it dimmed by as much as pool-dim toward the middle, along a
 ;   ramp of pool-n texels, and the beam's own light added, so the moon's light, and its shadows,
 ;   fade where the beam outshines it
 pool-n 64 pool-dim 0.8 pool-glow 0.24
 (pool-ramp _) (mesh-pic pool-n 4 (\ i _ (: t (1.0 - pool-dim * i / (pool-n - 1.0)) [t t t])))
 (scene lv dir was tk) (: ps (lv 'posters) (tick w p) (tk @ () () f (f w p))
   ; ..what the scenes before made, kept where it would be made the same, by a key saying
   ; all it was made of; and a number for each key, never another's. kept on from scene to
   ; scene, and begun again once it holds three times what one scene makes
   old (tablet? was ? (peep was 'memo {}) {}) fresh (!(tablet? was) || peep old 'made 0 > 3 * peep old 'size 1e9)
   memo (fresh ? {'v {} 'id {} 'n (peep old 'n 0) 'made 0} old) ov (memo 'v) oi (memo 'id)
   (kept k f) (: c (ov k) (? (two? c) <c (: v (f ()) (pin ov k [v], v))))
   (idof k) (: i (oi k) (i @ () (: j (memo 'n) (pins memo 'n (j + 1) 'made (memo 'made + 1), pin oi k j, j)) i))
   _ (burn lv kept tick)
   txs (textures lv) tt (map (t \ [(t 'name) (t 'w) (t 'h) (t 'm) (t 'lay)]) txs)
   ls (lights-of lv + map (ad-light lv txs tt) (lv 'ads) + map (spin-light lv txs) (lv 'spins)
       + map (orb-light txs) (filter (o \ peep o 'glow 0 = 1 && o 'at 1 > pocket-cut lv) (lv 'orbs)))
   ptex (map (p \ poster-tex (file-of dir p) (p 'at 3) (p 'at 4)) ps)
   (pm i) (poster-mesh lv (ps i) (#tt + i) (shape (ptex i 0) 1) (shape (ptex i 0) 0))
   ; ..what is buried or seen through the cells asked of the brushes out of any pocket
   bs (brushes-of lv) sf (surf-of lv) outer (filter (b \ b 'hi 1 > pocket-cut lv) bs) dp (deep-of lv outer sf) dks (lv 'darks) pts (lv 'pits)
   ; ..the world in chunks chunk-m square, so a frame draws only those in view, nearest first
   ; ..a lamp's mask is its room's or its car's, so a face a masked lamp reaches is kept by those too
   lps (catmap (l \ l 'lamps) ls) wk [(lv 'rooms) (vals (lv 'cars))]
   ; ..and the lamps' points as they were, so the faces an edit relit are known: those a
   ; point come or gone reaches, and all a masked one does once the masks' rooms move
   ti (idof tt) ap (lamp-pts lps) wi (idof wk) pks (foldl (\ t j (pin t j (idof (ap 'ks j)))) {} ^(ap 'n))
   ; ..the troffers' boxes, the ceiling's cut hanging on them as on the lamps; one come or gone
   ; recuts the faces round it
   tfb (map troffer-box (filter (s \ peep s 'troffer 0) (lv 'strips))) tft (foldl (\ t q (pin t #t q)) {} tfb)
   (tfe s k) (gem-tray [#tfb] (map (q \ 1.0 * q s k) tfb)) tfm (boxes-meeting #tfb (map (tfe 0) ^3) (map (tfe 1) ^3))
   otf (fresh || memo 'ti != ti ? () (memo 'tfb))
   (tf-hot a b) (: in (foldl (\ t q (pin t q 1)) {} b)
     (map (q \ [(map (k \ 0.5 * (q 0 k + q 1 k)) ^3) 0.8]) (filter (q \ peep in q 0 = 0) a)))
   pst (map (j \ [(pks j) (ap 'at j 0) (ap 'R j) (ap 'mk j)]) ^(ap 'n))
   ops (fresh || memo 'ti != ti ? () (memo 'pts)) owi (memo 'wi)
   pin1 (foldl (\ t q (pin t (q 0) 1)) {} pst) opin (foldl (\ t q (pin t (q 0) 1)) {} ops)
   hot (map (q \ [(q 1) (q 2)]) (filter (q \ peep opin (q 0) 0 = 0 || (q 3 && wi != owi)) pst + filter (q \ peep pin1 (q 0) 0 = 0 || (q 3 && wi != owi)) ops)
        + tf-hot tfb otf + tf-hot otf tfb)
   prev (fresh || memo 'ti != ti ? () (memo 'bstate))
   kp {'kept kept 'id idof 'reach (reach-of ap pks wi tft tfm) 'look (b \ [ti (vals (b 'skin)) (b 'lo 1)])
       'bkey (b \ idof [(b 'planes) (b 'air) (peep b 'open 0) (peep b 'sheer 0) (vals (b 'skin)) (peep b 'whole 0) (peep b 'sig 0)])
       'prev prev 'hot hot 'stash (pin memo 'bstate) 'tick tk}
   (on m k) [(mid3 (m 0)) m k]
   ds (lv 'decals) dps (filter (d \ !(sheet? d)) (lv 'drapes))
   ; ..a land's sheet only where it is still the ground: none where a later air brush has
   ; carved it open, asked only of the triangles inside one's box
   cv (filter (b \ b 'air = 1 && !(peep b 'sheer 0) && b 'land = ()) bs) ck (map (b \ [(b 'lo) (b 'hi)]) cv)
   ; ..and cut at the feet of the upright solids standing in it, and again foot-w out from
   ; them, so the light falls off from a wall the same way all along it
   sv (filter (b \ b 'air = 0 && b 'land = () && all (pl \ abs (pl 0 1) < 1e-9 || abs (pl 0 1) > 1.0 - 1e-9) (b 'planes)) bs)
   sk (map (b \ [(b 'lo) (b 'hi)]) sv) foot-w 0.4
   (tab l) (foldl (\ t x (pin t #t x)) {} l)
   (foot-cut m) (? (atom? sv) m
     (: n #(m 1) vs (tab (m 0)) ts (tab (m 1))
        (co k j) (gem-tray [n] (map (t \ 1.0 * vs (t j) k) (m 1)))
        mn (map (k \ min (co k 0) (min (co k 1) (co k 2))) ^3) mx (map (k \ max (co k 0) (max (co k 1) (co k 2))) ^3)
        hit (foldl (\ h j (: lo (sk j 0) hi (sk j 1)
                             I (iota ((mx 0 > lo 0 - foot-w) * (mn 0 < hi 0 + foot-w) * (mx 2 > lo 2 - foot-w) * (mn 2 < hi 2 + foot-w)
                                      * (mx 1 + 0.05 > lo 1) * (mn 1 < hi 1)))
                             (foldl (\ h i (pin h i (j . peep h i ()))) h (map I ^#I))))
                   {} ^#sv)
        (mix a b t) (map (k \ a k + t * (b k - a k)) ^#a)
        (sd pl o v) (pl 0 0 * v 0 + pl 0 1 * v 1 + pl 0 2 * v 2 - pl 1 - o)
        ; ..a polygon parted by a plane o past pl: [in out]
        (split pl o P) (: k #P
          (edge a2 i) (: a (P i) b (P ((i + 1) % k)) sa (sd pl o a) sb (sd pl o b)
            ins (sa <= 0.0 ? (a . a2 0) (a2 0)) outs (sa >= 0.0 ? (a . a2 1) (a2 1))
            ((sa < 0.0 && sb > 0.0) || (sa > 0.0 && sb < 0.0) ? (: x (mix a b (sa / (sa - sb))) [(x . ins) (x . outs)]) [ins outs]))
          r (foldl edge [() ()] ^k)
          [(rev (r 0)) (rev (r 1))])
        ; ..parted by a solid's sides o out: [the pieces outside, the piece within]
        (cut-by b o P) (foldl (\ a pl (: rem (a 1) (#rem < 3 ? a (: q (split pl o rem) [(#(q 1) >= 3 ? (q 1 . a 0) (a 0)) (q 0)]))))
                              [() P] (filter (pl \ abs (pl 0 1) < 1e-9) (b 'planes)))
        ; ..a piece [poly under] by a solid: its band and what is under it
        (pieces b pc) (: r1 (cut-by b foot-w (pc 0)) o1 (map (p \ [p (pc 1)]) (r1 0))
          (#(r1 1) < 3 ? o1 (: r2 (cut-by b 0.0 (r1 1)) (o1 + map (p \ [p (pc 1)]) (r2 0) + (#(r2 1) >= 3 ? [[(r2 1) 1]] ())))))
        ks (sort (keys hit)) st (tab sv)
        res (catmap (i \ (: t (ts i) pcs (foldl (\ a j (catmap (pieces (st j)) a)) [[[(vs (t 0)) (vs (t 1)) (vs (t 2))] 0]] (rev (hit i)))
                            (map (pc \ [(pc 0) (t 3)]) pcs)))
                    ks)
        ; ..and every edge, the pieces' and the whole triangles' beside them, taking the corners
        ; the cuts laid on it, so none meets a corner mid-edge: bent round a surface, such an
        ; edge's middle would stay a chord where the corner's goes out on the curve, the sky
        ; showing between
        (cell p) ((floor (p 0 / 2.0) + 4096) * 8192 + floor (p 2 / 2.0) + 4096)
        ; ..one by a wrapping surface's seam laid on its far side too, where the same edge is
        wr (tablet? sf ? [(sf 'lx) 0.0 (sf 'lz)] ())
        (moved p k s) (map (j \ j = k ? (p j + s) (p j)) ^#p)
        (twins p) (p . (atom? wr ? () (catmap (k \ (? (p k < 2.0) [(moved p k (wr k))] (wr k - 2.0 < p k) [(moved p k -(wr k))] ())) [0 2])))
        cs (foldl (\ g p (: c (cell p) (pin g c (p . peep g c ())))) {} (catmap twins (catmap (q \ q 0) res)))
        (near a b) (: lo (cell [(min (a 0) (b 0)) 0.0 (min (a 2) (b 2))]) hi (cell [(max (a 0) (b 0)) 0.0 (max (a 2) (b 2))])
                      (catmap (i \ catmap (j \ peep cs (lo + i * 8192 + j) ()) ^(hi % 8192 - lo % 8192 + 1)) ^(hi // 8192 - lo // 8192 + 1)))
        (on-edge a b) (: d (map (k \ b k - a k) ^3) L (dot d d)
                        ps (catmap (p \ (: t (dot (map (k \ p k - a k) ^3) d / L) e (map (k \ a k + t * d k - p k) ^3)
                                          (1e-6 < t && t < 1.0 - 1e-6 && dot e e < 1e-10 ? [[t p]] ()))) (near a b))
                        (map (q \ q 1) (foldl (a \ q \ (two? a && q 0 - <a 0 < 1e-9 ? a (q . a))) () (sortby (x \ y \ x 0 <= y 0) ps) @ l (rev l))))
        (whole P) (: k #P (catmap (i \ (P i . on-edge (P i) (P ((i + 1) % k)))) ^k))
        un (map (i \ (: t (ts i) Q (whole [(vs (t 0)) (vs (t 1)) (vs (t 2))]) [i Q])) (filter (i \ peep hit i () = ()) ^n))
        ps (map (q \ [(whole (q 0)) (q 1)]) res + map (u \ [(u 1) (ts (u 0) 3)]) (filter (u \ #(u 1) > 3) un))
        tr (foldl (\ a q (: b (a 0) k #(q 0) [(b + k) (a 1 + map (j \ [b (b + j + 1) (b + j + 2) (q 1)]) ^(k - 2))])) [#(m 0) ()] ps)
        (mesh (m 0 + catmap (q \ q 0) ps) (map (u \ ts (u 0)) (filter (u \ #(u 1) = 3) un) + tr 1))))
   (ground-cut m0 d) (: m (peep d 'land 0 ? (foot-cut m0) m0) (? (!(peep d 'land 0) || atom? cv) m
     (: P (map (k \ gem-tray [#(m 0)] (map (v \ 1.0 * v k) (m 0))) ^3) n #(m 1) ts (tab (m 1))
        (mid k) (gem-tray [n] (map (t \ (P k (t 0) + P k (t 1) + P k (t 2)) / 3.0) (m 1)))
        X (mid 0) Y (mid 1 - 0.05) Z (mid 2)
        I (iota (foldl (\ a b (a + (b 'lo 0 < X) * (X < b 'hi 0) * (b 'lo 1 < Y) * (Y < b 'hi 1) * (b 'lo 2 < Z) * (Z < b 'hi 2))) (X * 0) cv > 0))
        gone (foldl (\ t j (: i (I j) (brush-medium bs [(X i) (Y i) (Z i)] @ 1 (pin t i 1) t))) {} ^#I)
        (mesh (m 0) (map ts (filter (i \ peep gone i 0 = 0) ^n))))))
   (made k f) (: ky (idof [k ti]) [(kept ['mesh ky] f) ky])
   more (map (i \ (: m (made ['poster (vals (ps i)) i (shape (ptex i 0))] (_ \ pm i)) (on (m 0) (m 1)))) ^#ps
         + map (d \ (: _ (tick 'decals ()) m (made ['decal (vals d)] (_ \ decal-mesh d tt)) (on (m 0) (m 1)))) ds
         + map (d \ (: m (made ['drape (vals d) (peep d 'land 0 ? [ck sk] ())] (_ \ ground-cut (drape-mesh d tt) d)) (on (m 0) (m 1)))) dps
         + map (s \ (: m (made ['bar (vals s)] (_ \ strip-bar s)) (on (m 0) (m 1)))) (filter (s \ peep s 'unlit 0) (lv 'strips))
         + map (s \ (: m (made ['frame (vals s)] (_ \ troffer-frame s)) (on (m 0) (m 1)))) (filter (s \ peep s 'troffer 0) (lv 'strips))
         + map (o \ (: m (made ['tree (map o (sort (filter (k \ k != 'grown) (keys o))))] (_ \ (: i (tix tt (o 'tex)) (mesh-move (tree-mesh o i (tt i 3 / tt i 1)) (o 'at) 0.0)))) (on (m 0) (m 1)))) (lv 'trees))
   ; ..the sky at the level's hour, and the light it and the lamps lay on a mesh
   sk (sky-on sf lv (sky-of lv)) L (scene-light lv sf sk bs ls) la (L 'la) ob (L 'ob) DB (L 'DB) up (L 'up)
   dyn (L 'dyn) still (L 'still) lit (L 'lit)
   cks (map (c \ [(c 0) (kept ['pack (c 0)] (c 1))])
            (chunks-kept bs [cell-top lamp-cell (coarse? lps tft tfm (tablet? sk && two? ob && up ? DB ()))] (look tt) chunk-m more kp))
   _ (pins memo 'pts pst 'wi wi 'ti ti 'tfb tfb, fresh ? (pin memo 'size (memo 'made)))
   drs (map (d \ kept ['door (vals d) tt] (_ \ mesh-pack (door-mesh d tt))) (lv 'doors))
   ; ..a car lit where it stands, and by its own lamp, which goes with it
   ; ..a chunk's light kept by what lights it: the lights that reach its box, in their places
   ; ..a light as a key says it, its masks left to wk
   lfs (map (l \ [(map (lp \ [(lp 'at) (lp 'n) (lp 'c) (lp 'r) (lp 'soft) (lp 'wrap)]) (l 'lamps)) (vals (l 'how))]) ls) gk [la ob dks pts (vals (lv 'sky)) dyn still wk (tablet? sf ? [(vals (lv 'surface)) (vals (lv 'start))] ())]
   ; ..the lights reaching a box, weighed all at once by their lamps' points
   lq (catmap (i \ catmap (lp \ map (p \ [p (lp 'r) i]) (lp 'at)) (ls i 'lamps)) ^#ls) nq #lq
   (qcol f) (gem-tray [nq] (map (q \ 1.0 * f q) lq)) QP (map (k \ qcol (q \ q 0 k)) ^3) QR (qcol (q \ q 1))
   QL (foldl (\ t q (pin t #t (q 2))) {} lq) LF (foldl (\ t f (pin t #t (idof f))) {} lfs) gi (idof gk)
   (litk lo hi) (? (nq = 0) [gi]
     (: (out k) (: P (QP k) (max 0.0 (max (lo k - P) (P - hi k)))) dx (out 0) dy (out 1) dz (out 2)
        I (iota (2 dx + 2 dy + 2 dz < 2 QR)) hit (foldl (\ t j (pin t (QL (I j)) 1)) {} ^#I)
        [gi (map LF (sort (keys hit)))]))
   (litk-of pk) (litk (map (amin * pk 'cols) ^3) (map (amax * pk 'cols) ^3))
   ; ..a packed mesh's light, kept by what made it, k, and what lights its box
   (lit-of k pk) (: lo (map (amin * pk 'cols) ^3) hi (map (amax * pk 'cols) ^3) (kept ['lit k (litk lo hi)] (_ \ lit pk)))
   ; ..a door opened by hand lit where it stands wide open, either way, each [pk lit]
   (swung-lit i) (: d (lv 'doors i)
     (d 'hand @ 1 (map (w \ (: pk (swung-pk (drs i) d (w * swing-wide)) [pk (lit-of ['door-open (vals d) tt w] pk)])) [1.0 -1.0]) ()))
   (clit lp pk k) (: l (lit-of k pk) {'base (c+ (l 'base) (mesh-lamp pk lp)) 'chs (l 'chs)})
   cars (map (c \ (: _ (tick 'cars ()) ck [(vals c) tt] b (kept ['car ck] (_ \ mesh-pack (car-mesh c tt))) d (kept ['car-door ck] (_ \ map (e \ mesh-pack (car-leaf c tt e)) [-1.0 1.0])) dp (kept ['car-dpane ck] (_ \ map (e \ mesh-pack (car-leaf-pane c tt e)) [-1.0 1.0])) pn (kept ['car-pane ck] (_ \ mesh-pack (car-pane c tt))) lp (car-lamp c)
                     {'body b 'body-lit (kept ['car-lit ck (litk-of b)] (_ \ clit lp b ['car ck]))
                      'door d 'door-lit (map (j \ kept ['car-door-lit ck j (litk-of (d j))] (_ \ clit lp (d j) ['car-door ck j])) ^2)
                      'dpane dp 'dpane-lit (map (j \ kept ['car-dpane-lit ck j (litk-of (dp j))] (_ \ clit lp (dp j) ['car-dpane ck j])) ^2)
                      'pane pn 'pane-lit (kept ['car-pane-lit ck (litk-of pn)] (_ \ clit lp pn ['car-pane ck]))
                      'props (two? (c 'props) ? (: q (kept ['car-props ck] (_ \ props-mesh c tt))
                                                    {'pk q 'lit (kept ['car-props-lit ck (litk-of q)] (_ \ clit lp q ['car-props ck]))}) ())
                      'bar (kept ['car-bar ck] (_ \ mesh-pack (car-bar c)))}))
             (lv 'cars))
   lifts (map (c \ (: (pack j f) (: k ['lift j (vals c) tt] pk (kept k (_ \ mesh-pack (f c tt))) {'pk pk 'lit (lit-of k pk)})
                     (pins (pack 'body lift-mesh) 'leaves (map (q \ pack ['leaf q] (\ c tt (lift-leaf c tt q))) lift-leaves) 'fix (pack 'fix lift-tether))))
              (lv 'lifts))
   gates (map (g \ (: k ['gate (vals g) tt] pk (kept k (_ \ mesh-pack (gate-mesh g tt))) {'pk pk 'lit (lit-of k pk)})) (lv 'gates))
   fences ((catmap (f \ map (i \ (: k ['fence (vals f) i tt] pk (kept k (_ \ mesh-pack (fence-mesh f i tt))) (balled {'pk pk 'lit (lit-of k pk)})))
                             ^(#(f 'pts) - 1))
                     (lv 'fences))
           + map (d \ (: k ['casing (vals d) tt] pk (kept k (_ \ mesh-pack (casing-mesh d tt))) (balled {'pk pk 'lit (lit-of k pk)})))
                 (filter cased? (lv 'doors)))
   vines (filter tablet? (map (i \ (: t (lv 'trees i)
                                      (t 'vine = 1 ? (: k ['vine (vals t)] q (kept k (_ \ (: m (vine-mesh t) [(mesh-pack (m 0)) (gem-tray [#(m 1)] (m 1))])))
                                                       (balled {'pk (q 0) 'ts (q 1) 'end (amax (q 1)) 'tree i 'lit (lit-of k (q 0))}))
                                         ())))
                             ^#(lv 'trees)))
   (celled outer dp sf (\ k f (kept [k (vals (lv 'surface))] f)) (bent-scene sf {'motes (map motes-of (lv 'gravs))
    'panes (map (p \ (: k ['pane (vals p) tt] pk (kept k (_ \ mesh-pack (pane-mesh p tt))) {'pk pk 'lit (lit-of k pk)})) (lv 'panes))
    'sheets (map (d \ (: k ['sheet (vals d) tt] pk (kept k (_ \ mesh-pack (drape-mesh d tt))) t (tt (tix tt (d 'tex)))
                       {'pk pk 'lit (lit-of k pk) 'seen (peep d 'seen 0) 'flow (map (j \ t 1 / t 3 * d 'flow j) ^2) 'wh [(t 1) (t 2)]}))
                 (filter sheet? (lv 'drapes)))
    'chunks (map (c \ (: _ (tick 'light ()) pk (c 1) lo (map (amin * pk 'cols) ^3) hi (map (amax * pk 'cols) ^3)
                          {'pk pk 'lit (kept ['lit (idof (c 0)) (litk lo hi)] (_ \ lit pk)) 'lo lo 'hi hi 'mid (map (k \ 0.5 * (lo k + hi k)) ^3)
                           'deep (hi 1 > pocket-cut lv && (dp 'deep?) lo hi) 'rad (0.5 * sqrt (net (map (k \ sq (hi k - lo k)) ^3)))})) cks)
    'doors drs 'doors-lit (map (i \ lit-of ['door (vals (lv 'doors i)) tt] (drs i)) ^#drs) 'doors-swung (map swung-lit ^#drs) 'cars cars 'lifts lifts 'gates gates 'fences fences 'vines vines 'lights ls 'dyn dyn 'brushes bs 'sky sk 'open ob
    'ball (two? (lv 'balls) ? (ball-mesh ()) ()) 'roller-c (lv 'roller @ () () o (o 'c)) 'roller (lv 'roller @ () () o (roller-mesh (o 'r) (o 'c @ c (: y (0.2126 * c 0 + 0.7152 * c 1 + 0.0722 * c 2) [y y y])))) 'wisp (two? (lv 'wisps) ? (wisp-mesh ()) ()) 'lit lit
    'plushes (map (u \ (: f (file-of dir u) (kept ['plush (u 'toy) f (stamp f)] (_ \ plush-of (u 'toy) f)))) (lv 'plushes))
    'spins (map (s \ spin-mesh s tt) (lv 'spins))
    'heralds (map (h \ (: i (tix tt (h 'tex)) [i (tt i 1) (tt i 2)])) (lv 'heralds))
    'orbs (map (o \ (: k ['orb (o 'at) (o 'r) (o 'tex) (o 'turns) (o 'coarse) (peep o 'in 0) tt] pk (kept k (_ \ mesh-pack (orb-mesh o tt)))
                       {'pk pk 'lit (lit-of k pk) 'round (2.0 * tt (tix tt (o 'tex)) 1)}))
               (lv 'orbs))
    'texs (map (t \ kept ['tex (t 'w) (t 'h) (t 'layers)] (_ \ swatch (t 'w) (t 'h) (t 'layers))) txs + ptex + (lv 'beam = () ? () [(pool-ramp ())])) 'feeds (feeds-of lv tt)
    'memo memo 'surf sf 'deep-g (dp 'g) 'ports (dp 'ports)})))
 ; --- the scenes kept: a level's first scene, stowed and zstd-packed, rides
 ;     <nest>/cache/lore/<sha256>.scene, keyed by the binary's bytes, the level as read and the
 ;     bytes of the files it names; only where a nest is, never making one. a cache that fails
 ;     is a scene made again ---
 (scene-files lv dir) (filter string? (map (file-of dir) (lv 'posters + lv 'plushes)))
 (dir? p) (stat p @ s (two? s && s 2 & 61440 = 16384))
 (dotted f e) (#f @ n (#e < n && snip f (n - #e) n = e))
 (scene-dir _) (: n (nest ()) d (n + "/cache/lore/")
   (dir? n && map (s \ mkdir s 493) [(n + "/cache") d], dir? d && d))
 ; ..written beside, then renamed onto, so no reader meets a torn one
 (scene-put f bs) (: t "\(f).\(getpid ())" q (open t "w")
   (hot? q ? (say q bs, close q), hot? q && (stat t @ s (two? s && s 0 = #bs)) && !(rename t f) ? () (unlink t), ()))
 ; ..what makes a scene, by its source as the binary carries it, so another build of the same
 ; makers finds the scenes the last one kept; one with no source, its own bytes
 scene-by (map (n \ "src/apps/lore/\(n).l") ['bough 'brush 'grove 'mesh 'neon 'sky 'starmap 'swatch 'toys 'vec 'view 'world]
           + ["src/apps/stow.l"] + map (n \ "src/love/\(n).c") ['air 'lamp 'poly 'raster 'swatch])
 (scene-made get) (: rs (map (f \ get f @ r (two? r ? [f <>r] ())) scene-by)
   (all two? rs && sha256 (cats (map (q \ "\(q 0) \(#(q 1))\n\(q 1)") rs))))
 ; ..memoized under the binary's stat
 (scene-id d) (: x (selfpath 0) st (string? x && stat x) k (two? st && sha256 "lore-cid 2\n\(x)\n\(show st)")
   f "\(d)\(k).cid" r (string? k && uread f)
   (two? r && #(<>r) = 64 ? (utime f (clock ()), <>r)
      (string? k && (scene-made (f \ uread ("/love/" + f)) @ m (string? m ? m (uread x @ b (two? b ? sha256 <>b)))
                     @ h (string? h ? (scene-put f h, h))))))
 ; ..the level by its stowed bytes, for show takes seconds over a big one, less where it is come
 ; to, but on a surface, whose sun stands over the start
 (scene-of lv) (tablet? (peep lv 'surface ()) ? lv (foldl (\ t k (pin t k (lv k))) {} (filter (!= 'start) (keys lv))))
 (scene-key d lv dir) (scene-id d @ id
   (string? id && sha256 (cats (["lore-scene 3\n" id "\n" (stow-canon (scene-of lv) @ b (string? b ? b (show lv))) "\n"]
                                + map (f \ uread f @ r "\(f)\n\(two? r ? <>r "")\n") (scene-files lv dir)))))
 ; ..bounded by bytes, 1 GB or a tenth of what would be free with them gone, ordered by use,
 ; the touch on a hit; the newest stays whatever its size. fr the bytes free, () unknown
 (scene-bound fr used) (fr = () ? 1073741824 (min 1073741824 ((fr + used) // 10)))
 (scene-free d) (statfs d @ s (two? s ? (s 0 * s 3) ()))
 (scene-sweep d fr) (: (kept e) (sortby (a \ b \ <b <= <a) (foldl (\ a f (stat (d + f) @ st (dotted f e && two? st ? ([(st 1) (st 0) f] . a) a))) () (readdir d)))
   (old es most cost) (: (go l k) (two? l ? (: n (k + cost (<l 1)) _ (k > 0 && most < n && unlink (d + <l 2)) (go >l n)) 0) (go es 0))
   es (kept ".scene")
   (old es (scene-bound fr (foldl (+) 0 (map (e \ e 1) es))) (n \ n), old (kept ".cid") 64 (_ \ 1)))
 ; ..read back, its light made again of what it keeps and its memo spent, so the next scene
 ; begins one; else the stage it failed at, a string
 (scene-got f lv) (: r (uread f) u (two? r ? (zstd-unpack <>r)) sc (two? u ? (unstow <>u))
   (? (!(two? r)) "none kept" (!(two? u)) "unpacking" (!(tablet? sc)) "unstowing"
      (: sf (surf-of lv) (utime f (clock ()),
         pins sc 'surf sf 'memo {'n 0 'made 1 'size 0} 'lit (scene-light lv sf (sc 'sky) (sc 'brushes) (sc 'lights) 'lit)))))
 ; ..which level came, kept or made, and why not kept, in a phone's log
 (scene-said lv k got hit) (string? (getenv "LOVE_DROID")
   ? (cite 'said 'said "lore: the scene of \(lv 'name): \(hit ? "kept" "made, \(!(string? k) ? "no nest" (string? got) ? got "no burnt")")") ())
 ; ..and what growing the trees pinned into the level, kept beside it and pinned back on a hit:
 ; the brushes it added, the pits and embers, each tree's plane, trunk and shade
 (burnt lv n0) {'bs (drop n0 (lv 'brushes)) 'pits (lv 'pits) 'embers (lv 'embers)
                'trees (map (o \ [(o 'pl) (o 'trunk) (peep o 'shade ())]) (lv 'trees))}
 (unburn lv b) (: ts (lv 'trees)
   _ (each ^#ts (i \ (: o (ts i) q (b 'trees i) (pins o 'pl (q 0) 'trunk (q 1), atom? (q 2) || pin o 'shade (q 2)))))
   (pins lv 'grown 1 'brushes (lv 'brushes + b 'bs) 'pits (b 'pits) 'embers (b 'embers)))
 ; ..a kept scene's art painted again, thrown anew each run as the level's art is
 (arted lv sc) (: txs (textures lv) ts (sc 'texs) (art? t) (any (q \ two? q && <q = 'art) (t 'layers))
   (pin sc 'texs (map (i \ i < #txs && art? (txs i) ? (swatch (txs i 'w) (txs i 'h) (txs i 'layers)) (ts i)) ^#ts)))
 (scene-kept lv dir tk) (: d (scene-dir ()) k (string? d && scene-key d lv dir) f "\(d)\(k).scene" got (string? k && scene-got f lv)
   n0 #(lv 'brushes) hit (tablet? got && tablet? (got 'burnt) && got) _ (scene-said lv k got (tablet? hit))
   (tablet? hit ? (: _ (peep lv 'grown 0 || unburn lv (hit 'burnt)) (arted lv hit))
      (scene lv dir () tk @ sc
        (: _ (pin sc 'burnt (burnt lv n0))
          (string? k && (stow (foldl (\ t q (q @ 'memo t 'lit t 'surf t (pin t q (sc q)))) {} (keys sc)) @ b
                          (string? b && (scene-put f (zstd-pack b 3), scene-sweep d (scene-free d)))),
           sc)))))
 ; --- a surface: the level's own x y z laid round a shape, x and z along it wrapping at lx
 ;     and lz, y up off it. 'at its place in the world, scalars or trays; 'axes its right,
 ;     up and ahead there, unit; 'per how far along x and z a metre walked there goes;
 ;     'bend how it curves away down along x and along z, the one over its radius; 'chart
;     a place in the world back in the level's own ---
 (surf-of lv) (lv 'surface @ () () s (pocketed lv (s 'shape @ 'torus (torus (s 'lx) (s 'lz)) 'plane (plane (s 'lx) (s 'lz)))))
 ; ..and a pocket on it: under 'cut its parts' own x y z, sunk d and d along z, laid flat
 ; standing straight up off the surface from its place, round it the surface's; 'into a place
 ; on the surface the pocket's there, 'out back, 'base the surface alone
 (pocket-cut lv) (lv 'pocket @ () -1e9 p (-0.5 * p 'd))
 (pocketed lv sf) (lv 'pocket @ () sf
   p (: x0 (p 'at 0) z0 (p 'at 1) D (p 'd) cut (-0.5 * D) A (sf 'at x0 0.0 z0) B (sf 'axes x0 0.0 z0)
        (flat x y z) (map (k \ A k + (x - x0) * B 0 k + (y + D) * B 1 k + (z + D - z0) * B 2 k) ^3)
        (mix y a b) (: m (y < cut) (two? a ? (map (k \ mix y (a k) (b k)) ^#a) (b + m * (a - b))))
        (own q) (: d (c- q A) [(x0 + dot d (B 0)) (dot d (B 1) - D) (z0 - D + dot d (B 2))])
        ; ..a place in the world back in the pocket where its parts' boxes hold it
        bx (filter two? (map (b \ (: q (peep b 'shape {} 'box) (two? q && q 1 1 < cut ? q ()))) (lv 'brushes)))
        lo (foldl (\ a q (map (k \ min (a k) (q 0 k)) ^3)) [1e9 1e9 1e9] bx) hi (foldl (\ a q (map (k \ max (a k) (q 1 k)) ^3)) [-1e9 -1e9 -1e9] bx)
        (held? l) (all (k \ lo k <= l k && l k <= hi k) ^3)
        (pins (foldl (\ t k (pin t k (sf k))) {} (keys sf))
              'at (\ x y z (mix y (flat x y z) (sf 'at x y z))) 'axes (\ x y z (mix y B (sf 'axes x y z)))
              'per (\ x y z (mix y [1.0 1.0] (sf 'per x y z))) 'bend (\ x y z (mix y [0.0 0.0] (sf 'bend x y z)))
              'chart (\ q (: l (own q) (held? l ? l (sf 'chart q))))
              'cut cut 'into (\ x y z (own (sf 'at x y z))) 'out (\ x y z (sf 'chart (flat x y z))) 'base sf)))
 ; ..round a ring's tube: x round the ring, z round the tube from its inside, the outside
 ; halfway round, y off it
 (torus lx lz) (: R (lx / tau) r (lz / tau)
   {'lx lx 'lz lz
    'at (\ x y z (: t (x / R) f (z / r - pi) q (r + y) c (R + q * cos f) [(c * cos t) (q * sin f) (c * sin t)]))
    'axes (\ x y z (: t (x / R) f (z / r - pi) ct (cos t) st (sin t) cf (cos f) sn (sin f)
                     [[-st 0.0 ct] [(cf * ct) sn (cf * st)] [-(sn * ct) cf -(sn * st)]]))
    'per (\ x y z [(R / (R + (r + y) * cos (z / r - pi))) (r / (r + y))])
    'bend (\ x y z (: c (cos (z / r - pi)) [(c / (R + (r + y) * c)) (1.0 / (r + y))]))
    'chart (\ p (: t (atan2 (p 2) (p 0)) q (sqrt (2 (p 0) + 2 (p 2)) - R) f (atan2 (p 1) q) x (t * R) z ((f + pi) * r)
                  [(x < 0.0 ? (x + lx) x) (sqrt (2 q + 2 (p 1)) - r) (z < 0.0 ? (z + lz) z)]))})
 ; ..or flat, only wrapping
 (plane lx lz) {'lx lx 'lz lz 'at (\ x y z [x y z]) 'axes (\ x y z [[1.0 0.0 0.0] [0.0 1.0 0.0] [0.0 0.0 1.0]]) 'per (\ x y z [1.0 1.0])
                'bend (\ x y z [0.0 0.0]) 'chart (\ p p)}
 ; ..a packed mesh laid on it, and a frame's [verts tris], 8 a vertex
 (bent sf pk) (: c (pk 'cols) {'n (pk 'n) 'tris (pk 'tris) 'cols (sf 'at (c 0) (c 1) (c 2) + drop 3 c)})
 (bent-tris sf b) (: w (wide? b ? 11 8) v (b 0) i (iota (#v // w) * w) (g k) (v (i + k)) p (sf 'at (g 0) (g 1) (g 2))
   ([(foldl (\ u k (pin u (i + k) (p k))) (v + 0.0) ^3) (b 1)] + drop 2 b))
 ; ..the scene's still meshes laid on it once, each chunk's ball where it is laid, and the
 ; lights' fittings
 (balled q) (: c (q 'pk 'cols) lo (map (amin * c) ^3) hi (map (amax * c) ^3)
   (pins q 'mid (map (k \ 0.5 * (lo k + hi k)) ^3) 'rad (0.5 * sqrt (net (map (k \ sq (hi k - lo k)) ^3)))))
 (bent-scene sf sc) (? !(tablet? sf) sc
   (: (b q) (pin q 'pk (bent sf (q 'pk)))
      (fit l k) (map (q \ [(bent sf (q 0)) (q 1)]) (l k))
      (pins sc 'chunks (map (balled * b) (sc 'chunks)) 'fences (map (balled * b) (sc 'fences)) 'vines (map (balled * b) (sc 'vines)) 'panes (map b (sc 'panes)) 'sheets (map b (sc 'sheets))
               'lights (map (l \ pins l 'shine (fit l 'shine) 'glow (fit l 'glow)) (sc 'lights)))))
 ; ..the eye's view laid on it: the same view of the level's own, turned and moved there
 (bent-view sf v) (: e (v 'e) B (sf 'axes (e 0) (e 1) (e 2)) (tw a) (map (j \ a 0 * B 0 j + a 1 * B 1 j + a 2 * B 2 j) ^3)
   (mesh-aim (v 'w) (v 'h) (sf 'at (e 0) (e 1) (e 2)) (tw (v 'r)) (tw (v 'u)) (tw (v 'f)) (v 'fov) (v 'near) (v 'far)))
 ; ..a step there, as far along x and z as a metre goes; and a body past an end, round again
 (surf-step st d) (st 'sc 'surf @ () d sf (: k (sf 'per (st 'px) (st 'py - eye-h) (st 'pz)) [(k 0 * d 0) (k 1 * d 1)]))
 (surf-wrap! st) (st 'sc 'surf @ () st
   sf (: (m v l) (v - l * floor (v / l)) (st 'py < peep sf 'cut -1e9 ? st (pins st 'px (m (st 'px) (sf 'lx)) 'pz (m (st 'pz) (sf 'lz))))))
 ; ..the level's sky on it: its sun and stars fixed in the world, as the start sees them,
 ; and the sky's light by how high the sun stands, 64 steps from straight under to over
 (sky-on sf lv sk) (? !(tablet? sf && tablet? sk) sk
   (: s (lv 'start) B (sf 'axes (s 'at 0) (s 'y) (s 'at 1)) (world v) (map (j \ v 0 * B 0 j + v 1 * B 1 j + v 2 * B 2 j) ^3)
      ss (sk 'ss) n 64 ls (map (i \ (: y (2.0 * i / n - 1.0) (sky-light [0.0 y (sqrt (max 0.0 (1.0 - 2 y)))] (sk 'wx) (sk 'sim)))) ^(n + 1))
      (col f) (gem-tray [(n + 1)] (map f ls))
      (pins sk 'sw (world (sk 'lt 'sun)) 'ws (world [(ss 'x) (ss 'y) (ss 'z)])
               'by {'n n 'amb (map (j \ col (l \ l 'amb j)) ^3) 'sunc (map (j \ col (l \ l 'sunc j)) ^3) 'sunk (col (l \ l 'sunk))})))
 ; ..a world direction as the surface's x y z at x y z have it
 (here sf x y z v) (: B (sf 'axes x y z) (map (k \ v 0 * B k 0 + v 1 * B k 1 + v 2 * B k 2) ^3))
 ; ..the sun over places x y z (trays): [its way, the ambient, the sun's colour, its share,
 ; the gain], the gain left to the frame
 (sun-here sf sk x y z) (: sl (here sf x y z (sk 'sw)) t (sk 'by) n (t 'n) u ((sl 1 + 1.0) * n / 2.0)
   i (min (max (floor u) 0) (n - 1)) f (u - i) (at T) (peep T i 0.0 * (1.0 - f) + peep T (i + 1) 0.0 * f)
   [sl (map at (t 'amb)) (map at (t 'sunc)) (at (t 'sunk)) 1.0])
 ; ..and the sky the eye at e sees: the sun and the stars as they stand over it, every star
 ; lit all round, the ground hiding those it covers, and the sun's light as high as it stands
 ; over the ground's edge that way, the ground falling away by its bend; its disc where it is
 (sky-here sf sk e) (? !(tablet? sf && tablet? sk) sk
   (: x (e 0) y (e 1) z (e 2) s (here sf x y z (sk 'sw)) ss (sk 'ss) w (here sf x y z (sk 'ws))
      h (sqrt (2 (s 0) + 2 (s 2))) b (sf 'bend x (y - eye-h) z)
      k (h < 1e-6 ? 0.0 ((b 0 * s 0 * s 0 + b 1 * s 2 * s 2) / (2 h)))
      c (1.0 / (1.0 + eye-h * max 0.0 k)) dip (atan2 (sqrt (1.0 - 2 c)) c) a (atan2 (s 1) h + dip)
      up (h < 1e-6 ? s [(cos a * s 0 / h) (sin a) (cos a * s 2 / h)])
      ; ..its clouds fixed in the world as the sun and stars are, the eye's axes their turn
      cs (sky-orb-cloud (sk 'wx) (sk 'sw) (sk 'sim))
      lt (pins (sky-lit up (sk 'wx) (sk 'sim) cs) 'sun s 'turn (sf 'axes x y z))
      {'lt lt 'wx (sk 'wx) 'sim (sk 'sim) 'k (0.75 * lt 'expo)
       'ss (pins (foldl (\ t k (pin t k (ss k))) {} (keys ss)) 'x (w 0) 'y (w 1) 'z (w 2) 'b (ss 'b0))}))
 ; --- a grav shaft's motes: each a speck of three crossed squares, both ways round, a glow;
 ;     its own height, speed, and turn about the middle, from its number ---
 (hash01 i) (: h (sin (i * 12.9898 + 78.233) * 43758.5453) (h - floor h))
 mote-s 0.03
 (motes-of g) (: s mote-s o 0.0 n grav-n
   cs [[-s -s o] [s -s o] [s s o] [-s s o]
       [o -s -s] [o -s s] [o s s] [o s -s]
       [-s o -s] [s o -s] [s o s] [-s o s]] I (iota n) lo (g 'lo) hi (g 'hi) R (0.4 * min (hi 0 - lo 0) (hi 2 - lo 2))
   (r k) (gem-tray [n] (map (i \ hash01 (i + 101 * k)) ^n))
   C (iota (12 * n)) ci (C // n)
   (cor k) (gem-tray [12] (map (c \ c k) cs) ci)
   ts (catmap (q \ (: (v c) ((4 * q + c) * n) (catmap (i \ [[(v 0 + i) (v 1 + i) (v 2 + i) -2] [(v 0 + i) (v 2 + i) (v 1 + i) -2]
                                                                     [(v 0 + i) (v 2 + i) (v 3 + i) -2] [(v 0 + i) (v 3 + i) (v 2 + i) -2]]) ^n))) ^3)
   {'x (0.5 * (lo 0 + hi 0)) 'z (0.5 * (lo 2 + hi 2)) 'y0 (lo 1) 'H (hi 1 + 2.8 - lo 1) 'up (g 'dir @ 'up 1.0 -1.0)
    'h (r 0) 'rad (R * sqrt (r 1)) 'a (tau * r 2) 'sp (0.6 + 0.8 * r 3) 'w (0.3 + 0.6 * r 4)
    'ix (C % n) 'ox (cor 0) 'oy (cor 1) 'oz (cor 2) 'tris (star-tray [(4 * #ts)] (cats ts))})
 ; ..where they have got to at mt: [verts tris], brightest midway along the shaft
 (motes-at m mt) (: u (m 'h + m 'up * m 'sp * grav-v * mt / m 'H) f (u - floor u)
   an (m 'a + m 'w * mt) X (m 'x + m 'rad * cos an) Z (m 'z + m 'rad * sin an) Y (m 'y0 + m 'H * f)
   b (0.9 * sin (pi * f)) ix (m 'ix) (g t) (t ix) B (g b)
   [(lace [(g X + m 'ox) (g Y + m 'oy) (g Z + m 'oz) 0.0 0.0 (0.45 * B) (0.75 * B) B]) (m 'tris)])
 ; --- a mist's banks: each a glow facing the eye, an oval twice as wide as tall, thickest in
 ;     its middle and gone at its rim; laid where it has drifted to round the surface, the
 ;     copy nearest the eye, on the land under it, and thinning as the eye comes into it ---
 bank-k 12
 (bank-tris n) (: k bank-k m (1 + 2 * k)
   (one i) (: o (i * m) (r j) (1 + j % k) (s j) (1 + k + j % k)
     (catmap (j \ [[o (o + r j) (o + r (j + 1)) -2] [(o + r j) (o + s j) (o + s (j + 1)) -2] [(o + r j) (o + s (j + 1)) (o + r (j + 1)) -2]]) ^k))
   (star-tray [(4 * 3 * k * n)] (cats (catmap one ^n))))
 (banks-at st) (: b (peep (st 'lvl) 'banks ()) sf (st 'sc 'surf)
   (? (!(tablet? b) || !(tablet? sf)) ()
      (: n (b 'n) r (b 'r) w (b 'wind) t (st 'mt) lx (sf 'lx) lz (sf 'lz) k bank-k
         e [(st 'px) (st 'py) (st 'pz)] ls (filter (q \ q 'land != ()) (st 'sc 'brushes))
         (near v c l) (v + l * floor ((c - v) / l + 0.5))
         (ground x z) (foldl (\ a q (a = () ? (land-y q x z) a)) () ls @ () 0.0 y y)
         rows (map (i \ (: X (near (hash01 (i + 7) * lx + w 0 * t) (e 0) lx) Z (near (hash01 (i + 31) * lz + w 1 * t) (e 2) lz)
                           s (0.6 + 0.8 * hash01 (i + 57)) R (r * s) Y (ground X Z + 0.15 * R)
                           d (sqrt (sq (X - e 0) + sq (Y - e 1) + sq (Z - e 2))) u (min 1.0 (max 0.0 ((d - 0.3 * R) / (0.7 * R)))) a (s * 2 u * (3.0 - 2.0 * u)) c (b 'c)
                           (ring q f) (map (j \ (: an (tau * j / k) [X Y Z (q * 0.5 * R * cos an) (q * 0.25 * R * sin an) (f * a * c 0) (f * a * c 1) (f * a * c 2)])) ^k)
                           ([[X Y Z 0.0 0.0 (a * c 0) (a * c 1) (a * c 2)]] + ring 0.5 0.6 + ring 1.0 0.0)))
                   ^n)
         vs (cats rows)
         [[(gem-tray [(8 * #vs)] (cats vs)) (peep st 'bank-tris () @ () (: q (bank-tris n) (pin st 'bank-tris q, q)) q q)]])))
 ; --- the moon's shadows: its view round the eye, the land's depths in it kept until the eye
 ;     moves on a moon-snap, those of its faces turned from the moon, so none shades itself;
 ;     each ball's a round shade behind it, and none where a beam's spot outshines it; batches
 ;     eleven a vertex, the third of a batch 11 marking one so, or its name for the gpu as
 ;     [id x 11] ---
 moon-n 512 moon-half 24.0 moon-deep 60.0 moon-bias 0.15 moon-snap 4.0 moon-soft 2.0
 ; ..what lies a thickness behind the nearest land along it shaded, though its far side is
 ;   too thin to be seen
 moon-thick 1.5
 (wide? b) (#b > 2 && (b 2 = 11 || two? (b 2) && #(b 2) = 3 && b 2 2 = 11))
 ; ..the gpu's name for a batch: none for one only marked
 (gkey k) (? (k = 11) () (two? k && #k = 3 && k 2 = 11) [(k 0) (k 1)] k)
 ; ..one eight a vertex widened, none of its light the moon's, named still if it was
 (widen b) (: v (b 0) I (iota (#v // 8) * 8) z (v I * 0.0) k (#b > 2 ? (b 2) ())
   (cats [[(lace (map (j \ v (I + j)) ^8 + [z z z])) (b 1) (two? k && #k = 2 ? [(k 0) (k 1) 11] 11)] (drop 3 b)]))
 ; ..a mesh lit, its moon's light apart; kept on it if k, as a still chunk's
 (moon-lit c k) (: pk (c 'pk) q (peep pk 'moon11 ())
   (? (tray? q) [q (pk 'tris) 11]
      (: cl (pk 'cols) l (c 'lit) b (l 'base) m (peep l 'moon [0.0 0.0 0.0])
         v (lace (map cl ^5 + map (j \ cl (8 + j) * (b j - m j)) ^3 + map (j \ cl (8 + j) * m j) ^3))
         _ (k = 1 ? (pin pk 'moon11 v) 0)
         [v (pk 'tris) 11])))
 (moon-sun st bs) (: ml (st 'lvl 'moonlight) e [(st 'px) (st 'py) (st 'pz)]
   (sn x) (moon-snap * floor (x / moon-snap + 0.5)) c0 [(sn (e 0)) (sn (e 1)) (sn (e 2))]
   ; ..and moved across the moon's view to a whole texel, so the land's shadows keep still as it
   ;   moves on
   s (ml 'd) R (unit (mag (s 1) < 0.99 ? (cross [0.0 1.0 0.0] s) [1.0 0.0 0.0])) U (cross s R) tx (2.0 * moon-half / moon-n)
   (whole a) (: k (dot a c0) (tx * floor (k / tx + 0.5) - k))
   c (c+ c0 (c+ (c* (whole R) R) (c* (whole U) U)))
   sv (mesh-sun-view {'sun (ml 'd)} c moon-half moon-deep) was (peep st 'moonmap ())
   land (? (tablet? was && was 'at = c) (was 'map)
           (: cs (filter (q \ tablet? (peep q 'pk ())) (st 'sc 'chunks))
              bs (map (q \ moon-lit q 1) cs)
              (draw f) (facets moon-n moon-n -1 sv (map (b \ b 0) bs) (map (b \ b 1) bs) () [(gem-tray [6] [0.0 0.0 0.0 0.0 0.0 f]) () ()])
              m (min (draw 24.0) (draw 16.0 + moon-thick / moon-deep))
              (pin st 'moonmap {'at c 'map m}, m)))
   ; ..the place in the moon's view taken back to the world's: the view's rows A, its inverse's I
   A (map (i \ map (j \ sv (4 * i + j)) ^4) ^3) (ax i) (cross (A ((i + 1) % 3)) (A ((i + 2) % 3)))
   det (dot (A 0) (ax 0)) I (map (k \ map (j \ ax j k / det) ^3) ^3) (back k) (I k + [-(dot (I k) (map (j \ A j 3) ^3))])
   (seen p) (map (i \ dot (A i) p + A i 3) ^3)
   ; ..the spot as x and z off its middle over its reach
   bm (peep (st 'lvl) 'beam ()) bt (peep st 'beam ()) sf (st 'sc 'surf)
   spot (? (tablet? bm && tablet? bt && tablet? sf)
           (: r (bm 'r) S [(near-to (bt 'p 0) (e 0) (sf 'lx)) (near-to (bt 'p 1) (e 2) (sf 'lz))] X (back 0) Z (back 2)
              (cats [[1.0] (map (j \ X j / r) ^3) [((X 3 - S 0) / r)] (map (j \ Z j / r) ^3) [((Z 3 - S 1) / r)]]))
           (map (_ \ 0.0) ^9))
   ; ..up to four balls, each its middle and its reach across and deep
   bl (take 4 bs)
   [sv land (moon-bias / moon-deep) moon-soft (cats [spot [#bl] (catmap (b \ seen (b 0) + [(b 1 / moon-half) (b 1 / moon-deep)]) bl)])])
 ; --- a beam: a bright circle high over its spot, searching the land along a slow figure round
 ;     the square until the roller rolls into it, then kept on it ---
 (land-under st x z) (foldl (\ a q (a = () ? (land-y q x z) a)) () (filter (q \ q 'land != ()) (st 'sc 'brushes)) @ () 0.0 y y)
 (wrapped v l) (v - l * floor (v / l))
 (near-to v c l) (v + l * floor ((c - v) / l + 0.5))
 beam-chase 15.0 beam-drift 0.6
 ; ..across the shaft, as far out as it goes and as bright, falling softly to nothing at its rims
 bell [[-1.0 0.0] [-0.7 0.08] [-0.4 0.4] [0.0 1.0] [0.4 0.4] [0.7 0.08] [1.0 0.0]]
 ; ..each triangle laid both ways round, so the cull keeps it from either side
 (two-faced ts) (ts + map ([a b c t] \ [a c b t]) ts)
 ; ..how far into the spot a place is, 1 well in it and 0 out past its rim
 (spot-k r d) (: u (min 1.0 (max 0.0 ((1.25 * r - d) / (0.5 * r)))) (2 u * (3.0 - 2.0 * u)))
 (beam-step! st dt) (: bm (peep (st 'lvl) 'beam ()) sf (st 'sc 'surf)
   (? (!(tablet? bm) || !(tablet? sf)) st
      (: lx (sf 'lx) lz (sf 'lz) s (peep st 'beam () @ () (: s {'t 0.0 'lock 0 'p [(0.5 * lx) (0.84 * lz)]} (pin st 'beam s, s)) s s)
         t (s 't + dt) _ (pin s 't t) r (bm 'r) b (player-of st)
         u (t * bm 'v / (2.5 * lx))
         p (? (s 'lock = 1 && tablet? b)
              (: q (s 'p) dx (near-to (b 'p 0) (q 0) lx - q 0) dz (near-to (b 'p 2) (q 1) lz - q 1) d (sqrt (2 dx + 2 dz)) m (min 1.0 (beam-chase * dt / max 1e-6 d))
                 [(q 0 + m * dx) (q 1 + m * dz)])
              [(lx * (0.5 + 0.42 * sin (tau * 0.7 * u))) (lz * (0.5 + 0.42 * sin (tau * u + 1.0)))])
         pw [(wrapped (p 0) lx) (wrapped (p 1) lz)] _ (pin s 'p pw)
         ; ..the circle drifting after the spot, so the beam leans as it hurries and stands as it rests
         o (peep s 'o pw) k (min 1.0 (beam-drift * dt))
         _ (pin s 'o [(wrapped (o 0 + k * (near-to (pw 0) (o 0) lx - o 0)) lx) (wrapped (o 1 + k * (near-to (pw 1) (o 1) lz - o 1)) lz)])
         (? (!(tablet? b)) st
            (: d (sqrt (2 (near-to (b 'p 0) (pw 0) lx - pw 0) + 2 (near-to (b 'p 2) (pw 1) lz - pw 1))) k (spot-k r d)
               _ (pins b 'beam-k k 'beam-c (map (j \ 1.2 * bm 'c j) ^3) 'pk ())
               (d < 0.8 * r ? (pin s 'lock 1, st) st))))))
 (beam-at st wt) (: bm (peep (st 'lvl) 'beam ()) sf (st 'sc 'surf) s (peep st 'beam ())
   (? (!(tablet? bm) || !(tablet? sf) || !(tablet? s)) ()
      (: lx (sf 'lx) lz (sf 'lz) e [(st 'px) (st 'py) (st 'pz)] r (bm 'r) c (bm 'c) h (bm 'h) rd (0.04 * h)
         S (: x (near-to (s 'p 0) (e 0) lx) z (near-to (s 'p 1) (e 2) lz) [x (land-under st x z) z])
         O (peep s 'o (s 'p)) D [(near-to (O 0) (S 0) lx) h (near-to (O 1) (S 2) lz)]
         hd (sqrt (2 (D 0 - e 0) + 2 (D 2 - e 2))) kd (1.0 - min 1.0 (max 0.0 ((hd - 30.0) / 16.0)))
         (vx p u v k) [(p 0) (p 1) (p 2) u v (k * c 0) (k * c 1) (k * c 2)]
         ; ..the circle, a hole in the dark the sky shows through, laid two metres off along its way so
         ;   the mist never takes it, as big as it looks
         dv (c- D e) L (sqrt (dot dv dv)) Q (c+ e (c* (2.0 / L) dv)) rr (rd * 2.0 / L) n 24
         (ring q f) (map (j \ (: a (tau * j / n) (vx Q (q * rr * cos a) (q * rr * sin a) (f * kd)))) ^n)
         dvs ([(vx Q 0.0 0.0 (0.9 * kd))] + ring 0.8 0.9 + ring 0.95 0.6 + ring 1.05 0.2 + ring 1.2 0.0)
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
                                   o (c- P e) l (sqrt (dot o o)) q (min 1.0 (bd / max 1e-3 l)) P (c+ e (c* q o)) w (q * w)
                                   a (2 lo * (3.0 - 2.0 * lo) * (0.025 + 0.05 * f) * exp (-0.015 * max 0.0 (l - bd)) / (1.0 - fogged (q * l)))
                                  (map ([x y] \ vx P (x * w) 0.0 (y * a)) bell)))
                       ^m)
         k #bell (quad a b) [[a b (b + 1) -2] [a (b + 1) (a + 1) -2]]
         sts (two-faced (catmap (i \ catmap (j \ quad (k * i + j) (k * i + k + j)) ^(k - 1)) ^(m - 1)))
         ; ..the spot, a pool of light laid on the land, gone soft at its rim; a roller in it shadows
         ;   the land under it, as wide as it, the pool laid round it then so its shadow keeps round
         b (player-of st) br (tablet? b ? (b 'r) 0.0) bx (tablet? b ? (near-to (b 'p 0) (S 0) lx) 0.0) bz (tablet? b ? (near-to (b 'p 2) (S 2) lz) 0.0)
         bd (sqrt (2 (bx - S 0) + 2 (bz - S 2))) on (br > 0.0 && bd < 1.25 * r + br)
         C (on ? [bx bz] [(S 0) (S 2)]) R (1.25 * r + (on ? bd 0.0))
         (lit x z) (? !on 1.0 (: u (min 1.0 (max 0.0 ((sqrt (2 (x - bx) + 2 (z - bz)) - 0.85 * br) / (0.3 * br)))) (2 u * (3.0 - 2.0 * u))))
         (pool x z) (spot-k r (sqrt (2 (x - S 0) + 2 (z - S 2))) * lit x z)
         (pv x z) (: k (pool x z) (vx [x (land-under st x z + 0.04) z] (0.5 + (pool-n - 1) * k) 0.5 (pool-glow * k)))
         qs ((on ? (map (* br) [0.6 0.9 1.0 1.1 1.25 1.5]) [])
             @ q (q + map (j \ (: q0 (q = () ? 0.0 (q (#q - 1))) (q0 + (R - q0) * (j + 1) / 12.0))) ^12))
         nr #qs ns 32
         gvs ([(pv (C 0) (C 1))] + catmap (q \ map (i \ (: a (tau * i / ns) (pv (C 0 + q * cos a) (C 1 + q * sin a)))) ^ns) qs)
         g (-3 - wt) (gfan i) [0 (1 + i) (1 + (i + 1) % ns) g]
         (gband j i) (: a (1 + j * ns) b (a + ns) [[(a + i) (b + i) (b + (i + 1) % ns) g] [(a + i) (b + (i + 1) % ns) (a + (i + 1) % ns) g]])
         gts (two-faced (map gfan ^ns + catmap (j \ catmap (gband j) ^ns) ^(nr - 1)))
         (bt vs ts) [(gem-tray [(8 * #vs)] (cats vs)) (star-tray [(4 * #ts)] (cats ts))]
         [(bt gvs gts) (bt svs sts) (bt dvs dts)])))
 ; --- the frame: the rooms and doors lit by the lights as bright as they are now, then
 ;     what shines, then the glows; out as half blocks or kitty's pixels ---
 fov 1.5
 gain 2.0
 ; ..f's first answer along the ray through x y of the screen: f takes a straight piece of it
 ; from p along d and answers what it meets there, {'t ..} or (). on a surface the straight
 ; ray through the world, brought back in metre pieces, each answer within its piece, none
 ; taken from one torn across the seam where the world wraps
 (world-cast st x y f) (: r (world-ray st x y) e (r 0) v (r 1) sf (st 'sc 'surf)
   (? (!(tablet? sf)) (f e v)
      (: E (sf 'at (e 0) (e 1) (e 2)) ax (sf 'axes (e 0) (e 1) (e 2)) W (map (i \ v 0 * ax 0 i + v 1 * ax 1 i + v 2 * ax 2 i) ^3)
         (at s) (sf 'chart (c+ E (c* s W)))
         (go k) (: p (at (1.0 * k)) d (c+ (at (1.0 * k + 1.0)) (c* -1.0 p)) h (dot d d < 9.0 ? (f p d) ())
                  (? (tablet? h && h 't <= 1.0) h (k < 60) (go (k + 1)) ()))
         (go 0))))
 ; ..the thing under a point x y of the screen: where the ray through it first comes out of
 ; the air, with the brush there and its source path, or ()
 (world-pick st x y) (: lv (st 'lvl) ps (world-props lv (st 'sc))
   (hit e v) (: q (brush-ray (st 'sc 'brushes) e v @ () () q (pin q 'src (peep (lv 'brushes) (q 'b) {} 'src)))
     (foldl (\ a b (prop-hit b e v @ () a h (tablet? a && a 't <= h 't ? a h))) q ps))
   (world-cast st x y hit))
 xf-id [1.0 0.0 0.0 1.0 0.0 0.0]          ; a form's place where nothing has moved it
 ; ..what a click chooses that is no brush: each orb a ball, each strip light its fitting's box
 ; and each plush the box it lies in, with its source path and place
 (world-props lv sc) (map (o \ {'ball 1 'at (o 'at) 'r (o 'r) 'src (o 'src) 'xf (peep o 'xf xf-id)}) (lv 'orbs)
   + map (s \ (: x (s 'at 0) z (s 'at 1) h (s 'y) a (s 'across ? 0.6 0.08) c (s 'across ? 0.08 0.6)
                {'ball 0 'lo [(x - a) (h - 0.05) (z - c)] 'hi [(x + a) h (z + c)] 'src (s 'src) 'xf (peep s 'xf xf-id)}))
         (lv 'strips)
   + map (i \ (: p (lv 'plushes i) a (p 'at) m (sc 'plushes i) w (m 'w) h (2.0 * m 'r)
                {'ball 0 'lo [(a 0 - w) (a 1) (a 2 - w)] 'hi [(a 0 + w) (a 1 + h) (a 2 + w)] 'src (p 'src) 'xf (peep p 'xf xf-id)}))
         ^#(lv 'plushes))
 ; ..a prop's corners, a ball's those of the box round it
 (prop-box b) (b 'ball ? [(map (i \ b 'at i - b 'r) ^3) (map (i \ b 'at i + b 'r) ^3)] [(b 'lo) (b 'hi)])
 ; ..where the ray from e along v first meets prop b, as brush-ray answers, or ()
 (prop-hit b e v) (: t (b 'ball ? (ray-ball e v (b 'at) (b 'r)) (ray-box e v (b 'lo) (b 'hi)))
   (? (t = ()) ()
      (: p (c+ e (c* t v)) bx (prop-box b) m (map (i \ 0.5 * (bx 0 i + bx 1 i)) ^3)
         u (map (i \ (p i - m i) / max 1e-6 (0.5 * (bx 1 i - bx 0 i))) ^3) (ab x) (x < 0.0 ? -x x)
         k (? (ab (u 0) >= ab (u 1) && ab (u 0) >= ab (u 2)) 0 (ab (u 1) >= ab (u 2)) 1 2)
         n (b 'ball ? (c* (1.0 / b 'r) (c+ p (c* -1.0 (b 'at)))) (map (i \ i = k ? (u k < 0.0 ? -1.0 1.0) 0.0) ^3))
         {'t t 'p p 'b () 'n n 'src (b 'src) 'xf (b 'xf)})))
 ; ..the nearest t past the eye where e + t v meets a ball or a box, or ()
 (ray-ball e v a r) (: o (c+ e (c* -1.0 a)) A (dot v v) B (dot o v) D (2 B - A * (dot o o - 2 r))
   (D < 0.0 ? () (: t ((-B - sqrt D) / A) (t > 0.001 ? t ()))))
 (ray-box e v lo hi) (: (ax k) (: d (v k) (? (mag d < 1e-9) (e k < lo k || hi k < e k ? [1e9 -1e9] [-1e9 1e9])
                                              (: t0 ((lo k - e k) / d) t1 ((hi k - e k) / d) (t0 < t1 ? [t0 t1] [t1 t0]))))
   s (map ax ^3) t0 (max (s 0 0) (max (s 1 0) (s 2 0))) t1 (min (s 0 1) (min (s 1 1) (s 2 1)))
   (t0 <= t1 && 0.001 < t0 ? t0 ()))
 ; ..the eye, the ray's way through x y, and the view they are in
 (world-ray st x y) (: dm (mesh-dims st) w <dm h (dm 1) e [(st 'px) (st 'py) (st 'pz)]
   v (mesh-eye w h e (st 'th) (st 'ph) 0.0 fov 0.05 60.0) [e (mesh-dirs v (y * w + x)) v])
 ; ..what is seen: the shot under way, if any, else the player's eye
 ; ..a roller's eye laid again as it is drawn, behind the ball the way it looks now, so a
 ; turn between steps never looks from where the last step left it
 (world-pens st) (: sh (st 'cut @ () () c <c) _ (atom? sh && roller? st ? (surf-wrap! (cam! st)) st)
   (tablet? sh && tablet? (sh 'sky) ? (sky-pens st sh) (level-pens st sh)))
 ; ..a sky alone, its clock running from the cut
 (sky-pens st sh) (: k (peep st 'kp 1) dm (mesh-dims st) w <dm h (dm 1) sk (sky-of sh) e [0.0 eye-h 0.0]
   v (mesh-eye w h e (sh 'deg * pi / 180.0) (sh 'pitch * pi / 180.0) 0.0 fov 0.05 60.0)
   (mesh-frame v [[] []] (st 'sc 'texs) [0.0 0.0 0.0 30.0 60.0] 8 gain
               (mesh-sky (sk 'ss) (sk 'lt) (sk 'wx) e (sk 'sim + st 'ct) (st 'ct) (k @ 1 1 (sky-k * k)) ())))
 ; ..a packed mesh's name for the gpu, its own number in st
 (gpu-name st pk) (pk 'gid @ () (: n (peep st 'gid 0 + 1) (pins st 'gid n, pin pk 'gid n, n)) g g)
 ; ..or a camera's, sh with its frame's 'w and 'h: drawn on its own, and kept by the camera
 (level-pens st sh) (: cam? (tablet? sh && peep sh 'w 0 > 0) k (cam? ? 1 (peep st 'kp 1)) dm (cam? ? [(sh 'w) (sh 'h)] (mesh-dims st))
   w <dm h (dm 1) sc (st 'sc) lv (st 'lvl)
   ds (st 'doors) ks (world-ks sc (st 'mt) ds (world-loop st) (peep st 'screens {}))
   hb (tablet? sh ? [0.0 0.0 0.0 0.0] (mesh-sway st (gesture-body st) fov w))
   e (tablet? sh ? [(sh 'at 0) (sh 'at 1 + eye-h) (sh 'at 2)] [(st 'px + hb 1 * cos (st 'th)) (st 'py + dip st + hb 0) (st 'pz - hb 1 * sin (st 'th))])
   th (tablet? sh ? (sh 'deg * pi / 180.0) (st 'th)) ph (tablet? sh ? (sh 'pitch * pi / 180.0) (st 'ph + hb 2))
   ; ..under a sky, the sky where nothing is drawn; out in a street, seen further, its haze
   ; for fog
   sk (sky-here (sc 'surf) (sc 'sky) e) sim (tablet? sk ? (sk 'sim + st 'mt) 0.0)
   (in? lo hi) !(any (k \ e k <= lo k || hi k + 0.1 <= e k) ^3)
   out (cam? && peep sh 'out 0 = 1 || tablet? sk && any (b \ in? (b 0) (b 1)) (sc 'open)
        && !(tablet? (sc 'surf) && any (b \ b 'air = 1 && !(peep b 'open 0) && b 'land = () && in? (b 'lo) (b 'hi)) (sc 'brushes)))
   ; ..on a surface, the eye's view laid there, and the sky seen as from the level's own
   sf (sc 'surf) fr (tablet? sf ? 300.0 (out ? 150.0 60.0))
   vl (mesh-eye w h e th ph (tablet? sh ? (peep sh 'ro 0.0) (peep st 'ro 0.0 + hb 3)) (cam? ? (peep sh 'fov fov) fov) 0.05 fr) v (tablet? sf ? (bent-view sf vl) vl)
   _ (!cam? && tablet? (mesh-gpu st) ? (pin v 'gpu (st 'gpu)))
   ; ..or the level's mist, its colour as the frame's tone will show it
   ms (peep lv 'mist ()) (untone x) (-255.0 / gain * log (1.0 - min 0.99 x))
   fog (? (tablet? ms) [(untone (ms 'c 0)) (untone (ms 'c 1)) (untone (ms 'c 2)) (ms 'near) (ms 'far)]
          out (: hz (mesh-haze vl (sk 'lt) (sk 'wx) sim) [(sk 'k * hz 0) (sk 'k * hz 1) (sk 'k * hz 2) (tablet? sf ? 90.0 50.0) fr])
          [0.0 0.0 0.0 30.0 60.0])
   ; ..the sky asked about every sky-k pixels a 160 across, or a kitty column, however shown
   sk0 (tablet? sk ? (mesh-sky (sk 'ss) (sk 'lt) (sk 'wx) e sim (st 'mt) (max k (w // 160) @ 1 1 q (sky-k * q)) (cam? ? (sh 'memo) (mesh-sky-memo st))) 0)
   sky (? (!(tablet? sf) || charm? sk0) sk0 (two? sk0) [(_ \ <sk0 vl) (\ _ f B (sk0 1 vl f B))] (\ _ S (sk0 vl S)))
   ; ..indoors the sky only up through an open top, and elsewhere the dark: past what is
   ; drawn, or a crack between two surfaces. on a surface a ray climbs off it as the ground
   ; bends away under it, half the bend over the way gone squared
   kb (tablet? sf ? (sf 'bend (e 0) (e 1) (e 2)) [0.0 0.0]) pr (tablet? sf ? (sf 'per (e 0) (e 1) (e 2)) [1.0 1.0])
   (shut S) (: d (mesh-dirs vl S) a (0.5 * (kb 0 * d 0 * d 0 + kb 1 * d 2 * d 2))
     (on b) (: c (b 1 1 - e 1) q (2 (d 1) + 4.0 * a * c) g (d 1 + sqrt (max q 0.0)) up ((q >= 0.0) * (g > 1e-6))
              t (2.0 * c / max g 1e-6) x (e 0 + t * pr 0 * d 0) z (e 2 + t * pr 1 * d 2)
              (up * (b 0 0 <= x) * (x <= b 1 0) * (b 0 2 <= z) * (z <= b 1 2)))
     (iota (foldl (\ m b (max m (on b))) (d 1 * 0) (sc 'open) = 0)))
   bare (? (tablet? ms) (: (b8 x) (int (255.0 * x + 0.5)) (b8 (ms 'c 0) * 65536 + b8 (ms 'c 1) * 256 + b8 (ms 'c 2)))
           (out || charm? sky) sky
           (two? sky) [(sky 0) (\ v f B (: g ((sky 1) v f B) S (iota (f < 0)) (pin g (peep S (shut S) 0) 0)))]
           (\ v S (pin (sky v S) (shut S) 0)))
   dk (map ks (sc 'dyn))
   (relit pk l) (mesh-lamps! pk (l 'base) (l 'chs) dk 1.0)
   ; ..the chunks whose ball is on the inside of each plane of the view, nearest first
   cam (v 'cam) (row i) (map (j \ cam (4 * i + j)) ^4)
   pls (map (q \ (: a (row (q 0)) b (row 3) s (q 1) n (map (j \ b j + s * a j) ^4) (: s (1.0 / sqrt (sq (n 0) + sq (n 1) + sq (n 2))) (map (x \ s * x) n))))
            [[0 1.0] [0 -1.0] [1 1.0] [1 -1.0] [2 1.0] [2 -1.0]])
   (seen? c) (: m (c 'mid) r -(c 'rad) !(any (n \ n 0 * m 0 + n 1 * m 1 + n 2 * m 2 + n 3 < r) pls))
   ; ..a feed's ball laid where the scene is
   (fseen? q) (seen? (tablet? sf ? {'mid (sf 'at (q 'mid 0) (q 'mid 1) (q 'mid 2)) 'rad (q 'rad)} q))
   _ (tablet? (peep v 'gpu ()) ? (pin (v 'gpu) 'read (any (q \ q 'cam = () && fseen? q) (sc 'feeds) ? 1 0)))
   _ (cam? ? 0 (each (filter (q \ (q 'cam != () || q 'watch != ()) && screen-on? st q && fseen? q) (sc 'feeds)) (q \ cam-shot! st q)))
   (far c) (net (map (k \ sq (c 'mid k - v 'e k)) ^3))
   cks (sc 'chunks) hid ((tablet? sf && e 1 < peep sf 'cut -1e9) || deep-hid? sc (cam? ? e [(st 'px) (st 'py) (st 'pz)]))
   cs (cells-seen sc v e) (cut? i) (tablet? cs && peep cs i 0 = 0)
   ; ..what relit or shine-at keep on a mesh, named for the gpu by the mesh and what it was
   ; made of: they write it again only as that changes
   ; ..under a moonlight, what it lights shadowed by what stands between: the frame's batches
   ;   eleven a vertex, the land's and the roller's with the moon's light apart
   sm (tablet? (peep lv 'moonlight ()) && roller? st)
   gk (!cam? && tablet? (st 'gpu)) (named pk b x) (gk ? [(b 0) (b 1) [(gpu-name st pk) x]] b)
   ; ..and one relit, by the ks of the lamps that reach it: a far lamp's breath sends it not
   (lit-named pk b) (named pk b (mesh-lit-ks pk dk))
   ; ..on the gpu, one its lamps reach laid once with them out and their light by them, which
   ; the gpu adds as strong as they are, once relit so it knows them
   ; ..and the sun's own of it, which the gpu shades by its clouds
   (sunof c) (gk && st 'gpu 'g != () && two? (peep (c 'lit) 'sun ()) ? (mesh-sun-slots (c 'pk) (c 'lit 'sun) 1.0) ())
   (hall-of c) (slotted c (sunof c))
   (slotted c su) (: pk (c 'pk) sl (gk && st 'gpu 'g != () && #dk <= 128 && tablet? (peep pk 'live ()) ? (mesh-lamp-slots pk) ())
     (two? sl ? [(sl 0) (pk 'tris) [(gpu-name st pk) 'slots] [(sl 2) (sl 1) su]] (: b (lit-named pk (relit pk (c 'lit))) (tray? su && two? (b 2) ? [(b 0) (b 1) (b 2) [() () su]] b))))
   ; ..and on a gpu that keeps a scene, each laid in it once the cells first let it be seen,
   ; marked down while they do not; but one lit here frame by frame, which it sees and lays
   ; with the rest; and with them each light's shines and glows at full strength, which it
   ; takes as strong as the light
   sg (gk && !sm && st 'gpu 'g != () && #dk <= 128 && #ks <= 1024)
   mo (sg && !(tablet? sf))
   (kept? c) (: pk (c 'pk) lv (peep pk 'live () @ () (: _ (relit pk (c 'lit)) (pk 'live)) l l)
               (atom? (lv 'r) || two? (mesh-lamp-slots pk)))
   can (filter (i \ !(hid && cks i 'deep) && !(cut? i)) ^#cks)
   ; ..every chunk lit at the first frame, so none waits to be when it comes into view
   _ (cam? || peep sc 'warm 0 ? 0 (each cks (c \ (sg ? (kept? c) (relit (c 'pk) (c 'lit)))), pin sc 'warm 1))
   ht (sg ? (peep sc 'held () @ () (: t {} (pin sc 'held t, t)) t t) {})
   ; ..every chunk the gpu can keep, held from the first frame, those out of sight marked down
   _ (sg ? (each (filter (i \ !(peep ht i 0) && kept? (cks i)) ^#cks) (i \ pin ht i 1)) 0)
   held (sg ? (sort (keys ht)) ())
   vis (: z (iota #cks * 0.0) (atom? can ? z (pin z (int (gem-tray [#can] can)) 1.0)))
   (scene _) (: (ball c) (: m (c 'mid) [(m 0) (m 1) (m 2) (c 'rad)])
     (map (i \ (: b (hall-of (cks i)) [(b 0) (b 1) (b 2) (#b > 3 ? (b 3) ()) (ball (cks i)) -1 1.0 0 i])) held
      + shone 'shine 0 + shone 'glow 1))
   (shone key g) (catmap (i \ map (q \ (: b (named (q 0) (shine-at (q 0) 1.0 key) [key 1.0]) [(b 0) (b 1) (b 2) () (pk-ball (q 0)) i (q 1) g -1]))
                                  (sc 'lights i key))
                         ^#ks)
   ; ..a packed mesh's ball, kept
   (pk-ball pk) (pk 'ball @ () (: c (pk 'cols) lo (map (k \ amin (c k)) ^3) hi (map (k \ amax (c k)) ^3)
                                  b (map (k \ 0.5 * (lo k + hi k)) ^3 + [(0.5 * sqrt (net (map (k \ sq (hi k - lo k)) ^3)))])
                                (pin pk 'ball b, b))
                 b b)
   ; ..a chunk's, its moon's light apart, named for the gpu as that
   (moon-named c) (: b (moon-lit c 1) (gk ? [(b 0) (b 1) [(gpu-name st (c 'pk)) 'moon 11]] b))
   hall (map (q \ sm ? (moon-named (cks (q 1))) (hall-of (cks (q 1))))
             (sort (map (i \ [(far (cks i)) i]) (filter (i \ !(peep ht i 0) && seen? (cks i)) can))))
   ; ..each door slid open along its wall into the wall's thickness, or one opened by hand
   ; swung on its hinge away from who opened it
   sw (peep st 'swing {})
   ; ..one opened by hand its light the shut door's and the open's, mixed as it swings
   (hinged b pk d i) (: w (peep sw i 1.0) t (ds i) o (sc 'doors-swung i (w > 0.0 ? 0 1)) ob (relit (o 0) (o 1))
     c (iota (pk 'n) * 8 + 5)
     v (foldl (\ v k (pin v (c + k) ((1.0 - t) * b 0 (c + k) + t * ob 0 (c + k)))) (b 0) ^3)
     (swung [v (b 1)] pk d (w * t * swing-wide)))
   (door i) (: pk (sc 'doors i) b (relit pk (sc 'doors-lit i)) d (lv 'doors i) A (d 'ax @ 'z 0 2)
              (d 'hand @ 1 (hinged b pk d i) (lit-shifted b pk A (ds i * (d 'w - 0.05)))))
   ; ..a glazed one with the glass, after what is seen through it
   (glazed? i) (lv 'doors i 'glass != ())
   doors (map door (filter (i \ !(glazed? i)) ^#(lv 'doors))) glazed (map door (filter glazed? ^#(lv 'doors)))
   ; ..each car where it has got to along its track, its door's leaves slid apart; none once gone
   (moved b pk k o) [(pin (b 0) (iota (pk 'n) * 8 + k) (pk 'cols k + o)) (b 1)]
   ; ..or on a gpu, off a surface, laid once by its name x and moved there by the gpu
   (shifted b pk k o x) (mo ? (named pk b x + [() (map (j \ j = k ? (1.0 * o) 0.0) ^3)]) (moved b pk k o))
   (lit-shifted b pk k o) (shifted b pk k o (mesh-lit-ks pk dk))
   (leaf c s j) (s 'o + (2 * j - 1) * s 'door * (0.5 * c 'dw - 0.05))
   cars (catmap (i \ (: c (lv 'cars i) s (st 'cars i) cs (sc 'cars i) k (c 'ax @ 'z 0 2) o (s 'o)
                         (s 'ph = 'gone ? ()
                            [(lit-shifted (relit (cs 'body) (cs 'body-lit)) (cs 'body) k o)]
                            + map (j \ lit-shifted (relit (cs 'door j) (cs 'door-lit j)) (cs 'door j) k (leaf c s j)) ^2
                            + [(shifted (shine-at (cs 'bar) 3.0 'bar) (cs 'bar) k o 'bar)]
                            + (tablet? (cs 'props) ? [(lit-shifted (relit (cs 'props 'pk) (cs 'props 'lit)) (cs 'props 'pk) k o)] ()))))
               ^#(lv 'cars))
   ; ..and its glass, drawn late
   cpanes (catmap (i \ (: c (lv 'cars i) s (st 'cars i) cs (sc 'cars i)
                         (s 'ph = 'gone ? () ([(lit-shifted (relit (cs 'pane) (cs 'pane-lit)) (cs 'pane) (c 'ax @ 'z 0 2) (s 'o))]
                                              + map (j \ lit-shifted (relit (cs 'dpane j) (cs 'dpane-lit j)) (cs 'dpane j) (c 'ax @ 'z 0 2) (leaf c s j)) ^2))))
                  ^#(lv 'cars))
   ; ..what shines and glows, at each light's brightness; none where it is out
   (by key) (catmap (i \ catmap (q \ ((q 1 * ks i) @ 0.0 () b [(named (q 0) (shine-at (q 0) b key) [key b])])) (sc 'lights i key)) ^#ks)
   ; ..the cars and doors first, as near as anything is, so less behind them is lit for nothing
   glass (map (c \ slotted c ()) (sc 'panes))
   ; ..the sheets apart from the chunks, their texels drifting as they flow, on a gpu by it
   (drift x w) (x - w * floor (x / w))
   (sheet c) (: d (map (j \ drift (c 'flow j * st 'mt) (c 'wh j)) ^2)
     (? (gk && st 'gpu 'g != ()) (slotted c () @ b (b + (#b < 4 ? [()] ()) + [([0.0 0.0 0.0] + d)]))
        (: b (relit (c 'pk) (c 'lit)) pk (c 'pk) ix (iota (pk 'n) * 8)
           (foldl (\ b j (c 'flow j @ 0.0 b [(pin (b 0) (ix + 3 + j) (pk 'cols (3 + j) + d j)) (b 1)])) b ^2))))
   sheets (map sheet
               (sc 'sheets))
   ; ..each ball where it is, made again only once it has moved
   ; ..each where the eye is nearest it, round a wrapping surface
   wf (sc 'surf) (near v e l) (v + l * floor ((e - v) / l + 0.5))
   (seen-at p) (tablet? wf ? [(near (p 0) (st 'px) (wf 'lx)) (p 1) (near (p 2) (st 'pz) (wf 'lz))] p)
   bds (map (b \ (: q (seen-at (b 'p)) d (? (q != b 'p) (ball-pk sc b q) (tablet? (b 'pk)) (b 'pk) (: d (ball-pk sc b q) (pin b 'pk d, d)))
                     w (b 'kind = 'wisp)
                     [(? w (mesh-shine (d 'pk) (wisp-k st b)) sm (moon-lit d 0) (relit (d 'pk) (d 'lit))) (w ? () [q (b 'r)])]))
            (st 'balls))
   balls (map (x \ x 0) bds) casts (filter two? (map (x \ x 1) bds))
   spins (catmap (i \ spin-at (lv 'spins i) (sc 'spins i) (st 'mt)) ^#(lv 'spins))
   ; ..the orbs, those drawn coarse apart at the coarsest's k, under the rest
   (orb i) (orb-at (lv 'orbs i) (sc 'orbs i) (st 'mt) @ q (peep (lv 'orbs i) 'glow 0 @ 1 (mesh-shine (q 0) 1.0) (relit (q 0) (q 1))))
   (ok i) (lv 'orbs i 'coarse) ois ^#(lv 'orbs)
   orbs (map orb (filter (i \ ok i = 1) ois)) cos (map orb (filter (i \ ok i > 1) ois) @ l (tablet? sf ? (map (bent-tris sf) l) l)) ck (foldl (\ a i (max a (ok i))) 1 ois)
   tx (cam? ? (sc 'texs) (fed st (sc 'texs)))
   _ (two? cos ? (pin v 'under (mesh-coarse v [(map (b \ b 0) cos) (map (b \ b 1) cos)] tx fog 8 gain ck)))
   ; ..a lift's platform where it has got to, each leaf of its gates swung out as far as it
   ; is open, its pad and tether
   lifts (catmap (i \ (: q (sc 'lifts i) s (st 'lifts i) c (lv 'lifts i) f (q 'fix) u (1.0 - s 'g) w (2 u * (3.0 - 2.0 * u))
                            ([(lit-shifted (relit (q 'pk) (q 'lit)) (q 'pk) 1 (s 'o)) (relit (f 'pk) (f 'lit))]
                             + map (k \ (: l (q 'leaves k) (leaf-swung (relit (l 'pk) (l 'lit)) (l 'pk) c (lift-leaves k) w (s 'o))))
                                   ^#lift-leaves)))
                    ^#(lv 'lifts))
   ; ..an iron fence's runs in sight, laid with the scene; a gate's leaf swung as far as it is open
   fences (map (c \ lit-named (c 'pk) (relit (c 'pk) (c 'lit))) (filter seen? (sc 'fences)))
   ; ..a vined tree's vines grown as far as they have since the loop first played
   vines (catmap (q \ (: n (net (q 'ts <= st 'mt - peep st 'vined 1e9))
                         (n @ 0 () (: b (relit (q 'pk) (q 'lit)) [(named (q 'pk) (n = #(q 'ts) ? b [(b 0) (b 1 (iota (4 * n)))]) [(mesh-lit-ks (q 'pk) dk) n])]))))
                    (filter seen? (sc 'vines)))
   tears (tears-of st @ () () b [b]) hds (heralds-of st)
   gates (map (i \ (: q (sc 'gates i) g (lv 'gates i) (gate-swung (relit (q 'pk) (q 'lit)) (q 'pk) g (gate-an g (st 'gates i))))) ^#(lv 'gates))
   ; ..what moves laid on a surface frame by frame, what stands laid with the scene
   (bd l) (tablet? sf ? (map (bent-tris sf) l) l)
   pre (bd orbs + bd hds + bd balls + bd cars + bd lifts + bd gates + bd tears + fences + vines + bd doors)
   sp (bd spins) gz (bd glazed) cp (bd cpanes)
   all (pre + hall + sheets + (sg ? () (by 'shine)) + sp + glass + gz + cp + (sg ? () (by 'glow))
        + bd (map (m \ motes-at m (st 'mt)) (sc 'motes)) + bd (strings-at st) + bd (banks-at st) + bd (beam-at st (#tx - 1)))
   ; ..a mist's banks met by the land behind them over metres, not a hair
   _ (tablet? (peep lv 'banks ()) ? (pin v 'soft (0.25 * lv 'banks 'r)) 0)
   ; ..the frame kept for a feed's next
   fw (sm ? (map (b \ wide? b ? b (widen b)) all) all) fv (map (b \ b 0) fw) ft (map (b \ b 1) fw)
   _ (gk ? (pins v 'keys (map (b \ #b > 2 ? (gkey (b 2)) ()) fw) 'lamps (map (b \ #b > 3 ? (b 3) ()) fw) 'dks dk 'offs (map (b \ #b > 4 ? (b 4) ()) fw)
                 'scene (sg ? {'key [#held (gpu-name st (cks 0 'pk))] 'make scene 'vis vis 'kb ks
                               'at [(#pre + #hall) (#pre + #hall + #sheets + #sp + #glass + #gz + #cp)]}
                             ())) 0)
   (mesh-frame v (sm ? [fv ft (moon-sun st casts)] [fv ft]) tx fog (atom? sheets ? 8 136) (tablet? sf && out ? (gain * sk 'k) gain) bare
    @ f (tray? f && !cam? ? (pin st 'framed f, f) f)))
 ; ..a frame, and under it the bottom row's word: what a reload found wrong, or for a few
 ; seconds that it read the level again
 (world-frame st) (: w (st 'w) h (st 'h) f0 (world-pens st) r (h // 2) k (peep st 'kp 1) kit (st 'kitty)
   ; ..or, with p pressed, where the player stands and faces, as a level says it
   m (? (st 'err || !(peep st 'pos 0)) (st 'msg) (where st))
   say? (string? m && (st 'err || peep st 'pos 0 || st 'mt < st 'msg-t + 3.0))
   text (say? ? (snip (pad (" " + m) w " ") 0 w) "")
   ; ..and a grave's choices
   dl (charm? (st 'dlg)) bw 22 bh 6 r0 (max 0 (r - r // 3 - bh // 2)) c0 (max 0 ((w - bw) // 2))
   _ (pin st 'shut (dl ? 0 (min 2 (peep st 'shut 2 + 1))))
   f (dl && kit ? (dim-box f0 (k * w) (k * c0) (2 * k * r0) (k * bw) (2 * k * bh)) f0)
   (mesh-show st f ((say? ? (esc + "[" + show r + ";1H" + esc + (st 'err ? "[1;37;41m" "[0;37;40m") + text + esc + "[0m") "")
                    + (kit ? (grave-text st r0 c0 bw bh) ""))
              (foldl (\ t q (pin t (q 0) (q 1))) (say? ? (view-band st text r (st 'err ? [150 20 20 124] [20 20 20 233])) {})
                     (kit ? () (grave-bands st r0 c0 bw bh)))))
 (where st) (: (r v) (show (int (v * 100.0 + (v < 0.0 ? -0.5 0.5)) / 100.0))
   deg (st 'th * 180.0 / pi @ d (d < 0.0 ? (d + 360.0) d))
   "(start [\(r (st 'px)) \(r (st 'py - eye-h)) \(r (st 'pz))] \(r deg) \(r (st 'ph * 180.0 / pi)))")
 ; --- the state: the screen as view lays it, the level and its scene, where the player
 ;     stands and looks, the clock, the doors ---
 (world-new w h lv dir) (state-new w h lv dir ())
 ; ..or come to by the entry named, () its start
 (world-at w h lv dir nm) (state-at w h lv dir () nm)
 (state-at w h lv dir ld nm) (arrive! (state-new w h (entered lv nm) dir ld) nm)
 ; ..ld () or (_ \ tick), a fresh tick for each time the scene is made, kept to make it again
 (loader st) (st 'load @ () () f (f ()))
 (state-new w h lv dir ld) (: s (lv 'start) tk (ld @ () () f (f ())) sc (view-busy tk (_ \ scene-kept lv dir tk))
   (world-size {'px (s 'at 0) 'pz (s 'at 1) 'py (s 'y + eye-h) 'th (s 'deg * pi / 180.0) 'ph (s 'pitch * pi / 180.0) 't 0 'mt 0.0 'gt 0.0
                   'lvl lv 'sc sc 'load ld 'dir dir 'doors (map (_ \ 0.0) (lv 'doors)) 'cars (cars-new lv) 'lifts (lifts-new lv) 'gates (gates-new lv) 'balls (balls-new lv sc) 'loop (two? (lv 'decks) ? (loop-new ()) ()) 'cut () 'ct 0.0 'deep 0 'kitty 0 'kp 1
                   'done 0 'msg () 'msg-t 0.0 'err 0}
                  w (h // 2)))
 (world-size st w r) (mesh-size st w r)
 ; ..a car's state: 'ph waiting, its door opening, shutting, held shut, going and gone; 't the
 ; seconds in it, 'door how open, 'o how far along its track, 'v how fast
 (cars-new lv) (map (_ \ {'ph 'wait 't 0.0 'door 0.0 'o 0.0 'v 0.0}) (lv 'cars))
 ; ..an iron gate's: 'want it open or shut, 'g how far open
 (gates-new lv) (map (_ \ {'want 0 'g 0.0}) (lv 'gates))
 ; --- moving: where the body's round, at its feet and at its head, is all air, and not
 ;     through a door that is not open. a car's track is its own: its inside while it
 ;     stands, its doorway while the door is open, and nowhere else, so the platform's edge
 ;     stops a walk once the car is gone ---
 (car-track? c x z) (: ac (c 'ax @ 'z z x) (c 'c0 - car-t < ac && ac < c 'c1 + car-t))
 ; ..and any of the body on it, so the door waits for the whole of the player
 (car-near? c x z) (: ac (c 'ax @ 'z z x) (c 'c0 - car-t - body-r < ac && ac < c 'c1 + car-t + body-r))
 (car-stands? s) (elem (s 'ph) ['wait 'open 'shut 'hold])
 (car-free? c s x z) (: al (c 'ax @ 'z x z) ac (c 'ax @ 'z z x) w (c 'side + c 'out * car-t)
   (car-stands? s && ((c 'a0 < al && al < c 'a1 && c 'c0 < ac && ac < c 'c1
                       && !(any (q \ q 0 0 <= x && x <= q 1 0 && q 0 2 <= z && z <= q 1 2) (c 'pboxes)))
                      || (s 'door >= 0.85 && mag (al - c 'dc) < 0.5 * c 'dw
                          && min (c 'side) w <= ac && ac <= max (c 'side) w))))
 ; ..where a body may stand: nothing in its way there; or, one already caught in something, a
 ; way out less caught than it is, or as caught and away from what holds it, its middle clear
 ; ..eight points r round x z
 (body-ring x z r) (map (k \ (: a (k * pi / 4.0) [(x + r * cos a) (z + r * sin a)])) ^8)
 (world-free? st x z) (: c (caught st x z) n <c
   (n = 0 || (n < 50 && (: h (caught st (st 'px) (st 'pz))
                            (n < <h || n = <h && (x - st 'px) * h 1 + (z - st 'pz) * h 2 < 0.0)))))
 ; ..how much of a body at x z is in the way: its points, 50 more for its middle, 99 a shut door;
 ; and the way to those caught, summed
 (caught st x z) (: r body-r lv (st 'lvl) bs (near-bs st x z) cs (lv 'cars)
   pts ([x z] . body-ring x z r)
   (shut? i) (: d (lv 'doors i) al (d 'ax @ 'z x z) ac (d 'ax @ 'z z x)
     (st 'doors i < 0.85 && mag (al - d 'c) < 0.5 * d 'w + r && d 'a - r < ac && ac < d 'b + r))
   ; ..the feet as they will be there, a step up taken at once, so a stair shallower than a body
   ; is walked and not bumped
   f0 (st 'py - eye-h) g (floor-at (column bs x z) x z f0) fl ((charm? g || gem? g) && g > f0 && g <= f0 + 0.3 ? g f0)
   ; ..a pane stops a body, a hand either side of it, where it spans feet or head
   (pane? q) (any (p \ (: lo (p 'lo) hi (p 'hi) th 0.1
                       (lo 0 - th < q 0 && q 0 < hi 0 + th && lo 2 - th < q 1 && q 1 < hi 2 + th
                        && any (y \ lo 1 <= y && y <= hi 1) [(fl + 0.3) (fl + 1.7)])))
               (filter (p \ peep p 'mirage 0 = 0) (st 'lvl 'panes)))
   ; ..air from a step over the feet to the head, all the way: nothing thinner than a body
   ; slipped between; among only the brushes the body is within
   near (filter (c \ c 'lo 0 - 0.01 <= x + r && x - r <= c 'hi 0 + 0.01 && c 'lo 2 - 0.01 <= z + r && z - r <= c 'hi 2 + 0.01) bs)
   (clear? q) (: lo [(q 0) (fl + 0.3) (q 1)]
     (brush-medium near lo = 1 && (brush-ray near lo [0.0 1.0 0.0] @ () 1 h (h 't >= 1.4))))
   (air q) (: on (filter (i \ car-track? (cs i) (q 0) (q 1)) ^#cs)
     (two? on ? (all (i \ car-free? (cs i) (st 'cars i) (q 0) (q 1)) on) (clear? q)))
   ; ..and a tree's trunk where it spans feet or head
   (trunk? q) (any (y \ two? (filter (c \ c 2 < 0.0) (trunk-at lv (q 0) (q 1) y))) [(fl + 0.3) (fl + 1.0) (fl + 1.7)])
   ; ..a lift's rails, and its shaft where it is not
   ls (lv 'lifts) (lift? q) (any (i \ lift-bad? st (ls i) (st 'lifts i) q f0) ^#ls)
   ; ..a fence's runs, an iron gate's leaf where it hangs, a headstone: lines in the plan a body
   ; keeps a hand from, from their foot to their top
   ws (walls-near st x z) (wall? q) (any (s \ s 5 < fl + 1.7 && fl < s 4 && seg-gap s q < 0.13) ws)
   (bad q) (!(air q) || pane? q || trunk? q || lift? q || wall? q)
   bs2 (filter bad >pts)
   [(any shut? ^#(lv 'doors) ? 99 (#bs2 + (bad <pts ? 50 0)))
    (foldl (\ a q (a + q 0 - x)) 0.0 bs2) (foldl (\ a q (a + q 1 - z)) 0.0 bs2)])
 (walls-of st) (: lv (st 'lvl)
   (runs f) (: p (f 'pts) (map (i \ (: a (p i) b (p (i + 1)) [(a 0) (a 2) (b 0) (b 2) (max (a 1) (b 1) + f 'h) (min (a 1) (b 1) - 0.2)])) ^(#p - 1)))
   (stone g) (: a (g 'deg * pi / 180.0) c (0.19 * cos a) s (0.19 * sin a) p (g 'at) [(p 0 - c) (p 2 + s) (p 0 + c) (p 2 - s) (p 1 + 0.38) (p 1 - 0.1)])
   (catmap runs (lv 'fences) + map stone (lv 'graves) + map (i \ gate-seg (lv 'gates i) (st 'gates i)) ^#(lv 'gates)))
 (walls-near st x z) (filter (s \ min (s 0) (s 2) - 1.0 < x && x < max (s 0) (s 2) + 1.0 && min (s 1) (s 3) - 1.0 < z && z < max (s 1) (s 3) + 1.0) (walls-of st))
 ; ..how far q [x z] is from the line s, between its ends
 (seg-gap s q) (: dx (s 2 - s 0) dz (s 3 - s 1) k (max 0.0 (min 1.0 (((q 0 - s 0) * dx + (q 1 - s 1) * dz) / max 1e-9 (2 dx + 2 dz))))
   (sqrt (sq (q 0 - s 0 - k * dx) + sq (q 1 - s 1 - k * dz))))
 jump-v 4.237                             ; up 0.92 of a metre
 ; ..a jump from the ground, or a moment after leaving it; one pressed a moment before
 ; landing is kept for the landing
 coyote-t 0.12 jq-t 0.15
 (can-jump? st) (!(hoisting? st) && peep st 'gv 0.0 = 0.0 && st 'mt - peep st 'gt -9.0 <= coyote-t)
 (jump! st) (pins st 'fv jump-v 'gt -9.0 'jq -9.0)
 mantle-h 0.6                             ; how far over the feet a ledge is hoisted onto
 (put! st x z) (walk-slide st x z world-free?)
 hoist-s 0.35                             ; seconds a pull up takes
 ; ..in the air against a ledge no more than mantle-h over the feet, a pull up onto it where
 ; a body fits: the ledge looked for a body's breadth on the way, and stood on as far in
 (hoist! st x z) (: fl (st 'py - eye-h) dx (x - st 'px) dz (z - st 'pz) d (max 1e-9 (sqrt (2 dx + 2 dz)))
   cx (x + body-r * dx / d) cz (z + body-r * dz / d) t (floor-at (column-at st cx cz) cx cz (fl + mantle-h)) y0 (st 'py)
   (? (!(charm? t || gem? t) || t <= fl + 0.001 || t > fl + mantle-h + 0.001) 0
      (: _ (pin st 'py (t + eye-h)) ok (world-free? st cx cz) _ (pin st 'py y0)
         (ok ? (: _ (pins st 'fv 0.0 'hoist {'y0 y0 'y1 (t + eye-h) 'x0 (st 'px) 'z0 (st 'pz) 'x1 cx 'z1 cz 'k 0.0}) 1) 0))))
 ; ..the pull up under way: up first, then in over the edge, eased at both ends
 (hoisting! st dt) (: h (st 'hoist) k (min 1.0 (h 'k + dt / hoist-s)) (e a b u) (a + (b - a) * u * u * (3.0 - 2.0 * u))
   a (min 1.0 (k / 0.7)) b (max 0.0 ((k - 0.4) / 0.6))
   _ (pins st 'py (e (h 'y0) (h 'y1) a) 'px (e (h 'x0) (h 'x1) b) 'pz (e (h 'z0) (h 'z1) b) 'fv 0.0 'mf 0 'ms 0 'vx 0.0 'vz 0.0)
   (pin st 'hoist (k >= 1.0 ? () (pin h 'k k))))
 (hoisting? st) (tablet? (st 'hoist))
 ; ..the mouse's motion, as far as a pixel turns
 mouse-k 0.0025
 (world-look st dx dy) (two? (st 'cut) || peep st 'eye 'walk != 'walk ? st (walk-look st dx dy {'mouse mouse-k 'up 1.3 'down -1.2}))
 ; ..the world's own keys, over view's
 world-binds {101 'tap 112 'where 119 'forward 87 'sprint 75 'sprint 115 'back 97 'strafe-left 100 'strafe-right 32 'jump 13 'choose 10 'choose 49 'weep 50 'leave
              83 'sprint-back 74 'sprint-back 65 'sprint-left 68 'sprint-right 72 'turn-left 76 'turn-right 85 'look-up 78 'look-down}
 ; ..each action as far as the time since the last frame, 'dt, carries it; a step is a
 ; way to go, summed for the frame's walk. any key during the shots skips them
 (world-step st a) (: dt (peep st 'dt (1.0 / fps)) fly (flying? st)
   (go f s) (pins st 'mf (peep st 'mf 0 + f) 'ms (peep st 'ms 0 + s))
   (up u) (pin st 'mu (peep st 'mu 0 + u))
   (? (two? (st 'cut)) (cue st) (charm? (st 'dlg)) (grave-key st a) (peep st 'eye 'walk != 'walk) (kneeling-key st a)
      (a @ 'forward (go 1 0) 'sprint (pin (go 1 0) 'run-at (st 'mt)) 'back (go -1 0) 'strafe-left (go 0 -1) 'strafe-right (go 0 1)
           'sprint-back (pin (go -1 0) 'run-at (st 'mt)) 'sprint-left (pin (go 0 -1) 'run-at (st 'mt)) 'sprint-right (pin (go 0 1) 'run-at (st 'mt))
      'jump (? fly (up 1) (can-jump? st) (jump! st) (pin st 'jq (st 'mt)))
      'sink (fly ? (up -1) st)
      'tap (tap! st)
      x (walk-key st a {'turn (turn-v * dt) 'walk (walk-v * dt) 'tilt (tilt-v * dt) 'up 1.3 'down -1.2} put!
         @ () (a @ 'where (pin st 'pos (1 - peep st 'pos 0)) st)
           s s))))
 ; ..the frame's walk: the ways summed, no faster for two at once, and how fast it went; while
 ; a kick off a void's wall lasts, none of the walk into the wall, and the kick's own way
 (walk! st dt) (: f (peep st 'mf 0) s (peep st 'ms 0) n (sqrt (2 f + 2 s)) th (st 'th) x0 (st 'px) z0 (st 'pz)
   k (walk-v * dt / max 1.0 n * (running? st ? run-k 1.0)) dx (k * (f * sin th + s * cos th)) dz (k * (f * cos th - s * sin th)) b (kick st)
   ; ..the velocity drawn to the wish's, which the feet take
   acc (tread st 'accel) top (walk-v * (running? st ? run-k 1.0)) air (peep st 'fv 0.0 != 0.0) h0 (peep st 'hv [0.0 0.0])
   h1 (acc <= 0.0 ? [0.0 0.0]
       (: w [(dx / dt) (dz / dt)] e [(w 0 - h0 0) (w 1 - h0 1)] l (sqrt (2 (e 0) + 2 (e 1)))
          r (top * dt / max 1e-3 (n > 0 ? acc (tread st (air ? 'air-stop 'stop))))
          (l <= r ? w [(h0 0 + e 0 * r / l) (h0 1 + e 1 * r / l)])))
   mv (acc > 0.0 ? [(0.5 * dt * (h0 0 + h1 0)) (0.5 * dt * (h0 1 + h1 1))] [dx dz]) dx (mv 0) dz (mv 1)
   d (surf-step st (atom? b ? [dx dz] (: e (min 0.0 (dx * b 0 + dz * b 1)) w (e - b 2 * dt) [(dx - w * b 0) (dz - w * b 1)])))
   x (x0 + d 0) z (z0 + d 1)
   _ (? (n > 0 || two? b || dx != 0.0 || dz != 0.0) (: _ (peep st 'fv 0.0 != 0.0 && !(world-free? st x z) && hoist! st x z ? st (put! st x z))
                             (st 'px != x || st 'pz != z ? (ward! st x z dt) st)))
   ; ..and what it met takes of the velocity
   _ (? (acc > 0.0) (pin st 'hv (atom? b && abs (st 'px - x) + abs (st 'pz - z) > 1e-9 ? (tablet? (st 'sc 'surf) ? [0.0 0.0] [((st 'px - x0) / dt) ((st 'pz - z0) / dt)]) h1)))
   (pins st 'mf 0 'ms 0 'vx ((st 'px - x0) / dt) 'vz ((st 'pz - z0) / dt)))
 ; ..stopped going past a void's edge it rings there, and not again for a moment; in the air
 ; the way into the wall turns back out of it, kick-e as fast and a hop up, dying away
 (running? st) (st 'mt - peep st 'run-at -9.0 < 0.2)
 ward-near 0.05 ward-t 0.7 kick-t 0.8 kick-e 0.8 kick-up 2.0
 (kick st) (st 'kick @ () () q (: v (q 2 * exp ((q 3 - st 'mt) / kick-t)) (v < 0.2 ? () [(q 0) (q 1) v])))
 (ward! st x z dt) (: fl (st 'py - eye-h) r (body-r + ward-near)
   (side v) (: lo (v 0) hi (v 1)
              (? (!(lo 1 - 0.1 <= fl && fl <= hi 1)) () (x - r < lo 0) [1.0 0.0] (x + r > hi 0) [-1.0 0.0]
                 (z - r < lo 2) [0.0 1.0] (z + r > hi 2) [0.0 -1.0] ()))
   ns (filter two? (map side (st 'lvl 'voids)))
   (? (atom? ns) st
      (: m <ns vn (((x - st 'px) * m 0 + (z - st 'pz) * m 1) / dt)
         _ (? (vn < 0.0 && peep st 'fv 0.0 != 0.0 && atom? (kick st))
              (pins st 'kick [(m 0) (m 1) (kick-e * -vn) (st 'mt)] 'fv (max (st 'fv) kick-up)))
         (st 'mt - peep st 'ward-at -9.0 > ward-t ? (pin (mix-cry st "ward" [(st 'px) (st 'pz)]) 'ward-at (st 'mt)) st))))
 ; ..a tree's trunk climbed as a ladder: within reach of it, facing it, forward climbs and back
 ; comes down to the floor, neither a step along; held there with neither, let go by a jump
 ; or a walk away from it
 ladder-v 1.4 reach 0.35
 ; ..the trunks at height y held to just under each one's top, [dx dz gap top i] each from
 ; x z toward its middle: gap how far outside its bark, i its tree
 (trunk-at lv x z y) (: (on t) (: tk (t 'trunk) top (foldl (\ a s (max a (s 1 1))) 0.0 tk) yy (min y (top - 0.01))
     (at s) (: a (s 0) b (s 1)
       (? (a 1 <= yy && yy <= b 1)
          (: k ((yy - a 1) / max 1e-9 (b 1 - a 1)) dx (a 0 + k * (b 0 - a 0) - x) dz (a 2 + k * (b 2 - a 2) - z)
             [dx dz (sqrt (2 dx + 2 dz) - s 2) top])
          ()))
     (filter two? (map at tk)))
   ts (lv 'trees) (catmap (i \ map (c \ c + [i]) (on (ts i))) ^#ts))
 ; ..the trunk in reach at the chest and climbable, [dx dz d top] toward its middle, or ()
 (climb-near st) (trunk-at (st 'lvl) (st 'px) (st 'pz) (st 'py - eye-h + 1.0) @ () () (c . _)
   (c 2 < body-r + reach && vine-up? st (c 4) ? [(c 0) (c 1) (sqrt (2 (c 0) + 2 (c 1))) (c 3)] ()))
 (climb! st dt) (: c (climb-near st) f (peep st 'mf 0) fl (st 'py - eye-h) th (st 'th)
   face (two? c && (sin th * c 0 + cos th * c 1) / max 1e-9 (c 2) > 0.4)
   (? (!(two? c) || peep st 'fv 0.0 > 0.0 || (f != 0 && !face)) (pin st 'cling 0)
      (face && f != 0)
      (: ny (min (c 3 - 1.0) (fl + f * ladder-v * dt)) g (floor-at (column-at st (st 'px) (st 'pz)) (st 'px) (st 'pz) ny)
         down (f < 0 && (charm? g || gem? g) && ny <= g)
         (pins st 'py ((down ? g ny) + eye-h) 'fv 0.0 'gt (st 'mt) 'cling (down ? 0 1) 'mf 0))
      (peep st 'cling 0 = 1) (pins st 'fv 0.0 'gt (st 'mt))
      st))
 ; ..or flown, the editor's noclip: on the way the eye looks, up and down by 'mu, through
 ; anything, twice as fast
 fly-v (2.0 * walk-v)
 (flying? st) (peep st 'fly 0 = 1)
 (fly! st dt) (: f (peep st 'mf 0) s (peep st 'ms 0) u (peep st 'mu 0) n (sqrt (2 f + 2 s + 2 u)) th (st 'th) ph (st 'ph)
   k (fly-v * dt / max 1.0 n) cp (cos ph)
   _ (? (n > 0) (pins st 'px (st 'px + k * (f * cp * sin th + s * cos th)) 'py (st 'py + k * (f * sin ph + u))
                         'pz (st 'pz + k * (f * cp * cos th - s * sin th))))
   (pins st 'mf 0 'ms 0 'mu 0 'vx 0.0 'vz 0.0 'fv 0.0 'gv 0.0))
 ; a frame's motion: the shots in turn, each for its seconds, and nothing else moving till
 ; they are done; the frame of the cut already the level's
 (world-move st) (: cut (st 'cut) dt (peep st 'dt (1.0 / fps)) ct (peep st 'ct 0.0 + dt)
   (? (atom? cut) (falls! (heralds! (play-steps st))) (ct < <cut 'secs) (pin st 'ct ct)
      (atom? >cut) (play-steps (cue st)) (pins st 'cut >cut 'ct 0.0)))
 ; ..a slow frame moved in steps no longer than a twenty-fifth, each the frame's ways, so a long
 ; one strides little further at once than a quick one, and a frame a hair late is still one step
 step-dt 0.04
 (play-steps st) (: dt (peep st 'dt (1.0 / fps)) m (max 1 (int (ceil (dt / step-dt - 1e-6))))
   f (peep st 'mf 0) s (peep st 'ms 0) u (peep st 'mu 0)
   (? (m = 1) (play-move st)
      (: _ (pin st 'dt (dt / m)) _ (each ^m (_ \ (pins st 'mf f 'ms s 'mu u, play-move st))) (pin st 'dt dt))))
 ; ..the shots done: a waiting car's door opens on the cut, with its chime
 (cue st) (: _ (each (st 'cars) (s \ s 'ph = 'wait ? (pin s 't car-wait))) (pins st 'cut () 'ct 0.0))
 ; ..then the clock, each door toward open while the player is near it, or one opened by
 ; hand while it is, and the cars
 (play-move st) (: dt (peep st 'dt (1.0 / fps)) rl (roller? st) fly (flying? st) up (hoisting? st) kn (rl || peep st 'eye 'walk != 'walk)
   _ (fly || up || kn ? st (climb! st dt))
   _ (fly || up || kn || peep st 'cling 0 = 1 ? (pin st 'hv [0.0 0.0]))
   _ (? rl (roll! st dt) kn (kneel-play st dt) fly (fly! st dt) up (hoisting! st dt) (walk! st dt)) _ (rl ? st (surf-wrap! st)) _ (fly || kn ? st (pocket-cross! st)) lv (st 'lvl) x (st 'px) z (st 'pz)
   (go i) (: d (lv 'doors i) o (st 'doors i) p (P (d 'ax) (d 'c) 0.0 (0.5 * (d 'a + d 'b)))
             want (d 'hand @ 1 (peep (peep st 'opened {}) i 0 @ 1 1.0 0.0) (sq (p 0 - x) + sq (p 2 - z) < sq door-near ? 1.0 0.0))
             (want < o ? (max want (o - door-v * dt)) (min want (o + door-v * dt))))
   _ (pins st 'mt (st 'mt + dt) 'doors (map go ^#(lv 'doors)))
   _ (fly || rl ? st (grav-step st dt))
   _ (foldl (\ st i (lift-step st (lv 'lifts i) (st 'lifts i) dt)) st ^#(lv 'lifts))
   _ (drops! st dt)
   _ (resolve! st)
   _ (each (st 'gates) (s \ pin s 'g (s 'want < s 'g ? (max 0.0 (s 'g - swing-v * dt)) (min (1.0 * s 'want) (s 'g + swing-v * dt)))))
   _ (fly || kn ? st (lift-ride st))
   _ (fly || kn || hoisting? st || peep st 'cling 0 = 1 || riding? st ? st (floor-step st dt))
   _ (gait! st dt !(fly || kn || hoisting? st || peep st 'cling 0 = 1 || peep st 'fv 0.0 != 0.0 || peep st 'aloft 0 = 1))
   _ (wake-moved! st)
   _ (each (st 'balls) (b \ ball-step st b dt))
   _ (rl ? (surf-wrap! (cam! st)) st)
   _ (beam-step! st dt)
   (foldl (\ st i (car-step st (lv 'cars i) (st 'cars i) dt)) st ^#(lv 'cars)))
 ; ..a roller's: the ball pushed level at its top the way the eye faces, the force through its
 ; middle and its torque about it, no harder than roller-w watts at the speed it goes that
 ; way; and the eye drawn after it, cam-d behind on its line. the air and the watts hold a
 ; roller of radius 0.35 to some 7 metres a second on the flat
 cam-up 0.5                      ; how far over the land under it the eye keeps
 roller-m 3.8 roller-w 37.0 roller-e 0.15 roller-roll 0.1 cam-d 3.2
 (roller? st) (tablet? (peep (st 'lvl) 'roller ()))
 (player-of st) (filter (b \ b 'kind = 'player) (st 'balls) @ () () l <l)
 (roll! st dt) (: b (player-of st) f (peep st 'mf 0) s (peep st 'ms 0) n (sqrt (2 f + 2 s)) th (st 'th)
   u (n > 0 ? [((f * sin th + s * cos th) / n) 0.0 ((f * cos th - s * sin th) / n)] [0.0 0.0 0.0])
   F (n > 0 ? (min 1.0 n * min (st 'lvl 'roller 'push * roller-m * grav-at (st 'lvl) (b 'p 1)) (roller-w / max 1e-3 (dot (b 'v) u))) 0.0)
   _ (? (tablet? b) (: _ (pins b 'f (c* F u) 'tq (c* (b 'r * F) (cross [0.0 1.0 0.0] u)))
                      (n > 0 ? (: _ (pin b 'rest 0) (tablet? (peep b 'tb ()) ? (tb-wake (b 'tb)) 0)) 0)))
   (pins st 'mf 0 'ms 0))
 (cam! st) (: b (player-of st) (? (tablet? b) (: p (b 'p) e (c- p (c* cam-d (look-way st)))
                                               (pins st 'px (e 0) 'py (max (e 1) (max (p 1 + 0.25) (land-under st (e 0) (e 2) + cam-up))) 'pz (e 2) 'vx (b 'v 0) 'vz (b 'v 2)))
                                    st))
 ; ..the body's frame, on foot or not: a foot down sounds as the floor does
 (gait! st dt on) (: v (on ? (sqrt (2 (peep st 'vx 0.0) + 2 (peep st 'vz 0.0))) 0.0) _ (gesture-gait st dt v (running? st))
   (st 'foot = 1 && on ? (: k (foot-next (peep st 'stepv 0) (st 'sw)) (pin st 'stepv k, mix-cry st ("step " + show (feel-under st) + " " + show k) ())) st))
 ; ..a grav shaft carries who stands in it toward its floor, gathering speed and easing in; 'aloft 1 off that floor
 (grav-step st dt) (: x (st 'px) z (st 'pz) fl (st 'py - eye-h) v (peep st 'gv 0.0)
   in (filter (g \ g 'lo 0 < x && x < g 'hi 0 && g 'lo 2 < z && z < g 'hi 2) (st 'lvl 'gravs))
   (two? in
    ? (: g <in d ((g 'dir @ 'up (g 'hi 1) (g 'lo 1)) - fl)
         want ((d < 0.0 ? -1.0 1.0) * grav-v * sat (mag d / 0.8 + 0.08)) v2 (v + (want - v) * sat (3.0 * dt))
         m (v2 * dt) step (mag m > mag d ? d m)
         (pins st 'py (fl + step + eye-h) 'gv v2 'aloft (g 'lo 1 + 0.05 < fl + step ? 1 0)))
      (pins st 'gv 0.0 'aloft 0)))
 ; ..what the feet stand on: a step up climbed, a step down or an edge fallen from to what
 ; is under, a jump flown till it comes down on something; not in a grav shaft nor on a
 ; car's track, whose floors are their own
 climb-v 2.5 fall-g 9.8 fall-max 40.0 head-h 1.75
 ; ..how hard the level pulls at height y: straight between its gravity's points, held past
 ; their ends
 (grav-at lv y) (: ps (lv 'gravity) n #ps
   (? (n = 0) fall-g (y <= ps 0 0) (ps 0 1) (y >= ps (n - 1) 0) (ps (n - 1) 1)
      (: i (foldl (\ a k (ps k 0 <= y ? k a)) 0 ^n) p (ps i) q (ps (i + 1))
         (p 1 + (q 1 - p 1) * (y - p 0) / (q 0 - p 0)))))
 ; ..the top of the first solid on the way down from a to b, a fifth of a metre at a time and
 ; then by halves, or ()
 (landing bs x z a b) (: (air? y) (brush-medium bs [x y z] = 1) n (int ((a - b) / 0.2) + 1)
   (top s u) (foldl (\ q _ (: m (0.5 * (q 0 + q 1)) (air? m ? [(q 0) m] [m (q 1)]))) [s u] ^7 @ q (q 1))
   (go i) (? (i > n) () (: y (max b (a - 0.2 * i)) (air? y ? (go (i + 1)) (top y (min a (y + 0.2))))))
   (go 1))
 ; ..the top of the floor within a few steps of fl, by halves to a hair, or () for none; up
 ; from feet in a solid, down from feet in the air
 ; ..the brushes whose plan holds x z, in their order: all a point there can be in
 ; ..the brushes by the plan's cells, each cell's found the first time something is in it, in
 ; their order and near-m wider than the cell: (near-bs st x z) holds all a box about x z
 ; reaching near-m could meet. begun again for another list of them
 near-g 2.0 near-m 1.05
 (near-bs st x z) (: sc (st 'sc) bs (sc 'brushes) n (peep sc 'near ())
   t (tablet? n && n 'bs == bs ? n (: n {'bs bs 'cells {}} (pin sc 'near n, n)))
   i (int (floor (x / near-g))) j (int (floor (z / near-g))) k ((i + 8192) * 16384 + j + 8192) c (t 'cells)
   (peep c k 0 @ 0 (: x0 (i * near-g - near-m) x1 ((i + 1) * near-g + near-m) z0 (j * near-g - near-m) z1 ((j + 1) * near-g + near-m)
                      l (filter (b \ b 'lo 0 <= x1 && x0 <= b 'hi 0 && b 'lo 2 <= z1 && z0 <= b 'hi 2) bs)
                    (pin c k l, l))
             l l))
 (column-at st x z) (column (near-bs st x z) x z)
 (column bs x z) (filter (b \ b 'lo 0 <= x && x <= b 'hi 0 && b 'lo 2 <= z && z <= b 'hi 2) bs)
 (floor-at bs x z fl) (: (air? y) (brush-medium bs [x y z] = 1)
   (top a b) (foldl (\ q _ (: m (0.5 * (q 0 + q 1)) (air? m ? [(q 0) m] [m (q 1)]))) [a b] ^7 @ q (q 1))
   (dn i) (? (i > 12) () (air? (fl - 0.05 * i) ? (dn (i + 1)) (top (fl - 0.05 * i) (fl - 0.05 * (i - 1)))))
   (up i) (? (i > 7) fl (air? (fl + 0.05 * i) ? (top (fl + 0.05 * (i - 1)) (fl + 0.05 * i)) (up (i + 1))))
   (air? (fl - 0.01) && air? (fl + 0.01) ? (dn 1) (up 1)))
 (floor-step st dt) (: x (st 'px) z (st 'pz) fl (st 'py - eye-h) lv (st 'lvl)
   shaft (any (g \ g 'lo 0 < x && x < g 'hi 0 && g 'lo 2 < z && z < g 'hi 2) (lv 'gravs))
   (? (shaft || any (c \ car-track? c x z) (lv 'cars)) (pins st 'fv 0.0 'gt (st 'mt))
      (: bss (map (q \ [(column-at st (q 0) (q 1)) (q 0) (q 1)]) ([x z] . body-ring x z (tread st 'feet))) bs (bss 0 0)
         ; ..the floor under the middle, or under the feet's edge where that is a step higher
         (num? y) (charm? y || gem? y)
         (top l) (: m <l r (foldl (\ a y (num? y && !(num? a && a >= y) ? y a)) () >l)
                   (num? r && !(num? m && r <= m + 0.05) ? r m))
         f (top (map (c \ floor-at (c 0) (c 1) (c 2) fl) bss)) v (peep st 'fv 0.0) got (num? f)
         (? (got && v <= 0.0 && f > fl + 0.001) (pins st 'py (min f (fl + climb-v * dt) + eye-h) 'fv 0.0 'gt (st 'mt))
            (got && v <= 0.0 && f >= fl - 0.001) (pins st 'fv 0.0 'gt (st 'mt))
            (: v2 (max -fall-max (v - grav-at lv fl * dt)) n (fl + 0.5 * (v + v2) * dt)   ; the step's mean speed: the arc the same at any step
               ; ..rising, the head stops at what is over it; falling, the feet at the first
               ; floor on the way
               g (v2 < 0.0 && !(got && n <= f) ? (top (map (c \ landing (c 0) (c 1) (c 2) fl n) bss)) ())
               (? (v2 > 0.0 && brush-medium bs [x (n + head-h) z] != 1) (pin st 'fv 0.0)
                  (got && n <= f) (land! (pin st 'py (f + eye-h)) v2)
                  (num? g) (land! (pin st 'py (g + eye-h)) v2)
                  (pins st 'py (n + eye-h) 'fv v2)))))))
 ; ..come down at v: the eye sunk as hard as it hit and sprung back, a thump as the floor
 ; sounds, and a jump kept for it taken
 land-min 2.2 land-k 0.008 land-dip 0.18 dip-t 0.07
 (land! st v) (: s -v _ (pins st 'fv 0.0 'gt (st 'mt)) a (min land-dip (land-k * s))
   _ (? (s >= land-min) (mix-cry (a > 0.0 - dip st ? (pin st 'dip [a (st 'mt)]) st) (land-cry st s) ()))
   (st 'mt - peep st 'jq -9.0 <= jq-t ? (jump! st) st))
 ; ..how far the eye is sunk: down to the dip's depth at dip-t, and eased back
 (dip st) (st 'dip @ () 0.0 d (: u ((st 'mt - d 1) / dip-t) (u > 8.0 ? 0.0 -(d 0 * u * exp (1.0 - u)))))
 ; ..what the floor under the feet is: the brush the way down meets, its floor's texture's feel
 (feel-under st) (: bs (column-at st (st 'px) (st 'pz)) fl (st 'py - eye-h) h (brush-ray bs [(st 'px) (fl + 0.05) (st 'pz)] [0.0 -1.0 0.0])
   e (tablet? h ? (foldl (\ a e (e 0 @ 'floor e a)) () (bs (h 'b) 'skin)) ()) nm (two? e ? (e 1) 'floor)
   (foldl (\ a t (t 'name = nm ? (peep t 'feel 'hard) a)) 'hard (st 'lvl 'textures)))
 (land-cry st s) ("land " + show (feel-under st) + " " + show (? (s < 5.5) 0 (s < 10.0) 1 2))
 ; ..a ball's next moment: met by the player's feet it is kicked away along the line between,
 ; the harder as they came; then it falls, bounces off what is solid a little less each
 ; time, and rolls along the ground to a stop. a plush is taken for a ball of its size that
 ; stands as it lies, hardly bounces and stops where it lands, and held it looks at the player.
 ; a wisp falls as a plush does, and is never kicked
 (balls-new lv sc) ((map (p \ {'kind 'ball 'r ball-r 'p [(p 0) (p 1 + ball-r) (p 2)] 'v [0.0 0.0 0.0] 'q [1.0 0.0 0.0 0.0] 'kt -9.0 'rest 1 'pk ()})
                      (lv 'balls))
                 + map (p \ {'kind 'wisp 'r wisp-r 'p [(p 0) (p 1 + wisp-r) (p 2)] 'v [0.0 0.0 0.0] 'q [1.0 0.0 0.0 0.0] 'kt -9.0 'rest 1 'pk ()}) (lv 'wisps)
                 + map (i \ (: u (lv 'plushes i) a (u 'at) h (0.5 * u 'deg * pi / 180.0) r (sc 'plushes i 'r)
                              {'kind 'plush 'i i 'r r 'p [(a 0) (a 1 + r) (a 2)] 'v [0.0 0.0 0.0] 'q [(cos h) 0.0 (sin h) 0.0] 'kt -9.0 'rest 1 'pk ()}))
                       ^#(lv 'plushes)
                 + (lv 'roller @ () () o (: s (lv 'start) r (o 'r)
                                          [{'kind 'player 'r r 'p [(s 'at 0) (s 'y + r) (s 'at 1)] 'v [0.0 0.0 0.0] 'q [1.0 0.0 0.0 0.0] 'kt -9.0 'rest 0 'pk ()}])))
 (ball-step st b dt) (? (peep b 'held 0 = 1) (: h (0.5 * (st 'th + pi)) (pins b 'p (hand-at st b) 'pk () 'q (b 'kind @ 'plush [(cos h) 0.0 (sin h) 0.0] (b 'q))))
                        (b 'kind != 'wisp) (ball-wrap! (ball-loose st b dt) b)
                        (peep b 'in () = ()) (bowl! (ball-wrap! (ball-loose st b dt) b) b)
                        st)
 ; ..one gone past an end of a surface, round again, as a body is
 (ball-wrap! st b) (: sf (st 'sc 'surf) p (b 'p) (m v l) (v - l * floor (v / l))
   (? (!(tablet? sf) || p 1 < peep sf 'cut -1e9) st
      (: q [(m (p 0) (sf 'lx)) (p 1) (m (p 2) (sf 'lz))] (q = p ? st (pins b 'p q 'pk (), st)))))
 ; ..a wisp let fall over a brazier no other holds, kept in its bowl
 bowl-h 1.0
 (bowl! st b) (: bs (st 'lvl 'braziers) p (b 'p) taken (map (w \ peep w 'in ()) (st 'balls))
   (over? q) (: dx (p 0 - q 0) dz (p 2 - q 2) dy (p 1 - q 1 - bowl-h) (2 dx + 2 dz < 0.2 && -0.3 < dy && dy < 0.9))
   (filter (i \ !(elem i taken) && over? (bs i)) ^#bs @ () st l (seat! st b <l)))
 ; ..set in brazier i's bowl, out of the hands: its string plucked, a click from the bowl
 (seat! st b i) (: q (st 'lvl 'braziers i) r (st 'lvl 'resonance)
   _ (pins b 'held 0 'p [(q 0) (q 1 + bowl-h + b 'r) (q 2)] 'v [0.0 0.0 0.0] 'w [0.0 0.0 0.0] 'rest 1 'in i 'pk () 'set-t (st 'mt))
   _ (pin st 'wind ())
   _ (? (tablet? r) (: n (step-at st q) (pluck! st [(fits? st n ? 1 0) (primes n)])))
   (mix-cry st "click" [(q 0) (q 2)]))
 (pluck! st e) (pin st 'plucks (peep st 'plucks () + [e]))
 ; ..a brazier no wisp holds the eye's line meets within hold-reach, its number
 hold-reach 3.0
 (brazier-at st) (: e (eye-at st) d (look-way st) bs (st 'lvl 'braziers) taken (map (w \ peep w 'in ()) (st 'balls))
   (hit q) (any (j \ (: p (c+ e (c* (0.05 * j) d)) dx (p 0 - q 0) dz (p 2 - q 2)
                       (2 dx + 2 dz < 0.36 && q 1 - 0.1 < p 1 && p 1 < q 1 + bowl-h + 0.6)))
                ^(int (hold-reach / 0.05)))
   (filter (i \ !(elem i taken) && hit (bs i)) ^#bs @ () () l <l))
 (ball-loose st b dt) (: p (b 'p) r (b 'r) fl (st 'py - eye-h) dx (p 0 - st 'px) dz (p 2 - st 'pz) d (sqrt (2 dx + 2 dz))
   kick (!(roller? st) && b 'kind != 'wisp && d < body-r + r && p 1 - r < fl + 0.5 && st 'mt - b 'kt > 0.25)
   _ (? kick (: th (st 'th) n (d > 0.001 ? [(dx / d) (dz / d)] [(sin th) (cos th)])
                k (ball-kick + 1.3 * max 0.0 (peep st 'vx 0.0 * n 0 + peep st 'vz 0.0 * n 1))
                (pins b 'v [(k * n 0) (1.0 + 0.3 * k) (k * n 1)] 'kt (st 'mt) 'rest 0,
                 (b 'kind @ 'ball (mix-cry st "bounce" [(p 0) (p 2)]) st))))
   (b 'rest @ 1 st (ball-tumble st b dt)))
 ; ..a ball or a plush in hand: the left button takes the one looked at within reach; held, pressed it
 ; winds a throw, half a second to the hardest, and let go it flies; the right button lets
 ; it fall where it is
 reach 2.2 throw-lo 3.0 throw-hi 11.0 wind-t 0.5
 ; ..a door opened by hand the eye's line meets within reach, its number
 (door-at st) (: e (eye-at st) d (look-way st) ds (st 'lvl 'doors)
   ; ..the leaf where it stands, swung an about its hinge, a knob's reach either side of it
   (in? q an p) (: A (q 'ax @ 'z 0 2) m (0.5 * (q 'a + q 'b)) l (q 'c - 0.5 * q 'w) ca (cos an) sa (sin an)
     x (p A - l) y (p (2 - A) - m) u (x * ca + y * sa) v (y * ca - x * sa)
     (0.0 <= u && u <= q 'w && -0.12 <= v && v <= 0.12 && q 'y <= p 1 && p 1 <= q 'y + q 'h))
   (hit i) (: q (ds i) an (peep (peep st 'swing {}) i 1.0 * peep (st 'doors) i 0.0 * swing-wide)
     (q 'hand = 1 && any (j \ in? q an (c+ e (c* (0.05 * j) d))) ^(int (reach / 0.05))))
   (filter hit ^#ds @ () () l <l))
 ; ..what a tap does: a door opened by hand swung the other way; () where it meets none
 (touch st) (? (charm? (st 'dlg)) (pick! st (st 'dlg)) (peep st 'eye 'walk != 'walk) st (touch-at st))
 (touch-at st) (door-at st @ () (deck-at st @ () (switch-at st @ () (gate-at st @ () (grave-at st @ () (sleep-at st @ () (screen-at st @ () () k (screen! st k)) i (sleep! st i)) i (kneel! st i)) i (swing! st i)) i (send! st i)) _ (play! st))
   i (: o (peep st 'opened {}) q (st 'lvl 'doors i) m (0.5 * (q 'a + q 'b)) p (P (q 'ax) (q 'c) 0.0 m)
        (copy t) (foldl (\ u k (pin u k (t k))) {} (keys t)) opening (peep o i 0 = 0)
        ; ..opened its way out, or with none away from the eye, the way it swung kept as it shuts
        ac (q 'ax @ 'z (st 'pz) (st 'px)) w (opening ? (q 'out @ 0.0 (ac > m ? -1.0 1.0) (q 'out)) (peep (peep st 'swing {}) i 1.0))
        _ (pin st 'swing (pin (copy (peep st 'swing {})) i w))
        (mix-cry (pin st 'opened (pin (copy o) i (opening ? 1 0))) "thud" [(p 0) (p 2)])))
 ; ..a deck the eye's line meets within reach; tapped, the loop begun afresh, or stopped.
 ; the loop is made from a die cast by the clock as the level loads, so the tap waits on
 ; nothing
 (deck-at st) (: e (eye-at st) d (look-way st) (in? b p) (all (k \ b 0 k - 0.03 <= p k && p k <= b 1 k + 0.03) ^3)
   (filter (b \ any (j \ in? b (c+ e (c* (0.05 * j) d))) ^(int (reach / 0.05))) (st 'lvl 'decks) @ () () l <l))
 (play! st) (: m (st 'music) _ (? (!(tablet? m) && st 'vined = ()) (pin st 'vined (st 'mt)))
   (mix-cry (? (tablet? m) (pin st 'music ())
               (: d (st 'loop @ () (: d (loop-new ()) (pin st 'loop d, d)) d d) (pin st 'music {'d d 'n 0 'g 0.0})))
            "click" ()))
 ; ..the loop: 0 not playing, 1 playing, 2 playing on with all of it worn away
 (world-loop st) (: m (st 'music) (? (!(tablet? m)) 0.0 (m 'n < song-rate * m 'd 'gone) 1.0 2.0))
 (loop-new _) (decay-new (clock 0 % 1000003 * 0.00731 + 0.5))
 ; ..an iron gate's leaf the eye's line meets within reach, or passes just over, its number;
 ; tapped, it swings the other way
 (gate-at st) (: e (eye-at st) d (look-way st) gs (st 'lvl 'gates)
   (hit i) (: s (gate-seg (gs i) (st 'gates i))
             (any (j \ (: p (c+ e (c* (0.05 * j) d)) (s 5 <= p 1 && p 1 <= s 4 + 0.2 && seg-gap s [(p 0) (p 2)] < 0.08))) ^(int (reach / 0.05))))
   (filter hit ^#gs @ () () l <l))
 (swing! st i) (: s (st 'gates i) _ (pin s 'want (1 - s 'want)) st)
 ; --- a grave: its headstone tapped, a slow walk to before its face and down on the knees,
 ;     facing it, the gaze settling on it; then its name and the choices, to weep or to
 ;     leave. k j or w s go between them, 1 or 2, enter or a tap take one, and a walking
 ;     key or space stands again ---
 grave-acts ["weep" "leave"]
 ; ..a headstone, or the air just over it, the eye's line meets within reach, its number
 (grave-at st) (: e (eye-at st) d (look-way st) gs (st 'lvl 'graves)
   (on? g p) (: a (g 'deg * pi / 180.0) q (g 'at) dx (p 0 - q 0) dz (p 2 - q 2) u (dx * cos a - dz * sin a) v (dx * sin a + dz * cos a)
     (mag u < 0.21 && mag v < 0.15 && q 1 - 0.1 <= p 1 && p 1 <= q 1 + 0.65))
   (hit i) (any (j \ on? (gs i) (c+ e (c* (0.05 * j) d))) ^(int (reach / 0.05)))
   (filter hit ^#gs @ () () l <l))
 ; ..the ground the eye kneels on, found from where its feet stood
 (grave-ground st) (: f (peep st 'kf (st 'py - eye-h)) bs (st 'sc 'brushes)
   (\ x z (: g (floor-at (column bs x z) x z f) (charm? g || gem? g ? g f))))
 (kneel! st i) (: g (st 'lvl 'graves i) q (g 'at) a (g 'deg * pi / 180.0)
   kx (q 0 + kneel-gap * sin a) kz (q 2 + kneel-gap * cos a)
   _ (pins st 'grave i 'sel 0 'kf (st 'py - eye-h) 'mf 0 'ms 0 'vx 0.0 'vz 0.0 'fv 0.0)
   gr (grave-ground st) mv (gesture-kneel st [kx kz] [(q 0) (q 2)] gr kneel-h) T (mv 'ph 2 0)
   dn (atan2 (gr kx kz + kneel-h - q 1 - 0.25) kneel-gap)
   (gesture-begin st (pins mv 'dlg 1 'ph [[0.0 (st 'ph)] [0.6 -0.12] [T -0.3] [(T + 0.9) (0.1 - dn)] [(T + 1.9) -dn]])))
 (grave-key st a) (: c (st 'dlg)
   (a @ 'forward (pin st 'dlg (1 - c)) 'back (pin st 'dlg (1 - c)) 'weep (weep! st) 'leave (rise! st)
        'choose (pick! st c) 'tap (pick! st c) 'jump (rise! st) st))
 (kneeling-key st a) (st 'eye = 'kneel && elem a ['forward 'back 'strafe-left 'strafe-right 'jump 'leave] ? (rise! st) st)
 (pick! st c) (c @ 0 (weep! st) (rise! st))
 (weep! st) (: _ (pins st 'dlg () 'sel 0) (gesture-begin st (pin (gesture-act st (gesture-acts 'weep)) 'dlg 1)))
 (rise! st) (: _ (pins st 'dlg () 'dlg-at () 'sel 1) (gesture-begin st (gesture-stand st (grave-ground st) eye-h)))
 ; ..a frame of the eye's own move, and the choices back a pause after one that brings them
 (kneel-play st dt) (: mv (peep st 'mv {}) was (st 'eye)
   _ (was @ 'move (gesture-play st dt (\ s k (k @ 'tear (tear! s) s))))
   (? (was = 'move && st 'eye != 'move && peep mv 'dlg 0) (pin st 'dlg-at (st 'mt + dlg-pause))
      (st 'eye = 'kneel && gem? (st 'dlg-at) && st 'dlg-at <= st 'mt) (pins st 'dlg (peep st 'sel 0) 'dlg-at ())
      (st 'eye = 'walk) (pins st 'gt (st 'mt) 'fv 0.0)
      (st 'eye = 'lie && charm? (st 'sleep)) (: q (st 'lvl 'sleeps (st 'sleep)) (go! st (q 'file) (q 'entry)))
      st))
 ; --- a bed: lain on from beside it, and got up from on its left, looking toward its head.
 ;     q a mattress's 'at, the middle of its foot, and 'deg; s -1.0 its left or 1.0 its right ---
 (bed-of q s) (: a (q 'at) t (q 'deg * pi / 180.0) f [(sin t) (cos t)] r [(cos t) -(sin t)] w (0.5 * mattress-w)
   (on u v) [(a 0 + s * u * r 0 + v * f 0) (a 2 + s * u * r 1 + v * f 1)]
   {'side (on (w + 0.45) (0.45 * mattress-l)) 'edge (on (w - 0.25) (0.45 * mattress-l)) 'head (on 0.0 (mattress-l - 0.4))
    'th (t + pi) 'top (a 1 + mattress-h)})
 ; ..a bed to sleep in the eye's line meets within reach, its number; tapped, the eye lies
 ; down on it from the side it stands, then goes on where the bed leads
 ; ..a switched screen the eye's line meets within reach, its key; tapped, turned on or off
 (screen-at st) (: e (eye-at st) d (look-way st) ss (filter (a \ peep a 'switch 0 = 1) (st 'lvl 'ads))
   (in? a p) (: n (unit (c- (a 'np) (a 'at))) u (unit (c- (a 'up) (a 'at))) r (cross n u) q (c- p (a 'at))
     (abs (dot q n) <= 0.1 && abs (dot q u) <= 0.5 * a 'h + 0.05 && abs (dot q r) <= 0.5 * a 'w + 0.05))
   (filter (a \ any (j \ in? a (c+ e (c* (0.05 * j) d))) ^(int (reach / 0.05))) ss @ () () l (show (<l 'at))))
 (screen! st k) (: o (peep st 'screens {}) (copy t) (foldl (\ u j (pin u j (t j))) {} (keys t))
   (mix-cry (pin st 'screens (pin (copy o) k (1 - peep o k 0))) "click" ()))
 (sleep-at st) (: e (eye-at st) d (look-way st) qs (st 'lvl 'sleeps)
   (on? q p) (: a (q 'at) t (q 'deg * pi / 180.0) dx (p 0 - a 0) dz (p 2 - a 2) u (dx * cos t - dz * sin t) v (dx * sin t + dz * cos t)
     (abs u <= 0.5 * mattress-w && 0.0 <= v && v <= mattress-l && a 1 <= p 1 && p 1 <= a 1 + mattress-h + 0.05))
   (hit i) (any (j \ on? (qs i) (c+ e (c* (0.05 * j) d))) ^(int (reach / 0.05)))
   (filter hit ^#qs @ () () l <l))
 (sleep! st i) (: q (st 'lvl 'sleeps i) a (q 'at) t (q 'deg * pi / 180.0)
   s ((st 'px - a 0) * cos t - (st 'pz - a 2) * sin t < 0.0 ? -1.0 1.0)
   _ (pins st 'sleep i 'mf 0 'ms 0 'vx 0.0 'vz 0.0 'fv 0.0)
   (gesture-begin st (gesture-lie st (bed-of q s))))
 ; --- the way between levels: go! leaves for file's entry, () its start; world-go walks there
 ;     next. a level is come to at the entry named, its shots passed by, and in a bed the eye
 ;     wakes in it and gets up ---
 (go! st file nm) (pins st 'goto [(st 'dir + file) nm] 'done 1)
 (entry-of lv nm) (filter (e \ e 'name = nm) (lv 'entries) @ () () l <l)
 (entered lv nm) (entry-of lv nm @ () lv
   e (pin (foldl (\ u k (pin u k (lv k))) {} (keys lv)) 'start {'at (e 'at) 'y (e 'y) 'deg (e 'deg) 'pitch (e 'pitch)}))
 ; ..come by an entry, the level's cars have already left
 (arrive! st nm) (entry-of (st 'lvl) nm @ () st
   e (: _ (pin st 'cars (map (c \ {'ph 'gone 't 0.0 'door 0.0 'o (c 'leave) 'v 0.0}) (st 'lvl 'cars)))
   (? (!(peep e 'bed 0)) st
        (: b (bed-of {'at (e 'foot) 'deg (e 'deg)} -1.0) h (b 'head)
           _ (pins st 'px (h 0) 'pz (h 1) 'py (b 'top + 0.18) 'th (b 'th) 'ph 1.45)
           (gesture-begin st (gesture-wake b (e 'y + eye-h)))))))
 ; --- a herald: once the eye comes within its reach it makes for the eye, faster and
 ;     faster, and meeting it goes on where it leads. drawn flat, facing the eye ---
 herald-a 14.0 herald-meet 0.45
 (heralds! st) (: hs (st 'lvl 'heralds) dt (peep st 'dt (1.0 / fps)) e (eye-at st)
   ss (st 'hs @ () (: l (map (h \ {'p (h 'at) 'on 0 'v 0.0}) hs) (pin st 'hs l, l)) l l)
   (step i) (: h (hs i) q (ss i) d (c- e (q 'p)) n (sqrt (dot d d))
     (? (st 'done) st
        (n < herald-meet && q 'on) (go! st (h 'file) (h 'entry))
        (!(q 'on)) (n < h 'reach ? (pin q 'on 1) q)
        (: v (q 'v + herald-a * dt) (pins q 'v v 'p (c+ (q 'p) (c* (min 1.0 (v * dt / n)) d))))))
   (#hs = #ss ? (each ^#hs step) (pin st 'hs ()), st))
 ; ..a fall: once the feet are below a level's fall's height, it is left
 (falls! st) (: fs (st 'lvl 'falls)
   (? (atom? fs || peep st 'done 0) st (st 'py - eye-h < <fs 'y) (go! st (<fs 'file) (<fs 'entry)) st))
 (heralds-of st) (: hs (st 'hs) ts (st 'sc 'heralds) th (st 'th) ph (st 'ph)
   r [(cos th) 0.0 -(sin th)] u [-(sin th * sin ph) (cos ph) -(cos th * sin ph)]
   (one i) (: q (hs i) t (ts i) z (0.5 * st 'lvl 'heralds i 'size) p (q 'p) W (t 1) H (t 2)
     (at a b x y) (c+ p (c+ (c* (a * z) r) (c* (b * z) u)) @ c [(c 0) (c 1) (c 2) x y 0.0 1.0 0.0 1.0 1.0 1.0])
     (mesh-shine (mesh-pack (mesh [(at -1.0 1.0 0.0 0.0) (at 1.0 1.0 W 0.0) (at 1.0 -1.0 W H) (at -1.0 -1.0 0.0 H)]
                                  [[0 1 2 (t 0)] [0 2 3 (t 0)] [0 2 1 (t 0)] [0 3 2 (t 0)]]))
                 1.0))
   (#hs = #ts ? (map one (filter (i \ hs i 'on) ^#hs)) ()))
 ; ..tears: one from under the eye as it weeps, falling till it meets the ground, and there
 ; a dark patch soaking in, dried from its edge in a few seconds
 tear-c [0.26 0.33 0.46] wet-c [0.02 0.035 0.02] tear-dry 1.5 tear-gone 5.0
 (tear! st) (: n (peep st 'nd 0) (j k) (sin ((n * 7 + k) * 12.9898) * 43758.5453 @ q (q - floor q))
   th (st 'th) f [(sin th) 0.0 (cos th)] sd [(cos th) 0.0 -(sin th)] e [(st 'px) (st 'py) (st 'pz)]
   p (c+ (c+ e (c* 0.12 f)) (c+ [0.0 -0.08 0.0] (c* (0.06 * (j 1 - 0.5)) sd)))
   (pins st 'nd (n + 1) 'drops ({'p p 'v (c+ [0.0 -0.1 0.0] (c* (0.3 + 0.1 * j 2) f)) 'r 0.008} . st 'drops)))
 (drops! st dt) (: mt (st 'mt) ds (st 'drops) sp (st 'splats)
   (? (atom? ds && atom? sp) st
      (: gr (grave-ground st)
         moved (map (d \ (: v (c+ (d 'v) [0.0 (-9.8 * dt) 0.0]) p (c+ (d 'p) (c* dt v)) h (gr (p 0) (p 2))
                            (p 1 <= h ? {'splat 1 'p [(p 0) (h + 0.012) (p 2)] 'r (4.5 * d 'r) 'born mt} {'p p 'v v 'r (d 'r)})))
                    ds)
         (pins st 'drops (filter (d \ !(peep d 'splat 0)) moved)
                  'splats (take 40 (filter (d \ peep d 'splat 0) moved + filter (d \ mt - d 'born < tear-gone) sp))))))
 ; ..as triangles for the frame, seen from either side: a falling tear a small diamond, a
 ; fallen one a ragged patch; () for none
 (tears-of st) (: mt (st 'mt) (vx p c) [(p 0) (p 1) (p 2) 0.0 0.0 (c 0) (c 1) (c 2)]
   (both n l) (catmap (t \ [[(n + t 0) (n + t 1) (n + t 2) -1] [(n + t 0) (n + t 2) (n + t 1) -1]]) l)
   (gem d n) (: p (d 'p) r (d 'r)
     [(map (o \ vx (c+ p o) tear-c) [[r 0.0 0.0] [-r 0.0 0.0] [0.0 (1.8 * r) 0.0] [0.0 (-1.8 * r) 0.0] [0.0 0.0 r] [0.0 0.0 -r]])
      (both n [[0 2 4] [4 2 1] [1 2 5] [5 2 0] [4 3 0] [1 3 4] [5 3 1] [0 3 5]])])
   (patch d n) (: p (d 'p) r (d 'r * (1.0 - max 0.0 (min 1.0 ((mt - d 'born - tear-dry) / (tear-gone - tear-dry)))))
     [([(vx p wet-c)] + map (k \ (: a (k * pi / 3.0) q (r * (0.7 + 0.3 * sin (p 0 * 91.0 + k * 2.3))) (vx (c+ p [(q * cos a) 0.0 (q * sin a)]) wet-c))) ^6)
      (both n (map (k \ [0 (1 + k) (1 + (k + 1) % 6)]) ^6))])
   ps (foldl (\ a d (: g (peep d 'splat 0 ? (patch d (a 2)) (gem d (a 2))) [(a 0 + g 0) (a 1 + g 1) (a 2 + #(g 0))]))
             [() () 0] (st 'drops + st 'splats))
   (ps 2 @ 0 () [(gem-tray [(8 * ps 2)] (cats (ps 0))) (star-tray [(4 * #(ps 1))] (cats (ps 1)))]))
 ; ..the choices as lines 0 to 5, centred a third of the way up: the name, then each choice,
 ; the marked one pointed at; in cells view's bands, under kitty text over the picture
 ; darkened, blanked the frame they are put away
 (grave-line st j) (: c (st 'dlg) nm (st 'lvl 'graves (st 'grave) 'name)
   (j @ 1 (pad "" ((22 - vlen nm) // 2) " " + nm) 3 ((c @ 0 " › " "   ") + "1  " + grave-acts 0) 4 ((c @ 1 " › " "   ") + "2  " + grave-acts 1) ""))
 (grave-hi? st j) (j = 1 || j - 3 = st 'dlg)
 (grave-bands st r0 c0 bw bh) (: pen (view-pen (st 'deep)) bg (pen [22 17 14 233]) hi (pen [244 234 216 230]) lo (pen [156 144 128 245])
   (charm? (st 'dlg) ? (map (j \ [(r0 + j) [c0 (con-cells (pad (grave-line st j) bw " ")) (grave-hi? st j ? hi lo) bg]]) ^bh) ()))
 (grave-text st r0 c0 bw bh) (: hi "[1;38;2;244;234;216m" lo "[22;38;2;156;144;128m"
   (at j) (esc + "[" + show (r0 + j + 1) + ";" + show (c0 + 1) + "H")
   (? (charm? (st 'dlg)) (foldl (\ o j (o + at j + esc + "[49m" + esc + (grave-hi? st j ? hi lo) + pad (grave-line st j) bw " ")) "" ^bh + esc + "[0m")
      (peep st 'shut 2 = 1) (foldl (\ o j (o + at j + esc + "[0m" + pad "" bw " ")) "" ^bh)
      ""))
 (dim-box f W x0 y0 bw bh) (: i (iota (bw * bh)) ix ((y0 + i // bw) * W + x0 + i % bw) v (f ix)
   (pin f ix ((((v >> 16 & 255) * 2 // 5) << 16) | (((v >> 8 & 255) * 2 // 5) << 8) | ((v & 255) * 2 // 5))))
 (look-way st) (: th (st 'th) ph (st 'ph) [(sin th * cos ph) (sin ph) (cos th * cos ph)])
 (eye-at st) [(st 'px) (st 'py) (st 'pz)]
 (wind-k st) (st 'wind @ () 0.0 t0 (min 1.0 ((st 'mt - t0) / wind-t)))
 ; ..where the hands hold it: out before the feet, so let fall it is not kicked, high as the
 ; look, drawn back and down as it winds
 (hand-at st b) (: k (wind-k st) th (st 'th) g (b 'r - ball-r) f (0.45 + 2.0 * g - 0.15 * k) e (eye-at st)
   [(e 0 + f * sin th) (e 1 + 0.5 * sin (st 'ph) - 0.28 - g - 0.1 * k) (e 2 + f * cos th)])
 (world-mouse st ev bt) (: h (filter (b \ peep b 'held 0 = 1) (st 'balls))
   (? (ev = 'press && bt = 1 && atom? h) (touch st @ () (ball-take st) t t)
      (ev = 'press && bt = 1 && <h 'kind = 'wisp && brazier-at st != ()) (seat! st <h (brazier-at st))
      (ev = 'press && bt = 1) (pin st 'wind (st 'mt))
      (ev = 'release && bt = 1 && two? h && st 'wind != ()) (ball-go st <h (throw-lo + (throw-hi - throw-lo) * wind-k st))
      (ev = 'cancel) (pin st 'wind ())
      (ev = 'press && bt = 3 && two? h) (ball-go st <h 0.0)
      st))
 ; ..a tap, or its key, with no button to it: what is looked at used, else taken; with a
 ; thing in hand, a wisp set in the brazier looked at, else what is looked at used, else let fall
 (tap! st) (: h (filter (b \ peep b 'held 0 = 1) (st 'balls)) i (two? h && <h 'kind = 'wisp ? (brazier-at st) ())
   (? (charm? i) (seat! st <h i)
      (touch st @ () (two? h ? (ball-go st <h 0.0) (ball-take st)) t t)))
 ; ..on foot, the stick as it leans: x right and y ahead, 1 a key's; past its rim a sprint
 (world-walks? st) (!(two? (st 'cut)) && !(charm? (st 'dlg)) && peep st 'eye 'walk = 'walk)
 (world-lean st x y run) (pins st 'mf (peep st 'mf 0 + y) 'ms (peep st 'ms 0 + x), run ? (pin st 'run-at (st 'mt)) st)
 ; ..whether a jump may be had now, and a touch's: p what that said as it came down, good yet though a ledge
 ; was run off since, but for a jump made since
 (world-poised st) (can-jump? st)
 (world-hop st p) (? (two? (st 'cut) || flying? st || !(world-walks? st)) (world-step st 'jump)
                     (p && !(hoisting? st) && peep st 'gv 0.0 = 0.0 && peep st 'gt -9.0 > -9.0) (jump! st)
                     (world-step st 'jump))
 ; ..whether a held touch is the button: a thing in hand, and the walk's
 (world-winds? st) (any (b \ peep b 'held 0 = 1) (st 'balls) && world-walks? st)
 ; ..the nearest ball the eye's line passes within a hand of, no further than reach; a wisp
 ; within a wider hand and hold-reach
 (ball-take st) (: e (eye-at st) d (look-way st)
   (hit b) (: w (c+ (b 'p) (c* -1.0 e)) s (dot w d) m (c+ w (c* -s d)) ws (b 'kind = 'wisp)
             (0.0 < s && s < (ws ? hold-reach reach) && dot m m < sq (b 'r + (ws ? 0.32 0.18)) ? s ()))
   hs (filter (q \ q 0 != ()) (map (b \ [(hit b) b]) (st 'balls)))
   (? (atom? hs) st
      (: b (foldl (\ a q (q 0 < a 0 ? q a)) <hs >hs 1)
         _ (pins b 'held 1 'rest 0 'in () 'v [0.0 0.0 0.0] 'w [0.0 0.0 0.0])
         (pin st 'wind ()))))
 ; ..let go along the look at v, with the walk's own; from inside the body where the hands
 ; are in a wall
 (ball-go st b v) (: hp (hand-at st b) bs (st 'sc 'brushes)
   p (brush-medium bs hp @ 1 hp (c+ (eye-at st) [0.0 -0.3 0.0]))
   _ (pins b 'held 0 'rest 0 'kt (st 'mt) 'p p 'pk ()
           'v (c+ (c* v (look-way st)) [(peep st 'vx 0.0) 0.0 (peep st 'vz 0.0)]))
   (pin st 'wind ()))
 ; ..each door's leaf as a wall in the plan [x0 z0 x1 z1 top foot]: slid along its wall as
 ; far as it is open, or one opened by hand swung on its hinge away from who opened it
 (door-segs st) (: lv (st 'lvl) sw (peep st 'swing {})
   (map (i \ (: d (lv 'doors i) t (st 'doors i) w (d 'w) l0 (d 'c - 0.5 * w) m (0.5 * (d 'a + d 'b))
               (xz al ac) (d 'ax @ 'z [al ac] [ac al])
               ab (? (d 'hand = 1) (: an (peep sw i 1.0 * t * swing-wide) [(xz l0 m) (xz (l0 + w * cos an) (m + w * sin an))])
                     (: o (t * (w - 0.05)) [(xz (l0 + o) m) (xz (l0 + o + w) m)]))
               [(ab 0 0) (ab 0 1) (ab 1 0) (ab 1 1) (d 'y + d 'h) (d 'y)]))
        ^#(lv 'doors)))
 ; ..a flat face of corners ps as a slab t either side of it, walled along each edge
 (face-slab ps t) (: n (unit (cross (c- (ps 2) (ps 0)) (c- (ps 1) (ps 0)))) k #ps
   m (c* (1.0 / k) (foldl c+ [0.0 0.0 0.0] ps))
   (edge i) (: a (ps i) b (ps ((i + 1) % k)) o (unit (cross (c- b a) n)) o2 (dot o (c- m a) > 0.0 ? (c* -1.0 o) o) [o2 (dot o2 a)])
   ([[n (dot n m + t)] [(c* -1.0 n) (t - dot n m)]] + map edge ^k))
 ; ..a car's walls, floor, roof, glass and door leaves where it has got to on its track, each a
 ; face [corners]; none once it is gone
 (car-faces c s) (: A (c 'ax) h (peep c 'hull () @ () (: h (car-hull c) (pin c 'hull h, h)) h h)
   u (along A) (at p d) (c+ p (c* d u))
   m (h 'cd) dc (c 'dc) w (c 'dw) y0 (c 'y0) y1 (y0 + c 'dh)
   (leaf e) (: l0 (e < 0.0 ? (dc - 0.5 * w) dc) l1 (e < 0.0 ? dc (dc + 0.5 * w)) d (s 'o + e * s 'door * (0.5 * w - 0.05))
     (map (q \ at q d) [(P A l0 y0 m) (P A l1 y0 m) (P A l1 y1 m) (P A l0 y1 m)]))
   (s 'ph = 'gone ? () (map (f \ map (q \ at q (s 'o)) (take 4 f)) (h 'solid + h 'glass) + map leaf [-1.0 1.0])))
 ; ..how fast it goes along its track
 (car-vel c s) (s 'ph = 'go ? (c* ((c 'leave < 0.0 ? -1.0 1.0) * s 'v) (along (c 'ax))) [0.0 0.0 0.0])
 ; ..its span where it has got to, [lo hi], with a hand's room
 (car-box c s) (: u (along (c 'ax)) d (s 'o) (P2 a y ac) (c+ (P (c 'ax) a y ac) (c* d u))
   lo (P2 (c 'a0) (c 'y0) (c 'c0)) hi (P2 (c 'a1) (c 'y1) (c 'c1))
   [(map (k \ min (lo k) (hi k) - 0.3) ^3) (map (k \ max (lo k) (hi k) + 0.3) ^3)])
 ; ..what in the level moves, each a box [lo hi] in the same order frame to frame: the gates'
 ; and doors' leaves, the lifts' parts and the cars. one that moved since the last frame wakes what rests where it
 ; was or is, so the rest falls or is pushed as anywhere; a new kind of thing that moves lists
 ; its boxes here and nothing else
 (moving-boxes st) (: lv (st 'lvl)
   (seg-box q) [[(min (q 0) (q 2)) (q 5) (min (q 1) (q 3))] [(max (q 0) (q 2)) (q 4) (max (q 1) (q 3))]]
   (map (i \ seg-box (gate-seg (lv 'gates i) (st 'gates i))) ^#(lv 'gates) + map seg-box (door-segs st)
    + catmap (i \ lift-boxes (lv 'lifts i) (st 'lifts i)) ^#(peep lv 'lifts ())
    + map (i \ car-box (lv 'cars i) (st 'cars i)) ^#(peep lv 'cars ())))
 (wake-moved! st) (: now (moving-boxes st) was (peep st 'mvb ()) _ (pin st 'mvb now)
   ; ..and how fast each lift rises, from where it was
   lo0 (peep st 'lift-o ()) los (map (s \ s 'o) (st 'lifts)) dt (peep st 'dt (1.0 / fps))
   _ (pins st 'lift-o los 'lift-v (#lo0 = #los ? (map (i \ (los i - lo0 i) / dt) ^#los) (map (_ \ 0.0) los)))
   ch (? (#now != #was) () (filter two? (map (i \ (now i = was i ? () [(map (k \ min (now i 0 k) (was i 0 k)) ^3) (map (k \ max (now i 1 k) (was i 1 k)) ^3)])) ^#now)))
   (by? b q) (: p (b 'p) m (b 'r + 0.05) (all (k \ q 0 k - m < p k && p k < q 1 k + m) ^3))
   (each (filter (b \ b 'rest = 1 && peep b 'held 0 = 0 && peep b 'in () = () && any (by? b) ch) (st 'balls))
         (b \ (pin b 'rest 0, tablet? (peep b 'tb ()) ? (tb-wake (b 'tb)) 0))))
 ; ..a loose thing's next moment by tumble: a body of its own against the faces of the brushes
 ; near it and their land, made again when it is in another cell's, and the panes; pulled as
 ; the level pulls at its height, and heard where it comes off something hard. a ball is a
 ; ball, a wisp one that hardly bounces and soon stops, a plush a box as wide as it reaches
 ; and as high as it stands, soft and slow to slide, landing as it stands
 ball-m 0.6 ball-mu 0.6 ball-roll 0.05
 air-k (0.5 * 1.2 * 0.47)                ; half the air's density times a ball's drag
 (thing-of st b) (b 'kind @ 'plush (: w (st 'sc 'plushes (b 'i) 'w) o (tb-box (b 'p) [w (b 'r) w] 0.3)
                                    (pins o 'e plush-e 'mu 0.9 'ii [(0.001 * o 'ii 0) (o 'ii 1) (0.001 * o 'ii 2)]))   ; ..hard to tip, so its corners share its weight
                       'wisp (pins (tb-sphere (b 'p) (b 'r) 0.1) 'e plush-e 'mu 0.8 'roll 0.3)
                       'player (pins (tb-sphere (b 'p) (b 'r) roller-m) 'e roller-e 'mu 1.0 'roll roller-roll)
                       (pins (tb-sphere (b 'p) (b 'r) ball-m) 'e ball-e 'mu ball-mu 'roll ball-roll))
 ; ..the land's triangles over the cell's box, as faces: each solid under, none where a later
 ; brush carves under it, so a well through the land is open
 (land-faces bs x z) (: i (floor (x / near-g)) j (floor (z / near-g))
   x0 (i * near-g - near-m) x1 ((i + 1) * near-g + near-m) z0 (j * near-g - near-m) z1 ((j + 1) * near-g + near-m)
   (keys-of L) (: a (floor (x0 / 2.0)) b (floor (x1 / 2.0)) c (floor (z0 / 2.0)) d (floor (z1 / 2.0))
     (catmap (u \ map (v \ (a + u + 4096) * 8192 + c + v + 4096) ^(d - c + 1)) ^(b - a + 1)))
   (catmap (B \ (: L (B 'land) is (foldl (\ t k (foldl (\ t q (pin t q 1)) t (peep (L 'cells) k ()))) {} (keys-of L))
                   (catmap (q \ (: t (L 'tris q) m (c* (1.0 / 3.0) (c+ (c+ (t 0) (t 1)) (t 2))) n (unit (cross (c- (t 2) (t 0)) (c- (t 1) (t 0))))
                                  (brush-medium bs [(m 0) (m 1 - 0.05) (m 2)] = 1 ? () [[t (n 1 < 0.0 ? (c* -1.0 n) n)]])))
                           (sort (keys is)))))
           (filter (B \ tablet? (B 'land)) bs)))
 (ball-faces st b) (: p (b 'p) bs (near-bs st (p 0) (p 2)) w (peep b 'tw ())
   (? (tablet? w && w 'bs == bs) (w 'W)
      (: W (tb-world [] (map (q \ [[[1.0 0.0 0.0] (q 'hi 0)] [[-1.0 0.0 0.0] (0.0 - q 'lo 0)] [[0.0 1.0 0.0] (q 'hi 1)]
                                   [[0.0 -1.0 0.0] (0.0 - q 'lo 1)] [[0.0 0.0 1.0] (q 'hi 2)] [[0.0 0.0 -1.0] (0.0 - q 'lo 2)]])
                             (st 'lvl 'panes)))
         _ (tb-faces W (map (f \ [(f 0) (f 1)]) (brush-faces bs) + land-faces bs (p 0) (p 2)))
         (pins W 'pb (W 'brushes) 'ws (), pin b 'tw {'bs bs 'W W}, W))))
 ; ..a wall in the plan, a fence's run, a gate's leaf or a headstone, as a slab wall-t thick
 ; from its foot to its top
 wall-t 0.03
 (wall-slab s) (: dx (s 2 - s 0) dz (s 3 - s 1) l (sqrt (2 dx + 2 dz)) t [(dx / l) 0.0 (dz / l)] n [(0.0 - dz / l) 0.0 (dx / l)]
   a [(s 0) 0.0 (s 1)] b [(s 2) 0.0 (s 3)]
   [[n (dot n a + wall-t)] [(c* -1.0 n) (wall-t - dot n a)] [t (dot t b + wall-t)] [(c* -1.0 t) (wall-t - dot t a)]
    [[0.0 1.0 0.0] (s 4)] [[0.0 -1.0 0.0] (0.0 - s 5)]])
 ; ..a box [lo hi] as a brush's planes
 (box-planes lo hi) [[[1.0 0.0 0.0] (hi 0)] [[-1.0 0.0 0.0] (0.0 - lo 0)] [[0.0 1.0 0.0] (hi 1)]
                     [[0.0 -1.0 0.0] (0.0 - lo 1)] [[0.0 0.0 1.0] (hi 2)] [[0.0 0.0 -1.0] (0.0 - lo 2)]]
 ; ..a trunk's piece [a b r] as an eight-sided post along it, round it, capped at its ends; one
 ; from the ground sunk a metre under it, so nothing on the ground is pushed down off its foot
 (trunk-planes s ft) (: a (s 0) b (s 1) r (s 2) d (unit (c- b a)) e (unit (cross d (abs (d 1) < 0.9 ? [0.0 1.0 0.0] [1.0 0.0 0.0]))) f (cross d e)
   (map (k \ (: t (k * tau / 8.0) n (c+ (c* (cos t) e) (c* (sin t) f)) [n (dot n a + r)])) ^8
    + [[d (dot d b)] [(c* -1.0 d) (ft - dot d a)]]))
 ; ..a lift's platform where it has got to, its posts, rails and pole, as boxes
 (lift-boxes c s) (: p (c 'at) x (p 0) y (p 1 + s 'o) z (p 2) h (0.5 * c 'w) r lift-r H lift-h
   (bx m e) [(c- m e) (c+ m e)]
   ([(bx [x (y - 0.04) z] [h 0.04 h]) (bx [x (y + 0.5 * pole-h) z] [0.09 (0.5 * pole-h) 0.09])]
    + map (q \ bx [(x + q 0 * (h - r)) (y + 0.5 * H) (z + q 1 * (h - r))] [r (0.5 * H) r]) [[-1 -1] [1 -1] [1 1] [-1 1]]
    + catmap (u \ [(bx [x (y + u) (z - h + r)] [h r r]) (bx [x (y + u) (z + h - r)] [h r r])]) [0.55 (H - r)]))
 ; ..what a body keeps a hand from near p but no brush is, among W's brushes: the walls in the
 ; plan, the doors' leaves, the trees' trunks, the lifts, the cars; laid again only as they change, a gate swinging, a lift
 ; rising
 (ball-walls! st W p) (: lv (st 'lvl) x (p 0) z (p 2)
   (near? lo hi) (lo 0 - 1.0 < x && x < hi 0 + 1.0 && lo 2 - 1.0 < z && z < hi 2 + 1.0)
   ws (filter (s \ 2 (s 2 - s 0) + 2 (s 3 - s 1) > 1e-6 && near? [(min (s 0) (s 2)) 0.0 (min (s 1) (s 3))] [(max (s 0) (s 2)) 0.0 (max (s 1) (s 3))])
              (walls-near st x z + door-segs st))
   tk (filter (q \ (: s (q 0) near? (map (k \ min (s 0 k) (s 1 k) - s 2) ^3) (map (k \ max (s 0 k) (s 1 k) + s 2) ^3)))
              (catmap (t \ (: l (peep t 'trunk ()) (map (i \ [(l i) (i = 0 ? 1.0 0.0)]) ^#l))) (peep lv 'trees ())))
   lvs (peep st 'lift-v ())
   lb (filter (q \ near? (q 0) (q 1)) (catmap (i \ (: u [0.0 (i < #lvs ? (lvs i) 0.0) 0.0] (map (b \ b + [u]) (lift-boxes (lv 'lifts i) (st 'lifts i))))) ^#(peep lv 'lifts ())))
   cf (catmap (i \ (: c (lv 'cars i) q (st 'cars i) b (car-box c q) u (car-vel c q)
                      (near? (b 0) (b 1) && b 0 1 - 1.0 < p 1 && p 1 < b 1 1 + 1.0 ? (map (f \ [f u]) (car-faces c q)) ())))
              ^#(peep lv 'cars ()))
   key [ws tk lb cf]
   ; ..each moving brush's velocity, by its place among them
   n0 (#(W 'pb) + #ws + #tk)
   bv (foldl (\ t j (: q (j < #lb ? (lb j 2) (cf (j - #lb) 1)) (pin t (n0 + j) q))) {} ^(#lb + #cf))
   (key = W 'ws ? W (pins W 'ws key 'brushes (W 'pb + map wall-slab ws + map (q \ trunk-planes (q 0) (q 1)) tk + map (q \ box-planes (q 0) (q 1)) lb + map (f \ face-slab (f 0) (0.5 * car-t)) cf) 'bv bv 'P ())))
 (ball-tumble st b dt) (: W (ball-faces st b) p (b 'p) g (grav-at (st 'lvl) (p 1)) v0 (b 'v)
   o (peep b 'tb () @ () (: o (thing-of st b) (pin b 'tb o, o)) o o)
   ; ..the air holding it back, as hard as the square of its speed across its middle; none in a
   ; car, whose air goes with it
   lv (st 'lvl) (in? q) (all (k \ q 0 k < p k && p k < q 1 k) ^3)
   car? (any (i \ in? (car-box (lv 'cars i) (st 'cars i))) ^#(peep lv 'cars ()))
   dr (car? ? 0.0 (0.0 - air-k * pi * sq (b 'r) * mag3 v0))
   _ (pins o 'p p 'v v0 'q (b 'q) 'w (peep b 'w [0.0 0.0 0.0]) 'still 0 'idle (peep o 'idle 0.0)
           'f (c+ (peep b 'f [0.0 0.0 0.0]) (c* dr v0)) 'tq (peep b 'tq [0.0 0.0 0.0]))
   _ (ball-walls! st W p)
   _ (pins W 'bodies [o] 'g [0.0 (0.0 - g) 0.0])
   _ (tb-step W dt)
   ; ..how hard it was turned, past what the pull alone would have done
   dv (c- (o 'v) (c+ v0 [0.0 (0.0 - g * dt) 0.0]))
   ; ..a plush set level again, turned about the up alone
   _ (b 'kind = 'plush ? (: q (o 'q) m (sqrt (sq (q 0) + sq (q 2))) (pins o 'q [(q 0 / m) 0.0 (q 2 / m) 0.0] 'w [0.0 (o 'w 1) 0.0])) 0)
   _ (pins b 'p (o 'p) 'v (o 'v) 'q (o 'q) 'w (o 'w) 'rest (o 'still) 'pk ())
   (b 'kind = 'ball && mag3 dv > 1.2 ? (mix-cry st "bounce" [(o 'p 0) (o 'p 2)]) st))
 ; ..its mesh about its middle: orange, its seams standing just proud, two round it crossing
 ; square and about either pole of the first a curved one: 52 degrees out where the second
 ; crosses it, pinched to 82 toward the first, every triangle's front outward
 (ball-mesh _) (: r ball-r nl 8 nm 16 skin [0.85 0.33 0.08] seam [0.07 0.04 0.03]
   (vx p k col) [(k * p 0) (k * p 1) (k * p 2) 0.0 0.0 (p 0) (p 1) (p 2) (col 0) (col 1) (col 2)]
   body (map (q \ (: a (pi * (q // (nm + 1) / nl - 0.5)) o (tau * (q % (nm + 1)) / nm)
                    (vx [(cos a * sin o) (sin a) (cos a * cos o)] r skin)))
             ^((nl + 1) * (nm + 1)))
   (at i j) (i * (nm + 1) + j)
   bt (catmap (k \ (: i (k // nm) j (k % nm) a (at i j) b (at i (j + 1)) c (at (i + 1) (j + 1)) d (at (i + 1) j)
                        [[a b c -1] [a c d -1]]))
                 ^(nl * nm))
   m 48
   (band u v w g) (catmap (j \ (: t (tau * j / m) c (c+ (c* (cos t) u) (c* (sin t) v)) (e h) (c+ (c* (sin h) c) (c* (cos h) w))
                                    [(vx (e (g t - 0.035)) (1.015 * r) seam) (vx (e (g t + 0.035)) (1.015 * r) seam)]))
                         ^(m + 1))
   (btris o) (catmap (j \ (: a (o + 2 * j) [[a (a + 1) (a + 3) -1] [a (a + 3) (a + 2) -1]])) ^m)
   x [1.0 0.0 0.0] y [0.0 1.0 0.0] z [0.0 0.0 1.0] (g _) (0.5 * pi) (cg t) (1.1694 + 0.2618 * cos (2.0 * t))
   o1 #body o2 (o1 + 2 * (m + 1)) o3 (o2 + 2 * (m + 1)) o4 (o3 + 2 * (m + 1))
   vs (body + band x z y g + band y z x g + band x z y cg + band x z (c* -1.0 y) cg)
   (out t) (: a (vs (t 0)) b (vs (t 1)) c (vs (t 2)) e (take 3 a)
     (dot (cross (c+ (take 3 c) (c* -1.0 e)) (c+ (take 3 b) (c* -1.0 e))) (c+ e (c+ (take 3 b) (take 3 c))) < 0.0
      ? [(t 0) (t 2) (t 1) (t 3)] t))
   (mesh-pack (mesh vs (map out (bt + btris o1 + btris o2 + btris o3 + btris o4)))))
 ; ..a roller's: a ball of radius r all one colour c; drawn grey as bright as its own, its
 ; colour kept for what lights it true
 (roller-mesh r c) (: nl 12 nm 24
   vs (map (q \ (: a (pi * (q // (nm + 1) / nl - 0.5)) o (tau * (q % (nm + 1)) / nm) n [(cos a * sin o) (sin a) (cos a * cos o)]
                  [(r * n 0) (r * n 1) (r * n 2) 0.0 0.0 (n 0) (n 1) (n 2) (c 0) (c 1) (c 2)]))
           ^((nl + 1) * (nm + 1)))
   (at i j) (i * (nm + 1) + j)
   (mesh-pack (mesh vs (catmap (k \ (: i (k // nm) j (k % nm) [[(at i j) (at (i + 1) (j + 1)) (at i (j + 1)) -1] [(at i j) (at (i + 1) j) (at (i + 1) (j + 1)) -1]])) ^(nl * nm)))))
 ; ..the ball's mesh turned and moved to where it is, lit there
 ; ..a plush's model, made by name or read from its file, its origin set on the floor under
 ; it: r half its height, w as far as it reaches across; a ball where there is none
 (plush-of toy f) (: s (string? f ? (slurp-file f) ()) m (nom? toy ? (toy-mesh toy) (string? s ? (mesh-glb s) ()))
   (? (atom? m) {'pk (ball-mesh ()) 'r ball-r 'w ball-r}
      (: vs (m 0) ys (map (v \ v 1) vs) lo (foldl min <ys ys) r (max 0.02 (0.5 * (foldl max <ys ys - lo)))
         {'pk (mesh-pack (mesh-move m [0.0 (-lo - r) 0.0] 0.0)) 'r r
          'w (foldl max 0.0 (map (v \ max (abs (v 0)) (abs (v 2))) vs))})))
 (ball-pk sc b p) (: pk (b 'kind @ 'plush (sc 'plushes (b 'i) 'pk) 'wisp (sc 'wisp) 'player (sc 'roller) (sc 'ball)) c (pk 'cols) q (b 'q) w (q 0) x (q 1) y (q 2) z (q 3)
   R [[(1.0 - 2.0 * (2 y + 2 z)) (2.0 * (x * y - w * z)) (2.0 * (x * z + w * y))]
      [(2.0 * (x * y + w * z)) (1.0 - 2.0 * (2 x + 2 z)) (2.0 * (y * z - w * x))]
      [(2.0 * (x * z - w * y)) (2.0 * (y * z + w * x)) (1.0 - 2.0 * (2 x + 2 y))]]
   (rot k o) (R k 0 * c o + R k 1 * c (o + 1) + R k 2 * c (o + 2))
   ; ..a roller in a beam's spot as far as k says: its own colour, and the beam's light from over it
   k (b 'kind = 'player ? (peep b 'beam-k 0.0) 0.0) tc (peep sc 'roller-c ())
   (hue j) (k > 0.0 && two? tc ? (c (8 + j) * (1.0 - k) + tc j * k) (c (8 + j)))
   pk2 {'n (pk 'n) 'tris (pk 'tris)
        'cols [(rot 0 0 + p 0) (rot 1 0 + p 1) (rot 2 0 + p 2) (c 3) (c 4) (rot 0 5) (rot 1 5) (rot 2 5) (hue 0) (hue 1) (hue 2)]}
   ; ..lit as from its middle, each point by its facing, so none under the floor it rests on is buried
   pkm {'n (pk 'n) 'tris (pk 'tris) 'cols [(c 0 * 0.0 + p 0) (c 1 * 0.0 + p 1) (c 2 * 0.0 + p 2) (c 3) (c 4) (rot 0 5) (rot 1 5) (rot 2 5) (c 8) (c 9) (c 10)]}
   l (b 'kind = 'wisp ? () (sc 'lit pkm))
   _ (k > 0.0 ? (: up (pkm 'cols 6) f (up * (up > 0.0)) bc (peep b 'beam-c [1.0 1.0 1.0])
                 (pin l 'base (map (j \ l 'base j + k * bc j * (0.25 + 0.75 * f)) ^3))) 0)
   {'pk pk2 'lit l})
 ; ..a wisp's: a pale gold ball, both faces of each triangle
 (wisp-mesh _) (: r wisp-r nl 6 nm 10 c [1.0 0.88 0.6] (at i j) (i * (nm + 1) + j)
   vs (map (q \ (: a (pi * (q // (nm + 1) / nl - 0.5)) o (tau * (q % (nm + 1)) / nm) p [(cos a * sin o) (sin a) (cos a * cos o)]
                  [(r * p 0) (r * p 1) (r * p 2) 0.0 0.0 (p 0) (p 1) (p 2) (c 0) (c 1) (c 2)]))
           ^((nl + 1) * (nm + 1)))
   ts (catmap (k \ (: i (k // nm) j (k % nm) a (at i j) b (at i (j + 1)) c (at (i + 1) (j + 1)) d (at (i + 1) j)
                      [[a b c -1] [a c d -1] [a c b -1] [a d c -1]]))
              ^(nl * nm))
   (mesh-pack (mesh vs ts)))
 ; ..a car's next moment: the door opens as the level starts and stays open while any of the
 ; player is in its track; once they are out it shuts, opening again if they come back
 ; before it is home; held shut a moment, the car gathers speed along its track and is gone
 ; once it is leave along. each change cries its sound from the doorway
 (car-at c o) (: p (P (c 'ax) (c 'dc + o) 0.0 (c 'side)) [(p 0) (p 2)])
 (car-step st c s dt) (: in (car-near? c (st 'px) (st 'pz)) t (s 't + dt) dr (s 'door) at (car-at c (s 'o))
   (s 'ph @ 'wait (t < car-wait ? (pin s 't t, st) (pins s 'ph 'open 't 0.0, mix-cry (mix-cry st "chime" at) "hiss" at))
            'open (: d (min 1.0 (dr + door-v * dt))
                    (d = 1.0 && !in ? (pins s 'door d 'ph 'shut, mix-cry (mix-cry st "chime" at) "hiss" at) (pin s 'door d, st)))
            'shut (? in (pin s 'ph 'open, mix-cry st "hiss" at)
                     (: d (max 0.0 (dr - door-v * dt))
                        (d @ 0.0 (pins s 'door d 'ph 'hold 't 0.0, mix-cry st "thud" at) (pin s 'door d, st))))
            'hold (t < car-hold ? (pin s 't t, st) (pins s 'ph 'go 't 0.0, mix-cry st "motor" at))
            'go (: v (s 'v + car-acc * dt) o (s 'o + v * dt * (c 'leave < 0.0 ? -1.0 1.0))
                  (mag o >= mag (c 'leave) ? (pins s 'ph 'gone 'o (c 'leave), st) (pins s 'v v 'o o, st)))
            st))
 ; --- a resonance: a string round the ring, tied at its 'at, steps steps round. a wisp in a
 ;     brazier n steps on rings a mode of it still every n steps: whole where n parts steps
 ;     evenly, torn at the tie where not. the modes whole ring at their primes, each its
 ;     colour, and with all of steps' rung a sealed lift opens ---
 res-w 0.1
 ; ..a place's step round from the tie, across the tube the same as by it
 (step-at st p) (: r (st 'lvl 'resonance) n (r 'steps) L (st 'lvl 'surface 'lx)
   k (int (floor ((p 0 - r 'at 0) * n / L + 0.5))) ((k % n + n) % n))
 (primes n) (: (strip n p) (n % p = 0 ? (strip (n // p) p) n)
   (go n p a) (? (n < 2) (rev a) (p * p > n) (rev (n . a)) (n % p = 0) (go (strip n p) (p + 1) (p . a)) (go n (p + 1) a))
   (go n 2 ()))
 ; ..the steps of the braziers holding wisps, each once, least first
 (rung st) (: bs (st 'lvl 'braziers)
   (sort (foldl (\ a n (elem n a ? a (n . a))) () (map (b \ step-at st (bs (b 'in))) (filter (b \ peep b 'in () != ()) (st 'balls))))))
 (fits? st n) (n > 0 && st 'lvl 'resonance 'steps % n = 0)
 (sung st) (: ns (filter (fits? st) (rung st)) (foldl (\ a p (elem p a ? a (a + [p]))) () (catmap primes ns)))
 (whole? st) (: r (st 'lvl 'resonance) (? !(tablet? r) 1 (: ps (sung st) (all (p \ elem p ps) (primes (r 'steps))))))
 ; ..the string where it has got to: still and grey but for the steps rung, each a mode of
 ; it summed with the others, swinging along z, square to the ring's middle plane, still every n steps and a half wave of it each of its primes'
 ; colours in turn, quicker the shorter; a torn one shuddering, dim. each place the colours
 ; of the modes swinging widest there, grey where none swings. a mode plucked at t0 swings
 ; wide and brighter, settling over a few seconds; all brighter once the whole is rung
 (prime-c p) (p @ 2 [1.0 0.34 0.18] 3 [1.0 0.78 0.22] 5 [0.36 1.0 0.42] 7 [0.4 0.56 1.0] [0.86 0.86 0.92])
 (string-tris P) (cats (map (i \ (: a (4 * i) b (4 * ((i + 1) % P))
                                   [a b (b + 1) -2 a (b + 1) (a + 1) -2 a (b + 1) b -2 a (a + 1) (b + 1) -2
                                    (a + 2) (b + 2) (b + 3) -2 (a + 2) (b + 3) (a + 3) -2 (a + 2) (b + 3) (b + 2) -2 (a + 2) (a + 3) (b + 3) -2]))
                         ^P))
 ; ..a mode n at the steps s and time t: [its swing, how wide it swings, its colours]
 ; ..a whole one an even number of half waves round, one more where it fits an odd, so the
 ; loop meets itself smooth at the tether, its still points spread to fit
 (mode st n t0 s t) (: pl (t < t0 ? 0.0 (exp -((t - t0) / 1.2))) fit (fits? st n) ps (primes n)
   S (st 'lvl 'resonance 'steps) hw (S // n + (S // n) % 2) w (fit ? (1.0 * S / hw) (1.0 * n))
   a ((1.0 + 2.5 * pl) * min 1.5 (0.25 + 0.1 * n)) f (tau * (0.6 + 4.0 / n)) ph (pi * s / w) e (a * sin ph)
   ; ..one that doesn't fit thrashes, held still at the tether so the loop never parts there
   d (fit ? (e * cos (f * t)) (a * 2 (sin (pi * s / S)) * (0.5 + 0.5 * sin (0.9 * t + n)) * (0.6 * sin ph * cos (f * t) + 0.4 * sin (1.618 * ph + 2.3 * t))))
   k ((1.0 + 0.8 * pl) * (fit ? (peep st 'solved 0 ? 0.75 0.5) 0.22)) j (int (floor (s / w)) % #ps)
   [d (fit ? (e * e) (s * 0.0 + a * a)) (map (q \ gem-tray [#ps] (map (p \ k * prime-c p q) ps) j) ^3)])
 (string-at st ts) (: r (st 'lvl 'resonance) m (r 'steps) L (st 'lvl 'surface 'lx) t (st 'mt) P (2 * m) w res-w
   I (iota P) s (I * (m / (1.0 * P))) V (iota (4 * P)) J (V // 4) C (V % 4) z (s * 0.0) g0 0.01
   bs (st 'lvl 'braziers) sv (peep st 'solved-t -99.0)
   (t0 n) (foldl (\ a b (peep b 'in () != () && step-at st (bs (b 'in)) = n ? (max a (peep b 'set-t -99.0)) a)) sv (st 'balls))
   ms (map (n \ mode st n (t0 n) s t) (rung st))
   W (foldl (\ a q (a + q 1)) (z + g0) ms)
   (col c) ((foldl (\ a q (a + q 1 * q 2 c)) (z + g0 * 0.22 * prime-c 0 c) ms / W) J)
   ; ..a metre along z there, as much of it as z goes round a torus's tube that far up
   sf (st 'lvl 'surface) rt (sf 'shape = 'torus ? (sf 'lz / tau) 1e9) zk (rt / (rt + r 'at 1))
   Z (r 'at 2 + zk * foldl (\ a q (a + q 0)) z ms) X (r 'at 0 + I * (L / P))
   [(lace [(X J) (r 'at 1 + gem-tray [4] [0.0 0.0 -w w] C) (Z J + gem-tray [4] [(-zk * w) (zk * w) 0.0 0.0] C) 0.0 0.0 (col 0) (col 1) (col 2)]) ts])
 (world-whole? st) (whole? st)
 ; ..rung whole at last: the string plucked, the chord struck up an octave a note at a time
 (resolve! st) (: r (st 'lvl 'resonance)
   (? !(tablet? r) st
      (: w (whole? st) was (peep st 'solved 0)
         (? (w && !was) (: _ (pins st 'solved 1 'solved-t (st 'mt)) (pluck! st ['whole (primes (r 'steps))]))
            (!w && was) (pin st 'solved 0)
            st))))
 ; ..a wisp's brightness: in a bowl whose string is whole bright, brighter once all is, and in
 ; one torn guttering
 (wisp-k st b) (: i (peep b 'in ()) r (st 'lvl 'resonance)
   (? (i = () || !(tablet? r)) 1.0 (fits? st (step-at st (st 'lvl 'braziers i))) (peep st 'solved 0 ? 2.2 1.7)
      (0.35 + 0.25 * sin (13.0 * st 'mt + i))))
 (strings-at st) (: r (st 'lvl 'resonance)
   (? !(tablet? r) ()
      (: P (2 * r 'steps) ts (peep st 'res-ts () @ () (: q (star-tray [(4 * 8 * P)] (string-tris P)) (pin st 'res-ts q, q)) q q)
         [(string-at st ts)])))
 ; --- a lift: its platform stands at its foot or its head, its gates open; its switch tapped
 ;     from on it, the gates swing shut, and it is carried the other way, eased off and on, a
 ;     chime as it sets off and lands, and the gates open again ---
 lift-v 2.0 gate-v 1.2
 (lifts-new lv) (map (_ \ {'ph 'foot 'o 0.0 't 0.0 'g 0.0}) (lv 'lifts))
 (in-pocket? st) (: sf (st 'sc 'surf) (tablet? sf && st 'py < peep sf 'cut -1e9))
 ; ..x z from its middle, round where the surface wraps for a body out of the pocket, whose
 ; foot is up out of it on the surface
 (lift-up st) (in-pocket? st ? 0.0 (peep (peep (st 'lvl) 'pocket {}) 'd 0.0))
 (lift-off st c x z) (: sf (st 'sc 'surf) (w d l) (in-pocket? st || !(tablet? sf) ? d (d - l * floor (d / l + 0.5)))
   [(w (x - c 'at 0) (peep sf 'lx 0.0)) (w (z - c 'at 2 - lift-up st) (peep sf 'lz 0.0))])
 (lift-in? c d) (: h (0.5 * c 'w - 0.02) (mag (d 0) < h && mag (d 1) < h))
 (lift-top st c s) (c 'at 1 + s 'o + lift-up st)
 (aboard? st c s) (in-pocket? st && lift-in? c (lift-off st c (st 'px) (st 'pz)) && mag (st 'py - eye-h - lift-top st c s) < 0.5)
 (riding? st) (: ls (st 'lvl 'lifts) (any (i \ aboard? st (ls i) (st 'lifts i)) ^#ls))
 (lift-step st c s dt) (: t (s 't + dt) T (max 3.0 (1.5 * c 'rise / lift-v)) at [(c 'at 0) (c 'at 2)] g (s 'g)
   (ease u) (: k (min 1.0 (max 0.0 u)) (2 k * (3.0 - 2.0 * k)))
   (down _) (g > 0.0 ? (pin s 'g (max 0.0 (g - gate-v * dt)), st) st)
   (up _) (g < 1.0 ? (pin s 'g (min 1.0 (g + gate-v * dt)), st) st)
   (s 'ph @ 'foot (sealed? st c ? (up ()) (down ())) 'head (down ())
            'shut (g < 1.0 ? (pin s 'g (min 1.0 (g + gate-v * dt)), st) (pins s 'ph (s 'to) 't 0.0, lift-cry st at (s 'to)))
            'up (t < T ? (pins s 't t 'o (c 'rise * ease (t / T)), st) (pins s 'ph 'head 'o (c 'rise) 't 0.0, lift-cry st at 'land))
            'down (t < T ? (pins s 't t 'o (c 'rise * (1.0 - ease (t / T))), st) (pins s 'ph 'foot 'o 0.0 't 0.0, lift-cry st at 'land))
            st))
 ; ..its switch, on its middle post, the eye's line meeting it within reach from on the lift
 (switch-at st) (: e (eye-at st) d (look-way st) ls (st 'lvl 'lifts)
   (in? c s p) (: h (0.5 * c 'w) q (lift-off st c (p 0) (p 2)) y (p 1 - lift-top st c s)
     (mag (q 0) <= 0.16 && mag (q 1) <= 0.16 && y >= 0.9 && y <= pole-h + 0.06))
   (hit i) (: c (ls i) s (st 'lifts i) (aboard? st c s && any (j \ in? c s (c+ e (c* (0.05 * j) d))) ^(int (reach / 0.05))))
   (filter hit ^#ls @ () () l <l))
 (sealed? st c) (peep c 'seal 0 = 1 && !(whole? st))
 ; ..its chime setting off and landing; where a loop is, notes of its chord instead: a fifth
 ; rising going up and falling going down, and landing the third, the seventh, the octave
 (lift-cry st at w) (? !(tablet? (st 'loop)) (mix-cry st "chime" at)
                       (pluck! st ['notes (w @ 'up [[0 0.0] [7 0.16]] 'down [[7 0.0] [0 0.16]] [[3 0.0] [10 0.14] [12 0.28]])]))
 ; ..tapped, one standing shuts its gate to go the other way; one sealed stays
 (send! st i) (: s (st 'lifts i) c (st 'lvl 'lifts i)
   (elem (s 'ph) ['foot 'head] && !(s 'ph = 'foot && sealed? st c) ? (pins s 'ph 'shut 'to (s 'ph @ 'foot 'up 'down) 't 0.0, mix-cry st "click" [(c 'at 0) (c 'at 2)]) st))
 ; ..who is aboard rides it, its floor theirs
 (lift-ride st) (: ls (st 'lvl 'lifts) on (filter (i \ aboard? st (ls i) (st 'lifts i)) ^#ls)
   (? (atom? on) st (pins st 'py (lift-top st (ls <on) (st 'lifts <on) + eye-h) 'fv 0.0 'gt (st 'mt))))
 ; ..in a body's way at q, its feet fl: aboard, its middle post, and past it but through a
 ; gate while it stands with its gates open; beside it, onto it but through a gate and then,
 ; at the feet; and its shaft where it is not. off the pocket, only one at its foot
 (lift-bad? st c s q fl) (: h (0.5 * c 'w)
   (? (!(in-pocket? st) && s 'ph != 'foot) 0
      (: dq (lift-off st c (q 0) (q 1)) dp (lift-off st c (st 'px) (st 'pz)) here (mag (fl - lift-top st c s) < 0.6)
         shut (elem (s 'ph) ['up 'down 'shut] || s 'g > 0.02) iq (lift-in? c dq) gate (mag (dq 1) < h - 0.1)
         (? (here && lift-in? c dp) (iq ? (mag (dq 0) < 0.14 && mag (dq 1) < 0.14) (shut || !gate))
            (iq && (shut || !here || !(mag (dp 0) > h - 0.3 && mag (dp 1) < h - 0.1)))))))
 ; ..from the surface onto a lift standing at its foot, into the pocket at the same place in
 ; the world; and stepped off it there, back out onto the surface
 (pocket-cross! st) (: sf (st 'sc 'surf) ls (st 'lvl 'lifts) pk (in-pocket? st) fl (st 'py - eye-h)
   (? (!(tablet? sf) || !(elem 'into (keys sf))) st
      (: (go i) (: c (ls i) s (st 'lifts i) d (lift-off st c (st 'px) (st 'pz)) in (lift-in? c d) h (0.5 * c 'w)
                  (? (s 'ph != 'foot || s 'g > 0.02 || mag (fl - lift-top st c s) >= 0.6) ()
                     (!pk && in) (sf 'into (st 'px) fl (st 'pz))
                     (pk && !in && mag (d 0) < h + 0.6 && mag (d 1) < h + 0.6) (sf 'out (st 'px) fl (st 'pz))
                     ()))
         q (foldl (\ a i (two? a ? a (go i))) () ^#ls)
         (two? q ? (pins st 'px (q 0) 'py (q 1 + eye-h) 'pz (q 2)) st))))
 ; --- the sounds, made: a chime of two falling notes, the door's hiss and its thud home, the
 ;     motor rising as the car leaves, and a void's edge ringing like glass; each [samples
 ;     rate] for the mixer ---
 snd-rate 11025
 (snd-t secs) (iota (int (secs * snd-rate)) / (1.0 * snd-rate))
 ; ..a landing's thump, k its weight 0 1 or 2: carpet dull, concrete sharp, wood hollow, steel
 ; ringing; and the scuff of a jump
 (snd-low t) (snd-noise (floor (t * 900.0) / 900.0))
 (land-sound f k) (: g ([0.35 0.6 1.0] k) p ([1.15 1.0 0.85] k) t (snd-t (0.2 + 0.15 * k)) (o hz d) (sin (tau * hz * p * t) * exp -(d * t))
   [(g * (f @ 'soft (0.7 * o 60.0 22.0 + 0.18 * snd-low t * exp (-35.0 * t))
              'wood (0.45 * o 190.0 30.0 + 0.3 * o 430.0 45.0 + 0.3 * o 70.0 25.0 + 0.2 * snd-noise t * exp (-120.0 * t))
              'metal (0.4 * o 70.0 25.0 + 0.22 * (o 523.0 7.0 + 0.7 * o 1287.0 9.0 + 0.5 * o 2151.0 12.0) + 0.2 * snd-noise t * exp (-90.0 * t))
              (0.6 * o 85.0 26.0 + 0.35 * snd-noise t * exp (-70.0 * t) + 0.15 * snd-low t * exp (-20.0 * t))))
    snd-rate])
 (world-sound nm) (: pre (#nm > 5 ? (snip nm 0 5) "") (? (pre = "step ") (step-sound (snip nm 5 (#nm - 2)) (nm (#nm - 1) - 48))
                                                       (cry-sound nm)))
 (cry-sound nm) (#nm > 5 && snip nm 0 5 = "land " ? (: w (snip nm 5 (#nm - 2)) (land-sound (w @ ("soft" || "grass" || "sand") 'soft "wood" 'wood "metal" 'metal _ 'hard) (nm (#nm - 1) - 48))) (nm @
   "chime" (: t (snd-t 1.0) a (t < 0.42) (tone f u) (sin (tau * f * u) * exp (-5.0 * u))
             [(0.35 * (a * tone 659.3 t + (1 - a) * tone 523.3 (t - 0.42))) snd-rate])
   "ward" (: t (snd-t 1.6) (bell f k) (sin (tau * f * t) * exp -(k * t))
            [(0.2 * (bell 1318.5 2.4 + 0.6 * bell 1975.5 3.0 + 0.3 * bell 2793.8 4.5) * min (t * 300.0) 1.0) snd-rate])
   "hiss" (: t (snd-t 0.7) [(0.25 * snd-noise t * exp (-4.0 * t) * min (t * 40.0) 1.0) snd-rate])
   "click" (: t (snd-t 0.06) [(0.5 * snd-noise t * exp (-160.0 * t) + 0.3 * sin (tau * 1800.0 * t) * exp (-90.0 * t)) snd-rate])
   "bounce" (: t (snd-t 0.25) [(0.6 * sin (tau * 150.0 * t) * exp (-22.0 * t) + 0.25 * snd-noise t * exp (-60.0 * t)) snd-rate])
   "thud" (: t (snd-t 0.3) [(0.8 * sin (tau * 70.0 * t) * exp (-18.0 * t) + 0.15 * snd-noise t * exp (-40.0 * t)) snd-rate])
   "motor" (: t (snd-t 6.0) f0 90.0 k 110.0 up (min (t / 1.5) 1.0) down (min ((6.0 - t) / 2.0) 1.0)
             [(up * down * (0.3 * sin (tau * (f0 * t + 0.5 * k * t * t)) + 0.12 * snd-noise t)) snd-rate])
   ()))
 ; --- the hums: sounds always going, laid under the cries by where the listener's head is ---
 hum-fade 1.5                              ; metres past a hum's box it fades out over
 ; ..a hum's loudness at p: whole inside its box, gone hum-fade past it
 (hum-in h p) (: (o k) (max 0.0 (max (h 'lo k - p k) (p k - h 'hi k)))
   (max 0.0 (1.0 - sqrt (2 (o 0) + 2 (o 1) + 2 (o 2)) / hum-fade)))
 ; ..the tubes' buzz at the times t: a ballast's 120 Hz and its overtones, rasped, a little
 ; hiss over it; louder within a few metres of a strip light, x z its strips'
 (buzz-at t) (: (o k a) (a * sin (tau * 120.0 * k * t + k))
   s (o 1 1.0 + o 2 0.55 + o 3 0.4 + o 4 0.3 + o 6 0.18 + o 8 0.12 + o 12 0.06)
   (0.16 * s / sqrt (1.0 + 2 s) + 0.015 * snd-noise t))
 (buzz-near st xz) (: sf (st 'sc 'surf) (w d l) (tablet? sf ? (d - l * floor (d / l + 0.5)) d)
   dx (w (xz 0 - st 'px) (peep sf 'lx 0)) dz (w (xz 1 - st 'pz) (peep sf 'lz 0))
   (atom? xz ? 1.0 (0.55 + 0.45 * exp -(amin (2 dx + 2 dz) / 4.0))))
 ; ..a note struck at frame s, ringing d seconds, over the frames ix: a shape of (seconds
 ; since) under harp's attack and decay. a strike at a time from the clock alone, so a
 ; chunk needs nothing kept from the last
 (note-hz n) (261.6255653005986 * exp (n * 0.05776226504666211))
 (struck ix s d sh) (: t ((ix - s) * (1.0 / song-rate)) tp (t * (t > 0.0))
   (sh tp * (1.0 - exp (tp * -420.0)) * exp (tp / d * -2.6) * (t >= 0.0) * (t < d)))
 (frame-at t) (int (t * song-rate + 0.5))
 ; ..the desert's wind: harp's, a long swell over and over, each starting halfway into the
 ; one before, so the swells sum to a wind that never drops; low under a far howl, two tones
 ; gliding slowly about their pitch, swelling and dying away in gusts
 wind-len 24.0 wind-k 0.1 howl-k 0.05
 (howl-at t) (: g (0.5 + 0.5 * sin (t * 0.11 + 1.3)) h (0.5 + 0.5 * sin (t * 0.047 + 0.2))
   p (tau * 380.0 * t + 1000.0 * sin (tau * 0.05 * t)) q (tau * 610.0 * t + 600.0 * sin (tau * 0.07 * t + 2.0))
   (howl-k * g * g * h * (sin p + 0.3 * sin (1.5 * p) + 0.5 * h * sin q)))
 (wind-at t) (: mk (cite 'play 'mkvoice) ix (frame-at t) k (int (t 0 / (wind-len / 2.0)))
   (one j) (j < 0 ? 0.0 ((mk (int (j * wind-len / 2.0 * song-rate)) {'s "wind" 'note -12 'legato wind-len} song-rate) 1 ix))
   (wind-k * (one (k - 1) + one k + one (k + 1)) + howl-at t))
 ; ..dusk's bells: a chime on pelog's five steps two octaves down, one in three an octave up;
 ; each bell-slot seconds strikes one in bell-odds, at a time in the slot its own die picks
 pelog [0.0 1.2 2.7 6.7 7.85] bell-slot 0.5 bell-odds 7 bell-ring 5.0
 (chime-sh f) (tp \ (tp * f * tau * 4.0 @ w (sin w + 0.5 * sin (w * 2.76) * exp (tp * -2.0) + 0.25 * sin (w * 5.4) * exp (tp * -4.0))))
 (bells-at t) (: nz (cite 'play 'vnoise) ix (frame-at t) k0 (int (t 0 / bell-slot)) n (int (bell-ring / bell-slot) + 2)
   (u k j) (0.5 + 0.5 * nz (k * 8 + j))                  ; the slot's jth draw, 0 to 1
   (one k) (? (k < 0 || 1.0 <= bell-odds * u k 0) 0.0
              (: nt (pelog (int (5.0 * u k 2) % 5) - 24.0 + 12.0 * (u k 3 < 0.333))
                 (struck ix (frame-at ((k + u k 1) * bell-slot)) bell-ring (chime-sh (note-hz nt)) * (0.5 + 0.4 * u k 4))))
   (0.35 * foldl (\ a j (a + one (k0 + 1 - j))) (t * 0.0) ^n))
 ; ..the garage's plant: two saws a hair apart beating, struck eight a cycle at its 0.55
 ; cycles a second, each ringing throb-ring seconds
 throb-step (1.0 / (0.55 * 8.0)) throb-ring 0.32
 (saw-sh f) (tp \ (tp * f % 1.0 * 2.0 - 1.0))
 (throb-at t) (: ix (frame-at t) k0 (int (t 0 / throb-step))
   (one k nt) (k < 0 ? 0.0 (struck ix (frame-at (k * throb-step)) throb-ring (saw-sh (note-hz nt))))
   (0.14 * foldl (\ a j (a + one (k0 + 1 - j) -31.0 + one (k0 + 1 - j) -30.9)) (t * 0.0) ^4))
 ; ..traffic a street or two off: cars going by, no engine nor horn, each a swell of the air
 ; it pushes and its tyres on the road as it nears and passes, softer and slower the further
 ; off, quicker the faster, brighter coming than going; heard alike wherever it is. a car in a
 ; slot of car-slot seconds by its slot's die, as [when speed off loud]; noise through a
 ; lowpass for the air and a bandpass for the tyres, mem their memory, a hair more traffic
 ; further still under it
 car-slot 1.7 car-odds 0.75 car-reach 6 car-far 0.04 traffic-k 0.5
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
 tune-notes [12.0 15.0 17.0 19.0 24.0 27.0] tune-slot 90.0 tune-start 20.0 tune-odds 0.7 tune-gap 0.9
 tune-ring 2.6 tune-k 0.09
 tune-space (gem-tray [16] [(1.0 * song-rate) 0.0 0.0 0.004 0.23 0.0 0.0 0.42 0.55 0.35 1.0 0.7 4.0 1.6 0.45 0.0])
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
 ; ..where the ear is out under the sky: in an open box and under no roof, a closed room a
 ; body could stand in, not a window's slot. the desert's sounds whole there and behind no
 ; glass, dulled under a roof, by its lull where it has one, or sealed in glass (a lens's panes,
 ; the box they span)
 (open-at sc e) (: sk (sky-here (sc 'surf) (sc 'sky) e) (in? lo hi) !(any (k \ e k <= lo k || hi k + 0.1 <= e k) ^3)
   (roomy b) (b 'hi 0 - b 'lo 0 > 2.0 * body-r && b 'hi 2 - b 'lo 2 > 2.0 * body-r && b 'hi 1 - b 'lo 1 > eye-h)
   (tablet? sk && any (b \ in? (b 0) (b 1)) (sc 'open)
    && !(any (b \ b 'air = 1 && !(peep b 'open 0) && b 'land = () && in? (b 'lo) (b 'hi) && roomy b) (sc 'brushes))))
 (glassed lv e) (: ps (filter (p \ two? (peep p 'lens ())) (peep lv 'panes ()))
   (in L) (: qs (filter (p \ p 'lens = L) ps)
            (all (k \ foldl (\ a p (min a (p 'lo k))) 1e9 qs < e k && e k < foldl (\ a p (max a (p 'hi k))) -1e9 qs) ^3))
   (any (p \ in (p 'lens)) ps))
 desert-dull 0.15
 ; ..a lull's loudness at e, dying away along it
 (lulled l e) (? (any (k \ e k < l 'lo k || l 'hi k < e k) ^3) 0.0
   (1.0 + (desert-dull - 1.0) * (e 0 - l 'from) / (l 'to - l 'from)))
 (desert-near st xz) (: e [(st 'px) (st 'py) (st 'pz)]   ; 'py is the eye's height already
   (? (glassed (st 'lvl) e) desert-dull
      (open-at (st 'sc) e) 1.0
      (foldl (\ g l (max g (lulled l e))) desert-dull (peep (st 'lvl) 'lulls ()))))
 ; ..each [at near], at a sound's samples at the times t; or [at near 'kept], at answering its
 ; samples, or a pair of them left and right, and what it keeps for the next chunk, given it
 hum-voices {'fluorescent [buzz-at buzz-near] 'wind [wind-at desert-near] 'bells [bells-at desert-near]
             'throb [throb-at (\ st xz 1.0)] 'traffic [traffic-at (\ st xz 1.0) 'kept] 'musicbox [tune-at (\ st xz 1.0) 'kept]}
 ; ..the mixer's bus: each sound at its loudest box, eased from the last tic's over this one,
 ; or () where none is heard. st 'hum keeps the clock, the last loudness, the strips and what
 ; each kept sound keeps
 (hums-bus st n) (: hs (st 'lvl 'hums)
   (? (atom? hs) ()
      (: m (st 'hum @ () (: ss (st 'lvl 'strips) (xs k) (gem-tray [#ss] (map (s \ 1.0 * s 'at k) ss))
                                    m {'n 0 'g {} 'mem {} 'xz (#ss @ 0 () [(xs 0) (xs 1)])} _ (pin st 'hum m) m)
                                 m m)
         p [(st 'px) (st 'py) (st 'pz)] t ((m 'n + iota n) / (1.0 * song-rate)) r (iota n / (1.0 * n))
         (loud nm) (foldl (\ a h (h 'sound = nm ? (max a (hum-in h p)) a)) 0.0 hs)
         ns (sort (keys hum-voices))
         gs (map (nm \ (: v (hum-voices nm) g (loud nm) g1 (g > 0.0 ? (g * (v 1) st (m 'xz)) g) [nm (peep (m 'g) nm 0.0) g1 v])) ns)
         heard (filter (q \ q 1 > 0.0 || q 2 > 0.0) gs)
         _ (pins m 'n (m 'n + n) 'g (foldl (\ a q (pin a (q 0) (q 2))) {} gs))
         (said q) (: v (q 3) mm (m 'mem) y (? (#v < 3) (v 0 t) (v 0 t (peep mm (q 0) ()) @ o (pin mm (q 0) >o, <o)))
                    (tray? y ? (y . y) y))
         (? (atom? heard) ()
            (: z (iota n * 0.0) (foldl (\ a q (: g (q 1 + (q 2 - q 1) * r) y (said q) ((<a + g * <y) . (>a + g * >y)))) (z . z) heard))))))
 ; ..the loop as loud as the nearest speaker is to the listener's head, eased from the last
 ; tic's over this one, its clock going on heard or not; a speaker with a box heard in it alone,
 ; and one with a 'far heard that far off, whole loop-near as much of the way in.
 ; each where the level has it, one in the pocket brought up out of it, so a speaker by the
 ; lift's foot is heard on the lift
 loop-near 1.5 loop-far 10.0 loop-gain 0.6
 (loop-in st) (: sf (st 'sc 'surf) D (peep (peep (st 'lvl) 'pocket {}) 'd 0.0) cut (tablet? sf ? (peep sf 'cut -1e9) -1e9)
   (own p) (p 1 < cut ? [(p 0) (p 1 + D) (p 2 + D)] p)
   (w d l) (tablet? sf ? (d - l * floor (d / l + 0.5)) d)
   p (own [(st 'px) (st 'py) (st 'pz)])
   (one q) (: a (own (q 'at)) dx (w (a 0 - p 0) (peep sf 'lx 0.0)) dy (a 1 - p 1) dz (w (a 2 - p 2) (peep sf 'lz 0.0))
     d (sqrt (2 dx + 2 dy + 2 dz)) F (peep q 'far () @ () loop-far f f) N (loop-near * F / loop-far) u (min 1.0 (max 0.0 ((F - d) / (F - N))))
     (2 u * (q 'lo @ () 1.0 (hum-in q p))))
   (foldl (\ a q (max a (one q))) 0.0 (st 'lvl 'speakers)))
 (loop-bus st n) (: m (st 'music)
   (? (!(tablet? m)) ()
      (: g0 (m 'g) g1 (loop-in st) t ((m 'n + iota n) / (1.0 * song-rate)) r (iota n / (1.0 * n)) _ (pins m 'n (m 'n + n) 'g g1)
         (g0 <= 0.0 && g1 <= 0.0 ? () (: y ((g0 + (g1 - g0) * r) * loop-gain * decay-at (m 'd) t) (y . y))))))
 ; ..the resonance's chord: each prime a whole string sings, a tone of a minor seventh on the
 ; loop's tonic, or on its sixth when the loop is major: 2 the root, 3 the fifth, 5 the third,
 ; 7 the seventh, any other the root an octave up. each eased in and out over a second or
 ; so, swelling a little. over them the plucks st 'plucks asks, struck as the chunk begins,
 ; resonance or none: a whole string's tones, a torn one's twang a semitone apart, rung whole
 ; the chord up an octave a note at a time, and 'notes [semitones over the root, after]. st
 ; 'chord keeps the clock, how loud each tone is, the plucks
 chord-k 0.06 chord-in 0.8
 (chord-off p) (p @ 2 0 3 7 5 3 7 10 12)
 (chord-bus st n) (: r (st 'lvl 'resonance) m0 (peep st 'chord ())
   (? (!(tablet? r) && atom? (peep st 'plucks ()) && (atom? m0 || atom? (m0 'pl))) ()
      (: m (m0 @ () (: m {'n 0 'g {} 'pl ()} _ (pin st 'chord m) m) m m)
         d (st 'loop) key (tablet? d ? (d 'key) 57) root (tablet? d && !(d 'minor) ? (key - 3) key)
         t ((m 'n + iota n) / (1.0 * song-rate)) r1 (iota n / (1.0 * n)) dt (n / (1.0 * song-rate)) z (t * 0.0)
         ps (tablet? r ? (sung st) ()) ks (foldl (\ a p (elem p a ? a (a + [p]))) (tablet? r ? (primes (r 'steps)) ()) ps)
         gs (map (p \ (: g0 (peep (m 'g) p 0.0) g1 (elem p ps ? (min 1.0 (g0 + dt / chord-in)) (max 0.0 (g0 - dt / chord-in))) [p g0 g1])) ks)
         t0 (m 'n / (1.0 * song-rate))
         pl (filter (e \ t0 - e 0 < 8.0) (m 'pl + map (e \ t0 . e) (peep st 'plucks ())))
         _ (pins m 'n (m 'n + n) 'g (foldl (\ a q (pin a (q 0) (q 2))) {} gs) 'pl pl) _ (pin st 'plucks ())
         on (filter (q \ q 1 > 0.0 || q 2 > 0.0) gs)
         (hz o) (note-hz (root + o - 60))
         (tone q) (: f (hz (12 + chord-off (q 0))) g (q 1 + (q 2 - q 1) * r1)
                    (g * (sin (tau * f * t) + 0.25 * sin (2.0 * tau * f * t)) * (0.85 + 0.15 * sin (tau * 0.23 * t + q 0))))
         (struck f u k) (: v (u > 0.0) w (v * u) (v * exp -(w / k) * (sin (tau * f * w) + 0.4 * sin (2.0 * tau * f * w) + 0.15 * sin (3.0 * tau * f * w))))
         (pluck e) (: u (t - e 0)
           (e 1 @ 1 (0.12 * foldl (\ a p (a + struck (hz (12 + chord-off p)) u 1.4)) z (e 2))
                  0 (0.09 * (struck (hz 18) u 0.45 + struck (hz 19) u 0.45))
                  'notes (0.1 * foldl (\ a q (a + struck (hz (12 + q 0)) (u - q 1) 1.6)) z (e 2))
                  (0.1 * foldl (\ a j (a + struck (hz (24 + chord-off (e 2 j))) (u - 0.22 * j) 2.5)) z ^#(e 2))))
         (? (atom? on && atom? pl) ()
            (: y (chord-k * foldl (\ a q (a + tone q)) z on + foldl (\ a e (a + pluck e)) z pl) (y . y))))))
 ; ..the hums, the loop and the chord together
 (mixed a b) (? (atom? a) b (atom? b) a ((<a + <b) . (>a + >b)))
 (hum-bus st n) (mixed (mixed (hums-bus st n) (loop-bus st n)) (chord-bus st n))
 ; --- the files watched: the level and its pictures, each by its stat stamp. a change reads
 ;     the level again, keeping the player where they stand; one that will not read keeps the
 ;     last and says why ---
 (stamp p) (stat p @ s (two? s ? [(s 0) (s 3) (s 8)] ()))
 (files st) (: p (st 'path)
   (string? p ? (p . filter string? (map (q \ file-of (st 'dir) q) (st 'lvl 'posters + st 'lvl 'plushes))) ()))
 (stamps st) (map (p \ [p (stamp p)]) (files st))
 (seen! st) (pin st 'stamps (stamps st))
 ; ..stamped before the read, so a file written while the scene is made is read at the next watch;
 ; a file the new level alone names is stamped after
 (seen-by st now) (pin st 'stamps (map (p \ (filter (q \ q 0 = p) now @ (q . _) q _ [p (stamp p)])) (files st)))
 (world-watch st) (: was (st 'stamps)
   (? (atom? was) (seen! st)
      (all (q \ stamp (q 0) = q 1) was) st
      (: now (stamps st) lv (world-load (st 'path))
         (? (string? lv) (pins (pin st 'stamps now) 'msg lv 'err 1 'msg-t (st 'mt))
            (: ds (#(lv 'doors) = #(st 'lvl 'doors) ? (st 'doors) (map (_ \ 0.0) (lv 'doors)))
               cs (#(lv 'cars) = #(st 'cars) ? (st 'cars) (cars-new lv))
               ls (#(lv 'lifts) = #(st 'lifts) ? (st 'lifts) (lifts-new lv))
               gs (#(lv 'gates) = #(st 'gates) ? (st 'gates) (gates-new lv))
               sc (loader st @ tk (view-busy tk (_ \ scene lv (st 'dir) (st 'sc) tk)))
               bl (#(lv 'balls) + #(lv 'wisps) + #(lv 'plushes) + (lv 'roller = () ? 0 1) = #(st 'balls) ? (st 'balls) (balls-new lv sc))
               _ (each bl (b \ pins b 'pk () 'r (b 'kind @ 'plush (sc 'plushes (b 'i) 'r) (b 'r))))
               (seen-by (pins st 'hum () 'lvl lv 'sc sc 'doors ds 'cars cs 'lifts ls 'gates gs 'balls bl 'msg ("read " + st 'path + " again")
                               'err 0 'msg-t (st 'mt)) now))))))
 (dir-of p) (: (go i) (i < 0 ? "" (p i @ 47 (snip p 0 (i + 1)) (go (i - 1)))) (go (#p - 1)))
 ; --- the walk, on view's loop; world-run raises the stage. o 'loading draws the loading
 ;     screen, as view-loading calls it; view-spin unless said ---
 (phone? st) (st 'win && string? (getenv "LOVE_FACE"))
 thumb-text "left thumb walks, further runs  ·  right thumb looks  ·  a right tap or a second finger jumps, a left tap acts  ·  Back twice leaves, the top's middle the console"
 ; the console's words here: those of any walk, and the loop's where the level has a deck
 (world-words st) ([["tp" "tp x y z: stand there" (\ x y z (pins st 'px (1.0 * x) 'py (y + eye-h) 'pz (1.0 * z) 'vy 0.0, where st))]
                    ["at" "where you stand" (where st)]
                    ["tread" "tread 'K V: how walking feels, K accel stop air-stop (seconds, accel 0 off) or feet (metres)" (k \ v \ (pin (peep st 'tread () @ () (: t {} (pin st 'tread t, t)) t t) k (1.0 * v), v))]
                    ["noclip" "noclip (): fly through walls, or walk again" (_ \ (pins st 'fly (1 - peep st 'fly 0) 'mu 0 'fv 0.0 'gv 0.0 'hoist (), st 'fly))]
                    ["warp" "warp file entry: to another level beside this one, entry () its start" (go! st)]]
   + (two? (st 'lvl 'decks) ? [["loop-end" "loop-end (): the loop worn all away, begun if it is not" (con-loop st)]] ()))
 (world-console st ln) (con-eval world-words st ln)
 (con-loop st _) (: _ (tablet? (st 'music) ? 0 (play! st)) m (st 'music) _ (pin m 'n (int (song-rate * m 'd 'gone) + 1)) (world-loop st))
 (world-tap st x y) [101]
 (world-walk o lv)
   (view-walk {'new (w \ h \ (: p (o 'level) win (o 'win)
                               ; ..the reading's tick going on for the first making, so its screen runs on
                               ld (_ \ peep o 'tk () @ () (view-loading win (tablet? win ? () [0 0 w (h // 2)]) (peep o 'loading view-spin)) t (pin o 'tk (), t))
                               nm (o 'entry) came (peep o 'came 0)
                               st (pins (state-at w h lv (dir-of p) ld nm) 'cut (came ? () (lv 'shots)) 'puff (came || !(lv 'winded) ? 0.0 1.0) 'deep (o 'md = 'window || view-deep? ()) 'kitty (mesh-mode (o 'md))
                                        'win (o 'win) 'path p 'scale (peep o 'scale 2) 'sway (peep o 'sway 0))
                               _ (phone? st ? (pins st 'msg thumb-text 'msg-t 0.0))
                               _ (mesh-gpu st)         ; its helper built while loading, not in a frame
                               (world-watch (world-size st w (h // 2)))))
               'stick [119 115 97 100 87] 'tap world-tap 'winds world-winds? 'leans world-walks? 'lean world-lean 'hop world-hop 'poised world-poised
               'size world-size 'frame world-frame 'key world-step 'look world-look 'mouse world-mouse
               'binds (view-bind view-binds world-binds) 'listed (view-listed ['sprint 'sprint-back 'sprint-left 'sprint-right 'strafe-left 'strafe-right 'jump 'tap 'where 'finer 'coarser 'auto 'console])
               'words world-words
               'walking (view-walking + ['sprint 'strafe-left 'strafe-right 'sprint-back 'sprint-left 'sprint-right]) 'repeat [0 0] 'held (st \ peep st 'eye 'walk = 'walk)
               'tick (st \ (walk-dt st,
                            world-move st,
                            (st 't % watch-every @ 0 (world-watch st))))
               'fps fps 'linger 0 'next ()
               'song (hn \ (hn ? (mix-new hn world-sound (st \ [(st 'px) (st 'pz) (st 'th)]) {'near 2.0 'far 40.0 'fps fps 'gain 12000.0 'bus hum-bus}) ()))
               'win (o 'win)})
 ; ..the level named, else the tree's own on disk, else the one the binary carries
 ; ..read on the stage, so the loading screen stands for it; why it would not read comes after
 (carried p) (two? (stat p) ? p ("/love/" + p))
 (world-run o) (: p (o 'level @ () (carried the-level) q q)
                  bad {}
                  r (view-stage (pin o 'level p)
                       (o2 \ world-tick o2 p @ lv (string? lv ? (pin bad 'why lv) (world-go o2 lv)))
                       (_ \ (say out mesh-gone, flush out)))
   (bad 'why ? (say err ("world: " + p + ": " + bad 'why + "\n"), flush err, 1) r))
 (world-tick o p) (view-tick (o 'win) (peep o 'loading view-spin) @ tk (pin o 'tk tk, view-busy tk (_ \ world-loading p tk)))
 ; ..and on to the level a walk left for, in the same window, as long as there is one
 (world-go o lv) (: st (world-walk o lv) g (st 'goto)
   (? (atom? g) st
      (: p (g 0) l2 (world-tick o p)
         (string? l2 ? (say err ("world: " + p + ": " + l2 + "\n"), flush err, st) (world-go (pins o 'level p 'entry (g 1) 'came 1) l2)))))
 world-usage "usage: love play LEVEL.l [--kitty|--cells|-w|--window] [--scale 1|2|4|8] [--sway]   (w s or k j step, a d sidestep, with shift a sprint, space jumps and pulls up onto a ledge, w and s facing a tree's trunk climb it, h l turn, u n look, walk into a ball to kick it, p where you stand; in a window a click takes a ball or a plush near, held it winds a throw that letting go throws, and the right button drops it; ? the keys, ~ a console (ctrl-d shuts it, ctrl-w m x + - = its pane), 0 the picture's scale by itself again; in a window a click looks by the mouse and esc lets it go; q or esc leaves; the level is read again when it changes)"
 ; the words, as a tablet for world-run, or () where one is wrong or said twice
 (world-opts as) (view-words as [(view-flag "--kitty" 'md 'kitty) (view-flag "--cells" 'md 'cells) (view-flag "--sway" 'sway 1) view-window view-scale
                                    (view-arg "--level" 'level (w \ w)) (l \ <l 0 != 45 ? ['level <l >l])])
 (world-main as) (view-main "world" world-usage world-opts world-run as)
 ; ..and the dream, a game of its levels from the apartment on: the apartment, earth, the ring
 ; and the lighthouse
 dream-usage "usage: love play dream [--kitty|--cells|-w|--window] [--scale 1|2|4|8] [--sway]   (the world's keys; ? says them)"
 (dream-main as) (view-main "dream" dream-usage world-opts world-run (["--level" (carried "src/apps/lore/levels/apartment.l")] + as))
 ; --- the editor: the level's text in vi on the right and its scene on the left, in one
 ;     window. ctrl-w and slip's keys for the panes, a click on the scene puts vi on the form that made
 ;     what it hit, the right button held looks by the mouse, and coming back to the scene
 ;     reads it again from vi's text when that has changed; vi's :w writes the file ---
 ; ..the panes in a window W by H, a scene pixel s by s of the window's, at first about 320
 ; across the scene's half; + and - on the scene finer or coarser, 1 to 8
 (edit-lay ps W H s) (: _ (slip-lay ps W H) b (slip-box ps 'scene)
   {'ps ps 'W W 'H H 'es s 'sx (b 0) 'sy (b 1) 'sw (b 2) 'sh (b 3) 'pw (max 2 (b 2 // s)) 'ph (max 2 (b 3 // s // 2 * 2)) 'rows (slip-cells ps 'vi 3)})
 (edit-scale W) (max 2 (min 8 ((W // 2 + 160) // 320)))
 ; ..the loading screen in the scene's pane as it is laid now
 (edit-load win ly) (_ \ view-loading win [(ly 'sx) (ly 'sy) (ly 'sx + ly 'sw) (ly 'sy + ly 'sh)] view-spin)
 ; ..the panes laid again, the scene sized to them
 (edit-relay ed ly) (: st (ed 'st)
   (pins ed 'lay ly 'scr (slip-screen (ly 'ps) 'vi) 'dirty 1, slip-clear (window-paper (ed 'win)) (ly 'W) [0 0 (ly 'W) (ly 'H)], pin st 'load (edit-load (ed 'win) ly), world-size st (ly 'pw) (ly 'ph // 2), ed))
 (edit-rescale ed a) (: ly (ed 'lay) s (ly 'es) s2 (a @ 'finer (max 1 (s - 1)) (min 8 (s + 1)))
   (s2 = s ? ed (: _ (edit-relay ed (edit-lay (ly 'ps) (ly 'W) (ly 'H) s2)) ((ed 'vi) 'vmsg (ed 'vs) ("a scene pixel " + show s2 + " of the window's"), ed))))
 (edit-text ls) (foldl (a \ l \ a + l + "\n") "" ls)
 ; ..the scene read again from vi's text, when it is not what the scene was read from
 (edit-sync ed) (: vi (ed 'vi) vs (ed 'vs) t (edit-text (vs 'lines)) st (ed 'st)
   (? (t = ed 'text) ed
      (: lv (world-read t)
         (? (string? lv) (vi 'vmsg vs ("scene: " + lv), pins ed 'text t 'dirty 1)
            (: ds (#(lv 'doors) = #(st 'lvl 'doors) ? (st 'doors) (map (_ \ 0.0) (lv 'doors)))
               sc (loader st @ tk (view-busy tk (_ \ scene lv (st 'dir) (st 'sc) tk)))
               _ (pins st 'lvl lv 'sc sc 'doors ds 'cars (cars-new lv) 'lifts (lifts-new lv) 'gates (gates-new lv) 'balls (balls-new lv sc))
               (vi 'vmsg vs "scene read again", pins ed 'text t 'dirty 1))))))
 ; ..vi's cursor on the text's offset a, its line a third of the way down the pane
 (edit-at ed a) (: t (ed 'text) vs (ed 'vs) (bol i) (i < 0 || t i = 10 ? (i + 1) (bol (i - 1))) l0 (bol (a - 1))
   r (net (map (i \ t i = 10) ^l0))
   (pins vs 'row r 'col (a - l0) 'top (max 0 (r - (ed 'lay 'rows) // 3)) 'tops 0, pin ed 'dirty 1, r))
 ; ..what the scene's pixel x y shows chosen, vi on the form that made it, and a drag begun
 ; from where it was hit: across the floor's level, or with shift held across the face hit,
 ; squared to its nearest axis
 (edit-pick ed x y) (: vi (ed 'vi) vs (ed 'vs) t (ed 'text) st (ed 'st) h (world-pick st x y)
   sp (tablet? h ? (world-span t (h 'src)) ())
   (? (atom? sp) (pins ed 'sel () 'drag (), vi 'vmsg vs (tablet? h ? "nothing in the text made that" "nothing there"))
      (: p (h 'p) hn (h 'n) ax (? (mag (hn 0) >= mag (hn 1) && mag (hn 0) >= mag (hn 2)) 0 (mag (hn 1) >= mag (hn 2)) 1 2)
         n (? !(ed 'shift) [0.0 1.0 0.0] (map (i \ i = ax ? 1.0 0.0) ^3))
         (pins ed 'sel (h 'src) 'sb (h 'b) 'drag {'p0 p 'n n 'c (dot n p) 'off [0.0 0.0 0.0] 'xf (peep h 'xf (edit-xf ed (h 'b)))},
          vi 'vmsg vs ("line " + show (edit-at ed (sp 0) + 1))))))
 ; ..the drag to where the ray through x y meets its plane, a twentieth of a metre at a time
 (edit-drag ed x y) (: g (ed 'drag) n (g 'n)
   (meet e d) (: k (dot n d) t (mag k < 1e-6 ? -1.0 ((g 'c - dot n e) / k)) (t > 0.0 ? {'t t 'q (c+ e (c* t d))} ()))
   (world-cast (ed 'st) x y meet @ () g h (pin g 'off (map (i \ floor (20.0 * (h 'q i - g 'p0 i) + 0.5) / 20.0) ^3))))
 ; ..a number as the text says it, a twentieth at most
 (edit-num x) (: k (floor (20.0 * x + 0.5)) (k % 20 @ 0 (show (k // 20)) (show (k / 20.0))))
 (edit-vec v) ("[" + edit-num (v 0) + " " + edit-num (v 1) + " " + edit-num (v 2) + "]")
 (edit-lines t) (: (go i j acc) (? (i >= #t) (rev (j < i ? ((snip t j i) . acc) acc)) (t i = 10) (go (i + 1) (i + 1) ((snip t j i) . acc)) (go (i + 1) j acc))
   (go 0 0 ()))
 ; --- a move or a turn laid into a form's own numbers, as scenery's (move ..) and (turn ..)
 ;     would place it, so the text keeps no record of how it got there. an op is a swing
 ;     about the upright and a shift after it, {'deg 'co 'si 'sq 'qn 'tx 'ty 'tz}, swung as
 ;     scenery swings. answers the edits [from to text], or 'no where a form's numbers are
 ;     not all there to change ---
 ; ..each form's arguments: p a point, v a way (swung, not shifted), b a bearing, s points, r a
 ; drape's rows of them, P parts, _ left be; only quarter swings for rw-square, none for rw-still
 rw-kinds {'book "pb" 'plush "pb" 'mattress "pb" 'pencil "pb_" 'telescope "pb__" 'start "pb_" 'shot "_pb_" 'orb "p___"
           'ball "p" 'bulb "p_" 'rod "pp___" 'cut "pppP" 'spinner "p____" 'decal "pvv___" 'ad "pvv___"
           'neon "pv___" 'sconce "pvv__" 'sign "p___" 'poster "p___" 'flames "_s" 'prism "_s" 'drape "_r"
           'coarse "_P" 'whole "P" 'skin "_P" 'solid "P" 'air "P" 'box "pp" 'room "pp" 'street "pp"
           'window "pp_" 'grav "pp_" 'door "p__" 'strip-light "p" 'bin "p_____"
           'furnish "_pb_" 'sweep "s___" 'lathe "p___" 'rock "p__" 'plant "p__" 'produce "p__" 'pile "_pb__"}
 rw-square ['box 'room 'street 'window 'grav 'door 'strip-light]
 rw-still ['bin 'lathe 'rock 'plant 'produce]
 ; ..a swing of d degrees, a quarter's exact, shifted by t
 (rw-op d t) (: q (floor (d / 90.0 + 0.5)) e (d - 90.0 * q) sq (-1e-9 < e && e < 1e-9) qn ((q % 4 + 4) % 4)
   {'deg d 'sq sq 'qn qn 'co (sq ? (qn @ 0 1.0 1 0.0 2 -1.0 3 0.0) (cos (d * pi / 180.0)))
    'si (sq ? (qn @ 0 0.0 1 1.0 2 0.0 3 -1.0) (sin (d * pi / 180.0))) 'tx (t 0) 'ty (t 1) 'tz (t 2)})
 (rw-shift d) (rw-op 0.0 d)
 (rw-way op v) [(v 0 * op 'co + v 2 * op 'si) (v 1) (v 2 * op 'co - v 0 * op 'si)]
 (rw-pt op p) (c+ (rw-way op p) [(op 'tx) (op 'ty) (op 'tz)])
 (rw-turn d c) (: o (rw-op d [0.0 0.0 0.0]) w (rw-way o [(c 0) 0.0 (c 1)]) (rw-op d [(c 0 - w 0) 0.0 (c 1 - w 2)]))
 (rw-then a b) (rw-op (a 'deg + b 'deg) (rw-pt a [(b 'tx) (b 'ty) (b 'tz)]))
 (rw-inv a) (: o (rw-op -(a 'deg) [0.0 0.0 0.0]) (rw-op -(a 'deg) (c* -1.0 (rw-way o [(a 'tx) (a 'ty) (a 'tz)]))))
 (rw-still? op) (op 'sq && op 'qn = 0)
 (rw-none? op) (rw-still? op && mag (op 'tx) < 1e-9 && mag (op 'ty) < 1e-9 && mag (op 'tz) < 1e-9)
 ; ..a number as the text says it, to a ten-thousandth
 (rw-num x) (: k (int (floor (x * 10000.0 + 0.5))) a (k < 0 ? -k k) f (a % 10000)
   (trim z) (z (#z - 1) @ 48 (trim (snip z 0 (#z - 1))) z)
   ((k < 0 ? "-" "") + show (a // 10000) + (f @ 0 "" ("." + trim (snip (show (10000 + f)) 1 5)))))
 (rw-vec v) ("[" + rw-num (v 0) + " " + rw-num (v 1) + " " + rw-num (v 2) + "]")
 (rw-deg v) (rw-num (v - 360.0 * floor ((v + 180.0) / 360.0)))
 (rw-read t k) (<(sounds (snip t (k 0) (k 1))) @ n (charm? n || gem? n ? (1.0 * n) ()))
 (rw-nums t k n) (t (k 0) @ 91 (: vs (map (rw-read t) (sx-kids t (k 0))) (#vs = n && !(elem () vs) ? vs ())) ())
 (rw-join es) (any (e \ e = 'no) es ? 'no (cats es))
 ; ..one argument k of kind c
 (rw-arg t op c k) (? (c = 95) ()
   (c = 112) (rw-nums t k 3 @ () 'no p [[(k 0) (k 1) (rw-vec (rw-pt op p))]])
   (c = 118) (rw-nums t k 3 @ () 'no v (rw-still? op ? () [[(k 0) (k 1) (rw-vec (rw-way op v))]]))
   (c = 98) (rw-read t k @ () 'no b (rw-still? op ? () [[(k 0) (k 1) (rw-deg (b + op 'deg))]]))
   (c = 115) (t (k 0) @ 91 (rw-join (map (rw-arg t op 112) (sx-kids t (k 0)))) 'no)
   (c = 114) (t (k 0) @ 91 (rw-join (map (q \ t (q 0) = 91 ? (rw-arg t op 115 q) (snip t (q 0) (q 1) @ "()" () 'no)) (sx-kids t (k 0)))) 'no)
   (c = 80) (t (k 0) @ 91 (rw-join (map (rw-form t op) (sx-kids t (k 0)))) 40 (rw-form t op k) 'no)
   'no)
 ; ..a (move ..) or (turn ..) w round one form: the two laid into that form and the wrapper
 ; gone, or 'no; and its parts each given the op as they see it, the wrapper kept
 (rw-flat t op k w ps) (: es (#ps = 1 && t (ps 0 0) = 40 ? (rw-form t (rw-then op w) (ps 0)) 'no)
   (es @ 'no 'no ([[(k 0) (ps 0 0) ""] [(ps 0 1) (k 1) ""]] + es)))
 (rw-group t op w ps) (rw-join (map (q \ rw-arg t (rw-then (rw-inv w) (rw-then op w)) 80 q) ps))
 ; ..the form k, by its head
 (rw-form t op k) (: ks (sx-kids t (k 0)) hd (two? ks && t (k 0) = 40 ? (snip t (ks 0 0) (ks 0 1)) "") as >ks h (sounds hd @ l (two? l ? <l ()))
   (? (rw-none? op) ()
      (hd = "move") (rw-nums t (as 0) 3 @ () 'no o
         (: w (rw-shift o) es (rw-flat t op k w >as)
            ; ..else a group shifted: its move's on further
            (? (es != 'no) es (rw-still? op) [[(as 0 0) (as 0 1) (rw-vec [(o 0 + op 'tx) (o 1 + op 'ty) (o 2 + op 'tz)])]]
               (rw-group t op w >as))))
      (hd = "turn") (: d (rw-read t (as 0)) c (rw-nums t (as 1) 2)
         (? (d = () || c = ()) 'no
            (: w (rw-turn d c) es (rw-flat t op k w (drop 2 as)) a (rw-then op w) f (rw-pt a [(c 0) 0.0 (c 1)])
               ; ..else swung about its own middle: its turn's degrees on further
               (? (es != 'no) es (mag (f 0 - c 0) < 1e-6 && mag (f 2 - c 1) < 1e-6 && mag (a 'ty) < 1e-9) [[(as 0 0) (as 0 1) (rw-deg (a 'deg))]]
                  (rw-group t op w (drop 2 as))))))
      (hd = "repeat") (rw-nums t (as 1) 3 @ () 'no o
         (rw-join ((rw-still? op ? () [[(as 1 0) (as 1 1) (rw-vec (rw-way op o))]]) . map (rw-arg t op 80) (drop 2 as))))
      (elem hd ["mirror-x" "mirror-z"]) (? (!(rw-still? op)) 'no
         (: c (rw-read t (as 0)) (c @ () 'no (rw-join ([[(as 0 0) (as 0 1) (rw-num (c + op (hd @ "mirror-x" 'tx 'tz)))]] . map (rw-arg t op 80) >as)))))
      (hd = "across") (? (#as != 1) 'no
         (: es (rw-form t (pin (rw-then op (rw-shift [0.0 0.0 0.0])) 'nf 1) (as 0)) flip (op 'qn % 2 = 1)
            (es = 'no || !flip ? es ([[(k 0) (as 0 0) ""] [(as 0 1) (k 1) ""]] + es))))
      !(elem h (keys rw-kinds)) 'no
      (!(rw-still? op) && (elem h rw-still || (!(op 'sq) && elem h rw-square))) 'no
      (: cs (rw-kinds h) (#as < #cs ? 'no
         (: es (rw-join (map (i \ rw-arg t op (cs i) (as i)) ^#cs))
            (es != 'no && h = 'strip-light && op 'qn % 2 = 1 && peep op 'nf 0 = 0 ? ([[(k 0) (k 0) "(across "] [(k 1) (k 1) ")"]] + es) es))))))
 ; ..the op o on the form at path p, lifted through every (move ..) or (turn ..) holding it
 ; alone, so those go too: [path op] for the outermost
 (rw-lift t p o) (: q (rev >(rev p)) f (two? q ? (world-span t q) ())
   (? (atom? q || atom? f || t (f 0) != 40) [p o]
      (: ks (sx-kids t (f 0)) hd (snip t (ks 0 0) (ks 0 1)) as >ks
         w (? (hd = "move" && #as = 2) (rw-nums t (as 0) 3 @ () () v (rw-shift v))
              (hd = "turn" && #as = 3) (: d (rw-read t (as 0)) c (rw-nums t (as 1) 2) (d = () || c = () ? () (rw-turn d c)))
              ())
         (tablet? w ? (rw-lift t q (rw-then w (rw-then o (rw-inv w)))) [p o]))))
 ; ..the op o laid into the form at path p, the edits and the path the form ends at, or 'no
 (rw-at t p o) (: l (rw-lift t p o) sp (world-span t (l 0)) es (atom? sp ? 'no (rw-form t (l 1) sp))
   (es @ 'no 'no [es (l 0)]))
 ; ..the edits laid into t, the last first
 (rw-lay t es) (foldl (\ s e (snip s 0 (e 0) + e 2 + snip s (e 1) #s)) t (rev (sort es)))
 ; ..the drag let go: the chosen form's own numbers moved as far, or where they cannot all
 ; be, the form in a (move ..) or its move's by further, none where that comes to nothing;
 ; vi's text that, undoably, and the scene read again
 (edit-drop ed) (: g (ed 'drag) off (xf-from (peep g 'xf xf-id) (g 'off)) t (ed 'text) sp (world-span t (ed 'sel))
   _ (pin ed 'drag ())
   r (atom? sp ? 'no (rw-at t (ed 'sel) (rw-shift off)))
   (? (all (i \ off i = 0.0) ^3 || atom? sp) ed
      (r != 'no) (edit-put (pin ed 'sel (r 1)) (rw-lay t (r 0)) ("moved by " + edit-vec off))
      (: a (sp 0) b (sp 1) ks (sx-kids t a) hd (two? ks ? (snip t (ks 0 0) (ks 0 1)) "")
         vk (#ks = 3 && t (ks 1 0) = 91 ? (sx-kids t (ks 1 0)) ())
         base (map (k \ <(sounds (snip t (k 0) (k 1))) @ n (charm? n || gem? n ? n 'no)) vk)
         mv (hd = "move" && #base = 3 && !(elem 'no base))
         to (map (i \ (mv ? (base i) 0) + off i) ^3) inner (mv ? (snip t (ks 2 0) (ks 2 1)) (snip t a b))
         f2 (all (i \ mag (to i) < 0.025) ^3 ? inner ("(move " + edit-vec to + " " + inner + ")"))
         (edit-put ed (snip t 0 a + f2 + snip t b #t) ("moved to " + edit-vec to)))))
 ; ..vi's text t, undoably, the cursor where it was, the scene read again, and m said
 (edit-put ed t m) (: vs (ed 'vs) vi (ed 'vi) row (vs 'row) col (vs 'col) top (vs 'top)
   _ (vi 'vsnap vs) _ (pins vs 'lines (edit-lines t) 'row row 'col col 'top top 'dirty 1) _ (vi 'vgen vs)
   _ (edit-sync ed)
   (vi 'vmsg vs m, ed))
 ; ..brush i's place from its form's own, [a b c d tx tz] as scenery keeps it: a mirror's
 ; copy turned over, a turn's swung
 (edit-xf ed i) (peep (peep (ed 'st 'lvl 'brushes) i {}) 'xf xf-id)
 ; ..a step v in the form's own terms as the world has it, and back; a point likewise
 (xf-to x v) [(x 0 * v 0 + x 1 * v 2) (v 1) (x 2 * v 0 + x 3 * v 2)]
 (xf-from x v) [(x 0 * v 0 + x 2 * v 2) (v 1) (x 1 * v 0 + x 3 * v 2)]
 (xf-at x p) (c+ (xf-to x p) [(x 4) 0.0 (x 5)])
 (xf-back x p) (xf-from x [(p 0 - x 4) (p 1) (p 2 - x 5)])
 ; ..1 where the form's own clockwise is the world's, -1 where a mirror turned it over
 (xf-hand x) (x 0 * x 3 - x 1 * x 2 > 0.0 ? 1.0 -1.0)
 ; ..p swung d degrees clockwise from above about c [x z], as scenery's turn swings it
 (edit-swing d c p) (: r (d * pi / 180.0) co (cos r) si (sin r) dx (p 0 - c 0) dz (p 2 - c 1)
   [(c 0 + dx * co + dz * si) (p 1) (c 1 + dz * co - dx * si)])
 ; ..the chosen form's brushes, each as the drag has it: a move as far on as off, the
 ; others as their place has it, or a swing about its middle; and their edges, [a b] pairs,
 ; with a swing's ring round them on the floor and a spoke to where it points
 (edit-sel ed) (: sel (ed 'sel) lb (ed 'st 'lvl 'brushes) (atom? sel ? () (filter (i \ lb i 'src = sel) ^#lb)))
 ; ..and its props, orbs and strip lights, and a box's eight corners and twelve edges
 (edit-props ed) (: sel (ed 'sel) (atom? sel ? () (filter (b \ b 'src = sel) (world-props (ed 'st 'lvl) (ed 'st 'sc)))))
 (box-corners bx) (map (j \ map (i \ (j >> i & 1) = 0 ? (bx 0 i) (bx 1 i)) ^3) ^8)
 (box-edges bx) (: c (box-corners bx) (catmap (j \ catmap (i \ (j >> i & 1) = 0 ? [[(c j) (c (j | (1 << i)))]] ()) ^3) ^8))
 (edit-edges ed off) (: st (ed 'st) bs (st 'sc 'brushes) is (edit-sel ed) g (ed 'drag) hs (tablet? g ? (peep g 'xf xf-id) xf-id)
   sw (tablet? g && g 'kind = 'turn) m0 (xf-from hs off)
   (mvx x) (? sw (p \ xf-at x (edit-swing (g 'dl) (g 'cl) (xf-back x p))) (: o (xf-to x m0) (p \ c+ p o)))
   (mv i) (mvx (edit-xf ed i))
   ring (? !sw () (: c (g 'cw) R (g 'r) y (g 'y) (on a) (: t (a * pi / 180.0) [(c 0 + R * sin t) y (c 2 + R * cos t)])
                     ([[[(c 0) y (c 2)] (on (g 'aw))]] + map (k \ [(on (7.5 * k)) (on (7.5 * k + 7.5))]) ^48)))
   (ring + catmap (i \ (: m (mv i)
                             (catmap (ps \ (#ps >= 3 ? (map (j \ [(m (ps j)) (m (ps ((j + 1) % #ps)))]) ^#ps) ())) ((bs i) 'faces))))
                     is
    + catmap (b \ (: m (mvx (b 'xf)) (map (q \ [(m (q 0)) (m (q 1))]) (box-edges (prop-box b))))) (edit-props ed)))
 ; ..a swing of the chosen form begun: about the middle of the brushes placed as the one
 ; clicked, or a (turn ..)'s own middle where the form is one; on the floor under them
 (edit-turned t sp) (: ks (sx-kids t (sp 0)) hd (two? ks ? (snip t (ks 0 0) (ks 0 1)) "")
   (num q) (<(sounds (snip t (q 0) (q 1))) @ n (charm? n || gem? n ? (1.0 * n) ()))
   (? (hd != "turn" || #ks != 4 || t (ks 2 0) != 91) ()
      (: d (num (ks 1)) c (map num (sx-kids t (ks 2 0)))
         ((charm? d || gem? d) && #c = 2 && !(elem () c) ? [d c (ks 3)] ()))))
 (edit-spin-new ed) (: st (ed 'st) bs (st 'sc 'brushes) is (edit-sel ed) t (ed 'text) sp (atom? (ed 'sel) ? () (world-span t (ed 'sel)))
   pr (edit-props ed)
   hx (? (two? is) (edit-xf ed (elem (ed 'sb) is ? (ed 'sb) <is)) (two? pr) (<pr 'xf) xf-id) mine (filter (i \ edit-xf ed i = hx) is)
   ps (catmap (i \ cats (filter (f \ #f >= 3) ((bs i) 'faces))) mine + catmap (box-corners * prop-box) (filter (b \ b 'xf = hx) pr))
   (? (atom? ps || atom? sp) ()
      (: w (c* (1.0 / #ps) (foldl c+ [0.0 0.0 0.0] ps)) tn (edit-turned t sp)
         cl (two? tn ? (tn 1) (: q (xf-back hx w) [(floor (20.0 * q 0 + 0.5) / 20.0) (floor (20.0 * q 2 + 0.5) / 20.0)]))
         cw (xf-at hx [(cl 0) 0.0 (cl 1)]) y (foldl (\ m p (min m (p 1))) (<ps 1) ps)
         R (foldl (\ m p (: dx (p 0 - cw 0) dz (p 2 - cw 2) (max m (sqrt (2 dx + 2 dz))))) 0.0 ps)
         {'kind 'turn 'xf hx 'cl cl 'cw [(cw 0) y (cw 2)] 'y y 'r (R + 0.25) 'a0 () 'aw 0.0 'dl 0.0})))
 ; ..the swing to where the pointer at x y points across its floor, 15 degrees at a time or
 ; with ctrl held 1
 (edit-spin-to ed x y) (: g (ed 'drag) c (g 'cw)
   (meet e d) (: t (mag (d 1) < 1e-6 ? -1.0 ((g 'y - e 1) / d 1)) (t > 0.0 ? {'t t 'q (c+ e (c* t d))} ()))
   h (world-cast (ed 'st) x y meet)
   (? (!(tablet? h)) g
      (: q (h 'q) a (atan2 (q 0 - c 0) (q 2 - c 2) * 180.0 / pi)
         (? (g 'a0 = ()) (pin g 'a0 a)
            (: v (a - g 'a0) w (v - 360.0 * floor ((v + 180.0) / 360.0)) k (ed 'ctrl ? 1.0 15.0) s (k * floor (w / k + 0.5))
               (pins g 'aw (g 'a0 + s) 'dl (s * xf-hand (g 'xf)), (ed 'vi) 'vmsg (ed 'vs) ("turning " + edit-num s)))))))
 ; ..the chosen form swung dl degrees of its own about cl: its own numbers turned, or where
 ; they cannot all be, in a (turn ..), or its turn's degrees on further, or out of it where
 ; they come round to nothing
 (edit-spin ed dl cl) (: t (ed 'text) sp (world-span t (ed 'sel)) _ (pin ed 'drag ())
   r (atom? sp ? 'no (rw-at t (ed 'sel) (rw-turn dl cl)))
   (? (atom? sp || mag dl < 1e-9) ed
      (r != 'no) (edit-put (pin ed 'sel (r 1)) (rw-lay t (r 0)) ("turned by " + edit-num dl))
      (: a (sp 0) b (sp 1) tn (edit-turned t sp) v ((two? tn ? (tn 0) 0.0) + dl) dg (v - 360.0 * floor ((v + 180.0) / 360.0))
         c (two? tn ? (tn 1) cl) inner (two? tn ? (snip t (tn 2 0) (tn 2 1)) (snip t a b))
         f2 (mag dg < 0.025 ? inner ("(turn " + edit-num dg + " [" + edit-num (c 0) + " " + edit-num (c 1) + "] " + inner + ")"))
         (edit-put ed (snip t 0 a + f2 + snip t b #t) ("turned to " + edit-num dg)))))
 ; ..the chosen form stepped d degrees clockwise as the world sees it
 (edit-step ed d) (: g (edit-spin-new ed) (tablet? g ? (edit-spin ed (d * xf-hand (g 'xf)) (g 'cl)) ed))
 ; ..a line from pixel pa to pb on the w by h frame f, in ink
 edit-ink 16756784
 (edit-line f w h pa pb ink) (: (ab x) (x < 0.0 ? -x x)
   n (min 3000 (floor (max (ab (pb 0 - pa 0)) (ab (pb 1 - pa 1)))) + 1)
   K (iota (n + 1)) X (pa 0 + (pb 0 - pa 0) * K / n) Y (pa 1 + (pb 1 - pa 1) * K / n)
   S (iota ((X >= 0.0) * (X < 1.0 * w) * (Y >= 0.0) * (Y < 1.0 * h)))
   (#S @ 0 f (pin f ((floor Y * w + floor X) S) ink)))
 ; ..the chosen form's brushes, outlined on the frame f through whatever is before them, as
 ; far on as a drag has them
 (edit-outline ed f) (: sel (ed 'sel) st (ed 'st)
   (? (atom? sel) f
      (: r (world-ray st 0 0) e (r 0) v (r 2) w (v 'w) h (v 'h) rt (v 'r) up (v 'u) fw (v 'f) me (c* -1.0 e)
         foc (w / 2.0 / tan (fov / 2.0)) off (tablet? (ed 'drag) ? (ed 'drag 'off) [0.0 0.0 0.0])
         (pr p) (: d (c+ p me) z (dot d fw) [(w / 2.0 + foc * dot d rt / z) (h / 2.0 - foc * dot d up / z)])
         (cl a b za zb) (c+ a (c* ((0.1 - za) / (zb - za)) (c+ b (c* -1.0 a))))
         (seg f a b) (: za (dot (c+ a me) fw) zb (dot (c+ b me) fw)
           (? (za < 0.1 && zb < 0.1) f
              (edit-line f w h (pr (za < 0.1 ? (cl a b za zb) a)) (pr (zb < 0.1 ? (cl b a zb za) b)) edit-ink)))
         (foldl (\ f q (seg f (q 0) (q 1))) f (edit-edges ed off)))))
 ; --- the plan: the level from above, cut plan-cut over a floor 'fl and seen plan-deep down,
 ;     'k pixels a metre about 'c [x z]; the rock dark, the walls at the cut light, a grid ---
 plan-cut 1.5
 plan-deep 6.0
 plan-rock 1447452
 plan-rule 2763315
 plan-wall 14211296
 plan-me 6348896
 (plan-snap v) (floor (2.0 * v + 0.5) / 2.0)        ; a room's corners, half a metre at a time
 (plan-nudge v) (floor (4.0 * v + 0.5) / 4.0)       ; ..and a move, a quarter
 ; ..the place under pixel x y, and the pixel over the place x z
 (plan-at p w h x y) [(p 'c 0 + (x + 0.5 - w / 2.0) / p 'k) (p 'c 1 + (h / 2.0 - y - 0.5) / p 'k)]
 (plan-px p w h x z) [(w / 2.0 + (x - p 'c 0) * p 'k) (h / 2.0 - (z - p 'c 1) * p 'k)]
 ; ..the floors a plan can be cut over: the bottoms of the airs a body stands up in
 (plan-floors st) (sort (keys (foldl (\ t b (b 'air && b 'hi 1 - b 'lo 1 >= 2.0 ? (pin t (b 'lo 1) 1) t)) {} (st 'sc 'brushes))))
 ; ..the brushes the cut passes through at x z, the last carved first
 (plan-hits ed x z) (: bs (ed 'st 'sc 'brushes) P [x (ed 'plan 'fl + plan-cut) z]
   (rev (filter (i \ bs i 'land = () && all (pl \ dot (pl 0) P <= pl 1 + 1e-6) (bs i 'planes)) ^#bs)))
 ; ..the mask m with brush b laid over it where the cut passes through: 1 air, 0 rock
 (plan-carve m b p w h cut) (: lo (b 'lo) hi (b 'hi) a (plan-px p w h (lo 0) (hi 2)) z (plan-px p w h (hi 0) (lo 2))
   i0 (max 0 (floor (a 0))) i1 (min w (floor (z 0) + 1)) j0 (max 0 (floor (a 1))) j1 (min h (floor (z 1) + 1))
   (? (cut < lo 1 || hi 1 < cut || i1 <= i0 || j1 <= j0 || b 'land != ()) m
      (: nc (i1 - i0) Q (iota (nc * (j1 - j0))) S ((Q // nc + j0) * w + Q % nc + i0)
         X (p 'c 0 + (S % w + 0.5 - w / 2.0) / p 'k) Z (p 'c 1 + (h / 2.0 - S // w - 0.5) / p 'k)
         in (foldl (\ q pl (: n (pl 0) (q * (n 0 * X + n 2 * Z + n 1 * cut <= pl 1 + 1e-6)))) (S * 0 + 1) (b 'planes))
         (pin m (S (iota in)) (b 'air ? 1 0)))))
 ; ..what stays while the plan does: below the cut, the rooms flat lit straight down; at it,
 ; the rock and the walls; and the rules every metre, or further apart further out
 (plan-base ed p w h) (: st (ed 'st) sc (st 'sc) k (p 'k) c (p 'c) cut (p 'fl + plan-cut) hw (w / 2.0 / k) hh (h / 2.0 / k)
   pk (? (two? (ed 'ppk) && ed 'ppk 0 == sc) (ed 'ppk 1)
         (: l (map (q \ mesh-lamps (q 'pk) [0.9 0.9 0.9] [] [] 1.0) (sc 'chunks)) (pin ed 'ppk [sc l], l)))
   v {'w w 'h h 'cam (gem-tray [16] [(1.0 / hw) 0.0 0.0 -(c 0 / hw) 0.0 0.0 (1.0 / hh) -(c 1 / hh)
                                    0.0 (-2.0 / plan-deep) 0.0 (2.0 * cut / plan-deep - 1.0) 0.0 0.0 0.0 1.0])}
   f (mesh-frame v [(map (b \ b 0) pk) (map (b \ b 1) pk)] (sc 'texs) [0.0 0.0 0.0 0.0 0.0] 8 0 plan-rock)
   I (iota (w * h)) m (foldl (\ m b (plan-carve m b p w h cut)) (I * 0) (sc 'brushes))
   wall (m * (1 - (peep m (I - 1) 1) * (peep m (I + 1) 1) * (peep m (I - w) 1) * (peep m (I + w) 1)))
   g (? (k >= 8.0) 1.0 (k >= 2.0) 5.0 10.0)
   cx (c 0 + (iota w + 0.5 - w / 2.0) / k) cz (c 1 + (h / 2.0 - iota h - 0.5) / k)
   cr (floor (cx / g) != floor ((cx + 1.0 / k) / g)) rr (floor (cz / g) != floor ((cz - 1.0 / k) / g))
   rule (cr (I % w) + rr (I // w) > 0)
   A (iota (rule * m)) f1 (pin f A ((f A >> 1 & 8355711) + 4737096))
   (pin (pin (pin f1 (iota (m = 0)) plan-rock) (iota (rule * (m = 0))) plan-rule) (iota wall) plan-wall))
 ; ..a plan's frame: its base, the chosen form outlined, what a drag draws, the player
 (plan-pens ed) (: st (ed 'st) p (ed 'plan) dm (mesh-dims st) w <dm h (dm 1) key (show [(p 'c) (p 'k) (p 'fl) w h]) pc (ed 'pc)
   base (? (two? pc && pc 0 == st 'sc && pc 1 = key) (pc 2) (: b (plan-base ed p w h) (pin ed 'pc [(st 'sc) key b], b)))
   (ln f a b ink) (edit-line f w h (plan-px p w h (a 0) (a 2)) (plan-px p w h (b 0) (b 2)) ink)
   (box f a b) (: q [[(a 0) 0.0 (a 1)] [(b 0) 0.0 (a 1)] [(b 0) 0.0 (b 1)] [(a 0) 0.0 (b 1)]] (foldl (\ f j (ln f (q j) (q ((j + 1) % 4)) edit-ink)) f ^4))
   g (ed 'drag) off (tablet? g && g 'kind = 'move ? (g 'off) [0.0 0.0 0.0])
   f1 (foldl (\ f q (ln f (q 0) (q 1) edit-ink)) base (edit-edges ed off))
   f2 (tablet? g && elem (g 'kind) ['rect 'edge] ? (box f1 (g 'a) (g 'b)) f1)
   e [(st 'px) 0.0 (st 'pz)] (by x z) (c+ e [x 0.0 z]) s (sin (st 'th)) o (cos (st 'th)) r (0.15 * 16.0 / p 'k + 0.1)
   (ln (ln (ln f2 (by -r 0.0) (by r 0.0) plan-me) (by 0.0 -r) (by 0.0 r) plan-me) e (by (3.0 * r * s) (3.0 * r * o)) plan-me))
 ; ..the plan's chosen form's corners, where it is a room or a box the scene has only moved:
 ; their numbers' spans 'sa 'sb, the numbers 'a 'b, the shift 'd, the brushes' 'lo and 'hi
 (plan-box ed) (: t (ed 'text) st (ed 'st) sel (ed 'sel) sp (atom? sel ? () (world-span t sel))
   (num q) (<(sounds (snip t (q 0) (q 1))) @ n (charm? n || gem? n ? n 'no))
   (form i) (: ks (sx-kids t i) hd (two? ks ? (snip t (ks 0 0) (ks 0 1)) "")
     (? (t i != 40 || atom? ks) ()
        (elem hd ["room" "box"] && #ks >= 3 && t (ks 1 0) = 91 && t (ks 2 0) = 91) [(sx-kids t (ks 1 0)) (sx-kids t (ks 2 0))]
        (form (ks (#ks - 1) 0))))
   lb (st 'lvl 'brushes) bs (st 'sc 'brushes) is (filter (i \ lb i 'src = sel && take 4 (edit-xf ed i) = [1.0 0.0 0.0 1.0]) ^#lb)
   vk (atom? sp || atom? is ? () (form (sp 0)))
   (? (atom? vk || #(vk 0) != 3 || #(vk 1) != 3) ()
      (: a (map num (vk 0)) b (map num (vk 1))
         lo (foldl (\ m i (map (k \ min (m k) (bs i 'lo k)) ^3)) (bs <is 'lo) is)
         hi (foldl (\ m i (map (k \ max (m k) (bs i 'hi k)) ^3)) (bs <is 'hi) is)
         (? (elem 'no (a + b)) ()
            (: d (map (k \ lo k - min (a k) (b k)) ^3)
               (all (k \ mag (hi k - max (a k) (b k) - d k) < 1e-3) ^3 ? {'sa (vk 0) 'sb (vk 1) 'a a 'b b 'd d 'lo lo 'hi hi} ()))))))
 ; ..a drag begun on an edge of the chosen box, within three pixels, that moves that wall
 (plan-edge ed x y) (: p (ed 'plan) dm (mesh-dims (ed 'st)) w <dm h (dm 1) pb (plan-box ed)
   (? !(tablet? pb) ()
      (: lo (pb 'lo) hi (pb 'hi) a (plan-px p w h (lo 0) (lo 2)) b (plan-px p w h (hi 0) (hi 2)) X (x + 0.5) Y (y + 0.5)
         inx (a 0 - 3.0 <= X && X <= b 0 + 3.0) iny (b 1 - 3.0 <= Y && Y <= a 1 + 3.0)
         e (? (iny && mag (X - a 0) <= 3.0) [0 0] (iny && mag (X - b 0) <= 3.0) [0 1]
              (inx && mag (Y - a 1) <= 3.0) [2 0] (inx && mag (Y - b 1) <= 3.0) [2 1] ())
         (two? e ? {'kind 'edge 'ax (e 0) 'hi (e 1) 'pb pb 'a [(lo 0) (lo 2)] 'b [(hi 0) (hi 2)]} ()))))
 ; ..the plan clicked: on the chosen box's edge, a drag of that wall; with shift held, a room
 ; drawn; else what is there chosen, the first thing below the cut or the rock it cuts, vi
 ; on its form, and a drag of it
 (plan-press ed b x y) (: p (ed 'plan) vi (ed 'vi) vs (ed 'vs) dm (mesh-dims (ed 'st)) w <dm h (dm 1) q (plan-at p w h x y) k (p 'k)
   (? (b = 3) (pin ed 'pan [x y])
      (elem b [4 5]) (: k2 (max 2.0 (min 64.0 (b @ 4 (k * 1.25) (k / 1.25))))
                        (pins p 'k k2 'c (map (i \ q i - (q i - p 'c i) * k / k2) ^2)))
      (b != 1) ed
      (: eg (plan-edge ed x y) hs (plan-hits ed (q 0) (q 1)) bs (ed 'st 'sc 'brushes) lb (ed 'st 'lvl 'brushes)
         (src i) (peep lb i {} 'src)
         (? (tablet? eg) (pin ed 'drag eg)
            (ed 'shift) (: r (map plan-snap q) (pin ed 'drag {'kind 'rect 'a r 'b r 'in (filter (i \ bs i 'air) hs)}))
            (: c (p 'fl + plan-cut) dn (two? hs && bs <hs 'air ? (brush-ray bs [(q 0) c (q 1)] [0.0 -1.0 0.0] @ () () r [(r 'b)]) ())
               tk (filter (two? * src) (dn + hs)) sp (two? tk ? (world-span (ed 'text) (src <tk)) ())
               (? (atom? sp) (pins ed 'sel () 'drag (), vi 'vmsg vs "nothing there")
                  (pins ed 'sel (src <tk) 'sb <tk 'drag {'kind 'move 'q0 q 'off [0.0 0.0 0.0] 'xf (edit-xf ed <tk)},
                   vi 'vmsg vs ("line " + show (edit-at ed (sp 0) + 1)))))))))
 ; ..the pointer moved: the plan panned, or the drag on as far as the pointer
 (plan-move ed x y) (: p (ed 'plan) g (ed 'drag) dm (mesh-dims (ed 'st)) w <dm h (dm 1) q (plan-at p w h x y) o (ed 'pan)
   (? (two? o) (pins p 'c [(p 'c 0 - (x - o 0) / p 'k) (p 'c 1 + (y - o 1) / p 'k)], pin ed 'pan [x y])
      !(tablet? g) ed
      (g 'kind = 'move) (pin g 'off [(plan-nudge (q 0 - g 'q0 0)) 0.0 (plan-nudge (q 1 - g 'q0 1))])
      (g 'kind = 'rect) (: r (map plan-snap q) a (g 'a)
                           (pin g 'b r, (ed 'vi) 'vmsg (ed 'vs) ("a room " + edit-num (mag (r 0 - a 0)) + " by " + edit-num (mag (r 1 - a 1)))))
      (: j (g 'ax @ 0 0 1) s (g 'hi ? 'b 'a) c (g s) v (plan-snap (q j)) (pin g s (j @ 0 [v (c 1)] [(c 0) v])))))
 ; ..a drawn room let go: into the text after the chosen form's part, or at the end, as high
 ; as the room it was begun in, else plan-cut twice; then it chosen
 (plan-room ed g) (: a (g 'a) b (g 'b) x0 (min (a 0) (b 0)) x1 (max (a 0) (b 0)) z0 (min (a 1) (b 1)) z1 (max (a 1) (b 1))
   _ (pin ed 'drag ())
   (? (x1 - x0 < 0.5 || z1 - z0 < 0.5) ed
      (: in (g 'in) bs (ed 'st 'sc 'brushes) y0 (two? in ? (bs <in 'lo 1) (ed 'plan 'fl)) y1 (two? in ? (bs <in 'hi 1) (y0 + 2.0 * plan-cut))
         t (ed 'text) lv <(rev (sx-tops t)) ks (sx-kids t (lv 0)) sel (ed 'sel)
         j (two? sel && sel 0 < #ks ? (sel 0) (#ks - 1)) at (ks j 1)
         (bol i) (i <= 0 || t (i - 1) = 10 ? i (bol (i - 1))) ind (ks j 0 - bol (ks j 0))
         fm ("(room " + edit-vec [x0 y0 z0] + " " + edit-vec [x1 y1 z1] + ")")
         _ (edit-put ed (snip t 0 at + "\n" + foldl (\ a _ (a + " ")) "" ^ind + fm + snip t at #t) "")
         _ (pin ed 'sel [(j + 1)])
         ((ed 'vi) 'vmsg (ed 'vs) ("a room, line " + show (edit-at ed (at + 1 + ind) + 1)), ed))))
 ; ..an edge let go: the number its corner says it in rewritten, the room kept a half metre
 (plan-resize ed g) (: pb (g 'pb) k (g 'ax) j (k @ 0 0 1) v (g (g 'hi ? 'b 'a) j) _ (pin ed 'drag ())
   sp (? (g 'hi) (pb 'a k > pb 'b k ? 'sa 'sb) (pb 'a k <= pb 'b k ? 'sa 'sb)) q (pb sp k) t (ed 'text)
   (? (g 'b j - g 'a j < 0.5) ((ed 'vi) 'vmsg (ed 'vs) "too small", ed)
      (mag (v - (g 'hi ? (pb 'hi k) (pb 'lo k))) < 1e-6) ed
      (edit-put ed (snip t 0 (q 0) + edit-num (v - pb 'd k) + snip t (q 1) #t) ("the wall to " + edit-num v))))
 ; ..the plan shown, about the player over the floor they are on, or put away
 (edit-plan ed) (: st (ed 'st) fs (plan-floors st) y (st 'py - eye-h) lo (filter (f \ f <= y + 0.05) fs)
   (? (tablet? (ed 'plan)) (pins ed 'plan () 'drag () 'pan () 'dirty 1)
      (pins ed 'plan {'c [(st 'px) (st 'pz)] 'k 16.0 'fl (two? lo ? <(rev lo) (two? fs ? <fs y))} 'drag () 'dirty 1)))
 ; ..and cut over the next floor up, s 1, or down, s -1
 (plan-step ed s) (: p (ed 'plan) fs (filter (f \ s > 0 ? (f > p 'fl + 0.05) (f < p 'fl - 0.05)) (plan-floors (ed 'st)))
   (? (atom? fs) ed (: f (s > 0 ? <fs <(rev fs)) _ (pin p 'fl f) ((ed 'vi) 'vmsg (ed 'vs) ("the floor at " + edit-num f), ed))))
 ; ..the keys vi wants that the world's own keys leave out: backspace, tab, delete, home, end
 edit-set1 {14 8 15 9 339 -4 327 -5 335 -6}
 ; ..a key for vi: what it typed, else the arrows as a terminal sends them
 (edit-bytes t k) (? (0 < #t) t (k @ -1 "\e[D" -2 "\e[C" -8 "\e[A" -9 "\e[B" -4 "\e[3~" -5 "\e[H" -6 "\e[F" 27 "\e" 13 "\r" 8 "\x7f" (charm? k && 0 < k ? (string k) "")))
 (edit-feed ed s) (: key ((ed 'fc) 1) (each ^#s (key * s)), pins ed 'dirty 1 'typed 1)
 ; ..vi's undo or redo f done from the scene, and the scene read again; nothing kept chosen
 (edit-undo ed f) (: _ (f (ed 'vs)) _ (pins ed 'sel () 'drag () 'dirty 1) (edit-sync ed))
 (edit-focus ed f) (: _ (pin (ed 'lay 'ps) 'focus f) _ (pins ed 'dirty 1) (f @ 'scene (edit-sync ed) ed))
 (edit-has ed) (ed 'lay 'ps 'focus)
 ; ..a ctrl-w's next key, the panes'; laid again where it moved them
 (edit-cw ed k) (: ly (ed 'lay) ps (ly 'ps) p (ps 'plan) _ (pin ed 'cw 0) _ (slip-key ps k)
   _ (p = ps 'plan ? 0 (edit-relay ed (edit-lay ps (ly 'W) (ly 'H) (ly 'es)))) (edit-focus ed (ps 'focus)))
 (edit-events ed l) (: st (ed 'st) ly (ed 'lay) ps (ly 'ps) (px x) ((x - ly 'sx) // ly 'es) (py y) ((y - ly 'sy) // ly 'es)
   (? (atom? l) ed
      (: e <l nx (two? >l ? <>l ()) t0 (two? nx && <nx = 'text ? (nx 1) "")
         k0 (? (0 < #t0) (t0 0) (e 1 @ c (charm? c ? (peep view-set1 c (edit-set1 c)) ())))
         ; ..a letter under a held ctrl is its control character
         cl (ed 'ctrl && charm? k0 && 97 <= k0 && k0 <= 122) k (cl ? (k0 - 96) k0) t (cl ? (string k) t0)
         md (e @- () ['down c] (elem c [29 285] ? 1 ()) ['up c] (elem c [29 285] ? 0 ()))
         sh (e @- () ['down c] (elem c [42 54] ? 1 ()) ['up c] (elem c [42 54] ? 0 ()))
         _ (sh != () ? (pin ed 'shift sh))
         _ (<e = 'down && charm? k && k != 113 ? (pin ed 'qq 0))
         _ (md != () ? (pin ed 'ctrl md) (e @- ()
            ['close] (pin ed 'quit 1)
            ['size w h] (edit-relay ed (edit-lay ps w h (ly 'es)))
            ['press b x y] (? (slip-over ps x y = ()) (b = 1 ? (slip-press ps x y))
                              (slip-over ps x y = 'vi) (edit-focus ed 'vi)
                              (b = 1 && tablet? (ed 'drag) && ed 'drag 'kind = 'turn) (edit-spin ed (ed 'drag 'dl) (ed 'drag 'cl))
                              (tablet? (ed 'plan)) (edit-focus ed 'scene, plan-press ed b (px x) (py y))
                              (b = 3) (pins ed 'look 1 'lx x 'ly y)
                              (b = 1) (edit-focus ed 'scene, edit-pick ed (px x) (py y)))
            ['release b x y] (? (slip-drop ps) ed
                                (b = 3) (pins ed 'look 0 'pan ())
                                (b != 1 || !(tablet? (ed 'drag))) ed
                                (ed 'drag 'kind @ 'rect (plan-room ed (ed 'drag)) 'edge (plan-resize ed (ed 'drag)) _ (edit-drop ed)))
            ['move x y] (? (two? (ps 'held)) (: p (ps 'plan) _ (slip-drag ps x y) (p = ps 'plan ? ed (edit-relay ed (edit-lay ps (ly 'W) (ly 'H) (ly 'es)))))
                           (tablet? (ed 'plan)) (plan-move ed (px x) (py y))
                           (ed 'look) (world-look st (x - ed 'lx) (y - ed 'ly), pins ed 'lx x 'ly y)
                           (tablet? (ed 'drag) && slip-over ps x y = 'scene) (ed 'drag 'kind @ 'turn (edit-spin-to ed (px x) (py y)) (edit-drag ed (px x) (py y))))
            ['up c] (pin (ed 'held) c ())
            ['down c] (? (ed 'cw) (edit-cw ed k)
                         (k = 23 && (edit-has ed = 'scene || (ed 'vs 'mode) = 'n)) (pin ed 'cw 1)
                         (edit-has ed = 'vi) (edit-feed ed (edit-bytes t k))
                         (k = 27) (tablet? (ed 'drag) && ed 'drag 'kind = 'turn ? (pin ed 'drag ()) (pins ed 'sel () 'drag ()))
                         (k = 114 && !(tablet? (ed 'plan)) && two? (ed 'sel)) (edit-spin-new ed @ g (tablet? g ? (pin ed 'drag g) ed))
                         (two? (ed 'sel) && elem k [44 46 60 62]) (edit-step ed (k @ 44 -15.0 46 15.0 60 -90.0 62 90.0))
                         (k = 9) (edit-plan ed)
                         (k = 26) (edit-undo ed (ed 'vi 'vundo))
                         (k = 18) (edit-undo ed (ed 'vi 'vredo))
                         (k = 113) (? (ed 'qq > 0 && clock 0 - ed 'qq <= 1000) (pin ed 'quit 1)
                                      (pin ed 'qq (clock 0), (ed 'vi) 'vmsg (ed 'vs) (ed 'vs 'dirty ? "the text is not written: q again within a second leaves without it, :w in vi writes it"
                                                                                                        "q again within a second leaves")))
                         (tablet? (ed 'plan) && elem k [91 93]) (plan-step ed (k @ 93 1 -1))
                         (charm? k) (: a ((ed 'binds) k) (? (a = 'fly) (edit-fly ed) (elem a ['finer 'coarser]) (edit-rescale ed a) (pin (ed 'held) c a, nom? a && !(elem a ['quit 'help]) ? (world-step st a)))))))
         (edit-events ed >l))))
 ; ..the scene painted in its pane, vi's frame scribed and laid in its own
 (edit-paint ed) (: ly (ed 'lay) ps (ly 'ps) W (ly 'W) P (window-paper (ed 'win)) st (ed 'st) at [(ly 'sx) (ly 'sy) (ly 'es * ly 'pw) (ly 'es * ly 'ph)]
   vb (slip-cells ps 'vi)
   ; ..none on a frame vi was typed to, so its keys show at once
   _ (? (ed 'typed) (pin ed 'typed 0)
        (slip-pic (tablet? (ed 'plan) ? (plan-pens ed) (edit-outline ed (world-pens st))) (ly 'pw) (ly 'ph) (ly 'es) P W (slip-box ps 'scene)))
   _ (slip-face ps 'vi (ed 'scr) ((ed 'fc) 0 (vb 2) (vb 3)) (ed 'dirty) P W ? (pin ed 'dirty 0))
   _ (edit-has ed @ 'vi (slip-rim P W (slip-box ps 'vi) edit-ink) (slip-rim P W at edit-ink))
   (window-show (ed 'win) 0 (ly 'H)))
 (edit-loop ed) (: t0 (clock 0) st (ed 'st)
   _ (edit-events ed (window-events (ed 'win)))
   _ (each (keys (ed 'held)) (c \ (ed 'held) c @ a (elem a (view-walking + ['strafe-left 'strafe-right] + (flying? st ? ['jump 'sink] ())) ? (world-step st a))))
   _ (walk-dt st) _ (world-move st) _ (pin st 't (st 't + 1))
   _ (edit-paint ed)
   (ed 'quit || (ed 'fc) 2 () ? ()
      (clock 0 - t0 @ spent (spent < 1000 // fps ? (rest (1000 // fps - spent)), edit-loop ed))))
 edit-blank "(level \"nothing yet\" (room [0 0 0] [4 3 4]) (start [2 0 2] 0 0))"
 ; ..the scene's own keys: f flies through walls or walks again, c sinks while flying, space rises
 edit-binds {102 'fly 99 'sink}
 (edit-fly ed) (: st (ed 'st) f (1 - peep st 'fly 0)
   (pins st 'fly f 'mu 0 'fv 0.0 'gv 0.0 'hoist (),
    (ed 'vi) 'vmsg (ed 'vs) (f @ 1 "flying: through walls, space up, c down, f to walk" "walking"), ed))
 ; ..the editor on a window, over vi's state vs; its scene's pictures from dir
 (edit-new win vs dir) (: vi (cite 'vi) fc (vi 'vi-face vs {}) wh (window-size win)
   t (edit-text (vs 'lines)) lv0 (world-read t) lv (string? lv0 ? (world-read edit-blank) lv0)
   ly (edit-lay (slip-new ['beside 50 'scene 'vi] 'vi) (wh 0) (wh 1) (edit-scale (wh 0))) st (state-new (ly 'pw) (ly 'ph) lv dir (edit-load win ly))
   _ (string? lv0 ? (vi 'vmsg vs ("scene: " + lv0)))
   {'vi vi 'vs vs 'fc fc 'st st 'win win 'lay ly 'scr (slip-screen (ly 'ps) 'vi) 'text t 'cw 0 'held {}
    'binds (view-bind (view-bind view-binds world-binds) edit-binds) 'look 0 'quit 0 'dirty 1 'typed 0 'ctrl 0 'shift 0 'sel () 'sb () 'drag () 'plan () 'pan () 'pc () 'ppk () 'qq 0})
 (edit-run p) (window-open 1280 720 "lore edit" @ win
   (? !(tablet? win) (say err ("lore edit: no window (" + show win + ")\n"), flush err, 1)
      (: ed (edit-new win ((cite 'vi) 'vi-open p) (dir-of p))
         (mind (_ \ edit-loop ed) () (_ \ window-close win), 0))))
 edit-usage "usage: love play edit LEVEL.l   (the level's text in vi beside its scene: ctrl-w w or h j k l goes between them, ctrl-w m puts them one over the other or side by side, x trades them, + - and = size them, as a drag of the bar between does; on the scene a click puts vi on what made it and outlines it, a drag moves it across the floor or with shift across the face it was taken by, esc lets it go, r swings it round the upright through its middle after the pointer, 15 degrees at a time or with ctrl 1, a click keeping it and esc letting it go, . and , turn it 15 degrees either way and > and < 90, ctrl-z undoes and ctrl-r does again, the right button held looks, the world's keys walk, f flies through walls (space up, c down) and f again walks, + and - make the scene's pixels finer or coarser; tab shows the plan from above, [ and ] a floor down or up, the wheel zooms, the right button pans, a click takes what is there and a drag moves it, a drag on its box's edge moves that wall, shift and a drag draws a room; q twice within a second on the scene or :q leaves, :w writes)"
 (edit-main as) (#as @ 1 (edit-run <as) (say err (edit-usage + "\n"), flush err, 2))
 _ (cite 'lore 'lore-shelve 'world (udoor 'world world-main world-usage 1 1))
 _ (cite 'lore 'lore-shelve 'world-edit (udoor 'world-edit edit-main edit-usage 1 1))
 _ (cite 'lore 'lore-alias 'corridor 'world)
 _ (cite 'lore 'lore-enlist 'dream (udoor 'dream dream-main dream-usage 1 1)))
) ; module world
