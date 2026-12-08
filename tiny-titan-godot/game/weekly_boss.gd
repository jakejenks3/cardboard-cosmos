class_name WeeklyBoss
extends RefCounted
## THE WEEKLY BOSS, from the ground up (2026-12-04, the user: "Weekly boss things need reworked, they don't give me any
## incentive to actually look at them and see what to do to improve, I just know as my level goes up they'll go down.
## Want to have a reason to train maybe more reps or higher weight or new exercises etc to chip away at them. Reset
## them completely and start ground up"). It replaces the old bounty on the screens (Bounty still runs unseen for the
## coins and gear that are off the screens, Items.ON_SCREEN).
##
## Modelled on a Monster Hunter monster: no damage comes from XP or a level. Every Monday-week a monster turns up with
## PARTS_A_WEEK breakable PARTS (each its own PART_HP), and each part breaks only to ONE kind of training, said in
## plain words with a number to reach (KINDS):
##   muscle  "<Chest> armor": working sets of one muscle (Dose's count: a lift's own muscle a set, a muscle it also
##           works half a set). The muscle the training focus builds that was furthest short last week (Missions.
##           challenge_part), else the one trained least; its weekly least as the target, else what it usually gets
##           and a bit more.
##   heavy   "Horns": lifts with a heavier set than ever before (a weight, or a band, never reached on that lift).
##   reps    "Eyes": lifts with a rep record (more reps in a set at a weight than ever: LiftProgress.rep_records).
##   beat    "Claws": lifts that beat their last time (LiftProgress.cmp: a higher weight, or more reps at it).
##   new     "Wings": lifts never logged before (a new movement, or a new variation of one).
##   volume  "Shell": weight moved in the week (weight x reps, both dumbbells when typed per dumbbell; body weight not).
##   days    "Tail": different days with a lift workout.
##   low     "Fangs": heavy working sets of 1 to 6 reps.
##   pump    "Hide": working sets of 15 reps or more.
##   climb   "Crest": boulder sends at a grade near the hardest sent lately (only for a player who climbs).
##   run     "Heart": one run at least this far (only for a player who runs).
## The first part is always the muscle; the monster's own two weaknesses (WEAK) come next when the log allows them,
## and one more by the week's seed (a climb or a run part only for a player who did one in SIDE_DAYS). Every number to
## reach is sized from the player's own four weeks before (LOOKBACK): a little more than usual, so a normal week
## chips at it and a week trained with the parts in mind breaks it. The parts are decided from the log BEFORE the
## week: they do not move while it is trained.
##
## The monster falls when every part is broken; CRUSHED when every part reaches CRUSH times its number. Rewards are
## claimed (Missions' claims, so the replay pays them): PART_XP a part broken, DOWN_XP the monster felled, CRUSH_XP
## crushed (`missions`). Trophies "bounty_*" count the monsters felled from START on (wins, crushes, best streak:
## `settle`, called at the end of Derive; the weeks before START have no boss, so the old bounties are gone).
##
## A record (`week`): {week, monster, name, epithet, parts: [Part], hp, damage, defeated, crushed, at, sessionId,
## hits: [{sessionId, date, parts: {part id: amount}}]}. Part: {id, kind, name, icon, words (what breaks it), need,
## have, done, crush (the number that crushes it), part (a muscle, for "muscle"), unit ("sets" | "lifts" | "kg" |
## "days" | "sends" | "m")}.
## Pure: no autoload, no screen.

## The first Monday with a boss (the week the bosses were rebuilt). `start_week` is START unless a test sets it.
const START = "2026-11-30"
static var start_week: String = START

## From this Monday on the weekly missions that ask what a boss part asks (Record week, Explore, a muscle's week)
## are left out (Missions.weekly): the boss says it. `trim_from` is TRIM_FROM unless a test sets it.
const TRIM_FROM = "2026-12-07"
static var trim_from: String = TRIM_FROM


static func trims(wk: String) -> bool:
	return trim_from == "" or wk >= trim_from


