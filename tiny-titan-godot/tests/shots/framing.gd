extends RefCounted
## Framing one progress photo by hand (2026-12-03; year data, also with --fingers after it): a check-in whose photo has
## the body off to the left; its row's small picture opens the viewer, "Adjust framing" opens the sheet; + zooms in,
## a mouse drag moves the picture (and only as far as it still covers the frame), a finger drag does too without
## scrolling the sheet, "As taken" puts it back, Save keeps it and the small pictures use it. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0
var _finger = 60


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _all(meta: String, root = null) -> Array:
	var out = []
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _find(meta: String, root = null, value = null):
	for n in _all(meta, root):
		if value == null or str(n.get_meta(meta)) == str(value):
			return n
	return null


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			top = c
	return top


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


func _tap(c: Control) -> void:
	ShotHelper.reveal(c)
	await ShotHelper.frames(tree, 4)
	var pos = c.get_global_rect().get_center()
	await _mouse(pos)
	await _mouse(pos, true)
	await _mouse(pos, false)
	await ShotHelper.wait(tree, 0.4)


## A mouse drag of `by` from the middle of `c`, in steps.
func _drag(c: Control, by: Vector2) -> void:
	var p = c.get_global_rect().get_center()
	await _mouse(p)
	await _mouse(p, true)
	var steps = 8
	for k in range(steps):
		var d = by / float(steps)
		p += d
		await _mouse(p, null, d, true)
	await _mouse(p, false)
	await ShotHelper.wait(tree, 0.3)


## A finger tap (TouchScroll drops the mouse's own clicks once it is on).
func _ftap(c: Control) -> void:
	ShotHelper.reveal(c)
	await ShotHelper.frames(tree, 4)
	var p = c.get_global_rect().get_center()
	_finger += 1
	for down in [true, false]:
		var ev = InputEventScreenTouch.new()
		ev.index = _finger
		ev.pressed = down
		ev.position = _win(p)
		Input.parse_input_event(ev)
		await ShotHelper.wait(tree, 0.07)
	await ShotHelper.wait(tree, 0.4)


## A finger drag of `by` from the middle of `c` (TouchScroll), in steps.
func _finger_drag(c: Control, by: Vector2) -> void:
	var p = c.get_global_rect().get_center()
	_finger += 1
	var d0 = InputEventScreenTouch.new()
	d0.index = _finger
	d0.pressed = true
	d0.position = _win(p)
	Input.parse_input_event(d0)
	await ShotHelper.wait(tree, 0.05)
	var steps = 10
	for k in range(steps):
		var d = by / float(steps)
		p += d
		var mv = InputEventScreenDrag.new()
		mv.index = _finger
		mv.position = _win(p)
		mv.relative = d
		Input.parse_input_event(mv)
		await ShotHelper.wait(tree, 0.02)
	var u = InputEventScreenTouch.new()
	u.index = _finger
	u.pressed = false
	u.position = _win(p)
	Input.parse_input_event(u)
	await ShotHelper.wait(tree, 0.4)


func _photo() -> String:
	var img = Image.create(300, 400, false, Image.FORMAT_RGB8)
	img.fill(Color("5a4636"))
	# a body standing left of the middle, with a mark on the chest
	img.fill_rect(Rect2i(66, 60, 48, 56), Color("e8c4a0"))
	img.fill_rect(Rect2i(45, 120, 90, 200), Color("d8b088"))
	img.fill_rect(Rect2i(86, 170, 8, 8), Color("c0203a"))
	var path = "%s/framing_front.png" % OS.get_environment("TINY_TITAN_SHOTS").get_base_dir()
	img.save_png(path)
	return App.import_photo(path)


