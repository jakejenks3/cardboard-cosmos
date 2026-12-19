class_name LogLiftEditor
extends RefCounted
## The lifting part of the log form. Built so a normal session is mostly taps:
## pick an exercise and last time's sets are already filled in, then nudge reps
## / weight with + and − (or bump every set at once).
##
## Holds the draft (`exercises`) across rebuilds; `form` (LogSessionForm) owns it
## and is told about every change so the XP preview / save button stay live.

## The owning LogSessionForm, held weakly (it holds this editor: no reference cycle).
var _form_ref: WeakRef = null
var editing_id = null
## [{name: String, bodyweight: bool, sets: [{reps: String, weight: String}]}]
## `timed: true` = a hold (a stretch): its sets have `hold` (seconds, a String)
## where the weight would be. `planned: true` = filled in from the day's plan
## and not touched yet (the form asks about those before it saves). `both`
## (true / false, only once the "L+R" key was touched) = the reps are both
## sides added up, or are not (Sides): stored for the lift when the workout
## is saved. `band: true` = done with a resistance band (the "Band" key): its
## sets have `band` (a Bands id) where the weight would be, and are saved with
## weight 0 and that band. Band, Hold and BW are one at a time. `goal` (a dict, Prep.goal_of) = a record picked
## for the lift in the day's prep, and `goal: true` on the set set up for it: shown, kept in the draft file,
## never saved (see "Goals" near the end).
var exercises: Array = []
var query: String = ""
var wu: String = "kg"
## The exercise picker shows two rows of chips until "More" is tapped.
var show_all_chips: bool = false

# Rebuilt on every build (never used across rebuilds).
var _last: Dictionary = {}
var _bests: Dictionary = {}
var _suggestions: Array = []
## Sets ("i:j") that already celebrated becoming a PR: the burst plays once per set.
var _pr_done: Dictionary = {}
var _badges: Array = []  # [exercise][set] -> HBoxContainer slot for the trend badge
var _wsteps: Array = []  # [exercise][set] -> the weight stepper (where a PR bursts from)
var _deltas: Array = []  # [exercise] -> VBoxContainer slot for the volume note
var _cards: Array = []  # [exercise] -> its Card (the edge lights up at the first touch)
var _filed: Array = []  # [exercise] -> VBoxContainer slot: how a new name will be filed
## The heaviest band (Bands.level) ever done on each lift (normalized name), and
## the band the player used last on any lift: for the badges and for filling in
## a band when the "Band" key is tapped.
var _band_best: Dictionary = {}
var _band_last: String = ""
## The player's lifts (App.lift_names) and their keys, and whether a name typed
## here is filed when the workout is saved (App.absorb_pt: not for a session
## that came from the phone note, whose names stay as they are).
var _own: Array = []
var _have: Dictionary = {}
var _files_names: bool = true
var _built_names: Array = []
var _chips: HFlowContainer = null
var _no_match: Label = null
var _area = null
var _shown_names: Array = []
var _add_btn: Button = null
var _building: bool = false
## When the first set of this workout was ticked (unix seconds; 0 = none yet). Kept in the draft. (It timed the
## workout until 2026-11-30; nothing reads it as a time now: NO TIME IN THE APP.)
var started: float = 0.0
var _plates: Array = []  # [exercise] -> Label: what goes on the bar (barbell lifts)
## The superset label of each exercise ("A1", "A2", "B1"... or ""), worked out on every build.
var _labels: Array = []
## [exercise] -> HFlowContainer of the records to try (or null): refilled as sets change (_refresh_try)
var _try: Array = []
## "<lift>|<type>": a record to try already hit and cheered while this form is open
var _hit_seen: Dictionary = {}
## [exercise] -> built with its name as a title (_named), not a box
var _titled: Array = []
## [exercise] -> the plate with its name on the card's top edge (its ring is the card's edge colour)
var _signs: Array = []
## GOALS (2026-11-28): a lift brought in from the day's prep with a goal (a record picked for it, Prep.goal_of)
## has it as "goal" on its draft, and the set set up for it "goal": true (_prepped_draft). Never saved
## (session_exercises / sets_from_draft copy neither); kept in the draft file. [exercise] -> the slot of its
## MISSION banner (or null), refilled when the goal is met or no longer is (_refresh_goal).
var _goal_slots: Array = []
## Lifts ("<lift>|<type>") whose goal was just met by a tick: their banner bursts once it is built again.
var _goal_cheer: Dictionary = {}
## LOCK-IN (2026-11-28): a set ticked is LOCKED IN (draft set field "done"), drawn as a slim green line; an exercise
## locked in (draft field "closed") is one green bar (_closed_bar). Neither is ever saved. Cards just locked in
## (their anchor names, _lock_anchor): the bar bursts once it is built.
var _bar_cheer: Dictionary = {}


func _init(owner_form, edit_id = null) -> void:
	_form_ref = weakref(owner_form) if owner_form != null else null
	editing_id = edit_id
	wu = App.weight_unit()


# ---------------------------------------------------------------------------
# Draft <-> sets
# ---------------------------------------------------------------------------

static func draft_from_sets(ex_name: String, sets: Array, unit: String) -> Dictionary:
	var bw = sets.size() > 0
	for s in sets:
		if float(s.weightKg) != 0.0:
			bw = false
	# Done with a resistance band: its sets say which (Bands). An older lift
	# named for its band ("Face Pull - Green band", weight 0 everywhere) opens
	# as sets with that band.
	var top_band = Bands.top(sets)
	var banded = top_band != ""
	for s in sets:
		if Bands.is_band(s):
			banded = true
	if not banded and bw and Bands.of_name(ex_name) != "" and not sets.any(func(s): return int(s.get("holdSec", 0)) > 0):
		banded = true
		top_band = Bands.of_name(ex_name)
	var rows = []
	var timed = false
	for s in sets:
		var row = {"reps": str(int(s.reps)), "weight": LogWidgets.trim_num(Fmt.kg_to_unit(float(s.weightKg), unit)) if float(s.weightKg) > 0.0 else ""}
		# A hold (a stretch, written 30" in the phone note): seconds, not weight.
		if int(s.get("holdSec", 0)) > 0:
			row["hold"] = str(int(s.holdSec))
			timed = true
		if banded:
			row["band"] = str(s.band).strip_edges().to_lower() if Bands.is_band(s) else (top_band if top_band != "" else Bands.DEFAULT)
		rows.append(row)
	if rows.is_empty():
		rows.append({"reps": "", "weight": ""})
	var out = {"name": ex_name, "bodyweight": bw and not (banded and not timed), "timed": timed, "sets": rows}
	if banded and not timed:
		out["band"] = true
	return out


## Empty or zero-rep sets are dropped (as the web app does). A set done with a
## band is saved with weight 0 and its band (Bands.DEFAULT when it has none).
static func sets_from_draft(e: Dictionary, unit: String) -> Array:
	var out = []
	var timed = bool(e.get("timed", false))
	var banded = bool(e.get("band", false)) and not timed
	for s in e.sets:
		var reps = maxi(0, TTUtil.jsround(LogWidgets.num(s.reps)))
		var kg = 0.0 if (e.bodyweight or timed or banded) else maxf(0.0, Fmt.unit_to_kg(LogWidgets.num(s.weight), unit))
		if reps > 0:
			var one = {"reps": reps, "weightKg": kg}
			var sec = maxi(0, TTUtil.jsround(LogWidgets.num(s.get("hold", "")))) if timed else 0
			if sec > 0:
				one["holdSec"] = sec
			if banded:
				var b = str(s.get("band", "")).strip_edges().to_lower()
				one["band"] = b if b != "" else Bands.DEFAULT
			out.append(one)
	return out


## The exercises filled in from the day's plan and never touched (names).
func planned_names() -> Array:
	var out = []
	for e in exercises:
		if bool(e.get("planned", false)) and not sets_from_draft(e, wu).is_empty():
			out.append(str(e.name).strip_edges())
	return out


func _touched(i: int) -> void:
	if i < exercises.size():
		exercises[i].erase("planned")


## The exercises as they will be saved: named, with at least one real set.
## (A goal and its set's mark never reach the saved session: the sets are made afresh by sets_from_draft, and
## "goal" is not copied. The mission is worked out from the log, Missions.daily.)
func session_exercises() -> Array:
	var out = []
	var labels = _group_labels()
	for ei in range(exercises.size()):
		var e = exercises[ei]
		var nm = str(e.name).strip_edges()
		var sets = sets_from_draft(e, wu)
		if nm != "" and not sets.is_empty():
			var one = {"name": nm, "sets": sets}
			# The "L+R" key was touched: App.absorb_pt stores what it says for the
			# lift and takes the flag off again.
			if e.has("both"):
				one["bothSides"] = bool(e.both)
			# Weight per dumbbell, two of them (the ×2 line): what it says goes with the exercise, so the XP shown
			# before saving agrees; App.absorb_pt stores a mark for the lift only where it differs, and drops the flag.
			if e.has(Pairs.KEY) or _pair_shown(e):
				one[Pairs.KEY] = _pair_n(e) > 1
			# How hard it was (LogLiftMenu) and the superset it was in ("A", "B"...): shown only.
			if str(e.get("effort", "")) != "":
				one["effort"] = str(e.effort)
			var gl = str(labels[ei])
			if gl != "":
				one["superset"] = gl.substr(0, 1)
			# The PT key was touched: App.absorb_pt marks the lift, or takes its
			# mark off, and drops the flag. Off also takes a typed "(PT)" off.
			if e.get("pt") is bool:
				one["pt"] = bool(e.pt)
				if not bool(e.pt):
					one.name = str(Pt.untag(nm).name).strip_edges()
			out.append(one)
	return out


func _step() -> float:
	return TT.weight_step_of(App.settings())


## One tap on a weight of this exercise, and its "+N" key: the lift's own jump (Steps: the player's, or what its
## weights show), else the tab's "± 5 lb".
func _step_for(e: Dictionary) -> float:
	var nm = _save_name(e)
	if nm == "":
		return _step()
	var st = App.lift_step(nm)
	return float(st.step) if str(st.how) != "default" else _step()


func _fmt_w(kg) -> String:
	return Fmt.fmt_weight(float(kg), wu)


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func build(parent: Control) -> void:
	_building = true
	var sessions = App.sessions()
	_last = LiftHistory.last_performances(sessions, editing_id)
	_suggestions = LiftHistory.exercise_suggestions(sessions, LiftNames.defaults(), editing_id)
	_bests = App.state.prs.lifts
	_read_bands(sessions)
	var owner_form = _form()
	_files_names = owner_form == null or owner_form.editing == null or str(owner_form.editing.get("inboxKey", "")) == ""
	_own = App.lift_names() if _files_names else []
	_have = {}
	for known in _own:
		_have[Xp.normalize_exercise(str(known))] = true
	_filed = []
	_titled = []
	_signs = []
	_try = []
	_goal_slots = []
	_badges = []
	_wsteps = []
	_deltas = []
	_cards = []
	_built_names = []

	# Exercises sent over: the day's plan from the Today card ("Start workout",
	# marked planned until touched) or one from the lift library. Each comes
	# with last time's sets.
	var pends = []
	for nm in App.pending_workout:
		pends.append([str(nm), true])
	App.pending_workout = []
	if App.pending_exercise != "":
		pends.append([App.pending_exercise, false])
		App.pending_exercise = ""
	for pair in pends:
		var pend = str(pair[0])
		var pk = Xp.normalize_exercise(pend)
		var have = false
		for e in exercises:
			if Xp.normalize_exercise(e.name) == pk:
				have = true
		if have or pk == "":
			continue
		# A prepped day (game/prep.gd): the lift comes with the sets prepped and its superset.
		var pd = _prepped_draft(pend)
		if pd != null:
			if bool(pair[1]):
				pd["planned"] = true
			exercises.append(pd)
			continue
		var plp = _last.get(pk)
		if plp != null:
			var one = draft_from_sets(str(plp.name), plp.sets, wu)
			if bool(pair[1]):
				one["planned"] = true
			exercises.append(one)
		else:
			# (never done: an empty set, or a guess from another gym; from the plan it is "planned" like the
			# others, so its key in "From today's plan" takes it back again)
			var blank = _guessed(pend)
			if bool(pair[1]):
				blank["planned"] = true
			exercises.append(blank)

	# Where the workout is (Gyms, 2026-11-30): a key a gym; its cables and machines become the lifts' way, and the
	# day's plan below offers only what is there.
	if _files_names:
		var gp = GymsView.picker(_day(), _on_gym_picked)
		if gp != null:
			var gc = Kit.card(4, Callable(), 8)
			gc.set_meta("log_gym", true)
			gc.add(gp)
			parent.add_child(gc)

	# The day's plan as keys (LogPlanCard): first of all while the workout is
	# empty, else under the exercises, where the next lift is added.
	var plan_card = LogPlanCard.build(self)
	if exercises.is_empty():
		if plan_card != null:
			parent.add_child(plan_card)
		var templates = LiftHistory.recent_workouts(sessions, 3, editing_id)
		if not templates.is_empty():
			# (2026-11-27 review: the rows sat on the bare planks, their stored names, dashes and all, ran
			# into each other and were cut off; "1 exercises") A window under a sign; each workout as its
			# movements, once each.
			var tv = Kit.section("repeat", "REPEAT A WORKOUT", "repeat", Pal.LIFT, null, Callable(), 6, 10)
			for t in templates:
				var names = []
				for e in t.exercises:
					if _has_reps(e.sets):
						names.append(str(e.name).strip_edges())
				var tile = LogWidgets.template(t.date, _template_words(names), apply_template.bind(t), "lift", "%d exercise%s · " % [names.size(), "" if names.size() == 1 else "s"])
				tile.tooltip_text = "Start from this workout, with your latest numbers"
				tv.add(tile)
			parent.add_child(tv)

	_labels = _group_labels()
	_plates = []
	var i = 0
	while i < exercises.size():
		# A superset shown as ROUNDS (2026-12-03): one card, a set of each lift in turn (_rounds_card).
		var last = _rounds_end(i)
		if last > i:
			parent.add_child(_rounds_card(i, last))
			i = last + 1
			continue
		if i > 0 and linked_next(i - 1):
			parent.add_child(_superset_line(i - 1))
		# (a card locked in is one green bar, in its place in the list: _closed_bar)
		parent.add_child(_closed_bar(i) if is_closed(i) else _exercise_card(i))
		i += 1

	if plan_card != null and not exercises.is_empty():
		parent.add_child(plan_card)
	parent.add_child(_picker_card())
	_building = false


## A past workout in a few words: its movements, each once ("Deadlift · Overhead Press · Bench Press"); one
## exercise alone with its variation ("Bench Press (dumbbell)"), so it never reads as just a lift's name.
static func _template_words(names: Array) -> String:
	var moves = []
	var seen = {}
	for nm in names:
		var mv = str(LiftNames.split(str(nm)).move)
		var k = Xp.normalize_exercise(mv)
		if k != "" and not seen.has(k):
			seen[k] = true
			moves.append(mv)
	if moves.is_empty():
		return ""
	if moves.size() == 1:
		return Missions.short_name(str(names[0])) if names.size() == 1 else "%s, %d ways" % [str(moves[0]), names.size()]
	return " · ".join(PackedStringArray(moves))


static func _has_reps(sets: Array) -> bool:
	for s in sets:
		if int(s.reps) > 0:
			return true
	return false


## The heaviest band done on each lift, and the band of the newest lift done
## with one (the session being edited left out).
func _read_bands(sessions: Array) -> void:
	_band_best = {}
	_band_last = ""
	var newest = ""
	var newest_at = -1.0
	for s in sessions:
		if str(s.get("discipline", "")) != "lift" or (editing_id != null and s.get("id") == editing_id):
			continue
		for ex in s.get("exercises", []):
			var top = Bands.top(ex.get("sets", []))
			if top == "":
				continue
			var k = Xp.normalize_exercise(str(ex.get("name", "")))
			_band_best[k] = maxi(int(_band_best.get(k, 0)), Bands.level(top))
			var d = str(s.get("date", ""))
			var at = float(s.get("createdAt", 0))
			if d > newest or (d == newest and at > newest_at):
				newest = d
				newest_at = at
				_band_last = top


## A band to start a lift's sets with: the band it was done with last time,
## else a band its name says, else the band used last on any lift, else
## Bands.DEFAULT.
func _band_fill(e: Dictionary) -> String:
	var nm = str(e.get("name", "")).strip_edges()
	var lp = _last.get(Xp.normalize_exercise(nm))
	if lp != null and Bands.top(lp.sets) != "":
		return Bands.top(lp.sets)
	if Bands.of_name(nm) != "":
		return Bands.of_name(nm)
	if _band_last != "":
		return _band_last
	return Bands.DEFAULT


## A new exercise, never done: one empty set. A name that says it is done with
## a band ("Pull-Apart", "March - Band") starts with a band instead of a weight.
func _blank(ex_name: String) -> Dictionary:
	var one = {"name": ex_name.strip_edges(), "bodyweight": false, "sets": [{"reps": "", "weight": ""}]}
	if Bands.says_band(ex_name):
		one["band"] = true
		one.sets[0]["band"] = _band_fill(one)
	return one


## Collapsed picker: about two rows of chips.
const CHIPS_COLLAPSED = 6
## The widest a movement and a variation are written on an exercise key.
const CHIP_MOVE_W = 150.0
const CHIP_VARIATION_W = 120.0

