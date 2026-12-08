class_name BodyLoad
extends RefCounted
## Bodyweight lifts count the player's BODY WEIGHT in the weight moved (2026-11-28; the user picked it after the
## dumbbell change: "Pull-ups, dips and push-ups add nothing to tonnage right now. They'd count your latest weigh-in
## (plus any weight you add)").
##
## A rep of a lift in SHARE moves that share of the body: a pull-up, chin-up, dip, muscle-up or handstand push-up all
## of it, a push-up about two thirds, an inverted row about 60%. Weight added (a belt, a vest) is the set's own
## weightKg, as before. The body weight is the weigh-in on or before the workout's day (else the first one after it);
## with no weigh-in at all nothing is added. Not counted: a hold (seconds), a variation that says assisted, machine or bench (LESS; a kneeling or incline push-up counts half),
## a band on a hanging lift or a dip (it takes weight off, nobody knows how much), leg and core work.
##
## WHAT CHANGES: the weight moved of a workout, a day, a week, a recap, a lift ("lifted in all", its Moved view), the
## lifetime weight lifted and its trophies, the most moved in a session. WHAT DOES NOT: the XP. A bodyweight rep
## already has its own XP (Xp.LIFT_XP_PER_BW_REP), so the body weight is kept apart from the volume the XP is paid
## for: Xp.session_stats gives it as "bodyVolumeKg" (null unless there is some), never inside "volumeKg".
##
## The rules learn the weigh-ins from `use(body)`, which App calls before every replay (as Pairs.use). Off by
## default, so the parity fixtures and every rules test without App replay as they always did. Places that only see
## SETS read a "bodyKg" tag (kg a rep) on COPIES of the sets (`tag_sets`, `tagged`); stored sets are never tagged.
##
## Pure logic: tests/body_load_test.gd.

## On COPIES of sets: the kg of body a rep of this set moved.
const TAG = "bodyKg"
## Movement (lower case) -> the share of the body a rep moves.
const SHARE = {"pull-up": 1.0, "chin-up": 1.0, "muscle-up": 1.0, "dip": 1.0, "handstand push-up": 1.0, "push-up": 0.65, "inverted row": 0.6}
## Lifts a band takes weight OFF (hanging from it, standing in it): a banded set of these is not counted.
const BAND_HELPS = ["pull-up", "chin-up", "muscle-up", "dip"]
## Words in a variation that mean the body is not all there is to it: [word, the share it leaves (0: not counted)].
## A machine or an assist takes off nobody knows how much; a bench dip and a kneeling or incline push-up move less.
const LESS = [["assist", 0.0], ["machine", 0.0], ["bench", 0.0], ["kneeling", 0.5], ["incline", 0.5]]

static var active: bool = false
## [[date, kg]] by date.
static var _weights: Array = []


## The weigh-ins the rules and the screens go by (App: before every replay, and when a check-in changes).
static func use(body: Array) -> void:
	_weights = weights_of(body)
	active = true


## Back to counting no body weight (tests).
static func off() -> void:
	_weights = []
	active = false


## The check-ins that have a weight, as [[date, kg]] by date (two of one day: the one made later counts).
static func weights_of(body: Array) -> Array:
	var rows = []
	for b in body:
		if b is Dictionary and float(b.get("weightKg", 0.0)) > 0.0 and str(b.get("date", "")) != "":
			rows.append([str(b.date), float(b.weightKg), float(b.get("createdAt", 0))])
	rows.sort_custom(func(a, c):
		if str(a[0]) != str(c[0]):
			return str(a[0]) < str(c[0])
		return float(a[2]) < float(c[2]))
	var out = []
	for r in rows:
		if not out.is_empty() and str(out[-1][0]) == str(r[0]):
			out[-1] = [r[0], r[1]]
		else:
			out.append([r[0], r[1]])
	return out


