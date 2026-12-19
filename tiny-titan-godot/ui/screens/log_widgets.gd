class_name LogWidgets
extends RefCounted
## Small pieces shared by the Log tab's forms (session form, lift editor, body
## check-in): the top bar, "same as last time" tiles, the date field, raised
## pixel keys and chips, the XP preview with the Finish button, number parsing.
## Every colour comes from Pal, so a theme change only needs a rebuild.

## Fields that should get keyboard focus back after a rebuild carry this meta key.
const FKEY = "fkey"


## Typed number -> float. Accepts "82,5" as well as "82.5"; empty or junk is 0 (JS `Number(x) || 0`).
static func num(text) -> float:
	var t = str(text).strip_edges().replace(",", ".")
	if t == "" or not t.is_valid_float():
		return 0.0
	var v = t.to_float()
	return v if is_finite(v) else 0.0


## JS `String(Math.round(n * 10^places) / 10^places)`: 82.5 -> "82.5", 100.0 -> "100".
static func trim_num(n: float, places: int = 2) -> String:
	var k = pow(10.0, places)
	return TTUtil.num_str(TTUtil.jsround(n * k) / k)


## A well-formed date key for a real calendar day, not in the future.
static func is_date_key(t: String) -> bool:
	var re = RegEx.new()
	re.compile("^\\d{4}-\\d{2}-\\d{2}$")
	if re.search(t) == null:
		return false
	if Dates.to_date_key(Dates.parse_date_key(t)) != t:
		return false
	return t <= App.today


## The form's head: "← [icon] Title  [trash]", and under it the rows the form passes in `under` (the day
## with its arrows, the timer, the time picks).
## (2026-11-27 review: the pieces floated on the bare planks in two loose rows) As the mock-up's Log page has
## it, all of it on one wooden BOARD, the title in cream, the day in gold (date_field).
static func topbar(icon: String, title: String, on_back: Callable, on_delete: Callable = Callable(), badge_icon: String = "", under: Array = []) -> PanelContainer:
	var board = PanelContainer.new()
	board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	board.add_theme_stylebox_override("panel", PixBox.material("board", {"pad_h": 10, "pad_v": 8, "shadow": 2}))
	board.set_meta("form_head", true)
	var v = Kit.vbox(6)
	var h = Kit.hbox(8)
	h.add_child(Kit.icon_button("arrow_left", on_back, "Back", 34))
	h.add_child(Kit.vcenter(Parts.disc_badge(icon, 30, badge_icon) if (Xp.is_discipline(icon) or icon == TT.MISC) else Icons.rect(icon, 24)))
	var t = Kit.clip(title, 19, Pal.CREAM, true)
	t.add_theme_constant_override("outline_size", Kit.outline_for(19))
	t.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	if on_delete.is_valid():
		h.add_child(Kit.icon_button("trash", on_delete, "Delete", 34))
	v.add_child(h)
	for r in under:
		if r is Control:
			v.add_child(r)
	board.add_child(v)
	return board


# ---------------------------------------------------------------------------
# Raised keys, chips and badges
# ---------------------------------------------------------------------------

## Make a label read on a bright face: cream (the Workshop's words on a key) with a dark pixel outline.
static func on_face(l: Label, outline: int = 4) -> Label:
	l.add_theme_color_override("font_color", Pal.CREAM)
	l.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	l.add_theme_constant_override("outline_size", outline)
	return l


## A raised pixel key in `face` colour with any `content` laid on top; the face
## and the content sink together while it is held, with a tick and a pop.
## `text` stays the Button's own (invisible) text, so it can be found by name.
static func key(text: String, face: Color, content: Control, on_press: Callable = Callable(), pad_h: int = 8, pad_v: int = 6, lip: int = 2, ring = null) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var looks = PixBox.button_set(face, face.darkened(0.45), pad_h, pad_v, lip, ring)
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("hover_pressed", looks["pressed"])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 8)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, Color(0, 0, 0, 0))
	var drop = (lip + 1) * PixBox.S
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = pad_h
	content.offset_right = -pad_h
	content.offset_top = pad_v
	content.offset_bottom = -pad_v - drop
	b.add_child(content)
	b.custom_minimum_size = content.get_combined_minimum_size() + Vector2(pad_h * 2, pad_v * 2 + drop)
	b.button_down.connect(func():
		content.offset_top = pad_v + drop
		content.offset_bottom = -pad_v)
	b.button_up.connect(func():
		content.offset_top = pad_v
		content.offset_bottom = -pad_v - drop)
	b.draw.connect(func(): content.modulate.a = 0.45 if b.disabled else 1.0)
	Kit.juice(b)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


