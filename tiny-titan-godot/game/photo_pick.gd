class_name PhotoPick
extends RefCounted
## Progress photos, the pure part (no App, no files; added 2026-11-29): which check-ins have a photo of an
## angle, the quick picks of the then-and-now compare ("First vs latest", "4 weeks", "12 weeks", "Same
## weight"), the caption under a pair, the photo-day reminder, and the line-up transform of a photo.
##
## A check-in is a body entry of the save: {id, date, createdAt, weightKg?, bodyFatPct?, photos?: {front?,
## side?, back?}} (photo ids). `list` below is always the check-ins that have a photo of ONE angle, oldest
## first (`with_angle`).
##
## Line-up: a photo is shown in a 3:4 frame, cropped to fill it. So that two photos of a body sit on each
## other, a photo can carry a transform {x, y, zoom}: x and y move the picture by that share of the frame
## (-0.5 .. 0.5; x right, y down), zoom makes it bigger (1 .. 3). STORED in settings.photoAlign =
## {photo id: {x, y, zoom}}, only for photos that were moved (`with_align`). `dest_rect` is the one place
## that says where a photo is drawn in its frame.

## The photos are this many days old or more: time for new ones.
const REMIND_DAYS = 28
## "Same weight": within this share of the latest weight.
const SAME_WEIGHT = 0.01
## The quick picks, in the order shown. A pick with "days" is the check-in closest to that many days before
## the latest one, when one lies within "slack" days of it.
const QUICK = [
	{"id": "first", "label": "First vs latest"},
	{"id": "w4", "label": "4 weeks", "days": 28, "slack": 14},
	{"id": "w12", "label": "12 weeks", "days": 84, "slack": 28},
	{"id": "same", "label": "Same weight"},
]

const ZOOM_MIN = 1.0
const ZOOM_MAX = 3.0
const MOVE_MAX = 0.5
## One press of a nudge key.
const MOVE_STEP = 0.01
const ZOOM_STEP = 0.02
## A tilt (degrees, the picture turned clockwise; 2026-11-30, the user: "the angles are a bit funky"): at most ROT_MAX
## either way, ROT_STEP a press.
const ROT_MAX = 15.0
const ROT_STEP = 0.5


# ---------------------------------------------------------------------------
# Check-ins and their photos
# ---------------------------------------------------------------------------

## The photo id of a check-in's angle, or null.
static func photo_of(e, angle: String):
	if not (e is Dictionary):
		return null
	var ph = e.get("photos")
	if not (ph is Dictionary):
		return null
	var id = ph.get(angle)
	if id == null or str(id) == "":
		return null
	return str(id)


## How many photos a check-in has.
static func count(e) -> int:
	var n = 0
	for a in TT.PHOTO_KINDS:
		if photo_of(e, a) != null:
			n += 1
	return n


static func _before(a: Dictionary, b: Dictionary) -> bool:
	var da = str(a.get("date", ""))
	var db = str(b.get("date", ""))
	if da != db:
		return da < db
	return float(a.get("createdAt", 0)) < float(b.get("createdAt", 0))


## The check-ins oldest first (a copy of the list; the entries themselves are not copied).
static func sorted(body) -> Array:
	var out = []
	if not (body is Array):
		return out
	for e in body:
		if e is Dictionary and e.get("id") != null and str(e.get("date", "")) != "":
			out.append(e)
	TTUtil.stable_sort(out, func(a, b): return PhotoPick._before(a, b))
	return out


## The check-ins that have a photo of `angle`, oldest first.
static func with_angle(body, angle: String) -> Array:
	return sorted(body).filter(func(e): return PhotoPick.photo_of(e, angle) != null)


## Where the check-in with this id is in `list`, or -1.
static func index_of(list: Array, id) -> int:
	if id == null or str(id) == "":
		return -1
	for i in range(list.size()):
		if str(list[i].get("id", "")) == str(id):
			return i
	return -1


## A check-in's weight in kg, or 0.0 when it has none.
static func weight_of(e) -> float:
	if not (e is Dictionary):
		return 0.0
	var w = e.get("weightKg")
	if w is int or w is float:
		return maxf(0.0, float(w))
	return 0.0


## A check-in's body fat in percent, or 0.0 when it has none.
static func fat_of(e) -> float:
	if not (e is Dictionary):
		return 0.0
	var f = e.get("bodyFatPct")
	if f is int or f is float:
		return maxf(0.0, float(f))
	return 0.0


