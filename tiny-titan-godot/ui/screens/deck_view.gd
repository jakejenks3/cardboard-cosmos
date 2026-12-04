class_name DeckView
extends RefCounted
## The day's challenge deck on screen (DayDeck, 2026-12-03): the cards two across in the Hero tab's CHALLENGES
## section (home.gd), each a small card in its family's colour:
##   - a coloured strip: the card's icon, its name in capitals, and its heat as flames (1 to 3);
##   - what it asks, in a few bold words ("Lift 12,500 lb in all"), and a line of what it is (its vibe);
##   - the foot: a bar with "3 / 4", and in one slot of one height the reward, the Claim key once done, or DONE.
## A tap opens the card in a sheet with all it says (a phone shows no tooltip). Metas: `deck_card` = the card's
## slug on each card (and `deck_family`, `deck_done`), `deck_claim` = the mission's id on its Claim key,
## `deck_sheet` on the sheet. Nothing moves under the finger: a card's parts keep their heights whatever its state.


## The colour of a family of cards.
static func color_of(family: String) -> Color:
	match family:
		"poker":
			return Pal.DANGER
		"bullseye":
			return Pal.ACCENT2
		"rule":
			return Pal.REALM
		"explore":
			return Pal.SECOND
		"combo":
			return Pal.PULL
		"shape":
			return Pal.MISC
		"endurance":
			return Pal.CLIMB
		"hunt":
			return Pal.BOUNTY
	return Pal.LIFT