## One exercise: a title line (name · BW · remove), one muted "Last … · Best …"
## line, one tight row per set (n · reps × weight unit · trend · remove) and a
## footer of small chips with the volume note on the right.
func _exercise_card(i: int) -> Card:
	var e = exercises[i]
	var key = Xp.normalize_exercise(e.name)
	var lp = _last.get(key)
	var best = _bests.get(key)
	_built_names.append(str(e.name).strip_edges())
	var timed = bool(e.get("timed", false))
	var c = Kit.card(4, Callable(), 10)
	c.set_meta("exercise_card", i)
	c.set_meta("card_part", str(Missions.part_of(str(e.name))))
	_cards.append(c)

	# The lift's name on a plate on the window's top edge, as the mock-up's "BENCH PRESS" (2026-11-27
	# review: the card's title was a plain line inside the frame, the only one on the page without a sign).
	# A tap on it renames (a new name: the box to type it is in the first row, the plate says so). The plate's
	# ring is the card's edge: quiet while as the plan filled it in, else the colour of the muscle it works
	# (as on the Today card), green once every set is ticked (_edge_color, _paint_edge).
	_titled.append(_named(i))
	var plate = _name_title(i) if _titled[i] else _plain_plate(i)
	var sign_row = SignRow.new()
	sign_row.add_child(plate)
	c.section_look(_edge_color(i))
	c.with_head(sign_row, 10, 4)

	# Under the plate: the muscle's icon, the superset tag, how many sets are ticked (or the box to type a
	# new name in), how hard it was, More and the red cross (the user, 2026-11-24, asking for a PT key:
	# five keys beside the name left it too little room on a phone).
	var head = Kit.hbox(6)
	var part = str(Missions.part_of(str(e.name)))
	head.add_child(Kit.vcenter(Kit.badge(TodayView.part_icon(part), JourneyLifts.part_color(part) if part != "" else Pal.LIFT, 16)))
	var glabel = str(_labels[i]) if i < _labels.size() else ""
	if glabel != "":
		var gt = Kit.tag(glabel, Pal.SECOND, true, 12)
		gt.set_meta("superset_tag", glabel)
		gt.tooltip_text = "Superset: done in turn with the lift next to it"
		head.add_child(Kit.vcenter(gt))
	if _titled[i]:
		var ticked = 0
		for s in e.sets:
			if bool(s.get("done", false)):
				ticked += 1
		var plural = "" if e.sets.size() == 1 else "s"
		# (a saved workout opened again has no ticks: its sets are simply counted; a new one says how to lock a
		# set in until one is)
		var said = ("%d set%s" % [e.sets.size(), plural]) if editing_id != null else ("Tap a number when done" if ticked == 0 else "%d of %d set%s locked in" % [ticked, e.sets.size(), plural])
		var tl = Kit.clip(said, 12, Pal.GOOD_DARK if ticked > 0 and ticked == e.sets.size() else Pal.MUTED, true)
		tl.set_meta("ticked_line", ticked)
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tl)
	else:
		var name_edit = LogWidgets.title_edit(e.name, "Exercise name", 17)
		name_edit.set_meta(LogWidgets.FKEY, "ex%d.name" % i)
		name_edit.set_meta("type_top", true)
		name_edit.text_changed.connect(_on_name_typed.bind(i))
		name_edit.focus_exited.connect(_on_name_done.bind(i))
		name_edit.text_submitted.connect(func(_t): _on_name_done(i))
		head.add_child(name_edit)
	var eff = str(e.get("effort", ""))
	if eff != "":
		var et = Kit.tag(LogLiftMenu.effort_word(eff).to_upper(), LogLiftMenu.effort_color(eff), true, 11)
		et.set_meta("effort_tag", eff)
		head.add_child(Kit.vcenter(et))
	# The lift's page (LiftPage: its records, every day, the reps at each weight), for a lift done before. Its words and
	# tooltip never change, so the screen finds it again after a rebuild.
	if _last.has(key):
		var hk = LogWidgets.mini_chip("History", false, _open_history.bind(i), Pal.LIFT, 8)
		hk.tooltip_text = "History of %s: every day, records, reps at each weight" % str(e.name).strip_edges()
		hk.set_meta("history_key", i)
		head.add_child(Kit.vcenter(hk))
	var more = LogWidgets.mini_chip("More", false, LogLiftMenu.open.bind(self, i), Pal.LIFT, 8)
	# (the text and tooltip never change: the screen finds this lift's key again after a rebuild)
	more.tooltip_text = "More for %s: swap, superset, note, how hard" % (str(e.name).strip_edges() if str(e.name).strip_edges() != "" else "this exercise")
	more.set_meta("more_key", i)
	head.add_child(Kit.vcenter(more))
	head.add_child(LogWidgets.quiet_icon("close", remove_exercise.bind(i), "Remove exercise", 28))
	c.add(head)
	# The day's mission for this lift, right under its title (a goal from the prep or the Challenges card): a gold
	# banner, green once a ticked set does it (_refresh_goal fills the slot).
	if _goal_shown(i):
		var gslot = Kit.vbox(0)
		gslot.mouse_filter = Control.MOUSE_FILTER_PASS
		c.add(gslot)
		_goal_slots.append(gslot)
	else:
		_goal_slots.append(null)
	# What goes beside the reps, one of four (a pick-one track: every key is always
	# there, so none moves when one is tapped): a weight, nothing (bodyweight), a
	# resistance band (Bands) or seconds held (a stretch). Then two switches:
	# L+R (reps are both sides added up) and PT (a physical therapy exercise).
	var banded = bool(e.get("band", false)) and not timed
	var mode = _mode_of(e)
	var both = not timed and _both(e)
	var pt_on = _pt_on(e)
	var pair_live = _pair_shown(e)
	var pon = pair_live and _pair_n(e) > 1
	# (2026-12-17, shorter cards) A lift done before is set up already: its keys (Weight / BW / Band / Hold, L+R, PT,
	# the ×2 line) are folded away. A plain weighted lift then has no line at all; anything else says how it is logged
	# in a few words ("Weight · per dumbbell ×2 · L+R reps"). The keys come back from the card's More sheet (meta
	# `options_key` there), for this exercise. A new lift shows them, since the way it is logged has to be picked.
	var opts_open = not can_fold(i) or bool(e.get("opts", false))
	if not opts_open:
		var said = options_words(mode, pair_live, pon, both, pt_on)
		if said != str(MODE_WORDS.weight):
			var ol = Kit.clip(said, 12, Pal.MUTED, true)
			ol.set_meta("options_line", said)
			c.add(Kit.pad(ol, 6, 0, 4, 0))
	var modes = Kit.hbox(6)
	var keys = []
	for m in MODES:
		var k = Kit.choice(m[1], mode == m[0], _set_mode.bind(i, m[0]), Pal.LIFT, 12)
		k.tooltip_text = m[2]
		k.set_meta("mode_key", m[0])
		# (the tooltip and the text never change with the state, so the screen
		# finds the same key again after the rebuild and keeps it under the finger)
		if m[0] == "band":
			k.set_meta("band_chip", banded)
		keys.append(k)
	modes.add_child(Kit.choice_track(keys))
	var lr = LogWidgets.mini_chip(Sides.SHORT, both, _toggle_both.bind(i), Pal.LIFT, 8)
	lr.tooltip_text = "Reps are both sides added up (left + right)"
	lr.set_meta("both_chip", both)
	# (a hold has no reps to add up; the key stays in its place, switched off)
	lr.disabled = timed
	modes.add_child(Kit.vcenter(lr))
	var ptk = LogWidgets.mini_chip("PT", pt_on, _toggle_pt.bind(i), Pal.PT, 8)
	ptk.tooltip_text = "Physical therapy: counts toward the day's PT once the workout is saved"
	ptk.set_meta("pt_chip", pt_on)
	modes.add_child(Kit.vcenter(ptk))
	if opts_open:
		c.add(modes)
	else:
		modes.free()
	# How a name that is new to the log will be filed, said while it is typed:
	# the movement, and its variation as a tag (_refresh_filed).
	var filed = Kit.vbox(1)
	var filed_wrap = Kit.pad(filed, 6, 0, 4, 0)
	filed_wrap.visible = false
	c.add(filed_wrap)
	_filed.append(filed)
	if both and opts_open:
		# Said in words: a phone shows no tooltip.
		var hint = Kit.clip("%s · reps are both sides added up" % Sides.SHORT, 11, Pal.LIFT)
		hint.set_meta("both_hint", true)
		c.add(Kit.pad(hint, 6, 0, 4, 0))
	# A dumbbell lift: is the weight per dumbbell, two of them (Pairs)? A key and its words, on a line of its own that
	# is there for every dumbbell lift whatever the key says, so nothing moves when it is tapped.
	# (2026-11-30) A dumbbell lift switched to bodyweight, a band or a hold keeps the line, its key switched off: the line
	# going away moved the keys above it when the page was scrolled to its end.
	if opts_open and (pair_live or _pair_kept(e)):
		var pr = Kit.hbox(6)
		var pk = LogWidgets.mini_chip(Pairs.SHORT, pon, _toggle_pair.bind(i), Pal.LIFT, 8)
		pk.tooltip_text = "Weight is per dumbbell: the weight lifted counts both"
		pk.set_meta("pair_chip", pon)
		pk.disabled = not pair_live
		pr.add_child(Kit.vcenter(pk))
		var pw = Kit.clip(("Per dumbbell · weight moved counts both" if pon else "Weight as typed · counted once") if pair_live else "No weight in these sets", 11, Pal.LIFT if pon else Pal.MUTED)
		pw.set_meta("pair_hint", pon)
		pr.add_child(Kit.vcenter(pw))
		c.add(Kit.pad(pr, 6, 0, 4, 0))
	# Where a cable or machine lift is done (Stations, 2026-11-30): a key a gym, the one its name says lit; a tap makes
	# the exercise that gym's variation, with its own last time and aim. Only for cable and machine lifts, on a line of
	# its own that is there whatever is picked, so nothing moves when a key is tapped.
	if _station_shown(e):
		c.add(Kit.pad(_station_line(i), 6, 0, 4, 0))
	# (the first time at a gym: its weights are a guess from the same lift at the other gym, Stations.guess)
	if str(e.get("guess", "")) != "":
		var gl = Kit.clip("First time at %s: weights guessed from %s" % [_station_word(Stations.of_name(_save_name(e))), _station_word(str(e.guess))], 11, Pal.SECOND, true)
		gl.set_meta("guess_line", str(e.guess))
		c.add(Kit.pad(gl, 6, 0, 4, 0))
	# The PT key changed in this workout: what saving it will do, in words.
	var pt_words = _pt_words(e)
	if pt_words != "" and opts_open:
		var pth = Kit.clip(pt_words, 11, Pal.PT)
		pth.set_meta("pt_hint", true)
		c.add(Kit.pad(pth, 6, 0, 4, 0))

	# Last time, the best and the aim in one sunken box: two columns, LAST and AIM, with Fill at the end
	# (2026-11-27, "clean and crisp": they were three loose lines of different sizes).
	var ref_box = _ref_block(i, lp, best, banded, both)
	if ref_box != null:
		c.add(ref_box)
	# Records to try today (Challenges): a key each, lit once a set does it; a tap puts it in the next set.
	var opts = _try_options(i)
	if opts.is_empty():
		_try.append(null)
	else:
		var tr = Kit.hbox(6)
		# (2026-11-27 review: a 9 px caption) 12 px, bold.
		var cap = Kit.label("TRY", 12, Pal.ACCENT2, true)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.add_child(cap)
		var flow = Kit.flow(5)
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.set_meta("try_row", i)
		tr.add_child(flow)
		c.add(Kit.pad(tr, 6, 0, 4, 0))
		_try.append(flow)
	var note = App.lift_note(str(e.name)) if str(e.name).strip_edges() != "" else ""
	if note != "":
		var nb = Kit.link("Note: " + note, LogLiftMenu.open.bind(self, i), 12, Pal.ACCENT2)
		nb.clip_text = true
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nb.set_meta("lift_note", note)
		nb.tooltip_text = "Your note for %s (tap to change it)" % str(e.name).strip_edges()
		c.add(Kit.pad(nb, 6, 0, 4, 0))
	# Sets
	var slots = []
	var wsteps = []
	var label_name = str(e.name).strip_edges()
	if label_name == "":
		label_name = "Exercise %d" % (i + 1)
	var fill = _band_fill(e) if banded else ""
	# Column names over the rows, as a gym app's table has them (SetCaptions: SET, REPS, LB), over the first set
	# still open. Always there and one line tall, so nothing moves when a set is locked in.
	var caps = SetCaptions.new()
	c.add(caps)
	var cap_row = null
	for j in range(e.sets.size()):
		var sr = _set_row(i, j, lp, label_name, fill)
		c.add(sr.node)
		slots.append(sr.slot)
		wsteps.append(sr.ws)
		if cap_row == null and sr.get("rs") != null:
			cap_row = sr
	_badges.append(slots)
	_wsteps.append(wsteps)
	if cap_row != null:
		var w_name = ""
		if bool(e.get("timed", false)):
			w_name = "SEC"
		elif banded:
			w_name = "BAND"
		elif not e.bodyweight:
			w_name = wu.to_upper() + (" EACH" if _pair_shown(e) and _pair_n(e) > 1 else "")
		caps.setup([["SET", cap_row.get("tick")], ["REPS", cap_row.rs], [w_name, cap_row.ws if cap_row.ws != cap_row.rs else null]])

	# + Set · +1 rep · +step (every set), then the up / down keys.
	# (2026-11-27 review: the card's most used keys were 28 px chips, "+ Set" a small orange one) As the
	# mock-up: a big green "+ Set" and wooden keys for the bumps, sharing the row in equal widths. The row
	# is as wide as the card, so no key moves when another changes; the volume note is on the line under it.
	var acts = Kit.hbox(6)
	var add_btn = Kit.button("+ Set", "good", add_set.bind(i), "md")
	add_btn.tooltip_text = "Add a set (copies the last one)"
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(add_btn)
	var rep_btn = Kit.button("+1 rep", "secondary", bump_all.bind(i, "reps"), "sm")
	rep_btn.tooltip_text = "Add one rep to every set"
	rep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(rep_btn)
	var bump = null
	if timed:
		bump = Kit.button("+5 s", "secondary", bump_all.bind(i, "hold"), "sm")
		bump.tooltip_text = "Hold every set five seconds longer"
	elif banded:
		bump = Kit.button("+1 band", "secondary", bump_all.bind(i, "band"), "sm")
		# (the tooltip names the lift: after the rebuild the screen finds this
		# lift's key again and keeps it under the finger, UiScreen)
		bump.tooltip_text = "%s: every set one band heavier" % label_name
		bump.set_meta("band_bump", true)
	elif not e.bodyweight:
		bump = Kit.button("+%s %s" % [TTUtil.num_str(_step_for(e)), wu], "secondary", bump_all.bind(i, "weight"), "sm")
		bump.tooltip_text = "Add one weight step to every set"
	if bump != null:
		bump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		acts.add_child(bump)
	# Up and down in the workout's order: two lifts done in turn (a superset)
	# go next to each other, and there is no scrolling between them. With the
	# other keys, not at the row's right end: that is under the column of the
	# set rows' crosses, and this row slides there when the last set is taken
	# off, so a second tap meant for a cross would move the exercise.
	if exercises.size() > 1:
		acts.add_child(_move_key(i, true))
		acts.add_child(_move_key(i, false))
	c.add(Kit.pad(acts, 0, 2, 0, 0))
	# Under the keys: what goes on the bar (left) and the volume against last time (right).
	var foot = Kit.hbox(8)
	var pl = Kit.clip("", 11, Pal.MUTED)
	pl.set_meta("plates_line", "")
	pl.visible = false
	pl.size_flags_stretch_ratio = 3.0
	_plates.append(pl)
	foot.add_child(pl)
	var delta = Kit.vbox(0)
	delta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	delta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(delta)
	_deltas.append(delta)
	c.add(Kit.pad(foot, 6, 0, 4, 0))
	# The card's last key: lock the exercise in (2026-11-28). It folds the card into one green bar.
	if editing_id == null:
		c.add(Kit.pad(_lock_key(i), 0, 2, 0, 0))
	_refresh_exercise(i)
	_refresh_filed(i)
	return c


## Fold a known lift's keys (Weight / BW / Band / Hold, L+R, PT, the ×2 line) away (2026-12-17). Static so the
## walkthroughs written for the open cards can switch it off (tests/shots.gd).
static var fold_options: bool = true
const MODE_WORDS = {"weight": "Weight", "bw": "Bodyweight", "band": "Band", "hold": "Hold"}


## Can this exercise's keys be folded? A lift of the log, shown with its name as a title.
func can_fold(i: int) -> bool:
	if not fold_options or i < 0 or i >= exercises.size():
		return false
	return _named(i) and _last.has(Xp.normalize_exercise(str(exercises[i].name)))


## How a lift is logged, in a few words: "Weight", "Weight · per dumbbell ×2 · L+R reps · PT", "Band".
static func options_words(mode: String, pair_live: bool, pon: bool, both: bool, pt_on: bool) -> String:
	var bits = [str(MODE_WORDS.get(mode, "Weight"))]
	if pair_live:
		bits.append("per dumbbell ×2" if pon else "one dumbbell")
	if both:
		bits.append("%s reps" % Sides.SHORT)
	if pt_on:
		bits.append("PT")
	return " · ".join(PackedStringArray(bits))


## The same for exercise `i` as it stands (the More sheet's line).
func options_said(i: int) -> String:
	var e = exercises[i]
	var timed = bool(e.get("timed", false))
	var live = _pair_shown(e)
	return options_words(_mode_of(e), live, live and _pair_n(e) > 1, not timed and _both(e), _pt_on(e))


## Are exercise `i`'s keys showing on its card?
func options_open(i: int) -> bool:
	return not can_fold(i) or bool(exercises[i].get("opts", false))


## Show or fold an exercise's keys (draft field "opts": kept while the form is open, never saved with the workout).
func toggle_options(i: int) -> void:
	if i < 0 or i >= exercises.size():
		return
	if bool(exercises[i].get("opts", false)):
		exercises[i].erase("opts")
	else:
		exercises[i]["opts"] = true
	Sfx.tap()
	_changed(true)


## A day in a few letters for a caption: "today", "Tue" within the week, else "Dec 9".
func _short_day(day: String) -> String:
	var diff = Dates.days_between(day, App.today)
	if diff == 0:
		return "today"
	if diff >= 1 and diff < 7:
		return Dates.format_date(day, {"weekday": "short"})
	return Dates.format_date(day, {"month": "short", "day": "numeric"})


