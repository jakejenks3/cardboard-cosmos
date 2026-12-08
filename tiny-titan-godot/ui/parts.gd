class_name Parts
extends RefCounted
## Building blocks shared by several screens: quest rows, goal rows and tiles,
## session rows, discipline tiles, the appearance picker. Kit knows nothing
## about the game; these do. They are colour-coded by what they show and keep
## words to a minimum: an icon, a title, a bar, a number.
##
## Inside a section (2026-11-24; the Workshop look since 2026-11-27) rows are
## FLAT (Kit.row: a cream paper slip), never raised boxes in a box: `quest_list`,
## `goal_tile` and `session_row` take `flat = true` for that, and
## `mission_grid` lays the open missions out as small flat tiles two across.
## The Adventure tab's missions are flat rows in a section too.

const KIND_LABEL = {"achievement": "Trophy", "item": "Gear", "pet": "Companion", "stage": "Evolution", "rank": "Rank"}


## "12 / 20 sends", "4.2 km / 10 km" … for a quest.
static func quest_progress_text(q: Dictionary, settings: Dictionary) -> String:
	var p = min(q.progress, q.target)
	match q.unit:
		"kg":
			return "%s / %s" % [Fmt.fmt_weight(p, settings.weightUnit, 0), Fmt.fmt_weight(q.target, settings.weightUnit, 0)]
		"m":
			return "%s / %s" % [Fmt.fmt_distance(p, settings.distanceUnit), Fmt.fmt_distance(q.target, settings.distanceUnit)]
		"xp":
			return "%s / %s XP" % [Xp.fmt_int(p), Xp.fmt_int(q.target)]
		"min":
			return "%s / %s min" % [Xp.fmt_int(p), TTUtil.num_str(q.target)]
		"sec":
			return "%s / %s s" % [Xp.fmt_int(p), TTUtil.num_str(q.target)]
		"sends":
			return "%s / %s sends" % [TTUtil.num_str(p), TTUtil.num_str(q.target)]
		"days":
			return "%s / %s days" % [TTUtil.num_str(p), TTUtil.num_str(q.target)]
		"reps":
			return "%s / %s reps" % [Xp.fmt_int(p), Xp.fmt_int(q.target)]
		"sets":
			return "%s / %s sets" % [TTUtil.num_str(p), TTUtil.num_str(q.target)]
		"disciplines":
			return "%s / %s disciplines" % [TTUtil.num_str(p), TTUtil.num_str(q.target)]
	return "%s / %s" % [TTUtil.num_str(p), TTUtil.num_str(q.target)]


## A small "+150" reward chip in gold.
static func xp_chip(xp, size: int = 12) -> Control:
	return Kit.tag("+%s" % Xp.fmt_int(xp), Pal.ACCENT, true, size)


## A mission's reward as the mock-up has it (2026-11-27 Workshop review: the tiny "+250" tag was easy to
## miss): "+250 XP" in dark ink on a gold plate, bevelled but with no lip, so it does not read as a key.
static func reward_plate(xp, size: int = 13) -> Control:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.add_theme_stylebox_override("panel", PixBox.block_set("gold", 7, 3, 0)["normal"])
	var h = Kit.hbox(3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(Kit.label("+%s" % Xp.fmt_int(xp), size, Pal.INK, true)))
	h.add_child(Kit.vcenter(Kit.label("XP", maxi(9, size - 3), Pal.INK, true)))
	p.add_child(h)
	return p


## The short word on top of a challenge's option tile, by its type.
const OPTION_WORDS = {"heavier": "HEAVIER", "reps": "REP RECORD", "set_reps": "ONE SET", "day_reps": "IN A DAY", "band": "BAND UP", "hold": "LONGER"}


