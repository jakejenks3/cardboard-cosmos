class_name GamesView
extends RefCounted
## Adventure -> Games: the mini games (game/score_game.gd). The first is the PUSH-UP SCOREBOARD: a game to watch,
## a key a score for each team, and the push-ups each score asks for (the scoring team's new score).
##
## The page, top to bottom:
##   - SCOREBOARD (section `game_board`): the game's day, the two teams on plates in their colours with the score
##     big (meta `game_team` = away | home, `game_points`), under each its score keys (meta `game_key` =
##     "<team>:<pts>", anchor_id the same, so the key stays under the finger after the page is rebuilt), the DO NOW
##     box (meta `game_now`; one height whatever it says; key `game_now_done`), the push-ups done of all (meta
##     `game_total`), the workout they are in the log (meta `game_workout` = there is one: a link to its sheet;
##     ScoreGame.sync_game), every set newest first (rows meta `game_set` = the score's id, `game_set_done`; a tap
##     ticks it and the XP rises from it; a cross takes a score out, meta `game_remove`), then End game / Back on
##     (`game_end`) and Delete (`game_delete`).
##   - YOUR GAMES (section `game_list`): New game (meta `game_new`), a row a game (meta `game_row` = id, the one on
##     the scoreboard `game_row_on`), the lifetime line (meta `game_lifetime`).
## Nothing moves under the finger: the score keys are above everything a score changes, the DO NOW box is always
## the same height, a ticked set stays in its place, and after a cross taps are ignored for QUIET_MS.
##
## The new-game sheet (`open_new`, meta `game_new_sheet`): the day (keys `game_day` = -1 | 1), the two teams typed
## (boxes meta `game_team_box` = away | home) with the NFL teams that match as chips under each (meta `game_pick`;
## a row of one height, there before anything is typed), and Start (meta `game_start`).

const QUIET_MS = 400
static var _quiet_until: int = 0


static func _busy() -> bool:
	return Time.get_ticks_msec() < _quiet_until


static func color() -> Color:
	return Pal.tab("adventure")


## "Today · Sun, Dec 6", "Tomorrow · Mon, Dec 7", "Sat, Dec 5".
static func day_words(date: String) -> String:
	var d = Dates.days_between(App.today, date)
	var nice = Dates.format_date(date, {"weekday": "short", "month": "short", "day": "numeric"})
	if d == 0:
		return "Today · " + nice
	if d == 1:
		return "Tomorrow · " + nice
	if d == -1:
		return "Yesterday · " + nice
	return nice


# ---------------------------------------------------------------------------
# The page
# ---------------------------------------------------------------------------

static func page(into: Control) -> void:
	var g = App.game_on()
	if g == null:
		into.add_child(_intro())
	else:
		into.add_child(board(g))
	into.add_child(_list(g))


static func _intro() -> Control:
	var c = Kit.section("game_board", "PUSH-UP SCOREBOARD", "football", color(), null, Callable(), 8, 12)
	c.set_meta("game_board", "")
	c.add(Kit.para("Watch a game and do push-ups as it goes. Every time a team scores, do as many push-ups as that team's new score: up 7-0 is 7, then 10-7 is 10 more. Both teams count.", 14))
	var go = Kit.button("Set up a game", "primary", GamesView.open_new, "lg", "football")
	go.set_meta("game_new", true)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add(go)
	return c


