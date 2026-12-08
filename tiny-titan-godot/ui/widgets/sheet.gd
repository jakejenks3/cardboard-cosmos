class_name Sheet
extends Control
## A modal sheet that slides up from the bottom of the app column.
## Usage: var s = Kit.sheet("Title"); s.box.add_child(...); s.open()

signal closed

var box: VBoxContainer
var _panel: PanelContainer
var _backdrop: ColorRect
var _scroll: ScrollContainer
var _title = ""
var _closing = false
## The slide-in: 1 = below the screen, 0 = in place.
var _rise = 1.0
## The panel's content margins: the wooden frame (14 px) and a little paper.
const PAD_H = 18
const PAD_V = 17
## The paper under the content (Kit.pad's bottom margin).
const PAD_FOOT = 8
## Room under the content for the phone's keyboard (app/web_keys.gd, 2026-11-28): made while a box low in the sheet
## is typed in, so the box can come up above the keyboard, and kept until the sheet closes, so nothing slides when
## the typing ends (the tap that ends it may be the first of two on a key). It is the pad's bottom margin, not a
## child of `box`, so a sheet that rebuilds its content keeps it.
var kb_room: float = 0.0


func setup(title: String = "") -> void:
	_title = title
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.05, 0.025, 0.01, 0.72)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.gui_input.connect(_backdrop_input)
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# A wooden window sliding up: parchment inside, so the cards in it are cream paper (meta tt_paper).
	_panel.add_theme_stylebox_override("panel", PixBox.window(PAD_H, PAD_V, null, 0))
	_panel.set_meta("tt_paper", true)
	add_child(_panel)

	var outer = Kit.vbox(10)
	_panel.add_child(outer)
	var head = Kit.hbox(8)
	var t = Kit.clip(title, 18, null, true)
	head.add_child(t)
	head.add_child(Kit.icon_button("close", close, "Close", 34))
	outer.add_child(head)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_scroll)
	box = Kit.vbox(12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(Kit.pad(box, 0, 0, 6, PAD_FOOT))
	_scroll.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func open() -> void:
	if Kit.overlay_root == null:
		push_warning("Sheet.open(): Kit.overlay_root is not set")
		return
	Kit.overlay_root.add_child(self)
	_rise = 1.0
	_layout()
	resized.connect(_layout)
	box.minimum_size_changed.connect(_layout)
	_backdrop.modulate.a = 0.0
	var tw = create_tween().set_parallel(true)
	tw.tween_property(_backdrop, "modulate:a", 1.0, 0.18)
	# The slide goes through _layout: wrapped text only knows its height a frame
	# or two after the sheet opens, and a slide aimed at where the sheet stood
	# before that left it hanging above the bottom edge.
	tw.tween_method(_set_rise, 1.0, 0.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Make room under the content for the phone's keyboard (never less than before; see `kb_room`).
func set_kb_room(h: float) -> void:
	if h <= kb_room or _scroll == null or _scroll.get_child_count() == 0:
		return
	kb_room = h
	(_scroll.get_child(0) as Control).add_theme_constant_override("margin_bottom", PAD_FOOT + int(round(h)))
	_layout()


func _set_rise(v: float) -> void:
	_rise = v
	_layout()


func close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
	var tw = create_tween().set_parallel(true)
	tw.tween_property(_backdrop, "modulate:a", 0.0, 0.15)
	tw.tween_property(_panel, "position:y", size.y, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)


func _layout() -> void:
	if _closing or not is_inside_tree():
		return
	# As tall as the content needs, but never more than 88% of the screen.
	var max_h = size.y * 0.88
	var chrome = PAD_V * 2 + 34 + 10 + 8
	var want = box.get_combined_minimum_size().y + chrome + 8 + kb_room
	var h = clampf(want, 120.0, max_h)
	_panel.size = Vector2(size.x, h)
	_panel.position = Vector2(0, size.y - h + _rise * h)


func _backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