## The body weight on a day from [[date, kg]] by date: the weigh-in on or before it, else the first after it; 0 with none.
static func kg_in(weights: Array, date: String) -> float:
	var kg = 0.0
	for w in weights:
		if str(w[0]) <= date:
			kg = float(w[1])
		else:
			if kg <= 0.0:
				kg = float(w[1])
			break
	return kg


## The same with App's weigh-ins (`use`); 0 while not active.
static func kg_on(date: String) -> float:
	if not active:
		return 0.0
	return kg_in(_weights, date)


## The movement of a lift as SHARE names it: the library's name for it (its other names read too: "Pullups",
## "Push Up"), lower case.
static func _move_key(lift_name: String) -> String:
	var sp = LiftNames.split(lift_name)
	var e = LiftNames.movement(str(sp.move))
	if e is Dictionary and str(e.get("name", "")) != "":
		return str(e.name).to_lower()
	return str(sp.move).to_lower().strip_edges()


## The share of the body a rep of this lift moves: 0 for a lift that is not counted.
static func share(lift_name: String) -> float:
	var s = float(SHARE.get(_move_key(lift_name), 0.0))
	if s <= 0.0:
		return 0.0
	var v = str(LiftNames.split(lift_name).variation).to_lower()
	for w in LESS:
		if v.contains(str(w[0])):
			s = minf(s, float(w[1]))
	return s


## Does this set of the lift count the body: reps, no hold, and no band that takes weight off.
static func counts(lift_name: String, one) -> bool:
	if not (one is Dictionary) or int(one.get("reps", 0)) <= 0 or int(one.get("holdSec", 0)) > 0:
		return false
	if str(one.get("band", "")) != "" and BAND_HELPS.has(_move_key(lift_name)):
		return false
	return true


## The kg of body a rep of this lift moved on that day (0: not counted, or no weigh-in).
static func per_rep(lift_name: String, date: String) -> float:
	var s = share(lift_name)
	if s <= 0.0:
		return 0.0
	return s * kg_on(date)


## The body weight an exercise of a session moved, in kg: reps x share x the body weight of that day.
static func of_exercise(ex: Dictionary, date: String) -> float:
	var nm = str(ex.get("name", ""))
	var k = per_rep(nm, date)
	if k <= 0.0:
		return 0.0
	var total = 0.0
	for one in ex.get("sets", []):
		if counts(nm, one):
			total += int(one.reps) * k
	return total


## The body weight a lift session moved, in kg.
static func of_session(s: Dictionary) -> float:
	if not active or str(s.get("discipline", "")) != "lift":
		return 0.0
	var total = 0.0
	for ex in s.get("exercises", []):
		total += of_exercise(ex, str(s.get("date", "")))
	return total


## Copies of these sets of a lift done on `date`, tagged with the kg of body a rep moved (the tag is taken off a
## set that does not count). The sets given are left as they are.
static func tag_sets(sets: Array, lift_name: String, date: String) -> Array:
	var k = per_rep(lift_name, date)
	var out = []
	for one in sets:
		if not (one is Dictionary):
			out.append(one)
			continue
		var c = one.duplicate()
		if k > 0.0 and counts(lift_name, one):
			c[TAG] = k
		else:
			c.erase(TAG)
		out.append(c)
	return out


## A lift's history ([{date, id, sets}]) with its sets tagged by each day's body weight: new rows, new sets.
static func tagged(history: Array, lift_name: String) -> Array:
	var out = []
	for h in history:
		var row = h.duplicate()
		row["sets"] = tag_sets(h.get("sets", []), lift_name, str(h.get("date", "")))
		out.append(row)
	return out


## The kg of body a rep of a tagged set moved (0 untagged).
static func of_set(one) -> float:
	if one is Dictionary:
		return maxf(0.0, float(one.get(TAG, 0.0)))
	return 0.0


## "your full body weight" / "about 65% of your body weight", for a line on screen ("" for a lift not counted).
static func share_words(lift_name: String) -> String:
	var s = share(lift_name)
	if s <= 0.0:
		return ""
	if s >= 0.999:
		return "your full body weight"
	return "about %d%% of your body weight" % int(round(s * 100.0))