## A raised key in one of the Workshop's block faces (a Pal.BLOCKS name: "green", "gold"...) with any `content`
## laid on it, sinking with it while held (LogWidgets.key, for a block face). `text` stays the Button's own,
## unseen ("" for a key that must never be wider than its content lets it: its words are in `content`).
static func block_key(text: String, face: String, content: Control, on_press: Callable = Callable(), pad_h: int = 10, pad_v: int = 6, lip: int = 2) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var looks = PixBox.block_set(face, pad_h, pad_v, lip)
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("hover_pressed", looks["pressed"])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_size_override("font_size", 8)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(k, Color(0, 0, 0, 0))
	var drop = (lip + 1) * PixBox.S
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = pad_h
	content.offset_right = -pad_h
	content.offset_top = pad_v
	content.offset_bottom = -pad_v - drop
	b.add_child(content)
	# (as tall as its content, and taller again once its words are measured on screen)
	var fit = func():
		if is_instance_valid(b) and is_instance_valid(content):
			b.custom_minimum_size.y = content.get_combined_minimum_size().y + pad_v * 2 + drop
	fit.call()
	content.minimum_size_changed.connect(fit)
	b.ready.connect(fit)
	b.button_down.connect(func():
		content.offset_top = pad_v + drop
		content.offset_bottom = -pad_v)
	b.button_up.connect(func():
		content.offset_top = pad_v
		content.offset_bottom = -pad_v - drop)
	Kit.juice(b)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


## The looks of a set LOCKED IN (LogLiftEditor's lock-in): a pale green line with a deep green rim; a goal set's
## has a gold rim and a gold ring inside it (green and gold). {"normal", "hover", "pressed", "disabled"}.
static func locked_line_looks(goal: bool = false) -> Dictionary:
	var fill = locked_fill()
	var out = {}
	for state in ["normal", "hover", "pressed", "disabled"]:
		var f = fill
		if state == "hover":
			f = fill.lightened(0.1)
		elif state == "pressed":
			f = fill.darkened(0.07)
		var rings = [Pal.ACCENT_DARK.darkened(0.2), Pal.ACCENT] if goal else [Pal.GOOD_DARK.darkened(0.3)]
		rings.append(PixBox.bev(f.lightened(0.35), f.darkened(0.12)))
		out[state] = PixBox.nine(rings, f, {"cut": 1, "pad_h": 0, "pad_v": 0})
	return out


## The fill of a locked set's line: the good green, pale.
static func locked_fill() -> Color:
	return Pal.GOOD.lerp(Pal.PANEL2, 0.58)


## Words on a locked set's line: a deep green ink.
static func locked_ink() -> Color:
	return Pal.GOOD_DARK.darkened(0.45)