## One set's row (2026-12-03, out of _exercise_card, so a superset's rounds card builds the very same rows): the
## tick key with its number, reps, the weight / band / seconds, the badge slot, the cross; a set locked in is its
## green line. {"node", "slot" (the badge slot _refresh_exercise fills), "ws" (where a record bursts from)}.
func _set_row(i: int, j: int, lp, label_name: String, fill: String) -> Dictionary:
	var e = exercises[i]
	var s = e.sets[j]
	var timed = bool(e.get("timed", false))
	var banded = bool(e.get("band", false)) and not timed
	var is_goal = _goal_shown(i) and bool(s.get("goal", false))
	if bool(s.get("done", false)):
		# A set locked in (2026-11-28): a slim green line of the same height, read only; a tap unlocks it.
		var locked = _locked_row(i, j, label_name, is_goal)
		return {"node": locked.row, "slot": locked.slot, "ws": locked.row}
	var ref_set = _ref_set(lp, j)
	var row = Kit.hbox(3 if Kit.fingers else 4)
	# (the set set up for the goal: a gold wash and a star in its badge slot; every key of it works as usual)
	var row_bg = _set_bg(false, is_goal)
	row_bg.add_child(row)
	row.add_child(_tick_key(i, j, label_name))
	var reps_opts = {"placeholder": "–", "width": 32, "min": 0, "compact": true}
	if ref_set != null:
		reps_opts["base"] = int(ref_set.reps)
	var rs = Kit.stepper(s.reps, 1.0, Callable(), reps_opts)
	LogWidgets.slim_stepper(rs, "ex%d.s%d.reps" % [i, j]).tooltip_text = "%s reps for set %d" % [label_name, j + 1]
	rs.changed.connect(_on_set_text.bind(i, j, "reps"))
	row.add_child(rs)
	var ws = null
	if timed:
		# A hold: how many times, and the seconds each one is held.
		row.add_child(Kit.vcenter(Kit.label("×", 13, Pal.MUTED)))
		var h_opts = {"placeholder": "sec", "width": 44, "min": 0, "compact": true, "base": 30}
		if ref_set != null and int(ref_set.get("holdSec", 0)) > 0:
			h_opts["base"] = int(ref_set.holdSec)
		ws = Kit.stepper(str(s.get("hold", "")), 5.0, Callable(), h_opts)
		LogWidgets.slim_stepper(ws, "ex%d.s%d.hold" % [i, j]).tooltip_text = "%s: seconds held in set %d" % [label_name, j + 1]
		ws.changed.connect(_on_set_text.bind(i, j, "hold"))
		row.add_child(ws)
		row.add_child(Kit.vcenter(Kit.label("s", 11, Pal.MUTED)))
	elif banded:
		# A resistance band where the weight would be: lighter / the band /
		# heavier (BandPicker). A tap changes it in place (_on_band). (No "×"
		# on a phone: its keys take the room.)
		if not Kit.fingers:
			row.add_child(Kit.vcenter(Kit.label("×", 13, Pal.MUTED)))
		if str(s.get("band", "")).strip_edges() == "":
			s["band"] = fill
		var bp = BandPicker.new()
		bp.setup(str(s.band), "%s set %d" % [label_name, j + 1])
		bp.set_meta("band_of", "%d:%d" % [i, j])
		bp.changed.connect(_on_band.bind(i, j))
		ws = bp
		row.add_child(bp)
	elif not e.bodyweight:
		row.add_child(Kit.vcenter(Kit.label("×", 13, Pal.MUTED)))
		var w_opts = {"placeholder": wu, "width": 54, "snap": true, "min": 0, "compact": true}
		if ref_set != null and float(ref_set.weightKg) > 0.0:
			w_opts["base"] = TTUtil.jsround(Fmt.kg_to_unit(float(ref_set.weightKg), wu) * 100.0) / 100.0
		ws = Kit.stepper(s.weight, _step_for(e), Callable(), w_opts)
		LogWidgets.slim_stepper(ws, "ex%d.s%d.weight" % [i, j]).tooltip_text = "%s weight for set %d" % [label_name, j + 1]
		ws.changed.connect(_on_set_text.bind(i, j, "weight"))
		row.add_child(ws)
		# On a phone the keys take the room: the unit is in the chips below.
		if not Kit.fingers:
			row.add_child(Kit.vcenter(Kit.label(wu, 11, Pal.MUTED)))
	else:
		row.add_child(Kit.vcenter(Kit.label("reps", 11, Pal.MUTED)))
	var slot = Kit.hbox(3)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.alignment = BoxContainer.ALIGNMENT_BEGIN
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (in a clipping box that asks for no width: a long badge is cut, it never widens the row and so the
	# page; a phone's row has little room once its keys are finger-sized)
	var clipper = Control.new()
	clipper.clip_contents = true
	clipper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clipper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot.offset_left = 2
	clipper.add_child(slot)
	row.add_child(clipper)
	row.add_child(LogWidgets.quiet_icon("close", remove_set.bind(i, j), "Remove set %d" % (j + 1), 26, true))
	return {"node": row_bg, "slot": slot, "ws": ws if ws != null else rs, "rs": rs, "tick": row.get_child(0)}


## What a name typed here will be saved as when the workout is finished:
## {"name", "move", "variation", "kind", "closest", "pt"}, or null for an empty
## name, for a lift that is in the log already (it keeps its name) and where
## names are not filed (a session from the phone note). The same steps as
## App.absorb_pt, which does the filing.
func filed_as(typed: String):
	if not _files_names:
		return null
	var tag = Pt.untag(typed)
	var n = str(tag.name).strip_edges()
	if n == "" or _have.has(Xp.normalize_exercise(n)):
		return null
	var r = LiftNames.resolve(n, _own)
	r["pt"] = bool(tag.pt)
	return r


## "March, variation Band" / "High Knee March, no variation".
static func filed_words(r: Dictionary) -> String:
	if str(r.variation) == "":
		return "%s, no variation" % str(r.move)
	return "%s, variation %s" % [str(r.move), str(r.variation)]


## For a movement of the player's own typed without a variation: how to write one.
static func filed_tip(r: Dictionary) -> String:
	if str(r.variation) != "" or str(r.kind) != "new":
		return ""
	return "A variation goes after a dash: %s - banded" % str(r.move)


## The line under an exercise's name, for a name that is new to the log: what
## it will be saved as (the user, 2026-11-23: "I don't just type in March -
## banded right because it takes that as the full name and not the exercise
## plus the variation modifier?" It is filed as the movement March with the
## variation Band, but only when the workout is saved, and nothing said so).
func _refresh_filed(i: int) -> void:
	if i >= _filed.size() or i >= exercises.size() or not is_instance_valid(_filed[i]):
		return
	var slot = _filed[i]
	Kit.clear(slot)
	# (a settled name is the card's title already: the movement and its variation)
	var r = null if (i < _titled.size() and bool(_titled[i])) else filed_as(str(exercises[i].name))
	slot.get_parent().visible = r != null
	slot.set_meta("filed_as", str(r.name) if r != null else "")
	if r == null:
		return
	var line = Kit.hbox(6)
	var cap = Kit.label("SAVED AS", 9, Pal.MUTED, true)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(cap)
	var row = Kit.squeeze(6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(Kit.soft_name(str(r.move), 12, null, true, 200.0))
	if str(r.variation) != "":
		row.add_child(SessionView.variation_tag(str(r.variation), 10, true, str(r.move)))
	if bool(r.pt):
		row.add_child(Kit.vcenter(SessionView.pt_tag()))
	line.add_child(row)
	slot.add_child(line)
	var tip = filed_tip(r)
	slot.set_meta("filed_tip", tip != "")
	if tip != "":
		slot.add_child(Kit.para(tip, 11, Pal.MUTED))


## A key that moves an exercise one place up or down in the workout (the user,
## 2026-11-23: "Add a way to bump exercises up and down in order too, helps to
## decrease scrolling while super setting"). Its tooltip names the exercise:
## that is how the screen finds the key of the SAME exercise again after the
## move (UiScreen), so it stays under the finger and a second tap moves the
## same exercise once more. At the top (or the bottom) it is there, switched
## off, so nothing in the row changes place.
func _move_key(i: int, up: bool) -> Button:
	var nm = str(exercises[i].name).strip_edges()
	if nm == "":
		nm = "this exercise"
	var b = Kit.icon_button("arrow_up" if up else "arrow_down", move_exercise.bind(i, -1 if up else 1), "Move %s %s" % [nm, "up" if up else "down"], 28)
	b.disabled = (i == 0) if up else (i == exercises.size() - 1)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.set_meta("move_key", "up" if up else "down")
	b.set_meta("move_of", i)
	return b


func _ref_set(lp, j: int):
	if lp == null or lp.sets.is_empty():
		return null
	return lp.sets[j] if j < lp.sets.size() else lp.sets[lp.sets.size() - 1]


## Re-draw the live parts of one exercise card: trend badges and the volume line.
func _refresh_exercise(i: int) -> void:
	if i >= _badges.size() or i >= exercises.size():
		return
	var e = exercises[i]
	var key = Xp.normalize_exercise(e.name)
	var lp = _last.get(key)
	var best = _bests.get(key)
	var best_kg = float(best.weightKg) if best != null else 0.0
	var banded = bool(e.get("band", false)) and not bool(e.get("timed", false))
	var slots = _badges[i]
	var goal_on = _goal_shown(i)
	for j in range(mini(slots.size(), e.sets.size())):
		var slot = slots[j]
		if not is_instance_valid(slot):
			continue
		Kit.clear(slot)
		var s = e.sets[j]
		if goal_on and bool(s.get("goal", false)):
			# The set set up for the goal: a star first (the word too where there is room). Locked in, its line has
			# room for the words: "GOAL MET" when that set alone does it.
			var locked = bool(s.get("done", false))
			var met = locked and _set_meets_goal(i, j)
			var gt = LogWidgets.goal_tag(("GOAL MET" if met else "GOAL") if locked else ("" if Kit.fingers else "GOAL"), 10)
			gt.set_meta("goal_set", "%d:%d" % [i, j])
			gt.set_meta("goal_met", met)
			gt.tooltip_text = ("Set %d met your goal: %s" if met else "Set %d is set up for your goal: %s") % [j + 1, str(_goal_of(i).get("words", ""))]
			gt.mouse_filter = Control.MOUSE_FILTER_PASS
			slot.add_child(gt)
		var cur = {"reps": TTUtil.jsround(LogWidgets.num(s.reps)), "weightKg": 0.0 if (e.bodyweight or bool(e.get("timed", false)) or banded) else Fmt.unit_to_kg(LogWidgets.num(s.weight), wu)}
		var prev = null
		if lp != null and j < lp.sets.size():
			prev = lp.sets[j]
		var trend = null
		if banded:
			# A band: a heavier or lighter one than that set last time, else the reps.
			cur["band"] = str(s.get("band", ""))
			trend = LiftHistory.compare_band_set(cur, prev, lp != null, int(_band_best.get(key, 0)))
		else:
			trend = LiftHistory.compare_set(cur, prev, lp != null, best_kg)
		var badge = _trend_badge(trend)
		if badge != null:
			slot.add_child(badge)
		if trend != null and str(trend.kind) == "pr":
			_celebrate_pr(i, j)
	_refresh_plates(i)
	_refresh_try(i)
	_refresh_goal(i)
	var dslot = _deltas[i] if i < _deltas.size() else null
	if dslot == null or not is_instance_valid(dslot):
		return
	Kit.clear(dslot)
	var cur_sets = sets_from_draft(e, wu)
	if lp == null or cur_sets.is_empty():
		return
	# (weight per dumbbell, two of them: both count, now and last time; Pairs)
	var vol = LiftHistory.volume_kg(cur_sets) * _pair_n(e)
	var last_vol = LiftHistory.volume_kg(lp.sets) * _pair_n(e)
	var reps = 0
	for s in cur_sets:
		reps += int(s.reps)
	var last_reps = 0
	for s in lp.sets:
		last_reps += int(s.reps)
	var text = ""
	var good = false
	var tip = "Volume (reps × weight) compared with last time"
	var now_band = Bands.level(Bands.top(cur_sets))
	var last_band = Bands.level(Bands.top(lp.sets))
	var held = 0
	for s in cur_sets:
		held += int(s.reps) * int(s.get("holdSec", 0))
	var last_held = 0
	for s in lp.sets:
		last_held += int(s.reps) * int(s.get("holdSec", 0))
	if bool(e.get("timed", false)) and (held > 0 or last_held > 0):
		# A hold: the seconds held in all.
		if held > last_held:
			text = "▲ %d s held" % (held - last_held)
			good = true
		elif held == last_held:
			text = "= last hold"
		else:
			text = "%d s to match" % (last_held - held)
	elif banded and now_band > 0 and last_band > 0 and now_band != last_band:
		# A band: the heaviest one against last time's (the reps say the rest).
		tip = "Your heaviest band compared with last time"
		if now_band > last_band:
			text = "▲ %s" % SessionView.band_change(now_band - last_band).substr(1)
			good = true
		else:
			text = "lighter band"
	elif e.bodyweight or last_vol == 0.0:
		if reps > last_reps:
			text = "▲ %d reps" % (reps - last_reps)
			good = true
		elif reps == last_reps:
			text = "= last reps"
		else:
			text = "%d reps to match" % (last_reps - reps)
	elif absf(vol - last_vol) <= maxf(0.3, last_vol * 0.0005):
		text = "= last volume"
	elif vol > last_vol:
		text = "▲ %s volume" % _fmt_w(vol - last_vol)
		good = true
	else:
		text = "%s to match" % _fmt_w(last_vol - vol)
	# (as wide as its words: it shares its line with the plates, which give way)
	var note = Kit.label(text, 12, Pal.GOOD_DARK if good else Pal.MUTED, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.tooltip_text = tip
	note.mouse_filter = Control.MOUSE_FILTER_PASS
	dslot.add_child(note)


## A set just became a PR: gold sparks and the PR sound, once per set. Sets that
## are already a PR when the card is built (an edit, a copied set) stay quiet.
func _celebrate_pr(i: int, j: int) -> void:
	var k = "%d:%d" % [i, j]
	if _pr_done.has(k):
		return
	_pr_done[k] = true
	if _building or i >= _wsteps.size() or j >= _wsteps[i].size():
		return
	var at = _wsteps[i][j]
	if is_instance_valid(at):
		Kit.burst(at, Pal.ACCENT, 18)
		Sfx.pr()


func _trend_badge(trend):
	if trend == null:
		return null
	var t = null
	match str(trend.kind):
		"pr":
			t = LogWidgets.badge("PR!", Pal.ACCENT, 12)
			t.tooltip_text = "A heavier band than ever on this exercise" if bool(trend.get("band", false)) else "Heavier than you have ever lifted on this exercise"
		"band":
			# "+1 band" / "-2 bands" (on a phone without the plural: the row's room).
			var dl = int(trend.delta)
			var said = SessionView.band_change(dl)
			if Kit.fingers and absi(dl) > 1:
				said = said.trim_suffix("s")
			t = LogWidgets.badge(said, Pal.GOOD if dl > 0 else Pal.ACCENT2, 11)
			t.tooltip_text = "A heavier band than last time" if dl > 0 else "A lighter band than last time"
		"weight":
			if absf(Fmt.kg_to_unit(float(trend.deltaKg), wu)) < 0.05:
				return null
			# (2026-11-27 review: "+5.12" lb, a kilogram difference turned into pounds, did not match the weights
			# shown, 187 against 181.9) In pounds to a tenth, as they are shown; kilograms keep 1.25 steps.
			var more = "+" + LogWidgets.trim_num(Fmt.kg_to_unit(float(trend.deltaKg), wu), 2 if wu == "kg" else 1)
			t = LogWidgets.badge(more if Kit.fingers else more + " " + wu, Pal.GOOD, 11)
			t.tooltip_text = "Heavier than last time"
		"reps":
			t = LogWidgets.badge("+%d rep%s" % [int(trend.delta), "" if int(trend.delta) == 1 or Kit.fingers else "s"], Pal.GOOD, 11)
			t.tooltip_text = "More reps than last time"
		"extra":
			t = LogWidgets.badge("+set", Pal.GOOD, 11)
			t.tooltip_text = "An extra set compared with last time"
	return t


# ---------------------------------------------------------------------------
# The "add an exercise" card: search, your exercises first, weight step chip
# ---------------------------------------------------------------------------

## (2026-11-27 review: its title was a line of text inside the parchment, unlike the signed windows around
## it) A window with ADD EXERCISE on its sign; on the sign's note how many are in the workout (an exercise
## added goes in above, out of sight, and this count says so) and the weight step key.
func _picker_card() -> Card:
	var in_count = exercises.size()
	var note = Kit.hbox(6)
	var ht = Kit.label("%d in workout" % in_count, 12, Pal.TEXT, true)
	ht.set_meta("picker_count", in_count)
	ht.visible = in_count > 0
	note.add_child(Kit.vcenter(ht))
	var step_chip = LogWidgets.mini_chip("± %s %s" % [TTUtil.num_str(_step()), wu], false, cycle_step, null, 8)
	step_chip.tooltip_text = "Weight step: how much one tap of + or − changes a weight (tap to change)"
	note.add_child(Kit.vcenter(step_chip))
	var c = Kit.section("log_add", "ADD EXERCISE", "plus", Pal.LIFT, note, Callable(), 6, 10)

	var row = Kit.hbox(6)
	var search = Kit.input(query, "Search or new exercise")
	search.set_meta(LogWidgets.FKEY, "search")
	# (typed in on a phone: right under the typing bar, with what it finds under it; and the box the page
	# keeps in place when an exercise is added from it)
	search.set_meta("type_top", true)
	search.set_meta("anchor_id", "log_search")
	search.select_all_on_focus = false
	search.custom_minimum_size = Vector2(48, LogWidgets.ROW_H)
	search.tooltip_text = "Your exercises come first. Tapping one brings back everything you did last time."
	LogWidgets._slim_edit(search, 10)
	search.text_changed.connect(_on_query)
	search.text_submitted.connect(func(_t): add_from_search())
	row.add_child(search)
	# (a green key that says what it does; the words are the heading the sign has in pixel letters)
	_add_btn = Kit.button("Add exercise", "good", add_from_search, "sm", "plus")
	_add_btn.custom_minimum_size.y = LogWidgets.ROW_H
	_add_btn.disabled = Xp.normalize_exercise(query) == ""
	row.add_child(_add_btn)
	c.add(row)

	_chips = Kit.flow(5)
	c.add(_chips)
	_no_match = Kit.para("", 11, Pal.MUTED)
	c.add(_no_match)
	# The same muscles as this workout (Prep.area_lifts): a key a lift, so a bench press on a push day is one
	# tap, not typed (the user, 2026-11-27).
	_area = Kit.vbox(4)
	_area.set_meta("area_box", true)
	c.add(_area)
	_fill_chips()
	return c


## The lifts that work the same muscles as the workout (its lifts', and the day's kind when it is today's):
## the player's own first, then the library's staples. Hidden while a search is typed.
func _fill_area() -> void:
	if _area == null or not is_instance_valid(_area):
		return
	Kit.clear(_area)
	if Xp.normalize_exercise(query) != "":
		return
	var f = _form()
	var kind = str(App.plan().get("kind", "")) if (f != null and str(f.date) == App.today) else ""
	var names = exercises.map(func(e): return str(e.name))
	# The lifts of today's kind of day the player does (PrepGuess.usual, 2026-12-16), first.
	var usual = App.usual_lifts(App.today, names + _shown_names, 6) if kind != "" else []
	if not usual.is_empty():
		var ucap = Kit.clip(("YOUR %s LIFTS" % App.kind_name_on(App.today)).to_upper(), 11, Pal.MUTED, true)
		ucap.set_meta("area_usual", usual.size())
		_area.add_child(ucap)
		var uflow = Kit.flow(5)
		for un in usual:
			var uk = Xp.normalize_exercise(str(un))
			var uchip = _ex_chip({"key": uk, "name": str(un), "last": _last.get(uk)})
			uchip.set_meta("area_lift", str(un))
			uflow.add_child(uchip)
		_area.add_child(uflow)
	var parts = Prep.area_parts(names.filter(func(n): return str(n).strip_edges() != ""), kind)
	# (not the keys the list above already shows)
	var list = Prep.area_lifts(parts, App.sessions(), names + _shown_names + usual, App.pt(), 8 if usual.is_empty() else 6)
	if list.is_empty():
		return
	# (11 px, cut off with "…" rather than widen the card when the day has many muscles)
	var cap = Kit.clip("SAME MUSCLES · " + ", ".join(PackedStringArray(parts.map(func(p): return LiftLibrary.part_name(str(p)).to_lower()))).to_upper(), 11, Pal.MUTED, true)
	cap.set_meta("area_caption", parts.size())
	_area.add_child(cap)
	var flow = Kit.flow(5)
	for e in list:
		var k = Xp.normalize_exercise(str(e.name))
		var chip = _ex_chip({"key": k, "name": str(e.name), "last": _last.get(k)})
		chip.set_meta("area_lift", str(e.name))
		flow.add_child(chip)
	_area.add_child(flow)


func _suggestions_have_history() -> bool:
	for s in _suggestions:
		if s.get("last") != null:
			return true
	return false


func _fill_chips() -> void:
	if _chips == null or not is_instance_valid(_chips):
		return
	Kit.clear(_chips)
	var in_form = {}
	for e in exercises:
		in_form[Xp.normalize_exercise(e.name)] = true
	var q = Xp.normalize_exercise(query)
	var shown = []
	var limit = 12 if q != "" or show_all_chips else CHIPS_COLLAPSED
	var more_left = false
	if q != "":
		# Every typed word in the name, at the start of a word, inside one or one typo away: "bay curl",
		# "baysian". Your own lifts first, then every movement and variation of the lift library
		# (2026-11-27: a lift never done, a Bayesian curl, could not be found by its name).
		var by_key = {}
		var mine = []
		for s in _suggestions:
			if not in_form.has(s.key):
				by_key[s.key] = s
				if s.get("last") != null or int(s.get("count", 0)) > 0:
					mine.append(str(s.name))
		# (2026-12-15) The player's own lifts as they are; anything else once per MOVEMENT, whose key opens the three
		# dials (variation, equipment, brand): "Seated Row", then machine or cable, then whose. It was a key for every
		# variation of the library, "30 combinations for every exercise".
		var moves_seen = {}
		for nm in LiftLibrary.search(query, mine, limit * 3 + in_form.size()):
			var k = Xp.normalize_exercise(nm)
			if in_form.has(k) or shown.size() >= limit:
				continue
			if by_key.has(k) and (by_key[k].get("last") != null or int(by_key[k].get("count", 0)) > 0):
				shown.append(by_key[k])
				continue
			var mv = str(LiftSpec.of(nm).move)
			var mk = Xp.normalize_exercise(mv)
			if moves_seen.has(mk):
				continue
			moves_seen[mk] = true
			shown.append({"key": "move:" + mk, "name": mv, "count": 0, "move": true})
	else:
		for s in _suggestions:
			if in_form.has(s.key):
				continue
			if shown.size() >= limit:
				more_left = true
				break
			shown.append(s)
	_shown_names = shown.map(func(x): return str(x.name))
	for s in shown:
		_chips.add_child(_move_chip(str(s.name)) if bool(s.get("move", false)) else _ex_chip(s))
	if q == "" and (more_left or show_all_chips):
		var more = LogWidgets.mini_chip("Less" if show_all_chips else "More…", false, _toggle_more_chips)
		more.tooltip_text = "Show fewer exercises" if show_all_chips else "Show more exercises"
		_chips.add_child(more)
	if is_instance_valid(_no_match):
		# A new exercise: how Add will file it (the movement, and its variation).
		var said = ""
		var filing = filed_as(query) if (q != "" and shown.is_empty()) else null
		if filing != null:
			var tip = filed_tip(filing)
			said = "New exercise: tap Add. It is saved as %s.%s" % [filed_words(filing), (" %s." % tip) if tip != "" else ""]
		elif q != "" and shown.is_empty():
			said = "New exercise: tap Add"
		_no_match.text = said
		_no_match.visible = said != ""
		_no_match.set_meta("filed_as", str(filing.name) if filing != null else "")
	if is_instance_valid(_add_btn):
		_add_btn.disabled = q == ""
	_fill_area()


## A movement's key in the search (2026-12-15): its name and a dial mark; a tap opens the three dials on the way the
## player did it last (at the day's gym when they did it there), else the library's usual, and adds what is picked.
func _move_chip(mv: String) -> Button:
	var h = Kit.hbox(5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var nm = Kit.clip_fit(mv, 12, Pal.TEXT, true, CHIP_MOVE_W)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nm)
	var pick = Kit.label("▾ pick", 11, Pal.LIFT, true)
	pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pick)
	var b = LogWidgets.key(mv, Pal.PANEL2, h, open_move.bind(mv), 9, 4, 1, Pal.LINE)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.tooltip_text = "%s: pick the variation, equipment and brand" % mv
	b.set_meta("move_chip", mv)
	return b


## The dials for a movement, to add it.
func open_move(mv: String) -> void:
	LiftDial.open(start_name(mv, App.day_gym(_day())), func(n):
		add_exercise(n, true, true), {"gym": App.day_gym(_day()), "word": "Add to workout"})


## Where the dials start for a movement: the player's latest way of it (at `gym` when they did it there, else made fit
## for the gym), else the library's usual.
static func start_name(mv: String, gym) -> String:
	var mk = Xp.normalize_exercise(mv)
	var ss = App.sessions().duplicate()
	ss.sort_custom(func(a, b): return str(a.date) > str(b.date))
	var latest = ""
	for s in ss:
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			if Xp.normalize_exercise(str(LiftSpec.of(n).move)) != mk:
				continue
			if latest == "":
				latest = n
			if gym == null or Gyms.here(n, gym) == n:
				return n
	if latest != "":
		var h = Gyms.here(latest, gym) if gym != null else latest
		return h if h != "" else latest
	var e = LiftNames.movement(mv)
	if e != null and str(e.get("usual", "")) != "":
		return LiftNames.join(str(e.name), str(e.usual))
	return mv


## One tappable exercise key: "Bench Press  Barbell  85×5" (the movement, its
## variation quieter, the last top set; your own ones have a lift-coloured edge).
func _ex_chip(s: Dictionary) -> Button:
	var lp = s.get("last")
	var h = Kit.hbox(5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var sp = LiftNames.split(str(s.name))
	# The movement and the variation are cut off with "…" past a width: a key
	# with a long variation ("Single arm incline home cable") was wider than
	# the card, and one key too wide widens the whole page.
	var nm = Kit.clip_fit(str(sp.move), 12, Pal.TEXT, true, CHIP_MOVE_W)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nm)
	if str(sp.variation) != "":
		var vl = Kit.clip_fit(str(sp.variation), 11, Pal.MUTED, false, CHIP_VARIATION_W)
		vl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(vl)
	if lp != null:
		var top = LiftHistory.top_set_label(lp.sets, func(kg): return Fmt.kg_to_unit(float(kg), wu))
		if top != "":
			var tl = Kit.label(top, 11, Pal.ACCENT, true)
			tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(tl)
	var b = LogWidgets.key(str(s.name), Pal.PANEL2, h, add_exercise.bind(str(s.name)), 9, 4, 1, Pal.LIFT if lp != null else Pal.LINE)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.tooltip_text = str(s.name)
	if lp != null:
		b.tooltip_text = "%s\nLast top set: %s" % [str(s.name), LiftHistory.top_set_label(lp.sets, func(kg): return Fmt.kg_to_unit(float(kg), wu))]
	return b


# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _form():
	return _form_ref.get_ref() if _form_ref != null else null


func _set_focus_after(fkey: String) -> void:
	var f = _form()
	if f != null and is_instance_valid(f.screen):
		f.screen.focus_key = fkey


func _changed(rebuild_all: bool) -> void:
	var f = _form()
	if f != null:
		f.on_draft_changed(rebuild_all)


func add_exercise(ex_name: String, from_search: bool = false, exact: bool = false) -> void:
	# (at the day's gym, a cable or machine lift is that gym's: Gyms.here; not one picked on the dials, which is the
	# player's own pick: a gym of Hammer Strength machines may still have an LF one)
	var gym = App.day_gym(_day())
	if gym != null and not exact:
		var here = Gyms.here(ex_name.strip_edges(), gym)
		if here != "":
			ex_name = here
	var key = Xp.normalize_exercise(ex_name)
	if key == "":
		return
	Sfx.tick()
	var lp = _last.get(key)
	# A lift with a goal in the day's prep comes with it (its goal set too), however it is added; out of the
	# prep's superset, since it goes in at the end.
	var pd = _prepped_draft(ex_name)
	if pd != null and not _goal_in(pd).is_empty():
		pd.erase("ss")
		exercises.append(pd)
	elif lp != null:
		exercises.append(draft_from_sets(str(lp.name), lp.sets, wu))
	else:
		exercises.append(_guessed(ex_name))
	query = ""
	var i = exercises.size() - 1
	if lp == null:
		_set_focus_after("ex%d.s0.reps" % i)
	elif from_search:
		_set_focus_after("search")
	# The new card goes in above the search: the search (and its list) stays where it was, so the next one is
	# picked without looking for it again (the key that was tapped is gone, and the page had nothing to hold).
	var f = _form()
	if f != null and is_instance_valid(f.screen):
		f.screen.hold_anchor_id = "log_search"
	_changed(true)


## A key of "From today's plan" (LogPlanCard): the lift goes into the workout
## with last time's sets, marked planned until it is touched, and comes out
## again at a second tap while it still is. One that has the player's own
## numbers is not taken out by a tap here: its card has the cross for that.
## Several lifts of today's workout at once (LogPlanCard's "Add all"): each with its prepped sets, else last
## time's, marked planned; one already in the workout is left alone.
func add_planned(names: Array) -> void:
	var have = exercises.map(func(e): return Xp.normalize_exercise(str(e.name)))
	var added = 0
	for n in names:
		var key = Xp.normalize_exercise(str(n))
		if key == "" or have.has(key):
			continue
		var one = _prepped_draft(str(n))
		if one == null:
			var lp = _last.get(key)
			one = draft_from_sets(str(lp.name), lp.sets, wu) if lp != null else _blank(str(n))
		one["planned"] = true
		exercises.append(one)
		have.append(key)
		added += 1
	if added > 0:
		Sfx.pop()
		_changed(true)


func plan_toggle(ex_name: String) -> void:
	var key = Xp.normalize_exercise(ex_name)
	if key == "":
		return
	for i in range(exercises.size()):
		if Xp.normalize_exercise(str(exercises[i].name)) != key:
			continue
		if bool(exercises[i].get("planned", false)):
			Sfx.unpop()
			exercises.remove_at(i)
			_changed(true)
		else:
			Sfx.tick()
			App.toast("%s has your sets. Take it out with the cross on its card." % Missions.short_name(ex_name), "info", "lift")
		return
	Sfx.pop()
	var one = _prepped_draft(ex_name)
	if one == null:
		var lp = _last.get(key)
		one = draft_from_sets(str(lp.name), lp.sets, wu) if lp != null else _blank(ex_name)
	one["planned"] = true
	exercises.append(one)
	_changed(true)


func add_from_search() -> void:
	var q = Xp.normalize_exercise(query)
	if q == "":
		return
	var nm = query
	for s in _suggestions:
		if s.key == q:
			nm = str(s.name)
	add_exercise(nm, true)


func apply_template(t: Dictionary) -> void:
	Sfx.tap()
	# Same line-up, but each exercise starts from its most recent numbers.
	exercises = []
	for e in t.exercises:
		if not _has_reps(e.sets):
			continue
		var lp = _last.get(Xp.normalize_exercise(e.name))
		exercises.append(draft_from_sets(str(e.name).strip_edges(), lp.sets if lp != null else e.sets, wu))
	_changed(true)


func add_set(i: int) -> void:
	Sfx.pop()
	Sfx.buzz(1)
	_touched(i)
	var sets = exercises[i].sets
	var copy = sets[sets.size() - 1].duplicate() if not sets.is_empty() else {"reps": "", "weight": ""}
	# (a copy of the goal set is a set like any other: one set is set up for the goal; and a copy of a set
	# locked in is a set still to do)
	copy.erase("goal")
	copy.erase("done")
	sets.append(copy)
	_changed(true)


func remove_set(i: int, j: int) -> void:
	Sfx.unpop()
	_touched(i)
	exercises[i].sets.remove_at(j)
	_changed(true)


## Move an exercise one place up (-1) or down (+1) in the workout. Its sets,
## and whether it is still as the plan filled it in, go with it.
func move_exercise(i: int, d: int) -> void:
	var j = i + d
	if i < 0 or j < 0 or i >= exercises.size() or j >= exercises.size():
		return
	Sfx.tick()
	var e = exercises[i]
	exercises[i] = exercises[j]
	exercises[j] = e
	# The sets that already celebrated a record go with their exercise.
	var done = {}
	for k in _pr_done:
		var parts = str(k).split(":")
		var a = int(parts[0])
		if a == i:
			a = j
		elif a == j:
			a = i
		done["%d:%s" % [a, parts[1]]] = true
	_pr_done = done
	# And so does the typing cursor.
	var f = _form()
	if f != null and is_instance_valid(f.screen) and f.screen.is_inside_tree():
		var own = f.screen.get_viewport().gui_get_focus_owner()
		if own != null and own.has_meta(LogWidgets.FKEY):
			var fk = str(own.get_meta(LogWidgets.FKEY))
			for pair in [[i, j], [j, i]]:
				var head = "ex%d." % int(pair[0])
				if fk.begins_with(head):
					f.screen.focus_key = "ex%d." % int(pair[1]) + fk.substr(head.length())
					break
	_changed(true)


func remove_exercise(i: int) -> void:
	Sfx.unpop()
	# (a lift the game put in, taken out untouched: it counts against suggesting it, PrepGuess)
	if i >= 0 and i < exercises.size() and bool(exercises[i].get("planned", false)) and editing_id == null and Prep.of(App.settings(), _day()) == null:
		App.note_prep_drop(str(exercises[i].name), _day())
	exercises.remove_at(i)
	_changed(true)


func bump_all(i: int, field: String) -> void:
	# (the sets locked in stay as they were done; only the sets still to do move)
	if not exercises[i].sets.any(func(x): return not bool(x.get("done", false))):
		Sfx.error()
		App.toast("Every set is locked in. Tap one to change it.", "info", "lock")
		return
	if field == "band":
		# Every set one band heavier; at the heaviest band already, nothing moves.
		var any = false
		for s in exercises[i].sets:
			if bool(s.get("done", false)):
				continue
			var was = str(s.get("band", "")).strip_edges()
			if was == "":
				was = _band_fill(exercises[i])
			s["band"] = Bands.step(was, 1)
			if s.band != was:
				any = true
		if not any:
			Sfx.error()
			return
		Sfx.step(1)
		_touched(i)
		_changed(true)
		return
	Sfx.tick()
	_touched(i)
	for s in exercises[i].sets:
		if bool(s.get("done", false)):
			continue
		if field == "reps":
			s.reps = TTUtil.num_str(LogWidgets.num(s.reps) + 1.0)
		elif field == "hold":
			s["hold"] = TTUtil.num_str(LogWidgets.num(s.get("hold", "")) + 5.0)
		else:
			s.weight = LogWidgets.trim_num(LiftHistory.step_value(LogWidgets.num(s.weight), _step_for(exercises[i]), 1))
	_changed(true)


func _toggle_more_chips() -> void:
	Sfx.tick()
	show_all_chips = not show_all_chips
	_fill_chips()


func cycle_step() -> void:
	var opts = TT.WEIGHT_STEPS[wu]
	var cur = _step()
	var idx = 0
	for k in range(opts.size()):
		if is_equal_approx(float(opts[k]), cur):
			idx = k
	App.update_settings({"weightStep": opts[(idx + 1) % opts.size()]})
	Sfx.tick()
	_changed(true)


func _toggle_bw(i: int) -> void:
	_set_mode(i, "bw")


## A hold (a stretch): seconds where the weight would be.
func _toggle_timed(i: int) -> void:
	_set_mode(i, "hold")


## A resistance band where the weight would be (Bands), or back to a weight.
func _toggle_band(i: int) -> void:
	_set_mode(i, "band")


## A set's band was changed on its picker: in place, nothing is rebuilt (the
## picker has already redrawn itself), as a number typed into a set.
func _on_band(id: String, i: int, j: int) -> void:
	if i >= exercises.size() or j >= exercises[i].sets.size():
		return
	exercises[i].sets[j]["band"] = str(id)
	if bool(exercises[i].get("planned", false)):
		_touched(i)
		_paint_edge(i)
	_refresh_exercise(i)
	_changed(false)


## What goes beside the reps: [mode, the key's text, its tooltip], in the track's order.
const MODES = [
	["weight", "Weight", "A weight on the bar, the dumbbells or the stack"],
	["bw", "BW", "Bodyweight exercise (no weight)"],
	["band", "Band", "Done with a resistance band: a band instead of a weight"],
	["hold", "Hold", "A stretch or a hold: seconds instead of weight"],
]


static func _mode_of(e: Dictionary) -> String:
	if bool(e.get("timed", false)):
		return "hold"
	if bool(e.get("band", false)):
		return "band"
	if bool(e.get("bodyweight", false)):
		return "bw"
	return "weight"


## A key of the track: that is what goes beside the reps now. The key that is
## on, tapped again, goes back to a weight (as BW and Hold always did). Into a
## band: every set gets the band this lift was done with last time, else the
## one its name says, else the one used last on any lift, else Bands.DEFAULT
## (_band_fill).
func _set_mode(i: int, m: String) -> void:
	if i >= exercises.size():
		return
	var e = exercises[i]
	var was = _mode_of(e)
	if m == was:
		if m == "weight":
			return
		m = "weight"
	Sfx.tick()
	_touched(i)
	e["bodyweight"] = m == "bw"
	e["timed"] = m == "hold"
	if m == "band":
		e["band"] = true
		var fill = _band_fill(e)
		for s in e.sets:
			s["band"] = fill
	else:
		e.erase("band")
	_changed(true)


## Is this exercise a physical therapy one: what the PT key says once it was
## touched in this workout, else "(PT)" typed in front of its name, else the
## lift's mark (Pt). Saved by App.absorb_pt (session_exercises passes it on).
func _pt_on(e: Dictionary) -> bool:
	if e.get("pt") is bool:
		return bool(e.pt)
	var tag = Pt.untag(str(e.get("name", "")))
	return bool(tag.pt) or Pt.is_pt(App.pt(), str(tag.name).strip_edges())


## What saving will do about PT, when the key says something the lift is not yet:
## "" when it says what the lift already is.
func _pt_words(e: Dictionary) -> String:
	if not (e.get("pt") is bool):
		return ""
	var tag = Pt.untag(str(e.get("name", "")))
	var was = Pt.is_pt(App.pt(), str(tag.name).strip_edges())
	if bool(e.pt) and not was:
		return "PT · saved as physical therapy: counts toward today's PT"
	if not bool(e.pt) and was:
		return "Not PT · no longer physical therapy once saved"
	return ""


## The PT key: this exercise is physical therapy, or is not.
func _toggle_pt(i: int) -> void:
	if i >= exercises.size():
		return
	Sfx.tick()
	exercises[i]["pt"] = not _pt_on(exercises[i])
	_changed(true)


## Are this exercise's reps both sides added up: what the "L+R" key says once
## it was touched in this workout, else what is known of the lift (Sides).
func _both(e: Dictionary) -> bool:
	if e.has("both"):
		return bool(e.both)
	return Sides.both(App.settings(), str(e.get("name", "")).strip_edges())


## A dumbbell lift: 2 when its weight is per dumbbell, two of them (the ×2 key once touched in this workout, else
## what is known of the lift: Pairs), else 1.
func _pair_n(e: Dictionary) -> int:
	if e.get(Pairs.KEY) is bool:
		return 2 if bool(e[Pairs.KEY]) else 1
	var nm = _save_name(e)
	var st = App.settings()
	if e.get("both") is bool:
		# (the L+R key of this workout, stored before the ×2 mark when it is saved: App.absorb_pt)
		st = st.duplicate()
		st[Sides.KEY] = Sides.with_mark(App.settings(), nm, bool(e.both))
	return Pairs.n(st, nm)


## The name this exercise will be saved under (App.absorb_pt): a name new to the log as it will be filed ("db bench"
## is Bench Press - Dumbbell), "(PT)" taken off.
func _save_name(e: Dictionary) -> String:
	var nm = str(e.get("name", "")).strip_edges()
	var r = filed_as(nm)
	return str(r.name) if r != null else str(Pt.untag(nm).name).strip_edges()


## Is the ×2 line shown: a dumbbell lift (by the name it will be saved under), or one counted twice already.
func _pair_shown(e: Dictionary) -> bool:
	var nm = str(e.get("name", "")).strip_edges()
	if nm == "" or bool(e.get("bodyweight", false)) or bool(e.get("timed", false)) or bool(e.get("band", false)):
		return false
	var sn = _save_name(e)
	return Pairs.is_dumbbell(sn) or e.get(Pairs.KEY) is bool or Pairs.on(App.settings(), sn)


## Is the ×2 line kept, switched off, for a dumbbell lift whose sets carry no weight now (bodyweight, a band, a hold).
func _pair_kept(e: Dictionary) -> bool:
	var nm = str(e.get("name", "")).strip_edges()
	return nm != "" and Pairs.is_dumbbell(_save_name(e))


## Weight per dumbbell (two of them) or as typed. It goes with the workout: stored for the lift when it is saved.
func _toggle_pair(i: int) -> void:
	if i >= exercises.size():
		return
	Sfx.tick()
	exercises[i][Pairs.KEY] = not (_pair_n(exercises[i]) > 1)
	_changed(true)


## A single arm or single leg lift typed as one number for both sides, or not.
## It goes with the workout: stored for the lift when the workout is saved.
func _toggle_both(i: int) -> void:
	if i >= exercises.size():
		return
	Sfx.tick()
	exercises[i]["both"] = not _both(exercises[i])
	_changed(true)


func _on_set_text(text: String, i: int, j: int, field: String) -> void:
	if i >= exercises.size() or j >= exercises[i].sets.size():
		return
	exercises[i].sets[j][field] = text
	if bool(exercises[i].get("planned", false)):
		# The first touch of a planned exercise: it is this workout's now. Its
		# edge (its plate's ring) lights up in place (a rebuild would take the keyboard away).
		_touched(i)
		_paint_edge(i)
	_refresh_exercise(i)
	_changed(false)


func _on_name_typed(text: String, i: int) -> void:
	if i < exercises.size():
		exercises[i].name = text
		_refresh_filed(i)
		_changed(false)


## Left the name box: a known exercise typed into a still-empty card brings up last time's sets.
func _on_name_done(i: int) -> void:
	if _building or i >= exercises.size():
		return
	var e = exercises[i]
	var renamed = bool(e.get("_rename", false))
	e.erase("_rename")
	var lp = _last.get(Xp.normalize_exercise(e.name))
	var pristine = true
	for s in e.sets:
		if str(s.reps) != "" or str(s.weight) != "" or str(s.get("hold", "")) != "":
			pristine = false
	if lp != null and pristine:
		exercises[i] = draft_from_sets(str(e.name).strip_edges(), lp.sets, wu)
		_changed(true)
	elif renamed or (i < _built_names.size() and str(e.name).strip_edges() != _built_names[i]):
		_changed(true)


func _on_query(text: String) -> void:
	query = text
	_fill_chips()


# ---------------------------------------------------------------------------
# Ticking sets off, the aim, plates, supersets, swapping, how hard (2026-11-27)
# ---------------------------------------------------------------------------

func label_name_of(i: int) -> String:
	var nm = str(exercises[i].name).strip_edges() if i < exercises.size() else ""
	return nm if nm != "" else "Exercise %d" % (i + 1)


## The card's edge: quiet while as the plan filled it in, green once every set with reps is ticked, else the
## colour of the muscle it works.
func _edge_color(i: int) -> Color:
	var e = exercises[i]
	if bool(e.get("planned", false)):
		return Pal.LINE
	if all_ticked(i):
		return Pal.GOOD
	var part = str(Missions.part_of(str(e.name)))
	return JourneyLifts.part_color(part) if part != "" else Pal.LIFT


func all_ticked(i: int) -> bool:
	var any = false
	for s in exercises[i].sets:
		if LogWidgets.num(s.reps) > 0.0:
			if not bool(s.get("done", false)):
				return false
			any = true
	return any


## The tick at the start of a set's row: its number in an empty box, a green tick once done (Kit.tick_box).
## Its tooltip names the lift and the set and never changes, so the screen keeps it under the finger.
func _tick_key(i: int, j: int, label_name: String) -> Button:
	var done = bool(exercises[i].sets[j].get("done", false))
	var b = Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# (no margins of the theme's: exactly as wide as its box, which sits where the locked line's tick does)
	var none = StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, none)
	b.tooltip_text = "%s: set %d done" % [label_name, j + 1]
	b.set_meta("set_tick", "%d:%d" % [i, j])
	b.set_meta("set_done", done)
	# (the same name as the set's locked line, and as tall as the row like the line: a tap that locks the set
	# leaves the line where the key was, and a tap on the line leaves this key there; UiScreen)
	b.set_meta("anchor_id", _set_anchor(i, j))
	# (at finger sizes Kit.tick_box adds 4: the row has no room for more than the number had)
	var box = Kit.tick_box(done, 18 if Kit.fingers else 20)
	if not done:
		# A set still to do: its number in dark ink on a tan key, the mock-up's set key. (2026-11-27 review:
		# a 14 px pixel digit in a 20 px box lost its top and bottom rows under the rim, pale on white)
		var tc = PixBox.block_colors("tan")
		box.add_theme_stylebox_override("panel", PixBox.nine([tc[0], PixBox.bev(tc[1], tc[2])], tc[3], {"cut": 0, "pad_h": 0, "pad_v": 0}))
		var num = Kit.label(str(j + 1), 13, Pal.INK, true)
		num.add_theme_constant_override("line_spacing", 0)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.get_child(0).add_child(num)
	var mid = CenterContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.add_child(box)
	b.custom_minimum_size = box.custom_minimum_size
	b.size_flags_vertical = Control.SIZE_FILL
	b.add_child(mid)
	b.pressed.connect(toggle_set_done.bind(i, j))
	return b


## The name a set's tick key and its locked line share (UiScreen finds the one by the other after a rebuild).
func _set_anchor(i: int, j: int) -> String:
	var k = Xp.normalize_exercise(str(exercises[i].name)) if i < exercises.size() else ""
	return "set:%s:%d" % [k if k != "" else "#%d" % i, j]


## Tick a set off (or take the tick back). An empty set is filled in from last time first; a set with no
## reps and nothing to fill it from cannot be ticked. In a superset, says which set is next.
func toggle_set_done(i: int, j: int) -> void:
	if i >= exercises.size() or j >= exercises[i].sets.size():
		return
	var e = exercises[i]
	var s = e.sets[j]
	if bool(s.get("done", false)):
		s.erase("done")
		Sfx.unpop()
		_changed(true)
		return
	if LogWidgets.num(s.reps) <= 0.0:
		var ref = _ref_set(_last.get(Xp.normalize_exercise(str(e.name))), j)
		if ref == null or int(ref.reps) <= 0:
			Sfx.error()
			App.toast("Put in the reps first, then tick it", "info", "lift")
			return
		s.reps = str(int(ref.reps))
		if not e.bodyweight and not bool(e.get("timed", false)) and not bool(e.get("band", false)) and str(s.weight).strip_edges() == "" and float(ref.get("weightKg", 0)) > 0.0:
			s.weight = LogWidgets.trim_num(Fmt.kg_to_unit(float(ref.weightKg), wu))
	var goal_was = _goal_met(i)
	s["done"] = true
	_touched(i)
	if started <= 0.0:
		started = Time.get_unix_time_from_system()
	Sfx.pop()
	Sfx.buzz(1)
	var nxt = _superset_next(i)
	if _goal_shown(i) and not goal_was and _goal_met(i):
		# The tick that meets the mission: the record's fanfare, and the banner (green now) bursts once rebuilt.
		var g = _goal_of(i)
		_goal_cheer[_goal_key(i)] = true
		Sfx.pr()
		Sfx.buzz(2)
		App.toast("Mission done: %s, %s!%s" % [str(g.get("title", "")), str(g.get("words", "")), (" " + nxt) if nxt != "" else ""], "good", "trophy")
	elif nxt != "":
		App.toast(nxt, "info", "repeat")
	elif all_ticked(i):
		# (the card's "Lock in" key has just turned green: say where it is)
		App.toast(("%s: every set done. Lock it in at the foot of its card." if editing_id == null else "%s: every set done") % Missions.short_name(label_name_of(i)), "good", "lock" if editing_id == null else "check")
	_changed(true)


## In a superset: "Next: Lateral Raise, set 2", the next lift of the pair with a set still to do. Not when the
## superset is shown as rounds: the next set is the next row there (2026-12-03).
func _superset_next(i: int) -> String:
	var g = exercises[i].get("ss")
	if g == null or _in_rounds(i):
		return ""
	var n = exercises.size()
	for step in range(1, n):
		var k = (i + step) % n
		if exercises[k].get("ss") != g or bool(exercises[k].get("closed", false)):
			continue
		for j in range(exercises[k].sets.size()):
			if not bool(exercises[k].sets[j].get("done", false)):
				return "Next: %s, set %d" % [Missions.short_name(label_name_of(k)), j + 1]
	return ""


## Sets with reps that are not ticked, in exercises where something IS ticked (the player is ticking as
## they go: an unticked set there may not have been done).
func unticked_count() -> int:
	var n = 0
	for e in exercises:
		# (a card locked in counts as all its sets done)
		if bool(e.get("closed", false)) or not e.sets.any(func(x): return bool(x.get("done", false))):
			continue
		for x in e.sets:
			if LogWidgets.num(x.reps) > 0.0 and not bool(x.get("done", false)):
				n += 1
	return n


func drop_unticked() -> void:
	for e in exercises:
		if bool(e.get("closed", false)) or not e.sets.any(func(x): return bool(x.get("done", false))):
			continue
		e.sets = e.sets.filter(func(x): return bool(x.get("done", false)) or LogWidgets.num(x.reps) <= 0.0)


## What to aim for on this exercise: the day's plan's aim when it is planned today (App.aim_for), else one
## more step past last time. {"cap", "words", "sets"} or null.
func _aim_of(i: int):
	var e = exercises[i]
	var nm = str(e.name).strip_edges()
	if nm == "" or editing_id != null:
		return null
	var a = App.aim_for(nm, _both(e))
	if a == null or (a.sets as Array).is_empty():
		return null
	return {"cap": str(a.get("cap", "AIM")), "words": LiftHistory.describe_sets(a.sets, _fmt_w), "sets": a.sets}


## Every set as the aim says (the sets past the aim's stay as they are).
func fill_aim(i: int) -> void:
	var a = _aim_of(i)
	if a == null:
		return
	Sfx.pop()
	_touched(i)
	var e = exercises[i]
	var rows = draft_from_sets(str(e.name), a.sets, wu).sets
	# A prepped aim holds the goal set (marked): Fill sets it up again, and brings the goal when the card
	# had none (a lift added before the goal was picked).
	var marked = false
	for j in range(mini(rows.size(), (a.sets as Array).size())):
		if bool(a.sets[j].get("goal", false)) and not (j < e.sets.size() and bool(e.sets[j].get("done", false))):
			rows[j]["goal"] = true
			marked = true
	if marked:
		for s in e.sets:
			if not bool(s.get("done", false)):
				s.erase("goal")
		if _goal_of(i).is_empty():
			var g = App.goal_on(str(e.name).strip_edges())
			if not g.is_empty():
				e["goal"] = g.duplicate(true)
	for j in range(rows.size()):
		var row = rows[j]
		if j < e.sets.size():
			# (a set locked in stays as it was done)
			if not bool(e.sets[j].get("done", false)):
				e.sets[j] = row
		else:
			e.sets.append(row)
	_changed(true)


func _refresh_plates(i: int) -> void:
	if i >= _plates.size() or not is_instance_valid(_plates[i]):
		return
	var e = exercises[i]
	var lab = _plates[i]
	var t = ""
	if not e.bodyweight and not bool(e.get("timed", false)) and not bool(e.get("band", false)) and Plates.is_barbell(str(e.name)):
		var top = 0.0
		for s in e.sets:
			top = maxf(top, LogWidgets.num(s.weight))
		if top > 0.0:
			t = Plates.text(top, wu)
	lab.text = ("Plates: " + t) if t != "" else ""
	lab.visible = t != ""
	lab.set_meta("plates_line", t)


# --- supersets: exercises next to each other with the same "ss" are done in turn ---------------------------

func linked_next(i: int) -> bool:
	if i < 0 or i + 1 >= exercises.size():
		return false
	var g = exercises[i].get("ss")
	return g != null and exercises[i + 1].get("ss") == g


## "A1", "A2", "B1"... for every exercise in a superset (a run of linked exercises), "" for the others.
func _group_labels() -> Array:
	var out = []
	var letter = -1
	var pos = 0
	for i in range(exercises.size()):
		var with_prev = i > 0 and linked_next(i - 1)
		var with_next = linked_next(i)
		if with_prev:
			pos += 1
			out.append("%s%d" % [char(65 + letter), pos])
		elif with_next:
			letter += 1
			pos = 1
			out.append("%s%d" % [char(65 + letter), pos])
		else:
			out.append("")
	return out


func group_label(i: int) -> String:
	if i < 0:
		return ""
	var labels = _group_labels()
	return str(labels[i]) if i < labels.size() else ""


func _new_group() -> int:
	var most = 0
	for e in exercises:
		if e.get("ss") != null:
			most = maxi(most, int(e.ss))
	return most + 1


## Link this exercise with the next one (a superset), or, when they are linked, part them.
func link_next(i: int) -> void:
	if i < 0 or i + 1 >= exercises.size():
		return
	if linked_next(i):
		var g = exercises[i].ss
		var fresh = _new_group()
		for k in range(i + 1, exercises.size()):
			if exercises[k].get("ss") != g:
				break
			exercises[k]["ss"] = fresh
		Sfx.unpop()
	else:
		var g2 = exercises[i].get("ss")
		if g2 == null:
			g2 = exercises[i + 1].get("ss") if exercises[i + 1].get("ss") != null else _new_group()
		var old = exercises[i + 1].get("ss")
		exercises[i]["ss"] = g2
		for e in exercises:
			if old != null and e.get("ss") == old:
				e["ss"] = g2
		exercises[i + 1]["ss"] = g2
		Sfx.pop()
		App.toast("Superset: %s and %s, done in turn" % [Missions.short_name(label_name_of(i)), Missions.short_name(label_name_of(i + 1))], "info", "repeat")
	_tidy_groups()
	_changed(true)


## Take one exercise out of its superset (the others stay together).
func unlink(i: int) -> void:
	if i < 0 or i >= exercises.size():
		return
	exercises[i].erase("ss")
	var fresh = _new_group()
	for k in range(i + 1, exercises.size()):
		if k > i + 1 and not linked_next(k - 1):
			break
		if exercises[k].get("ss") != null:
			exercises[k]["ss"] = fresh
	Sfx.unpop()
	_tidy_groups()
	_changed(true)


## A group of one is no group.
func _tidy_groups() -> void:
	for i in range(exercises.size()):
		if exercises[i].get("ss") != null and not linked_next(i) and not (i > 0 and linked_next(i - 1)):
			exercises[i].erase("ss")


# ---------------------------------------------------------------------------
# A superset as rounds (2026-12-03, the user: "Too much scrolling when doing a superset, any way to make that a bit
# cleaner and easier during logging"). Two lifts done in turn were two full cards, one under the other: a set of the
# first, scroll down, a set of the second, scroll up. Now a superset is ONE card: a short line per lift (its tag, its
# name, last time and the aim, its volume note, More) and then ROUND 1, ROUND 2...: in each, the set of every lift of
# that round, one under the other, so the next set to tick is always the next row. "+ Round" adds a set to every
# lift, "Lock in" locks the whole superset. "Cards" shows the lifts as their full cards again (the mode keys, L+R,
# PT, the TRY keys, up and down); the line between those cards has "Rounds" to come back. Kept in the draft as the
# exercise's "cards"; never saved with the workout.
# ---------------------------------------------------------------------------

## Where a superset that starts at `i` ends when it is shown as rounds, else `i` (not a superset's first lift, a lift
## of it locked in, one with no name yet, or the player asked for its cards).
func _rounds_end(i: int) -> int:
	if i < 0 or i >= exercises.size() or (i > 0 and linked_next(i - 1)) or not linked_next(i):
		return i
	var last = i
	while linked_next(last):
		last += 1
	for k in range(i, last + 1):
		var e = exercises[k]
		if bool(e.get("closed", false)) or bool(e.get("cards", false)) or str(e.name).strip_edges() == "":
			return i
	return last


## The letter of the superset an exercise is in ("A"), from its tag ("A1").
func _group_letter(i: int) -> String:
	var g = str(_labels[i]) if i < _labels.size() else ""
	return g.substr(0, 1)


## Is exercise `i` shown in a superset's rounds card?
func _in_rounds(i: int) -> bool:
	if i < 0 or i >= exercises.size() or exercises[i].get("ss") == null:
		return false
	var first = i
	while first > 0 and linked_next(first - 1):
		first -= 1
	return _rounds_end(first) >= i and _rounds_end(first) > first


## Show a superset's lifts as their full cards (`cards` true) or as rounds again.
func set_cards_view(i: int, cards: bool) -> void:
	if i < 0 or i >= exercises.size():
		return
	var first = i
	while first > 0 and linked_next(first - 1):
		first -= 1
	var k = first
	while k < exercises.size():
		if cards:
			exercises[k]["cards"] = true
		else:
			exercises[k].erase("cards")
		if not linked_next(k):
			break
		k += 1
	Sfx.tap()
	_changed(true)


## One more round: a set more for every lift of the superset (a copy of its last one, not ticked).
func add_round(first: int, last: int) -> void:
	for i in range(first, last + 1):
		var sets = exercises[i].sets
		var copy = sets[sets.size() - 1].duplicate() if not sets.is_empty() else {"reps": "", "weight": ""}
		copy.erase("goal")
		copy.erase("done")
		sets.append(copy)
		_touched(i)
	Sfx.pop()
	Sfx.buzz(1)
	_changed(true)


## Lock the whole superset in: every set with reps of every lift, and each lift folds into its bar.
func lock_group(first: int, last: int) -> void:
	var any = false
	for i in range(first, last + 1):
		var e = exercises[i]
		var had = false
		for s in e.sets:
			if LogWidgets.num(s.reps) > 0.0:
				s["done"] = true
				had = true
		if had:
			e["closed"] = true
			_touched(i)
			_bar_cheer[_lock_anchor(i)] = true
			any = true
	if not any:
		Sfx.error()
		App.toast("Put in the reps of a set first, then lock it in", "info", "lock")
		return
	if started <= 0.0:
		started = Time.get_unix_time_from_system()
	Sfx.achievement()
	Sfx.buzz(2)
	if closed_count() == exercises.size():
		App.toast("Every exercise locked in. Finish the session when you are ready.", "good", "check")
	_changed(true)


## The superset's card: its plate on the top edge ("SUPERSET A"), a line per lift, the rounds, "+ Round" and
## "Lock in". Every list kept per exercise gets each lift's place in order, so _refresh_exercise works as for a card.
func _rounds_card(first: int, last: int) -> Card:
	var letter = _group_letter(first)
	var c = Kit.card(4, Callable(), 10)
	c.set_meta("superset_card", letter)
	c.set_meta("superset_of", "%d:%d" % [first, last])
	c.section_look(Pal.SECOND)
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Kit.sign_box(Pal.SECOND))
	var ph = Kit.hbox(6)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(Kit.vcenter(Icons.rect("repeat", 16, Pal.CREAM)))
	ph.add_child(Kit.vcenter(PixelFont.rect("SUPERSET " + letter, 2, Pal.CREAM)))
	p.add_child(ph)
	var sign_row = SignRow.new()
	sign_row.add_child(p)
	c.with_head(sign_row, 10, 4)

	var members = range(first, last + 1)
	var rounds = 0
	for i in members:
		rounds = maxi(rounds, exercises[i].sets.size())
	# The head: how it works in words, and the key to the full cards.
	var head = Kit.hbox(6)
	var said = Kit.clip("One set of each, in turn · %d round%s" % [rounds, "" if rounds == 1 else "s"], 12, Pal.MUTED, true)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	said.set_meta("superset_words", rounds)
	head.add_child(said)
	var ck = LogWidgets.mini_chip("Cards", false, set_cards_view.bind(first, true), Pal.SECOND, 8)
	ck.tooltip_text = "Superset %s as full cards (modes, L+R, PT, records to try, order)" % letter
	ck.set_meta("superset_view", "cards")
	head.add_child(Kit.vcenter(ck))
	c.add(head)

	# A line per lift: its tag, its name and variation, last time and the aim, its volume note, More.
	var deltas = {}
	for i in members:
		var e = exercises[i]
		var nm = str(e.name).strip_edges()
		_built_names.append(nm)
		var key = Xp.normalize_exercise(nm)
		var lp = _last.get(key)
		var row = Kit.row(Callable(), Pal.SECOND, null, 8, 2)
		row.set_meta("superset_member", i)
		var top = Kit.hbox(6)
		var gt = Kit.tag(str(_labels[i]), Pal.SECOND, true, 11)
		gt.set_meta("superset_tag", str(_labels[i]))
		top.add_child(Kit.vcenter(gt))
		var sq = Kit.squeeze(6)
		sq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sp = LiftNames.split(nm)
		var mv = Kit.soft_name(str(sp.move), 14, Pal.TEXT, true, 200.0)
		mv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sq.add_child(mv)
		if str(sp.variation) != "":
			sq.add_child(SessionView.variation_tag(str(sp.variation), 10, true, str(sp.move)))
		top.add_child(sq)
		var eff = str(e.get("effort", ""))
		if eff != "":
			var et = Kit.tag(LogLiftMenu.effort_word(eff).to_upper(), LogLiftMenu.effort_color(eff), true, 10)
			et.set_meta("effort_tag", eff)
			top.add_child(Kit.vcenter(et))
		var delta = Kit.vbox(0)
		delta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(delta)
		deltas[i] = delta
		var more = LogWidgets.mini_chip("More", false, LogLiftMenu.open.bind(self, i), Pal.LIFT, 8)
		more.tooltip_text = "More for %s: swap, superset, note, how hard" % nm
		more.set_meta("more_key", i)
		top.add_child(Kit.vcenter(more))
		row.add(top)
		var bits = []
		if lp != null:
			bits.append("Last " + LiftHistory.describe_sets(lp.sets, _fmt_w))
		var aim = _aim_of(i)
		if aim != null:
			bits.append("Aim " + str(aim.words))
		if not bits.is_empty():
			var bl = Kit.clip(" · ".join(PackedStringArray(bits)), 11, Pal.MUTED)
			bl.set_meta("superset_ref", i)
			row.add(bl)
		if _goal_shown(i):
			var g = _goal_of(i)
			var gl = Kit.clip("Goal: %s" % str(g.get("words", "")), 11, Pal.ACCENT, true)
			gl.set_meta("superset_goal", i)
			row.add(gl)
		var note = App.lift_note(nm)
		if note != "":
			var nb = Kit.link("Note: " + note, LogLiftMenu.open.bind(self, i), 11, Pal.ACCENT2)
			nb.clip_text = true
			nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			nb.set_meta("lift_note", note)
			nb.tooltip_text = "Your note for %s (tap to change it)" % nm
			row.add(nb)
		c.add(row)

	# The rounds: the set of every lift in turn.
	var slots = {}
	var steps = {}
	for i in members:
		slots[i] = []
		steps[i] = []
	for r in range(rounds):
		var done = true
		for i in members:
			if r < exercises[i].sets.size() and not bool(exercises[i].sets[r].get("done", false)):
				done = false
		var rh = Kit.hbox(6)
		rh.set_meta("superset_round", r)
		var rl = Kit.label("ROUND %d" % (r + 1), 11, Pal.GOOD_DARK if done else Pal.MUTED, true)
		rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rh.add_child(rl)
		if done:
			rh.add_child(Kit.vcenter(Kit.tick_box(true, 14)))
		c.add(Kit.pad(rh, 4, 4, 0, 0))
		for i in members:
			var e = exercises[i]
			if r >= e.sets.size():
				continue
			var label_name = str(e.name).strip_edges()
			var banded = bool(e.get("band", false)) and not bool(e.get("timed", false))
			var sr = _set_row(i, r, _last.get(Xp.normalize_exercise(label_name)), label_name, _band_fill(e) if banded else "")
			var line = Kit.hbox(4)
			line.set_meta("round_row", "%d:%d" % [i, r])
			var tg = Kit.tag(str(_labels[i]), Pal.SECOND, true, 10)
			tg.custom_minimum_size.x = 26
			line.add_child(Kit.vcenter(tg))
			sr.node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(sr.node)
			c.add(line)
			slots[i].append(sr.slot)
			steps[i].append(sr.ws)

	# + Round and Lock in (the whole superset). Their words never change: the screen finds them again after a rebuild.
	var acts = Kit.hbox(6)
	var addr = Kit.button("+ Round", "good", add_round.bind(first, last), "md")
	addr.tooltip_text = "Superset %s: one more set of each lift" % letter
	addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr.set_meta("superset_add_round", letter)
	acts.add_child(addr)
	c.add(Kit.pad(acts, 0, 4, 0, 0))
	if editing_id == null:
		var all = true
		var any = false
		for i in members:
			all = all and all_ticked(i)
			any = any or exercises[i].sets.any(func(x): return bool(x.get("done", false)))
		var lk = Kit.button("Lock in", "good" if all else "secondary", lock_group.bind(first, last), "md", "lock")
		lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lk.disabled = not any
		lk.tooltip_text = "Lock in superset %s: every set with reps, and fold its cards" % letter
		lk.set_meta("superset_lock", letter)
		lk.set_meta("lock_ready", all)
		# (the last lift's bar takes the key's place, so it is under the finger after the fold)
		lk.set_meta("anchor_id", _lock_anchor(last))
		if all:
			Fx.shine(lk, 2.4, 0.2, 0.5)
		c.add(Kit.pad(lk, 0, 2, 0, 0))

	# Every list kept per exercise: each lift's place, in order.
	for i in members:
		_cards.append(null)
		_titled.append(true)
		_filed.append(null)
		_try.append(null)
		_goal_slots.append(null)
		_badges.append(slots[i])
		_wsteps.append(steps[i])
		_deltas.append(deltas[i])
		_plates.append(null)
	for i in members:
		_refresh_exercise(i)
	return c


