class_name PlanBars
extends ChartBase
## A training plan week by week as bars (2026-12-18, the Run tab): each bar is what the plan asks (pale: the long
## run, or the week's miles) with what was run filled in from the bottom (green = as planned, orange = short of it),
## a red foot for a week that was missed, the race in gold, this week marked under its bar. Phases are bands
## behind the bars with their names on top. No hover: a TAP picks a bar (the page says that week under the chart).
##
##   setup(bars, opts)
##     bars: [{"m" (planned), "done" (run, 0 = not yet), "state" (done | short | missed | open | today | todo |
##             skipped), "cutback", "phase", "race", "now"}]
##     opts: {"picked": index, "on_pick": Callable(index), "fmt": Callable(m) -> String, "color"}

const H = 150.0
const PAD_T = 30.0
const PAD_B = 12.0
const PAD_X = 4.0

var bars = []
var picked = -1
var on_pick = Callable()
var fmt = Callable()
var color = Pal.RUN
var top = 1.0


func setup(list: Array, opts: Dictionary = {}) -> void:
	bars = list
	picked = int(opts.get("picked", -1))
	on_pick = opts.get("on_pick", Callable())
	fmt = opts.get("fmt", Callable())
	color = opts.get("color", Pal.RUN)
	custom_minimum_size = Vector2(0, H)
	tooltip_text = "Tap a bar to see that week"
	set_meta("plan_bars", bars.size())
	top = 1.0
	for b in bars:
		top = maxf(top, maxf(float(b.m), float(b.get("done", 0.0))))
	queue_redraw()


func _slot_w() -> float:
	return (size.x - PAD_X * 2.0) / float(maxi(1, bars.size()))


func _bar_rect(i: int, m: float) -> Rect2:
	var sw = _slot_w()
	var bw = clampf(floorf(sw * 0.74), 2.0, 26.0)
	var x = PAD_X + sw * i + (sw - bw) / 2.0
	var bottom = H - PAD_B
	var bh = maxf(2.0, roundf(m / top * (H - PAD_T - PAD_B)))
	return Rect2(roundf(x), bottom - bh, bw, bh)


func hit_test(pos: Vector2) -> int:
	if bars.is_empty():
		return -1
	return clampi(int(floor((pos.x - PAD_X) / _slot_w())), 0, bars.size() - 1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var i = hit_test(event.position)
		if i >= 0:
			accept_event()
			pick(i)


func pick(i: int) -> void:
	if i == picked or i < 0 or i >= bars.size():
		return
	picked = i
	Sfx.tap()
	queue_redraw()
	if on_pick.is_valid():
		on_pick.call(i)


func _draw() -> void:
	if bars.is_empty():
		return
	var sw = _slot_w()
	var bottom = H - PAD_B
	# The phases: a faint band behind every other one, its name on top where it fits.
	var from = 0
	var band = 0
	for i in range(1, bars.size() + 1):
		if i < bars.size() and str(bars[i].get("phase", "")) == str(bars[from].get("phase", "")):
			continue
		var x0 = PAD_X + sw * from
		var x1 = PAD_X + sw * i
		if band % 2 == 1:
			draw_rect(Rect2(x0, 12.0, x1 - x0, bottom - 12.0), Pal.with_alpha(Pal.MUTED, 0.1))
		var name = str(bars[from].get("phase", ""))
		if name != "" and text_w(name, 10, true) < x1 - x0 - 4.0:
			txt(x0 + 3.0, 10.0, name, Pal.MUTED, 0, 10, true)
		elif name != "" and text_w(name.left(5), 10, true) < x1 - x0 - 2.0:
			txt(x0 + 2.0, 10.0, name.left(5), Pal.MUTED, 0, 10, true)
		from = i
		band += 1
	draw_line(Vector2(PAD_X, bottom), Vector2(size.x - PAD_X, bottom), Pal.with_alpha(Pal.MUTED, 0.5), 1.0)
	for i in range(bars.size()):
		var b = bars[i]
		var r = _bar_rect(i, float(b.m))
		var race = bool(b.get("race", false))
		var pale = Pal.with_alpha(Pal.ACCENT if race else color, 0.55 if race else (0.2 if bool(b.get("cutback", false)) else 0.34))
		draw_rect(r, pale)
		var done = float(b.get("done", 0.0))
		if done > 0.0:
			var dr = _bar_rect(i, minf(done, top))
			draw_rect(dr, Pal.GOOD if str(b.state) == "done" else Pal.ACCENT2)
		elif str(b.get("state", "")) == "missed":
			draw_rect(Rect2(r.position.x, bottom - 3.0, r.size.x, 3.0), Pal.DANGER)
		if bool(b.get("now", false)):
			# This week: a small mark under its bar.
			var cx = r.position.x + r.size.x / 2.0
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 4.0, bottom + 9.0), Vector2(cx + 4.0, bottom + 9.0), Vector2(cx, bottom + 3.0)]), Pal.TEXT)
		if i == picked:
			draw_rect(Rect2(r.position - Vector2(1, 1), r.size + Vector2(2, 2)), Pal.TEXT, false, 2.0)
			if fmt.is_valid():
				var words = str(fmt.call(float(b.m)))
				var w = text_w(words, 11, true)
				var tx = clampf(r.position.x + r.size.x / 2.0 - w / 2.0, 0.0, maxf(0.0, size.x - w))
				txt(tx, maxf(22.0, r.position.y - 4.0), words, Pal.TEXT, 0, 11, true)