const PARTS_A_WEEK = 4
const PART_HP = 25
const LOOKBACK = 4
## A climb or a run this many days before the week: a part of that kind can come.
const SIDE_DAYS = 28
## Every part at this many times its number: crushed.
const CRUSH = 1.5
const PART_XP = 100
const DOWN_XP = 400
const CRUSH_XP = 200
## A heavier weight than ever counts from this much more (a weight typed in pounds comes back a few grams off).
const SAME_KG = 0.02
## A working set is at least this share of the exercise's top weight that day.
const WORKING = 0.8

## kind: [part name, icon, the words of what breaks it ("%d" = the number)]
const KINDS = {
	"muscle": ["Armor", "shield", "%d working sets of %s"],
	"heavy": ["Horns", "arrow_up", "A heavier set than ever, on %d lift%s"],
	"reps": ["Eyes", "plus", "A rep record on %d lift%s (more reps at a weight than ever)"],
	"beat": ["Claws", "sword", "Beat your last time on %d lift%s"],
	"new": ["Wings", "sparkle", "%d lift%s you have never logged (a new movement or variation)"],
	"volume": ["Shell", "scale", "Move %s in the week"],
	"days": ["Tail", "calendar", "Lift on %d different days"],
	"low": ["Fangs", "bolt", "%d heavy sets of 1 to 6 reps"],
	"pump": ["Hide", "wave", "%d sets of 15 reps or more"],
	"climb": ["Crest", "climb", "%d send%s of V%d or harder"],
	"run": ["Heart", "run", "One run of %s or more"],
}
const POOL = ["heavy", "reps", "beat", "new", "volume", "days", "low", "pump"]

## The monsters (their looks are Bounty's: BossSprites) and the two kinds of training each is weak to.
const WEAK = {
	"wk_mimic": ["new", "beat"], "wk_bat": ["days", "pump"], "wk_eye": ["reps", "pump"], "wk_goblin": ["volume", "heavy"],
	"wk_wraith": ["days", "new"], "wk_slime": ["pump", "volume"], "wk_clock": ["days", "beat"], "wk_golem": ["heavy", "low"],
	"wk_wyrm": ["volume", "beat"], "wk_laundry": ["volume", "pump"], "wk_wheel": ["reps", "low"], "wk_shade": ["beat", "reps"],
	"wk_ogre": ["heavy", "volume"], "wk_wisp": ["days", "new"], "wk_blob": ["pump", "reps"], "wk_imp": ["new", "beat"],
	"wk_couch_mimic": ["low", "heavy"], "wk_sock_bat": ["new", "reps"],
}
## Muscles the muscle part may name without a training focus (the ones a lifter builds), in this order.
const MUSCLES = ["chest", "back", "side_delts", "rear_delts", "biceps", "triceps", "quads", "hamstrings", "glutes", "core"]


## The week's monster: seeded by the week, never the same two weeks running.
static func monster_for(wk: String) -> Dictionary:
	var n = Bounty.MONSTERS.size()
	var i = Rng.hash_string("boss:" + wk) % n
	if i == Rng.hash_string("boss:" + Dates.add_weeks(wk, -1)) % n:
		i = (i + 1) % n
	return Bounty.MONSTERS[i]


## Does `wk` have a boss?
static func has_boss(wk: String) -> bool:
	return wk >= start_week


# ---------------------------------------------------------------------------
# What each workout did (one pass over the log)
# ---------------------------------------------------------------------------