## The line between two linked cards: a blue tag in the middle and two blue rails that run from the card
## above into the card below. (2026-11-27 review: 10 px blue words straight on the dark planks, hard to
## read, and nothing joined the two cards)
func _superset_line(i: int) -> Control:
	var rail = SupersetRail.new()
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.set_meta("superset_line", i)
	# (a card locked in is a slim bar with no frame or plate to reach into: the rails only touch it)
	if is_closed(i):
		rail.reach_up = SupersetRail.REACH_BAR
	if is_closed(i + 1):
		rail.reach_down = SupersetRail.REACH_BAR
	var tag = PanelContainer.new()
	tag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", Kit.tag_box(Pal.SECOND, 9, 3))
	var h = Kit.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(Icons.rect("repeat", 16, Pal.CREAM)))
	h.add_child(Kit.vcenter(Kit.tag_words("SUPERSET · ONE SET EACH IN TURN", 12, Pal.SECOND)))
	tag.add_child(h)
	# (2026-12-03) Back to the rounds card, when every lift of it can be shown there.
	var first = i
	while first > 0 and linked_next(first - 1):
		first -= 1
	var could = bool(exercises[i].get("cards", false))
	var k = first
	while could and k < exercises.size():
		var ek = exercises[k]
		if bool(ek.get("closed", false)) or str(ek.name).strip_edges() == "":
			could = false
		if not linked_next(k):
			break
		k += 1
	if could:
		var row = Kit.hbox(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tag)
		var rk = LogWidgets.mini_chip("Rounds", false, set_cards_view.bind(i, false), Pal.SECOND, 8)
		rk.tooltip_text = "Superset %s as rounds: a set of each lift in turn, in one card" % _group_letter(i)
		rk.set_meta("superset_view", "rounds")
		row.add_child(Kit.vcenter(rk))
		rail.add_child(row)
	else:
		rail.add_child(tag)
	return rail