## A centred [icon] Text row for a key.
static func key_row(icon: String, text: String, size: int, fg: Color, icon_px: int = 16, outline: bool = false) -> HBoxContainer:
	var row = Kit.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon != "":
		row.add_child(Icons.rect(icon, icon_px))
	var l = Kit.label(text, size, fg, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if outline:
		on_face(l)
	row.add_child(l)
	return row


## A toggle chip: filled with `color` when on, a quiet raised chip when off.
static func toggle(text: String, icon: String, on: bool, color: Color, on_press: Callable) -> Button:
	var face = color if on else Pal.PANEL2
	var fg = Pal.INK if on else Pal.TEXT
	var b = key(text, face, key_row(icon, text, 14, fg, 16), on_press, 10, 6, 2 if on else 1, null if on else Pal.LINE)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## A small bright pixel badge ("PR!", "+2.5 kg").
static func badge(text: String, color: Color, size: int = 11) -> PanelContainer:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", PixBox.make(color, {"lip": 1, "lip_color": color.darkened(0.45), "pad_h": 6, "pad_v": 1}))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_child(Kit.label(text, size, Pal.INK, true))
	return p


## A small gold tag with a star: a lift with a GOAL (a record picked for it in the day's prep or on the
## Challenges card, Prep.goal_of), or the set that is set up for it. `text` "" is the star alone (a set row on
## a phone has little room).
static func goal_tag(text: String = "GOAL", size: int = 10) -> PanelContainer:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", Kit.tag_box(Pal.ACCENT, 4 if text != "" else 2, 1))
	var h = Kit.hbox(2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(Icons.rect("star", 16, Pal.INK)))
	if text != "":
		h.add_child(Kit.vcenter(Kit.tag_words(text, size, Pal.ACCENT)))
	p.add_child(h)
	return p


## The MISSION banner of an exercise card (2026-11-28, the user: "when I workout it shows up there set up with
## the top set being that goal... but shows the specific exercises I have missions for that day somehow"): a
## gold block with a star in a slot, "MISSION · Heavier than ever: 52.5 kg × 6" and a line under it; green
## "MISSION DONE" with a tick once it is met (`met`). The same two lines either way, so it never changes height.
## A twinkle while it is to do, a glint once done. Not a key (a tap on it scrolls the page).
static func goal_banner(goal: Dictionary, met: bool, under: String) -> PanelContainer:
	var face = "green" if met else "gold"
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", PixBox.block_set(face, 8, 4, 1)["normal"])
	p.set_meta("goal_banner", str(goal.get("type", "")))
	p.set_meta("goal_done", met)
	var dark = PixBox.dark_words(face)
	var fg = Pal.INK if dark else Pal.CREAM
	var h = Kit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(Kit.badge("check" if met else "star", Pal.GOOD if met else Pal.ACCENT, 16)))
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var said = "%s · %s: %s" % ["MISSION DONE" if met else "MISSION", str(goal.get("title", "Your goal")), str(goal.get("words", ""))]
	var l1 = Kit.clip(said, 13, fg, true)
	var l2 = Kit.clip(under, 11, fg, true)
	for l in [l1, l2]:
		if not dark:
			l.add_theme_constant_override("outline_size", Kit.outline_for(13))
			l.add_theme_color_override("font_outline_color", Pal.OUTLINE)
		v.add_child(l)
	l1.set_meta("goal_words", said)
	h.add_child(v)
	p.add_child(h)
	p.tooltip_text = "%s: %s%s" % [str(goal.get("title", "Your goal")), str(goal.get("words", "")), (" (%s)" % str(goal.sub)) if str(goal.get("sub", "")) != "" else ""]
	if met:
		Fx.shine(p, 3.0, 0.3, 0.45)
	else:
		Fx.twinkle(p, Pal.CREAM, 2)
	return p


## A unit chip beside a number field ("km", "kg", "%").
static func unit_chip(text: String) -> PanelContainer:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", PixBox.make(Pal.PANEL2, {"ring": Pal.LINE, "lip": 1, "pad_h": 7, "pad_v": 2}))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_child(Kit.label(text, 12, Pal.MUTED, true))
	return p