## The records a challenge mission offers (Challenges.options), as tiles side by side like the mock-up's
## (2026-11-27 Workshop review: they were a five-line sentence of small grey words): a coloured strip with
## what kind of record (ChallengeView.look's colours, as on the Hero tab), the target big, what it beats
## small; a tile already done is green with a tick. The whole option is the tile's tooltip.
static func option_tiles(opts: Array, hit: Array) -> Control:
	var n = mini(3, opts.size())
	var g = Kit.grid(maxi(1, n), 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(n):
		var o = opts[i]
		var kind = str(o.get("type", ""))
		var col: Color = ChallengeView.look(kind)[1]
		var is_hit = hit.has(kind)
		if is_hit:
			col = Pal.GOOD
		var tile = PanelContainer.new()
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", PixBox.panel(Pal.GOOD.lerp(Pal.PANEL2, 0.72) if is_hit else null, col, 3))
		tile.set_meta("mission_option", kind)
		tile.set_meta("mission_option_hit", is_hit)
		tile.tooltip_text = "%s: %s\n%s" % [str(o.get("title", "")), str(o.get("words", "")), str(o.get("sub", ""))]
		var v = Kit.vbox(2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var strip = PanelContainer.new()
		strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_theme_stylebox_override("panel", Kit.tag_box(col, 3, 1))
		var word = str(OPTION_WORDS.get(kind, str(o.get("title", "")).to_upper()))
		if kind == "ladder":
			word = "BEST FOR %d" % int(o.get("reps", 0))
		var sh = Kit.hbox(3)
		sh.alignment = BoxContainer.ALIGNMENT_CENTER
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_hit:
			sh.add_child(Kit.vcenter(Icons.rect("check", 16, Pal.CREAM)))
		var wl = Kit.tag_words(word, 10, col)
		wl.clip_text = true
		wl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wl.custom_minimum_size = Vector2(20, 0)
		sh.add_child(Kit.vcenter(wl))
		strip.add_child(sh)
		v.add_child(strip)
		var big = Kit.clip(str(o.get("chip", o.get("words", ""))), 15, Pal.TEXT, true)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(big)
		# "Your heaviest: 75 kg × 8" -> "was 75 kg × 8": what it beats, short enough for a third of a row.
		var sub = str(o.get("sub", ""))
		if sub.contains(": "):
			sub = "was " + sub.substr(sub.find(": ") + 2)
		var sl = Kit.clip(sub, 10, Pal.MUTED, true)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sl)
		tile.add_child(v)
		g.add_child(tile)
	return g


static func _claim(q: Dictionary, from: Control) -> void:
	Kit.burst(from, Pal.ACCENT, 22)
	# (2026-11-29 polish: the reward rises from the key the thumb is on; the toast at the top was far away)
	if is_instance_valid(from):
		Kit.floater(from, "+%s XP" % Xp.fmt_int(q.xp), Pal.ACCENT, 0.0, 2)
		if Items.ON_SCREEN:
			Kit.floater(from, "+%s coins" % Xp.fmt_int(Wallet.xp_coins(q.xp)), Pal.ACCENT, 0.3, 1)
	App.claim_quest(q)


## "Collect all" (2026-11-29 polish): the keys used today by where they sit ("hero" | "adventure"),
## {scope: {"day", "xp"}}, and the scopes that showed one today, kept while the game runs. Once shown, the key's
## place is kept for the rest of the day as a greyed key ("Collected +600 XP", "1 left to claim"), so neither
## the key nor a single Claim pulls the rows under it up under the thumb.
static var collected = {}
static var _collect_shown = {}


## One full-width "Collect all 3  +600 XP" key when two or more of `list` are done and not claimed (not a
## perfect-day chest: that is its own moment), its greyed place after, or null. Meta `collect_all` = how many.
static func collect_all(list: Array, scope: String):
	var open = list.filter(func(m): return bool(m.done) and not bool(m.claimed) and not bool(m.get("perfect", false)))
	var key_id = "collect_all:" + scope
	var today = App.today
	if open.size() >= 2:
		_collect_shown[scope] = today
		var xp = 0
		for m in open:
			xp += int(m.xp)
		var b = Kit.button("Collect all %d   +%s XP" % [open.size(), Xp.fmt_int(xp)], "good", Callable(), "md", "gift")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("anchor_id", key_id)
		b.set_meta("collect_all", open.size())
		b.tooltip_text = "Claim every finished mission here at once"
		b.pressed.connect(_collect.bind(open, scope, xp, b))
		Fx.shine(b, 2.6, 0.5, 0.45)
		return b
	if str(_collect_shown.get(scope, "")) != today:
		return null
	var was = collected.get(scope, {})
	var words = "All claimed"
	var icon = "check"
	if open.size() == 1:
		words = "1 left to claim, in its row"
		icon = "gift"
	elif str(was.get("day", "")) == today:
		words = "Collected   +%s XP" % Xp.fmt_int(int(was.get("xp", 0)))
	var d = Kit.button(words, "good", Callable(), "md", icon)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.disabled = true
	d.set_meta("anchor_id", key_id)
	d.set_meta("collect_all", 0)
	return d


static func _collect(open: Array, scope: String, xp: int, from: Control) -> void:
	Kit.burst(from, Pal.ACCENT, 40)
	if is_instance_valid(from):
		Kit.floater(from, "+%s XP" % Xp.fmt_int(xp), Pal.ACCENT, 0.0, 2)
		var coins = 0
		for m in open:
			coins += Wallet.xp_coins(m.xp)
		if Items.ON_SCREEN:
			Kit.floater(from, "+%s coins" % Xp.fmt_int(coins), Pal.ACCENT, 0.3, 1)
	collected[scope] = {"day": App.today, "xp": xp}
	App.claim_quests(open)


## What an open mission asks, in one short line on screen (a phone shows no tooltip): its progress when it counts
## something ("2 / 4 sets"), else the first sentence of what it says.
static func goal_line(q: Dictionary, settings: Dictionary) -> String:
	if float(q.get("target", 0)) > 1.0:
		return quest_progress_text(q, settings)
	var d = Icons.strip_emoji(str(q.get("desc", "")))
	var cut = d.find(". ")
	return d.substr(0, cut + 1) if cut > 0 else d


## A list of quest rows: icon, title, bar and the reward. A finished quest turns
## green with a Claim button; `compact` hides the description and progress text.
## `flat`: rows for a section (Kit.row, striped in the mission's colour, green
## once done), each as tall with its Claim key as with "Done", so nothing under
## a row moves when one is claimed.
## (2026-11-27 Workshop review) Not compact, a mission says what to do in ONE line (the whole sentence is the
## row's tooltip on the Adventure tab), and a challenge shows its records as tiles (`option_tiles`) instead of
## the sentence; the reward is a gold "+250 XP" plate; a claimed mission stays opaque (it was see-through and
## the planks showed through it): a plain slip, a green tick and a DONE stamp.
static func quest_list(quests: Array, compact: bool = false, flat: bool = false) -> Control:
	var list = Kit.vbox(6 if flat else 8)
	var settings = App.settings()
	for q in quests:
		var color = Pal.disc(q.discipline) if q.get("discipline") != null else Pal.ACCENT
		# A mission about one lift opens that lift's page (last time, what to beat).
		var tap = JourneyLifts.open_named.bind(str(q.lift), {"view": "compare"}) if q.has("lift") else Callable()
		var opts = [] if compact or not bool(q.get("challenge", false)) else q.get("options", [])
		if not (opts is Array):
			opts = []
		var hit = q.get("hit", [])
		if not (hit is Array):
			hit = []
		var card
		if flat:
			card = Kit.row(tap, Pal.GOOD if q.done else color, Pal.GOOD if (q.done and not q.claimed) else null, 8, 4)
		else:
			card = Kit.card(5, tap, 10)
			if q.done and not q.claimed:
				card.accent(Pal.GOOD)
		var row = Kit.hbox(10)
		if flat:
			row.custom_minimum_size.y = 44 if Kit.fingers else 40
		row.add_child(Kit.vcenter(Kit.badge("check" if q.claimed else Icons.for_emoji(q.icon), Pal.GOOD if q.done else color, 24 if flat else 28)))
		var main = Kit.vbox(3)
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		main.add_child(Kit.clip(Icons.strip_emoji(q.title), 14 if flat else 15, Pal.MUTED if q.claimed else null, true))
		if not opts.is_empty():
			var said = "Pick one record to set"
			if q.done:
				said = "Done another way: it beat its last time" if hit.has("other") else "Done: one record is enough"
			main.add_child(Kit.clip(said, 12, Pal.GOOD_DARK if q.done else Pal.MUTED))
		elif not compact:
			main.add_child(Kit.clip(Icons.strip_emoji(q.desc), 12, Pal.MUTED))
		if opts.is_empty():
			var ratio = 0.0
			if float(q.target) > 0.0:
				ratio = float(q.progress) / float(q.target)
			main.add_child(Kit.bar(ratio, Pal.GOOD if q.done else color, 6 if flat else 8))
			if not compact:
				main.add_child(Kit.muted(quest_progress_text(q, settings), 11))
		row.add_child(main)
		if q.claimed:
			var stamp = Kit.tag("DONE", Pal.GOOD, true, 11)
			stamp.set_meta("quest_done", str(q.id))
			row.add_child(Kit.vcenter(stamp))
		elif q.done:
			var claim = Kit.button("Claim +%s" % Xp.fmt_int(q.xp), "good", Callable(), "sm")
			# (its own name: after a claim it is gone, and no other key of the same
			# text is put under the finger in its place)
			claim.set_meta("anchor_id", "claim:" + str(q.id))
			claim.pressed.connect(_claim.bind(q, claim))
			Fx.shine(claim, 2.6, 0.5, 0.45)
			row.add_child(Kit.vcenter(claim))
		else:
			row.add_child(Kit.vcenter(reward_plate(q.xp, 13)))
		card.add(row)
		if not opts.is_empty():
			# The records to pick from, under the row across its whole width, and one thing to try.
			card.add(option_tiles(opts, hit))
			if not q.done and str(opts[0].get("tip", "")) != "":
				var tip = Kit.hbox(6)
				tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tip.add_child(Kit.vcenter(Icons.rect("info", 16)))
				tip.add_child(Kit.vcenter(Kit.clip("Try: " + str(opts[0].tip), 11, Pal.MUTED)))
				card.add(tip)
		list.add_child(card)
	return list


## The missions still open as small flat tiles, two across: the icon and the
## mission's own title (two lines at most), a thin bar and the reward. A
## mission about one lift opens that lift's page, any other the Missions list.
static func mission_grid(quests: Array) -> Container:
	var g = Kit.grid(2, 6)
	for q in quests:
		var color = Pal.disc(q.discipline) if q.get("discipline") != null else Pal.ACCENT
		var tap = JourneyLifts.open_named.bind(str(q.lift), {"view": "compare"}) if q.has("lift") else App.go.bind("adventure", "quests")
		var t = Kit.row(tap, color, null, 8, 3)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.tooltip_text = Icons.strip_emoji(str(q.get("desc", "")))
		var line = Kit.hbox(6)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(Kit.vcenter(Kit.badge(Icons.for_emoji(q.icon), color, 20)))
		var title = Kit.para(Icons.strip_emoji(q.title), 12, Pal.TEXT, true)
		title.max_lines_visible = 2
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(title)
		t.add(line)
		# (what it asks, in words: it was only in the tooltip)
		var gl = Kit.clip(Units.text(goal_line(q, App.settings()), App.settings()), 11, Pal.MUTED)
		gl.set_meta("mission_goal", str(q.get("id", "")))
		t.add(gl)
		var foot = Kit.hbox(6)
		foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ratio = 0.0
		if float(q.target) > 0.0:
			ratio = float(q.progress) / float(q.target)
		foot.add_child(Kit.vcenter(Kit.bar(ratio, color, 4)))
		foot.add_child(Kit.vcenter(reward_plate(q.xp, 12)))
		t.add(foot)
		g.add_child(t)
	return g


## One "next goal" row (from App.next_goals): icon, title, a bar and the percentage.
static func goal_row(goal: Dictionary) -> Control:
	var color = Pal.disc(goal.discipline) if goal.get("discipline") != null else Pal.ACCENT
	var card = Kit.card(5, Callable(), 10)
	var row = Kit.hbox(10)
	row.add_child(Kit.vcenter(Icons.rect(Icons.for_emoji(goal.icon), 30)))
	var main = Kit.vbox(4)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head = Kit.hbox(6)
	head.add_child(Kit.clip(Icons.strip_emoji(goal.title), 15, null, true))
	head.add_child(Kit.tag(KIND_LABEL.get(goal.kind, ""), Pal.PANEL2, false, 10))
	main.add_child(head)
	main.add_child(Kit.bar(goal.ratio, color, 8))
	main.add_child(Kit.clip("%s  ·  %s" % [Fmt.fmt_progress(goal.progress, App.settings()), Units.text(Icons.strip_emoji(goal.sub), App.settings())], 11, Pal.MUTED))
	row.add_child(main)
	row.add_child(Kit.vcenter(PixelFont.rect("%d%%" % int(floor(float(goal.ratio) * 100.0)), 2, color)))
	card.add(row)
	return card


## A goal as a small tile: a progress ring around its icon, the percentage and
## a short name. The details are in the tooltip. `flat`: a flat row for a section.
static func goal_tile(goal: Dictionary, flat: bool = false) -> Control:
	var color = Pal.disc(goal.discipline) if goal.get("discipline") != null else Pal.ACCENT
	var card = Kit.row(Callable(), Pal.LINE, null, 8, 4) if flat else Kit.card(4, Callable(), 8)
	card.tooltip_text = "%s\n%s\n%s" % [Icons.strip_emoji(goal.title), Units.text(Icons.strip_emoji(goal.sub), App.settings()), Fmt.fmt_progress(goal.progress, App.settings())]
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var ring = Ring.new()
	ring.setup(goal.ratio, color, 58.0, Icons.rect(Icons.for_emoji(goal.icon), 30))
	card.add(ring)
	var pct = PixelFont.rect("%d%%" % int(floor(float(goal.ratio) * 100.0)), 2, color)
	pct.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add(pct)
	var name_label = Kit.clip(Icons.strip_emoji(goal.title), 11, Pal.MUTED, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add(name_label)
	return card


## A compact progress bar + "cur / target" for locked things. progress = {cur, target, unit}.
static func progress_line(progress: Dictionary, color = null) -> Control:
	var v = Kit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Kit.bar(Goals.progress_ratio(progress), Pal.ACCENT if color == null else color, 6))
	v.add_child(Kit.muted(Fmt.fmt_progress(progress, App.settings()), 11))
	return v


## A raised square in a discipline's colour with its pixel icon (or `icon`,
## e.g. the vest of a misc activity on the misc colour).
static func disc_badge(d: String, px: int = 40, icon: String = "") -> Control:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", PixBox.make(Pal.disc(d), {"lip": 1, "lip_color": Pal.disc(d).darkened(0.45), "pad_h": 0, "pad_v": 0}))
	p.custom_minimum_size = Vector2(px, px + 2)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c = CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(Icons.rect(icon if icon != "" else d, px - 16))
	p.add_child(c)
	return p


## The badge of a session: its discipline's, or for a misc activity its kind's icon on the misc colour.
static func session_badge(session: Dictionary, px: int = 40) -> Control:
	if Misc.is_misc(session):
		return disc_badge(TT.MISC, px, str(Misc.meta(Misc.kind_of(session)).icon))
	return disc_badge(str(session.discipline), px)


## A discipline as a bright tile: icon, level in big pixel digits, and how far
## through the level you are. Tap to log that discipline, or, with `tap`, to do
## that instead (the Hero tab: the discipline's sheet). Meta "stat_tile" = d.
static func stat_tile(d: String, level: Dictionary, tap: Callable = Callable()) -> Control:
	var col = Pal.disc(d)
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(60, 98)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.tooltip_text = "%s · level %d\n%s XP to the next level" % [TT.DISCIPLINE_META[d].name, int(level.level), Xp.fmt_int(level.toNext - level.into)]
	var looks = PixBox.button_set(col, col.darkened(0.45), 6, 6, 2, col.lightened(0.3))
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var drop = 3 * PixBox.S
	var v = Kit.vbox(4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8
	v.offset_right = -8
	v.offset_top = 8
	v.offset_bottom = -8 - drop
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (2026-11-27 Workshop review) The level is cream pixel digits with their dark shadow, like the words on
	# the mock-up's keys; "ink_keep" stops ui/ink.gd turning white on orange into muddy dark ink.
	v.set_meta("ink_keep", true)
	var ic = Icons.rect(d, 30)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var num = PixelFont.rect(str(int(level.level)), 3, Pal.CREAM, true)
	num.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(num)
	v.add_child(Kit.bar(level.progress, Pal.CREAM, 4))
	b.add_child(v)
	b.button_down.connect(func():
		v.offset_top = 8 + drop
		v.offset_bottom = -8)
	b.button_up.connect(func():
		v.offset_top = 8
		v.offset_bottom = -8 - drop)
	b.pressed.connect(tap if tap.is_valid() else App.open_log.bind(d))
	b.set_meta("stat_tile", d)
	Kit.juice(b)
	return b


## One logged session: discipline badge, title, summary, XP. A tap opens
## everything that was done in it (SessionView.open), with an Edit key there.
## `flat`: a flat row for a section, striped in the discipline's colour.
static func session_row(session: Dictionary, xp, flat: bool = false) -> Control:
	var d = session.discipline
	var card = Kit.row(SessionView.open.bind(session), Pal.disc(d), null, 8, 4) if flat else Kit.card(4, SessionView.open.bind(session), 8)
	card.tooltip_text = "Everything you did"
	var row = Kit.hbox(10)
	row.add_child(session_badge(session, 32 if flat else 38))
	var main = Kit.vbox(1)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.set_meta("session_row", str(session.get("id", "")))
	var title = session.get("title")
	if title == null or str(title) == "":
		title = Misc.title(session) if Misc.is_misc(session) else TT.DISCIPLINE_META[d].name
	# (2026-11-27, "look more clean and crisp": the day's kind and its records as tags in the title line, a
	# lift's movements named on a line of their own instead of "3 exercises", the numbers under them)
	var head = Kit.hbox(6)
	head.add_child(Kit.clip(Icons.strip_emoji(title), 15 if flat else 14, null, true))
	var kind = day_kind_word(session)
	if kind != "":
		var kt = Kit.tag(kind, Pal.disc(d), true, 10)
		kt.set_meta("session_kind", kind)
		head.add_child(Kit.vcenter(kt))
	var prs = pr_count(session)
	if prs > 0:
		var pt = Kit.tag("%d PR" % prs if prs > 1 else "PR", Pal.ACCENT, true, 10)
		pt.set_meta("session_prs", prs)
		head.add_child(Kit.vcenter(pt))
	var bc = beat_of(session)
	if int(bc.get("reps", 0)) > 0:
		var rt = Kit.tag("REP PR", Pal.ACCENT, true, 10)
		rt.tooltip_text = "More reps at a weight than ever before"
		rt.set_meta("session_rep_pr", int(bc.reps))
		head.add_child(Kit.vcenter(rt))
	if int(bc.beat) > 0:
		var bt = Kit.tag("▲ %d/%d" % [int(bc.beat), int(bc.of)], Pal.GOOD, true, 10)
		bt.tooltip_text = "Beat last time on %d of %d lifts" % [int(bc.beat), int(bc.of)]
		bt.set_meta("session_beat", int(bc.beat))
		head.add_child(Kit.vcenter(bt))
	head.add_child(Kit.vcenter(Kit.muted(Dates.relative_day(session.date, App.today), 11)))
	main.add_child(head)
	if d == "lift":
		var moves = lift_moves(session)
		if moves != "":
			var ml = Kit.clip(moves, 12, Pal.TEXT)
			ml.set_meta("session_moves", moves)
			main.add_child(ml)
	var sub = session_numbers(session)
	if sub != "":
		main.add_child(Kit.clip(sub, 12, Pal.MUTED))
	row.add_child(main)
	row.add_child(Kit.vcenter(xp_chip(xp, 12)))
	card.add(row)
	return card


## A lift session's movements in the order done ("Deadlift · Overhead Press · Row"), each once, without
## their variations (the session's sheet has those).
static func lift_moves(session: Dictionary) -> String:
	var out = []
	for e in session.get("exercises", []):
		if LiftTrend.real_sets(e.get("sets", [])).is_empty():
			continue
		var mv = str(LiftNames.split(str(e.get("name", ""))).move).strip_edges()
		if mv != "" and not out.has(mv):
			out.append(mv)
	return " · ".join(PackedStringArray(out))


## The numbers of a session in one short line. A lift: sets, the weight moved, bodyweight reps, the time
## (its movements are named above it); anything else as Summary says it.
static func session_numbers(session: Dictionary) -> String:
	if str(session.get("discipline", "")) != "lift":
		return Summary.summarize_session(session, App.settings())
	var st = Xp.session_stats(session)
	var parts = []
	parts.append("%s set%s" % [TTUtil.num_str(st.sets), "" if int(st.sets) == 1 else "s"])
	if float(Xp.moved_kg(st)) != 0.0:
		parts.append(Fmt.fmt_big_kg(float(Xp.moved_kg(st)), App.weight_unit()))
	if int(st.bwReps) != 0:
		parts.append("%s BW reps" % TTUtil.num_str(st.bwReps))
	# (no time on a workout's row: NO TIME IN THE APP, 2026-11-30)
	return " · ".join(PackedStringArray(parts))


## An XP line of the rules that is the session's length ("45 min"): said without the time (NO TIME IN THE APP);
## any other line as it is.
static func xp_label_no_time(label: String) -> String:
	var l = label.strip_edges()
	if l.ends_with(" min") and l.trim_suffix(" min").is_valid_int():
		return "The session"
	return label


## "PULL", "PUSH", "LEGS"... for a lift session when the player has a training split; else "".
static func day_kind_word(session: Dictionary) -> String:
	if str(session.get("discipline", "")) != "lift":
		return ""
	var cycle = Missions.split_cycle(str(App.settings().get("split", "auto")))
	if cycle.is_empty():
		return ""
	var k = Missions.kind_of_day(session.get("exercises", []), cycle, App.pt())
	match k:
		"pull", "push", "legs", "upper", "lower":
			return k.to_upper()
	return ""


static var _beat_key: String = ""
static var _beats: Dictionary = {}

## How many of a lift session's exercises beat the time before ({"beat", "of"}; LiftProgress.beat_counts,
## worked out once per change of the log).
static func beat_of(session: Dictionary) -> Dictionary:
	if str(session.get("discipline", "")) != "lift":
		return {"beat": 0, "of": 0, "reps": 0}
	var key = "%s:%d" % [str(App.saved.get("updatedAt", "")), App.sessions().size()]
	if key != _beat_key:
		_beat_key = key
		_beats = LiftProgress.beat_counts(App.sessions())
	return _beats.get(str(session.get("id", "")), {"beat": 0, "of": 0, "reps": 0})


static var _pr_key: String = ""
static var _pr_days: Dictionary = {}

## How many records the replay noted on this session's day for its discipline (the Story page's "pr"
## moments, which carry no session id: two sessions of one kind on one day share them).
static func pr_count(session: Dictionary) -> int:
	var chron = App.state.get("chronicle", [])
	var key = "%s:%d" % [str(App.saved.get("updatedAt", "")), chron.size()]
	if key != _pr_key:
		_pr_key = key
		_pr_days = {}
		for c in chron:
			if str(c.get("kind", "")) == "pr":
				var k = "%s|%s" % [str(c.get("date", "")), str(c.get("discipline", ""))]
				_pr_days[k] = int(_pr_days.get(k, 0)) + 1
	return int(_pr_days.get("%s|%s" % [str(session.get("date", "")), str(session.get("discipline", ""))], 0))


## Skin tone, hair style and hair colour pickers, and facial hair when
## `facial` is 0 or more. `on_change.call({"skin": i})` / `{"hairStyle": i}` /
## `{"hairColor": i}` / `{"facialHair": i}`.
static func appearance_editor(skin: int, hair_style: int, hair_color: int, on_change: Callable, facial: int = -1) -> Control:
	var v = Kit.vbox(8)
	v.add_child(Kit.label("Skin", 12, Pal.MUTED, true))
	var skins = Kit.flow(8)
	for i in range(HeroBody.SKIN_TONES.size()):
		skins.add_child(_swatch(Pal.hex(HeroBody.SKIN_TONES[i]), i == skin, on_change.bind({"skin": i})))
	v.add_child(skins)
	v.add_child(Kit.label("Hair", 12, Pal.MUTED, true))
	var styles = Kit.flow(6)
	for i in range(HeroBody.HAIR_STYLES.size()):
		styles.add_child(Kit.chip(HeroBody.HAIR_STYLES[i], i == hair_style, on_change.bind({"hairStyle": i})))
	v.add_child(styles)
	var colors = Kit.flow(8)
	for i in range(HeroBody.HAIR_COLORS.size()):
		colors.add_child(_swatch(Pal.hex(HeroBody.HAIR_COLORS[i]), i == hair_color, on_change.bind({"hairColor": i})))
	v.add_child(colors)
	if facial >= 0:
		v.add_child(Kit.label("Face", 12, Pal.MUTED, true))
		var face = Kit.flow(6)
		for i in range(HeroBody.FACIAL_HAIR.size()):
			face.add_child(Kit.chip(HeroBody.FACIAL_HAIR[i], i == facial, on_change.bind({"facialHair": i})))
		v.add_child(face)
	return v


## A raised colour swatch; the chosen one has a gold edge.
static func _swatch(color: Color, active: bool, on_press: Callable) -> Button:
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(36, 38)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var looks = PixBox.button_set(color, color.darkened(0.45), 0, 0, 1, Pal.ACCENT if active else null)
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(on_press)
	Kit.juice(b)
	return b
