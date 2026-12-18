class_name WeightSpark
extends Control
## A small line of the latest weigh-ins for the Hero tab's BODY card (2026-12-17): oldest on the left, the newest a lit
## dot at the right end, with the lowest and the highest said at its sides so the line has a scale. No hover, no tap.
##
##   setup(points, fmt)   points: [{date, kg}] oldest first; fmt: Callable(kg) -> String ("171.5 lb")

const H = 40.0
const PAD = 5.0

var points = []
var fmt: Callable = Callable()


func setup(pts: Array, f: Callable) -> void:
	points = pts
	fmt = f
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(80, H)
	# (the line is drawn on the card's own paper: Ink reads the words' surface from the card)
	set_meta("weight_spark", points.size())


func _draw() -> void:
	if points.size() < 2:
		return
	var lo = INF
	var hi = -INF
	for p in points:
		lo = minf(lo, float(p.kg))
		hi = maxf(hi, float(p.kg))
	var span = maxf(hi - lo, 0.2)
	var d0 = str(points[0].date)
	var days = maxf(1.0, float(Dates.days_between(d0, str(points[points.size() - 1].date))))
	var w = size.x - PAD * 2.0
	var h = size.y - PAD * 2.0
	var line = PackedVector2Array()
	for p in points:
		var x = PAD + w * float(Dates.days_between(d0, str(p.date))) / days
		var y = PAD + h * (1.0 - (float(p.kg) - lo) / span)
		line.append(Vector2(roundf(x), roundf(y)))
	# A faint floor and ceiling, then the line and a dot a weigh-in.
	draw_line(Vector2(PAD, PAD), Vector2(size.x - PAD, PAD), Pal.with_alpha(Pal.MUTED, 0.22), 1.0)
	draw_line(Vector2(PAD, size.y - PAD), Vector2(size.x - PAD, size.y - PAD), Pal.with_alpha(Pal.MUTED, 0.22), 1.0)
	draw_polyline(line, Pal.with_alpha(Pal.TEXT, 0.55), 2.0)
	for i in range(line.size()):
		var last = i == line.size() - 1
		var r = 3.0 if last else 2.0
		if last:
			draw_rect(Rect2(line[i] - Vector2(r + 1.0, r + 1.0), Vector2(r * 2.0 + 2.0, r * 2.0 + 2.0)), Pal.OUTLINE)
		draw_rect(Rect2(line[i] - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), Pal.GOOD if last else Pal.with_alpha(Pal.TEXT, 0.7))
