extends RefCounted
## Progress photos against a reference day (2026-11-30; year data, also with --fingers after it): three check-ins
## with made-up photos (a body with two marks on it, the later ones taken from further away and to one side); the
## first made the reference and the middle one archived from the "Days" sheet; THEN starts on the reference, the
## archived day is hidden and comes back with its chip; the line-up by TWO TAPS (the reference's two points once, then
## the new photo's), the marks landing on each other, saved; the check-in form's empty tile showing the reference, and
## what the ghost camera would be handed; a relaxed photo (the fourth tile, no XP, its own chip; an old check-in does
## not move Day 1). Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0

## Where the two marks are on each photo (shares of the picture): the reference, the archived one, the newest
## (further away: smaller, and to the right).
const MARKS = [
	[[0.45, 0.30], [0.46, 0.68]],
	[[0.50, 0.32], [0.50, 0.66]],
	[[0.55, 0.36], [0.555, 0.62]],
]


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


func _close_sheets() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()
	await ShotHelper.wait(tree, 0.5)


func _move_to(pos: Vector2) -> void:
	var mv = InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	tree.root.push_input(mv)
	await tree.process_frame


func _click_at(pos: Vector2) -> void:
	for down in [true, false]:
		var ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = pos
		ev.global_position = pos
		tree.root.push_input(ev)
		await tree.process_frame


func _tap(c: Control) -> void:
	ShotHelper.reveal(c)
	await ShotHelper.frames(tree, 4)
	var pos = c.get_global_rect().get_center()
	await _move_to(pos)
	await _click_at(pos)


## A tap on a point of the photo in a tap frame (drawn as it comes: a 3:4 photo fills it).
func _tap_point(f: Control, p: Array) -> void:
	var r = f.get_global_rect()
	var pos = r.position + Vector2(float(p[0]) * r.size.x, float(p[1]) * r.size.y)
	await _move_to(pos)
	await _click_at(pos)
	await ShotHelper.wait(tree, 0.35)


func _dismiss_reels() -> void:
	for k in range(8):
		var b = null
		for i in range(30):
			await ShotHelper.wait(tree, 0.3)
			b = ShotHelper.find_button(main, "Continue")
			if b != null and not b.disabled:
				break
		if b == null:
			return
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.5)


