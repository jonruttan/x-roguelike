; # x-roguelike -- a roguelike on x-lang
;
; ## lib/roguelike/state.x -- the game's state, and what every module asks of it
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A game, the player, a creature and an item are each a vector, read and
; written through the accessors here, so no other module knows a slot
; number.  The messages of a turn, the dice, the compass and the lookups
; by cell live here too, since every module needs them.

(module roguelike/state)

(import x/type/vector)
(import x/num/random)
(import x/core/doors obj-ref obj-set! int+ int/)
(import roguelike/data data-all data-one data-get data-region data-prop data-prop1 data-trait?)
(import roguelike/map map-walkable? map-visible? map-sight? map-roof-at)

; --- the game ----------------------------------------------------------------

; A game is a vector: 0 the random source, 1 the set, 2 the depth, 3 the
; level, 4 the player, 5 the creatures, 6 the items on the floor, 7 the
; pack, 8 this turn's messages (newest first), 9 the turn, 10 a question
; being asked, 11 how the game ended or nil, 12 the guises, 13 the item
; names known, 14 the deepest level reached, 15 the log (newest first),
; 16 rows, 17 columns, 18 the epitaph, 19 the seed, 20 whether the goal
; has been placed, 21 the names of the pages placed, 22 the quests,
; (NAME . STATE) each, 23 the names of what the quests have placed, 24
; the level's traps, 25 the steps taken exploring, the turns camped as a
; count under nought, or nil when neither, 26
; the screen stood on, (X . Y), or nil in a descent, 27 the levels
; kept, (KEY . LEVEL) each, a LEVEL being (MAP CREATURES FLOOR TRAPS),
; 28 the chain: the quests made for this game from the set's scenes,
; each a (quest ...) form as a set would write it, 29 the doors laid,
; (KEY . NAME) each, the screen's key and the interior behind it, 30
; the interior stood in, its name, or nil outside, 31 the marks of what
; the set has made sure of: "stocked N" for each level stocked, and one
; "band NAME: ITEM" for each item a band has laid, 32 the regions stood
; in, innermost first, each (NAME SET SCREEN DEPTH): the region's name,
; and the set, the screen and the depth at its door, 33 the clock, the
; seconds the game has taken, each turn the time to walk a cell, 34 the
; names of the kinds whose tale has been told, 35 this turn's blows,
; newest first, each (blow FROM-R FROM-C TO-R TO-C HOW N WHAT): who
; struck from where at whom, HOW hit, miss, kill or touch (no harm
; meant), N the damage, WHAT nil for a blow in hand or what flew: shot,
; breath or bolt, 36 the set's forms kept by their head, (HEAD . ARGS-OF-
; EACH) each, as they are asked for, 37 the same of the forms the level
; in hand is made by.  Neither is saved: each is found again.  38 the
; keys of this turn's messages told (state-tell!), newest first, for a
; front end to hear; not saved.  39 the messages of this turn that
; carry on the one said before them (state-say-on!), so a front end may
; lay the two as one; not saved.
; Every slot here is read through the object doors, not the class: a
; class send costs some two hundred objects, and a turn reads thousands.
(def %st-ref (fn (_ v k) (obj-ref v (int+ k 1))))
(def %st-set! (fn (_ v k x) (obj-set! v (int+ k 1) x)))
(def %st-get (fn (_ g k) (%st-ref g k)))
(def %st-put! (fn (_ g k x) (%st-set! g k x)))
; A set is some hundreds of forms and a turn asks it some twenty
; things, so what is asked is kept: the ARGS of every form headed HEAD
; among (FORMS g), found by a walk the first time and held in slot K
; after.  What is kept is let go when what it was found in changes: the
; level's with the depth or the screen, both with the set.
(def %st-kept-find
  (fn (self l head)
    (match ((null? l) ())
           ((eq? (first (first l)) head) (first l))
           (#t (self (rest l) head)))))
(def %st-kept
  (fn (_ g k head forms)
    (def hit (%st-kept-find (%st-get g k) head))
    (if (null? hit)
      ((fn (_ all) (%st-put! g k (pair (pair head all) (%st-get g k))) all) (data-all (forms g) head))
      (rest hit))))
(def %st-level-changed! (fn (_ g) (%st-put! g 37 ())))
(def %st-set-changed! (fn (_ g) (%st-put! g 36 ()) (%st-put! g 37 ())))
(def game-rng (fn (_ g) (%st-get g 0)))
(def game-rng! (fn (_ g rng) (%st-put! g 0 rng)))
(def game-set (fn (_ g) (%st-get g 1)))
(def game-depth (fn (_ g) (%st-get g 2)))
(def game-depth! (fn (_ g n) (%st-put! g 2 n) (%st-level-changed! g)))
(def game-map (fn (_ g) (%st-get g 3)))
(def game-map! (fn (_ g m) (%st-put! g 3 m)))
(def game-player (fn (_ g) (%st-get g 4)))
(def game-creatures (fn (_ g) (%st-get g 5)))
(def game-creatures! (fn (_ g l) (%st-put! g 5 l)))
(def game-floor (fn (_ g) (%st-get g 6)))
(def game-floor! (fn (_ g l) (%st-put! g 6 l)))
(def game-pack (fn (_ g) (%st-get g 7)))
(def game-pack! (fn (_ g l) (%st-put! g 7 l)))
(def game-messages (fn (_ g) (List reverse (%st-get g 8))))
(def game-messages! (fn (_ g l) (%st-put! g 8 l)))
(def game-turn (fn (_ g) (%st-get g 9)))
(def game-turn! (fn (_ g n) (%st-put! g 9 n)))
(def game-clock (fn (_ g) (%st-get g 33)))
(def game-clock! (fn (_ g n) (%st-put! g 33 n)))
(def game-ask (fn (_ g) (%st-get g 10)))
(def game-ask! (fn (_ g q) (%st-put! g 10 q)))
(def game-over (fn (_ g) (%st-get g 11)))
(def game-over! (fn (_ g how) (%st-put! g 11 how)))
(def game-guises (fn (_ g) (%st-get g 12)))
(def game-known (fn (_ g) (%st-get g 13)))
(def game-known! (fn (_ g l) (%st-put! g 13 l)))
(def game-told (fn (_ g) (%st-get g 34)))
(def game-told! (fn (_ g l) (%st-put! g 34 l)))
(def game-deepest (fn (_ g) (%st-get g 14)))
(def game-deepest! (fn (_ g n) (%st-put! g 14 n)))
(def game-log (fn (_ g) (%st-get g 15)))
(def game-rows (fn (_ g) (%st-get g 16)))
(def game-cols (fn (_ g) (%st-get g 17)))
(def game-epitaph (fn (_ g) (%st-get g 18)))
(def game-epitaph! (fn (_ g text) (%st-put! g 18 text)))
(def game-seed (fn (_ g) (%st-get g 19)))
(def game-goal-placed? (fn (_ g) (%st-get g 20)))
(def game-goal-placed! (fn (_ g) (%st-put! g 20 #t)))
(def game-pages-placed (fn (_ g) (%st-get g 21)))
(def game-page-placed! (fn (_ g name) (%st-put! g 21 (pair name (%st-get g 21)))))
(def game-quests (fn (_ g) (%st-get g 22)))
; Quest NAME's state: nil before it is opened, else open, reward or done.
(def game-quest-state
  (fn (_ g name)
    (def hit (List find (fn (_ p) (str=? (first p) name)) (%st-get g 22)))
    (if (null? hit) () (rest hit))))
(def game-quest-state!
  (fn (_ g name state)
    (%st-put! g 22 (pair (pair name state) (List reject (fn (_ p) (str=? (first p) name)) (%st-get g 22))))))
(def game-placed (fn (_ g) (%st-get g 23)))
(def game-placed? (fn (_ g name) (List includes? name (%st-get g 23))))
(def game-placed! (fn (_ g name) (%st-put! g 23 (pair name (%st-get g 23)))))
(def game-traps (fn (_ g) (%st-get g 24)))
(def game-traps! (fn (_ g l) (%st-put! g 24 l)))
(def game-exploring (fn (_ g) (%st-get g 25)))
(def game-exploring? (fn (_ g) (not (null? (%st-get g 25)))))
(def game-exploring! (fn (_ g n) (%st-put! g 25 n)))
(def game-screen (fn (_ g) (%st-get g 26)))
(def game-screen! (fn (_ g at) (%st-put! g 26 at) (%st-level-changed! g)))
(def game-kept (fn (_ g) (%st-get g 27)))
; The level kept under KEY, or nil.
(def game-kept-level
  (fn (_ g key)
    (def hit (List find (fn (_ p) (str=? (first p) key)) (%st-get g 27)))
    (if (null? hit) () (rest hit))))
; LEVEL kept under KEY, in place of any kept there before.
(def game-keep!
  (fn (_ g key level)
    (%st-put! g 27 (pair (pair key level) (List reject (fn (_ p) (str=? (first p) key)) (%st-get g 27))))))

; The set's parameter HEAD, its values, or DEFAULT's.
(def %st-one (fn (_ all default) (if (null? all) default (first all))))
(def %st-one1 (fn (_ all default) (def args (%st-one all ())) (if (null? args) default (first args))))
; The ARGS of every form of the set headed HEAD, kept.
(def game-all (fn (_ g head) (%st-kept g 36 head game-set)))
(def game-param (fn (_ g head default) (%st-one (game-all g head) default)))
(def game-param1 (fn (_ g head default) (%st-one1 (game-all g head) default)))

; The set's (world SHAPE ...): descent, a line of levels joined by
; stairs, each made anew, which is the default; or (screens W H), a
; grid of W by H screens joined at their edges and kept.  The hub is
; the middle screen, where a game starts; a screen's depth is its
; distance from the hub, a step along either axis counting one.
(def game-world (fn (_ g) (game-param g (lit world) (list (lit descent)))))
(def game-screens? (fn (_ g) (eq? (first (game-world g)) (lit screens))))
(def game-world-cols (fn (_ g) (List ref 1 (game-world g))))
(def game-world-rows (fn (_ g) (List ref 2 (game-world g))))
(def game-hub (fn (_ g) (pair (int/ (game-world-cols g) 2) (int/ (game-world-rows g) 2))))
(def %st-abs (fn (_ n) (if (< n 0) (- 0 n) n)))
(def game-screen-distance
  (fn (_ g x y)
    (def hub (game-hub g))
    (+ (%st-abs (- x (first hub))) (%st-abs (- y (rest hub))))))
; The set's (screen NAME (X Y) . PROPS) for screen X Y, or nil: a
; screen named, whose PROPS are in front of its band's on it.
(def %st-screen-at
  (fn (_ g x y)
    (List find (fn (_ f) (def at (List ref 1 f)) (if (= (first at) x) (= (List ref 1 at) y) #f))
      (data-all (game-set g) (lit screen)))))
; Whether screen X Y lies within the world: inside its W by H, and, in
; a world that names its screens, one of them.
(def game-screen-in?
  (fn (_ g x y)
    (match ((< x 0) #f) ((< y 0) #f) ((not (< x (game-world-cols g))) #f) ((not (< y (game-world-rows g))) #f)
           ((null? (data-all (game-set g) (lit screen))) #t)
           (#t (not (null? (%st-screen-at g x y)))))))
; The screen stood on as the set names it, (NAME (X Y) . PROPS), or nil.
(def game-screen-form
  (fn (_ g) (def at (game-screen g)) (if (null? at) () (%st-screen-at g (first at) (rest at)))))
; Its name, or "".
(def game-screen-name (fn (_ g) (def f (game-screen-form g)) (if (null? f) "" (first f))))
; The regions stood in as a path, outermost first, each name with a /
; after it: "" above.
(def %st-path (fn (_ g) (List fold (fn (_ acc f) (Str8 append (first f) "/" acc)) "" (%st-get g 32))))
; The key screen X Y's level is kept under: the path, then X,Y.
(def game-screen-key (fn (_ g x y) (Str8 append (%st-path g) (Str8 str x) "," (Str8 str y))))
(def game-chain (fn (_ g) (%st-get g 28)))
(def game-chain! (fn (_ g forms) (%st-put! g 28 forms)))
(def game-doors (fn (_ g) (%st-get g 29)))
; The interior behind the door of the screen kept under KEY, or nil.
(def game-door (fn (_ g key) (def d (List find (fn (_ p) (str=? (first p) key)) (%st-get g 29))) (if (null? d) () (rest d))))
(def game-door! (fn (_ g key name) (%st-put! g 29 (pair (pair key name) (%st-get g 29)))))
(def game-inside (fn (_ g) (%st-get g 30)))
(def game-inside! (fn (_ g name) (%st-put! g 30 name)))
(def game-sure (fn (_ g) (%st-get g 31)))
(def game-sure? (fn (_ g mark) (List includes? mark (%st-get g 31))))
(def game-sure! (fn (_ g mark) (%st-put! g 31 (pair mark (%st-get g 31)))))

; Through a door into a region, (region NAME . FORMS) of the set (see
; data.x), the region's forms are the set in force, so every place
; there is made, drawn and peopled by them, and the set the door is in
; waits until the player comes back out.  A region may have doors into
; another: each is stood in inside the last.
(def game-regions (fn (_ g) (%st-get g 32)))
; The region stood in, the innermost, or nil.
(def game-region (fn (_ g) (def l (%st-get g 32)) (if (null? l) () (first (first l)))))
(def game-below? (fn (_ g) (not (null? (%st-get g 32)))))
; The set the game began on, below or not.
(def game-top-set
  (fn (_ g) (def l (%st-get g 32)) (if (null? l) (game-set g) (List ref 1 (List ref (- (List length l) 1) l)))))
; Its parameter HEAD, its values, or DEFAULT's: kept, when it is the
; set in force.
(def game-top-param
  (fn (_ g head default) (if (game-below? g) (data-one (game-top-set g) head default) (game-param g head default))))
; Into the region NAME, whose forms are FORMS: the set, the screen and
; the depth at the door kept, to come back to.
(def game-go-below!
  (fn (_ g name forms)
    (%st-put! g 32 (pair (list name (game-set g) (game-screen g) (game-depth g)) (%st-get g 32)))
    (%st-put! g 1 forms)
    (%st-put! g 26 ())
    (%st-set-changed! g)))
; The ARGS of every form headed HEAD in the whole world: the set the
; game began on, then each of its regions, so a thing carried from one
; into the other is still known by its form.
(def game-world-all
  (fn (_ g head)
    (def top (game-top-set g))
    (List append (data-all top head) (List flat-map (fn (_ r) (data-all (rest r) head)) (data-all top (lit region))))))
; Home, where the goal brought is the win, as (REGION X . Y): the hub of
; the world the game starts in, which is the region behind the door the
; set's (start NAME) names, or "", the set the game began on, with none.
(def game-home
  (fn (_ g)
    (def top (game-top-set g))
    (def start (data-get top (lit start) ""))
    (def door (if (str=? start "") () (List find (fn (_ f) (str=? (first f) start)) (data-all top (lit interior)))))
    (def region (if (null? door) "" (data-get (rest door) (lit region) "")))
    (def world (data-one (if (str=? region "") top (data-region top region)) (lit world) (list (lit descent) 0 0)))
    (pair region (pair (int/ (List ref 1 world) 2) (int/ (List ref 2 world) 2)))))
; The region stood in, or "" in the set the game began on.
(def game-place (fn (_ g) (if (game-below? g) (game-region g) "")))

; Back out of the region stood in onto its door: the set, the screen and
; the depth there again.
(def game-go-above!
  (fn (_ g)
    (def door (first (%st-get g 32)))
    (%st-put! g 32 (rest (%st-get g 32)))
    (%st-put! g 1 (List ref 1 door))
    (%st-put! g 26 (List ref 2 door))
    (%st-put! g 2 (List ref 3 door))
    (%st-set-changed! g)))
; The key the level in hand is kept under: its screen's, or, inside,
; that with a > after it; in a descent, which keeps none, the path.
(def game-level-key
  (fn (_ g)
    (def at (game-screen g))
    (def key (if (null? at) (%st-path g) (game-screen-key g (first at) (rest at))))
    (if (null? (game-inside g)) key (Str8 append key ">"))))

; The set's bands, (band NAME TO . PROPS) each, run one after another
; from the first level, each to its TO: level 1 in a descent, the hub,
; ring 0, in a world of screens.  The band the depth is in, as (FROM .
; BAND), or nil past the last.
(def %st-band-at
  (fn (self bands depth from)
    (match ((null? bands) ())
           ((not (< (List ref 1 (first bands)) depth)) (pair from (first bands)))
           (#t (self (rest bands) depth (+ 1 (List ref 1 (first bands))))))))
(def %st-band-hit
  (fn (_ g) (%st-band-at (data-all (game-set g) (lit band)) (game-depth g) (if (game-screens? g) 0 1))))
(def game-band (fn (_ g) (def hit (%st-band-hit g)) (if (null? hit) () (rest hit))))
(def game-band-from (fn (_ g) (def hit (%st-band-hit g)) (if (null? hit) 0 (first hit))))
(def band-name (fn (_ b) (first b)))
(def band-to (fn (_ b) (List ref 1 b)))
(def band-prop1 (fn (_ b key default) (data-prop1 b key default)))
; The forms the level in hand is made and drawn by: its screen's PROPS,
; where the set names it, then its band's, in front of the set's, so a
; knob or a glyph the screen or the band names is its own.
(def game-forms
  (fn (_ g)
    (def b (game-band g))
    (def s (game-screen-form g))
    (List append (if (null? s) () (rest (rest s))) (if (null? b) () (rest (rest b))) (game-set g))))
; The ARGS of every form among them headed HEAD, kept, and the first's
; first argument, or DEFAULT.
(def game-level-all (fn (_ g head) (%st-kept g 37 head game-forms)))
(def game-level-param1 (fn (_ g head default) (%st-one1 (game-level-all g head) default)))

; --- the player --------------------------------------------------------------

; The player is a vector: 0 row, 1 column, 2 hit points, 3 the most, 4
; strength, 5 the most, 6 level, 7 experience, 8 gold, 9 the armour
; worn, 10 the weapon wielded, 11 the rings worn, 12 food, 13 the
; conditions, (NAME . TURNS), 14 the seconds of oil in the lamp, or -1
; with no lamp lit yet, 15 whether the player has put the lamp out.
(def player-r (fn (_ p) (%st-ref p 0)))
(def player-c (fn (_ p) (%st-ref p 1)))
(def player-at! (fn (_ p r c) (%st-set! p 0 r) (%st-set! p 1 c)))
(def player-hp (fn (_ p) (%st-ref p 2)))
(def player-hp! (fn (_ p n) (%st-set! p 2 n)))
(def player-hpmax (fn (_ p) (%st-ref p 3)))
(def player-hpmax! (fn (_ p n) (%st-set! p 3 n)))
(def player-str (fn (_ p) (%st-ref p 4)))
(def player-str! (fn (_ p n) (%st-set! p 4 n)))
(def player-strmax (fn (_ p) (%st-ref p 5)))
(def player-strmax! (fn (_ p n) (%st-set! p 5 n)))
(def player-level (fn (_ p) (%st-ref p 6)))
(def player-level! (fn (_ p n) (%st-set! p 6 n)))
(def player-exp (fn (_ p) (%st-ref p 7)))
(def player-exp! (fn (_ p n) (%st-set! p 7 n)))
(def player-gold (fn (_ p) (%st-ref p 8)))
(def player-gold! (fn (_ p n) (%st-set! p 8 n)))
(def player-armour (fn (_ p) (%st-ref p 9)))
(def player-armour! (fn (_ p it) (%st-set! p 9 it)))
(def player-weapon (fn (_ p) (%st-ref p 10)))
(def player-weapon! (fn (_ p it) (%st-set! p 10 it)))
(def player-rings (fn (_ p) (%st-ref p 11)))
(def player-rings! (fn (_ p l) (%st-set! p 11 l)))
(def player-food (fn (_ p) (%st-ref p 12)))
(def player-food! (fn (_ p n) (%st-set! p 12 n)))
(def player-conditions (fn (_ p) (%st-ref p 13)))
(def player-conditions! (fn (_ p l) (%st-set! p 13 l)))
(def player-lamp (fn (_ p) (%st-ref p 14)))
(def player-lamp! (fn (_ p n) (%st-set! p 14 n)))
(def player-doused? (fn (_ p) (%st-ref p 15)))
(def player-doused! (fn (_ p out?) (%st-set! p 15 out?)))

(def %st-player-make
  (fn (_ set)
    (def spec (data-one set (lit player) (list 12 16)))
    (def p (Vector make 16 ()))
    (player-at! p 0 0)
    (player-hp! p (List ref 0 spec))
    (player-hpmax! p (List ref 0 spec))
    (player-str! p (List ref 1 spec))
    (player-strmax! p (List ref 1 spec))
    (player-level! p 1)
    (player-exp! p 0)
    (player-gold! p 0)
    (player-rings! p ())
    (player-food! p (data-get set (lit hunger) 1300))
    (player-lamp! p (data-get set (lit lamp) -1))
    (player-doused! p #f)
    (player-conditions! p ())
    p))

; A condition's turns left on WHO (a player or creature's conditions
; list, by its accessors), or 0.
(def %st-cond-turns
  (fn (self conds name)
    (match ((null? conds) 0)
           ((eq? (first (first conds)) name) (rest (first conds)))
           (#t (self (rest conds) name)))))
(def %st-cond-set
  (fn (_ conds name turns)
    (pair (pair name turns) (List reject (fn (_ p) (eq? (first p) name)) conds))))
(def %st-cond-tick
  (fn (_ conds)
    (List reject (fn (_ p) (< (rest p) 1)) (List map (fn (_ p) (pair (first p) (- (rest p) 1))) conds))))

(def player-condition (fn (_ p name) (%st-cond-turns (player-conditions p) name)))
(def player-condition! (fn (_ p name turns) (player-conditions! p (%st-cond-set (player-conditions p) name turns))))
(def player-tick! (fn (_ p) (player-conditions! p (%st-cond-tick (player-conditions p)))))

; --- creatures ---------------------------------------------------------------

; A creature is a vector: 0 its kind, (NAME GLYPH . PROPS), 1 row, 2
; column, 3 hit points, 4 its state (asleep, awake, wandering or
; fleeing), 5 the conditions, 6 an item it carries, 7 where it is
; making for, (R . C), or nil, 8 the hit points it was whole at, those
; it is made with.  Where it makes for is not saved: a creature read
; back picks its way afresh.
(def creature-make
  (fn (_ kind r c hp state)
    (def cr (Vector make 9 ()))
    (%st-set! cr 8 hp)
    (%st-set! cr 0 kind)
    (%st-set! cr 1 r)
    (%st-set! cr 2 c)
    (%st-set! cr 3 hp)
    (%st-set! cr 4 state)
    (%st-set! cr 5 ())
    cr))
(def creature-kind (fn (_ cr) (%st-ref cr 0)))
(def creature-r (fn (_ cr) (%st-ref cr 1)))
(def creature-c (fn (_ cr) (%st-ref cr 2)))
(def creature-at! (fn (_ cr r c) (%st-set! cr 1 r) (%st-set! cr 2 c)))
(def creature-hp (fn (_ cr) (%st-ref cr 3)))
(def creature-hp! (fn (_ cr n) (%st-set! cr 3 n)))
(def creature-state (fn (_ cr) (%st-ref cr 4)))
(def creature-state! (fn (_ cr s) (%st-set! cr 4 s)))
(def creature-carried (fn (_ cr) (%st-ref cr 6)))
(def creature-carried! (fn (_ cr it) (%st-set! cr 6 it)))
(def creature-target (fn (_ cr) (%st-ref cr 7)))
(def creature-target! (fn (_ cr at) (%st-set! cr 7 at)))
(def creature-name (fn (_ cr) (first (creature-kind cr))))
(def creature-glyph (fn (_ cr) (List ref 1 (creature-kind cr))))
(def creature-prop (fn (_ cr key default) (data-prop (creature-kind cr) key default)))
(def creature-prop1 (fn (_ cr key default) (data-prop1 (creature-kind cr) key default)))
(def creature-trait? (fn (_ cr flag) (data-trait? (creature-kind cr) flag)))
; The name of KIND, a creature's (NAME GLYPH . PROPS), after its
; article: its (article "WORD"), else "an" before a vowel, "a" before
; the rest.
(def state-a-kind
  (fn (_ kind)
    (def name (first kind))
    (def word (data-prop1 kind (lit article) ""))
    (Str8 append (match ((not (str=? word "")) word)
                        ((List any? (fn (_ v) (Str8 starts? v name)) (list "a" "e" "i" "o" "u" "A" "E" "I" "O" "U")) "an")
                        (#t "a"))
                 " " name)))
(def creature-condition (fn (_ cr name) (%st-cond-turns (%st-ref cr 5) name)))
(def creature-condition! (fn (_ cr name turns) (%st-set! cr 5 (%st-cond-set (%st-ref cr 5) name turns))))
(def creature-tick! (fn (_ cr) (%st-set! cr 5 (%st-cond-tick (%st-ref cr 5)))))
(def creature-conditions (fn (_ cr) (%st-ref cr 5)))
(def creature-whole (fn (_ cr) (%st-ref cr 8)))
(def creature-whole! (fn (_ cr n) (%st-set! cr 8 n)))

; --- items -------------------------------------------------------------------

; An item is a vector: 0 its form, (CLASS NAME . PROPS), 1 how many, 2
; charges, 3 enchantment, 4 its letter in the pack, 5 row, 6 column.
(def item-make
  (fn (_ form count charges)
    (def it (Vector make 7 ()))
    (%st-set! it 0 form)
    (%st-set! it 1 count)
    (%st-set! it 2 charges)
    (Vector set! 3 0 it)
    it))
(def item-form (fn (_ it) (%st-ref it 0)))
(def item-class (fn (_ it) (first (item-form it))))
(def item-name (fn (_ it) (List ref 1 (item-form it))))
(def item-prop (fn (_ it key default) (data-prop (item-form it) key default)))
(def item-prop1 (fn (_ it key default) (data-prop1 (item-form it) key default)))
(def item-count (fn (_ it) (%st-ref it 1)))
(def item-count! (fn (_ it n) (%st-set! it 1 n)))
(def item-charges (fn (_ it) (%st-ref it 2)))
(def item-charges! (fn (_ it n) (%st-set! it 2 n)))
(def item-enchant (fn (_ it) (%st-ref it 3)))
(def item-enchant! (fn (_ it n) (%st-set! it 3 n)))
(def item-letter (fn (_ it) (%st-ref it 4)))
(def item-letter! (fn (_ it l) (%st-set! it 4 l)))
(def item-r (fn (_ it) (%st-ref it 5)))
(def item-c (fn (_ it) (%st-ref it 6)))
(def item-at! (fn (_ it r c) (%st-set! it 5 r) (%st-set! it 6 c)))
(def item-class? (fn (_ it class) (eq? (item-class it) class)))
; Whether IT is of CLASS: one, any of a list, or anything for nil.
(def item-class-in?
  (fn (_ it class)
    (match ((null? class) #t)
           ((pair? class) (List any? (fn (_ c) (eq? (item-class it) c)) class))
           (#t (eq? (item-class it) class)))))

; --- making a game -----------------------------------------------------------

; The guises: each (guise CLASS NAME ...) of the set shuffled, as (CLASS .
; NAMES), so a class's Nth kind wears the Nth name this game.
(def %st-guises
  (fn (_ rng set)
    (List map (fn (_ args) (pair (first args) (rng shuffle (rest args)))) (data-all set (lit guise)))))

(def game-new
  (fn (_ set seed rows cols)
    (def g (Vector make 40 ()))
    (def rng (Random sw seed))
    (%st-put! g 0 rng)
    (%st-put! g 1 set)
    (%st-put! g 2 0)
    (%st-put! g 4 (%st-player-make set))
    (%st-put! g 9 0)
    (%st-put! g 12 (%st-guises rng set))
    (%st-put! g 14 0)
    (%st-put! g 16 rows)
    (%st-put! g 17 cols)
    (%st-put! g 18 "")
    (%st-put! g 19 seed)
    (%st-put! g 20 #f)
    (%st-put! g 21 ())
    (%st-put! g 22 ())
    (%st-put! g 23 ())
    (%st-put! g 24 ())
    (%st-put! g 25 ())
    (%st-put! g 26 ())
    (%st-put! g 27 ())
    (%st-put! g 28 ())
    (%st-put! g 29 ())
    (%st-put! g 30 ())
    (%st-put! g 32 ())
    (%st-put! g 33 0)
    (%st-put! g 34 ())
    g))

; --- messages ----------------------------------------------------------------

; TEXT said this turn, and kept in the log.
(def state-say!
  (fn (_ g text)
    (%st-put! g 8 (pair text (%st-get g 8)))
    (%st-put! g 15 (List take 100 (pair text (%st-get g 15))))))
; TEXT said as state-say! says it, carrying on the message said before
; it: a later line of a text written a line a row.
(def state-say-on!
  (fn (_ g text)
    (state-say! g text)
    (%st-put! g 39 (pair text (%st-get g 39)))))
; The messages shown, each with those that carry on it: ((TEXT ...) ...).
; A message is itself by same?, so two of one wording stay two.
(def game-paragraphs
  (fn (_ g)
    (def on (%st-get g 39))
    (List reverse
      (List fold
        (fn (_ acc m)
          (if (if (null? acc) #f (List any? (fn (_ o) (same? o m)) on))
            (pair (List append (first acc) (list m)) (rest acc))
            (pair (list m) acc)))
        () (game-messages g)))))
; A turn begins with no messages, no keys told and no blows.  What
; carries on is kept while a question is asked: --More-- holds the rest
; of the turn's messages, shown by the keys that answer it.
(def state-clear-messages!
  (fn (_ g)
    (%st-put! g 8 ()) (%st-put! g 35 ()) (%st-put! g 38 ())
    (when (null? (%st-get g 10)) (%st-put! g 39 ()))))
(def game-blows (fn (_ g) (%st-get g 35)))
(def game-said (fn (_ g) (%st-get g 38)))
; A blow struck this turn, for a front end to show: from FR FC at TR TC,
; HOW hit, miss, kill or touch, N the damage, WHAT what flew, or nil.
(def state-blow!
  (fn (_ g fr fc tr tc how n what) (%st-put! g 35 (pair (list (lit blow) fr fc tr tc how n what) (%st-get g 35)))))
(def state-clear-log! (fn (_ g) (%st-put! g 15 ())))

; TEXT with each {KEY} of SUBS, ((KEY . VALUE) ...), put in.
(def state-fill
  (fn (_ text subs)
    (List fold (fn (_ t sub) (Str8 replace (Str8 append "{" (first sub) "}") (rest sub) t)) text subs)))

; The set's message KEY, (message KEY "TEXT"), or in a region that does
; not say it, the set the game began on's, or DEFAULT, filled with SUBS.
(def state-text
  (fn (_ g key default subs)
    (def find (fn (_ all) (List find (fn (_ args) (eq? (first args) key)) all)))
    (def hit ((fn (_ h) (if (if (null? h) (game-below? g) #f) (find (data-all (game-top-set g) (lit message))) h))
              (find (game-all g (lit message)))))
    (state-fill (if (null? hit) default (List ref 1 hit)) subs)))

; Say the set's message KEY, or DEFAULT, filled with SUBS, and keep KEY
; among the turn's keys told.
(def state-tell!
  (fn (_ g key default subs)
    (%st-put! g 38 (pair key (%st-get g 38)))
    (state-say! g (state-text g key default subs))))

; --- dice and the compass ----------------------------------------------------

(def state-roll (fn (_ rng lo hi) (if (< hi lo) lo (rng between lo hi))))
(def state-chance? (fn (_ rng pct) (< (rng int 100) pct)))

(def %st-compass
  (list (pair "h" (pair 0 -1)) (pair "j" (pair 1 0)) (pair "k" (pair -1 0)) (pair "l" (pair 0 1))
        (pair "y" (pair -1 -1)) (pair "u" (pair -1 1)) (pair "b" (pair 1 -1)) (pair "n" (pair 1 1))
        (pair (lit left) (pair 0 -1)) (pair (lit down) (pair 1 0)) (pair (lit up) (pair -1 0)) (pair (lit right) (pair 0 1))))
(def %st-key=? (fn (_ a b) (if (str? a) (if (str? b) (str=? a b) #f) (eq? a b))))
; The (DR . DC) KEY moves by, or nil for a key that is no direction.
(def state-dir
  (fn (_ key)
    (def hit (List find (fn (_ p) (%st-key=? (first p) key)) %st-compass))
    (if (null? hit) () (rest hit))))
(def state-dirs (fn (_) (List map rest (List take 8 %st-compass))))

(def %st-max (fn (_ a b) (if (< a b) b a)))
; The moves from R1 C1 to R2 C2, a diagonal step counting one.
(def state-dist (fn (_ r1 c1 r2 c2) (%st-max (%st-abs (- r1 r2)) (%st-abs (- c1 c2)))))
; The world's day, (day DAWN DUSK START) of the set the game began on:
; the hours dawn and dusk come at, and the hour the game begins at, the
; clock's seconds counted on from it.  The hour of the day, 0 to 23, is
; -1 in a world with no day.
(def game-hour
  (fn (_ g)
    (def day (game-top-param g (lit day) ()))
    (if (null? day) -1 (% (int/ (+ (* 3600 (List ref 2 day)) (game-clock g)) 3600) 24))))
; Whether it is night in a world with a day: the hour before dawn or
; from dusk.
(def game-night?
  (fn (_ g)
    (def day (game-top-param g (lit day) ()))
    (def h (game-hour g))
    (if (null? day) #f (if (< h (List ref 0 day)) #t (not (< h (List ref 1 day)))))))
; Whether the player stands under the sky of a set in force that says
; (light day): neither inside nor under a roof.
(def game-sky?
  (fn (_ g)
    (def p (game-player g))
    (match ((not (eq? (game-param1 g (lit light) (lit dark)) (lit day))) #f)
           ((not (null? (game-inside g))) #f)
           (#t (= 0 (map-roof-at (game-map g) (player-r p) (player-c p)))))))
; Whether the level in hand lies under the sky by day: under the sky,
; and not night.  Then the whole of it is in view (see map-light-all!).
(def game-daylight?
  (fn (_ g) (if (game-sky? g) (if (game-night? g) #f (null? (game-weather-prop g (lit view) ()))) #f)))

; --- the weather -------------------------------------------------------------

; The world's weather, (weather HOURS (KIND WEIGHT SHIFT . PROPS) ...)
; of the set the game began on: a spell of HOURS each, its KIND drawn
; for the spell by WEIGHT from the game's seed and the spell's number,
; no draw of the dice, so a spell's weather is the same however it is
; come to.  SHIFT is degrees on the hour's temperature.  The KIND in
; force, or nil in a world with no weather.
(def %st-seconds-of-day
  (fn (_ g) ((fn (_ day) (+ (if (null? day) 0 (* 3600 (List ref 2 day))) (game-clock g))) (game-top-param g (lit day) ()))))
(def %st-mix
  (fn (_ a b)
    (def x (% (+ (* 7919 (% (%st-abs a) 100003)) (* 104729 (% b 100003))) 1000003))
    (% (+ (* x x) (* 31 b)) 1000003)))
(def %st-weather-kind
  (fn (_ g)
    (def spec (game-top-param g (lit weather) ()))
    (if (null? spec) ()
      ((fn (_ kinds)
         (def total (List fold (fn (_ n k) (+ n (List ref 1 k))) 0 kinds))
         (def spell (int/ (%st-seconds-of-day g) (* 3600 (first spec))))
         ((fn (self ks left)
            (match ((null? (rest ks)) (first ks))
                   ((< left (List ref 1 (first ks))) (first ks))
                   (#t (self (rest ks) (- left (List ref 1 (first ks)))))))
          kinds (% (%st-mix (game-seed g) spell) total)))
       (rest spec)))))
(def game-weather (fn (_ g) ((fn (_ k) (if (null? k) () (first k))) (%st-weather-kind g))))
; The values of the property KEY of the weather in force, or DEFAULT.
(def game-weather-prop
  (fn (_ g key default)
    ((fn (_ k) (if (null? k) default (data-prop k key default))) (%st-weather-kind g))))
; The temperature, whole degrees: the world's (temperature LOW HIGH
; PEAK), LOW at dawn rising to HIGH at the hour PEAK and falling back to
; LOW by the next dawn, and the weather's SHIFT on it; nil in a world
; with no temperature or no day.
(def game-temperature
  (fn (_ g)
    (def spec (game-top-param g (lit temperature) ()))
    (def day (game-top-param g (lit day) ()))
    (if (if (null? spec) #t (null? day)) ()
      ((fn (_ low high dawn h k)
         (def rise (% (+ (- (List ref 2 spec) dawn) 24) 24))
         (def at (% (+ (- h dawn) 24) 24))
         (+ (if (< at rise) (+ low (int/ (* (- high low) at) rise)) (- high (int/ (* (- high low) (- at rise)) (- 24 rise))))
            (if (null? k) 0 (List ref 2 k))))
       (first spec) (List ref 1 spec) (first day) (game-hour g) (%st-weather-kind g)))))

; --- the moon ----------------------------------------------------------------

; The world's moon, (moon DAYS START (NAME . PROPS) ...) of the set the
; game began on: a month of DAYS days, the game begun on its day START,
; the phases sharing the days in turn.  The moon's day turns halfway
; from dawn to dusk, so a night has the one phase.  The phase in force,
; or nil in a world with no moon or no day.
(def %st-moon-phase
  (fn (_ g)
    (def spec (game-top-param g (lit moon) ()))
    (def day (game-top-param g (lit day) ()))
    (if (if (null? spec) #t (null? day)) ()
      ((fn (_ days phases)
         (def turn (* 1800 (+ (List ref 0 day) (List ref 1 day))))
         (def d (% (int/ (+ (* 86400 (+ days (List ref 1 spec))) (- (%st-seconds-of-day g) turn)) 86400) days))
         (List ref (int/ (* d (List length phases)) days) phases))
       (first spec) (List drop 2 spec)))))
; The moon's phase, its NAME, when it is seen: by night, under weather
; without (moonless); else nil.
(def %st-moon-seen
  (fn (_ g)
    (match ((not (game-night? g)) ())
           ((not (eq? (game-weather-prop g (lit moonless) #f) #f)) ())
           (#t (%st-moon-phase g)))))
(def game-moon (fn (_ g) ((fn (_ m) (if (null? m) () (first m))) (%st-moon-seen g))))
; The first value of the property KEY of the moon seen, or DEFAULT: a
; phase's properties stand in for the set's by night while it is seen.
(def game-moon-param1
  (fn (_ g key default)
    ((fn (_ m) (if (null? m) default (data-prop1 (pair () m) key default))) (%st-moon-seen g))))
; Whether R C is in the player's sight, which is what a creature goes
; by: in view, and by daylight, when everything is, within the set's
; (view N) by a clear line.
(def state-in-sight?
  (fn (_ g r c)
    (def p (game-player g))
    (match ((not (map-visible? (game-map g) r c)) #f)
           ((game-daylight? g) (map-sight? (game-map g) (player-r p) (player-c p) r c (game-param1 g (lit view) 8)))
           (#t #t))))
; Whether the two cells touch: a move apart, and not the same cell.
(def state-adjacent?
  (fn (_ r1 c1 r2 c2) (if (if (= r1 r2) (= c1 c2) #f) #f (< (state-dist r1 c1 r2 c2) 2))))
; Whether D, a (LO HI) of levels, covers DEPTH.
(def state-covers? (fn (_ d depth) (if (< depth (first d)) #f (not (< (List ref 1 d) depth)))))
(def state-sign (fn (_ n) (match ((< n 0) -1) ((< 0 n) 1) (#t 0))))

; --- lookups -----------------------------------------------------------------

(def state-creature-at
  (fn (_ g r c)
    (List find (fn (_ cr) (if (= (creature-r cr) r) (= (creature-c cr) c) #f)) (game-creatures g))))
(def state-items-at
  (fn (_ g r c)
    (List filter (fn (_ it) (if (= (item-r it) r) (= (item-c it) c) #f)) (game-floor g))))
(def state-player-at? (fn (_ g r c) (if (= (player-r (game-player g)) r) (= (player-c (game-player g)) c) #f)))
; The living creature named NAME, or nil.
(def state-creature-named
  (fn (_ g name) (List find (fn (_ cr) (str=? (creature-name cr) name)) (game-creatures g))))
; Whether a creature could step onto R C: walkable, and nobody there.
(def state-free?
  (fn (_ g r c)
    (match ((not (map-walkable? (game-map g) r c)) #f)
           ((state-player-at? g r c) #f)
           ((not (null? (state-creature-at g r c))) #f)
           (#t #t))))

; An object is itself by same?: eq? holds between two vectors alike.
(def state-remove-creature! (fn (_ g cr) (game-creatures! g (List reject (fn (_ x) (same? x cr)) (game-creatures g)))))
(def state-remove-floor! (fn (_ g it) (game-floor! g (List reject (fn (_ x) (same? x it)) (game-floor g)))))
(def state-remove-pack! (fn (_ g it) (game-pack! g (List reject (fn (_ x) (same? x it)) (game-pack g)))))

; --- the player's worth in a fight ------------------------------------------

; The sum of (bonus KEY N) over the rings worn.
(def state-ring-bonus
  (fn (_ g key)
    (List fold (fn (_ acc ring)
                 (def b (item-prop ring (lit bonus) ()))
                 (if (if (null? b) #f (eq? (first b) key)) (+ acc (List ref 1 b)) acc))
               0 (player-rings (game-player g)))))
(def state-ring? (fn (_ g key) (< 0 (state-ring-bonus g key))))

; Whether the level is one of the set's (gentle N) first.
(def state-gentle?
  (fn (_ g) (def n (game-param1 g (lit gentle) 0)) (if (< 0 n) (not (< n (game-depth g))) #f)))

(def state-strength (fn (_ g) (+ (player-str (game-player g)) (state-ring-bonus g (lit strength)))))

; The strength IT asks, its (strength N) less its enchantment, beyond
; the player's: 0 with none asked, or enough had.
(def state-shortfall
  (fn (_ g it)
    (def need (item-prop1 it (lit strength) 0))
    (def short (- (- need (item-enchant it)) (state-strength g)))
    (match ((= need 0) 0) ((< short 0) 0) (#t short))))

; The player's defence: the armour's, its enchantment, less what it
; asks in strength beyond the player's, and the rings'.
(def state-defence
  (fn (_ g)
    (def a (player-armour (game-player g)))
    (+ (if (null? a) 0 (- (+ (item-prop1 a (lit armour) 0) (item-enchant a)) (state-shortfall g a)))
       (state-ring-bonus g (lit protection)))))

(provide roguelike/state
  game-rng game-rng! game-set game-depth game-depth! game-map game-map! game-player game-creatures game-creatures!
  game-floor game-floor! game-pack game-pack! game-messages game-messages! game-turn game-turn! game-clock game-clock!
  game-ask game-ask! game-over game-over! game-guises game-known game-known! game-told game-told! game-deepest game-deepest!
  game-log game-rows game-cols game-epitaph game-epitaph! game-seed game-goal-placed? game-goal-placed!
  game-pages-placed game-page-placed! game-quests game-quest-state game-quest-state! game-placed game-placed?
  game-regions game-region game-below? game-top-set game-top-param game-world-all game-go-below! game-go-above!
  game-screen-form game-screen-name game-home game-place
  game-placed! game-sure game-sure? game-sure! game-traps game-traps! game-exploring game-exploring? game-exploring!
  game-screen game-screen! game-kept game-kept-level game-keep! game-chain game-chain!
  game-doors game-door game-door! game-inside game-inside! game-level-key
  game-world game-screens? game-world-cols game-world-rows game-hub game-screen-distance game-screen-in?
  game-screen-key
  game-all game-param game-param1 game-band game-band-from band-name band-to band-prop1 game-forms
  game-level-all game-level-param1 game-new
  player-r player-c player-at! player-hp player-hp! player-hpmax player-hpmax! player-str player-str!
  player-strmax player-strmax! player-level player-level! player-exp player-exp! player-gold player-gold!
  player-armour player-armour! player-weapon player-weapon! player-rings player-rings! player-food player-food!
  player-conditions player-conditions! player-lamp player-lamp! player-doused? player-doused! player-condition player-condition! player-tick!
  creature-make creature-kind creature-r creature-c creature-at! creature-hp creature-hp! creature-state
  creature-state! creature-carried creature-carried! creature-target creature-target! creature-name creature-glyph creature-prop creature-prop1 state-a-kind
  creature-trait? creature-condition creature-condition! creature-tick! creature-conditions creature-whole creature-whole!
  item-make item-form item-class item-name item-prop item-prop1 item-count item-count! item-charges
  item-charges! item-enchant item-enchant! item-letter item-letter! item-r item-c item-at! item-class? item-class-in?
  state-say! state-say-on! game-paragraphs state-clear-messages! game-blows game-said state-blow! state-clear-log! state-fill state-text state-tell!
  state-roll state-chance? state-dir state-dirs state-dist state-adjacent? state-in-sight? game-daylight? game-sky? game-night? game-hour game-weather game-weather-prop game-temperature game-moon game-moon-param1 state-covers? state-sign
  state-creature-at state-creature-named state-items-at state-player-at? state-free?
  state-remove-creature! state-remove-floor! state-remove-pack!
  state-ring-bonus state-ring? state-gentle? state-defence state-strength state-shortfall)
