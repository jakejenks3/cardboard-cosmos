extends RefCounted
## The push-up scoreboard (Adventure -> Games; run with the "year" data, also with --fingers): set up a game with
## the NFL chips, score for both teams (a score key stays under the finger), +1 joining a touchdown of 6, DO NOW's
## Done paying XP, a set ticked in its row without the rows moving, a score taken out, the Hero tab's game-day
## notice, End game (FINAL), a second game for tomorrow and picking it. No session is made and the day's plan does
## not change. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			top = c
	return top


func _find(meta: String, root = null, value = null):
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and (value == null or str(n.get_meta(meta)) == str(value)):
			return n
	return null


func _all(meta: String, root = null) -> Array:
	return ShotHelper.walk(main if root == null else root).filter(func(n): return n.has_meta(meta))


func _game():
	return App.game_on()


func _reps() -> Array:
	return ScoreGame.sets(_game()).map(func(s): return int(s.reps))


## Tap a team's score key; returns how far the key moved ([y before, y after]).
func _score(team: String, pts: int) -> Array:
	var key = _find("game_key", null, "%s:%d" % [team, pts])
	if key == null:
		check(false, "a %s +%d key" % [team, pts])
		return [0, 0]
	ShotHelper.reveal(key)
	await ShotHelper.frames(tree, 2)
	var y0 = key.global_position.y
	await ShotHelper.click(tree, key)
	await ShotHelper.wait(tree, 0.45)
	var key2 = _find("game_key", null, "%s:%d" % [team, pts])
	return [y0, key2.global_position.y if key2 != null else -999.0]


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	# (the demo player lifts on Mondays and Fridays and logs today too: on those days "today's lift workout"
	# was the demo's own, and the check that a game is not one failed. Today starts empty here.)
	App.saved.sessions = App.saved.sessions.filter(func(s): return str(s.get("date", "")) != App.today)
	App._recompute()
	App.changed.emit()
	await ShotHelper.wait(tree, 0.4)
	var sessions0 = App.sessions().size()
	var plan0 = JSON.stringify(App.plan().get("lifts", []).map(func(l): return str(l.name)))
	var xp0 = int(App.state.xp.hero)
	App.go("home")
	await ShotHelper.wait(tree, 0.6)
	check(_find("game_notice") == null, "no game-day notice without a game")

	# --- the Games page, empty ------------------------------------------------------------
	App.go("adventure", "games")
	await ShotHelper.wait(tree, 0.8)
	check(_find("game_board") != null and ShotHelper.all_text(main).contains("Every time a team scores"), "Adventure -> Games: the scoreboard says how it works")
	await ShotHelper.snap(tree, "games_1_empty")

	# --- a new game: the NFL chips ---------------------------------------------------------
	await ShotHelper.click(tree, _find("game_new"))
	await ShotHelper.wait(tree, 0.7)
	var sh = _sheet()
	check(sh != null and sh.has_meta("game_new_sheet"), "New game opens its sheet")
	var away_box = _find("game_team_box", sh, "away")
	var home_box = _find("game_team_box", sh, "home")
	var start = _find("game_start", sh)
	check(away_box != null and home_box != null and start != null and start.disabled, "two team boxes and Start, which waits for both teams")
	var picks_box = away_box.get_parent().get_child(away_box.get_index() + 1)
	var y_home0 = home_box.global_position.y
	ShotHelper.type_into(away_box, "buf")
	await ShotHelper.frames(tree, 3)
	var chip = _find("game_pick", sh, "BUF")
	check(chip != null, "typing 'buf' offers the Buffalo Bills")
	check(absf(home_box.global_position.y - y_home0) < 1.5, "the chips row did not push the next box (%.1f px)" % (home_box.global_position.y - y_home0))
	await ShotHelper.snap(tree, "games_2_new_chips")
	if chip != null:
		await ShotHelper.click(tree, chip)
		await ShotHelper.frames(tree, 3)
	check(away_box.text == "Bills" and _find("game_pick_on", sh) != null and str(_find("game_pick_on", sh).get_meta("game_pick")) == "BUF", "a chip fills the box with the team, and stays lit")
	ShotHelper.type_into(home_box, "Chiefs")
	await ShotHelper.frames(tree, 3)
	check(_all("game_pick_on", sh).size() == 2, "the Chiefs typed in full are lit too")
	check(not start.disabled, "both teams: Start is on")
	var day_fwd = _find("game_day", sh, 1)
	check(day_fwd != null, "keys for the day")
	await ShotHelper.snap(tree, "games_3_new_filled")
	await ShotHelper.click(tree, start)
	await ShotHelper.wait(tree, 0.9)
	var g = _game()
	check(g != null and g.away.abbr == "BUF" and g.home.abbr == "KC" and str(g.date) == App.today and App.games().size() == 1, "the game is set up for today: Bills @ Chiefs")
	check(App.tab == "adventure" and App.adventure_tab == "games" and _find("game_key", null, "home:7") != null, "its scoreboard is on the page with score keys")
	await ShotHelper.snap(tree, "games_4_board_new")

	# --- scoring: a key stays under the finger ---------------------------------------------------
	var moved = []
	for k in [["home", 7], ["away", 3], ["home", 3], ["away", 6]]:
		var ys = await _score(str(k[0]), int(k[1]))
		moved.append(absf(float(ys[1]) - float(ys[0])))
	check(_reps() == [7, 3, 10, 9], "7-0 is 7, then 3, 10 and 9 (%s)" % str(_reps()))
	check(moved.all(func(m): return float(m) < 1.5), "each score key stayed where it was tapped (%s px)" % str(moved))
	await _score("away", 1)
	check(_reps() == [7, 3, 10, 10] and ScoreGame.score(_game()) == {"away": 10, "home": 10}, "+1 after the Bills' TD +6 joins it: one set of 10, 10-10 (%s)" % str(_reps()))
	var now = _find("game_now")
	check(now != null and ShotHelper.all_text(now).contains("7 push-ups") and ShotHelper.all_text(now).contains("Then 23 more"), "DO NOW: the oldest set, 7 push-ups, then 23 more")
	await ShotHelper.snap(tree, "games_5_scored")

	# --- Done pays XP; the box keeps its height --------------------------------------------------
	var h0 = now.size.y
	var done_key = _find("game_now_done")
	var y_done = done_key.global_position.y
	await ShotHelper.click(tree, done_key)
	await ShotHelper.wait(tree, 0.5)
	var ws = App.game_session(str(_game().id))
	check(bool(ScoreGame.sets(_game())[0].done) and ws != null and _ws_reps() == [7] and int(App.state.xp.hero) > xp0, "Done ticks the 7: a Push-up workout in the log, and it pays XP (%s)" % str(_ws_reps()))
	check(_find("game_workout") != null and bool(_find("game_workout").get_meta("game_workout")) and App.lift_today() == null, "the board says it is in the log; it is not today's lift workout")
	now = _find("game_now")
	check(ShotHelper.all_text(now).contains("3 push-ups") and absf(now.size.y - h0) < 1.5 and absf(_find("game_now_done").global_position.y - y_done) < 1.5, "DO NOW moves on to the 3; the box and its key did not move")
	# A set ticked in its row: no row moves.
	var ids = ScoreGame.sets(_game()).map(func(s): return str(s.id))
	var row_c = _find("game_set", null, ids[2])
	var row_a = _find("game_set", null, ids[0])
	var ya = row_a.global_position.y
	await ShotHelper.click(tree, row_c)
	await ShotHelper.wait(tree, 0.5)
	check(bool(ScoreGame.sets(_game())[2].done) and absf(_find("game_set", null, ids[0]).global_position.y - ya) < 1.5, "a tap on a set's row ticks it; the rows stay put")
	var xp1 = int(App.state.xp.hero)
	check(_ws_reps() == [7, 10] and _find("game_total") != null and str(_find("game_total").get_meta("game_total")) == "17/30", "17 of 30 done, two sets in the workout (%s)" % str(_ws_reps()))
	# Unticked and ticked again: nothing more.
	await ShotHelper.click(tree, _find("game_set", null, ids[2]))
	await ShotHelper.wait(tree, 0.5)
	await ShotHelper.click(tree, _find("game_set", null, ids[2]))
	await ShotHelper.wait(tree, 0.5)
	check(int(App.state.xp.hero) == xp1 and _ws_reps() == [7, 10], "unticked and ticked again: the same workout, the same XP")
	await ShotHelper.snap(tree, "games_6_done")

	# --- a score taken out ------------------------------------------------------------------------
	var x = _find("game_remove", null, ids[1])
	await ShotHelper.click(tree, x)
	await ShotHelper.wait(tree, 0.6)
	check(_reps() == [7, 10, 7] and ScoreGame.score(_game()) == {"away": 7, "home": 10}, "the Bills' field goal out: their touchdown is 7 now (%s)" % str(_reps()))

	# --- the Hero tab's notice --------------------------------------------------------------------
	App.go("home")
	await ShotHelper.wait(tree, 0.7)
	var note = _find("game_notice")
	check(note != null and _find("game_state") == null and ShotHelper.all_text(note).contains("Bills @ Chiefs") and ShotHelper.all_text(note).contains("7 push-ups to do"), "the Hero tab: Game day, Bills @ Chiefs, 7 push-ups to do")
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "games_7_hero_notice")
	if note != null:
		await ShotHelper.click(tree, note)
		await ShotHelper.wait(tree, 0.7)
	check(App.tab == "adventure" and App.adventure_tab == "games", "it opens the scoreboard")

	# --- End game ------------------------------------------------------------------------------------
	var endk = _find("game_end")
	ShotHelper.reveal(endk)
	await ShotHelper.frames(tree, 2)
	await ShotHelper.click(tree, endk)
	await ShotHelper.wait(tree, 0.7)
	check(bool(_game().ended) and _find("game_key") == null and _find("game_state") != null and str(_find("game_state").get_meta("game_state")) == "final", "ended: FINAL, and the score keys are gone")
	check(_find("game_board") != null and str(_find("game_end").get_meta("game_end")) == "on", "Back on is there")
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "games_8_final")
	App.go("home")
	await ShotHelper.wait(tree, 0.5)
	check(_find("game_notice") == null, "an ended game has no notice")

	# --- a second game, tomorrow; pick between them --------------------------------------------------
	App.go("adventure", "games")
	await ShotHelper.wait(tree, 0.6)
	await ShotHelper.click(tree, _find("game_new"))
	await ShotHelper.wait(tree, 0.7)
	sh = _sheet()
	await ShotHelper.click(tree, _find("game_day", sh, 1))
	ShotHelper.type_into(_find("game_team_box", sh, "away"), "Iowa State")
	ShotHelper.type_into(_find("game_team_box", sh, "home"), "Iowa")
	await ShotHelper.frames(tree, 3)
	await ShotHelper.click(tree, _find("game_start", sh))
	await ShotHelper.wait(tree, 0.9)
	var g2 = _game()
	check(App.games().size() == 2 and str(g2.date) == Dates.add_days(App.today, 1) and g2.away.name == "Iowa State", "a second game, tomorrow, with teams of my own")
	var rows = _all("game_row")
	check(rows.size() == 2 and str(rows[0].get_meta("game_row")) == str(g.id), "YOUR GAMES: today's first, then tomorrow's")
	await ShotHelper.click(tree, rows[0])
	await ShotHelper.wait(tree, 0.7)
	check(str(_game().id) == str(g.id) and _find("game_row_on") != null and str(_find("game_row_on").get_meta("game_row")) == str(g.id), "tapping a game puts it on the scoreboard")
	var list = _find("game_list")
	ShotHelper.reveal(list)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "games_9_list")

	# --- nothing of the log or the day's plan moved -----------------------------------------------------
	var added = App.sessions().size() - sessions0
	var game_ws = App.sessions().filter(func(s): return ScoreGame.is_game_session(s)).size()
	check(added >= 1 and added == game_ws and JSON.stringify(App.plan().get("lifts", []).map(func(l): return str(l.name))) == plan0, "the only workouts added are the games' (%d), and the day's plan is as it was" % added)
	var kept = App.parse_saved(JSON.parse_string(JSON.stringify(App.saved)))
	check(kept.games.size() == 2, "the games are in the save")


func _ws_reps() -> Array:
	var s = App.game_session(str(_game().id))
	if s == null:
		return []
	return (s.exercises[0].sets as Array).map(func(x): return int(x.reps))