# ---------------------------------------------------------------------------
# The pair being compared
# ---------------------------------------------------------------------------

## The two check-ins shown: the ones with these ids, else the first and the latest. {"then": entry or
## null, "now": entry or null}; both null when `list` is empty.
static func resolve(list: Array, then_id, now_id) -> Dictionary:
	if list.is_empty():
		return {"then": null, "now": null}
	var ti = index_of(list, then_id)
	var ni = index_of(list, now_id)
	return {"then": list[ti if ti >= 0 else 0], "now": list[ni if ni >= 0 else list.size() - 1]}


## The id of the check-in `dir` places from `id` in `list` (-1 earlier, 1 later); the same id at an end.
static func step(list: Array, id, dir: int) -> String:
	if list.is_empty():
		return ""
	var i = index_of(list, id)
	if i < 0:
		i = 0 if dir < 0 else list.size() - 1
	i = clampi(i + dir, 0, list.size() - 1)
	return str(list[i].id)


## A quick pick as the two check-in ids it stands for: {"then": id, "now": id}, or {} when it does not
## apply to this list (fewer than two photos, no check-in near that many weeks back, no check-in at the
## same weight).
static func quick(list: Array, id: String) -> Dictionary:
	if list.size() < 2:
		return {}
	var latest = list[list.size() - 1]
	var then = null
	match id:
		"first":
			then = list[0]
		"same":
			var w = weight_of(latest)
			if w <= 0.0:
				return {}
			# The EARLIEST check-in at that weight: the longest stretch at the same weight.
			for i in range(list.size() - 1):
				var wi = weight_of(list[i])
				if wi > 0.0 and absf(wi - w) <= w * SAME_WEIGHT:
					then = list[i]
					break
		_:
			var spec = null
			for q in QUICK:
				if str(q.id) == id and q.has("days"):
					spec = q
			if spec == null:
				return {}
			var best = -1
			for i in range(list.size() - 1):
				var back = Dates.days_between(str(list[i].date), str(latest.date))
				var off = absi(back - int(spec.days))
				if off <= int(spec.slack) and (best < 0 or off < best):
					best = off
					then = list[i]
	if then == null or str(then.id) == str(latest.id):
		return {}
	return {"then": str(then.id), "now": str(latest.id)}


## The quick picks that apply to this list: [{"id", "label", "then", "now"}], in QUICK's order.
static func quick_options(list: Array) -> Array:
	var out = []
	for q in QUICK:
		var pair = quick(list, str(q.id))
		if pair.is_empty():
			continue
		out.append({"id": str(q.id), "label": str(q.label), "then": pair.then, "now": pair.now})
	return out


## Which quick pick the pair on screen is ("" when none): the first in QUICK's order that gives it.
static func quick_id(list: Array, then_id, now_id) -> String:
	for o in quick_options(list):
		if str(o.then) == str(then_id) and str(o.now) == str(now_id):
			return str(o.id)
	return ""


# ---------------------------------------------------------------------------
# Words
# ---------------------------------------------------------------------------

## "12 weeks apart", "9 days apart", "3 weeks, 2 days apart", "the same day".
static func apart_words(days: int) -> String:
	var d = absi(days)
	if d == 0:
		return "the same day"
	if d < 14:
		return "%d day%s apart" % [d, "" if d == 1 else "s"]
	var w = int(d / 7.0)
	var r = d - w * 7
	if r == 0:
		return "%d weeks apart" % w
	return "%d weeks, %d day%s apart" % [w, r, "" if r == 1 else "s"]


static func _signed(delta: float, text: String) -> String:
	return ("+" if delta > 0.0 else ("−" if delta < 0.0 else "±")) + text


