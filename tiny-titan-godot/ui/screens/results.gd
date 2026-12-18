class_name ResultsOverlay
extends Control
## The results reel shown after logging (port of screens/Results.tsx).
##
## The shell creates it with `.new()`, anchors it over the app column, adds it
## to the tree and calls `setup(result)` with result = {"key", "title", "events"}
## (events from Diff.diff_states / diff_bulk / diff_body). Timeline, as on the
## web: the XP number counts up (1 s) → the discipline bar fills → the hero bar
## fills (wrapping on each level-up) → the other events pop in one by one →
## "Continue". A click anywhere, Space or Enter skips to the end; `finished`
## is emitted once when the player closes it.
##
## While the campaign is off the screens (Campaign.ON_SCREEN false) a "boss"
## event gets no card: `setup` leaves it out of `_cards`, nothing else changes.
##
## Every pause is a Tween bound to this node, so when the overlay is freed
## mid-sequence the paused coroutine is simply dropped (a SceneTree timer would
## try to resume it on a freed instance). Each step also checks `_gen`, which
## a skip or close bumps, so a skipped reel never runs another step.
##
## The Workshop look (2026-11-27 review): the planks behind it, the title on a
## wooden sign, the hero in a wooden window; on a dark filled card (a bounty, a
## boss) the words are cream and the numbers gold; gold words and numbers on
## paper are a deep gold (`_paper_ink`).

signal finished

const HEADER_TYPES = ["xp", "import", "bodyxp", "levelup"]

var _title: String = ""
var _events: Array = []
var _cards: Array = []
var _xp_ev = null
var _import_ev = null
var _body_ev = null
var _hero_pair = null
var _leveled: bool = false
var _amount: int = 0
var _phase: String = "xp"  # xp | disc | hero | cards | done
var _shown: int = 0
var _gen: int = 0
var _closed: bool = false
var _press_pos = null

var _scroll: ScrollContainer
var _bars: VBoxContainer
var _cards_box: VBoxContainer
var _hero: HeroView
var _xp_rect: TextureRect
var _xp_color: Color = Pal.ACCENT
var _xp_scale: int = 4
var _footer_btn: Button
var _confetti: Confetti
var _shake_tw: Tween = null
var _shake_rest = Vector2.ZERO
var _disc_bar = null
var _hero_bar = null
var _count_tween = null
var _equip_buttons: Array = []  # [{"button", "item"}]
var _pet_buttons: Array = []  # [{"button", "pet"}]
## The workout replay (a lift session): App.replay_moves, the caption under the
## hero and whether it is still playing.
var _replay: Array = []
var _cap_a: Label = null
var _cap_b: Label = null
var _replaying: bool = false


func setup(result: Dictionary) -> void:
	_title = Icons.strip_emoji(str(result.get("title", "")))
	_events = result.get("events", [])
	_replay = result.get("replay", [])
	for e in _events:
		match e.type:
			"xp":
				if _xp_ev == null:
					_xp_ev = e
			"import":
				if _import_ev == null:
					_import_ev = e
			"bodyxp":
				if _body_ev == null:
					_body_ev = e
			"levelup":
				_leveled = true
		if ["item", "pet", "coins", "bounty"].has(str(e.type)) and not Items.ON_SCREEN:
			# Gear, companions and coins are off the screens (Items.ON_SCREEN), and the old weekly bounty with them
			# (its place is the weekly boss's card, "wboss", 2026-12-04).
			continue
		if e.type == "achievement" and not Achievements.shown(Achievements.by_id(str(e.get("id", "")))):
			# A trophy of something off the screens (gear, companions, the shop, the campaign): no card.
			continue
		if e.type == "boss" and not Campaign.ON_SCREEN:
			# The campaign is off the screens: its fight is no card of the reel. The
			# event itself stays in `_events` (the rules made it, and App orders the
			# bounty card by it); only the card is left out.
			continue
		if not HEADER_TYPES.has(e.type):
			_cards.append(e)
	if _xp_ev != null:
		_amount = int(_xp_ev.amount)
		_hero_pair = _xp_ev.hero
		_xp_color = Pal.disc(_xp_ev.discipline)
	elif _import_ev != null:
		_amount = int(_import_ev.xp)
		_hero_pair = _import_ev.hero
	elif _body_ev != null:
		_amount = int(_body_ev.amount)
		_hero_pair = _body_ev.hero
	_build()
	_run()
	if not _replay.is_empty():
		_play_replay()


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var base = ColorRect.new()
	base.color = Pal.BG
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	# (2026-11-27 Workshop review: the reel floated on a plain dark gradient) The page's own planks behind it,
	# as behind every tab, and a soft warm glow over them behind the hero.
	var planks = TextureRect.new()
	planks.texture = PixBox.planks()
	planks.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	planks.stretch_mode = TextureRect.STRETCH_TILE
	planks.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	planks.set_anchors_preset(Control.PRESET_FULL_RECT)
	planks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(planks)
	var bg = TextureRect.new()
	var grad = Gradient.new()
	grad.set_color(0, Pal.with_alpha(Pal.ACCENT, 0.12))
	grad.set_color(1, Pal.with_alpha(Pal.BG, 0.0))
	var gt = GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.2)
	gt.fill_to = Vector2(0.5, 0.62)
	gt.width = 128
	gt.height = 128
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var root = Kit.vbox(0)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_scroll)
	var content = Kit.vbox(0)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(Kit.pad(content, 16, 24, 16, 16))
	_scroll.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL

	content.add_child(_build_head())
	_bars = Kit.vbox(14)
	content.add_child(Kit.pad(_bars, 0, 18, 0, 18))
	_cards_box = Kit.vbox(10)
	content.add_child(_cards_box)

	_footer_btn = Kit.button("Tap to skip", "ghost", _on_footer, "lg")
	_footer_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_btn.custom_minimum_size = Vector2(0, 58)
	root.add_child(Kit.pad(_footer_btn, 16, 12, 16, 16))

	_confetti = Confetti.new()
	_confetti.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_confetti)


