extends Node
## Autoload "App": the single source of truth.
##
## `saved` is everything the player has entered (same shape as the web app's
## backup file). Levels, gear, pets, trophies and the campaign are never
## stored: `state` is derived by replaying the log, so editing or deleting an
## entry simply recomputes the hero.

## The saved data changed and `state` was recomputed. Screens rebuild on this.
signal changed
## The current tab / sub-tab / thing being edited changed.
signal nav_changed
## The Realm's own progress (`saved.rpg`) changed: `set_rpg`. Nothing was
## replayed and `changed` is NOT emitted, so no screen of the main game wakes.
signal rpg_changed
## Something was logged: `result` = {"key", "title", "events"} for the results reel.
signal result_ready(result)
signal toast_requested(text, kind, icon)

## Where everything is stored. "user://" is Godot's per-user data folder for this
## game (Project → Open User Data Folder). Setting the TINY_TITAN_DATA environment
## variable to a folder path redirects it (used by the automated tests).
static var DATA_DIR = "user://"
static var SAVE_PATH = "user://save.json"
static var SAVE_BAK = "user://save.bak.json"
static var BACKUP_DIR = "user://backups"
static var PHOTO_DIR = "user://photos"
const KEEP_BACKUPS = 14
const PHOTO_MAX_SIDE = 1280
## The phone app reminds the player to make a backup file this often (days).
const BACKUP_EVERY_DAYS = 7
const DEFAULT_LOADOUT = {"body": "tee_grey", "legs": "shorts_navy", "feet": "trainers_worn"}

## Source of truth: {profile, settings, sessions, claims, body, purchases, reading, loadout, activePet, strava, updatedAt}
## (and inbox, pt, projects, todos, books; `rpg` is the Realm's stored progress,
## game/rpg/rpg_save.gd, which no rule of the main game reads)
var saved: Dictionary = {}
## Derived PlayerState (see game/player_state.gd).
var state: Dictionary = {}
## {"xp": {lift, climb, run, ride}, "luck"} from equipped gear + pet.
var perks: Dictionary = {}
## Local date, YYYY-MM-DD. Rolls over at midnight while the game is open.
var today: String = ""

# --- navigation -------------------------------------------------------------
var tab: String = "home"  # home | adventure | log | journey | armory | realm
var adventure_tab: String = "campaign"  # campaign (shown as "Bounty" while Campaign.ON_SCREEN is false) | quests | trophies | games
var journey_tab: String = "stats"  # stats | body | chronicle | history
var run_tab: String = "plan"  # plan | watch | stats (the Run tab: ui/screens/run_screen.gd)
## Set by `open_shop`: the Armory shows its Shop tab the next time it is shown.
var armory_tab_request: String = ""
## What the Log tab shows: null = picker, a discipline id, or "body".
var log_discipline = null
## An exercise the lift form should add the next time it builds (set by the
## lift library's "Add to today's workout"; the form clears it).
var pending_exercise: String = ""
## The day's lifts sent over from the Today card's "Start workout" (names; the
## lift form adds each with last time's sets and clears this).
var pending_workout: Array = []
var editing_session_id = null
var editing_body_id = null

## The phone inbox (app/inbox.gd): reads workouts jotted in a note on the phone.
var inbox = null
## The phone app's own morning message (app/phone_push.gd).
var push = null
## The save shared with the phone app through the note's script (app/cloud_sync.gd).
var cloud = null
## Runs from Strava (app/strava.gd): the sign-in, the runs of before, new runs by themselves.
var strava = null
## Results reels kept for later: a run Strava brought in while the player was doing something else is not put
## in front of them at once. The Hero tab's notice plays them (play_held).
var held_results: Array = []

var _quests = null
var _plan = null
var _ahead = null
var _photo_cache = {}
## Set when the save file could not be written (shown once to the player).
var _write_failed = false


func _ready() -> void:
	if OS.get_cmdline_args().has("res://tools/morning.gd"):
		# The morning message (tools/morning.gd) reads the save by itself and
		# must leave everything alone: no load, no backup, no phone note.
		return
	var custom = OS.get_environment("TINY_TITAN_DATA")
	if custom != "":
		DATA_DIR = custom.trim_suffix("/") + "/"
		SAVE_PATH = DATA_DIR + "save.json"
		SAVE_BAK = DATA_DIR + "save.bak.json"
		BACKUP_DIR = DATA_DIR + "backups"
		PHOTO_DIR = DATA_DIR + "photos"
	today = Dates.today_key()
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	DirAccess.make_dir_recursive_absolute(PHOTO_DIR)
	saved = _load()
	_daily_backup()
	var fixed = _local_fixes()
	_recompute()
	if not fixed.is_empty():
		_write()
		get_tree().create_timer(4.0).timeout.connect(func():
			for line in fixed:
				toast(str(line), "good", "book"))
	var t = Timer.new()
	t.wait_time = 30.0
	t.timeout.connect(_tick)
	add_child(t)
	t.start()
	inbox = PhoneInbox.new()
	inbox.name = "PhoneInbox"
	add_child(inbox)
	cloud = CloudSync.new()
	cloud.name = "CloudSync"
	add_child(cloud)
	push = PhonePush.new()
	push.name = "PhonePush"
	add_child(push)
	strava = StravaSync.new()
	strava.name = "StravaSync"
	add_child(strava)


## A one-time repair of the player's own save that is not in the source (it
## holds their own data): app/fixes_local.gd, when the build has it. Only in
## the phone app (TINY_TITAN_FIX_TEST=1 tries it on a scratch save). The save
## was copied to the backups just before (_daily_backup). Returns what it did.
const LOCAL_FIXES = "res://app/fixes_local.gd"


func _local_fixes() -> Array:
	if not OS.has_feature("web") and OS.get_environment("TINY_TITAN_FIX_TEST") != "1":
		return []
	if not ResourceLoader.exists(LOCAL_FIXES):
		return []
	var script = load(LOCAL_FIXES)
	if script == null:
		return []
	var said = script.apply(saved, now_ms())
	if said is Array and not said.is_empty():
		saved.updatedAt = now_ms()
		return said
	return []


func _tick() -> void:
	var k = Dates.today_key()
	if k != today:
		today = k
		_recompute()
		changed.emit()


# ---------------------------------------------------------------------------
# Reading
# ---------------------------------------------------------------------------

func profile():
	return saved.get("profile")


func has_profile() -> bool:
	return saved.get("profile") != null


func settings() -> Dictionary:
	return saved.settings


func sessions() -> Array:
	return saved.sessions


func claims() -> Array:
	return saved.claims


func body() -> Array:
	return saved.body


## What has been bought in the shop: [{id, itemId, cost, at, date}].
func purchases() -> Array:
	return saved.purchases


## Physical therapy lifts (game/pt.gd): {normalized lift name: {"name", "perWeek"}}.
func pt() -> Dictionary:
	return saved.pt


## Mark a lift as a physical therapy exercise, or take the mark off.
func set_pt(lift_name: String, on: bool) -> void:
	var at = Pt.mark_of(saved.pt, lift_name)
	if on and at == "" and Pt.key(lift_name) != "":
		saved.pt[Pt.key(lift_name)] = {"name": lift_name.strip_edges(), "perWeek": Pt.DEFAULT_PER_WEEK}
	elif not on and at != "":
		saved.pt.erase(at)
	else:
		return
	saved.updatedAt = now_ms()
	_write()
	# (the day is planned differently around a PT lift: the plan is made again)
	_quests = null
	_plan = null
	_ahead = null
	changed.emit()


## Is this lift logged as both sides added up: a single arm or single leg lift
## typed as one number for left and right (game/sides.gd)?
func both_sides(lift_name: String) -> bool:
	return Sides.both(saved.settings, lift_name)


## Say that a lift's reps are both sides added up, or that they are not. No
## XP and no record changes; the day's plan and the missions are made again,
## since their aims go by it.
## The player's gyms and setups for cable and machine lifts (Stations): stored ones and those in the log, in an
## order that does not move. Cached until the save changes.
var _st_key: String = ""
var _st_list: Array = []

func stations() -> Array:
	var key = str(saved.get("updatedAt", ""))
	if key != _st_key:
		_st_key = key
		_st_list = Stations.listed(saved.settings, sessions())
	return _st_list


## Put a station on the list (or take it off: only one never used goes; one in the log is still found there).
## Nothing is worked out again.
func set_station(station: String, on: bool = true) -> void:
	var now = Stations.with_station(saved.settings, station, on)
	if now == Array(saved.settings.get(Stations.KEY, [])):
		return
	saved.settings[Stations.KEY] = now
	saved.updatedAt = now_ms()
	_write()
	changed.emit()


## The player's gyms (Gyms: a name, the station its cables and machines are written with, what it has) and the gym of
## a day. Picking a day's gym makes the day's plan again (only the ways that are there).
func gyms() -> Array:
	return Gyms.list(saved.settings)


func day_gym(date: String):
	return Gyms.of_day(saved.settings, date)


func set_day_gym(date: String, id: String) -> void:
	update_settings({Gyms.DAY_KEY: Gyms.with_day(saved.settings, date, id, today)})


func save_gym(gym: Dictionary) -> void:
	update_settings({Gyms.KEY: Gyms.with_gym(saved.settings, gym)})


## The kit of a gym (GymKit: what it has, piece by piece) set by the player; [] is an empty gym, null not set up.
## Swaps that learn (2026-11-30): what a lift was swapped for, counted. STORED: settings.swapLog = {the movement swapped
## out (normalized, Missions.move_of): {the lift picked instead: times}}. Written at once, nothing worked out again.
const SWAP_KEY = "swapLog"

func note_swap(from: String, to: String) -> void:
	var fk = Xp.normalize_exercise(Missions.move_of(from))
	if fk == "" or to.strip_edges() == "" or Xp.normalize_exercise(from) == Xp.normalize_exercise(to):
		return
	var log = saved.settings.get(SWAP_KEY, {})
	log = log.duplicate(true) if log is Dictionary else {}
	var row = log.get(fk, {})
	row = row if row is Dictionary else {}
	row[to.strip_edges()] = int(row.get(to.strip_edges(), 0)) + 1
	log[fk] = row
	saved.settings[SWAP_KEY] = log
	saved.updatedAt = now_ms()
	_write()
	_plan = null
	_ahead = null


## The lifts a lift is usually swapped for, the most first: [[name, times]].
func usual_swaps(from: String) -> Array:
	return Missions.usual_swaps(saved.settings, from)


## A first time at a gym's cables or machines: a guess from the same lift at another (Stations.guess), or null.
func first_guess(lift_name: String):
	return Stations.guess(lift_name, _stats_now(), lift_step_kg(lift_name))


## The heaviest dumbbells at a gym (kg; 0 = no limit).
func set_gym_db_max(id: String, kg: float) -> void:
	var g = Gyms.by_id(saved.settings, id)
	if g == null:
		return
	var one = g.duplicate(true)
	if kg > 0.0:
		one["dbMax"] = kg
	else:
		one.erase("dbMax")
	update_settings({Gyms.KEY: Gyms.with_gym(saved.settings, one)})


func set_gym_kit(id: String, kit) -> void:
	var g = Gyms.by_id(saved.settings, id)
	if g == null:
		return
	var one = g.duplicate(true)
	if kit is Array:
		one[GymKit.KEY] = kit.duplicate()
	else:
		one.erase(GymKit.KEY)
	update_settings({Gyms.KEY: Gyms.with_gym(saved.settings, one)})


## Items of a gym's kit added by workouts since the gym's room was last looked at: shown NEW there.
func gym_fresh(id: String) -> Array:
	var f = saved.settings.get("gymFresh", {})
	return Array(f.get(id, [])) if f is Dictionary else []


func clear_gym_fresh(id: String) -> void:
	var f = saved.settings.get("gymFresh", {})
	if f is Dictionary and f.has(id):
		var nf = f.duplicate()
		nf.erase(id)
		saved.settings["gymFresh"] = nf
		saved.updatedAt = now_ms()
		_write()


## "Adding up as I go" (GymKit, 2026-11-30): a lift workout logged at a gym whose kit is set up adds what its lifts
## needed and the kit lacked (the player clearly has it), marked NEW for the room, and says so. Not saved here: the
## caller commits. Returns the names added.
func _learn_gym_kit(sessions: Array) -> Array:
	var said = []
	var gyms = Gyms.list(saved.settings)
	var changed = false
	var fresh = saved.settings.get("gymFresh", {})
	fresh = fresh.duplicate() if fresh is Dictionary else {}
	for s in sessions:
		if str(s.get("discipline", "")) != "lift":
			continue
		for g in gyms:
			var kit = GymKit.kit_of(g)
			if kit == null or not GymKit.at_gym(s, g, saved.settings):
				continue
			var add = []
			for ex in s.get("exercises", []):
				for k in GymKit.missing(str(ex.get("name", "")), kit):
					if not add.has(k):
						add.append(k)
			if add.is_empty():
				continue
			for k in add:
				kit = GymKit.with_item(kit, str(k), true)
				said.append("%s: %s" % [str(g.name), GymKit.item_name(str(k))])
			g[GymKit.KEY] = kit
			fresh[str(g.id)] = Array(fresh.get(str(g.id), [])) + add
			changed = true
	if changed:
		saved.settings[Gyms.KEY] = gyms
		saved.settings["gymFresh"] = fresh
		toast("Added to %s" % ", ".join(PackedStringArray(said)), "good", "plus")
	return said


## A brand used at the day's gym that the gym did not list goes on its list (2026-12-15, the user: "some gyms have
## multiple types and it locks me out of using certain ones"): an LF machine logged at a gym of Hammer Strength machines
## makes it a gym of both. Not saved here (the caller saves).
func _learn_gym_brands(sessions: Array) -> Array:
	var said = []
	var gyms = Gyms.list(saved.settings)
	var changed = false
	for s in sessions:
		if str(s.get("discipline", "")) != "lift":
			continue
		var g0 = Gyms.of_day(saved.settings, str(s.get("date", "")))
		if g0 == null:
			continue
		for gi in range(gyms.size()):
			if str(gyms[gi].id) != str(g0.id):
				continue
			for ex in s.get("exercises", []):
				var sp = LiftSpec.of(str(ex.get("name", "")))
				var fam = str(sp.family)
				if str(sp.brand) == "" or not LiftSpec.BRANDED.has(fam):
					continue
				var have = Gyms.brands_of(gyms[gi], fam)
				if have.has(str(sp.brand)):
					continue
				gyms[gi] = Gyms.with_brands(gyms[gi], fam, have + [str(sp.brand)])
				said.append("%s %s" % [Stations.full_name(str(sp.brand)), "cables" if fam == "cable" else "machines"])
				changed = true
	if changed:
		saved.settings[Gyms.KEY] = gyms
		toast("%s: %s" % [str(Gyms.of_day(saved.settings, str(sessions[0].get("date", ""))).name) if Gyms.of_day(saved.settings, str(sessions[0].get("date", ""))) != null else "Gym", ", ".join(PackedStringArray(said))], "good", "plus")
	return said