## The scoreboard of one game.
static func board(g: Dictionary) -> Control:
	var id = str(g.id)
	var sc = ScoreGame.score(g)
	var tot = ScoreGame.totals(g)
	var ended = bool(g.ended)
	var right = Kit.tag("FINAL" if ended else ("LIVE" if str(g.date) == App.today else "SET UP"), Pal.MUTED if ended else (Pal.DANGER if str(g.date) == App.today else Pal.SECOND), true, 11)
	right.set_meta("game_state", "final" if ended else ("live" if str(g.date) == App.today else "set"))
	var c = Kit.section("game_board", "PUSH-UP SCOREBOARD", "football", color(), right, Callable(), 8, 10)
	c.set_meta("game_board", id)
	var when = Kit.clip(day_words(str(g.date)), 13, Pal.MUTED, true)
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add(when)
	# The two teams, each with its keys under it.
	var teams = Kit.hbox(8)
	teams.add_child(_team_col(g, "away", int(sc.away), ended))
	var vs = Kit.label("@", 16, Pal.MUTED, true)
	vs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vs.custom_minimum_size = Vector2(0, 58)
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	teams.add_child(vs)
	teams.add_child(_team_col(g, "home", int(sc.home), ended))
	c.add(teams)
	if not ended:
		var how = Kit.clip("+1 or +2 right after a TD +6 joins it, until that set is done.", 11, Pal.MUTED)
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add(how)
	c.add(_now(g))
	# Push-ups done of all, and what they paid.
	var th = Kit.hbox(8)
	th.set_meta("game_total", "%d/%d" % [int(tot.done), int(tot.owed)])
	var tl = Kit.clip("%d of %d push-ups done" % [int(tot.done), int(tot.owed)], 14, null, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tl)
	var xp = ScoreGame.session_xp(App.game_session(id))
	var xpt = Kit.tag("+%s XP" % Xp.fmt_int(xp), Pal.ACCENT, true, 11)
	xpt.modulate.a = 1.0 if xp > 0 else 0.0
	th.add_child(Kit.vcenter(xpt))
	c.add(th)
	c.add(Kit.bar(float(tot.done) / float(maxi(1, int(tot.owed))), Pal.GOOD, 12))
	# The workout the ticked sets are (2026-12-15): a line of one height, a link once there is one.
	var ws = App.game_session(id)
	var wl = Control.new()
	wl.custom_minimum_size = Vector2(0, 26)
	wl.set_meta("game_workout", ws != null)
	if ws != null:
		var lk = Kit.link("In your log: a Push-up workout, %d sets ›" % (ws.exercises[0].sets as Array).size(), SessionView.open.bind(ws), 12, Pal.GOOD)
		lk.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		wl.add_child(lk)
	else:
		var hint = Kit.clip("Ticked sets go into your log as a workout.", 12, Pal.MUTED)
		hint.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		wl.add_child(hint)
	c.add(wl)
	# Every set, the newest first.
	var ss = ScoreGame.sets(g)
	if ss.is_empty():
		c.add(Kit.clip("No scores yet.", 12, Pal.MUTED))
	for i in range(ss.size() - 1, -1, -1):
		c.add(_set_row(g, ss[i]))
	# The foot.
	var foot = Kit.hbox(8)
	var endk = Kit.button("Back on" if ended else "End game", "ghost", func(): _end(id, not ended), "sm", "repeat" if ended else "check")
	endk.set_meta("game_end", "on" if ended else "end")
	endk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(endk)
	var del = Kit.button("Delete", "danger", func(): _delete(id), "sm", "trash")
	del.set_meta("game_delete", true)
	foot.add_child(del)
	c.add(foot)
	return c