## What stands under a pair: {"days" (then to now), "apart" (words), "then_date", "now_date" (words),
## "then_weight", "now_weight" ("" when not weighed), "change_kg" (null unless both were weighed),
## "change" ("−4.2 lb", ""), "then_fat", "now_fat" ("22.5%", ""), "fat_change" (points, null unless both
## have it), "fat_words" ("−4.3% body fat", "")}. `wu` is the player's weight unit ("kg" | "lb").
static func caption(then_e, now_e, wu: String) -> Dictionary:
	var fmt = {"month": "short", "day": "numeric", "year": "numeric"}
	var out = {"days": 0, "apart": "", "then_date": "", "now_date": "", "then_weight": "", "now_weight": "", "change_kg": null,
		"change": "", "then_fat": "", "now_fat": "", "fat_change": null, "fat_words": ""}
	if not (then_e is Dictionary) or not (now_e is Dictionary):
		return out
	out.days = Dates.days_between(str(then_e.date), str(now_e.date))
	out.apart = apart_words(int(out.days))
	out.then_date = Dates.format_date(str(then_e.date), fmt)
	out.now_date = Dates.format_date(str(now_e.date), fmt)
	var tw = weight_of(then_e)
	var nw = weight_of(now_e)
	if tw > 0.0:
		out.then_weight = Fmt.fmt_weight(tw, wu)
	if nw > 0.0:
		out.now_weight = Fmt.fmt_weight(nw, wu)
	if tw > 0.0 and nw > 0.0:
		var d = nw - tw
		out.change_kg = d
		out.change = _signed(d, Fmt.fmt_weight(absf(d), wu))
	var tf = fat_of(then_e)
	var nf = fat_of(now_e)
	if tf > 0.0:
		out.then_fat = Fmt.fmt_num(tf, 1) + "%"
	if nf > 0.0:
		out.now_fat = Fmt.fmt_num(nf, 1) + "%"
	if tf > 0.0 and nf > 0.0:
		var fd = nf - tf
		out.fat_change = fd
		out.fat_words = _signed(fd, Fmt.fmt_num(absf(fd), 1)) + "% body fat"
	return out


## One check-in in words: "Mon, Nov 20, 2026 · 181 lb · 18.2%" (the weight and body fat when it has them).
static func entry_words(e, wu: String, with_weekday: bool = true) -> String:
	if not (e is Dictionary):
		return ""
	var fmt = {"month": "short", "day": "numeric", "year": "numeric"}
	if with_weekday:
		fmt["weekday"] = "short"
	var bits = [Dates.format_date(str(e.date), fmt)]
	if weight_of(e) > 0.0:
		bits.append(Fmt.fmt_weight(weight_of(e), wu))
	if fat_of(e) > 0.0:
		bits.append(Fmt.fmt_num(fat_of(e), 1) + "%")
	return " · ".join(PackedStringArray(bits))


# ---------------------------------------------------------------------------
# Photo day
# ---------------------------------------------------------------------------

## The date of the latest check-in with a photo, on or before `today` ("" when there is none).
static func last_photo_date(body, today: String) -> String:
	var last = ""
	for e in sorted(body):
		if count(e) > 0 and str(e.date) <= today and str(e.date) > last:
			last = str(e.date)
	return last


## Is it time for new photos? {"due", "days" (since the last check-in with a photo; -1 when there is
## none), "weeks", "last" (its date, ""), "weekday" (the day of the week the last ones were taken on:
## "Sunday", ""), "title", "words"}. Due when the last photos are REMIND_DAYS old or more; never due
## for a player who has no photo yet.
static func reminder(body, today: String) -> Dictionary:
	var out = {"due": false, "days": -1, "weeks": 0, "last": "", "weekday": "", "title": "", "words": ""}
	var last = last_photo_date(body, today)
	if last == "":
		return out
	var days = Dates.days_between(last, today)
	out.last = last
	out.days = days
	out.weeks = int(days / 7.0)
	out.weekday = Dates.format_date(last, {"weekday": "long"})
	out.due = days >= REMIND_DAYS
	if out.due:
		out.title = "%d weeks since your last photos" % int(out.weeks)
		out.words = "Same spot, same light: take today's."
	return out


## The last photo of `angle` taken on or before `date` (a check-in being edited leaves itself out with `skip_id`):
## {"id" (photo), "date", "entry" (check-in id)}, or {} when there is none.
static func last_of(body, angle: String, date: String, skip_id = null) -> Dictionary:
	var best = {}
	for e in with_angle(body, angle):
		if skip_id != null and str(e.id) == str(skip_id):
			continue
		if str(e.date) > date:
			continue
		best = {"id": photo_of(e, angle), "date": str(e.date), "entry": str(e.id)}
	return best


# ---------------------------------------------------------------------------
# Line-up
# ---------------------------------------------------------------------------