## A lift the game suggested for a day, taken out by the player (the prep sheet before Save, or a planned card taken
## out in the Log tab): remembered in settings.prepDrops; taken out often, it is no longer suggested (PrepGuess).
func note_prep_drop(lift_name: String, date: String) -> void:
	if lift_name.strip_edges() == "":
		return
	update_settings({PrepGuess.DROP_KEY: PrepGuess.with_drop(saved.settings, lift_name, date, today)})


func remove_gym(id: String) -> void:
	var days = Gyms.with_day(saved.settings, "", "", today)
	for d in days.keys():
		if str(days[d]) == id:
			days.erase(d)
	update_settings({Gyms.KEY: Gyms.with_gym(saved.settings, null, id), Gyms.DAY_KEY: days})


func set_both_sides(lift_name: String, on: bool) -> void:
	if Sides.key(lift_name) == "" or Sides.both(saved.settings, lift_name) == on:
		return
	var pairs_was = Pairs.on(saved.settings, lift_name)
	saved.settings[Sides.KEY] = Sides.with_mark(saved.settings, lift_name, on)
	saved.updatedAt = now_ms()
	_write()
	if Pairs.on(saved.settings, lift_name) != pairs_was:
		# (a dumbbell lift logged as both sides counts one dumbbell, Pairs.usual: the weight lifted, so the XP, changes)
		_recompute()
	else:
		_quests = null
		_plan = null
		_ahead = null
	changed.emit()


## A dumbbell lift's weight is per dumbbell (two lifted), or not (Pairs). It changes the weight lifted, and so the
## XP of every workout of it: the hero is worked out again.
func set_pairs(lift_name: String, on: bool) -> void:
	if Pairs.key(lift_name) == "" or Pairs.on(saved.settings, lift_name) == on:
		return
	saved.settings[Pairs.KEY] = Pairs.with_mark(saved.settings, lift_name, on)
	saved.updatedAt = now_ms()
	_write()
	_recompute()
	changed.emit()


## How many sessions hold a lift of this name.
func lift_sessions(lift_name: String) -> int:
	var k = Xp.normalize_exercise(lift_name)
	var n = 0
	for s in saved.sessions:
		for ex in s.get("exercises", []):
			if ex is Dictionary and Xp.normalize_exercise(ex.get("name", "")) == k:
				n += 1
				break
	return n


## Rename a lift everywhere in the log: every session's exercise of that name,
## its physical therapy mark, whether its reps are both sides added up
## (Sides) and the phone note's name decisions. When a lift
## of the new name exists already the two become one lift (its spelling is
## kept). Nothing else changes: no set, no date. A copy of the save is kept
## first (backups/save-<day>-before-rename-...). Returns {"ok", "sessions",
## "joined", "name"}.
func rename_lift(old_name: String, new_name: String) -> Dictionary:
	var old_key = Xp.normalize_exercise(old_name)
	var want = new_name.strip_edges()
	var new_key = Xp.normalize_exercise(want)
	var none = {"ok": false, "sessions": 0, "joined": false, "name": want}
	if old_key == "" or new_key == "" or lift_sessions(old_name) == 0:
		return none
	var joined = false
	if new_key != old_key:
		for s in saved.sessions:
			for ex in s.get("exercises", []):
				if ex is Dictionary and Xp.normalize_exercise(ex.get("name", "")) == new_key:
					joined = true
					want = str(ex.name).strip_edges()
	elif want == old_name.strip_edges():
		return none
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
		DirAccess.copy_absolute(SAVE_PATH, "%s/save-%s-before-rename-%d.json" % [BACKUP_DIR, today, now_ms()])
	var n = 0
	for s in saved.sessions:
		var hit = false
		for ex in s.get("exercises", []):
			if ex is Dictionary and Xp.normalize_exercise(ex.get("name", "")) == old_key:
				ex["name"] = want
				hit = true
		if hit:
			n += 1
	if saved.pt.has(old_key):
		var mark = saved.pt[old_key]
		saved.pt.erase(old_key)
		if not saved.pt.has(new_key):
			mark["name"] = want
			saved.pt[new_key] = mark
	# Its note for next time goes with it (LiftNotes).
	if saved.settings.has(LiftNotes.KEY):
		saved.settings[LiftNotes.KEY] = LiftNotes.renamed(saved.settings, old_name, want)
	# The lift's own weight jump (Steps) goes with it.
	if saved.settings.has(Steps.KEY):
		saved.settings[Steps.KEY] = Steps.renamed(saved.settings, old_name, want, joined)
	# Weight per dumbbell, as it was before the L+R marks move (Pairs.usual reads them).
	var pairs_was = Pairs.on(saved.settings, old_name)
	# Reps logged as both sides added up (Sides): the lift stays what it was.
	var both_marks = Sides.renamed(saved.settings, old_name, want, joined)
	if not both_marks.is_empty() or saved.settings.has(Sides.KEY):
		saved.settings[Sides.KEY] = both_marks
	# Weight per dumbbell (Pairs): the lift stays what it was.
	var pair_marks = Pairs.renamed(saved.settings, old_name, want, joined, pairs_was)
	if not pair_marks.is_empty() or saved.settings.has(Pairs.KEY):
		saved.settings[Pairs.KEY] = pair_marks
	var names = saved.inbox.get("names", {}) if saved.get("inbox") is Dictionary else {}
	if names is Dictionary:
		for k in names.keys():
			if Xp.normalize_exercise(str(names[k])) == old_key:
				names[k] = want
	# (2026-11-30) Its goals with a date (LiftGoals) and the days prepped with it (Prep: a lift, the lift it stands in
	# for, a lift skipped) go with it too.
	for g in saved.get("goals", []):
		if g is Dictionary and Xp.normalize_exercise(str(g.get("lift", ""))) == old_key:
			g["lift"] = want
	var preps = saved.settings.get(Prep.KEY)
	if preps is Dictionary:
		for d in preps.keys():
			var p = preps[d]
			if not (p is Dictionary):
				continue
			for l in p.get("lifts", []):
				if l is Dictionary:
					for f in ["name", "from"]:
						if Xp.normalize_exercise(str(l.get(f, ""))) == old_key:
							l[f] = want
			var sk = p.get("skipped")
			if sk is Array:
				for k in range(sk.size()):
					if Xp.normalize_exercise(str(sk[k])) == old_key:
						sk[k] = want
	_commit()
	return {"ok": true, "sessions": n, "joined": joined, "name": want}


## The to-do list (game/todos.gd), as stored. A plain list: no mission or plan
## reads it, so a change only saves and redraws. The one exception is a tick
## that pays its small bonus (set_todo_done): that is a claim, and the hero is
## worked out again.
func todos() -> Array:
	if not (saved.get("todos") is Array):
		saved["todos"] = []
	return saved.todos


func _todo(id: String):
	for t in todos():
		if str(t.id) == id:
			return t
	return null


func _todos_changed() -> void:
	saved.updatedAt = now_ms()
	_write()
	changed.emit()


## Add an item. Returns it, or null when there are no words in it.
func add_todo(text: String):
	if Todos.clean(text) == "":
		return null
	var t = Todos.new_item(text, now_ms())
	todos().append(t)
	_todos_changed()
	return t


## Tick an item off, or untick it. A tick pays a small bonus the first time
## (Todos.bonus_for: once per item, a few a day) as a claim, so the XP and the
## coins come from the replay; unticking takes nothing back. Returns the XP
## it paid (0 for none).
func set_todo_done(id: String, done: bool) -> int:
	var t = _todo(id)
	if t == null or bool(t.done) == done:
		return 0
	t.done = done
	t.doneOn = today if done else ""
	var xp = Todos.bonus_for(saved.claims, id, today) if done else 0
	if xp <= 0:
		_todos_changed()
		return 0
	var before = state
	saved.claims.append({"id": Rng.uid("q"), "questId": Todos.claim_id(id), "xp": xp, "claimedAt": now_ms(), "date": today})
	_commit()
	announce_unlocks(before)
	return xp


func remove_todo(id: String) -> void:
	var t = _todo(id)
	if t == null:
		return
	todos().erase(t)
	_todos_changed()


## Put the list in a new order (the sheet's drag): `ids` from the top
## (Todos.reorder). Returns whether anything moved.
func order_todos(ids: Array) -> bool:
	var now = Todos.reorder(todos(), ids)
	if now.map(func(t): return str(t.id)) == todos().map(func(t): return str(t.id)):
		return false
	saved.todos = now
	_todos_changed()
	return true


## Take every ticked item off the list. Returns how many went.
func clear_done_todos() -> int:
	var n = Todos.done_count(todos())
	if n == 0:
		return 0
	saved.todos = todos().filter(func(t): return not bool(t.done))
	_todos_changed()
	return n


## Mini games (game/score_game.gd): the push-up scoreboard. Stored, never derived; a change saves and redraws.
## A game's ticked push-ups are one workout in the log (ScoreGame.sync_game, since 2026-12-15); a change to it works
## the hero out again. The day's plan and the split never read it (Missions.training_of).
var game_open: String = ""  # the game on the Games page's scoreboard ("" = ScoreGame.current)

# ---------------------------------------------------------------------------
# The race trained for (game/race_plan.gd) and the watch's numbers (game/watch_stats.gd): the Run tab
# ---------------------------------------------------------------------------

var _race_status = null
var _race_status_at = ""

## The race plan (settings.race), {} when there is none.
func race() -> Dictionary:
	return RacePlan.of(saved.settings)


func race_on() -> bool:
	return RacePlan.on(saved.settings)


## The plan against the log (RacePlan.status), kept until the save or the day changes. null with no plan.
func race_status():
	if not race_on():
		return null
	var sig = "%s:%s" % [str(saved.updatedAt), today]
	if _race_status == null or _race_status_at != sig:
		_race_status = RacePlan.status(race(), saved.sessions, today)
		_race_status_at = sig
	return _race_status


## Take a plan as the race trained for (RacePlan.from_csv's "plan"); a goal time already set for a race of the
## same day is kept.
func set_race(plan: Dictionary) -> void:
	var p = plan.duplicate(true)
	var old = race()
	if str(old.get("date", "")) == str(p.get("date", "")) and int(p.get("goalSec", 0)) <= 0:
		p["goalSec"] = int(old.get("goalSec", 0))
		p["optional"] = bool(old.get("optional", p.get("optional", false)))
		# (runs moved to another day of their week stay moved: RacePlan.with_move)
		if old.get("moves") is Dictionary and not p.has("moves"):
			p["moves"] = (old.moves as Dictionary).duplicate(true)
	p["at"] = now_ms()
	update_settings({RacePlan.KEY: p})


func remove_race() -> void:
	saved.settings.erase(RacePlan.KEY)
	_commit()


## The race's goal time in seconds (0 = none yet).
func set_race_goal(sec: int) -> void:
	if race_on():
		saved.settings = RacePlan.with_field(saved.settings, "goalSec", maxi(0, sec))
		_light_change()


## Whether the plan's optional runs count.
func set_race_optional(on: bool) -> void:
	if race_on():
		saved.settings = RacePlan.with_field(saved.settings, "optional", on)
		_light_change()


## Run a planned run on another day of its own week (RacePlan.with_move: `was` = the day it was planned for; a run
## already on `to` changes places with it; `to` == `was` puts it back). {"ok", "why", "swapped"}. The day's plan,
## Coming up and the Run tab follow; no other week moves.
func move_run(was: String, to: String) -> Dictionary:
	if not race_on():
		return {"ok": false, "why": "There is no plan", "swapped": ""}
	var res = RacePlan.with_move(saved.settings, was, to)
	if bool(res.ok):
		saved.settings = res.settings
		_light_change()
	return {"ok": bool(res.ok), "why": str(res.why), "swapped": str(res.swapped)}


## A best time from before the log for a distance (RunSplits.with_old_best); 0 seconds takes it off.
func set_old_best(id: String, sec: int, when: String) -> void:
	saved.settings = RunSplits.with_old_best(saved.settings, id, sec, when, now_ms())
	_light_change()


## A change no rule reads (the race's goal, the watch's numbers): saved, the day's plan made again, no replay.
func _light_change() -> void:
	saved.updatedAt = now_ms()
	_write()
	_quests = null
	_plan = null
	_ahead = null
	changed.emit()


## A run to log from the plan: the Log tab's run form opens on that day with the distance in (LogSessionForm).
var pending_run = null

func log_planned_run(date: String, distance_m: float) -> void:
	pending_run = {"date": date, "distanceM": distance_m}
	open_log("run")


func watch() -> Array:
	if not (saved.get("watch") is Array):
		saved["watch"] = []
	return saved.watch


## Set a day's watch numbers: {field id: number, or null to take it off} (WatchStats.with_day).
func set_watch(date: String, values: Dictionary) -> void:
	saved["watch"] = WatchStats.with_day(watch(), date, values, Rng.uid("w"), now_ms())
	_light_change()


func remove_watch(id: String) -> void:
	saved["watch"] = WatchStats.without(watch(), id)
	_light_change()


func games() -> Array:
	if not (saved.get("games") is Array):
		saved["games"] = []
	return saved.games


func _games_changed() -> void:
	saved.updatedAt = now_ms()
	_write()
	changed.emit()


func _put_game(g: Dictionary) -> void:
	var list = games()
	for i in range(list.size()):
		if str(list[i].id) == str(g.id):
			list[i] = g
			return
	list.append(g)


## A new game: the two teams as typed (an NFL team when the words say one) on `date`. Returns its id, "" when a
## team has no name.
func add_game(date: String, away_typed: String, home_typed: String) -> String:
	var away = ScoreGame.team_of(away_typed)
	var home = ScoreGame.team_of(home_typed)
	if away == null or home == null:
		return ""
	var g = ScoreGame.new_game(Rng.uid("g"), date if date != "" else today, away, home, now_ms())
	games().append(g)
	game_open = str(g.id)
	_games_changed()
	return str(g.id)