## The superset line's ground: two blue rails (a dark edge, a lit side) at its two ends, reaching past its
## own top and bottom into the wooden frames of the two cards (drawn over them), so the pair reads as one.
## At the very edges: the plate with a card's name is in the middle, never under them.
class SupersetRail extends CenterContainer:
	## How far the rails reach past the line: the screen's gap is 12 on each side, the card above ends in
	## its shadow, the card below's frame starts half way down its name plate.
	const REACH_UP = 20.0
	const REACH_DOWN = 34.0
	## Into a card locked in (a bar): just touching it.
	const REACH_BAR = 4.0
	const INSET = 4.0
	const W = 6.0
	var reach_up: float = REACH_UP
	var reach_down: float = REACH_DOWN

	func _init() -> void:
		z_index = 1

	func _draw() -> void:
		for x in [INSET, size.x - INSET - W]:
			var r = Rect2(x, -reach_up, W, size.y + reach_up + reach_down)
			draw_rect(r.grow(2.0), Pal.OUTLINE)
			draw_rect(r, Pal.SECOND)
			draw_rect(Rect2(r.position, Vector2(2.0, r.size.y)), Pal.SECOND.lightened(0.35))
			draw_rect(Rect2(Vector2(r.end.x - 2.0, r.position.y), Vector2(2.0, r.size.y)), Pal.SECOND_DARK)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()


