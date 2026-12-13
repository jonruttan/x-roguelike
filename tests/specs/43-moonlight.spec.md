# Moonlight
# @weight 3

roguelike/state: a world's `(moon DAYS START (NAME . PROPS) ...)` is a
month of DAYS days begun on its day START, the phases sharing the days
in turn, the moon's day turning halfway from dawn to dusk so a night
has the one phase.  By night, under weather without `(moonless)`, the
moon is seen: `v` names it, and its phase's `(night-view N)` and
`(night-wander N)` stand in for the set's (see `README.md`).

## the phases

### the valley's moon is new on the first night, a waxing crescent four days on, the first quarter at eight, full at fifteen and waning gibbous at twenty-two, the one phase from dusk to dawn, and none by day

```roguelike
(def m43-g (spec-game-on (spec-fair (spec-valley)) 4 ()))
(def m43-at (fn (_ s) (game-clock! m43-g s) (game-moon m43-g)))
(write (list (m43-at 0)
             (List map (fn (_ d) (m43-at (+ 21600 (* d 86400)))) '(0 4 8 15 22))
             (m43-at (+ 43200 (* 15 86400)))))
```
---
    (() ("a new moon" "a waxing crescent" "the first quarter" "a full moon" "a waning gibbous") "a full moon")

### v names the moon by night; under weather with (moonless) it is not seen

```roguelike
(def m43-line (fn (_ set)
  (def g (spec-game-on set 4 ()))
  (game-clock! g (+ 21600 (* 15 86400)))
  (game-key! g "v")
  (List filter (fn (_ s) (not (null? (Str8 index-of "It is" s)))) (List ref 3 (game-ask g)))))
(write (list (m43-line (spec-fair (spec-valley)))
             (m43-line (List append (spec-fair (spec-valley)) '((weather 3 (cloud 1 0 (moonless) (said "Overcast"))))))))
```
---
    (("It is 21:00, night, a full moon.") ("It is 21:00, night."))

## by its light

### under the night sky more is in view by a full moon than a new one, and with cloud over, no more than by a new one

```roguelike
(def m43-lit (fn (_ set s)
  (def g (spec-game-on set 4 ()))
  (def m (game-map g))
  (game-creatures! g ())
  (spec-settle! g)
  (game-clock! g s)
  (game-key! g ".")
  (List fold (fn (_ a r) (+ a (List count-if (fn (_ c) (map-visible? m r c)) (List range 0 (map-cols m))))) 0 (List range 0 (map-rows m)))))
(def m43-fair (spec-fair (spec-valley)))
(def m43-new (m43-lit m43-fair 21600))
(def m43-full (m43-lit m43-fair (+ 21600 (* 15 86400))))
(def m43-cloud (m43-lit (List append m43-fair '((weather 3 (cloud 1 0 (moonless))))) (+ 21600 (* 15 86400))))
(write (list (< m43-new m43-full) (= m43-new m43-cloud)))
```
---
    (#t #t)

### over six hundred turns standing still a screen out from the hub, fewer arrive by a full moon than by a new one

```roguelike
(def g (spec-game-on (spec-fair (spec-valley)) 4 ()))
(player-at! (game-player g) 11 79)
(game-key! g "l")
(game-creatures! g ())
(spec-settle! g)
(def m43-arrivals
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
(def m43-new (m43-arrivals 21600))
(def m43-full (m43-arrivals (+ 21600 (* 15 86400))))
(write (list (< 0 m43-full) (< m43-full m43-new)))
```
---
    (#t #t)
