; lore -- the game engine and its games, behind one verb, play (lore is the same door):
; `love play NAME ..` plays a game, `love play LEVEL.l ..` a level, `love play edit LEVEL.l`
; edits one, and `love play` alone lists the games. a game is not a verb of its own, so
; neither a shell nor PATH meets its name. the engine is the libraries the games borrow
; (rove, view, mesh, sky ..). a game registers with (lore-enlist NAME MAIN), MAIN taking the
; args after its name; (lore-shelve NAME MAIN) is one played by name only, unlisted; and
; (lore-alias OLD NAME) lets another name play it, unlisted.
(module (lore lore-enlist lore-shelve lore-alias lore-games lore-kind lore-main)
(:
 games {}
 shelf {}
 aliases {}
 (lore-enlist k f) (pin games k f)
 (lore-shelve k f) (pin shelf k f)
 (lore-alias k to) (pin aliases k to)
 ; the games are carried, and enlist only once their file is raised. the carried source says
 ; which file holds which name: [name module listed] each, off its text, nothing run
 src "/love/src/apps/lore"
 (word-at s j) (: (e k) (k < #s && (s k @ c (97 <= c <= 122 || 48 <= c <= 57 || c = 45)) ? (e (k + 1)) k)
                  (snip s j (e j)))
 (gap s j) (j < #s && (s j = 41 || s j = 32) ? (gap s (j + 1)) j)
 (said s w m l) (: (go i acc) (fsub s w i @ k
                                (k < 0 ? acc
                                   (gap s (k + #w) @ j
                                    (go (k + #w) (j < #s && s j = 39 ? ([(word-at s (j + 1)) m l] . acc) acc)))))
                   (go 0 ()))
 (enlists s m) (said s "lore-enlist" m 1 + said s "lore-shelve" m 0 + said s "lore-alias" m 0)
 (carried _) ((cite 'posix 'readdir) src @ fs
               (catmap (f \ (#f @ n (2 < n && snip f (n - 2) n = ".l" ?
                                       (uread (src + "/" + f) @ [1 t] (enlists t (snip f 0 (n - 2))) ()) ())))
                       (two? fs ? fs ())))
 ; the names, sorted: a tablet's order is its own
 (lore-games _) (sort (uniq (map string (keys games) + map cap (filter (g \ g 2) (carried ())))))
 (known n) (peep aliases n n @ k (peep games k (shelf k)))
 ; an unknown name raises the file that enlists it
 (game n) (known n @ f
            (lit? f ? f
               (filter (g \ <g = string n) (carried ()) @ ((_ m _) . _) (: _ (cite 'verbs 'lift (name m)) (known n)) ())))
 ; a word with a slash or ending .l is a level's path, never a game's name
 (path? w) (#w @ n (elem 47 w || 2 < n && snip w (n - 2) n = ".l"))
 ; a level's kind, by its game and its editor: story's tiles when its first form is a story
 ; level or it names no .l (a directory is story's library), else a world of scenery.l's words
 (lore-kind p) (: tiles ((cite 'story 'load-level) p) l #p
             (lit? tiles || !(2 < l && snip p (l - 2) l = ".l") ? ['story 'design] ['world 'world-edit]))
 (run k as) (game k @ f (lit? f ? (f as) (say err ("play: no " + show k + " here\n"), flush err, 1)))
 lore-usage "usage: love play [GAME [ARGS ..] | LEVEL.l [ARGS ..] | edit LEVEL.l]   (alone, the games; GAME --help for its own)"
 (lore-main as)
  (? (atom? as) (: _ (each (lore-games ()) (n \ puts (n + "\n"))) (flush out, 0))
     (<as = "--help" || <as = "-h") (puts (lore-usage + "\n"), flush out, 0)
     (path? <as) (run (lore-kind <as 0) as)
     (<as = "edit" && two? >as) (run (lore-kind <>as 1) >as)
     (name <as @ n
        (game n @ f
           (lit? f ? (f >as)
              (say err ("play: no game " + <as + "\n" + lore-usage + "\n"), flush err, 2)))))
 _ (cite 'verbs 'enlist 'play lore-main ())
 _ (cite 'verbs 'enlist 'lore lore-main ()))
) ; module lore