func _photo(i: int, angle: String) -> String:
	var img = Image.create(300, 400, false, Image.FORMAT_RGB8)
	img.fill(Color("5a4636"))
	var m = MARKS[i]
	var top = Vector2(float(m[0][0]) * 300.0, float(m[0][1]) * 400.0)
	var low = Vector2(float(m[1][0]) * 300.0, float(m[1][1]) * 400.0)
	var span = low.y - top.y
	# a body: a head round the upper mark, a trunk down to the lower one
	img.fill_rect(Rect2i(int(top.x - span * 0.12), int(top.y - span * 0.14), int(span * 0.24), int(span * 0.28)), Color("e8c4a0"))
	img.fill_rect(Rect2i(int(low.x - span * 0.3), int(top.y + span * 0.2), int(span * 0.6), int(span * 0.95)), Color("d8b088"))
	for pt in [top, low]:
		img.fill_rect(Rect2i(int(pt.x) - 3, int(pt.y) - 3, 7, 7), Color("c0203a"))
	var path = "%s/photoref_%d_%s.png" % [OS.get_environment("TINY_TITAN_SHOTS").get_base_dir(), i, angle]
	img.save_png(path)
	return App.import_photo(path)


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	var days = [-20, -9, -1]
	var ids = []
	for i in range(3):
		var e = {"id": "pr%d" % i, "date": Dates.add_days(App.today, days[i]), "createdAt": App.now_ms() + i, "weightKg": 80.0 - i, "photos": {"front": _photo(i, "front")}}
		App.commit_body(e)
		ids.append(str(e.id))
		await ShotHelper.frames(tree, 2)
	await _dismiss_reels()
	App.go("journey", "body")
	await ShotHelper.wait(tree, 0.8)
	PhotoCompare.then_id = null
	PhotoCompare.now_id = null

	# --- the Days sheet: a reference and an archived day --------------------------------------------------
	var dk = _find("photo_manage")
	check(dk != null, "THEN & NOW has a Days key")
	if dk != null:
		await _tap(dk)
		await ShotHelper.wait(tree, 0.7)
	var sh = _sheet()
	check(sh != null and _all("photo_day", sh).size() >= 3, "the Days sheet lists every photo day (%d)" % (_all("photo_day", sh).size() if sh != null else 0))
	var rk = _find("photo_ref_key", sh, ids[0])
	if rk != null and not rk.disabled:
		await _tap(rk)
		await ShotHelper.wait(tree, 0.5)
	check(str(PhotoStore.ref_entry("front").get("id", "")) == ids[0], "the first day is the reference (its key is off: it already is)")
	var ak = _find("photo_archive_key", _sheet(), ids[1])
	if ak != null:
		await _tap(ak)
		await ShotHelper.wait(tree, 0.5)
	check(PhotoStore.is_archived(ids[1]), "the middle day is archived")
	await ShotHelper.snap(tree, "photoref_1_days")
	await _close_sheets()

	# --- the compare: THEN on the reference, the archived day hidden --------------------------------------
	var shown = PhotoPick.shown(App.body(), "front", App.settings())
	check(not shown.any(func(e): return str(e.id) == ids[1]), "the archived day is not in the compare")
	check(str(PhotoCompare.then_id) == ids[0] and _find("photo_is_ref", null, ids[0]) != null, "THEN is the reference, tagged REF")
	var ch = _find("photo_show_archived")
	check(ch != null and str(ch.text).contains("1"), "a chip says one day is archived")
	var row = _find("photo_ref_row")
	if row != null:
		ShotHelper.reveal(row)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "photoref_2_compare")
	if ch != null:
		await _tap(ch)
		await ShotHelper.wait(tree, 0.6)
	check(PhotoCompare.show_archived, "the chip shows the archived day again")
	ch = _find("photo_show_archived")
	if ch != null:
		await _tap(ch)
		await ShotHelper.wait(tree, 0.6)
	check(not PhotoCompare.show_archived, "and hides it again")

	# --- the line-up by two taps -----------------------------------------------------------------------------
	var lu = _find("photo_lineup")
	if lu != null:
		await _tap(lu)
		await ShotHelper.wait(tree, 0.7)
	var mk = _find("photo_mode", _sheet(), "tap")
	check(mk != null, "the line-up sheet has Two taps")
	if mk != null:
		await _tap(mk)
		await ShotHelper.wait(tree, 0.5)
	var f = _find("photo_tap_frame", _sheet())
	check(f != null and str(f.get_meta("photo_tap_frame")) == "other", "first the reference's points (it has none yet)")
	var step = _find("photo_tap_step", _sheet())
	check(step != null and str(step.text).contains("between your eyes"), "it says what to tap (%s)" % (str(step.text) if step != null else "-"))
	await ShotHelper.snap(tree, "photoref_3_tap_ref")
	if f != null:
		ShotHelper.reveal(f)
		await ShotHelper.frames(tree, 3)
		await _tap_point(f, MARKS[0][0])
		f = _find("photo_tap_frame", _sheet())
		await _tap_point(f, MARKS[0][1])
	var ref_pid = PhotoPick.photo_of(App.body().filter(func(e): return str(e.id) == ids[0])[0], "front")
	var rp = PhotoStore.points_of(ref_pid)
	check(rp.size() == 2 and Vector2(rp[0][0], rp[0][1]).distance_to(Vector2(0.45, 0.30)) < 0.02, "the reference's points are kept (%s)" % str(rp))
	f = _find("photo_tap_frame", _sheet())
	check(f != null and str(f.get_meta("photo_tap_frame")) == "moving", "then the new photo's")
	if f != null:
		await _tap_point(f, MARKS[2][0])
		f = _find("photo_tap_frame", _sheet())
		await ShotHelper.snap(tree, "photoref_4_tap_new")
		await _tap_point(f, MARKS[2][1])
	var lf = _find("photo_lineup_frame", _sheet())
	var note = _find("photo_tap_note", _sheet())
	check(lf != null and note != null, "back to the photo with the result and a note")
	if lf != null:
		var got = lf.align
		var a0 = PhotoPick.apply(got, MARKS[2][0])
		var a1 = PhotoPick.apply(got, MARKS[2][1])
		var d0 = Vector2(a0[0], a0[1]).distance_to(Vector2(0.45, 0.30))
		var d1 = Vector2(a1[0], a1[1]).distance_to(Vector2(0.46, 0.68))
		check(d0 < 0.025 and d1 < 0.025 and float(got.zoom) > 1.2, "the new photo's marks land on the reference's (%.3f, %.3f; %s)" % [d0, d1, PhotoPick.align_words(got)])
		ShotHelper.reveal(lf)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "photoref_5_lined_up")
	var sv = _find("photo_lineup_save", _sheet())
	if sv != null:
		await _tap(sv)
		await ShotHelper.wait(tree, 0.7)
	var new_pid = PhotoPick.photo_of(App.body().filter(func(e): return str(e.id) == ids[2])[0], "front")
	check(not PhotoPick.is_plain(PhotoStore.align_of(new_pid)) and PhotoPick.is_plain(PhotoStore.align_of(ref_pid)), "saved for the new photo; the reference stays as it comes")
	# (2026-12-02) Every frame of that photo, the check-in rows' small ones too, draws it with its framing.
	App.changed.emit()
	await ShotHelper.wait(tree, 0.6)
	var frames = []
	for n in ShotHelper.walk(main):
		if n is PhotoFrame and str(n.photo_id) == str(new_pid) and not n.contain:
			frames.append(n)
	check(frames.size() >= 2 and frames.all(func(f): return not PhotoPick.is_plain(f.align)), "every picture of it on the page is drawn framed (%d)" % frames.size())
	PhotoCompare.view = "overlay"
	App.changed.emit()
	await ShotHelper.wait(tree, 0.7)
	var ov = _find("photo_overlay")
	if ov != null:
		ShotHelper.reveal(ov)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "photoref_6_overlay")
	PhotoCompare.view = "side"

	# --- the check-in form: the reference on an empty tile, and the ghost camera's picture --------------------
	App.open_log("body")
	await ShotHelper.wait(tree, 0.8)
	var pr = _find("photo_ref", null, ref_pid)
	check(pr != null, "an empty front tile shows the reference photo to match")
	if pr != null:
		ShotHelper.reveal(pr)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "photoref_7_checkin")
	var form = null
	for n in ShotHelper.walk(main):
		if n is LogScreen:
			form = n.form()
	if form != null and form.has_method("camera_opts"):
		var o = form.camera_opts("front")
		check(o.ghost is PackedByteArray and o.ghost.size() > 100 and o.points.size() == 2 and str(o.hint).contains("rings"), "the ghost camera gets the reference photo and its two points (%s)" % str(o.hint))
		var o2 = form.camera_opts("back")
		check(str(o2.ghost) == "" and o2.points.is_empty(), "no back photo yet: no ghost")
	else:
		check(false, "the check-in form is open")

	# --- a relaxed photo (2026-12-02): the fourth tile, no XP of its own, its own chip in the compare -------------
	var tiles = []
	for n in ShotHelper.walk(main):
		if n is Control and n.is_visible_in_tree() and str(n.tooltip_text).ends_with("photo (not posed)"):
			tiles.append(n)
	check(tiles.size() == 1, "the check-in has a Relaxed tile beside Front, Side and Back")
	App.go("journey", "body")
	await ShotHelper.wait(tree, 0.6)
	var xp0 = int(App.state.xp.hero)
	var old_day = Dates.add_days(App.today, -800)
	# (logged as of that day, as an old photo added later is: the replay goes by createdAt, so it is the first step)
	# (the demo's log times start at 1.7e12, years before its dates: an earlier one is needed here)
	var old_at = 1600000000000.0
	App.commit_body({"id": "pr_old", "date": old_day, "createdAt": old_at, "photos": {"relaxed": _photo(0, "relaxed")}})
	await _dismiss_reels()
	check(int(App.state.xp.hero) == xp0, "a relaxed photo pays no XP of its own (the rules know front, side and back)")
	App.go("journey", "stats")
	await ShotHelper.wait(tree, 0.7)
	var start_tip = ""
	for n in ShotHelper.walk(main):
		if n is Control and str(n.tooltip_text).begins_with("Day 1: "):
			start_tip = str(n.tooltip_text)
	check(str(App.state.chronicle[0].date) == old_day, "the story now begins with that old check-in")
	check(start_tip != "" and not start_tip.contains(Dates.format_date(old_day, {"month": "short", "day": "numeric", "year": "numeric"})), "an old photo check-in does not move Day 1 (%s)" % start_tip)
	App.go("journey", "body")
	await ShotHelper.wait(tree, 0.6)
	PhotoCompare.angle = "relaxed"
	PhotoCompare.then_id = null
	PhotoCompare.now_id = null
	App.changed.emit()
	await ShotHelper.wait(tree, 0.7)
	var rchip = ShotHelper.find_button(main, "Relaxed")
	check(rchip != null, "THEN & NOW has a Relaxed chip")
	var rr = _find("photo_ref_row")
	if rr != null:
		ShotHelper.reveal(rr)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "photoref_8_relaxed")
	PhotoCompare.angle = "front"
	print("PHOTOREF WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
