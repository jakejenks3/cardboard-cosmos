class_name Missions
extends RefCounted
## Daily and weekly missions made from the player's own log. They replace the
## ported Quests in the game (game/quests.gd stays, pinned by the parity test).
##
## A day starts with a PLAN, worked out from the log before that day only, so
## it does not move while the day is logged:
##   likely_lifts(sessions, today, marks)   the lifts probably done today: the ones
##                                           done on this weekday before, or due by
##                                           their usual gap
##   day_plan(sessions, today, marks, split, pick)
##                                           those lifts, the body area of the day
##                                           ("Back day"), a movement of that area
##                                           never done, the PT still to do this week
##                                           and the other activities likely today
## With a training SPLIT (settings.split: "pull_push_legs", "push_pull_legs",
## "upper_lower"; "auto" = none) the day's kind comes from the split: the one
## after the kind of the last lift day ("Push day" after a pull day), or the
## player's pick for today (settings.dayPick = {date, kind}). Only that kind's
## lifts are planned (forearms, core and stretches go with any day). Without a
## split the day is named after its likeliest lifts. Either way a lift done
## recently for its rhythm (under half its usual gap, and no weekday habit) is
## left to rest: one Saturday squat does not make a squat due two days after the
## last one.
## A planned lift is a MOVEMENT (likely_lifts joins its variations; a PT lift
## stays on its own). Its ways (options_for) are how the player has done it:
## each variation they logged, the latest first, each with its own aim ("Home
## cable" and "Gym cable" are different lifts), and one other movement of the
## same part they have done. Its "Beat it" mission is done by any of them, or
## by any variation of the movement, beaten or done for the first time
## (beat_any): a variation written the first time counts.

## How far back a pattern is looked for.
const LOOKBACK = 42
## Strength lifts in a day's plan. Physical therapy is NOT one of the day's
## lifts (the user, 2026-11-24: "Make it so individual PT exs don't go into the
## missions or plan for the day... just keep" the goal for all of them): it has
## its one row and its one mission, from plan.pt (the PT still needed this
## week), and nothing else of the plan names a PT exercise on its own.
const PLAN_LIFTS = 6
## Lift challenges a day (2026-11-28, the user: "Give me a mission for 3 things"; it was 2). Since 2026-12-03 every
## lift of the day has its own (the user: "make the today tab just the exercises we prep with their individual
## missions"): up to this many, each BEAT_XP.
const BEAT_MISSIONS = 8
const BEAT_XP = 200
## A day before the deck began (DayDeck.dealt_on false) keeps what it had: three lift challenges at 250 XP, Show up
## and Record hunter.
const OLD_BEATS = 3
const OLD_BEAT_XP = 250
## Records to set in a week (the weekly "Record week").
const RECORDS_A_WEEK = 3

## The body areas a day is named after.
const GROUP = {"back": "back", "chest": "chest", "shoulders": "shoulders", "biceps": "arms", "triceps": "arms",
	"forearms": "arms", "quads": "legs", "hamstrings": "legs", "glutes": "legs", "calves": "legs", "core": "core", "full": "full"}
const GROUP_NAMES = {"back": "Back day", "chest": "Chest day", "shoulders": "Shoulder day", "arms": "Arm day",
	"legs": "Leg day", "core": "Core day", "full": "Full body day"}
## Cycling and the misc activities (a weighted vest walk) are NOT here: the
## player does them now and then, so they are never planned, never a goal of
## a day or a week and never in the look-ahead (the user, 2026-11-23: "Move
## cycling and weighted vest walks completely to their own little
## miscellaneous area, don't have them as daily goals"). They are logged from
## the Log tab's Miscellaneous section and count as before once logged.
const OTHER = ["climb", "run"]
## Calls for a day (settings.dayCalls) older than this many days are dropped.
const CALLS_KEPT = 30

## The kinds of day in a split and the body parts that make each one. Forearms,
## core, mobility and full-body work belong to none: they go with any day.
const KIND_PARTS = {"pull": ["back", "biceps"], "push": ["chest", "shoulders", "triceps"],
	"legs": ["quads", "hamstrings", "glutes", "calves"]}
## Shoulder movements that pull (a pull day's).
const PULL_SHOULDERS = ["Rear Delt Fly", "Face Pull", "Upright Row", "Pull-Apart"]
## A split's kinds may also be "upper" (pull and push) and "lower" (legs).
const KIND_NAMES = {"pull": "Pull day", "push": "Push day", "legs": "Leg day", "upper": "Upper body day", "lower": "Leg day"}
const KIND_SHORT = {"pull": "Pull", "push": "Push", "legs": "Legs", "upper": "Upper", "lower": "Lower"}
## The body areas a "try something new" of that kind comes from (STAPLES keys).
const KIND_GROUPS = {"pull": ["back", "arms"], "push": ["chest", "shoulders", "arms"], "legs": ["legs"],
	"upper": ["back", "chest", "shoulders", "arms"], "lower": ["legs"]}
## The splits a player can pick (Settings -> Training split). "auto": none.
const SPLITS = [
	{"id": "auto", "name": "From my log", "cycle": []},
	{"id": "pull_push_legs", "name": "Pull, push, legs", "cycle": ["pull", "push", "legs"]},
	{"id": "push_pull_legs", "name": "Push, pull, legs", "cycle": ["push", "pull", "legs"]},
	{"id": "upper_lower", "name": "Upper, lower", "cycle": ["upper", "lower"]},
]
## A lift done under this share of its usual gap ago rests (see the top).
const REST = 0.5
## How the player feels (settings.feels = {date: 1 tired, 2 okay, 3 strong};
## from the morning push's buttons, the phone logger or the Today card). It is
## a MARK and nothing else: no goal, aim or mission changes with it (the user,
## 2026-11-22: "want to mark it still but don't have it change goals, it's
## fine not to hit goals sometimes"). A tired day used to make the Beat it
## missions easy days, a strong day aimed a step further, and two tired days
## offered a lighter week (settings.deloadUntil, now ignored).
static func feel_of(settings: Dictionary, date: String) -> int:
	var f = settings.get("feels", {})
	return int(f.get(date, 0)) if f is Dictionary else 0


## Split combos: lift days this week in the split's order. {"now" (the chain
## ending at the latest lift day), "best" (the longest this week), "kinds"
## (the week's lift days' kinds, in order)}. The week runs Monday to `today`.
static func combo(sessions: Array, today: String, cycle: Array, marks: Dictionary = {}) -> Dictionary:
	sessions = training_of(sessions)
	var out = {"now": 0, "best": 0, "kinds": []}
	if cycle.is_empty():
		return out
	var wk = Dates.week_key(today)
	var by_day = {}
	for s in sessions:
		var d = str(s.get("date", ""))
		if str(s.get("discipline", "")) == "lift" and d <= today and Dates.week_key(d) == wk:
			if not by_day.has(d):
				by_day[d] = []
			by_day[d].append_array(s.get("exercises", []))
	var days = by_day.keys()
	days.sort()
	var prev = ""
	var run = 0
	for d in days:
		var k = kind_of_day(by_day[d], cycle, marks)
		if k == "":
			continue
		out.kinds.append(k)
		run = run + 1 if prev != "" and cycle[(cycle.find(prev) + 1) % cycle.size()] == k else 1
		prev = k
		out.best = maxi(int(out.best), run)
	out.now = run
	return out


## What a perfect day pays (every box of the Today card ticked).
const PERFECT_XP = 300
## Ways shown to do one planned lift (see options_for).
const OPTIONS = 5
## Movements that do the same job, so one can stand in for another when its
## equipment is not there (a pull-up for a lat pulldown, a crunch for a GHD
## sit-up). A movement is in one family at most; one in none has no stand-in
## from the library. The order is the order they are offered in.
const FAMILIES = [
	["Lat Pulldown", "Pull-up", "Chin-up", "Straight-Arm Pulldown"],
	["Bent Over Row", "Seated Row", "Chest-Supported Row", "T-Bar Row", "Inverted Row"],
	["Shrug", "Upright Row"],
	["Deadlift", "Rack Pull", "Back Extension"],
	["Bench Press", "Push-up", "Dip"],
	["Chest Fly", "Pullover"],
	["Overhead Press", "Arnold Press", "Push Press", "Handstand Push-up"],
	["Lateral Raise", "Front Raise"],
	["Rear Delt Fly", "Face Pull", "Pull-Apart"],
	["Bicep Curl", "Hammer Curl", "Reverse Curl", "Zottman Curl"],
	["Tricep Pushdown", "Tricep Extension", "Tricep Kickback"],
	["Wrist Curl", "Wrist Roller", "Pinch", "Farmer Carry", "Dead Hang"],
	["Squat", "Leg Press", "Hack Squat", "Lunge", "Bulgarian Split Squat", "Split Squat", "Step-up", "Pistol Squat"],
	["Leg Extension", "Sissy Squat", "Wall Sit"],
	["Romanian Deadlift", "Stiff-Leg Deadlift", "Good Morning", "Swing"],
	["Leg Curl", "Nordic Curl", "Glute-Ham Raise"],
	["Hip Thrust", "Glute Bridge", "Pull-Through", "Glute Kickback"],
	["Hip Abduction", "Lateral Walk", "Clamshell"],
	["Sit-up", "Crunch", "Leg Raise", "Knee Raise", "Toes-to-Bar", "Rollout"],
	["Plank", "Hollow Hold", "Dead Bug", "Pallof Press", "L-Sit"],
	["Russian Twist", "Woodchop"],
]
## Other movements offered beside the one to try (other equipment first).
const NEW_ALTS = 2
## Good first picks for "try something new", most useful first. Movements not
## listed (or not in the library) come after these, in library order.
const STAPLES = {
	"back": ["Lat Pulldown", "Seated Row", "Pull-up", "Chin-up", "Chest-Supported Row", "T-Bar Row", "Bent Over Row", "Straight-Arm Pulldown", "Back Extension", "Inverted Row"],
	"chest": ["Bench Press", "Push-up", "Chest Fly", "Dip"],
	"shoulders": ["Overhead Press", "Lateral Raise", "Rear Delt Fly", "Face Pull", "Arnold Press", "Upright Row"],
	"arms": ["Bicep Curl", "Hammer Curl", "Tricep Pushdown", "Tricep Extension", "Preacher Curl", "Tricep Kickback"],
	"legs": ["Squat", "Romanian Deadlift", "Leg Press", "Lunge", "Hip Thrust", "Leg Curl", "Leg Extension", "Bulgarian Split Squat", "Calf Raise"],
	"core": ["Plank", "Hanging Leg Raise", "Cable Crunch", "Ab Wheel", "Pallof Press", "Dead Bug"],
}


# ---------------------------------------------------------------------------
# The plan
# ---------------------------------------------------------------------------

## Two entries of the lift library that are one exercise in the gym. A lift
## logged under the second is planned, offered and counted as done as a way of
## the first, so a day never lists both (the user, 2026-11-23, with a tricep
## pushdown and a cable tricep extension in one push day: "Tricep extension
## and push down are the same thing but both are listed in same workout").
## [the movement it is, the movement it was filed under, words one of which its
## variation holds, words it must not hold]. An overhead or a lying extension
## is another exercise, and so is one with dumbbells. Nothing in the log is
## renamed: records and history stay per name.
const SAME_MOVES = [
	["Tricep Pushdown", "Tricep Extension", ["cable", "rope", "bar"], ["overhead", "lying", "incline"]],
]


## The movement a lift is planned as: its own (LiftNames.split), or the one it
## is the same exercise as (SAME_MOVES).
static func move_of(lift_name: String) -> String:
	var got = _move_memo.get(lift_name)
	if got != null:
		return str(got)
	var out = _move_of(lift_name)
	_move_memo[lift_name] = out
	return out


## (2026-12-17) move_of, part_of and kind_of only read the name and the library, and the plan asks them for every
## exercise of the log on every day it looks at: each answer is kept by name.
static var _move_memo: Dictionary = {}
static var _part_memo: Dictionary = {}
static var _kind_memo: Dictionary = {}


static func _move_of(lift_name: String) -> String:
	var sp = LiftNames.split(lift_name)
	var mv = str(sp.move)
	for r in SAME_MOVES:
		if mv != str(r[1]):
			continue
		var words = str(sp.variation).to_lower().split(" ", false)
		if r[2].any(func(w): return words.has(str(w))) and not r[3].any(func(w): return words.has(str(w))):
			return str(r[0])
	return mv


## The body part of a lift ("back"), from the library or guessed from its name.
static func part_of(lift_name: String) -> String:
	var got = _part_memo.get(lift_name)
	if got != null:
		return str(got)
	var mv = str(LiftNames.split(lift_name).move)
	var m = LiftNames.movement(mv)
	var out = str(m.part) if m != null else LiftLibrary.guess_part(Xp.normalize_exercise(mv))
	_part_memo[lift_name] = out
	return out


## The kind of day a lift belongs to: "pull", "push", "legs", or "" (any day).
static func kind_of(lift_name: String) -> String:
	var got = _kind_memo.get(lift_name)
	if got != null:
		return str(got)
	var out = _kind_of(lift_name)
	_kind_memo[lift_name] = out
	return out


static func _kind_of(lift_name: String) -> String:
	var part = part_of(lift_name)
	if part == "shoulders" and PULL_SHOULDERS.has(str(LiftNames.split(lift_name).move)):
		return "pull"
	for k in KIND_PARTS:
		if KIND_PARTS[k].has(part):
			return k
	return ""


## Lifts done on another kind of day than their body part says (the user,
## 2026-11-23, about moving a shoulder lift from the push day to the pull
## day): {normalized movement: kind}. A movement whose last DONE_KIND_LAST
## times were on days of one kind (kind_of_day with pull, push, legs) at least
## DONE_KIND_MIN times is planned on that kind of day from then on, but only
## when days of its own kind were lifted meanwhile without it: a full-body day
## (squat, deadlift and bench, a "leg" day by its majority) moves nothing.
## Only those that differ from kind_of are in it.
const DONE_KIND_LAST = 3
const DONE_KIND_MIN = 2


static func done_kinds(sessions: Array, today: String, marks: Dictionary = {}) -> Dictionary:
	sessions = training_of(sessions)
	var from = Dates.add_days(today, -LOOKBACK)
	var by_date = {}
	for s in sessions:
		var d = str(s.get("date", ""))
		if str(s.get("discipline", "")) != "lift" or d >= today or d < from:
			continue
		if not by_date.has(d):
			by_date[d] = []
		by_date[d].append_array(s.get("exercises", []))
	var times = {}
	var a_name = {}
	var kind_days = {}
	for d in by_date:
		var dk = kind_of_day(by_date[d], ["pull", "push", "legs"], marks)
		if dk == "":
			continue
		if not kind_days.has(dk):
			kind_days[dk] = []
		kind_days[dk].append(d)
		var seen = {}
		for ex in by_date[d]:
			var n = str(ex.get("name", ""))
			if Pt.is_pt(marks, n) or LiftTrend.real_sets(ex.get("sets", [])).is_empty():
				continue
			var mk = Xp.normalize_exercise(move_of(n))
			if mk == "" or seen.has(mk):
				continue
			seen[mk] = true
			a_name[mk] = n
			if not times.has(mk):
				times[mk] = []
			times[mk].append([d, dk])
	var out = {}
	for mk in times:
		var list: Array = times[mk]
		list.sort_custom(func(a, b): return str(a[0]) > str(b[0]))
		var count = {}
		for t in list.slice(0, DONE_KIND_LAST):
			count[str(t[1])] = int(count.get(str(t[1]), 0)) + 1
		var best = ""
		for k in count:
			if int(count[k]) >= DONE_KIND_MIN and (best == "" or int(count[k]) > int(count[best])):
				best = str(k)
		var own = kind_of(str(a_name[mk]))
		if best == "" or best == own or own == "":
			continue
		# A day of its own kind since the first of those times, without it.
		var first = str(list.slice(0, DONE_KIND_LAST)[-1][0])
		var done_on = list.map(func(t): return str(t[0]))
		if kind_days.get(own, []).any(func(d): return str(d) >= first and not done_on.has(str(d))):
			out[mk] = best
	return out


