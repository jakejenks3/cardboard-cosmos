class_name StravaView
extends RefCounted
## Strava on screen (App.strava, app/strava.gd): a card for the Run tab and Settings, and the sheet that sets it
## up, signs in, brings the runs of before in and shows how it stands.
##
## Metas (walkthroughs find things by these):
##   section `strava` (the card): `strava_state` = none | keys | on, `strava_status`, key `strava_open`,
##     `strava_take` (bring the waiting runs in), `strava_sync`
##   sheet `strava_sheet` = none | keys | on
##     none: `strava_api_link`, `strava_domain` (the callback domain), `strava_domain_copy`, boxes
##           `strava_id_box`, `strava_secret_box`, key `strava_keys_save`
##     keys: `strava_connect`, `strava_code_box`, `strava_code_use`, `strava_keys_change`
##     on:   `strava_who`, `strava_line` (the status), `strava_sync`, the waiting block `strava_found` = how
##           many (`strava_take`, `strava_only_new`), `strava_auto` (the switch), `strava_details`,
##           `strava_older` (look at the runs of before again), `strava_rescan` (read every activity again),
##           `strava_out` (disconnect)
##   the Hero tab's notice for a run that came in by itself: `strava_notice` (HomeScreen._notices)

## The sheet that is open (it follows App.strava.status_changed), or null.
static var _sheet = null
## What is typed into the sheet's boxes, kept across a redraw: {"id", "secret", "code"}.
static var typed: Dictionary = {}
## The keys' boxes are shown though keys are in ("Change keys").
static var changing: bool = false


static func _col() -> Color:
	return Pal.ACCENT2


static func _state() -> String:
	var st = App.strava
	if st == null or not st.keys_set():
		return "none"
	return "on" if st.is_on() else "keys"


static func _waiting() -> int:
	var st = App.strava
	return (st.found.add.size() + st.found.link.size()) if st != null and st.found != null else 0


# ---------------------------------------------------------------------------
# The card (Run -> Stats, Settings)
# ---------------------------------------------------------------------------

## The card. It follows App.strava by itself (a check starting or ending redraws only the card, never the
## screen it is on), and is the same height whatever it says.
static func card() -> Control:
	var holder = Kit.vbox(0)
	holder.add_child(_card())
	var st = App.strava
	if st != null:
		var again = func():
			if is_instance_valid(holder) and holder.is_inside_tree():
				Kit.clear(holder)
				holder.add_child(StravaView._card())
		st.status_changed.connect(again)
		holder.tree_exiting.connect(func():
			if st.status_changed.is_connected(again):
				st.status_changed.disconnect(again))
	return holder


