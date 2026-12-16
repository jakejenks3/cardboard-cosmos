class_name ScoreGame
extends RefCounted
## Mini games, the first one: the PUSH-UP SCOREBOARD (2026-12-06, the user: "a push-up challenge for a football
## game I want to watch. Every point scored by a team, I will do that many push-ups up to the score that they have
## at that moment. So say someone scores and goes up 7-0, I will do 7 push-ups. And then if they score again to go
## to 10 points, I will do 10 push-ups, adding up throughout the entire game for both teams. I want to be able to
## put in the date and who's playing... something I can set up for different games").
##
## Pure: every function takes the games and returns what changed; App stores them and the screens show them.
##
## STORED in `saved.games` = [{id, kind "pushups", date, away {name, abbr, color}, home {...}, scores [{id, team
## "away" | "home", pts, done}], ended, at}] (merged record by record: SaveMerge.RECORD_LISTS). A score's push-ups
## are NOT stored: they are its team's score once it went in (`sets`), so taking a score out puts every later count
## right by itself.
##
## THE PUSH-UPS ARE A WORKOUT (2026-12-15, the user: "They can count as a workout"): a game's ticked sets are ONE lift
## session (`session_sets`, App._sync_game_session), id `session_id` ("game_<game id>", the same on every device),
## source SOURCE, one exercise EXERCISE with a set a ticked score in the order scored, on the game's day, notes
## `session_note`. Ticking, unticking or taking a score out writes it again (no results reel); with no set ticked it
## is gone. It pays XP as any workout does. The day's plan and the split never read it (Missions.training_of), so a
## game can never move a lift day. Taking a game off the list leaves its workout in the log.
## Before that a ticked set paid XP as a claim (questId "game:<game id>:<score id>", XP_PER_PUSHUP a push-up): such
## claims are turned into the game's session once (App._games_to_sessions, from parse_saved), so nothing pays twice.
##
## +1 and +2 right after a touchdown of 6 that is not done yet JOIN it (the extra point, the two-point try): one set
## of 7 or 8. Any other time they are scores of their own (a safety).

const KIND = "pushups"
const CLAIM = "game:"
## The workout a game's push-ups are (2026-12-15).
const SOURCE = "game"
const EXERCISE = "Push-up"
const XP_PER_PUSHUP = 3
## The score keys: [points, short words, what it is].
const KEYS = [[7, "TD", "Touchdown and extra point"], [3, "FG", "Field goal"], [6, "TD", "Touchdown, no extra point yet"],
	[8, "TD", "Touchdown and two-point try"], [2, "", "Safety, or a two-point try after a TD +6"],
	[1, "", "Extra point after a TD +6"]]