## The cards, two across.
static func grid(cards: Array) -> Container:
	var g = Kit.grid(2, 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in cards:
		g.add_child(tile(m))
	return g


## The strip across a card's top: its icon, the name in capitals, its heat as flames.
static func _strip(m: Dictionary, col: Color, px: int = 10) -> Control:
	var strip = PanelContainer.new()
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", Kit.tag_box(col, 4, 2))
	var h = Kit.hbox(3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(Icons.rect("check" if bool(m.done) else str(m.icon), 16)))
	var w = Kit.tag_words(Icons.strip_emoji(str(m.title)).to_upper(), px, col)
	w.clip_text = true
	w.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.custom_minimum_size = Vector2(20, 0)
	h.add_child(Kit.vcenter(w))
	var heat = Kit.hbox(0)
	heat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heat.tooltip_text = ["", "Easy", "Medium", "Hard"][clampi(int(m.get("heat", 1)), 1, 3)]
	for i in range(clampi(int(m.get("heat", 1)), 1, 3)):
		heat.add_child(Icons.rect("flame", 16))
	heat.set_meta("deck_heat", int(m.get("heat", 1)))
	h.add_child(Kit.vcenter(heat))
	strip.add_child(h)
	return strip


## The slot at a card's foot, one height whatever is in it: the reward, the Claim key, or DONE.
static func _slot(m: Dictionary, small: bool = true) -> Control:
	# (a stack: an unseen key of the Claim key's size under what is shown, so the slot is as tall whatever is in it)
	var stack = MarginContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	var ghost = Kit.button("·", "good", Callable(), "sm")
	ghost.modulate.a = 0.0
	ghost.disabled = true
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.focus_mode = Control.FOCUS_NONE
	ghost.size_flags_horizontal = Control.SIZE_SHRINK_END
	stack.add_child(ghost)
	var slot = HBoxContainer.new()
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.custom_minimum_size.y = 38 if Kit.fingers else 30
	slot.alignment = BoxContainer.ALIGNMENT_END
	stack.add_child(slot)
	if bool(m.claimed):
		var t = Kit.tag("DONE", Pal.GOOD, true, 11)
		t.set_meta("quest_done", str(m.id))
		slot.add_child(Kit.vcenter(t))
	elif bool(m.done):
		var claim = Kit.button("Claim +%s" % Xp.fmt_int(m.xp), "good", Callable(), "sm")
		claim.set_meta("anchor_id", "claim:" + str(m.id))
		claim.set_meta("deck_claim", str(m.id))
		claim.pressed.connect(Parts._claim.bind(m, claim))
		Fx.shine(claim, 2.6, 0.5, 0.45)
		slot.add_child(Kit.vcenter(claim))
	else:
		slot.add_child(Kit.vcenter(Parts.reward_plate(m.xp, 11 if small else 13)))
	return stack


## One card of the deck.
static func tile(m: Dictionary) -> Control:
	var col = color_of(str(m.get("family", "")))
	var done = bool(m.done)
	var claimed = bool(m.claimed)
	var t = Kit.row(open.bind(m), col, Pal.GOOD if (done and not claimed) else null, 6, 4, 0.22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_FILL
	t.tooltip_text = Icons.strip_emoji(str(m.get("desc", "")))
	t.set_meta("deck_card", str(m.get("card", "")))
	t.set_meta("deck_family", str(m.get("family", "")))
	t.set_meta("deck_done", done)
	t.set_meta("anchor_id", "deck:" + str(m.get("card", "")))
	t.add(_strip(m, Pal.GOOD if done else col))
	var ask = Kit.para(str(m.get("ask", "")), 13, Pal.TEXT, true)
	ask.max_lines_visible = 2
	ask.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ask.set_meta("deck_ask", str(m.get("ask", "")))
	t.add(ask)
	var vibe = Kit.para(str(m.get("vibe", "")), 11, Pal.MUTED)
	vibe.max_lines_visible = 2
	vibe.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vibe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vibe.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.add(vibe)
	var foot = Kit.hbox(6)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bv = Kit.vbox(2)
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ratio = clampf(float(m.progress) / float(m.target), 0.0, 1.0) if float(m.target) > 0.0 else 0.0
	bv.add_child(Kit.bar(ratio, Pal.GOOD if done else col, 5))
	var pl = Kit.clip(Parts.quest_progress_text(m, App.settings()), 10, Pal.MUTED, true)
	pl.set_meta("deck_progress", str(m.get("card", "")))
	bv.add_child(pl)
	foot.add_child(bv)
	foot.add_child(_slot(m))
	t.add(foot)
	return t


## Tomorrow's cards, small (a preview: home.gd's TOMORROW'S DECK): two across, each its strip and what it asks on
## one line; a tap opens it (`open(m, true)`). Meta `deck_next` = the card's slug.
static func next_grid(cards: Array) -> Container:
	var g = Kit.grid(2, 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in cards:
		var col = color_of(str(m.get("family", "")))
		var t = Kit.row(open.bind(m, true), col, null, 4, 3, 0.15)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.tooltip_text = Icons.strip_emoji(str(m.get("desc", "")))
		t.set_meta("deck_next", str(m.get("card", "")))
		t.set_meta("anchor_id", "deck_next:" + str(m.get("card", "")))
		t.add(_strip(m, col, 9))
		var ask = Kit.clip(str(m.get("ask", "")), 11, Pal.TEXT, true)
		ask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add(ask)
		g.add_child(t)
	return g


## A card in full: its strip, what it asks, what counts, how far, its reward or the Claim key. `ahead`: one of
## tomorrow's cards (nothing to claim yet; the sheet says it is a preview).
static func open(m: Dictionary, ahead: bool = false) -> void:
	Sfx.tap()
	var sh = Kit.sheet(Icons.strip_emoji(str(m.title)))
	sh.set_meta("deck_sheet", str(m.get("card", "")))
	sh.set_meta("deck_sheet_ahead", ahead)
	var col = color_of(str(m.get("family", "")))
	sh.box.add_child(_strip(m, Pal.GOOD if bool(m.done) else col, 12))
	sh.box.add_child(Kit.para(str(m.get("ask", "")), 17, Pal.TEXT, true))
	sh.box.add_child(Kit.para(str(m.get("vibe", "")), 13, Pal.MUTED))
	sh.box.add_child(Kit.para(Icons.strip_emoji(str(m.get("desc", ""))), 13, Pal.TEXT))
	var ratio = clampf(float(m.progress) / float(m.target), 0.0, 1.0) if float(m.target) > 0.0 else 0.0
	sh.box.add_child(Kit.bar(ratio, Pal.GOOD if bool(m.done) else col, 10))
	var foot = Kit.hbox(8)
	var pl = Kit.label(Parts.quest_progress_text(m, App.settings()), 13, Pal.TEXT, true)
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(Kit.vcenter(pl))
	foot.add_child(_slot(m, false))
	sh.box.add_child(foot)
	if ahead:
		sh.box.add_child(Kit.para("One of tomorrow's challenges, drawn from tomorrow's lifts as they stand now (your prep, when you made one). It counts tomorrow: change the prep and the deck can change with it.", 11, Pal.MUTED))
	else:
		sh.box.add_child(Kit.para("Today's challenges are drawn from the lifts planned (your prep, when you made one). None asks you to beat last time (each lift's own mission does): they ask for a shape of workout. They count your sets by themselves; the deck is new every day.", 11, Pal.MUTED))
	sh.open()