## A transform as it is used: every field there and inside its range. Anything that is not one: no change.
static func clean_align(t) -> Dictionary:
	var out = {"x": 0.0, "y": 0.0, "zoom": 1.0, "rot": 0.0}
	if not (t is Dictionary):
		return out
	var r = t.get("rot")
	if r is int or r is float:
		out.rot = clampf(snappedf(float(r), 0.1), -ROT_MAX, ROT_MAX)
	for k in ["x", "y"]:
		var v = t.get(k)
		if v is int or v is float:
			out[k] = clampf(snappedf(float(v), 0.001), -MOVE_MAX, MOVE_MAX)
	var z = t.get("zoom")
	if z is int or z is float:
		out.zoom = clampf(snappedf(float(z), 0.001), ZOOM_MIN, ZOOM_MAX)
	return out


## Is this the photo as it comes (not moved, not zoomed)?
static func is_plain(t) -> bool:
	var c = clean_align(t)
	return absf(float(c.x)) < 0.0005 and absf(float(c.y)) < 0.0005 and absf(float(c.zoom) - 1.0) < 0.0005 and absf(float(c.rot)) < 0.05


## The transform of a photo out of the stored ones (settings.photoAlign).
static func align_of(aligns, id) -> Dictionary:
	if not (aligns is Dictionary) or id == null:
		return clean_align(null)
	return clean_align(aligns.get(str(id)))


## The stored transforms with this photo's set to `t` (a copy). A photo put back as it comes is taken out;
## with `keep_ids` (the photo ids the log still names) the transforms of photos that are gone go too.
static func with_align(aligns, id, t, keep_ids = null) -> Dictionary:
	var out = {}
	if aligns is Dictionary:
		for k in aligns:
			if keep_ids is Array and not keep_ids.has(str(k)) and str(k) != str(id):
				continue
			if not is_plain(aligns[k]):
				out[str(k)] = clean_align(aligns[k])
	if id != null and str(id) != "":
		if is_plain(t):
			out.erase(str(id))
		else:
			out[str(id)] = clean_align(t)
	return out


## A transform after one press of a nudge key: "left", "right", "up", "down" (the picture moves that way),
## "in", "out" (zoom), "reset". `times` presses at once.
static func nudge(t, dir: String, times: int = 1) -> Dictionary:
	var c = clean_align(t)
	match dir:
		"left":
			c.x = float(c.x) - MOVE_STEP * times
		"right":
			c.x = float(c.x) + MOVE_STEP * times
		"up":
			c.y = float(c.y) - MOVE_STEP * times
		"down":
			c.y = float(c.y) + MOVE_STEP * times
		"in":
			c.zoom = float(c.zoom) + ZOOM_STEP * times
		"out":
			c.zoom = float(c.zoom) - ZOOM_STEP * times
		"cw":
			c.rot = float(c.rot) + ROT_STEP * times
		"ccw":
			c.rot = float(c.rot) - ROT_STEP * times
		"reset":
			return clean_align(null)
	return clean_align(c)


## A transform in words: "As it comes", "3% right · 2% up · zoom 108%".
static func align_words(t) -> String:
	if is_plain(t):
		return "As it comes"
	var c = clean_align(t)
	var bits = []
	var px = int(round(float(c.x) * 100.0))
	var py = int(round(float(c.y) * 100.0))
	if px != 0:
		bits.append("%d%% %s" % [absi(px), "right" if px > 0 else "left"])
	if py != 0:
		bits.append("%d%% %s" % [absi(py), "down" if py > 0 else "up"])
	var z = int(round(float(c.zoom) * 100.0))
	if z != 100:
		bits.append("zoom %d%%" % z)
	if absf(float(c.rot)) >= 0.05:
		bits.append("turned %s° %s" % [TTUtil.num_str(absf(float(c.rot))), "right" if float(c.rot) > 0.0 else "left"])
	if bits.is_empty():
		return "As it comes"
	return " · ".join(PackedStringArray(bits))