## {session id: Ev} for every session dated `from` or later (and up to `to`), worked out in one pass over the whole
## log (a lift's history is everything before it). Ev: {date, lift (strength work), heavy, reps, beat, new (lists of
## lift names), kg, low, pump (sets), sends ({V grade: sends}), runM}.
static func events(sessions: Array, marks: Dictionary, from: String, to: String) -> Dictionary:
	var order = sessions.filter(func(s): return str(s.get("date", "")) <= to)
	TTUtil.stable_sort(order, func(a, b): return str(a.date) < str(b.date) or (str(a.date) == str(b.date) and float(a.get("createdAt", 0)) < float(b.get("createdAt", 0))))
	var hist = {}
	var known = {}
	var any_lift = false
	var out = {}
	for s in order:
		var d = str(s.get("date", ""))
		var disc = str(s.get("discipline", ""))
		var keep = d >= from
		var ev = {"date": d, "lift": false, "heavy": [], "reps": [], "beat": [], "new": [], "kg": 0.0, "low": 0, "pump": 0, "sends": {}, "runM": 0.0}
		if disc == "lift":
			for ex in s.get("exercises", []):
				var nm = str(ex.get("name", ""))
				var k = Xp.normalize_exercise(nm)
				var real = LiftTrend.real_sets(ex.get("sets", []))
				if real.is_empty():
					continue
				var mobility = Dosage.is_mobility(ex, marks)
				var before = hist.get(k, [])
				if keep and not mobility:
					ev.lift = true
					if any_lift and not known.has(k):
						ev.new.append(nm)
					if not before.is_empty():
						if _heavier(real, before):
							ev.heavy.append(nm)
						if not LiftProgress.rep_records(real, before).is_empty():
							ev.reps.append(nm)
						var prev = _prev_day(before, d)
						if prev != null and LiftProgress.cmp(LiftProgress.key(real), LiftProgress.key(prev)) > 0:
							ev.beat.append(nm)
					var top = 0.0
					for one in real:
						top = maxf(top, float(one.get("weightKg", 0.0)))
					var pairs = Pairs.n_ex(ex)
					for one in real:
						var w = float(one.get("weightKg", 0.0))
						var r = int(one.get("reps", 0))
						ev.kg += w * float(r) * float(pairs)
						if LiftTrend.is_hold(one):
							continue
						var working = w >= top * WORKING - 0.0001
						if w > 0.0 and working and r >= 1 and r <= 6:
							ev.low += 1
						if r >= 15 and working:
							ev.pump += 1
				known[k] = true
				if not mobility:
					any_lift = true
				if not hist.has(k):
					hist[k] = []
				hist[k].append({"date": d, "sets": real})
		elif disc == "climb" and keep:
			for c in s.get("climbs", []):
				if str(c.get("result", "")) == "attempt" or Xp.is_route(c):
					continue
				var g = int(c.get("grade", 0))
				ev.sends[g] = int(ev.sends.get(g, 0)) + maxi(0, int(c.get("count", 0)))
		elif disc == "run" and keep:
			ev.runM = float(s.get("distanceM", 0.0))
		if keep:
			out[str(s.get("id", ""))] = ev
	return out


## Did `real` lift a heavier weight (or a heavier band) than every day in `before`?
static func _heavier(real: Array, before: Array) -> bool:
	var mode = LiftProgress.mode_of_sets(real)
	if mode != "kg" and mode != "band":
		return false
	var best = 0.0
	for h in before:
		for one in h.sets:
			best = maxf(best, LiftProgress._rung_of(one, mode))
	if best <= 0.0:
		return false
	for one in real:
		if LiftProgress._rung_of(one, mode) > best + (SAME_KG if mode == "kg" else 0.0001):
			return true
	return false


## The sets of the last day before `d` in a lift's history (oldest first), or null.
static func _prev_day(before: Array, d: String):
	var at = ""
	for h in before:
		if str(h.date) < d and str(h.date) > at:
			at = str(h.date)
	if at == "":
		return null
	var sets = []
	for h in before:
		if str(h.date) == at:
			sets.append_array(h.sets)
	return sets


# ---------------------------------------------------------------------------
# A week
# ---------------------------------------------------------------------------

## The sessions of the Monday-week `wk`, oldest first, up to `to`.
static func _of_week(sessions: Array, wk: String, to: String) -> Array:
	var end = Dates.add_days(wk, 6)
	var out = sessions.filter(func(s): return str(s.get("date", "")) >= wk and str(s.get("date", "")) <= end and str(s.get("date", "")) <= to)
	TTUtil.stable_sort(out, func(a, b): return str(a.date) < str(b.date) or (str(a.date) == str(b.date) and float(a.get("createdAt", 0)) < float(b.get("createdAt", 0))))
	return out