const MAX_NAME = 24
## A team never named: these, by the name's letters.
const OTHER_COLORS = ["#2f7bd6", "#d6452f", "#2f9e5a", "#7a3fc4", "#e08a1e", "#1e9fae", "#c43f86", "#6b7a2a"]
## The NFL's teams: [abbreviation, nickname, city, colour]. Typing a city, a nickname or the letters finds one.
const TEAMS = [
	["ARI", "Cardinals", "Arizona", "#97233F"], ["ATL", "Falcons", "Atlanta", "#A71930"],
	["BAL", "Ravens", "Baltimore", "#241773"], ["BUF", "Bills", "Buffalo", "#00338D"],
	["CAR", "Panthers", "Carolina", "#0085CA"], ["CHI", "Bears", "Chicago", "#C83803"],
	["CIN", "Bengals", "Cincinnati", "#FB4F14"], ["CLE", "Browns", "Cleveland", "#FF3C00"],
	["DAL", "Cowboys", "Dallas", "#003594"], ["DEN", "Broncos", "Denver", "#FB4F14"],
	["DET", "Lions", "Detroit", "#0076B6"], ["GB", "Packers", "Green Bay", "#203731"],
	["HOU", "Texans", "Houston", "#03202F"], ["IND", "Colts", "Indianapolis", "#002C5F"],
	["JAX", "Jaguars", "Jacksonville", "#006778"], ["KC", "Chiefs", "Kansas City", "#E31837"],
	["LV", "Raiders", "Las Vegas", "#A5ACAF"], ["LAC", "Chargers", "Los Angeles", "#0080C6"],
	["LAR", "Rams", "Los Angeles", "#003594"], ["MIA", "Dolphins", "Miami", "#008E97"],
	["MIN", "Vikings", "Minnesota", "#4F2683"], ["NE", "Patriots", "New England", "#002244"],
	["NO", "Saints", "New Orleans", "#D3BC8D"], ["NYG", "Giants", "New York", "#0B2265"],
	["NYJ", "Jets", "New York", "#125740"], ["PHI", "Eagles", "Philadelphia", "#004C54"],
	["PIT", "Steelers", "Pittsburgh", "#FFB612"], ["SF", "49ers", "San Francisco", "#AA0000"],
	["SEA", "Seahawks", "Seattle", "#69BE28"], ["TB", "Buccaneers", "Tampa Bay", "#D50A0A"],
	["TEN", "Titans", "Tennessee", "#4B92DB"], ["WAS", "Commanders", "Washington", "#5A1414"],
]


static func clean_name(text) -> String:
	var t = " ".join(PackedStringArray(Array(str(text).strip_edges().split(" ", false))))
	return t.substr(0, MAX_NAME)


static func _row_team(r: Array) -> Dictionary:
	return {"name": str(r[1]), "abbr": str(r[0]), "color": str(r[3]), "city": str(r[2])}


## The NFL teams whose letters, nickname or city start with what is typed (any word of it), the best first.
static func suggest(typed: String, n: int = 4) -> Array:
	var q = str(typed).strip_edges().to_lower()
	if q == "":
		return []
	var exact = []
	var start = []
	for r in TEAMS:
		var abbr = str(r[0]).to_lower()
		var nick = str(r[1]).to_lower()
		var city = str(r[2]).to_lower()
		if q == abbr or q == nick or q == city or q == "%s %s" % [city, nick]:
			exact.append(_row_team(r))
			continue
		var hit = nick.begins_with(q) or city.begins_with(q) or abbr.begins_with(q) or ("%s %s" % [city, nick]).begins_with(q)
		if not hit:
			for w in city.split(" "):
				if w.begins_with(q):
					hit = true
		if hit:
			start.append(_row_team(r))
	return (exact + start).slice(0, n)


## A team from what was typed: an NFL team when the words say one clearly, else the words as they are, with a
## colour of their own. null for no words.
static func team_of(typed: String):
	var name = clean_name(typed)
	if name == "":
		return null
	var s = suggest(name, 2)
	if s.size() == 1 or (s.size() > 1 and _exact(name, s[0])):
		var t = s[0].duplicate()
		t.erase("city")
		return t
	var h = 0
	for ch in name.to_lower().to_utf8_buffer():
		h = (h * 31 + int(ch)) % 1000003
	return {"name": name, "abbr": name.substr(0, 3).to_upper(), "color": OTHER_COLORS[h % OTHER_COLORS.size()]}


static func _exact(typed: String, t: Dictionary) -> bool:
	var q = typed.strip_edges().to_lower()
	return q == str(t.abbr).to_lower() or q == str(t.name).to_lower() or q == ("%s %s" % [str(t.get("city", "")), str(t.name)]).to_lower()


static func color_of(team) -> Color:
	if team is Dictionary and str(team.get("color", "")) != "":
		return Color.html(str(team.color))
	return Color.html(OTHER_COLORS[0])


static func new_game(id: String, date: String, away: Dictionary, home: Dictionary, at_ms: int) -> Dictionary:
	return {"id": id, "kind": KIND, "date": date, "away": away.duplicate(), "home": home.duplicate(), "scores": [],
		"ended": false, "at": at_ms}