## A team: its plate (name and score in its colour) and, while the game is on, its score keys.
static func _team_col(g: Dictionary, team: String, points: int, ended: bool) -> Control:
	var t: Dictionary = g[team]
	var col = ScoreGame.color_of(t)
	var v = Kit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var plate = PanelContainer.new()
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	plate.add_theme_stylebox_override("panel", PixBox.block_set(col, 8, 6, 2)["normal"])
	plate.set_meta("ink_bg", col)
	plate.set_meta("game_team", team)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pv = Kit.vbox(2)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words = Kit.on_color(col)
	var name = Kit.outlined(str(t.get("name", "")), 15) if words == Pal.CREAM else Kit.label(str(t.get("name", "")), 15, Pal.INK, true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.custom_minimum_size = Vector2(40, 0)
	name.set_meta("ink_keep", true)
	pv.add_child(name)
	var num = Kit.big_number(str(points), words, 150, 6)
	num.set_meta("ink_keep", true)
	num.set_meta("game_points", "%s:%d" % [team, points])
	var mid = CenterContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.custom_minimum_size = Vector2(0, 46)
	mid.add_child(num)
	pv.add_child(mid)
	plate.add_child(pv)
	v.add_child(plate)
	if ended:
		return v
	var grid = Kit.grid(2, 6)
	for k in ScoreGame.KEYS:
		var pts = int(k[0])
		var words_k = ("+%d %s" % [pts, str(k[1])]).strip_edges()
		grid.add_child(_key(words_k, col, _score.bind(str(g.id), team, pts), "%s:%d" % [team, pts]))
	v.add_child(grid)
	return v


## A score key in the team's colour.
static func _key(text: String, col: Color, cb: Callable, tag: String) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var px = 16
	var looks = PixBox.block_set(col, 4, 8 + (4 if Kit.fingers else 0), 2)
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("hover_pressed", looks["pressed"])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	Kit.key_words(b, col, px)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_font_override("font", Kit.font_bold())
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.set_meta("tt_drop", 3 * PixBox.S)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("game_key", tag)
	b.set_meta("anchor_id", "game_key:" + tag)
	Kit.juice(b)
	b.pressed.connect(func(): cb.call(b))
	return b


## DO NOW: the oldest set still to do and a key that ticks it. One height whatever it says.
static func _now(g: Dictionary) -> Control:
	var wait = ScoreGame.waiting(g)
	var first = wait[0] if not wait.is_empty() else null
	var c = Kit.row(Callable(), null, Pal.ACCENT if first != null else null, 10, 0)
	c.custom_minimum_size = Vector2(0, 76 + (8 if Kit.fingers else 0))
	c.set_meta("game_now", str(first.id) if first != null else "")
	var h = Kit.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v = Kit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tot = ScoreGame.totals(g)
	if first != null:
		var team: Dictionary = g[str(first.team)]
		v.add_child(Kit.clip("DO NOW", 11, Pal.MUTED, true))
		v.add_child(Kit.clip("%d push-ups" % int(first.reps), 24, null, true))
		v.add_child(Kit.clip("%s went to %d · %d-%d" % [str(team.get("name", "")), int(first.reps), int(first.away), int(first.home)], 12, Pal.MUTED))
		if wait.size() > 1:
			var more = 0
			for s in wait.slice(1):
				more += int(s.reps)
			v.add_child(Kit.clip("Then %d more (%d set%s waiting)" % [more, wait.size() - 1, "" if wait.size() == 2 else "s"], 12, Pal.MUTED))
	elif int(tot.sets) > 0:
		v.add_child(Kit.clip("ALL CAUGHT UP", 11, Pal.MUTED, true))
		v.add_child(Kit.clip("%d push-ups done" % int(tot.done), 22, Pal.GOOD_DARK, true))
		v.add_child(Kit.clip("Wait for the next score.", 12, Pal.MUTED))
	else:
		v.add_child(Kit.clip("KICK-OFF", 11, Pal.MUTED, true))
		v.add_child(Kit.para("Tap a team's key when it scores. Its new score is your push-ups.", 14))
	h.add_child(v)
	var done = Kit.button("Done", "good", func(): _now_done(c, str(g.id), str(first.id) if first != null else ""), "md", "check")
	done.set_meta("game_now_done", true)
	done.set_meta("anchor_id", "game_now_done")
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if first == null:
		done.disabled = true
		done.modulate.a = 0.0
	h.add_child(done)
	c.add(h)
	return c


static func _set_row(g: Dictionary, s: Dictionary) -> Control:
	var done = bool(s.done)
	var team: Dictionary = g[str(s.team)]
	var c = Kit.row(Callable(), null, Pal.GOOD if done else null, 8, 0)
	c.on_tap(_toggle.bind(c, str(g.id), str(s.id), not done))
	c.set_meta("game_set", str(s.id))
	c.set_meta("game_set_done", done)
	c.set_meta("anchor_id", "game_set:" + str(s.id))
	c.tooltip_text = "Untick it" if done else "Done"
	var h = Kit.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(Kit.tick_box(done)))
	var n = Kit.label(str(s.reps), 22, Pal.MUTED if done else null, true)
	n.custom_minimum_size = Vector2(36, 0)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(n)
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top = Kit.hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot = ColorRect.new()
	dot.color = ScoreGame.color_of(team)
	dot.custom_minimum_size = Vector2(10, 10)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(dot)
	var who = Kit.clip("push-ups · %s" % str(team.get("name", "")), 14, Pal.MUTED if done else null, true)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	v.add_child(top)
	v.add_child(Kit.clip("%s · %d-%d" % [ScoreGame.score_words(int(s.pts), bool(s.joined)), int(s.away), int(s.home)], 12, Pal.MUTED))
	h.add_child(v)
	var x = Kit.icon_button("close", _remove.bind(str(g.id), str(s.id)), "Take this score out", 30)
	x.set_meta("game_remove", str(s.id))
	h.add_child(Kit.vcenter(x))
	c.add(h)
	return c


