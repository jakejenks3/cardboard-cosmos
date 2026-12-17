extends RefCounted
## Walkthrough of the Journey tab: checks of the charts (hover tooltips), the body
## journey with photos, units, the story and the history list.

var main: Node
var tree: SceneTree
var fails = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func run(m: Node, t: SceneTree) -> void:
	main = m
	tree = t
	# TINY_TITAN_THEME=ember runs the walkthrough in another theme.
	if OS.get_environment("TINY_TITAN_THEME") != "":
		App.update_settings({"theme": OS.get_environment("TINY_TITAN_THEME")})
		await ShotHelper.wait(tree, 0.5)
	var args = OS.get_cmdline_user_args()
	var kind = args[1] if args.size() > 1 else "year"
	if kind != "year":
		for tab in ["stats", "body", "chronicle", "history"]:
			App.go("journey", tab)
			await ShotHelper.wait(tree, 0.7)
			await ShotHelper.snap(tree, "j_%s_%s" % [kind, tab])
			ShotHelper.scroll_main(main, 700)
			await ShotHelper.snap(tree, "j_%s_%s_2" % [kind, tab])
		return

	# --- Stats -------------------------------------------------------------
	App.go("journey", "stats")
	await ShotHelper.wait(tree, 0.7)
	for i in range(5):
		ShotHelper.scroll_main(main, i * 760)
		await ShotHelper.snap(tree, "j_stats_%d" % i)

	# The training summary: the Copy key puts the dose as text on the clipboard.
	var copy_key = _find(func(n): return n is Button and n.has_meta("copy_dosage"))
	if copy_key == null:
		print("CHECK FAIL  a Copy key for the training summary")
	else:
		ShotHelper.reveal(copy_key)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, copy_key)
		await ShotHelper.wait(tree, 0.4)
		var clip = DisplayServer.clipboard_get()
		print("CHECK %s  the training summary is on the clipboard (%d characters)" % ["ok" if clip.begins_with("MY TRAINING") and clip.contains("SETS PER MUSCLE GROUP") and clip.contains("DAY BY DAY") else "FAIL", clip.length()])
		print("DOSAGE TEXT
" + clip)
		await ShotHelper.snap(tree, "j_stats_summary_key")

	# Weekly chart: print the last week's stack and hover it. (Not on the slimmed Stats page, 2026-12-16.)
	var wk = _find(func(n): return n is WeeklyXpChart)
	print("CHECK %s  the weekly XP chart is there only with the goals (Slim.GOALS)" % ["ok" if (wk != null) == Slim.GOALS else "FAIL"])
	if wk != null:
		var last = wk.data[wk.data.size() - 1]
		var sum = 0
		for d in TT.DISCIPLINES:
			sum += int(last.byDiscipline[d])
		print("WEEKLY last week ", last.week, " total ", last.total, " stack sum ", sum, " nice_max ", wk.nice_max, " by ", last.byDiscipline)
		var check_total = 0
		for s in App.sessions():
			if Dates.week_key(s.date) == last.week:
				check_total += int(App.state.sessionXp.get(s.id, 0))
		print("WEEKLY recomputed from sessionXp ", check_total)
		var w9 = wk.data[9]
		print("WEEKLY bar 9 ", w9.week, " total ", w9.total)
		ShotHelper.reveal(wk)
		await ShotHelper.frames(tree, 2)
		_hover(wk, Vector2(wk.PAD_L + wk._slot() * 9.5, 60))
		await ShotHelper.snap(tree, "j_stats_weekly_hover")

	if not Slim.GOALS:
		var order = []
		for n in ShotHelper.walk(main):
			if n.has_meta("section") and n is Control and n.is_visible_in_tree():
				order.append(str(n.get_meta("section")))
		var li = order.find("lift_card")
		print("CHECK %s  slimmed Stats: the lifting card first, no IN PERSPECTIVE (%s)" % ["ok" if li == 0 and not order.has("perspective") and not order.has("weekly_xp") else "FAIL", ", ".join(PackedStringArray(order.slice(0, 6)))])
	var hm = _find(func(n): return n is HeatmapChart)
	print("HEATMAP last day of grid ", hm.days[hm.days.size() - 1], " today ", App.today, " today in grid ", hm.days.has(App.today), " xp today ", hm.xp.get(App.today, 0))
	var ti = hm.days.find(App.today)
	_hover(hm, hm._cell_rect(ti - 1).get_center())
	print("HEATMAP hovered ", hm.days[ti - 1], " xp ", hm.xp.get(hm.days[ti - 1], 0))
	await ShotHelper.snap(tree, "j_stats_heat_hover")

	# (2026-11-27: the lifting card's chart is the step chart of LiftProgress, no longer a line)
	var ln = _find(func(n): return n is RungChart)
	ShotHelper.reveal(ln)
	await ShotHelper.frames(tree, 2)
	print("STEPS rows ", ln.rows.size(), " first ", ln.rows[0].key, " last ", ln.rows[ln.rows.size() - 1].key)
	_hover(ln, Vector2(ln.size.x * 0.5, 120))
	print("STEPS hovered ", ln.hover)
	await ShotHelper.snap(tree, "j_stats_line_hover")
	var chip = ShotHelper.find_button(main, "Bench")
	print("chip Bench ", chip != null)
	ShotHelper.press(chip)
	await ShotHelper.frames(tree, 3)
	var ln2 = _find(func(n): return n is RungChart)
	ShotHelper.reveal(ln2)
	await ShotHelper.snap(tree, "j_stats_bench")

	# --- Units --------------------------------------------------------------
	App.update_settings({"weightUnit": "lb", "distanceUnit": "mi"})
	await ShotHelper.wait(tree, 0.7)
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.snap(tree, "j_stats_lb_0")
	var ln3 = _find(func(n): return n is RungChart)
	ShotHelper.reveal(ln3)
	print("STEPS lb last step ", ln3.fmt_rung.call(ln3.rows[ln3.rows.size() - 1].key.rung))
	await ShotHelper.snap(tree, "j_stats_lb_lift")
	ShotHelper.scroll_main(main, 2400)
	await ShotHelper.frames(tree, 2)
	await ShotHelper.snap(tree, "j_stats_lb_run")
	App.update_settings({"weightUnit": "kg", "distanceUnit": "km"})

	# --- Body with photos ---------------------------------------------------
	var dir = OS.get_environment("TINY_TITAN_SHOTS").get_base_dir()
	var specs = [
		{"days": -180, "color": Color("7a4a3a"), "w": 82.0, "bf": 22.5},
		{"days": -90, "color": Color("3a6a8a"), "w": 79.6, "bf": null},
		{"days": -2, "color": Color("4a8a4a"), "w": 77.4, "bf": 18.2},
	]
	for i in range(specs.size()):
		var sp = specs[i]
		var photos = {}
		for a in ["front", "side"]:
			if a == "side" and i == 1:
				continue
			var img = Image.create(300, 400, false, Image.FORMAT_RGB8)
			img.fill(sp.color)
			img.fill_rect(Rect2i(110, 60, 80, 80), Color("f0d0b0"))
			img.fill_rect(Rect2i(90 if a == "front" else 120, 150, 120 if a == "front" else 60, 200), sp.color.lightened(0.4))
			var path = "%s/test_%d_%s.png" % [dir, i, a]
			img.save_png(path)
			photos[a] = App.import_photo(path)
		var entry = {"id": Rng.uid("b"), "date": Dates.add_days(App.today, sp.days), "createdAt": App.now_ms() + i, "weightKg": sp.w, "photos": photos}
		if sp.bf != null:
			entry["bodyFatPct"] = sp.bf
		App.commit_body(entry)
		await ShotHelper.frames(tree, 2)
		_dismiss_results()
	print("BODY entries ", App.body().size(), " with photos ", App.body().filter(func(e): return e.has("photos")).size())
	App.go("journey", "body")
	await ShotHelper.wait(tree, 0.7)
	for i in range(5):
		ShotHelper.scroll_main(main, i * 760)
		await ShotHelper.snap(tree, "j_body_%d" % i)
	var wl = _find(func(n): return n is LineChart)
	print("BODY weight chart first ", wl.points[0], " last ", wl.points[wl.points.size() - 1], " ticks ", wl.ticks, " trend pts ", wl.trend.size())
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 2)
	_hover(wl, Vector2(wl.size.x - 20, 60))
	print("BODY hovered ", wl.points[wl.hover])
	await ShotHelper.snap(tree, "j_body_weight_hover")
	# The compare (PhotoCompare, 2026-11-29): a date stepped, the views, a quick pick, the line-up, the saved picture.
	var meta_of = func(m: String, v):
		for n in ShotHelper.walk(main):
			if n is Control and n.is_visible_in_tree() and n.has_meta(m) and (v == null or str(n.get_meta(m)) == str(v)):
				return n
		return null
	var step = meta_of.call("photo_step", "then:1")
	check(step != null, "THEN has a next-date key")
	if step != null:
		ShotHelper.reveal(step)
		await ShotHelper.frames(tree, 2)
		ShotHelper.press(step)
		await ShotHelper.frames(tree, 3)
	check(PhotoCompare.then_id != null and str(PhotoCompare.then_id) != str(PhotoCompare.now_id), "a later THEN date is picked (%s)" % str(PhotoCompare.then_id))
	await ShotHelper.snap(tree, "j_body_compare_then1")
	var cap = meta_of.call("photo_caption", null)
	check(cap != null and str(cap.get_meta("photo_caption")).ends_with("apart"), "the caption says how far apart (%s)" % (str(cap.get_meta("photo_caption")) if cap != null else "-"))
	var qk = meta_of.call("photo_quick", "first")
	check(qk != null, "a quick pick: First vs latest")
	if qk != null:
		ShotHelper.press(qk)
		await ShotHelper.frames(tree, 3)
	var ov = meta_of.call("photo_view", "overlay")
	if ov != null:
		ShotHelper.press(ov)
		await ShotHelper.frames(tree, 3)
	var fk = meta_of.call("photo_fade", 75)
	check(meta_of.call("photo_overlay", null) != null and fk != null, "the overlay with its fade keys")
	if fk != null:
		ShotHelper.press(fk)
		await ShotHelper.frames(tree, 3)
	check(is_equal_approx(PhotoCompare.fade, 0.75), "75: NOW shows three quarters")
	ShotHelper.reveal(meta_of.call("photo_overlay", null))
	await ShotHelper.frames(tree, 2)
	await ShotHelper.snap(tree, "j_body_compare_overlay")
	var fl = meta_of.call("photo_view", "flip")
	if fl != null:
		ShotHelper.press(fl)
		await ShotHelper.frames(tree, 3)
	var fw = meta_of.call("photo_flip_words", null)
	check(fw != null and str(fw.text).begins_with("1 of "), "the flip-book from the first photo (%s)" % (str(fw.text) if fw != null else "-"))
	await ShotHelper.wait(tree, 0.3)
	await ShotHelper.snap(tree, "j_body_compare_flip")
	var sd = meta_of.call("photo_view", "side")
	if sd != null:
		ShotHelper.press(sd)
		await ShotHelper.frames(tree, 3)
	var lu = meta_of.call("photo_lineup", null)
	check(lu != null, "a Line up key")
	if lu != null:
		ShotHelper.press(lu)
		await ShotHelper.wait(tree, 0.5)
		for d in ["right", "right", "up", "in", "cw", "cw", "cw", "cw"]:
			var nk = meta_of.call("photo_nudge", d)
			if nk != null:
				nk.on_step.call()
		await ShotHelper.frames(tree, 2)
		await ShotHelper.snap(tree, "j_body_lineup")
		var sv = meta_of.call("photo_lineup_save", null)
		if sv != null:
			ShotHelper.press(sv)
		await ShotHelper.wait(tree, 0.5)
	var now_pid = PhotoPick.photo_of(PhotoPick.resolve(PhotoPick.with_angle(App.body(), "front"), PhotoCompare.then_id, PhotoCompare.now_id).now, "front")
	check(not PhotoPick.is_plain(PhotoStore.align_of(now_pid)), "the line-up is saved for the NOW photo (%s)" % str(PhotoStore.aligns()))
	check(absf(float(PhotoStore.align_of(now_pid).rot) - 2.0) < 0.01, "and its tilt: turned 2 degrees right (%s)" % str(PhotoStore.align_of(now_pid)))
	var save = meta_of.call("photo_save", null)
	if save != null:
		ShotHelper.press(save)
		await ShotHelper.wait(tree, 1.2)
	check(PhotoCompare.last_saved != "" and FileAccess.file_exists(PhotoCompare.last_saved), "Save picture writes the before / after PNG (%s)" % PhotoCompare.last_saved)
	if PhotoCompare.last_saved != "" and FileAccess.file_exists(PhotoCompare.last_saved):
		var shot_dir = OS.get_environment("TINY_TITAN_SHOTS")
		if shot_dir != "":
			DirAccess.copy_absolute(PhotoCompare.last_saved, shot_dir.path_join("j_body_saved_picture.png"))
	ShotHelper.press(ShotHelper.find_button(main, "Side"))
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "j_body_compare_side")
	ShotHelper.press(ShotHelper.find_button(main, "Back"))
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "j_body_compare_back")
	# Open a photo in the viewer.
	ShotHelper.press(ShotHelper.find_button(main, "Front"))
	await ShotHelper.frames(tree, 3)
	var thumb = _find(func(n): return n is PhotoFrame and n.photo_id != null and n.tex != null and n.on_click.is_valid())
	ShotHelper.reveal(thumb)
	await ShotHelper.frames(tree, 2)
	await ShotHelper.click(tree, thumb)
	await ShotHelper.wait(tree, 0.4)
	check(meta_of.call("photo_viewer_caption", null) != null or _find(func(n): return n.has_meta("photo_viewer_caption")) != null, "the viewer opens with its caption")
	await ShotHelper.snap(tree, "j_body_viewer")
	for n in ShotHelper.walk(tree.root):
		if n is Sheet:
			n.close()
	await ShotHelper.wait(tree, 0.3)
	# Tap a check-in row.
	var rows = ShotHelper.walk(main).filter(func(n): return n is Card and n.has_meta("checkin"))
	print("BODY check-in rows ", rows.size())

	# --- Story --------------------------------------------------------------
	App.go("journey", "chronicle")
	await ShotHelper.wait(tree, 0.7)
	for i in range(3):
		ShotHelper.scroll_main(main, i * 760)
		await ShotHelper.snap(tree, "j_story_%d" % i)
	print("STORY moments ", App.state.chronicle.size(), " first ", App.state.chronicle[0].date, " last ", App.state.chronicle[App.state.chronicle.size() - 1].date)
	ShotHelper.scroll_main(main, 0)
	# The chip for boss moments: "Bosses" while the campaign is on the screens,
	# "Bounties" (the weekly bounty wins alone) while it is not (Campaign.ON_SCREEN).
	# (2026-12-04: "Weekly bosses", the weekly boss's wins; no Loot chip while gear is off the screens)
	var chip_name = "Bosses" if Campaign.ON_SCREEN else "Weekly bosses"
	var boss_chip = ShotHelper.find_button(main, chip_name)
	print("CHECK %s  the Story page has its %s chip" % ["ok  " if boss_chip != null else "FAIL", chip_name])
	if not Campaign.ON_SCREEN:
		var story_ok = ShotHelper.find_button(main, "Bounties") == null and (Items.ON_SCREEN or ShotHelper.find_button(main, "Loot") == null) and not ShotHelper.all_text(main).contains("Defeated ")
		print("CHECK %s  the Story has no Bounties or Loot chip and no moment that begins Defeated" % ("ok  " if story_ok else "FAIL"))
	ShotHelper.press(boss_chip)
	await ShotHelper.frames(tree, 4)
	await ShotHelper.snap(tree, "j_story_bosses" if Campaign.ON_SCREEN else "j_story_bounties")

	# --- History ------------------------------------------------------------
	App.go("journey", "history")
	await ShotHelper.wait(tree, 0.7)
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.snap(tree, "j_history_0")
	ShotHelper.scroll_main(main, 760)
	await ShotHelper.snap(tree, "j_history_1")
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 2)
	var row = _find(func(n): return n is Card)
	await ShotHelper.click(tree, row)
	await ShotHelper.frames(tree, 3)
	var newest = App.sessions().duplicate()
	TTUtil.stable_sort(newest, func(a, b): return a.date > b.date or (a.date == b.date and a.createdAt > b.createdAt))
	print("HISTORY tap -> tab ", App.tab, " editing ", App.editing_session_id, " newest ", newest[0].id)
	await ShotHelper.snap(tree, "j_history_tap")
	# Body check-in row tap.
	App.go("journey", "body")
	await ShotHelper.wait(tree, 0.7)
	var brow = null
	for n in ShotHelper.walk(main):
		if n is Card and n.has_meta("checkin") and n._tap.is_valid() and brow == null:
			brow = n
	if brow != null:
		ShotHelper.reveal(brow)
		await ShotHelper.frames(tree, 2)
		await ShotHelper.click(tree, brow)
		await ShotHelper.frames(tree, 3)
	print("BODY tap -> tab ", App.tab, " log ", App.log_discipline, " editing body ", App.editing_body_id)


func _find(pred: Callable):
	for n in ShotHelper.walk(main):
		if pred.call(n):
			return n
	return null


func _hover(c: Control, local: Vector2) -> void:
	var ev = InputEventMouseMotion.new()
	ev.position = c.get_global_rect().position + local
	ev.global_position = ev.position
	tree.root.push_input(ev)


func _dismiss_results() -> void:
	if main.get("_results") != null:
		main._result_queue.clear()
		main._result_done()
