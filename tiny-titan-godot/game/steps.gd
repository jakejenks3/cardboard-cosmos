class_name Steps
extends RefCounted
## The weight jump of a lift (2026-11-28; the user picked it: "The aim always asks for +5 lb, whatever the lift. For
## lateral raises, +5 lb per dumbbell is a huge jump. Each lift could have its own step (2.5, 5, 10, or your cable
## stack's plates), so aims only ask for weights you can actually load").
##
## A lift's step is, in this order:
##   "set"      the player's own: settings.liftSteps = {normalized lift name: {"name", "step", "unit"}} (the lift
##              page's "Weight jumps" card, the Log tab's More sheet); in the unit it was set in.
##   "log"      worked out from the weights the player has used for it (`inferred`): the smallest gap between two
##              of them (15, 20, 25 lb is a step of 5; 27.5, 35, 42.5 a step of 7.5), when that is a jump equipment
##              comes in (OPTIONS). Not for a barbell lift: plates make any step.
##   "default"  2.5 kg / 5 lb, as it always was.
## The aim (LiftTrend.next_target), the challenges (Challenges.options), a prep's first aim and the Log tab's
## weight steppers and "+N" key of that exercise go by it. The Log tab's own "± 5 lb" key and Settings -> Step stay
## what one tap is for a lift that has no step of its own.
##
## Pure logic: tests/steps_test.gd.

const KEY = "liftSteps"
## The jumps equipment comes in, per unit: what `inferred` accepts.
const OPTIONS = {"kg": [0.5, 1.0, 1.25, 2.0, 2.5, 5.0, 7.5, 10.0], "lb": [1.0, 2.5, 5.0, 7.5, 10.0, 12.5, 15.0, 20.0]}
## The keys offered on screen, per unit.
const CHOICES = {"kg": [1.0, 1.25, 2.5, 5.0, 10.0], "lb": [2.5, 5.0, 10.0, 15.0, 20.0]}
const DEFAULT = {"kg": 2.5, "lb": 5.0}
## A gap past this (per unit) is taken as the step only when it is seen twice (10, 30 lb is not a 20 lb stack).
const SURE_UP_TO = {"kg": 5.0, "lb": 10.0}
## Weights are read to this (per unit) before they are compared.
const SNAP = {"kg": 0.25, "lb": 0.5}
## How many of the lift's latest days are looked at.
const LOOK_BACK = 12


static func key(lift_name: String) -> String:
	return Xp.normalize_exercise(lift_name)


static func _unit(settings: Dictionary) -> String:
	return "lb" if str(settings.get("weightUnit", "kg")) == "lb" else "kg"


## The stored marks: {key: {"name", "step", "unit"}}.
static func marks(settings: Dictionary) -> Dictionary:
	var m = settings.get(KEY)
	return m if m is Dictionary else {}


## The player's own step for this lift, in `wu` (0: none set).
static func marked(settings: Dictionary, lift_name: String, wu: String) -> float:
	var m = marks(settings).get(key(lift_name))
	if not (m is Dictionary):
		return 0.0
	var step = float(m.get("step", 0.0))
	if step <= 0.0:
		return 0.0
	var unit = "lb" if str(m.get("unit", wu)) == "lb" else "kg"
	if unit == wu:
		return step
	return Fmt.kg_to_unit(Fmt.unit_to_kg(step, unit), wu)


## The marks with this lift's step set (`step` in `wu`), or taken off (step 0: worked out again). A new dictionary.
static func with_mark(settings: Dictionary, lift_name: String, step: float, wu: String) -> Dictionary:
	var out = marks(settings).duplicate(true)
	var k = key(lift_name)
	if k == "":
		return out
	if step <= 0.0:
		out.erase(k)
	else:
		out[k] = {"name": lift_name.strip_edges(), "step": step, "unit": wu}
	return out


## The marks after a lift was renamed: its step goes with it. `joined`: a lift of the new name was there already,
## and that one's step is kept.
static func renamed(settings: Dictionary, old_name: String, new_name: String, joined: bool) -> Dictionary:
	var out = marks(settings).duplicate(true)
	var was = out.get(key(old_name))
	out.erase(key(old_name))
	if joined or key(new_name) == "" or not (was is Dictionary):
		return out
	var kept = (was as Dictionary).duplicate()
	kept["name"] = new_name.strip_edges()
	out[key(new_name)] = kept
	return out


