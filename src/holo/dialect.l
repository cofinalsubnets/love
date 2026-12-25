; dialect -- AT&T and Intel x86-64 text as two spellings of one parsed instruction: a reader
; and a shower for each, and the value laid in bytes by x64.l's table.
;
;   (att-read s)  (att-show items)  (intel-read s)  (intel-show items)
;   (as-instrm md it)  one item's bytes and fixes at mode md (64, 32, 16); (as-instr it) at 64
;   (as-text src)  (as-hex src)  a file laid, its labels resolved: items, or their hex
;
; a file is a list of items, one per non-blank statement:
;   ('op mn w ops)        an instruction: the canonical stem, the operand size in bytes (0 = unstated),
;                         the operands DESTINATION FIRST -- Intel's order, the manual's, and holo's
;   ('label sym)  ('globl sym)  ('dir name rest)     -- rest is the directive's tail, verbatim
; an operand:
;   ('rg enc w)   a register, w in 1/2/4/8 (16 an xmm register, 32 a ymm, 64 a zmm; ah..bh sit at 20..23)   ('cr n) ('dr n)
;   ('kr n)       an AVX-512 mask register, k0..k7
;   ('im n)  ('ims sym)  ('lbl sym)  ('rip sym off)  ('ind o)  ('sr n)
;   ('mem base index scale disp [sym])   an absent register is -1
; a statement ends at a newline or a `;`, a comment starts at `#` or `//`, and an immediate may
; be a C expression over numbers (`$~(1 << 2)`) -- the GNU rules.
; a memory operand under a segment override is ('seg fs o); lock/rep/repne are items of their own
; ahead of the instruction they prefix. the stem folds away what the dialects disagree on: the
; AT&T size suffix (movl -> mov, w 4), the extend family (movzbl / movzx eax, BYTE PTR -> movzb,
; w the destination's), and AT&T's c<from>t<to> nullaries (cltq -> cdqe).
;
; the laws: (att-read (att-show v)) = v and (intel-read (intel-show v)) = v, so intel-show *
; att-read converts. reading is a retraction: a redundant suffix or PTR, spacing, gcc's quoted
; symbols, `-12[rbp]` against `[rbp - 12]` all land on one value. a symbolic displacement off a
; base or index scares in the Intel reader; AT&T reads it as mem's sym, which neither shower spells.

(module 'holo
(: ;; the register file both ways: a name -> (enc w), and (enc w) -> the name
   xa-regs  {}
   xa-names {}
   ;; the prefix words a line may open with, each its own item ahead of the instruction
   xa-prefix {'lock 'lock 'rep 'rep 'repe 'rep 'repz 'rep 'repne 'repne 'repnz 'repne
              'cs 'cs 'ds 'ds 'es 'es 'ss 'ss}
   (xa-reg! nm e w) (pin xa-regs (name nm) [e w], pin xa-names (e * 128 + w) nm)
   _ (foldl (\ _ row
               (row 0 @ e
                  (xa-reg! (row 1) e 8, xa-reg! (row 2) e 4,
                   xa-reg! (row 3) e 2, xa-reg! (row 4) e 1, 0)))
        0 '((0 "rax" "eax" "ax" "al")  (1 "rcx" "ecx" "cx" "cl")
             (2 "rdx" "edx" "dx" "dl")  (3 "rbx" "ebx" "bx" "bl")
             (4 "rsp" "esp" "sp" "spl") (5 "rbp" "ebp" "bp" "bpl")
             (6 "rsi" "esi" "si" "sil") (7 "rdi" "edi" "di" "dil")))
   _ (foldl (\ _ i
               ("r" + show i @ n
                  (xa-reg! n i 8, xa-reg! (n + "d") i 4,
                   xa-reg! (n + "w") i 2, xa-reg! (n + "b") i 1, 0)))
        0 '(8 9 10 11 12 13 14 15))
   _ (foldl (\ _ i (xa-reg! ("xmm" + show i) i 16, xa-reg! ("ymm" + show i) i 32, xa-reg! ("zmm" + show i) i 64, 0)) 0 ^16)
   ;; ah/ch/dh/bh share 4..7 with spl/bpl/sil/dil (REX tells them apart), so they sit 16 above
   _ (foldl (\ _ r (xa-reg! <r <>r 1, 0)) 0 '(("ah" 20) ("ch" 21) ("dh" 22) ("bh" 23)))
   (xa-reg nm) (xa-regs (name nm) @ r (two? r ? ['rg <r <>r]))    ; or ()
   (xa-regname o) (xa-names (<>o * 128 + <>>o))
   (xa-gpr? o) (<o = 'rg && <>>o < 16)
   (xa-cr s) (#s = 3 && s 0 = 99 && s 1 = 114 && digit? (s 2) ? ['cr (s 2 - 48)])
   (xa-dr s) (#s = 3 && s 0 = 100 && (s 1 = 98 || s 1 = 114) && 48 <= s 2 <= 55 ? ['dr (s 2 - 48)])   ; db or dr
   (xa-kr s) (#s = 2 && s 0 = 107 && 48 <= s 1 <= 55 ? ['kr (s 1 - 48)])
   (xa-sr s) (: (go l i) (? !(two? l) () (<l = s) ['sr i] (go >l (i + 1)))   ; es..gs = 0..5
              (go '("es" "cs" "ss" "ds" "fs" "gs") 0))
   ;; an immediate written as a C expression, `~(1 << 2)`
   (xa-expr? v) (#v > 0 && (v 0 = 40 || v 0 = 126 || ((v 0 = 45 || v 0 = 43) && #v > 1 && (v 1 = 40 || v 1 = 126))))

   ;; numerals: decimal or 0x-hex, optionally negative -- every byte, or it is not one
   (xa-hexd c) (hexv c @ v (v < 0 ? (scare 'as-hexdigit c) v))
   (xa-decv s) (foldl (a \ i \ a * 10 + s i - 48) 0 ^#s)
   (xa-hexv s) (foldl (a \ i \ a * 16 + xa-hexd (s i)) 0 ^#s)
   (xa-neg? s) (#s > 0 && s 0 = 45)
   (xa-hex? s) (#s >= 2 && s 0 = 48 && (s 1 = 120 || s 1 = 88))
   (xa-num s)  (? (xa-neg? s) -(xa-num (snip s 1 #s))
                  (xa-hex? s) (xa-hexv (snip s 2 #s))
                  (xa-decv s))
   (xa-allof? s p k) (#s @ n ((: (g i) (i >= n ? (n > k) (p (s i)) (g (i + 1)) 0)) k))
   (xa-num? s) (? (xa-neg? s) (xa-num? (snip s 1 #s))
                  (xa-hex? s) (xa-allof? s ghex? 2)
                  (xa-allof? s digit? 0))
   (xa-imm s) (xa-num? s ? (xa-num s) (scare 'as-badnum s))
   ;; a symbol, or a symbol with an offset either side: sym, sym+4, sym-8, 4+sym -> (sym . off)
   ;; a modified symbol is (mod sym) where a symbol goes: sym@tpoff (local exec, under fs),
   ;; sym@gottpoff (initial exec) and sym@gotpcrel (its got slot) at rip, sym@plt at rip or a
   ;; branch's target; the other modifiers scare
   xa-modok '(tpoff gottpoff gotpcrel plt)
   xa-modno '(tlsgd tlsld dtpoff dtpmod gotntpoff ntpoff indntpoff gotoff tlsdesc tlscall got gotplt pltoff gotpc size)
   (xa-at s) (: k ((: (g i q) (? (i >= #s) -1 (s i = 34) (g (i + 1) !q) (!q && s i = 64) i (g (i + 1) q))) 0 0)
                j ((: (g i) (i < #s && alpha? (s i) ? (g (i + 1)) i)) (k + 1))
                (k < 0 ? () [k j (name (lower (snip s (k + 1) j)))]))
   (xa-mod? s) (xa-at s @ a (two? a && elem (a 2) xa-modok))
   (xa-sym? sy) (nom? sy || (two? sy && elem <sy xa-modok))
   (xa-symtxt sy) (nom? sy ? (show sy) (show (sy 1) + "@" + show <sy))
   ; `$8+a@tpoff`: one spelling of the immediate whichever dialect read it
   (xa-modims v) (xa-symoff v @ so (name ((>so @ 0 "" (show >so + "+")) + xa-symtxt <so)))
   (xa-symoff s) (xa-at s @ a
                    (? (two? a && elem (a 2) xa-modok)
                       (xa-symoff0 (snip s 0 <a + snip s (a 1) #s) @ so ([(a 2) <so] . >so))
                       (two? a && elem (a 2) xa-modno) (scare 'as-symmod s)
                       (xa-symoff0 s)))
   ; a branch's sym@plt is its target, the call's plt32 the same either way -> sym, or ()
   (xa-plt s) (xa-at s @ a (two? a && a 2 = 'plt ?
                              (xa-symoff s @ so (>so = 0 && a 1 = #s ? <>(<so) (scare 'as-symmod s)))))
   (xa-symoff0 s) (: i ((: (g i) (? (i >= #s) -1 (s i = 43 || s i = 45) i (g (i + 1)))) 1)
                    (? (i < 0) (name (xa-unquote s) . 0)
                       (two? (xa-symlin s)) (xa-symlin s)
                       (xa-num? (snip s 0 i) && s i = 43)
                       (name (xa-unquote (snip s (i + 1) #s)) . xa-num (snip s 0 i))
                       (name (xa-unquote (snip s 0 i)) . xa-imm (snip s (s i @ 43 (i + 1) i) #s))))

   ;; the lexer: one line -> tokens (sym "s") (num n) (pct "reg") (lref n dir) (ch c) (op "<<")
   (galpha? c) (alpha? c || c = 95 || c = 46 || c >= 128)   ; a utf-8 byte is a name's, as gas takes it
   (gidc? c) (galpha? c || digit? c)
   (ghex? c) (hexv c >= 0)
   (gdecv s) (foldl (a \ i \ a * 10 + s i - 48) 0 ^#s)
   (ghexv s) (foldl (a \ i \ a * 16 + hexv (s i)) 0 ^#s)
   (gbin? c) (c = 48 || c = 49)
   (gbinv s) (foldl (a \ i \ a * 2 + s i - 48) 0 ^#s)
   (gtoks s) (: n #s
      (span i p) ((: (g j) (j < n && p (s j) ? (g (j + 1)) j)) i)
      ; C's integer suffixes past a numeral (`1U << 0`, a header shared with C), as llvm-mc and gas skip them
      (sfx j) (span j (c \ elem c [117 85 108 76]) @ k (k > j && (k >= n || !(gidc? (s k))) ? k j))
      (go i acc)
       (i >= n ? (rev acc)
          (s i @ c
             (? (blank? c) (go (i + 1) acc)
                (c = 48 && i + 2 < n && (s (i + 1) = 120 || s (i + 1) = 88) && ghex? (s (i + 2)))   ; 0x needs a digit
                 (span (i + 2) ghex? @ j (go (sfx j) (['num (ghexv (snip s (i + 2) j))] . acc)))
                (c = 48 && i + 2 < n && (s (i + 1) = 98 || s (i + 1) = 66) && gbin? (s (i + 2)))  ; 0b101, never the label 0b
                 (span (i + 2) gbin? @ j (go j (['num (gbinv (snip s (i + 2) j))] . acc)))
                (digit? c)
                 (: j (span i digit?) v (gdecv (snip s i j))
                    (j < n && (s j = 102 || s j = 98) && (j + 1 >= n || !(gidc? (s (j + 1)))) ?
                       (go (j + 1) (['lref v (s j)] . acc))
                       (go (sfx j) (['num v] . acc))))
                ; a character's code: 'a', gas's unclosed 'a, or an escape '\n'
                (c = 39 && i + 1 < n)
                 (go (xa-chq s i) (['num (s (i + 1) = 92 && i + 2 < n ? (s (i + 2) @ 110 10 116 9 114 13 98 8 102 12 118 11 97 7 48 0 e e) (s (i + 1)))] . acc))
                (galpha? c) (span i gidc? @ j (go j (['sym (snip s i j)] . acc)))
                ; a quoted name, as gcc's intel text spells every symbol
                (c = 34 && 0 <= xa-idx (snip s (i + 1) n) 34)
                 (xa-idx (snip s (i + 1) n) 34 @ k (go (i + k + 2) (['sym (snip s (i + 1) (i + k + 1))] . acc)))
                (c = 37 && i + 1 < n && galpha? (s (i + 1)))
                 (span (i + 1) gidc? @ j (go j (['pct (snip s (i + 1) j)] . acc)))
                ((c = 60 || c = 62 || c = 124 || c = 38) && i + 1 < n && s (i + 1) = c)   ; << >> || &&
                 (go (i + 2) (['op (snip s i (i + 2))] . acc))
                ((c = 33 || c = 61 || c = 60 || c = 62) && i + 1 < n && s (i + 1) = 61)   ; != == <= >=
                 (go (i + 2) (['op (snip s i (i + 2))] . acc))
                (go (i + 1) (['ch c] . acc)))))
      (go 0 ()))

   ;; immediate expressions, `$~(1 << 2)` and `#(3 << 20)`: each level answers (value . rest) or 'bad
   (gbad? x) (x = 'bad)
   (gprim ts) (!(two? ts) ? 'bad
       (<ts @ t
          (t @ ['num v] (v . >ts)
               ['ch 40] (gexpr >ts @ r
                           (gbad? r || !(two? >r) || !(<>r = '(ch 41)) ? 'bad (<r . >>r)))
               ['ch 126] (gprim >ts @ r (gbad? r ? 'bad ((<r ^ -1) . >r)))
               ['ch 45] (gprim >ts @ r (gbad? r ? 'bad (-<r . >r)))
               ['ch 33] (gprim >ts @ r (gbad? r ? 'bad ((<r = 0) . >r)))
               ['ch 43] (gprim >ts)
               'bad)))
   ; gas's ranks, not C's: || below &&, below the comparisons, below + -, below | & ^, below
   ; * / % << >>. a comparison answers -1 for true, || and && answer 1
   (gbinop t) (t @ ['op "||"] '(1 lor) ['op "&&"] '(2 land)
                   ['ch 62] '(3 gt) ['ch 60] '(3 lt) ['op ">="] '(3 ge) ['op "<="] '(3 le)
                   ['op "=="] '(3 eq) ['op "!="] '(3 ne)
                   ['ch 43] '(4 add) ['ch 45] '(4 sub)
                   ['ch 124] '(5 or) ['ch 94] '(5 xor) ['ch 38] '(5 and)
                   ['ch 42] '(6 mul) ['ch 47] '(6 div) ['ch 37] '(6 mod) ['op "<<"] '(6 shl) ['op ">>"] '(6 shr))
   (gapply op a b) (s64 (u64 (gapply1 op a b % 18446744073709551616)))   ; gas's 64-bit arithmetic
   (gapply1 op a b) (op @ 'lor (a != 0 || b != 0 ? 1 0) 'land (a != 0 && b != 0 ? 1 0)
                        'gt (a > b ? -1 0) 'lt (a < b ? -1 0) 'ge (a >= b ? -1 0) 'le (a <= b ? -1 0)
                        'eq (a = b ? -1 0) 'ne (a = b ? 0 -1)
                        'or (a | b) 'xor (a ^ b) 'and (a & b) 'shl (a << b) 'shr (u64 a >> b)
                        'add (a + b) 'sub (a - b) 'mul (a * b) 'div (a // b) (a % b))
   (gclimb lhs ts minp)
    (!(two? ts) ? (lhs . ts)
       (gbinop <ts @ b
          (!(two? b) || <b < minp ? (lhs . ts)
             (gprim >ts @ r
                (gbad? r ? 'bad
                   (gclimb <r >r (<b + 1) @ r2
                      (gbad? r2 ? 'bad (gclimb (gapply <>b lhs <r2) >r2 minp))))))))
   ; ..or constant arithmetic about one symbol, `K256+32*4`, read by its slope: (sym . off) | ()
   (xa-symlin s) (gtoks s @ ts
      (: ss (filter (t \ <t = 'sym) ts)
         (at v) (gexpr (map (t \ (<t @ 'sym ['num v] t)) ts) @ r (gbad? r || two? >r ? () <r))
         a (#ss @ 1 (at 0)) b (#ss @ 1 (at 1)) c (#ss @ 1 (at 2))
         (charm? a && charm? b && charm? c && b - a = 1 && c - b = 1 ? (name <>(ss 0) . a))))
   (gexpr ts) (gprim ts @ r (gbad? r ? 'bad (gclimb <r >r 1)))
   (gimm ts) (gexpr ts @ r (gbad? r || two? >r ? (scare 'gas-immediate ts) <r))   ; the whole run, or nothing
   ; a displacement that is a constant expression, `18*8`: [value], or () for anything naming a symbol
   (gconst s) (gtoks s @ ts
      (any (t \ elem <t '(sym lref pct)) ts ? () (gexpr ts @ r (gbad? r || two? >r ? () [<r]))))

   (xa-has? s c) ((: (g i) (? (i >= #s) 0 (s i = c) 1 (g (i + 1)))) 0)
   (xa-idx s c)  ((: (g i) (? (i >= #s) -1 (s i = c) i (g (i + 1)))) 0)
   (xa-trim s)   (: n #s
      a ((: (gl i) (i < n && blank? (s i) ? (gl (i + 1)) i)) 0)
      b ((: (gr j) (j > a && blank? (s (j - 1)) ? (gr (j - 1)) j)) n)
      (snip s a b))
   (xa-nows s) (string (filter (c \ !(blank? c)) (chars s)))
   ;; gcc quotes a symbol in its Intel output: "main", and "printf"@PLT -- splice the quotes out
   (xa-unquote s) (: j (#s >= 2 && s 0 = 34 ? (xa-idx (snip s 1 #s) 34) -1)
                     (j < 0 ? s (snip s 1 (j + 1) + snip s (j + 2) #s)))
   ;; '#' or '//' starts a comment to end of line -- outside a quoted string, where \" is no end
   (xa-decomment s) ((: (g i q) (? (i >= #s) s
                                    (q && s i = 92) (g (i + 2) q)
                                    (s i = 34) (g (i + 1) !q)
                                    (!q && (s i = 35 || (s i = 47 && i + 1 < #s && s (i + 1) = 47))) (snip s 0 i)
                                    (g (i + 1) q))) 0 0)
   ;; a statement ends at a newline or, outside quotes, at `;` -- as GNU has it
   (xa-lines s) (#s @ n
                   ((: (g i st q acc) (? (i >= n) (rev (snip s st n . acc))
                                         (q && s i = 92) (g (i + 2) st q acc)
                                         (s i = 34) (g (i + 1) st !q acc)
                                         (s i = 10 || s i = 59 && !q) (g (i + 1) (i + 1) 0 (snip s st i . acc))
                                         (g (i + 1) st q acc))) 0 0 0 ()))
   ;; split on a byte, trimming each field
   (xa-split s c) (#s @ n
                     ((: (g i st acc) (? (i >= n) (rev (xa-trim (snip s st n) . acc))
                                         (s i = c) (g (i + 1) (i + 1) (xa-trim (snip s st i) . acc))
                                         (g (i + 1) st acc))) 0 0 ()))
   ;; the operand list splits on top-level commas only: a memory operand carries its own inside
   ;; its parens or brackets
   (xa-oplist s) (#s @ n
                    ((: (g i st d acc)
                        (? (i >= n) (rev (xa-trim (snip s st n) . acc))
                           (s i = 40 || s i = 91) (g (i + 1) st (d + 1) acc)
                           (s i = 41 || s i = 93) (g (i + 1) st (d - 1) acc)
                           (s i = 39) (g (xa-chq s i) st d acc)
                           (s i = 44 && d = 0) (g (i + 1) (i + 1) 0 (xa-trim (snip s st i) . acc))
                           (g (i + 1) st d acc))) 0 0 0 ()))
   ;; past a character constant at i: 'c, 'c' or '\c'
   (xa-chq s i) (: j (i + 1 < #s && s (i + 1) = 92 ? (i + 3) (i + 2))
                   (j < #s && s j = 39 ? (j + 1) j))
   (xa-ops rest) (#rest @ 0 () (xa-oplist rest))
   (xa-cut s)   (: i (xa-idx s 32) j (xa-idx s 9)
                   (? (i < 0) j (j < 0) i (i < j) i j))
   (xa-mnem s)  (xa-cut s @ k (k < 0 ? s (snip s 0 k)))
   (xa-rest s)  (xa-cut s @ k (k < 0 ? "" (xa-trim (snip s k #s))))
   (xa-join sep l) (!(two? l) ? "" (foldl (\ a s (a + sep + s)) <l >l))

   ;; the operand size: stated by an AT&T suffix or an Intel PTR, else the first GPR's (the
   ;; destination's when it is one), else 0. a stated size that disagrees with it is a clash
   (xa-sfxw c) (c @ 98 1 119 2 108 4 113 8 0)
   (xa-wsfx w) (w @ 1 "b" 2 "w" 4 "l" 8 "q" "")
   (xa-gprw ops) (foldl (\ a o (a > 0 ? a (xa-gpr? o ? <>>o 0))) 0 ops)
   (xa-width sw ops)
      (xa-gprw ops @ rw
         (? (sw = 0) rw
            (rw > 0 && rw != sw) (scare 'as-widthclash [sw rw])
            sw))
   ;; a shift's count in cl says nothing of its width, which its destination does
   (xa-wops st ops) (elem st '(sal shl shr sar rol ror) ? [<ops] ops)
   ;; the stems that take an AT&T size suffix
   xa-sfxable '(mov add or and sub xor cmp test neg not inc dec push pop lea
                imul mul div idiv adc sbb sal shl shr sar rol ror shld shrd xchg bswap bsr bsf
                xadd cmpxchg bt bts btr btc tzcnt lzcnt popcnt movnti
                movabs cvttsd2si cvttss2si cvtsd2si cvtss2si cvtsi2sd cvtsi2ss)
   ;; the nullaries AT&T spells c<from>t<to>, and Intel c<from><to>; the middle keeps Intel's
   xa-att-nil {'cltq 'cdqe  'cltd 'cdq  'cqto 'cqo  'cwtl 'cwde  'cbtw 'cbw  'cwtd 'cwd
               'retq 'ret  'leaveq 'leave  'xlatb 'xlat
               'fildq 'fildll  'fistpq 'fistpll  'fisttpq 'fisttpll}   ; gcc's q for x87's ll
   xa-nil-att {'cdqe 'cltq  'cdq 'cltd  'cqo 'cqto  'cwde 'cwtl  'cbw 'cbtw  'cwd 'cwtd}
   ;; the string ops: Intel's names in the middle; AT&T spells the 4-byte ones with an l
   xa-strl {'movsl 'movsd 'cmpsl 'cmpsd 'stosl 'stosd 'lodsl 'lodsd 'scasl 'scasd 'insl 'insd 'outsl 'outsd}
   xa-strd {'movsd 'movsl 'cmpsd 'cmpsl 'stosd 'stosl 'lodsd 'lodsl 'scasd 'scasl 'insd 'insl 'outsd 'outsl}
   ;; the memory operand size an SSE mnemonic (and an indirect branch) implies: Intel spells it
   ;; as a PTR, AT&T not at all, and neither makes it the operand size
   xa-ptrfix {'movsd 8 'movss 4 'movq 8 'movd 4 'movaps 16 'movapd 16
          'movdqa 16 'movdqu 16 'movups 16 'movupd 16
          'addsd 8 'subsd 8 'mulsd 8 'divsd 8 'sqrtsd 8 'maxsd 8 'minsd 8
          'addss 4 'subss 4 'mulss 4 'divss 4 'sqrtss 4 'maxss 4 'minss 4
          'ucomisd 8 'comisd 8 'ucomiss 4 'comiss 4
          'xorpd 16 'xorps 16 'andpd 16 'andps 16 'andnpd 16 'orpd 16 'pxor 16
          'orps 16 'andnps 16 'pand 16 'pandn 16 'por 16
          'paddb 16 'paddw 16 'paddd 16 'paddq 16 'psubb 16 'psubw 16 'psubd 16 'psubq 16
          'pmullw 16 'pmulld 16 'pmuludq 16
          'addps 16 'subps 16 'mulps 16 'divps 16 'addpd 16 'subpd 16 'mulpd 16 'divpd 16
          'cmpeqps 16 'cmpltps 16 'cmpleps 16 'cmpneqps 16 'cmpnltps 16 'cmpnleps 16
          'cvtss2sd 4 'cvtsd2ss 8 'cvttsd2si 8 'cvttss2si 4 'cvtsd2si 8 'cvtss2si 4
          'pinsrb 1 'pextrb 1 'vpinsrb 1 'vpextrb 1 'pinsrw 2 'pextrw 2 'vpinsrw 2 'vpextrw 2
          'call 8 'jmp 8 'fldcw 2 'fnstcw 2 'fstcw 2 'fnstsw 2 'fstsw 2 'ldmxcsr 4 'stmxcsr 4}
   (xa-branch? mn) (elem mn '(call jmp))
   ;; push/pop of an immediate or memory are 64-bit unless sized: AT&T writes pushq $5, Intel push 5
   (xa-w64 mn w) (w = 0 && elem mn '(push pop) ? 8 w)
   (xa-xmm? ops) (foldl (\ a o (a > 0 ? a (<o = 'rg && <>>o = 16))) 0 ops)
   ;; the sign/zero-extend family: stem movs<src>/movz<src>, w the destination's
   (xa-ext? mn) (elem mn '(movsb movsw movsl movzb movzw))
   (xa-extsrc mn) (mn @ 'movsb 1 'movsw 2 'movsl 4 'movzb 1 2)
   (xa-ptrword w) (w @ 1 "BYTE" 2 "WORD" 4 "DWORD" 8 "QWORD" 10 "TBYTE" 16 "XMMWORD" "")
   (xa-ptrsz s) (s @ "byte" 1 "word" 2 "dword" 4 "qword" 8 "tbyte" 10 "xmmword" 16 0)
   ;; x87's memory forms: Intel names a stem and its PTR, AT&T the stem with a width letter, as
   ;; x64.l's rows are named. xa-x87m: stem and size -> AT&T's name; xa-x87i: back
   xa-x87m {} xa-x87i {}
   _ (each ('((fld (4 flds) (8 fldl) (10 fldt)) (fst (4 fsts) (8 fstl)) (fstp (4 fstps) (8 fstpl) (10 fstpt))
              (fild (2 filds) (4 fildl) (8 fildll)) (fist (2 fists) (4 fistl)) (fistp (2 fistps) (4 fistpl) (8 fistpll))
              (fisttp (2 fisttps) (4 fisttpl) (8 fisttpll)) (fbld (10 fbld)) (fbstp (10 fbstp)))
            + map (m \ [m [4 (name (show m + "s"))] [8 (name (show m + "l"))]]) '(fadd fmul fcom fcomp fsub fsubr fdiv fdivr)
            + map (m \ [m [2 (name (show m + "s"))] [4 (name (show m + "l"))]]) '(fiadd fimul ficom ficomp fisub fisubr fidiv fidivr))
           (r \ each >r (e \ (pin xa-x87m (name (show <r + "." + show <e)) (e 1), pin xa-x87i (e 1) [<r <e]))))
   ;; gas reads AT&T's register fsub/fsubr and fdiv/fdivr swapped where st(i) is the destination,
   ;; and a bare popping one (its SysV quirk), Intel's as the manual has them; the value keeps
   ;; AT&T's name, so Intel's text swaps on the way in and out
   xa-x87r {'fsub 'fsubr 'fsubr 'fsub 'fdiv 'fdivr 'fdivr 'fdiv 'fsubp 'fsubrp 'fsubrp 'fsubp 'fdivp 'fdivrp 'fdivrp 'fdivp}
   (xa-x87sw mn ops) (nom? (xa-x87r mn) && ((#ops = 2 && <(ops 0) = 'st && (ops 0) 1 != 0)
                                            || (#ops = 0 && elem mn '(fsubp fsubrp fdivp fdivrp)))
                      ? (xa-x87r mn) mn)

   ;; the line shapes both dialects share: blank, `name:`, `.directive tail`. a line answers
   ;; its items: none, one, or prefix words' and then the instruction's
   (xa-line raw insn)
      (xa-trim (xa-decomment raw) @ s
         (? (0 = #s) ()
            (s (#s - 1) = 58) [['label (name (xa-unquote (xa-trim (snip s 0 (#s - 1)))))]]
            (s 0 = 46)
            (: mn (xa-mnem s) rest (xa-rest s)
               (? (mn = ".globl" || mn = ".global") [['globl (name (xa-unquote rest))]]
                  (mn = ".intel_syntax" || mn = ".att_syntax") ()
                  [['dir mn rest]]))
            (: (pre mn rest acc)
                 (xa-prefix (name mn) @ pfx
                    (? !(nom? pfx) (rev (insn mn rest . acc))
                       (0 = #rest) (rev (['op pfx 0 ()] . acc))
                       (pre (xa-mnem rest) (xa-rest rest) (['op pfx 0 ()] . acc))))
               (pre (xa-mnem s) (xa-rest s) ()))))
   (xa-read s insn) (catmap (l \ (xa-line l insn)) (xa-lines s))
   (xa-show items line)
      (foldl (\ a it (a + (<it @ 'label (show <>it + ":\n")
                                'globl ("\t.globl\t" + show <>it + "\n")
                                'dir (<>>it @ r ("\t" + <>it + (#r @ 0 "" ("\t" + r)) + "\n"))
                                (line it))))
             "" items)

   ;; AT&T operands: %reg, $imm, $sym, disp(base,index,scale), sym(%rip), sym+4(%rip), *ind, label
   (at-reglook nm) (xa-reg nm @ r (two? r ? r (scare 'as-badreg nm)))
   ; a %reg field, or absent; a 16-bit one (bx bp si di) is marked +32
   (at-mreg f) (#f @ 0 -1 (at-reglook (snip f 1 #f) @ r (<>>r @ 2 (<>r + 32) <>r)))
   (at-w4? f) (1 < #f && f 0 = 37 && (at-reglook (snip f 1 #f) @ r <>>r = 4))
   (xa-mregname n) (n >= 32 ? (xa-names ((n - 32) * 128 + 2)) (xa-names (n * 128 + 8)))
   (at-operand t)
      (? (t 0 = 42) ['ind (at-operand (snip t 1 #t))]
         (t 0 = 37 && xa-has? t 58) (t @ ("%" + s + ":" + r)
                                       (at-operand (xa-trim r) @ o ['seg (name s) (<o @ 'abs ['mem -1 -1 1 <>o] o)]))
         ; x87's stack: %st, %st(i)
         (t 0 = 37 && starts? (xa-nows t) "%st" && (#(xa-nows t) = 3 || xa-nows t 3 = 40))
          (xa-nows t @ u ['st (#u @ 3 0 (xa-imm (snip u 4 (#u - 1))))])
         (t 0 = 37) (: nm (lower (xa-trim (snip t 1 #t))) cr (xa-cr nm) dr (xa-dr nm) sr (xa-sr nm) kr (xa-kr nm)   ; gas takes %Zmm14
                       (? (two? cr) cr (two? dr) dr (two? sr) sr (two? kr) kr (at-reglook nm)))
         (t 0 = 36) (snip t 1 #t @ v
                       (? (xa-num? v) ['im (xa-num v)]
                          (xa-mod? v) ['ims (xa-modims v)]
                          (xa-expr? v && two? (xa-symlin v)) ['ims (name v)]
                          (xa-expr? v) ['im (gimm (gtoks v))]
                          ; a constant expression: $4096/8, $-4*16
                          (two? (gconst v)) ['im <(gconst v)]
                          ; $1f / $1b: a numeric label's address, which gas-text names
                          (1 < #v && (v (#v - 1) = 102 || v (#v - 1) = 98) && xa-allof? (snip v 0 (#v - 1)) digit? 0)
                           ['ims (name v)]
                          (digit? (v 0) || xa-neg? v) (scare 'as-badnum v)
                          ['ims (name (xa-unquote v))]))
         (xa-has? t 40)
         (: op ((: (g i) (i < 1 || t i = 40 ? i (g (i - 1)))) (#t - 1))   ; the last paren: `(2f)(%rip)`
            d0 (xa-trim (snip t 0 op)) n0 #d0
            disp (1 < n0 && d0 0 = 40 && d0 (n0 - 1) = 41 ? (snip d0 1 (n0 - 1)) d0)
            inner (xa-nows (snip t (op + 1) (#t - 1)))
            cv (#disp @ 0 [0] (gconst disp))
            (inner @ "%rip" (two? cv ? ['rip () <cv]
                                (xa-symoff disp @ so ['rip <so >so]))
               (: fs (xa-split inner 44) k #fs
                  so (two? cv ? () (xa-symoff disp))   ; `table(,%rbx,8)`: an absolute symbol
                  d (two? cv ? <cv >so)
                  ; 32-bit address registers ride a seventh field, 'a32 (the symbol's slot () when none)
                  a32 (at-w4? <fs || (k > 1 && at-w4? (fs 1)))
                  (k > 3 ? (scare 'as-memform t)
                     (['mem (at-mreg <fs) (k < 2 ? -1 (at-mreg (fs 1)))
                            (k < 3 ? 1 (xa-imm (fs 2))) d]
                      + (? (two? so) [<so] a32 [()]) + (a32 ? ['a32]))))))
         (xa-num? t) ['abs (xa-num t)]
         (nom? (xa-plt t)) ['plt (xa-plt t)]
         (xa-mod? t) (xa-symoff t @ so ['mem -1 -1 1 >so <so])
         ['lbl (name (xa-unquote t))])
   ;; ..which the instruction settles: a branch's target, else memory at that address
   xa-conds '(o no b ae e ne be a s ns p np l ge le g c nc z nz na nae nb nbe ng nge nl nle pe po)
   (xa-cc? mn) (show mn @ t (#t > 1 && t 0 = 106 && elem (name (snip t 1 #t)) xa-conds))
   (xa-abs mn o) (? (<o = 'plt) (xa-branch? mn || xa-cc? mn ? ['lbl <>o] (scare 'as-symmod (show <>o + "@plt")))
                    !(<o = 'abs) o
                    (xa-branch? mn || xa-cc? mn) ['lbl <>o]
                    ['mem -1 -1 1 <>o])
   ;; the mnemonic: a size suffix off a suffixable stem, the extend family, the nullaries
   (at-mnw s) (: n #s l (name s)
      (? (xa-att-nil l) [(xa-att-nil l) 0]
         (n = 6 && (starts? s "movs" || starts? s "movz")
            && (xa-sfxw (s 4) @ 0 0 8 0 1) && xa-sfxw (s 5) > 0)
         [(name (snip s 0 5)) (xa-sfxw (s 5))]
         (: w (n < 2 ? 0 (xa-sfxw (s (n - 1)))) st (w @ 0 'x (name (snip s 0 (n - 1))))
            (w > 0 && elem st xa-sfxable ? [st w] [l 0]))))
   (at-insn mn rest)
      (: mw (at-mnw mn) st <mw ops (map (xa-abs st) (rev (map at-operand (xa-ops rest))))
         (? (xa-branch? st) ['op st 0 ops]
            (!(two? ops) && nom? (xa-strl st)) ['op (xa-strl st) 0 ()]
            (st = 'mov && xa-xmm? ops) ['op (mw 1 @ 4 'movd 'movq) (xa-gprw ops) ops]
            (xa-ext? st) ['op st (xa-width (mw 1) [<ops]) ops]
            ['op st (xa-w64 st (xa-width (mw 1) (xa-wops st ops))) ops]))
   (att-read s) (xa-read s at-insn)

   (at-off n) (n @ 0 "" ((n > 0 ? "+" "") + show n))
   (at-op o)
      (<o @ 'rg ("%" + xa-regname o)
            'cr ("%cr" + show <>o)
            'dr ("%db" + show <>o)
            'kr ("%k" + show <>o)
            'sr ("%" + snip "escsssdsfsgs" (2 * <>o) (2 * <>o + 2))
            'st ("%st(" + show <>o + ")")
            'im ("$" + show <>o)
            'ims ("$" + show <>o)
            'lbl (show <>o)
            'rip ((xa-sym? <>o ? (xa-symtxt <>o + at-off <>>o) (show <>>o)) + "(%rip)")
            'ind ("*" + at-op <>o)
            'seg ("%" + show <>o + ":" + at-op <>>o)
            (: b (o 1) ix (o 2) sc (o 3) d (o 4) sy (5 < #o ? (o 5))   ; sy: a symbol displacement
               (b < 0 && ix < 0 ? (xa-sym? sy ? (xa-symtxt sy + at-off d) (show d))
                  ((? (xa-sym? sy) (xa-symtxt sy + at-off d) (d = 0 && b >= 0) "" (show d))
                   + "(" + (b < 0 ? "" ("%" + xa-mregname b))
                   + (ix < 0 ? "" (",%" + xa-mregname ix + (sc @ 1 "" ("," + show sc))))
                   + ")"))))
   (at-mn mn w ops)
      (? (xa-nil-att mn) (show (xa-nil-att mn))
         (!(two? ops) && nom? (xa-strd mn)) (show (xa-strd mn))
         (xa-ext? mn && two? ops) (show mn + xa-wsfx w)
         (w > 0 && elem mn xa-sfxable && xa-gprw ops = 0) (show mn + xa-wsfx w)
         (show mn))
   (att-show items)
      (xa-show items (it \ (: mn (it 1) w (it 2) ops (it 3)
                             ("\t" + at-mn mn w ops
                              + (two? ops ? ("\t" + xa-join ", " (map at-op (rev ops))) "") + "\n"))))

   ;; Intel operands: reg, imm, OFFSET [FLAT:]sym, [SIZE PTR] disp[base+index*scale], sym[rip],
   ;; [rip+sym+4], label. an operand comes back as (ptr-size . operand), size 0 when no PTR
   (in-ptr l)                                   ; -> (size . rest), from the lowercased text
      (: k (xa-cut l)
         sz (k < 0 ? 0 (xa-ptrsz (snip l 0 k)))
         r  (sz @ 0 "" (xa-trim (snip l k #l)))
         (r @ ("ptr" + (q && sz > 0)) (sz . xa-trim q) (0 . l)))
   (in-term t)                                    ; one bracket term -> (ix enc sc) (rg enc) (n v) (sym s) (rip)
      (t @ "rip" ['rip]
         (a + "*" + b) (: ra (xa-reg a) rb (xa-reg b)
                           (? (two? ra) ['ix <>ra (xa-imm b)]
                              (two? rb) ['ix <>rb (xa-imm a)]
                              (scare 'as-memform t)))
         (? (xa-num? t)) ['n (xa-num t)]
         (? (xa-mod? t)) ['sym <(xa-symoff t)]
         (xa-reg t @ r (two? r ? ['rg <>r] ['sym (name (xa-unquote t))])))
   ;; split the bracket's inside on + and -, each term with its sign
   (in-terms s) (#s @ n
                   ((: (g i st sg acc)
                       (? (i >= n) (rev ((sg . snip s st n) . acc))
                          (i > st && (s i = 43 || s i = 45))
                          (g (i + 1) (i + 1) (s i @ 45 -1 1) ((sg . snip s st i) . acc))
                          (i = st && s i = 45) (g (i + 1) (i + 1) -1 acc)
                          (i = st && s i = 43) (g (i + 1) (i + 1) 1 acc)
                          (g (i + 1) st sg acc))) 0 0 1 ()))
   (in-mem u)
      (: i (xa-idx u 91) j (xa-idx u 93)
         pre0 (xa-nows (snip u 0 i)) inner (xa-nows (snip u (i + 1) j))
         sg (xa-has? pre0 58 ? (name (snip pre0 0 (xa-idx pre0 58))))      ; a segment: fs:[..]
         pre (nom? sg ? (snip pre0 (xa-idx pre0 58 + 1) #pre0) pre0)
         (wrap o) (nom? sg ? ['seg sg o] o)
         st {}                                    ; 'b 'ix 'sc 'd 'sym 'rip
         _ (pins st 'b -1 'ix -1 'sc 1 'd 0 'sym () 'rip 0)
         (take! sg t)
            (in-term t @ tm
               (<tm @ 'rip (pin st 'rip 1)
                     'n (pin st 'd (peep st 'd 0 + sg * <>tm))
                     'ix (pins st 'ix <>tm 'sc <>>tm)
                     'sym (pin st 'sym <>tm)
                     (peep st 'b -1 < 0 ? (pin st 'b <>tm) (pins st 'ix <>tm 'sc 1))))
         ((? (0 = #pre) 0
             (xa-num? pre) (pin st 'd (xa-num pre))
             (xa-symoff pre @ so (pins st 'sym <so 'd >so))),
          foldl (\ _ p (take! <p >p)) 0 (in-terms inner),
          (? (peep st 'rip 0) (wrap ['rip (st 'sym) (peep st 'd 0)])
             (two? (st 'sym)) (wrap ['mem (peep st 'b -1) (peep st 'ix -1) (peep st 'sc 1) (peep st 'd 0) (st 'sym)])
             (nom? (st 'sym)) (scare 'as-symdisp u)
             (wrap ['mem (peep st 'b -1) (peep st 'ix -1) (peep st 'sc 1) (peep st 'd 0)]))))
   (in-operand mn0 t)                           ; -> (ptr-size . operand); mn0 settles a bare number
      (: l (lower t) p (in-ptr l) sz <p tail >p u (xa-nows l)
         (? ; gcc's call or jmp through memory: [QWORD PTR "f"@GOTPCREL[rip]], the operand in brackets
            (u 0 = 91 && u (#u - 1) = 93 && xa-has? (snip u 1 (#u - 1)) 91) (xa-trim t @ w (in-operand mn0 (snip w 1 (#w - 1))))
            (u = "st") (0 . ['st 0])
            (starts? u "st(") (0 . ['st (xa-imm (snip u 3 (#u - 1)))])
            (starts? l "offset ")
            (: v (xa-trim (snip t 7 #t))
               v' (starts? (lower v) "flat:" ? (xa-trim (snip v 5 #v)) v)
               (0 . ['ims (xa-mod? v' ? (xa-modims v') (name (xa-unquote v')))]))
            (xa-has? t 91) (sz . in-mem (snip t (#t - #tail) #t))
            (xa-has? tail 58)                                     ; QWORD PTR fs:40 -- a segment, an address
            (tail @ (s + ":" + r) (sz . ['seg (name s) (xa-mod? r ? (xa-symoff r @ so ['mem -1 -1 1 >so <so]) ['mem -1 -1 1 (xa-imm r)])]))
            (sz > 0) (scare 'as-segment t)
            (xa-num? t) (0 . [(xa-branch? mn0 || xa-cc? mn0 ? 'lbl 'im) (xa-num t)])
            (xa-expr? t) (0 . ['im (gimm (gtoks t))])
            (: r (xa-reg t) cr (xa-cr t) dr (xa-dr t) kr (xa-kr t)
               (? (two? r) (0 . r) (two? cr) (0 . cr) (two? dr) (0 . dr) (two? kr) (0 . kr)
                  (nom? (xa-plt t)) (xa-branch? mn0 || xa-cc? mn0 ? (0 . ['lbl (xa-plt t)]) (scare 'as-symmod t))
                  (0 . ['lbl (name (xa-unquote t))])))))
   (in-insn mn rest)
      (: l0 (name (lower mn)) prs (map (in-operand l0) (xa-ops rest))
         ops (map cup prs)
         l (xa-x87sw l0 ops)
         psz (foldl (\ a p (a > 0 ? a <p)) 0 prs)
         x87 (xa-x87m (name (show l + "." + show psz)))
         (? (xa-att-nil l) ['op (xa-att-nil l) 0 ops]
            (nom? x87) ['op x87 0 ops]
            (xa-branch? l) ['op l 0 (map (o \ (<o = 'rg || <o = 'mem || <o = 'rip ? ['ind o] o)) ops)]
            (elem l '(movsx movzx movsxd))
            (: src (ops 1)
               sw (? (l = 'movsxd) 4 (xa-gpr? src) <>>src (psz > 0) psz (scare 'as-extsrc rest))
               st (name ((l @ 'movzx "movz" "movs") + xa-wsfx sw))
               ['op st (xa-width 0 [<ops]) ops])
            (xa-ptrfix l) ['op l (xa-gprw ops) ops]
            ['op l (xa-w64 l (xa-width (l @ 'lea 0 psz) (xa-wops l ops))) ops]))
   (intel-read s) (xa-read s in-insn)

   (in-mem-op o)
      (<o @ 'rip ("[rip" + (xa-sym? <>o ? ("+" + xa-symtxt <>o + at-off <>>o) (<>>o < 0 ? (show <>>o) ("+" + show <>>o))) + "]")
            (: b (o 1) ix (o 2) sc (o 3) d (o 4) sy (5 < #o ? (o 5))
               bs (b < 0 ? "" (xa-mregname b))
               xs (ix < 0 ? "" ((#bs @ 0 "" "+") + xa-mregname ix + (sc @ 1 "" ("*" + show sc))))
               bare (0 = #bs && 0 = #xs)
               ds (? (d = 0 && !bare) ""
                     (d < 0 || bare) (show d)
                     ("+" + show d))
               ; a symbol leads the brackets, gas's table[rbx*8] (in-mem reads none back)
               ((xa-sym? sy ? (xa-symtxt sy) "") + "[" + bs + xs + ds + "]")))
   (in-ptrsz mn w k)                        ; the PTR a memory operand at slot k of mn takes
      (? (xa-ext? mn && k = 1) (xa-extsrc mn)
         (xa-ptrfix mn) (xa-ptrfix mn)
         (two? (xa-x87i mn)) (xa-x87i mn 1)
         (mn = 'lea) 0
         w)
   (in-op mn w o k)
      (<o @ 'rg (xa-regname o)
            'cr ("cr" + show <>o)
            'dr ("dr" + show <>o)
            'kr ("k" + show <>o)
            'sr (snip "escsssdsfsgs" (2 * <>o) (2 * <>o + 2))
            'st ("st(" + show <>o + ")")
            'im (show <>o)
            'ims ("OFFSET FLAT:" + show <>o)
            'lbl (show <>o)
            'ind (in-op mn w <>o k)
            'seg (in-ptrsz mn w k @ sz
                    ((sz > 0 ? (xa-ptrword sz + " PTR ") "") + show <>o + ":" + in-mem-op <>>o))
            (in-ptrsz mn w k @ sz
               ((sz > 0 ? (xa-ptrword sz + " PTR ") "") + in-mem-op o)))
   (in-mn mn ops)
      (? (xa-ext? mn && two? ops) (mn @ 'movsl "movsxd" (starts? (show mn) "movz" ? "movzx" "movsx"))
         (two? (xa-x87i mn)) (show <(xa-x87i mn))
         (show (xa-x87sw mn ops)))
   (intel-show items)
      ("\t.intel_syntax noprefix\n"
       + xa-show items (it \ (: mn (it 1) w (it 2) ops (it 3)
                               ("\t" + in-mn mn ops
                                + (two? ops ? ("\t" + xa-join ", " (map (i \ (in-op mn w (ops i) i)) ^#ops)) "")
                                + "\n"))))

   ;;; the lay: the value by x64.l's table to the byte/fixup item stream, for obj.l and link.l,
   ;;; at the mode (64, or i386's 32 and 16). branches are near, never relaxed
   (as-regn o) (<>o >= 16 ? (<>o - 16) <>o)            ; a register operand's encoding number (ah..bh: 4..7)
   (as-regw o) (<o @ 'rg <>>o 0)                      ; ... and its width, 0 if it isn't one
   ;; the address size outside an operand: 67 where memory's registers are not the segment's
   ;; width. dialect.l marks a 16-bit address register +32 (bx bp si di: 35 37 38 39), and
   ;; 32-bit ones by a seventh field, 'a32, which a 64-bit segment lays as 67
   (as-a16? o) (<o = 'mem && (o 1 >= 32 || o 2 >= 32))
   (as-abs? o) (<o = 'mem && o 1 < 0 && o 2 < 0)
   (as-a32? o) (6 < #o && o 6 = 'a32)
   (as-asz md o) (? !(<o = 'mem) ()
                    (md = 64) (as-a32? o ? '(103))
                    (as-a16? o) (md @ 32 '(103))
                    (as-abs? o) ()
                    (md @ 16 '(103)))

   ;; jcc -> the low byte of 0F 8x
   as-cc {'jo 128 'jno 129 'jb 130 'jc 130 'jnae 130 'jae 131 'jnb 131 'jnc 131
          'je 132 'jz 132 'jne 133 'jnz 133 'jbe 134 'jna 134 'ja 135 'jnbe 135
          'js 136 'jns 137 'jp 138 'jpe 138 'jnp 139 'jpo 139
          'jl 140 'jnge 140 'jge 141 'jnl 141 'jle 142 'jng 142 'jg 143 'jnle 143}
   ;; the rel8-only branches -> their opcode
   as-loops {'loop 226 'loope 225 'loopz 225 'loopne 224 'loopnz 224 'jecxz 227 'jrcxz 227 'jcxz 227}

   ;; an immediate spelled unsigned in w bytes, as the signed value those bytes hold
   (as-sx w v) (1 << 8 * w @ f (v >= f // 2 && v < f ? (v - f) (w < 4 && -f < v && v < -(f // 2)) ? (v + f) (w @ 4 (as-lo32 v) v)))
   ; a dword's constant of 64 bits whose high half is all ones, or a negative past -2^31: its low dword, as gas
   (as-lo32 v) (: hi (1 << 32) s ((hi - 1) * hi < v && v < hi * hi ? (v - hi * hi) v)
                  (-hi < s && s < -(hi // 2) ? (s + hi) s))
   ;; a string op spelled with its operands: they say only the source's override and the
   ;; address size, laid ahead of the table's bare row as gas does. () when the line is not one
   as-bmi '(andn bzhi bextr pdep pext mulx sarx shlx shrx rorx blsr blsmsk blsi)
   ; pclmulqdq's spellings of its immediate, which halves it multiplies
   as-clmul {'pclmullqlqdq 0 'pclmulhqlqdq 1 'pclmullqhqdq 16 'pclmulhqhqdq 17}
   ; a cmov/set condition -> jcc's low byte, past a width suffix if it carries one; none is 0
   (as-ccl nm k) (: c (snip nm k #nm) v (peep as-cc (name ("j" + c)) 0)
                    (0 < v || #c < 2 ? v (peep as-cc (name ("j" + snip c 0 (#c - 1))) 0)))
   (as-symw o k) (xa-symoff (show <>o) @ so (as-modfix so (fix k (k @ 2 'abs16 'abs32) <so >so)))   ; `$sym+k` -> its fix of k bytes
   (as-syms o) (xa-symoff (show <>o) @ so (as-modfix so (fix 4 'abs32s <so >so)))      ; ..a dword the cpu sign-extends (64-bit mode)
   ; a tls symbol's field is its elf relocation: R_X86_64_TPOFF32 23, R_X86_64_GOTTPOFF 22
   ; ..a tls symbol's: TPOFF32, or GOTTPOFF; a got slot or a plt only at rip
   (as-modfix so f) (? (atom? <so) f
                       (elem <<so '(gotpcrel plt)) (scare 'as-symmod (xa-symtxt <so))
                       (fix 4 ['elf (<<so @ 'gottpoff 22 23)] <><so >so))
   ;; a rip symbol's modifier: its relocation once the bytes ahead of its field are laid,
   ;; measured from the field's end past any immediate (riptail's)
   (as-ripmod bs) ((: (go pre l) (l @ (b . r) (fix? b && two? (fix-k b) && <(fix-k b) = 'rip ?
                                               (fix 4 ['elf (as-ripn <>(fix-k b) (rev pre))] (b 3) (b 4 - 4 - x6blen r) . r)
                                               (b . go (b . pre) r)))) () bs)
   (as-ripn m pre) (m @ 'gottpoff 22 'plt 4 (as-gotpcx pre))
   ; gas's got load: gotpcrelx where a link may relax it (mov, test, a binop into a register, or
   ; call, jmp, push through the slot), rex_gotpcrelx past a rex; gotpcrel past 66, 0f or a vex
   (as-gotpcx pre) (: n #pre op (pre (n - 2)) rg (pre (n - 1) >> 3 & 7) hd (snip pre 0 (n - 2))
                      (? (any (c \ elem c [15 98 102 143 196 197]) hd) 9
                         (elem op [3 11 19 27 35 43 51 59 133 139] || op = 255 && elem rg [2 4 6])
                          (any (c \ 64 <= c && c <= 79) hd ? 42 41)
                         9))
   ;; x87: a waiting form is 9b ahead of its fn twin; these take st(1), or it beside the top, when
   ;; at&t names fewer
   as-x87w {'fstcw 'fnstcw 'fstsw 'fnstsw 'fstenv 'fnstenv 'fsave 'fnsave 'finit 'fninit 'fclex 'fnclex}
   as-x87d '(fld fst fstp fxch ffree fucom fucomp fcom fcomp fcomi fcomip fucomi fucomip faddp fmulp fsubp fsubrp fdivp fdivrp)
   as-strs '(movs stos lods cmps scas ins outs)
   (as-stro md mn ops)
    (#ops != 2 ? ()
       (: t (show mn) n #t stem (name (snip t 0 (n - 1)))
          sw (t (n - 1) @ 98 1 119 2 108 4 113 8 0)
          (bare o) (two? o && <o = 'seg ? <>>o o)
          (lane o) (bare o 1 % 32)
          ; beside the memory, stos lods scas name the accumulator and ins outs %dx, or (%dx)
          (port? o) (o = ['rg 2 2] || <o = 'mem && >o = [34 -1 1 0])
          (reg? o) (elem stem '(ins outs) ? (port? o) (<o = 'rg && as-regn o = 0 && as-regw o = sw))
          ms (filter (o \ <(bare o) = 'mem && !(reg? o)) ops)
          (? (sw = 0 || nelem stem as-strs) ()
             !(#ms = (elem stem '(movs cmps) ? 2 1) && all (o \ <(bare o) = 'mem || reg? o) ops) ()
             (: src (filter (o \ lane o = 6) ms)
                sg (two? src && <<src = 'seg ? <><src 'ds)
                (!(all (o \ elem (lane o) '(6 7)) ms) ? (scare 'as-strop ops)
                   (as-asz md (bare <ms)                  ; 67 ahead of the override, as llvm
                    + (sg @ 'ds () [(sg @ 'fs 100 'gs 101 'es 38 'cs 46 'ss 54 (scare 'as-strop ops))])
                    + (as-tab md (name (show stem + (sw @ 1 "b" 2 "w" 4 "d" "q"))) 0 () @ b
                         (two? b ? b (scare 'as-strop ops)))))))))
   ; BMI's names, a width suffix past them
   ;; an instruction of the value: (op mn w ops), ops destination first. movabs keeps its 64-bit field; a high-byte register (16 up) lays as 4..7
   (as-instr it) (as-instrm 64 it)
   ;; ah..bh share their slots with spl..dil, which a REX selects: one beside a REX is refused,
   ;; as gas refuses it, where laying it would name the other register
   (as-hb? o) (two? o && <o = 'rg && <>>o = 1 && <>o >= 16)
   (as-rexed? bs) (: (go l) (? (atom? l) 0 !(charm? <l) 0
                                (elem <l [38 46 54 62 100 101 102 103 240 242 243]) (go >l)
                                (64 <= <l <= 79))
                     (go bs))
   (as-instrm md it)
    (as-instrm1 md it @ bs
       (md = 64 && any as-hb? (it 3) && as-rexed? bs ? (scare 'as-highbyte-rex (it 1)) bs))
   ;; movabs keeps its 64-bit field, as gas and llvm: rex.w b8+r io, or a0..a3 by a moffs64
   (as-movabs ops)
    (: (r8 r) [(72 + (r >> 3 & 1)) (184 + (r & 7))]
       (ad m) (#m > 5 ? [(fix 8 'abs64 (m 5) (m 4))] (le64 (m 4)))
       (pf w) (w @ 8 [72] 2 [102])
       ; a %fs:-style override ahead of the rest
       (bare m) (two? m && <m = 'seg ? (m 2) m)
       (sg m) (two? m && <m = 'seg ? (m 1 @ 'fs [100] 'gs [101] 'es [38] 'cs [46] 'ss [54] 'ds [62]))
       (moffs? m) (bare m @ b (two? b && <b = 'mem && b 1 < 0 && b 2 < 0))
       (ops @ [['rg r 8] ['im v]] (whole? v ? (r8 r + le64 v))
              [['rg r 8] ['ims s]] (r8 r + [(xa-symoff (show s) @ so (as-modfix so (fix 8 'abs64 <so >so)))])
              [['rg 0 w] m] (moffs? m ? (sg m + pf w + [(w @ 1 160 161)] + ad (bare m)))
              [m ['rg 0 w]] (moffs? m ? (sg m + pf w + [(w @ 1 162 163)] + ad (bare m)))))
   (as-instrm1 md it)
    (: mn (it 1 @ 'movabs 'mov (it 1)) w (it 2) ops0 (it 3)
     ; a %fs:/%gs: operand: the override byte ahead of the same instruction over the bare operand
     sg (foldl (\ a o (? (two? a) a (two? o && <o = 'seg) o ())) () ops0)
     ; a bare symbol a non-branch reads is memory at that address (no %rip)
     br? (xa-branch? mn || xa-cc? mn || elem mn '(calll callw jmpl jmpw) || charm? (as-loops mn))
     (nosp s) ((: (g i a) (i >= #s ? a (g (i + 1) (s i @ 32 a (a + string (s i)))))) 0 "")
     ops1 (map (o \ (<o = 'lbl && !br? ? (xa-symoff (nosp (show <>o)) @ so ['mem -1 -1 1 >so <so]) o)) ops0)
     ; imul $k, %r is imul $k, %r, %r; xchg of two registers keeps the destination in reg, as llvm
     ops (? (mn = 'imul && #ops1 = 2 && <(ops1 0) = 'rg && elem <(ops1 1) '(im ims)) [(ops1 0) (ops1 0) (ops1 1)]
            (mn = 'xchg && #ops1 = 2 && all (o \ <o = 'rg) ops1) (rev ops1)
            ops1)
     (? (md = 64 && it 1 = 'movabs && two? (as-movabs ops)) (as-movabs ops)
        (two? (as-stro md mn ops0)) (as-stro md mn ops0)
        (two? sg) ([(<>sg @ 'fs 100 'gs 101 'es 38 'cs 46 'ss 54 62)]
                   + as-instrm1 md ['op (it 1) w (map (o \ (two? o && <o = 'seg ? <>>o o)) ops0)])
        (two? (as-tab md mn w ops)) (as-tab md mn w ops)
        (#ops @ 0 (scare 'as-op0 [mn md])
             1 (elem mn '(neg not inc dec) && w = 0 ? (scare 'as-nowidth [mn <ops]) (scare 'as-op1 mn))
             2 (scare 'as-op2 [mn ops])
             n (scare 'as-arity [mn n]))))
   ;; the table's lay (x64-encm), the value in its terms: a cc alias by its number, an immediate
   ;; signed at the width, $sym a fix of the immediate's field, a rip symbol its rel32. a width
   ;; the text left 0 is the one width that lays, if one does; movd's is its name's. () where the table has no row;
   ;; branches stay the encoders' above. an sse compare's predicate spelled in its name is
   ;; its immediate
   (as-cmpp p) (p @ "eq" 0 "lt" 1 "le" 2 "unord" 3 "neq" 4 "nlt" 5 "nle" 6 "ord" 7 -1)
   ; ..as are pclmulqdq's halves
   (as-cmpn t) (? (charm? (as-clmul (name t))) ['pclmulqdq (as-clmul (name t))]
                  (#t > 1 && t 0 = 118 && charm? (as-clmul (name (snip t 1 #t)))) ['vpclmulqdq (as-clmul (name (snip t 1 #t)))]
                  (#t > 5 && starts? t "cmp") (as-cmpp (snip t 3 (#t - 2)) @ k (k < 0 ? () [(name ("cmp" + snip t (#t - 2) #t)) k])) ())
   (as-tabn mn)
    (show mn @ t
       (? (mn = 'sal) 'shl
          (starts? t "cmov") (as-ccl t 4 @ v (0 < v ? (x6t-ccn "cmov" (v - 128)) mn))
          (starts? t "set") (as-ccl t 3 @ v (0 < v ? (x6t-ccn "set" (v - 128)) mn))
          (starts? t "j") (as-ccl t 1 @ v (0 < v ? (x6t-ccn "j" (v - 128)) (as-brn mn)))
          (#t > 3 && elem (t (#t - 1)) [108 113] && elem (name (snip t 0 (#t - 1))) as-bmi) (name (snip t 0 (#t - 1)))
          (elem mn '(inb inw inl outb outw outl sgdtl sgdtw sidtl sidtw lgdtl lgdtw lidtl lidtw crc32b crc32w crc32l crc32q))
           (name (snip t 0 (#t - 1)))
          (as-sfx mn) (name (snip t 0 (#t - 1)))
          (mn @ 'wait 'fwait 'fildq 'fildll 'fistpq 'fistpll 'fisttpq 'fisttpll (as-brn mn))))
   ; the nullaries a suffix sizes, and a suffix's width
   (as-sfx mn) (show mn @ t (#t > 3 && elem (t (#t - 1)) [119 108 113] && elem (name (snip t 0 (#t - 1))) '(pushf popf pusha popa ret lret iret leave)))
   (as-sw t) (t (#t - 1) @ 98 1 119 2 108 4 113 8 0)
   (as-brn mn) (mn @ ('callw || 'calll || 'callq) 'call ('jmpw || 'jmpl || 'jmpq) 'jmp ('ljmpw || 'ljmpl) 'ljmp
                     ('lcallw || 'lcalll) 'lcall 'loopz 'loope 'loopnz 'loopne
                     ('jecxz || 'jcxz) 'jrcxz mn)
   ;; a branch's target: rel8 for loop and jrcxz, else the operand's width, pc-relative
   (as-bro md tn ow o) (? (<o != 'lbl) o
                          (elem tn '(loop loope loopne jrcxz)) ['lbl (fix 1 'pc8 <>o 0)]
                          ['lbl (ow @ 2 (fix 2 'rel16 <>o 0) (fix 4 (md @ 64 'rel32 'pc32) <>o 0))])
   (as-tabo md w o)
    (<o @ 'im (atom? <>o && !(nom? <>o) && 0 < w && w <= 8 ? ['im (as-sx w <>o)] o)
          'ims ['im (md = 64 && w = 8 ? (as-syms o) (as-symw o (w @ 2 2 4)))]
          'rip (? (nom? <>o) ['rip () (fix 4 'rel32 <>o <>>o)]
                  (two? <>o) ['rip () (fix 4 ['rip <<>o] <>(<>o) <>>o)]   ; as-ripmod lays its kind
                  ['rip () <>>o])
          'ind ['ind (<(o 1) @ 'lbl (xa-symoff (show <>(o 1)) @ so ['mem -1 -1 1 >so <so]) (as-tabo md w <>o))]
          o)
   (as-tab md mn w0 ops)
    (: rip? (any (o \ <o = 'rip || <o = 'ind && <(o 1) = 'rip) ops)
       cp (as-cmpn (show mn))
       ; a bare string op's l is Intel's d
       st (show mn @ t (#ops = 0 && #t > 3 && t (#t - 1) = 108 && elem (name (snip t 0 (#t - 1))) as-strs))
       tn (? (two? cp) <cp (mn = 'int && ops = [['im 3]]) 'int3
             st (show mn @ t (name (snip t 0 (#t - 1) + "d")))
             (as-tabn mn))
       ; a push's or pop's width unsuffixed, or the reader's 8 outside 64, is the segment's
       pp? (elem tn '(push pop pushf popf)) dw (? (md = 64) 8 (md = 16) 2 4)
       ; a descriptor table's or a sized nullary's width is its suffix's, crc32's its source's;
       ; a port's, int3's and a string op's the row's own
       w (? (as-sfx mn || elem tn '(sgdt sidt lgdt lidt crc32) && mn != tn) (as-sw (show mn))
            (tn = 'crc32) (#ops = 2 && <(ops 1) = 'rg ? (as-regw (ops 1)) 0)
            (pp? && md != 64 && w0 = 8) 0
            (st || elem tn '(in out int3)) 0
            w0)
       ; a branch's operand size by its suffix: callw jmpw 2, calll jmpl 4
       ow (mn @ ('callw || 'jmpw || 'ljmpw || 'lcallw) 2 ('calll || 'jmpl || 'ljmpl || 'lcalll) 4 (md @ 16 2 4))
       bw (? (md = 64) 0 (ow = dw) 0 ow)
       ; the blends' and sha256rnds2's xmm0 is the row's own
       ops1 (elem tn '(pblendvb blendvps blendvpd sha256rnds2) && #ops = 3 && last ops = ['rg 0 16] ? (snip ops 0 2) ops)
       ; int $3 is int3, as gas and llvm lay it
       os (tn @ 'int3 () (map (as-bro md tn ow) (two? cp ? (ops1 + [['im (cp 1)]]) ops1)))
       (enc1 w os) (x64-encm md tn w (map (as-tabo md w) os) 0 @ b (rip? ? (as-ripmod (riptail b)) b))
       (enc w) (enc1 w os)
       wt (as-x87w mn)
       sts (#ops @ 0 [[['st 1]] [['st 0] ['st 1]] [['st 1] ['st 0]]] [[['st 0] <ops] [<ops ['st 0]]])
       ; jecxz in a 64-bit segment is 67 jrcxz
       (? (nom? wt) (as-tab md wt w0 ops @ b (two? b ? ([155] + b)))
          (!(two? (x64-byname tn)) || tn = 'crc32 && w = 0) ()
          (#ops < 2 && elem tn as-x87d && all (o \ <o = 'st) ops && !(two? (enc 0)))
           (foldl (\ b o (two? b ? b (enc1 0 o))) () sts)
          (tn = 'jrcxz) (enc 0 @ b (two? b && mn = 'jecxz && md = 64 ? ([103] + b) b))
          ; a far transfer's symbol is as wide as its offset
          (elem tn '(ljmp lcall) && #ops = 2) (x64-encm md tn bw (map (o \ (as-tabo md (<o @ 'ims ow bw) o)) os) 0)
          (elem tn '(call jmp loop loope loopne ljmp lcall)) (enc bw)
          (w != 0) (enc w)
          (mn = 'movd) (enc 4)
          (pp? && two? (enc dw)) (enc dw)
          ; a bit test of memory by an immediate, unsized, at the segment's width as gas
          (elem tn '(bt bts btr btc) && #ops = 2 && <(ops 1) = 'im && two? (enc (md @ 16 2 4))) (enc (md @ 16 2 4))
          (enc 0 @ b (two? b ? b
             (filter two? (map enc '(1 2 4 8)) @ l (#l @ 1 <l))))))

   ;; pass one: encode each item, assign addresses, record labels and .globl -> {'items 'labels
   ;; 'globls}. the listed directives are ignored: one .text section
   as-dirs '(".text" ".data" ".section" ".p2align" ".align" ".type" ".size" ".file" ".ident")
   (as-lay its)
      (: labels {}  globls {}  st {}
         (go its addr items)
            (!(two? its) ? (pins st 'items (rev items) 'labels labels 'globls globls)
               (<its @ it
                  (<it @ 'label (pin labels <>it addr, go >its addr items)
                        'globl (pin globls <>it 1, go >its addr items)
                        'dir (elem <>it as-dirs ? (go >its addr items)
                                (scare 'as-directive <>it))
                        (revonto (as-instr it) items 0 @ r
                           (go >its (addr + <r) >r)))))
         (go its 0 ()))

   ;; resolve the fixups against the labels. as-text reads AT&T; as-textv takes the value
   (as-textv its) (as-lay its @ st
                     (resolve (st 'items) (peep st 'labels 0) (backends 'x64) 0))
   (as-text src) (as-textv (att-read src))
   (as-hexv its) (hexs (as-textv its))
   (as-hex src)  (hexs (as-text src)))
) ; module 'holo