static func _card() -> Control:
	var st = App.strava
	var state = _state()
	var c = Kit.section("strava", "STRAVA", "run", _col(), null, Callable(), 6, 10)
	c.set_meta("strava_state", state)
	var row = Kit.hbox(8)
	var words = Kit.vbox(1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title = "Bring your runs in from Strava"
	var sub = "Old runs once, new runs by themselves. Runs only."
	var key = Kit.button("Set up", "orange", StravaView.open, "sm")
	if state == "keys":
		title = "Almost there"
		sub = "Your keys are in. Sign in on Strava to finish."
		key = Kit.button("Connect", "orange", StravaView.open, "sm")
	elif state == "on":
		var n = st.runs_in_log()
		title = "Connected" + (" · " + st.athlete() if st.athlete() != "" else "")
		sub = "%s · %d run%s from Strava" % [st.status_text(), n, "" if n == 1 else "s"]
		key = Kit.button("Open", "secondary", StravaView.open, "sm")
		if _waiting() > 0:
			key = Kit.button("Bring in %d" % _waiting(), "good", StravaView.open, "sm")
			key.set_meta("strava_take", true)
	key.set_meta("strava_open", true)
	words.add_child(Kit.clip(title, 14, null, true))
	var sl = Kit.clip(sub, 12, Pal.MUTED)
	sl.set_meta("strava_status", true)
	words.add_child(sl)
	row.add_child(words)
	row.add_child(Kit.vcenter(key))
	c.add(row)
	return c


# ---------------------------------------------------------------------------
# The sheet
# ---------------------------------------------------------------------------

static func open() -> void:
	Sfx.tap()
	if _sheet != null and is_instance_valid(_sheet):
		return
	changing = false
	var sh = Kit.sheet("Strava")
	_sheet = sh
	var st = App.strava
	var again = func():
		if is_instance_valid(sh) and sh.is_inside_tree():
			StravaView._fill(sh)
	if st != null:
		st.status_changed.connect(again)
	sh.tree_exiting.connect(func():
		if st != null and st.status_changed.is_connected(again):
			st.status_changed.disconnect(again)
		StravaView._sheet = null)
	_fill(sh)
	sh.open()


static func _fill(sh) -> void:
	Kit.clear(sh.box)
	var state = _state()
	if changing and state != "on":
		state = "none"
	sh.set_meta("strava_sheet", state)
	match state:
		"none":
			_fill_setup(sh)
		"keys":
			_fill_sign_in(sh)
		_:
			_fill_on(sh)


static func _step(n: int, text: String) -> Control:
	var h = Kit.hbox(8)
	var num = Kit.tag(str(n), _col(), true, 12)
	num.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(num)
	var p = Kit.para(text, 13, Pal.TEXT)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(p)
	return h


## No keys yet: how to get them, and the two boxes.
static func _fill_setup(sh) -> void:
	var st = App.strava
	var box = sh.box
	box.add_child(Kit.para("Strava lets you make a key of your own that reads your activities. It takes a few minutes, once. The key stays on this device: it is not in your backups and nobody else gets it.", 13, Pal.MUTED))
	box.add_child(_step(1, "On Strava's website, signed in, open Settings, then My API Application."))
	var api = Kit.button("Open strava.com/settings/api", "orange", func():
		Sfx.tap()
		OS.shell_open("https://www.strava.com/settings/api"), "sm")
	api.set_meta("strava_api_link", true)
	box.add_child(api)
	box.add_child(_step(2, "Make an application. Any name, any category and any website will do. Where it asks for the Authorization Callback Domain, type exactly this:"))
	var dom = st.callback_domain() if st != null else ""
	var drow = Kit.hbox(8)
	var dl = Kit.clip(dom, 15, Pal.TEXT, true)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.set_meta("strava_domain", dom)
	var dcard = Kit.row(Callable(), null, null, 8, 0)
	dcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dcard.add(dl)
	drow.add_child(dcard)
	var copy_dom = func():
		Sfx.tick()
		if OS.has_feature("web"):
			WebFiles.copy(dom, "Copy the domain", func(): App.toast("Copied", "good", "check"))
		else:
			DisplayServer.clipboard_set(dom)
			App.toast("Copied", "good", "check")
	var cp = Kit.button("Copy", "secondary", copy_dom, "sm")
	cp.set_meta("strava_domain_copy", true)
	drow.add_child(Kit.vcenter(cp))
	box.add_child(drow)
	box.add_child(_step(3, "Strava asks for a picture for the application: any picture. Then it shows a Client ID (a number) and a Client Secret (tap Show). Type both here."))
	box.add_child(Kit.label("CLIENT ID", 10, Pal.MUTED, true))
	var idb = Kit.input(str(typed.get("id", st.client_id() if st != null else "")), "123456", true)
	idb.set_meta("strava_id_box", true)
	idb.max_length = 12
	idb.custom_minimum_size = Vector2(160, 44)
	idb.text_changed.connect(func(t): StravaView.typed["id"] = t)
	box.add_child(idb)
	box.add_child(Kit.label("CLIENT SECRET", 10, Pal.MUTED, true))
	var sb = Kit.input(str(typed.get("secret", "")), "a long word of letters and numbers")
	sb.set_meta("strava_secret_box", true)
	sb.max_length = 80
	sb.custom_minimum_size = Vector2(0, 44)
	sb.text_changed.connect(func(t): StravaView.typed["secret"] = t)
	box.add_child(sb)
	var save_keys = func():
		if st == null:
			return
		if not st.set_keys(str(idb.text), str(sb.text)):
			Sfx.error()
			App.toast("The Client ID is a number and the Client Secret a long word: check both", "bad", "warning")
			return
		Sfx.claim()
		StravaView.typed = {}
		StravaView.changing = false
		StravaView._fill(sh)
	var save = Kit.button("Save keys", "good", save_keys, "md", "check")
	save.set_meta("strava_keys_save", true)
	box.add_child(save)
	if changing:
		box.add_child(Kit.link("Keep the keys I have", func():
			StravaView.changing = false
			StravaView._fill(sh)))


## Keys are in: sign in on Strava, or paste the code it came back with.
static func _fill_sign_in(sh) -> void:
	var st = App.strava
	var box = sh.box
	box.add_child(Kit.para("Your keys are in (Client ID %s). Now sign in: Strava's own page opens, you tap Authorize there, and it brings you back here." % st.client_id(), 13, Pal.MUTED))
	var connect = func():
		if st.busy:
			return
		Sfx.tap()
		if not st.sign_in():
			Sfx.error()
			App.toast("Could not open Strava's page", "bad", "warning")
		elif OS.has_feature("web"):
			App.toast("Opening Strava…", "info", "run")
		else:
			App.toast("Strava opened in your browser. Copy the code it ends with and paste it here.", "info", "run")
	var go = Kit.button("Checking…" if st.busy else "Connect with Strava", "orange", connect, "lg", "run")
	go.set_meta("strava_connect", true)
	go.disabled = st.busy
	box.add_child(go)
	var err = Kit.para(st.error, 12, Pal.DANGER)
	err.set_meta("strava_error", true)
	err.visible = st.error != ""
	box.add_child(err)
	box.add_child(Kit.sub_head("CAME BACK WITH A CODE?", _col()))
	box.add_child(Kit.para("If Strava's page ended on a screen with a code to copy, paste it here.", 12, Pal.MUTED))
	var row = Kit.hbox(8)
	var cb = Kit.input(str(typed.get("code", "")), "the code")
	cb.set_meta("strava_code_box", true)
	cb.max_length = 600
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.custom_minimum_size = Vector2(0, 44)
	cb.text_changed.connect(func(t): StravaView.typed["code"] = t)
	row.add_child(cb)
	var use = func():
		if st.busy:
			return
		if StravaRuns.parse_code(str(cb.text)) == "":
			Sfx.error()
			App.toast("That does not read as a Strava code", "bad", "warning")
			return
		Sfx.tick()
		StravaView.typed = {}
		var good = await st.finish(str(cb.text))
		if good:
			Sfx.claim()
			App.toast("Strava is connected", "good", "run")
	var ub = Kit.button("Use code", "good", use, "sm")
	ub.set_meta("strava_code_use", true)
	row.add_child(Kit.vcenter(ub))
	cb.text_submitted.connect(func(_t): use.call())
	box.add_child(row)
	var ch = Kit.link("Change keys", func():
		StravaView.changing = true
		StravaView._fill(sh))
	ch.set_meta("strava_keys_change", true)
	box.add_child(ch)


## Signed in: how it stands, the runs that wait, the switch, the way out.
static func _fill_on(sh) -> void:
	var st = App.strava
	var box = sh.box
	var du = App.distance_unit()
	var n_log = st.runs_in_log()
	# --- who and when ---
	var head = Kit.hbox(8)
	var hw = Kit.vbox(1)
	hw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var who = Kit.clip("Connected" + (" · " + st.athlete() if st.athlete() != "" else ""), 15, null, true)
	who.set_meta("strava_who", st.athlete())
	hw.add_child(who)
	var line = Kit.clip(st.status_text(), 12, Pal.DANGER if st.error != "" and not st.busy else Pal.MUTED)
	line.set_meta("strava_line", true)
	hw.add_child(line)
	head.add_child(hw)
	var sync_now = func():
		if st.busy:
			return
		Sfx.tick()
		st.check("tap")
	var sync = Kit.button("Sync now", "secondary", sync_now, "sm")
	sync.set_meta("strava_sync", true)
	sync.disabled = st.busy
	head.add_child(Kit.vcenter(sync))
	var hc = Kit.row(Callable(), null, null, 8, 0)
	hc.add(head)
	box.add_child(hc)
	# --- the runs that wait (a slot of one height while the runs of before are not decided) ---
	var slot = Kit.vbox(6)
	var first = st.history() == ""
	if first:
		slot.custom_minimum_size.y = 148
	var waiting = _waiting()
	slot.set_meta("strava_found", waiting)
	if waiting > 0:
		var f = st.found
		var sum = StravaRuns.summary(f.add)
		var said = "%d run%s on Strava" % [int(f.runs), "" if int(f.runs) == 1 else "s"]
		var parts = []
		if not f.add.is_empty():
			parts.append("%d to bring in: %s, %s to %s" % [f.add.size(), Fmt.fmt_distance(float(sum.m), du), _day(str(sum.first)), _day(str(sum.last))])
		if not f.link.is_empty():
			parts.append("%d already in your log (matched, not doubled)" % f.link.size())
		if int(f.have) > 0:
			parts.append("%d here already" % int(f.have))
		if int(f.other) > 0:
			parts.append("%d other activit%s left on Strava (walks, rides, weights…)" % [int(f.other), "y" if int(f.other) == 1 else "ies"])
		slot.add_child(Kit.clip(said, 15, null, true))
		for p in parts:
			slot.add_child(Kit.para("· " + str(p), 12, Pal.MUTED))
		var n_add = f.add.size()
		var take_words = ("Bring in %d run%s" % [n_add, "" if n_add == 1 else "s"]) if n_add > 0 else ("Match %d run%s" % [waiting, "" if waiting == 1 else "s"])
		var take = Kit.button(take_words, "good", func(): StravaView._take(sh), "lg", "arrow_down")
		take.set_meta("strava_take", true)
		slot.add_child(take)
		if first:
			var only = Kit.link("Leave those. Only runs from today on.", func():
				Sfx.tick()
				st.only_new())
			only.set_meta("strava_only_new", true)
			slot.add_child(only)
	elif st.busy:
		slot.add_child(Kit.para(st.status_text(), 13, Pal.MUTED))
	else:
		slot.add_child(Kit.para(st.note if st.note != "" else "Nothing waiting. New runs show up here by themselves.", 13, Pal.MUTED))
	box.add_child(slot)
	# --- by themselves ---
	var auto = Kit.hbox(8)
	var aw = Kit.vbox(0)
	aw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aw.add_child(Kit.clip("New runs by themselves", 14, null, true))
	aw.add_child(Kit.clip("When the app is open: at start, and every 10 minutes", 12, Pal.MUTED))
	auto.add_child(aw)
	var sw = Kit.switch(st.auto_on(), func(on): st.set_auto(bool(on)), "Bring new runs in by themselves")
	sw.set_meta("strava_auto", st.auto_on())
	auto.add_child(Kit.vcenter(sw))
	var ac = Kit.row(Callable(), null, null, 8, 0)
	ac.add(auto)
	box.add_child(ac)
	# --- what is in ---
	var left = st.details_left()
	var det = "%d run%s from Strava in your log." % [n_log, "" if n_log == 1 else "s"]
	if n_log > 0 and left > 0:
		det += " Best times (fastest mile, 5K…) read for %d of them so far; the rest follow while the app is open (Strava allows about 100 every 15 minutes)." % (n_log - left)
	elif n_log > 0:
		det += " Their best times (fastest mile, 5K…) are all read."
	var dl = Kit.para(det, 12, Pal.MUTED)
	dl.set_meta("strava_details", left)
	box.add_child(dl)
	box.add_child(Kit.para("Only runs come in: walks, rides and other workouts stay on Strava. A run you take out of your log here stays out.", 12, Pal.MUTED))
	var foot = Kit.hbox(10)
	if st.history() == "new":
		var older = Kit.link("Look at my older runs", func():
			Sfx.tick()
			st.ask_history())
		older.set_meta("strava_older", true)
		foot.add_child(older)
	elif st.history() != "":
		var all_again = func():
			if st.busy:
				return
			Sfx.tick()
			st.rescan()
		var again = Kit.link("Look through all my runs again", all_again)
		again.set_meta("strava_rescan", true)
		foot.add_child(again)
	foot.add_child(Kit.spacer())
	var out = Kit.link("Disconnect", func(): StravaView._ask_out(sh), 13, Pal.DANGER)
	out.set_meta("strava_out", true)
	foot.add_child(out)
	box.add_child(foot)


static func _day(d: String) -> String:
	if d == "":
		return ""
	return Dates.format_date(d, {"month": "short", "year": "numeric"})


## The player's tap on "Bring in": the runs go into the log and a pop says what that did.
static func _take(sh) -> void:
	var st = App.strava
	if st == null or st.found == null:
		return
	var linked_n = st.found.link.size()
	var res = st.take_found()
	var du = App.distance_unit()
	var lines = []
	if int(res.get("added", 0)) > 0:
		lines.append("%d run%s · %s" % [int(res.added), "" if int(res.added) == 1 else "s", Fmt.fmt_distance(float(res.get("m", 0.0)), du)])
	if linked_n > 0:
		lines.append("%d matched with runs already in your log" % linked_n)
	if int(res.get("level", 0)) > int(res.get("levelWas", 0)):
		lines.append("Hero level %d to %d" % [int(res.levelWas), int(res.level)])
	var tr = res.get("trophies", [])
	if not tr.is_empty():
		lines.append("%d troph%s: %s%s" % [tr.size(), "y" if tr.size() == 1 else "ies", ", ".join(PackedStringArray(tr.slice(0, 3))), "…" if tr.size() > 3 else ""])
	if lines.is_empty():
		App.toast("Nothing new to bring in", "info", "run")
		return
	if is_instance_valid(sh):
		sh.close()
	LootPop.open("Runs brought in", "run", lines, Pal.disc("run"), "chest")


static func _ask_out(_sh) -> void:
	Sfx.tap()
	var st = App.strava
	var sh = Kit.sheet("Disconnect Strava?")
	sh.set_meta("strava_out_sheet", true)
	sh.box.add_child(Kit.para("The runs already brought in stay in your log. New runs stop coming in until you connect again.", 13, Pal.TEXT))
	var keys = Kit.hbox(8)
	var out_now = func():
		Sfx.tick()
		st.sign_out(false)
		sh.close()
		App.toast("Strava disconnected. Your runs stay.", "info", "run")
	var yes = Kit.button("Disconnect", "danger", out_now, "md")
	yes.set_meta("strava_out_yes", true)
	keys.add_child(Kit.expand(yes))
	keys.add_child(Kit.expand(Kit.button("Keep it", "secondary", func(): sh.close(), "md")))
	sh.box.add_child(keys)
	var out_keys = func():
		Sfx.tick()
		st.sign_out(true)
		sh.close()
		App.toast("Strava disconnected and the keys forgotten. Your runs stay.", "info", "run")
	var fk = Kit.link("Disconnect and forget my keys too", out_keys, 12, Pal.MUTED)
	fk.set_meta("strava_out_keys", true)
	sh.box.add_child(fk)
	sh.open()