## The hero's pose for a lift in the workout replay: "press" (push), "curl"
## (biceps, forearms), "pull", "squat" (legs) or "flex" (anything else).
static func pose_of(lift_name: String) -> String:
	var part = part_of(lift_name)
	if part == "biceps" or part == "forearms":
		return "curl"
	match kind_of(lift_name):
		"push":
			return "press"
		"pull":
			return "pull"
		"legs":
			return "squat"
	return "flex"


## Does a lift of kind `lift_kind` belong on a day of kind `day_kind`?
static func fits(lift_kind: String, day_kind: String) -> bool:
	if day_kind == "upper":
		return lift_kind == "pull" or lift_kind == "push"
	if day_kind == "lower":
		return lift_kind == "legs"
	return lift_kind == day_kind


## The kinds of a split, in order ([] for "auto" or an unknown id).
static func split_cycle(split: String) -> Array:
	for s in SPLITS:
		if str(s.id) == split:
			return s.cycle
	return []


static func split_name(split: String) -> String:
	for s in SPLITS:
		if str(s.id) == split:
			return str(s.name)
	return str(SPLITS[0].name)


# ---------------------------------------------------------------------------
# Rest days: the player's call, and only that
# ---------------------------------------------------------------------------
# EVERY DAY IS PLANNED AS A LIFT DAY. No rule ever plans a rest day, and the
# look-ahead does not guess days off from the weekdays lifted on so far (the
# user, 2026-11-23, after a first version that still made a rest day due
# after five lifting days in a row: "Don't need to adjust where rest days are
# planned, just have every day be a planned strength day but be able to kick
# a button to make a rest day for that day and push the split all back a
# day").
# The only rest days are the ones the player calls: settings.dayCalls =
# {date: "rest"} ("feeling sore today so want to use today as rest day from
# strength, so I'll still run and do PT, but want to easily be able to push
# back the split one day"). A day called rest plans no strength work
# (physical therapy, the run and the climb stay). Nothing has to be moved by
# hand: the split goes by the last day really lifted, so that day's lifts are
# the next day's and every day after follows, exactly one day later. Lifting
# on a day called rest makes it a lift day again.
# A plan made as if every day is lifted adds up to more sets a week than a
# week with rest days in it, so the look-ahead may show a muscle over its
# weekly most. That is known and wanted ("I don't know when rest days will
# need to happen so it'll equal itself out"): do not plan rest days to fix it.

## "rest" when the player called `date` a rest day, else "".
static func call_of(settings: Dictionary, date: String) -> String:
	var calls = settings.get("dayCalls", {})
	if not (calls is Dictionary):
		return ""
	return "rest" if str(calls.get(date, "")) == "rest" else ""


## settings.dayCalls with `date` called a rest day (`rest` true) or not one
## any more (false). Calls older than CALLS_KEPT days are dropped, and so is
## anything that is not a rest call (the first version also stored "lift").
static func with_call(settings: Dictionary, date: String, rest: bool, today: String) -> Dictionary:
	var out = {}
	var calls = settings.get("dayCalls", {})
	if calls is Dictionary:
		var oldest = Dates.add_days(today, -CALLS_KEPT)
		for d in calls:
			if str(d) >= oldest and str(calls[d]) == "rest":
				out[str(d)] = "rest"
	if rest:
		out[date] = "rest"
	else:
		out.erase(date)
	return out


## On a rest day: what waits ("Pull day", "The lifts") and the whole line for
## the card ("Pull day moves to tomorrow").
static func off_what(plan: Dictionary) -> String:
	var label = str(plan.get("label", ""))
	return label if label != "" else "The lifts"


static func off_moves(plan: Dictionary, to: String = "tomorrow") -> String:
	return "%s move%s to %s" % [off_what(plan), "s" if str(plan.get("label", "")) != "" else "", to]


## The kind of a day's lifting: the kind with the most working sets (a PT lift, a stretch or a lift of any day counts
## nothing), the day's first two lifts that have a kind counting half as much again; a tie goes to the kind seen
## first. So a leg day with a few shoulder and arm lifts after its squats stays a leg day (2026-12-16: such a day,
## counted lift by lift, was a push day, and the push day's suggestion copied its squats).
static func kind_of_day(exercises: Array, cycle: Array, marks: Dictionary = {}) -> String:
	var count = {}
	var order = []
	var lead = 0
	for ex in exercises:
		var n = str(ex.get("name", ""))
		var real = LiftTrend.real_sets(ex.get("sets", []))
		if Pt.is_pt(marks, n) or real.is_empty():
			continue
		var lk = kind_of(n)
		var hits = cycle.filter(func(k): return fits(lk, str(k)))
		if hits.is_empty():
			continue
		var w = float(real.size()) * (1.5 if lead < 2 else 1.0)
		lead += 1
		for k in hits:
			count[k] = float(count.get(k, 0.0)) + w
			if not order.has(k):
				order.append(k)
	var best = ""
	for k in order:
		if best == "" or float(count[k]) > float(count[best]) + 0.001:
			best = k
	return best


## Today's kind in a split: {"kind", "after" (the last lift day's kind, or ""),
## "afterDate", "picked" (the player chose it for today)}. `pick` is
## settings.dayPick; it counts on its own date only.
static func day_kind(sessions: Array, today: String, cycle: Array, marks: Dictionary = {}, pick = null) -> Dictionary:
	sessions = training_of(sessions)
	var out = {"kind": "", "after": "", "afterDate": "", "picked": false}
	if cycle.is_empty():
		return out
	var by_day = {}
	for s in sessions:
		var d = str(s.get("date", ""))
		if str(s.get("discipline", "")) == "lift" and d < today and d >= Dates.add_days(today, -LOOKBACK):
			if not by_day.has(d):
				by_day[d] = []
			by_day[d].append_array(s.get("exercises", []))
	var days = by_day.keys()
	days.sort()
	days.reverse()
	for d in days:
		var k = kind_of_day(by_day[d], cycle, marks)
		if k != "":
			out.after = k
			out.afterDate = d
			break
	out.kind = str(cycle[(cycle.find(out.after) + 1) % cycle.size()]) if out.after != "" else str(cycle[0])
	if pick is Dictionary and str(pick.get("date", "")) == today and cycle.has(str(pick.get("kind", ""))):
		out.kind = str(pick.kind)
		out.picked = true
	return out


# ---------------------------------------------------------------------------
# The ways to do a lift
# ---------------------------------------------------------------------------

## The variation to suggest for a library movement: its usual one, none when
## its equipment goes without saying (a lat pulldown is a cable), else the
## plainest that names equipment.
static func variation_for(e: Dictionary) -> String:
	if str(e.usual) != "":
		return str(e.usual)
	for o in e.only:
		if not LiftNames.gear_of(str(o)).is_empty():
			return ""
	var rest = []
	for v in e.vars:
		rest.append(str(v))
	TTUtil.stable_sort(rest, func(a, b):
		var ga = 0 if not LiftNames.gear_of(a).is_empty() else 1
		var gb = 0 if not LiftNames.gear_of(b).is_empty() else 1
		if ga != gb:
			return ga < gb
		return a.split(" ").size() < b.split(" ").size())
	return str(rest[0]) if not rest.is_empty() else ""


## "Lateral Raise (dumbbell)": a lift name in a sentence.
static func short_name(lift_name: String) -> String:
	var sp = LiftNames.split(lift_name)
	return str(sp.move) + (" (%s)" % str(sp.variation).to_lower() if str(sp.variation) != "" else "")


## The other movements of `move_name`'s family (FAMILIES), in their order, or [].
static func family_of(move_name: String) -> Array:
	var mk = Xp.normalize_exercise(move_name)
	for fam in FAMILIES:
		if fam.any(func(m): return Xp.normalize_exercise(str(m)) == mk):
			return fam.filter(func(m): return Xp.normalize_exercise(str(m)) != mk)
	return []


## The equipment a lift name says, else its movement's usual one: ["cable"].
static func gear_of_lift(lift_name: String) -> Array:
	var sp = LiftNames.split(lift_name)
	var g = LiftNames.gear_of(str(sp.variation))
	if not g.is_empty():
		return g
	var e = LiftNames.movement(str(sp.move))
	return [str(e.equip)] if e != null else []


## The same lift at the other place ("Lat Pulldown - Single arm home" ->
## "... - Single arm gym"), or "" when its name says no place (LiftNames: where
## a lift was done is part of its variation).
static func other_place(lift_name: String) -> String:
	var sp = LiftNames.split(lift_name)
	var e = LiftNames.movement(str(sp.move))
	var words = Array(LiftMatch.words(str(sp.variation)))
	if e == null or not (words.has("home") or words.has("gym")):
		return ""
	var to = "gym" if words.has("home") else "home"
	var out = []
	for w in words:
		if str(w) == "home" or str(w) == "gym":
			if not out.has(to):
				out.append(to)
		else:
			out.append(str(w))
	return LiftNames.join(str(sp.move), LiftNames.canon(out, e))


## A variation of the movement `e` (a library entry) on other equipment than
## `main_name` uses, not one of `taken` (normalized names): the plain way
## first, then the shortest. "" when there is none.
static func other_gear(e: Dictionary, main_name: String, taken: Array) -> String:
	var main_gear = gear_of_lift(main_name)
	var cands = []
	if not e.only.is_empty():
		cands.append("")
	for v in e.vars:
		cands.append(str(v))
	var best = ""
	var best_score = -1
	for v in cands:
		var full = LiftNames.join(str(e.name), v)
		if taken.has(Xp.normalize_exercise(full)):
			continue
		var g = gear_of_lift(full)
		var score = (2 if not g.any(func(x): return main_gear.has(x)) else 0) + (1 if v.split(" ").size() <= 1 else 0)
		if score > best_score:
			best = full
			best_score = score
	return best if best_score >= 2 else ""


## A way of a planned lift in a word or two, beside its movement's name: the
## variation ("dumbbell"), the equipment when the plain way has none to say
## ("bodyweight"), or the other movement's name ("Pull-up").
static func way_word(o: Dictionary, main_move: String) -> String:
	if str(o.move) != main_move:
		return short_name(str(o.name))
	if str(o.variation) != "":
		return str(o.variation).to_lower()
	var e = LiftNames.movement(str(o.move))
	if e != null and not e.only.is_empty():
		return str(e.only[0]).to_lower()
	return "plain"


## The ways to do a planned lift `l` (likely_lifts), at most OPTIONS, so there
## is one whatever equipment is at hand (the user, 2026-11-22: "GHD is only at
## gym and the home cable is there for lat pulldown so that's why I needed
## options"). In this order:
##   1. the lift itself, as done last;
##   2. the other variations of its movement the player has logged (two at
##      most, the latest first: "Chest Fly - Home cable" beside "- Gym cable");
##   3. the same lift at the other place (other_place: home <-> gym);
##   4. with nothing from 2 and 3: a variation from the library on other
##      equipment (other_gear: a plain sit-up beside the GHD one);
##   5. movements of its family (FAMILIES) that can stand in, two at most: the
##      player's own first, then the library's on other equipment. Never one of
##      the day's plan (`avoid`: normalized movements), never physical therapy.
## A movement that is not in the library has only 1 and 2.
## `hist`: LiftLibrary.stats of the log before the day. One never done is
## "new" and has no sets. [{"name", "move", "variation", "new", "last", "lastDate"}]
static func options_for(l: Dictionary, hist: Dictionary, avoid: Array = [], marks: Dictionary = {}) -> Array:
	var mkey = func(n: String): return Xp.normalize_exercise(move_of(n))
	var name = str(l.name)
	var mk = mkey.call(name)
	var e = LiftNames.movement(move_of(name))
	var latest = func(a, b):
		if str(a.last) != str(b.last):
			return str(a.last) > str(b.last)
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0
	var picked = [name]
	var keys = [Xp.normalize_exercise(name)]
	var add = func(n: String):
		if n != "" and picked.size() < OPTIONS and not keys.has(Xp.normalize_exercise(n)):
			picked.append(n)
			keys.append(Xp.normalize_exercise(n))
	# 2. the player's other variations of the movement.
	var vars = []
	for k in hist:
		# (not a physical therapy variation: that is the PT row's, not a way of the lift)
		if k != keys[0] and mkey.call(str(hist[k].name)) == mk and not Pt.is_pt(marks, str(hist[k].name)):
			vars.append(hist[k])
	TTUtil.stable_sort(vars, latest)
	for st in vars.slice(0, 2):
		add.call(str(st.name))
	# 3. the other place, 4. other equipment.
	add.call(other_place(name))
	if picked.size() == 1 and e != null:
		add.call(other_gear(e, name, keys))
	# 5. stand-ins from the family.
	var fam = family_of(move_of(name)).filter(func(m): return not avoid.has(Xp.normalize_exercise(str(m))))
	var fam_keys = fam.map(func(m): return Xp.normalize_exercise(str(m)))
	var own = {}
	for k in hist:
		var n = str(hist[k].name)
		var nk = mkey.call(n)
		if fam_keys.has(nk) and not Pt.is_pt(marks, n) and (not own.has(nk) or str(hist[k].last) > str(own[nk].last)):
			own[nk] = hist[k]
	var mine = own.values()
	TTUtil.stable_sort(mine, latest)
	var stand = 0
	for st in mine:
		if stand < 2 and picked.size() < OPTIONS:
			add.call(str(st.name))
			stand += 1
	var main_gear = gear_of_lift(name)
	var lib = []
	for m in fam:
		var fe = LiftNames.movement(str(m))
		if fe != null and not own.has(Xp.normalize_exercise(str(m))):
			lib.append(LiftNames.join(str(fe.name), variation_for(fe)))
	TTUtil.stable_sort(lib, func(a, b):
		var da = 0 if not gear_of_lift(a).any(func(x): return main_gear.has(x)) else 1
		var db = 0 if not gear_of_lift(b).any(func(x): return main_gear.has(x)) else 1
		return da < db)
	for n in lib:
		if stand < 2 and picked.size() < OPTIONS:
			add.call(str(n))
			stand += 1
	var out = []
	for n in picked:
		var sp = LiftNames.split(str(n))
		var st = hist.get(Xp.normalize_exercise(str(n)))
		out.append({"name": str(n), "move": str(sp.move), "variation": str(sp.variation), "new": st == null,
			"last": st.history[0].sets if st != null else [], "lastDate": str(st.last) if st != null else ""})
	return out


