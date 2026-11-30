extends RefCounted
## Swapping a lift of today's plan (2026-11-29; year data, also --fingers): the Today row's Swap key, the sheet
## (the same lift on other equipment, the same muscle, a search, skip), a swap, back to the planned lift, a lift
## typed in, the swapped lift logged and ticked, a lift skipped and put back. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0

const BENCH = "Bench Press - Barbell"
const OHP = "Overhead Press - Barbell"
const PULL = "Lat Pulldown - Cable"


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			top = c
	return top


func _all(meta: String, root = null) -> Array:
	var out = []
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _one(meta: String, value = null, root = null):
	for n in _all(meta, root):
		if value == null or str(n.get_meta(meta)) == str(value):
			return n
	return null


func _home() -> void:
	App.go("home")
	await ShotHelper.wait(tree, 0.8)


func _dismiss_reels() -> void:
	for k in range(6):
		var b = null
		for i in range(40):
			await ShotHelper.wait(tree, 0.4)
			b = ShotHelper.find_button(main, "Continue")
			if b != null and not b.disabled:
				break
		if b == null:
			return
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.5)


## Opens the Swap sheet of the row of `lift` with a real click; the sheet, or null.
func _open_swap(lift: String):
	var key = _one("today_swap", lift)
	if key == null:
		return null
	ShotHelper.reveal(key)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.click(tree, key)
	await ShotHelper.wait(tree, 0.6)
	return _sheet()


func _plan_names() -> Array:
	return App.plan().lifts.map(func(l): return str(l.name))


