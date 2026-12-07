class_name TodoView
extends RefCounted
## The to-do list on screen (game/todos.gd): a card on the Hero tab with the
## open items (a tap ticks one off, there and then) and a sheet with the whole
## list, a box to add to it, a cross to take an item off and "Clear done".
## It is a plain list (no mission or plan reads it) with one small reward:
## ticking an item off pays Todos.BONUS_XP the first time, for a few items a
## day. A row says so with a small "+20 XP" chip (bright while it is to be
## had, quiet once earned), and the XP rises from the row when it is paid.
##
## The look (2026-11-24, the Hero tab's clean-up): the card is a section
## (Kit.section "TO DO", a grey band with the open count and the plus key) and
## every item is a flat row (Kit.row) with the shared tick box (Kit.tick_box);
## a done row is tinted green. The "+20 XP" chip has the same padding and
## words in every state (open: solid gold, earned: green, none: unseen), so a
## row is never wider or narrower after a tick.
##
## Nothing may move under the finger: a ticked item stays where it is (on the
## card until tomorrow, in the sheet until it is cleared), the sheet's status
## line is always there, and the box to type in is at the bottom, where the
## sheet (which grows upward) keeps it still; once the sheet scrolls,
## `_keep_form` scrolls by what was added. Taking an item off does move the
## rows above it, so taps are ignored for a moment afterwards (QUIET_MS).
##
## THE ORDER (2026-12-06, "Add ability to move tasks around to prioritize
## order"): every row of the sheet starts with a grip (`Grip`, meta
## `todo_grip` = the item's id). A drag on it (a finger through TouchScroll's
## `tt_pan`, a mouse here) lifts the row: it follows the finger over the others,
## which step aside one place at a time as it comes over them (SWAP_AT; a
## click each), and the sheet scrolls when the finger is near its top or bottom edge.
## On the lift the order is stored (App.order_todos) and the sheet is built
## again with the row where it was let go, so nothing jumps; taps are ignored
## for QUIET_MS after. A tap on a grip only says how it works. The Hero tab's
## card has no grips: it shows the first rows of the order set here.

const QUIET_MS = 400
static var _quiet_until: int = 0


static func _busy() -> bool:
	return Time.get_ticks_msec() < _quiet_until


## A tick box: empty while to do, ticked once done (Kit.tick_box, the same
## box as everywhere else).
static func _box(done: bool) -> Control:
	var box = Kit.tick_box(done)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_meta("todo_box", done)
	return box


## The "+20 XP" chip: the same padding and the same words in every state, so
## it is as wide open as earned; `state` is "open" (solid gold, like every other
## reward chip: a tick pays it), "earned" (green: paid) or "none" (unseen, the
## slot kept).
## (2026-11-27 review: it was a pale flat box with a thin gold rim beside the solid bevelled "+250" chips) a
## bevelled tag (Kit.tag) like Parts.xp_chip, gold while to be had, green once earned.
static func _bonus_chip(state: String) -> Control:
	var chip = Kit.tag("+%d XP" % Todos.BONUS_XP, Pal.GOOD if state == "earned" else Pal.ACCENT, true, 11)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	chip.set_meta("todo_bonus", state)
	if state == "none":
		chip.modulate.a = 0.0
	return chip


