class_name LiftBars
extends ChartBase
## One lift, one bar a day it was done (2026-11-30, the user: "The charts... are all kind of weird. Want it to be really
## easy to... look at all the days it's been done, the max weight, the max tonnage"). No line, no hover: each bar says
## its number on top, a record is gold (the best ever's number in gold), the phone note's day green, and a TAP on a bar picks it
## (the page then says that day under the chart). Evenly spaced by workout, not by date, so a busy week and a gap of a
## month take the same room.
##
##   setup(points, opts)
##     points: [{"date", "value", "label" (on the bar), "record": bool, "note": bool}], oldest first
##     opts:   {"color", "picked": index, "on_pick": Callable(index), "unit": a word under the top value}

const H = 168.0
const PAD_T = 22.0
const PAD_B = 22.0
const PAD_X = 8.0

var points = []
var color = Pal.LIFT
var picked = -1
var on_pick = Callable()
var lo = 0.0
var hi = 1.0
var best_i = -1


func setup(pts: Array, opts: Dictionary = {}) -> void:
	points = pts
	color = opts.get("color", Pal.LIFT)
	picked = int(opts.get("picked", pts.size() - 1))
	on_pick = opts.get("on_pick", Callable())
	custom_minimum_size = Vector2(0, H)
	tooltip_text = "Tap a bar to see that day"
	if points.is_empty():
		return
	var ys = points.map(func(p): return float(p.value))
	var mn = ys.min()
	var mx = ys.max()
	best_i = ys.rfind(mx)
	hi = mx
	# The bars rise from a little under the lowest day (from 0 when the days differ a lot), so a change of a few
	# pounds on a heavy lift is still seen.
	lo = 0.0 if mn <= 0.0 or mn < mx * 0.5 else mn * 0.8
	if hi - lo < 1e-9:
		lo = hi * 0.5 if hi > 0.0 else 0.0
		if hi <= 0.0:
			hi = 1.0
	queue_redraw()


func _slot_w() -> float:
	return (size.x - PAD_X * 2.0) / float(maxi(1, points.size()))


func _bar_rect(i: int) -> Rect2:
	var sw = _slot_w()
	var bw = clampf(floorf(sw * 0.7), 3.0, 40.0)
	var x = PAD_X + sw * i + (sw - bw) / 2.0
	var bottom = H - PAD_B
	var top_room = H - PAD_T - PAD_B
	var v = float(points[i].value)
	var bh = maxf(4.0, roundf((v - lo) / maxf(1e-9, hi - lo) * (top_room - 8.0)) + 6.0)
	return Rect2(roundf(x), bottom - bh, bw, bh)


func hit_test(pos: Vector2) -> int:
	if points.is_empty():
		return -1
	var i = int(floor((pos.x - PAD_X) / _slot_w()))
	return clampi(i, 0, points.size() - 1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var i = hit_test(event.position)
		if i >= 0:
			accept_event()
			pick(i)


## Picks bar `i` (as a tap does) and tells the page.
func pick(i: int) -> void:
	if i < 0 or i >= points.size():
		return
	if i != picked:
		Sfx.tick()
	picked = i
	queue_redraw()
	if on_pick.is_valid():
		on_pick.call(i)


func _draw() -> void:
	if points.is_empty():
		return
	var bottom = H - PAD_B
	draw_well(Rect2(PAD_X, PAD_T - 14.0, size.x - PAD_X * 2.0, bottom - PAD_T + 14.0))
	var sw = _slot_w()
	var widest = 0.0
	for p in points:
		widest = maxf(widest, text_w(str(p.get("label", "")), 11, true))
	var wide = sw >= widest + 4.0
	for i in range(points.size()):
		var p = points[i]
		var r = _bar_rect(i)
		var col = color
		if bool(p.get("note", false)):
			col = Pal.GOOD
		elif bool(p.get("record", false)):
			col = Pal.ACCENT
		if i == picked:
			draw_rect(r.grow(2.0), Pal.CREAM)
		block(r, col)
	# The numbers on top: every bar's when there is room, else the picked one, the best ever and the last, in that
	# order, never one over another.
	var order = []
	if wide:
		order = range(points.size())
	else:
		for i in [picked, best_i, points.size() - 1]:
			if i >= 0 and not order.has(i):
				order.append(i)
	var taken = []
	for i in order:
		var lab = str(points[i].get("label", ""))
		if lab == "":
			continue
		var r2 = _bar_rect(i)
		var fs = 11
		var w = text_w(lab, fs, true)
		var cx = clampf(r2.position.x + r2.size.x / 2.0, PAD_X + w / 2.0, size.x - PAD_X - w / 2.0)
		var box = Rect2(cx - w / 2.0 - 1.0, r2.position.y - 16.0, w + 2.0, 14.0)
		if taken.any(func(o): return o.intersects(box)):
			continue
		taken.append(box)
		txt(cx, r2.position.y - 4.0, lab, Pal.GOLD_TEXT if i == best_i else Pal.CREAM, 1, fs, true)
	# The first and the last day under the bars.
	var first = Dates.format_date(str(points[0].date), {"month": "short", "day": "numeric"})
	var last = Dates.format_date(str(points[points.size() - 1].date), {"month": "short", "day": "numeric"})
	txt(PAD_X, H - 6.0, first, Pal.CREAM, 0, 11, true)
	if points.size() > 1:
		txt(size.x - PAD_X, H - 6.0, last, Pal.CREAM, 2, 11, true)
