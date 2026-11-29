extends SceneTree
## Unit test for game/photo_pick.gd: quick picks, the caption, the photo-day reminder, the line-up transform.
##   godot --headless --path . --script res://tests/photo_pick_test.gd
## Prints PHOTOPICK: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func _init() -> void:
	var body = [
		{"id": "a", "date": "2026-08-01", "createdAt": 1, "weightKg": 82.0, "bodyFatPct": 22.0, "photos": {"front": "pa", "side": "sa"}},
		{"id": "b", "date": "2026-09-05", "createdAt": 2, "weightKg": 79.0, "photos": {"front": "pb"}},
		{"id": "c", "date": "2026-10-30", "createdAt": 3, "weightKg": 78.0, "photos": {"front": "pc"}},
		{"id": "x", "date": "2026-11-10", "createdAt": 4, "weightKg": 78.5},
		{"id": "d", "date": "2026-11-27", "createdAt": 5, "weightKg": 79.2, "bodyFatPct": 19.0, "photos": {"front": "pd", "side": ""}},
	]
	var front = PhotoPick.with_angle(body, "front")
	ok(front.map(func(e): return str(e.id)) == ["a", "b", "c", "d"], "the check-ins with a front photo, oldest first", front.map(func(e): return str(e.id)))
	ok(PhotoPick.with_angle(body, "side").map(func(e): return str(e.id)) == ["a"], "an empty photo id is no photo")
	ok(PhotoPick.count(body[0]) == 2 and PhotoPick.count(body[3]) == 0, "photos counted")

	# --- the pair ---
	var r = PhotoPick.resolve(front, null, null)
	ok(str(r.then.id) == "a" and str(r.now.id) == "d", "nothing picked: first and latest")
	ok(str(PhotoPick.resolve(front, "b", "zzz").then.id) == "b" and str(PhotoPick.resolve(front, "b", "zzz").now.id) == "d", "an id that is gone falls back to the latest")
	ok(PhotoPick.step(front, "b", -1) == "a" and PhotoPick.step(front, "a", -1) == "a" and PhotoPick.step(front, "c", 1) == "d" and PhotoPick.step(front, "d", 1) == "d", "previous / next stop at the ends")

	# --- quick picks ---
	ok(PhotoPick.quick(front, "first") == {"then": "a", "now": "d"}, "first vs latest")
	ok(PhotoPick.quick(front, "w4") == {"then": "c", "now": "d"}, "4 weeks: Oct 30 is 28 days before Nov 27", PhotoPick.quick(front, "w4"))
	ok(PhotoPick.quick(front, "w12") == {"then": "b", "now": "d"}, "12 weeks: Sep 5 is 83 days before", PhotoPick.quick(front, "w12"))
	ok(PhotoPick.quick(front, "same") == {"then": "b", "now": "d"}, "same weight: the earliest within 1% of 79.2 kg is 79.0", PhotoPick.quick(front, "same"))
	ok(PhotoPick.quick([front[0]], "first").is_empty(), "one photo: no quick pick")
	ok(PhotoPick.quick_options(front).map(func(o): return str(o.id)) == ["first", "w4", "w12", "same"], "all four apply here")
	ok(PhotoPick.quick_id(front, "c", "d") == "w4" and PhotoPick.quick_id(front, "a", "c") == "", "which quick pick the pair on screen is")

	# --- the caption ---
	var c = PhotoPick.caption(body[0], body[4], "kg")
	ok(int(c.days) == 118 and str(c.apart) == "16 weeks, 6 days apart", "days apart, in weeks", [c.days, c.apart])
	ok(is_equal_approx(float(c.change_kg), -2.8) and str(c.change).begins_with("−") and str(c.change).contains("2.8"), "the weight change", c.change)
	ok(is_equal_approx(float(c.fat_change), -3.0) and str(c.fat_words) == "−3% body fat" or str(c.fat_words) == "−3.0% body fat", "body fat when both have it", c.fat_words)
	ok(PhotoPick.caption(body[1], body[2], "kg").fat_change == null, "no body fat change when one has none")
	ok(PhotoPick.apart_words(0) == "the same day" and PhotoPick.apart_words(9) == "9 days apart" and PhotoPick.apart_words(28) == "4 weeks apart", "apart in words")

	# --- the photo-day reminder ---
	ok(not bool(PhotoPick.reminder(body, "2026-12-20").due) and int(PhotoPick.reminder(body, "2026-12-20").days) == 23, "23 days: not yet")
	var rm = PhotoPick.reminder(body, "2026-12-25")
	ok(bool(rm.due) and int(rm.days) == 28 and str(rm.title) == "4 weeks since your last photos", "28 days: time for new photos", rm)
	ok(not bool(PhotoPick.reminder([body[3]], "2027-06-01").due), "never for a player with no photo")
	var lo = PhotoPick.last_of(body, "front", "2026-11-27", "d")
	ok(str(lo.id) == "pc" and str(lo.date) == "2026-10-30", "the last front photo before the one being edited", lo)

	# --- line-up ---
	ok(PhotoPick.is_plain(null) and PhotoPick.align_words({}) == "As it comes", "no transform: as it comes")
	var t = PhotoPick.nudge(PhotoPick.nudge(PhotoPick.nudge({}, "right", 3), "up", 2), "in", 4)
	ok(is_equal_approx(float(t.x), 0.03) and is_equal_approx(float(t.y), -0.02) and is_equal_approx(float(t.zoom), 1.08), "nudges add up", t)
	ok(PhotoPick.align_words(t) == "3% right · 2% up · zoom 108%", "said in words", PhotoPick.align_words(t))
	ok(PhotoPick.is_plain(PhotoPick.nudge(t, "reset")), "reset")
	ok(is_equal_approx(float(PhotoPick.clean_align({"x": 9, "zoom": 0.2}).x), 0.5) and is_equal_approx(float(PhotoPick.clean_align({"zoom": 0.2}).zoom), 1.0), "kept in range")
	var al = PhotoPick.with_align({"pa": {"x": 0.1}, "gone": {"x": 0.2}}, "pb", t, ["pa", "pb"])
	ok(al.has("pa") and al.has("pb") and not al.has("gone"), "stored for the photos the log still names", al)
	ok(not PhotoPick.with_align(al, "pb", {}).has("pb"), "put back as it comes: taken out")
	var dr = PhotoPick.dest_rect(Vector2(300, 400), Vector2(150, 200))
	ok(dr == Rect2(0, 0, 150, 200), "a 3:4 photo fills a 3:4 frame", dr)
	var dz = PhotoPick.dest_rect(Vector2(300, 400), Vector2(150, 200), {"x": 0.1, "y": 0.0, "zoom": 2.0})
	ok(is_equal_approx(dz.size.x, 300.0) and is_equal_approx(dz.position.x, -75.0 + 15.0), "zoomed about the middle, moved by a share of the frame", dz)
	print("PHOTOPICK: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