## The head of the reel. (2026-11-27 Workshop review: it floated on the dark with nothing round it) The title
## on a wooden sign, the hero (and the replay's caption) in a wooden window, the XP big and bright on the
## planks under it.
func _build_head() -> Control:
	var head = Kit.vbox(8)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	var scale_px = 2
	if PixelFont.measure(_title).x * 2 > 340:
		scale_px = 1
	var plate = PanelContainer.new()
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.add_theme_stylebox_override("panel", Kit.sign_box(_xp_color))
	plate.add_child(PixelFont.rect(_title.to_upper(), scale_px, Pal.CREAM))
	head.add_child(plate)
	Kit.pop(plate, 1.15, 0.4)

	var stage = Kit.card(4, Callable(), 10)
	stage.set_meta("reel_stage", true)
	_hero = HeroView.new()
	_hero.happy = true
	_hero.forced_pose = "flex" if _leveled else "idle"
	_hero.min_scale = 3
	_hero.setup(App.state, App.profile(), App.shown_loadout(), App.shown_pet(), false)
	_hero.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.add(_hero)
	if not _replay.is_empty():
		stage.add(_caption())
	head.add_child(stage)

	# The XP as big as it fits: the number the whole reel is about.
	var widest = PixelFont.measure("+%s XP" % Xp.fmt_int(_amount)).x
	_xp_scale = 5
	while _xp_scale > 2 and widest * _xp_scale > 390:
		_xp_scale -= 1
	_xp_rect = PixelFont.rect("+0 XP", _xp_scale, _xp_color)
	_xp_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_xp_rect.tooltip_text = _breakdown()
	_xp_rect.mouse_filter = Control.MOUSE_FILTER_PASS
	head.add_child(_xp_rect)
	_set_count(0.0)
	_count_tween = create_tween()
	_count_tween.tween_method(_set_count, 0.0, float(_amount), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var summary = _summary()
	if summary != null:
		head.add_child(summary)
	return head


## Where the XP came from, line by line (the XP number's tooltip).
func _breakdown() -> String:
	if _xp_ev == null:
		return ""
	var bits = PackedStringArray()
	for p in _xp_ev.parts:
		bits.append("%s +%s" % [Parts.xp_label_no_time(Units.text(Icons.strip_emoji(p.label), App.settings())), Xp.fmt_int(p.xp)])
	if int(_xp_ev.prBonus) > 0:
		bits.append("PR bonus +%s" % Xp.fmt_int(_xp_ev.prBonus))
	if float(_xp_ev.get("bonusPct", 0)) > 0.0:
		bits.append("includes +%d%% gear bonus" % TTUtil.jsround(float(_xp_ev.bonusPct) * 100.0))
	return "\n".join(bits)


## Under the XP: a few chips instead of a sentence (the full breakdown is the tooltip).
func _summary():
	var f = Kit.flow(6)
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	if _import_ev != null:
		f.add_child(Kit.pill("calendar", "%d sessions" % int(_import_ev.count), Pal.PANEL2, "", Pal.TEXT))
		for d in TT.SESSION_KINDS:
			var v = int(_import_ev.byDiscipline.get(d, 0))
			if v > 0:
				f.add_child(Kit.pill(d, "+" + Xp.fmt_int(v), Pal.disc(d), "", Color.WHITE))
		return f
	if _body_ev != null:
		if int(_body_ev.amount) > 0:
			f.add_child(Kit.pill("scale", "Weekly check-in", Pal.GOOD))
		else:
			f.add_child(Kit.pill("check", "Logged", Pal.PANEL2, "", Pal.TEXT))
		return f
	if _xp_ev != null:
		if int(_xp_ev.prBonus) > 0:
			f.add_child(Kit.pill("trophy", "PR +%s" % Xp.fmt_int(_xp_ev.prBonus), Pal.ACCENT))
		if float(_xp_ev.get("bonusPct", 0)) > 0.0:
			f.add_child(Kit.pill("chest", "+%d%% gear" % TTUtil.jsround(float(_xp_ev.bonusPct) * 100.0), Pal.GOOD))
	if f.get_child_count() == 0:
		f.queue_free()
		return null
	return f


func _set_count(v: float) -> void:
	if not is_instance_valid(_xp_rect):
		return
	var t = PixelFont.tex("+%s XP" % Xp.fmt_int(TTUtil.jsround(v)), _xp_color)
	_xp_rect.texture = t
	_xp_rect.custom_minimum_size = Vector2(t.get_width() * _xp_scale, t.get_height() * _xp_scale)


# ---------------------------------------------------------------------------
# Workout replay: the hero does two reps of each exercise (press, pull, squat,
# curl) while its name and sets show under it, then the whole workout in a line.
# The caption keeps its height, so nothing below it moves.
# ---------------------------------------------------------------------------

## A colour for words and pixel numbers on the reel's paper (its cards, the hero's window): darkened in its
## own hue until it reads, as ui/ink.gd does when a word enters the tree; done here for the colours set
## later or drawn into a picture (2026-11-27 Workshop review: gold on paper looked faded).
static func _paper_ink(c: Color) -> Color:
	return Ink.adjust(c, Pal.PANEL, Ink.MIN_PIXEL)


func _caption() -> Control:
	var box = Kit.vbox(0)
	box.custom_minimum_size = Vector2(0, 40)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap_a = Kit.clip("", 16, _paper_ink(Pal.LIFT), true)
	_cap_a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_b = Kit.clip("", 12, Pal.MUTED)
	_cap_b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_cap_a)
	box.add_child(_cap_b)
	return box


func _play_replay() -> void:
	var gen = _gen
	_replaying = true
	var n = _replay.size()
	for i in range(n):
		var mv = _replay[i]
		_cap_a.text = str(mv.move).to_upper()
		var bits = PackedStringArray(["%d of %d" % [i + 1, n]])
		if str(mv.variation) != "":
			bits.append(str(mv.variation))
		if str(mv.sets) != "":
			bits.append(str(mv.sets))
		_cap_b.text = "  ·  ".join(bits)
		Kit.pop(_cap_a, 1.08, 0.2)
		for rep in range(2):
			_hero.forced_pose = str(mv.pose)
			await _wait(0.45)
			if not _alive(gen):
				return
			_hero.forced_pose = "idle"
			await _wait(0.3)
			if not _alive(gen):
				return
	_end_replay()


## The replay's last word: the whole workout, and the hero back to its pose.
func _end_replay() -> void:
	if not _replaying:
		return
	_replaying = false
	var sets = 0
	var vol = 0.0
	for mv in _replay:
		sets += int(mv.n)
		vol += float(mv.vol)
	_cap_a.text = "WORKOUT DONE"
	var bits = PackedStringArray(["%d exercise%s" % [_replay.size(), "" if _replay.size() == 1 else "s"], "%d sets" % sets])
	if vol > 0.0:
		bits.append("%s moved" % Fmt.fmt_weight(vol, App.weight_unit()))
	_cap_b.text = "  ·  ".join(bits)
	_hero.forced_pose = "flex" if (_leveled or _phase == "done") else "idle"


# ---------------------------------------------------------------------------
# Timeline
# ---------------------------------------------------------------------------

## Pause for `secs`. Bound to this node: if the overlay is freed, it never returns.
func _wait(secs: float) -> void:
	var tw = create_tween()
	tw.tween_interval(secs)
	await tw.finished


func _alive(gen: int) -> bool:
	return is_instance_valid(self) and is_inside_tree() and gen == _gen and not _closed


func _run() -> void:
	var gen = _gen
	await _wait(1.0)
	if not _alive(gen):
		return
	if _xp_ev != null and _xp_ev.get("disc") != null:
		_phase = "disc"
		var secs = _ensure_disc_bar().play()
		await _wait(secs)
		if not _alive(gen):
			return
	if _hero_pair != null:
		_phase = "hero"
		var secs2 = _ensure_hero_bar().play()
		await _wait(secs2)
		if not _alive(gen):
			return
	_phase = "cards"
	for i in range(_cards.size()):
		var delay = 0.3
		if i > 0:
			delay = 1.1 if ["boss", "bounty", "wboss"].has(_cards[i - 1].type) else 0.65
		# A long reel (a big import) speeds up a little after the first ten.
		if i >= 10:
			delay *= 0.6
		await _wait(delay)
		if not _alive(gen):
			return
		_reveal(i, true)
	_set_done()