## What a week's sessions add up to, per kind ({kind: number}; "muscle" is {part: sets}).
static func _tally(week_sessions: Array, ev: Dictionary, marks: Dictionary, settings: Dictionary, wk: String, climb_at: int) -> Dictionary:
	var t = {"heavy": 0, "reps": 0, "beat": 0, "new": 0, "volume": 0.0, "days": 0, "low": 0, "pump": 0, "climb": 0, "run": 0.0}
	var days = {}
	var seen_new = {}
	for s in week_sessions:
		var e = ev.get(str(s.get("id", "")))
		if e == null:
			continue
		t.heavy += e.heavy.size()
		t.reps += e.reps.size()
		t.beat += e.beat.size()
		for nm in e.new:
			seen_new[Xp.normalize_exercise(nm)] = true
		t.volume += float(e.kg)
		t.low += int(e.low)
		t.pump += int(e.pump)
		if bool(e.lift):
			days[str(e.date)] = true
		for g in e.sends:
			if int(g) >= climb_at:
				t.climb += int(e.sends[g])
		t.run = maxf(float(t.run), float(e.runM))
	t.new = seen_new.size()
	t.days = days.size()
	var w = Dose.window(week_sessions, marks, settings, Dates.add_days(wk, 6), 7)
	var m = {}
	for p in w.parts:
		m[p] = float(w.parts[p].direct) + float(w.parts[p].indirect)
	t["muscle"] = m
	return t


## The hardest boulder grade sent in the SIDE_DAYS before `wk` (-1 when none).
static func _top_grade(ev: Dictionary, wk: String) -> int:
	var from = Dates.add_days(wk, -SIDE_DAYS)
	var top = -1
	for id in ev:
		var e = ev[id]
		if str(e.date) >= from and str(e.date) < wk:
			for g in e.sends:
				if int(e.sends[g]) > 0:
					top = maxi(top, int(g))
	return top


static func _ran(ev: Dictionary, wk: String) -> float:
	var from = Dates.add_days(wk, -SIDE_DAYS)
	var best = 0.0
	for id in ev:
		var e = ev[id]
		if str(e.date) >= from and str(e.date) < wk:
			best = maxf(best, float(e.runM))
	return best