## A game changed: stored, and its workout (the ticked push-ups, ScoreGame.sync_game) made to match. Only a change
## of the workout works the hero out again.
func _game_changed(g: Dictionary) -> void:
	_put_game(g)
	var before = state
	if ScoreGame.sync_game(saved, g, now_ms()):
		_commit()
		announce_unlocks(before)
	else:
		_games_changed()


## A score for "away" or "home". Returns ScoreGame.add_score's {id, joined, reps} ({} for no such game).
func game_score(id: String, team: String, pts: int) -> Dictionary:
	var g = ScoreGame.find(games(), id)
	if g == null:
		return {}
	var r = ScoreGame.add_score(g, team, pts, Rng.uid("p"))
	_game_changed(r.game)
	return {"id": r.id, "joined": r.joined, "reps": r.reps}


func game_remove_score(id: String, sid: String) -> void:
	var g = ScoreGame.find(games(), id)
	if g == null:
		return
	_game_changed(ScoreGame.remove_score(g, sid))


## The game's workout now, or null (ScoreGame: its ticked push-ups are one).
func game_session(id: String):
	return ScoreGame.session_in(saved.sessions, id)


## What ticking (or unticking) a set would change the XP of its game's workout by.
func game_tick_xp(id: String, sid: String, done: bool) -> int:
	var g = ScoreGame.find(games(), id)
	if g == null:
		return 0
	var old = game_session(id)
	return ScoreGame.session_xp(ScoreGame.session_of(ScoreGame.set_done(g, sid, done), old, now_ms())) - ScoreGame.session_xp(old)


## A set of push-ups done (or not): it goes into (or out of) the game's workout. Returns what that changed the
## workout's XP by.
func game_set_done(id: String, sid: String, done: bool) -> int:
	var g = ScoreGame.find(games(), id)
	if g == null:
		return 0
	var one = null
	for s in ScoreGame.sets(g):
		if str(s.id) == sid:
			one = s
	if one == null or bool(one.done) == done:
		return 0
	var xp = game_tick_xp(id, sid, done)
	_game_changed(ScoreGame.set_done(g, sid, done))
	return xp


func game_end(id: String, ended: bool) -> void:
	var g = ScoreGame.find(games(), id)
	if g == null:
		return
	_put_game(ScoreGame.set_ended(g, ended))
	_games_changed()


## Take a game off the list (its workout stays in the log).
func remove_game(id: String) -> void:
	saved.games = games().filter(func(g): return str(g.id) != id)
	if game_open == id:
		game_open = ""
	_games_changed()


## The game the scoreboard shows, or null.
func game_on():
	if game_open != "":
		var g = ScoreGame.find(games(), game_open)
		if g != null:
			return g
	return ScoreGame.current(games(), today)


## Open the Games page on a game.
func open_game(id: String) -> void:
	game_open = id
	go("adventure", "games")


## Books (game/books.gd), as stored: the shelf and the book being read. A
## change saves and redraws; only the pages a bookmark adds go into the
## reading log (set_book_page), and that works the hero out again.
func books() -> Array:
	if not (saved.get("books") is Array):
		saved["books"] = []
	return saved.books


func _books_changed() -> void:
	saved.updatedAt = now_ms()
	_write()
	changed.emit()


## Add books (Books.parse_list rows, or one). A book already there (the same
## title and author) is left as it is. Returns how many were added.
func add_books(items: Array) -> int:
	var have = {}
	for b in books():
		have[Books.key(str(b.title), str(b.author))] = true
		have[Books.key(str(b.title))] = true
	var n = 0
	for it in items:
		if not (it is Dictionary) or Books.clean(it.get("title", "")) == "":
			continue
		var k = Books.key(str(it.title), str(it.get("author", "")))
		if have.has(k) or (str(it.get("author", "")) == "" and have.has(Books.key(str(it.title)))):
			continue
		have[k] = true
		var status = str(it.get("status", "finished"))
		var b = Books.new_book(str(it.title), str(it.get("author", "")), str(it.get("series", "")), int(it.get("num", 0)), int(it.get("pages", 0)),
			status, int(it.get("page", 0)), now_ms() + n, "")
		books().append(b)
		n += 1
	if n > 0:
		_books_changed()
	return n


## The page the reading of a book stopped on, today: the day's pages of it
## change by what the bookmark moved (Books.set_page), and the reading log
## with them. Returns {"delta", "pages" (of this book today), "day" (all the
## day's pages)}, or {} when there is no such book.
## `on` = the day the page was stopped on ("" = today). An EARLIER day works
## too (Books.set_page_on): that day's pages are set from the page, and the
## day after it, when it was already logged, is counted from this page on.
func set_book_page(id: String, page: int, on: String = "") -> Dictionary:
	var b = Books.find(books(), id)
	if b == null:
		return {}
	var date = on if (on != "" and on <= today) else today
	var r = Books.set_page_on(b, page, date)
	var i = books().find(b)
	saved.books[i] = r.book
	var out = {"delta": 0, "pages": int(r.pages), "day": 0}
	var moved = false
	var days = r.deltas.keys()
	days.sort()
	for d in days:
		var e = Reading.entry_on(reading(), str(d))
		var cur = int(e.pages) if e != null else 0
		var want = Reading.clamp_pages(cur + int(r.deltas[d]))
		var now = cur
		if want != cur:
			# (set_reading saves the book with the day's pages)
			now = set_reading(str(d), want)
			moved = true
		if str(d) == date:
			out.delta = now - cur
			out.day = now
	if not moved:
		_books_changed()
	return out


## Finish a book (today), or put it back to being read.
func set_book_finished(id: String, finished: bool) -> void:
	var b = Books.find(books(), id)
	if b == null:
		return
	b.status = "finished" if finished else "reading"
	b.finished = today if finished else ""
	_books_changed()


## Change what is known of a book: {"title", "author", "series", "num", "pages", "page"}.
## The bookmark set here moves no pages (it is where the reading stands, not reading done).
func update_book(id: String, fields: Dictionary) -> void:
	var b = Books.find(books(), id)
	if b == null:
		return
	for k in ["title", "author", "series"]:
		if fields.has(k) and (k != "title" or Books.clean(fields[k]) != ""):
			b[k] = Books.clean(fields[k])
	for k in ["num", "pages", "page"]:
		if fields.has(k):
			b[k] = clampi(int(fields[k]), 0, Books.MAX_PAGE)
	_books_changed()


## Take a book off the shelf. The pages it added to the reading log stay.
func remove_book(id: String) -> void:
	var b = Books.find(books(), id)
	if b == null:
		return
	books().erase(b)
	_books_changed()


## Climbing projects (game/projects.gd), as stored: open, sent and set aside.
func projects() -> Array:
	return saved.projects


func open_projects() -> Array:
	return saved.projects.filter(func(p): return Projects.is_open(p))


## Pick a new project. Returns it, or null when MAX_OPEN are already open.
func add_project(grade: int, yds: String, name: String):
	if open_projects().size() >= Projects.MAX_OPEN:
		return null
	var p = Projects.new_project(grade, yds, name, today)
	saved.projects.append(p)
	saved.updatedAt = now_ms()
	_write()
	changed.emit()
	return p


func _project(id: String):
	for p in saved.projects:
		if str(p.id) == id:
			return p
	return null


## The project is sent: on `date`, in session `session_id` (may be ""). Pays
## Projects.SEND_XP as a claim, so the XP and coins come from the replay.
func send_project(id: String, session_id: String, date: String) -> void:
	var p = _project(id)
	if p == null or str(p.sent) != "":
		return
	p.sent = date if date != "" else today
	p.sessionId = session_id
	p.aside = ""
	var qid = "project:" + id
	if not saved.claims.any(func(c): return str(c.get("questId", "")) == qid):
		saved.claims.append({"id": Rng.uid("q"), "questId": qid, "xp": Projects.SEND_XP, "claimedAt": now_ms(), "date": str(p.sent)})
	_commit()


## Set a project aside (on = true) or bring it back. A sent project brought
## back is open again (its XP stays: it was earned).
func set_project_aside(id: String, on: bool) -> void:
	var p = _project(id)
	if p == null:
		return
	if on:
		p.aside = today
	else:
		if not Projects.is_open(p) and open_projects().size() >= Projects.MAX_OPEN:
			return
		p.aside = ""
		p.sent = ""
		p.sessionId = ""
	saved.updatedAt = now_ms()
	_write()
	changed.emit()


## Rename a project (its words; the grade stays).
func rename_project(id: String, name: String) -> void:
	var p = _project(id)
	if p == null:
		return
	p.name = name.strip_edges()
	saved.updatedAt = now_ms()
	_write()
	changed.emit()


## The reel's project cards for newly logged climbs: "was it your project?"
## for a send of its grade, else how many sessions it has been.
func _project_events(fresh: Array) -> Array:
	var out = []
	var seen = {}
	for s in fresh:
		for p in Projects.sent_in(saved.projects, s):
			if not seen.has(p.id):
				seen[p.id] = true
				out.append({"type": "project", "id": str(p.id), "ask": true, "sessionId": str(s.id), "date": str(s.date)})
	for s in fresh:
		for p in Projects.tried_in(saved.projects, s):
			if not seen.has(p.id):
				seen[p.id] = true
				out.append({"type": "project", "id": str(p.id), "ask": false, "sessionId": str(s.id), "date": str(s.date)})
	return out


## Days a week to aim for with a PT lift.
func set_pt_goal(lift_name: String, per_week: int) -> void:
	var at = Pt.mark_of(saved.pt, lift_name)
	if at == "":
		return
	saved.pt[at]["perWeek"] = clampi(per_week, 1, Pt.MAX_PER_WEEK)
	saved.updatedAt = now_ms()
	_write()
	_quests = null
	_plan = null
	_ahead = null
	changed.emit()


## "(PT)" in front of an exercise name (typed in the Log tab), or the mark the
## phone note left on an exercise, makes that lift a PT lift: the tag comes off
## the name and the lift goes into saved.pt. Called for every session that is saved.
##
## A name typed in the Log tab is also put in the "Movement - Variation" form
## (game/lift_names.gd: "barbell shrug" is saved as Shrug - Barbell), unless it
## is already a lift in the log. The phone note's sessions were named in its
## review already (they carry inboxKey), so their names are kept.
##
## The Log tab's "L+R" key leaves "bothSides" (true / false) on an exercise it
## was touched on: the lift's reps are, or are not, both sides added up
## (Sides). It is stored for the lift under its final name and the flag is
## taken off.
func absorb_pt(session: Dictionary) -> void:
	if str(session.get("discipline", "")) != "lift":
		return
	var typed_here = str(session.get("inboxKey", "")) == ""
	var own = lift_names() if typed_here else []
	var have = {}
	for n in own:
		have[Xp.normalize_exercise(str(n))] = true
	for ex in session.get("exercises", []):
		var tag = Pt.untag(str(ex.get("name", "")))
		var on = bool(tag.pt) or bool(ex.get("pt", false))
		# (the Log tab's PT key switched off on a lift that is PT: no longer PT)
		var off = ex.get("pt") is bool and not bool(ex.pt) and not bool(tag.pt)
		ex.erase("pt")
		var both = ex.get("bothSides")
		ex.erase("bothSides")
		# (the Log tab's ×2 key: weight per dumbbell, two of them; stored for the lift below)
		var pair = ex.get(Pairs.KEY)
		ex.erase(Pairs.KEY)
		var n = str(tag.name).strip_edges()
		if n == "":
			continue
		if typed_here and not have.has(Xp.normalize_exercise(n)):
			n = str(LiftNames.resolve(n, own).name)
		ex["name"] = n
		if on and Pt.mark_of(saved.pt, n) == "":
			saved.pt[Pt.key(n)] = {"name": n, "perWeek": Pt.DEFAULT_PER_WEEK}
		elif off and Pt.mark_of(saved.pt, n) != "":
			saved.pt.erase(Pt.mark_of(saved.pt, n))
		if both is bool and Sides.both(saved.settings, n) != both:
			saved.settings[Sides.KEY] = Sides.with_mark(saved.settings, n, both)
		if pair is bool and Pairs.on(saved.settings, n) != pair:
			saved.settings[Pairs.KEY] = Pairs.with_mark(saved.settings, n, pair)


## Every exercise name in the log, most recent first.
func lift_names() -> Array:
	var out = []
	var seen = {}
	var lifts = saved.sessions.filter(func(x): return str(x.get("discipline", "")) == "lift")
	TTUtil.stable_sort(lifts, func(a, b): return str(a.date) > str(b.date))
	for x in lifts:
		for ex in x.get("exercises", []):
			var k = Xp.normalize_exercise(str(ex.get("name", "")))
			if k != "" and not seen.has(k):
				seen[k] = true
				out.append(str(ex.name))
	return out


## Pages read: [{id, date, pages, createdAt}], one entry per day (see Reading).
func reading() -> Array:
	var r = saved.get("reading")
	return r if r is Array else []


## The Realm's stored progress (game/rpg/rpg_save.gd, RPG_PLAN.md 11.2): fighter
## XP, ore, skills, builds, stages won. The Realm only READS the log; this is
## the one thing it stores. Read it, change a copy (RpgSave), hand it to `set_rpg`.
func rpg() -> Dictionary:
	var v = saved.get("rpg")
	if not (v is Dictionary):
		v = RpgSave.empty()
		saved["rpg"] = v
	return v


## Store the Realm's progress. Saved at once; the hero of the main game is NOT
## worked out again (no rule reads `saved.rpg`: Derive.derive is given its
## input field by field) and `changed` is not emitted, so the plan, the
## missions and every screen of the main game stay as they are. Only
## `rpg_changed` goes out, for the Realm's screens and the tab's dot.
## `quiet`: it is stored and nothing is told (a note the Realm keeps for itself, which changes no screen).
func set_rpg(d: Dictionary, quiet: bool = false) -> void:
	saved["rpg"] = d
	saved.updatedAt = now_ms()
	_write()
	if not quiet:
		rpg_changed.emit()


## Coins to spend (see Wallet).
func coins() -> int:
	return Wallet.balance(state)


func loadout() -> Dictionary:
	return saved.loadout


