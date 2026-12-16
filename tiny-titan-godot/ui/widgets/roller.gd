class_name Roller
extends Control
## A wheel of words, swiped up and down (2026-12-15, the user: "make it a little dial that you can swipe up and down
## like a lotto machine roller"). The word in the middle window is the one picked. A swipe spins it and it slows down
## and settles on a word, a click on each word it passes; a tap on a word above or below brings that one to the
## middle; a mouse's wheel turns it a word at a time. Drawn in a dark well with a gold window, words fading and
## shrinking towards the edges as on a drum.
##
## A finger's drag comes from TouchScroll (meta `tt_pan` + `pan_by`), a mouse's through `_gui_input`; the clicks
## TouchScroll makes for a tap arrive with device MY_DEVICE. `picked(index)` once it comes to rest on another word.
## Metas for tests: `roller` = its id, `roller_value` = the word in the window.

signal picked(index: int)

const ROWS = 5
## Speed lost a second, as a share (a spin of a few words, not a whole lap).
const FRICTION = 5.0
const SNAP = 14.0
const TAP_PX = 6.0

var items: Array = []
## What an empty word ("") is shown as: "Plain", "No brand".
var blank: String = "None"
var index: int = 0
var accent: Color = Pal.ACCENT
var dim: bool = false
var id: String = ""

var _pos: float = 0.0
var _vel: float = 0.0
var _drag: bool = false
var _samples: Array = []
var _from = null
var _moved: float = 0.0
var _last_tick: int = 0
var _settled: bool = true


static func make(p_id: String, p_items: Array, at: int, p_blank: String = "None", p_accent = null) -> Roller:
	var r = Roller.new()
	r.id = p_id
	r.items = p_items.duplicate()
	r.blank = p_blank
	r.index = clampi(at, 0, maxi(0, p_items.size() - 1))
	r._pos = float(r.index)
	if p_accent is Color:
		r.accent = p_accent
	return r


func _init() -> void:
	set_meta("tt_pan", true)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	set_meta("roller", id)
	_note()
	custom_minimum_size = Vector2(custom_minimum_size.x, row_h() * ROWS + 8)


static func row_h() -> float:
	return 38.0 if Kit.fingers else 30.0


## The word in the window ("" for the blank one).
func value() -> String:
	return str(items[index]) if index >= 0 and index < items.size() else ""


func shown(i: int) -> String:
	var w = str(items[i]) if i >= 0 and i < items.size() else ""
	return blank if w == "" else w


## Put the wheel on `i` at once (no spin, no signal).
func set_index(i: int) -> void:
	index = clampi(i, 0, maxi(0, items.size() - 1))
	_pos = float(index)
	_vel = 0.0
	_settled = true
	_note()
	queue_redraw()


## A new list (the brands change with the equipment): on `at`, no signal.
func set_items(p_items: Array, at: int) -> void:
	items = p_items.duplicate()
	set_index(at)


func _note() -> void:
	set_meta("roller_value", value())


# --- moving ---------------------------------------------------------------------------

func pan_by(px: Vector2, done: bool) -> void:
	if dim or items.size() < 2:
		return
	if done:
		_drag = false
		_vel = _speed()
		_samples.clear()
		_settled = false
		set_process(true)
		return
	_drag = true
	_settled = false
	_vel = 0.0
	_pos = clampf(_pos - px.y / row_h(), -0.45, float(items.size() - 1) + 0.45)
	var now = Time.get_ticks_msec()
	_samples.append([now, _pos])
	while _samples.size() > 2 and now - int(_samples[0][0]) > 90:
		_samples.pop_front()
	_tick_passing()
	set_process(true)
	queue_redraw()


## Words a second from the last moments of the drag.
func _speed() -> float:
	if _samples.size() < 2:
		return 0.0
	var a = _samples[0]
	var b = _samples[_samples.size() - 1]
	var dt = float(int(b[0]) - int(a[0])) / 1000.0
	if dt <= 0.0:
		return 0.0
	return clampf((float(b[1]) - float(a[1])) / dt, -30.0, 30.0)


func _process(delta: float) -> void:
	if _drag:
		return
	if absf(_vel) > 0.6:
		_pos += _vel * delta
		_vel *= maxf(0.0, 1.0 - FRICTION * delta)
		if _pos < 0.0 or _pos > float(items.size() - 1):
			_vel *= 0.5
	else:
		_vel = 0.0
		var target = clampf(roundf(_pos), 0.0, float(items.size() - 1))
		_pos += (target - _pos) * minf(1.0, SNAP * delta)
		if absf(target - _pos) < 0.01:
			_pos = target
			_rest(int(target))
	_pos = clampf(_pos, -0.6, float(items.size() - 1) + 0.6)
	_tick_passing()
	queue_redraw()


