class_name SetCaptions
extends Control
## Column names over an exercise's set rows, as a gym app's table has them: "SET", "REPS", "LB" (2026-12-18).
## Each name is centred over the control it names (the first open set row's tick key and number boxes), so it
## lines up whatever the row's keys measure. It is always as tall as one line, with or without names, so a row
## locked in or opened again moves nothing. Meta `set_captions` = the names shown, joined by "|".

const H = 16

var _cols = []


func _init() -> void:
	custom_minimum_size = Vector2(0, H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_meta("set_captions", "")


## `cols`: [[name, the control it stands over], ...]; a control that is null is left out.
func setup(cols: Array) -> void:
	for k in get_children():
		k.queue_free()
	_cols = []
	var said = PackedStringArray()
	for col in cols:
		if col[1] == null or str(col[0]) == "":
			continue
		var l = Kit.label(str(col[0]), 12, Pal.MUTED, true)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_cols.append({"label": l, "over": col[1]})
		said.append(str(col[0]))
	set_meta("set_captions", "|".join(said))
	set_process(not _cols.is_empty())
	_place()


func _process(_dt: float) -> void:
	_place()


func _place() -> void:
	if not is_inside_tree():
		return
	var last_end = -1000.0
	for c in _cols:
		var over = c.over
		var l: Label = c.label
		if not is_instance_valid(over) or not over.is_inside_tree() or not over.is_visible_in_tree():
			l.visible = false
			continue
		var w = l.get_minimum_size().x
		var x = over.global_position.x - global_position.x + (over.size.x - w) / 2.0
		# (never over the name before it, never past the card's edge)
		x = clampf(x, maxf(0.0, last_end + 4.0), maxf(0.0, size.x - w))
		var at = Vector2(roundf(x), 0)
		if l.position != at:
			l.position = at
		l.visible = true
		last_end = at.x + w
