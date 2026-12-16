extends SceneTree
## Unit test for game/weekly_boss.gd: the weekly boss rebuilt (2026-12-04). Parts that break only to the training
## they name (a muscle's sets, a heavier set than ever, a rep record, beating last time, a new lift, weight moved,
## lifting days, heavy low-rep sets, sets of 15+), numbers sized from the four weeks before, parts that do not move
## while the week is trained, a boss felled and crushed, the rewards as claims, the trophies, and the weekly missions
## the boss replaces. Made-up data.
##   godot --headless --path . --script res://tests/weekly_boss_test.gd
## Prints WEEKLY BOSS: X/Y passed and exits with 1 when anything fails.

## The boss week of this test (a Monday) and its Sunday.
const WK = "2026-11-30"
const SUN = "2026-12-06"

var passed = 0
var total = 0
var _n = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


## A lift session: {name: [[reps, kg], ...]}.
func lift(date: String, exercises: Dictionary) -> Dictionary:
	_n += 1
	var exs = []
	for name in exercises:
		var sets = []
		for st in exercises[name]:
			sets.append({"reps": st[0], "weightKg": float(st[1])})
		exs.append({"name": name, "sets": sets})
	return {"id": "s%d" % _n, "discipline": "lift", "date": date, "createdAt": 1700000000000 + _n, "source": "manual", "exercises": exs}


func n_of(reps: int, kg: float, n: int) -> Array:
	var out = []
	for i in range(n):
		out.append([reps, kg])
	return out


func part_of(rec: Dictionary, kind: String):
	for p in rec.parts:
		if str(p.kind) == kind:
			return p
	return null


## Four quiet weeks before WK: one bench day a week, 3 x 5 at 60 kg.
func quiet_log() -> Array:
	var out = []
	for d in ["2026-11-03", "2026-11-10", "2026-11-17", "2026-11-24"]:
		out.append(lift(d, {"Bench Press - Barbell": n_of(5, 60, 3)}))
	return out


## A big week in WK: four days, the bench heavier and with more reps each day, ten new lifts, heavy squats, crunches
## of 20.
func big_week() -> Array:
	var out = []
	var days = ["2026-11-30", "2026-12-01", "2026-12-03", "2026-12-05"]
	for i in range(days.size()):
		out.append(lift(days[i], {
			"Bench Press - Barbell": [[3, 62.5 + 2.5 * i], [8 + i, 60]],
			"Bent Over Row - Barbell": n_of(10, 50, 4),
			"Lateral Raise - Dumbbell": n_of(12, 8, 4),
			"Rear Delt Fly - Dumbbell": n_of(12, 6, 4),
			"Bicep Curl - Dumbbell": n_of(10, 12, 4),
			"Tricep Pushdown - Cable": n_of(12, 25, 4),
			"Squat - Barbell": n_of(5, 100, 4),
			"Romanian Deadlift - Barbell": n_of(8, 80, 4),
			"Hip Thrust - Barbell": n_of(10, 80, 4),
			"Crunch": n_of(20, 0, 4),
		}))
	return out


func derive(sessions: Array, today: String, claims: Array = []) -> Dictionary:
	return Derive.derive({"sessions": sessions, "claims": claims, "body": [], "purchases": [], "weeklyGoal": 3, "today": today})


