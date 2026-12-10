; facets: triangles onto a frame. a shared edge drawn once, the nearer face standing,
; textures and their levels; frame-bytes and frame-paint lay a frame out; an exposure rolls
; the light off; a big frame drawn in bands over the pool comes out the same at widths 1, 2, 8
(borrow 'lore)
(: (fc-flat l) (foldr (+) () l)
   (fc-g l) (fc-flat l @ f (gem-tray [(tally f)] f))
   (fc-z l) (fc-flat l @ f (star-tray [(tally f)] f))
   fc-id (fc-g [[1.0 0.0 0.0 0.0] [0.0 1.0 0.0 0.0] [0.0 0.0 1.0 0.0] [0.0 0.0 0.0 1.0]])
   ; a vertex: x y z, u v, r g b
   (fc-vx x y z u v r g b) [(1.0 * x) (1.0 * y) (1.0 * z) (1.0 * u) (1.0 * v) (1.0 * r) (1.0 * g) (1.0 * b)]
   (fc-n f c) (net (f = c))
   (fc-by k vs ts) (: _ (setenv "LOVE_THREADS" k) f (facets 512 320 7 fc-id vs ts () ())
                      _ (setenv "LOVE_THREADS" ()) f)
   (fc-shared vs ts) (: f1 (fc-by "1" vs ts) (all id (f1 = fc-by "2!" vs ts) && all id (f1 = fc-by "8!" vs ts)))
   (fc-flatten fl) (shape fl = [48] && all id (fl = peep ab (iota 48) 0))
   red 16711680 blue 255
   ; the screen as two halves, red and blue, and the same drawn blue first
   sq (fc-g [(fc-vx -1 -1 0 0 0 1 0 0) (fc-vx 1 -1 0 0 0 1 0 0) (fc-vx 1 1 0 0 0 1 0 0)
             (fc-vx -1 -1 0 0 0 0 0 1) (fc-vx 1 1 0 0 0 0 0 1) (fc-vx -1 1 0 0 0 0 0 1)])
   ab (facets 8 6 7 fc-id sq (fc-z [[0 1 2 -1] [3 4 5 -1]]) () ())
   ba (facets 8 6 7 fc-id sq (fc-z [[3 4 5 -1] [0 1 2 -1]]) () ())
   ; one face over the whole screen, near (z -0.5, blue) and far (z 0.5, red)
   (big z r b) [(fc-vx -1 -1 z 0 0 r 0 b) (fc-vx 3 -1 z 0 0 r 0 b) (fc-vx -1 3 z 0 0 r 0 b)]
   nf (fc-g (big -0.5 0 1 + big 0.5 1 0))
   (deep tris) (facets 4 4 7 fc-id nf (fc-z tris) () ())
   (cull tri fl) (facets 4 4 7 fc-id nf (fc-z [tri]) () (fc-g [[0.0 0.0 0.0 0.0 0.0 fl]]))
   ; a glow's three vertices at the middle, u v their offsets; the eye's right and up, near and
   ; far, lead and soft past opts' first 8
   pt (fc-g [(fc-vx 0 0 0 -1 -1 0.2 0 0) (fc-vx 0 0 0 3 -1 0.2 0 0) (fc-vx 0 0 0 -1 3 0.2 0 0)])
   eye (fc-g [[0.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0 1.0 0.0 0.0 0.0 1.0 0.0 0.1 10.0 0.1 0.25]])
   ; ..and a view looking along z, near 0.1 and far 10: a blue wall 2 away and a glow g before it
   persp (fc-g [[1.0 0.0 0.0 0.0] [0.0 1.0 0.0 0.0] [0.0 0.0 (10.1 / 9.9) (-2.0 / 9.9)] [0.0 0.0 1.0 0.0]])
   (span z r b) [(fc-vx -4 -4 z 0 0 r 0 b) (fc-vx 12 -4 z 0 0 r 0 b) (fc-vx -4 12 z 0 0 r 0 b)]
   (red-at g o) (facets 4 4 7 persp (fc-g (span 2 0 1 + span (2 - g) 0.2 0)) (fc-z [[0 1 2 -1] [3 4 5 -2]]) () o @ f
                 (peep f [1 1] 0 >> 16 & 255))
   ; a 4x4 texture laid a texel a pixel, perspective and affine; one texel a hole
   tex (star-tray [4 4] (map (k \ 1052688 * k) ^16))
   hol (star-tray [4 4] (map (k \ k = 5 ? -1 (1052688 * k)) ^16))
   (quad s) (fc-g [(fc-vx -1 1 0 0 0 1 1 1) (fc-vx 1 1 0 s 0 1 1 1) (fc-vx 1 -1 0 s s 1 1 1) (fc-vx -1 -1 0 0 s 1 1 1)])
   qt (fc-z [[0 3 2 0] [0 2 1 0]])
   (laid s texs fl) (facets 4 4 7 fc-id (quad s) qt texs (fc-g [[0.0 0.0 0.0 0.0 0.0 fl]]))
   (flat f) (map (k \ peep f [(k // 4) (k % 4)] 0) ^16)
   ; the depth alone (2 where nothing was drawn); and a face lit only by the sun, dark
   ; where the sun's view saw something nearer
   dop (fc-g [[0.0 0.0 0.0 0.0 0.0 16.0]])
   near (facets 4 4 7 fc-id nf (fc-z [[0 1 2 -1]]) () dop) none (facets 4 4 7 fc-id nf (fc-z []) () dop)
   (sv x y z) [(1.0 * x) (1.0 * y) (1.0 * z) 0.0 0.0 0.0 0.0 0.0 1.0 0.0 0.0]
   rec (fc-g [(sv -1 -1 0) (sv 3 -1 0) (sv -1 3 0)])
   (sunlit m) (facets 4 4 0 fc-id rec (fc-z [[0 1 2 -1]]) () [(fc-g [[0.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0]]) fc-id m])
   ; ..a sky blue, red its second colour, u its edge, drawn under the bare with flags fl
   (ev x y u) [(1.0 * x) (1.0 * y) 0.0 (1.0 * u) 0.0 0.0 0.0 1.0 1.0 0.0 0.0]
   (edged u fl) (facets 4 4 -1 fc-id (fc-g [(ev -1 -1 u) (ev 3 -1 u) (ev -1 3 u)]) (fc-z [[0 1 2 -1]]) () [(fc-g [[0.0 0.0 0.0 0.0 0.0 fl]])])
   ; ..a coarser frame's colours and depths laid under a frame, its tris u, then the frame's t
   (fc-under u t) (: cs (facets 2 2 -1 fc-id nf (fc-z u) () (fc-g [[0.0 0.0 0.0 0.0 0.0 64.0]]))
                     ds (facets 2 2 -1 fc-id nf (fc-z u) () dop)
                     (facets 4 4 [7 cs ds] fc-id nf (fc-z t) () ()))
   ; levels: red where a pixel is a texel, green where it crosses four
   lv [[(star-tray [4 4] (map (k \ red) ^16)) (star-tray [2 2] (map (k \ 65280) ^4))]]
   ; twelve levels, each its own colour: a pixel that crosses 2^10 texels reaches the eleventh
   lv12 [(map (k \ star-tray [2 2] [(k + 1) (k + 1) (k + 1) (k + 1)]) ^12)]
   ; a perspective eye 1 above a floor that runs out behind it: cut at the near plane
   pm (fc-g [[1.0 0.0 0.0 0.0] [0.0 1.0 0.0 0.0] [0.0 0.0 -1.002 -0.2002] [0.0 0.0 -1.0 0.0]])
   fl (fc-g [(fc-vx -50 -1 5 0 0 1 0 0) (fc-vx 50 -1 5 0 0 1 0 0) (fc-vx 0 -1 -50 0 0 1 0 0)])
   floor (facets 8 8 7 pm fl (fc-z [[0 1 2 -1]]) () ())
   ; a ramp of red, left to right
   rp (facets 8 1 0 fc-id (fc-g [(fc-vx -1 -1 0 0 0 0 0 0) (fc-vx 1 -1 0 0 0 1 0 0) (fc-vx 1 3 0 0 0 1 0 0)
                                  (fc-vx -1 -1 0 0 0 0 0 0) (fc-vx 1 3 0 0 0 1 0 0) (fc-vx -1 3 0 0 0 0 0 0)])
              (fc-z [[0 1 2 -1] [3 4 5 -1]]) () ())
   ; the two halves as two batches, each counting from its own verts
   bt (facets 8 6 7 fc-id [(fc-g [(fc-vx -1 -1 0 0 0 1 0 0) (fc-vx 1 -1 0 0 0 1 0 0) (fc-vx 1 1 0 0 0 1 0 0)])
                          (fc-g [(fc-vx -1 -1 0 0 0 0 0 1) (fc-vx 1 1 0 0 0 0 0 1) (fc-vx -1 1 0 0 0 0 0 1)])]
                         [(fc-z [[0 1 2 -1]]) (fc-z [[0 1 2 -1]])] () ())
   ; a frame as bytes: rgb, xrgb words, rgb in base64; doubled
   px2 (star-tray [1 2] [1193046 16777215])
   (fc-go k keep bad)
    (k = 0 ? bad
       (facets 64 48 7 fc-id sq (fc-z [[0 1 2 -1] [3 4 5 -1]]) () () @ f
        (fc-go (k - 1) (cask 16384 . keep) (bad + (fc-n f red + fc-n f blue != 3072)))))
   (test
      ([6 8] = shape ab) (fc-n ab 7 = 0) (fc-n ab red + fc-n ab blue = 48) (0 < fc-n ab red)
      (fc-n ab red = fc-n ba red)
      (fc-n (deep [[0 1 2 -1] [3 4 5 -1]]) blue = 16) (fc-n (deep [[3 4 5 -1] [0 1 2 -1]]) blue = 16)
      (fc-n (cull [0 1 2 -1] 8) blue = 16) (fc-n (cull [0 2 1 -1] 8) 7 = 16) (fc-n (cull [0 2 1 -1] 0) blue = 16)
      (flat (laid 4 [tex] 0) = map (k \ 1052688 * k) ^16)
      (flat (laid 4 [tex] 1) = map (k \ 1052688 * k) ^16)
      (peep (laid 4 [hol] 0) [1 1] 0 = 7) (peep (laid 4 [hol] 0) [1 2] 0 = 1052688 * 6)
      (fc-n (laid 4 lv 0) red = 16) (fc-n (laid 16 lv 0) 65280 = 16)
      (peep (laid 4 lv12 0) [1 1] 0 = 1) (peep (laid 4096 lv12 0) [1 1] 0 = 11)
      (fc-n (facets 4 4 7 fc-id nf (fc-z [[0 1 2 -1]]) () (fc-g [[10.0 20.0 30.0 0.0 0.5 0.0]])) 660510 = 16)
      (peep floor [0 3] 0 = 7) (peep floor [7 3] 0 = red) (peep floor [7 0] 0 = red)
      (peep rp [0 0] 0 < peep rp [0 4] 0) (peep rp [0 4] 0 < peep rp [0 7] 0)
      (facets 0 4 7 fc-id sq (fc-z [[0 1 2 -1]]) () () = ())
      (facets 5000 1 7 fc-id sq (fc-z [[0 1 2 -1] [3 4 5 -1]]) () () @ w    ; a side past 4096 is a frame
       ([1 5000] = shape w && fc-n w red + fc-n w blue = 5000))
      (facets 4 4 7 fc-id (fc-g [[1.0 2.0 3.0]]) (fc-z [[0 1 2 -1]]) () () = ())
      (fc-n (facets 4 4 7 fc-id sq (fc-z [[0 1 9 -1]]) () ()) 7 = 16)
      (show bt = show ab)
      (facets 8 6 7 fc-id [sq] [] () () = ())
      (frame-bytes px2 0 1 = "\x12\x34\x56\xff\xff\xff")
      (frame-bytes px2 1 1 = "\x56\x34\x12\x00\xff\xff\xff\x00")
      (frame-bytes px2 2 1 = "EjRW////")
      (frame-bytes px2 0 2 = "\x12\x34\x56\x12\x34\x56\xff\xff\xff\xff\xff\xff\x12\x34\x56\x12\x34\x56\xff\xff\xff\xff\xff\xff")
      (frame-bytes px2 3 1 = ())
      ; ..or paints it onto a 3x3 paper, each pixel 2 by 2, clipped right and bottom
      (string (frame-paint px2 1 2 (cask 36) 3) = "\x56\x34\x12\x00\x56\x34\x12\x00\x00\x00\x00\x00\x56\x34\x12\x00\x56\x34\x12\x00\x00\x00\x00\x00\xff\xff\xff\x00\xff\xff\xff\x00\x00\x00\x00\x00")
      (string (frame-paint px2 0 1 (cask 4) 1) = "\x00\x00\x00\x00")
      ; an exposure of 1 shows white as 255 (1 - 1/e)
      (fc-n (facets 4 4 7 fc-id (fc-g (big 0.0 1 0)) (fc-z [[0 1 2 -1]]) () (fc-g [[0.0 0.0 0.0 0.0 0.0 0.0 1.0]])) (161 << 16) = 16)
      ; ..and of 0.6, 255 (1 - e^-0.6)
      (fc-n (facets 4 4 7 fc-id (fc-g (big 0.0 1 0)) (fc-z [[0 1 2 -1]]) () (fc-g [[0.0 0.0 0.0 0.0 0.0 0.0 0.6]])) (115 << 16) = 16)
      ; a glow adds to what is under it, and is hidden by what is nearer
      (fc-n (facets 4 4 7 fc-id (fc-g (big 0.0 0.2 0)) (fc-z [[0 1 2 -2]]) () ()) ((51 << 16) | 7) = 16)
      (fc-n (facets 4 4 7 fc-id (fc-g (big -0.5 0 1 + big 0.5 0.2 0)) (fc-z [[0 1 2 -1] [3 4 5 -2]]) () ()) 255 = 16)
      ; ..a batch all glow turned to face the eye, each vertex u along its right and v along its up
      (fc-n (facets 4 4 7 fc-id pt (fc-z [[0 1 2 -2]]) () eye) ((51 << 16) | 7) = 16)
      (fc-n (facets 4 4 7 fc-id pt (fc-z [[0 1 2 -2]]) () ()) 7 = 16)
      ; ..fading as what is behind it comes within the lead, over the soft; none past it
      (red-at 1.0 eye = 51) (0 < red-at 0.05 eye < 51) (red-at -0.2 eye = 0) (red-at 0.05 () = 51)
      ; ..on a bare pixel kept as -1 less it, and added to what is drawn under it there
      (fc-n (facets 4 4 -1 fc-id (fc-g (big 0.0 0.2 0)) (fc-z [[0 1 2 -2]]) () ()) (-1 - (51 << 16)) = 16)
      (fc-n (facets 4 4 (facets 4 4 -1 fc-id (fc-g (big 0.0 0.2 0)) (fc-z [[0 1 2 -2]]) () (fc-g [[0.0 0.0 0.0 0.0 0.0 64.0]]))
                    fc-id (fc-g (big 0.0 0 1)) (fc-z [[0 1 2 -1]]) () (fc-g [[0.0 0.0 0.0 0.0 0.0 32.0]]))
            ((51 << 16) | 255) = 16)
      ; seen, 128: a face of class 1 (its index plus 2^24) only behind the nearest lens (a glass
      ; less 2^24), of class 2 only before it; with no lens, plain glass or none, the one hidden
      ; and the other drawn
      (fc-n (facets 4 4 7 fc-id (fc-g (big -0.5 0 0 + big 0.5 1 0 + big 0.4 0 1)) (fc-z [[0 1 2 -16777219] [3 4 5 16777215] [6 7 8 33554431]])
                    [(star-tray [1 1] [16777215])] (fc-g [[0.0 0.0 0.0 0.0 0.0 128.0]])) red = 16)
      (fc-n (facets 4 4 7 fc-id (fc-g (big -0.5 0 0 + big 0.5 1 0 + big 0.4 0 1)) (fc-z [[0 1 2 -3] [3 4 5 16777215] [6 7 8 33554431]])
                    [(star-tray [1 1] [16777215])] (fc-g [[0.0 0.0 0.0 0.0 0.0 128.0]])) blue = 16)
      (fc-n (facets 4 4 7 fc-id (fc-g (big -0.5 0 0 + big 0.5 1 0 + big 0.4 0 1)) (fc-z [[3 4 5 16777215] [6 7 8 33554431]])
                    [(star-tray [1 1] [16777215])] (fc-g [[0.0 0.0 0.0 0.0 0.0 128.0]])) blue = 16)
      ; glass, -3 - t: what is under it times its texel, its colour added, and hidden by what is nearer
      (fc-n (facets 4 4 13158600 fc-id (fc-g (big 0.0 0 0)) (fc-z [[0 1 2 -3]]) [(star-tray [1 1] [8421504])] ()) 6579300 = 16)
      (fc-n (facets 4 4 13158600 fc-id (fc-g (big 0.0 0.2 0)) (fc-z [[0 1 2 -3]]) [(star-tray [1 1] [16777215])] ())
            ((251 << 16) | (200 << 8) | 200) = 16)
      (fc-n (facets 4 4 7 fc-id (fc-g (big -0.5 0 1 + big 0.5 0 0)) (fc-z [[0 1 2 -1] [3 4 5 -3]]) [(star-tray [1 1] [8421504])] ()) 255 = 16)
      ; ..on a bare pixel its tint kept, -2^25 less it, its sheen's grey over 4 above
      (fc-n (facets 4 4 -1 fc-id (fc-g (big 0.0 0 0)) (fc-z [[0 1 2 -3]]) [(star-tray [1 1] [8421504])] ()) (-33554432 - 8421504) = 16)
      (fc-n (facets 4 4 -1 fc-id (fc-g (big 0.0 0.2 0)) (fc-z [[0 1 2 -3]]) [(star-tray [1 1] [8421504])] ())
            (-33554432 - 8421504 - (17 // 4 << 24)) = 16)
      (shape near = [4 4]) (peep near [1 2] 0.0 = -0.5) (peep none [3 3] 0.0 = 2.0)
      (fc-n (sunlit none) red = 16) (fc-n (sunlit near) 0 = 16) (fc-n (sunlit ()) red = 16)
      (fc-go 100 () 0 = 0)
      ; a frame big enough to share comes out the same at widths 1, 2 and 8
      (fc-shared sq (fc-z [[0 1 2 -1] [3 4 5 -1]]))
      (fc-shared (fc-g (big -0.5 0 1 + big 0.5 0.2 0)) (fc-z [[0 1 2 -1] [3 4 5 -2]]))
      ; flag 64 answers the same colours as one row
      (fc-flatten (facets 8 6 7 fc-id sq (fc-z [[0 1 2 -1] [3 4 5 -1]]) () (fc-g [[0.0 0.0 0.0 0.0 0.0 64.0]])))
      ; a 2x2 frame laid first under a 4x4, each of its pixels 2 by 2: the near face there stands
      ; over the far drawn after, the far there gives way to the near, none there the ground
      (fc-n (fc-under [[0 1 2 -1]] [[3 4 5 -1]]) blue = 16) (fc-n (fc-under [[3 4 5 -1]] [[0 1 2 -1]]) blue = 16)
      (fc-n (fc-under [] []) 7 = 16) (fc-n (fc-under [[3 4 5 -1]] []) red = 16)
      ; lace: row i the i-th of each column, a number in every row; () on a ragged or odd column
      (lace [@(1 2) 5 @(3.5 4)] @ x (shape x = [6] && all id (x = @(1.0 5.0 3.5 2.0 5.0 4.0))))
      (lace [@(7) (70 2)] @ x (shape x = [2] && all id (x = @(7.0 1.1805916207174113e21))))
      (lace [@(1 2) @(1 2 3)] = ()) (lace [@(1 2) 'a] = ())
      ; edge, 256: of the second colour 0.5 + u, 0 to 1; without it all of it
      (fc-n (edged -5 288.0) blue = 16) (fc-n (edged 5 288.0) (red | blue) = 16) (fc-n (edged -5 32.0) (red | blue) = 16)
      ; abut: trays laid one after another, as floats
      (abut [@(1 2) @() @(3.5)] @ x (shape x = [3] && all id (x = @(1.0 2.0 3.5)))) (abut [@(1) 'a] = ())
      ; mix-quads: x at each quad's points, its corners named by C and weighed by W
      (mix-quads @(1.0 10.0 100.0) [@(0 1) @(1 2)] [@(1.0 0.5) @(0.0 0.5)] @(1 0)
       @ x (shape x = [4] && all id (x = @(10.0 55.0 1.0 5.5))))
      (mix-quads @(1.0) [@(0)] [@(1.0)] @(1) = ()) (mix-quads @(1.0) [@(1)] [@(1.0)] @(0) = ())))