# ---------------------------------------------------------------------------
# YOUR GAMES
# ---------------------------------------------------------------------------

static func _list(on) -> Control:
	var add = Kit.button("New game", "good", GamesView.open_new, "sm", "plus")
	add.set_meta("game_new", true)
	var c = Kit.section("game_list", "YOUR GAMES", "calendar", color(), add, Callable(), 6, 10)
	c.set_meta("game_list", true)
	var list = ScoreGame.ordered(App.games(), App.today)
	if list.is_empty():
		c.add(Kit.clip("No games yet. Tap New game to set one up.", 12, Pal.MUTED))
		return c
	for g in list:
		c.add(_game_row(g, on != null and str(on.id) == str(g.id)))
	var life = ScoreGame.lifetime(App.games())
	var lw = Kit.clip("%d game%s · %s push-ups done · best game %s" % [int(life.games), "" if int(life.games) == 1 else "s", Xp.fmt_int(int(life.done)), Xp.fmt_int(int(life.best))], 12, Pal.MUTED)
	lw.set_meta("game_lifetime", int(life.done))
	c.add(lw)
	return c


static func _game_row(g: Dictionary, on: bool) -> Control:
	var sc = ScoreGame.score(g)
	var tot = ScoreGame.totals(g)
	var c = Kit.row(_pick.bind(str(g.id)), null, Pal.SECOND if on else null, 8, 0)
	c.set_meta("game_row", str(g.id))
	c.set_meta("anchor_id", "game_row:" + str(g.id))
	if on:
		c.set_meta("game_row_on", true)
	var h = Kit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(Kit.badge("football", ScoreGame.color_of(g.home), 24)))
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(Kit.clip(ScoreGame.title(g), 14, null, true))
	v.add_child(Kit.clip("%s · %d-%d%s" % [day_words(str(g.date)), int(sc.away), int(sc.home), " · final" if bool(g.ended) else ""], 12, Pal.MUTED))
	h.add_child(v)
	var pu = Kit.label("%d/%d" % [int(tot.done), int(tot.owed)], 14, Pal.GOOD_DARK if int(tot.owed) > 0 and int(tot.left) == 0 else null, true)
	pu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pu)
	c.add(h)
	return c


# ---------------------------------------------------------------------------
# Taps
# ---------------------------------------------------------------------------

## A score key: the push-ups it asks for rise from the key (no toast: a toast a score stacked over the scores).
static func _score(at: Control, id: String, team: String, pts: int) -> void:
	var g = ScoreGame.find(App.games(), id)
	if g == null:
		return
	var reps = int(ScoreGame.add_score(g, team, pts, "x").reps)
	Sfx.pop()
	Kit.floater(at, "%d PUSH-UPS" % reps, Pal.ACCENT)
	App.game_score(id, team, pts)


static func _tap_fx(at: Control, id: String, sid: String, done: bool) -> void:
	var g = ScoreGame.find(App.games(), id)
	var xp = App.game_tick_xp(id, sid, done) if g != null else 0
	if not done:
		Sfx.unpop()
		return
	if xp > 0:
		Sfx.claim()
		Kit.floater(at, "+%d XP" % xp, Pal.ACCENT)
	else:
		Sfx.pop()
	Kit.burst(at, Pal.GOOD, 14)


static func _toggle(at, id: String, sid: String, done: bool) -> void:
	if _busy():
		return
	_tap_fx(at, id, sid, done)
	App.game_set_done(id, sid, done)


static func _now_done(at: Control, id: String, sid: String) -> void:
	if sid == "" or _busy():
		return
	_tap_fx(at, id, sid, true)
	App.game_set_done(id, sid, true)


static func _remove(id: String, sid: String) -> void:
	if _busy():
		return
	Sfx.unpop()
	App.game_remove_score(id, sid)
	_quiet_until = Time.get_ticks_msec() + QUIET_MS


static func _end(id: String, ended: bool) -> void:
	if ended:
		var g = ScoreGame.find(App.games(), id)
		var t = ScoreGame.totals(g) if g != null else {"done": 0}
		Sfx.claim()
		App.toast("Final whistle: %d push-ups done" % int(t.done))
	else:
		Sfx.tap()
	App.game_end(id, ended)