## Swap an exercise for another way of doing it: in its place, with as many sets, filled in from that lift's
## last time (none: its first set empty, then copies). The superset and "planned" stay.
## The page of exercise `i`'s lift (JourneyLifts.open_named): about the workout being edited when it is a saved one,
## else about the sets typed so far ("This workout" against last time), as the phone note's sets are shown.
func _open_history(i: int) -> void:
	if i < 0 or i >= exercises.size():
		return
	var e = exercises[i]
	var nm = _save_name(e)
	if nm == "":
		return
	var opts = {}
	if editing_id != null:
		opts["session_id"] = editing_id
	else:
		var sets = sets_from_draft(e, wu)
		if not sets.is_empty():
			opts["pending"] = {"date": _day(), "sets": sets, "word": "This workout", "pt": _pt_on(e)}
	JourneyLifts.open_named(nm, opts)


## A lift never done: an empty set, or, the first time at a gym's cables or machines, the same lift's last sets at the
## other gym with the weights scaled (Stations.guess; the exercise's `guess` names where from, for its card's line).
func _guessed(ex_name: String) -> Dictionary:
	var gs = App.first_guess(ex_name.strip_edges())
	if not (gs is Dictionary):
		return _blank(ex_name)
	var one = draft_from_sets(ex_name.strip_edges(), gs.sets, wu)
	one["guess"] = str(gs.from)
	return one


## The AT line of gym keys under a cable or machine lift (2026-11-30). Off since 2026-12-15: a tap on the card's title
## opens the three dials (LiftDial), the brand among them.
const STATION_LINE = false


## Is the AT line shown: a cable or machine lift, or one whose name says a gym (by the name it will be saved under).
func _station_shown(e: Dictionary) -> bool:
	# (2026-12-15: the dial on the card's title picks the brand: "a few rows of ugly boxes")
	if not STATION_LINE:
		return false
	var nm = str(e.get("name", "")).strip_edges()
	if nm == "" or bool(e.get("timed", false)) or bool(e.get("band", false)):
		return false
	return Stations.applies(_save_name(e))


## "AT  Home  LF  Nautilus  + Gym": the player's gyms (App.stations), the exercise's own lit (meta `station_line` = it,
## keys `station_key` = the gym, `station_on`; `station_add` opens the list of brands). A key's words and tooltip never
## change and name the movement, so the screen keeps the key under the finger after the card is rebuilt.
func _station_line(i: int) -> Control:
	var e = exercises[i]
	var sn = _save_name(e)
	var here = Stations.of_name(sn)
	var mv = str(LiftNames.split(sn).move)
	var row = Kit.flow(6)
	row.set_meta("station_line", here)
	var cap = Kit.label("AT", 12, Pal.MUTED, true)
	cap.custom_minimum_size = Vector2(0, 38 if Kit.fingers else 28)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cap)
	var list = App.stations().duplicate()
	if here != "" and not list.has(here):
		list.push_front(here)
	for st in list:
		var on = str(st) == here
		var said = _station_word(str(st))
		var k = LogWidgets.mini_chip(said, on, set_station_of.bind(i, str(st)), Pal.LIFT, 8)
		k.tooltip_text = "%s at %s" % [mv, said if said != str(st) else Stations.full_name(str(st))]
		k.set_meta("station_key", str(st))
		k.set_meta("station_on", on)
		row.add_child(k)
	var plus = LogWidgets.mini_chip("+ Gym", false, open_stations.bind(i), Pal.LIFT, 8)
	plus.tooltip_text = "Another gym or machine brand for %s" % mv
	plus.set_meta("station_add", true)
	row.add_child(plus)
	return row


## The exercise at another gym (Stations.at): that gym's variation of the lift ("Chest Fly - Nautilus cable" at LF
## is "Chest Fly - LF cable"). Its last sets there come in when it was done there before and no set is ticked yet;
## otherwise the sets stay as they are and only the name changes. A tap counts as touching it (no longer "planned").
func set_station_of(i: int, station: String) -> void:
	if i < 0 or i >= exercises.size():
		return
	var e = exercises[i]
	var sn = _save_name(e)
	var to = Stations.at(sn, station)
	if to == "" or Stations.of_name(sn) == station:
		return
	var filled = _to_name(i, to)
	Sfx.pop()
	var mv = Missions.short_name(str(LiftNames.split(to).move))
	var how = "last time there filled in" if filled else ("new there" if _last.get(Xp.normalize_exercise(to)) == null else "sets kept")
	if filled and str(exercises[i].get("guess", "")) != "":
		how = "first time, weights guessed from %s" % _station_word(str(exercises[i].guess))
	App.toast("%s at %s: %s" % [mv, _station_word(station), how], "good", "repeat")
	_changed(true)


## Exercise `i` as `to` (the same lift at another gym): its last sets there come in when it was done there and no set
## is ticked yet (true is returned); never done there, a guess from the other gym (`guess` on the exercise); else the
## sets stay and only the name changes. Not rebuilt.
func _to_name(i: int, to: String) -> bool:
	var e = exercises[i]
	var lp = _last.get(Xp.normalize_exercise(to))
	var ticked = e.sets.any(func(s): return bool(s.get("done", false)))
	var one = e
	# (never done at that gym: the same lift at the other gym, its weights scaled, Stations.guess)
	var gs = App.first_guess(to) if lp == null and not ticked else null
	if gs is Dictionary:
		lp = {"name": to, "sets": gs.sets}
	if lp != null and not ticked:
		var n = maxi(1, e.sets.size())
		one = draft_from_sets(to, lp.sets, wu)
		while one.sets.size() < n:
			one.sets.append(one.sets[one.sets.size() - 1].duplicate())
		while one.sets.size() > n:
			one.sets.remove_at(one.sets.size() - 1)
		for k in ["ss", "both", "pt", Pairs.KEY, "effort"]:
			if e.get(k) != null:
				one[k] = e[k]
	else:
		one = e.duplicate(true)
		one.erase("goal")
		for s in one.sets:
			s.erase("goal")
	one.name = to
	one["_station"] = true
	one.erase("_rename")
	if gs is Dictionary:
		one["guess"] = str(gs.from)
	else:
		one.erase("guess")
	# (the player's own pick: no longer "as the plan filled it in", so following today's prep never puts the planned
	# gym back, and Finish does not ask about it)
	one.erase("planned")
	exercises[i] = one
	return lp != null and not ticked


## The workout's day (its form's date).
func _day() -> String:
	var f = _form()
	return str(f.date) if f != null and f.get("date") != null else App.today


## A gym picked for the workout's day (GymsView.picker): every exercise with no set ticked yet becomes its way at that
## gym when it is a cable or machine of another one (one the gym does not have stays as it is).
func _on_gym_picked(id: String) -> void:
	var gym = App.day_gym(_day()) if id != "" else null
	var moved = 0
	if gym != null:
		for i in range(exercises.size()):
			var e = exercises[i]
			if e.sets.any(func(s): return bool(s.get("done", false))):
				continue
			var sn = _save_name(e)
			if sn == "":
				continue
			var to = Gyms.here(sn, gym)
			if to == "":
				# (a machine the gym does not have: the movement on its cable, when it is a cable movement)
				to = Gyms.plain_here(sn, gym)
			if to == "" or Xp.normalize_exercise(to) == Xp.normalize_exercise(sn):
				continue
			_to_name(i, to)
			moved += 1
		if moved > 0:
			App.toast("At %s: %d lift%s switched to what is there" % [str(gym.name), moved, "" if moved == 1 else "s"], "good", "check")
	_changed(true)


## A station said as the player's gym that has it ("LF" -> the name of the gym with LF machines), else as it is.
func _station_word(station: String) -> String:
	for g in App.gyms():
		if str(g.station) == station:
			return str(g.name)
	return station


