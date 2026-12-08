extends RefCounted
## The player's own lifts on their pages (any data kind): the save or backup named by LIFTS_OWN_SAVE (kept OUTSIDE the
## project) is loaded into THIS RUN'S throwaway data folder, and the page of every lift done on two days or more is
## opened and snapped at its top, its chart, its weights and its days. Nothing of the log is in this script; the
## pictures stay in the run's own shots folder (delete it afterwards: they show the log). LIFTS_OWN_MAX: how many lifts
## (default 8, the most done first). Prints CHECK lines (every page opens, nothing wider than the window).

var main: Node
var tree: SceneTree
var fails = 0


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


func _find(meta: String, root, value = null):
	for n in ShotHelper.walk(root):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree() and (value == null or str(n.get_meta(meta)) == str(value)):
			return n
	return null


func _show(sh, c) -> void:
	if c == null or sh == null:
		return
	var sc: ScrollContainer = sh._scroll
	sc.scroll_vertical += int(c.global_position.y - sc.global_position.y - 8.0)
	await ShotHelper.frames(tree, 4)


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	var path = OS.get_environment("LIFTS_OWN_SAVE")
	if path == "" or not FileAccess.file_exists(path) or OS.get_environment("TINY_TITAN_DATA") == "":
		print("OWN: set LIFTS_OWN_SAVE to a save kept outside the project, and TINY_TITAN_DATA to a throwaway folder")
		return
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	if raw is Dictionary and raw.get("save") is Dictionary:
		raw = raw.save
	var parsed = App.parse_saved(raw)
	check(parsed != null, "the file is a save")
	if parsed == null:
		return
	App.replace_all(parsed)
	await ShotHelper.wait(tree, 0.8)
	var days = {}
	for s in App.sessions():
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			if Pt.is_pt(App.pt(), n):
				continue
			if not days.has(n):
				days[n] = {}
			days[n][str(s.date)] = true
	var names = days.keys().filter(func(n): return days[n].size() >= 2)
	names.sort_custom(func(a, b): return days[a].size() > days[b].size() if days[a].size() != days[b].size() else str(a) < str(b))
	var most = int(OS.get_environment("LIFTS_OWN_MAX")) if OS.get_environment("LIFTS_OWN_MAX") != "" else 8
	var k = 0
	for n in names.slice(0, most):
		k += 1
		JourneyLifts.open_named(str(n))
		await ShotHelper.wait(tree, 0.8)
		var sh = _sheet()
		check(sh != null and _find("lift_records", sh) != null, "the page of lift %d opens with its records" % k)
		if sh == null:
			continue
		print("OWN %d: %s, %d days" % [k, str(n), days[n].size()])
		await ShotHelper.snap(tree, "own_%02d_a_top" % k)
		await _show(sh, _find("lift_section", sh, "chart"))
		await ShotHelper.snap(tree, "own_%02d_b_chart" % k)
		var w = _find("lift_section", sh, "weights")
		if w != null:
			await _show(sh, w)
			await ShotHelper.snap(tree, "own_%02d_c_weights" % k)
		await _show(sh, _find("lift_section", sh, "days"))
		await ShotHelper.snap(tree, "own_%02d_d_days" % k)
		sh.close()
		await ShotHelper.wait(tree, 0.5)
	print("LIFTS OWN %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