func _ensure_disc_bar() -> XpBarAnim:
	if _disc_bar == null:
		var d = _xp_ev.discipline
		_disc_bar = XpBarAnim.new()
		_disc_bar.setup(_xp_ev.disc.before, _xp_ev.disc.after, Pal.disc(d), TT.DISCIPLINE_META[d].name, d)
		_disc_bar.level_up.connect(_on_bar_level_up)
		_bars.add_child(_disc_bar)
		_pop_in(_disc_bar, 0.35)
	return _disc_bar


func _ensure_hero_bar() -> XpBarAnim:
	if _hero_bar == null:
		_hero_bar = XpBarAnim.new()
		_hero_bar.setup(_hero_pair.before, _hero_pair.after, Pal.ACCENT, "Hero", "star")
		_hero_bar.level_up.connect(_on_bar_level_up)
		_bars.add_child(_hero_bar)
		_pop_in(_hero_bar, 0.35)
	return _hero_bar


func _on_bar_level_up(_level) -> void:
	_confetti.burst(1.2)


func _reveal(i: int, animate: bool) -> void:
	var ev = _cards[i]
	_shown = i + 1
	if animate:
		match ev.type:
			"item":
				var it = Items.by_id(ev.id)
				Sfx.drop(it.rarity if it != null else "common")
			"achievement":
				Sfx.achievement()
			"pet":
				Sfx.pet()
			"goal":
				Sfx.level_up()
				_confetti.burst(1.2)
				_shake()
			"receipt":
				Sfx.claim()
			"mission":
				Sfx.achievement()
				_confetti.burst(0.6)
			"reprec":
				# A rep record is a record: the same fanfare as a heavier set.
				Sfx.pr()
				Sfx.level_up()
				_confetti.burst(1.0)
				_shake()
			"beat":
				# Beating last time is the point of training: it gets its moment.
				Sfx.level_up()
				_confetti.burst(1.0 if bool(ev.get("big", false)) else 0.6)
				if bool(ev.get("big", false)):
					_shake()
			"pr":
				# A record is the big moment: a fanfare, confetti and a shake.
				Sfx.pr()
				Sfx.level_up()
				_confetti.burst(1.0)
				_shake()
			"boss":
				if ev.defeated:
					Sfx.boss_down()
					_confetti.burst(1.2)
				else:
					Sfx.hit()
			"bounty":
				if ev.defeated or ev.crushed:
					Sfx.boss_down()
					_confetti.burst(1.0)
				else:
					Sfx.hit()
			"wboss":
				if bool(ev.felled) or bool(ev.crushed):
					Sfx.boss_down()
					_confetti.burst(1.2)
					_shake()
				else:
					Sfx.hit()
					if ev.parts.any(func(p): return bool(p.broke)):
						_confetti.burst(0.5)
			"coins":
				Sfx.claim()
			"rank":
				Sfx.rank()
				_confetti.burst(1.2)
			"stage":
				Sfx.stage()
				_confetti.burst(1.2)
			_:
				Sfx.tap()
	var card = _build_card(ev, animate)
	if card == null:
		return
	_cards_box.add_child(card)
	if animate:
		_pop_in(card, 0.45)
		_scroll_to_end()
		var col = _burst_color(ev)
		if col != null:
			var tw = card.create_tween()
			tw.tween_interval(0.3)
			tw.tween_callback(func(): Kit.burst(card, col, 20))
		if ev.type == "pr" or ev.type == "goal" or ev.type == "reprec" or (ev.type == "beat" and bool(ev.get("big", false))):
			_fireworks(card)


## A record's fireworks: bursts of gold, green and blue over its card, then a
## gold sweep and twinkles that stay on it.
func _fireworks(card: Control) -> void:
	var tw = card.create_tween()
	for k in range(3):
		var col = [Pal.ACCENT, Pal.GOOD, Pal.SECOND][k]
		tw.tween_interval(0.25)
		tw.tween_callback(func(): Kit.burst(card, col, 26))
	Fx.shine(card, 2.2, 0.6, 0.55)
	Fx.twinkle(card, Pal.ACCENT, 4)


## A short shake of the whole reel (a record). A shake still running is
## stopped first, so records in a row never leave the reel off its place.
func _shake() -> void:
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
		position = _shake_rest
	_shake_rest = position
	_shake_tw = create_tween()
	for off in [Vector2(-6, 2), Vector2(5, -3), Vector2(-4, 3), Vector2(3, -2), Vector2(-2, 1)]:
		_shake_tw.tween_property(self, "position", _shake_rest + off, 0.035)
	_shake_tw.tween_property(self, "position", _shake_rest, 0.05)


func _skip() -> void:
	if _phase == "done" or _closed:
		return
	_gen += 1
	if _count_tween != null and _count_tween.is_valid():
		_count_tween.kill()
	_set_count(float(_amount))
	if _xp_ev != null and _xp_ev.get("disc") != null:
		_ensure_disc_bar().finish_now()
	if _hero_pair != null:
		_ensure_hero_bar().finish_now()
	for i in range(_shown, _cards.size()):
		_reveal(i, false)
	_end_replay()
	_set_done()


func _set_done() -> void:
	_phase = "done"
	_footer_btn.text = "Continue"
	Kit.style_button(_footer_btn, "primary", "lg")
	_footer_btn.add_theme_font_size_override("font_size", 20)
	Kit.pop(_footer_btn, 1.06, 0.3)
	if not _replaying:
		_hero.forced_pose = "flex"


func _close() -> void:
	if _closed:
		return
	_closed = true
	_gen += 1
	finished.emit()


func _on_footer() -> void:
	if _phase == "done":
		_close()
	else:
		_skip()


func _scroll_to_end() -> void:
	# Let the containers lay the new card out first.
	await _wait(0.05)
	if not is_instance_valid(self) or not is_inside_tree() or _closed:
		return
	var target = int(_scroll.get_v_scroll_bar().max_value - _scroll.size.y)
	if target <= _scroll.scroll_vertical:
		return
	var tw = create_tween()
	tw.tween_property(_scroll, "scroll_vertical", target, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The web's `pop` keyframes: scale 0.6 → 1 with an overshoot, fading in.
func _pop_in(c: Control, dur: float) -> void:
	c.modulate.a = 0.0
	c.scale = Vector2(0.6, 0.6)
	c.resized.connect(func(): c.pivot_offset = c.size / 2.0)
	var tw = c.create_tween()
	tw.set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, dur * 0.6)