static func find(games: Array, id: String):
	for g in games:
		if str(g.get("id", "")) == id:
			return g
	return null


## Keep only what reads as a game (a save from elsewhere, an old version).
static func parse(raw) -> Array:
	var out = []
	if not (raw is Array):
		return out
	for g in raw:
		if not (g is Dictionary) or str(g.get("id", "")) == "" or not (g.get("away") is Dictionary) or not (g.get("home") is Dictionary):
			continue
		var x = g.duplicate(true)
		x["kind"] = str(x.get("kind", KIND))
		x["date"] = str(x.get("date", ""))
		x["ended"] = bool(x.get("ended", false))
		x["at"] = int(x.get("at", 0))
		var sc = []
		for s in (x.get("scores", []) if x.get("scores") is Array else []):
			if s is Dictionary and str(s.get("id", "")) != "" and (str(s.get("team", "")) == "away" or str(s.get("team", "")) == "home"):
				var y = {"id": str(s.id), "team": str(s.team), "pts": maxi(1, int(s.get("pts", 1))), "done": bool(s.get("done", false))}
				if bool(s.get("joined", false)):
					y["joined"] = true
				sc.append(y)
		x["scores"] = sc
		out.append(x)
	return out


## Every score as a set of push-ups, in the order scored: {id, team, pts, done, reps (= the team's score once it
## went in), away, home (the score then), joined (a 7 or 8 made of a 6 and its try)}.
static func sets(g: Dictionary) -> Array:
	var out = []
	var tot = {"away": 0, "home": 0}
	for s in g.get("scores", []):
		var t = str(s.team)
		tot[t] = int(tot[t]) + int(s.pts)
		out.append({"id": str(s.id), "team": t, "pts": int(s.pts), "done": bool(s.get("done", false)), "reps": int(tot[t]),
			"away": int(tot.away), "home": int(tot.home), "joined": bool(s.get("joined", false))})
	return out


## {away, home}: the score now.
static func score(g: Dictionary) -> Dictionary:
	var tot = {"away": 0, "home": 0}
	for s in g.get("scores", []):
		tot[str(s.team)] = int(tot[str(s.team)]) + int(s.pts)
	return tot


## {owed, done, left, sets, sets_left}: push-ups in all, done, still to do.
static func totals(g: Dictionary) -> Dictionary:
	var owed = 0
	var done = 0
	var n_left = 0
	var ss = sets(g)
	for s in ss:
		owed += int(s.reps)
		if bool(s.done):
			done += int(s.reps)
		else:
			n_left += 1
	return {"owed": owed, "done": done, "left": owed - done, "sets": ss.size(), "sets_left": n_left}


## The sets still to do, the oldest first (the order they came in).
static func waiting(g: Dictionary) -> Array:
	return sets(g).filter(func(s): return not bool(s.done))


## A score for `team` ("away" | "home") of `pts`. A +1 or +2 right after the same team's touchdown of 6 that is
## still to do joins it (the extra point or the two-point try). Returns {game, id (the score that changed or
## came in), joined, reps (its push-ups now)}.
static func add_score(g: Dictionary, team: String, pts: int, id: String) -> Dictionary:
	var x = g.duplicate(true)
	var sc: Array = x.scores
	var joined = false
	var at = -1
	if (pts == 1 or pts == 2) and not sc.is_empty():
		var last = sc[sc.size() - 1]
		if str(last.team) == team and int(last.pts) == 6 and not bool(last.get("done", false)):
			last.pts = 6 + pts
			last["joined"] = true
			joined = true
			at = sc.size() - 1
	if not joined:
		sc.append({"id": id, "team": team, "pts": maxi(1, pts), "done": false})
		at = sc.size() - 1
	var ss = sets(x)
	return {"game": x, "id": str(sc[at].id), "joined": joined, "reps": int(ss[at].reps)}