static func _delete(id: String) -> void:
	var g = ScoreGame.find(App.games(), id)
	if g == null:
		return
	Kit.confirm("Delete this game?", "%s, %s. Its scores go; its push-ups stay in your log as a workout." % [ScoreGame.title(g), day_words(str(g.date))], "Delete", func():
		App.remove_game(id))


static func _pick(id: String) -> void:
	Sfx.tap()
	App.game_open = id
	App.changed.emit()
	var scr = _screen()
	if scr != null:
		scr.scroll_to_top.call_deferred()


static func _screen():
	var tree = Engine.get_main_loop()
	if not (tree is SceneTree):
		return null
	for n in tree.root.find_children("*", "AdventureScreen", true, false):
		return n
	return null


# ---------------------------------------------------------------------------
# A new game
# ---------------------------------------------------------------------------

static func open_new() -> void:
	Sfx.tap()
	var sh = Kit.sheet("New game")
	sh.set_meta("game_new_sheet", true)
	var form = {"date": App.today, "away": "", "home": ""}
	sh.box.add_child(Kit.muted_para("Every time a team scores, do as many push-ups as that team's new score. Both teams count.", 13))
	# The day.
	sh.box.add_child(Kit.sub_head("When", color()))
	var dr = Kit.hbox(8)
	var dl = Kit.label(day_words(form.date), 16, null, true)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var step = func(n: int):
		form.date = Dates.add_days(form.date, n)
		dl.text = day_words(form.date)
	var back = Kit.icon_button("chevron_left", step.bind(-1), "A day earlier", 38)
	back.set_meta("game_day", -1)
	var fwd = Kit.icon_button("chevron_right", step.bind(1), "A day later", 38)
	fwd.set_meta("game_day", 1)
	dr.add_child(back)
	dr.add_child(dl)
	dr.add_child(fwd)
	sh.box.add_child(dr)
	var start = Kit.button("Start the game", "primary", Callable(), "lg", "football")
	start.set_meta("game_start", true)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start.disabled = true
	var check = func():
		start.disabled = ScoreGame.clean_name(form.away) == "" or ScoreGame.clean_name(form.home) == ""
	sh.box.add_child(_team_box(sh, form, "away", "Away team", "Who's visiting? e.g. Bills", check))
	sh.box.add_child(_team_box(sh, form, "home", "Home team", "Who's at home? e.g. Chiefs", check))
	start.pressed.connect(func():
		var id = App.add_game(form.date, form.away, form.home)
		if id == "":
			return
		Sfx.claim()
		sh.close()
		App.open_game(id))
	sh.box.add_child(start)
	sh.open()


## A team's box and the matching NFL teams under it, in a row of one height.
static func _team_box(sh, form: Dictionary, team: String, title: String, hint: String, check: Callable) -> Control:
	var v = Kit.vbox(6)
	v.add_child(Kit.sub_head(title, color()))
	var input = Kit.input(str(form[team]), hint)
	input.max_length = ScoreGame.MAX_NAME
	input.select_all_on_focus = false
	input.set_meta("game_team_box", team)
	input.set_meta("type_top", true)
	v.add_child(input)
	var picks = HFlowContainer.new()
	picks.add_theme_constant_override("h_separation", 6)
	picks.add_theme_constant_override("v_separation", 6)
	picks.custom_minimum_size = Vector2(0, 40 if Kit.fingers else 34)
	v.add_child(picks)
	# The matching NFL teams; the one the words already say is lit. A pick fills the box and stays lit.
	var fns = {}
	fns["take"] = func(name: String):
		form[team] = name
		input.text = name
		Sfx.tick()
		check.call()
		fns.fill.call(name)
	fns["fill"] = func(typed: String):
		for ch in picks.get_children():
			picks.remove_child(ch)
			ch.queue_free()
		for t in ScoreGame.suggest(typed, 3):
			var lit = ScoreGame._exact(typed, t)
			var chip = Kit.chip("%s %s" % [str(t.city), str(t.name)], lit, fns.take.bind(str(t.name)), ScoreGame.color_of(t), 12)
			chip.set_meta("game_pick", str(t.abbr))
			if lit:
				chip.set_meta("game_pick_on", true)
			picks.add_child(chip)
	input.text_changed.connect(func(t):
		form[team] = t
		check.call()
		fns.fill.call(t))
	return v