## The lifts a lift is usually swapped for (settings.swapLog, App.note_swap), the most first: [[name, times]].
static func usual_swaps(settings: Dictionary, from: String) -> Array:
	var log = settings.get("swapLog", {})
	var row = log.get(Xp.normalize_exercise(move_of(from)), {}) if log is Dictionary else {}
	var out = []
	if row is Dictionary:
		for k in row:
			out.append([str(k), int(row[k])])
	out.sort_custom(func(a, b): return int(a[1]) > int(b[1]) if int(a[1]) != int(b[1]) else str(a[0]) < str(b[0]))
	return out


## A movement to try, from its library row.
static func _new_entry(e: Dictionary) -> Dictionary:
	var v = variation_for(e)
	return {"name": LiftNames.join(str(e.name), v), "move": str(e.name), "variation": v, "part": str(e.part),
		"partName": LiftLibrary.part_name(str(e.part)), "tip": str(e.tip)}


## "Hip Thrust (barbell)", or with the others offered: "... (or Glute Bridge, Step-up)".
static func new_words(nw: Dictionary) -> String:
	var alts = nw.get("alts", []).map(func(a): return short_name(str(a.name)))
	if alts.is_empty():
		return short_name(str(nw.name))
	return "%s (or %s)" % [short_name(str(nw.name)), ", ".join(PackedStringArray(alts))]


## Is `lift_name` another movement standing in for a planned one, and not
## itself in the day's plan? A planned movement of the library is stood in for
## by its family (FAMILIES: a pull-up for a lat pulldown, never a shrug); one of
## the player's own, which has no family, by any movement of the same body part
## and kind. `same` = {"part", "kind", "family" (normalized, [] when it has
## none), "known" (a library movement), "moves": normalized movements of the
## day's plan} (see same_of).
static func stands_in(lift_name: String, same: Dictionary) -> bool:
	if same.is_empty() or str(same.get("part", "")) == "" or str(same.part) == "other":
		return false
	var mk = Xp.normalize_exercise(move_of(lift_name))
	if same.get("moves", []).has(mk):
		return false
	if bool(same.get("known", false)):
		return same.get("family", []).has(mk)
	return part_of(lift_name) == str(same.part) and kind_of(lift_name) == str(same.kind)


## What stands in for a planned lift (stands_in).
static func same_of(lift_name: String, plan: Dictionary) -> Dictionary:
	var move = move_of(lift_name)
	return {"part": part_of(lift_name), "kind": kind_of(lift_name), "moves": plan.get("moves", []),
		"known": LiftNames.movement(move) != null, "family": family_of(move).map(func(m): return Xp.normalize_exercise(str(m)))}


## Did any of these lifts, any variation of the movement `move`, or (with
## `same`) another movement standing in for it beat its last time on `date`,
## or get done for the first time?
static func beat_any(sessions: Array, names: Array, move: String, date: String, same: Dictionary = {}, exclude: String = "") -> bool:
	var skip = Xp.normalize_exercise(exclude) if exclude != "" else ""
	var keys = names.map(func(n): return Xp.normalize_exercise(str(n)))
	var mk = Xp.normalize_exercise(move)
	var seen = {}
	for s in sessions:
		if str(s.get("discipline", "")) != "lift" or str(s.get("date", "")) != date:
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			var k = Xp.normalize_exercise(n)
			if seen.has(k) or LiftTrend.real_sets(ex.get("sets", [])).is_empty() or (skip != "" and k == skip):
				continue
			if keys.has(k) or (mk != "" and Xp.normalize_exercise(move_of(n)) == mk) or stands_in(n, same):
				seen[k] = n
	for k in seen:
		if _history_before(sessions, str(seen[k]), date).is_empty() or beat_on(sessions, str(seen[k]), date):
			return true
	return false


## Was a movement to try done on `today`? (new_by)
static func new_done(sessions: Array, today: String, plan: Dictionary) -> bool:
	return new_by(sessions, today, plan) != ""


## The lift that did "try something new" on `today`, or "": one of the
## movements offered (`plan.new` and its `alts`, any variation), else another
## movement never done before WITH THE SAME GOAL (same_goal). Only sets really
## logged count: a lift added to the workout and left empty does not.
static func new_by(sessions: Array, today: String, plan: Dictionary) -> String:
	sessions = training_of(sessions)
	var nw = plan.get("new")
	if nw == null:
		return ""
	var known = {}
	for s in sessions:
		if str(s.get("discipline", "")) == "lift" and str(s.get("date", "")) < today:
			for ex in s.get("exercises", []):
				if not LiftTrend.real_sets(ex.get("sets", [])).is_empty():
					known[Xp.normalize_exercise(move_of(str(ex.get("name", ""))))] = true
	var wants = [Xp.normalize_exercise(str(nw.move))]
	for a in nw.get("alts", []):
		wants.append(Xp.normalize_exercise(str(a.move)))
	var other = ""
	for s in sessions:
		if str(s.get("discipline", "")) != "lift" or str(s.get("date", "")) != today:
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			if LiftTrend.real_sets(ex.get("sets", [])).is_empty():
				continue
			var mk = Xp.normalize_exercise(move_of(n))
			if known.has(mk):
				continue
			if wants.has(mk):
				return n
			if other == "" and same_goal(n, plan):
				other = n
	return other


## Does a movement serve the goal of the day's "try something new": strength
## for the body area the day is about (the split's kind, else the day's area)?
## A stretch does not, nor a physical therapy exercise (the PT row's business),
## nor a movement of another area: a new toe stretch on a leg day used to tick
## the box under the name of a lift that was never done.
static func same_goal(lift_name: String, plan: Dictionary) -> bool:
	if Pt.is_pt(plan.get("marks", {}), lift_name) or lift_name.to_lower().contains("stretch"):
		return false
	var kind = str(plan.get("kind", ""))
	if kind != "":
		var k = kind_of(lift_name)
		return k != "" and fits(k, kind)
	var group = str(plan.get("group", ""))
	return group != "" and str(GROUP.get(part_of(lift_name), "")) == group


## What a planned lift `l` was done as on `today`, or "": physical therapy by
## itself; an extra lift of the focus (`dose`) once its sets are in (Dose.
## extra_done: an anchor only by a lift of its sort); any other lift by one of
## its ways, a variation of its movement or a movement standing in for it.
static func lift_done(l: Dictionary, plan: Dictionary, sessions: Array, today: String) -> String:
	sessions = training_of(sessions)
	var ways = []
	for o in l.get("options", []):
		if not ways.has(str(o.name)):
			ways.append(str(o.name))
	if ways.is_empty():
		ways = [str(l.name)]
	if bool(l.pt):
		return done_of(sessions, ways, today)
	var same = same_of(str(l.name), plan)
	if l.has("dose"):
		var got = Dose.extra_done(l, sessions, today, same)
		return str(got.name) if int(got.sets) >= int(l.dose.sets) else ""
	return done_of(sessions, ways, today, move_of(str(l.name)), same)


## The boxes of the Today card, ticked as TodayView ticks them: a row per
## planned lift (done any way), the movement to try, the PT (the day's sets,
## pt_goal), the first two other activities (logged). [{"what", "done"}].
## Physical therapy a day (the user, 2026-11-24: "Make it so I'm not having to
## do every single PT exercise each day, aiming for 3+ per day"; 2026-11-25:
## counted in SETS, "Sometimes I'll just do a set and want to make sure that
## doesn't get counted as much as if I did 3 sets of the same thing"). The
## day's PT goal is this many exercises' worth of sets (PT_A_DAY x
## Pt.SETS_A_DAY = 9), any of the player's PT lifts, up to Pt.SETS_A_DAY of
## each, or fewer when fewer are still needed this week (plan.pt, the
## furthest behind first).
const PT_A_DAY = 3


## The day's PT goal in SETS (0: none is needed): what plan.pt still needs
## this week, at most a day's worth (Pt.SETS_A_DAY) of each lift, and at most
## PT_A_DAY lifts' worth in all.
static func pt_goal(plan: Dictionary) -> int:
	var need = 0
	for r in plan.get("pt", []):
		need += mini(int(r.get("left", Pt.SETS_A_DAY)), Pt.SETS_A_DAY)
	return mini(PT_A_DAY * Pt.SETS_A_DAY, need)


## The PT sets done today: any of the player's PT lifts (also one already done
## enough this week), the real sets of all today's lift sessions together, at
## most Pt.SETS_A_DAY of each lift.
static func pt_today(plan: Dictionary, sessions: Array, today: String) -> int:
	sessions = training_of(sessions)
	var marks = plan.get("marks", {})
	var per = {}
	for s in sessions:
		if str(s.get("discipline", "")) != "lift" or str(s.get("date", "")) != today:
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			if n == "" or not Pt.is_pt(marks, n):
				continue
			var k = Pt.mark_of(marks, n)
			per[k] = int(per.get(k, 0)) + LiftTrend.real_sets(ex.get("sets", [])).size()
	var total = 0
	for k in per:
		total += mini(int(per[k]), Pt.SETS_A_DAY)
	return total


## The PT exercises still needed this week that have room today (fewer than
## Pt.SETS_A_DAY sets done today), by name, the furthest behind first.
static func pt_left(plan: Dictionary, sessions: Array, today: String) -> Array:
	return plan.get("pt", []).filter(func(r): return sets_on(sessions, str(r.name), today).size() < Pt.SETS_A_DAY).map(func(r): return str(r.name))


## "set" or "sets".
static func _sets_word(n: int) -> String:
	return "set" if n == 1 else "sets"


## Is this planned lift optional today (Dose.mark_optional: its muscle has had its week's sets already)?
static func is_optional(l) -> bool:
	return l is Dictionary and l.get("optional") is Dictionary


## Why a planned lift is optional, in words: "Triceps: 19 of 8-16 sets this week already" ("" for any other lift).
static func optional_why(l) -> String:
	if not is_optional(l):
		return ""
	var o = l.optional
	return "%s: %s of %d-%d sets this week already" % [Dose.part_name(str(o.get("part", ""))), TTUtil.num_str(snappedf(float(o.get("have", 0.0)), 0.5)), int(o.get("min", 0)), int(o.get("max", 0))]


static func day_boxes(plan: Dictionary, sessions: Array, today: String) -> Array:
	var out = []
	for l in plan.get("lifts", []):
		# (an optional lift is no box: the day is complete without it)
		if is_optional(l):
			continue
		out.append({"what": str(l.name), "done": lift_done(l, plan, sessions, today) != ""})
	if plan.get("new") != null:
		out.append({"what": "new", "done": new_done(sessions, today, plan)})
	if not plan.get("pt", []).is_empty():
		out.append({"what": "pt", "done": pt_today(plan, sessions, today) >= pt_goal(plan)})
	for o in plan.get("others", []).slice(0, 2):
		var d = str(o.discipline)
		out.append({"what": d, "done": sessions.any(func(s): return str(s.get("date", "")) == today and str(s.get("discipline", "")) == d)})
	return out


## The label of another way to do a planned lift, beside its movement: its
## variation as it is written ("Home cable") when it is the same movement,
## else way_word ("bodyweight", "Pull-up").
static func way_label(o: Dictionary, main_move: String) -> String:
	if str(o.move) == main_move and str(o.variation) != "":
		return str(o.variation)
	return way_word(o, main_move)


## The day's plan as a list to pick a workout from: the Log tab's "From
## today's plan" (the user, 2026-11-23, about adding the Today card's lifts
## through one lift page after another: "have it maybe have an area that says
## from suggested workouts based on the goals and volume we have planned and
## easily be able to add/remove from workout as I go"). A row per thing of the
## Today card, in its order: what the training focus adds, the likely lifts
## (physical therapy among them), the movement to try, then the PT still
## needed that has no row yet. A row names the lift as it would be done first
## (the way it was done last) and the other ways to do it, so there is one
## whatever equipment is at hand.
##   [{"kind": "extra" | "lift" | "pt" | "new", "name", "move", "variation",
##     "new" (never done), "pt", "part" (an extra's muscle, the new movement's
##     body part, else ""), "last" (its sets last time; [] when new, and for a
##     PT row that is not one of the plan's lifts), "sides", "why",
##     "ways": [{"name", "word", "new"}],
##     "done" (the lift it was done as on `today`, or ""),
##     "lift" (the plan's lift, for its aim; null for "new" and a bare PT row)}]
## `sessions`: the saved ones that count as done (the Log form leaves out the
## session it is editing: what is in the form is not done, it is there to see).
static func picks(plan: Dictionary, sessions: Array, today: String) -> Array:
	sessions = training_of(sessions)
	var out = []
	var seen = {}
	var lifts = plan.get("lifts", [])
	# (what the focus adds, the day's lifts, then the optional ones: their muscle has had its week)
	for l in lifts.filter(func(x): return x.has("dose")) + lifts.filter(func(x): return not x.has("dose") and not is_optional(x)) + lifts.filter(func(x): return not x.has("dose") and is_optional(x)):
		var opts = l.get("options", [])
		var before = l.get("last")
		var main = opts[0] if not opts.is_empty() else {"name": str(l.name), "new": false, "last": before.sets if before is Dictionary and before.has("sets") else []}
		var k = Xp.normalize_exercise(str(main.name))
		if seen.has(k):
			continue
		seen[k] = true
		var sp = LiftNames.split(str(main.name))
		var ways = []
		for o in opts.slice(1):
			ways.append({"name": str(o.name), "word": way_label(o, str(sp.move)), "new": bool(o.get("new", false))})
		out.append({"kind": "extra" if l.has("dose") else ("pt" if bool(l.get("pt", false)) else ("optional" if is_optional(l) else "lift")),
			"optional": optional_why(l),
			"name": str(main.name), "move": str(sp.move), "variation": str(sp.variation),
			"new": bool(main.get("new", false)), "pt": bool(l.get("pt", false)), "part": str(l.dose.part) if l.has("dose") else "",
			"last": main.get("last", []), "sides": int(main.get("sides", 1)), "why": str(l.get("why", "")),
			"ways": ways, "done": lift_done(l, plan, sessions, today), "lift": l})
	var nw = plan.get("new")
	if nw != null and not seen.has(Xp.normalize_exercise(str(nw.name))):
		seen[Xp.normalize_exercise(str(nw.name))] = true
		var alts = []
		for a in nw.get("alts", []):
			alts.append({"name": str(a.name), "word": short_name(str(a.name)), "new": true})
		out.append({"kind": "new", "name": str(nw.name), "move": str(nw.move), "variation": str(nw.variation), "new": true, "pt": false,
			"part": str(nw.get("part", "")), "last": [], "sides": 1, "why": "", "ways": alts, "done": new_by(sessions, today, plan), "lift": null})
	# (no row per physical therapy exercise: PT is its one goal, plan.pt)
	return out


## The one of these, of any variation of `move`, or (with `same`) of a
## movement standing in for it, done on `date` (its name as logged), or "".
static func done_of(sessions: Array, names: Array, date: String, move: String = "", same: Dictionary = {}) -> String:
	var keys = names.map(func(n): return Xp.normalize_exercise(str(n)))
	var mk = Xp.normalize_exercise(move)
	for s in sessions:
		if str(s.get("discipline", "")) != "lift" or str(s.get("date", "")) != date:
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			if LiftTrend.real_sets(ex.get("sets", [])).is_empty():
				continue
			if keys.has(Xp.normalize_exercise(n)) or (mk != "" and Xp.normalize_exercise(move_of(n)) == mk) or stands_in(n, same):
				return n
	return ""