# ---------------------------------------------------------------------------
# Input: a click anywhere (not on a button), Space or Enter skips; once the reel
# is done, Space / Enter also close it (the Continue button).
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _closed or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			_on_footer()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not get_global_rect().has_point(event.position):
			return
		if event.pressed:
			_press_pos = event.position
		elif _press_pos != null:
			var moved = event.position.distance_to(_press_pos)
			_press_pos = null
			if moved < 12.0 and _phase != "done" and not _over_button(self, event.position):
				_skip()


func _over_button(node: Node, pos: Vector2) -> bool:
	for c in node.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is BaseButton and c.get_global_rect().has_point(pos):
			return true
		if _over_button(c, pos):
			return true
	return false


# ---------------------------------------------------------------------------
# Event cards
# ---------------------------------------------------------------------------

## The colour of the sparks when a card is revealed, or null for no burst.
## Trophies, loot, companions, ranks and evolutions are rewards and get one;
## a boss gets its burst when it goes down.
func _burst_color(ev: Dictionary):
	match ev.type:
		"achievement":
			var a = Achievements.by_id(ev.id)
			if a != null:
				return Pal.hex(Achievements.TIER_COLOR[Achievements.tier_of(a)])
		"item":
			var it = Items.by_id(ev.id)
			if it != null:
				return Pal.rarity(it.rarity)
		"pet":
			var pet = Pets.by_id(ev.id)
			if pet != null:
				return Pal.rarity(pet.rarity)
		"rank":
			return Pal.hex(Xp.RANKS[int(ev.to)].color)
		"stage", "pr", "coins", "goal", "reprec":
			return Pal.ACCENT
		"beat", "mission":
			return Pal.GOOD
	return null


## A reel card: a pixel panel colour-coded by what it shows.
## {panel (Card), row (HBox), main (VBox)}.
func _rcard(color: Color, fill: bool = false) -> Dictionary:
	var card = Kit.card(4, Callable(), 12)
	card.accent(color, fill)
	var row = Kit.hbox(12)
	card.add(row)
	var main = Kit.vbox(3)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return {"panel": card, "row": row, "main": main}


## The picture of a card on a raised plate in its colour.
func _plate(content: Control, color: Color, px: int = 52) -> Control:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(px, px)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", PixBox.make(Pal.deep(color), {"ring": color, "lip": 1, "lip_color": Pal.OUTLINE, "pad_h": 2, "pad_v": 2}))
	p.add_child(Kit.center(content))
	return p


func _icon_cell(icon: String, color: Color) -> Control:
	return _plate(Icons.rect(icon, 32), color)


## The small coloured tag above a card's title ("GOLD TROPHY", "LOOT DROP").
func _kicker(text: String, color: Color) -> Control:
	return Kit.tag(text, color, true, 10)


func _title_l(text: String) -> Label:
	return Kit.para(text, 16, null, true)


func _sub(text: String) -> Label:
	return Kit.clip(text, 13, Pal.MUTED)


func _perk_l(text: String) -> Label:
	return Kit.para(text, 13, Pal.GOOD, true)


func _finish(c: Dictionary, left: Control) -> Control:
	if left != null:
		c.row.add_child(left)
	c.row.add_child(c.main)
	return c.panel


func _build_card(ev: Dictionary, animate: bool):
	match ev.type:
		"boss":
			return _boss_card(ev, animate)
		"bounty":
			return _bounty_card(ev, animate)
		"wboss":
			return _wboss_card(ev, animate)
		"coins":
			var c = _rcard(Pal.ACCENT)
			c.main.add_child(_kicker("COINS", Pal.ACCENT))
			var h = Kit.hbox(8)
			h.add_child(PixelFont.rect("+" + Xp.fmt_int(ev.amount), 3, _paper_ink(Pal.ACCENT)))
			h.add_child(Kit.vcenter(Kit.label("for the shop", 14, null, true)))
			c.main.add_child(h)
			c.main.add_child(_sub("%s in your purse" % Xp.fmt_int(ev.balance)))
			c.panel.tooltip_text = "1 coin per 10 XP, plus %s, trophies and missions. Spend them in Armory, Shop." % ("bounties, bosses" if Campaign.ON_SCREEN else "bounties")
			return _finish(c, _icon_cell("coin", Pal.ACCENT))
		"rank":
			var rank = Xp.RANKS[int(ev.to)]
			var rc = Pal.hex(rank.color)
			var m = TT.DISCIPLINE_META[ev.discipline]
			var c = _rcard(rc)
			var kick = Kit.hbox(6)
			kick.add_child(_kicker("RANK UP", rc))
			kick.add_child(Icons.rect(ev.discipline, 16))
			c.main.add_child(kick)
			c.main.add_child(Kit.rich("[color=%s]%s →[/color] [color=%s]%s[/color]" % [Kit.hex_of(Pal.MUTED), Kit.esc(Xp.RANKS[int(ev.from)].name), Kit.hex_of(_paper_ink(rc)), Kit.esc(rank.name)], 17, null))
			c.panel.tooltip_text = "%s level %d reached." % [m.statName, int(rank.minLevel)]
			return _finish(c, _icon_cell("medal", rc))
		"stage":
			return _stage_card(ev)
		"project":
			return _project_card(ev)
		"goal":
			return _goal_card(ev)
		"beat":
			return _beat_card(ev)
		"reprec":
			return _rep_card(ev)
		"receipt":
			return _receipt_card(ev)
		"mission":
			return _mission_card(ev)
		"pr":
			var c = _rcard(Pal.ACCENT)
			c.main.add_child(_kicker("NEW RECORD", Pal.ACCENT))
			c.main.add_child(_title_l(Icons.strip_emoji(ev.title)))
			c.main.add_child(_sub(Icons.strip_emoji(ev.detail)))
			return _finish(c, _icon_cell(Icons.for_emoji(ev.icon), Pal.ACCENT))
		"achievement":
			var a = Achievements.by_id(ev.id)
			if a == null:
				return null
			var tier = Achievements.tier_of(a)
			var tc = Pal.hex(Achievements.TIER_COLOR[tier])
			var c = _rcard(tc)
			var kick = Kit.hbox(6)
			kick.add_child(_kicker("%s TROPHY" % tier.to_upper(), tc))
			kick.add_child(Parts.xp_chip(a.xp, 10))
			c.main.add_child(kick)
			c.main.add_child(_title_l(Icons.strip_emoji(a.name)))
			c.main.add_child(_sub(Units.text(Icons.strip_emoji(a.desc), App.settings())))
			c.panel.tooltip_text = Units.text(Icons.strip_emoji(a.desc), App.settings())
			return _finish(c, _icon_cell(Icons.for_emoji(a.icon), tc))
		"item":
			return _item_card(ev)
		"pet":
			return _pet_card(ev)
		"streak":
			var c = _rcard(Pal.ACCENT2)
			c.main.add_child(_kicker("STREAK", Pal.ACCENT2))
			var h = Kit.hbox(8)
			h.add_child(PixelFont.rect(str(int(ev.current)), 3, _paper_ink(Pal.ACCENT2)))
			h.add_child(Kit.vcenter(Kit.label("weeks in a row", 15, null, true)))
			c.main.add_child(h)
			c.panel.tooltip_text = "Consistency is the real superpower."
			return _finish(c, _icon_cell("flame", Pal.ACCENT2))
	return null