## A week's boss: its monster, its parts (what breaks each, how far along), the damage and the hits of each session.
## `ev` from `events` (from at least LOOKBACK weeks before `wk`). `to`: the last day counted (today).
static func week(wk: String, sessions: Array, marks: Dictionary, settings: Dictionary, ev: Dictionary, to: String) -> Dictionary:
	var mon = monster_for(wk)
	# The weeks before: what the player usually does (only weeks with a session count).
	var avg = {"heavy": 0.0, "reps": 0.0, "beat": 0.0, "new": 0.0, "volume": 0.0, "days": 0.0, "low": 0.0, "pump": 0.0}
	var mus = {}
	var n = 0
	var top_g = _top_grade(ev, wk)
	for i in range(1, LOOKBACK + 1):
		var w0 = Dates.add_weeks(wk, -i)
		var ws = _of_week(sessions, w0, Dates.add_days(wk, -1))
		if ws.is_empty():
			continue
		n += 1
		var t = _tally(ws, ev, marks, settings, w0, 999)
		for k in avg:
			avg[k] = float(avg[k]) + float(t[k])
		for p in t.muscle:
			mus[p] = float(mus.get(p, 0.0)) + float(t.muscle[p])
	if n > 0:
		for k in avg:
			avg[k] = float(avg[k]) / float(n)
		for p in mus:
			mus[p] = float(mus[p]) / float(n)
	var parts = []
	# 1. the muscle
	var part = Missions.challenge_part(sessions.filter(func(s): return str(s.get("date", "")) < wk), marks, settings, wk)
	if part == "":
		var low_v = INF
		for p in MUSCLES:
			if float(mus.get(p, 0.0)) <= 0.0 and n > 0:
				continue
			if float(mus.get(p, 0.0)) < low_v:
				low_v = float(mus.get(p, 0.0))
				part = p
		if part == "":
			part = "chest"
	var plan = Dose.plan_of(settings)
	var t_min = plan.targets.get(part) if plan != null else null
	var m_need = int(t_min[0]) if t_min != null and int(t_min[0]) > 0 else clampi(int(round(float(mus.get(part, 0.0)) * 1.2)) + 2, 6, 20)
	parts.append({"kind": "muscle", "part": part, "need": m_need})
	# 2-3. the monster's weaknesses, 4. one more by the seed
	var ok = func(k: String) -> bool:
		if k == "volume":
			return float(avg.volume) > 0.0
		if k == "climb":
			return top_g >= 0
		if k == "run":
			return _ran(ev, wk) > 0.0
		return true
	var kinds = []
	for k in WEAK.get(str(mon.id), []):
		if ok.call(str(k)) and not kinds.has(k):
			kinds.append(str(k))
	var pool = POOL.duplicate()
	if top_g >= 0:
		pool.append("climb")
	if _ran(ev, wk) > 0.0:
		pool.append("run")
	var seed = Rng.hash_string("boss-part:" + wk)
	var guard = 0
	while kinds.size() < PARTS_A_WEEK - 1 and guard < 40:
		var k = str(pool[(seed + guard * 7) % pool.size()])
		guard += 1
		if not kinds.has(k) and ok.call(k):
			kinds.append(k)
	for k in kinds:
		parts.append({"kind": k, "need": _need(k, avg, n, ev, wk)})
	# What the week did, and each session's hits.
	var climb_at = maxi(0, top_g - 1)
	var ws_now = _of_week(sessions, wk, to)
	var tally = _tally(ws_now, ev, marks, settings, wk, climb_at)
	var out_parts = []
	for p in parts:
		out_parts.append(_part(p, tally, climb_at))
	var hits = []
	var running = []
	var at = null
	var sid = null
	var crush_at = null
	for s in ws_now:
		running.append(s)
		var t2 = _tally(running, ev, marks, settings, wk, climb_at)
		var hit = {}
		for i in range(out_parts.size()):
			var before_have = 0.0 if hits.is_empty() else float(hits[hits.size() - 1].have[i])
			var have = float(_have(out_parts[i], t2))
			if have > before_have + 0.0001:
				hit[str(out_parts[i].id)] = have - before_have
		var haves = []
		for i in range(out_parts.size()):
			haves.append(float(_have(out_parts[i], t2)))
		hits.append({"sessionId": str(s.get("id", "")), "date": str(s.get("date", "")), "parts": hit, "have": haves})
		if at == null and _all_done(out_parts, haves, false):
			at = str(s.get("date", ""))
			sid = str(s.get("id", ""))
		if crush_at == null and _all_done(out_parts, haves, true):
			crush_at = str(s.get("date", ""))
	var dmg = 0.0
	for p in out_parts:
		dmg += minf(1.0, float(p.have) / maxf(1.0, float(p.need))) * float(PART_HP)
	return {"week": wk, "monster": str(mon.id), "name": str(mon.name), "epithet": str(mon.epithet), "parts": out_parts,
		"hp": PART_HP * out_parts.size(), "damage": int(round(dmg)), "defeated": at != null, "crushed": crush_at != null,
		"at": at, "sessionId": sid, "crushAt": crush_at, "hits": hits, "climbAt": climb_at}


static func _all_done(parts: Array, haves: Array, crush: bool) -> bool:
	for i in range(parts.size()):
		if float(haves[i]) < float(parts[i].crush if crush else parts[i].need) - 0.0001:
			return false
	return true


## The number a part of `kind` asks for, from the weeks before (`avg` per week over `n` weeks with a session).
static func _need(kind: String, avg: Dictionary, n: int, ev: Dictionary, wk: String) -> float:
	match kind:
		"heavy":
			return float(clampi(int(round(float(avg.heavy))) + 1, 2, 4))
		"reps":
			return float(clampi(int(round(float(avg.reps))) + 2, 2, 6))
		"beat":
			return float(clampi(int(round(float(avg.beat))) + 2, 3, 12))
		"new":
			return 2.0 if float(avg.new) >= 1.5 else 1.0
		"volume":
			# a little more than usual, to a round number (the screens say it in the player's unit)
			return float(snappedf(float(avg.volume) * 1.1, 100.0))
		"days":
			return float(clampi(int(round(float(avg.days))) + 1, 2, 6))
		"low":
			return float(clampi(int(round(float(avg.low) * 1.25)) + 2, 3, 15))
		"pump":
			return float(clampi(int(round(float(avg.pump) * 1.25)) + 2, 3, 15))
		"climb":
			return 3.0
		"run":
			return float(snappedf(_ran(ev, wk) * 1.05, 100.0))
	return 1.0