## A one-tap "start from this" tile: discipline badge, what it holds, when, Use →.
static func template(date_key: String, text: String, on_tap: Callable, icon: String = "lift", sub_prefix: String = "", badge_icon: String = "") -> Card:
	var c = Kit.card(0, on_tap, 8)
	var h = Kit.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Parts.disc_badge(icon, 30, badge_icon))
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clean = Icons.strip_emoji(text)
	v.add_child(Kit.clip(clean, 14, null, true))
	var when = Dates.relative_day(date_key, App.today)
	v.add_child(Kit.label(sub_prefix + when if sub_prefix != "" else when, 11, Pal.MUTED))
	h.add_child(v)
	c.tooltip_text = clean
	var go = Kit.label("Use →", 13, Pal.ACCENT, true)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(go)
	c.add(Kit.pad(h, 2, 0, 4, 0))
	c.box.get_child(0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ---------------------------------------------------------------------------
# Fields
# ---------------------------------------------------------------------------

## Height of the compact top-row boxes (date, duration, distance …).
const ROW_H = 32


## Date entry: ‹ Fri, Nov 27 ›. The day is spelled out (2026-11-27 review: a raw "2026-11-27" where the
## rest of the game says the day), in gold words for the form's wooden board; a tap on it shows the box to
## type a date in (YYYY-MM-DD), which goes again once it is left. A line under it appears only when the
## typed date is not valid. `on_change.call(key)` only fires with a valid date.
static func date_field(value: String, on_change: Callable) -> VBoxContainer:
	var row = Kit.hbox(3)
	var e = Kit.input(value, "YYYY-MM-DD", true)
	e.set_meta(FKEY, "date")
	e.tooltip_text = _date_hint(value)
	e.custom_minimum_size = Vector2(110, ROW_H)
	e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	e.max_length = 10
	_slim_edit(e)
	e.visible = false
	# The day in words, gold with a dark outline (it sits on the board); a tap shows the box instead.
	var day = Button.new()
	day.focus_mode = Control.FOCUS_NONE
	day.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	day.flat = true
	day.text = _day_words(value)
	day.tooltip_text = _date_hint(value) + " (tap to type a date)"
	day.custom_minimum_size = Vector2(0, ROW_H)
	var plain = StyleBoxEmpty.new()
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		plain.set_content_margin(side, 6)
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		day.add_theme_stylebox_override(k, plain)
	day.add_theme_font_override("font", Kit.font_bold())
	day.add_theme_font_size_override("font_size", 16)
	for k in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		day.add_theme_color_override(k, Pal.GOLD_TEXT)
	day.add_theme_color_override("font_hover_color", Pal.GOLD_TEXT.lightened(0.25))
	day.add_theme_constant_override("outline_size", Kit.outline_for(16))
	day.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	day.set_meta("date_words", value)
	var hint = Kit.label("", 11, Pal.CREAM, true)
	hint.add_theme_constant_override("outline_size", Kit.outline_for(11))
	hint.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	hint.visible = false
	var apply = func(t: String) -> void:
		if is_date_key(t):
			hint.visible = false
			e.tooltip_text = _date_hint(t)
			day.text = _day_words(t)
			day.tooltip_text = _date_hint(t) + " (tap to type a date)"
			day.set_meta("date_words", t)
			on_change.call(t)
		else:
			hint.text = "YYYY-MM-DD, not in the future"
			hint.visible = true
	var shift = func(n: int) -> void:
		var cur = e.text.strip_edges()
		if not is_date_key(cur):
			cur = App.today
		var nxt = Dates.add_days(cur, n)
		if nxt > App.today:
			return
		e.text = nxt
		apply.call(nxt)
	var prev = small_key("‹", func(): shift.call(-1), "Day before", 24, ROW_H)
	var nxt_btn = small_key("›", func(): shift.call(1), "Day after", 24, ROW_H)
	e.text_changed.connect(func(t): apply.call(t.strip_edges()))
	# The box to type in: shown in the day's place, gone again (the day back) once it is left.
	day.pressed.connect(func():
		Sfx.tap()
		day.visible = false
		e.visible = true
		e.grab_focus()
		e.select_all())
	var back = func():
		if not is_instance_valid(e) or not is_instance_valid(day):
			return
		e.visible = false
		day.visible = true
	e.focus_exited.connect(back)
	e.text_submitted.connect(func(_t): e.release_focus())
	row.add_child(prev)
	row.add_child(day)
	row.add_child(e)
	row.add_child(nxt_btn)
	var f = Kit.vbox(2)
	f.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	f.add_child(row)
	f.add_child(hint)
	return f


## "Fri, Nov 27" (the date as typed when it is not a valid day).
static func _day_words(t: String) -> String:
	if not is_date_key(t):
		return t
	return Dates.format_date(t, {"weekday": "short", "month": "short", "day": "numeric"})


static func _date_hint(t: String) -> String:
	if not is_date_key(t):
		return "Date (YYYY-MM-DD)"
	var days = Dates.days_between(t, App.today)
	var long = Dates.format_date(t, {"weekday": "short", "month": "short", "day": "numeric"})
	if days == 0:
		return "Today · " + long
	if days == 1:
		return "Yesterday · " + long
	return long


## A small raised pixel key with a glyph (‹ ›, − +): ticks, sinks and pops.
static func small_key(text: String, on_press: Callable, tip: String = "", w: int = 26, h: int = 26) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if Kit.fingers:
		w = maxi(w, 36)
		h = maxi(h, 36)
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = tip
	var looks = PixBox.button_set(Pal.PANEL2, Pal.OUTLINE.lightened(0.1), 0, 0, 1, Pal.BORDER)
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("hover_pressed", looks["pressed"])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", Kit.font_bold())
	b.add_theme_font_size_override("font_size", 17)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(k, Pal.TEXT)
	b.add_theme_color_override("font_pressed_color", Pal.ACCENT)
	b.add_theme_color_override("font_hover_pressed_color", Pal.ACCENT)
	Kit.juice(b)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


## A small − / + key (climb counts).
static func round_btn(text: String, on_press: Callable, tip: String = "") -> Button:
	return small_key(text, on_press, tip, 24, 24)


## A sunken pixel well with narrow inner padding, so short numbers fit small boxes.
static func _slim_edit(e: LineEdit, pad_h: int = 4, pad_v: int = 5, font_px: int = 14) -> void:
	# LineEdit reserves room for 4 "M"s by default: far too wide for a 3-digit box.
	e.add_theme_constant_override("minimum_character_width", 0)
	e.add_theme_font_size_override("font_size", font_px)
	e.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	e.add_theme_stylebox_override("normal", PixBox.well(pad_h, pad_v, Pal.LINE))
	e.add_theme_stylebox_override("focus", PixBox.well(pad_h, pad_v, Pal.ACCENT))
	# (2026-11-27 review: the half-clear cream placeholder, "0 : 00 : 00", was a dim grey on the dark well) A
	# solid light tan: it reads, and it is still not the cream of a number typed.
	e.add_theme_color_override("font_placeholder_color", Pal.LINE)


## A small number box (duration parts, distance …) with a focus key.
static func num_input(value: String, placeholder: String, fkey: String, width: int = 0) -> LineEdit:
	var e = Kit.input(value, placeholder, true)
	e.set_meta(FKEY, fkey)
	e.custom_minimum_size = Vector2(width if width > 0 else 48, ROW_H)
	_slim_edit(e, 4)
	e.add_theme_font_override("font", Kit.font_bold())
	return e


## A big number box (distance, weight): bold pixel-well number.
static func big_input(value: String, placeholder: String, fkey: String, width: int = 0, font_px: int = 26) -> LineEdit:
	var e = Kit.input(value, placeholder, true)
	e.set_meta(FKEY, fkey)
	e.custom_minimum_size = Vector2(width if width > 0 else 64, 50)
	_slim_edit(e, 6, 4, font_px)
	e.add_theme_font_override("font", Kit.font_bold())
	return e


## Tag a Kit.stepper's text box for focus restore. Returns the text box.
static func slim_stepper(st: Stepper, fkey: String, _btn_w: int = 34) -> LineEdit:
	var edit = null
	for c in st.get_children():
		if c is LineEdit:
			edit = c
	if edit != null:
		edit.set_meta(FKEY, fkey)
	return edit


## A small raised chip (quick picks, "+ Set", "More"): 12 px text, 28 px tall.
static func mini_chip(text: String, active: bool = false, on_press: Callable = Callable(), color = null, pad_h: int = 9) -> Button:
	var b = Kit.chip(text, active, on_press, color, 12)
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var sb = b.get_theme_stylebox(k)
		if sb != null and b.has_theme_stylebox_override(k):
			sb.content_margin_left = pad_h
			sb.content_margin_right = pad_h
	b.custom_minimum_size = Vector2(0, 38 if Kit.fingers else 28)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## Width a mini_chip with this text will take.
static func mini_chip_width(text: String, pad_h: int = 9) -> float:
	return Kit.font_bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + pad_h * 2 + 2


## An empty place exactly as wide as a mini_chip with this text (the text and
## its padding; mini_chip_width keeps 2 px of slack on top): left where a chip is
## hidden for a while, so the keys beside it do not slide under the finger.
static func mini_chip_space(text: String, pad_h: int = 9) -> Control:
	var gap = Control.new()
	gap.custom_minimum_size = Vector2(Kit.font_bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + pad_h * 2, 1)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.set_meta("chip_space", text)
	return gap


## A small red key with a cream icon (remove a set, an exercise, a photo): the mock-up's red X.
## (2026-11-27 review: a bare grey glyph with no key looked unfinished beside the bevelled steppers) The same
## size as before, so nothing in a row moves.
## `soft` (2026-12-18): the same key in tan with a red icon, for the cross at the end of EVERY set row: three or
## four red blocks a card were as loud as the main key. Removing a whole exercise stays red.
static func quiet_icon(icon: String, on_press: Callable, tip: String, px: int = 28, soft: bool = false) -> Button:
	if Kit.fingers:
		px = maxi(px, 36)
	var b = Kit.icon_button(icon, on_press, tip, px)
	b.custom_minimum_size = Vector2(px, px)
	b.icon = Icons.tex(icon, Color("b5382b") if soft else Pal.CREAM, 1)
	# A lip of one art pixel (and its rim) under the face: the icon is centred on the face above it.
	var lip = 1
	var drop = (lip + 1) * PixBox.S
	var pad_px = maxi(1, int((px - 16 - drop) / 2.0))
	var looks = PixBox.block_set("tan" if soft else "red", pad_px, pad_px, lip)
	b.set_meta("cross_soft", soft)
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("hover_pressed", looks["pressed"])
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("icon_disabled_color", Pal.with_alpha(Color.WHITE, 0.55))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## A text field for a name (an exercise being named or renamed): bold words in a dark well.
## (2026-11-27 review: it had no box until hovered, and its cream words stood on the sand parchment where
## they could hardly be read) A dark well in every state, like every box being typed in.
static func title_edit(value: String, placeholder: String, px: int = 16) -> LineEdit:
	var e = Kit.input(value, placeholder)
	e.custom_minimum_size = Vector2(48, 32)
	e.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	e.add_theme_font_override("font", Kit.font_bold())
	e.add_theme_font_size_override("font_size", px)
	e.add_theme_stylebox_override("normal", PixBox.well(8, 3, Pal.LINE))
	e.add_theme_stylebox_override("focus", PixBox.well(8, 3, Pal.ACCENT))
	e.add_theme_color_override("font_color", Pal.CREAM)
	e.add_theme_color_override("font_placeholder_color", Pal.LINE)
	return e


# ---------------------------------------------------------------------------
# The finish block
# ---------------------------------------------------------------------------

## Fill `holder` with the XP preview: a star and "+240 XP" in gold pixel letters on a dark cap, and at most
## one short line under it. `tip` goes in the tooltip.
## (2026-11-27 review: the big number stood on the parchment in a dull darkened gold with a pale shadow, the
## least punchy thing on the screen) As the mock-up has it: gold on a dark cap, so the reward shines.
static func fill_xp_preview(holder: Container, amount: int, _color: Color, tip: String, sub: String) -> void:
	Kit.clear(holder)
	var cap = PanelContainer.new()
	cap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cap.add_theme_stylebox_override("panel", PixBox.material("cap", {"pad_h": 10, "pad_v": 7}))
	cap.set_meta("xp_cap", amount)
	var main_row = Kit.hbox(6)
	main_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_row.add_child(Kit.vcenter(Icons.rect("star", 16)))
	var big = PixelFont.rect("+%s" % Xp.fmt_int(amount), 3 if amount < 10000 else 2, Pal.GOLD_TEXT)
	big.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# (gold with its dark shadow, on the dark cap: Ink leaves it as it is)
	big.set_meta("ink_keep", true)
	main_row.add_child(big)
	var xp = PixelFont.rect("XP", 2, Pal.CREAM)
	xp.size_flags_vertical = Control.SIZE_SHRINK_END
	xp.set_meta("ink_keep", true)
	main_row.add_child(xp)
	cap.add_child(main_row)
	holder.add_child(cap)
	holder.tooltip_text = tip
	if sub != "":
		holder.add_child(Kit.clip(sub, 12, Pal.MUTED, true))


## The bottom block: the XP preview (big gold number) beside a big green button.
## Without an XP preview (editing a check-in) the left side holds Cancel.
## Returns {"card", "save", "xp"} (xp is null when `with_xp` is false).
static func finish_block(save_label: String, on_cancel: Callable, on_save: Callable, with_xp: bool = true) -> Dictionary:
	var c = Kit.card(0, Callable(), 10)
	c.accent(Pal.ACCENT)
	var row = Kit.hbox(10)
	var xp = null
	if with_xp:
		xp = Kit.vbox(0)
		xp.mouse_filter = Control.MOUSE_FILTER_PASS
		xp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(xp)
	else:
		var cancel = Kit.button("Cancel", "ghost", on_cancel, "md")
		cancel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(cancel)
		row.add_child(Kit.spacer())
	var save = Kit.button(save_label, "good", on_save, "lg", "check")
	save.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(save)
	c.add(row)
	return {"card": c, "save": save, "xp": xp}


## The reward moment when a valid form is saved: sparks from the button and the XP.
static func celebrate(save, xp = null) -> void:
	Sfx.buzz(2)
	if save is Control:
		Kit.burst(save, Pal.GOOD, 22)
	if xp is Control:
		Kit.burst(xp, Pal.ACCENT, 26)


## A text area for notes (wraps, grows a little).
static func text_area(value: String, placeholder: String, fkey: String, on_change: Callable, rows: int = 3) -> TextEdit:
	var t = TextEdit.new()
	t.text = value
	t.placeholder_text = placeholder
	t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.custom_minimum_size = Vector2(0, 26 * rows + 18)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.set_meta(FKEY, fkey)
	# (the same solid tan placeholder as the number wells: half-clear cream was a dim grey there)
	t.add_theme_color_override("font_placeholder_color", Pal.LINE)
	t.text_changed.connect(func(): on_change.call(t.text))
	return t