## A climbing project (game/projects.gd). A send of its grade asks "was it
## your project?": yes is the big moment (gold, fanfare, fireworks, +XP); a
## session that only tried it says how long it has been.
func _project_card(ev: Dictionary):
	var p = null
	for one in App.projects():
		if str(one.id) == str(ev.id):
			p = one
	if p == null:
		return null
	var st = Projects.status(p, App.sessions(), App.today)
	var c = _rcard(Pal.CLIMB, bool(ev.ask))
	var kick = _kicker("PROJECT", Pal.CLIMB)
	c.main.add_child(kick)
	c.main.add_child(_title_l(Projects.title(p)))
	# (on the filled card of a send, and on the gold one it turns into: cream; else ink on paper)
	var sub = Kit.para("", 13, Pal.CREAM if bool(ev.ask) else Pal.with_alpha(Pal.TEXT, 0.8))
	c.main.add_child(sub)
	var badge = ProjectsView.grade_badge(p, 44)
	var card = _finish(c, badge)
	if not bool(ev.ask):
		sub.text = "Session %d on it · %s so far. It will go." % [int(st.sessions), "%d tries" % int(st.tries) if int(st.tries) != 1 else "1 try"]
		return card
	sub.text = "You sent a %s. Was it your project?" % Projects.grade_text(p)
	var keys = Kit.hbox(8)
	var yes = Kit.button("Yes, I sent it!", "primary", Callable(), "md")
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no = Kit.button("Not this one", "ghost", Callable(), "md")
	keys.add_child(yes)
	keys.add_child(no)
	c.main.add_child(keys)
	yes.pressed.connect(func():
		App.send_project(str(p.id), str(ev.sessionId), str(ev.date))
		keys.queue_free()
		var done = Projects.status(p, App.sessions(), App.today)
		var gold = _kicker("PROJECT SENT", Pal.ACCENT)
		c.main.add_child(gold)
		c.main.move_child(gold, kick.get_index())
		kick.queue_free()
		c.panel.accent(Pal.ACCENT, true)
		var over = "picked and sent the same day" if int(done.days) == 0 else ("over %d day%s" % [int(done.days), "" if int(done.days) == 1 else "s"])
		sub.text = "%d session%s, %s. +%d XP" % [int(done.sessions), "" if int(done.sessions) == 1 else "s", over, Projects.SEND_XP]
		Sfx.pr()
		Sfx.level_up()
		_confetti.burst(1.4)
		_shake()
		_fireworks(card))
	no.pressed.connect(func():
		Sfx.tap()
		keys.queue_free()
		sub.text = "Still on it: session %d. It will go." % int(st.sessions))
	return card


func _boss_card(ev: Dictionary, animate: bool) -> Control:
	var boss = Campaign.boss_at(int(ev.index))
	var c = _rcard(Pal.HP, true)
	var bv = BossView.new()
	bv.setup(boss.id, 72.0, false)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var kick_row = Kit.hbox(6)
	kick_row.add_child(_kicker("BOSS FIGHT", Pal.HP))
	if ev.weak:
		kick_row.add_child(Kit.tag("×%s" % TTUtil.num_str(Campaign.WEAK_MULT), Pal.ACCENT, true, 10))
	c.main.add_child(kick_row)
	c.main.add_child(_title_l(boss.name))
	var max_hp = maxf(1.0, float(ev.maxHp))
	var hp = Kit.bar(float(ev.hpBefore) / max_hp, Pal.HP, 12)
	c.main.add_child(Kit.pad(hp, 0, 2, 0, 2))
	# (2026-11-27 Workshop review: dark ink on this dark card could not be seen) Cream words, gold numbers.
	var foot = Kit.rich("", 13, Pal.CREAM)
	c.main.add_child(foot)
	if ev.weak:
		c.panel.tooltip_text = "Super effective: its weakness hits for ×%s." % TTUtil.num_str(Campaign.WEAK_MULT)
	var parts = {"boss": boss, "ev": ev, "bv": bv, "kick_row": kick_row, "hp": hp, "foot": foot, "panel": c.panel}
	var card = _finish(c, bv)
	if animate:
		_boss_foot(parts, float(ev.hpBefore), false)
		var tw = card.create_tween()
		tw.tween_interval(0.2)
		tw.tween_callback(func():
			hp.set_value(float(ev.hpAfter) / max_hp, true, 0.7)
			bv.hit()
			_boss_foot(parts, float(ev.hpAfter), false))
		if ev.defeated:
			tw.tween_interval(0.7)
			tw.tween_callback(func(): _boss_down(parts, true))
	else:
		hp.set_value(float(ev.hpAfter) / max_hp, false)
		if ev.defeated:
			_boss_down(parts, false)
		else:
			_boss_foot(parts, float(ev.hpAfter), false)
	return card


## The weekly bounty taking a hit (and going down), like the boss card but violet.
func _bounty_card(ev: Dictionary, animate: bool) -> Control:
	var mon = Bounty.monster(ev.monster)
	var won = ev.defeated or ev.crushed
	var c = _rcard(Pal.BOUNTY, true)
	var bv = BossView.new()
	bv.setup(ev.monster, 72.0, false)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var kick_row = Kit.hbox(6)
	kick_row.add_child(Kit.tag("WEEKLY BOUNTY", Pal.BOUNTY, false, 10))
	if ev.weak:
		kick_row.add_child(Kit.tag("×%s" % TTUtil.num_str(Bounty.WEAK_MULT), Pal.ACCENT, true, 10))
	c.main.add_child(kick_row)
	c.main.add_child(_title_l(mon.name))
	var max_hp = maxf(1.0, float(ev.maxHp))
	var hp = Kit.bar(float(ev.hpBefore) / max_hp, Pal.BOUNTY, 12)
	c.main.add_child(Kit.pad(hp, 0, 2, 0, 2))
	# (2026-11-27 Workshop review: dark ink at 75% on deep violet could not be seen) Cream words on the dark
	# card, the damage in gold.
	var foot = Kit.rich("", 13, Pal.CREAM)
	c.main.add_child(foot)
	if ev.weak:
		c.panel.tooltip_text = "Super effective: its weakness hits for ×%s." % TTUtil.num_str(Bounty.WEAK_MULT)
	var gold = Kit.hex_of(Pal.GOLD_TEXT)
	var hit_text = "[b][color=%s]−%s[/color][/b] · %s / %s HP" % [gold, Xp.fmt_int(ev.damage), Xp.fmt_int(ev.hpAfter), Xp.fmt_int(ev.maxHp)]
	var parts = {"ev": ev, "bv": bv, "kick_row": kick_row, "foot": foot, "panel": c.panel}
	var card = _finish(c, bv)
	if animate:
		foot.text = "[b][color=%s]−%s[/color][/b] · %s / %s HP" % [gold, Xp.fmt_int(ev.damage), Xp.fmt_int(ev.hpBefore), Xp.fmt_int(ev.maxHp)]
		var tw = card.create_tween()
		tw.tween_interval(0.2)
		tw.tween_callback(func():
			hp.set_value(float(ev.hpAfter) / max_hp, true, 0.7)
			bv.hit()
			foot.text = hit_text)
		if won:
			tw.tween_interval(0.7)
			tw.tween_callback(func(): _bounty_down(parts, true))
	else:
		hp.set_value(float(ev.hpAfter) / max_hp, false)
		if won:
			_bounty_down(parts, false)
		else:
			foot.text = hit_text
	return card