## Take a score out (a mistake): every later count of its team goes down by its points.
static func remove_score(g: Dictionary, sid: String) -> Dictionary:
	var x = g.duplicate(true)
	x.scores = x.scores.filter(func(s): return str(s.id) != sid)
	return x


static func set_done(g: Dictionary, sid: String, done: bool) -> Dictionary:
	var x = g.duplicate(true)
	for s in x.scores:
		if str(s.id) == sid:
			s.done = done
	return x


static func set_ended(g: Dictionary, ended: bool) -> Dictionary:
	var x = g.duplicate(true)
	x.ended = ended
	return x


# ---------------------------------------------------------------------------
# What a set pays (a claim, like a ticked to-do)
# ---------------------------------------------------------------------------

## The id of a game's workout: the same on every device, so two copies of the save merge into one.
static func session_id(game_id: String) -> String:
	return "game_" + game_id


## The ticked sets of a game as a workout's sets, in the order they were scored ([] when none is ticked).
static func session_sets(g: Dictionary) -> Array:
	var out = []
	for s in sets(g):
		if bool(s.done) and int(s.reps) > 0:
			out.append({"reps": int(s.reps), "weightKg": 0.0})
	return out


## "Push-up scoreboard: Jaguars @ Bears".
static func session_note(g: Dictionary) -> String:
	return "Push-up scoreboard: %s" % title(g)


## Is this session a game's push-ups?
static func is_game_session(s) -> bool:
	return s is Dictionary and str(s.get("source", "")) == SOURCE


## The game's workout as it should be now (a copy; `old` = the session there now, whose id, createdAt and anything
## else it holds are kept), or null when no set is ticked. `at_ms` is the createdAt of a new one.
static func session_of(g: Dictionary, old, at_ms: int):
	var now = session_sets(g)
	if now.is_empty():
		return null
	var s = old.duplicate(true) if old is Dictionary else {}
	s["id"] = session_id(str(g.id))
	s["discipline"] = "lift"
	s["date"] = str(g.date)
	s["source"] = SOURCE
	s["game"] = str(g.id)
	s["exercises"] = [{"name": EXERCISE, "sets": now}]
	s["notes"] = session_note(g)
	if s.get("createdAt") == null:
		s["createdAt"] = at_ms
	# (no gear bonus: the same session on every device)
	if s.get("bonusPct") == null:
		s["bonusPct"] = 0.0
	if s.get("luckPct") == null:
		s["luckPct"] = 0.0
	return s


## The session of a game in `sessions`, or null.
static func session_in(sessions: Array, game_id: String):
	var sid = session_id(game_id)
	for s in sessions:
		if str(s.get("id", "")) == sid:
			return s
	return null


## Make one game's workout in `saved.sessions` match its ticked sets (added, written again, or taken out when no set
## is ticked). Changes `saved` in place; true when something changed.
static func sync_game(saved: Dictionary, g: Dictionary, now_ms: int) -> bool:
	var sessions = saved.sessions
	var sid = session_id(str(g.id))
	var at = -1
	for i in range(sessions.size()):
		if str(sessions[i].get("id", "")) == sid:
			at = i
			break
	var old = sessions[at] if at >= 0 else null
	var s = session_of(g, old, now_ms)
	if s == null:
		if at < 0:
			return false
		sessions.remove_at(at)
		return true
	if at < 0:
		sessions.append(s)
		return true
	if JSON.stringify(s) == JSON.stringify(old):
		return false
	sessions[at] = s
	return true


