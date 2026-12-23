; test/boards/rp2040/plink.l -- the swd probe's map for ../boardld.l: rlink.l's, but the probe's
; .data and .bss run from 0x20020000, so sram below it is the room its loader ('L') fills.
; -ram lays the probe for sram as rlink.l lays an image, the bytes it carries below 0x20020000
(boardld 't16 0x20042000
 [['at 0x10000000 '(flags 5) (intern ".boot2")]
  ['at 0x10000100 (intern ".vectors") 'text 'rodata]
  ['copy 0x20020000 'data 'bss]]
 [['at 0x20000000 (intern ".vectors") 'text 'rodata] ['copy 0x20020000 'data 'bss]]
 ())
