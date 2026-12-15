; lcat: the love source a frontend bakes, laid as C. two doors:
;   love src/tools/lcat.l          > out/lib/baked.h   the full love's one header, the roster below
;   love src/tools/lcat.l FILE.l   > FILE.h            one file as one C string literal (the ports, test/front)
; each top-level form is re-shown, the forms joined, and the string minified: a space is
; dropped wherever the reader parses the same without it, tested empirically (`o(` = `o (`,
; but not `-5` and `- 5`, nor `two?s`).
; the baked header lays each text as a love string, raw or deflated, a deflated one's every
; byte a three-digit octal escape so a following digit cannot extend it.

(borrow '(posix gz))

(: (die m) (say err ("lcat: " + m + "\n"), quit 1)
   (s2cl s) ((: (g i) (i < #s ? (s i . g (i + 1)))) 0)  ; string -> charlist
   ; the datums readable from s (read answers the port itself at eof or a torn form), whole:
   ; a re-tokenization can keep the count yet change the parse (name'(a b) vs name '(a b)).
   (datums s) ((: (g x a) (sound x @ r (two? r ? (g >r (<r . a)) (rev a)))) s 0)
   ; the next complete form of a charlist, re-shown; 0 if none reads cleanly
   (form1 cs) (sound cs @ r (two? r ? (show <r) 0))
   ; a hard token boundary: whitespace, delimiters, quote, comment, and ' ` , which skip
   ; whitespace to their datum. not @ # ~: those read glue (@ x vs @x), so the probe must
   ; weigh them, and opb? keeps their space outright. a chain, not elem: runs on every byte.
   (hardb c) (? (c = 32) 1 (c = 10) 1 (c = 9) 1
                (c = 40) 1 (c = 41) 1 (c = 91) 1 (c = 93) 1 (c = 123) 1 (c = 125) 1
                (c = 34) 1 (c = 59) 1 (c = 39) 1 (c = 96) 1 (c = 44) 1
                0)
   ; an operator-run byte: the table's, or one past printable ascii, neither hard. a run glued
   ; to a datum is monadic mid-list but the probe reads in head position, so that space is kept.
   (opb? c) (? (hardb c) 0 (op-byte? c) 1 (c < 32 || 126 < c))
   (dstart? b) (? (b = 41) 0 (b = 93) 0 (b = 125) 0 (b = 59) 0
                  (b = 32) 0 (b = 10) 0 (b = 9) 0
                  1)
   ; ctx: the bytes since the last hard boundary, reversed; cs: the charlist after the
   ; space. redundant iff lt+rt reads the same datums as lt rt, rt the whole next form.
   (redundant? ctx cs) (two? ctx && opb? <ctx && dstart? <cs ? 0
                          (: lt (string (rev ctx)) rt (form1 cs)
                             (rt ? (datums (lt + rt) = datums (lt + " " + rt)) 0)))
   ; the minified text of a source. a torn input dies: a header short of its last forms
   ; would pass as fresh and fail somewhere else.
   (minify src)
    (: acc (sounds src @ 'torn (die "unfinished form in input")
                         fs (foldl (\ a f (a = "" ? (show f) (a + " " + show f))) "" fs))
       ; drop redundant spaces outside literals; instr: inside "..." (\ escapes);
       ; out: the survivors, reversed
       (g cs ctx instr out)
        (two? cs
         ? (: c <cs
              (instr
               ? (c = 92 ? (g >>cs 0 1 (<>cs . c . out))
                    (g >cs 0 (c = 34 ? 0 1) (c . out)))
                 (c = 32
                  ; a space between two strings is never redundant: three quotes open a raw text
                  ? (!(two? out && <out = 34 && two? >cs && <>cs = 34) && redundant? ctx >cs
                     ? (g >cs ctx 0 out)                          ; drop it; ctx keeps accruing
                       (g >cs 0 0 (c . out)))                     ; keep it
                    ; a terminal ' is a prime (`x'` is one name), so the space after it stays; only a
                    ; ' at token start reaches across whitespace
                    (g >cs (hardb c && (c != 39 || atom? ctx) ? 0 (c . ctx))
                       (c = 34) (c . out)))))
           (string (rev out)))
       (g (s2cl acc) 0 0 ()))
   ; a string as the body of a C literal: \n, \\ and \" escaped, nothing else
   (clit s) ((: (g cs out)
               (two? cs
                ? (: c <cs (g >cs (? (c = 10) (110 . 92 . out)
                                     (c = 92 || c = 34) (c . 92 . out)
                                     (c . out))))
                  (string (rev out))))
             (s2cl s) ())
   ; a deflated string as octal-escaped C rows, 20 bytes to a row
   (oct c) [92 (48 + c // 64) (48 + c // 8 % 8) (48 + c % 8)]
   (row s i j acc) (j < i ? acc (row s i (j - 1) (oct (s j) + acc)))
   (zrows s i n)
    (n <= i ? 0
     (: e (n < i + 20 ? n (i + 20))
      (say out ("\"" + string (row s i (e - 1) ()) + "\"\n"), zrows s e n)))

   ; the boot files by name; holo's live beside src/love/boot
   home {'holo "src/love/holo/" 'x64 "src/love/holo/" 'a64 "src/love/holo/" 'rv64 "src/love/holo/" 't32 "src/love/holo/" 'vlo "src/love/glaze2/" 'core "src/love/glaze2/" 'hook "src/love/glaze2/" 'frame "src/love/glaze2/" 'tailA "src/love/glaze2/" 'lin "src/love/glaze2/"}
   (path n) (peep home n "src/love/boot/" + show n + ".l")
   (slurp-file p) (: q (open p "r") _ (!q ? (die ("cannot open " + p))) s (slurp q) (close q, s))
   ; a file's minified text, once: post and holo ride five blobs
   cache {}
   (file n) (cache n @ s
               (string? s ? s (minify (slurp-file (path n)) @ m (pin cache n m, m))))

   ; after the glaze's reload of holo: its assembler, now glazed, is the one the glaze uses
   repin " ((\\ t (pin t 'f (cite 'holo 'assemble), pin t 'at (cite 'holo 'assemble-at))) (cite 'glaze 'glazeasm))"
   ; the boot texts (cats.c), each a love string laid whole, read in place: a string row lays
   ; as is (arch guards); a list is [symbol items] deflated, or ['raw symbol items] as text,
   ; items a boot file by name or glue text. hatch and start run on C's evaluator first
   rows
    [['raw 'cat_egg_s ['egg]]
     ['raw 'cat_hatch_s ['hatch]]
     ['raw 'cat_start_s ['start]]
     ['cat_prel_s ['prel " " 'ev]]                     ; prel carries ev's half spliced after its own
     ; post, then the arch's holo, scan riding it: one text, the egg's last
     "#if defined(__x86_64__)"
     ['cat_post_s ['post " " 'holo " " 'x64]]
     "#elif defined(__aarch64__)"
     ['cat_post_s ['post " " 'holo " " 'a64]]
     "#elif defined(__riscv)"
     ['cat_post_s ['post " " 'holo " " 'rv64]]
     "#elif defined(__arm__) && defined(__unix__)"
     ['cat_post_s ['post " " 'holo " " 't32 " " 'scan]]
     ; wasm is gen's rv64 lane under another writer, so its holo machine is rv64's
     "#elif defined(__wasm__)"
     ['cat_post_s ['post " " 'holo " " 'rv64]]
     "#else"
     ['cat_post_s ['post]]
     "#endif"
     ; the glaze: glaze.l states its own module wrapper. not a module blob: an unglazed build
     ; must not pay for it.
     "#ifdef LvGlazed"
     ; stage 1's vlo and its hook with it, citing guts before the mop; holo again under the hook, so it is
     ; glazed, and the glaze assembles with it
     "#if defined(__arm__)"
     ['src_glaze_s ['glaze 'vlo 'core 'frame 'tailA 'lin 'hook 'holo 'x64 'a64 't32 repin]]
     "#elif defined(__riscv)"
     ['src_glaze_s ['glaze 'vlo 'core 'frame 'tailA 'lin 'hook 'holo 'x64 'a64 'rv64 repin]]
     "#else"
     ['src_glaze_s ['glaze 'vlo 'core 'frame 'tailA 'lin 'hook 'holo 'x64 'a64 repin]]
     "#endif"
     "#endif"]
   (text items) (foldl (\ a i (a + (string? i ? i (file i)))) "" items)
   ; a love string's head and its bytes, NUL-ended: the struct the reader and C both read
   (lay-head sym n) (say out ("static const struct { lvm_t *ap; uintptr_t len; unsigned char bytes[" + show (n + 1)
                              + "]; } " + sym + " = { lvm_str, " + show n + ",\n"))
   (lay-z sym s)
    ((deflate-best s @ b (string? b ? b (deflate s))) @ z
       (string? z ? 0 (die ("deflate refused " + sym)),
        lay-head sym #z,
        zrows z 0 #z,
        say out "};\n"))
   (lay-raw sym s) (lay-head sym #s, say out ("\"" + clit s + "\"\n};\n"))
   (lay-row r)
    (? (string? r) (say out (r + "\n"))
       (<r == 'raw) (lay-raw (show (r 1)) (text (r 2)))
       (lay-z (show (r 0)) (text (r 1)))))

; argv leads with this script's path: one file after it is the one-file door
(>argv @ as
   (two? as ? (say out ("\"" + clit (minify (slurp-file <as)) + "\"\n"))
      (say out "/* generated by src/tools/lcat.l -- do not edit. LvGlazed is the includer's word. */\n",
       map lay-row rows)))