## The brands to pick from: the player's gyms (one never used can be taken off the list) and the common ones not on it.
## A tap puts the gym on the list and the exercise there (sheet meta `stations_sheet`; rows `station_pick` = the gym,
## `station_drop`).
func open_stations(i: int) -> void:
	if i < 0 or i >= exercises.size():
		return
	Sfx.tap()
	var sn = _save_name(exercises[i])
	var s = Kit.sheet("Where is it?")
	s.set_meta("stations_sheet", i)
	s.box.add_child(Kit.muted_para("A cable or machine feels different at every gym, so each gym keeps its own last time, records and aim for %s." % str(LiftNames.split(sn).move), 12))
	var mine = App.stations()
	var used = Stations.uses(App.sessions())
	var add_row = func(st: String, words: String, is_mine: bool):
		var r = Kit.row(func():
			s.close()
			App.set_station(st, true)
			set_station_of(i, st), null, Pal.LIFT if is_mine else null, 10, 8, 0.10 if is_mine else 0.0)
		r.set_meta("station_pick", st)
		var h = Kit.hbox(8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nl = Kit.label(st, 15, Pal.TEXT, true)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(nl)
		var wl = Kit.clip(words, 12, Pal.MUTED)
		wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(wl)
		if is_mine and not used.has(st):
			var x = LogWidgets.quiet_icon("close", func():
				s.close()
				App.set_station(st, false), "Take %s off your list" % st, 28)
			x.set_meta("station_drop", st)
			h.add_child(x)
		r.add(h)
		s.box.add_child(r)
	if not mine.is_empty():
		s.box.add_child(Kit.sub_head("YOUR GYMS", Pal.LIFT))
		for st in mine:
			var n = int(used.get(st, 0))
			add_row.call(str(st), "%s · %s" % [Stations.full_name(str(st)), ("%d workout%s" % [n, "" if n == 1 else "s"]) if n > 0 else "not used yet"], true)
	var more = []
	for c in Stations.COMMON:
		if not mine.has(str(c[0])):
			more.append(c)
	if not more.is_empty():
		s.box.add_child(Kit.sub_head("ADD ONE", Pal.ACCENT2))
		for c in more:
			add_row.call(str(c[0]), str(c[1]) if str(c[1]) != str(c[0]) else "", false)
	s.open()


func swap_exercise(i: int, new_name: String) -> void:
	if i < 0 or i >= exercises.size() or new_name.strip_edges() == "":
		return
	var old = exercises[i]
	var n = maxi(1, old.sets.size())
	var lp = _last.get(Xp.normalize_exercise(new_name))
	# (a goal belongs to one way: the old one's goes; the new way's, when the day's prep gives it one, comes
	# with its sets as prepped)
	var pd = _prepped_draft(new_name)
	var one = draft_from_sets(str(lp.name), lp.sets, wu) if lp != null else _blank(new_name)
	if pd != null and not _goal_in(pd).is_empty():
		pd.erase("ss")
		one = pd
		n = maxi(n, one.sets.size())
	while one.sets.size() < n:
		var more = one.sets[one.sets.size() - 1].duplicate()
		more.erase("goal")
		one.sets.append(more)
	while one.sets.size() > n:
		one.sets.remove_at(one.sets.size() - 1)
	for s in one.sets:
		s.erase("done")
	for k in ["ss", "planned"]:
		if old.get(k) != null:
			one[k] = old[k]
	exercises[i] = one
	# (2026-12-05, "When I swap in a lift after a prep, it gives me challenges saying that the thing I swapped beat the
	# original exercise mission") A lift of today's plan swapped here is swapped in the day's plan too, as the Today
	# card's Swap key does (App.swap_lift, with the workout's sets): the Today card then has the lift done in its
	# place ("Instead of ..."), with its own challenge.
	var was = str(old.get("name", "")).strip_edges()
	var f = _form()
	if editing_id == null and (str(f.date) if f != null else App.today) == App.today and _in_todays_plan(was):
		var exact = sets_from_draft(one, wu)
		if exact.is_empty():
			# (a lift never done comes in empty: no longer "as planned", so the prep's start for it, 3x8 with no
			# weight, never replaces the card when the workout is opened again: sync_with_prep)
			one.erase("planned")
		App.swap_lift(was, new_name, App.today, exact)
	Sfx.pop()
	App.toast("Swapped for %s" % Missions.short_name(new_name), "good", "repeat")
	_changed(true)


## Is this lift one of today's planned strength lifts (by its name as the plan has it)?
func _in_todays_plan(lift_name: String) -> bool:
	var k = Xp.normalize_exercise(lift_name)
	if k == "":
		return false
	var p = App.plan()
	return p is Dictionary and (p.get("lifts", []) as Array).any(func(l): return not bool(l.get("pt", false)) and Xp.normalize_exercise(str(l.name)) == k)


func set_effort(i: int, id: String) -> void:
	if i < 0 or i >= exercises.size():
		return
	Sfx.tick()
	if id == "":
		exercises[i].erase("effort")
	else:
		exercises[i]["effort"] = id
	_changed(true)


# ---------------------------------------------------------------------------
# The card's title, its reference box and its done sets (2026-11-27)
# ---------------------------------------------------------------------------

## Is the exercise's name settled: a lift that will be saved under the name shown (one of the player's, or
## a lift of the library written as the library writes it), and not being renamed? Then the card's title
## is the movement with its variation as a tag, like everywhere else, and a tap on it renames.
func _named(i: int) -> bool:
	var e = exercises[i]
	var nm = str(e.name).strip_edges()
	if nm == "" or bool(e.get("_rename", false)) or not _files_names:
		return false
	if _have.has(Xp.normalize_exercise(nm)) or bool(e.get("_station", false)):
		# (a lift moved to another gym by the AT keys is named as the game wrote it, even the first time there)
		return true
	var r = filed_as(nm)
	return r != null and str(r.name) == nm and str(r.kind) == "exact" and not bool(r.get("pt", false))


## The card's title: the movement in cream on a plate (Kit.sign_box, ringed in the card's edge colour) with
## its variation as a tag, on the card's top edge. A key: a tap renames.
func _name_title(i: int) -> Button:
	var nm = str(exercises[i].name).strip_edges()
	var sp = LiftNames.split(nm)
	var b = Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var none = StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, none)
	# (the tooltip names the lift and never changes: a rebuild finds the same key again)
	b.tooltip_text = "Change how %s is done" % nm
	b.set_meta("name_title", nm)
	var h = Kit.hbox(6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (as wide as the words, up to a width: a long name is cut off with "…", never wider than the card)
	var mv = Kit.clip_fit(str(sp.move), 16, Pal.CREAM, true, 200.0)
	mv.add_theme_constant_override("outline_size", Kit.outline_for(16))
	mv.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	mv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mv)
	if str(sp.variation) != "":
		var vt = SessionView.variation_tag(str(sp.variation), 11, false, str(sp.move))
		var vl = vt.get_child(0) as Label
		var vw = Kit.font_bold().get_string_size(str(sp.variation), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		if vw > 118.0:
			vl.clip_text = true
			vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			vl.custom_minimum_size.x = 118.0
		h.add_child(Kit.vcenter(vt))
	var plate = _plate(i, h)
	b.add_child(plate)
	_fit_plate(b, plate)
	b.pressed.connect(open_dial.bind(i))
	return b


## The plate of a name not settled yet (a new name being typed, a rename, a lift from the phone note): what
## it is, in the sign's pixel letters; the name's box is in the first row under it.
func _plain_plate(i: int) -> Control:
	var e = exercises[i]
	var nm = str(e.name).strip_edges()
	var words = "NEW EXERCISE"
	if bool(e.get("_rename", false)):
		words = "RENAME"
	elif nm != "" and not _files_names:
		words = "EXERCISE %d" % (i + 1)
	var plate = _plate(i, PixelFont.rect(words, 2, Pal.CREAM))
	plate.set_meta("plain_plate", words)
	return plate


## A plate in the card's edge colour holding `content` (kept in _signs, so _paint_edge can recolour it).
func _plate(i: int, content: Control) -> PanelContainer:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Kit.sign_box(_edge_color(i)))
	p.add_child(content)
	while _signs.size() <= i:
		_signs.append(null)
	_signs[i] = p
	return p


## A Button holding a plate is as big as the plate (and grows with it once its words are measured).
static func _fit_plate(b: Button, plate: Control) -> void:
	plate.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fit = func():
		if is_instance_valid(b) and is_instance_valid(plate):
			b.custom_minimum_size = plate.get_combined_minimum_size()
	fit.call()
	plate.minimum_size_changed.connect(fit)
	b.ready.connect(fit)


## The card's edge colour changed (the first touch of a lift the plan filled in): its plate's ring follows,
## in place (a rebuild would take the keyboard away).
func _paint_edge(i: int) -> void:
	if i < _signs.size() and _signs[i] != null and is_instance_valid(_signs[i]):
		(_signs[i] as PanelContainer).add_theme_stylebox_override("panel", Kit.sign_box(_edge_color(i)))


## The title tapped (2026-12-15): the three dials, variation, equipment and brand (LiftDial); "Type another name" there
## brings the name box back.
func open_dial(i: int) -> void:
	if i < 0 or i >= exercises.size():
		return
	var sn = _save_name(exercises[i])
	if sn == "":
		_rename(i)
		return
	LiftDial.open(sn, set_name_of.bind(i), {"gym": App.day_gym(_day()), "word": "Use this", "rename": _rename.bind(i)})


## Exercise `i` as `to`, picked on the dials: its last sets that way come in when nothing is ticked yet (else the sets
## stay and only the name changes).
func set_name_of(to: String, i: int) -> void:
	if i < 0 or i >= exercises.size() or to.strip_edges() == "":
		return
	var sn = _save_name(exercises[i])
	if Xp.normalize_exercise(to) == Xp.normalize_exercise(sn):
		return
	var filled = _to_name(i, to)
	Sfx.pop()
	var how = "last time filled in" if filled else ("new to you" if _last.get(Xp.normalize_exercise(to)) == null else "sets kept")
	App.toast("%s · %s" % [Missions.short_name(str(LiftNames.split(to).move)), how], "good", "repeat")
	_changed(true)


## The name box comes back for typing (a phone opens its keyboard on the next tap).
func _rename(i: int) -> void:
	if i >= exercises.size():
		return
	Sfx.tap()
	exercises[i]["_rename"] = true
	_set_focus_after("ex%d.name" % i)
	_changed(true)


## LAST (sets, when, the best as a gold word) and AIM (with Fill) side by side on a paper slip; either
## alone when there is only one. Null when there is neither.
## (2026-11-27 review: 9 px captions in orange and gold on a dark well, a wall of small text in the most used
## card) As the mock-up: a cream slip (a dark well is for numbers being typed), 11 px captions, the sets in
## 13 px dark ink, and a green Fill key.
func _ref_block(i: int, lp, best, banded: bool, both: bool):
	var has_best = best != null and float(best.weightKg) > 0.0
	var aim = _aim_of(i)
	if lp == null and aim == null and not has_best:
		return null
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", PixBox.material("slip", {"pad_h": 9, "pad_v": 6}))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.set_meta("ref_block", true)
	var h = Kit.hbox(10)
	if lp != null or has_best:
		var lv = Kit.vbox(0)
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap = Kit.hbox(6)
		# (short words: at 12 px "LAST · TUESDAY" beside "BEST 82.5 kg" was cut off. The day in a few letters, the
		# best without its unit: the sets on the line under it say the unit.)
		var when = ("LAST " + _short_day(str(lp.date)).to_upper()) if lp != null else "BEST"
		cap.add_child(Kit.clip(when, 11, Pal.MUTED, true))
		if has_best and lp != null:
			var bt = Kit.label("BEST " + _fmt_w(best.weightKg).replace(" " + wu, ""), 11, Pal.ACCENT_DARK, true)
			bt.set_meta("best_tag", true)
			cap.add_child(bt)
		lv.add_child(cap)
		var words = ""
		if lp != null:
			words = LiftHistory.describe_sets(lp.sets, _fmt_w)
			# (done with a band before bands could be logged: it was no bodyweight lift)
			if banded and Bands.top(lp.sets) == "":
				words = words.replace(" bodyweight", "")
			if both and Sides.side_words(lp.sets) != "":
				words += " · " + Sides.side_words(lp.sets)
		else:
			words = _fmt_w(best.weightKg)
		var ll = Kit.clip(words, 13, Pal.TEXT, true)
		ll.set_meta("last_line", words)
		lv.add_child(ll)
		lv.tooltip_text = ("Last time: %s" % Dates.relative_day(lp.date, App.today)) if lp != null else "Your best"
		lv.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(lv)
	if aim != null:
		if h.get_child_count() > 0:
			var line = ColorRect.new()
			line.color = Pal.LINE
			line.custom_minimum_size = Vector2(2, 0)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(line)
		var av = Kit.vbox(0)
		av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		av.add_child(Kit.clip(str(aim.cap), 11, Pal.ACCENT2, true))
		av.add_child(Kit.clip(str(aim.words), 13, Pal.TEXT, true))
		av.set_meta("aim_line", str(aim.words))
		h.add_child(av)
		var fk = Kit.button("Fill", "good", fill_aim.bind(i), "sm")
		fk.tooltip_text = "%s: fill in the aim" % label_name_of(i)
		fk.set_meta("fill_aim", i)
		h.add_child(Kit.vcenter(fk))
	p.add_child(h)
	return p


## The ground under a set's row: a green wash once the set is ticked, nothing before (no margins either
## way, so a tick never changes the row's size).
## The set set up for a goal (`goal`) has a gold wash until it is ticked (then green, as any done set).
static func _set_bg(done: bool, goal: bool = false) -> PanelContainer:
	var p = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	# (as tall as a locked set's line: a set locked in or unlocked moves nothing under it)
	p.custom_minimum_size.y = set_row_h()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Pal.with_alpha(Pal.GOOD, 0.16) if done else (Pal.with_alpha(Pal.ACCENT, 0.24) if goal else Color(0, 0, 0, 0))
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		sb.set_content_margin(side, 0)
	p.add_theme_stylebox_override("panel", sb)
	p.set_meta("set_row_done", done)
	p.set_meta("set_row_goal", goal)
	return p


# ---------------------------------------------------------------------------
# Records to try (Challenges, 2026-11-27): on a workout of today, each lift with a history shows the day's
# records to go for (heavier than ever, a rep record at a weight done before, the best for N reps). A key
# lights up the moment the sets do it (a cheer, once); a tap puts it into the next set not ticked.
# ---------------------------------------------------------------------------

func _try_options(i: int) -> Array:
	var f = _form()
	# (Slim, 2026-12-15: no TRY keys)
	if not Slim.GOALS or editing_id != null or f == null or str(f.date) != App.today or i >= exercises.size():
		return []
	var nm = str(exercises[i].name).strip_edges()
	if nm == "" or not _have.has(Xp.normalize_exercise(nm)):
		return []
	var opts = App.challenge_options(nm)
	# The goal picked for it is one of them, first (as the day's challenge mission has it: picked on another day,
	# it may not be among today's, and is put in front of them).
	var g = _goal_of(i)
	if g.is_empty():
		return opts
	var same = opts.filter(func(o): return Challenges.same_option(o, g))
	var first = same[0] if not same.is_empty() else _as_option(g)
	return ([first] + opts.filter(func(o): return not Challenges.same_option(o, g))).slice(0, Challenges.MAX_OPTIONS)


## A goal kept in a prep as a Challenges option (the prep keeps no chip or tip).
static func _as_option(g: Dictionary) -> Dictionary:
	var o = g.duplicate(true)
	for k in ["title", "words", "sub"]:
		if not o.has(k):
			o[k] = ""
	if not o.has("chip"):
		o["chip"] = str(o.words)
	if not o.has("reps"):
		o["reps"] = 0
	return o


func _refresh_try(i: int) -> void:
	if i >= _try.size() or _try[i] == null or not is_instance_valid(_try[i]):
		return
	var flow = _try[i]
	Kit.clear(flow)
	var e = exercises[i]
	var sets = sets_from_draft(e, wu)
	var nm = label_name_of(i)
	var g = _goal_of(i) if _goal_shown(i) else {}
	for o in _try_options(i):
		var lk = ChallengeView.look(str(o.type))
		var hit = Challenges.hit(o, sets)
		# The goal's key is lit gold, the picked one (green once a ticked set meets it, as the banner); it
		# cheers through the banner, not here.
		var picked = not g.is_empty() and Challenges.same_option(o, g)
		var col = (Pal.GOOD if _goal_met(i) else Pal.ACCENT) if picked else lk[1]
		# (the text and tooltip never change with the state: the screen finds the key again after a rebuild)
		var k = LogWidgets.mini_chip(ChallengeView.chip_text(o), hit or picked, _use_try.bind(i, o), col, 7)
		k.tooltip_text = "%s: %s, %s (%s)" % [nm, str(o.title), str(o.words), str(o.sub)]
		k.set_meta("try_key", str(o.type))
		k.set_meta("try_hit", hit)
		k.set_meta("try_goal", picked)
		if picked:
			Fx.twinkle(k, Pal.CREAM, 1)
		flow.add_child(k)
		var seen = "%s|%s|%s" % [Xp.normalize_exercise(nm), str(o.type), str(o.chip)]
		if picked:
			_hit_seen[seen] = true
		elif hit and not _hit_seen.has(seen):
			_hit_seen[seen] = true
			if not _building:
				Kit.burst(k, Pal.ACCENT, 22)
				Sfx.pr()
				Sfx.buzz(2)
				App.toast("%s: %s!" % [str(o.title), str(o.words)], "good", "trophy")
		elif not hit:
			_hit_seen.erase(seen)


## A record to try, put into the next set not ticked (a set more when all are): its reps and its weight
## (band, seconds).
func _use_try(i: int, o: Dictionary) -> void:
	if i >= exercises.size():
		return
	var e = exercises[i]
	# (2026-11-29 polish: a TRY key does what a tile of the Today card does: the record becomes this lift's GOAL
	# and the LAST set still to do goes for it, with the gold mark and the banner; it used to fill set one)
	e["goal"] = Prep.clean_goal(o)
	var j = -1
	for k in range(e.sets.size() - 1, -1, -1):
		if not bool(e.sets[k].get("done", false)):
			j = k
			break
	if j < 0:
		var last = e.sets[e.sets.size() - 1] if not e.sets.is_empty() else {"reps": "", "weight": ""}
		var fresh = last.duplicate()
		fresh.erase("done")
		fresh.erase("goal")
		e.sets.append(fresh)
		j = e.sets.size() - 1
	var s = e.sets[j]
	# (2026-11-30, the daily deck) A challenge of several sets (Encore, Summit, Prove It) sets up the sets still to
	# do for it: enough of them at its weight (Summit: climbing to it), the last the goal set.
	var need = {"encore": maxi(2, int(o.get("n", 2))), "summit": 3, "prove_it": 2}.get(str(o.type), 0)
	if need > 0 and float(o.get("kg", 0.0)) > 0.0:
		var todo = []
		for k in range(e.sets.size()):
			if not bool(e.sets[k].get("done", false)):
				todo.append(k)
		while todo.size() < need:
			var more = e.sets[e.sets.size() - 1].duplicate()
			more.erase("done")
			more.erase("goal")
			e.sets.append(more)
			todo.append(e.sets.size() - 1)
		var kg = float(o.kg)
		for q in range(todo.size()):
			var ss = e.sets[todo[q]]
			ss.erase("goal")
			if q < todo.size() - need:
				continue
			var from_top = todo.size() - 1 - q
			var w = kg
			var r = int(o.reps)
			if str(o.type) == "summit":
				var step_kg = Fmt.unit_to_kg(_step_for(e), wu)
				var down = maxf(step_kg, kg * 0.1)
				w = maxf(step_kg, kg - down * float(from_top))
				r = int(o.reps) + 2 * from_top
			ss.erase("band")
			ss.erase("hold")
			ss.reps = str(r)
			ss.weight = LogWidgets.trim_num(Fmt.kg_to_unit(w, wu))
		e.sets[todo[todo.size() - 1]]["goal"] = true
		Sfx.pop()
		_touched(i)
		App.toast("Your goal: %s. The sets still to do are set up for it." % str(o.words), "info", "target")
		_changed(true)
		return
	# The goal's own key: that set is the one set up for it now (a second go after a set that fell short keeps
	# its mark on the ticked one; the sets still to do give theirs up).
	if not Challenges.DAY_TYPES.has(str(o.type)):
		for k in range(e.sets.size()):
			if k != j and not bool(e.sets[k].get("done", false)):
				e.sets[k].erase("goal")
		s["goal"] = true
	match str(o.type):
		"hold":
			s["hold"] = str(int(o.sec))
		"day_reps", "rep_bank", "volume":
			pass
		_:
			s.reps = str(int(o.reps))
			if str(o.get("band", "")) != "":
				s["band"] = str(o.band)
			elif float(o.get("kg", 0.0)) > 0.0:
				s.weight = LogWidgets.trim_num(Fmt.kg_to_unit(float(o.kg), wu))
	Sfx.pop()
	_touched(i)
	App.toast("Your goal: %s. Set %d, your last, goes for it." % [str(o.words), j + 1], "info", "target")
	_changed(true)


