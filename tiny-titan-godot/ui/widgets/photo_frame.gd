class_name PhotoFrame
extends Control
## A progress photo in a 3:4 frame (added 2026-11-29; it was JourneyBody.PhotoThumb): cropped to fill the
## frame and drawn with its line-up transform (`align`: {x, y, zoom}, game/photo_pick.gd), so two photos of
## a body sit on each other. EVERY place that shows a photo of the compare draws it with this control: side
## by side, the overlay, the flip-book, the line-up sheet, the saved picture.
##
##   PhotoFrame.make(id)                  the full photo, at once (the compare, the viewer)
##   PhotoFrame.make(id, tap, 128)        a small picture (app/photo_store.gd), made when the frame comes on
##                                        screen: a list of fifty check-ins opens at once
##   f.align = PhotoStore.align_of(id)    drawn with its transform
##   f.set_over(other_id, 0.5)            a second photo over it, that much see-through (the overlay, the
##                                        ghost of the line-up sheet); `set_over_alpha` fades it
##   f.contain = true                     the whole picture, not cropped (the viewer)
##
## FRAMED (2026-12-02, the user: "do some simple cropping, more of just body in picture vs surrounding so it's easier to
## see without clicking into picture"): a frame draws its photo with the photo's STORED transform (settings.photoAlign,
## PhotoStore.align_of) unless `framed` is off or `align` is set by hand after make(). So every list, tile and compare
## shows the body big; the viewer (`contain`) still shows the whole picture, and the picture itself is never changed.
##
## A tap acts when the finger LIFTS on the frame, not when it lands (a scroll that starts on a photo used to
## open the viewer). A photo is drawn smooth (LINEAR); a pixel frame round it belongs to a NEAREST parent.
## A striped tile stands for a photo that is not on this device.

var photo_id = null
var tex = null
var align: Dictionary = {}
## Draw with the photo's stored framing (see above).
var framed: bool = true
var over_id = null
var over_tex = null
var over_align: Dictionary = {}
var over_alpha: float = 0.0
## true = show the whole picture instead of cropping it to fill (the transform is not used then).
var contain: bool = false
## Keep the frame 3:4 by its width (off for a frame whose size is set by hand).
var keep_ratio: bool = true
## Faint lines at the thirds and down the middle (the line-up sheet).
var guides: bool = false
var on_click: Callable = Callable()
## (2026-11-30, the two-tap line-up) A tap calls this with the point of the PHOTO tapped ([x, y], shares of the
## picture), instead of on_click.
var on_point: Callable = Callable()
## (2026-12-03) A drag on the frame moves its picture: called with (the move in shares of the frame, done). A mouse
## drag here; a finger drag through TouchScroll (meta `tt_pan`, `pan_by`), which would otherwise scroll the page.
var on_pan: Callable = Callable()
var _pan_from = null
## Points of this frame's own photo (shares of the picture), drawn as dots where the photo puts them.
var pins: Array = []
## Points of the frame (shares of the frame): rings, where the pins should land.
var targets: Array = []
## 0 = the full photo; else the side of the small picture this frame shows.
var side: int = 0
var _waiting: bool = false
var _down_at = null


static func make(id, cb: Callable = Callable(), small_side: int = 0) -> PhotoFrame:
	var t = PhotoFrame.new()
	t.on_click = cb
	t.side = small_side
	# Photos are smooth; only the pixel art around them is drawn crisp.
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.custom_minimum_size = Vector2(40, 53)
	t.mouse_filter = Control.MOUSE_FILTER_PASS if cb.is_valid() else Control.MOUSE_FILTER_IGNORE
	t.clip_contents = true
	if cb.is_valid():
		t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	t.resized.connect(t._on_resized)
	t.set_process(false)
	t.set_photo(id)
	return t


## Show another photo (null: the striped tile).
func set_photo(id) -> void:
	photo_id = null if id == null or str(id) == "" else str(id)
	tex = null
	_waiting = false
	if framed:
		align = PhotoStore.align_of(photo_id) if photo_id != null else {}
	if photo_id != null:
		if side <= 0:
			tex = PhotoStore.full(photo_id)
		else:
			tex = PhotoStore.thumb_cached(photo_id, side)
			# Not made yet: when the frame comes on screen (_process), one a frame.
			_waiting = tex == null and App.has_photo(photo_id)
	set_process(_waiting)
	queue_redraw()