func _rest(i: int) -> void:
	set_process(false)
	if _settled:
		return
	_settled = true
	var was = index
	index = clampi(i, 0, items.size() - 1)
	_note()
	if index != was:
		picked.emit(index)


## A click (and a tick in the hand) for every word the window passes.
func _tick_passing() -> void:
	var at = clampi(int(roundf(_pos)), 0, maxi(0, items.size() - 1))
	if at != _last_tick:
		_last_tick = at
		Sfx.step(1 if _vel >= 0.0 else -1)


func _gui_input(event: InputEvent) -> void:
	if dim:
		return
	if event is InputEventMouse and event.device == TouchScroll.MY_DEVICE:
		# A tap TouchScroll made: the word under it comes to the window. A finger's drag comes through pan_by.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_tap(event.position.y)
		accept_event()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_step_to(index - 1)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_step_to(index + 1)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_from = event.position
				_moved = 0.0
			elif _from != null:
				if _moved < TAP_PX:
					_tap(event.position.y)
				else:
					pan_by(Vector2.ZERO, true)
				_from = null
			accept_event()
	elif event is InputEventMouseMotion and _from != null and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_moved += absf(event.relative.y)
		if _moved >= TAP_PX:
			pan_by(event.relative, false)
		accept_event()


func _step_to(i: int) -> void:
	var t = clampi(i, 0, items.size() - 1)
	if t == index:
		return
	_pos = float(t)
	_settled = false
	_tick_passing()
	_rest(t)
	queue_redraw()


## A tap: the word under it (rows above or below the window) is picked.
func _tap(y: float) -> void:
	var off = int(roundf((y - size.y * 0.5) / row_h()))
	if off == 0:
		return
	_step_to(index + off)


# --- drawing ------------------------------------------------------------------------------

func _draw() -> void:
	var r = Rect2(Vector2.ZERO, size)
	draw_style_box(PixBox.material("well"), r)
	var mid = size.y * 0.5
	var h = row_h()
	# the window
	var win = Rect2(3, mid - h * 0.5 - 1, size.x - 6, h + 2)
	draw_rect(win, Pal.WELL.lightened(0.12) if not dim else Pal.WELL)
	var font = Kit.font_bold()
	var lo = int(floor(_pos)) - 3
	var hi = int(ceil(_pos)) + 3
	for i in range(maxi(0, lo), mini(items.size(), hi + 1)):
		var d = float(i) - _pos
		if absf(d) > 2.8:
			continue
		# (a drum: the words bunch up and shrink towards the edges)
		var y = mid + sin(clampf(d / 2.9, -1.0, 1.0) * PI * 0.5) * h * 2.6
		var near = 1.0 - clampf(absf(d), 0.0, 2.5) / 2.5
		var px = int(lerpf(11.0, 16.0 if not Kit.fingers else 18.0, near))
		var txt = shown(i)
		var col = Pal.GOLD_TEXT if absf(d) < 0.5 and not dim else Pal.CREAM
		col.a = lerpf(0.25, 1.0, near) * (0.45 if dim else 1.0)
		if str(items[i]) == "":
			col = Color(col.r, col.g, col.b, col.a * 0.7)
		var maxw = size.x - 14.0
		var w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		# (a long word, "Hammer Strength", shrinks to fit its wheel rather than being cut off)
		while w > maxw and px > 9:
			px -= 1
			w = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x = 7.0 + maxf(0.0, (maxw - w) * 0.5)
		draw_string(font, Vector2(x, y + px * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, maxw, px, col, TextServer.JUSTIFICATION_NONE)
	# the window's frame on top of the words: gold edges
	var c = accent if not dim else Pal.MUTED
	draw_rect(Rect2(win.position.x, win.position.y, win.size.x, 2), c)
	draw_rect(Rect2(win.position.x, win.position.y + win.size.y - 2, win.size.x, 2), c)
	draw_rect(Rect2(win.position.x, win.position.y, 2, win.size.y), c)
	draw_rect(Rect2(win.position.x + win.size.x - 2, win.position.y, 2, win.size.y), c)
	# shade at the top and the bottom: the drum turns away
	for k in range(6):
		var a = 0.10 * (1.0 - float(k) / 6.0)
		draw_rect(Rect2(3, 3 + k * 3, size.x - 6, 3), Color(0, 0, 0, a))
		draw_rect(Rect2(3, size.y - 6 - k * 3, size.x - 6, 3), Color(0, 0, 0, a))