## A part as the screens show it, with how far the week has got.
static func _part(p: Dictionary, tally: Dictionary, climb_at: int) -> Dictionary:
	var k = str(p.kind)
	var row = KINDS[k]
	var need = float(p.need)
	var out = {"id": k if k != "muscle" else "muscle", "kind": k, "name": str(row[0]), "icon": str(row[1]), "need": need,
		"part": str(p.get("part", "")), "unit": _unit(k)}
	if k == "muscle":
		out.name = "%s armor" % Dose.part_name(str(p.part))
	out["crush"] = ceilf(need * CRUSH) if k != "volume" and k != "run" else snappedf(need * CRUSH, 100.0)
	out["have"] = float(_have(out, tally))
	out["done"] = float(out.have) >= need - 0.0001
	out["words"] = _words(k, need, str(p.get("part", "")), climb_at)
	return out


static func _unit(kind: String) -> String:
	match kind:
		"muscle", "low", "pump":
			return "sets"
		"volume":
			return "kg"
		"days":
			return "days"
		"climb":
			return "sends"
		"run":
			return "m"
	return "lifts"


static func _have(p: Dictionary, tally: Dictionary) -> float:
	if str(p.kind) == "muscle":
		return float(tally.muscle.get(str(p.part), 0.0))
	return float(tally.get(str(p.kind), 0.0))


## What breaks a part, in words. Weights and distances are said by the screens (`words_for`), in the player's units.
static func _words(kind: String, need: float, part: String, climb_at: int) -> String:
	var row = KINDS[kind]
	var n = int(need)
	match kind:
		"muscle":
			return row[2] % [n, Dose.part_name(part).to_lower()]
		"days", "low", "pump":
			return row[2] % n
		"climb":
			return row[2] % [n, "" if n == 1 else "s", climb_at]
		"volume", "run":
			return row[2] % "%s"
	return row[2] % [n, "" if n == 1 else "s"]


## A part's words with its weight or distance in the player's units.
static func words_for(p: Dictionary, wu: String, du: String) -> String:
	match str(p.kind):
		"volume":
			return str(p.words) % Fmt.fmt_big_kg(float(p.need), wu)
		"run":
			return str(p.words) % Fmt.fmt_distance(float(p.need), du)
	return str(p.words)


## How far a part is, in its unit: "10 / 12 sets", "1 / 2 lifts", "18,400 / 25,000 lb", "3.1 / 4.0 mi".
static func progress_words(p: Dictionary, wu: String, du: String) -> String:
	match str(p.kind):
		"volume":
			return "%s / %s" % [Fmt.fmt_big_kg(float(p.have), wu), Fmt.fmt_big_kg(float(p.need), wu)]
		"run":
			return "%s / %s" % [Fmt.fmt_distance(float(p.have), du), Fmt.fmt_distance(float(p.need), du)]
		"muscle":
			return "%s / %d sets" % [TTUtil.num_str(snappedf(float(p.have), 0.5)), int(p.need)]
	return "%d / %d %s" % [int(p.have), int(p.need), str(p.unit).trim_suffix("s") if int(p.need) == 1 else str(p.unit)]


# ---------------------------------------------------------------------------
# Every week, and the rewards
# ---------------------------------------------------------------------------