func active_pet():
	return saved.get("activePet")


## What the hero is DRAWN wearing and walking with: the loadout and the companion, or, while gear is off the screens
## (Items.ON_SCREEN), the starting clothes and no companion. The stored loadout is untouched (its perks still count).
func shown_loadout() -> Dictionary:
	return loadout() if Items.ON_SCREEN else DEFAULT_LOADOUT.duplicate(true)


func shown_pet():
	return active_pet() if Items.ON_SCREEN else null


func weight_unit() -> String:
	return saved.settings.weightUnit


func distance_unit() -> String:
	return saved.settings.distanceUnit


func session_by_id(id):
	if id == null:
		return null
	for s in saved.sessions:
		if s.id == id:
			return s
	return null


func body_by_id(id):
	if id == null:
		return null
	for e in saved.body:
		if e.id == id:
			return e
	return null


## What the missions read from the save (Missions.daily / weekly).
func mission_data() -> Dictionary:
	return {"sessions": saved.sessions, "pt": pt(), "settings": saved.settings, "reading": reading(), "now": today, "body": saved.body}


## {"daily": [...], "weekly": [...], "yesterday": [...]} for today (cached until
## the data changes). The missions are made from the player's own log
## (Missions); "yesterday" holds yesterday's finished missions not claimed yet,
## since a workout is often imported the day after. One claimed today stays in the list (as a DONE row) for the
## rest of the day, so the rows under the thumb do not move when it is claimed (2026-11-29 polish).
func quests() -> Dictionary:
	if _quests == null:
		var data = mission_data()
		var yday = Dates.add_days(today, -1)
		var claimed_today = {}
		for c in saved.claims:
			if str(c.get("date", "")) == today:
				claimed_today[str(c.get("questId", ""))] = true
		_quests = {
			"daily": Missions.daily(today, data, state, saved.claims),
			"weekly": Missions.weekly(Dates.week_key(today), today, data, state, saved.claims),
			"yesterday": Missions.daily(yday, data, state, saved.claims).filter(func(m): return m.done and (not m.claimed or claimed_today.has(str(m.id)))),
		}
		for m in _quests.yesterday:
			m.desc = str(m.desc).replace("today", "yesterday")
	return _quests


## Tomorrow's challenge deck as the day stands now (DayDeck, from tomorrow's prep, else the game's plan for it, and
## the log so far): a preview, the same cards tomorrow will deal unless the log or the prep changes. Cached with the
## missions.
func tomorrow_deck() -> Array:
	var q = quests()
	if not q.has("tomorrowDeck"):
		q["tomorrowDeck"] = Missions.daily(Dates.add_days(today, 1), mission_data(), state, saved.claims).filter(func(m): return bool(m.get("deck", false)))
		for m in q.tomorrowDeck:
			m.desc = str(m.desc).replace("today", "tomorrow").replace("Today", "Tomorrow")
	return q.tomorrowDeck

# ---------------------------------------------------------------------------
# Goals with a date (LiftGoals) and the workout's receipt
# ---------------------------------------------------------------------------

func goals() -> Array:
	if not (saved.get("goals") is Array):
		saved["goals"] = []
	return saved.goals


## Set a goal for a lift: `kg` for `reps` by the day `by`. Returns false when too many are open.
func add_goal(lift_name: String, kg: float, reps: int, by: String) -> bool:
	if lift_name.strip_edges() == "" or kg <= 0.0:
		return false
	if goals().filter(func(g): return str(g.get("done", "")) == "").size() >= LiftGoals.MAX_OPEN:
		return false
	goals().append(LiftGoals.make(lift_name, kg, reps, by, saved.sessions, today, Rng.uid("g")))
	saved.updatedAt = now_ms()
	_write()
	changed.emit()
	return true


func remove_goal(id: String) -> void:
	var before = goals().size()
	saved.goals = goals().filter(func(g): return str(g.id) != id)
	if saved.goals.size() != before:
		saved.updatedAt = now_ms()
		_write()
		changed.emit()


## Goals the log has just reached: marked done, and a card each for the reel.
func _goal_events() -> Array:
	var out = []
	for pair in LiftGoals.newly_done(goals(), saved.sessions):
		var g = saved.goals[int(pair[0])]
		g["done"] = str(pair[1])
		out.append({"type": "goal", "id": str(g.id), "lift": str(g.lift), "kg": float(g.kg), "reps": int(g.reps), "by": str(g.by), "at": str(g.at), "done": str(pair[1])})
	if not out.is_empty():
		_write()
	return out


## The receipt of one lift workout, for the end of the results reel: what each muscle got today and where
## its week stands, the sets, the weight moved and the records. null for a workout of no strength sets.
func receipt_of(s: Dictionary, events: Array):
	var marks = pt()
	var today_w = Dose.window([s], marks, saved.settings, str(s.date), 1)
	var week_w = Dose.window(saved.sessions, marks, saved.settings, str(s.date))
	var parts = []
	for p in Dose.PARTS:
		var got = float(today_w.parts[p].total)
		if got < 0.5:
			continue
		var wk = week_w.parts[p]
		parts.append({"part": p, "name": Dose.part_name(p), "today": got, "week": float(wk.total), "min": float(wk.min), "max": float(wk.max), "mode": str(wk.mode), "state": str(wk.state)})
	if parts.is_empty():
		return null
	parts.sort_custom(func(a, b): return float(a.today) > float(b.today))
	var sets = 0
	var vol = 0.0
	for ex in s.get("exercises", []):
		var real = LiftTrend.real_sets(ex.get("sets", []))
		if Dosage.is_mobility(ex, marks):
			continue
		sets += real.size()
		var pairs = Pairs.n_ex(ex)
		for one in real:
			vol += float(one.get("weightKg", 0)) * int(one.reps) * pairs
		vol += BodyLoad.of_exercise(ex, str(s.date))
	var prs = events.filter(func(e): return str(e.type) == "pr").size()
	return {"type": "receipt", "sessionId": str(s.id), "date": str(s.date), "parts": parts, "sets": sets, "volKg": vol, "prs": prs,
		"durationSec": int(s.get("durationSec", 0)), "heat": Recovery.heat([s], str(s.date))}


## Swap a daily mission for another one (Missions.rerolled): once a day.
func reroll_mission(id: String) -> bool:
	var rr = saved.settings.get(Missions.REROLLS, {})
	if rr is Dictionary and rr.has(today):
		return false
	saved.settings[Missions.REROLLS] = Missions.with_reroll(saved.settings, today, id)
	saved.updatedAt = now_ms()
	_write()
	_quests = null
	changed.emit()
	return true


## The mission a swap of `id` would bring in (Missions.rerolled on today's list), or null when there is none:
## the swap sheet shows the trade before it is made.
func reroll_preview(id: String):
	var list = quests().daily
	var out = Missions.rerolled(list, id, today, mission_data(), state, saved.claims)
	for i in range(mini(list.size(), out.size())):
		if str(list[i].id) == id:
			return out[i] if str(out[i].id) != id else null
	return null


## Is today's swap still there to use?
func reroll_left() -> bool:
	var rr = saved.settings.get(Missions.REROLLS, {})
	return not (rr is Dictionary and rr.has(today))


## What the player will probably do today (Missions.day_plan; cached).
func plan() -> Dictionary:
	if _plan == null:
		_plan = Missions.day_plan(saved.sessions, today, pt(), saved.settings)
	return _plan


var _aim_stats = null
var _aim_stats_at = -1.0

## A lift's note for next time (LiftNotes), "" when it has none.
func lift_note(lift_name: String) -> String:
	return LiftNotes.of(saved.settings, lift_name)


## Store a lift's note ("" takes it off). Nothing is worked out again.
func set_lift_note(lift_name: String, text: String) -> void:
	if LiftNotes.key(lift_name) == "" or LiftNotes.of(saved.settings, lift_name) == text.strip_edges():
		return
	saved.settings[LiftNotes.KEY] = LiftNotes.with_note(saved.settings, lift_name, text, today)
	saved.updatedAt = now_ms()
	_write()
	changed.emit()


## Every lift's stats (LiftLibrary.stats of the whole log), kept until the save changes.
func _stats_now() -> Dictionary:
	if _aim_stats == null or _aim_stats_at != saved.updatedAt:
		_aim_stats = LiftLibrary.stats(saved.sessions)
		_aim_stats_at = saved.updatedAt
	return _aim_stats


## A lift's weight jump (Steps): {"step" (in the player's unit), "kg", "unit", "how": "set" | "log" | "default"}.
func lift_step(lift_name: String) -> Dictionary:
	return Steps.of(saved.settings, lift_name, Steps.history_in(_stats_now(), lift_name))


func lift_step_kg(lift_name: String) -> float:
	return float(lift_step(lift_name).kg)


## What the jump would be with no step of the player's own (from the lift's weights, else the usual one).
func lift_step_auto(lift_name: String) -> Dictionary:
	var bare = saved.settings.duplicate()
	bare[Steps.KEY] = Steps.with_mark(saved.settings, lift_name, 0.0, weight_unit())
	return Steps.of(bare, lift_name, Steps.history_in(_stats_now(), lift_name))


## The player's own weight jump for a lift, in their unit (0: worked out again from its weights).
func set_lift_step(lift_name: String, step: float) -> void:
	if Steps.key(lift_name) == "":
		return
	saved.settings[Steps.KEY] = Steps.with_mark(saved.settings, lift_name, step, weight_unit())
	saved.updatedAt = now_ms()
	_write()
	_quests = null
	_plan = null
	_ahead = null
	changed.emit()


## Copies of a lift's sets that carry what an aim needs to know of the lift (LiftTrend.next_target): its own
## weight jump when that is not the usual one (Steps), and the body weight a rep carries (BodyLoad). The same
## sets when there is nothing to say.
func step_tagged(lift_name: String, sets: Array, date: String = "") -> Array:
	var tagged = Steps.tag_for(sets, saved.settings, _stats_now(), lift_name, Missions._step_kg(weight_unit()), BodyLoad.per_rep(lift_name, today))
	# (and the day's gym's heaviest dumbbells: Gyms.tag_cap)
	return Gyms.tag_cap(tagged, day_gym(date if date != "" else today), lift_name)


## What to aim for on a lift today: {"cap", "sets", "kind"} or null. A lift of the day's plan (or a way of
## doing one) gets the plan's aim (its sets carry the plan's tags: both sides, heavy / light day); any other
## lift with a history one step past its last time.
func aim_for(lift_name: String, both: bool = false):
	var k = Xp.normalize_exercise(lift_name)
	if k == "":
		return null
	var step = Missions._step_kg(weight_unit())
	var p = plan()
	for l in p.get("lifts", []):
		if bool(l.get("pt", false)):
			continue
		if l.has("aimSets") and Xp.normalize_exercise(str(l.name)) == k:
			# (a prepped day: the prep's sets)
			return {"cap": "YOUR PREP", "sets": l.aimSets, "kind": "prep"}
		for o in l.get("options", []):
			if Xp.normalize_exercise(str(o.name)) == k and not bool(o.get("new", false)) and not (o.get("last", []) as Array).is_empty():
				var t = LiftTrend.next_target(o.last, step)
				if str(t.kind) == "none":
					return null
				return {"cap": LiftTrend.aim_cap(t), "sets": t.sets, "kind": str(t.kind)}
	var hist = _stats_now().get(k)
	if hist == null or (hist.history as Array).is_empty():
		return null
	var sets = hist.history[0].sets
	if both or Sides.both(saved.settings, lift_name):
		sets = Sides.tag_sets(sets, 2)
	# (the lift's own weight jump, and the body weight a rep carries)
	sets = step_tagged(lift_name, sets)
	var t2 = LiftTrend.next_target(sets, step)
	if str(t2.kind) == "none":
		return null
	return {"cap": LiftTrend.aim_cap(t2), "sets": t2.sets, "kind": str(t2.kind)}


## Prep a day's workout (game/prep.gd): its lifts, the way of each, its sets and supersets become that day's
## plan. [] takes the prep off (back to the game's plan).
func set_prep(date: String, lifts: Array) -> void:
	update_settings({Prep.KEY: Prep.with_prep(saved.settings, date, lifts, today, now_ms())})


## The day's plan (today's, or a day of Missions.ahead), or null: what a prep starts from.
func plan_on(date: String):
	if date == today:
		return plan()
	# (no further ahead than the day asked for)
	var n = Dates.days_between(today, date)
	if n < 1 or n > Missions.AHEAD_DAYS:
		return null
	for a in ahead(n):
		if str(a.date) == date:
			return a.plan
	return null


## The lifts the player does on the kind of day `date` is (PrepGuess.usual: a push day's for a push day, the most
## done first, as done last at that day's gym), none of `taken`: what to add when one is taken out (2026-12-16).
## [] without a training split or a day kind.
func usual_lifts(date: String, taken: Array = [], limit: int = 8) -> Array:
	var p = plan_on(date)
	var kind = str(p.get("kind", "")) if p != null else ""
	var cycle = Missions.split_cycle(str(saved.settings.get("split", "")))
	if kind == "" or cycle.is_empty():
		return []
	var before = Missions.training_of(saved.sessions).filter(func(s): return str(s.get("date", "")) < date)
	return PrepGuess.usual(before, date, pt(), kind, cycle, saved.settings, Gyms.of_day(saved.settings, date), taken, limit)


## "Push day", "Leg day"... for `date` ("" when it has no kind).
func kind_name_on(date: String) -> String:
	var p = plan_on(date)
	var kind = str(p.get("kind", "")) if p != null else ""
	return str(Missions.KIND_NAMES.get(kind, ""))


## The last sets of `lift_name` before `date` ([] when never done).
func _last_sets_before(lift_name: String, date: String) -> Array:
	var hist = Missions._history_before(sessions(), lift_name, date)
	return hist[0].sets if not hist.is_empty() else []


## A record picked as the goal of `lift_name` on `date` (Prep.with_goal: into the day's prep, made from the
## plan when there is none; set 1 becomes the record). `o` empty takes the goal off.
func prep_goal(lift_name: String, o: Dictionary, date: String = "") -> void:
	var d = today if date == "" else date
	var p = plan_on(d)
	var lifts = p.get("lifts", []) if p != null else []
	update_settings({Prep.KEY: Prep.with_goal(saved.settings, d, lift_name, o, today, lifts, lift_step_kg(lift_name), step_tagged(lift_name, _last_sets_before(lift_name, d)), now_ms())})


