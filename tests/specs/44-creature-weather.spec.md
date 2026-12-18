# Creatures in weather
# @weight 3

roguelike/creatures: under the sky a `fairweather` kind lies low in
weather that says `(shelter)`: none is drawn for a level or to arrive,
one wandering goes to ground asleep, and one asleep wakes only with
the player beside it.  A weather's `(muffle N)` is N on the player's
stealth (see `README.md`).

## the kinds by the weather

### two screens out by day in fair weather the valley has the adder, crow and hornets; in weather with (shelter), not them; the farm dog, road thief and boar are about in both

```roguelike
(def w44-wet (List append (spec-fair (spec-valley)) '((weather 3 (rain 1 0 (shelter))))))
(def w44-names (fn (_ set) (List map first (creatures-kinds (spec-game-on set 4 ()) 2))))
(write (list (w44-names (spec-fair (spec-valley))) (w44-names w44-wet)))
```
---
    (("farm dog" "field adder" "crow" "road thief" "hornet nest" "wild boar") ("farm dog" "road thief" "wild boar"))

## lying low

### in weather with (shelter) crows wandering four cells off go to ground asleep and stay so, while a farm dog wandering keeps on

```roguelike
(def g (spec-game-on (List append (spec-fair (spec-valley)) '((weather 3 (rain 1 0 (shelter))))) 4 ()))
(def p (game-player g))
(game-creatures! g ())
(spec-settle! g)
(def w44-kind (fn (_ name) (List find (fn (_ k) (str=? (first k) name)) (data-all (game-set g) 'creature))))
(creatures-place! g (w44-kind "crow") (player-r p) (+ (player-c p) 4) 'wandering)
(def w44-crows (game-creatures g))
(def w44-states (List flat-map (fn (_ k) (game-key! g ".") (spec-settle! g) (List map creature-state w44-crows)) (List range 0 20)))
(game-creatures! g ())
(creatures-place! g (w44-kind "farm dog") (player-r p) (+ (player-c p) 6) 'wandering)
(def w44-dog (first (game-creatures g)))
(game-key! g ".")
(write (list (first w44-states) (List all? (fn (_ s) (eq? s 'asleep)) w44-states)
             (not (eq? (creature-state w44-dog) 'asleep))))
```
---
    ('asleep #t #t)

## the muffled footfall

### over three hundred turns a boar asleep in view, a few cells off, wakes less often under weather with (muffle 2) than in fair weather

```roguelike
(def w44-wakes
  (fn (_ set)
    (def g (spec-game-on set 4 ()))
    (def p (game-player g))
    (def m (game-map g))
    (game-creatures! g ())
    (spec-settle! g)
    (def boar (List find (fn (_ k) (str=? (first k) "wild boar")) (data-all (game-set g) 'creature)))
    (def cells (List flat-map (fn (_ r) (List map (fn (_ c) (pair r c)) (List range 0 (map-cols m)))) (List range 0 (map-rows m))))
    (def at (List find (fn (_ at) (match ((not (= (map-tile m (first at) (rest at)) tile-floor)) #f)
                                         ((< (state-dist (first at) (rest at) (player-r p) (player-c p)) 3) #f)
                                         (#t (state-in-sight? g (first at) (rest at)))))
              cells))
    (List fold (fn (_ n k)
                 (game-creatures! g ())
                 (creatures-place! g boar (first at) (rest at) 'asleep)
                 (def cr (first (game-creatures g)))
                 (game-key! g ".")
                 (spec-settle! g)
                 (when (= 0 (% k 20)) (Heap collect))
                 (if (eq? (creature-state cr) 'asleep) n (+ n 1)))
      0 (List range 0 300))))
(def w44-fair (w44-wakes (spec-fair (spec-valley))))
(def w44-mist (w44-wakes (List append (spec-fair (spec-valley)) '((weather 3 (mist 1 0 (muffle 2)))))))
(write (list (< 0 w44-mist) (< w44-mist w44-fair)))
```
---
    (#t #t)