## A second photo drawn over the first, `alpha` of it showing (0 = none, 1 = only it). null takes it off.
func set_over(id, alpha: float = 0.5) -> void:
	over_id = null if id == null or str(id) == "" else str(id)
	over_tex = null
	if framed:
		over_align = PhotoStore.align_of(over_id) if over_id != null else {}
	if over_id != null:
		over_tex = PhotoStore.full(over_id) if side <= 0 else PhotoStore.thumb(over_id, side)
	over_alpha = clampf(alpha, 0.0, 1.0)
	queue_redraw()


func set_over_alpha(alpha: float) -> void:
	over_alpha = clampf(alpha, 0.0, 1.0)
	queue_redraw()


func set_align(t: Dictionary) -> void:
	align = t
	queue_redraw()


func _on_resized() -> void:
	if not keep_ratio or contain:
		queue_redraw()
		return
	var h = roundf(size.x * 4.0 / 3.0)
	if absf(custom_minimum_size.y - h) > 0.5:
		custom_minimum_size = Vector2(custom_minimum_size.x, h)
	queue_redraw()


## A small picture still to be made: once the frame is on screen, and only one or two a frame.
func _process(_delta: float) -> void:
	if not _waiting or photo_id == null:
		set_process(false)
		return
	if not is_visible_in_tree():
		return
	var win = get_viewport_rect()
	if not win.grow(120.0).intersects(get_global_rect()):
		return
	var have = PhotoStore.thumb_cached(photo_id, side)
	if have == null:
		if not PhotoStore.take_turn():
			return
		have = PhotoStore.thumb(photo_id, side)
	tex = have
	_waiting = false
	set_process(false)
	queue_redraw()


## The photo's size (3:4 while it is not loaded).
func tex_size() -> Vector2:
	if tex != null and tex.get_width() > 0:
		return Vector2(tex.get_width(), tex.get_height())
	return Vector2(3, 4)


## A drag of `px` screen pixels (TouchScroll for a finger, _gui_input for a mouse).
func pan_by(px: Vector2, done: bool) -> void:
	if on_pan.is_valid() and size.x > 0.0 and size.y > 0.0:
		on_pan.call(Vector2(px.x / size.x, px.y / size.y), done)


func set_pannable(cb: Callable) -> void:
	on_pan = cb
	set_meta("tt_pan", true)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_MOVE


func set_marks(p_pins: Array, p_targets: Array) -> void:
	pins = p_pins
	targets = p_targets
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if on_pan.is_valid():
		# A click TouchScroll made from a finger: the finger's drag comes through pan_by, not as mouse motion (its
		# release far off screen would read as a jump).
		if event is InputEventMouse and event.device == TouchScroll.MY_DEVICE:
			accept_event()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pan_from = event.position
			elif _pan_from != null:
				_pan_from = null
				pan_by(Vector2.ZERO, true)
			accept_event()
		elif event is InputEventMouseMotion and _pan_from != null and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			pan_by(event.relative, false)
			accept_event()
		return
	if on_point.is_valid() and tex != null:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down_at = event.global_position
				accept_event()
			elif _down_at != null:
				var gone = event.global_position.distance_to(_down_at)
				_down_at = null
				accept_event()
				if gone < 12.0 and Rect2(Vector2.ZERO, size).has_point(event.position) and size.x > 0.0 and size.y > 0.0:
					on_point.call(PhotoPick.unapply(align, [event.position.x / size.x, event.position.y / size.y], size, tex_size()))
		return
	# (a photo that is not on this device has nothing to open)
	if not on_click.is_valid() or photo_id == null or (tex == null and not _waiting):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down_at = event.global_position
			# The row or card this photo sits in does not take the press as its own.
			accept_event()
		elif _down_at != null:
			var moved = event.global_position.distance_to(_down_at)
			_down_at = null
			accept_event()
			# A press called off by a scroll lifts far away (ui/touch_scroll.gd): not a tap.
			if moved < 12.0 and Rect2(Vector2.ZERO, size).has_point(event.position):
				Sfx.tap()
				on_click.call()


