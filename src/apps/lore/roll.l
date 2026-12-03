; roll -- a ball on night dunes that go on round themselves, and a beam overhead that comes to
; heed it: levels/roll.l, played by world
(module (roll roll-main)
(borrow posix cli)
(borrow (view view-main) (world world-opts world-run))
(:
 roll-usage "usage: love play roll [--kitty|--cells|-w|--window] [--scale 1|2|4|8] [--sway]   (the world's keys; ? says them)"
 ; ..the tree's own level on disk, else the one the binary carries
 level "src/apps/lore/levels/roll.l"
 (roll-main as) (view-main "roll" roll-usage world-opts world-run (["--level" (two? (stat level) ? level ("/love/" + level))] + as))
 _ ((cite 'lore 'lore-enlist) 'roll (udoor 'roll roll-main roll-usage 1 1)))
) ; module roll