## "yesterday", "Thursday", "Nov 10": when a lift was last done.
static func when_text(last: String, today: String) -> String:
	var rel = Dates.relative_day(last, today)
	return rel.to_lower() if rel == "Yesterday" or rel == "Today" else rel


## Is there a weekday it is nearly always done on (2 or more times, two thirds
## of them on that day)? Then "it has been a while" alone does not make it due
## on another day: a Saturday climber is not due on Friday.
static func weekday_habit(dates: Array) -> bool:
	if dates.size() < 2:
		return false
	var by = {}
	for d in dates:
		var w = Dates.weekday_index(str(d))
		by[w] = int(by.get(w, 0)) + 1
	for w in by:
		if int(by[w]) >= 2 and float(by[w]) >= dates.size() * 2.0 / 3.0:
			return true
	return false


## "Almost every day", "Every other day", "About every 4 days".
static func every_text(gap: float) -> String:
	if gap <= 1.0:
		return "Almost every day"
	if gap <= 2.0:
		return "Every other day"
	return "About every %d days" % int(round(gap))


## Days between the dates (sorted), the middle one: a lift's usual gap.
static func usual_gap(dates: Array) -> float:
	var gaps = []
	for i in range(1, dates.size()):
		gaps.append(Dates.days_between(str(dates[i - 1]), str(dates[i])))
	if gaps.is_empty():
		return 7.0
	gaps.sort()
	return float(gaps[int(gaps.size() / 2.0)])


