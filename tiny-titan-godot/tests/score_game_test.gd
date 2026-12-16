extends SceneTree
## Unit test for the push-up scoreboard (game/score_game.gd): a score's push-ups are its team's new score, both
## teams add up, +1 / +2 join a touchdown of 6 still to do, a score taken out puts the later counts right, the
## NFL teams are found from what is typed, a save keeps the games, a ticked set pays once and the day's plan never
## sees a game.
##   godot --headless --path . --script res://tests/score_game_test.gd
## Prints SCORE GAME: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0


func _reps_of(s) -> Array:
	if not (s is Dictionary):
		return []
	return (s.exercises[0].sets as Array).map(func(x): return int(x.reps))


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func _init() -> void:
	_run()


func _reps(g: Dictionary) -> Array:
	return ScoreGame.sets(g).map(func(s): return int(s.reps))


func _run() -> void:
	# Teams from what is typed.
	ok(ScoreGame.team_of("chiefs").abbr == "KC" and ScoreGame.team_of("KC").name == "Chiefs" and ScoreGame.team_of("Kansas City").name == "Chiefs", "a nickname, the letters or the city find the team")
	ok(ScoreGame.team_of("buff").name == "Bills" and ScoreGame.team_of("green").name == "Packers", "the start of a word is enough when only one team has it")
	var ny = ScoreGame.team_of("New York")
	ok(ny.name == "New York" and ScoreGame.suggest("new york").size() == 2, "two teams share a city: the words stay as typed, both are offered", [ny, ScoreGame.suggest("new york")])
	var mine = ScoreGame.team_of("  Iowa   State ")
	ok(mine.name == "Iowa State" and str(mine.color).begins_with("#") and ScoreGame.team_of("Iowa State").color == mine.color, "a team of my own: the words, tidied, and a colour that is always the same", mine)
	ok(ScoreGame.team_of("   ") == null, "no words is no team")
	ok(ScoreGame.suggest("").is_empty() and ScoreGame.suggest("l").size() <= 4, "nothing typed suggests nothing")

	# The scoring rule: push-ups = the scoring team's new score; both teams add up.
	var g = ScoreGame.new_game("g1", "2026-12-06", ScoreGame.team_of("Bills"), ScoreGame.team_of("Chiefs"), 1000)
	g = ScoreGame.add_score(g, "home", 7, "a").game
	g = ScoreGame.add_score(g, "away", 3, "b").game
	g = ScoreGame.add_score(g, "home", 3, "c").game
	g = ScoreGame.add_score(g, "away", 7, "d").game
	ok(_reps(g) == [7, 3, 10, 10], "7-0 is 7, 3-7 is 3, then 10 and 10", _reps(g))
	ok(ScoreGame.score(g) == {"away": 10, "home": 10} and ScoreGame.totals(g).owed == 30 and ScoreGame.totals(g).left == 30, "the score and the push-ups in all", ScoreGame.totals(g))
	var last = ScoreGame.sets(g)[3]
	ok(int(last.away) == 10 and int(last.home) == 10, "a set knows the score it made")

	# +1 and +2 join a touchdown of 6 still to do; any other time they count on their own.
	var r = ScoreGame.add_score(g, "home", 6, "e")
	g = r.game
	ok(int(r.reps) == 16 and not r.joined, "a touchdown with no extra point yet: 16")
	r = ScoreGame.add_score(g, "home", 1, "f")
	g = r.game
	ok(r.joined and str(r.id) == "e" and int(r.reps) == 17 and _reps(g) == [7, 3, 10, 10, 17] and ScoreGame.sets(g)[4].pts == 7, "its extra point joins it: one set of 17, not 16 and 17", _reps(g))
	r = ScoreGame.add_score(g, "home", 1, "h")
	ok(not r.joined and int(r.reps) == 18, "a second +1 is a score of its own")
	g = ScoreGame.add_score(g, "away", 6, "i").game
	g = ScoreGame.set_done(g, "i", true)
	r = ScoreGame.add_score(g, "away", 2, "j")
	ok(not r.joined and int(r.reps) == 18, "once the touchdown's set is done, a +2 is a score of its own", _reps(r.game))
	r = ScoreGame.add_score(g, "home", 2, "k")
	ok(not r.joined and int(r.reps) == 19, "a +2 by the other team never joins it (a safety)")

	# A score taken out: the later counts of its team come down.
	var g2 = ScoreGame.remove_score(g, "c")
	ok(_reps(g2) == [7, 3, 10, 14, 16], "the home field goal out: the home touchdown after it is 14, not 17", _reps(g2))
	ok(ScoreGame.find([g2], "g1") != null and ScoreGame.find([g2], "x") == null, "games are found by id")

	# Done, waiting, totals.
	g = ScoreGame.set_done(g, "a", true)
	var w = ScoreGame.waiting(g)
	ok(w.map(func(s): return str(s.id)) == ["b", "c", "d", "e"], "still to do, the oldest first", w)
	var t = ScoreGame.totals(g)
	ok(int(t.done) == 7 + 16 and int(t.owed) == 7 + 3 + 10 + 10 + 17 + 16 and int(t.left) == int(t.owed) - int(t.done) and int(t.sets_left) == 4, "push-ups done and left", t)
	ok(ScoreGame.title(g) == "Bills @ Chiefs" and ScoreGame.score_words(7) == "TD + extra point" and ScoreGame.score_words(3) == "Field goal", "words")

	# Which game the scoreboard shows.
	var past = ScoreGame.new_game("p", "2026-12-01", ScoreGame.team_of("Jets"), ScoreGame.team_of("Bears"), 1)
	var later = ScoreGame.new_game("l", "2026-12-10", ScoreGame.team_of("Rams"), ScoreGame.team_of("Lions"), 2)
	ok(str(ScoreGame.current([past, later, g], "2026-12-06").id) == "g1", "today's game first")
	ok(str(ScoreGame.current([past, later, ScoreGame.set_ended(g, true)], "2026-12-06").id) == "g1", "once it is over it stays on the board (its final)")
	ok(str(ScoreGame.current([past, later], "2026-12-06").id) == "l", "with nothing today, the next to come")
	ok(str(ScoreGame.current([past], "2026-12-06").id) == "p" and ScoreGame.current([], "2026-12-06") == null, "else the newest played")
	ok(ScoreGame.ordered([past, later, g], "2026-12-06").map(func(x): return str(x.id)) == ["g1", "l", "p"], "the list: today and to come first, then the ones played")
	ok(ScoreGame.today_on([past, later, g], "2026-12-06").size() == 1 and ScoreGame.today_on([ScoreGame.set_ended(g, true)], "2026-12-06").is_empty(), "today's games not over (the Hero notice)")
	var life = ScoreGame.lifetime([g, past])
	ok(int(life.games) == 2 and int(life.done) == 23 and int(life.best) == 23, "every game added up", life)

	# A save from elsewhere: only what reads as a game.
	var raw = [JSON.parse_string(JSON.stringify(g)), {"id": "bad"}, "x", {"id": "z", "away": {"name": "A"}, "home": {"name": "B"}, "scores": [{"id": "s", "team": "nobody", "pts": 3}, {"id": "s2", "team": "home", "pts": 3.0}]}]
	var parsed = ScoreGame.parse(raw)
	ok(parsed.size() == 2 and _reps(parsed[0]) == _reps(g) and parsed[1].scores.size() == 1 and parsed[1].scores[0].pts is int and ScoreGame.sets(parsed[0])[4].joined, "parsed: games with two teams, scores of a team, a joined touchdown kept", parsed)

	await process_frame
	var app = root.get_node_or_null("App")
	if app == null:
		print("SKIP  the App: none")
	else:
		var saved = app.parse_saved({"sessions": [], "games": raw})
		ok(saved != null and saved.games.size() == 2, "a save file keeps its games")
		ok(app.parse_saved({"sessions": []}).games.is_empty() and app.empty_saved().games.is_empty(), "a save from before has none")
		app.replace_all(app.empty_saved())
		var plan_before = JSON.stringify(app.plan())
		ok(app.add_game(app.today, "", "Chiefs") == "", "a team with no name: no game")
		var id = app.add_game(app.today, "bills", "chiefs")
		ok(id != "" and app.games().size() == 1 and str(app.game_on().id) == id and app.games()[0].home.name == "Chiefs", "a game set up, on the scoreboard", app.games())
		var s1 = app.game_score(id, "home", 7)
		var s2 = app.game_score(id, "away", 6)
		var s3 = app.game_score(id, "away", 1)
		ok(int(s1.reps) == 7 and int(s2.reps) == 6 and bool(s3.joined) and int(s3.reps) == 7, "scores through the App", [s1, s2, s3])
		# (2026-12-15: the ticked push-ups are a workout in the log, not claims)
		var xp = app.game_set_done(id, str(s1.id), true)
		var ws = app.game_session(id)
		ok(ws != null and str(ws.discipline) == "lift" and str(ws.date) == app.today and str(ws.source) == ScoreGame.SOURCE and ws.exercises.size() == 1 and str(ws.exercises[0].name) == "Push-up" and _reps_of(ws) == [7], "a ticked set is a Push-up workout on the game's day", ws)
		ok(xp > 0 and xp == ScoreGame.session_xp(ws) and int(app.state.xp.hero) >= xp and app.saved.claims.is_empty(), "it pays the XP of a workout, with no claim", [xp, app.state.xp.hero])
		ok(app.game_set_done(id, str(s1.id), false) < 0 and app.game_session(id) == null and int(app.state.xp.hero) == 0 and app.saved.sessions.is_empty(), "unticked: the workout is gone and its XP with it")
		app.game_set_done(id, str(s1.id), true)
		app.game_set_done(id, str(s2.id), true)
		ok(_reps_of(app.game_session(id)) == [7, 7] and app.saved.sessions.size() == 1, "two sets ticked: one workout, a set a score in the order scored", _reps_of(app.game_session(id)))
		ok(JSON.stringify(app.plan()) == plan_before and app.lift_today() == null and not Dose.hard_on(app.saved.sessions, {}, app.today), "the day's plan is as it was, no lift day today")
		app.game_remove_score(id, str(s2.id))
		ok(ScoreGame.sets(app.games()[0]).size() == 1 and _reps_of(app.game_session(id)) == [7], "a score taken out, and out of the workout")
		app.game_end(id, true)
		ok(bool(app.games()[0].ended) and app.games().size() == 1, "the game ended")
		var kept = app.parse_saved(JSON.parse_string(JSON.stringify(app.saved)))
		ok(kept.games.size() == 1 and bool(kept.games[0].ended) and kept.sessions.size() == 1 and kept.claims.is_empty(), "all of it is in what gets saved")
		var hero = int(app.state.xp.hero)
		app.remove_game(id)
		ok(app.games().is_empty() and app.saved.sessions.size() == 1 and int(app.state.xp.hero) == hero, "a game taken off: its workout stays")
		# The first scoreboards paid claims: such a game becomes its workout once, its claims gone.
		var old = ScoreGame.new_game("old", "2026-12-06", ScoreGame.team_of("jaguars"), ScoreGame.team_of("bears"), 100)
		old = ScoreGame.add_score(old, "home", 7, "a").game
		old = ScoreGame.add_score(old, "away", 3, "b").game
		old = ScoreGame.add_score(old, "home", 3, "c").game
		old = ScoreGame.set_done(ScoreGame.set_done(old, "a", true), "c", true)
		var claims = [{"id": "q1", "questId": "game:old:a", "xp": 21, "claimedAt": 5000, "date": "2026-12-06"},
			{"id": "q2", "questId": "game:old:c", "xp": 30, "claimedAt": 4000, "date": "2026-12-06"},
			{"id": "q3", "questId": "todo:x", "xp": 20, "claimedAt": 3000, "date": "2026-12-06"}]
		var mig = app.parse_saved({"sessions": [], "games": [old], "claims": claims})
		var ms = ScoreGame.session_in(mig.sessions, "old")
		ok(ms != null and _reps_of(ms) == [7, 10] and str(ms.date) == "2026-12-06" and int(ms.createdAt) == 4000, "an old game's claims become its workout (from its first tick)", ms)
		ok(mig.claims.size() == 1 and str(mig.claims[0].questId) == "todo:x", "its claims go, other claims stay", mig.claims)
		var again = app.parse_saved(JSON.parse_string(JSON.stringify(mig)))
		ok(again.sessions.size() == 1 and _reps_of(again.sessions[0]) == [7, 10] and int(again.sessions[0].createdAt) == 4000 and again.claims.size() == 1, "read again: nothing changes")
		var gone = app.parse_saved({"sessions": [], "games": [old], "claims": []})
		ok(gone.sessions.is_empty(), "a game's workout taken out of the log is not put back by reading the save")

	# Two copies of a save: a game on each side, a score added on one.
	var base = {"updatedAt": 10, "sessions": [], "games": [past]}
	var mine2 = {"updatedAt": 20, "sessions": [], "games": [ScoreGame.add_score(past, "home", 3, "q").game, later]}
	var theirs = {"updatedAt": 30, "sessions": [], "games": [past, g]}
	var merged = SaveMerge.merge(base, mine2, theirs)
	var ids = merged.games.map(func(x): return str(x.id))
	ok(ids.has("p") and ids.has("l") and ids.has("g1"), "merged: both new games are there", ids)
	ok(merged.games.filter(func(x): return str(x.id) == "p")[0].scores.size() == 1, "and the score added on one side is kept")

	print("SCORE GAME: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
