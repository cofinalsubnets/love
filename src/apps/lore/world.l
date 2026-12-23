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
         world-move near-bs column-at world-mouse world-winds? world-walks? world-hop world-poised world-frame world-whole? world-pens world-opts world-read world-reading world-load
         world-watch world-free? world-ks world-loop sig? sig-rose raise! world-console world-sound hum-bus deep-hid? cells-seen fps eye-h body-r
         eye-at go! cry seam placed feat-tex feat-pic mine in-plan player-of land-under near-to wrapped cloud-through
         frame-at note-hz struck open-at glassed)
(borrow rove quay cli)
(borrow spans)                         ; the level's text read with where each form sits
(borrow horn)                          ; pad, for the bottom row
(borrow posix)                         ; open, close and stat, for the level and its pictures
(borrow view)                          ; the screen, the pens, the hash, the loop
(borrow window)                        ; the editor's own window
(borrow slip console)                ; and its panes
(borrow vec)                           ; triples
(borrow mesh)                          ; the triangles, the lamps, the frame
(borrow gpu)                           ; the frame on the system's gpu, with LORE_GPU=1
(borrow lore)                          ; lamp-open and its kin, lace and frame-paint, in C
(borrow neon)                          ; the signs, and the poster's letters
(borrow stow)                          ; a scene to bytes and back, for the scenes kept
(borrow zstd)                          ; and those bytes packed, a tenth the size
(borrow hashes path)                 ; sha256 for their keys, cachedir for their place
(borrow brush)                         ; the world, carved and filled
(borrow swatch)                        ; the textures, from their recipes
(borrow flicker)                       ; how the lights stammer, buzz and breathe
(borrow walk)                          ; the keys, and a step slid along a wall
(borrow mixer)                         ; the sounds, mixed into the horn
(borrow sky)                           ; the sun, its light, the sky's colour
(borrow bough)                         ; a tree grown, its wood and leaves drawn
(borrow toys)                          ; the plushes, made
(borrow decay)                         ; the loop a deck plays
(borrow gesture)                       ; the eye kneeling at a grave, weeping, rising
(borrow tumble)                        ; a ball's fall, bounce and roll
(:
 fps 30 fov 1.5
 eye-h 1.6 body-r 0.25
 mattress-w 0.99 mattress-l 1.905 mattress-h 0.25    ; scenery's
 walk-v 3.4 turn-v 2.0 tilt-v 1.2         ; metres, and radians, a second
 run-k 1.65                               ; how much faster a sprint
 ball-r 0.12 ball-e 0.72 ball-kick 2.6    ; a ball: its radius, its bounce, the least kick
 wisp-r 0.13                              ; a wisp's radius
 plush-e 0.2                                         ; a plush's bounce
 door-v 1.4 door-near 2.4 door-t 0.03 swing-wide 1.75  ; the doors: their pace, how near opens one, half their thickness, how wide one by hand swings
 swing-v 0.6                              ; an iron gate's pace, the way open a second
 kneel-h 1.12 kneel-gap 0.85 dlg-pause 1.0  ; the eye kneeling at a grave, how far before it, the pause before its choices come back
 car-t 0.08 car-wait 0.6 car-hold 1.5 car-acc 1.2  ; a car: its walls' thickness, the seconds before its door
                                                  ; opens and after it shuts, how fast it gathers speed
 chunk-m 8.0 cell 0.25 cell-top 2.0                   ; how fine the surfaces are cut near a lamp, for the
                                          ; light, and how coarse far from every one
 lamp-cell 0.125 lamp-bow 0.03           ; ..and finer still where a lamp's light across a cell
                                          ; bows from straight by more than lamp-bow of itself
 bend-top 1.0                             ; ..and no coarser on a surface where a texture draws lines:
                                          ; a wider piece fanned round corners on its edges bends by its
                                          ; chords, and the lines jog where they cross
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
   (? (tablet? r) (r 'kind @ 'level (check (pin r 'text s)) "the file's last form should be (level NAME PART ..)")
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
      (: vs (voiced lv) (filter (h \ !(elem (h 'sound) vs)) (lv 'hums) @ (h . _) "(hum SOUND [x y z] [x y z]) -- no sound \(show (h 'sound))"
                                     _ (? (atom? (lv 'rooms)) "a level needs a room"
                                          (doors-of lv @ ds (string? ds ? ds (cars-of (pin lv 'doors ds)))))))))
 ; ..a door's place among the rooms: the two walls it passes, on axis ax -- 'z when it
 ; spans x in a wall across z -- its middle c along them, a and b the walls' places
 (hits r x z) [(? (r 0 <= x <= r 2) (filter (w \ mag (w - z) < 0.5) [(r 1) (r 3)]) ())
               (? (r 1 <= z <= r 3) (filter (w \ mag (w - x) < 0.5) [(r 0) (r 2)]) ())]
 (doors-of lv) (: (place d) (: x (d 0) z (d 1) hs (map (r \ hits r x z) (lv 'rooms))
                                 zs (catmap cap hs) xs (catmap caup hs)
                                 hd (#d > 5 ? (d 5) 0) gl (#d > 6 ? (d 6) ()) ln (#d > 7 ? (d 7) ()) rg (#d > 8 ? (d 8) ())
                                 (o k) (#d > k ? (d k) ()) fit (\ q (pins q 'clad (o 9) 'port (o 10) 'kick (o 11) 'self (o 12 @ () 0 v v)))
                                 (? (#zs = 2) (fit {'ax 'z 'c x 'a (min (zs 0) (zs 1)) 'b (max (zs 0) (zs 1)) 'w (d 2) 'h (d 3) 'y (d 4) 'hand hd 'glass gl 'lens ln 'range rg})
                                    (#xs = 2) (fit {'ax 'x 'c z 'a (min (xs 0) (xs 1)) 'b (max (xs 0) (xs 1)) 'w (d 2) 'h (d 3) 'y (d 4) 'hand hd 'glass gl 'lens ln 'range rg})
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
 (kept lv p) (inside (room-at lv (p 0) (p 2)))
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
 ; ..whether a texture's layers draw straight lines across it
 (lined? t) (any (l \ two? l && elem <l ['rows 'cols 'grid 'checker]) (peep t 'layers ()) ? 1 0)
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
 ; ..x z turned an clockwise from above about the upright
 (turn an x z) (: ca (cos an) sa (sin an) [(ca * x + sa * z) (ca * z - sa * x)])
 ; ..a packed mesh turned an about the upright through x z, and moved o: its facings with it
 (turned-pk pk x z an o) (: c (pk 'cols) t (turn an (c 0 - x) (c 2 - z)) n (turn an (c 5) (c 7))
   {'n (pk 'n) 'tris (pk 'tris) 'cols (map (k \ k @ 0 (x + o 0 + t 0) 1 (c 1 + o 1) 2 (z + o 2 + t 1) 5 (n 0) 7 (n 1) _ (c k)) ^#c)})
 ; ..one opened by hand a plain leaf, a knob either side of it away from its hinge, but one that
 ; opens by itself; a glazed one a pane in a frame, a porthole's a leaf round its window; a kick
 ; plate across the foot of any leaf. its faces in its own texture, or the level's door's
 (door-mesh d tt) (: ax (d 'ax) m (0.5 * (d 'a + d 'b)) l0 (d 'c - 0.5 * d 'w) w (d 'w) h (d 'h)
   y0 (d 'y) p (P ax l0 y0 (m - door-t)) q (P ax (l0 + w) (y0 + h) (m + door-t)) i (tix tt (peep d 'clad () @ () 'door c c)) t (tt i)
   (uv s) [(t 1 / w * ((s $ ax @ 'z 0 2) - l0)) (t 2 / h * (y0 + h - s 1))]
   (knob s) (nub (P ax (l0 + w - 0.07) (y0 + 0.95) (m + s * (door-t + 0.03))) 0.025 [0.78 0.62 0.3])
   k (peep d 'kick ()) kp (P ax (l0 + 0.01) y0 (m - door-t - 0.002)) kq (P ax (l0 + w - 0.01) (y0 + (k @ () 0.0 v v)) (m + door-t + 0.002))
   body (? (peep d 'port () != ()) (port-mesh d tt i uv) (d 'glass != ()) (glazed-mesh d tt) (slab p q uv i white))
   (mesh-join ([body] + (k = () ? () [(slab (map (j \ min (kp j) (kq j)) ^3) (map (j \ max (kp j) (kq j)) ^3) (_ \ [0.0 0.0]) -1 [0.025 0.025 0.027])])
               + (d 'hand = 1 && peep d 'self 0 = 0 && d 'glass = () ? [(knob 1.0) (knob -1.0)] ()))))
 ; ..a leaf round a porthole: each face a ring of quads from the window's rim out to the leaf's
 ; edge along rays through its corners, the edges bars, the hole lined and ringed in steel and
 ; the glass across its middle as a glazed door's is
 (port-mesh d tt i uv) (: ax (d 'ax) m (0.5 * (d 'a + d 'b)) l0 (d 'c - 0.5 * d 'w) w (d 'w) h (d 'h) y0 (d 'y) r (d 'port)
   ac (l0 + 0.5 * w) yc (min (y0 + 1.55) (y0 + h - r - 0.12)) n 32 steel [0.62 0.63 0.65]
   cs (map (q \ atan2 (q 1 - yc) (q 0 - ac)) [[(l0 + w) (y0 + h)] [l0 (y0 + h)] [l0 y0] [(l0 + w) y0]])
   ans (sort (map (j \ tau * j / n - pi) ^n + cs) @ l (l + [(<l + tau)]))
   (rim an) (: dx (cos an) dy (sin an) tx (? (dx > 1e-9) ((l0 + w - ac) / dx) (dx < -1e-9) ((l0 - ac) / dx) 1e9)
              ty (? (dy > 1e-9) ((y0 + h - yc) / dy) (dy < -1e-9) ((y0 - yc) / dy) 1e9) u (min tx ty) [(ac + u * dx) (yc + u * dy)])
   (circ an rr) [(ac + rr * cos an) (yc + rr * sin an)]
   ; ..a ring of quads between f0 and f1 of each angle, (f an) its corner there; its front toward
   ; the face s, the angles taken the other way round where the first way faces back
   (fronted s f) (: g (f ans) N (P ax 0.0 0.0 s) v (g 0 0) (v 5 * N 0 + v 6 * N 1 + v 7 * N 2 < 0.0 ? (f (rev ans)) g))
   (band s f0 f1 z tex col) (fronted s (as \ mesh-grid (#as - 1) 1 (\ a j (: q ((j = 0 ? f0 f1) (as a)) v (P ax (q 0) (q 1) z) (v + (tex < 0 ? [0.0 0.0] (uv v))))) tex col))
   (face s) (band s (an \ circ an r) rim (m + s * door-t) i white)
   (ring s) (band s (an \ circ an r) (an \ circ an (r + 0.025)) (m + s * (door-t + 0.003)) -1 steel)
   (bar a0 a1 b0 b1) (: p (P ax a0 b0 (m - door-t)) q (P ax a1 b1 (m + door-t)) (slab (map (k \ min (p k) (q k)) ^3) (map (k \ max (p k) (q k)) ^3) uv i white))
   ; ..the hole's own wall, facing in toward its middle
   (tube as) (mesh-grid (#as - 1) 1 (\ a j (: an (as a) (P ax (ac + r * cos an) (yc + r * sin an) (m + (2 * j - 1) * door-t)) + [0.0 0.0])) -1 steel)
   lining (: g (tube ans) v (g 0 0) N (P ax (0.0 - cos (ans 0)) (0.0 - sin (ans 0)) 0.0) (v 5 * N 0 + v 6 * N 1 + v 7 * N 2 < 0.0 ? (tube (rev ans)) g))
   e 0.002 gi (tix tt (d 'glass)) g0 (-3 - gi) gt (tt gi) G (#ans - 1)
   (disc s) (fronted s (as \ mesh-grid G 1 (\ a j (: an (as a) v (P ax (ac + j * r * cos an) (yc + j * r * sin an) m)
                                                    (v + [(gt 1 / (2.0 * r) * ((v $ ax @ 'z 0 2) - ac + r)) (gt 2 / (2.0 * r) * (yc + r - v 1))])))
                                  g0 [0.14 0.15 0.15]))
   (mesh-join [(face 1.0) (face -1.0) (ring 1.0) (ring -1.0)
               (bar l0 (l0 + e) y0 (y0 + h)) (bar (l0 + w - e) (l0 + w) y0 (y0 + h)) (bar l0 (l0 + w) y0 (y0 + e)) (bar l0 (l0 + w) (y0 + h - e) (y0 + h))
               lining
               (disc 1.0) (disc -1.0)]))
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
 ; its sides toward z, and up its middle the post the tether runs through
 lift-h 1.05 lift-r 0.025 pole-h 1.1
 (lift-bar c tt col m e) (: i (tix tt (c 'tex)) (mesh-box m e 0.0 i col (tt i 1 / tt i 3)))
 (lift-mesh c tt) (: p (c 'at) x (p 0) y (p 1) z (p 2) h (0.5 * c 'w) r lift-r H lift-h w [1.0 1.0 1.0] (bar m e) (lift-bar c tt w m e)
   posts (map (q \ bar [(x + q 0 * (h - r)) (y + 0.5 * H) (z + q 1 * (h - r))] [r (0.5 * H) r]) [[-1 -1] [1 -1] [1 1] [-1 1]])
   rails (catmap (u \ [(bar [x (y + u) (z - h + r)] [h r r]) (bar [x (y + u) (z + h - r)] [h r r])]) [0.55 (H - r)])
   pole [(lift-bar c tt [0.4 0.4 0.42] [x (y + 0.5 * pole-h) z] [0.09 (0.5 * pole-h) 0.09])]
   (mesh-join ([(bar [x (y - 0.04) z] [h 0.04 h])] + posts + rails + pole)))
 ; ..its gates across the sides toward x and away, each two leaves hung from the corner posts
 ; and meeting in the middle, shut; each [sx sz] its side and its post's, and where it hangs
 lift-leaves [[1 -1] [1 1] [-1 -1] [-1 1]]
 (leaf-hinge c q) (: p (c 'at) h (0.5 * c 'w) [(p 0 + q 0 * (h - lift-r)) (p 2 + q 1 * (h - 3.0 * lift-r))])
 (lift-leaf c tt q) (: p (c 'at) y (p 1) z (p 2) r lift-r H lift-h g (leaf-hinge c q) x (g 0) a (g 1) b (z + q 1 * 0.015)
   m (0.5 * (a + b)) l (0.5 * mag (a - b)) (bar m e) (lift-bar c tt [1.0 0.78 0.2] m e)
   (mesh-join (map (u \ bar [x (y + u) m] [r r l]) [0.3 0.55 (H - r)] + map (v \ bar [x (y + 0.5 * H) v] [r (0.5 * H) r]) [a b])))
 ; ..a lit mesh b swung an clockwise from above about a hinge at x z, and raised o unless ()
 (swing-about b pk x z an o) (: cl (pk 'cols) t (turn an (cl 0 - x) (cl 2 - z)) I (iota (pk 'n) * 8)
   v (pin (pin (mesh-copy (b 0)) I (x + t 0)) (I + 2) (z + t 1))
   [(o @ () v _ (pin v (I + 1) (cl 1 + o))) (b 1)])
 ; ..a leaf's lit mesh b swung out about its hinge, w of the way open, and raised o
 (leaf-swung b pk c q w o) (: g (leaf-hinge c q) (swing-about b pk (g 0) (g 1) (-0.5 * pi * q 0 * q 1 * w) o))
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
 ; opening after, each grown; [mesh grows end]: grows 12 numbers a vertex as gpu-grow takes
 ; them, its bud and when it begins, the bud's tint and how long it grows, its root and the
 ; share of that spent coming up to the bud; end the secs till all have grown
 vine-n 5 vine-v 0.7 vine-r 0.028 vine-out 0.7 vine-st 0.06
 ; ..a leaf's bud and grown, its length and its width of the grown one's, a curled shoot
 ; paler and folded up, unfurling, the secs it takes and the share of them it comes up to the
 ; shoot in; a flower's, its size, how cupped and how green: a bud, then open
 vine-leaf-st [[0.3 0.25] [1.0 1.0]] vine-leaf-dt 1.2 vine-leaf-up 0.25 vine-shoot [0.5 0.66 0.22]
 vine-flower-st [[0.35 0.9 0.75] [1.0 0.0 0.0]] vine-flower-dt 1.5 vine-flower-up 0.35
 vine-stem [0.24 0.3 0.12] vine-leaf [0.2 0.45 0.13] vine-eye [1.0 0.82 0.3]
 vine-petals [[0.95 0.93 0.88] [0.95 0.58 0.72] [0.68 0.5 0.9] [1.0 0.86 0.42]]
 (vine-mesh t) (: tk (t 'trunk) f (t 'at) top (foldl (\ a s (max a (s 1 1))) 0.0 tk) y0 (f 1 + 1.0) sd (t 'seed)
   (h01 k) (hash3 k sd 0.7)
   (cen y) (filter (s \ s 0 1 <= y && y <= s 1 1) tk @ () () (q . _)
     (: a (q 0) b (q 1) k ((y - a 1) / max 1e-9 (b 1 - a 1)) [(a 0 + k * (b 0 - a 0)) (a 2 + k * (b 2 - a 2)) (q 2)]))
   (level v) (: n (max 1e-9 (sqrt (2 (v 0) + 2 (v 2)))) [(v 0 / n) 0.0 (v 2 / n)])
   (out p) (cen (p 1) @ () (level (c- p f)) c (level [(p 0 - c 0) 0.0 (p 2 - c 1)]))
   ; ..a fan about its first point ps 0, each point its colour, both sides, each side lit by its
   ; own facing
   (fan ps cs) (: n (unit (cross (c- (ps 2) (ps 0)) (c- (ps 1) (ps 0)))) m (c* -1.0 n) k #ps
     (mesh (map (i \ ps i + [0.0 0.0] + m + cs i) ^k + map (i \ ps i + [0.0 0.0] + n + cs i) ^k)
           (catmap (i \ [[0 (i + 1) (i + 2) -1] [k (k + i + 2) (k + i + 1) -1]]) ^(k - 2))))
   ; ..a leaf out from p along o at stage g: rounded, widest a third along, lifted as it goes,
   ; darker at its stalk and lighter at its tip
   (leaf p o k g) (: a (k % 2 @ 0 0.6 -0.6) sg (vine-leaf-st g) L (sg 0 * (0.13 + 0.06 * h01 (k + 300))) fw (sg 1) cu (1.0 - fw)
     u [(o 0 * cos a + o 2 * sin a) 0.0 (o 2 * cos a - o 0 * sin a)]
     w [(u 2) 0.0 -(u 0)] b (c+ p (c* vine-r u)) c (cmix (c* (0.8 + 0.4 * h01 (k + 500)) vine-leaf) vine-shoot (0.7 * cu))
     (at t s) (c+ b (c+ (c* (t * L) u) (c+ [0.0 (L * (t - 0.8 * t * t + cu * t)) 0.0] (c* (fw * s * L) w))))
     (fan [b (at 0.3 0.32) (at 0.65 0.26) (at 1.0 0.0) (at 0.65 -0.26) (at 0.3 -0.32)] [(c* 0.75 c) c c (c* 1.15 c) c c]))
   ; ..a flower facing out from p along o at stage g: five rounded petals round a yellow eye, a
   ; little proud, each darker toward the eye; a bud's petals closed out along o round none
   (flower p o k g) (: w [(o 2) 0.0 -(o 0)] up [0.0 1.0 0.0] sg (vine-flower-st g) R (sg 0 * (0.07 + 0.03 * h01 (k + 700))) cu (sg 1)
     m (c+ p (c* (vine-r + 0.012) o)) pc (cmix (vine-petals (int (4.0 * h01 (k + 900)) % 4)) vine-leaf (sg 2)) pb (c* 0.72 pc)
     (at a r) (: f (r / max 1e-9 R) (c+ (c+ m (c* (cu * 1.2 * f * R) o)) (c+ (c* ((1.0 - 0.6 * cu) * r * cos a) w) (c* ((1.0 - 0.6 * cu) * r * sin a) up))))
     a0 (tau * h01 (k + 800)) e (cu < 0.5 ? (0.012 + 0.2 * R) 1e-4)
     (mesh-join (map (j \ (: a (a0 + tau * j / 5.0) (fan [m (at (a - 0.5) (0.5 * R)) (at (a - 0.24) (0.95 * R)) (at (a + 0.24) (0.95 * R)) (at (a + 0.5) (0.5 * R))] [pb pc pc pc pc]))) ^5
                 + [(fan (map (j \ c+ (c* 0.006 o) (at (a0 + tau * j / 6.0) e)) ^6) (map (_ \ vine-eye) ^6))])))
   ; ..a piece grown from t over dt, its bud b coming up from its root r over the share u:
   ;   [end mesh grows], each vertex's bud tinted by its colour over the grown one's
   (grown t dt m b r u) (: g (m 0) d (b 0)
     [(t + dt) m (catmap (i \ (: v (g i) q (d i) (c k) (q (8 + k) / max 1e-6 (v (8 + k))) x (r v)
                               [(q 0) (q 1) (q 2) t (c 0) (c 1) (c 2) dt (x 0) (x 1) (x 2) u])) ^#g)])
   ; ..a piece whose vertices all come up from one root
   (rooted p) (v \ p)
   (staged t dt u f p) (grown t dt (f 1) (f 0) (rooted p) u)
   (strand j) (: th0 (tau * (j + 0.4 * h01 j) / vine-n) tn (1.0 + 0.6 * h01 (j + 10)) dl (1.2 * h01 (j + 20))
     up (filter two? (map (i \ (: y (y0 + i * vine-st) (cen y @ () () c (: th (th0 + tau * tn * (y - y0) / (top - y0) + 0.3 * sin (2.7 * y + j)) r (c 2 + vine-r)
                                                                         [(c 0 + r * sin th) y (c 1 + r * cos th)]))))
                          ^(int ((top - 0.05 - y0) / vine-st) + 1)))
     p0 [(f 0 + vine-out * sin th0) (f 1) (f 2 + vine-out * cos th0)] p1 (up @ () p0 (q . _) q)
     m (max 1 (int (sqrt (dot (c- p1 p0) (c- p1 p0)) / vine-st))) ps (map (i \ c+ p0 (c* (i / (1.0 * m)) (c- p1 p0))) ^m + up)
     ss (rev (foldl (\ a i ((<a + sqrt (dot (c- (ps (i + 1)) (ps i)) (c- (ps (i + 1)) (ps i)))) . a)) [0.0] ^(#ps - 1)))
     (at i) (dl + ss i / vine-v)
     ; ..each piece of stem a radius longer each way, so none parts from the next at a bend,
     ;   drawn out from its start as the strand reaches its end
     (rod i) (: p (ps i) q (ps (i + 1)) u (c* vine-r (unit (c- q p))) a (c- p u) ax (c- (c+ q u) a) L2 (dot ax ax) m (mesh-rod a (c+ q u) vine-r vine-stem 6 -1 1.0)
               (base v) (: P [(v 0) (v 1) (v 2)] (c- P (c* (dot (c- P a) ax / L2) ax))) (grown (at i) (at (i + 1) - at i) m m base 1.0))
     (lf i) (: o (out (ps i)) k (j * 1000 + i) (staged (at i + 0.3) vine-leaf-dt vine-leaf-up (leaf (ps i) o k) (c+ (ps i) (c* vine-r o))))
     (fl i) (: o (out (ps i)) k (j * 1000 + i) (staged (at i + 1.5) vine-flower-dt vine-flower-up (flower (ps i) o k) (c+ (ps i) (c* (vine-r + 0.012) o))))
     (map rod ^(#ps - 1)
      + map lf (filter (i \ i % 2 = 1 && ps i 1 > f 1 + 0.65) ^#ps)
      + map fl (filter (i \ i % 5 = 2 && ps i 1 > f 1 + 0.9) ^#ps)))
   ps (catmap strand ^vine-n)
   [(mesh-join (map (q \ q 1) ps)) (catmap (q \ q 2) ps) (foldl (\ a q (max a (q 0))) 0.0 ps)])
 ; ..whether a tree may be climbed: a vined one once its vines have reached the fork
 (vine-up? st i) (: v (filter (q \ q 'tree = i) (st 'sc 'vines))
   (peep (st 'lvl 'trees i) 'vine 0 = 0 || two? v && st 'mt - vine-t st i >= <v 'end))
 ; ..when its vines began: the level's start, or the first rise of the signal it waits on
 (vine-t st i) (peep (st 'lvl 'trees i) 'when () @ () 0.0 s (sig-first st s 1e9))
 ; --- a leaf on a hinge: a door opened by hand or an iron gate, hung at 'a with its latch at
 ;     'b, from 'foot to 'top, swinging 'lo to 'hi radians clockwise from above at 'pace of
 ;     the way a second: a level's (swing LO HI ..), else a gate its degrees and a door 1.75
 ;     either way, or only toward the dark it opens on. tapped shut, it opens to the end away
 ;     from who tapped it, or its one end; it stops where it would meet the body ---
 (leaves lv) (: (range r e) (r @ () (e = 0.0 ? [(0.0 - swing-wide) swing-wide] [(min 0.0 e) (max 0.0 e)]) _ (map (x \ x * pi / 180.0) r))
   ; ..a door's hinge in from its jamb by half its thickness and a hair, so open it stands
   ; clear of the jamb's face rather than through it
   (door i) (: d (lv 'doors i) l (d 'c - 0.5 * d 'w + door-t + 0.005) m (0.5 * (d 'a + d 'b)) r (range (peep d 'range ()) ((d 'ax @ 'z -1.0 1.0) * d 'out * swing-wide))
              {'door i 'a (P (d 'ax) l (d 'y) m) 'b (P (d 'ax) (d 'c + 0.5 * d 'w) (d 'y) m) 'foot (d 'y) 'top (d 'y + d 'h) 'lo (r 0) 'hi (r 1) 'pace door-v})
   (gate i) (: g (lv 'gates i) a (g 'a) b (g 'b) r (range (peep g 'range ()) (g 'swing * pi / 180.0))
              {'gate i 'a a 'b b 'foot (min (a 1) (b 1)) 'top (max (a 1) (b 1) + g 'h) 'lo (r 0) 'hi (r 1) 'pace swing-v})
   (map door (filter (i \ lv 'doors i 'hand = 1) ^#(lv 'doors)) + map gate ^#(peep lv 'gates ())))
 (leaves-new lv) (map (_ \ {'want 0 'g 0.0 'end 0.0}) (leaves lv))
 ; ..how far one has swung, eased as it goes
 (leaf-an s) (: u (s 'g) (s 'end * u * u * (3.0 - 2.0 * u)))
 ; ..and in the plan where it hangs, swung an, [x0 z0 x1 z1 top foot]
 (leaf-seg L an) (: a (L 'a) b (L 'b) t (turn an (b 0 - a 0) (b 2 - a 2))
   [(a 0) (a 2) (a 0 + t 0) (a 2 + t 1) (L 'top) (L 'foot)])
 ; ..each where it has got to
 (leaf-segs st) (: ls (leaves (st 'lvl)) (map (j \ leaf-seg (ls j) (leaf-an (st 'leaves j))) ^#ls))
 ; ..each a moment on toward open or shut, held where it would come nearer the body than a
 ; hand; a door's leaf how open the door is
 (leaves-step! st dt) (: ls (leaves (st 'lvl)) f (st 'py - eye-h) q [(st 'px) (st 'pz)]
   (gap L s g) (: x (leaf-seg L (s 'end * g * g * (3.0 - 2.0 * g))) (x 5 < f + 1.7 && f < x 4 ? (seg-gap x q) 9.0))
   (each ^#ls (j \ (: L (ls j) s (st 'leaves j) g (s 'g) u (s 'want < g ? (max 0.0 (g - L 'pace * dt)) (min (1.0 * s 'want) (g + L 'pace * dt)))
                     n (gap L s u) (n < body-r + 0.13 && n < gap L s g ? st (pin s 'g u))))))
 ; ..the one hung by door i's state
 (door-leaf st i) (: ls (leaves (st 'lvl)) (filter (j \ ls j 'door = i) ^#ls @ () () l (st 'leaves <l)))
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
   (light (peep b 'unlit 0 ? () [{'at [p] 'c c 'r 6.0 'soft 0.35 'keep (inside-y r)}]) (b 'how)
          [[(mesh-pack (nub p 0.04 (cmix tint white 0.55))) 4.0]] [[(mesh-pack (mesh-halo [p] 0.35 tint)) 0.9]]))
 ; ..and a flashing one's glass dark, a hair inside the lit glass, so it is there between flashes
 (bulb-dark lv b) (: c (b 'c) top (max 0.01 (max (c 0) (max (c 1) (c 2))))
   (light () () [[(mesh-pack (nub (b 'at) 0.034 (c* 0.32 (cmix (c* (1.0 / top) c) white 0.9)))) 1.0]] ()))
 (flashing? b) (: h (b 'how) (two? h && elem <h ['blink 'beacon]))
 ; ..a spotlight: its lens white-hot and tinted, facing its aim, a glow round it, its light
 ; thrown that way as far again as its aim and half more, and where it aims down, onto nothing
 ; at its room's ceiling, so the ceiling it hangs from takes none; dark when out
 (spot-light lv q) (: p (q 'at) a (q 'aim) d (unit (c- a p)) L (mag3 (c- a p)) c (q 'c) r (room-in lv (p 0) (p 1) (p 2))
   top (max 0.01 (max (c 0) (max (c 1) (c 2)))) tint (c* (1.0 / top) c)
   k (inside-y r @ [x0 z0 x1 z1 y0 y1] [x0 z0 x1 z1 y0 (d 1 < -0.3 ? (y1 - 0.13) y1)] k k)
   (light [{'at [(c+ p (c* 0.05 d))] 'n d 'c (c* 7.0 c) 'r (1.5 * L) 'soft 0.5 'keep k}] (q 'how)
          [[(mesh-pack (mesh-rod p (c+ p (c* 0.01 d)) 0.055 (cmix tint white 0.6) 10 -1 1.0)) 4.0]]
          [[(mesh-pack (mesh-halo [(c+ p (c* 0.03 d))] 0.3 tint)) 0.6]]))
 ; ..a sconce: its face white-hot, standing out from the wall, its light thrown the way it looks
 (sconce-light lv q) (: a (q 'at) n (c+ (q 'np) (c* -1.0 a)) d (c+ (q 'up) (c* -1.0 a)) l (cross n d) L (q 'len) s 0.25
   (pt kn kd kl) (c+ a (c+ (c* kn n) (c+ (c* kd d) (c* kl l))))
   p0 (pt 0.02 0.0 (-0.5 * L + 0.04)) p1 (pt (s - 0.02) 0.012 (0.5 * L - 0.04)) m (pt (0.5 * s) 0.1 0.0)
   face (slab (map (i \ min (p0 i) (p1 i)) ^3) (map (i \ max (p0 i) (p1 i)) ^3) (_ \ [0.0 0.0]) -1 white)
   (light [{'at (map (j \ pt (0.5 * s) 0.06 ((j + 0.5) / 4.0 * L - 0.5 * L)) ^4) 'n d 'c [1.9 1.8 1.6] 'r 7.5 'soft 0.3
            'keep (kept lv m)}]
          (q 'how) [[(mesh-pack face) 3.0]] ()))
 ; ..candle flames, each a little upright tongue and a glow, one lamp among them all
 (flame-light lv q) (: ps (q 'pts) c (q 'c) k (kept lv (ps 0))
   (tip p) (c+ p [0.0 0.03 0.0])
   (tongue p) (mesh-join [(slab (c+ p [-0.009 0.0 -0.009]) (c+ p [0.009 0.04 0.009]) (_ \ [0.0 0.0]) -1 (cmix c white 0.5))
                          (slab (c+ p [-0.005 0.04 -0.005]) (c+ p [0.005 0.06 0.005]) (_ \ [0.0 0.0]) -1 c)])
   (light [{'at (map tip ps) 'c c 'r 3.5 'soft 0.2 'keep k}] (q 'how)
          [[(mesh-pack (mesh-join (map tongue ps))) 3.0]] [[(mesh-pack (mesh-halo (map tip ps) 0.12 c)) 0.7]]))
 ; ..the cuts' rims smouldering: a band of embers just in from each edge, glowing and breathing
 ember-c [1.0 0.36 0.08]
 (ember-light lv es) (: p (es 0 'qs 0 0) k (kept lv p)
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
   (side ac off) (: p (P ax at (d 'y + 1.5) (ac + off)) k (kept lv p)
     [(light [{'at [p] 'c [0.08 0.006 0.003] 'r 1.6 'soft 0.2 'keep k}] [['shut i]]
             [[(mesh-pack (nub p 0.035 [1.0 0.1 0.05])) 2.5]] ())
      (light [{'at [p] 'c [0.006 0.07 0.015] 'r 1.6 'soft 0.2 'keep k}] [['open i]]
             [[(mesh-pack (nub p 0.035 [0.1 1.0 0.25])) 2.5]] ())])
   (side (d 'a) -0.01 + side (d 'b) 0.01))
 (lights-of lv) (map (strip-light lv) (filter (s \ !(peep s 'unlit 0)) (lv 'strips)) + map (bulb-light lv) (lv 'bulbs)
                 + map (bulb-dark lv) (filter flashing? (lv 'bulbs)) + map (sconce-light lv) (lv 'sconces) + map (spot-light lv) (lv 'spots)
                 + map (sign-light lv) (lv 'signs) + map (flame-light lv) (lv 'flames)
                 + catmap (i \ door-lights lv i (lv 'doors i)) ^#(lv 'doors)
                 + map (bare-light lv) (peep lv 'lights-from ())
                + (atom? (lv 'embers) ? () [(ember-light lv (lv 'embers))]))
 ; ..a bare light, scenery's light-from, kept to the room it is in
 (bare-light lv q) (: p (q 'at) l {'at [p] 'c (q 'c) 'r (q 'r) 'soft (q 'soft) 'keep (kept lv p)}
   (light [(q 'n = () ? l (pin l 'n (q 'n)))] () () ()))
 ; ..how bright a light is at mt seconds, the doors open by ds: steady; a strip failing,
 ; mostly on and now and then stammering off; a tube's buzz; a bulb breathing; a beacon, every one in time; a door's
 ; lamp by its door; one given a signal, as it is while the signal sg keeps is up or else. sd
 ; keeps two failing lights out of step
 (bright how mt sd ds sg) ((two? how ? <how 'steady) @
  'stammer (flicker-stammer mt sd)
  'buzz (flicker-buzz mt)
  'breathe (flicker-pulse mt 0.7 0.3 1.7 sd)
  'blink (flicker-blink mt 1.5 0.5 0.06)
  'beacon (flicker-blink (mt - (#how > 3 ? (how 3) 0.0)) (how 1) (how 2) 0.06)
  'dim (how 1)
  'given (bright (how (up? sg (how 1) ? 2 3)) mt sd ds sg)
  (a . u) (peep ds <u 0.0 @ d (a @ 'shut (d < 0.02 ? 1.0 0.0) (d < 0.02 ? 0.0 1.0)))
  1.0)
 (world-ks sc mt ds sg) (map (i \ bright (sc 'lights i 'how) mt i ds sg) ^#(sc 'lights))
 amb [0.025 0.025 0.03]
 ; the sky's day, an equinox, and its latitude; asked every sky-k of kitty's pixels, and of
 ; a window's however few: every pixel asked costs more than the grid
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
 (coarse? lps tf tm db ln) (: all-pts (lamp-pts lps)
  ; ..asked of a face first, so its pieces weigh only the lamps that reach it, and the open
  ; on it once
  (\ f n b (: pts (map (all-pts 'at) (reach-ix all-pts f)) tx (map tf (tm (box-lo f) (box-hi f))) lined (ln @ () 0 g (g n b))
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
    (? (lined && c > bend-top) 1 (c > troffer-cut && any meets? tx) 1 (two? sk && c > cell && sky? ()) 1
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
 ; --- glowing pictures: each its own light, bright, and a lamp before it in the colour its
 ;     picture comes to on the whole; a spinner four of them round a square, turning ---
 (avg-col txs nm) (: t <(filter (t \ t 'name = nm) txs) f (swatch-texel (t 'w) (t 'h) (t 'layers))
   (c* (1.0 / 64.0) (foldl (\ a i (: c (f (t 'w * (i % 8) // 8) (t 'h * (i // 8) // 8)) (c @ () a (c+ a c)))) [0.0 0.0 0.0] ^64)))
 glow-shine 1.3
 ; ..a glowing decal's light, lit only while its signal is up, if it waits on one
 (glow-light lv txs tt d) (: a (d 'at) n (unit (c+ (d 'np) (c* -1.0 a))) p (c+ a (c* 0.8 n))
   (light [{'at [p] 'n n 'c (c* 2.2 (avg-col txs (d 'tex))) 'r (0.9 * max (d 'w) (d 'h) + 6.0) 'soft 1.5 'wrap 0.3
            'keep (kept lv p)}]
          (d 'when @ () () s ['given s () ['dim 0.0]]) [[(mesh-pack (decal-mesh d tt)) glow-shine]] ()))
 (screen-on? st q) (q 'when @ () 1 s (sig? st s))
 cam-dt 0.25                            ; seconds between a camera's shots
 ; ..a screen: a texture whose live layers are painted again each frame, bottom to top, onto
 ; its own picture; placed and shaped by the first decal wearing it. each layer compiled
 ; to a tablet keeping its own: a view its camera and last shot, a sequence its step
 ; ..or by the first spinner's face wearing it, a decal about its middle
 (spin-decal s) {'w (s 'w) 'h (s 'h) 'when () 'at (c+ (s 'at) [0.0 (0.5 * s 'h) 0.0])}
 (screens-of lv tt) (catmap (t \ (: l (peep t 'live ())
     (? (atom? l) ()
        (: i (tix tt (t 'name)) ls (live-of tt l) vs (views-in ls)
           d <(filter (d \ d 'tex = t 'name) (lv 'decals) + map spin-decal (filter (s \ elem (t 'name) (s 'ts)) (lv 'spins)))
           [{'i i 'w (tt i 1) 'h (tt i 2) 'a (d 'w / d 'h) 'live ls
             'eye (any (v \ v 'pov = 'eye) vs ? 1 0) 'cams (any (v \ v 'pov != 'eye) vs ? 1 0)
             'when (d 'when) 'mid (d 'at) 'rad (0.5 * sqrt (sq (d 'w) + sq (d 'h))) 'src (peep d 'src ())}]))))
   (textures lv))
 (live-of tt l) (map (q \ (? (atom? q) {'k 'tex 'i (tix tt q)}
                            (<q = 'view) {'k 'view 'pov (fpov (q 1)) 'memo {}}
                            (<q = 'clock) {'k 'clock 'at (q 1) 'z (q 2) 'font (q 3) 'c (q 4)}
                            (<q = 'paint) {'k 'paint 'f (q 1)}
                            (<q = 'code) {'k 'code}
                            (<q = 'cycle) {'k 'cycle 'ts (map (tix tt) (q 1)) 'secs (1.0 * q 2)}
                            (<q = 'sequence) {'k 'seq 'steps (map (s \ {'ls (live-of tt (s 0)) 'secs (s 1) 'cry (#s > 2 ? (s 2) ())}) (q 1))}
                            {'k <q}))
                     l)
 (fpov p) (: (fs l) (map (x \ 1.0 * x) l)
   (? (atom? p) p (<p = 'missing) ['missing (fs (p 1)) (1.0 * p 2) (1.0 * p 3) (fpov (p 4))]
      (<p = 'round) ['round (fs (p 1)) (1.0 * p 2) (fs (p 3)) (1.0 * p 4)] (<p . fs (p 1) . fs >>p)))
 (views-in ls) (catmap (v \ v 'k @ 'view [v] 'seq (catmap (s \ views-in (s 'ls)) (v 'steps)) ()) ls)
 ; ..the views showing, or about to: a sequence's step and the next
 (views-due ls) (catmap (v \ v 'k @ 'view [v] 'seq (: j (peep v 'j 0) n #(v 'steps) (views-due (v 'steps j 'ls) + views-due (v 'steps ((j + 1) % n) 'ls))) ()) ls)
 ; ..every tray a screen's texels need, made once: where each is, how much scanning leaves
 ; it, and the textures it shows fitted to it
 (screen-trays q tx) (: w (q 'w) h (q 'h) G (star-tray [h w] ^(w * h)) X (G % w) Y (G // w)
   dx ((2.0 * X - w) / w) dy ((2.0 * Y - h) / h)
   wt (int ((256.0 - 96.0 * (dx * dx + dy * dy)) * (0.7 + 0.3 * (Y % 2 = 0))))
   (pins q 'X X 'Y Y 'wt wt 'fits {}))
 (fitted q tx k) (: m (q 'fits) (peep m k () @ () (: t (tx k) o (tray? t ? t (t 0)) s (shape o) h (q 'h) w (q 'w)
                                                      f (s = [h w] ? o (o ((q 'Y * s 0 // h) * s 1 + (q 'X * s 1 // w))))
                                                      (pin m k f, f))
                                         f f))
 ; ..a view's picture gathered from a frame W by H, cropped to the screen's shape; kept by size
 (screen-ix q v W H) (? (v 'at = [W H]) (v 'ix)
   (: a (q 'a) wide (W > a * H) cw (wide ? (int (a * H)) W) ch (wide ? H (int (W / a)))
      ix (((H - ch) // 2 + (q 'Y * ch // q 'h)) * W + (W - cw) // 2 + (q 'X * cw // q 'w))
      (pins v 'at [W H] 'ix ix, ix)))
 ; ..what is under brought up by k, 256 to one; a hole left one
 (lit c k) (? (charm? k && k = 256) c
   (: (ch j) (min 255 ((c >> j & 255) * k >> 8)) p ((ch 16 << 16) | (ch 8 << 8) | ch 0) m (c < 0)
      (any id m ? (c * m + p * (1 - m)) p)))
 (over c o) (? !(tray? c) o (: m (o < 0) (c * m + o * (1 - m))))
 ; ..a screen's live layers painted: [picture k missing], k what is under is still to be
 ; brought up by, missing 1 while a view has no shot yet
 (painted st q tx ls) (: e0 (peep st 'framed ())
   (layer a v) (: c (a 0) k (a 1) no (a 2) (under p) [(over (lit c k) p) 256 no]
     (v 'k @ 'view (: s (v 'pov = 'eye ? [e0 (mesh-dims st)] [(peep v 'framed ()) (peep v 'fdim ())])
                     (tray? (s 0) ? (under (max 0 (s 0 (screen-ix q v (s 1 0) (s 1 1))))) [c k 1]))
             'snow (: g (int (255.0 * hash3 (q 'X) (q 'Y) (91.7 * st 'mt))) (under ((g << 16) | (g << 8) | g)))
             'gain (? !(tray? c) a
                      (: c' (lit c k) y (((c' >> 16 & 255) * 77 + (c' >> 8 & 255) * 150 + (c' & 255) * 29) >> 8)
                         [c' (min 2048 (max 256 (28000 * q 'w * q 'h // (net y + q 'w * q 'h)))) no]))
             'scan [c (k * q 'wt >> 8) no]
             'tex (under (fitted q tx (v 'i)))
             'cycle (: ts (v 'ts) (under (fitted q tx (ts (int (st 'mt / v 'secs) % #ts)))))
             'paint (under (v 'f (q 'X) (q 'Y) (st 'mt)))
             'code (under (code-pic st q v))
             'clock (? !(tray? c) a [(clocked q v (local-now q) (charm? k && k = 256 ? (c + 0) (lit c k))) 256 no])
             'seq (: r (painted st q tx (v 'steps (seq-step st q v) 'ls)) (!(tray? (r 0)) ? [c k (no || r 2)] [(over (lit c k) (lit (r 0) (r 1))) 256 (no || r 2)]))
             a))
   (foldl layer [() 256 0] ls))
 ; ..the wall clock's seconds in the local zone, the zone read once a screen
 (local-now q) (: z (q 'zone @ () (: f ((cite 'kore 'tz-zone) 0) (pin q 'zone f, f)) f f) s (clock 0 // 1000)
   (s + <(z s)))
 ; ..the hour of a day s seconds in laid on a picture f as a clock layer v says
 (clocked q v s f) (: at (v 'at) z (v 'z) font (v 'font) c (v 'c)
   (two n) [(48 + n // 10) (48 + n % 10)] t (two (s // 3600 % 24) + [58] + two (s // 60 % 60) + [58] + two (s % 60))
   ix (? (v 'st = t) (v 'six)
         (: w (q 'w) h (q 'h)
            (dot k i) (: x (at 0 + (4 * k + i % 3) * z) y (at 1 + (i // 3) * z)
                        (catmap (j \ (: u (x + j % z) v (y + j // z) (u < w && v < h ? [(v * w + u)] ()))) ^(z * z)))
            l (catmap (k \ (: g (peep font (t k) "") (catmap (i \ (g i = 49 ? (dot k i) ())) ^#g))) ^#t)
            (pins v 'st t 'six (star-tray [#l] l), v 'six)))
   (b k) (int (255.0 * c k + 0.5))
   (#ix = 0 ? f (pin f ix ((b 0 << 16) | (b 1 << 8) | b 2))))
 ; --- a code screen: love's own text as vi paints it, rows of code-cols cells of the 8x16
 ;     face, a row on every code-step seconds: first the level from a little before the form
 ;     that placed it, then at each end a .l the binary carries, picked by where the screen
 ;     is and how many it has shown ---
 code-cols 64 code-step 0.7
 (code-hex h) (foldl (\ a c (a * 16 + (c <= 57 ? (c - 48) (c >= 97 ? (c - 87) (c - 55))))) 0 (drop 1 (chars h)))
 ; ..vi's theme: each class its group's colour, the text and its ground the Normal row's
 (code-row g) (filter (r \ <r = g) (cite 'vi 'hue-theme) @ (r . _) r _ ())
 (code-pens _) (: nm (code-row 'Normal) fg (two? nm ? (code-hex (nm 2)) 13684944)
   {'fg fg 'bg (#nm > 5 ? (code-hex (nm 5)) 1184274)
    'of (foldl (\ t c (code-row (c 1) @ () t r (pin t <c (code-hex (r 2))))) {} (cite 'vi 'hue-classes))})
 ; ..a line's cells, [code-point colour] for each character, and the string state it leaves
 (code-cells lx bk pn l in) (: r (lx bk l in 1) n #l fg (pn 'fg)
   cb (foldl (\ t q (q 2 > q 1 ? (pin t (iota (q 2 - q 1) + q 1) (peep (pn 'of) (q 0) fg)) t)) (iota n * 0 + fg) (r 0))
   (b i k) (i + k < n ? (l (i + k) & 63) 0)
   (go i acc) (? (n <= i) (rev acc)
                 (: c (l i) m (? (c < 128) 1 (c < 224) 2 (c < 240) 3 4)
                    cp (m @ 1 (c = 9 ? 32 c) 2 (((c & 31) << 6) | b i 1) 3 (((c & 15) << 12) | (b i 1 << 6) | b i 2)
                             _ (((c & 7) << 18) | (b i 1 << 12) | (b i 2 << 6) | b i 3))
                    (go (i + m) ([cp (cb i)] . acc))))
   [(go 0 ()) (r 1)])
 ; ..in rows, a long line carried on under its indent and two more, each row padded out
 (code-wrap cs fg) (: (lead l k) (two? l && <l 0 = 32 ? (lead >l (k + 1)) k) ind (min 24 (2 + lead cs 0))
   (row r) (r + map (_ \ [32 fg]) ^(code-cols - #r))
   ; ..at the row's last space past its middle, where it has one
   (cut l w) (: sp (filter (i \ (l i) 0 = 32) (drop (w // 2) ^w)) (two? sp ? (1 + <(rev sp)) w))
   (go l w pad acc) (#l <= w ? (rev (row (pad + l) . acc)) (: k (cut l w) (go (drop k l) (code-cols - ind) (map (_ \ [32 fg]) ^ind) (row (pad + take k l) . acc))))
   (go cs code-cols () ()))
 ; ..vi's lexer and pens, found once
 (code-kit st) (peep st 'ckit () @ () (: k {'bk ((cite 'vi 'hue-book) ()) 'lx (cite 'vi 'hue-lex) 'pn (code-pens ())} (pin st 'ckit k, k)) k k)
 ; ..each glyph shown so far its slot of 128 bits, of 256, past them the first's
 (code-font st) (peep st 'cfont () @ () (: f {'ix {} 'n 0 'bits (iota (128 * 256) * 0)} (pin st 'cfont f, f)) f f)
 (code-slot st cp) (: f (code-font st)
   (peep (f 'ix) cp () @ k (charm? k ? k
     (f 'n < 256 ? (: k (f 'n) G (iota 128) w (star-tray [16] (map (r \ (cite 'quay 'fontrow) () cp r) ^16))
                     _ (pin f 'bits (pin (f 'bits) (G + 128 * k) ((w (G // 8) >> (15 - G % 8)) & 1)))
                     (, (pin (f 'ix) cp k) (pin f 'n (k + 1)) k))
        0))))
 ; ..every .l the binary carries, sorted, found once; a name with a dot in it is no directory
 (code-files st) (peep st 'cfiles () @ () (: (walk d) (readdir d @ fs (catmap (f \ (#f @ n (? (2 < n && snip f (n - 2) n = ".l") [(d + "/" + f)] (elem 46 f) () (walk (d + "/" + f))))) (two? fs ? fs ())))
                                         l (sort (walk "/love")) (pin st 'cfiles l, l))
                       l l)
 ; ..a screen's lines for its turn k
 (code-text st q k) (? (k = 0)
   (: s (peep (st 'lvl) 'text "") sp (q 'src @ () () p (world-span s p))
      ln (two? sp ? #(filter (c \ c = 10) (chars (snip s 0 (sp 0)))) 0)
      (drop (max 0 (ln - 2)) (split "\n" s)))
   (: fs (code-files st) m (q 'mid) a (abs (int (m 0 * 131 + m 2 * 17)))
      (two? fs ? (uread (fs ((a * a * 31 + k * k * 977 + k * 7919) % #fs)) @ [1 t] (split "\n" t) _ ()) ())))
 ; ..a turn begun now: its lines yet to lay, the lexer's state after the last, the rows laid
 ; and not yet scrolled past, from row top, n laid in all
 (code-begin st q v k) (pins v 'turn k 't0 (st 'mt - (k = 0 ? (code-step * code-phase q) 0.0)) 'R () 'c {'ls (code-text st q k) 'in 0 'rows () 'top 0 'n 0})
 ; ..a screen's first turn begun part way through a step, by where it is, so screens step apart
 (code-phase q) (: m (q 'mid) h (sin (m 0 * 12.9898 + m 1 * 4.1414 + m 2 * 78.233) * 43758.5453) (h - floor h))
 ; ..lines laid until there are k rows, or none are left
 (code-more st c k) (? (k <= c 'n || atom? (c 'ls)) c
   (: K (code-kit st) r (code-cells (K 'lx) (K 'bk) (K 'pn) <(c 'ls) (c 'in))
      rs (map (w \ [(map (e \ code-slot st (e 0)) w) (map (e \ e 1) w)]) (code-wrap (r 0) (K 'pn 'fg)))
      (code-more st {'ls >(c 'ls) 'in (r 1) 'rows (c 'rows + rs) 'top (c 'top) 'n (c 'n + #rs)} k)))
 ; ..each texel's row, cell and bit, and its place, once
 (code-grid q v) (peep v 'grid () @ () (: X (q 'X) Y (q 'Y) g {'nr (amax Y // 16 + 1) 'yr (Y // 16) 'ci (min (code-cols - 1) (X // 8)) 'gl ((Y % 16) * 8 + X % 8) 'ix (Y * q 'w + X)}
                                         (pin v 'grid g, g))
                     g g)
 ; ..a screen's picture, repainted only as the rows step on; a turn ends once its last row is
 ; a quarter of the way up, and not before a dozen steps
 (code-pic st q v) (: g (code-grid q v) nr (g 'nr) _ (peep v 'c () @ () (code-begin st q v 0) _ 0)
   R (int ((st 'mt - v 't0) / code-step)) c (code-more st (v 'c) (R + nr))
   (? (atom? (c 'ls) && R >= max 12 (c 'n - (nr // 4))) (, (code-begin st q v (v 'turn + 1)) (code-pic st q v))
      (peep v 'R () = R ? (v 'pic)
         (: K (code-kit st) fg (K 'pn 'fg) bl (code-slot st 32) rs (drop (R - c 'top) (c 'rows))
            _ (pin v 'c (pins c 'rows rs 'top R)) ws (take nr rs)
            ws (ws + map (_ \ [(map (_ \ bl) ^code-cols) (map (_ \ fg) ^code-cols)]) ^(nr - #ws))
            S (star-tray [(nr * code-cols)] (catmap (w \ w 0) ws)) C (star-tray [(nr * code-cols)] (catmap (w \ w 1) ws))
            (paint yr ci gl) (: cell (yr * code-cols + ci) bit (code-font st 'bits (S cell * 128 + gl)) (bit * C cell + (1 - bit) * K 'pn 'bg))
            ; ..scrolled up off the last picture where it is the same turn's a few rows back, only
            ; the rows come on painted
            r0 (peep v 'R ()) n #(q 'X) k (charm? r0 ? ((R - r0) * 16 * q 'w) 0) old (peep v 'pic ())
            pic (? (tray? old && 0 < k && k < n) (: T (iota k + (n - k)) (pin (old (min (g 'ix + k) (n - 1))) T (paint (g 'yr T) (g 'ci T) (g 'gl T))))
                   (paint (g 'yr) (g 'ci) (g 'gl)))
            (pins v 'R R 'pic pic, pic)))))
 ; ..the textures with each screen on and in sight, sn, painted over its own, unless a view in
 ; it has no shot yet
 (fed st tx sn) (: fs (filter (q \ screen-on? st q && sn q) (st 'sc 'feeds))
   (? (atom? fs) tx
      (: ps (foldl (\ t q (: _ (tray? (peep q 'wt ()) ? 0 (screen-trays q tx)) r (painted st q tx (q 'live))
                            (!(tray? (r 0)) || r 2 ? t (pin t (q 'i) (lit (r 0) (r 1))))))
                   {} fs)
         (go l i) (atom? l ? () (peep ps i <l . go >l (i + 1)))
         (atom? (keys ps) ? tx (go tx 0)))))
 ; ..a sequence's step: each for its seconds, a range thrown each time and its middle the
 ; first; a step's cry as it comes, and a round view in the step after it placed anew
 (seq-step st q v) (: t (st 'mt) j (peep v 'j 0) u (peep v 'till ())
   (mid s) (two? s ? (0.5 * (s 0 + s 1)) s)
   (? (u = ()) (pins v 'j 0 'till (t + mid (v 'steps 0 'secs)), 0)
      (t < u) j
      (: n #(v 'steps) k ((j + 1) % n) s (v 'steps k) r (sin (17.0 * k + 3.1 * t) * 43758.5453) x (r - floor r)
         _ (pins v 'j k 'till (t + (s 'secs @ [a b] (a + (b - a) * x) d d)))
         _ (each (v 'steps ((k + 1) % n) 'ls) (w \ w 'k = 'view && round? (w 'pov) ? (round-pick! st q w) 0))
         _ (s 'cry = () ? st (cry st (s 'cry) [(q 'mid 0) (q 'mid 2)]))
         k)))
 ; ..a view's camera shot again from where it stands at half its screen's size, cam-dt
 ; seconds apart, while it shows or is about to
 (pov-cam st q v p) (? (<p = 'from) >p
                       (<p = 'missing) (dropped? st ? [(p 1) (p 2) (p 3)] (pov-cam st q v (p 4)))
                       (v 'cam @ () (round-pick! st q v) c c))
 (round? p) (<p = 'round || (<p = 'missing && round? (p 4)))
 (cam-shot! st q v) (: w (q 'w // 2) h (q 'h // 2)
   (? (st 'mt - peep v 'shot-t -1e9 < cam-dt) 0
      (: c (pov-cam st q v (v 'pov))
         f (level-pens st {'at [(c 0 0) (c 0 1 - eye-h) (c 0 2)] 'deg (c 1) 'pitch (c 2) 'fov (peep c 3 fov) 'ro (peep c 4 0.0) 'w w 'h h 'memo (v 'memo)
                          'out (round? (v 'pov) ? 1 0)})
         (pins v 'framed f 'fdim [w h] 'shot-t (st 'mt) 'shot c))))
 ; ..whether a plush is down a shadow's hole, out of the hands
 (dropped? st) (: ds (peep (st 'lvl) 'pits ())
   (in? p d) (d 0 0 <= p 0 && p 0 <= d 1 0 && d 0 2 <= p 2 && p 2 <= d 1 2 && p 1 < d 1 1 - 1.0)
   (any (b \ b 'kind = 'plush && peep b 'held 0 = 0 && any (in? (b 'p)) ds) (st 'balls)))
 ; ..a round view's place: near to far from its mark, within the cone about the world's up
 ; through it, even over its area, looking at it, turned any way about that; its eye as
 ; wide as puts the ball round the mark a sixth to a half of the picture high
 (round-pick! st q v) (: p (v 'pov @ q (<q = 'missing ? (q 4) q)) w [(p 1) (p 2) (p 3 0) (p 3 1) (p 4)] sf (st 'sc 'surf) n0 (peep v 'picks 0)
   (W p) (tablet? sf ? (sf 'at (p 0) (p 1) (p 2)) p) (L p) (tablet? sf ? (sf 'chart p) p)
   C (W (w 0)) (die k) (hash3 k n0 0.5)
   c0 (cos (w 4 * pi / 180.0)) u ((die 0 < 0.5 ? 1.0 -1.0) * (c0 + (1.0 - c0) * die 1)) a (tau * die 2) s (sqrt (1.0 - u * u))
   D (w 2 + (w 3 - w 2) * die 3) P (c+ C (c* D [(s * cos a) u (s * sin a)]))
   e (L P) B (tablet? sf ? (sf 'axes (e 0) (e 1) (e 2)) [[1.0 0.0 0.0] [0.0 1.0 0.0] [0.0 0.0 1.0]]) d (c- C P) (dk k) (dot d (B k))
   fv (2.0 * atan2 (w 1 * q 'w) ((1.0 / 6.0 + die 5 / 3.0) * D * q 'h))
   c [e (atan2 (dk 0) (dk 2) * 180.0 / pi) (atan2 (dk 1) (sqrt (2 (dk 0) + 2 (dk 2))) * 180.0 / pi) fv (tau * die 4)]
   (pins v 'picks (n0 + 1) 'cam c, c))
 (spin-light lv txs s) (: p (c+ (s 'at) [0.0 (0.5 * s 'h) 0.0])
   (light [{'at [p] 'c (c* (2.5 / #(s 'ts)) (foldl (\ a t (c+ a (avg-col txs t))) [0.0 0.0 0.0] (s 'ts))) 'r (s 'w + 10.0) 'soft 2.0
            'keep (kept lv p)}]
          () () ()))
 ; ..a glowing orb lights what is round it, far, in the colour it comes to
 orb-shine 10.0
 (orb-light txs o) (: r (o 'r)
   (light [{'at [(o 'at)] 'c (c* (orb-shine * r * r) (avg-col txs (o 'tex))) 'r (20.0 * r) 'soft r 'wrap 0.3}] () () ()))
 ; ..its four faces about its middle's foot, outward, its pictures in turn, and a lid
 ; wearing the first; or a capped one's lid and base its cap
 (spin-mesh s tt) (: w (s 'w) h (s 'h) cap (peep s 'cap ())
   (face i) (: f (i * pi / 2.0) n [(sin f) 0.0 (cos f)] a [(0.5 * w * sin f) (0.5 * h) (0.5 * w * cos f)]
     (decal-mesh {'at a 'np (c+ a n) 'up (c+ a [0.0 1.0 0.0]) 'w w 'h h 'tex (s 'ts (i % #(s 'ts)))} tt))
   lid (decal-mesh {'at [0.0 h 0.0] 'np [0.0 (h + 1.0) 0.0] 'up [0.0 h 1.0] 'w w 'h w 'tex (cap = () ? (s 'ts 0) cap)} tt)
   base (cap = () ? [] [(decal-mesh {'at [0.0 0.0 0.0] 'np [0.0 -1.0 0.0] 'up [0.0 0.0 1.0] 'w w 'h w 'tex cap} tt)])
   (mesh-pack (mesh-join (map face ^4 + [lid] + base))))
 spin-v 0.35                              ; radians a second
 ; ..turned to where it has got to at mt, shining; a capped one's lid and base, what faces
 ; up or down, barely
 spin-cap-k 0.25
 (spin-at s pk mt) (: t (turned-pk pk 0.0 0.0 (spin-v * mt) (s 'at))
   [(peep s 'cap () @ () (mesh-shine t glow-shine)
      _ (: k (glow-shine + (abs (pk 'cols 6) > 0.5) * (spin-cap-k - glow-shine)) (mesh-lamps t [k k k] () () 1.0)))])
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
     (: m ((X >= lo 0 - 2.5) * (X <= hi 0 + 2.5) * (Z >= lo 2 - 2.5) * (Z <= hi 2 + 2.5)) (any id m ? (amin (Y + (1 - m) * 1e9)) -1e9)))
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
   ; ..a point a hair past a wrapping surface's seam, as a box's corners laid there are left,
   ; taken onto it, where the box beyond the seam is not
   (onto v l) (? (l > 0.0) (: lo ((v < 0.0) * (v > -1e-6)) hi ((v > l) * (v < l + 1e-6)) (v - v * lo + (l - v) * hi)) v)
   ; ..how open points X Y Z are, [m bo]: m the open's share, bo how buried where the open is
   ; round, as a thing's foot is
   (openness X Y Z)
    (: w (lamp-open (onto X (tablet? sf ? (sf 'lx) 0.0)) Y (onto Z (tablet? sf ? (sf 'lz) 0.0)) DB)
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
     D ((1.0 - dark pk) * facing pk) K (1.0 - inks 0.15 pts pk) _ (pin pk 'sun (tablet? sf || q 3 <= 0.0 ? () (map (j \ K * d * q 2 j) ^3))) (map (j \ K * (a * q 1 j + d * q 2 j + o * ls2 j + (1.0 - m - bo) * D * la j)) ^3))
   ; ..a dark room's faces and what faces into it, none of the ambient: a corner a little way
   ; along its facing inside the room's box m over. a doorway's sides fade along their depth,
   ; dark only at the room's own face, so the cut never falls between a wall's corners
   (inks m ks pk) (? (atom? ks) 0.0 (: c (pk 'cols) X (c 0 + 0.1 * c 5) Y (c 1 + 0.1 * c 6) Z (c 2 + 0.1 * c 7)
     (foldl (\ a b (max a ((b 0 0 - m < X) * (X < b 1 0 + m) * (b 0 1 - m < Y) * (Y < b 1 1 + m) * (b 0 2 - m < Z) * (Z < b 1 2 + m)))) (X * 0.0) ks)))
   (dark pk) (inks 0.02 dks pk)
   ; ..the ambient by a face's facing, so planes part: all of it on a floor, three quarters on
   ; a wall across z, less across x, half on a ceiling
   (facing pk) (: c (pk 'cols) (0.75 + 0.25 * c 6 - 0.1 * c 5 * c 5))
   ; ..a moonlight's on what faces it, out of the dark rooms
   ml (peep lv 'moonlight ())
   (moonlit pk) (: c (pk 'cols) z (c 0 * 0.0) (? (tablet? ml) (: d (ml 'd) k ((1.0 - dark pk) * amax0 (c 5 * d 0 + c 6 * d 1 + c 7 * d 2)) (map (j \ k * ml 'c j) ^3)) [z z z]))
   (amax0 t) (t * (t > 0.0))
   ; ..and 'sun the sun's own of its base, () none
   (lit pk) (: b (lamp-lights (pk 'cols) (c+ (c+ amb (moonlit pk)) (tablet? sk && two? ob ? (daylit pk) (c+ (c* ((1.0 - dark pk) * facing pk) la) (c* 0.0 (pk 'cols 0 @ z [z z z]))))) (map LR still))
             {'base b 'chs (map (ch pk) dyn) 'sun (peep pk 'sun ()) 'moon (moonlit pk) 'open (1.0 - dark pk)})
   {'lit lit 'la la 'ob ob 'DB DB 'up up 'dyn dyn 'still still})
 (scene lv dir was tk) (: ps (lv 'posters) (tick w p) (tk @ () () f (f w p))
   ; ..what the scenes before made, kept where it would be made the same, by a key saying
   ; all it was made of; and a number for each key, never another's. kept on from scene to
   ; scene, and begun again once it holds three times what one scene makes
   old (tablet? was ? (peep was 'memo {}) {}) fresh (!(tablet? was) || peep old 'made 0 > 3 * peep old 'size 1e9)
   memo (fresh ? {'v {} 'id {} 'n (peep old 'n 0) 'made 0} old) ov (memo 'v) oi (memo 'id)
   (kept k f) (: c (ov k) (? (two? c) <c (: v (f ()) (pin ov k [v], v))))
   (idof k) (: i (oi k) (i @ () (: j (memo 'n) (pins memo 'n (j + 1) 'made (memo 'made + 1), pin oi k j, j)) i))
   _ (burn lv kept tick)
   txs (textures lv) tt (map (t \ [(t 'name) (t 'w) (t 'h) (t 'm) (t 'lay) (lined? t)]) txs)
   ls (lights-of lv + map (glow-light lv txs tt) (filter (d \ d 'glow = 1) (lv 'decals)) + map (spin-light lv txs) (lv 'spins)
       + map (orb-light txs) (filter (o \ peep o 'glow 0 = 1 && o 'at 1 > pocket-cut lv) (lv 'orbs)))
   ptex (map (p \ poster-tex (file-of dir p) (p 'at 3) (p 'at 4)) ps)
   ; ..and a moving light's pool's glass, where a feat has lights
   pls (two? (feats-of lv 'lights) ? [(pool-ramp ())] ())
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
   ds (filter (d \ d 'glow = 0) (lv 'decals)) dps (filter (d \ !(sheet? d)) (lv 'drapes))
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
   sk' (sky-on sf lv (sky-of lv)) L (scene-light lv sf sk' bs ls) la (L 'la) ob (L 'ob) DB (L 'DB) up (L 'up)
   dyn (L 'dyn) still (L 'still) lit (L 'lit)
   cks (map (c \ [(c 0) (kept ['pack (c 0)] (c 1))])
            (chunks-kept bs [cell-top lamp-cell (coarse? lps tft tfm (tablet? sk' && two? ob && up ? DB ()) (tablet? sf ? (\ n b (tt ((look tt) n b 0) 5)) ()))] (look tt) chunk-m more kp))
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
   ; ..a door opened by hand lit where it stands wide open at each end of its swing, [pk lit]
   lf (leaves lv)
   (swung-lit i) (: d (lv 'doors i) L (filter (L \ L 'door = i) lf @ () () l <l)
     (tablet? L ? (map (e \ (: pk (turned-pk (drs i) (L 'a 0) (L 'a 2) e [0.0 0.0 0.0]) [pk (lit-of ['door-open (vals d) tt e] pk)])) [(L 'lo) (L 'hi)]) ()))
   (clit lp pk k) (: l (lit-of k pk) {'base (c+ (l 'base) (mesh-lamp pk lp)) 'chs (l 'chs)})
   ; ..a mesh made by f, packed and lit, kept by k: {'pk 'lit}
   (packed k f) (: pk (kept k (_ \ mesh-pack (f ()))) {'pk pk 'lit (lit-of k pk)})
   cars (map (c \ (: _ (tick 'cars ()) ck [(vals c) tt] b (kept ['car ck] (_ \ mesh-pack (car-mesh c tt))) d (kept ['car-door ck] (_ \ map (e \ mesh-pack (car-leaf c tt e)) [-1.0 1.0])) dp (kept ['car-dpane ck] (_ \ map (e \ mesh-pack (car-leaf-pane c tt e)) [-1.0 1.0])) pn (kept ['car-pane ck] (_ \ mesh-pack (car-pane c tt))) lp (car-lamp c)
                     (lamped pk n k) {'pk pk 'lit (kept (n + [(litk-of pk)]) (_ \ clit lp pk k))}
                     {'body (lamped b ['car-lit ck] ['car ck])
                      'door (map (j \ lamped (d j) ['car-door-lit ck j] ['car-door ck j]) ^2)
                      'dpane (map (j \ lamped (dp j) ['car-dpane-lit ck j] ['car-dpane ck j]) ^2)
                      'pane (lamped pn ['car-pane-lit ck] ['car-pane ck])
                      'props (two? (c 'props) ? (lamped (kept ['car-props ck] (_ \ props-mesh c tt)) ['car-props-lit ck] ['car-props ck]) ())
                      'bar (kept ['car-bar ck] (_ \ mesh-pack (car-bar c)))}))
             (lv 'cars))
   lifts (map (c \ (: (pack j f) (packed ['lift j (vals c) tt] (_ \ f c tt))
                     (pins (pack 'body lift-mesh) 'leaves (map (q \ pack ['leaf q] (\ c tt (lift-leaf c tt q))) lift-leaves) 'fix (pack 'fix lift-tether))))
              (lv 'lifts))
   gates (map (g \ packed ['gate (vals g) tt] (_ \ gate-mesh g tt)) (lv 'gates))
   fences ((catmap (f \ map (i \ balled (packed ['fence (vals f) i tt] (_ \ fence-mesh f i tt)))
                             ^(#(f 'pts) - 1))
                     (lv 'fences))
           + map (d \ balled (packed ['casing (vals d) tt] (_ \ casing-mesh d tt)))
                 (filter cased? (lv 'doors)))
   vines (filter tablet? (map (i \ (: t (lv 'trees i)
                                      (t 'vine = 1 ? (: k ['vine (vals t)]
                                                       q (kept k (_ \ (: m (vine-mesh t) [(mesh-pack (m 0)) (gem-tray [#(m 1)] (m 1)) (m 2)])))
                                                       (balled {'pk (q 0) 'grow (q 1) 'end (q 2) 'tree i 'lit (lit-of k (q 0))}))
                                         ())))
                             ^#(lv 'trees)))
   (celled outer dp sf (\ k f (kept [k (vals (lv 'surface))] f)) (bent-scene sf {'panes (map (p \ packed ['pane (vals p) tt] (_ \ pane-mesh p tt)) (lv 'panes))
    'sheets (map (d \ (: t (tt (tix tt (d 'tex)))
                       (pins (packed ['sheet (vals d) tt] (_ \ drape-mesh d tt)) 'seen (peep d 'seen 0) 'flow (map (j \ t 1 / t 3 * d 'flow j) ^2) 'wh [(t 1) (t 2)])))
                 (filter sheet? (lv 'drapes)))
    'chunks (map (c \ (: _ (tick 'light ()) pk (c 1) lo (map (amin * pk 'cols) ^3) hi (map (amax * pk 'cols) ^3)
                          {'pk pk 'lit (kept ['lit (idof (c 0)) (litk lo hi)] (_ \ lit pk)) 'lo lo 'hi hi 'mid (map (k \ 0.5 * (lo k + hi k)) ^3)
                           'deep (hi 1 > pocket-cut lv && (dp 'deep?) lo hi) 'rad (0.5 * sqrt (net (map (k \ sq (hi k - lo k)) ^3)))})) cks)
    'doors drs 'doors-lit (map (i \ lit-of ['door (vals (lv 'doors i)) tt] (drs i)) ^#drs) 'doors-swung (map swung-lit ^#drs) 'cars cars 'lifts lifts 'gates gates 'fences fences 'vines vines 'lights ls 'dyn dyn 'brushes bs 'sky sk' 'open ob
    'ball (two? (lv 'balls) ? (ball-mesh ()) ()) 'roller-c (lv 'roller @ () () o (o 'c)) 'roller (lv 'roller @ () () o (roller-mesh (o 'r) (o 'c @ c (: y (0.2126 * c 0 + 0.7152 * c 1 + 0.0722 * c 2) [y y y])))) 'wisp (two? (lv 'wisps) ? (wisp-mesh ()) ()) 'lit lit
    'plushes (map (u \ (: f (file-of dir u) (kept ['plush (u 'toy) f (stamp f)] (_ \ plush-of (u 'toy) f)))) (lv 'plushes))
    'spins (map (s \ spin-mesh s tt) (lv 'spins))
    'orbs (map (o \ pins (packed ['orb (o 'at) (o 'r) (o 'tex) (o 'turns) (o 'coarse) (peep o 'in 0) tt] (_ \ orb-mesh o tt)) 'round (2.0 * tt (tix tt (o 'tex)) 1))
               (lv 'orbs))
    'texs (map (t \ kept ['tex (t 'w) (t 'h) (t 'layers)] (_ \ swatch (t 'w) (t 'h) (t 'layers))) txs + ptex + pls + catmap (f \ f 'pics) (feats-of lv 'pics)) 'feeds (screens-of lv tt)
    'pool-at (#txs + #ptex) 'pics-at (pics-at lv (#txs + #ptex + #pls))
    'memo memo 'surf sf 'deep-g (dp 'g) 'ports (dp 'ports)})))
 ; --- the scenes kept: a level's first scene, stowed and zstd-packed, rides
 ;     <cachedir>/lore/<sha256>.scene, keyed by the binary's bytes, the level as read and the
 ;     bytes of the files it names. no cachedir, or a cache that fails, is a scene made again ---
 (scene-files lv dir) (filter string? (map (file-of dir) (lv 'posters + lv 'plushes)))
 (dir? p) (stat p @ s (two? s && s 2 & 61440 = 16384))
 (dotted f e) (#f @ n (#e < n && snip f (n - #e) n = e))
 (scene-dir _) (cachedir 0 @ c (string? c && ("\(c)/lore/" @ d (umkdirs d 493, dir? d && d))))
 ; ..written beside, then renamed onto, so no reader meets a torn one
 (scene-put f bs) (: t "\(f).\(getpid ())" q (open t "w")
   (hot? q ? (say q bs, close q), hot? q && (stat t @ s (two? s && s 0 = #bs)) && !(rename t f) ? () (unlink t), ()))
 ; ..what makes a scene, by its source as the binary carries it, so another build of the same
 ; makers finds the scenes the last one kept; one with no source, its own bytes
 scene-by (map (n \ "src/apps/lore/\(n).l") ['bough 'brush 'grove 'mesh 'neon 'sky 'starmap 'swatch 'toys 'vec 'view 'world]
           + ["src/apps/stow.l"] + map (n \ "src/apps/lore/\(n).c") ['air 'lamp 'poly 'raster 'swatch])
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
 ; ..and never what a level plays, whose feats are its code and make no scene, nor its text,
 ; which only its screens read
 (scene-of lv) (: sf (tablet? (peep lv 'surface ())) (foldl (\ t k (pin t k (lv k))) {} (filter (k \ k != 'plays && k != 'text && (sf || k != 'start)) (keys lv))))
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
   ([(foldl (\ u k (pin u (i + k) (p k))) (mesh-copy v + 0.0) ^3) (b 1)] + drop 2 b))
 ; ..the scene's still meshes laid on it once, each chunk's ball where it is laid, and the
 ; lights' fittings
 (balled q) (: c (q 'pk 'cols) lo (map (amin * c) ^3) hi (map (amax * c) ^3)
   (pins q 'mid (map (k \ 0.5 * (lo k + hi k)) ^3) 'rad (0.5 * sqrt (net (map (k \ sq (hi k - lo k)) ^3)))))
 ; ..a vine's growth laid on it too, its buds and roots where its vertices are
 (bent-grow sf g) (? !(tray? g) g
   (: i (iota (#g // 12) * 12) (col k) (g (i + k)) a (sf 'at (col 0) (col 1) (col 2)) r (sf 'at (col 8) (col 9) (col 10))
      (foldl (\ u k (pin u (i + k) (k < 3 ? (a k) (r (k - 8))))) (mesh-copy g + 0.0) [0 1 2 8 9 10])))
 (bent-scene sf sc) (? !(tablet? sf) sc
   (: (b q) (pin q 'pk (bent sf (q 'pk)))
      (fit l k) (map (q \ [(bent sf (q 0)) (q 1)]) (l k))
      (pins sc 'chunks (map (balled * b) (sc 'chunks)) 'fences (map (balled * b) (sc 'fences)) 'vines (map (q \ balled (pin (b q) 'grow (bent-grow sf (q 'grow)))) (sc 'vines)) 'panes (map b (sc 'panes)) 'sheets (map b (sc 'sheets))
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
 ; --- the moon's shadows: its view round the eye, the land's depths in it, mesh-sun-map's,
 ;     kept until the eye moves on a moon-snap; each ball's a round shade behind it, and none
 ;     where a feat's pool outshines it; batches eleven a vertex, the third of a batch 11
 ;     marking one so, or its name for the gpu as [id x 11] ---
 moon-n 512 moon-half 24.0 moon-deep 60.0 moon-bias 0.15 moon-snap 4.0 moon-soft 2.0
 (wide? b) (#b > 2 && (b 2 = 11 || two? (b 2) && #(b 2) = 3 && b 2 2 = 11))
 ; ..the gpu's name for a batch: none for one only marked
 (gkey k) (? (k = 11) () (two? k && #k = 3 && k 2 = 11) [(k 0) (k 1)] k)
 ; ..one eight a vertex widened, none of its light the moon's, named still if it was
 (widen b) (: v (b 0) I (iota (#v // 8) * 8) z (v I * 0.0) k (#b > 2 ? (b 2) ())
   (cats [[(lace (map (j \ v (I + j)) ^8 + [z z z])) (b 1) (two? k && #k = 2 ? [(k 0) (k 1) 11] 11)] (drop 3 b)]))
 ; ..a mesh lit, its moon's light apart; kept on it if k, as a still chunk's. or under the air
 ; ev a feat would have, env-at's: the moon's light laid again from its way and colour, and the
 ; ambient's change added as the ambient lies, by facing, out of the dark rooms; kept for that ev
 ; ..and, a chunk of the land (ld), its own colour times the air's 'land
 (moon-lit c k ev ld) (: pk (c 'pk) q (ev = () ? (peep pk 'moon11 ()) (peep pk 'moonev () @ () () e (e 0 = ev ? (e 1) ())))
   (? (tray? q) [q (pk 'tris) 11]
      (: c0 (pk 'cols) p (ld && ev != () ? (ev 4) ())
         cl (two? p ? (take 8 c0 + map (j \ c0 (8 + j) * p j) ^3) c0)
         l (c 'lit) b0 (l 'base) m0 (peep l 'moon [0.0 0.0 0.0])
         m (? (ev = ()) m0
              (: o (peep l 'open 1.0) d (ev 2) n (cl 5 * d 0 + cl 6 * d 1 + cl 7 * d 2) (map (j \ o * n * (n > 0.0) * ev 3 j) ^3)))
         b (? (ev = ()) b0
              (: o (peep l 'open 1.0) f (0.75 + 0.25 * cl 6 - 0.1 * cl 5 * cl 5) (map (j \ b0 j - m0 j + m j + o * f * ev 1 j) ^3)))
         v (lace (map cl ^5 + map (j \ cl (8 + j) * (b j - m j)) ^3 + map (j \ cl (8 + j) * m j) ^3))
         _ (k = 1 ? (ev = () ? (pin pk 'moon11 v) (pin pk 'moonev [ev v])) 0)
         [v (pk 'tris) 11])))
 ; ..whether a chunk's light under ev is kept already, so the gpu may keep it by name
 (moon-kept? pk ev) (ev = () || peep pk 'moonev () @ () 0 e (e 0 = ev))
 ; --- the air a feat would have, its 'env (st): {'mist [r g b] 'ambient [r g b] 'moon [[x y z]
 ;     [r g b]] 'land [r g b] 'sky SKY}, each said over the level's own, 'land the colour the
 ;     land's own is times, the first feat's to say one; or (). a
 ;     SKY {'sun [x y z] 'cover COVER 'gradient [(rgb ..) ..] 'dye (rgb ..) 'disc D 'veil V 'hour H},
 ;     a level's sky's words but the sun's way, its disc's share D (1), the share V (0) the
 ;     mist's colour hides it by, its clouds and stars as at hour H (12), is painted where nothing is drawn, the land met by the mist
 ;     past it; made again only as it changes. the rest is laid
 ;     on a level with a moonlight and a mist, again each frame it changes: the mist's colour,
 ;     the moon's way, its shadows cast again as that moves past a step, and their light. as
 ;     env-at answers it, [mist ambient's-change way colour land] ---
 env-step 64.0 veil-steps 32.0
 (env-of st) (foldl (\ a f (a = () ? (f 'env st) a)) () (feats-of (st 'lvl) 'env))
 (env-at st) (: lv (st 'lvl) e (env-of st) ml (peep lv 'moonlight ())
   (? (!(tablet? e) || !(tablet? ml)) ()
      (: m (peep e 'moon ()) d (two? m ? (m 0) (ml 'd)) l (sqrt (dot d d))
         [(peep e 'mist ()) (e 'ambient @ () [0.0 0.0 0.0] a (c- a (peep lv 'ambient [0.0 0.0 0.0])))
          (map (x \ floor (env-step * x / l + 0.5) / env-step) d) (two? m ? (m 1) (ml 'c)) (peep e 'land ())])))
 (env-sky st lv sf q mc) (: n (q 'sun) l (sqrt (dot n n)) k [(map (x \ x / l) n) (peep q 'cover 'clear) (peep q 'gradient ()) (peep q 'dye ()) (peep q 'disc 1.0) (floor (veil-steps * peep q 'veil 0.0 + 0.5) / veil-steps) (1.0 * peep q 'hour 12.0) (two? mc && peep q 'veil 0.0 > 0.0 ? (map (x \ floor (env-step * x + 0.5) / env-step) mc) ())] was (peep st 'env-sky ())
   (? (two? was && was 0 = k) (was 1)
      (: at (sky-day * 86400.0 + 3600.0 * k 6) sim (sky-rest (int sky-day) (3600.0 * k 6))
         wx (pins (sky-weather (foldl (\ a i (sky-covers i = k 1 ? i a)) 0 ^4)) 'sky (k 2) 'dye (k 3) 'twinkle 1.0 'base (at - sim) 'disc (k 4) 'veil (k 5 > 0.0 && two? (k 7) ? [(k 7) (k 5)] ()))
         lt (sky-light (k 0) wx sim) ss (peep st 'env-stars () @ () (: q (sky-stars at 0.0 lat) (pin st 'env-stars q, q)) q q)
         s (sky-on sf lv {'sim sim 'wx wx 'lt lt 'ss ss 'k (0.75 * lt 'expo)})
         (pin st 'env-sky [k s], s))))
 ; ..what of a light down the world way d gets through the cloud of the sky the frame paints,
 ; 0 to 1, as the sky's own sun does: [the disc's share, its glow's]; or for a list of ways,
 ; a list of those
 (cloud-through st d) (: e (env-of st) one (charm? (d 0) || gem? (d 0)) D (one ? [d] d)
   s (tablet? e && tablet? (peep e 'sky ()) ? (peep st 'env-sky () @ () () w (w 1)) (peep st 'sc () @ () () c (peep c 'sky ())))
   L (map (d \ sqrt (dot d d) @ l (max l 1e-9)) D) (at j) (gem-tray [#D] (map (i \ 1.0 * D i j / L i) ^(#D)))
   c (? (!(tablet? s)) (map (_ \ [1.0 1.0]) D)
        (sky-through {'sun [0.0 1.0 0.0] 'turn [[1.0 0.0 0.0] [0.0 1.0 0.0] [0.0 0.0 1.0]]} (s 'wx) (at 0) (at 1) (at 2) (st 'px) (st 'pz) (s 'sim + st 'mt)
         @ q (map (i \ [(1.0 * q 0 i) (1.0 * q 1 i)]) ^(#D))))
   (one ? (c 0) c))
 (moon-sun st bs ev) (: ml (st 'lvl 'moonlight) e [(st 'px) (st 'py) (st 'pz)] md (ev = () ? (ml 'd) (ev 2))
   (sn x) (moon-snap * floor (x / moon-snap + 0.5)) c (mesh-sun-snap {'sun md} [(sn (e 0)) (sn (e 1)) (sn (e 2))] moon-half moon-n)
   sv (mesh-sun-view {'sun md} c moon-half moon-deep) was (peep st 'moonmap ())
   land (? (tablet? was && was 'at = c && peep was 'd md = md) (was 'map)
           (: cs (filter (q \ tablet? (peep q 'pk ())) (st 'sc 'chunks))
              bs (map (q \ moon-lit q 1 () 0) cs) m (mesh-sun-map sv [(map (b \ b 0) bs) (map (b \ b 1) bs)] moon-n)
              (pin st 'moonmap {'at c 'd md 'map m}, m)))
   ; ..the place in the moon's view taken back to the world's: the view's rows A, its inverse's I
   A (map (i \ map (j \ sv (4 * i + j)) ^4) ^3) (ax i) (cross (A ((i + 1) % 3)) (A ((i + 2) % 3)))
   det (dot (A 0) (ax 0)) I (map (k \ map (j \ ax j k / det) ^3) ^3) (back k) (I k + [-(dot (I k) (map (j \ A j 3) ^3))])
   (seen p) (map (i \ dot (A i) p + A i 3) ^3)
   ; ..the pool as x and z off its middle over its reach
   ml (moving-lights st) po (ml @ () () l (pool-of st <l)) pf (ml @ () 1.0 l (1.0 * peep <l 'fade 1.0))
   spot (? (two? po)
           (: r (po 3 / 1.25) S [(po 0) (po 2)] X (back 0) Z (back 2)
              (cats [[pf] (map (j \ X j / r) ^3) [((X 3 - S 0) / r)] (map (j \ Z j / r) ^3) [((Z 3 - S 1) / r)]]))
           (map (_ \ 0.0) ^9))
   ; ..up to four balls, each its middle and its reach across and deep
   bl (take 4 bs)
   [sv land (moon-bias / moon-deep) moon-soft (mesh-sun-spread moon-half moon-deep moon-n) (cats [spot [#bl] (catmap (b \ seen (b 0) + [(b 1 / moon-half) (b 1 / moon-deep)]) bl)])])
 ; ..the land's height under x z, 0 where there is none; on a surface that wraps every l, v
 ; taken round to where it lies from 0, or to its copy nearest c
 (land-under st x z) (foldl (\ a q (a = () ? (land-y q x z) a)) () (filter (q \ q 'land != ()) (st 'sc 'brushes)) @ () 0.0 y y)
 (wrapped v l) (v - l * floor (v / l))
 (near-to v c l) (v + l * floor ((c - v) / l + 0.5))
 ; --- the frame: the rooms and doors lit by the lights as bright as they are now, then
 ;     what shines, then the glows; out as half blocks or kitty's pixels ---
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
 ; ..one new sky table a frame at most: past it, a coarser one
 (world-pens st) (: _ (air-room 1) (world-pens0 st))
 ; ..the level's first frame drawn while it loads and thrown away, past any shot and on the cpu
 ; so no window sees it: what a first frame makes and keeps (chunks, screens, lamps' light)
 ; made under the loading screen, not in the frame after the shot; then on a gpu once more,
 ; taken at once and not shown, so what it is sent first (buffers, textures, lamps) goes
 ; under the loading screen too. the memo spent, as a kept scene's is, so a reading again
 ; outside the editor makes its scene anew; then a major, so the next is sized by what is
 ; left and not due a second into play
 (world-warm st) (: g (peep st 'gpu ()) c (peep st 'cut ())
   (view-busy (loader st) (_ \ (pins st 'gpu 'off 'cut (), world-pens st,
                                (tablet? g ? (: p (peep g 'pipe 0) (pins st 'gpu g, pin g 'pipe 0, world-pens st, pin g 'pipe p))),
                                pin (st 'sc) 'memo {'n 0 'made 1 'size 0}, please 1)),
    pins st 'gpu g 'cut c))
 (world-pens0 st) (: sh (st 'cut @ () () c <c) _ (atom? sh && roller? st ? (surf-wrap! (cam! st)) st)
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
   ds (st 'doors) ks (world-ks sc (st 'mt) ds (peep st 'sig {}))
   hb (tablet? sh ? [0.0 0.0 0.0 0.0] (mesh-sway st (gesture-body st) fov w))
   e (tablet? sh ? [(sh 'at 0) (sh 'at 1 + eye-h) (sh 'at 2)] [(st 'px + hb 1 * cos (st 'th)) (st 'py + walk-dip st (body 0) + hb 0) (st 'pz - hb 1 * sin (st 'th))])
   th (tablet? sh ? (sh 'deg * pi / 180.0) (st 'th)) ph (tablet? sh ? (sh 'pitch * pi / 180.0) (st 'ph + hb 2))
   ; ..under a sky, the sky where nothing is drawn; out in a street, seen further, its haze
   ; for fog
   ; ..or the level's mist, its colour as the frame's tone will show it
   ev (env-at st)
   ms (peep lv 'mist () @ m (tablet? m && ev != () && two? (ev 0) ? {'c (ev 0) 'near (m 'near) 'far (m 'far)} m)) (untone x) (-255.0 / gain * log (1.0 - min 0.99 x))
   esk (env-of st @ () () q (tablet? q ? (peep q 'sky ()) ()))
   ; ..its veil laid over the frame's sky pixels, the sky kept under it, but on a gpu
   vf (tablet? esk && !(tablet? (peep st 'gpu ())) ? (peep esk 'veil 0.0) 0.0)
   esk' (vf > 0.0 ? (pin (foldl (\ t k (pin t k (esk k))) {} (keys esk)) 'veil 0.0) esk)
   sk (sky-here (sc 'surf) (tablet? esk ? (env-sky st lv (sc 'surf) esk' (tablet? ms ? (ms 'c) ())) (sc 'sky)) e) sim (tablet? sk ? (sk 'sim + st 'mt) 0.0)
   (in? lo hi) !(any (k \ e k <= lo k || hi k + 0.1 <= e k) ^3)
   ; ..or above everything the level builds, nothing over the eye
   out (cam? && peep sh 'out 0 = 1 || tablet? esk || tablet? sk && all (b \ b 'hi 1 <= e 1) (sc 'brushes) || tablet? sk && any (b \ in? (b 0) (b 1)) (sc 'open)
        && !(tablet? (sc 'surf) && any (b \ b 'air = 1 && !(peep b 'open 0) && b 'land = () && in? (b 'lo) (b 'hi)) (sc 'brushes)))
   ; ..on a surface, the eye's view laid there, and the sky seen as from the level's own; out
   ; in the open seen further the higher the eye is over the lowest open floor, its haze
   ; starting a third of the way
   sf (sc 'surf) gh (max 0.0 (e 1 - foldl (\ a b (min a (b 0 1))) 1e9 (sc 'open)))
   fr (tablet? sf ? 300.0 (out ? (150.0 + 2.5 * gh) 60.0))
   vl (mesh-eye w h e th ph (tablet? sh ? (peep sh 'ro 0.0) (peep st 'ro 0.0 + hb 3)) (cam? ? (peep sh 'fov fov) fov) 0.05 fr) v (tablet? sf ? (bent-view sf vl) vl)
   _ (!cam? && tablet? (mesh-gpu st) ? (pin v 'gpu (st 'gpu)))
   fog (? (tablet? ms) [(untone (ms 'c 0)) (untone (ms 'c 1)) (untone (ms 'c 2)) (ms 'near) (ms 'far)]
          out (: hz (mesh-haze vl (sk 'lt) (sk 'wx) sim) [(sk 'k * hz 0) (sk 'k * hz 1) (sk 'k * hz 2) (tablet? sf ? 90.0 (fr / 3.0)) fr])
          [0.0 0.0 0.0 30.0 60.0])
   ; ..the sky asked about every sky-k pixels a 160 across, or a kitty column, however shown
   sk0 (tablet? sk ? (mesh-sky (sk 'ss) (sk 'lt) (sk 'wx) e sim (st 'mt) (max k (w // 160) @ 1 (tablet? (st 'win) ? sky-k 1) q (sky-k * q)) (cam? ? (sh 'memo) (mesh-sky-memo st))) 0)
   ; ..on a surface the gpu's part kept: a sky asked a pixel at a time by the level's own view,
   ;   or, where the surface does not turn the view there, its mesh with its eye where the gpu's
   ;   camera stands; else the cpu's grid
   flat (all (k \ v k = vl k) ['r 'u 'f])
   (gk3 q) (? (#q > 5 && two? (q 5)) q (flat && two? q && #q > 4) (take 4 q + [(v 'e)] + drop 5 q) ())
   sky1 (? (!(tablet? sf) || charm? sk0) sk0
           (two? sk0) [(_ \ <sk0 vl) (\ _ f B (sk0 1 vl f B))
                       + (#sk0 > 2 ? [[(_ \ gk3 (sk0 2 0 vl)) (\ _ g (sk0 2 1 vl g)) (_ \ sk0 2 2 vl)]] [])]
           (\ _ S (sk0 vl S)))
   (b8 x) (int (255.0 * x + 0.5)) vw (vf > 0.0 && tablet? ms ? (b8 (ms 'c 0) * 65536 + b8 (ms 'c 1) * 256 + b8 (ms 'c 2)) 0)
   (veiled s) (: (ch k) (int ((1.0 - vf) * (s >> k & 255) + vf * (vw >> k & 255) + 0.5)) ((ch 16 << 16) | (ch 8 << 8) | ch 0))
   sky (? (vf <= 0.0 || !(tablet? ms)) sky1 (charm? sky1) (veiled sky1)
          (two? sky1) [(sky1 0) (\ v f B (: S (iota (f < 0)) g ((sky1 1) v f B) (#S @ 0 g (pin g S (veiled (g S))))))]
          (\ v S (veiled (sky1 v S))))
   ; ..indoors the sky only up through an open top, and elsewhere the dark: past what is
   ; drawn, or a crack between two surfaces. on a surface a ray climbs off it as the ground
   ; bends away under it, half the bend over the way gone squared
   kb (tablet? sf ? (sf 'bend (e 0) (e 1) (e 2)) [0.0 0.0]) pr (tablet? sf ? (sf 'per (e 0) (e 1) (e 2)) [1.0 1.0])
   (shut S) (iota (up-through S = 0))
   (up-through S) (: d (mesh-dirs vl S) a (0.5 * (kb 0 * d 0 * d 0 + kb 1 * d 2 * d 2))
     (on b) (: c (b 1 1 - e 1) q (2 (d 1) + 4.0 * a * c) g (d 1 + sqrt (max q 0.0)) up ((q >= 0.0) * (g > 1e-6))
              t (2.0 * c / max g 1e-6) x (e 0 + t * pr 0 * d 0) z (e 2 + t * pr 1 * d 2)
              (up * (b 0 0 <= x) * (x <= b 1 0) * (b 0 2 <= z) * (z <= b 1 2)))
     (foldl (\ m b (max m (on b))) (d 1 * 0) (sc 'open)))
   ; ..on a gpu asking the sky a pixel at a time, the same up to open-n open tops, kept after
   ; its numbers: the eye's height, the bend, the stretch, how many, each top's x z ends and
   ; height; the stars only those up through one
   open-n 16 ob (sc 'open)
   (opened q) (? (!(two? q)) q
     (: m ([1.0 (e 1) (kb 0) (kb 1) (pr 0) (pr 1) (1.0 * #ob) 0.0] + catmap (b \ [(b 0 0) (b 0 2) (b 1 0) (b 1 2) (b 1 1) 0.0 0.0 0.0]) ob)
        (take 5 q + [([(q 5 0 + m)] + drop 1 (q 5))])))
   gs (two? sky && #sky > 2 && #ob <= open-n ? (sky 2) ())
   _ (!out && two? gs ? (pin vl 'sky-ok up-through) 0)
   bare (? (tablet? ms && !(tablet? esk)) (b8 (ms 'c 0) * 65536 + b8 (ms 'c 1) * 256 + b8 (ms 'c 2))
           (out || charm? sky) sky
           (two? sky) ([(sky 0) (\ v f B (: g ((sky 1) v f B) S (iota (f < 0)) (pin g (peep S (shut S) 0) 0)))]
                       + (two? gs ? [[(v \ opened (gs 0 v)) (gs 1) (gs 2)]] []))
           (\ v S (pin (sky v S) (shut S) 0)))
   dk (map ks (sc 'dyn))
   (relit pk l) (mesh-lamps! pk (l 'base) (l 'chs) dk 1.0) (relight c) (relit (c 'pk) (c 'lit))
   ; ..the chunks whose ball is on the inside of each plane of the view, nearest first
   cam (v 'cam) (row i) (map (j \ cam (4 * i + j)) ^4)
   pls (map (q \ (: a (row (q 0)) b (row 3) s (q 1) n (map (j \ b j + s * a j) ^4) (: s (1.0 / sqrt (sq (n 0) + sq (n 1) + sq (n 2))) (map (x \ s * x) n))))
            [[0 1.0] [0 -1.0] [1 1.0] [1 -1.0] [2 1.0] [2 -1.0]])
   (seen? c) (: m (c 'mid) r -(c 'rad) !(any (n \ n 0 * m 0 + n 1 * m 1 + n 2 * m 2 + n 3 < r) pls))
   ; ..a feed's ball laid where the scene is
   (fseen? q) (seen? (tablet? sf ? {'mid (sf 'at (q 'mid 0) (q 'mid 1) (q 'mid 2)) 'rad (q 'rad)} q))
   _ (tablet? (peep v 'gpu ()) ? (pin (v 'gpu) 'read (any (q \ q 'eye = 1 && fseen? q) (sc 'feeds) ? 1 0)))
   _ (cam? ? 0 (each (filter (q \ q 'cams = 1 && screen-on? st q && fseen? q) (sc 'feeds))
                     (q \ each (filter (w \ w 'pov != 'eye) (views-due (q 'live))) (cam-shot! st q))))
   (far c) (net (map (k \ sq (c 'mid k - v 'e k)) ^3))
   cks (sc 'chunks) hid ((tablet? sf && e 1 < peep sf 'cut -1e9) || deep-hid? sc (cam? ? e [(st 'px) (st 'py) (st 'pz)]))
   cs (cells-seen sc v e) (cut? i) (tablet? cs && peep cs i 0 = 0)
   ; ..what relit or shine-at keep on a mesh, named for the gpu by the mesh and what it was
   ; made of: they write it again only as that changes
   ; ..under a moonlight, what it lights shadowed by what stands between: the frame's batches
   ;   eleven a vertex, the land's and the roller's with the moon's light apart
   sm (tablet? (peep lv 'moonlight ()))
   gk (!cam? && tablet? (st 'gpu)) (named pk b x) (gk ? [(b 0) (b 1) [(gpu-name st pk) x]] b)
   ; ..and one relit, by the ks of the lamps that reach it: a far lamp's breath sends it not
   (lit-named pk b) (named pk b (mesh-lit-ks pk dk))
   ; ..on the gpu, one its lamps reach laid once with them out and their light by them, which
   ; the gpu adds as strong as they are, once relit so it knows them
   ; ..and the sun's own of it, which the gpu shades by its clouds
   (sunof c) (gk && st 'gpu 'g != () && two? (peep (c 'lit) 'sun ()) ? (mesh-sun-slots (c 'pk) (c 'lit 'sun) 1.0) ())
   (hall-of c) (slotted c (sunof c))
   (slotted c su) (: pk (c 'pk) sl (gk && st 'gpu 'g != () && #dk <= 128 && tablet? (peep pk 'live ()) ? (mesh-lamp-slots pk) ())
     (two? sl ? [(sl 0) (pk 'tris) [(gpu-name st pk) 'slots] [(sl 2) (sl 1) su]] (: b (lit-named pk (relight c)) (tray? su && two? (b 2) ? [(b 0) (b 1) (b 2) [() () su]] b))))
   ; ..and on a gpu that keeps a scene, each laid in it once the cells first let it be seen,
   ; marked down while they do not; but one lit here frame by frame, which it sees and lays
   ; with the rest; and with them each light's shines and glows at full strength, which it
   ; takes as strong as the light
   sg (gk && !sm && st 'gpu 'g != () && #dk <= 128 && #ks <= 1024)
   mo (sg && !(tablet? sf))
   (kept? c) (: pk (c 'pk) lv (peep pk 'live () @ () (: _ (relight c) (pk 'live)) l l)
               (atom? (lv 'r) || two? (mesh-lamp-slots pk)))
   can (filter (i \ !(hid && cks i 'deep) && !(cut? i)) ^#cks)
   ; ..every chunk lit at the first frame, so none waits to be when it comes into view
   _ (cam? || peep sc 'warm 0 ? 0 (each cks (c \ (sg ? (kept? c) (relight c))), pin sc 'warm 1))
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
   (moon-named c) (: kp (moon-kept? (c 'pk) ev) b (moon-lit c 1 ev 1) (gk && kp ? [(b 0) (b 1) [(gpu-name st (c 'pk)) (ev = () ? 'moon ['moon ev]) 11]] b))
   hall (map (q \ sm ? (moon-named (cks (q 1))) (hall-of (cks (q 1))))
             (sort (map (i \ [(far (cks i)) i]) (filter (i \ !(peep ht i 0) && seen? (cks i)) can))))
   ; ..each door slid open along its wall into the wall's thickness, or one opened by hand
   ; swung on its hinge, its light the shut door's and the open's, mixed as it swings
   lf (leaves lv)
   (hinged b pk d i) (: s (door-leaf st i) L (filter (L \ L 'door = i) lf @ () () l <l) an (leaf-an s) e (s 'end)
     (e = 0.0 ? b (: t (an / e) o (sc 'doors-swung i (e < 0.0 ? 0 1)) ob (relit (o 0) (o 1)) c (iota (pk 'n) * 8 + 5)
                     v (foldl (\ v k (pin v (c + k) ((1.0 - t) * b 0 (c + k) + t * ob 0 (c + k)))) (mesh-copy (b 0)) ^3)
                     (swing-about [v (b 1)] pk (L 'a 0) (L 'a 2) an ()))))
   (door i) (: pk (sc 'doors i) b (relit pk (sc 'doors-lit i)) d (lv 'doors i) A (d 'ax @ 'z 0 2)
              (d 'hand @ 1 (hinged b pk d i) (lit-shifted b pk A (ds i * (d 'w - 0.05)))))
   ; ..a glazed one with the glass, after what is seen through it
   (glazed? i) (lv 'doors i 'glass != ())
   doors (map door (filter (i \ !(glazed? i)) ^#(lv 'doors))) glazed (map door (filter glazed? ^#(lv 'doors)))
   ; ..each car where it has got to along its track, its door's leaves slid apart; none once gone
   (moved b pk k o) [(pin (mesh-copy (b 0)) (iota (pk 'n) * 8 + k) (pk 'cols k + o)) (b 1)]
   ; ..or on a gpu, off a surface, laid once by its name x and moved there by the gpu
   (shifted b pk k o x) (mo ? (named pk b x + [() (map (j \ j = k ? (1.0 * o) 0.0) ^3)]) (moved b pk k o))
   (lit-shifted b pk k o) (shifted b pk k o (mesh-lit-ks pk dk))
   (leaf c s j) (s 'o + (2 * j - 1) * s 'door * (0.5 * c 'dw - 0.05))
   cars (catmap (i \ (: c (lv 'cars i) s (st 'cars i) cs (sc 'cars i) k (c 'ax @ 'z 0 2) o (s 'o) (slid q o) (lit-shifted (relight q) (q 'pk) k o)
                         (s 'ph = 'gone ? ()
                            [(slid (cs 'body) o)] + map (j \ slid (cs 'door j) (leaf c s j)) ^2
                            + [(shifted (shine-at (cs 'bar) 3.0 'bar) (cs 'bar) k o 'bar)]
                            + (tablet? (cs 'props) ? [(slid (cs 'props) o)] ()))))
               ^#(lv 'cars))
   ; ..and its glass, drawn late
   cpanes (catmap (i \ (: c (lv 'cars i) s (st 'cars i) cs (sc 'cars i) (slid q o) (lit-shifted (relight q) (q 'pk) (c 'ax @ 'z 0 2) o)
                         (s 'ph = 'gone ? () ([(slid (cs 'pane) (s 'o))] + map (j \ slid (cs 'dpane j) (leaf c s j)) ^2))))
                  ^#(lv 'cars))
   ; ..what shines and glows, at each light's brightness; none where it is out
   (by key) (catmap (i \ catmap (q \ ((q 1 * ks i) @ 0.0 () b [(named (q 0) (shine-at (q 0) b key) [key b])])) (sc 'lights i key)) ^#ks)
   ; ..the cars and doors first, as near as anything is, so less behind them is lit for nothing
   glass (map (c \ slotted c ()) (sc 'panes))
   ; ..the sheets apart from the chunks, their texels drifting as they flow, on a gpu by it
   (drift x w) (x - w * floor (x / w))
   (sheet c) (: d (map (j \ drift (c 'flow j * st 'mt) (c 'wh j)) ^2)
     (? (gk && st 'gpu 'g != ()) (slotted c () @ b (b + (#b < 4 ? [()] ()) + [([0.0 0.0 0.0] + d)]))
        (: b (relight c) pk (c 'pk) ix (iota (pk 'n) * 8)
           (foldl (\ b j (c 'flow j @ 0.0 b [(pin (mesh-copy (b 0)) (ix + 3 + j) (pk 'cols (3 + j) + d j)) (b 1)])) b ^2))))
   sheets (map sheet
               (sc 'sheets))
   ; ..each ball where it is, made again only once it has moved
   ; ..each where the eye is nearest it, round a wrapping surface
   wf (sc 'surf)
   (seen-at p) (tablet? wf ? [(near-to (p 0) (st 'px) (wf 'lx)) (p 1) (near-to (p 2) (st 'pz) (wf 'lz))] p)
   ; ..and those a moving light reaches lit afresh by it
   mls (moving-lights st)
   (reaches? q r lp) (: d (c- (lp 'at 0) q) (sqrt (dot d d) < lp 'r + r && in-cone lp q > 0.0))
   (at-cone q lp) (pin (foldl (\ t k (pin t k (lp k))) {} (keys lp)) 'c (c* (in-cone lp q) (lp 'c)))
   bds (map (b \ (: q (seen-at (b 'p)) on (map (at-cone q) (filter (reaches? q (b 'r)) mls))
                     d (? (two? on) (pin b 'pk (), ball-pk sc b q on) (q != b 'p) (ball-pk sc b q ()) (tablet? (b 'pk)) (b 'pk) (: d (ball-pk sc b q ()) (pin b 'pk d, d)))
                     w (b 'kind = 'wisp)
                     [(? w (mesh-shine (d 'pk) (wisp-k st b)) sm (moon-lit d 0 ev 0) (relight d)) (w ? () [q (b 'r)])]))
            (st 'balls))
   balls (map (x \ x 0) bds) casts (filter two? (map (x \ x 1) bds))
   spins (catmap (i \ spin-at (lv 'spins i) (sc 'spins i) (st 'mt)) ^#(lv 'spins))
   ; ..the orbs, those drawn coarse apart at the coarsest's k, under the rest
   (orb i) (orb-at (lv 'orbs i) (sc 'orbs i) (st 'mt) @ q (peep (lv 'orbs i) 'glow 0 @ 1 (mesh-shine (q 0) 1.0) (relit (q 0) (q 1))))
   (ok i) (lv 'orbs i 'coarse) ois ^#(lv 'orbs)
   orbs (map orb (filter (i \ ok i = 1) ois)) cos' (map orb (filter (i \ ok i > 1) ois) @ l (tablet? sf ? (map (bent-tris sf) l) l)) ck (foldl (\ a i (max a (ok i))) 1 ois)
   ; ..a screen in sight where its ball is in the view and a chunk round it is seen, or no
   ;   chunk is round it
   (fck q) (peep q 'cks () @ () (: m (q 'mid) l (filter (i \ net (map (k \ sq (cks i 'mid k - m k)) ^3) <= sq (cks i 'rad)) ^#cks)
                                  (pin q 'cks [l], l))
                         l (l 0))
   (fin? q) (fseen? q && (fck q @ () 1 l (any (i \ !(cut? i)) l)))
   tx (cam? ? (sc 'texs) (fed st (sc 'texs) fin?))
   _ (two? cos' ? (pin v 'under (mesh-coarse v [(map (b \ b 0) cos') (map (b \ b 1) cos')] tx fog 8 gain ck)))
   ; ..a lift's platform where it has got to, each leaf of its gates swung out as far as it
   ; is open, its pad and tether
   lifts (catmap (i \ (: q (sc 'lifts i) s (st 'lifts i) c (lv 'lifts i) f (q 'fix) w (smooth (1.0 - s 'g))
                            ([(lit-shifted (relight q) (q 'pk) 1 (s 'o)) (relight f)]
                             + map (k \ (: l (q 'leaves k) (leaf-swung (relight l) (l 'pk) c (lift-leaves k) w (s 'o))))
                                   ^#lift-leaves)))
                    ^#(lv 'lifts))
   ; ..an iron fence's runs in sight, laid with the scene; a gate's leaf swung as far as it is open
   fences (map (c \ lit-named (c 'pk) (relight c)) (filter seen? (sc 'fences)))
   ; ..a vined tree's vines grown as far as they have since they began: by the gpu as it draws
   ;   them, its clock with their place, else here; once all have grown, as they stand
   vines (catmap (q \ (: T (st 'mt - vine-t st (q 'tree)) G (T < q 'end ? (q 'grow) ())
                         (T <= 0.0 ? () (: b (relight q)
                                          [(? gk ((named (q 'pk) b (mesh-lit-ks (q 'pk) dk)) + [() [0.0 0.0 0.0 0.0 0.0 T] G])
                                              (tray? G) [(mesh-grown (b 0) 8 G T) (b 1)]
                                              b)]))))
                    (filter seen? (sc 'vines)))
   tears (tears-of st @ () () b [b]) _ (pin st 'eye-ru [(v 'r) (v 'u)]) fs (feats-frame st)
   gates (catmap (j \ (: L (lf j) (L 'gate @ () () i (: q (sc 'gates i) [(swing-about (relight q) (q 'pk) (L 'a 0) (L 'a 2) (leaf-an (st 'leaves j)) ())])))) ^#lf)
   ; ..what moves laid on a surface frame by frame, what stands laid with the scene
   (bd l) (tablet? sf ? (map (bent-tris sf) l) l)
   pre (bd orbs + bd balls + bd cars + bd lifts + bd gates + bd tears + fences + vines + bd doors)
   sp (bd spins) gz (bd glazed) cp (bd cpanes)
   all (pre + hall + sheets + (sg ? () (by 'shine)) + sp + glass + gz + cp + (sg ? () (by 'glow))
        + bd (fs + pools-of st mls) + bd (strings-at st))
   ; ..glows met by what is behind them over so many metres, as the level would have it
   _ (peep lv 'glows-soft () != () ? (pin v 'soft (lv 'glows-soft)) 0)
   ; ..the frame kept for a feed's next
   fw (sm ? (map (b \ wide? b ? b (widen b)) all) all) fv (map (b \ b 0) fw) ft (map (b \ b 1) fw)
   _ (pin v 'grows (map (b \ #b > 5 ? (b 5) ()) fw))
   _ (gk ? (pins v 'keys (map (b \ #b > 2 ? (gkey (b 2)) ()) fw) 'lamps (map (b \ #b > 3 ? (b 3) ()) fw) 'dks dk 'offs (map (b \ #b > 4 ? (b 4) ()) fw)
                 'scene (sg ? {'key [#held (gpu-name st (cks 0 'pk))] 'make scene 'vis vis 'kb ks
                               'at [(#pre + #hall) (#pre + #hall + #sheets + #sp + #glass + #gz + #cp)]}
                             ())) 0)
   (mesh-frame v (sm ? [fv ft (moon-sun st casts ev)] [fv ft]) tx fog (atom? sheets ? 8 136) (tablet? sf && out && !(tablet? esk) ? (gain * sk 'k) gain) bare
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
   st (world-size (movers! {'px (s 'at 0) 'pz (s 'at 1) 'py (s 'y + eye-h) 'th (s 'deg * pi / 180.0) 'ph (s 'pitch * pi / 180.0) 't 0 'mt 0.0 'gt 0.0
                   'lvl lv 'sc sc 'load ld 'dir dir 'loop (two? (lv 'decks) ? (loop-new ()) ()) 'cut () 'ct 0.0 'deep 0 'kitty 0 'kp 1
                   'done 0 'msg () 'msg-t 0.0 'err 0} lv sc ())
                  w (h // 2))
   ; ..a level with a code screen finds love's files now, while it is still loading
   _ (any (q \ any (v \ v 'k = 'code) (q 'live)) (sc 'feeds) && code-files st) st)
 (world-size st w r) (mesh-size st w r)
 ; ..a car's state: 'ph waiting, its door opening, shutting, held shut, going and gone; 't the
 ; seconds in it, 'door how open, 'o how far along its track, 'v how fast
 (cars-new lv) (map (_ \ {'ph 'wait 't 0.0 'door 0.0 'o 0.0 'v 0.0}) (lv 'cars))
 ; ..st's doors, cars, lifts, leaves and loose things for lv and its scene sc, each kind as it
 ; was in was while lv has as many of it
 (movers! st lv sc was) (: (kept k f) (: x (f lv) (tablet? was && #(peep was k ()) = #x ? (was k) x))
   bl (kept 'balls (lv \ balls-new lv sc))
   _ (each bl (b \ pins b 'pk () 'r (b 'kind @ 'plush (sc 'plushes (b 'i) 'r) (b 'r))))
   (pins st 'doors (kept 'doors (lv \ map (_ \ 0.0) (lv 'doors))) 'cars (kept 'cars cars-new) 'lifts (kept 'lifts lifts-new) 'leaves (kept 'leaves leaves-new) 'balls bl))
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
  (world-free? st x z) (: c (caught st x z) n <c
   (n = 0 || (n < 50 && (: h (caught st (st 'px) (st 'pz))
                            (n < <h || n = <h && (x - st 'px) * h 1 + (z - st 'pz) * h 2 < 0.0)))))
 ; ..how much of a body at x z is in the way: its points, 50 more for its middle, 99 a shut door;
 ; and the way to those caught, summed
 (caught st x z) (: r body-r lv (st 'lvl) bs (near-bs st x z) cs (lv 'cars)
   pts ([x z] . walk-ring x z r)
   (shut? i) (: d (lv 'doors i) al (d 'ax @ 'z x z) ac (d 'ax @ 'z z x)
     (d 'hand != 1 && st 'doors i < 0.85 && mag (al - d 'c) < 0.5 * d 'w + r && d 'a - r < ac && ac < d 'b + r))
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
   ; ..a fence's runs, a leaf on its hinge where it hangs, a headstone: lines in the plan a body
   ; keeps a hand from, from their foot to their top
   ws (walls-near st x z) (wall? q) (any (s \ s 5 < fl + 1.7 && fl < s 4 && seg-gap s q < 0.13) ws)
   (bad q) (!(air q) || pane? q || trunk? q || lift? q || wall? q)
   bs2 (filter bad >pts)
   [(any shut? ^#(lv 'doors) ? 99 (#bs2 + (bad <pts ? 50 0)))
    (foldl (\ a q (a + q 0 - x)) 0.0 bs2) (foldl (\ a q (a + q 1 - z)) 0.0 bs2)])
 (walls-of st) (: lv (st 'lvl)
   (runs f) (: p (f 'pts) (map (i \ (: a (p i) b (p (i + 1)) [(a 0) (a 2) (b 0) (b 2) (max (a 1) (b 1) + f 'h) (min (a 1) (b 1) - 0.2)])) ^(#p - 1)))
   (stone g) (: a (g 'deg * pi / 180.0) c (0.19 * cos a) s (0.19 * sin a) p (g 'at) [(p 0 - c) (p 2 + s) (p 0 + c) (p 2 - s) (p 1 + 0.38) (p 1 - 0.1)])
   (catmap runs (lv 'fences) + map stone (lv 'graves) + leaf-segs st))
 (walls-near st x z) (filter (s \ min (s 0) (s 2) - 1.0 < x && x < max (s 0) (s 2) + 1.0 && min (s 1) (s 3) - 1.0 < z && z < max (s 1) (s 3) + 1.0) (walls-of st))
 ; ..how far q [x z] is from the line s, between its ends
 (seg-gap s q) (: dx (s 2 - s 0) dz (s 3 - s 1) k (max 0.0 (min 1.0 (((q 0 - s 0) * dx + (q 1 - s 1) * dz) / max 1e-9 (2 dx + 2 dz))))
   (sqrt (sq (q 0 - s 0 - k * dx) + sq (q 1 - s 1 - k * dz))))
 (put! st x z) (walk-slide st x z world-free?)
 ; ..the mouse's motion, as far as a pixel turns
 mouse-k 0.0025
 (world-look st dx dy) (two? (st 'cut) || peep st 'eye 'walk != 'walk ? st (walk-look st dx dy {'mouse mouse-k 'up 1.3 'down -1.2}))
 ; ..the world's own keys, over view's
 world-binds {101 'tap 112 'where 119 'forward 87 'sprint 75 'sprint 115 'back 97 'strafe-left 100 'strafe-right 32 'jump 13 'choose 10 'choose 49 'weep 50 'leave
              83 'sprint-back 74 'sprint-back 65 'sprint-left 68 'sprint-right 72 'turn-left 76 'turn-right 85 'look-up 78 'look-down}
 ; ..each action as far as the time since the last frame, 'dt, carries it; a step is a
 ; way to go, summed for the frame's walk. any key during the shots skips them
 (world-step st a) (: dt (peep st 'dt (1.0 / fps)) fly (flying? st)
   (up u) (pin st 'mu (peep st 'mu 0 + u))
   (? (two? (st 'cut)) (cue st) (charm? (st 'dlg)) (grave-key st a) (peep st 'eye 'walk != 'walk) (kneeling-key st a)
      (fly && a = 'jump) (up 1)
      (mover (st 'lvl) 'press st a @ ()
        (a @ 'sink (fly ? (up -1) st)
             'tap (tap! st)
             x (walk-key st a {'turn (turn-v * dt) 'walk (walk-v * dt) 'tilt (tilt-v * dt) 'up 1.3 'down -1.2} put!
                @ () (a @ 'where (pin st 'pos (1 - peep st 'pos 0)) st)
                  s s))
        s s)))
 ; ..stopped going past a void's edge it rings there, and not again for a moment; in the air
 ; the way into the wall turns back out of it, kick-e as fast and a hop up, dying away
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
         (st 'mt - peep st 'ward-at -9.0 > ward-t ? (pin (cry st "ward" [(st 'px) (st 'pz)]) 'ward-at (st 'mt)) st))))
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
   (pins st 'mf 0 'ms 0 'mu 0 'vx 0.0 'vz 0.0 'fv 0.0))
 ; a frame's motion: the shots in turn, each for its seconds, and nothing else moving till
 ; they are done; the frame of the cut already the level's
 (world-move st) (: cut (st 'cut) dt (peep st 'dt (1.0 / fps)) ct (peep st 'ct 0.0 + dt)
   (? (atom? cut) (falls! (feats-step (play-steps st))) (ct < <cut 'secs) (pin st 'ct ct)
      (atom? >cut) (play-steps (cue st)) (pins st 'cut >cut 'ct 0.0)))
 ; ..a slow frame moved in steps no longer than a twenty-fifth
 step-dt 0.04
 (play-steps st) (walk-substeps st step-dt (1.0 / fps) play-move)
 ; ..the shots done: a waiting car's door opens on the cut, with its chime
 (cue st) (: _ (each (st 'cars) (s \ s 'ph = 'wait ? (pin s 't car-wait))) (pins st 'cut () 'ct 0.0))
 ; ..then the clock, each door toward open while the player is near it, or one opened by
 ; hand while it is, and the cars
 (play-move st) (: dt (peep st 'dt (1.0 / fps)) rl (roller? st) fly (flying? st) up (walk-hoisting? st) kn (rl || peep st 'eye 'walk != 'walk)
   _ (fly || up || kn ? st (climb! st dt))
   _ (fly || up || kn || peep st 'cling 0 = 1 ? (pin st 'hv [0.0 0.0]))
   _ (? rl (roll! st dt) kn (kneel-play st dt) fly (fly! st dt) up (walk-pull-up st dt (body 0)) (walk-move st dt (body 0))) _ (rl ? st (surf-wrap! st)) _ (fly || kn ? st (pocket-cross! st)) lv (st 'lvl) x (st 'px) z (st 'pz)
   (go i) (: d (lv 'doors i) o (st 'doors i) p (P (d 'ax) (d 'c) 0.0 (0.5 * (d 'a + d 'b)))
             want (sq (p 0 - x) + sq (p 2 - z) < sq door-near ? 1.0 0.0)
             (d 'hand @ 1 (door-leaf st i 'g) (want < o ? (max want (o - door-v * dt)) (min want (o + door-v * dt)))))
   _ (self-swing! st) _ (leaves-step! st dt)
   _ (pins st 'mt (st 'mt + dt) 'doors (map go ^#(lv 'doors)))
   _ (pins st 'held 0 'aloft 0) _ (fly || rl ? st (feats-carry st dt))
   _ (foldl (\ st i (lift-step st (lv 'lifts i) (st 'lifts i) dt)) st ^#(lv 'lifts))
   _ (drops! st dt)
   _ (resolve! st) _ (loop-signals! st)
   _ (fly || kn ? st (lift-ride st))
   _ (fly || kn || walk-hoisting? st || peep st 'cling 0 = 1 || riding? st ? st (walk-ground st dt (body 0)))
   ; ..the strides on foot, the eye swayed by them, and a foot down sounding as the floor does
   _ (: on !(fly || kn || !(walk-afoot? st) || peep st 'cling 0 = 1 || peep st 'aloft 0 = 1)
        _ (walk-pace st dt on (body 0)) _ (gesture-sway st dt (st 'gv) (walk-run? st)) (mix-footfall st (st \ show (feel-under st))))
   _ (wake-moved! st)
   _ (each (st 'balls) (b \ ball-step st b dt))
   _ (rl ? (surf-wrap! (cam! st)) st)
   _ (feats-move st dt)
   (foldl (\ st i (car-step st (lv 'cars i) (st 'cars i) dt)) st ^#(lv 'cars)))
 ; ..a roller's: the ball pushed level at its top the way the eye faces, the force through its
 ; middle and its torque about it, no harder than roller-w watts at the speed it goes that
 ; way; and the eye drawn after it, cam-d behind on its line. the air and the watts hold a
 ; roller of radius 0.35 to some 7 metres a second on the flat
 cam-up 0.5                      ; how far over the land under it the eye keeps
 roller-m 3.8 roller-w 37.0 roller-e 0.15 roller-roll 0.1 cam-d 3.2
 (roller? st) (tablet? (peep (st 'lvl) 'roller ()))
 ; ..what moves the body, by the level: the actions it takes, those held to repeat, and a
 ; press of one, () for any other. the rolling ball takes the walk's ways but sprints
 (mover lv) (? (lv 'roller = ()) {'acts walk-acts 'held walk-held 'press (\ st a (walk-press st a (body 0)))}
              (: ms (filter (m \ m 3 = 0) walk-moves) hs (map (m \ m 0) ms) {'acts hs 'held hs 'press (\ st a (walk-push st a ms))}))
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
 fall-g 9.8                               ; the pull where a level says none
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
 ; ..what the floor under the feet is: the brush the way down meets, its floor's texture's feel
 (feel-under st) (: bs (column-at st (st 'px) (st 'pz)) fl (st 'py - eye-h) h (brush-ray bs [(st 'px) (fl + 0.05) (st 'pz)] [0.0 -1.0 0.0])
   e (tablet? h ? (foldl (\ a e (e 0 @ 'floor e a)) () (bs (h 'b) 'skin)) ()) nm (two? e ? (e 1) 'floor)
   (foldl (\ a t (t 'name = nm ? (peep t 'feel 'hard) a)) 'hard (st 'lvl 'textures)))
 (land-cry st s) ("land " + show (feel-under st) + " " + show (? (s < 5.5) 0 (s < 10.0) 1 2))
 ; the body on its feet (walk.l's), over the brushes: made each ask, so none is kept
 (body _) (walk-body {'walk-v walk-v 'run-k run-k 'eye-h eye-h 'body-r body-r
                 'at (\ st x z [(column-at st x z) x z]) 'floor (\ p fl (floor-at (p 0) (p 1) (p 2) fl))
                 'landing (\ p a n (landing (p 0) (p 1) (p 2) a n)) 'head? (\ p y (brush-medium (p 0) [(p 1) y (p 2)] != 1))
                 'free world-free? 'put put! 'grav (\ st y (grav-at (st 'lvl) y))
                 'surf surf-step 'surfed? (st \ tablet? (st 'sc 'surf)) 'kick kick 'ward ward!
                 'thump (\ st s (cry st (land-cry st s) ()))
                 'pinned? (st \ peep st 'held 0 = 1 || any (c \ car-track? c (st 'px) (st 'pz)) (st 'lvl 'cars))})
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
   (cry st "click" [(q 0) (q 2)]))
 (pluck! st e) (pin st 'plucks (peep st 'plucks () + [e]))
 ; ..a brazier no wisp holds the eye's line meets within hold-reach, its number
 hold-reach 3.0
 (brazier-at st) (: bs (st 'lvl 'braziers) taken (map (w \ peep w 'in ()) (st 'balls))
   (on? q p) (: dx (p 0 - q 0) dz (p 2 - q 2) (2 dx + 2 dz < 0.36 && q 1 - 0.1 < p 1 && p 1 < q 1 + bowl-h + 0.6))
   (looked-at st #bs hold-reach (i \ elem i taken ? () (on? (bs i)))))
 (ball-loose st b dt) (: p (b 'p) r (b 'r) fl (st 'py - eye-h) dx (p 0 - st 'px) dz (p 2 - st 'pz) d (sqrt (2 dx + 2 dz))
   kick (!(roller? st) && b 'kind != 'wisp && d < body-r + r && p 1 - r < fl + 0.5 && st 'mt - b 'kt > 0.25)
   _ (? kick (: th (st 'th) n (d > 0.001 ? [(dx / d) (dz / d)] [(sin th) (cos th)])
                k (ball-kick + 1.3 * max 0.0 (peep st 'vx 0.0 * n 0 + peep st 'vz 0.0 * n 1))
                (pins b 'v [(k * n 0) (1.0 + 0.3 * k) (k * n 1)] 'kt (st 'mt) 'rest 0,
                 (b 'kind @ 'ball (cry st "bounce" [(p 0) (p 2)]) st))))
   (b 'rest @ 1 st (ball-tumble st b dt)))
 ; ..a ball or a plush in hand: the left button takes the one looked at within reach; held, pressed it
 ; winds a throw, half a second to the hardest, and let go it flies; the right button lets
 ; it fall where it is
 hand-reach 2.2 throw-lo 3.0 throw-hi 11.0 wind-t 0.5
 ; ..a leaf the eye's line meets within reach, or passes just over, its number among them all
 (leaf-at st k) (: ls (leaves (st 'lvl)) ss (leaf-segs st)
   (looked-at st #ls hand-reach (j \ peep (ls j) k () = () ? () (: s (ss j) (p \ s 5 <= p 1 && p 1 <= s 4 + 0.2 && seg-gap s [(p 0) (p 2)] < 0.12)))))
 ; ..tapped: shut, swung open to the end away from the eye; else shut again the way it came
 (swing-end st L s) (: a (L 'a) b (L 'b) side ((st 'px - a 0) * (b 2 - a 2) - (st 'pz - a 2) * (b 0 - a 0))
   (? (s 'g > 0.0) (s 'end) (L 'hi = 0.0) (L 'lo) (L 'lo = 0.0) (L 'hi) (side > 0.0) (L 'lo) (L 'hi)))
 ; ..or one that swings by itself: open, away from the player, while they are near it, shut once not
 (self-swing! st) (: lv (st 'lvl) ls (leaves lv) x (st 'px) z (st 'pz)
   (each ^#ls (j \ (: L (ls j) i (peep L 'door ()) s (st 'leaves j)
                     (? (i = () || lv 'doors i 'self != 1) st
                        (: d (lv 'doors i) p (P (d 'ax) (d 'c) 0.0 (0.5 * (d 'a + d 'b))) near (sq (p 0 - x) + sq (p 2 - z) < sq door-near)
                           (? (near && s 'want = 0) (pins s 'want 1 'end (swing-end st L s)) (!near && s 'want = 1) (pin s 'want 0) st)))))))
 (swing! st j) (: L (leaves (st 'lvl) j) s (st 'leaves j) a (L 'a) e (swing-end st L s)
   _ (pins s 'want (1 - s 'want) 'end e)
   (L 'door = () ? st (cry st "thud" [(a 0) (a 2)])))
 ; ..what a tap does; () where it meets none
 (touch st) (? (charm? (st 'dlg)) (pick! st (st 'dlg)) (peep st 'eye 'walk != 'walk) st (touch-at st))
 ; ..what a tap can use, first found first: [the level's things, the one looked at, its use]
 (taps _) [['doors (st \ leaf-at st 'door) swing!] ['decks deck-at (\ st _ (play! st))] ['gates (st \ leaf-at st 'gate) swing!]
           ['graves grave-at kneel!] ['sleeps sleep-at sleep!] ['switches flip-at flip!]]
 ; ..whether a level has anything a tap uses, or takes in hand
 (taps? lv) (any (k \ two? (peep lv k ())) (map (t \ t 0) (taps 0) + ['balls 'wisps 'plushes]))
 (touch-at st) (: (try l) (l @ () () (t . r) (t 1 st @ () (try r) i (t 2 st i))) (try (taps 0)))
 ; ..a deck the eye's line meets within reach; tapped, the loop begun afresh, or stopped.
 ; the loop is made from a die cast by the clock as the level loads, so the tap waits on
 ; nothing
 (deck-at st) (: ds (st 'lvl 'decks) (in? b p) (all (k \ b 0 k - 0.03 <= p k && p k <= b 1 k + 0.03) ^3)
   (looked-at st #ds hand-reach (i \ in? (ds i)) @ () () i (ds i)))
 (play! st) (: m (st 'music)
   _ (? (tablet? m) (pin st 'music ()) (: d (st 'loop @ () (: d (loop-new ()) (pin st 'loop d, d)) d d) (pin st 'music {'d d 'n 0 'g 0.0})))
   (cry (loop-signals! st) "click" ()))
 ; ..the loop: 0 not playing, 1 playing, 2 playing on with all of it worn away
 (world-loop st) (: m (st 'music) (? (!(tablet? m)) 0.0 (m 'n < song-rate * m 'd 'gone) 1.0 2.0))
 (loop-signals! st) (: mu (world-loop st) (raise! (raise! st 'loop (mu > 0.0)) 'loop-gone (mu > 1.0)))
 ; --- signals: each a name up or down, st 'sig keeping [up rose first] by name, up 1 or 0,
 ;     rose the clock when it last rose, first when it first did. the world raises 'loop and
 ;     'loop-gone by the loop and 'whole by a resonance, a switch its own, a feat any ---
 (up? sg s) (peep sg s () @ () 0 r (r 0 = 1))
 (sig? st s) (up? (peep st 'sig {}) s)
 (sig-rose st s d) (peep (peep st 'sig {}) s () @ () d r (r 1))
 (sig-first st s d) (peep (peep st 'sig {}) s () @ () d r (r 2))
 (raise! st s on) (: sg (peep st 'sig {}) r (peep sg s ()) up (up? sg s) t (st 'mt)
   (fresh v) (pin (foldl (\ u k (pin u k (sg k))) {} (keys sg)) s v)
   (? (on && !up) (pin st 'sig (fresh [1 t (r @ () t _ (r 2))])) (!on && up) (pin st 'sig (fresh [0 (r 1) (r 2)])) st))
 (loop-new _) (decay-new (clock 0 % 1000003 * 0.00731 + 0.5))
 ; --- a grave: its headstone tapped, a slow walk to before its face and down on the knees,
 ;     facing it, the gaze settling on it; then its name and the choices, to weep or to
 ;     leave. k j or w s go between them, 1 or 2, enter or a tap take one, and a walking
 ;     key or space stands again ---
 grave-acts ["weep" "leave"]
 ; ..a headstone, or the air just over it, the eye's line meets within reach, its number
 (grave-at st) (: gs (st 'lvl 'graves)
   (on? g p) (: a (g 'deg * pi / 180.0) q (g 'at) t (turn -a (p 0 - q 0) (p 2 - q 2)) u (t 0) v (t 1)
     (mag u < 0.21 && mag v < 0.15 && q 1 - 0.1 <= p 1 && p 1 <= q 1 + 0.65))
   (looked-at st #gs hand-reach (i \ on? (gs i))))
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
 ; ..a switch the eye's line meets within reach, its signal's name; tapped, turned up or down
 (flip-at st) (: ss (st 'lvl 'switches)
   (in? a p) (: n (unit (c- (a 'np) (a 'at))) u (unit (c- (a 'up) (a 'at))) r (cross n u) q (c- p (a 'at))
     (abs (dot q n) <= 0.1 && abs (dot q u) <= 0.5 * a 'h + 0.05 && abs (dot q r) <= 0.5 * a 'w + 0.05))
   (looked-at st #ss hand-reach (i \ in? (ss i)) @ () () i (ss i 'name)))
 (flip! st s) (cry (raise! st s !(sig? st s)) "click" ())
 (sleep-at st) (: qs (st 'lvl 'sleeps)
   (on? q p) (: a (q 'at) t (q 'deg * pi / 180.0) dx (p 0 - a 0) dz (p 2 - a 2) u (dx * cos t - dz * sin t) v (dx * sin t + dz * cos t)
     (abs u <= 0.5 * mattress-w && 0.0 <= v && v <= mattress-l && a 1 <= p 1 && p 1 <= a 1 + mattress-h + 0.05))
   (looked-at st #qs hand-reach (i \ on? (qs i))))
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
 ; ..a fall: once the feet are below a level's fall's height, it is left
 (falls! st) (: fs (st 'lvl 'falls)
   (? (atom? fs || peep st 'done 0) st (st 'py - eye-h < <fs 'y) (go! st (<fs 'file) (<fs 'entry)) st))
 ; ..tears: one from under the eye as it weeps, falling till it meets the ground, and there
 ; a dark patch soaking in, dried from its edge in a few seconds
 tear-c [0.26 0.33 0.46] wet-c [0.02 0.035 0.02] tear-dry 1.5 tear-gone 5.0
 (tear! st) (: n (peep st 'nd 0) (j k) (hash3 (n * 7 + k) 0 0)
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
 ; ..the first of n things the eye's line meets within r, its number, or (): (at i) a test of a
 ; point, or () where thing i is not to be met, tried every 5 cm out from the eye
 (looked-at st n r at) (: e (eye-at st) d (look-way st) k (int (r / 0.05))
   (filter (i \ at i @ () 0 f (any (j \ f (c+ e (c* (0.05 * j) d))) ^k)) ^n @ () () l <l))
 ; --- the feats: what a level makes of its own past its rooms, doors and lights, placed by
 ;     scenery's play and met through these hooks alone. a feat {'key K 'step .. 'frame ..}
 ;     keeps its state under st's K, let go when the level is read again, and a hook it has
 ;     not is not asked: 'step (st) a frame on; 'frame (st) meshes drawn with what moves, st
 ;     'eye-ru the eye's right and up, along which its glows' u v lie;
 ;     'carry (st dt) the body moved, before its feet: set 'held 1 the floor is not stood on
 ;     nor a jump taken, and 'aloft 1 the feet are still, each frame anew; 'hums {SOUND
 ;     [at near] ..} voices for the level's (hum SOUND ..) boxes, as hum-voices has them;
 ;     'bus (st n) n frames more of its own, (left . right) or (); 'move (st dt) each slice of
 ;     a frame's motion, with the bodies and balls; 'pics [PICTURE ..] its own pictures, laid
 ;     with the level's textures, the first's number feat-pic's; 'lights (st) its moving
 ;     lights, as moving-lights has them; 'env (st) the air it would have, as env-at has it. a feat borrows what it uses of world: these, eye-at, go!, cry, seam, fps and
 ;     eye-h, player-of land-under near-to wrapped cloud-through, and for its sounds frame-at note-hz
 ;     struck open-at glassed ---
 ; ..a feat's own tablet under st's k, made the first time; x z within a box's plan, its 'lo and 'hi
 (mine st k) (peep st k () @ () (: t {} (pin st k t, t)) t t)
 (in-plan b x z) (b 'lo 0 < x && x < b 'hi 0 && b 'lo 2 < z && z < b 'hi 2)
 ; ..where a level placed its own K, each {'at 'data}; a texture's [index w h] by name
 (placed st k) (filter (q \ q 'key = k) (peep (st 'lvl) 'plays ()))
 (feat-tex st nm) (: tt (map (t \ [(t 'name) (t 'w) (t 'h)]) (textures (st 'lvl))) i (tix tt nm) [i (tt i 1) (tt i 2)])
 (feats-in lv) (foldl (\ a q (elem (q 'key) (map (f \ f 'key) a) ? a (a + [(q 'feat)]))) () (peep lv 'plays ()))
 (feats-of lv k) (filter (f \ peep f k () != ()) (feats-in lv))
 (feats-step st) (foldl (\ st f (f 'step st)) st (feats-of (st 'lvl) 'step))
 (feats-carry st dt) (foldl (\ st f (f 'carry st dt)) st (feats-of (st 'lvl) 'carry))
 (feats-frame st) (catmap (f \ f 'frame st) (feats-of (st 'lvl) 'frame))
 (feats-move st dt) (foldl (\ st f (f 'move st dt)) st (feats-of (st 'lvl) 'move))
 ; --- moving lights, a feat's 'lights (st) [{'at [x y z] 'c [r g b] 'r reach} ..], each as a
 ;     lamp has it, 'soft too, and a spot's 'aim [x y z] and 'cone [inner outer], full within
 ;     inner radians of its aim and none past outer; lit afresh each frame: on the balls it
 ;     reaches, a roller showing its own colour as far as it is lit; and on the land, a pool
 ;     where it falls, the nearest ball in it shadowing it; the first's pool outshining the
 ;     moon's shadows as far as its 'fade, 0 to 1 ---
 ; ..a pool's glass: what lies under dimmed by as much as pool-dim toward the middle, along a
 ; ramp of pool-n texels, and the light's own added
 pool-n 64 pool-dim 0.8 pool-glow 0.24
 (pool-ramp _) (mesh-pic pool-n 4 (\ i _ (: t (1.0 - pool-dim * i / (pool-n - 1.0)) [t t t])))
 ; ..p taken round a wrapping surface to its copy nearest c
 (nearby st p c) (: sf (st 'sc 'surf) (tablet? sf ? [(near-to (p 0) (c 0) (sf 'lx)) (p 1) (near-to (p 2) (c 2) (sf 'lz))] p))
 ; ..each a lamp at the copy of it nearest the eye
 (moving-lights st) (: e [(st 'px) (st 'py) (st 'pz)]
   (map (l \ {'at [(nearby st (l 'at) e)] 'c (l 'c) 'r (l 'r) 'soft (peep l 'soft 0.1) 'aim (peep l 'aim ()) 'cone (peep l 'cone ()) 'fade (peep l 'fade 1.0)}) (catmap (f \ f 'lights st) (feats-of (st 'lvl) 'lights))))
 ; ..how far into a light's cone x lies, 1 where it has none
 (in-cone lp x) (: a (lp 'aim) k (lp 'cone)
   (? (a = ()) 1.0 (: d (c- x (lp 'at 0)) cs (dot a d / sqrt (dot a a * dot d d + 1e-12))
                     (smooth ((cs - cos (k 1)) / (cos (k 0) - cos (k 1)))))))
 ; ..where a light's pool lies on the land, [x y z] and how far it reaches, or (): under it, or
 ; a spot's where its aim meets the land, found again where the first guess lies
 (pool-of st lp) (: p (lp 'at 0) a (lp 'aim) r (lp 'r)
   (? (!(any (q \ q 'land != ()) (st 'sc 'brushes))) ()
      (a = ()) (: y (land-under st (p 0) (p 2)) h (p 1 - y) (h >= r ? () [(p 0) y (p 2) (sqrt (r * r - h * h))]))
      (: n (sqrt (dot a a)) u (c* (1.0 / n) a)
         (hit y) (: t ((p 1 - y) / max 1e-6 -(u 1)) [t (c+ p (c* t u))])
         g (hit (land-under st (p 0) (p 2))) q (hit (land-under st (g 1 0) (g 1 2))) t (q 0)
         (? (u 1 >= 0.0 || t >= r) () [(q 1 0) (q 1 1) (q 1 2) (t * tan (lp 'cone 1))]))))
 ; ..the pool's mesh, soft at its rim, laid round the ball in it so its shadow keeps round;
 ; every point at once, the middle and then pool-rings rings of pool-sides
 pool-rings 12 pool-sides 32
 (pool-mesh st lp P) (: c (lp 'c) m (max 1e-6 (max (c 0) (max (c 1) (c 2)))) R0 (P 3) wt (st 'sc 'pool-at)
   bs (map (b \ (: q (nearby st (b 'p) P) [(sqrt (2 (q 0 - P 0) + 2 (q 2 - P 2))) (q 0) (q 2) (b 'r)])) (st 'balls))
   b (foldl (\ a q (q 0 < R0 + q 3 && (a = () || q 0 < a 0) ? q a)) () bs) on (two? b)
   C (on ? [(b 1) (b 2)] [(P 0) (P 2)]) R (R0 + (on ? (b 0) 0.0))
   qs ((on ? (map (* (b 3)) [0.6 0.9 1.0 1.1 1.25 1.5]) [])
       @ q (q + map (j \ (: q0 (q = () ? 0.0 (q (#q - 1))) (q0 + (R - q0) * (j + 1) / pool-rings))) ^pool-rings))
   nr #qs ns pool-sides (cl x) (min 1.0 (max 0.0 x))
   K (iota (nr * ns)) a (K % ns * (tau / ns)) q ((gem-tray [nr] qs) (K // ns))
   X (abut [(gem-tray [1] [(1.0 * C 0)]) (C 0 + q * cos a)]) Z (abut [(gem-tray [1] [(1.0 * C 1)]) (C 1 + q * sin a)])
   Y (gem-tray [#X] (map (i \ 1.0 * land-under st (X i) (Z i)) ^#X))
   ; ..the light there as lamp-on throws it on the land facing up, through its cone
   p (lp 'at 0) LX (p 0 - X) LY (p 1 - Y) LZ (p 2 - Z) d2 (LX * LX + LY * LY + LZ * LZ) d (sqrt (d2 + 1e-9))
   w (peep lp 'wrap 0.0) r (lp 'r) rq (d2 / (r * r)) f (cl (1.0 - rq * rq))
   lam (cl ((LY / d + w) / (1.0 + w))) em (lp 'n @ () 1.0 n (cl (0.25 - (n 0 * LX + n 1 * LY + n 2 * LZ) / d)))
   lo (lam * em * f * f / (d2 + sq (peep lp 'soft 0.1)) * m / #(lp 'at))
   cn (lp 'aim @ () 1.0 A (: k (lp 'cone) cs (0.0 - (A 0 * LX + A 1 * LY + A 2 * LZ) / sqrt (dot A A * d2 + 1e-12))
                             (smooth ((cs - cos (k 1)) / (cos (k 0) - cos (k 1))))))
   lt (? !on 1.0 (: dx (X - b 1) dz (Z - b 2) (smooth ((sqrt (dx * dx + dz * dz) - 0.85 * b 3) / (0.3 * b 3)))))
   k (cl (lo * cn) * lt) g (pool-glow * k / m)
   vs (lace [X (Y + 0.04) Z (0.5 + (pool-n - 1) * k) (X * 0.0 + 0.5) (g * c 0) (g * c 1) (g * c 2)])
   g' (-3 - wt) (fan i) [0 (1 + i) (1 + (i + 1) % ns) g']
   (band j i) (: a (1 + j * ns) b (a + ns) [[(a + i) (b + i) (b + (i + 1) % ns) g'] [(a + i) (b + (i + 1) % ns) (a + (i + 1) % ns) g']])
   ; ..each triangle laid both ways round, so the cull keeps it from either side
   ts (map fan ^ns + catmap (j \ catmap (band j) ^ns) ^(nr - 1)) ts' (ts + map ([a b c t] \ [a c b t]) ts)
   [vs (star-tray [(4 * #ts')] (cats ts'))])
 (pools-of st ls) (catmap (lp \ pool-of st lp @ () () P [(pool-mesh st lp P)]) ls)
 ; ..each feat's first picture's number among the scene's textures, those of the level first
 (pics-at lv n) (foldl (\ a f [(a 0 + #(f 'pics)) (pin (a 1) (f 'key) (a 0))]) [n {}] (feats-of lv 'pics) 1)
 (feat-pic st k) (peep (peep (st 'sc) 'pics-at {}) k ())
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
 ; ..on foot, where the stick leans the walk
 (world-walks? st) (!(two? (st 'cut)) && !(charm? (st 'dlg)) && peep st 'eye 'walk = 'walk)
 ; ..whether a jump may be had now, and one by a touch on foot (walk-hop's)
 (world-poised st) (walk-jump? st (body 0))
 (world-hop st p) (two? (st 'cut) || flying? st || !(world-walks? st) ? (world-step st 'jump) (walk-hop st p (body 0)))
 ; ..whether a held touch is the button: a thing in hand, and the walk's
 (world-winds? st) (any (b \ peep b 'held 0 = 1) (st 'balls) && world-walks? st)
 ; ..the nearest ball the eye's line passes within a hand of, no further than reach; a wisp
 ; within a wider hand and hold-reach
 (ball-take st) (: e (eye-at st) d (look-way st)
   (hit b) (: w (c+ (b 'p) (c* -1.0 e)) s (dot w d) m (c+ w (c* -s d)) ws (b 'kind = 'wisp)
             (0.0 < s && s < (ws ? hold-reach hand-reach) && dot m m < sq (b 'r + (ws ? 0.32 0.18)) ? s ()))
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
 ; ..each sliding door's leaf as a wall in the plan [x0 z0 x1 z1 top foot], slid along its
 ; wall as far as it is open
 (door-segs st) (: lv (st 'lvl)
   (map (i \ (: d (lv 'doors i) w (d 'w) l0 (d 'c - 0.5 * w) m (0.5 * (d 'a + d 'b)) o (st 'doors i * (w - 0.05))
               (xz al ac) (d 'ax @ 'z [al ac] [ac al]) ab [(xz (l0 + o) m) (xz (l0 + o + w) m)]
               [(ab 0 0) (ab 0 1) (ab 1 0) (ab 1 1) (d 'y + d 'h) (d 'y)]))
        (filter (i \ lv 'doors i 'hand != 1) ^#(lv 'doors))))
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
 (car-box' c s) (: u (along (c 'ax)) d (s 'o) (P2 a y ac) (c+ (P (c 'ax) a y ac) (c* d u))
   lo (P2 (c 'a0) (c 'y0) (c 'c0)) hi (P2 (c 'a1) (c 'y1) (c 'c1))
   [(map (k \ min (lo k) (hi k) - 0.3) ^3) (map (k \ max (lo k) (hi k) + 0.3) ^3)])
 ; ..what in the level moves, each a box [lo hi] in the same order frame to frame: the leaves
 ; on hinges, the sliding doors, the lifts' parts and the cars. one that moved since the last frame wakes what rests where it
 ; was or is, so the rest falls or is pushed as anywhere; a new kind of thing that moves lists
 ; its boxes here and nothing else
 (moving-boxes st) (: lv (st 'lvl)
   (seg-box q) [[(min (q 0) (q 2)) (q 5) (min (q 1) (q 3))] [(max (q 0) (q 2)) (q 4) (max (q 1) (q 3))]]
   (map seg-box (leaf-segs st + door-segs st)
    + catmap (i \ lift-boxes (lv 'lifts i) (st 'lifts i)) ^#(peep lv 'lifts ())
    + map (i \ car-box' (lv 'cars i) (st 'cars i)) ^#(peep lv 'cars ())))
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
   cf (catmap (i \ (: c (lv 'cars i) q (st 'cars i) b (car-box' c q) u (car-vel c q)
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
   car? (any (i \ in? (car-box' (lv 'cars i) (st 'cars i))) ^#(peep lv 'cars ()))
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
   (b 'kind = 'ball && mag3 dv > 1.2 ? (cry st "bounce" [(o 'p 0) (o 'p 2)]) st))
 ; ..its mesh about its middle: orange, its seams standing just proud, two round it crossing
 ; square and about either pole of the first a curved one: 52 degrees out where the second
 ; crosses it, pinched to 82 toward the first, every triangle's front outward
 ; ..a ball of radius r, nl rows of nm, all colour c: its corners, and each cell's four
 (globe r nl nm c) (map (q \ (: a (pi * (q // (nm + 1) / nl - 0.5)) o (tau * (q % (nm + 1)) / nm) n [(cos a * sin o) (sin a) (cos a * cos o)]
                              [(r * n 0) (r * n 1) (r * n 2) 0.0 0.0 (n 0) (n 1) (n 2) (c 0) (c 1) (c 2)]))
                       ^((nl + 1) * (nm + 1)))
 (globe-cells nl nm) (: (at i j) (i * (nm + 1) + j)
   (map (k \ (: i (k // nm) j (k % nm) [(at i j) (at i (j + 1)) (at (i + 1) (j + 1)) (at (i + 1) j)])) ^(nl * nm)))
 (ball-mesh _) (: r ball-r nl 8 nm 16 skin [0.85 0.33 0.08] seam [0.07 0.04 0.03]
   (vx p k col) [(k * p 0) (k * p 1) (k * p 2) 0.0 0.0 (p 0) (p 1) (p 2) (col 0) (col 1) (col 2)]
   body (globe r nl nm skin)
   bt (catmap ([a b c d] \ [[a b c -1] [a c d -1]]) (globe-cells nl nm))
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
 ; ..a roller's: a ball of radius r of colour c in six wedges pole to pole, every other one
 ; roller-dark as bright, so it is seen to turn; drawn grey as bright as its own, its colour
 ; kept for what lights it true
 roller-dark 0.55
 (roller-mesh r c) (: g (globe r 12 24 c)
   vs (map (q \ (: v (g q) k (q % 25 % 8 > 4 ? roller-dark 1.0) (take 8 v + map (x \ k * x) (drop 8 v)))) ^#g)
   (mesh-pack (mesh vs (catmap ([a b c d] \ [[a c b -1] [a d c -1]]) (globe-cells 12 24)))))
 ; ..the ball's mesh turned and moved to where it is, lit there
 ; ..a plush's model, made by name or read from its file, its origin set on the floor under
 ; it: r half its height, w as far as it reaches across; a ball where there is none
 (plush-of toy f) (: s (string? f ? (slurp-file f) ()) m (nom? toy ? (toy-mesh toy) (string? s ? (mesh-glb s) ()))
   (? (atom? m) {'pk (ball-mesh ()) 'r ball-r 'w ball-r}
      (: vs (m 0) ys (map (v \ v 1) vs) lo (foldl min <ys ys) r (max 0.02 (0.5 * (foldl max <ys ys - lo)))
         {'pk (mesh-pack (mesh-move m [0.0 (-lo - r) 0.0] 0.0)) 'r r
          'w (foldl max 0.0 (map (v \ max (abs (v 0)) (abs (v 2))) vs))})))
 (ball-pk sc b p ls) (: pk (b 'kind @ 'plush (sc 'plushes (b 'i) 'pk) 'wisp (sc 'wisp) 'player (sc 'roller) (sc 'ball)) c (pk 'cols) q (b 'q) w (q 0) x (q 1) y (q 2) z (q 3)
   R [[(1.0 - 2.0 * (2 y + 2 z)) (2.0 * (x * y - w * z)) (2.0 * (x * z + w * y))]
      [(2.0 * (x * y + w * z)) (1.0 - 2.0 * (2 x + 2 z)) (2.0 * (y * z - w * x))]
      [(2.0 * (x * z - w * y)) (2.0 * (y * z + w * x)) (1.0 - 2.0 * (2 x + 2 y))]]
   (rot k o) (R k 0 * c o + R k 1 * c (o + 1) + R k 2 * c (o + 2))
   ; ..lit as from its middle, each point by its facing, so none under the floor it rests on is buried
   pkm {'n (pk 'n) 'tris (pk 'tris) 'cols [(c 0 * 0.0 + p 0) (c 1 * 0.0 + p 1) (c 2 * 0.0 + p 2) (c 3) (c 4) (rot 0 5) (rot 1 5) (rot 2 5) (c 8) (c 9) (c 10)]}
   l (b 'kind = 'wisp ? () (sc 'lit pkm))
   ; ..and by the moving lights ls, as far as which a roller shows its colour, its own 'hue else
   ; the level's; and at the least as far as its 'shown
   ad (? (!(tablet? l) || ls = ()) () (foldl (\ a lp (c+ a (mesh-lamp pkm lp))) (mesh-lamp pkm <ls) >ls))
   _ (two? ad ? (pin l 'base (c+ (l 'base) ad)) 0)
   k (max (peep b 'shown 0.0) (two? ad ? (sat (amax (ad 1))) 0.0)) tc (peep b 'hue (peep sc 'roller-c ()))
   ; ..the hue as dark as the grey under it is beside the plain grey, so a roller's wedges stay
   gy (peep sc 'roller-c () @ () 0.0 o (0.2126 * o 0 + 0.7152 * o 1 + 0.0722 * o 2)) sh (b 'kind = 'player && gy > 0.0 ? (c 8 / gy) 1.0)
   (hue j) (k > 0.0 && two? tc ? (c (8 + j) * (1.0 - k) + tc j * k * sh) (c (8 + j)))
   pk2 {'n (pk 'n) 'tris (pk 'tris)
        'cols [(rot 0 0 + p 0) (rot 1 0 + p 1) (rot 2 0 + p 2) (c 3) (c 4) (rot 0 5) (rot 1 5) (rot 2 5) (hue 0) (hue 1) (hue 2)]}
   {'pk pk2 'lit l})
 ; ..a wisp's: a pale gold ball, both faces of each triangle
 (wisp-mesh _) (mesh-pack (mesh (globe wisp-r 6 10 [1.0 0.88 0.6])
                                (catmap ([a b c d] \ [[a b c -1] [a c d -1] [a c b -1] [a d c -1]]) (globe-cells 6 10))))
 ; ..a car's next moment: the door opens as the level starts and stays open while any of the
 ; player is in its track; once they are out it shuts, opening again if they come back
 ; before it is home; held shut a moment, the car gathers speed along its track and is gone
 ; once it is leave along. each change cries its sound from the doorway
 (car-at c o) (: p (P (c 'ax) (c 'dc + o) 0.0 (c 'side)) [(p 0) (p 2)])
 (car-step st c s dt) (: in (car-near? c (st 'px) (st 'pz)) t (s 't + dt) dr (s 'door) at (car-at c (s 'o))
   (s 'ph @ 'wait (t < car-wait ? (pin s 't t, st) (pins s 'ph 'open 't 0.0, cry (cry st "chime" at) "hiss" at))
            'open (: d (min 1.0 (dr + door-v * dt))
                    (d = 1.0 && !in ? (pins s 'door d 'ph 'shut, cry (cry st "chime" at) "hiss" at) (pin s 'door d, st)))
            'shut (? in (pin s 'ph 'open, cry st "hiss" at)
                     (: d (max 0.0 (dr - door-v * dt))
                        (d @ 0.0 (pins s 'door d 'ph 'hold 't 0.0, cry st "thud" at) (pin s 'door d, st))))
            'hold (t < car-hold ? (pin s 't t, st) (pins s 'ph 'go 't 0.0, cry st "motor" at))
            'go (: v (s 'v + car-acc * dt) o (s 'o + v * dt * (c 'leave < 0.0 ? -1.0 1.0))
                  (mag o >= mag (c 'leave) ? (pins s 'ph 'gone 'o (c 'leave), st) (pins s 'v v 'o o, st)))
            st))
 ; --- a resonance: a string round the ring, tied at its 'at, steps steps round. a wisp in a
 ;     brazier n steps on rings a mode of it still every n steps: whole where n parts steps
 ;     evenly, torn at the tie where not. the modes whole ring at their primes, each its
 ;     colour, and with all of steps' rung it raises 'whole ---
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
   k ((1.0 + 0.8 * pl) * (fit ? (sig? st 'whole ? 0.75 0.5) 0.22)) j (int (floor (s / w)) % #ps)
   [d (fit ? (e * e) (s * 0.0 + a * a)) (map (q \ gem-tray [#ps] (map (p \ k * prime-c p q) ps) j) ^3)])
 (string-at st ts) (: r (st 'lvl 'resonance) m (r 'steps) L (st 'lvl 'surface 'lx) t (st 'mt) P (2 * m) w res-w
   I (iota P) s (I * (m / (1.0 * P))) V (iota (4 * P)) J (V // 4) C (V % 4) z (s * 0.0) g0 0.01
   bs (st 'lvl 'braziers) sv (sig-rose st 'whole -99.0)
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
      (: w (whole? st) _ (w && !(sig? st 'whole) ? (pluck! st ['whole (primes (r 'steps))])) (raise! st 'whole w))))
 ; ..a wisp's brightness: in a bowl whose string is whole bright, brighter once all is, and in
 ; one torn guttering
 (wisp-k st b) (: i (peep b 'in ()) r (st 'lvl 'resonance)
   (? (i = () || !(tablet? r)) 1.0 (fits? st (step-at st (st 'lvl 'braziers i))) (sig? st 'whole ? 2.2 1.7)
      (0.35 + 0.25 * sin (13.0 * st 'mt + i))))
 (strings-at st) (: r (st 'lvl 'resonance)
   (? !(tablet? r) ()
      (: P (2 * r 'steps) ts (peep st 'res-ts () @ () (: q (star-tray [(4 * 8 * P)] (string-tris P)) (pin st 'res-ts q, q)) q q)
         [(string-at st ts)])))
 ; --- a lift: its platform stands at its foot or its head, its gates open; stepped onto, the
 ;     gates swing shut, and it is carried the other way, eased off and on, a chime as it sets
 ;     off and lands, and the gates open again ---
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
 (lift-step st c s dt) (: on (aboard? st c s) _ (on && !(peep s 'on 0) ? (lift-go st c s)) _ (pin s 'on on) t (s 't + dt) T (max 3.0 (1.5 * c 'rise / lift-v)) at [(c 'at 0) (c 'at 2)] g (s 'g)
   (down _) (g > 0.0 ? (pin s 'g (max 0.0 (g - gate-v * dt)), st) st)
   (up _) (g < 1.0 ? (pin s 'g (min 1.0 (g + gate-v * dt)), st) st)
   (s 'ph @ 'foot (shut? st c ? (up ()) (down ())) 'head (down ())
            'shut (g < 1.0 ? (pin s 'g (min 1.0 (g + gate-v * dt)), st) (pins s 'ph (s 'to) 't 0.0, lift-cry st at (s 'to)))
            'up (t < T ? (pins s 't t 'o (c 'rise * smooth (t / T)), st) (pins s 'ph 'head 'o (c 'rise) 't 0.0, lift-cry st at 'land))
            'down (t < T ? (pins s 't t 'o (c 'rise * (1.0 - smooth (t / T))), st) (pins s 'ph 'foot 'o 0.0 't 0.0, lift-cry st at 'land))
            st))
 ; ..held shut at its foot while the signal it waits on is down
 (shut? st c) (c 'when @ () 0 s !(sig? st s))
 ; ..its chime setting off and landing; where a loop is, notes of its chord instead: a fifth
 ; rising going up and falling going down, and landing the third, the seventh, the octave
 (lift-cry st at w) (? !(tablet? (st 'loop)) (cry st "chime" at)
                       (pluck! st ['notes (w @ 'up [[0 0.0] [7 0.16]] 'down [[7 0.0] [0 0.16]] [[3 0.0] [10 0.14] [12 0.28]])]))
 ; ..stepped onto standing open, it shuts its gates to go the other way; one held shut stays,
 ; and a one-way one at its head
 (lift-go st c s) (? (s 'ph = 'head && peep c 'one-way 0) st
                     (elem (s 'ph) ['foot 'head] && s 'g <= 0.02 && !(s 'ph = 'foot && shut? st c)) (s 'ph @ p (pins s 'ph 'shut 'to (p @ 'foot 'up 'down) 't 0.0, cry st "click" [(c 'at 0) (c 'at 2)]))
                     st)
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
 ; ..an offset d along a surface's seam, k its 'lx or 'lz, taken the short way round
 (seam st d k) (: sf (peep (peep st 'sc {}) 'surf ()) (tablet? sf ? (: l (peep sf k 0.0) (d - l * floor (d / l + 0.5))) d))
 ; ..a cry as mix-cry has it, from [x z] brought round a seam to the listener's side
 (cry st nm at) (mix-cry st nm (atom? at || !(tablet? (peep (peep st 'sc {}) 'surf ())) ? at
                                [(st 'px + seam st (at 0 - st 'px) 'lx) (st 'pz + seam st (at 1 - st 'pz) 'lz)]))
 ; --- the hums: sounds always going, laid under the cries by where the listener's head is.
 ;     a level's feats give them by name, each [at near]: at the sound's samples at the times
 ;     t, near (st) how loud where the listener is; or [at near 'kept], at given what it kept
 ;     answering its samples, or a pair left and right, and what to keep ---
 hum-fade 1.5                              ; metres past a hum's box it fades out over
 ; ..a hum's loudness at p: whole inside its box, gone hum-fade past it
 (hum-in h p) (: (o k) (max 0.0 (max (h 'lo k - p k) (p k - h 'hi k)))
   (max 0.0 (1.0 - sqrt (2 (o 0) + 2 (o 1) + 2 (o 2)) / hum-fade)))
 ; ..a note struck at frame s, ringing d seconds, over the frames ix: a shape of (seconds
 ; since) under harp's attack and decay. a strike at a time from the clock alone, so a
 ; chunk needs nothing kept from the last
 (note-hz n) (261.6255653005986 * exp (n * 0.05776226504666211))
 (struck ix s d sh) (: t ((ix - s) * (1.0 / song-rate)) tp (t * (t > 0.0))
   (sh tp * (1.0 - exp (tp * -420.0)) * exp (tp / d * -2.6) * (t >= 0.0) * (t < d)))
 (frame-at t) (int (t * song-rate + 0.5))
 ; ..where the ear is out under the sky: in an open box and under no roof, a closed room a
 ; body could stand in, not a window's slot. and where it is sealed in glass (a lens's
 ; panes, the box they span)
 (open-at sc e) (: sk (sky-here (sc 'surf) (sc 'sky) e) (in? lo hi) !(any (k \ e k <= lo k || hi k + 0.1 <= e k) ^3)
   (roomy b) (b 'hi 0 - b 'lo 0 > 2.0 * body-r && b 'hi 2 - b 'lo 2 > 2.0 * body-r && b 'hi 1 - b 'lo 1 > eye-h)
   (tablet? sk && any (b \ in? (b 0) (b 1)) (sc 'open)
    && !(any (b \ b 'air = 1 && !(peep b 'open 0) && b 'land = () && in? (b 'lo) (b 'hi) && roomy b) (sc 'brushes))))
 (glassed lv e) (: ps (filter (p \ two? (peep p 'lens ())) (peep lv 'panes ()))
   (in L) (: qs (filter (p \ p 'lens = L) ps)
            (all (k \ foldl (\ a p (min a (p 'lo k))) 1e9 qs < e k && e k < foldl (\ a p (max a (p 'hi k))) -1e9 qs) ^3))
   (any (p \ in (p 'lens)) ps))
 ; ..the voices a level's feats give, by name
 (voices lv) (foldl (\ a f (foldl (\ a k (pin a k (f 'hums k))) a (keys (f 'hums)))) {} (feats-of lv 'hums))
 (voiced lv) (keys (voices lv))
 ; ..the mixer's bus: each sound at its loudest box, eased from the last tic's over this one,
 ; or () where none is heard. st 'hum keeps the clock, the last loudness and what each kept
 ; sound keeps
 (hums-bus st n) (: hs (st 'lvl 'hums)
   (? (atom? hs) ()
      (: m (st 'hum @ () (: m {'n 0 'g {} 'mem {}} _ (pin st 'hum m) m) m m)
         p [(st 'px) (st 'py) (st 'pz)] t ((m 'n + iota n) / (1.0 * song-rate)) r (iota n / (1.0 * n))
         (loud nm) (foldl (\ a h (h 'sound = nm ? (max a (hum-in h p)) a)) 0.0 hs)
         vs (voices (st 'lvl))
         ns (sort (keys vs))
         gs (map (nm \ (: v (vs nm) g (loud nm) g1 (g > 0.0 ? (g * (v 1) st) g) [nm (peep (m 'g) nm 0.0) g1 v])) ns)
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
   p (own [(st 'px) (st 'py) (st 'pz)])
   (one q) (: a (own (q 'at)) dx (seam st (a 0 - p 0) 'lx) dy (a 1 - p 1) dz (seam st (a 2 - p 2) 'lz)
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
 ; ..the hums, the loop, the chord and each feat's 'bus together
 (mixed a b) (? (atom? a) b (atom? b) a ((<a + <b) . (>a + >b)))
 (hum-bus st n) (foldl (\ a f (mixed a (f 'bus st n))) (mixed (mixed (hums-bus st n) (loop-bus st n)) (chord-bus st n)) (feats-of (st 'lvl) 'bus))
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
            (: sc (loader st @ tk (view-busy tk (_ \ scene lv (st 'dir) (st 'sc) tk)))
               _ (each (feats-in lv) (f \ pin st (f 'key) ()))
               (seen-by (pins (movers! st lv sc st) 'hum () 'lvl lv 'sc sc 'msg ("read " + st 'path + " again")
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
                    ["noclip" "noclip (): fly through walls, or walk again" (_ \ (pins st 'fly (1 - peep st 'fly 0) 'mu 0 'fv 0.0 'hoist (), st 'fly))]
                    ["warp" "warp file entry: to another level beside this one, entry () its start" (go! st)]]
   + (two? (st 'lvl 'decks) ? [["loop-end" "loop-end (): the loop worn all away, begun if it is not" (con-loop st)]] ()))
 (world-console st ln) (con-eval world-words st ln)
 (con-loop st _) (: _ (tablet? (st 'music) ? 0 (play! st)) m (st 'music) _ (pin m 'n (int (song-rate * m 'd 'gone) + 1)) (world-loop st))
 ; ..a tap acts, but on the right half on foot, where it jumps
 (world-tap st x y) (world-walks? st && <(window-size (st 'win)) // 2 <= x ? () [101])
 (world-walk o lv)
   (view-walk {'new (w \ h \ (: p (o 'level) win (o 'win)
                               ; ..the reading's tick going on for the first making, so its screen runs on
                               ld (_ \ peep o 'tk () @ () (view-loading win (tablet? win ? () [0 0 w (h // 2)]) (peep o 'loading view-spin)) t (pin o 'tk (), t))
                               nm (o 'entry) came (peep o 'came 0)
                               st (pins (state-at w h lv (dir-of p) ld nm) 'cut (came ? () (lv 'shots)) 'puff (came || !(lv 'winded) ? 0.0 1.0) 'deep (o 'md = 'window || view-deep? ()) 'kitty (mesh-mode (o 'md))
                                        'win (o 'win) 'path p 'scale (peep o 'scale 2) 'sway (peep o 'sway 0))
                               _ (phone? st ? (pins st 'msg thumb-text 'msg-t 0.0))
                               _ (mesh-gpu st)         ; its helper built while loading, not in a frame
                               (world-warm (world-watch (world-size st w (h // 2))))))
               'stick [119 115 97 100 87] 'tap world-tap 'winds world-winds? 'leans world-walks? 'lean walk-lean 'hop world-hop 'poised world-poised
               'size world-size 'frame world-frame 'key world-step 'look world-look 'mouse world-mouse
               'binds (view-bind view-binds world-binds) 'listed (view-listed (mover lv 'acts + (taps? lv ? ['tap] ()) + ['where]))
               'words world-words
               'walking (view-walking + mover lv 'held) 'repeat [0 0] 'held (st \ peep st 'eye 'walk = 'walk)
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
            (: sc (loader st @ tk (view-busy tk (_ \ scene lv (st 'dir) (st 'sc) tk)))
               _ (pins (movers! st lv sc st) 'lvl lv 'sc sc)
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
           'ball "p" 'bulb "p_" 'rod "pp___" 'cut "pppP" 'spinner "p___" 'decal "pvv___" 'glow "P" 'when "_P" 'switch "_P"
           'neon "pv___" 'spot-light "pp_" 'sconce "pvv__" 'sign "p___" 'poster "p___" 'flames "_s" 'prism "_s" 'drape "_r"
           'coarse "_P" 'whole "P" 'skin "_P" 'solid "P" 'air "P" 'box "pp" 'room "pp" 'street "pp"
           'window "pp_" 'door "p__" 'strip-light "p" 'bin "p_____"
           'furnish "_pb_" 'sweep "s___" 'lathe "p___" 'rock "p__" 'plant "p__" 'produce "p__" 'pile "_pb__"}
 rw-square ['box 'room 'street 'window 'door 'strip-light]
 rw-still ['bin 'lathe 'rock 'plant 'produce]
 ; ..those with a level's own words, by scenery's shape
 (rw-shapes lv) (: sh (peep lv 'shapes {}) ns (sort (keys sh)) (of w) (filter (n \ sh n 'swing = w) ns)
   {'args (foldl (\ t n (pin t n (sh n 'args))) (foldl (\ t k (pin t k (rw-kinds k))) {} (keys rw-kinds)) ns)
    'square (rw-square + of 'square) 'still (rw-still + of 'still)})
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
 (rw-arg K t op c k) (? (c = 95) ()
   (c = 112) (rw-nums t k 3 @ () 'no p [[(k 0) (k 1) (rw-vec (rw-pt op p))]])
   (c = 118) (rw-nums t k 3 @ () 'no v (rw-still? op ? () [[(k 0) (k 1) (rw-vec (rw-way op v))]]))
   (c = 98) (rw-read t k @ () 'no b (rw-still? op ? () [[(k 0) (k 1) (rw-deg (b + op 'deg))]]))
   (c = 115) (t (k 0) @ 91 (rw-join (map (rw-arg K t op 112) (sx-kids t (k 0)))) 'no)
   (c = 114) (t (k 0) @ 91 (rw-join (map (q \ t (q 0) = 91 ? (rw-arg K t op 115 q) (snip t (q 0) (q 1) @ "()" () 'no)) (sx-kids t (k 0)))) 'no)
   (c = 80) (t (k 0) @ 91 (rw-join (map (rw-form K t op) (sx-kids t (k 0)))) 40 (rw-form K t op k) 'no)
   'no)
 ; ..a (move ..) or (turn ..) w round one form: the two laid into that form and the wrapper
 ; gone, or 'no; and its parts each given the op as they see it, the wrapper kept
 (rw-flat K t op k w ps) (: es (#ps = 1 && t (ps 0 0) = 40 ? (rw-form K t (rw-then op w) (ps 0)) 'no)
   (es @ 'no 'no ([[(k 0) (ps 0 0) ""] [(ps 0 1) (k 1) ""]] + es)))
 (rw-group K t op w ps) (rw-join (map (q \ rw-arg K t (rw-then (rw-inv w) (rw-then op w)) 80 q) ps))
 ; ..the form k, by its head
 (rw-form K t op k) (: ks (sx-kids t (k 0)) hd (two? ks && t (k 0) = 40 ? (snip t (ks 0 0) (ks 0 1)) "") as >ks h (sounds hd @ l (two? l ? <l ()))
   (? (rw-none? op) ()
      (hd = "move") (rw-nums t (as 0) 3 @ () 'no o
         (: w (rw-shift o) es (rw-flat K t op k w >as)
            ; ..else a group shifted: its move's on further
            (? (es != 'no) es (rw-still? op) [[(as 0 0) (as 0 1) (rw-vec [(o 0 + op 'tx) (o 1 + op 'ty) (o 2 + op 'tz)])]]
               (rw-group K t op w >as))))
      (hd = "turn") (: d (rw-read t (as 0)) c (rw-nums t (as 1) 2)
         (? (d = () || c = ()) 'no
            (: w (rw-turn d c) es (rw-flat K t op k w (drop 2 as)) a (rw-then op w) f (rw-pt a [(c 0) 0.0 (c 1)])
               ; ..else swung about its own middle: its turn's degrees on further
               (? (es != 'no) es (mag (f 0 - c 0) < 1e-6 && mag (f 2 - c 1) < 1e-6 && mag (a 'ty) < 1e-9) [[(as 0 0) (as 0 1) (rw-deg (a 'deg))]]
                  (rw-group K t op w (drop 2 as))))))
      (hd = "repeat") (rw-nums t (as 1) 3 @ () 'no o
         (rw-join ((rw-still? op ? () [[(as 1 0) (as 1 1) (rw-vec (rw-way op o))]]) . map (rw-arg K t op 80) (drop 2 as))))
      (elem hd ["mirror-x" "mirror-z"]) (? (!(rw-still? op)) 'no
         (: c (rw-read t (as 0)) (c @ () 'no (rw-join ([[(as 0 0) (as 0 1) (rw-num (c + op (hd @ "mirror-x" 'tx 'tz)))]] . map (rw-arg K t op 80) >as)))))
      (hd = "across") (? (#as != 1) 'no
         (: es (rw-form K t (pin (rw-then op (rw-shift [0.0 0.0 0.0])) 'nf 1) (as 0)) flip (op 'qn % 2 = 1)
            (es = 'no || !flip ? es ([[(k 0) (as 0 0) ""] [(as 0 1) (k 1) ""]] + es))))
      (peep (K 'args) h () = ()) 'no
      (!(rw-still? op) && (elem h (K 'still) || (!(op 'sq) && elem h (K 'square)))) 'no
      (: cs (K 'args h) (#as < #cs ? 'no
         (: es (rw-join (map (i \ rw-arg K t op (cs i) (as i)) ^#cs))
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
 (rw-at K t p o) (: l (rw-lift t p o) sp (world-span t (l 0)) es (atom? sp ? 'no (rw-form K t (l 1) sp))
   (es @ 'no 'no [es (l 0)]))
 ; ..the edits laid into t, the last first
 (rw-lay t es) (foldl (\ s e (snip s 0 (e 0) + e 2 + snip s (e 1) #s)) t (rev (sort es)))
 ; ..the drag let go: the chosen form's own numbers moved as far, or where they cannot all
 ; be, the form in a (move ..) or its move's by further, none where that comes to nothing;
 ; vi's text that, undoably, and the scene read again
 (edit-drop ed) (: g (ed 'drag) off (xf-from (peep g 'xf xf-id) (g 'off)) t (ed 'text) sp (world-span t (ed 'sel))
   _ (pin ed 'drag ())
   r (atom? sp ? 'no (rw-at (rw-shapes (ed 'st 'lvl)) t (ed 'sel) (rw-shift off)))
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
   r (atom? sp ? 'no (rw-at (rw-shapes (ed 'st 'lvl)) t (ed 'sel) (rw-turn dl cl)))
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
   (pins st 'fly f 'mu 0 'fv 0.0 'hoist (),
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
