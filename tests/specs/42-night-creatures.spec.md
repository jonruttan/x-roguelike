# Night creatures
# @weight 3

roguelike/creatures: under the sky of a world with a day, a `nocturnal`
kind is about only by night and a `diurnal` one only by day.  Out of
its hours none is drawn for a level or to arrive, one wandering goes
to ground asleep, and one asleep wakes only with the player beside
it.  By night the set's `(night-wander N)` is the chance of an
arrival, in place of `(wander N)` (see `README.md`).

## the kinds by the hour

### the valley's kinds two screens out by day keep the farm dog, adder and crow, and by night the hill wolf and bog light; the road thief, hornets and boar are about at any hour

```roguelike
(def c42-g (spec-game-on (spec-fair (spec-valley)) 4 ()))
(def c42-names (fn (_ s) (game-clock! c42-g s) (List map first (creatures-kinds c42-g 2))))
(write (list (c42-names 0) (c42-names 20000)))
```
---
    (("farm dog" "field adder" "crow" "road thief" "hornet nest" "wild boar") ("road thief" "hornet nest" "hill wolf" "bog light" "wild boar"))

## out of hours

### by night crows wandering four cells off go to ground asleep and stay so, while a hill wolf wandering keeps on

```roguelike
(def g (spec-game-on (spec-fair (spec-valley)) 4 ()))
(def p (game-player g))
(game-creatures! g ())
(spec-settle! g)
(game-clock! g 20000)
(def c42-kind (fn (_ name) (List find (fn (_ k) (str=? (first k) name)) (data-all (game-set g) 'creature))))
(creatures-place! g (c42-kind "crow") (player-r p) (+ (player-c p) 4) 'wandering)
(def c42-crows (game-creatures g))
(def c42-states (List flat-map (fn (_ k) (game-key! g ".") (spec-settle! g) (List map creature-state c42-crows)) (List range 0 20)))
(game-creatures! g ())
(creatures-place! g (c42-kind "hill wolf") (player-r p) (+ (player-c p) 6) 'wandering)
(def c42-wolf (List find (fn (_ c) (str=? (creature-name c) "hill wolf")) (game-creatures g)))
(game-key! g ".")
(write (list (first c42-states) (List all? (fn (_ s) (eq? s 'asleep)) c42-states)
             (not (eq? (creature-state c42-wolf) 'asleep))))
```
---
    ('asleep #t #t)

## arrivals

### over six hundred turns standing still a screen out from the hub, more arrive by night than by day

```roguelike
(def g (spec-game-on (spec-fair (spec-valley)) 4 ()))
(player-at! (game-player g) 11 79)
(game-key! g "l")
(game-creatures! g ())
(spec-settle! g)
(def c42-arrivals
  (fn (_ s)
    (game-clock! g s)
    (List fold (fn (_ n k)
                 (game-key! g ".")
                 (spec-settle! g)
                 (when (= 0 (% k 20)) (Heap collect))
                 (def came (not (null? (game-creatures g))))
                 (game-creatures! g ())
                 (if came (+ n 1) n))
      0 (List range 0 600))))
(def c42-day (c42-arrivals 0))
(def c42-night (c42-arrivals 20000))
(write (list (< 0 c42-day) (< c42-day c42-night)))
```
---
    (#t #t)