## The transform with its move kept so the picture still covers the whole frame (no dark band at an edge): at zoom 1
## a 3:4 photo cannot move at all, zoomed in it can move as far as it overhangs (2026-12-03, framing by hand). The
## turn is left out of the sum (a few degrees).
static func covered(t, frame: Vector2 = Vector2(3, 4), tex: Vector2 = Vector2(3, 4)) -> Dictionary:
	var c = clean_align(t)
	var r0 = dest_rect(tex, frame, {"x": 0.0, "y": 0.0, "zoom": c.zoom})
	var mx = maxf(0.0, (r0.size.x - frame.x) / 2.0) / frame.x
	var my = maxf(0.0, (r0.size.y - frame.y) / 2.0) / frame.y
	c.x = clampf(float(c.x), -mx, mx)
	c.y = clampf(float(c.y), -my, my)
	return c


## The transform after a finger moved the picture by `d` (shares of the frame), turned back by the picture's own turn
## so it follows the finger, and kept covering the frame.
static func panned(t, d: Vector2, frame: Vector2 = Vector2(3, 4), tex: Vector2 = Vector2(3, 4)) -> Dictionary:
	var c = clean_align(t)
	var m = d.rotated(-deg_to_rad(float(c.rot)))
	c.x = float(c.x) + m.x
	c.y = float(c.y) + m.y
	return covered(c, frame, tex)


## Where a picture of `tex_size` is drawn in a frame of `frame` with transform `t`: cropped to fill the
## frame, made `zoom` times bigger about the frame's middle, moved by x and y shares of the frame. (The
## frame clips what falls outside it; a photo moved far shows the frame's own dark ground at its edge.)
static func dest_rect(tex_size: Vector2, frame: Vector2, t = null) -> Rect2:
	if tex_size.x <= 0.0 or tex_size.y <= 0.0 or frame.x <= 0.0 or frame.y <= 0.0:
		return Rect2(Vector2.ZERO, frame)
	var c = clean_align(t)
	var k = maxf(frame.x / tex_size.x, frame.y / tex_size.y) * float(c.zoom)
	var w = tex_size.x * k
	var h = tex_size.y * k
	return Rect2((frame.x - w) / 2.0 + float(c.x) * frame.x, (frame.y - h) / 2.0 + float(c.y) * frame.y, w, h)


# ---------------------------------------------------------------------------
# The reference, the archive and two points (2026-11-30, the user: "Can you use the first day of pictures as
# reference for future ones? The other ones can be deleted or just archived somewhere so it's not as cluttered...
# undo the edits... I will just take my pictures as close to that as possible from now on")
# ---------------------------------------------------------------------------

const REF_KEY = "photoRef"
const ARCHIVE_KEY = "photoArchive"
const POINTS_KEY = "photoPoints"

## What to tap, a pose's two points (upper first): [words, short].
const POINT_WORDS = {
	"front": [["between your eyes", "eyes"], ["your belly button", "belly button"]],
	"side": [["the back of your shoulder", "shoulder"], ["the front of your waistband", "waistband"]],
	"back": [["the back of your neck, at the hairline", "neck"], ["the middle of your waistband", "waistband"]],
	"relaxed": [["between your eyes", "eyes"], ["your belly button", "belly button"]],
}


## The check-in ids whose photos are archived (hidden from the compares, kept in the log and its backups).
static func archived(settings: Dictionary) -> Array:
	var a = settings.get(ARCHIVE_KEY, [])
	return a.map(func(x): return str(x)) if a is Array else []


## The check-ins with a photo of `angle`, oldest first, without the archived ones (unless `with_archived`).
static func shown(body, angle: String, settings: Dictionary, with_archived: bool = false) -> Array:
	var gone = archived(settings)
	return with_angle(body, angle).filter(func(e): return with_archived or not gone.has(str(e.id)))


## The archive with a check-in put in or taken out.
static func with_archive(settings: Dictionary, entry_id: String, on: bool) -> Array:
	var out = archived(settings).filter(func(x): return x != entry_id)
	if on:
		out.append(entry_id)
	return out


## The reference check-in for `angle`: the one of the reference day (settings.photoRef) with a photo of it, else the
## earliest with one. {} when there is none.
static func ref_entry(body, angle: String, settings: Dictionary) -> Dictionary:
	var list = with_angle(body, angle)
	if list.is_empty():
		return {}
	var day = str(settings.get(REF_KEY, ""))
	for e in list:
		if str(e.date) == day:
			return e
	return list[0]