## The prepped lift of `planned`'s movement done as `way` on `date` (the equipment there is: Prep.with_way).
func prep_way(planned: String, way: String, date: String = "") -> void:
	var d = today if date == "" else date
	var p = plan_on(d)
	var lifts = p.get("lifts", []) if p != null else []
	update_settings({Prep.KEY: Prep.with_way(saved.settings, d, planned, way, today, lifts, lift_step_kg(way), step_tagged(way, _last_sets_before(way, d)), now_ms())})


## Swap a lift of `date`'s plan for another (Prep.with_swap: the Today card's Swap sheet). The new lift takes its
## place in the day's prep and remembers the one it stands in for. `exact`: its sets as they are (the Log tab's swap).
func swap_lift(planned: String, to: String, date: String = "", exact: Array = []) -> void:
	var d = today if date == "" else date
	var p = plan_on(d)
	var lifts = p.get("lifts", []) if p != null else []
	update_settings({Prep.KEY: Prep.with_swap(saved.settings, d, planned, to, today, lifts, lift_step_kg(to), step_tagged(to, _last_sets_before(to, d)), now_ms(), exact)})


## Take a lift out of `date`'s plan for that day (Prep.without); false when it cannot be (the day's only lift).
func skip_lift(lift_name: String, date: String = "") -> bool:
	var d = today if date == "" else date
	var p = plan_on(d)
	var lifts = p.get("lifts", []) if p != null else []
	var before = JSON.stringify(saved.settings.get(Prep.KEY, {}))
	var after = Prep.without(saved.settings, d, lift_name, today, lifts, Missions._step_kg(weight_unit()), now_ms())
	if JSON.stringify(after) == before:
		return false
	update_settings({Prep.KEY: after})
	return true


## Put a skipped lift back into `date`'s plan (Prep.with_back).
func unskip_lift(lift_name: String, date: String = "") -> void:
	var d = today if date == "" else date
	var p = plan_on(d)
	var lifts = p.get("lifts", []) if p != null else []
	update_settings({Prep.KEY: Prep.with_back(saved.settings, d, lift_name, today, lifts, lift_step_kg(lift_name), step_tagged(lift_name, _last_sets_before(lift_name, d)), now_ms())})


## The lifts skipped on `date` (today by default).
func skipped_on(date: String = "") -> Array:
	return Prep.skipped_of(saved.settings, today if date == "" else date)


## The goal picked for `lift_name` on `date` in its prep ({} when none).
func goal_on(lift_name: String, date: String = "") -> Dictionary:
	var x = Prep.lift_on(saved.settings, today if date == "" else date, lift_name)
	return Prep.goal_of(x)


## The next days as they will probably go (Missions.ahead; cached). Read only:
## nothing of it is stored.
## The days ahead (Missions.ahead). `days`: how many the caller shows: the Hero tab's card asks for its four, so a
## change of the log costs five day plans there, not seven (2026-12-17); the sheet asks for all of them.
func ahead(days: int = Missions.AHEAD_DAYS) -> Array:
	if _ahead == null or (_ahead as Array).size() < days:
		_ahead = Missions.ahead(saved.sessions, today, pt(), saved.settings, days, plan())
	return (_ahead as Array).slice(0, days) if (_ahead as Array).size() > days else _ahead


## How many finished quests are waiting to be claimed (the weekly boss's rewards too).
func claimable_quests() -> int:
	# (Slim, 2026-12-15: no missions on the screens, so no dot)
	if not Slim.GOALS:
		return 0
	var q = quests()
	var n = 0
	var r = boss_rewards()
	for x in q.daily + q.weekly + q.get("yesterday", []) + r.now + r.last:
		if x.done and not x.claimed:
			n += 1
	return n


## THE WEEKLY BOSS (game/weekly_boss.gd, 2026-12-04): this week's record, or null.
func boss():
	return WeeklyBoss.current(state)


## The boss's rewards as missions (WeeklyBoss.missions): {"now": this week's (parts broken, felled, crushed), "last":
## last week's done and not claimed yet (they wait a week, so a boss felled on a Sunday night is paid on Monday)}.
func boss_rewards() -> Dictionary:
	var now = WeeklyBoss.missions(WeeklyBoss.current(state), saved.claims)
	var last = []
	for m in WeeklyBoss.missions(WeeklyBoss.record(state, Dates.add_weeks(Dates.week_key(today), -1)), saved.claims):
		if bool(m.done) and not bool(m.claimed):
			last.append(m)
	return {"now": now, "last": last}


## A lift's days in the whole log ({date, id, sets}), from the stats kept until the save changes.
func lift_history(lift_name: String) -> Array:
	var st = _stats_now().get(Xp.normalize_exercise(lift_name))
	return st.history if st != null else []


## The reel's WEEKLY BOSS card (type "wboss"): for each week a fresh session falls in, the parts it hit, broke, and
## whether the monster fell or was crushed. {"type": "wboss", "week", "monster", "name", "hp", "from" (damage before),
## "to", "parts": [part + {"was" (have before), "broke"}], "felled", "crushed"}.
func _boss_events(before: Dictionary, fresh: Array) -> Array:
	var out = []
	var weeks = {}
	for s in fresh:
		weeks[Dates.week_key(str(s.get("date", today)))] = true
	for wk in weeks:
		var b = WeeklyBoss.record(state, wk)
		if b == null:
			continue
		var a = WeeklyBoss.record(before, wk)
		var was = {}
		if a != null:
			for p in a.parts:
				was[str(p.id)] = p
		var hit = []
		for p in b.parts:
			var old = was.get(str(p.id))
			var had = float(old.have) if old != null else 0.0
			if float(p.have) > had + 0.0001:
				var row = p.duplicate()
				row["was"] = had
				row["broke"] = bool(p.done) and not (old != null and bool(old.done))
				hit.append(row)
		if hit.is_empty():
			continue
		out.append({"type": "wboss", "week": wk, "monster": str(b.monster), "name": str(b.name), "hp": int(b.hp),
			"from": int(a.damage) if a != null else 0, "to": int(b.damage), "parts": hit,
			"felled": bool(b.defeated) and not (a != null and bool(a.defeated)),
			"crushed": bool(b.crushed) and not (a != null and bool(a.crushed))})
	return out


func next_goals(limit: int = 4) -> Array:
	# Not the goals of a discipline kept in the Miscellaneous area (cycling,
	# Misc.SIDE): it is done now and then and is nothing to chase. The ported
	# NextUp is left as it is (the parity tests compare it).
	# Not the campaign's own goals (its trophies, the boss gear, Pebble) while
	# the campaign is off the screens (Campaign.ON_SCREEN): they still unlock
	# from training, but "Defeat Iron Golem" is nothing to chase without a boss
	# to look at.
	var out = []
	for g in NextUp.next_goals(state, 100000):
		if g.get("discipline") != null and Misc.SIDE.has(str(g.discipline)):
			continue
		if not Campaign.ON_SCREEN and Campaign.is_goal_key(g.get("key")):
			continue
		# (gear and companions are off the screens, Items.ON_SCREEN: nothing to chase there)
		if not Items.ON_SCREEN and (str(g.get("key", "")).begins_with("i:") or str(g.get("key", "")).begins_with("p:")):
			continue
		# (a trophy no screen shows: Achievements.shown)
		if str(g.get("key", "")).begins_with("a:") and not Achievements.shown(Achievements.by_id(str(g.key).substr(2))):
			continue
		out.append(g)
		if out.size() >= limit:
			break
	return out


## True when the data folder was redirected with TINY_TITAN_DATA (the automated tests).
func is_test_data() -> bool:
	return OS.get_environment("TINY_TITAN_DATA") != ""


## Where recap pictures are saved: "Tiny Titan" inside the Pictures folder
## (inside the data folder during tests, or when there is no Pictures folder).
func recap_dir() -> String:
	var pics = "" if is_test_data() else OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pics == "":
		return DATA_DIR + "recaps"
	return pics.path_join("Tiny Titan")


## The last recap of each kind the player opened from the Hero tab:
## {"week": Monday key, "month": "YYYY-MM"} (either may be missing).
func recap_seen() -> Dictionary:
	var v = saved.settings.get("recapSeen")
	return v if v is Dictionary else {}


## Remember that a recap was opened, so the Hero tab stops offering it.
## Saved without re-deriving the hero: it does not change the log.
func mark_recap_seen(kind: String, key: String) -> void:
	var seen = recap_seen().duplicate()
	seen[kind] = key
	saved.settings["recapSeen"] = seen
	_write()
	changed.emit()


func now_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


# ---------------------------------------------------------------------------
# Commands (every change to the saved data goes through one of these)
# ---------------------------------------------------------------------------

func set_profile(p: Dictionary) -> void:
	saved.profile = p
	_commit()


func update_profile(patch: Dictionary) -> void:
	if saved.get("profile") == null:
		return
	saved.profile.merge(patch, true)
	_commit()


func update_settings(patch: Dictionary) -> void:
	saved.settings.merge(patch, true)
	_commit()


## A workout being entered in the Log tab is kept in a small file as it
## changes (a phone may close the app between sets). null drops it.
func draft_store(discipline: String, d) -> void:
	var path = DATA_DIR + "draft-%s.json" % discipline
	if d == null:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()


## Today's kept draft of that kind of workout, or null (an older one is dropped).
func draft_load(discipline: String):
	var path = DATA_DIR + "draft-%s.json" % discipline
	if not FileAccess.file_exists(path):
		return null
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary) or str(d.get("day", "")) != today:
		DirAccess.remove_absolute(path)
		return null
	return TTUtil.normalize_json(d)


## Today's lift session (the newest), or null.
func lift_today():
	var out = null
	for s in saved.sessions:
		# (not a game's push-ups: ScoreGame)
		if str(s.get("discipline", "")) == "lift" and str(s.get("date", "")) == today and not ScoreGame.is_game_session(s):
			if out == null or float(s.get("createdAt", 0)) >= float(out.get("createdAt", 0)):
				out = s
	return out


## Stamp a new session with an id, creation time and the perk snapshot.
## `partial` holds discipline, date and the discipline's own fields.
func build_session(partial: Dictionary) -> Dictionary:
	var s = partial.duplicate(true)
	s["id"] = Rng.uid("s")
	if s.get("createdAt") == null:
		s["createdAt"] = now_ms()
	if not s.has("source"):
		s["source"] = "manual"
	# Gear bonuses are per discipline; a misc activity (game/misc.gd) has none.
	s["bonusPct"] = TTUtil.jsround(float(perks.xp.get(s.discipline, 0.0)) * 1000.0) / 1000.0
	s["luckPct"] = TTUtil.jsround(float(perks.luck) * 1000.0) / 1000.0
	return s


## Add sessions to the log and queue the results reel. `hold`: the reel is kept (held_results) until the
## player asks for it, for sessions that arrive by themselves (a run from Strava).
func commit_sessions(new_sessions: Array, title: String, hold: bool = false) -> void:
	if new_sessions.is_empty():
		return
	var before = state
	var ch_before = _challenges_done()
	var marks_was = JSON.stringify([Pairs.marks(saved.settings), Sides.marks(saved.settings)])
	var known = {}
	for s in saved.sessions:
		known[s.id] = true
	var fresh = []
	for s in new_sessions:
		if not known.has(s.id):
			absorb_pt(s)
			fresh.append(s)
			saved.sessions.append(s)
	if fresh.is_empty():
		return
	_learn_gym_kit(fresh)
	_learn_gym_brands(fresh)
	if JSON.stringify([Pairs.marks(saved.settings), Sides.marks(saved.settings)]) != marks_was:
		# The Log tab's ×2 or L+R key changed how this lift's older workouts count (Pairs): the reel compares with
		# the old log counted the new way, so it shows what this workout did, not what the switch did to the others.
		Pairs.use(saved.settings)
		var new_ids = fresh.map(func(s): return s.id)
		before = _derive_of(saved.sessions.filter(func(s): return not new_ids.has(s.id)))
	_commit()
	var events
	if fresh.size() == 1:
		events = Diff.diff_states(before, state, fresh[0])
	else:
		events = Diff.diff_bulk(before, state, fresh)
	# The rules word their record cards in kg and km: in the player's units.
	events = Units.records(events, before.prs, state.prs, settings())
	# (a lift logged as both sides added up: its estimate goes by one side)
	var fresh_ids = fresh.map(func(s): return s.id)
	events = Sides.fix_estimates(events, fresh, saved.sessions.filter(func(s): return not fresh_ids.has(s.id)), settings())
	# (the weekly boss first: every extra added after it goes in front of it, so its card comes after the records)
	if Slim.GOALS:
		events = _with_extras(events, _boss_events(before, fresh))
	events = _with_extras(events, Diff.diff_extras(before, state, fresh[0].discipline if fresh.size() == 1 else null, settings()))
	events = _with_extras(events, _project_events(fresh))
	events = _with_extras(events, _split_events(fresh))
	if Slim.GOALS:
		events = _with_extras(events, _goal_events())
	if fresh.size() == 1 and str(fresh[0].get("discipline", "")) == "lift":
		var olds = saved.sessions.filter(func(s): return not fresh_ids.has(s.id))
		var rr = rep_record_event(fresh[0], olds)
		if rr != null:
			events = _with_extras(events, [rr])
		var bt = beat_event(fresh[0], olds)
		if bt != null:
			events = _with_extras(events, [bt])
	if fresh.size() == 1 and str(fresh[0].get("discipline", "")) == "lift":
		var rc = receipt_of(fresh[0], events)
		if rc != null:
			events = _with_extras(events, [rc])
	if Slim.GOALS:
		events = _with_extras(events, _mission_events(ch_before))
	var ids = []
	for s in fresh:
		ids.append(s.id)
	var res = {"key": ",".join(PackedStringArray(ids)), "events": events, "title": title}
	if fresh.size() == 1 and str(fresh[0].get("discipline", "")) == "lift":
		res["replay"] = replay_moves(fresh[0])
	if hold:
		res["sessions"] = ids
		held_results.append(res)
		changed.emit()
		return
	result_ready.emit(res)


## The reels kept for later (commit_sessions with `hold`), the oldest first: plays one.
func play_held() -> void:
	if held_results.is_empty():
		return
	var res = held_results.pop_front()
	changed.emit()
	result_ready.emit(res)


