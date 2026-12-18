class_name Pairs
extends RefCounted
## Dumbbell lifts whose weight is typed PER DUMBBELL, two dumbbells lifted (2026-11-28, the user: "I want to input
## dumbbell numbers as each individual dumbbell, but when listing total weight for records or total weight lifted
## for tonnage and stuff like that make sure they get doubled to account for total weight lifted").
##
## A set of such a lift is stored as typed (50 lb = each dumbbell is 50 lb). Everything that ADDS UP weight lifted
## counts both dumbbells (x2): the rules' session volume (Xp.session_stats: so the XP for volume, the lifetime weight
## lifted, the trophies over it and the "most volume in a session" record), the weight moved of a workout, a week, a
## recap, the training summary, a lift's page ("Moved", "Most weight moved in a day", "lifted in all"), the workout's
## receipt and replay. What stays PER DUMBBELL: the sets, the heaviest set and its records, the estimated one-rep max,
## the aims, the challenges, the plates (none), the strength standards: the weight you pick up.
##
## STORED: settings.dumbbells = {normalized lift name: {"name", "on"}}, only where the player's switch differs from
## `usual` (the way Sides keeps its marks). A lift without a mark goes by `usual`: its variation names dumbbells and
## it is not a one-dumbbell lift (ONE_MOVES: a pullover, a goblet squat, a hip thrust...; ONE_WORDS: single arm,
## concentration, overhead...), and its reps are not both sides added up (Sides: an alternating curl typed as left +
## right moved ONE dumbbell a rep).
##
## The rules learn it from `use(settings)`, which App calls before every replay (Pairs.active). Off by default, so
## the parity fixtures and every test that does not go through App replay as they always did. Places that only see
## SETS (LiftTrend.day, LiftHistory.volume_kg) read a "dumbbells": 2 tag on COPIES of the sets (`tagged`,
## `tag_sets`: the lift's page tags its history); stored sets are never tagged.
##
## Pure logic: tests/pairs_test.gd.

const KEY = "dumbbells"
## On screen, where there is little room.
const SHORT = "×2"
## Movements done with ONE dumbbell, lower case (a goblet squat is "Squat - Dumbbell").
const ONE_MOVES = ["pullover", "swing", "hip thrust", "snatch", "turkish get-up", "calf raise", "squat", "goblet squat"]
## Words in a variation that mean one dumbbell at a time.
const ONE_WORDS = ["single arm", "one arm", "1 arm", "single leg", "concentration", "overhead", "goblet"]

## Set by App (`use`): the replay and every screen count both dumbbells only while this is on.
static var active: bool = false
static var _settings: Dictionary = {}
static var _memo: Dictionary = {}
static var _memo_sig: int = 0


## App's settings for the rules and the screens (called before every replay and when a switch changes).
static func use(settings: Dictionary) -> void:
	_settings = settings
	active = true
	_memo = {}


## Back to counting every weight once (tests).
static func off() -> void:
	_settings = {}
	active = false
	_memo = {}


static func key(lift_name: String) -> String:
	return Xp.normalize_exercise(lift_name)


## The stored marks: {key: {"name", "on"}}.
static func marks(settings: Dictionary) -> Dictionary:
	var m = settings.get(KEY)
	return m if m is Dictionary else {}


## Is this a dumbbell lift: its variation names dumbbells, or names no equipment and the library movement's usual
## equipment is dumbbells (LiftNames.canon leaves it unsaid next to another word: "Lateral Raise - Seated", "Lateral
## Raise - Home", "Hammer Curl - Alternating", a plain "Lateral Raise").
static func is_dumbbell(lift_name: String) -> bool:
	var sp = LiftNames.split(lift_name)
	var v = str(sp.variation).to_lower()
	if v.contains("dumbbell") or v.split(" ").has("db") or v.split(" ").has("dbs"):
		return true
	if LiftNames.gear_of(v).is_empty():
		var e = LiftNames.movement(str(sp.move))
		return e is Dictionary and str(e.get("usual", "")) == "Dumbbell"
	return false


