# Hours
# @weight 2

roguelike/shops: a shop keeps its `(hours OPEN CLOSE)` on the world's
clock, the set's unless the building has its own.  In them its keeper
puts up the counter; out of them they say the shop's `(shut "TEXT")`,
or that they have shut up shop, and put up none.

## the inn's own hours

### the innkeeper puts up the counter at three in the afternoon and at six in the morning, and at eleven at night says the inn is barred, with no counter

```roguelike
(def g (spec-game-on (spec-set-named "kettle") 4 ()))
(def host (List find (fn (_ c) (str=? (creature-name c) "innkeeper")) (game-creatures g)))
(game-creatures! g (list host))
(def h40-at (fn (_ s)
              (game-clock! g s)
              (spec-settle! g)
              (game-key! g (spec-beside! g host))
              (list (game-hour g) (if (null? (game-ask g)) () (List ref 1 (game-ask g)))
                    (List any? (fn (_ m) (str=? m "The inn is barred for the night, until 6.")) (game-messages g)))))
(write (list (h40-at 0) (h40-at 28800) (h40-at 54000)))
```
---
    ((15 "The innkeeper: what will you have?" #f) (23 () #t) (6 "The innkeeper: what will you have?" #f))

## the town's hours

### the smith, with no hours of their own, keeps the town's: the counter up before seven in the evening, and shut up shop from seven until seven

```roguelike
(def g (spec-game-on (spec-set-named "kettle") 4 ()))
(game-creatures! g ())
(player-at! (game-player g) 0 40)
(game-key! g "k")
(spec-settle! g)
(def h40-smith (List find (fn (_ c) (str=? (creature-name c) "smith")) (game-creatures g)))
(game-creatures! g (list h40-smith))
(def h40-smith-at (fn (_ s)
                    (game-clock! g s)
                    (spec-settle! g)
                    (game-key! g (spec-beside! g h40-smith))
                    (list (game-hour g) (not (null? (game-ask g)))
                          (List any? (fn (_ m) (str=? m "The smith has shut up shop until 7 o'clock.")) (game-messages g)))))
(write (list (h40-smith-at 14000) (h40-smith-at 14400) (h40-smith-at 57000) (h40-smith-at 57600)))
```
---
    ((18 #t #f) (19 #f #t) (6 #f #t) (7 #t #f))