## Work out every boss from `start_week` to this week and store them in `s.boss`:
## {wins, crushes, streak, bestStreak, history: [record] oldest first, current: this week's record}. After each win
## the state is settled, so trophies that ask for bosses felled unlock on the day of the win (Derive._settle).
## `input`: Derive's (sessions, today; settings and pt when App passes them).
static func settle(s: Dictionary, input: Dictionary) -> void:
	var sessions = TTUtil.get_or(input, "sessions", [])
	var today = str(input.today)
	var marks = TTUtil.get_or(input, "pt", {})
	var settings = TTUtil.get_or(input, "settings", {})
	var out = {"wins": 0, "crushes": 0, "streak": 0, "bestStreak": 0, "history": [], "current": null}
	s["boss"] = out
	var now_wk = Dates.week_key(today)
	if not has_boss(now_wk):
		return
	var ev = events(sessions, marks, Dates.add_weeks(start_week, -LOOKBACK), today)
	var wk = start_week
	var streak = 0
	var guard = 0
	while wk <= now_wk and guard < 600:
		guard += 1
		var rec = week(wk, sessions, marks, settings, ev, today)
		if bool(rec.defeated):
			streak += 1
			out.wins += 1
			if bool(rec.crushed):
				out.crushes += 1
			out.bestStreak = maxi(int(out.bestStreak), streak)
			out.streak = streak
			Derive._settle(s, rec.at, rec.sessionId)
		elif wk < now_wk:
			streak = 0
			out.streak = 0
		out.history.append(rec)
		if wk == now_wk:
			out.current = rec
		wk = Dates.add_weeks(wk, 1)


static func of(s: Dictionary):
	return s.get("boss")


static func current(s: Dictionary):
	var b = s.get("boss")
	return b.current if b is Dictionary else null


static func wins(s: Dictionary) -> int:
	var b = s.get("boss")
	return int(b.wins) if b is Dictionary else 0


static func crushes(s: Dictionary) -> int:
	var b = s.get("boss")
	return int(b.crushes) if b is Dictionary else 0


static func best_streak(s: Dictionary) -> int:
	var b = s.get("boss")
	return int(b.bestStreak) if b is Dictionary else 0


## The record of week `wk`, or null.
static func record(s: Dictionary, wk: String):
	var b = s.get("boss")
	if not (b is Dictionary):
		return null
	for r in b.history:
		if str(r.week) == wk:
			return r
	return null


## Days left to fell this week's boss, today included (1 on a Sunday).
static func days_left(today: String) -> int:
	return 7 - Dates.weekday_index(today)


## A week's rewards as claimable missions (the Quests shape): a part broken (PART_XP each), the monster felled
## (DOWN_XP), crushed (CRUSH_XP). Ids "boss:<week>:<part id>", "boss:<week>:down", "boss:<week>:crush".
static func missions(rec, claims: Array) -> Array:
	var out = []
	if rec == null:
		return out
	var wk = str(rec.week)
	for p in rec.parts:
		out.append(Missions._mission("boss:%s:%s" % [wk, str(p.id)], "boss", wk, "%s broken" % str(p.name), str(p.words), str(p.icon), null,
			1, 1 if bool(p.done) else 0, "", PART_XP, claims, {"boss": true, "part": str(p.id)}))
	out.append(Missions._mission("boss:%s:down" % wk, "boss", wk, "%s felled" % str(rec.name), "Break every part of %s." % str(rec.name), "skull", null,
		1, 1 if bool(rec.defeated) else 0, "", DOWN_XP, claims, {"boss": true, "part": "down"}))
	out.append(Missions._mission("boss:%s:crush" % wk, "boss", wk, "%s crushed" % str(rec.name), "Every part to %s times its number." % TTUtil.num_str(CRUSH), "flame", null,
		1, 1 if bool(rec.crushed) else 0, "", CRUSH_XP, claims, {"boss": true, "part": "crush"}))
	return out


## Bosses felled, as story moments for the Journey page.
static func chronicle(s: Dictionary) -> Array:
	var out = []
	var b = s.get("boss")
	if not (b is Dictionary):
		return out
	for r in b.history:
		if not bool(r.defeated):
			continue
		out.append({"date": r.at, "kind": "wboss", "icon": "skull", "title": ("Crushed " if bool(r.crushed) else "Felled ") + str(r.name),
			"detail": "%s Weekly boss: every part broken." % str(r.epithet), "ref": str(r.week)})
	return out