func _init() -> void:
	WeeklyBoss.start_week = WK
	WeeklyBoss.trim_from = WK

	# --- no boss before the first week ---------------------------------------------------
	var s0 = derive(quiet_log(), "2026-11-25")
	ok(WeeklyBoss.current(s0) == null, "no boss before start_week")
	ok(WeeklyBoss.wins(s0) == 0, "no wins before start")
	ok(WeeklyBoss.has_boss(WK) and not WeeklyBoss.has_boss("2026-11-23"), "has_boss by the start week")

	# --- the week's parts, from the four weeks before ------------------------------------
	var quiet = quiet_log()
	var mon = derive(quiet, WK)
	var rec = WeeklyBoss.current(mon)
	ok(rec != null, "a boss on the start Monday")
	ok(rec.parts.size() == WeeklyBoss.PARTS_A_WEEK, "four parts", rec.parts.size())
	ok(str(rec.parts[0].kind) == "muscle", "the first part is a muscle's armor", rec.parts[0])
	ok(int(rec.hp) == WeeklyBoss.PART_HP * rec.parts.size(), "HP = parts x PART_HP")
	ok(int(rec.damage) == 0 and not bool(rec.defeated), "nothing done yet")
	var kinds = rec.parts.map(func(p): return str(p.kind))
	var uniq = {}
	for k in kinds:
		uniq[k] = true
	ok(uniq.size() == kinds.size(), "no part twice", kinds)
	for k in WeeklyBoss.WEAK[str(rec.monster)]:
		ok(kinds.has(k), "the monster's weakness %s is a part" % k, kinds)
	ok(not kinds.has("climb") and not kinds.has("run"), "no climb or run part for a player who never did one", kinds)
	for p in rec.parts:
		ok(float(p.need) > 0.0, "%s asks for something" % p.kind, p.need)
		ok(float(p.crush) >= float(p.need), "%s crushes past its number" % p.kind)
		ok(str(p.words) != "", "%s says what breaks it" % p.kind)
	# sized from the quiet weeks: a little past what they did
	var vol = part_of(rec, "volume")
	if vol != null:
		ok(is_equal_approx(float(vol.need), 1000.0), "volume: 900 kg a week x 1.1, to 100", vol.need)
	var low = part_of(rec, "low")
	if low != null:
		ok(int(low.need) == 6, "low: 3 heavy sets a week -> 6", low.need)
	var days = part_of(rec, "days")
	if days != null:
		ok(int(days.need) == 2, "days: 1 a week -> 2", days.need)

	# --- the parts do not move while the week is trained ---------------------------------
	var all = quiet + big_week()
	var sun = derive(all, SUN)
	var rec2 = WeeklyBoss.current(sun)
	ok(rec2 != null and str(rec2.monster) == str(rec.monster), "the same monster all week")
	for i in range(rec.parts.size()):
		ok(str(rec2.parts[i].kind) == str(rec.parts[i].kind) and is_equal_approx(float(rec2.parts[i].need), float(rec.parts[i].need)), "part %d kept its number" % i, [rec.parts[i], rec2.parts[i]])

	# --- what each workout counted -------------------------------------------------------
	var ev = WeeklyBoss.events(all, {}, "2026-11-01", SUN)
	var first = all[4]
	var e1 = ev[str(first.id)]
	ok(e1.heavy.has("Bench Press - Barbell"), "62.5 kg is heavier than ever", e1.heavy)
	ok(e1.reps.has("Bench Press - Barbell"), "8 reps at 60 kg is a rep record (5 before)", e1.reps)
	ok(e1.beat.has("Bench Press - Barbell"), "the bench beat last time", e1.beat)
	ok(e1.new.size() == 9, "nine lifts never logged", e1.new)
	ok(int(e1.pump) == 4, "four crunch sets of 20", e1.pump)
	ok(int(e1.low) >= 5, "heavy sets of 1-6 reps: the bench's 3 and four squat sets", e1.low)
	var e2 = ev[str(all[5].id)]
	ok(e2.new.is_empty(), "the second day's lifts are not new any more", e2.new)
	ok(e2.heavy.has("Bench Press - Barbell"), "65 kg is heavier again")
	var q_ev = ev[str(quiet[1].id)]
	ok(q_ev.heavy.is_empty() and q_ev.beat.is_empty() and q_ev.reps.is_empty(), "the same 3 x 5 again is no record and no beat", q_ev)

	# --- felled, crushed, the hits --------------------------------------------------------
	ok(bool(rec2.defeated), "the big week fells it", rec2.parts.map(func(p): return [p.kind, p.have, p.need]))
	ok(int(rec2.damage) == int(rec2.hp), "all its HP gone", [rec2.damage, rec2.hp])
	ok(str(rec2.at) >= WK and str(rec2.at) <= SUN, "felled on a day of the week", rec2.at)
	ok(rec2.hits.size() == 4, "a hit row per workout", rec2.hits.size())
	ok(not rec2.hits[0].parts.is_empty(), "the first workout hit parts", rec2.hits[0])
	for p in rec2.parts:
		ok(bool(p.done), "%s broken" % p.kind, [p.have, p.need])
	ok(WeeklyBoss.wins(sun) == 1, "one win", WeeklyBoss.wins(sun))
	ok(sun.achievements.has("bounty_1"), "the Boss Hunter trophy for the first boss felled")
	ok(WeeklyBoss.chronicle(sun).size() == 1 and str(WeeklyBoss.chronicle(sun)[0].kind) == "wboss", "a story moment of its own kind")

	# A half week: some parts broken, not felled.
	var half = quiet + big_week().slice(0, 1)
	var mid = WeeklyBoss.current(derive(half, "2026-12-01"))
	ok(not bool(mid.defeated) or mid.parts.all(func(p): return bool(p.done)), "felled only when every part is broken")
	var dp = part_of(mid, "days")
	if dp != null:
		ok(not bool(dp.done), "one lifting day is not two", dp)

	# --- the rewards ---------------------------------------------------------------------
	var ms = WeeklyBoss.missions(rec2, [])
	ok(ms.size() == rec2.parts.size() + 2, "a reward per part, felled and crushed", ms.size())
	ok(str(ms[0].id) == "boss:%s:muscle" % WK, "part reward id", ms[0].id)
	ok(int(ms[0].xp) == WeeklyBoss.PART_XP and bool(ms[0].done) and not bool(ms[0].claimed), "part reward ready to claim")
	var down = ms[ms.size() - 2]
	ok(str(down.id) == "boss:%s:down" % WK and int(down.xp) == WeeklyBoss.DOWN_XP and bool(down.done), "felled reward")
	var claims = [{"id": "c1", "questId": str(down.id), "xp": int(down.xp), "claimedAt": 1800000000000, "date": SUN}]
	var ms2 = WeeklyBoss.missions(rec2, claims)
	ok(bool(ms2[ms2.size() - 2].claimed), "a claim marks it claimed")
	var paid = derive(all, SUN, claims)
	ok(int(paid.xp.hero) - int(sun.xp.hero) == WeeklyBoss.DOWN_XP, "the claim pays its XP in the replay", [paid.xp.hero, sun.xp.hero])

	# --- words in the player's units ------------------------------------------------------
	if vol != null:
		var w = WeeklyBoss.words_for(vol, "lb", "mi")
		ok(w.contains("lb"), "volume words in pounds", w)
		ok(WeeklyBoss.progress_words(vol, "lb", "mi").contains("lb"), "volume progress in pounds")
	var mp = rec2.parts[0]
	ok(WeeklyBoss.progress_words(mp, "lb", "mi").ends_with("sets"), "muscle progress in sets", WeeklyBoss.progress_words(mp, "lb", "mi"))

	# --- a climber and a runner can get those parts ----------------------------------------
	var side = quiet_log()
	_n += 1
	side.append({"id": "c%d" % _n, "discipline": "climb", "date": "2026-11-20", "createdAt": 1700000100000 + _n, "source": "manual", "climbs": [{"grade": 4, "result": "send", "count": 2}]})
	_n += 1
	side.append({"id": "r%d" % _n, "discipline": "run", "date": "2026-11-22", "createdAt": 1700000100000 + _n, "source": "manual", "distanceM": 5000.0, "durationMin": 30})
	var ev2 = WeeklyBoss.events(side, {}, "2026-11-01", WK)
	ok(WeeklyBoss._top_grade(ev2, WK) == 4, "hardest send lately: V4")
	ok(is_equal_approx(WeeklyBoss._ran(ev2, WK), 5000.0), "longest run lately: 5 km")
	ok(is_equal_approx(WeeklyBoss._need("run", {}, 1, ev2, WK), 5300.0), "a run part asks for 5% further, to 100 m", WeeklyBoss._need("run", {}, 1, ev2, WK))

	# --- the weekly missions the boss says already ----------------------------------------
	var data = {"sessions": all, "marks": {}, "settings": {}, "today": SUN}
	var wks = Missions.weekly(WK, SUN, data, sun, [])
	var ids = wks.map(func(m): return str(m.id))
	ok(not ids.has("tw:%s:record" % WK) and not ids.has("tw:%s:new" % WK), "no Record week or Explore while the boss asks for them", ids)
	WeeklyBoss.trim_from = "2099-01-05"
	var wks2 = Missions.weekly(WK, SUN, data, sun, [])
	ok(wks2.map(func(m): return str(m.id)).has("tw:%s:record" % WK), "before TRIM_FROM they are still there")

	# --- the morning message names the parts still to break ---------------------------------
	var plan = Missions.day_plan(all, SUN, {}, {})
	var txt = Missions.morning_text(plan, [], "lb", "mi", rec)
	var open_rec = rec.parts.filter(func(p): return not bool(p.done))
	if bool(rec.defeated) or open_rec.is_empty():
		ok(not txt.contains("Weekly boss"), "no boss line once it is down", txt)
	else:
		ok((txt.contains("Weekly boss, %s" % str(rec.name)) and txt.contains(str(open_rec[0].name))) == Slim.GOALS, "the morning text names the boss only while it is on the screens (Slim)", txt)
	ok(not Missions.morning_text(plan, [], "lb", "mi").contains("Weekly boss"), "no boss given: no boss line")

	print("WEEKLY BOSS: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