## Runs from Strava put into the log quietly, many at once (the runs of before: no reel). `add`: run sessions
## (StravaRuns.to_session), `links`: [{"id", "patch"}] for runs already in the log (they get their Strava id
## and what they lack). The save is copied to the backups first. Returns {"added", "linked", "levelWas",
## "level", "trophies" (names earned by it), "m" (metres added)}.
func add_strava_runs(add: Array, links: Array) -> Dictionary:
	var out = {"added": 0, "linked": 0, "levelWas": int(state.levels.hero.level), "level": int(state.levels.hero.level), "trophies": [], "m": 0.0}
	var known = {}
	for s in saved.sessions:
		known[str(s.id)] = true
	var fresh = add.filter(func(x): return x is Dictionary and not known.has(str(x.get("id", ""))))
	var patches = links.filter(func(l): return l is Dictionary and l.get("patch") is Dictionary and not (l.patch as Dictionary).is_empty() and known.has(str(l.get("id", ""))))
	if fresh.is_empty() and patches.is_empty():
		return out
	if FileAccess.file_exists(SAVE_PATH) and fresh.size() + patches.size() > 3:
		DirAccess.copy_absolute(SAVE_PATH, "%s/save-%s-before-strava-%d.json" % [BACKUP_DIR, today, now_ms()])
	var before = state
	for l in patches:
		for i in range(saved.sessions.size()):
			if str(saved.sessions[i].id) == str(l.id):
				var ns = saved.sessions[i].duplicate(true)
				ns.merge(l.patch, true)
				saved.sessions[i] = ns
				out.linked += 1
	for x in fresh:
		saved.sessions.append(x)
		out.added += 1
		out.m += float(x.get("distanceM", 0.0))
	_commit()
	out.level = int(state.levels.hero.level)
	for ach_id in state.achievements:
		if not before.achievements.has(ach_id):
			var a = Achievements.by_id(ach_id)
			if a != null and Achievements.shown(a):
				out.trophies.append(str(a.name))
	return out


## Fields added to sessions already in the log: [{"id", "patch"}] (a run's best splits read from Strava
## afterwards). No rule reads those fields, so with `quiet` nothing is worked out again and no screen is
## redrawn: the save is written and that is all.
func patch_sessions(patches: Array, quiet: bool = true) -> int:
	var n = 0
	for l in patches:
		if not (l is Dictionary) or not (l.get("patch") is Dictionary) or (l.patch as Dictionary).is_empty():
			continue
		for i in range(saved.sessions.size()):
			if str(saved.sessions[i].id) == str(l.get("id", "")):
				var ns = saved.sessions[i].duplicate(true)
				ns.merge(l.patch, true)
				saved.sessions[i] = ns
				n += 1
	if n == 0:
		return 0
	if quiet:
		saved.updatedAt = now_ms()
		_write()
	else:
		_commit()
	return n


## A lift's records to go for today (Challenges.options, from its days before today), cached until the log
## changes. The Log tab's exercise cards show them as keys; the day's challenges are the same.
var _ch_key: String = ""
var _ch_cache: Dictionary = {}

func challenge_options(lift_name: String) -> Array:
	var key = "%s|%s" % [str(saved.get("updatedAt", "")), today]
	if key != _ch_key:
		_ch_key = key
		_ch_cache = {}
	var k = Xp.normalize_exercise(lift_name)
	if k == "":
		return []
	if not _ch_cache.has(k):
		var wu = weight_unit()
		var opts = Challenges.options(lift_name, Missions._history_before(sessions(), lift_name, today), today, lift_step_kg(lift_name), func(kg): return Fmt.fmt_weight(float(kg), wu))
		# (none heavier than today's gym's heaviest dumbbells)
		var g = day_gym(today)
		if Gyms.db_max(g) > 0.0 and GymKit.needs(lift_name).has("dumbbells"):
			opts = opts.filter(func(o): return float(o.get("kg", 0.0)) <= Gyms.db_max(g) + LiftTrend.SAME_KG)
		_ch_cache[k] = opts
	return _ch_cache[k]


## The reel's REP RECORD card (2026-11-27, the user: "you want to see your heaviest go up and that when you
## go for reps you can do more at a given weight, that's how you show progress"): every lift of the session
## that did more reps in a set at a weight than ever before at that weight or heavier (LiftProgress.rep_records;
## the heaviest such weight per lift). {"type": "reprec", "rows": [{"lift", "rung", "reps", "was", "mode",
## "words": "10 reps at 62.5 kg"}]}; null when there is none. A weight never lifted before is the rules'
## weight record (a "pr" card), not this.
func rep_record_event(s: Dictionary, others: Array):
	var wu = weight_unit()
	var rows = []
	var seen = {}
	for e in s.get("exercises", []):
		var sets = LiftTrend.real_sets(e.get("sets", []))
		var nm = str(e.get("name", "")).strip_edges()
		var k = Xp.normalize_exercise(nm)
		if sets.is_empty() or seen.has(k):
			continue
		seen[k] = true
		var before = []
		for o in others:
			if str(o.get("discipline", "")) != "lift" or str(o.date) > str(s.date):
				continue
			for oe in o.get("exercises", []):
				if Xp.normalize_exercise(str(oe.get("name", ""))) == k:
					before.append({"sets": oe.get("sets", [])})
		var recs = LiftProgress.rep_records(sets, before)
		if recs.is_empty():
			continue
		var mode = LiftProgress.mode_of_sets(sets)
		var r = recs[0]
		var words = "%d reps" % int(r.reps) if mode == "bw" else "%d reps at %s" % [int(r.reps), str(LiftViews.rung_fmt(mode, wu).call(r.rung))]
		rows.append({"lift": nm, "rung": float(r.rung), "reps": int(r.reps), "was": int(r.was), "mode": mode, "words": words})
	if rows.is_empty():
		return null
	return {"type": "reprec", "rows": rows}


## The reel's "Beat last time" card for a lift session (LiftProgress, 2026-11-27: progress made a rep at a
## time was never said): every exercise against the last day it was done before, the ones that beat it
## first. {"type": "beat", "beat", "of", "rows": [{"lift", "kind", "words", "sets", "record", "rung_up"}],
## "big": a new step or a best ever among them}; null when nothing beat the time before.
func beat_event(s: Dictionary, others: Array):
	var wu = weight_unit()
	var rows = []
	var beat = 0
	var of = 0
	var seen = {}
	for e in s.get("exercises", []):
		var sets = LiftTrend.real_sets(e.get("sets", []))
		var nm = str(e.get("name", "")).strip_edges()
		var k = Xp.normalize_exercise(nm)
		if sets.is_empty() or seen.has(k):
			continue
		seen[k] = true
		var before = []
		for o in others:
			if str(o.get("discipline", "")) != "lift" or str(o.date) > str(s.date):
				continue
			for oe in o.get("exercises", []):
				if Xp.normalize_exercise(str(oe.get("name", ""))) == k and not LiftTrend.real_sets(oe.get("sets", [])).is_empty():
					before.append({"date": str(o.date), "sets": oe.sets})
		before.sort_custom(func(a, b): return str(a.date) > str(b.date))
		var ch = LiftProgress.change(sets, before, LiftViews.rung_fmt(LiftProgress.mode_of_sets(sets), wu))
		if str(ch.kind) == "first" or str(ch.kind) == "none":
			continue
		of += 1
		if str(ch.kind) == "up":
			beat += 1
		rows.append({"lift": nm, "kind": str(ch.kind), "words": str(ch.words), "sets": LiftHistory.describe_sets(sets, func(kg): return Fmt.fmt_weight(float(kg), wu)),
			"record": bool(ch.record), "rung_up": bool(ch.rung_up)})
	if beat == 0:
		return null
	var order = {"up": 0, "same": 1, "down": 2}
	rows.sort_custom(func(a, b): return int(order.get(a.kind, 3)) < int(order.get(b.kind, 3)))
	return {"type": "beat", "beat": beat, "of": of, "rows": rows, "big": rows.any(func(r): return str(r.kind) == "up" and (bool(r.record) or bool(r.rung_up)))}


## Record cards for the reel: a run's time over a distance (its best mile,
## 5K... typed as a split, or the run itself) that beats the best before it
## (game/run_splits.gd). A first time over a distance is no record yet.
func _split_events(fresh: Array) -> Array:
	var out = []
	var fresh_ids = {}
	for s in fresh:
		fresh_ids[s.id] = true
	var du = distance_unit()
	for r in RunSplits.records(saved.sessions.filter(func(s): return not fresh_ids.has(s.id)), fresh):
		out.append({"type": "pr", "icon": str(TT.DISCIPLINE_META.run.icon), "title": "%s!" % str(RunSplits.by_id(str(r.id)).best),
			"detail": "%s (was %s) · %s" % [RunSplits.fmt_time(int(r.sec)), RunSplits.fmt_time(int(r.was)), Fmt.fmt_pace(RunSplits.pace(str(r.id), float(r.sec)), du)]})
	return out


## The workout replay of a lift session (the results reel's hero acts it out):
## up to REPLAY_MAX exercises as {move, variation, sets (in words), pose, n, vol}.
const REPLAY_MAX = 5
func replay_moves(session: Dictionary) -> Array:
	var wu = weight_unit()
	var fw = func(kg): return Fmt.fmt_weight(float(kg), wu)
	var out = []
	for ex in session.get("exercises", []):
		var sets = LiftTrend.real_sets(ex.get("sets", []))
		if sets.is_empty():
			continue
		var vol = 0.0
		var pairs = Pairs.n_ex(ex)
		for st in sets:
			vol += float(st.get("weightKg", 0.0)) * float(st.get("reps", 0)) * pairs
		vol += BodyLoad.of_exercise(ex, str(session.get("date", "")))
		var sp = LiftNames.split(str(ex.get("name", "")))
		out.append({"move": str(sp.move), "variation": str(sp.variation), "sets": LiftHistory.describe_sets(sets, fw),
			"pose": Missions.pose_of(str(ex.get("name", ""))), "n": sets.size(), "vol": vol})
		if out.size() >= REPLAY_MAX:
			break
	return out


func update_session(session: Dictionary) -> void:
	absorb_pt(session)
	for i in range(saved.sessions.size()):
		if saved.sessions[i].id == session.id:
			saved.sessions[i] = session
	_commit()


func delete_session(id) -> void:
	# (a run that came from Strava and is taken out here stays out: a sync does not bring it back)
	var was = session_by_id(id)
	if was != null and StravaRuns.id_text(was.get("stravaId")) != "":
		saved.settings = StravaRuns.with_gone(saved.settings, was.get("stravaId"))
	saved.sessions = saved.sessions.filter(func(x): return x.id != id)
	held_results = held_results.filter(func(r): return not (r.get("sessions", []) as Array).has(id))
	_commit()


## Add a body check-in and queue its results reel.
func commit_body(entry: Dictionary) -> void:
	for e in saved.body:
		if e.id == entry.id:
			return
	var before = state
	saved.body.append(entry)
	_commit()
	result_ready.emit({"key": entry.id, "events": _with_extras(Diff.diff_body(before, state, entry), Diff.diff_extras(before, state)), "title": "Checked in!"})


## Today's weight, straight from the Hero tab's BODY card (2026-12-17): no form and no results reel. The weight goes
## into today's check-in when there is one (its photos, body fat and note stay), else a check-in with only the weight
## is added. {"ok", "why", "updated" (today's check-in was there), "kg"}; trophies it earns are said as toasts.
func quick_weigh(kg: float) -> Dictionary:
	if kg < 20.0 or kg > 400.0:
		return {"ok": false, "why": "That weight does not look right", "updated": false, "kg": kg}
	var w = TTUtil.jsround(kg * 100.0) / 100.0
	var mine = null
	for e in saved.body:
		if str(e.get("date", "")) == today and (mine == null or float(e.get("createdAt", 0)) > float(mine.get("createdAt", 0))):
			mine = e
	var before = state
	if mine != null:
		if absf(float(mine.get("weightKg", 0.0)) - w) < 0.005:
			return {"ok": true, "why": "", "updated": true, "kg": w, "same": true}
		var e2 = (mine as Dictionary).duplicate(true)
		e2["weightKg"] = w
		for i in range(saved.body.size()):
			if saved.body[i].id == mine.id:
				saved.body[i] = e2
	else:
		saved.body.append({"id": Rng.uid("b"), "date": today, "createdAt": now_ms(), "weightKg": w})
	_commit()
	announce_unlocks(before)
	return {"ok": true, "why": "", "updated": mine != null, "kg": w}


func update_body(entry: Dictionary) -> void:
	for i in range(saved.body.size()):
		if saved.body[i].id == entry.id:
			saved.body[i] = entry
	_commit()
	_prune_photos()


func delete_body(id) -> void:
	saved.body = saved.body.filter(func(x): return x.id != id)
	_commit()
	_prune_photos()


## Claim a finished quest (a quest Dictionary from `quests()`). `quiet`: no sound and no toast (the perfect
## day's chest has a moment of its own).
func claim_quest(q: Dictionary, quiet: bool = false) -> void:
	for c in saved.claims:
		if c.questId == q.id:
			return
	saved.claims.append({"id": Rng.uid("q"), "questId": q.id, "xp": q.xp, "claimedAt": now_ms(), "date": today})
	_commit()
	if quiet:
		return
	Sfx.claim()
	if Items.ON_SCREEN:
		toast("+%s XP, +%s coins — %s" % [Xp.fmt_int(q.xp), Xp.fmt_int(Wallet.xp_coins(q.xp)), q.title], "good", "gift")
	else:
		toast("+%s XP — %s" % [Xp.fmt_int(q.xp), Icons.strip_emoji(str(q.title))], "good", "gift")


## The ids of the challenge missions (a lift's records to set) of today and yesterday that are done.
func _challenges_done() -> Dictionary:
	var out = {}
	var q = quests()
	for m in q.daily + q.get("yesterday", []):
		if bool(m.get("challenge", false)) and bool(m.done):
			out[str(m.id)] = true
	return out