## Two dumbbells, weight typed per dumbbell, when the player has said nothing about it?
static func usual(settings: Dictionary, lift_name: String) -> bool:
	if not is_dumbbell(lift_name):
		return false
	var sp = LiftNames.split(lift_name)
	var move = str(sp.move).to_lower().strip_edges()
	var v = str(sp.variation).to_lower()
	if ONE_MOVES.has(move):
		return false
	# (a lift of the body, a pull-up or a dip: a dumbbell on it is one, held or hung)
	var entry = LiftNames.movement(str(sp.move))
	if entry is Dictionary and (entry.get("only", []) as Array).has("Bodyweight"):
		return false
	for w in ONE_WORDS:
		if v.contains(w):
			return false
	# (an alternating curl typed as left + right: each rep moved one dumbbell)
	if Sides.both(settings, lift_name):
		return false
	return true


## Is this lift's weight per dumbbell, two of them?
static func on(settings: Dictionary, lift_name: String) -> bool:
	var m = marks(settings).get(key(lift_name))
	if m is Dictionary and m.has("on"):
		return bool(m.on)
	return usual(settings, lift_name)


## How many times a set's weight counts in a total: 2 or 1.
static func n(settings: Dictionary, lift_name: String) -> int:
	return 2 if on(settings, lift_name) else 1


## The same, with App's settings (`use`); 1 while not active.
## (2026-12-17) Remembered per name: the day's plan and the look-ahead ask this for every exercise of the log, several
## times over, and it was most of what LiftLibrary.stats cost. What it depends on besides the name is the two sets of
## marks (the player's ×2 switches, and L+R: Sides), so the memory is dropped when either changes.
static func n_of(lift_name: String) -> int:
	if not active:
		return 1
	var sig = hash([_settings.get(KEY), _settings.get(Sides.KEY)])
	if sig != _memo_sig:
		_memo = {}
		_memo_sig = sig
	var got = _memo.get(lift_name)
	if got != null:
		return int(got)
	var out = n(_settings, lift_name)
	_memo[lift_name] = out
	return out


## An exercise of a session: its own "dumbbells" flag when it has one (the Log tab's ×2 key, before the workout is
## saved), else what is known of the lift.
static func n_ex(ex: Dictionary) -> int:
	if not active:
		return 1
	var f = ex.get(KEY)
	if f is bool:
		return 2 if f else 1
	return n(_settings, str(ex.get("name", "")))


## The marks with this lift switched on or off (a new dictionary). Only a switch that differs from `usual` is kept.
static func with_mark(settings: Dictionary, lift_name: String, want: bool) -> Dictionary:
	var out = marks(settings).duplicate(true)
	var k = key(lift_name)
	if k == "":
		return out
	if want == usual(settings, lift_name):
		out.erase(k)
	else:
		out[k] = {"name": lift_name.strip_edges(), "on": want}
	return out


## The marks after a lift was renamed: it stays what it was. `joined`: a lift of the new name was there already,
## and that one's way of counting is kept.
static func renamed(settings: Dictionary, old_name: String, new_name: String, joined: bool, was_on = null) -> Dictionary:
	var was = on(settings, old_name) if was_on == null else bool(was_on)
	var out = marks(settings).duplicate(true)
	out.erase(key(old_name))
	if joined or key(new_name) == "":
		return out
	var now = settings.duplicate()
	now[KEY] = out
	if on(now, new_name) != was:
		out = with_mark(now, new_name, was)
	return out


## Copies of these sets tagged with how many times their weight counts ("dumbbells": 2); with 1 the tag is taken
## off. The sets given are left as they are.
static func tag_sets(sets: Array, k: int) -> Array:
	var out = []
	for one in sets:
		if not (one is Dictionary):
			out.append(one)
			continue
		var c = one.duplicate()
		if k > 1:
			c[KEY] = k
		else:
			c.erase(KEY)
		out.append(c)
	return out


## A lift's history ([{date, id, sets}]) with its sets tagged: new rows, new sets.
static func tagged(history: Array, k: int) -> Array:
	var out = []
	for h in history:
		var row = h.duplicate()
		row["sets"] = tag_sets(h.get("sets", []), k)
		out.append(row)
	return out


## How many times a tagged set's weight counts (1 untagged).
static func of_set(one) -> int:
	if one is Dictionary:
		return maxi(1, int(one.get(KEY, 1)))
	return 1
