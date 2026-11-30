class_name RepeatKey
extends Button
## A small tan key that does one step when tapped and goes on stepping while it is held (added 2026-11-29
## for the nudge keys of the photo line-up sheet). The rules are the Stepper's (ui/widgets/stepper.gd):
##   - a mouse steps as the key goes down;
##   - a finger may be starting a scroll (ui/touch_scroll.gd), so its first step waits for the lift (a tap)
##     or for the hold to begin; a press a scroll called off does nothing;
##   - on a screen with fingers only, the key repeats only while a finger really holds it.
##
##   RepeatKey.make("arrow_up", "", func(): ..., "Move up")      an icon
##   RepeatKey.make("", "Reset", func(): ..., "", false)         words, one step a press

const HOLD_DELAY = 0.38
const REPEAT_EVERY = 0.09

var on_step: Callable = Callable()
## false: one step a press, however long it is held.
var repeats: bool = true
var _down: bool = false
var _hold_time: float = 0.0
var _repeat_time: float = 0.0
var _made: int = 0
var _touch: bool = false


static func make(icon_name: String, words: String, step: Callable, tip: String = "", repeat: bool = true, w: int = 44, h: int = 40) -> RepeatKey:
	var b = RepeatKey.new()
	b.on_step = step
	b.repeats = repeat
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(w, h)
	# The phone app (web) or a phone build; a PC steps on the press.
	b._touch = (OS.has_feature("web") or OS.has_feature("mobile")) and DisplayServer.is_touchscreen_available()
	var looks = PixBox.block_set("tan", 6, 0, 1)
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("hover_pressed", looks["pressed"])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if icon_name != "":
		b.icon = Icons.tex(icon_name, null, 1)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	if words != "":
		b.text = words
		b.add_theme_font_override("font", Kit.font_bold())
		b.add_theme_font_size_override("font_size", 13)
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, Pal.INK)
	b.button_down.connect(b._on_down)
	b.button_up.connect(b._on_up)
	b.set_process(false)
	return b


func _step() -> void:
	if on_step.is_valid():
		on_step.call()


func _on_down() -> void:
	_down = true
	_hold_time = 0.0
	_repeat_time = 0.0
	_made = 0
	if not _touch:
		_made = 1
		Sfx.step(1)
		_step()
	set_process(repeats)


func _on_up() -> void:
	var was = _down
	_down = false
	set_process(false)
	# A finger's tap: one step, made on the lift, and only when the finger lifts on the key (a press a
	# scroll called off lifts far away).
	if _touch and was and _made == 0 and Time.get_ticks_msec() - TouchScroll.last_cancel_msec > 400:
		if get_global_rect().grow(6.0).has_point(TouchScroll.last_release_pos):
			Sfx.step(1)
			_step()


func _exit_tree() -> void:
	_down = false
	set_process(false)


func _process(delta: float) -> void:
	if not _down:
		set_process(false)
		return
	# Fingers: only while a finger really holds the key (a lift that never arrived must not step on and on).
	if TouchScroll.active and TouchScroll.no_mouse and not TouchScroll.holding:
		_down = false
		set_process(false)
		return
	_hold_time += delta
	if _hold_time < HOLD_DELAY:
		return
	_repeat_time += delta
	while _repeat_time >= REPEAT_EVERY:
		_repeat_time -= REPEAT_EVERY
		_made += 1
		_step()