## A MISSION DONE card for the reel (2026-11-29 polish) for each challenge this workout finished: the mission,
## the record it set and its reward, with a Claim key on the card.
func _mission_events(done_before: Dictionary) -> Array:
	var out = []
	var q = quests()
	for m in q.daily + q.get("yesterday", []):
		if not bool(m.get("challenge", false)) or not bool(m.done) or bool(m.claimed) or done_before.has(str(m.id)):
			continue
		var hit = m.get("hit", [])
		var words = ""
		for o in m.get("options", []):
			if hit is Array and hit.has(str(o.get("type", ""))):
				words = "%s: %s" % [str(o.get("title", "")), str(o.get("chip", o.get("words", "")))]
				break
		if words == "" and hit is Array and hit.has("first"):
			words = "First time: %s" % Missions.short_name(str(m.get("lift", "")))
		elif words == "" and hit is Array and hit.has("record"):
			words = "%s: a new record" % Missions.short_name(str(m.get("lift", "")))
		elif words == "" and hit is Array and hit.has("beat"):
			words = "%s: beat its last time" % Missions.short_name(str(m.get("lift", "")))
		out.append({"type": "mission", "id": str(m.id), "title": str(m.title), "xp": int(m.xp), "lift": str(m.get("lift", "")),
			"words": words, "icon": str(m.get("icon", "")), "discipline": m.get("discipline")})
	return out


## Claim several finished missions at once (the "Collect all" key): one save, one sound, one toast. Returns
## the XP claimed.
func claim_quests(list: Array) -> int:
	var have = {}
	for c in saved.claims:
		have[str(c.questId)] = true
	var xp = 0
	var coins = 0
	var n = 0
	for q in list:
		if have.has(str(q.id)) or not bool(q.done):
			continue
		have[str(q.id)] = true
		saved.claims.append({"id": Rng.uid("q"), "questId": q.id, "xp": q.xp, "claimedAt": now_ms(), "date": today})
		xp += int(q.xp)
		coins += Wallet.xp_coins(q.xp)
		n += 1
	if n == 0:
		return 0
	_commit()
	Sfx.claim()
	if Items.ON_SCREEN:
		toast("+%s XP, +%s coins — %d missions" % [Xp.fmt_int(xp), Xp.fmt_int(coins), n], "good", "gift")
	else:
		toast("+%s XP — %d rewards" % [Xp.fmt_int(xp), n], "good", "gift")
	return xp


## Reel events with the bounty card right after the boss cards and the coins last.
func _with_extras(events: Array, extras: Array) -> Array:
	var out: Array = events.duplicate()
	var at: int = 0
	for i in range(out.size()):
		if ["xp", "import", "bodyxp", "boss"].has(out[i].type):
			at = i + 1
	for e in extras:
		if ["bounty", "wboss", "pr", "project", "goal", "beat", "reprec"].has(str(e.type)):
			out.insert(at, e)
			at += 1
		else:
			out.append(e)
	return out


## Buy a shop item with coins. Returns "" when bought, else why not
## ("owned" | "level" | "coins" | "unknown"). Nothing is charged twice:
## the purchase is a line in the save and the coins are counted from the log.
func buy_item(id: String) -> String:
	var it = Items.by_id(id)
	if it == null or not Wallet.is_shop(it):
		return "unknown"
	var check = Wallet.can_buy(state, it, Dates.week_key(today))
	if not check.ok:
		return check.why
	var before = state
	saved.purchases.append({"id": Rng.uid("b"), "itemId": id, "cost": int(check.price), "at": now_ms(), "date": today})
	_commit()
	announce_unlocks(before)
	return ""


## Toasts for what the state has now and `before` did not: trophies, gear,
## companions and levels. For changes that have no results reel of their own
## (the shop, reading).
func announce_unlocks(before: Dictionary) -> void:
	for ach_id in state.achievements:
		if not before.achievements.has(ach_id):
			var a = Achievements.by_id(ach_id)
			if a != null:
				toast("Trophy: %s (+%s XP)" % [a.name, Xp.fmt_int(a.xp)], "good", "trophy")
	for item_id in (state.items if Items.ON_SCREEN else {}):
		if not before.items.has(item_id) and str(state.items[item_id].get("how", "")) != "shop":
			var it = Items.by_id(item_id)
			if it != null:
				toast("New gear: %s" % it.name, "good", "chest")
	for pet_id in (state.pets if Items.ON_SCREEN else {}):
		if not before.pets.has(pet_id):
			var p = Pets.by_id(pet_id)
			if p != null:
				toast("%s the %s joined you" % [p.name, p.species], "good", "paw")
	if int(state.levels.hero.level) > int(before.levels.hero.level):
		toast("Hero level %d!" % int(state.levels.hero.level), "good", "star")
	var read_lv = int(Reading.level_of(state).level)
	if read_lv > int(Reading.level_of(before).level):
		toast("Reading level %d!" % read_lv, "good", "book")


## Add `pages` to what was read on `date` ("" = today); a negative number takes
## pages back. Returns the day's new number of pages.
func add_reading(pages: int, date: String = "") -> int:
	var day = today if date == "" else date
	var e = Reading.entry_on(reading(), day)
	var cur = int(e.pages) if e != null else 0
	return set_reading(day, cur + pages)


## Pages read that came from the phone note: added to the day, and remembered
## under the note entry's `key`. With `replaces_key` (the key of the same line
## before it was edited) the day changes by the difference.
func import_reading(date: String, pages: int, key: String, replaces_key: String = "") -> void:
	var log = reading()
	var day = date
	var e = Reading.entry_on(log, day)
	var old_pages = 0
	if replaces_key != "":
		var was = Reading.entry_with_key(log, replaces_key)
		if was != null and str(was.date) == day:
			old_pages = int(was.inbox.get(replaces_key, 0))
	var cur = int(e.pages) if e != null else 0
	var record = e.inbox.duplicate() if (e != null and e.get("inbox") is Dictionary) else {}
	record.erase(replaces_key)
	record[key] = int(record.get(key, 0)) + pages
	var before = state
	saved["reading"] = Reading.with_day(log, day, maxi(1, cur - old_pages + pages), Rng.uid("r"), now_ms(), record)
	_commit()
	announce_unlocks(before)


## Set the pages read on a day (0 takes the day out of the log). Returns the
## day's pages. Unlocks are announced as toasts: reading has no results reel.
func set_reading(date: String, pages: int) -> int:
	var want = Reading.clamp_pages(pages)
	var e = Reading.entry_on(reading(), date)
	if (int(e.pages) if e != null else 0) == want:
		return want
	var before = state
	saved["reading"] = Reading.with_day(reading(), date, want, Rng.uid("r"), now_ms())
	_commit()
	announce_unlocks(before)
	return want


func equip(slot: String, id) -> void:
	saved.loadout[slot] = id
	_commit()


## Phone inbox settings ({source, imported, lastChecked, auto, names}). Saved
## without re-deriving the hero: none of it changes the log.
func update_inbox(patch: Dictionary) -> void:
	saved.inbox.merge(patch, true)
	_write()


func set_active_pet(id) -> void:
	saved.activePet = id
	_commit()


## Replace the whole saved state (import / tests). `data` must come from `parse_saved` or `empty_saved`.
func replace_all(data: Dictionary) -> void:
	saved = data
	_photo_cache.clear()
	_commit()
	nav_changed.emit()


## The save as merged with the phone's (or the PC's) copy (app/cloud_sync.gd):
## taken on like a load, without counting as a change made here. False (and
## nothing changed) when it is not a save.
func apply_synced(data: Dictionary) -> bool:
	var parsed = parse_saved(data)
	if parsed == null:
		return false
	var had_profile = has_profile()
	saved = parsed
	_photo_cache.clear()
	_write()
	_recompute()
	changed.emit()
	if had_profile != has_profile():
		nav_changed.emit()
	return true


## Progress photos were fetched from the other device (app/cloud_sync.gd): the
## screens showing an empty frame are drawn again.
func photos_arrived() -> void:
	_photo_cache.clear()
	changed.emit()


## Wipe everything (Settings → reset). Photos are deleted too.
func reset_all() -> void:
	# The kept drafts go too ("battle": a fight of the Realm left half way).
	for d in ["lift", "climb", "battle"]:
		draft_store(d, null)
	saved = empty_saved()
	_commit()
	_prune_photos()
	tab = "home"
	nav_changed.emit()


# ---------------------------------------------------------------------------
# Navigation
# ---------------------------------------------------------------------------

## Switch tab. `sub` optionally picks the Adventure / Journey sub-tab.
func go(to_tab: String, sub = null) -> void:
	# (a tab that is off the screens, Items.ON_SCREEN / RpgDefs.ON_SCREEN: the Hero tab instead)
	if (to_tab == "armory" and not Items.ON_SCREEN) or (to_tab == "realm" and not RpgDefs.ON_SCREEN):
		to_tab = "home"
		sub = null
	tab = to_tab
	if sub != null:
		if to_tab == "adventure":
			adventure_tab = sub
		elif to_tab == "journey":
			journey_tab = sub
		elif to_tab == "run":
			run_tab = sub
	nav_changed.emit()


## Open the Log tab. discipline: null (picker), "lift" | "climb" | "run" | "ride" | "body".
## Pass `edit_id` to edit an existing session (or body check-in when discipline is "body").
func open_log(discipline = null, edit_id = null) -> void:
	log_discipline = discipline
	editing_session_id = null
	editing_body_id = null
	if edit_id != null:
		if discipline == "body":
			editing_body_id = edit_id
		else:
			editing_session_id = edit_id
	tab = "log"
	nav_changed.emit()


## Go to the Armory with the shop open.
func open_shop() -> void:
	if not Items.ON_SCREEN:
		return
	armory_tab_request = "shop"
	tab = "armory"
	nav_changed.emit()


func set_adventure_tab(t: String) -> void:
	adventure_tab = t
	nav_changed.emit()


func set_journey_tab(t: String) -> void:
	journey_tab = t
	nav_changed.emit()


func set_run_tab(t: String) -> void:
	run_tab = t
	nav_changed.emit()


## kind: "info" | "good" | "bad". icon: an Icons name ("" for the default).
func toast(text: String, kind: String = "info", icon: String = "") -> void:
	toast_requested.emit(text, kind, icon)


# ---------------------------------------------------------------------------
# Progress photos (files in user://photos, never inside the save file)
# ---------------------------------------------------------------------------

func photo_path(id: String) -> String:
	return "%s/%s.jpg" % [PHOTO_DIR, id]


func has_photo(id) -> bool:
	return id != null and FileAccess.file_exists(photo_path(str(id)))


## Copy a picture from disk into the game (downscaled). Returns the new photo id, or "" on failure.
func import_photo(source_path: String) -> String:
	var img = Image.load_from_file(source_path)
	if img == null or img.is_empty():
		return ""
	return _store_image(img)


## Picture bytes (jpg, png or webp, judged by `name`'s extension) -> Image, or null.
func decode_image(bytes: PackedByteArray, name: String):
	var order = ["jpg", "png", "webp"]
	var ext = name.get_extension().to_lower()
	if ext == "jpeg":
		ext = "jpg"
	if order.has(ext):
		order.erase(ext)
		order.push_front(ext)
	for kind in order:
		var img = Image.new()
		var err = ERR_FILE_UNRECOGNIZED
		match kind:
			"jpg":
				err = img.load_jpg_from_buffer(bytes)
			"png":
				err = img.load_png_from_buffer(bytes)
			"webp":
				err = img.load_webp_from_buffer(bytes)
		if err == OK and not img.is_empty():
			return img
	return null


## Why the last photo import failed, in words ("" when it worked).
var photo_error: String = ""


## Store picture bytes (the phone note, the phone's camera or library) as a photo. Returns the new id, or "" on
## failure (`photo_error` says why). A JPEG no longer than PHOTO_MAX_SIDE is stored AS IT IS, nothing decoded or
## made again (2026-11-28: on the iPhone a second and third photo failed with "Could not read that image (jpeg,
## 373 KB)": opening, shrinking and saving a 1600 px picture took about 60 MB more of the game's memory, which a
## phone may refuse; the phone's page now hands over a JPEG at PHOTO_MAX_SIDE, see LogBodyForm.PHOTO_SIDE).
func import_photo_bytes(bytes: PackedByteArray, name: String) -> String:
	photo_error = ""
	var dims = WebFiles.jpeg_size(bytes)
	if dims.x > 0 and maxi(dims.x, dims.y) <= PHOTO_MAX_SIDE:
		var id = _new_photo_id()
		var f = FileAccess.open(photo_path(id), FileAccess.WRITE)
		if f == null:
			photo_error = "it could not be saved (error %d)" % FileAccess.get_open_error()
			return ""
		f.store_buffer(bytes)
		f.close()
		return id
	var img = decode_image(bytes, name)
	if img == null:
		photo_error = "the game could not open it" + (" (%dx%d)" % [dims.x, dims.y] if dims.x > 0 else "")
		return ""
	return _store_image(img)


func _new_photo_id() -> String:
	return Rng.uid("p").replace("_", "").replace("-", "").to_lower()


func _store_image(img: Image) -> String:
	var w = img.get_width()
	var h = img.get_height()
	var longest = max(w, h)
	if longest > PHOTO_MAX_SIDE:
		var k = float(PHOTO_MAX_SIDE) / float(longest)
		img.resize(maxi(1, int(round(w * k))), maxi(1, int(round(h * k))), Image.INTERPOLATE_LANCZOS)
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	var id = _new_photo_id()
	var err = img.save_jpg(photo_path(id), 0.85)
	if err != OK:
		photo_error = "it could not be saved (error %d)" % err
		return ""
	return id


## Let go of the photos shown (a phone short of memory takes a new photo better without them; they load again
## when they are shown).
func forget_photo_textures() -> void:
	_photo_cache.clear()


## The photo as a texture (cached), or null when the file is missing.
func photo_texture(id):
	if id == null:
		return null
	var key = str(id)
	if _photo_cache.has(key):
		return _photo_cache[key]
	if not FileAccess.file_exists(photo_path(key)):
		return null
	var img = Image.load_from_file(photo_path(key))
	if img == null or img.is_empty():
		return null
	var tex = ImageTexture.create_from_image(img)
	if _photo_cache.size() > 24:
		_photo_cache.clear()
	_photo_cache[key] = tex
	return tex


func referenced_photo_ids() -> Array:
	var ids = []
	for e in saved.body:
		var photos = e.get("photos")
		if photos is Dictionary:
			for k in photos:
				if photos[k] != null and str(photos[k]) != "":
					ids.append(str(photos[k]))
	return ids