## The lifts the player will probably do on `today`, judged from the log
## before it (the last LOOKBACK days): [{"name", "score", "why", "part", "pt",
## "kind", "variations", "last": {"date", "sets"}, "since", "gap", "same"}],
## likeliest first. A lift is a MOVEMENT, all its variations together (the
## dates of any of them count); "name" is the variation done last, "variations"
## all of them, the latest first. A PT lift stays on its own.
## A lift counts when it was done on this weekday before, or when as many days
## have passed as usually pass between two of its sessions (three quarters of
## them). On a day of a split (`kind`) every lift of that kind counts and the
## lifts of the other kinds do not. A lift that is resting (REST) never counts,
## unless `no_rest`: then a lift of the day's kind counts once it is two days
## old, whatever its usual gap (day_plan asks for that when a day of a split
## would otherwise have no lift at all: every day is a lift day).
static func likely_lifts(sessions: Array, today: String, marks: Dictionary = {}, kind: String = "", no_rest: bool = false) -> Array:
	var from = Dates.add_days(today, -LOOKBACK)
	var days_of = {}
	for s in sessions:
		if str(s.get("discipline", "")) != "lift":
			continue
		var d = str(s.get("date", ""))
		if d >= today or d < from:
			continue
		for ex in s.get("exercises", []):
			var sets = LiftTrend.real_sets(ex.get("sets", []))
			if sets.is_empty():
				continue
			var n = str(ex.get("name", ""))
			if not days_of.has(n):
				days_of[n] = {}
			if not days_of[n].has(d):
				days_of[n][d] = []
			days_of[n][d].append_array(sets)
	var wd = Dates.weekday_index(today)
	var day_name = Dates.format_date(today, {"weekday": "long"})
	var moved = done_kinds(sessions, today, marks)
	var groups = {}
	var last_of = {}
	for n in days_of:
		var ds = days_of[n].keys()
		ds.sort()
		last_of[n] = str(ds[ds.size() - 1])
		var gk = n if Pt.is_pt(marks, n) else "m:" + Xp.normalize_exercise(move_of(n))
		if not groups.has(gk):
			groups[gk] = {"names": [], "days": {}}
		groups[gk].names.append(n)
		for d in ds:
			groups[gk].days[d] = true
	var out = []
	for gk in groups:
		var names: Array = groups[gk].names
		TTUtil.stable_sort(names, func(a, b):
			if str(last_of[a]) != str(last_of[b]):
				return str(last_of[a]) > str(last_of[b])
			return str(a).naturalnocasecmp_to(str(b)) < 0)
		var n = str(names[0])
		var dates = groups[gk].days.keys()
		dates.sort()
		var last = str(dates[dates.size() - 1])
		var since = Dates.days_between(last, today)
		var gap = usual_gap(dates)
		var same = 0
		for d in dates:
			if Dates.weekday_index(str(d)) == wd:
				same += 1
		var due = clampf(float(since) / maxf(gap, 1.0), 0.0, 1.5)
		var pt = Pt.is_pt(marks, n)
		# (where it is really done, when that is another kind of day than its body part's)
		var lk = str(moved.get(Xp.normalize_exercise(move_of(n)), kind_of(n)))
		var on_day = kind != "" and fits(lk, kind)
		if kind != "" and lk != "" and not on_day and not pt:
			continue
		# Resting: done under half its usual gap ago. A lift done only ONCE has no
		# usual gap yet; on a day of its own kind (a split) it then counts as soon
		# as it is two days old, or a lift tried on the last pull day would be
		# missing from the next one.
		var gap_known = dates.size() >= 2
		if not pt and same < 2 and due < REST and ((gap_known and not no_rest) or not on_day or since < 2):
			continue
		if not on_day and same == 0 and (due < 0.75 or weekday_habit(dates)):
			continue
		var score = same * 1.5 + due + (0.25 if pt else 0.0) + (1.0 if on_day else 0.0)
		var why = ""
		if on_day and same < 2:
			why = "On your %ss; last done %s" % [str(KIND_NAMES.get(kind, kind)).to_lower(), when_text(last, today)]
		elif same >= 2:
			why = "You often do it on %ss" % day_name
		elif same == 1:
			why = "You did it on a %s" % day_name
		else:
			why = "%s; last done %s" % [every_text(gap), when_text(last, today)]
		out.append({"name": n, "score": score, "why": why, "part": part_of(n), "pt": pt, "kind": lk, "variations": names.duplicate(),
			"last": {"date": last, "sets": days_of[n][last]}, "since": since, "gap": gap, "same": same})
	TTUtil.stable_sort(out, func(a, b):
		if absf(float(a.score) - float(b.score)) > 1e-9:
			return float(a.score) > float(b.score)
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	return out


## The other activities (climb, run, ride, misc) probably done today, the same
## way: [{"discipline", "why", "avg" (sends, or metres), "kind" (misc)}].
static func likely_others(sessions: Array, today: String) -> Array:
	var from = Dates.add_days(today, -LOOKBACK)
	var wd = Dates.weekday_index(today)
	var day_name = Dates.format_date(today, {"weekday": "long"})
	var out = []
	for disc in OTHER:
		var dates = {}
		var total = 0.0
		var n = 0
		for s in sessions:
			if str(s.get("discipline", "")) != disc:
				continue
			var d = str(s.get("date", ""))
			if d >= today or d < from:
				continue
			dates[d] = true
			var st = Xp.session_stats(s) if disc != "misc" else {"sends": 0, "distanceM": float(s.get("distanceM", 0.0))}
			total += float(st.sends) if disc == "climb" else float(st.distanceM)
			n += 1
		if dates.is_empty():
			continue
		var keys = dates.keys()
		keys.sort()
		var last = str(keys[keys.size() - 1])
		var gap = usual_gap(keys)
		var same = 0
		for d in keys:
			if Dates.weekday_index(str(d)) == wd:
				same += 1
		var due = float(Dates.days_between(last, today)) / maxf(gap, 1.0)
		if same == 0 and (due < 0.75 or weekday_habit(keys)):
			continue
		var why = "You often %s on %ss" % [{"climb": "climb", "run": "run", "ride": "ride", "misc": "train"}[disc], day_name] if same >= 2 else ("Last on a %s" % day_name if same == 1 else every_text(gap))
		out.append({"discipline": disc, "why": why, "avg": total / float(maxi(1, n)), "score": same * 1.5 + clampf(due, 0.0, 1.5)})
	TTUtil.stable_sort(out, func(a, b): return float(a.score) > float(b.score))
	return out


## The sessions the plan is made from: not a game's push-ups (ScoreGame, 2026-12-15: they count as a workout, but a
## football Sunday must not make a push day of the split, nor be copied as one).
static func training_of(sessions: Array) -> Array:
	return sessions.filter(func(s): return not ScoreGame.is_game_session(s))

## The plan of a day, from the log before it:
## {"date", "lifts" (the likeliest PLAN_LIFTS), "group" ("back", or ""),
##  "label" ("Back day", or ""), "new": a movement of that area never done
##  ({"name", "move", "variation", "part", "partName", "tip"}) or null,
##  "pt": PT rows (Pt.status) not done this week, "others": likely_others,
##  "split", "cycle", "kind" (the split's kind of today, or ""), "after",
##  "afterDate", "picked" (see day_kind)}. With a split, `group` is the kind.
## Each lift also has "options" (options_for; never empty, itself first).
## "off": today is a REST DAY, a rest from lifting, which only the player
## calls (settings.dayCalls, see call_of; "call" is "rest" then, and "rest"
## is {"due" (= off), "call"}). The strength lifts, the extras of the focus
## and the movement to try are then NOT in the plan (`set_aside` says how
## many strength lifts were left out); physical therapy, the run and the
## climb stay, and `kind` / `label` still name the day that waits. Strength
## work logged today makes it a lift day again, whatever was called.
## `settings`: split, dayPick, dayCalls.
static func day_plan(sessions: Array, today: String, marks: Dictionary = {}, settings: Dictionary = {}) -> Dictionary:
	sessions = training_of(sessions)
	var before = sessions.filter(func(s): return str(s.get("date", "")) < today)
	var split = str(settings.get("split", "auto"))
	var cycle = split_cycle(split)
	var dk = day_kind(before, today, cycle, marks, settings.get("dayPick"))
	var kind = str(dk.kind)
	var lifts = []
	var strength = 0
	# (2026-12-17: worked out once here and handed on; PrepGuess made its own, which was a quarter of a day's plan)
	var hist = LiftLibrary.stats(before)
	# (2026-12-15) The player's own last days of this kind, when there are some (PrepGuess): no extra lifts of the
	# focus, none marked optional, nothing from weekday habits. settings.guess "recent" (the default in App).
	var guessed = false
	var likely = []
	if str(settings.get("guess", "")) == "recent":
		likely = PrepGuess.likely(before, today, marks, kind, cycle, settings, Gyms.of_day(settings, today), hist)
		guessed = not likely.is_empty()
	if not guessed:
		likely = likely_lifts(before, today, marks, kind)
	# Every day is a lift day (see "Rest days" at the top). With a split, a day
	# whose lifts are all still resting by their usual gap (lifts done once a
	# week, and the split came round sooner) plans them all the same. A
	# stretch, a lift that goes with any day and PT are not the day's work: a
	# day with only those would not move the split on.
	var day_work = func(l): return not bool(l.pt) and str(l.kind) != "" and not Dosage.is_mobility({"name": str(l.name), "sets": l.last.sets}, marks)
	if kind != "" and not guessed and not likely.any(day_work):
		likely = likely_lifts(before, today, marks, kind, true)
	for l in likely:
		# (physical therapy: its own row and goal, plan.pt; not one of the lifts)
		if bool(l.pt):
			continue
		if strength < PLAN_LIFTS:
			lifts.append(l)
			strength += 1
	# A day PREPPED ahead (game/prep.gd): its lifts are the prep's, the exact ways and sets the player picked,
	# in their order; the game's own guess is left out, and so are the focus's extra lifts.
	var prep = Prep.of(settings, today)
	var prepped = prep != null
	if prepped:
		lifts = Prep.plan_lifts(prep, before, today, marks).filter(func(l): return not bool(l.pt))
	var group = kind
	if kind == "":
		# The body area most of the likely lifts work (PT and stretches aside).
		var count = {}
		var first_seen = []
		for l in lifts:
			var g = str(GROUP.get(str(l.part), ""))
			if g == "" or bool(l.pt):
				continue
			count[g] = int(count.get(g, 0)) + 1
			if not first_seen.has(g):
				first_seen.append(g)
		for g in first_seen:
			if group == "" or int(count[g]) > int(count[group]):
				group = g
	# A rest day (see the top): only when the player called it one. Only the
	# physical therapy stays of the day's lifts.
	var call = call_of(settings, today)
	var off = call == "rest" and not Dose.hard_on(sessions, marks, today)
	var set_aside = 0
	if off:
		set_aside = lifts.filter(func(l): return not bool(l.pt)).size()
		lifts = lifts.filter(func(l): return bool(l.pt))
	# A training focus (game/dose.gd): the extra lifts the day's muscles still
	# need, and what each lift is for ("build" or "keep"). The extras go first
	# (the heavy press before the flyes), and nothing else in the plan offers
	# their movements.
	var avoid = lifts.map(func(l): return Xp.normalize_exercise(move_of(str(l.name))))
	var extra = []
	if Dose.plan_id(settings) != "":
		if not off and not prepped and not guessed:
			# (the marks first, on the usual lifts, and again below with the extras in front: an optional lift is
			# not counted on when the extras are worked out)
			Dose.mark_optional(lifts, before, today, marks, settings, kind)
			extra = Dose.extras(lifts, before, today, marks, settings, kind, group, hist, avoid)
		for x in extra:
			x["mode"] = str(x.dose.mode)
			for o in x.options:
				var omk = Xp.normalize_exercise(str(o.move))
				if not avoid.has(omk):
					avoid.append(omk)
		for l in lifts:
			l["mode"] = "" if bool(l.pt) else Dose.mode_of(settings, str(l.name))
		# A lift whose muscle has had its week's sets already is optional today (Dose.mark_optional).
		if not off and not prepped and not guessed:
			Dose.mark_optional(extra + lifts, before, today, marks, settings, kind)
	var new = null
	if group != "" and not off:
		# Never done before today (what is done today keeps the day's pick).
		var done = {}
		for s in before:
			if str(s.get("discipline", "")) == "lift":
				for ex in s.get("exercises", []):
					done[Xp.normalize_exercise(move_of(str(ex.get("name", ""))))] = true
		# A movement of the area (or of the day's kind) not done: the staples of
		# its areas taken in turn, then the rest of the library.
		var fit = func(e): return fits(kind_of(str(e.name)), kind) if kind != "" else str(GROUP.get(str(e.part), "")) == group
		var lists = []
		for g in (KIND_GROUPS.get(kind, []) if kind != "" else [group]):
			lists.append(STAPLES.get(g, []))
		var pool = []
		var longest = 0
		for l in lists:
			longest = maxi(longest, l.size())
		for i in range(longest):
			for l in lists:
				if i >= l.size():
					continue
				var e = LiftNames.movement(str(l[i]))
				if e != null and fit.call(e) and not done.has(Xp.normalize_exercise(str(e.name))) and not avoid.has(Xp.normalize_exercise(str(e.name))) and not pool.any(func(x): return x.name == e.name):
					pool.append(e)
		for e in LiftLibrary.catalog():
			if fit.call(e) and not done.has(Xp.normalize_exercise(str(e.name))) and not avoid.has(Xp.normalize_exercise(str(e.name))) and not pool.any(func(x): return x.name == e.name):
				pool.append(e)
		if not pool.is_empty():
			# The day picks one of the three most useful ones not done yet.
			var every = pool
			pool = pool.slice(0, mini(3, pool.size()))
			var e = pool[int(Rng.make_rng("try:" + today).next() * pool.size()) % pool.size()]
			new = _new_entry(e)
			# And a couple of others to pick from, for the day its equipment is taken
			# or not there: the same body part first, and other equipment first.
			var rest = every.filter(func(x): return str(x.name) != str(e.name))
			var near = func(x): return (2 if str(x.part) == str(e.part) else 0) + (1 if str(x.equip) != str(e.equip) else 0)
			TTUtil.stable_sort(rest, func(a, b): return int(near.call(a)) > int(near.call(b)))
			var alts = []
			var gear = [str(e.equip)]
			for turn in range(2):
				for x in rest:
					if alts.size() >= NEW_ALTS:
						break
					if alts.any(func(a): return str(a.move) == str(x.name)):
						continue
					if turn == 0 and gear.has(str(x.equip)):
						continue
					gear.append(str(x.equip))
					alts.append(_new_entry(x))
			new["alts"] = alts
	var pt = []
	for r in Pt.status(before, marks, today):
		if str(r.state) != "done":
			pt.append(r)
	# The ways to do each lift: how the player has done it (PT as it is).
	if new != null:
		avoid.append(Xp.normalize_exercise(str(new.move)))
	for l in lifts:
		if bool(l.pt):
			l["options"] = [{"name": str(l.name), "move": str(LiftNames.split(str(l.name)).move), "variation": str(LiftNames.split(str(l.name)).variation),
				"new": false, "last": l.last.sets, "lastDate": str(l.last.date)}]
		else:
			l["options"] = options_for(l, hist, avoid, marks)
	# Swaps that learn (App.note_swap): what a lift is usually swapped for is among its ways, right after itself.
	for l in extra + lifts:
		if bool(l.pt):
			continue
		var usual = usual_swaps(settings, str(l.name))
		var at_i = 1
		for u in usual.slice(0, 2):
			var un = str(u[0])
			var ops = l.get("options", [])
			if ops.any(func(o): return Xp.normalize_exercise(str(o.name)) == Xp.normalize_exercise(un)):
				continue
			var o2 = Gyms.option(un, hist)
			o2["usual"] = int(u[1])
			ops.insert(mini(at_i, ops.size()), o2)
			at_i += 1
			l["options"] = ops
	# The day's gym (Gyms, 2026-11-30): only the ways that are there, a cable or machine written as that gym's; the lift
	# becomes the first of them done before (a prepped lift stays the player's pick).
	var gym = Gyms.of_day(settings, today)
	if gym != null:
		for l in extra + lifts:
			if not bool(l.pt):
				Gyms.fit_lift(l, gym, hist, bool(l.get("prep", false)), _step_kg(str(settings.get("weightUnit", "kg"))))
				# (the gym's heaviest dumbbells: an aim never asks for a heavier pair, Gyms.tag_cap)
				if Gyms.db_max(gym) > 0.0:
					if l.get("last") is Dictionary:
						l.last = l.last.duplicate()
						l.last["sets"] = Gyms.tag_cap(l.last.get("sets", []), gym, str(l.name))
					for o in l.get("options", []):
						o["last"] = Gyms.tag_cap(o.get("last", []), gym, str(o.name))
		new = Gyms.fit_new(new, gym)
	# A lift whose reps are both sides added up (Sides): its sets say so, here
	# and in every way to do it, so whatever makes an aim of them goes by one side.
	for l in extra + lifts:
		_tag_sides(l, settings)
		_tag_ranges(l, settings)
		_tag_steps(l, settings, hist, today)
		if not bool(l.get("prep", false)) and not is_optional(l):
			_mark_rotation(l, hist)
	# One change offered a day at most: the lift done the same way the longest.
	var rot = (extra + lifts).filter(func(x): return x.has("rotate"))
	rot.sort_custom(func(a, b): return int(a.rotateRun) > int(b.rotateRun))
	for x in rot.slice(1):
		x.erase("rotate")
		x.erase("rotateRun")
	var label = str(KIND_NAMES.get(kind, "")) if kind != "" else str(GROUP_NAMES.get(group, ""))
	var focus = Dose.plan_id(settings)
	# The weekly run being built up has ONE day (Dose.run_day): on that day it
	# is on the card with its goals, on every other day it is not there at all,
	# however long ago the last run was.
	var others = likely_others(before, today)
	var run_goal = null
	var run_today = false
	# A race trained for by a plan (RacePlan, 2026-12-18) says which days are run days and how far: its runs still
	# to do are the day's run, and no run is planned by habit on its other days.
	var race = RacePlan.of(settings)
	if RacePlan.on(settings) and RacePlan.covers(race, today):
		others = others.filter(func(o): return str(o.discipline) != "run")
		var due = RacePlan.due_on(race, before, today)
		if not due.is_empty():
			run_today = true
			run_goal = RacePlan.as_goal(due[0], race)
			others.insert(0, {"discipline": "run", "why": str(run_goal.why), "avg": float(due[0].m), "score": 9.0, "race": true, "kind": str(due[0].kind)})
	elif Dose.run_on(settings):
		others = others.filter(func(o): return str(o.discipline) != "run")
		if Dose.run_day(before, settings, today) == Dates.weekday_index(today):
			run_today = true
			run_goal = Dose.run_goal(before, today, str(settings.get("distanceUnit", "km")))
			others.insert(0, {"discipline": "run", "why": "Your run day", "avg": float(run_goal.lastM) if run_goal != null else 0.0, "score": 9.0})
	return {"date": today, "lifts": extra + lifts, "group": group, "label": label, "new": new,
		"pt": pt, "others": others, "split": split if not cycle.is_empty() else "auto",
		"cycle": cycle, "kind": kind, "after": dk.after, "afterDate": dk.afterDate, "picked": dk.picked, "moves": avoid, "marks": marks,
		"focus": focus, "off": off, "call": call, "set_aside": set_aside,
		"rest": {"due": off, "call": call},
		"run": run_goal, "runToday": run_today, "prepped": prepped, "guessed": guessed, "gym": gym,
		"doseToday": Dose.day_dose(extra + lifts, before, today, marks, settings, kind, group) if (focus != "" and not off) else []}


## Tag the sets of a planned lift, and of each way to do it, whose reps are
## both sides added up (Sides.tag_sets makes copies: the log is left alone).
## The lift and the way get "sides": 2.
static func _tag_sides(l: Dictionary, settings: Dictionary) -> void:
	var n = Sides.n(settings, str(l.get("name", "")))
	if n > 1 and l.get("last") is Dictionary:
		var last = l.last.duplicate()
		last["sets"] = Sides.tag_sets(last.get("sets", []), n)
		l["last"] = last
		l["sides"] = n
	for o in l.get("options", []):
		var on = Sides.n(settings, str(o.get("name", "")))
		if on > 1:
			o["last"] = Sides.tag_sets(o.get("last", []), on)
			o["sides"] = on


## A lift's own weight jump (Steps: set by the player, or what the weights used for it show) and the body weight
## a rep of it carries (BodyLoad): its sets, and those of every way to do it, say so, so whatever makes an aim of
## them steps by that jump and can tell a big jump from a small one (LiftTrend.next_target). Nothing is tagged
## where the jump is the usual one and no body weight is carried.
static func _tag_steps(l: Dictionary, settings: Dictionary, hist: Dictionary, today: String) -> void:
	if bool(l.get("pt", false)):
		return
	var usual = _step_kg("lb" if str(settings.get("weightUnit", "kg")) == "lb" else "kg")
	if l.get("last") is Dictionary:
		var nm = str(l.get("name", ""))
		var tagged = Steps.tag_for(l.last.get("sets", []), settings, hist, nm, usual, BodyLoad.per_rep(nm, today))
		if not is_same(tagged, l.last.get("sets", [])):
			var last = l.last.duplicate()
			last["sets"] = tagged
			l["last"] = last
	for o in l.get("options", []):
		var on = str(o.get("name", ""))
		o["last"] = Steps.tag_for(o.get("last", []), settings, hist, on, usual, BodyLoad.per_rep(on, today))


## Heavy and light days (LiftTrend.RANGES) for a lift of a muscle being built: its sets, and those of every
## way to do it, say which range they are planned for, so whatever makes an aim of them aims inside it.
## Off with settings.repRanges == false, and for physical therapy, bands, holds and bodyweight. Since the app was
## slimmed (Slim.GOALS false, 2026-12-16) it is off unless switched on: the aims go up from last time's own sets.
static func ranges_on(settings: Dictionary) -> bool:
	var v = settings.get("repRanges")
	return Slim.GOALS if v == null else bool(v)


static func _tag_ranges(l: Dictionary, settings: Dictionary) -> void:
	if not ranges_on(settings) or str(l.get("mode", "")) != "build" or bool(l.get("pt", false)):
		return
	if l.get("last") is Dictionary:
		var r = LiftTrend.next_range(l.last.get("sets", []))
		if r != "":
			var last = l.last.duplicate()
			last["sets"] = LiftTrend.tag_range(last.get("sets", []), r)
			l["last"] = last
			l["range"] = r
	for o in l.get("options", []):
		var orng = LiftTrend.next_range(o.get("last", []))
		if orng != "":
			o["last"] = LiftTrend.tag_range(o.get("last", []), orng)
			o["range"] = orng


## Done the same way ROTATE_AFTER times in a row, and another way of the movement is there to pick: the
## plan says it may be time for a change (`rotate` = that way's name; the Today card marks its chip). Never
## for physical therapy. A suggestion only: nothing else changes.
const ROTATE_AFTER = 6

static func _mark_rotation(l: Dictionary, hist: Dictionary) -> void:
	if bool(l.get("pt", false)) or (l.get("options", []) as Array).size() < 2:
		return
	var name = str(l.options[0].name)
	var st = hist.get(Xp.normalize_exercise(name))
	if st == null or int(st.count) < ROTATE_AFTER:
		return
	# The movement's last ROTATE_AFTER sessions were all this one variation.
	var mk = Xp.normalize_exercise(move_of(name))
	var days = []
	for k in hist:
		if Xp.normalize_exercise(move_of(str(hist[k].name))) != mk:
			continue
		for h in hist[k].history:
			days.append([str(h.date), k])
	days.sort_custom(func(a, b): return str(a[0]) > str(b[0]))
	if days.size() < ROTATE_AFTER:
		return
	var run = 0
	for d in days:
		if str(d[1]) != Xp.normalize_exercise(name):
			break
		run += 1
	if run < ROTATE_AFTER:
		return
	var pick = l.options[1]
	for o in l.options.slice(1):
		if str(o.move) == str(l.options[0].move):
			pick = o
			break
	l["rotate"] = str(pick.name)
	l["rotateRun"] = run


## One line on why today is that kind of day: "Yesterday was a pull day",
## "Your pick for today", "" without a split.
static func kind_why(plan: Dictionary) -> String:
	if bool(plan.get("off", false)):
		return "Your call: %s" % (off_moves(plan).left(1).to_lower() + off_moves(plan).substr(1))
	if str(plan.get("kind", "")) == "":
		return ""
	if bool(plan.get("picked", false)):
		return "Your pick for today"
	if str(plan.get("after", "")) == "":
		return "The first day of your split"
	var d = str(plan.afterDate)
	var n = Dates.days_between(d, str(plan.date))
	var day = "Yesterday" if n == 1 else (Dates.format_date(d, {"weekday": "long"}) if n < 7 else "Your last lift")
	return "%s was a %s" % [day, str(KIND_NAMES.get(str(plan.after), "")).to_lower()]


# ---------------------------------------------------------------------------
# Missions
# ---------------------------------------------------------------------------

static func _mission(id: String, kind: String, period: String, title: String, desc: String, icon: String, discipline, target, progress, unit: String, xp: int, claims: Array, extra: Dictionary = {}) -> Dictionary:
	var claimed = false
	for c in claims:
		if str(c.get("questId", "")) == id:
			claimed = true
			break
	var out = {"id": id, "kind": kind, "periodKey": period, "title": title, "desc": desc, "icon": icon,
		"discipline": discipline, "target": target, "progress": progress, "unit": unit, "xp": xp,
		"done": float(progress) >= float(target), "claimed": claimed}
	out.merge(extra)
	return out


## All sets of a lift done on `date` (every session of that day).
static func sets_on(sessions: Array, lift_name: String, date: String) -> Array:
	var k = Xp.normalize_exercise(lift_name)
	var out = []
	for s in sessions:
		if str(s.get("discipline", "")) != "lift" or str(s.get("date", "")) != date:
			continue
		for ex in s.get("exercises", []):
			if Xp.normalize_exercise(str(ex.get("name", ""))) == k:
				out.append_array(LiftTrend.real_sets(ex.get("sets", [])))
	return out


## A lift's history before `date` (newest first), as LiftLibrary.stats keeps it.
static func _history_before(sessions: Array, lift_name: String, date: String) -> Array:
	var before = sessions.filter(func(s): return str(s.get("date", "")) < date)
	var st = LiftLibrary.stats(before).get(Xp.normalize_exercise(lift_name))
	return st.history if st != null else []


## Did the lift beat its last time on `date` (more weight, more reps, a record)?
static func beat_on(sessions: Array, lift_name: String, date: String) -> bool:
	var sets = sets_on(sessions, lift_name, date)
	if sets.is_empty():
		return false
	var hist = _history_before(sessions, lift_name, date)
	if hist.is_empty():
		return false
	return str(LiftTrend.compare(sets, hist).kind) == "up" or not LiftTrend.records(sets, hist).is_empty()


static func _step_kg(wu: String) -> float:
	return 2.5 if wu == "kg" else Fmt.unit_to_kg(5.0, wu)


static func daily(today: String, data: Dictionary, state: Dictionary, claims: Array) -> Array:
	var sessions = data.get("sessions", [])
	var marks = data.get("pt", {})
	var settings = data.get("settings", {})
	var wu = str(settings.get("weightUnit", "kg"))
	var du = str(settings.get("distanceUnit", "km"))
	var fmt_w = func(kg): return Fmt.fmt_weight(float(kg), wu)
	var plan = day_plan(sessions, today, marks, settings)
	var todays = sessions.filter(func(s): return str(s.get("date", "")) == today)
	var out = []
	var focus = str(plan.get("focus", "")) != ""
	if bool(plan.get("off", false)):
		# A rest day (the player's call): the day's first mission is to rest
		# from lifting. It counts once the day is over (`data.now` is the real
		# today), from "From yesterday".
		var over = str(data.get("now", today)) > today
		out.append(_mission("t:%s:rest" % today, "daily", today, "Rest day", "Your call. No lifting today: your run, a climb, a walk, physical therapy and stretches are all fine. %s for tomorrow. It counts once the day is over." % ("%s wait%s" % [off_what(plan), "s" if str(plan.get("label", "")) != "" else ""]), "moon", null,
			1, 1 if (over and not Dose.hard_on(sessions, marks, today)) else 0, "", 150, claims, {"rest": true}))
	else:
		# (taken out again below on a day with a challenge deck: on a lift day the deck's cards are the day's goals)
		out.append(_mission("t:%s:show" % today, "daily", today, "Show up", "Log any workout today.", "flame", null, 1, todays.size(), "sessions", 150, claims))
	var show_at = out.size() - 1 if out.size() > 0 and str(out[out.size() - 1].id).ends_with(":show") else -1

	# What the focus adds today: an extra lift for a muscle that is short.
	for l in plan.lifts:
		if not l.has("dose"):
			continue
		var d = l.dose
		var first = l.options[0]
		var pn = Dose.part_name(str(d.part))
		var anchor = Dose.ANCHORS.get(str(d.part)) if bool(d.anchor) else null
		var title = ("%s: add %s" % [pn, str(anchor.what)]) if anchor != null else ("More for your %s" % pn.to_lower())
		var words = "%s: " % pn
		if float(d.need) >= 1.0:
			if float(d.have) < float(d.min):
				words += "%s of %s weekly sets" % [Dosage._n(float(d.have)), Dosage._n(float(d.min))]
			else:
				words += "today's share is %s sets, to stay at %s a week" % [Dosage._n(float(d.share)), Dosage._n(float(d.min))]
			if anchor != null:
				words += ", no %s in two weeks" % str(anchor.word)
		else:
			words += "no %s in two weeks" % str(anchor.word)
		words += ". "
		if anchor != null:
			words += str(anchor.why) + " "
		words += "Do %d sets of %s" % [int(d.sets), short_name(str(first.name))]
		if bool(first.new):
			words += ": 6 to 12 reps, the last ones hard."
		else:
			words += ": last time %s." % LiftHistory.describe_sets(first.last, fmt_w)
		# The other ways: a variation of the same movement by its own word.
		var others = l.options.slice(1).map(func(o): return str(o.variation).to_lower() if str(o.move) == str(first.move) and str(o.variation) != "" else short_name(str(o.name)))
		if not others.is_empty():
			words += " Or: %s." % ", ".join(PackedStringArray(others))
		var got = Dose.extra_done(l, sessions, today, same_of(str(l.name), plan))
		out.append(_mission("t:%s:dose:%s" % [today, str(d.part)], "daily", today, title, words, "muscle", "lift",
			int(d.sets), mini(int(d.sets), int(got.sets)), "", 250, claims,
			{"lift": str(first.name), "why": str(l.why), "ways": l.options.map(func(o): return str(o.name)), "dose": str(d.part)}))

	# The day's lift CHALLENGES (Challenges, 2026-11-27: "give me variation to either increase weight or try
	# to put up more reps at a weight I've done before"): for the likeliest lifts that are not physical
	# therapy, a menu of records to go for, picked from the lift's history and rotated by the date: heavier
	# than ever, a rep record at a weight done before, the best for N reps. Any one of them does it; on another
	# way of the movement (equipment taken) any record of that way counts. With a training focus the lifts of
	# the muscles being built come first; a kept muscle's lifts are challenged like any other on their day.
	var beats = 0
	var deck_day = DayDeck.dealt_on(today)
	var ranked = plan.lifts.duplicate()
	if focus:
		var rank = func(l): return {"build": 0, "keep": 1}.get(str(l.get("mode", "")), 2)
		TTUtil.stable_sort(ranked, func(a, b): return int(rank.call(a)) < int(rank.call(b)))
	# A lift the player gave a goal in the day's prep (Prep.with_goal) is challenged first: they picked it.
	TTUtil.stable_sort(ranked, func(a, b): return (not (a.get("goal", {}) as Dictionary).is_empty()) and (b.get("goal", {}) as Dictionary).is_empty())
	for l in ranked:
		if beats >= (BEAT_MISSIONS if deck_day else OLD_BEATS) or bool(l.pt) or l.has("dose") or is_optional(l):
			continue
		var main = l.options[0]
		# DONE INSTEAD (2026-12-05, the user: "When I swap in a lift after a prep, it gives me challenges saying that
		# the thing I swapped beat the original exercise mission"): the planned lift not done today and another way
		# of it done in its place (a swap in the Log tab, a way picked there, another variation typed) makes the
		# challenge THAT lift's own: its records, its first time. It never says the lift done beat the planned one's.
		var instead = ""
		if sets_on(sessions, str(main.name), today).is_empty():
			var dn = lift_done(l, plan, sessions, today)
			if dn != "" and Xp.normalize_exercise(dn) != Xp.normalize_exercise(str(main.name)):
				instead = str(main.name)
				var hit_o = l.options.filter(func(o): return Xp.normalize_exercise(str(o.name)) == Xp.normalize_exercise(dn))
				if not hit_o.is_empty():
					main = hit_o[0]
				else:
					var ih = _history_before(sessions, dn, today)
					var isp = LiftNames.split(dn)
					main = {"name": dn, "move": str(isp.move), "variation": str(isp.variation), "new": ih.is_empty(),
						"last": ih[0].sets if not ih.is_empty() else [], "lastDate": str(ih[0].date) if not ih.is_empty() else ""}
		var aim = LiftTrend.next_target(main.last, _step_kg(wu))
		if l.has("aimSets") and instead == "":
			# (a prepped day: the aim is the prep's sets)
			aim = {"kind": "prep", "sets": l.aimSets}
		var ways = l.options.map(func(o): return str(o.name))
		var hist = _history_before(sessions, str(main.name), today)
		var opts = [] if bool(main.new) else Challenges.options(str(main.name), hist, today, Steps.of_sets(main.last, _step_kg(wu)), fmt_w)
		# (no record heavier than the gym's heaviest dumbbells)
		var cap = LiftTrend.max_of(main.last) if main.last is Array else 0.0
		if cap > 0.0:
			opts = opts.filter(func(o): return float(o.get("kg", 0.0)) <= cap + LiftTrend.SAME_KG)
		# The goal picked in the prep is one of the records to go for, first (picked on another day, it may no
		# longer be among today's three: it is put in front of them).
		# (a goal picked in the prep belongs to the lift it was picked for: not to the one done instead)
		var goal: Dictionary = l.get("goal", {}) if l.get("goal") is Dictionary and instead == "" else {}
		if not goal.is_empty():
			var same = opts.filter(func(o): return Challenges.same_option(o, goal))
			var g = same[0] if not same.is_empty() else goal.duplicate()
			if not g.has("tip"):
				g["tip"] = Challenges._tip(str(g.get("type", "")), 0)
			if not g.has("chip"):
				g["chip"] = str(g.get("words", ""))
			opts = [g] + opts.filter(func(o): return not Challenges.same_option(o, goal))
			opts = opts.slice(0, Challenges.MAX_OPTIONS)
		var alts = []
		if instead == "":
			for o in l.options.slice(1):
				alts.append(way_word(o, str(main.move)))
		var desc = ""
		var hit_types = []
		var did = false
		if opts.is_empty():
			desc = "New: %s. Find a weight you can do for 8 to 12 good reps." % short_name(str(main.name)) if bool(main.new) else "Last time %s. Aim for %s." % [LiftHistory.describe_sets(main.last, fmt_w), LiftHistory.describe_sets(aim.sets, fmt_w)]
			if instead == "":
				did = beat_any(sessions, ways, move_of(str(l.name)), today, same_of(str(l.name), plan))
			else:
				# (the lift done instead: its first time, or its own last time beaten)
				did = beat_any(sessions, [str(main.name)], "", today)
				if did:
					hit_types.append("first" if bool(main.new) else "beat")
		else:
			# The lift itself has to set one of its records. (Until 2026-12-05 another way beating its last time
			# also did it, said as "done another way": a swap then read as beating the planned lift's mission.)
			hit_types = Challenges.hits(opts, sets_on(sessions, str(main.name), today))
			did = not hit_types.is_empty()
			if not did and instead != "" and Challenges.any_record(sets_on(sessions, str(main.name), today), hist):
				# (a lift done instead: its three records were not the ones on the card, so any record of it does it)
				did = true
				hit_types.append("record")
			desc = "Pick one: " + "; ".join(PackedStringArray(opts.map(func(o): return "%s (%s)" % [str(o.get("name", o.title)), str(o.words)]))) + "."
			if not goal.is_empty():
				desc = "Your goal: %s, %s. Or any of: " % [str(goal.get("title", "")).to_lower(), str(goal.get("words", ""))] + "; ".join(PackedStringArray(opts.slice(1).map(func(o): return "%s, %s" % [str(o.title).to_lower(), str(o.words)]))) + "."
			if int(main.get("sides", 1)) > 1:
				desc += " Reps are both sides added up."
			desc += " Try: " + str(opts[0].tip)
		if not alts.is_empty():
			desc += (" Another way instead (%s): its own records count." % ", ".join(PackedStringArray(alts))) if not opts.is_empty() else (" Or: %s." % ", ".join(PackedStringArray(alts)))
		var extra = {"lift": str(main.name), "why": str(l.why), "aim": aim.sets, "ways": ways, "planned": str(l.name), "options": opts, "hit": hit_types, "challenge": true,
			"goal": goal}
		if instead != "":
			extra["instead"] = instead
		out.append(_mission("t:%s:beat:%s" % [today, Xp.normalize_exercise(str(l.get("planned_as", l.name)))], "daily", today, "%s challenge" % str(main.move), desc, "sword", "lift",
			1, 1 if did else 0, "", BEAT_XP if deck_day else OLD_BEAT_XP, claims, extra))
		beats += 1

	# THE CHALLENGE DECK (DayDeck, 2026-12-03): a few challenges about the whole workout, drawn by the date from
	# what the day's lifts allow (tonnage, estimated strength, kinds of lift mission, records, set shapes...). It
	# takes the place of "Show up" and of the old "Record hunter" (one of its cards now).
	var lift_ms = out.filter(func(m): return bool(m.get("challenge", false)))
	var deck = DayDeck.deal(today, plan, sessions, marks, settings, lift_ms, claims, WeeklyBoss.record(state, Dates.week_key(today))).deck
	if not deck.is_empty() and show_at >= 0:
		out.remove_at(show_at)
	out.append_array(deck)
	# A day before the deck began keeps its Record hunter: any record on any lift today (a lift day only).
	if not deck_day and beats > 0:
		var any_rec = 0
		for s in todays:
			if str(s.get("discipline", "")) != "lift":
				continue
			for ex in s.get("exercises", []):
				var nm = str(ex.get("name", ""))
				if Pt.is_pt(marks, nm):
					continue
				if Challenges.any_record(sets_on(sessions, nm, today), _history_before(sessions, nm, today)):
					any_rec = 1
		out.append(_mission("t:%s:records" % today, "daily", today, "Record hunter", "Set any record today: heavier than ever, or more reps at a weight than ever, on any lift.", "trophy", "lift",
			1, any_rec, "", 150, claims))

	if plan.new != null:
		# Done by the movement suggested, or by any movement never done before.
		var nw = plan.new
		var by = new_by(sessions, today, plan)
		var desc = "%s: a %s movement you haven't done yet." % [str(nw.name), str(nw.partName).to_lower()]
		var others = nw.get("alts", []).map(func(a): return short_name(str(a.name)))
		var fit_words = str(plan.get("label", "")).to_lower()
		others.append("any other movement new to you" + ((" that fits a %s" % fit_words) if fit_words != "" else ""))
		desc += " Or: %s." % ", ".join(PackedStringArray(others))
		out.append(_mission("t:%s:new" % today, "daily", today, "Try something new", desc, "sparkle", "lift",
			1, 1 if by != "" else 0, "", 200, claims, {"lift": str(nw.name), "by": by}))

	if not plan.pt.is_empty():
		var names = []
		for r in plan.pt:
			names.append(str(r.name))
		# In sets (pt_goal): up to Pt.SETS_A_DAY of each exercise count.
		var goal = pt_goal(plan)
		var desc = (("Do %d %s of %s today." % [goal, _sets_word(goal), names[0]]) if names.size() == 1
			else ("Do %d %s today, up to %d of each exercise: %s." % [goal, _sets_word(goal), Pt.SETS_A_DAY, ", ".join(PackedStringArray(names))]))
		out.append(_mission("t:%s:pt" % today, "daily", today, "Physical therapy", desc, "pt", null,
			goal, mini(goal, pt_today(plan, sessions, today)), "sets", 150, claims))

	# The likeliest other activity (the weekly run of a focus has its own goals, below).
	var run_today = bool(plan.get("runToday", false))
	var gen = plan.others.filter(func(o): return not (run_today and str(o.discipline) == "run"))
	if not gen.is_empty():
		var o = gen[0]
		var disc = str(o.discipline)
		var progress = 0.0
		for s in todays:
			if str(s.get("discipline", "")) == disc:
				if disc == "climb":
					progress += float(Xp.session_stats(s).sends)
				elif disc == "misc":
					progress += float(s.get("distanceM", 0.0))
				else:
					progress += float(Xp.session_stats(s).distanceM)
		if disc == "climb":
			var sends = maxi(3, TTUtil.jsround(float(o.avg)))
			out.append(_mission("t:%s:%s" % [today, disc], "daily", today, "Send it", "%s. Send %d problems (about what you usually do)." % [str(o.why), sends], "climb", "climb", sends, progress, "sends", 200, claims))
		else:
			# A round distance in the player's unit, about their usual one.
			var unit_m = 1609.344 if du == "mi" else 1000.0
			var dist_m = maxf(unit_m, roundf(float(o.avg) / unit_m * 2.0) / 2.0 * unit_m)
			var title = {"run": "Get the miles in", "ride": "Spin the wheels", "misc": "Walk it"}[disc]
			var go = "%s. Go %s." % [str(o.why), Fmt.fmt_distance(dist_m, du)]
			out.append(_mission("t:%s:%s" % [today, disc], "daily", today, title, go, disc if disc != "misc" else "vest",
				disc if disc != "misc" else null, dist_m, progress, "m", 200, claims))

	# The weekly run, on its day only: a distance to reach and a pace to beat.
	# Two goals to pick from; either one is a good day.
	if run_today:
		var runs = todays.filter(func(s): return str(s.get("discipline", "")) == "run")
		var far = 0.0
		for s in runs:
			far = maxf(far, float(s.get("distanceM", 0.0)))
		var g = plan.get("run")
		if g == null:
			out.append(_mission("t:%s:run" % today, "daily", today, "Run day", "Log a run today. The next one then has a distance and a pace to beat.", "run", "run", 1, runs.size(), "sessions", 200, claims))
		else:
			var planned = bool(g.get("plan", false))
			out.append(_mission("t:%s:run" % today, "daily", today, RacePlan.kind_name(str(g.get("kind", ""))) if planned else "Run a little further", "Go %s. %s. Easy pace, and stop short if anything hurts." % [Fmt.fmt_distance(float(g.targetM), du), Dose.run_why(g, du)], "run", "run",
				float(g.targetM) * (RacePlan.DONE_SHARE if planned else 1.0), far, "m", 200, claims))
			if float(g.paceSec) > 0.0:
				var quick = runs.any(func(s): return Dose.run_quick(s, g))
				out.append(_mission("t:%s:pace" % today, "daily", today, "Run a little faster", "At least %s at a quicker pace than last time (%s). Either run goal makes it a good day: no need for both." % [Fmt.fmt_distance(float(g.paceM), du), Fmt.fmt_pace(float(g.paceSec), du)], "bolt", "run",
					1, 1 if quick else 0, "", 200, claims))

	if not data.get("reading", []).is_empty():
		var goal = Reading.goal(settings)
		var pages = 0
		for r in data.get("reading", []):
			if str(r.get("date", "")) == today:
				pages += int(r.get("pages", 0))
		out.append(_mission("t:%s:read" % today, "daily", today, "Read", "Read %d pages today." % goal, "book", null, goal, pages, "pages", 100, claims))

	# Perfect day: every box of the Today card ticked (a chest on the card).
	var boxes = day_boxes(plan, sessions, today)
	if boxes.size() >= 2:
		out.append(_mission("t:%s:perfect" % today, "daily", today, "Perfect day", "Tick every box on today's card.", "chest", null,
			boxes.size(), boxes.filter(func(b): return bool(b.done)).size(), "", PERFECT_XP, claims, {"perfect": true}))

	# A quiet day in the plan: one goal for everything.
	if out.size() < 3:
		var target = maxi(50, TTUtil.jsround((300 + 60 * int(state.levels.hero.level)) / 50.0) * 50)
		var xp = 0
		for s in todays:
			xp += int(state.get("sessionXp", {}).get(s.id, 0))
		out.append(_mission("t:%s:xp" % today, "daily", today, "XP hunter", "Earn %s XP from workouts today." % Xp.fmt_int(target), "bolt", null, target, xp, "xp", 150, claims))
	# One mission swapped for another today (settings.rerolls: the player's free swap of the day).
	var rr = str(settings.get(REROLLS, {}).get(today, "")) if settings.get(REROLLS) is Dictionary else ""
	if rr != "":
		out = rerolled(out, rr, today, data, state, claims)
	return out


# ---------------------------------------------------------------------------
# The free swap of the day (2026-11-27, the user's "build all": a mission that cannot be done today,
# equipment taken or the gym closed, is swapped once a day for another one)
# ---------------------------------------------------------------------------

## settings.rerolls = {date: the id of the mission swapped that day}; one a day, kept REROLLS_KEPT days.
const REROLLS = "rerolls"
const REROLLS_KEPT = 7


## Can this mission be swapped? Not one already done or claimed, not Show up, a rest day or Perfect day.
static func can_reroll(m: Dictionary) -> bool:
	var id = str(m.get("id", ""))
	if bool(m.get("done", false)) or bool(m.get("claimed", false)) or bool(m.get("perfect", false)) or bool(m.get("rerolled", false)):
		return false
	return not (id.ends_with(":show") or id.ends_with(":rest") or id.ends_with(":perfect"))


## The missions with `id` swapped for the first spare one not already there (or as they were).
static func rerolled(list: Array, id: String, today: String, data: Dictionary, state: Dictionary, claims: Array) -> Array:
	var at = -1
	for i in range(list.size()):
		if str(list[i].id) == id:
			at = i
	if at < 0 or bool(list[at].get("claimed", false)):
		return list
	var have = list.map(func(m): return str(m.id))
	# (the deck's cards not drawn today come first: a challenge for a challenge)
	var sessions = data.get("sessions", [])
	var settings = data.get("settings", {})
	var plan = day_plan(sessions, today, data.get("pt", {}), settings)
	var more = DayDeck.deal(today, plan, sessions, data.get("pt", {}), settings, list.filter(func(m): return bool(m.get("challenge", false))), claims, WeeklyBoss.record(state, Dates.week_key(today))).spare
	for sp in more + spares(today, data, state, claims):
		if not have.has(str(sp.id)):
			sp["rerolled"] = true
			sp["swappedFor"] = str(list[at].title)
			var out = list.duplicate()
			out[at] = sp
			return out
	return list


## Missions to swap in: any 12 working sets, a body check-in, any workout, XP from workouts.
static func spares(today: String, data: Dictionary, state: Dictionary, claims: Array) -> Array:
	var sessions = data.get("sessions", [])
	var marks = data.get("pt", {})
	var todays = sessions.filter(func(s): return str(s.get("date", "")) == today)
	var sets = 0
	for s in todays:
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			if not Dosage.is_mobility(ex, marks):
				sets += LiftTrend.real_sets(ex.get("sets", [])).size()
	var checked = 0
	for b in data.get("body", []):
		if str(b.get("date", "")) == today:
			checked = 1
	var xp = 0
	for s in todays:
		xp += int(state.get("sessionXp", {}).get(s.id, 0))
	var target = maxi(50, TTUtil.jsround((300 + 60 * int(state.get("levels", {}).get("hero", {}).get("level", 1))) / 50.0) * 50)
	return [
		_mission("t:%s:sets" % today, "daily", today, "Twelve sets", "Do 12 working sets today, any lifts.", "lift", "lift", 12, sets, "sets", 150, claims),
		_mission("t:%s:checkin" % today, "daily", today, "Check in", "Log your weight or a progress photo today.", "camera", null, 1, checked, "", 100, claims),
		_mission("t:%s:any" % today, "daily", today, "Move", "Log any workout today: a climb, a run, a lift.", "flame", null, 1, todays.size(), "sessions", 150, claims),
		_mission("t:%s:xp" % today, "daily", today, "XP hunter", "Earn %s XP from workouts today." % Xp.fmt_int(target), "bolt", null, target, xp, "xp", 150, claims),
	]


## The settings' swaps with today's set to `id` (older than REROLLS_KEPT days dropped).
static func with_reroll(settings: Dictionary, today: String, id: String) -> Dictionary:
	var out = {}
	var all = settings.get(REROLLS, {})
	if all is Dictionary:
		for d in all:
			if str(d) >= Dates.add_days(today, -REROLLS_KEPT):
				out[d] = all[d]
	out[today] = id
	return out


## A muscle being built that fell furthest short in the week before `wk` (sets against its least); "".
static func challenge_part(sessions: Array, marks: Dictionary, settings: Dictionary, wk: String) -> String:
	var build = Dose.build_parts(settings)
	if build.is_empty():
		return ""
	var w = Dose.window(sessions, marks, settings, Dates.add_days(wk, -1))
	var best = ""
	var low = 99.0
	for p in build:
		var r = w.parts[p]
		if float(r.min) <= 0.0:
			continue
		var share = float(r.total) / float(r.min)
		if share < low - 0.0001:
			low = share
			best = str(p)
	return best


static func weekly(wk: String, today: String, data: Dictionary, state: Dictionary, claims: Array) -> Array:
	var sessions = data.get("sessions", [])
	var marks = data.get("pt", {})
	var settings = data.get("settings", {})
	var week = sessions.filter(func(s): return Dates.week_key(str(s.get("date", ""))) == wk)
	var out = []
	var days = {}
	for s in week:
		days[str(s.date)] = true
	var goal = maxi(1, int(settings.get("weeklyGoal", 3)))
	out.append(_mission("tw:%s:days" % wk, "weekly", wk, "Consistency", "Train on %d different days this week." % goal, "calendar", null, goal, days.size(), "days", 400, claims))

	# A record: any lift that beat everything before it, on any day of the week.
	var record_days = {}
	var new_moves = {}
	var seen_before = {}
	for s in sessions:
		if str(s.get("discipline", "")) == "lift" and str(s.get("date", "")) < wk:
			for ex in s.get("exercises", []):
				seen_before[Xp.normalize_exercise(move_of(str(ex.get("name", ""))))] = true
	for s in week:
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			var mv = Xp.normalize_exercise(move_of(n))
			if not seen_before.has(mv):
				new_moves[mv] = true
			if Pt.is_pt(marks, n):
				continue
			# A record: heavier than ever, or more reps at a weight than ever (Challenges.any_record); one per
			# lift and day.
			if Challenges.any_record(LiftTrend.real_sets(ex.get("sets", [])), _history_before(sessions, n, str(s.date))):
				record_days["%s|%s" % [str(s.date), Xp.normalize_exercise(n)]] = true
	# (From WeeklyBoss.TRIM_FROM the weekly boss's parts ask for records, new lifts and a muscle's sets: these three
	# weekly missions would say the same twice, so they are left out.)
	var boss_says = WeeklyBoss.trims(wk)
	if not boss_says:
		out.append(_mission("tw:%s:record" % wk, "weekly", wk, "Record week", "Set %d records this week: heavier than ever, or more reps at a weight than ever. One per lift a day." % RECORDS_A_WEEK, "trophy", "lift", RECORDS_A_WEEK, mini(RECORDS_A_WEEK, record_days.size()), "", 400, claims))
		out.append(_mission("tw:%s:new" % wk, "weekly", wk, "Explore", "Try a movement you have never done this week.", "sparkle", "lift", 1, new_moves.size(), "", 300, claims))

	if not marks.is_empty():
		var rows = Pt.status(sessions, marks, today)
		var on = rows.filter(func(r): return str(r.state) == "done").size()
		# (Pt.status counts sets: a lift is "done" once its days a week x
		# Pt.SETS_A_DAY sets are in, up to that many a day.)
		out.append(_mission("tw:%s:pt" % wk, "weekly", wk, "PT on target", "Reach every physical therapy exercise's sets for the week (its days a week, %d sets a day)." % Pt.SETS_A_DAY, "pt", null, rows.size(), on, "", 400, claims))

	# The main other activity of the last four weeks, about as often as usual.
	var counts = {}
	var four = Dates.add_days(wk, -28)
	for s in sessions:
		var d = str(s.get("discipline", ""))
		if OTHER.has(d) and str(s.get("date", "")) >= four and str(s.get("date", "")) < wk:
			counts[d] = int(counts.get(d, 0)) + 1
	var main = ""
	for d in counts:
		if int(counts[d]) >= 2 and (main == "" or int(counts[d]) > int(counts[main])):
			main = d
	if main != "":
		var times = maxi(1, TTUtil.jsround(int(counts[main]) / 4.0))
		var did = week.filter(func(s): return str(s.get("discipline", "")) == main).size()
		var word = {"climb": "Climb", "run": "Run", "ride": "Ride", "misc": "Walk with the vest"}[main]
		out.append(_mission("tw:%s:%s" % [wk, main], "weekly", wk, "%s %s" % [word, "once" if times == 1 else "%d times" % times], "Keep up your usual %s." % TT.DISCIPLINE_META[main].name.to_lower(), main if main != "misc" else "vest",
			main if main != "misc" else null, times, did, "sessions", 300, claims))

	var target = maxi(100, TTUtil.jsround((2000 + 300 * int(state.levels.hero.level)) / 100.0) * 100)
	var xp = 0
	for s in week:
		xp += int(state.get("sessionXp", {}).get(s.id, 0))
	out.append(_mission("tw:%s:xp" % wk, "weekly", wk, "Grind", "Earn %s XP from workouts this week." % Xp.fmt_int(target), "bolt", null, target, xp, "xp", 500, claims))

	# Split combo: three lift days in the split's order this week.
	var cycle = split_cycle(str(settings.get("split", "auto")))
	if not cycle.is_empty():
		var cb = combo(sessions, Dates.add_days(wk, 6), cycle, marks)
		out.append(_mission("tw:%s:combo" % wk, "weekly", wk, "Combo week", "Three lift days in your split's order (%s)." % ", ".join(PackedStringArray(cycle.map(func(k): return str(KIND_SHORT[k]).to_lower()))), "flame", "lift",
			3, mini(3, int(cb.best)), "", 300, claims))

	# A training focus: every muscle being built at its weekly sets at once (the
	# last seven days, as the Today card counts them), on any day of the week.
	var build = Dose.build_parts(settings)
	if not build.is_empty():
		var best = 0
		for i in range(7):
			var day = Dates.add_days(wk, i)
			if day > today:
				break
			best = maxi(best, Dose.on_target(sessions, marks, settings, day))
		out.append(_mission("tw:%s:dose" % wk, "weekly", wk, "Dosed right", "Have %s all at their weekly sets at once (the last 7 days), on any day this week." % ", ".join(PackedStringArray(build.map(func(p): return Dose.part_name(str(p)).to_lower()))), "muscle", "lift",
			build.size(), best, "", 500, claims))
	# (No run mission for the week: the run's goals show on its day only.)

	# A muscle's week: the muscle being built that fell furthest short last week, its least in this week.
	var cp = "" if boss_says else challenge_part(sessions, marks, settings, wk)
	if cp != "":
		var t = Dose.plan_of(settings).targets[cp]
		var days_in = mini(7, Dates.days_between(wk, today) + 1)
		var end = Dates.add_days(wk, days_in - 1)
		var got = float(Dose.window(sessions, marks, settings, end, days_in).parts[cp].total)
		var need = int(ceil(float(t[0])))
		out.append(_mission("tw:%s:mus:%s" % [wk, cp], "weekly", wk, "%s week" % Dose.part_name(cp), "Do %d sets for your %s this week (sets of other lifts that work them count half). Last week they fell shortest." % [need, Dose.part_name(cp).to_lower()], "muscle", "lift",
			need, int(floor(got)), "sets", 300, claims, {"part": cp}))

	if int(state.get("body", {}).get("entries", 0)) > 0:
		var checked = 1 if int(state.body.get("weekFlags", {}).get(wk, 0)) > 0 else 0
		out.append(_mission("tw:%s:body" % wk, "weekly", wk, "Check in", "Log your weight or progress photos this week.", "camera", null, 1, checked, "sessions", 150, claims))
	return out


# ---------------------------------------------------------------------------
# The days ahead
# ---------------------------------------------------------------------------

## Days the look-ahead shows after today (ahead; ui/screens/ahead_view.gd).
const AHEAD_DAYS = 6


static func _noon_ms(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string("%sT12:00:00" % day)) * 1000


## A day's plan done as last time, as one pretend session ("pretend-<day>"):
## its lifts (each the way it was done last) and its PT, with last time's sets.
## A lift never done has no sets to pretend and is left out; with `with_new`
## (the look-ahead) an EXTRA lift of the training focus that was never done is
## pretended all the same, for the sets it asks (8 reps, no weight), and named
## in "invented": the week it leads to has to count it. null when nothing of
## the plan can be pretended.
static func pretend_lift(log: Array, day: String, plan: Dictionary, with_new: bool = false):
	var last = LiftHistory.last_performances(log)
	var exercises = []
	var have = {}
	var invented = []
	for l in plan.lifts:
		# (an optional lift is not counted on: its muscle has had its week)
		if is_optional(l):
			continue
		var opts = l.get("options", [])
		var nm = str(opts[0].name) if not opts.is_empty() else str(l.name)
		var k = Xp.normalize_exercise(nm)
		if have.has(k):
			continue
		var lp = last.get(k)
		if l.has("aimSets") and not (l.aimSets as Array).is_empty():
			# (a prepped day: as prepped)
			have[k] = true
			exercises.append({"name": str(l.name), "sets": (l.aimSets as Array).duplicate(true)})
		elif lp != null:
			have[k] = true
			exercises.append({"name": str(lp.name), "sets": lp.sets.duplicate(true)})
		elif with_new and l.has("dose"):
			have[k] = true
			var sets = []
			for i in range(int(l.dose.sets)):
				sets.append({"reps": 8, "weightKg": 0.0})
			exercises.append({"name": nm, "sets": sets})
			invented.append(nm)
	# (the day's PT goal in sets is about this many lifts, a day's sets each,
	# the furthest behind first: not every PT lift every day)
	for r in plan.pt.slice(0, ceili(pt_goal(plan) / float(Pt.SETS_A_DAY))):
		var k2 = Xp.normalize_exercise(str(r.name))
		var lp2 = last.get(k2)
		if lp2 == null or have.has(k2):
			continue
		have[k2] = true
		exercises.append({"name": str(lp2.name), "sets": lp2.sets.duplicate(true)})
	if exercises.is_empty():
		return null
	var out = {"id": "pretend-" + day, "discipline": "lift", "date": day, "createdAt": _noon_ms(day), "source": "manual", "exercises": exercises}
	if with_new:
		out["invented"] = invented
	return out


## In a plan of the look-ahead, a lift that has only been PRETENDED (an extra
## lift of the focus never really done: `invented`, normalized names) is still
## new: no last time, no weight to aim for, only the sets it was planned for
## ("planned" on its option).
static func _as_planned(plan: Dictionary, invented: Dictionary) -> void:
	if invented.is_empty():
		return
	for l in plan.lifts:
		for o in l.get("options", []):
			if invented.has(Xp.normalize_exercise(str(o.name))):
				o["planned"] = LiftTrend.real_sets(o.get("last", [])).size()
				o["new"] = true
				o["last"] = []
				o["lastDate"] = ""


## A likely climb, run, ride or walk (`o`, of plan.others) as a pretend session
## on `day`: the last one of its kind again (a run at the distance the plan
## aims for). null without one to copy.
static func pretend_other(log: Array, day: String, o: Dictionary, plan: Dictionary):
	var disc = str(o.discipline)
	var last = null
	for s in log:
		if str(s.get("discipline", "")) == disc and str(s.get("date", "")) < day and (last == null or str(s.date) > str(last.date)):
			last = s
	if last == null:
		return null
	var p = last.duplicate(true)
	p["id"] = "pretend-%s-%s" % [disc, day]
	p["date"] = day
	p["createdAt"] = _noon_ms(day)
	p.erase("inboxKey")
	if disc == "run" and plan.get("run") != null:
		p["distanceM"] = float(plan.run.targetM)
	return p


## The next `days` days as they will go when every day before goes as planned:
## [{"date", "plan" (day_plan of that morning), "rest" (the player called it
## a rest day: plan.off; only its PT, run and climb are pretended), "lift" (a
## lift day: EVERY day that is not called rest and has lifts to plan,
## whatever weekdays the player lifted on so far), "others" (the likely
## climb, run...), "week" ({part: its sets in the seven days ending that
## evening, the day done as planned}; {} without a training focus), "call"
## ("rest" or ""), "can_lift" (it has strength lifts to plan)}].
## From today on, each day's plan is pretended done (pretend_lift,
## pretend_other) unless already logged, and the next day's plan is made from
## that: the split goes on, a muscle that got its sets stops asking. A day
## called rest hands its lifts to the day after and every day after it
## follows. Nothing is stored and no session is made.
static func ahead(sessions: Array, today: String, marks: Dictionary = {}, settings: Dictionary = {}, days: int = AHEAD_DAYS, first_plan = null) -> Array:
	sessions = training_of(sessions)
	var out = []
	var log = sessions.duplicate()
	var invented = {}
	var focus = Dose.plan_id(settings) != ""
	# A habit that went quiet (2026-12-18: "climb" stood on every coming day for a player who had not climbed in
	# weeks). An activity by habit is left out of the look-ahead once it is stale (_stale: by the REAL log), and
	# after its first day here it only comes again on a weekday it was really done on (score 1.5 or more).
	var quiet = {}
	var seen_other = {}
	for disc in OTHER:
		quiet[disc] = _stale(sessions, disc, today)
	for i in range(days + 1):
		var day = Dates.add_days(today, i)
		# (`first_plan`: today's plan when the caller has it already, App.plan(); a copy, since a plan is marked up here)
		var plan = (first_plan as Dictionary).duplicate(true) if i == 0 and first_plan is Dictionary else day_plan(log, day, marks, settings)
		_as_planned(plan, invented)
		var logged = {}
		for s in log:
			if str(s.get("date", "")) == day:
				logged[str(s.get("discipline", ""))] = true
		var rest = bool(plan.get("off", false))
		var call = str(plan.get("call", ""))
		var can_lift = int(plan.get("set_aside", 0)) > 0 or plan.lifts.any(func(l): return not bool(l.pt))
		var lift = not rest and can_lift
		# Another activity counts on its weekday or once its usual gap has passed
		# (score 1 or more: a run that is "nearly due" a day early does not), and
		# not right after the last one: one run a week is not two days running.
		# A rest day is a rest from lifting: the run and the climb stay on it.
		var others = []
		for o in plan.others:
			# (a run of the race plan is on its day whatever was run two days before: RacePlan decided it is due)
			var od = str(o.discipline)
			var by_plan = bool(o.get("race", false))
			if not by_plan and (bool(quiet.get(od, false)) or (seen_other.has(od) and float(o.get("score", 0.0)) < 1.5)):
				continue
			if others.size() < 2 and float(o.get("score", 0.0)) >= 1.0 and (by_plan or not _too_soon(log, od, day)):
				others.append(o)
				if not by_plan:
					seen_other[od] = true
		# A lift day: its lifts and PT. A rest day: what is left of the plan, the PT.
		if (lift or rest) and not logged.has("lift"):
			var p = pretend_lift(log, day, plan, true)
			if p != null:
				for nm in p.get("invented", []):
					invented[Xp.normalize_exercise(str(nm))] = true
				log.append(p)
		for o in others:
			if logged.has(str(o.discipline)):
				continue
			var q = pretend_other(log, day, o, plan)
			if q != null:
				log.append(q)
		if i > 0:
			var week = {}
			if focus:
				var w = Dose.window(log, marks, settings, day)
				for part in w.parts:
					week[part] = float(w.parts[part].total)
			out.append({"date": day, "plan": plan, "rest": rest, "lift": lift, "others": others, "week": week,
				"call": call, "can_lift": can_lift})
	return out


## Has this habit gone quiet? Not done for STALE_DAYS (14) or more, and for more than three of its usual gaps.
const STALE_DAYS = 14

static func _stale(log: Array, disc: String, today: String) -> bool:
	var dates = {}
	for s in log:
		var d = str(s.get("date", ""))
		if str(s.get("discipline", "")) == disc and d < today and d >= Dates.add_days(today, -LOOKBACK):
			dates[d] = true
	if dates.is_empty():
		return true
	var keys = dates.keys()
	keys.sort()
	var since = Dates.days_between(str(keys[keys.size() - 1]), today)
	return since >= STALE_DAYS and float(since) > usual_gap(keys) * 3.0


## Was this activity done less than half its usual gap before `day`?
static func _too_soon(log: Array, disc: String, day: String) -> bool:
	var dates = {}
	for s in log:
		var d = str(s.get("date", ""))
		if str(s.get("discipline", "")) == disc and d < day and d >= Dates.add_days(day, -LOOKBACK):
			dates[d] = true
	if dates.is_empty():
		return false
	var keys = dates.keys()
	keys.sort()
	return float(Dates.days_between(str(keys[keys.size() - 1]), day)) < maxf(1.0, usual_gap(keys) * REST)


## A day of the look-ahead in a word or two: "Push", "Back", "Rest", "Climb",
## "Off" (nothing likely), and what it is: "lift" | "rest" | a discipline | "".
static func ahead_word(a: Dictionary) -> Dictionary:
	if bool(a.rest):
		return {"text": "Rest", "what": "rest"}
	if bool(a.lift):
		var plan = a.plan
		var t = str(KIND_SHORT.get(str(plan.kind), "")) if str(plan.kind) != "" else str(plan.label).replace(" day", "")
		return {"text": t if t != "" else "Lift", "what": "lift"}
	if not a.others.is_empty():
		var d = str(a.others[0].discipline)
		return {"text": {"climb": "Climb", "run": "Run", "ride": "Ride", "misc": "Walk"}.get(d, "Train"), "what": d}
	return {"text": "Off", "what": ""}


# ---------------------------------------------------------------------------
# For the phone
# ---------------------------------------------------------------------------

## The evening check: what of today's card is still open, in a few lines, or
## "" when there is nothing to say (no plan, or every box ticked and the chest
## already opened). `perfect_open`: every box is ticked but the chest is not
## opened yet.
static func evening_text(plan: Dictionary, sessions: Array, today: String, perfect_claimed: bool) -> String:
	var boxes = day_boxes(plan, sessions, today)
	if boxes.is_empty():
		return ""
	var open = boxes.filter(func(b): return not bool(b.done))
	if open.is_empty():
		return "" if perfect_claimed else "Every box ticked today. Open your chest in the game!"
	var lines = ["Still open today:"]
	for b in open:
		match str(b.what):
			"new":
				lines.append("- Try: %s" % new_words(plan.new))
			"pt":
				var more = maxi(0, pt_goal(plan) - pt_today(plan, sessions, today))
				lines.append("- PT: %d more %s, any of %s" % [more, _sets_word(more), ", ".join(PackedStringArray(pt_left(plan, sessions, today)))])
			"climb", "run", "ride", "misc":
				lines.append("- %s" % TT.DISCIPLINE_META[str(b.what)].name)
			_:
				lines.append("- %s" % short_name(str(b.what)))
	lines.append("%d of %d boxes ticked." % [boxes.size() - open.size(), boxes.size()])
	return "\n".join(PackedStringArray(lines))


## The plan and the day's missions in a few short lines (a phone notification).
static func morning_text(plan: Dictionary, daily_missions: Array, wu: String, du: String = "km", boss = null) -> String:
	var fmt_w = func(kg): return Fmt.fmt_weight(float(kg), wu)
	var lines = []
	if bool(plan.get("off", false)):
		lines.append("Rest day from lifting: your call. %s. Your run, a walk, PT and stretches are fine." % off_moves(plan))
	elif str(plan.get("kind", "")) != "":
		lines.append("%s. %s." % [str(plan.label), kind_why(plan)])
	elif str(plan.label) != "":
		lines.append("Probably a %s." % str(plan.label).to_lower())
	# Every planned lift (PT aside) and every way the player has done it, each
	# with its own aim.
	var way = func(o: Dictionary) -> String:
		var tags = []
		if str(o.variation) != "":
			tags.append(str(o.variation).to_lower())
		if bool(o.new):
			tags.append("new")
		var t = str(o.move) + (" (%s)" % ", ".join(PackedStringArray(tags)) if not tags.is_empty() else "")
		var aim = "" if bool(o.new) else LiftHistory.describe_sets(LiftTrend.next_target(o.last, _step_kg(wu)).sets, fmt_w)
		if aim != "" and int(o.get("sides", 1)) > 1:
			aim += " (both sides added up)"
		return t + (": " + aim if aim != "" else "")
	var optional_names = []
	for l in plan.lifts:
		if bool(l.pt) or not l.has("options") or l.options.is_empty():
			continue
		if is_optional(l):
			# (said in one line after the day's lifts)
			optional_names.append("%s (%s)" % [short_name(str(l.options[0].name)), optional_why(l).to_lower()])
			continue
		var lead = ""
		if l.has("dose"):
			# An extra lift of the focus: say what it is for.
			lead = "For your %s, %d sets: " % [Dose.part_name(str(l.dose.part)).to_lower(), int(l.dose.sets)]
		if l.has("aimSets"):
			# (a prepped day: the lift as prepped, with its sets)
			lines.append(short_name(str(l.name)) + ": " + Prep.describe(l.aimSets, str(l.name), fmt_w))
			continue
		lines.append(lead + str(way.call(l.options[0])))
		# The other ways the player has done (an extra lift of the focus: all of
		# them, they are what it is about); the card has the rest.
		for o in l.options.slice(1):
			if l.has("dose") or not bool(o.new):
				lines.append("  or " + str(way.call(o)))
	if not optional_names.is_empty():
		lines.append("Optional today: %s." % "; ".join(PackedStringArray(optional_names)))
	if plan.new != null:
		lines.append("Try: %s" % new_words(plan.new))
	# The day's challenges, by their names (2026-11-30, the daily deck: "paging you to do new, fun, different
	# challenges each day"): "Bench Press: Summit (climb 3 sets up to 135 lb × 6) or Encore (...)".
	# (Slim, 2026-12-15: no challenges, deck or boss in the message while they are off the screens)
	if not Slim.GOALS:
		daily_missions = []
		boss = null
	for m in daily_missions:
		if bool(m.get("challenge", false)) and not (m.get("options", []) as Array).is_empty():
			lines.append("Challenge, %s: %s" % [short_name(str(m.lift)), " or ".join(PackedStringArray(m.options.map(func(o): return "%s (%s)" % [str(o.get("name", o.get("title", ""))), str(o.words)])))])
	# The challenge deck (DayDeck): its cards by name and what each asks.
	var cards = daily_missions.filter(func(m): return bool(m.get("deck", false)))
	if not cards.is_empty():
		lines.append("Today's challenges: %s" % ", ".join(PackedStringArray(cards.map(func(m): return "%s (%s)" % [str(m.title), str(m.get("ask", "")).to_lower()]))))
	# The week's boss (WeeklyBoss): the parts still to break, each with what breaks it.
	if boss is Dictionary and not bool(boss.get("defeated", false)):
		var open_parts = (boss.get("parts", []) as Array).filter(func(p): return not bool(p.get("done", false)))
		if not open_parts.is_empty():
			lines.append("Weekly boss, %s: %s" % [str(boss.get("name", "")), "; ".join(PackedStringArray(open_parts.map(func(p): return "%s (%s)" % [str(p.get("name", "")), WeeklyBoss.words_for(p, wu, du)])))])
	if not plan.pt.is_empty():
		var names = []
		for r in plan.pt:
			names.append(str(r.name))
		# The day's goal in sets, up to Pt.SETS_A_DAY of each exercise.
		var goal = pt_goal(plan)
		lines.append(("PT: %d %s of %s" % [goal, _sets_word(goal), names[0]]) if names.size() == 1
			else ("PT: %d %s, up to %d of each: %s" % [goal, _sets_word(goal), Pt.SETS_A_DAY, ", ".join(PackedStringArray(names))]))
	for o in plan.others.slice(0, 1):
		var why = str(o.why)
		if str(o.discipline) == "run" and plan.get("run") != null:
			var quicker = (", or quicker than %s" % Fmt.fmt_pace(float(plan.run.paceSec), du)) if float(plan.run.paceSec) > 0.0 else ""
			if bool(plan.run.get("plan", false)):
				lines.append("%s: %s, easy" % [RacePlan.kind_name(str(plan.run.get("kind", ""))), Fmt.fmt_distance(float(plan.run.targetM), du)])
				continue
			lines.append("Running: aim for %s%s" % [Fmt.fmt_distance(float(plan.run.targetM), du), quicker])
			continue
		lines.append("%s: %s" % [TT.DISCIPLINE_META[o.discipline].name, why.left(1).to_lower() + why.substr(1)])
	if lines.is_empty():
		lines.append("No pattern for today yet: anything counts.")
	return "\n".join(PackedStringArray(lines))
