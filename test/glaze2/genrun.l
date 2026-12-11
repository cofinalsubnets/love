; test/glaze2/genrun.l: G2N forms from src/love/glaze2/gen.l, seeded G2SEED, G2CELLS in a hundred
; weighted to lets and cells, to stdout, after the words they call: tick logs an operand, g2try
; catches a scare, g2o shows an answer and the log,
; sorted since operand order is unspecified, and none after a scare, whose operands ran in some
; order up to it. a lambda shows as its kind: its text is the compile's
(: seed (getenv "G2SEED") n (getenv "G2N") w (getenv "G2CELLS")
   _ (w ? (pin g2w 'let (read w)) 0)
   _ (rng-set (wheel (seed ? (read seed) 20261210)))
   _ (say out """(: g2log {'l ()} zg0 0 zg1 0 zg2 0
   (g2v v) (kind v = 'lambda ? 'lambda v)
   (tick v) (pin g2log 'l (show (g2v v) . g2log 'l), v)
   (g2try f) (trap f 0 (a \ b \ ['scare a]))
   (g2o i v) (: l (sort (g2log 'l)) _ (pin g2log 'l ()) (puts (show i + " " + show (g2v v) + " " + show (scared? v ? () l) + "\n")))
   (scared? v) (two? v && <v == 'scare))
""")
   ; a form ev refuses to compile (ev-inconsistent, ev's own bug) is dropped, counted, and fails the lane
   lo (cite 'guts 'ev-lower) er (cite 'guts 'ev-run)
   (ok? f) (trap (_ \ (er ['\ '_ (lo f)], 1)) 0 (a \ b \ a != 'ev-inconsistent))
   fs (g2gen (n ? (read n) 1500))
   ks (filter ok? fs)
   _ (say err ("G2 gen " + show #ks + " forms, " + show (#fs - #ks) + " that ev refuses dropped\n"))
   (each ks (f \ say out (show f + "\n"))))