## Delete photo files that no check-in refers to any more.
func _prune_photos() -> void:
	var keep = {}
	for id in referenced_photo_ids():
		keep[id] = true
	var d = DirAccess.open(PHOTO_DIR)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".jpg") and not keep.has(f.get_basename()):
			d.remove(f)
			_photo_cache.erase(f.get_basename())


# ---------------------------------------------------------------------------
# Backups
# ---------------------------------------------------------------------------

## Write a backup file anyone can keep (same format as the web app's export,
## photos included). Returns "" on success or an error message.
## Without photos (`with_photos` false) the file is the log alone: small, and
## the photos already on a device stay when it is restored there.
func export_backup(path: String, with_photos: bool = true) -> String:
	var out = saved.duplicate(true)
	if with_photos:
		var photos = {}
		for id in referenced_photo_ids():
			if FileAccess.file_exists(photo_path(id)):
				var bytes = FileAccess.get_file_as_bytes(photo_path(id))
				photos[id] = "data:image/jpeg;base64," + Marshalls.raw_to_base64(bytes)
		out["photos"] = photos
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Could not write to that location."
	f.store_string(JSON.stringify(out, "  "))
	f.close()
	return ""


## A backup file was made on this device just now (Settings -> Export backup):
## remembered next to the save, for "last backed up" and the reminder.
func note_backup(with_photos: bool = true) -> void:
	var info = backup_info()
	info["at"] = now_ms()
	info["updatedAt"] = saved.get("updatedAt", 0)
	if with_photos:
		# Which photos that file holds, and of what day it is.
		info["photoIds"] = photos_here()
		info["photosDay"] = today
	var f = FileAccess.open(DATA_DIR + "backup.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(info))
		f.close()
	changed.emit()


## The photos the log names that are on this device.
func photos_here() -> Array:
	return referenced_photo_ids().filter(func(id): return FileAccess.file_exists(photo_path(id)))


## The photos the log names that are NOT on this device (a log restored without them).
func photos_missing() -> Array:
	return referenced_photo_ids().filter(func(id): return not FileAccess.file_exists(photo_path(id)))


## Photos on this device that are in no backup file made here yet.
func photos_unsaved() -> Array:
	var ids = backup_info().get("photoIds", [])
	var kept = {}
	if ids is Array:
		for id in ids:
			kept[str(id)] = true
	return photos_here().filter(func(id): return not kept.has(str(id)))


## How many photos a backup (from read_backup) holds that are missing here.
func photos_to_take(backup: Dictionary) -> int:
	var photos = backup.get("photos", {})
	return photos_missing().filter(func(id): return photos.has(id)).size()


## Take only the photos missing here out of a backup; the log stays as it is.
## Returns how many were added.
func take_photos(backup: Dictionary) -> int:
	var photos = backup.get("photos", {})
	var n = 0
	for id in photos_missing():
		if photos.has(id) and _store_photo_text(str(id), str(photos[id])):
			n += 1
	if n > 0:
		_photo_cache.clear()
		changed.emit()
	return n


func _store_photo_text(id: String, v: String) -> bool:
	var comma = v.find(",")
	if v.begins_with("data:") and comma > 0:
		v = v.substr(comma + 1)
	var bytes = Marshalls.base64_to_raw(v)
	if bytes.is_empty():
		return false
	var f = FileAccess.open(photo_path(id), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return true


## {"at": ms, "updatedAt": the save's updatedAt then}, or {} when none was made here.
func backup_info() -> Dictionary:
	var path = DATA_DIR + "backup.json"
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## Days since a backup file was last made here; -1 when never.
func backup_age_days() -> int:
	var at = float(backup_info().get("at", 0))
	if at <= 0.0:
		return -1
	return maxi(0, int((float(now_ms()) - at) / 86400000.0))


## "today", "3 days ago", "never".
func backup_age_text() -> String:
	var d = backup_age_days()
	if d < 0:
		return "never"
	if d == 0:
		return "today"
	return "yesterday" if d == 1 else "%d days ago" % d


## Is it time to remind the player: there is a log to lose, it changed since the
## last backup file, and that was BACKUP_EVERY_DAYS ago or more (or never).
func backup_due() -> bool:
	if not has_profile() or saved.sessions.size() + saved.body.size() < 3:
		return false
	var info = backup_info()
	if info.is_empty():
		return true
	if float(saved.get("updatedAt", 0)) <= float(info.get("updatedAt", 0)):
		return false
	return backup_age_days() >= BACKUP_EVERY_DAYS


## Read a backup file. Returns {"ok": bool, "error": String, "sessions": int, "body": int, "data": parsed}.
## Nothing is changed until `apply_backup(result)` is called.
func read_backup(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "File not found."}
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	var parsed = parse_saved(raw)
	if parsed == null:
		return {"ok": false, "error": "That is not a Tiny Titan backup."}
	var photos = {}
	if raw is Dictionary and raw.get("photos") is Dictionary:
		photos = raw.photos
	return {"ok": true, "error": "", "sessions": parsed.sessions.size(), "body": parsed.body.size(), "data": parsed, "photos": photos}


## Replace the current data with a backup returned by `read_backup`. Returns the number of photos restored.
func apply_backup(backup: Dictionary) -> int:
	var n = 0
	var photos = backup.get("photos", {})
	for id in photos:
		if _store_photo_text(str(id), str(photos[id])):
			n += 1
	_photo_cache.clear()
	for d in ["lift", "climb", "battle"]:
		draft_store(d, null)
	saved = backup.data
	_commit()
	tab = "home"
	nav_changed.emit()
	return n


# ---------------------------------------------------------------------------
# Saving / loading
# ---------------------------------------------------------------------------

static func empty_saved() -> Dictionary:
	# The training focus (game/dose.gd) is ON unless switched off: a save that
	# never chose gets "Upper body first" (the user asked for the plan to work
	# that way and then found nothing had changed, 2026-11-22). "" = From my log.
	var settings = TT.DEFAULT_SETTINGS.duplicate(true)
	settings["focus"] = "upper"
	# (2026-12-15) The day's lifts are guessed from the player's own last days of that kind (PrepGuess).
	settings["guess"] = "recent"
	return {
		"profile": null,
		"settings": settings,
		"sessions": [],
		"claims": [],
		"body": [],
		"purchases": [],
		"reading": [],
		"loadout": DEFAULT_LOADOUT.duplicate(true),
		"activePet": null,
		"strava": {"lastSyncAt": null, "athleteName": null},
		"updatedAt": 0,
		"inbox": {"source": "", "imported": {}, "lastChecked": 0, "auto": true, "names": {}},
		"pt": {},
		"projects": [],
		"todos": [],
		"books": [],
		"games": [],
		"goals": [],
		"watch": [],
		"rpg": RpgSave.empty(),
	}


## Validate a parsed JSON value into a saved-state Dictionary, or null when it is not one.
static func parse_saved(raw):
	if not (raw is Dictionary) or not (raw.get("sessions") is Array):
		return null
	var o = TTUtil.normalize_json(raw)
	var out = empty_saved()
	if o.get("profile") is Dictionary:
		out.profile = o.profile.duplicate(true)
	if o.get("settings") is Dictionary:
		out.settings.merge(o.settings, true)
	for s in o.sessions:
		if s is Dictionary and s.get("id") is String and s.get("discipline") is String:
			out.sessions.append(s)
	if o.get("claims") is Array:
		for c in o.claims:
			if c is Dictionary and c.has("questId"):
				out.claims.append(c)
	if o.get("body") is Array:
		for b in o.body:
			if b is Dictionary and b.get("id") is String:
				out.body.append(b)
	if o.get("purchases") is Array:
		for p in o.purchases:
			if p is Dictionary and p.get("itemId") is String and (p.get("at") is int or p.get("at") is float) and (p.get("cost") is int or p.get("cost") is float):
				out.purchases.append({"id": str(p.get("id", "")), "itemId": p.itemId, "cost": int(p.cost), "at": int(p.at), "date": str(p.get("date", ""))})
	out.reading = Reading.parse_log(o.get("reading"))
	out.projects = Projects.parse(o.get("projects"))
	out.todos = Todos.parse(o.get("todos"))
	out.books = Books.parse(o.get("books"))
	out.games = ScoreGame.parse(o.get("games"))
	# (the first scoreboards paid XP claims; their push-ups are workouts now: ScoreGame.migrate)
	ScoreGame.migrate(out)
	out["goals"] = LiftGoals.parse(o.get("goals"))
	out["watch"] = WatchStats.parse(o.get("watch"))
	# (a Realm played under the first season's rules starts again once, its progress kept: RpgSave.new_season)
	out.rpg = RpgSave.new_season(o.get("rpg"))
	if o.get("loadout") is Dictionary:
		out.loadout = o.loadout.duplicate(true)
	if o.get("activePet") is String:
		out.activePet = o.activePet
	if o.get("updatedAt") is int or o.get("updatedAt") is float:
		out.updatedAt = int(o.updatedAt)
	var ib = o.get("inbox")
	if ib is Dictionary:
		if ib.get("source") is String:
			out.inbox.source = ib.source
		if ib.get("imported") is Dictionary:
			for k in ib.imported:
				if ib.imported[k] is int or ib.imported[k] is float:
					out.inbox.imported[str(k)] = int(ib.imported[k])
		if ib.get("lastChecked") is int or ib.get("lastChecked") is float:
			out.inbox.lastChecked = int(ib.lastChecked)
		if ib.get("auto") is bool:
			out.inbox.auto = ib.auto
		if ib.get("autoImport") is bool:
			out.inbox["autoImport"] = ib.autoImport
		# (physical therapy lifts are read below, after the inbox)
		# What the player decided a typed lift name means ("" = a lift of its own).
		if ib.get("names") is Dictionary:
			for k in ib.names:
				if ib.names[k] is String:
					out.inbox.names[str(k)] = ib.names[k]
		# Emptying the note's table (app/doc_clear.gd): the script's link and token.
		var cl = ib.get("clear")
		if cl is Dictionary:
			out.inbox["clear"] = {"url": str(cl.get("url", "")), "token": str(cl.get("token", "")),
				"on": bool(cl.get("on", false)), "plan": bool(cl.get("plan", true))}
	# Physical therapy lifts: {normalized name: {"name", "perWeek"}}.
	var marks = o.get("pt")
	if marks is Dictionary:
		for k in marks:
			if marks[k] is Dictionary and str(k) != "":
				var per = marks[k].get("perWeek", Pt.DEFAULT_PER_WEEK)
				out.pt[str(k)] = {"name": str(marks[k].get("name", k)), "perWeek": clampi(int(per) if (per is int or per is float) else Pt.DEFAULT_PER_WEEK, 1, Pt.MAX_PER_WEEK)}
	return out


func _load() -> Dictionary:
	var candidates = [SAVE_PATH, SAVE_BAK]
	var d = DirAccess.open(BACKUP_DIR)
	if d != null:
		var files = Array(d.get_files())
		files.sort()
		files.reverse()
		for f in files:
			candidates.append(BACKUP_DIR + "/" + f)
	var first = true
	for path in candidates:
		if FileAccess.file_exists(path):
			var parsed = parse_saved(JSON.parse_string(FileAccess.get_file_as_string(path)))
			if parsed != null:
				if not first:
					push_warning("Tiny Titan: save file was unreadable, restored from %s" % path)
				return parsed
			# Keep the unreadable file for inspection rather than overwriting it silently.
			if path == SAVE_PATH:
				DirAccess.copy_absolute(SAVE_PATH, "%ssave.unreadable-%d.json" % [DATA_DIR, int(Time.get_unix_time_from_system())])
		first = false
	return empty_saved()


func _write() -> void:
	# Keep the previous good file next to the new one: if a write is ever cut
	# short, loading falls back to it.
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, SAVE_BAK)
	var f = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		if not _write_failed:
			_write_failed = true
			toast("Could not save your data to disk!", "bad", "warning")
		return
	f.store_string(JSON.stringify(saved, "  "))
	f.close()
	_write_failed = false
	if cloud != null:
		cloud.local_changed()


## One dated copy per day the game is opened; the newest KEEP_BACKUPS are kept.
func _daily_backup() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var dest = "%s/save-%s.json" % [BACKUP_DIR, today]
	if not FileAccess.file_exists(dest):
		DirAccess.copy_absolute(SAVE_PATH, dest)
	var d = DirAccess.open(BACKUP_DIR)
	if d == null:
		return
	var files = Array(d.get_files())
	files.sort()
	while files.size() > KEEP_BACKUPS:
		d.remove(files.pop_front())


func _commit() -> void:
	saved.updatedAt = now_ms()
	_write()
	_recompute()
	changed.emit()


## The state of the save with these sessions (the rest as it is): Derive.derive, as _recompute calls it.
func _derive_of(sessions: Array) -> Dictionary:
	return Derive.derive({
		"sessions": sessions,
		"claims": saved.claims,
		"body": saved.body,
		"purchases": saved.get("purchases", []),
		"reading": reading(),
		"weeklyGoal": saved.settings.weeklyGoal,
		"today": today,
		# (the weekly boss reads the focus's targets and the PT marks: WeeklyBoss.settle)
		"settings": saved.settings,
		"pt": pt(),
	})


func _recompute() -> void:
	# Dumbbell lifts typed per dumbbell (Pairs): the replay counts both in the weight lifted.
	Pairs.use(saved.settings)
	# Bodyweight lifts (BodyLoad): the weight moved counts the body weight of the day.
	BodyLoad.use(saved.body)
	state = Derive.derive({
		"sessions": saved.sessions,
		"claims": saved.claims,
		"body": saved.body,
		"purchases": saved.get("purchases", []),
		"reading": reading(),
		"weeklyGoal": saved.settings.weeklyGoal,
		"today": today,
		# (the weekly boss reads the focus's targets and the PT marks: WeeklyBoss.settle)
		"settings": saved.settings,
		"pt": pt(),
	})
	perks = Perks.compute_perks(state, saved.loadout, saved.get("activePet"))
	_quests = null
	_plan = null
	_ahead = null
	Art.mood = Recovery.mood(saved.sessions, today)
	# The gym shows today's kind of day (the split's), else a climb day.
	var pl = plan()
	Art.focus = str(pl.kind) if str(pl.kind) != "" else ("climb" if not pl.others.is_empty() and str(pl.others[0].discipline) == "climb" and pl.lifts.is_empty() else "")
	Sfx.enabled = bool(saved.settings.get("sound", true))
	Sfx.buzz_on = bool(saved.settings.get("haptics", true))