## One item: a flat row with its box and its words; a tap anywhere on it ticks
## or unticks it. With `on_remove`, a cross at the end takes it off the list;
## `wrap` lets long words run over several lines (the sheet) in place of being
## cut off (the card).
static func _row(t: Dictionary, on_toggle: Callable, on_remove: Callable = Callable(), wrap: bool = false, on_drag: Callable = Callable()) -> Control:
	var done = bool(t.done)
	var c = Kit.row(Callable(), Pal.GOOD if done else Pal.LINE, Pal.GOOD if done else null, 8, 0)
	# The row itself goes to the tap: what a tick pays rises from it. (Bound
	# on top of what `on_toggle` already carries, it arrives FIRST.)
	c.on_tap(on_toggle.bind(c))
	c.set_meta("todo_row", str(t.id))
	# (the row is found again by its item after a tick: its tooltip changes)
	c.set_meta("anchor_id", "todo:" + str(t.id))
	c.tooltip_text = "Untick it" if done else "Tick it off"
	var h = Kit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on_drag.is_valid():
		var g = Grip.new(c, on_drag)
		g.set_meta("todo_grip", str(t.id))
		h.add_child(g)
	h.add_child(_box(done))
	var col = Pal.MUTED if done else Pal.TEXT
	var l = Kit.para(str(t.text), 15, col) if wrap else Kit.clip(str(t.text), 15, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	# The small bonus a tick pays (Todos.bonus_for): bright while it is to be
	# had, quiet once earned. The slot is always there (unseen when there is
	# nothing to say), so a row is as wide ticked as not and no words reflow.
	var claims = App.saved.claims
	var bonus = 0 if done else Todos.bonus_for(claims, str(t.id), App.today)
	var earned = done and Todos.paid(claims, str(t.id))
	h.add_child(_bonus_chip("open" if bonus > 0 else ("earned" if earned else "none")))
	if on_remove.is_valid():
		var x = Kit.icon_button("close", on_remove, "Take it off the list", 30)
		x.set_meta("todo_remove", str(t.id))
		h.add_child(Kit.vcenter(x))
	c.add(h)
	return c


## The sound of a tap on an item and, when the tick pays, the bonus rising
## from its row. Called BEFORE the list changes: the row is rebuilt after it.
static func _tap_fx(row, id: String, done: bool) -> void:
	var xp = Todos.bonus_for(App.saved.claims, id, App.today) if done else 0
	if xp <= 0:
		Sfx.tick()
		return
	Sfx.claim()
	if row is Control and is_instance_valid(row):
		Kit.floater(row, "+%d XP" % xp, Pal.ACCENT)


static func _toggle(row, id: String, done: bool) -> void:
	if _busy():
		return
	_tap_fx(row, id, done)
	App.set_todo_done(id, done)


## The Hero tab's section: the open items (and the ones ticked today), the
## open count and a key to add in its band.
static func card() -> Control:
	var list = App.todos()
	var shown = Todos.shown(list, App.today)
	var n = Todos.open_count(list)
	var right = Kit.hbox(8)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if n > 0:
		right.add_child(Kit.vcenter(Kit.label("%d open" % n, 12, Pal.MUTED, true)))
	# Small, so this band is as tall as the others (the whole section opens
	# the same sheet, so the key need not be a big target).
	var add = Kit.icon_button("plus", TodoView.open, "Add to your list", 28)
	if Kit.fingers:
		add.custom_minimum_size = Vector2(34, 34)
	add.set_meta("todo_plus", true)
	right.add_child(Kit.vcenter(add))
	var c = Kit.section("todo", "TO DO", "check", Pal.MUTED, right, TodoView.open, 6, 10)
	c.tooltip_text = "Your list of things to do. Ticking one off pays a small bonus."
	c.set_meta("todo_card", true)
	if list.is_empty():
		c.add(Kit.clip("Nothing on your list. Tap to add something.", 12, Pal.MUTED))
	elif shown.is_empty():
		c.add(Kit.clip("All ticked off.", 12, Pal.MUTED))
	else:
		for t in shown.slice(0, Todos.CARD_ROWS):
			c.add(_row(t, _toggle.bind(str(t.id), not bool(t.done))))
		if shown.size() > Todos.CARD_ROWS:
			c.add(Kit.clip("+%d more" % (shown.size() - Todos.CARD_ROWS), 12, Pal.MUTED))
	return c


## The sheet: the whole list, and the box to add to it.
static func open() -> void:
	Sfx.tap()
	var sh = Kit.sheet("To do")
	_fill(sh, {"text": ""})
	sh.open()


## (Re)build the sheet. `form` keeps what is being typed across a rebuild; the
## box to type in stays where it was on the screen.
static func _fill(sh, form: Dictionary, focus: bool = false) -> void:
	var before = null
	var old = sh.get_meta("form_row") if sh.has_meta("form_row") else null
	if old != null and is_instance_valid(old) and old.is_inside_tree():
		before = old.global_position.y
	for ch in sh.box.get_children():
		sh.box.remove_child(ch)
		ch.queue_free()
	var list = App.todos()
	if list.is_empty():
		sh.box.add_child(Kit.muted_para("A plain list for anything you need to do. It does not touch your training. Ticking one off pays a small bonus.", 13))
	if _drag != null and _drag.get("hold") is Callable and sh.box.sort_children.is_connected(_drag.hold):
		sh.box.sort_children.disconnect(_drag.hold)
	_drag = null
	for t in list:
		sh.box.add_child(_row(t, _toggle_in.bind(sh, form, str(t.id), not bool(t.done)), _remove_in.bind(sh, form, str(t.id)), true, _drag_row.bind(sh, form)))
	# Always there, so ticking a first item does not push the rows about.
	var done_n = Todos.done_count(list)
	var status = Kit.hbox(8)
	var said = Kit.label("%d open · %d done%s" % [Todos.open_count(list), done_n, " · drag to reorder" if list.size() > 1 else ""], 12, Pal.MUTED, true)
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(Kit.vcenter(said))
	var clear = Kit.link("Clear done", _clear_in.bind(sh, form))
	clear.disabled = done_n == 0
	clear.modulate.a = 1.0 if done_n > 0 else 0.35
	clear.set_meta("todo_clear", true)
	status.add_child(Kit.vcenter(clear))
	sh.box.add_child(status)
	# What a tick pays and how many are left today (always there, one line).
	var left = Todos.left_on(App.saved.claims, App.today)
	var pays = Kit.clip("+%d XP for each one ticked off · %s" % [Todos.BONUS_XP, ("%d of %d left today" % [left, Todos.BONUS_A_DAY]) if left > 0 else ("all %d used today" % Todos.BONUS_A_DAY)], 11, Pal.MUTED)
	pays.set_meta("todo_pays", true)
	sh.box.add_child(pays)
	# The box to type in, at the bottom: the sheet grows upward, so it stays put.
	var row = Kit.hbox(8)
	var input = Kit.input(str(form.text), "Something to do...")
	input.max_length = Todos.MAX_TEXT
	input.select_all_on_focus = false
	input.text_changed.connect(func(t): form.text = t)
	input.text_submitted.connect(func(_t): _add_in(sh, form))
	input.set_meta("todo_input", true)
	row.add_child(input)
	var add = Kit.button("Add", "primary", _add_in.bind(sh, form), "md")
	add.set_meta("todo_add", true)
	row.add_child(add)
	sh.set_meta("form_row", row)
	sh.box.add_child(row)
	var ok = Kit.button("Close", "ghost", sh.close, "lg")
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.box.add_child(ok)
	if before != null:
		_keep_form(sh, row, float(before))
	# With a keyboard, go on typing the next one (a phone opens its keyboard only for a tap).
	if focus and not TouchScroll.active and not Kit.fingers:
		input.grab_focus.call_deferred()


## Once the sheet scrolls, an item added above the box would push it down:
## scroll by as much, so it stays under the finger.
static func _keep_form(sh, row: Control, before: float) -> void:
	await sh.get_tree().process_frame
	await sh.get_tree().process_frame
	if not is_instance_valid(sh) or sh._closing or not is_instance_valid(row):
		return
	var moved = row.global_position.y - before
	if absf(moved) >= 1.0:
		sh._scroll.scroll_vertical += int(round(moved))


static func _add_in(sh, form: Dictionary) -> void:
	if Todos.clean(str(form.text)) == "":
		return
	if App.add_todo(str(form.text)) == null:
		return
	Sfx.tick()
	form.text = ""
	_fill(sh, form, true)


static func _toggle_in(row, sh, form: Dictionary, id: String, done: bool) -> void:
	if _busy():
		return
	_tap_fx(row, id, done)
	App.set_todo_done(id, done)
	_fill(sh, form)


static func _remove_in(sh, form: Dictionary, id: String) -> void:
	if _busy():
		return
	Sfx.tick()
	App.remove_todo(id)
	_quiet_until = Time.get_ticks_msec() + QUIET_MS
	_fill(sh, form)


static func _clear_in(sh, form: Dictionary) -> void:
	if _busy():
		return
	var n = App.clear_done_todos()
	if n > 0:
		Sfx.tick()
		App.toast("%d done item%s cleared" % [n, "" if n == 1 else "s"], "info", "check")
		_quiet_until = Time.get_ticks_msec() + QUIET_MS
	_fill(sh, form)


## A drag going on in the sheet: {row, order (the rows as they stand), sep,
## top0 (the first row's top in the box), center0 (the row's middle when it was
## picked up), scroll0, base (the first row's place in the box), want (where
## the row is drawn), hold (keeps it there when the box lays its rows out),
## ms (the last step, for the scrolling)}.
static var _drag = null

## Near the top or the bottom of the sheet's view (EDGE_PX), a dragged row
## scrolls the sheet at EDGE_SPEED pixels a second.
const EDGE_PX = 52.0
const EDGE_SPEED = 420.0
## A row steps aside once the finger is SWAP_AT of its height past its middle,
## coming towards it: a row dragged two rows' height lands two places on, and
## going back takes half a row more (no flicker at the line).
const SWAP_AT = 0.25


## The grip of a row, as the drag goes: `dy` is how far the finger went since
## it picked the row up; `done` on the lift.
static func _drag_row(grip, dy: float, done: bool, sh, form: Dictionary) -> void:
	var row = grip.row
	if not is_instance_valid(row) or not is_instance_valid(sh) or sh._closing:
		_drag = null
		return
	var box = row.get_parent()
	if _drag == null or _drag.row != row:
		if done or _busy():
			return
		var rows = box.get_children().filter(func(n): return n is Control and n.has_meta("todo_row"))
		if rows.size() < 2:
			return
		var sep = 0.0
		if rows.size() > 1:
			sep = rows[1].position.y - (rows[0].position.y + rows[0].size.y)
		_drag = {"row": row, "order": rows.duplicate(), "sep": sep, "top0": rows[0].position.y,
			"center0": row.position.y + row.size.y / 2.0, "scroll0": sh._scroll.scroll_vertical,
			"base": rows[0].get_index(), "want": row.position.y, "ms": Time.get_ticks_msec(), "scroll": float(sh._scroll.scroll_vertical)}
		# Lifted: over the others, a gold slip, a little bigger.
		row.z_index = 5
		if row is Card:
			row.flat(Pal.ACCENT, Pal.ACCENT, 0.3)
		row.pivot_offset = row.size / 2.0
		row.scale = Vector2(1.025, 1.025)
		var hold = func():
			if _drag != null and is_instance_valid(row) and _drag.row == row:
				row.position.y = float(_drag.want)
		box.sort_children.connect(hold)
		_drag["hold"] = hold
		Sfx.tick()
	var d = _drag
	if done:
		_drag = null
		if box.sort_children.is_connected(d.hold):
			box.sort_children.disconnect(d.hold)
		_quiet_until = Time.get_ticks_msec() + QUIET_MS
		var ids = d.order.map(func(r): return str(r.get_meta("todo_row")))
		if App.order_todos(ids):
			Sfx.pop()
		_fill(sh, form)
		return
	# Near the top or the bottom of the sheet's view: scroll that way.
	var sc = sh._scroll
	var at = box.global_position.y + float(d.center0) + dy + float(sc.scroll_vertical - int(d.scroll0))
	var view = sc.get_global_rect()
	var now = Time.get_ticks_msec()
	var dt = clampf(float(now - int(d.ms)) / 1000.0, 0.0, 0.05)
	d.ms = now
	var way = -1.0 if at < view.position.y + EDGE_PX else (1.0 if at > view.end.y - EDGE_PX else 0.0)
	if way != 0.0:
		d.scroll = clampf(float(d.scroll) + way * EDGE_SPEED * dt, 0.0, maxf(0.0, sc.get_v_scroll_bar().max_value - sc.size.y))
		sc.scroll_vertical = int(round(float(d.scroll)))
	else:
		d.scroll = float(sc.scroll_vertical)
	# The finger, in the box (scrolling does not move that).
	var y = float(d.center0) + dy + float(sc.scroll_vertical - int(d.scroll0))
	var order = d.order
	var k = order.find(row)
	var stepped = 0
	while true:
		var tops = _tops(d)
		if k > 0 and y < tops[k - 1] + order[k - 1].size.y * (0.5 + SWAP_AT):
			order[k] = order[k - 1]
			order[k - 1] = row
			k -= 1
			stepped -= 1
		elif k < order.size() - 1 and y > tops[k + 1] + order[k + 1].size.y * (0.5 - SWAP_AT):
			order[k] = order[k + 1]
			order[k + 1] = row
			k += 1
			stepped += 1
		else:
			break
	if stepped != 0:
		for i in order.size():
			box.move_child(order[i], int(d.base) + i)
		Sfx.step(-1 if stepped < 0 else 1)
	# The row follows the finger (held to the list's ends).
	var tops2 = _tops(d)
	var last = order.size() - 1
	var lo = float(tops2[0]) - 6.0
	var hi = float(tops2[last]) + order[last].size.y - row.size.y + 6.0
	d.want = clampf(y - row.size.y / 2.0, lo, hi)
	row.position.y = float(d.want)


## The tops of the rows in the drag's order, laid out one under the other.
static func _tops(d: Dictionary) -> Array:
	var out = []
	var y = float(d.top0)
	for r in d.order:
		out.append(y)
		y += r.size.y + float(d.sep)
	return out


## The handle a row of the sheet is dragged by: six dots. A finger's drag comes
## through TouchScroll (meta `tt_pan`, `pan_by`, which would otherwise scroll the
## sheet), a mouse's through _gui_input. While the finger is held still near an
## edge, _process keeps the sheet scrolling.
class Grip extends Control:
	var row: Control
	var on_drag: Callable
	var _on = false
	var _total = 0.0
	var _from = null

	func _init(p_row: Control, cb: Callable) -> void:
		row = p_row
		on_drag = cb
		set_meta("tt_pan", true)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_DRAG
		custom_minimum_size = Vector2(26 if Kit.fingers else 18, 22)
		size_flags_vertical = Control.SIZE_FILL
		tooltip_text = "Drag to move it up or down"
		set_process(false)

	func _draw() -> void:
		var col = Pal.ACCENT if _on else Pal.MUTED
		col.a = 1.0 if _on else 0.75
		var dot = 3.0
		var gap = 3.0
		var w = dot * 2.0 + gap
		var h = dot * 3.0 + gap * 2.0
		var x0 = round((size.x - w) / 2.0)
		var y0 = round((size.y - h) / 2.0)
		for cx in 2:
			for cy in 3:
				draw_rect(Rect2(x0 + cx * (dot + gap), y0 + cy * (dot + gap), dot, dot), col)

	func pan_by(px: Vector2, done: bool) -> void:
		if done:
			if _on:
				_on = false
				set_process(false)
				queue_redraw()
				on_drag.call(self, _total, true)
			_total = 0.0
			return
		if not _on:
			_on = true
			_total = 0.0
			set_process(true)
			queue_redraw()
		_total += px.y
		on_drag.call(self, _total, false)

	func _process(_delta: float) -> void:
		# Held still near an edge: the sheet goes on scrolling, and the row with it.
		if _on and is_inside_tree():
			on_drag.call(self, _total, false)

	func _hint() -> void:
		App.toast("Hold the dots and drag up or down to move it", "info", "check")

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouse and event.device == TouchScroll.MY_DEVICE:
			# A click TouchScroll made: a finger's drag comes through pan_by. A tap says how it works.
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not _on and Rect2(Vector2.ZERO, size).has_point(event.position):
				_hint()
			accept_event()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_from = event.global_position
			elif _from != null:
				_from = null
				if _on:
					pan_by(Vector2.ZERO, true)
				else:
					_hint()
			accept_event()
		elif event is InputEventMouseMotion and _from != null and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			if _on:
				pan_by(event.relative, false)
			elif event.global_position.distance_to(_from) >= 4.0:
				pan_by(event.global_position - _from, false)
			accept_event()
