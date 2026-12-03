extends RefCounted
## A superset logged as ROUNDS (2026-12-03; year data, also --fingers): two lifts linked are one card, a round under
## the other, each round the set of every lift in turn; the next set to tick is the next row (measured against the
## two full cards); ticks and "+ Round" stay under the finger; "Cards" shows the full cards and "Rounds" brings the
## card back; "Lock in" folds both lifts. Finger taps (TouchScroll), as on a phone. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0
var _finger = 40


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _win(p: Vector2) -> Vector2:
	return main.get_viewport().get_final_transform() * p


## A finger tap where the control is now (no reveal: the point is that it does not move).
func _tap_here(c: Control) -> Vector2:
	var p = c.get_global_rect().get_center()
	_finger += 1
	var d = InputEventScreenTouch.new()
	d.index = _finger
	d.pressed = true
	d.position = _win(p)
	Input.parse_input_event(d)
	await ShotHelper.wait(tree, 0.07)
	var u = InputEventScreenTouch.new()
	u.index = _finger
	u.pressed = false
	u.position = _win(p)
	Input.parse_input_event(u)
	await ShotHelper.wait(tree, 0.6)
	return p


func _tap(c: Control) -> void:
	if c == null:
		return
	ShotHelper.reveal(c)
	await ShotHelper.wait(tree, 0.4)
	await _tap_here(c)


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


func _ed():
	var f = main._screen._form if main._screen != null and main._screen.get("_form") != null else null
	return f.lift if f != null else null


func _y(meta: String, value) -> float:
	var n = _one(meta, value)
	return n.get_global_rect().get_center().y if n != null else -1.0


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	Engine.max_fps = 120
	await ShotHelper.wait(tree, 1.0)
	var ts = TouchScroll.new()
	main.add_child(ts)
	ts.only_fingers = true
	App.draft_store("lift", null)
	App.pending_workout = ["Bench Press - Barbell", "Bent Over Row - Barbell", "Squat - Barbell"]
	App.open_log("lift")
	await ShotHelper.wait(tree, 1.5)
	var ed = _ed()
	check(ed != null and ed.exercises.size() == 3, "a workout of three lifts is open")
	if ed == null:
		print("ROUNDS WALK FAILED")
		return
	# Two full cards first, to measure: from the bench's first set to the row's first set.
	ed.link_next(0)
	ed.set_cards_view(0, true)
	await ShotHelper.wait(tree, 0.8)
	var far = absf(_y("set_tick", "1:0") - _y("set_tick", "0:0"))
	check(_all("exercise_card").size() == 3 and _one("superset_view", "rounds") != null, "as cards: three cards, and the line between the two has Rounds")
	await ShotHelper.snap(tree, "rounds_0_cards")

	# --- the rounds card ----------------------------------------------------------------------------------------
	await _tap(_one("superset_view", "rounds"))
	await ShotHelper.wait(tree, 0.6)
	ed = _ed()
	var card = _one("superset_card", "A")
	check(card != null and not bool(ed.exercises[0].get("cards", false)) and _all("exercise_card").size() == 1, "Rounds: the superset is one card, the squat its own card")
	var near = absf(_y("set_tick", "1:0") - _y("set_tick", "0:0"))
	check(near > 0.0 and near < 60.0 and far > near * 4.0, "A2's first set is the very next row (%d px), not a card away (%d px)" % [int(near), int(far)])
	var order = [_y("round_row", "0:0"), _y("round_row", "1:0"), _y("round_row", "0:1"), _y("round_row", "1:1")]
	check(order[0] < order[1] and order[1] < order[2] and order[2] < order[3], "round 1: A1 then A2; round 2 under it")
	check(_all("superset_round").size() == maxi(ed.exercises[0].sets.size(), ed.exercises[1].sets.size()), "a ROUND line for every round (%d)" % _all("superset_round").size())
	check(_all("superset_member").size() == 2 and _one("superset_ref", 0) != null, "a line per lift, with last time and the aim")
	if card != null:
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "rounds_1_card")

	# --- ticking in turn --------------------------------------------------------------------------------------------
	var t = _one("set_tick", "0:0")
	ShotHelper.reveal(t)
	await ShotHelper.wait(tree, 0.4)
	var at = await _tap_here(t)
	var again = _one("set_line", "0:0")
	check(bool(_ed().exercises[0].sets[0].get("done", false)) and again != null and again.get_global_rect().has_point(at), "A1's set ticked, its line where the key was")
	t = _one("set_tick", "1:0")
	at = await _tap_here(t)
	again = _one("set_line", "1:0")
	check(bool(_ed().exercises[1].sets[0].get("done", false)) and again != null and again.get_global_rect().has_point(at), "then A2's, the next row down, without scrolling")
	var r0 = _one("superset_round", 0)
	check(r0 != null and _all("set_line").size() == 2, "round 1 done")
	await ShotHelper.snap(tree, "rounds_2_ticked")

	# --- + Round three times, under the finger -----------------------------------------------------------------------
	var n0 = _ed().exercises[0].sets.size()
	var n1 = _ed().exercises[1].sets.size()
	var add = _one("superset_add_round", "A")
	ShotHelper.reveal(add)
	await ShotHelper.wait(tree, 0.4)
	var still = true
	for k in range(3):
		add = _one("superset_add_round", "A")
		var p = await _tap_here(add)
		await ShotHelper.wait(tree, 0.3)
		var now = _one("superset_add_round", "A")
		if now == null or now.get_global_rect().get_center().distance_to(p) > 3.0:
			still = false
	ed = _ed()
	check(ed.exercises[0].sets.size() == n0 + 3 and ed.exercises[1].sets.size() == n1 + 3, "+ Round three times: three more sets of each (%d, %d)" % [ed.exercises[0].sets.size(), ed.exercises[1].sets.size()])
	check(still, "+ Round stayed under the finger every time")
	await ShotHelper.snap(tree, "rounds_3_more")

	# --- Cards and back -----------------------------------------------------------------------------------------------
	await _tap(_one("superset_view", "cards"))
	await ShotHelper.wait(tree, 0.6)
	check(_all("exercise_card").size() == 3 and bool(_ed().exercises[1].get("cards", false)), "Cards: the full cards again")
	var kept = App.draft_load("lift")
	check(kept is Dictionary and bool((kept.exercises[0] as Dictionary).get("cards", false)), "the kept draft remembers it")
	await _tap(_one("superset_view", "rounds"))
	await ShotHelper.wait(tree, 0.6)
	check(_one("superset_card", "A") != null, "and Rounds brings the card back")

	# --- Lock in ---------------------------------------------------------------------------------------------------------
	var lk = _one("superset_lock", "A")
	check(lk != null and not lk.disabled, "the superset's Lock in")
	await _tap(lk)
	await ShotHelper.wait(tree, 0.6)
	ed = _ed()
	check(ed.is_closed(0) and ed.is_closed(1) and _all("exercise_done").size() == 2 and _one("superset_card") == null, "Lock in folds both lifts into their bars")
	await ShotHelper.snap(tree, "rounds_4_locked")
	App.draft_store("lift", null)
	print("ROUNDS WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
