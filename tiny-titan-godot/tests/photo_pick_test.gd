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

	# --- the reference, the archive, two points (2026-11-30) ---
	var st = {"photoRef": "2026-09-05", "photoArchive": ["c"]}
	ok(str(PhotoPick.ref_entry(body, "front", st).id) == "b", "the reference day's check-in")
	ok(str(PhotoPick.ref_entry(body, "side", st).id) == "a", "no side photo that day: the earliest one")
	ok(str(PhotoPick.ref_entry(body, "front", {}).id) == "a", "no reference day: the earliest")
	ok(PhotoPick.ref_entry(body, "back", st).is_empty(), "no back photo at all")
	ok(PhotoPick.shown(body, "front", st).map(func(e): return str(e.id)) == ["a", "b", "d"], "the archived check-in is not shown")
	ok(PhotoPick.shown(body, "front", st, true).size() == 4, "shown again with the archive")
	ok(PhotoPick.with_archive(st, "d", true) == ["c", "d"] and PhotoPick.with_archive(st, "c", false) == [], "archive and bring back")
	var pst = {"photoPoints": PhotoPick.with_points({}, "pa", [[0.44, 0.3], [0.46, 0.69]])}
	ok(PhotoPick.points_of(pst, "pa").size() == 2 and PhotoPick.points_of(pst, "pb").is_empty() and PhotoPick.points_of({"photoPoints": {"pa": [1, 2]}}, "pa").is_empty(), "two points kept per photo; anything else is none")
	ok(not PhotoPick.with_points(pst, "pa", []).has("pa"), "points taken off")
	# A transform found from points puts them where they were asked to go.
	var want = {"x": 0.04, "y": -0.03, "zoom": 1.2, "rot": 3.0}
	var src = [[0.45, 0.3], [0.47, 0.7]]
	var dst = [PhotoPick.apply(want, src[0]), PhotoPick.apply(want, src[1])]
	var got = PhotoPick.from_points(src, dst)
	ok(absf(float(got.x) - 0.04) < 0.002 and absf(float(got.y) + 0.03) < 0.002 and absf(float(got.zoom) - 1.2) < 0.002 and absf(float(got.rot) - 3.0) < 0.15 and not bool(got.short), "two points give the move, zoom and turn back", got)
	var back = [PhotoPick.apply(got, src[0]), PhotoPick.apply(got, src[1])]
	ok(Vector2(back[0][0], back[0][1]).distance_to(Vector2(dst[0][0], dst[0][1])) < 0.004 and Vector2(back[1][0], back[1][1]).distance_to(Vector2(dst[1][0], dst[1][1])) < 0.004, "and the points land there", [back, dst])
	var same = PhotoPick.from_points(src, src)
	ok(PhotoPick.is_plain(same), "the same points: as it comes", same)
	var close = PhotoPick.from_points([[0.4, 0.2], [0.4, 0.8]], [[0.4, 0.3], [0.4, 0.7]])
	ok(bool(close.short) and is_equal_approx(float(close.zoom), 1.0), "taken closer: the zoom stops at 1 and says so", close)
	var mid_pt = PhotoPick.apply(close, [0.4, 0.5])
	ok(absf(float(mid_pt[1]) - 0.5) < 0.002, "then the middle of the points goes on the middle of the others", mid_pt)
	var tex = Vector2(1080, 1920)
	var q = PhotoPick.apply(want, [0.3, 0.6], Vector2(3, 4), tex)
	var un = PhotoPick.unapply(want, q, Vector2(3, 4), tex)
	ok(absf(float(un[0]) - 0.3) < 0.0005 and absf(float(un[1]) - 0.6) < 0.0005, "a tap on the frame is found again on the photo (a tall photo, moved and turned)", un)
	var tall = PhotoPick.from_points([[0.45, 0.35], [0.46, 0.65]], dst, Vector2(3, 4), tex)
	var land = PhotoPick.apply(tall, [0.45, 0.35], Vector2(3, 4), tex)
	ok(Vector2(land[0], land[1]).distance_to(Vector2(dst[0][0], dst[0][1])) < 0.004, "a photo that is not 3:4 lines up too", [land, dst[0]])
	ok(PhotoPick.POINT_WORDS.has("front") and PhotoPick.POINT_WORDS.has("side") and PhotoPick.POINT_WORDS.has("back"), "words for every angle's points")
	print("PHOTOPICK: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
