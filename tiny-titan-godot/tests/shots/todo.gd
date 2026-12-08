extends RefCounted
## The to-do list (run with the "year" data): the card on the Hero tab, its
## sheet, adding several items without the Add key moving, ticking one without
## the rows moving, the card showing the open ones and the one ticked today,
## clearing the done ones, taking one off, a long list that scrolls, and the
## order: a row dragged by its grip with the mouse and with a finger (the rows
## step aside, the row lands where it was let go, nothing is ticked, the card
## follows), a tap on a grip, and a drag held at the sheet's bottom edge that
## scrolls it. None of it earns anything but the two ticks. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0
var _finger = 70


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


func _close_sheets() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()
	await ShotHelper.wait(tree, 0.4)


func _find(meta: String, root = null):
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta):
			return n
	return null


func _all(meta: String, root) -> Array:
	return ShotHelper.walk(root).filter(func(n): return n.has_meta(meta))


func _row(root, id: String):
	for n in _all("todo_row", root):
		if str(n.get_meta("todo_row")) == id:
			return n
	return null


## Type an item into the sheet's box and press Add. Returns where the Add key
## was on the screen before and after ([y before, y after]).
func _add(text: String) -> Array:
	var sh = _sheet()
	var input = _find("todo_input", sh)
	var key = _find("todo_add", sh)
	var y0 = key.global_position.y
	ShotHelper.type_into(input, text)
	await ShotHelper.frames(tree, 2)
	await ShotHelper.click(tree, key)
	await ShotHelper.wait(tree, 0.35)
	var key2 = _find("todo_add", _sheet())
	return [y0, key2.global_position.y]


func _win(p: Vector2) -> Vector2:
	return main.get_viewport().get_final_transform() * p


func _mouse(pos: Vector2, button = null, rel: Vector2 = Vector2.ZERO, held: bool = false) -> void:
	var ev
	if button == null:
		ev = InputEventMouseMotion.new()
		ev.relative = rel
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	else:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = bool(button)
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if bool(button) else 0
	ev.position = pos
	ev.global_position = pos
	tree.root.push_input(ev)
	await tree.process_frame


func _grip(text: String):
	var sh = _sheet()
	for t in App.todos():
		if str(t.text) == text:
			for g in _all("todo_grip", sh):
				if str(g.get_meta("todo_grip")) == str(t.id):
					return g
	return null


func _names() -> Array:
	return App.todos().map(func(t): return str(t.text))


## A mouse drag of `by` from the middle of `c`, in steps; with `snap`, a picture is taken while it is still held.
## Returns where the pointer was let go.
func _mouse_drag(c: Control, by: Vector2, snap: String = "") -> Vector2:
	var p = c.get_global_rect().get_center()
	await _mouse(p)
	await _mouse(p, true)
	var steps = 10
	for k in range(steps):
		var d = by / float(steps)
		p += d
		await _mouse(p, null, d, true)
		await ShotHelper.wait(tree, 0.02)
	if snap != "":
		await ShotHelper.frames(tree, 3)
		check(c.get_parent() != null and c.row.z_index > 0, "while it is dragged the row is lifted over the others")
		await ShotHelper.snap(tree, snap)
	await _mouse(p, false)
	await ShotHelper.wait(tree, 0.5)
	return p


## A finger on `c`, moved by `by` in steps, held `hold` seconds, then lifted. Returns where it was lifted.
func _finger_drag(c: Control, by: Vector2, hold: float = 0.0) -> Vector2:
	var p = c.get_global_rect().get_center()
	_finger += 1
	var d0 = InputEventScreenTouch.new()
	d0.index = _finger
	d0.pressed = true
	d0.position = _win(p)
	Input.parse_input_event(d0)
	await ShotHelper.wait(tree, 0.05)
	var steps = 12
	for k in range(steps):
		var d = by / float(steps)
		p += d
		var mv = InputEventScreenDrag.new()
		mv.index = _finger
		mv.position = _win(p)
		mv.relative = d
		Input.parse_input_event(mv)
		await ShotHelper.wait(tree, 0.02)
	if hold > 0.0:
		await ShotHelper.wait(tree, hold)
	var u = InputEventScreenTouch.new()
	u.index = _finger
	u.pressed = false
	u.position = _win(p)
	Input.parse_input_event(u)
	await ShotHelper.wait(tree, 0.5)
	return p