## A photo's two points ([[x, y], [x, y]] in shares of the picture, upper first), or [].
static func points_of(settings: Dictionary, photo_id) -> Array:
	var all = settings.get(POINTS_KEY, {})
	if not (all is Dictionary) or photo_id == null:
		return []
	var p = all.get(str(photo_id))
	if not (p is Array) or p.size() != 2:
		return []
	for q in p:
		if not (q is Array) or q.size() != 2:
			return []
	return [[float(p[0][0]), float(p[0][1])], [float(p[1][0]), float(p[1][1])]]


## The stored points with this photo's set ([] takes them off).
static func with_points(settings: Dictionary, photo_id: String, pts: Array) -> Dictionary:
	var all = settings.get(POINTS_KEY, {})
	var out = all.duplicate(true) if all is Dictionary else {}
	if pts.size() == 2:
		out[photo_id] = [[snappedf(float(pts[0][0]), 0.0001), snappedf(float(pts[0][1]), 0.0001)], [snappedf(float(pts[1][0]), 0.0001), snappedf(float(pts[1][1]), 0.0001)]]
	else:
		out.erase(photo_id)
	return out


## Where a point of a photo (shares of the picture) is drawn in a frame of `frame` with transform `t`, as shares of the
## frame (the same steps as dest_rect and PhotoFrame's turn: zoom about the middle, move, turn about the middle).
static func apply(t, p: Array, frame: Vector2 = Vector2(3, 4), tex: Vector2 = Vector2(3, 4)) -> Array:
	var r = dest_rect(tex, frame, t)
	var d = r.position + Vector2(float(p[0]) * r.size.x, float(p[1]) * r.size.y)
	var rot = deg_to_rad(float(clean_align(t).rot))
	var mid = frame / 2.0
	var q = mid + (d - mid).rotated(rot)
	return [q.x / frame.x, q.y / frame.y]


## The other way round: the point of the photo (shares of the picture) drawn at `q` (shares of the frame).
static func unapply(t, q: Array, frame: Vector2 = Vector2(3, 4), tex: Vector2 = Vector2(3, 4)) -> Array:
	var r = dest_rect(tex, frame, t)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return [0.5, 0.5]
	var rot = deg_to_rad(float(clean_align(t).rot))
	var mid = frame / 2.0
	var d = mid + (Vector2(float(q[0]) * frame.x, float(q[1]) * frame.y) - mid).rotated(-rot)
	return [(d.x - r.position.x) / r.size.x, (d.y - r.position.y) / r.size.y]


## The transform that draws a photo's two points `src` where `dst` are (shares of the frame): its size from how far
## apart they are, its turn from the angle between them, then the move. {x, y, zoom, rot, short (the photo had to be
## shrunk: it was taken closer, and the zoom stops at 1), far}. `frame` the frame's shape (3:4).
static func from_points(src: Array, dst: Array, frame: Vector2 = Vector2(3, 4), tex: Vector2 = Vector2(3, 4)) -> Dictionary:
	# (where the two points are with the photo as it comes: a photo that is not 3:4 is cropped to fill the frame)
	var pa = apply(null, src[0], frame, tex)
	var pb = apply(null, src[1], frame, tex)
	var a = Vector2(float(pa[0]) * frame.x, float(pa[1]) * frame.y)
	var b = Vector2(float(pb[0]) * frame.x, float(pb[1]) * frame.y)
	var ra = Vector2(float(dst[0][0]) * frame.x, float(dst[0][1]) * frame.y)
	var rb = Vector2(float(dst[1][0]) * frame.x, float(dst[1][1]) * frame.y)
	var v = b - a
	var rv = rb - ra
	if v.length() < 1e-6 or rv.length() < 1e-6:
		return clean_align(null)
	var z = rv.length() / v.length()
	var th = rv.angle() - v.angle()
	var short = z < ZOOM_MIN - 0.005
	z = clampf(z, ZOOM_MIN, ZOOM_MAX)
	var mid = frame / 2.0
	# The middle of the two points goes onto the middle of the other two (when the zoom had to stop at 1, the error
	# is shared by both): rm = mid + R(th) * ((m - mid) * z + t)  ->  t = R(-th) * (rm - mid) - (m - mid) * z
	var m = (a + b) / 2.0
	var rm = (ra + rb) / 2.0
	var t = (rm - mid).rotated(-th) - (m - mid) * z
	var out = clean_align({"x": t.x / frame.x, "y": t.y / frame.y, "zoom": z, "rot": rad_to_deg(th)})
	out["short"] = short
	return out