## The step the lift's own weights show, in `wu` (0: cannot tell). `history`: [{date, sets}] newest first.
static func inferred(history: Array, wu: String, lift_name: String = "") -> float:
	if lift_name != "" and Plates.is_barbell(lift_name):
		return 0.0
	var snap = float(SNAP.get(wu, 0.5))
	var seen = {}
	for h in history.slice(0, LOOK_BACK):
		for one in h.get("sets", []):
			if not (one is Dictionary) or int(one.get("reps", 0)) <= 0:
				continue
			if str(one.get("band", "")) != "" or int(one.get("holdSec", 0)) > 0:
				continue
			var kg = float(one.get("weightKg", 0.0))
			if kg <= 0.0:
				continue
			var u = roundf(Fmt.kg_to_unit(kg, wu) / snap) * snap
			seen[u] = true
	var ws = seen.keys()
	if ws.size() < 2:
		return 0.0
	ws.sort()
	var best = 0.0
	var times = 0
	for i in range(1, ws.size()):
		var gap = float(ws[i]) - float(ws[i - 1])
		if gap <= 0.0:
			continue
		if best <= 0.0 or gap < best - 1e-6:
			best = gap
			times = 1
		elif absf(gap - best) <= 1e-6:
			times += 1
	if best <= 0.0:
		return 0.0
	var fits = false
	for o in OPTIONS.get(wu, []):
		if absf(float(o) - best) <= 1e-6:
			fits = true
	if not fits:
		return 0.0
	if best > float(SURE_UP_TO.get(wu, 10.0)) + 1e-6 and times < 2:
		return 0.0
	return best


## A lift's step: {"step" (in the player's unit), "kg", "unit", "how": "set" | "log" | "default"}.
## `history`: the lift's own days ([{date, sets}] newest first), or [] when it has none.
static func of(settings: Dictionary, lift_name: String, history: Array = []) -> Dictionary:
	var wu = _unit(settings)
	var step = marked(settings, lift_name, wu)
	var how = "set"
	if step <= 0.0:
		step = inferred(history, wu, lift_name)
		how = "log"
	if step <= 0.0:
		step = float(DEFAULT[wu])
		how = "default"
	return {"step": step, "kg": Fmt.unit_to_kg(step, wu), "unit": wu, "how": how}


## The step in kg.
static func kg(settings: Dictionary, lift_name: String, history: Array = []) -> float:
	return float(of(settings, lift_name, history).kg)


## A lift's history out of LiftLibrary.stats' dictionary ([] when it has none).
static func history_in(hist: Dictionary, lift_name: String) -> Array:
	var st = hist.get(key(lift_name))
	if st is Dictionary and st.get("history") is Array:
		return st.history
	return []


## The step in kg from the settings and LiftLibrary.stats' dictionary.
static func kg_from(settings: Dictionary, hist: Dictionary, lift_name: String) -> float:
	return kg(settings, lift_name, history_in(hist, lift_name))


## "5 lb" / "2.5 kg" / "7.5 lb".
static func words(step: float, wu: String) -> String:
	return "%s %s" % [TTUtil.num_str(step), wu]


# ---------------------------------------------------------------------------
# The step travels with the sets (as Sides' and the rep range's tags do)
# ---------------------------------------------------------------------------

## On COPIES of sets: the lift's own weight jump in kg, and the load a rep carries besides its weightKg (the body, for
## a weighted pull-up: BodyLoad), so LiftTrend.next_target can tell a big jump from a small one.
const TAG = "step"
const BASE = "stepBase"


## Copies of these sets that carry the lift's step (kg; 0 takes it off) and base load (kg; 0 takes it off). The
## sets given are left as they are; stored sets are never tagged.
static func tag_sets(sets: Array, step_kg: float, base_kg: float = 0.0) -> Array:
	var out = []
	for one in sets:
		if not (one is Dictionary):
			out.append(one)
			continue
		var c = one.duplicate()
		if step_kg > 0.0:
			c[TAG] = step_kg
		else:
			c.erase(TAG)
		if base_kg > 0.0:
			c[BASE] = base_kg
		else:
			c.erase(BASE)
		out.append(c)
	return out


## A lift's history ([{date, id, sets}]) with its sets tagged: new rows, new sets.
static func tagged(history: Array, step_kg: float, base_kg: float = 0.0) -> Array:
	var out = []
	for h in history:
		var row = h.duplicate()
		row["sets"] = tag_sets(h.get("sets", []), step_kg, base_kg)
		out.append(row)
	return out


## The step these sets carry, else `default_kg`.
static func of_sets(sets: Array, default_kg: float) -> float:
	for one in sets:
		if one is Dictionary and float(one.get(TAG, 0.0)) > 0.0:
			return float(one[TAG])
	return default_kg


## The load a rep of these sets carries besides its weightKg (0 untagged).
static func base_of(sets: Array) -> float:
	for one in sets:
		if one is Dictionary and float(one.get(BASE, 0.0)) > 0.0:
			return float(one[BASE])
	return 0.0


## The tags a lift's sets need for an aim, from the settings and LiftLibrary.stats' dictionary: its own step when
## that is not the usual one (`usual_kg`), and `base_kg`. The same sets when there is nothing to say.
static func tag_for(sets: Array, settings: Dictionary, hist: Dictionary, lift_name: String, usual_kg: float, base_kg: float = 0.0) -> Array:
	var k = kg_from(settings, hist, lift_name)
	var own = k if absf(k - usual_kg) > 1e-6 else 0.0
	if own <= 0.0 and base_kg <= 0.0:
		return sets
	return tag_sets(sets, own, base_kg)