func run(m: Node, t: SceneTree) -> void:
	main = m
	tree = t
	# The demo player trains by the weekday: take out what it did on this weekday, so the day is the prep's.
	var clean = App.saved.duplicate(true)
	var this_wd = Dates.weekday_index(App.today)
	clean.sessions = clean.sessions.filter(func(s): return Dates.weekday_index(str(s.date)) != this_wd)
	App.replace_all(clean)
	await ShotHelper.wait(tree, 0.6)
	App.update_settings({"weightUnit": "lb"})
	App.set_prep(App.today, [
		{"name": BENCH, "sets": [{"reps": 8, "weightKg": 60.0}, {"reps": 8, "weightKg": 60.0}], "ss": 0},
		{"name": OHP, "sets": [{"reps": 8, "weightKg": 30.0}], "ss": 0},
		{"name": PULL, "sets": [{"reps": 10, "weightKg": 45.0}], "ss": 0}])
	await _home()
	check(_plan_names() == [BENCH, OHP, PULL] and _all("today_swap").size() == 3, "every lift not done has a Swap key (%d)" % _all("today_swap").size())
	# (2026-11-30) The day's size: 4 sets prepped, about 15 minutes with rests.
	var mins = _one("today_minutes")
	check(mins != null and int(mins.get_meta("today_minutes")) == Prep.minutes(4) and str(mins.text).contains("~%d min" % Prep.minutes(4)), "TODAY'S WORKOUT says about how long it takes (%s)" % (str(mins.text) if mins != null else "none"))
	# A workout under way in the Log tab: its ticked sets show on the row.
	App.draft_store("lift", {"day": App.today, "wu": "lb", "date": App.today, "dh": "", "dm": "", "ds": "", "title": "", "notes": "",
		"exercises": [{"name": BENCH, "sets": [{"reps": "8", "w": "132.5", "done": true}, {"reps": "8", "w": "132.5"}]}], "climbs": [], "hangs": [], "scale": 1.0, "started": 0})
	await _home()
	var uw = _one("today_underway")
	check(uw != null and int(uw.get_meta("today_underway")) == 1 and ShotHelper.all_text(uw).contains("1/2"), "a lift with sets ticked in the workout being logged says UNDER WAY · 1/2 SETS")
	if uw != null:
		ShotHelper.reveal(uw)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "swap_0_under_way")
	App.draft_store("lift", null)
	await _home()
	check(_one("today_underway") == null, "and nothing once no workout is under way")
	var key0 = _one("today_swap", BENCH)
	if key0 != null:
		ShotHelper.reveal(key0)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "swap_1_today")

	# The sheet: the same lift on other equipment, the same muscle, the search, skip.
	var sh = await _open_swap(BENCH)
	check(sh != null and str(sh.get_meta("swap_lift_sheet", "")) == BENCH, "Swap opens a sheet for that lift")
	if sh == null:
		print("SWAP %d FAILED" % fails)
		return
	var cands = _all("swap_to", sh).map(func(n): return str(n.get_meta("swap_to")))
	var said = ShotHelper.all_text(sh)
	check(said.contains("SAME LIFT, OTHER EQUIPMENT") and said.contains("SAME MUSCLE") and cands.size() >= 3, "it offers the same lift on other equipment and other lifts for the same muscle (%s)" % str(cands))
	check(not cands.any(func(n): return [BENCH, OHP, PULL].has(n)), "never a lift already on today's list")
	check(_one("swap_search", null, sh) != null and _one("swap_skip", null, sh) != null, "a search box, and Skip it today")
	await ShotHelper.snap(tree, "swap_2_sheet")
	# Swap for a lift of the same muscle that is not a bench press.
	var pick = ""
	for n in cands:
		if str(LiftNames.split(n).move) != "Bench Press":
			pick = n
			break
	check(pick != "", "a lift of the same muscle to pick (%s)" % pick)
	var pk = _one("swap_key", pick, sh)
	if pk != null:
		ShotHelper.reveal(pk)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, pk)
		await ShotHelper.wait(tree, 0.9)
	var names = _plan_names()
	var first = App.plan().lifts[0] if not App.plan().lifts.is_empty() else {}
	check(names.size() == 3 and names[0] == pick and str(first.get("from", "")) == BENCH, "swapped: %s in the bench's place, remembering it (%s)" % [pick, str(names)])
	check(_one("today_lift", pick) != null and ShotHelper.all_text(main).contains("Instead of Bench Press"), "the row is the new lift, \"Instead of Bench Press\"")
	check(_one("today_swap", BENCH) == null and _one("today_swap", pick) != null, "and its Swap key goes with it")
	var row = _one("today_lift", pick)
	if row != null:
		ShotHelper.reveal(row)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "swap_3_swapped")

	# Back to the bench.
	sh = await _open_swap(pick)
	var back = _one("swap_back", BENCH, sh) if sh != null else null
	check(back != null, "the sheet of a swapped lift has Back to Bench Press")
	if back != null:
		await ShotHelper.click(tree, back)
		await ShotHelper.wait(tree, 0.9)
	check(_plan_names()[0] == BENCH and str(App.plan().lifts[0].get("from", "")) == "", "back: the bench again, no note")

	# A lift typed in the search.
	sh = await _open_swap(BENCH)
	var box = _one("swap_search", null, sh) if sh != null else null
	if box != null:
		box.text = "dips"
		box.text_changed.emit("dips")
		await ShotHelper.wait(tree, 0.3)
		check(not _all("swap_to", sh).filter(func(n): return str(LiftNames.split(str(n.get_meta("swap_to"))).move) == "Dip").is_empty(), "typing finds lifts in the whole library")
		await ShotHelper.snap(tree, "swap_4_search")
		var hit = null
		for n in _all("swap_key", sh):
			if str(LiftNames.split(str(n.get_meta("swap_key"))).move) == "Dip":
				hit = n
				break
		if hit != null:
			ShotHelper.reveal(hit)
			await ShotHelper.frames(tree, 3)
			await ShotHelper.click(tree, hit)
			await ShotHelper.wait(tree, 0.9)
	var dip = _plan_names()[0]
	check(str(LiftNames.split(dip).move) == "Dip" and str(App.plan().lifts[0].get("from", "")) == BENCH, "swapped for a dip from the search (%s)" % dip)

	# Logged: the swapped lift's row ticks; the bench shows as not done nowhere.
	App.commit_sessions([{"id": "swap1", "discipline": "lift", "date": App.today, "createdAt": App.now_ms(), "source": "manual",
		"exercises": [{"name": dip, "sets": [{"reps": 10, "weightKg": 0.0}, {"reps": 9, "weightKg": 0.0}]}]}], "Workout logged!")
	await _dismiss_reels()
	await _home()
	var drow = _one("today_lift", dip)
	var ticked = drow != null and ShotHelper.walk(drow).any(func(n): return n.has_meta("done_tick") and bool(n.get_meta("done_tick")))
	check(ticked and Missions.lift_done(App.plan().lifts[0], App.plan(), App.sessions(), App.today) != "", "logged: the swapped lift's row is done")
	check(Missions.day_boxes(App.plan(), App.sessions(), App.today).filter(func(b): return bool(b.done)).size() >= 1 and not Missions.day_boxes(App.plan(), App.sessions(), App.today).any(func(b): return str(b.what) == BENCH), "the day's boxes have the dip, not the bench")
	check(_one("today_swap", dip) == null, "a done row has no Swap key")
	if drow != null:
		ShotHelper.reveal(drow)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "swap_5_done")

	# Skip one, then put it back.
	sh = await _open_swap(OHP)
	var skip = _one("swap_skip", null, sh) if sh != null else null
	if skip != null:
		ShotHelper.reveal(skip)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, skip)
		await ShotHelper.wait(tree, 0.9)
	var line = _one("today_skipped", OHP)
	check(not _plan_names().has(OHP) and line != null and App.skipped_on() == [OHP], "skipped: off today's list, a SKIPPED line instead")
	check(not Missions.day_boxes(App.plan(), App.sessions(), App.today).any(func(b): return str(b.what) == OHP), "and not one of the day's boxes")
	if line != null:
		ShotHelper.reveal(line)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "swap_6_skipped")
		var put = _one("today_unskip", OHP)
		if put != null:
			await ShotHelper.click(tree, put)
			await ShotHelper.wait(tree, 0.9)
	check(_plan_names().has(OHP) and App.skipped_on().is_empty() and _one("today_skipped") == null, "put back: on the list again")

	# The prep sheet's Swap key: the same lists; the pick changes the prep being edited, saved with Save prep.
	var tomorrow = Dates.add_days(App.today, 1)
	App.set_prep(tomorrow, [
		{"name": BENCH, "sets": [{"reps": 8, "weightKg": 60.0}], "ss": 0},
		{"name": PULL, "sets": [{"reps": 10, "weightKg": 45.0}], "ss": 0}])
	PrepView.open(tomorrow)
	await ShotHelper.wait(tree, 0.7)
	var psheet = _sheet()
	var pswap = _one("prep_swap", BENCH, psheet) if psheet != null else null
	check(pswap != null, "the prep sheet has a Swap key on each lift (%d)" % _all("prep_swap", psheet).size())
	if pswap != null:
		ShotHelper.reveal(pswap)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "swap_7_prep")
		await ShotHelper.click(tree, pswap)
		await ShotHelper.wait(tree, 0.7)
		var ssheet = _sheet()
		var plist = _all("swap_to", ssheet).map(func(n): return str(n.get_meta("swap_to")))
		check(ssheet != psheet and ssheet != null and not plist.is_empty() and _one("swap_skip", null, ssheet) == null, "its list opens over the prep (no Skip there: the prep has its own cross)")
		await ShotHelper.snap(tree, "swap_8_prep_list")
		var ppick = ""
		for n in plist:
			if str(LiftNames.split(n).move) != "Bench Press":
				ppick = n
				break
		var pkey = _one("swap_key", ppick, ssheet)
		if pkey != null:
			ShotHelper.reveal(pkey)
			await ShotHelper.frames(tree, 3)
			await ShotHelper.click(tree, pkey)
			await ShotHelper.wait(tree, 0.8)
		check(PrepView._lifts.size() == 2 and str(PrepView._lifts[0].name) == ppick and str(PrepView._lifts[0].get("from", "")) == BENCH, "the prep's first lift is %s now, in the bench's place" % ppick)
		check(Prep.lifts_of(Prep.of(App.settings(), tomorrow))[0].name == BENCH, "nothing saved until Save prep")
		var psize = _one("prep_size", null, _sheet())
		var n_prep = 0
		for x in PrepView._lifts:
			n_prep += (x.sets as Array).filter(func(one): return int(one.get("reps", 0)) > 0).size()
		check(psize != null and int(psize.get_meta("prep_size")) == Prep.minutes(n_prep) and ShotHelper.all_text(psize).contains("%d sets" % n_prep), "the prep says its size: 2 lifts, %d sets, about %d min" % [n_prep, Prep.minutes(n_prep)])
		await ShotHelper.snap(tree, "swap_9_prep_swapped")
		var psave = _one("prep_save", null, _sheet())
		if psave != null:
			ShotHelper.reveal(psave)
			await ShotHelper.frames(tree, 3)
			await ShotHelper.click(tree, psave)
			await ShotHelper.wait(tree, 0.8)
		var saved_first = Prep.lifts_of(Prep.of(App.settings(), tomorrow))[0]
		check(str(saved_first.name) == ppick and str(saved_first.get("from", "")) == BENCH, "saved: tomorrow's prep has it, remembering the bench")
	App.set_prep(tomorrow, [])
	App.set_prep(App.today, [])

	# (2026-11-30) The Log tab's More sheet: beside the movement's other ways, a key to the whole swap list.
	App.pending_workout = [OHP]
	App.open_log("lift")
	await ShotHelper.wait(tree, 1.0)
	var more = _one("more_key", 0)
	if more != null:
		ShotHelper.reveal(more)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, more)
		await ShotHelper.wait(tree, 0.6)
	var msheet = _sheet()
	var mkey = _one("swap_more", null, msheet) if msheet != null else null
	check(mkey != null, "the More sheet has \"Another lift: same muscle or search\"")
	if mkey != null:
		ShotHelper.reveal(mkey)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "swap_10_more_sheet")
		await ShotHelper.click(tree, mkey)
		await ShotHelper.wait(tree, 0.7)
		var lsheet = _sheet()
		var lnames = _all("swap_to", lsheet).map(func(n): return str(n.get_meta("swap_to")))
		var lpick = ""
		for n in lnames:
			if str(LiftNames.split(n).move) != "Overhead Press":
				lpick = n
				break
		check(lsheet != null and lsheet.has_meta("swap_lift_sheet") and lpick != "", "it opens the swap lists: another lift of the same muscle (%s)" % lpick)
		var lk = _one("swap_key", lpick, lsheet)
		if lk != null:
			ShotHelper.reveal(lk)
			await ShotHelper.frames(tree, 3)
			await ShotHelper.click(tree, lk)
			await ShotHelper.wait(tree, 0.9)
		var dr = App.draft_load("lift")
		check(dr != null and str(dr.exercises[0].name) == lpick, "the workout's lift is swapped for it, in its place (%s)" % (str(dr.exercises[0].name) if dr != null else "no draft"))
		await ShotHelper.snap(tree, "swap_11_log_swapped")
	App.draft_store("lift", null)
	App.go("home")
	await ShotHelper.wait(tree, 0.5)
	print("SWAP %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
