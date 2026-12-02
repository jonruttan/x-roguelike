# Home at night
# @weight 2

roguelike/creatures: where the set says `(home-at-night)`, the people
who stroll go under a roof from dusk to dawn, as they do from weather
that says `(shelter)`, and come out again by day.  The cases play a
world without weather, so only the hour sends them in.

## the town's people

### at dusk one who strolls goes under a roof within a hundred turns and stays there; by the next morning they are out again

```roguelike
(def g (spec-game-on (spec-fair (spec-set-named "kettle")) 4 ()))
(def m (game-map g))
(def walker (List find (fn (_ c) (str=? (creature-name c) "carrier")) (game-creatures g)))
(def h41-in? (fn (_) (< 0 (map-roof-at m (creature-r walker) (creature-c walker)))))
(def h41-walk (fn (_ n) (List map (fn (_ k) (game-key! g ".") (spec-settle! g) (when (= 0 (% k 10)) (Heap collect)) (h41-in?)) (List range 0 n))))
(def h41-start (list (game-night? g) (h41-in?)))
(game-clock! g 18000)
(def h41-night (h41-walk 150))
(def h41-dark (game-night? g))
(game-clock! g 64800)
(def h41-day (h41-walk 150))
(write (list h41-start h41-dark
             (List any? (fn (_ x) x) (List take 100 h41-night)) (List all? (fn (_ x) x) (List drop 100 h41-night))
             (game-night? g) (List any? not h41-day)))
```
---
    ((#f #f) #t #t #t #f #t)