## The first scoreboards paid their push-ups as XP claims: each such game becomes its workout (dated the game's day,
## replayed from when its first set was ticked) and its claims go, so nothing is paid twice. Changes `saved` in
## place; true when something changed. Only games with such claims are touched.
static func migrate(saved: Dictionary) -> bool:
	var claims = saved.get("claims", [])
	var old = claims.filter(func(c): return str(c.get("questId", "")).begins_with(CLAIM))
	if old.is_empty():
		return false
	for g in saved.get("games", []):
		var pre = "%s%s:" % [CLAIM, str(g.id)]
		var first = -1
		for c in old:
			if str(c.get("questId", "")).begins_with(pre):
				var t = int(c.get("claimedAt", 0))
				first = t if first < 0 else mini(first, t)
		if first >= 0:
			sync_game(saved, g, first)
	saved["claims"] = claims.filter(func(c): return not str(c.get("questId", "")).begins_with(CLAIM))
	return true


## The XP of a game's workout (the rules' own count of a session's reps and sets, before anything of the day).
static func session_xp(s) -> int:
	if not (s is Dictionary):
		return 0
	return int(Xp.base_session_xp(s).xp)


static func claim_id(game_id: String, sid: String) -> String:
	return "%s%s:%s" % [CLAIM, game_id, sid]


static func paid(claims: Array, game_id: String, sid: String) -> bool:
	var q = claim_id(game_id, sid)
	return claims.any(func(c): return str(c.get("questId", "")) == q)


## The XP a set pays when it is ticked now: its push-ups x XP_PER_PUSHUP, or 0 when it was paid before.
static func pay_for(claims: Array, game_id: String, s: Dictionary) -> int:
	if paid(claims, game_id, str(s.id)):
		return 0
	return int(s.reps) * XP_PER_PUSHUP


## The XP a game has paid so far.
static func xp_paid(claims: Array, game_id: String) -> int:
	var pre = "%s%s:" % [CLAIM, game_id]
	var n = 0
	for c in claims:
		if str(c.get("questId", "")).begins_with(pre):
			n += int(c.get("xp", 0))
	return n


# ---------------------------------------------------------------------------
# Words and lists
# ---------------------------------------------------------------------------

## "Bills @ Chiefs".
static func title(g: Dictionary) -> String:
	return "%s @ %s" % [str(g.away.get("name", "Away")), str(g.home.get("name", "Home"))]


## What a score was: "Touchdown", "TD + extra point", "Field goal"...
static func score_words(pts: int, joined: bool = false) -> String:
	match pts:
		7:
			return "TD + extra point"
		8:
			return "TD + two-point try"
		6:
			return "Touchdown"
		3:
			return "Field goal"
		2:
			return "Safety"
		1:
			return "Extra point"
	return "+%d" % pts


## Games to show: today's and the ones to come first (soonest first), then the ones played (newest first).
static func ordered(games: Array, today: String) -> Array:
	var ahead = games.filter(func(g): return str(g.date) >= today)
	var past = games.filter(func(g): return str(g.date) < today)
	ahead.sort_custom(func(a, b): return str(a.date) < str(b.date) or (str(a.date) == str(b.date) and int(a.at) < int(b.at)))
	past.sort_custom(func(a, b): return str(a.date) > str(b.date) or (str(a.date) == str(b.date) and int(a.at) > int(b.at)))
	return ahead + past


## The game to put on the scoreboard: today's not yet over, else today's final, else the next to come, else the
## newest played.
static func current(games: Array, today: String):
	var list = ordered(games, today)
	for g in list:
		if str(g.date) == today and not bool(g.ended):
			return g
	return list[0] if not list.is_empty() else null


## Today's games not over yet (the Hero tab's notice).
static func today_on(games: Array, today: String) -> Array:
	return ordered(games, today).filter(func(g): return str(g.date) == today and not bool(g.ended))


## {games, done (push-ups), owed, best (the most done in one game)}: every game.
static func lifetime(games: Array) -> Dictionary:
	var done = 0
	var owed = 0
	var best = 0
	for g in games:
		var t = totals(g)
		done += int(t.done)
		owed += int(t.owed)
		best = maxi(best, int(t.done))
	return {"games": games.size(), "done": done, "owed": owed, "best": best}