func _ftap(c: Control) -> void:
	var p = c.get_global_rect().get_center()
	_finger += 1
	for down in [true, false]:
		var ev = InputEventScreenTouch.new()
		ev.index = _finger
		ev.pressed = down
		ev.position = _win(p)
		Input.parse_input_event(ev)
		await ShotHelper.wait(tree, 0.07)
	await ShotHelper.wait(tree, 0.5)


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	App.go("home")
	await ShotHelper.wait(tree, 0.8)
	var xp0 = int(App.state.xp.hero)
	var sessions0 = App.sessions().size()

	# --- the card, empty ------------------------------------------------------------------
	var card = _find("todo_card")
	check(card != null and ShotHelper.all_text(card).contains("Nothing on your list") and App.todos().is_empty(), "a To do card on the Hero tab, empty to start with")
	if card != null:
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "todo_1_card_empty")

	# --- the sheet: add three, the Add key stays put ---------------------------------------
	var plus = _find("todo_plus")
	check(plus != null, "a plus key on the card")
	if plus != null:
		await ShotHelper.click(tree, plus)
		await ShotHelper.wait(tree, 0.7)
	check(_sheet() != null and _find("todo_input", _sheet()) != null and _find("todo_add", _sheet()) != null, "it opens the list with a box to type in and an Add key")
	var moves = []
	for text in ["Buy chalk", "Email the landlord about the heating", "Book the dentist"]:
		var ys = await _add(text)
		moves.append(absf(float(ys[1]) - float(ys[0])))
	check(App.todos().size() == 3 and App.todos().map(func(t): return str(t.text)) == ["Buy chalk", "Email the landlord about the heating", "Book the dentist"], "three items added, in the order typed")
	check(moves.all(func(m): return float(m) < 1.5), "the Add key did not move while they were added (%s px)" % str(moves))
	check(str(_find("todo_input", _sheet()).text) == "", "the box is empty again for the next one")
	await ShotHelper.snap(tree, "todo_2_sheet_three")

	# --- tick one: it stays where it is, and so do the others --------------------------------
	var ids = App.todos().map(func(t): return str(t.id))
	var y_first = _row(_sheet(), ids[0]).global_position.y
	var y_third = _row(_sheet(), ids[2]).global_position.y
	await ShotHelper.click(tree, _row(_sheet(), ids[1]))
	await ShotHelper.wait(tree, 0.35)
	check(bool(App.todos()[1].done) and str(App.todos()[1].doneOn) == App.today and App.todos().map(func(t): return str(t.id)) == ids, "a tap ticks the item off; the list keeps its order")
	check(absf(_row(_sheet(), ids[0]).global_position.y - y_first) < 1.5 and absf(_row(_sheet(), ids[2]).global_position.y - y_third) < 1.5, "no row moved when it was ticked")
	check(ShotHelper.all_text(_sheet()).contains("2 open · 1 done"), "the sheet counts them: 2 open, 1 done")
	# The tick paid its small bonus, once, as a claim; the sheet says how many are left today.
	var bonus_claims = App.saved.claims.filter(func(c): return str(c.get("questId", "")) == "todo:" + ids[1])
	check(int(App.state.xp.hero) == xp0 + Todos.BONUS_XP and bonus_claims.size() == 1 and int(bonus_claims[0].xp) == Todos.BONUS_XP, "the tick paid +%d XP, as a claim" % Todos.BONUS_XP)
	var chips = {}
	for id in ids:
		for n in ShotHelper.walk(_row(_sheet(), id)):
			if n.has_meta("todo_bonus"):
				chips[id] = str(n.get_meta("todo_bonus"))
	check(chips.get(ids[1], "") == "earned" and chips.get(ids[0], "") == "open" and chips.get(ids[2], "") == "open" and ShotHelper.all_text(_sheet()).contains("+%d XP for each one ticked off · %d of %d left today" % [Todos.BONUS_XP, Todos.BONUS_A_DAY - 1, Todos.BONUS_A_DAY]), "its row shows the bonus as earned, the open ones as still to be had, and the sheet counts what is left today (%s)" % str(chips))
	await ShotHelper.snap(tree, "todo_3_sheet_ticked")
	await _close_sheets()

	# --- the card: the open ones and the one ticked today -------------------------------------
	App.go("home")
	await ShotHelper.wait(tree, 0.6)
	card = _find("todo_card")
	var card_rows = _all("todo_row", card) if card != null else []
	check(card_rows.size() == 3 and ShotHelper.all_text(card).contains("2 open") and ShotHelper.all_text(card).contains("Buy chalk"), "the card lists them, the one ticked today still in its place (%d rows)" % card_rows.size())
	if card != null:
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "todo_4_card")
		# Tick the first one right on the card.
		await ShotHelper.click(tree, _row(card, ids[0]))
		await ShotHelper.wait(tree, 0.5)
	card = _find("todo_card")
	check(bool(App.todos()[0].done) and card != null and _all("todo_row", card).size() == 3 and ShotHelper.all_text(card).contains("1 open"), "ticked on the card: done, and its row stays until tomorrow")
	check(int(App.state.xp.hero) == xp0 + 2 * Todos.BONUS_XP, "and it paid its bonus too")
	# Unticked and ticked again: nothing is taken back, nothing is paid twice.
	if card != null:
		ShotHelper.reveal(_row(card, ids[0]))
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, _row(_find("todo_card"), ids[0]))
		await ShotHelper.wait(tree, 0.6)
		var after_untick = int(App.state.xp.hero)
		var was_open = not bool(App.todos()[0].done)
		await ShotHelper.click(tree, _row(_find("todo_card"), ids[0]))
		await ShotHelper.wait(tree, 0.6)
		check(was_open and bool(App.todos()[0].done) and after_untick == xp0 + 2 * Todos.BONUS_XP and int(App.state.xp.hero) == xp0 + 2 * Todos.BONUS_XP, "unticked and ticked again: the XP stays as it was")
	card = _find("todo_card")
	if card != null:
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "todo_5_card_ticked")

	# --- clear the done ones, take the last one off ------------------------------------------
	await ShotHelper.click(tree, _find("todo_plus"))
	await ShotHelper.wait(tree, 0.7)
	var clear = _find("todo_clear", _sheet())
	check(clear != null and not clear.disabled, "a Clear done key")
	if clear != null:
		await ShotHelper.click(tree, clear)
		await ShotHelper.wait(tree, 0.6)
	check(App.todos().size() == 1 and str(App.todos()[0].text) == "Book the dentist", "Clear done takes the two ticked ones off; the open one is left")
	var x = _find("todo_remove", _sheet())
	if x != null:
		await ShotHelper.click(tree, x)
		await ShotHelper.wait(tree, 0.6)
	check(App.todos().is_empty(), "the cross takes an item off the list")

	# --- a long list: the sheet scrolls, and the Add key still stays put --------------------
	for i in range(14):
		App.add_todo("Thing number %d to get done this week" % (i + 1))
	await _close_sheets()
	await ShotHelper.click(tree, _find("todo_plus"))
	await ShotHelper.wait(tree, 0.7)
	var input = _find("todo_input", _sheet())
	if input != null:
		ShotHelper.reveal(input)
		await ShotHelper.frames(tree, 4)
	var long_moves = []
	for text in ["One more", "And another", "A last one, with rather a lot of words in it to see that a long item wraps onto a second line"]:
		var ys = await _add(text)
		long_moves.append(absf(float(ys[1]) - float(ys[0])))
	check(App.todos().size() == 17 and long_moves.all(func(m): return float(m) < 1.5), "a long list that scrolls: three more added, the Add key still did not move (%s px)" % str(long_moves))
	await ShotHelper.snap(tree, "todo_6_sheet_long")
	await _close_sheets()
	App.go("home")
	await ShotHelper.wait(tree, 0.6)
	card = _find("todo_card")
	check(card != null and _all("todo_row", card).size() == Todos.CARD_ROWS and ShotHelper.all_text(card).contains("+14 more"), "the card shows the first three and how many more")
	if card != null:
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "todo_7_card_long")

	# --- the order: a row dragged by its grip ------------------------------------------------------
	for t in App.todos().duplicate():
		App.remove_todo(str(t.id))
	for text in ["Alpha", "Bravo", "Charlie", "Delta", "Echo"]:
		App.add_todo(text)
	await _close_sheets()
	await ShotHelper.click(tree, _find("todo_plus"))
	await ShotHelper.wait(tree, 0.7)
	var sh = _sheet()
	check(_all("todo_grip", sh).size() == 5 and ShotHelper.all_text(sh).contains("drag to reorder"), "every row of the sheet has a grip, and the sheet says what it is for")
	var pitch = _row(sh, str(App.todos()[1].id)).global_position.y - _row(sh, str(App.todos()[0].id)).global_position.y
	var g = _grip("Delta")
	var let_go = await _mouse_drag(g, Vector2(0, -2.0 * pitch), "todo_8_dragging")
	check(_names() == ["Alpha", "Delta", "Bravo", "Charlie", "Echo"], "a mouse drag of two rows up: Delta is second (%s)" % str(_names()))
	g = _grip("Delta")
	check(g != null and absf(g.get_global_rect().get_center().y - let_go.y) < pitch / 2.0, "it lands where it was let go (%.1f px off)" % (g.get_global_rect().get_center().y - let_go.y if g != null else -1.0))
	check(App.todos().all(func(t): return not bool(t.done)), "a drag ticks nothing")
	await ShotHelper.snap(tree, "todo_9_dragged")
	# A click on a grip only says how it works.
	g = _grip("Bravo")
	var gp = g.get_global_rect().get_center()
	await _mouse(gp)
	await _mouse(gp, true)
	await _mouse(gp, false)
	await ShotHelper.wait(tree, 0.5)
	check(_names() == ["Alpha", "Delta", "Bravo", "Charlie", "Echo"] and App.todos().all(func(t): return not bool(t.done)), "a click on a grip moves and ticks nothing")
	# A finger drag: TouchScroll hands it to the grip, the sheet does not scroll.
	var ts = TouchScroll.new()
	main.add_child(ts)
	ts.only_fingers = true
	await ShotHelper.frames(tree, 2)
	var scroll0 = sh._scroll.scroll_vertical
	var lifted = await _finger_drag(_grip("Alpha"), Vector2(0, 3.2 * pitch))
	check(_names() == ["Delta", "Bravo", "Charlie", "Alpha", "Echo"] and sh._scroll.scroll_vertical == scroll0, "a finger drag three rows down: Alpha is fourth, and the sheet did not scroll (%s)" % str(_names()))
	g = _grip("Alpha")
	check(g != null and absf(g.get_global_rect().get_center().y - lifted.y) < pitch / 2.0, "it lands under the finger")
	await _ftap(_grip("Charlie"))
	check(_names() == ["Delta", "Bravo", "Charlie", "Alpha", "Echo"] and App.todos().all(func(t): return not bool(t.done)), "a finger tap on a grip moves and ticks nothing")
	await _close_sheets()
	App.go("home")
	await ShotHelper.wait(tree, 0.6)
	card = _find("todo_card")
	var card_ids = _all("todo_row", card).map(func(r): return str(r.get_meta("todo_row")))
	check(card_ids == App.todos().slice(0, Todos.CARD_ROWS).map(func(t): return str(t.id)), "the Hero tab's card shows the top three in the new order")
	if card != null:
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "todo_10_card_order")
	# A long list: held at the sheet's bottom edge, the sheet scrolls and the row goes with it.
	for i in range(16):
		App.add_todo("Later thing %d" % (i + 1))
	_find("todo_plus").pressed.emit()
	await ShotHelper.wait(tree, 0.8)
	sh = _sheet()
	var view = sh._scroll.get_global_rect()
	var first = _grip("Delta")
	var before_scroll = sh._scroll.scroll_vertical
	lifted = await _finger_drag(first, Vector2(0, view.end.y - 20.0 - first.get_global_rect().get_center().y), 1.2)
	var at = _names().find("Delta")
	check(sh._scroll.scroll_vertical > before_scroll + 40 and at >= 8, "held at the bottom edge the sheet scrolls and the row goes far down (place %d, scrolled %d px)" % [at, sh._scroll.scroll_vertical - before_scroll])
	g = _grip("Delta")
	check(g != null and absf(g.get_global_rect().get_center().y - lifted.y) < pitch, "and it lands under the finger")
	await ShotHelper.snap(tree, "todo_11_long_dragged")
	await _close_sheets()

	check(int(App.state.xp.hero) == xp0 + 2 * Todos.BONUS_XP and App.sessions().size() == sessions0 and not App.quests().daily.any(func(m): return str(m.title).to_lower().contains("to do")), "two ticks paid a small bonus each; nothing was logged and no mission was made")
	print("TODO %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