## A lift prepped for the form's day (game/prep.gd): its draft with the prepped sets and its superset group
## (prep groups are numbered from 100, so they never meet the form's own); null when not prepped.
func _prepped_draft(ex_name: String):
	var f = _form()
	var day = str(f.date) if f != null else App.today
	if editing_id != null:
		return null
	var x = Prep.lift_on(App.settings(), day, ex_name)
	if x == null or (x.get("sets", []) as Array).is_empty():
		return null
	var one = draft_from_sets(str(x.name), x.sets, wu)
	if int(x.get("ss", 0)) > 0:
		one["ss"] = 100 + int(x.ss)
	# The goal picked for it (2026-11-28), and the set set up for it, highlighted on the card (both editable).
	var g = Prep.goal_of(x)
	if not g.is_empty():
		one["goal"] = g.duplicate(true)
		for j in range(mini((x.sets as Array).size(), one.sets.size())):
			if bool(x.sets[j].get("goal", false)):
				one.sets[j]["goal"] = true
	return one


# ---------------------------------------------------------------------------
# Goals (2026-11-28, the user: "be able to pick and choose each a mission ahead of time that gets put into my
# prep and then into my workout once I start it... when I workout it shows up there set up with the top set
# being that goal, and I can edit it and everything like normal if I don't reach that top set or I do
# better"). A goal is a record (a Challenges option) picked for a prepped lift: Prep.goal_of. It comes in with
# the prepped lift (_prepped_draft) as the draft's "goal" and the set set up for it; the card shows a MISSION
# banner, the set a gold wash and a star, the TRY key of that record gold. Nothing is forced: every number can
# be changed, and the goal is met by the sets as typed once they are TICKED (the set set up for it is filled
# in from the start, so the typed sets alone would meet it before it was tried).
# ---------------------------------------------------------------------------

## The goal of an exercise of the workout ({} when none).
func _goal_of(i: int) -> Dictionary:
	if i < 0 or i >= exercises.size():
		return {}
	return _goal_in(exercises[i])


static func _goal_in(e) -> Dictionary:
	if e is Dictionary and e.get("goal") is Dictionary:
		return e.goal
	return {}


## Is the goal shown: one there is, on a new workout of today (the day's mission; a workout moved to another
## day keeps it in its draft, unseen, until it is back on today).
func _goal_shown(i: int) -> bool:
	if not Slim.GOALS or _goal_of(i).is_empty() or editing_id != null:
		return false
	var f = _form()
	return f == null or str(f.date) == App.today


func _goal_key(i: int) -> String:
	return "%s|%s" % [Xp.normalize_exercise(label_name_of(i)), str(_goal_of(i).get("type", ""))]


## Do the ticked sets meet the goal?
func _goal_met(i: int) -> bool:
	var g = _goal_of(i)
	if g.is_empty():
		return false
	var e = exercises[i]
	var ticked = e.duplicate()
	ticked["sets"] = (e.sets as Array).filter(func(x): return bool(x.get("done", false)))
	return Challenges.hit(g, sets_from_draft(ticked, wu))


## The banner's slot: filled again when the goal is met or no longer is (a tick rebuilds the card; a number
## typed into a ticked set only refreshes it). A goal met by a typed number cheers here; by a tick, in
## toggle_set_done (the card is being rebuilt then), and the new banner bursts.
func _refresh_goal(i: int) -> void:
	if i >= _goal_slots.size() or _goal_slots[i] == null or not is_instance_valid(_goal_slots[i]):
		return
	var slot: VBoxContainer = _goal_slots[i]
	var met = _goal_met(i)
	if slot.get_child_count() > 0 and slot.has_meta("goal_met") and bool(slot.get_meta("goal_met", false)) == met:
		return
	# (get_meta with a null default still errors on a missing key: ask first)
	var was = slot.get_meta("goal_met") if slot.has_meta("goal_met") else null
	Kit.clear(slot)
	slot.set_meta("goal_met", met)
	var g = _goal_of(i)
	var banner = LogWidgets.goal_banner(g, met, _goal_words(i, met))
	slot.add_child(banner)
	var k = _goal_key(i)
	var typed_in = was is bool and not bool(was) and not _building
	if met and (_goal_cheer.has(k) or typed_in):
		_goal_cheer.erase(k)
		if typed_in:
			Sfx.pr()
			Sfx.buzz(2)
			App.toast("Mission done: %s, %s!" % [str(g.get("title", "")), str(g.get("words", ""))], "good", "trophy")
		var at = banner
		var pop = func():
			if is_instance_valid(at) and at.is_inside_tree():
				Kit.burst(at, Pal.GOOD, 26)
		if banner.is_inside_tree():
			banner.get_tree().create_timer(0.08).timeout.connect(pop)
		else:
			banner.ready.connect(func():
				if is_instance_valid(at) and at.is_inside_tree():
					at.get_tree().create_timer(0.08).timeout.connect(pop))


## The banner's second line: which set is set up for it and how it counts, or that it is done.
func _goal_words(i: int, met: bool) -> String:
	if met:
		return "Nailed it. It counts when you save the workout."
	var e = exercises[i]
	if str(_goal_of(i).get("type", "")) == "day_reps":
		return "Every rep of the day counts: tick your sets as you go."
	for j in range(e.sets.size()):
		if bool(e.sets[j].get("goal", false)):
			if j == e.sets.size() - 1 and j > 0:
				# (the goal is the last set: the sets before it work up to it)
				return "Set %d, your last, goes for it: build up to it, then tick it." % (j + 1)
			return "Set %d is set up for it: tick it once it's done." % (j + 1)
	return "Change any set to it, then tick it once it's done."


## A workout under way (the kept draft, LogSessionForm._take_draft) when today's prep changed since: a goal
## picked on the Challenges card, another way picked for the equipment there is, sets changed in the prep. An
## exercise still as the plan filled it in (untouched) is made again from the prep, its goal and goal set with
## it; one that was prepped as another variation of its movement since becomes that one. A touched exercise is
## left alone. True when something changed.
func sync_with_prep() -> bool:
	var f = _form()
	if editing_id != null or f == null or str(f.date) != App.today:
		return false
	var prepped = Prep.lifts_of(Prep.of(App.settings(), App.today))
	if prepped.is_empty():
		return false
	var names = {}
	for e in exercises:
		names[Xp.normalize_exercise(str(e.name))] = true
	var changed = false
	for i in range(exercises.size()):
		var e = exercises[i]
		if not bool(e.get("planned", false)):
			continue
		var nm = str(e.name).strip_edges()
		var target = nm
		if Prep.lift_on(App.settings(), App.today, nm) == null:
			# Prepped as another way of its movement (that way not in the workout yet): that one.
			target = ""
			var mk = Xp.normalize_exercise(Missions.move_of(nm))
			for y in prepped:
				var yk = Xp.normalize_exercise(str(y.name))
				if not names.has(yk) and Xp.normalize_exercise(Missions.move_of(str(y.name))) == mk:
					target = str(y.name)
					break
			if target == "":
				continue
		var pd = _prepped_draft(target)
		if pd == null:
			continue
		if target == nm and _same_draft(pd, e) and Challenges.same_option(_goal_in(pd), _goal_of(i)):
			continue
		# (its place in a superset and the keys touched stay as they are in this workout)
		pd.erase("ss")
		for k in ["ss", "both", "pt", "effort"]:
			if e.get(k) != null:
				pd[k] = e[k]
		if target == nm and e.get(Pairs.KEY) is bool:
			pd[Pairs.KEY] = e[Pairs.KEY]
		pd["planned"] = true
		names.erase(Xp.normalize_exercise(nm))
		names[Xp.normalize_exercise(target)] = true
		exercises[i] = pd
		changed = true
	return changed


## The same lift as it would be saved, with the same set set up for a goal.
func _same_draft(a: Dictionary, b: Dictionary) -> bool:
	if _mode_of(a) != _mode_of(b) or sets_from_draft(a, wu) != sets_from_draft(b, wu):
		return false
	var ga = (a.sets as Array).map(func(x): return bool(x.get("goal", false)))
	var gb = (b.sets as Array).map(func(x): return bool(x.get("goal", false)))
	return ga == gb


# ---------------------------------------------------------------------------
# LOCK-IN (2026-11-28, the user: "once in a workout. Make a way to finish or complete each set and rep... when
# scrolling or looking you can't tell which has been done yet. So that way it locks in that set and then the
# exercise once you lock in a few sets and then lock in that exercise, maybe changing that boxes color"). A set
# whose number is tapped is LOCKED IN: its row becomes a slim green line of the same height, the set in words, no
# keys; a tap on the line unlocks it. "Lock in" at the foot of a card (green once every set with reps is locked)
# locks the rest and folds the card into one green bar where the key was; a tap on the bar opens it again. The
# form's head counts the exercises done. "done" and "closed" live in the kept draft only.
# ---------------------------------------------------------------------------

## A set's row, editable or locked in: the same height (a Stepper's, finger sized on a phone).
const SET_ROW_H = 30
const SET_ROW_H_FINGERS = 40


static func set_row_h() -> int:
	return SET_ROW_H_FINGERS if Kit.fingers else SET_ROW_H


func is_closed(i: int) -> bool:
	return i >= 0 and i < exercises.size() and bool(exercises[i].get("closed", false))


## How many exercises are locked in (their cards folded).
func closed_count() -> int:
	var n = 0
	for i in range(exercises.size()):
		if is_closed(i):
			n += 1
	return n


## The name the "Lock in" key and the bar it folds into share: UiScreen keeps the one where the other was.
func _lock_anchor(i: int) -> String:
	var k = Xp.normalize_exercise(str(exercises[i].name)) if i < exercises.size() else ""
	return "exlock:" + (k if k != "" else "#%d" % i)


## A set in words, as its locked line says it: "8 × 60 kg", "3 × 30 s hold", "12 · green band", "8 reps BW".
func _set_words(e: Dictionary, s: Dictionary) -> String:
	var reps = int(LogWidgets.num(s.get("reps", "")))
	var said = ""
	if bool(e.get("timed", false)):
		var sec = int(LogWidgets.num(s.get("hold", "")))
		said = ("%d s hold" % sec) if reps <= 1 else ("%d × %d s hold" % [reps, sec])
	elif bool(e.get("band", false)):
		said = "%d · %s" % [reps, Bands.words(str(s.get("band", Bands.DEFAULT)))]
	elif bool(e.get("bodyweight", false)):
		said = "%d reps BW" % reps
	else:
		var w = LogWidgets.num(s.get("weight", ""))
		said = ("%d × %s %s" % [reps, LogWidgets.trim_num(w), wu]) if w > 0.0 else ("%d reps" % reps)
	if _both(e) and not bool(e.get("timed", false)):
		said += " " + Sides.SHORT
	return said


## Does this one set do the exercise's goal by itself?
func _set_meets_goal(i: int, j: int) -> bool:
	var g = _goal_of(i)
	if g.is_empty() or j >= exercises[i].sets.size():
		return false
	var one = exercises[i].duplicate()
	one["sets"] = [exercises[i].sets[j]]
	return Challenges.hit(g, sets_from_draft(one, wu))


## A set locked in: one key the width of the row (a tap unlocks it), a pale green line with the green tick where
## the number was, the set in words, its trend badges (the slot _refresh_exercise fills) and a lock at the end. A
## goal set's line has a gold rim (green and gold) and its star. {"row": Button, "slot": HBoxContainer}.
func _locked_row(i: int, j: int, label_name: String, goal: bool) -> Dictionary:
	var e = exercises[i]
	var s = e.sets[j]
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.custom_minimum_size = Vector2(0, set_row_h())
	var looks = LogWidgets.locked_line_looks(goal)
	for k in looks:
		b.add_theme_stylebox_override(k, looks[k])
	b.add_theme_stylebox_override("hover_pressed", looks["pressed"])
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.tooltip_text = "%s: set %d locked in (tap to change it)" % [label_name, j + 1]
	b.set_meta("anchor_id", _set_anchor(i, j))
	b.set_meta("set_line", "%d:%d" % [i, j])
	b.set_meta("set_row_done", true)
	b.set_meta("set_row_goal", goal)
	b.pressed.connect(toggle_set_done.bind(i, j))
	var h = Kit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_right = -8
	# (where the number's key was, the same size: the green tick of a set done)
	var tick = Kit.tick_box(true, 18 if Kit.fingers else 20)
	tick.set_meta("set_tick", "%d:%d" % [i, j])
	tick.set_meta("set_done", true)
	h.add_child(tick)
	var said = _set_words(e, s)
	var words = Kit.label(said, 15, LogWidgets.locked_ink(), true)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.set_meta("set_words", said)
	h.add_child(words)
	var slot = Kit.hbox(3)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clipper = Control.new()
	clipper.clip_contents = true
	clipper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clipper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot.offset_left = 2
	clipper.add_child(slot)
	h.add_child(clipper)
	h.add_child(Kit.vcenter(Icons.rect("lock", 16, LogWidgets.locked_ink())))
	b.add_child(h)
	if goal and _set_meets_goal(i, j):
		Fx.shine(b, 3.0, 0.3, 0.4)
	return {"row": b, "slot": slot}


## The key at the foot of a card: lock the exercise in. Wood until every set with reps is locked in, then green
## and shining; switched off while no set is. The words never change (UiScreen finds the key by its name).
func _lock_key(i: int) -> Button:
	var e = exercises[i]
	var any = e.sets.any(func(x): return bool(x.get("done", false)))
	var all = all_ticked(i)
	var b = Kit.button("Lock in", "good" if all else "secondary", lock_exercise.bind(i), "md", "lock")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not any
	b.tooltip_text = "Lock in %s: every set with reps, and fold the card" % label_name_of(i)
	b.set_meta("lock_exercise", i)
	b.set_meta("lock_ready", all)
	b.set_meta("anchor_id", _lock_anchor(i))
	if all:
		Fx.shine(b, 2.4, 0.2, 0.5)
	return b


## Lock an exercise in: every set with reps (an empty set is left as it is), and its card folds into a bar.
func lock_exercise(i: int) -> void:
	if i < 0 or i >= exercises.size():
		return
	var e = exercises[i]
	var goal_was = _goal_met(i)
	var any = false
	for s in e.sets:
		if LogWidgets.num(s.reps) > 0.0:
			s["done"] = true
			any = true
	if not any:
		Sfx.error()
		App.toast("Put in the reps of a set first, then lock it in", "info", "lock")
		return
	e["closed"] = true
	_touched(i)
	if started <= 0.0:
		started = Time.get_unix_time_from_system()
	_bar_cheer[_lock_anchor(i)] = true
	if _goal_shown(i) and not goal_was and _goal_met(i):
		var g = _goal_of(i)
		Sfx.pr()
		Sfx.buzz(2)
		App.toast("Mission done: %s, %s!" % [str(g.get("title", "")), str(g.get("words", ""))], "good", "trophy")
	else:
		Sfx.achievement()
		Sfx.buzz(2)
		if closed_count() == exercises.size():
			App.toast("Every exercise locked in. Finish the session when you are ready.", "good", "check")
	_changed(true)


## A tap on a folded card's bar: open it again (its sets stay locked in).
func open_exercise(i: int) -> void:
	if not is_closed(i):
		return
	Sfx.tap()
	exercises[i].erase("closed")
	_changed(true)


## A card locked in: one green bar in its place in the list, with the green tick, the movement and its variation,
## the sets in short words ("8, 8, 7 @ 60 kg") and MISSION DONE in gold when its goal was met. A key: a tap opens
## the card again, its "Lock in" key where the bar was (they share a name).
func _closed_bar(i: int) -> Button:
	var e = exercises[i]
	var nm = str(e.name).strip_edges()
	# (every list kept per exercise gets this one's place, so the cards after it keep their numbers)
	_built_names.append(nm)
	_cards.append(null)
	_titled.append(true)
	_filed.append(null)
	_try.append(null)
	_goal_slots.append(null)
	_badges.append([])
	_wsteps.append([])
	_deltas.append(null)
	_plates.append(null)
	var sp = LiftNames.split(nm if nm != "" else label_name_of(i))
	var h = Kit.hbox(10)
	h.add_child(Kit.vcenter(Kit.tick_box(true, 24)))
	var v = Kit.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top = Kit.squeeze(6)
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mv = Kit.soft_name(str(sp.move), 15, Pal.CREAM, true, 220.0)
	mv.add_theme_constant_override("outline_size", Kit.outline_for(15))
	mv.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	mv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(mv)
	if str(sp.variation) != "":
		top.add_child(SessionView.variation_tag(str(sp.variation), 10, true, str(sp.move)))
	var glabel = str(_labels[i]) if i < _labels.size() else ""
	if glabel != "":
		var gt = Kit.tag(glabel, Pal.SECOND, true, 11)
		gt.set_meta("superset_tag", glabel)
		top.add_child(Kit.vcenter(gt))
	v.add_child(top)
	var words = LiftHistory.describe_sets(sets_from_draft(e, wu), _fmt_w)
	if words == "":
		words = "Locked in"
	var sl = Kit.clip(words, 13, Pal.CREAM, true)
	sl.add_theme_constant_override("outline_size", Kit.outline_for(13))
	sl.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	sl.set_meta("bar_sets", words)
	v.add_child(sl)
	h.add_child(v)
	var mission = _goal_shown(i) and _goal_met(i)
	if mission:
		var mt = LogWidgets.goal_tag("MISSION DONE", 11)
		mt.set_meta("bar_mission", true)
		h.add_child(Kit.vcenter(mt))
	h.add_child(Kit.vcenter(Icons.rect("chevron_down", 16, Pal.CREAM)))
	var b = LogWidgets.block_key("", "green", h, open_exercise.bind(i), 10, 7, 2)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = "%s is locked in: tap to open it again" % label_name_of(i)
	b.set_meta("anchor_id", _lock_anchor(i))
	b.set_meta("exercise_done", nm)
	b.set_meta("bar_of", i)
	b.set_meta("bar_mission", mission)
	if mission:
		Fx.shine(b, 3.0, 0.4, 0.45)
	var ck = _lock_anchor(i)
	if _bar_cheer.has(ck):
		_bar_cheer.erase(ck)
		var at = b
		var pop = func():
			if is_instance_valid(at) and at.is_inside_tree():
				Kit.burst(at, Pal.ACCENT if mission else Pal.GOOD, 24)
		b.ready.connect(func():
			if is_instance_valid(at) and at.is_inside_tree():
				at.get_tree().create_timer(0.06).timeout.connect(pop))
	return b


## The form head's line (LogSessionForm puts it under the day and the time): "2 of 5 exercises done" with a pip a
## exercise, green as cards are locked in. Null with no exercise yet, or for a saved workout opened again.
func progress_row():
	if editing_id != null or exercises.is_empty():
		return null
	var total = exercises.size()
	var done = closed_count()
	var h = Kit.hbox(8)
	h.set_meta("lock_progress", "%d of %d" % [done, total])
	h.add_child(Kit.vcenter(Icons.rect("lock", 16)))
	var said = "%d of %d exercise%s done" % [done, total, "" if total == 1 else "s"]
	var l = Kit.clip(said, 13, Pal.GOLD_TEXT if done == total else Pal.CREAM, true)
	l.add_theme_constant_override("outline_size", Kit.outline_for(13))
	l.add_theme_color_override("font_outline_color", Pal.OUTLINE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.set_meta("lock_words", said)
	h.add_child(l)
	h.add_child(Kit.vcenter(Kit.pips(done, total, Pal.GOOD, 12)))
	return h