func _al(t) -> String:
	var c = PhotoPick.clean_align(t)
	return "x %.3f y %.3f zoom %.2f" % [float(c.x), float(c.y), float(c.zoom)]


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	Engine.max_fps = 120
	await ShotHelper.wait(tree, 1.0)
	var pid = _photo()
	var e = {"id": "fr0", "date": Dates.add_days(App.today, -2), "createdAt": App.now_ms(), "weightKg": 80.0, "photos": {"front": pid}}
	App.commit_body(e)
	await ShotHelper.wait(tree, 0.5)
	# the results reel of the check-in
	for k in range(8):
		var b = null
		for i in range(30):
			await ShotHelper.wait(tree, 0.3)
			b = ShotHelper.find_button(main, "Continue")
			if b != null and not b.disabled:
				break
		if b == null:
			break
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.5)
	App.go("journey", "body")
	await ShotHelper.wait(tree, 0.8)

	# --- the viewer and its key -----------------------------------------------------------------------------------
	var thumb = null
	for n in ShotHelper.walk(main):
		if n is PhotoFrame and n.photo_id == pid and n.is_visible_in_tree() and n.on_click.is_valid():
			thumb = n
			break
	check(thumb != null, "the check-in's small picture is on Journey -> Body")
	if thumb == null:
		print("FRAMING WALK FAILED")
		return
	await _tap(thumb)
	var sh = _sheet()
	check(sh != null and sh.has_meta("photo_viewer"), "a tap opens the viewer")
	var fk = _find("photo_frame_key", sh, pid)
	check(fk != null, "the viewer has Adjust framing")
	await ShotHelper.snap(tree, "framing_0_viewer")
	await _tap(fk)
	await ShotHelper.wait(tree, 0.5)
	sh = _sheet()
	check(sh != null and str(sh.get_meta("photo_framing", "")) == pid, "Adjust framing opens the framing sheet")
	var f = _find("photo_framing_frame", sh)
	var words = _find("photo_framing_words", sh)
	check(f != null and words != null and f.has_meta("tt_pan"), "the photo in a 3:4 frame that can be dragged, with its words")
	if f == null:
		print("FRAMING WALK FAILED")
		return
	await ShotHelper.snap(tree, "framing_1_sheet")

	# --- at zoom 1 a 3:4 photo has nowhere to go ------------------------------------------------------------------------
	await _drag(f, Vector2(60, 0))
	var t = PhotoPick.clean_align(f.align)
	check(absf(float(t.x)) < 0.001 and absf(float(t.y)) < 0.001, "as taken, a drag cannot open an empty edge (%s)" % _al(t))

	# --- zoom in, then drag ---------------------------------------------------------------------------------------------
	var plus = _find("photo_framing_nudge", sh, "in")
	for k in range(6):
		await _tap(plus)
	t = PhotoPick.clean_align(f.align)
	check(float(t.zoom) > 1.2, "+ zooms in (%s)" % _al(t))
	check(words.text == PhotoPick.align_words(t), "the words follow (%s)" % words.text)
	await _drag(f, Vector2(15, 0))
	var t2 = PhotoPick.clean_align(f.align)
	check(float(t2.x) > float(t.x) + 0.03, "a mouse drag to the right moves the picture right (%s)" % _al(t2))
	var mini = _find("photo_framing_mini", sh)
	check(mini != null and is_equal_approx(float(PhotoPick.clean_align(mini.align).x), float(t2.x)), "the small preview follows")
	await _drag(f, Vector2(600, 0))
	var t3 = PhotoPick.clean_align(f.align)
	var cov = PhotoPick.covered(t3, Vector2(3, 4), Vector2(300, 400))
	check(float(t3.x) > float(t2.x) and is_equal_approx(float(cov.x), float(t3.x)), "a long drag stops where the picture still covers the frame (%s)" % _al(t3))
	var r = PhotoPick.dest_rect(Vector2(300, 400), f.size, t3)
	check(r.position.x <= 0.5 and r.end.x >= f.size.x - 0.5 and r.position.y <= 0.5 and r.end.y >= f.size.y - 0.5, "no empty band at any edge")
	await ShotHelper.snap(tree, "framing_2_moved")

	# --- a finger drag moves the photo, not the sheet ---------------------------------------------------------------------
	var ts = TouchScroll.new()
	main.add_child(ts)
	ts.only_fingers = true
	await ShotHelper.frames(tree, 2)
	var before_scroll = sh._scroll.scroll_vertical
	var before = PhotoPick.clean_align(f.align)
	await _finger_drag(f, Vector2(-30, 40))
	var t4 = PhotoPick.clean_align(f.align)
	check(float(t4.x) < float(before.x) - 0.03 and float(t4.y) > float(before.y) + 0.03, "a finger drag moves it left and down (%s)" % _al(t4))
	check(sh._scroll.scroll_vertical == before_scroll, "and the sheet did not scroll")
	check(_sheet() == sh, "and nothing else was tapped")

	# --- As taken, then frame it again and Save ------------------------------------------------------------------------
	await _ftap(_find("photo_framing_reset", sh))
	t = PhotoPick.clean_align(f.align)
	check(is_equal_approx(float(t.zoom), 1.0) and absf(float(t.x)) < 0.001, "As taken puts it back")
	for k in range(4):
		await _ftap(_find("photo_framing_nudge", sh, "in"))
	await _finger_drag(f, Vector2(50, 0))
	var want = PhotoPick.clean_align(f.align)
	check(float(want.zoom) > 1.1 and float(want.x) > 0.01, "framed again (%s)" % _al(want))
	await ShotHelper.snap(tree, "framing_3_ready")
	await _ftap(_find("photo_framing_save", sh))
	await ShotHelper.wait(tree, 0.6)
	var kept = PhotoPick.clean_align(PhotoStore.align_of(pid))
	check(is_equal_approx(float(kept.zoom), float(want.zoom)) and is_equal_approx(float(kept.x), float(want.x)), "Save keeps it (%s)" % _al(kept))
	check(_sheet() == null or not _sheet().has_meta("photo_framing"), "the framing sheet closed")
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()
	await ShotHelper.wait(tree, 0.8)
	var row_thumb = null
	for n in ShotHelper.walk(main):
		if n is PhotoFrame and n.photo_id == pid and n.is_visible_in_tree():
			row_thumb = n
			break
	check(row_thumb != null and is_equal_approx(float(PhotoPick.clean_align(row_thumb.align).x), float(want.x)), "the small picture on Journey -> Body uses the new framing")
	if row_thumb != null:
		ShotHelper.reveal(row_thumb)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "framing_4_row")
	print("FRAMING WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
