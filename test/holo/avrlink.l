; avr links: the objects AVR_IN names through holo's ldbare32, text at 0 in flash and data copied to
; AVR_DATA, written to AVR_OUT. avr.sh holds the bytes and symbols to lld's link of the same objects;
; with AVR_REFUSE the link must scare by that name instead
(borrow 'holo)
(: (bread p) (uread p @ r (two? r ? [p <>r] (scare 'avrlink-open p)))
   runs [['at 0 'text 'rodata] ['copy (read (getenv "AVR_DATA")) 'data 'bss]]
   (link _) (ldbare32 'avr runs (map bread (split " " (getenv "AVR_IN"))) () () ())
   want (getenv "AVR_REFUSE")
   (? (want = ())
      (ld-write (getenv "AVR_OUT") (link 0) @ n
         (nom? n ? (puts "avrlink: could not write \(n)\n", quit 1) (puts "avrlink: ok\n")))
      (trap link 0 (a \ b \ a) @ got
         (show got = want ? (puts "avrlink: refused \(want)\n")
            (puts "avrlink: wanted \(want), got \(show got)\n", quit 1)))))