## The weekly boss (WeeklyBoss, 2026-12-04): the monster takes the hit, its HP bar drops, and a line per part this
## workout hit: how far it is now, BROKEN in green when it broke. Felled or crushed: the kicker says so. Meta
## `reel_wboss` = the parts hit; each part's line `reel_wboss_part` = its id.
func _wboss_card(ev: Dictionary, animate: bool) -> Control:
	var won = bool(ev.felled) or bool(ev.crushed)
	var c = _rcard(Pal.BOUNTY, true)
	c.panel.set_meta("reel_wboss", ev.parts.size())
	var bv = BossView.new()
	bv.setup(str(ev.monster), 72.0, false)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var kick = "BOSS CRUSHED" if bool(ev.crushed) else ("BOSS FELLED" if bool(ev.felled) else "WEEKLY BOSS")
	c.main.add_child(_kicker(kick, Pal.ACCENT if won else Pal.BOUNTY))
	c.main.add_child(_title_l(str(ev.name)))
	var hp_max = maxf(1.0, float(ev.hp))
	var hp = Kit.bar((hp_max - float(ev.from)) / hp_max, Pal.HP, 12)
	c.main.add_child(Kit.pad(hp, 0, 2, 0, 2))
	var wu = App.weight_unit()
	var du = str(App.settings().get("distanceUnit", "km"))
	for p in ev.parts:
		var row = Kit.hbox(6)
		row.set_meta("reel_wboss_part", str(p.id))
		row.add_child(Kit.vcenter(Icons.rect("check" if bool(p.done) else str(p.icon), 16)))
		var l = Kit.clip("%s  %s" % [str(p.name), WeeklyBoss.progress_words(p, wu, du)], 13, Pal.CREAM, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if bool(p.broke):
			row.add_child(Kit.vcenter(Kit.tag("BROKEN", Pal.GOOD, true, 10)))
		c.main.add_child(row)
	var card = _finish(c, bv)
	var after = (hp_max - float(ev.to)) / hp_max
	if animate:
		var tw = card.create_tween()
		tw.tween_interval(0.2)
		tw.tween_callback(func():
			hp.set_value(after, true, 0.7)
			bv.hit())
		if won:
			tw.tween_interval(0.7)
			tw.tween_callback(func():
				if is_instance_valid(bv):
					bv.set_dim(true)
					c.panel.accent(Pal.ACCENT, true)
					Kit.pop(c.panel, 1.04, 0.3)
					Kit.burst(c.panel, Pal.ACCENT, 28))
	else:
		hp.set_value(after, false)
		if won:
			bv.set_dim(true)
			c.panel.accent(Pal.ACCENT, true)
	c.panel.tooltip_text = "Each part breaks only to the training it names. Claim the rewards on the Hero tab."
	return card


func _bounty_down(parts: Dictionary, animate: bool) -> void:
	if not is_instance_valid(parts.panel):
		return
	var ev = parts.ev
	Kit.clear(parts.kick_row)
	parts.kick_row.add_child(_kicker("BOUNTY CRUSHED" if ev.crushed else "BOUNTY CLAIMED", Pal.ACCENT))
	parts.kick_row.add_child(Icons.rect("coin", 16))
	parts.bv.set_dim(true)
	parts.panel.accent(Pal.ACCENT, true)
	# (the foot's own colour is cream: "· 4 in a row" was dark brown on the gold-brown card)
	var text = "[b][color=%s]+%s coins[/color][/b]" % [Kit.hex_of(Pal.GOLD_TEXT), Xp.fmt_int(ev.coins)]
	if int(ev.streak) >= 2:
		text += " · %d in a row" % int(ev.streak)
	parts.foot.add_theme_color_override("default_color", Pal.CREAM)
	parts.foot.text = text
	if animate:
		Kit.pop(parts.panel, 1.04, 0.3)
		Kit.burst(parts.panel, Pal.ACCENT, 28)


func _boss_foot(parts: Dictionary, hp: float, down: bool) -> void:
	var ev = parts.ev
	var boss = parts.boss
	var text = "[b][color=%s]−%s[/color][/b] · " % [Kit.hex_of(Pal.GOLD_TEXT), Xp.fmt_int(ev.damage)]
	if down:
		var reward = ""
		if boss.get("rewardItem") != null:
			var it = Items.by_id(boss.rewardItem)
			if it != null:
				reward = " + %s" % Kit.esc(it.name)
		text = "[b][color=%s]+%s XP%s[/color][/b]" % [Kit.hex_of(Pal.GOLD_TEXT), Xp.fmt_int(boss.xp), reward]
	else:
		text += "%s / %s HP" % [Xp.fmt_int(hp), Xp.fmt_int(ev.maxHp)]
	parts.foot.text = text


func _boss_down(parts: Dictionary, animate: bool) -> void:
	if not is_instance_valid(parts.panel):
		return
	Kit.clear(parts.kick_row)
	parts.kick_row.add_child(_kicker("BOSS DEFEATED", Pal.ACCENT))
	parts.kick_row.add_child(Icons.rect("skull", 16))
	parts.bv.set_dim(true)
	parts.panel.accent(Pal.ACCENT, true)
	_boss_foot(parts, 0.0, true)
	if animate:
		Kit.pop(parts.panel, 1.04, 0.3)
		Kit.burst(parts.panel, Pal.ACCENT, 28)


func _stage_card(ev: Dictionary) -> Control:
	var to = Xp.STAGES[int(ev.to)]
	var card = Kit.card(8, Callable(), 18)
	card.accent(Pal.ACCENT, true)
	card.tooltip_text = to.blurb
	var k = _kicker("BODY EVOLVED", Pal.ACCENT)
	k.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add(k)
	var names = Kit.hbox(8)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(PixelFont.rect(str(Xp.STAGES[int(ev.from)].name).to_upper(), 2, Pal.MUTED))
	names.add_child(PixelFont.rect("→", 2, Pal.ACCENT))
	names.add_child(PixelFont.rect(str(to.name).to_upper(), 2, Pal.ACCENT))
	card.add(names)
	var hero = HeroView.new()
	hero.happy = true
	hero.forced_pose = "flex"
	hero.setup(App.state, App.profile(), App.shown_loadout(), App.shown_pet(), false)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add(hero)
	return card


func _item_card(ev: Dictionary):
	var it = Items.by_id(ev.id)
	if it == null:
		return null
	var rc = Pal.rarity(it.rarity)
	var legendary = it.rarity == "legendary"
	var c = _rcard(rc, legendary)
	if legendary:
		_glow_loop(c.panel)
	c.panel.tooltip_text = Units.text(str(it.flavor), App.settings())
	var kick = Kit.hbox(6)
	kick.add_child(_kicker("LOOT" if ev.how == "drop" else "UNLOCKED", rc))
	kick.add_child(Kit.label(str(it.rarity).to_upper(), 10, rc, true))
	c.main.add_child(kick)
	c.main.add_child(_title_l(it.name))
	var perks = Items.perk_summary(it.get("perk"))
	if not perks.is_empty():
		c.main.add_child(_perk_l(" · ".join(PackedStringArray(perks))))
	# The piece of gear by itself, as big as fits the plate in whole pixels.
	var art = PixFit.make(Art.item_icon_texture(it.id), Vector2(48, 48), 3)
	var card = _finish(c, _plate(art, rc, 56))
	var b = Kit.button("Equip", "secondary", Callable(), "sm")
	b.pressed.connect(_on_equip.bind(it, b))
	b.custom_minimum_size = Vector2(0, 36)
	c.row.add_child(Kit.vcenter(b))
	_equip_buttons.append({"button": b, "item": it})
	_refresh_buttons()
	return card


func _pet_card(ev: Dictionary):
	var pet = Pets.by_id(ev.id)
	if pet == null:
		return null
	var rc = Pal.rarity(pet.rarity)
	var legendary = pet.rarity == "legendary"
	var c = _rcard(rc, legendary)
	if legendary:
		_glow_loop(c.panel)
	c.panel.tooltip_text = Units.text(str(pet.flavor), App.settings())
	var kick = Kit.hbox(6)
	kick.add_child(_kicker("NEW COMPANION", rc))
	c.main.add_child(kick)
	c.main.add_child(_title_l("%s the %s" % [pet.name, pet.species]))
	var perks = Items.perk_summary(pet.get("perk"))
	if not perks.is_empty():
		c.main.add_child(_perk_l(" · ".join(PackedStringArray(perks))))
	var pv = PetView.new()
	pv.setup(pet.id, 44.0, true)
	var card = _finish(c, _plate(pv, rc, 56))
	var b = Kit.button("Follow me", "secondary", Callable(), "sm")
	b.pressed.connect(_on_pet.bind(pet, b))
	b.custom_minimum_size = Vector2(0, 36)
	c.row.add_child(Kit.vcenter(b))
	_pet_buttons.append({"button": b, "pet": pet})
	_refresh_buttons()
	return card


## A legendary card breathes: its panel brightens and dims.
func _glow_loop(panel: Control) -> void:
	var tw = panel.create_tween()
	tw.set_loops()
	tw.tween_property(panel, "self_modulate", Color(1.35, 1.3, 1.1), 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(panel, "self_modulate", Color.WHITE, 0.8).set_trans(Tween.TRANS_SINE)


func _on_equip(it: Dictionary, from: Control) -> void:
	App.equip(it.slot, it.id)
	Sfx.tap()
	Kit.burst(from, Pal.rarity(it.rarity), 18)
	App.toast("Equipped %s" % it.name, "good", "armory")
	_refresh_buttons()


func _on_pet(pet: Dictionary, from: Control) -> void:
	App.set_active_pet(pet.id)
	Sfx.pet()
	Kit.burst(from, Pal.rarity(pet.rarity), 18)
	App.toast("%s is now following you" % pet.name, "good", "paw")
	_refresh_buttons()


func _refresh_buttons() -> void:
	var lo = App.loadout()
	for e in _equip_buttons:
		if not is_instance_valid(e.button):
			continue
		var on = lo.get(e.item.slot) == e.item.id
		e.button.disabled = on
		e.button.text = "Equipped" if on else "Equip"
		Kit.style_button(e.button, "ghost" if on else "secondary", "sm")
	for e in _pet_buttons:
		if not is_instance_valid(e.button):
			continue
		var on = App.active_pet() == e.pet.id
		e.button.disabled = on
		e.button.text = "Active" if on else "Follow me"
		Kit.style_button(e.button, "ghost" if on else "secondary", "sm")
	if is_instance_valid(_hero):
		_hero.setup(App.state, App.profile(), App.shown_loadout(), App.shown_pet(), false)


## MISSION DONE (App._mission_events, 2026-11-29 polish): the day's challenge this workout finished, the record
## it set, and its Claim key right on the card (it was a trip to the Hero tab after the reel). Once claimed the
## key says so and stays where it was. Metas: `reel_mission` = the id on the card, `reel_claim` on the key.
func _mission_card(ev: Dictionary) -> Control:
	var c = _rcard(Pal.GOOD, true)
	c.panel.set_meta("reel_mission", str(ev.id))
	c.main.add_child(_kicker("MISSION DONE", Pal.GOOD))
	c.main.add_child(_title_l(Icons.strip_emoji(str(ev.title))))
	if str(ev.words) != "":
		c.main.add_child(_sub(Units.text(str(ev.words), App.settings())))
	var foot = Kit.hbox(8)
	var claimed = App.saved.claims.any(func(x): return str(x.questId) == str(ev.id))
	foot.add_child(_mission_key(ev, claimed, foot))
	c.main.add_child(foot)
	var icon = Icons.for_emoji(str(ev.icon))
	return _finish(c, _icon_cell(icon if Icons.has_icon(icon) else "quest", Pal.GOOD))


## The card's key: "Claim +200 XP", or a greyed "Claimed" put in its place once tapped.
func _mission_key(ev: Dictionary, claimed: bool, foot: Control) -> Button:
	var key = Kit.button("Claimed" if claimed else "Claim +%s XP" % Xp.fmt_int(int(ev.xp)), "good", Callable(), "md", "check" if claimed else "gift")
	key.disabled = claimed
	key.set_meta("reel_claim", "claimed" if claimed else str(ev.id))
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if claimed:
		return key
	Fx.shine(key, 2.4, 0.5, 0.45)
	key.pressed.connect(func():
		Kit.burst(key, Pal.ACCENT, 28)
		Kit.floater(key, "+%s XP" % Xp.fmt_int(int(ev.xp)), Pal.ACCENT, 0.0, 2)
		App.claim_quest({"id": str(ev.id), "xp": int(ev.xp), "title": str(ev.title)})
		var done = _mission_key(ev, true, foot)
		foot.add_child(done)
		foot.move_child(done, key.get_index())
		key.queue_free())
	return key


## A goal with a date reached (LiftGoals): the lift, the weight for the reps, and how it went against the day.
func _goal_card(ev: Dictionary) -> Control:
	var c = _rcard(Pal.ACCENT, true)
	c.main.add_child(_kicker("GOAL REACHED", Pal.ACCENT))
	var wu = App.weight_unit()
	c.main.add_child(_title_l("%s: %s × %d" % [Missions.short_name(str(ev.lift)), Fmt.fmt_weight(float(ev.kg), wu), int(ev.reps)]))
	var said = "Set %s." % Dates.format_date(str(ev.at))
	if str(ev.by) != "":
		var early = Dates.days_between(str(ev.done), str(ev.by))
		if early > 0:
			said += " %d day%s before your date." % [early, "" if early == 1 else "s"]
		elif early == 0:
			said += " Right on your date."
		else:
			said += " %d day%s after your date: still done." % [-early, "" if early == -1 else "s"]
	c.main.add_child(_sub(said))
	c.panel.set_meta("reel_goal", str(ev.id))
	return _finish(c, _icon_cell("target", Pal.ACCENT))


## REP RECORD (App.rep_record_event): more reps in a set at a weight than ever before. One lift: its reps and
## weight big, "was 9" under it; several: a row each.
func _rep_card(ev: Dictionary) -> Control:
	var rows = ev.rows
	var c = _rcard(Pal.ACCENT, true)
	c.panel.set_meta("reel_reprec", rows.size())
	c.main.add_child(_kicker("REP RECORD" if rows.size() == 1 else "%d REP RECORDS" % rows.size(), Pal.ACCENT))
	if rows.size() == 1:
		var r = rows[0]
		c.main.add_child(_title_l("%s: %s" % [Missions.short_name(str(r.lift)), str(r.words)]))
		c.main.add_child(_sub("Most ever at that weight was %d" % int(r.was)))
	else:
		for r in rows:
			var h = Kit.hbox(6)
			h.add_child(Kit.clip(Missions.short_name(str(r.lift)), 13, null, true))
			h.add_child(Kit.vcenter(Kit.tag("%s · WAS %d" % [str(r.words).to_upper(), int(r.was)], Pal.ACCENT, true, 10)))
			c.main.add_child(h)
	return _finish(c, _plate(PixelFont.rect("+%d" % (int(rows[0].reps) - int(rows[0].was)), 3, Pal.ACCENT), Pal.ACCENT, 52))


## "Beat last time" (App.beat_event): how many lifts beat the time before, and a row for each lift: what it
## did and how it did against last time (green up, gold for a new step or a best ever).
func _beat_card(ev: Dictionary) -> Control:
	var card = Kit.card(6, Callable(), 12)
	card.accent(Pal.GOOD, true)
	card.set_meta("reel_beat", int(ev.beat))
	var head = Kit.hbox(10)
	head.add_child(_plate(PixelFont.rect("+%d" % int(ev.beat), 3, Pal.GOOD), Pal.GOOD, 52))
	var hv = Kit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_child(_kicker("BEAT LAST TIME", Pal.GOOD))
	var said = "You beat last time on every lift!" if int(ev.beat) == int(ev.of) else "%d of %d lifts beat last time" % [int(ev.beat), int(ev.of)]
	hv.add_child(_title_l(said))
	head.add_child(hv)
	card.add(head)
	for r in ev.rows:
		var up = str(r.kind) == "up"
		var gold = up and (bool(r.record) or bool(r.rung_up))
		var col = Pal.ACCENT if gold else (Pal.GOOD if up else (Pal.ACCENT2 if str(r.kind) == "down" else Pal.MUTED))
		var row = Kit.row(Callable(), col, col if up else null, 8, 2, 0.14)
		row.set_meta("beat_row", str(r.kind))
		var top = Kit.hbox(6)
		var sp = LiftNames.split(str(r.lift))
		var nm = Kit.squeeze(6)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_child(Kit.soft_name(str(sp.move), 13, null, true, 170.0))
		if str(sp.variation) != "":
			nm.add_child(SessionView.variation_tag(str(sp.variation), 10, true, str(sp.move)))
		top.add_child(nm)
		var pill = Kit.tag(("BEST EVER · " if bool(r.record) and up and not bool(r.rung_up) else "") + str(r.words).to_upper() if up else str(r.words), col, up, 10)
		top.add_child(Kit.vcenter(pill))
		row.add(top)
		row.add(Kit.clip(str(r.sets), 11, Pal.MUTED))
		card.add(row)
	return card


## The workout's receipt (App.receipt_of): the muscle map of what was worked, each muscle's sets today and its
## week against the target, and the totals.
func _receipt_card(ev: Dictionary) -> Control:
	var card = Kit.card(6, Callable(), 12)
	card.accent(Pal.LIFT)
	card.set_meta("reel_receipt", ev.parts.size())
	card.add(_kicker("WORKOUT RECEIPT", Pal.LIFT))
	var bits = ["%d sets" % int(ev.sets)]
	if float(ev.volKg) > 0.0:
		bits.append("%s moved" % Fmt.fmt_weight(float(ev.volKg), App.weight_unit()))

	# (2026-11-27 Workshop review: beside the tag these were cut off, "2,315 kg mo…") The numbers have a line of
	# their own under it, as wide as the card.
	card.add(Kit.clip(" · ".join(PackedStringArray(bits)), 13, Pal.TEXT, true))
	var body = Kit.hbox(12)
	var pic = PixelRect.make(Art.muscle_texture(App.state, App.profile(), ev.heat), 1.0)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(pic)
	var rows = Kit.vbox(4)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cap = Kit.hbox(6)
	var c1 = Kit.label("TODAY", 9, Pal.MUTED, true)
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.add_child(c1)
	# (2026-12-17, slimmed: with the goals off the week's sets are said without a target to meet)
	var targets = Slim.GOALS
	cap.add_child(Kit.label("7 DAYS · TARGET" if targets else "LAST 7 DAYS", 9, Pal.MUTED, true))
	rows.add_child(cap)
	for p in ev.parts.slice(0, 7):
		var r = Kit.hbox(6)
		var col = JourneyLifts.part_color(str(p.part))
		var nm = Kit.clip("%s  +%s" % [str(p.name), TTUtil.num_str(snappedf(float(p.today), 0.5))], 13, col, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(nm)
		var wk = TTUtil.num_str(snappedf(float(p.week), 0.5))
		var tcol = Pal.MUTED
		var said = wk
		if targets and (float(p.min) > 0.0 or float(p.max) > 0.0):
			said = "%s / %s-%s" % [wk, TTUtil.num_str(float(p.min)), TTUtil.num_str(float(p.max))]
			tcol = Pal.GOOD if str(p.state) == "ok" else (Pal.ACCENT2 if str(p.state) == "plenty" else Pal.TEXT)
		elif not targets:
			said = "%s sets" % wk
		var tl = Kit.label(said, 12, tcol, true)
		tl.set_meta("receipt_week", targets)
		r.add_child(tl)
		if targets and str(p.state) == "ok":
			r.add_child(Kit.vcenter(Icons.rect("check", 16, Pal.GOOD)))
		rows.add_child(r)
	body.add_child(rows)
	card.add(body)
	if int(ev.prs) > 0:
		card.add(Kit.clip("%d record%s in this workout" % [int(ev.prs), "" if int(ev.prs) == 1 else "s"], 12, _paper_ink(Pal.ACCENT), true))
	return card