func _draw_photo(t: Texture2D, al: Dictionary, alpha: float) -> void:
	var tw = float(t.get_width())
	var th = float(t.get_height())
	if tw <= 0.0 or th <= 0.0:
		return
	var tint = Color(1, 1, 1, alpha)
	if contain:
		var kc = minf(size.x / tw, size.y / th)
		var dw = tw * kc
		var dh = th * kc
		draw_texture_rect(t, Rect2((size.x - dw) / 2.0, (size.y - dh) / 2.0, dw, dh), false, tint)
		return
	# (a tilt turns the picture about the frame's middle: PhotoPick `rot`)
	var rot = float(PhotoPick.clean_align(al).rot)
	if absf(rot) < 0.05:
		draw_texture_rect(t, PhotoPick.dest_rect(Vector2(tw, th), size, al), false, tint)
		return
	var mid = size / 2.0
	draw_set_transform(mid, deg_to_rad(rot), Vector2.ONE)
	var r = PhotoPick.dest_rect(Vector2(tw, th), size, al)
	draw_texture_rect(t, Rect2(r.position - mid, r.size), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The rings (where the points should be) and the dots (where this photo's points are), a line between them.
func _draw_marks() -> void:
	if pins.is_empty() and targets.is_empty():
		return
	var ink = Color(0.08, 0.05, 0.04, 0.9)
	var ring = Color(1.0, 0.96, 0.86)
	var dot = Color(0.36, 0.9, 0.5)
	var at = []
	for p in pins:
		var q = PhotoPick.apply(align, p, size, tex_size())
		at.append(Vector2(float(q[0]) * size.x, float(q[1]) * size.y))
	for i in range(targets.size()):
		var c = Vector2(float(targets[i][0]) * size.x, float(targets[i][1]) * size.y)
		if i < at.size() and at[i].distance_to(c) > 3.0:
			draw_line(at[i], c, ink, 3.0)
			draw_line(at[i], c, ring, 1.0)
		draw_arc(c, 10.0, 0.0, TAU, 28, ink, 4.0)
		draw_arc(c, 10.0, 0.0, TAU, 28, ring, 2.0)
	for v in at:
		draw_circle(v, 6.0, ink)
		draw_circle(v, 4.0, dot)


func _draw() -> void:
	var w = size.x
	var h = size.y
	if tex == null and over_tex == null:
		draw_rect(Rect2(0, 0, w, h), Pal.WELL)
		if not _waiting:
			# No photo here: stripes.
			var o = -h
			while o < w:
				var x0 = o
				var y0 = 0.0
				if x0 < 0.0:
					y0 = -x0
					x0 = 0.0
				var x1 = o + h
				var y1 = h
				if x1 > w:
					y1 = h - (x1 - w)
					x1 = w
				if y1 > y0:
					draw_line(Vector2(x0, y0), Vector2(x1, y1), Pal.BG2, 6.0)
				o += 12.0
		draw_rect(Rect2(0, 0, w, h), Pal.LINE, false, 1.0)
		return
	# (the frame's own ground, where a photo was moved off its edge)
	draw_rect(Rect2(0, 0, w, h), Pal.WELL)
	if tex != null:
		_draw_photo(tex, align, 1.0)
	if over_tex != null and over_alpha > 0.001:
		_draw_photo(over_tex, over_align, over_alpha if tex != null else 1.0)
	_draw_marks()
	if guides:
		var faint = Pal.with_alpha(Pal.CREAM, 0.45)
		draw_line(Vector2(w / 2.0, 0), Vector2(w / 2.0, h), faint, 1.0)
		for k in [1.0, 2.0]:
			draw_line(Vector2(0, h * k / 3.0), Vector2(w, h * k / 3.0), Pal.with_alpha(Pal.CREAM, 0.28), 1.0)
	if not contain:
		draw_rect(Rect2(0, 0, w, h), Pal.LINE, false, 1.0)
