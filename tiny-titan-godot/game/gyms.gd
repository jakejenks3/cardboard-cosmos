class_name Gyms
extends RefCounted
## The player's gyms, and the gym of a day (2026-11-30: the user trains at home, with a home cable, and at two gyms, one
## with Nautilus and one with LF cables and machines: "Make that an option when doing a day prep or when going to log
## stuff for a day. Then the all should automatically pool options that are available there, like their machines or
## cables along with each place also having dumbbells and barbells").
##
## A gym = {id, name, station, gear}: `station` is the place word its cables and machines are written with (Stations:
## "Home", "LF", "Nautilus"...), `gear` the station kinds it has ("cable", "machine"). Dumbbells, barbells, bodyweight,
## bands and the rest are at every gym. STORED: settings.gyms = [gym...]; settings.dayGyms = {date: gym id}, the gym of
## a day picked in its prep or in the Log tab (kept for KEPT_DAYS). With a gym for the day, the day's plan offers only
## the ways that are there, a cable or machine lift written as that gym's (Missions.day_plan -> fit_lift). Pure.

const KEY = "gyms"
const DAY_KEY = "dayGyms"
const KEPT_DAYS = 30
const GEAR = ["cable", "machine"]


## The stored gyms, cleaned: each with an id, a name, a station that is a place word, and its gear.
static func list(settings: Dictionary) -> Array:
	var out = []
	var raw = settings.get(KEY, [])
	if not (raw is Array):
		return out
	for g in raw:
		if not (g is Dictionary) or str(g.get("id", "")) == "" or str(g.get("name", "")).strip_edges() == "":
			continue
		var gear = []
		for x in g.get("gear", GEAR):
			if GEAR.has(str(x)) and not gear.has(str(x)):
				gear.append(str(x))
		var one = {"id": str(g.id), "name": str(g.name).strip_edges(), "station": str(g.get("station", "")), "gear": gear}
		# (what it has, piece by piece, once set up: GymKit. Its cables and machines then come from it.)
		if g.get(GymKit.KEY) is Array:
			var kit = []
			for k in g[GymKit.KEY]:
				if GymKit.ids().has(str(k)) and not kit.has(str(k)):
					kit.append(str(k))
			one[GymKit.KEY] = kit
			one["gear"] = GymKit.gear_of(kit)
		# (2026-12-15: brands by kind, several a gym: {"cable": ["LF"], "machine": ["Hammer Strength", "Cybex"]})
		var br = g.get("brands")
		if br is Dictionary:
			var clean = {}
			for kind in GEAR:
				var l = []
				for b in br.get(kind, []):
					if str(b) != "" and not l.has(str(b)):
						l.append(str(b))
				if not l.is_empty():
					clean[kind] = l
			if not clean.is_empty():
				one["brands"] = clean
		# (the heaviest dumbbells there, in kg: 0 = no limit)
		if float(g.get("dbMax", 0.0)) > 0.0:
			one["dbMax"] = float(g.dbMax)
		out.append(one)
	return out


static func by_id(settings: Dictionary, id: String):
	for g in list(settings):
		if str(g.id) == id:
			return g
	return null


## The gym picked for a day, or null.
static func of_day(settings: Dictionary, date: String):
	var days = settings.get(DAY_KEY, {})
	if not (days is Dictionary) or not days.has(date):
		return null
	return by_id(settings, str(days[date]))


## The day's gyms with `date` set to `id` ("" takes it off), days older than KEPT_DAYS before `today` dropped.
static func with_day(settings: Dictionary, date: String, id: String, today: String) -> Dictionary:
	var out = {}
	var days = settings.get(DAY_KEY, {})
	var oldest = Dates.add_days(today, -KEPT_DAYS)
	if days is Dictionary:
		for d in days:
			if str(d) >= oldest and str(d) != date:
				out[str(d)] = str(days[d])
	if id != "":
		out[date] = id
	return out


## A new gym's id from its name ("North Club" -> "northclub", "northclub2" when taken).
static func new_id(settings: Dictionary, name: String) -> String:
	var base = Xp.normalize_exercise(name).replace(" ", "")
	if base == "":
		base = "gym"
	var id = base
	var n = 2
	while by_id(settings, id) != null:
		id = "%s%d" % [base, n]
		n += 1
	return id


## The stored list with `gym` put in (replacing the one with its id), or the one with `remove_id` taken out.
static func with_gym(settings: Dictionary, gym, remove_id: String = "") -> Array:
	var out = []
	var put = false
	for g in list(settings):
		if str(g.id) == remove_id:
			continue
		if gym is Dictionary and str(g.id) == str(gym.id):
			out.append(gym)
			put = true
		else:
			out.append(g)
	if gym is Dictionary and not put:
		out.append(gym)
	return out


## What the gym has, in words: "Nautilus cables and machines", "Home cable", plus free weights.
static func gear_words(g: Dictionary) -> String:
	var st = str(g.get("station", ""))
	# (set up piece by piece: what it has, the first few by name)
	var kit = GymKit.kit_of(g)
	if kit != null:
		if kit.is_empty():
			return "Nothing in it yet"
		var names = []
		for k in kit:
			var nm = GymKit.item_name(str(k)).to_lower()
			if str(k) == "cable" and st != "" and st != "Gym":
				var cb = brands_of(g, "cable")
				nm = ("home cable" if cb == ["Home"] else "%s cables" % " and ".join(PackedStringArray(cb.map(func(b): return Stations.full_name(str(b))))))
			elif str(k) == "machines" and not brands_of(g, "machine").is_empty():
				nm = "%s machines" % " and ".join(PackedStringArray(brands_of(g, "machine").map(func(b): return Stations.full_name(str(b)))))
			names.append(nm)
		var said = ", ".join(PackedStringArray(names.slice(0, 4)))
		if names.size() > 4:
			said += " and %d more" % (names.size() - 4)
		return said.substr(0, 1).to_upper() + said.substr(1)
	# (2026-12-15: by brand, "LF cables, Hammer Strength machines")
	var bits = []
	var cb = brands_of(g, "cable")
	if g.gear.has("cable") and g.gear.has("machine") and cb == brands_of(g, "machine") and cb != ["Home"]:
		var nm = cb.filter(func(b): return str(b) != "Gym").map(func(b): return Stations.full_name(str(b)))
		var said0 = (" and ".join(PackedStringArray(nm)) + " cables and machines").strip_edges()
		return said0.substr(0, 1).to_upper() + said0.substr(1) + ", dumbbells and barbells"
	for kind in GEAR:
		if not g.gear.has(kind):
			continue
		var bl = brands_of(g, kind).filter(func(b): return str(b) != "Gym")
		var names = bl.map(func(b): return "home" if str(b) == "Home" else Stations.full_name(str(b)))
		var noun = ("cable" if bl == ["Home"] else "cables") if kind == "cable" else "machines"
		bits.append((" and ".join(PackedStringArray(names)) + " " + noun).strip_edges())
	var said = ", ".join(PackedStringArray(bits)) if not bits.is_empty() else "No cables or machines"
	said = said.substr(0, 1).to_upper() + said.substr(1)
	return said + ", dumbbells and barbells"


## The brands of a gym for a kind of equipment ("cable" or "machine"), its main one first (2026-12-15, the user: "some
## gyms have multiple types and it locks me out of using certain ones": one gym has Hammer Strength machines but
## Life Fitness cables). `brands` when set, else its station when it has that kind.
static func brands_of(g, kind: String) -> Array:
	if not (g is Dictionary) or not GEAR.has(kind):
		return []
	var br = g.get("brands")
	if br is Dictionary and br.get(kind) is Array and not br[kind].is_empty():
		return Array(br[kind]).duplicate()
	var st = str(g.get("station", ""))
	if st != "" and Array(g.get("gear", [])).has(kind):
		return [st]
	return []


## Every brand of a gym, cables' first.
static func all_brands(g) -> Array:
	var out = []
	for kind in GEAR:
		for b in brands_of(g, kind):
			if not out.has(b):
				out.append(b)
	return out


## The gym with its brands for `kind` set to `list` (the first is its main one); `station` follows the first brand.
static func with_brands(g: Dictionary, kind: String, list: Array) -> Dictionary:
	var out = g.duplicate(true)
	var br = {}
	for k in GEAR:
		br[k] = brands_of(g, k)
	br[kind] = list.duplicate()
	var clean = {}
	for k in br:
		if not br[k].is_empty():
			clean[k] = br[k]
	out["brands"] = clean
	var first = all_brands(out)
	out["station"] = str(first[0]) if not first.is_empty() else str(g.get("station", ""))
	var gear = Array(out.get("gear", [])).duplicate()
	for k in GEAR:
		if not br[k].is_empty() and not gear.has(k):
			gear.append(k)
	out["gear"] = gear
	return out


## The station kind of a lift: "cable", "machine", or "" (free weights and the rest: at every gym).
static func kind_of(lift_name: String) -> String:
	if not Stations.applies(lift_name):
		return ""
	var sp = LiftNames.split(lift_name)
	var g = LiftNames.gear_of(str(sp.variation))
	if g.is_empty():
		var e = LiftNames.movement(str(sp.move))
		if e != null:
			g = [str(e.get("equip", ""))]
	if g.has("machine"):
		return "machine"
	if g.has("cable"):
		return "cable"
	# (a name that says a gym and no equipment: "Straight-Arm Pulldown - LF")
	return "cable"


## The lift as it is done at this gym: itself when it needs no cable or machine; written with the gym's station when
## it does and the gym has that kind ("Chest Fly - Nautilus cable" at a gym of LF machines is "Chest Fly - LF cable"); "" when the gym
## does not have it (a machine at home).
static func here(lift_name: String, gym: Dictionary) -> String:
	# (a gym set up piece by piece, GymKit: everything the lift needs must be there; a dip needs dip bars)
	var kit = GymKit.kit_of(gym)
	if kit != null and not GymKit.has_all(lift_name, kit):
		return ""
	var k = kind_of(lift_name)
	if k == "":
		return lift_name
	if not gym.gear.has(k):
		return ""
	# (2026-12-15: a gym may have several brands of a kind; a lift already on one of them stays as it is)
	var have = brands_of(gym, k)
	if have.is_empty() or have.has(Stations.of_name(lift_name)):
		return lift_name
	var st = str(have[0])
	var to = Stations.at(lift_name, st)
	return to if to != "" else lift_name


## The movement on the gym's own equipment when the gym does not have this lift's (a machine lat pulldown at home is
## "Lat Pulldown - Home" on the home cable): only for a library movement whose equipment is a cable or machine the
## gym has. "" otherwise.
static func plain_here(lift_name: String, gym: Dictionary) -> String:
	var mv = str(LiftNames.split(lift_name).move)
	var e = LiftNames.movement(mv)
	if e == null:
		return ""
	var eq = str(e.get("equip", ""))
	if not GEAR.has(eq) or not gym.gear.has(eq):
		return ""
	var have = brands_of(gym, eq)
	var st = str(have[0]) if not have.is_empty() else ""
	var words = LiftMatch.words(st) if st != "" else []
	var v = LiftNames.canon(words + ([eq] if eq != "" else []), e)
	var out = LiftNames.join(mv, v)
	var kit = GymKit.kit_of(gym)
	return out if kit == null or GymKit.has_all(out, kit) else ""


## The heaviest dumbbells at the gym (kg), or 0 (no limit, or no gym).
static func db_max(gym) -> float:
	return float(gym.get("dbMax", 0.0)) if gym is Dictionary else 0.0


## COPIES of a dumbbell lift's sets tagged with the gym's heaviest dumbbells ("maxKg"), so an aim made of them never
## asks for a heavier pair than is there (LiftTrend.next_target: more reps instead). Other lifts, or no limit: as they are.
static func tag_cap(sets: Array, gym, lift_name: String) -> Array:
	var cap = db_max(gym)
	if cap <= 0.0 or not GymKit.needs(lift_name).has("dumbbells"):
		return sets
	var out = []
	for one in sets:
		var c = one.duplicate() if one is Dictionary else one
		if c is Dictionary:
			c["maxKg"] = cap
		out.append(c)
	return out


## A way to do a lift, as Missions.options_for gives one, from the player's history.
static func option(lift_name: String, hist: Dictionary) -> Dictionary:
	var sp = LiftNames.split(lift_name)
	var st = hist.get(Xp.normalize_exercise(lift_name))
	return {"name": lift_name, "move": str(sp.move), "variation": str(sp.variation), "new": st == null,
		"last": st.history[0].sets if st != null else [], "lastDate": str(st.last) if st != null else ""}


## A planned lift (Missions.day_plan) made fit for the day's gym: its ways are the ones there (each written as done at
## this gym, the others left out); unless `keep_name` (a prepped lift: the player's own pick), the lift becomes itself
## as done at this gym, or, when the gym does not have it, the first of its ways there done before, else the first. `l.gym` = the gym's name, `l.notHere` when
## none of its ways is there (it is then left as it was).
static func fit_lift(l: Dictionary, gym: Dictionary, hist: Dictionary, keep_name: bool = false, step_kg: float = 0.0) -> void:
	var names = [str(l.name)]
	if not keep_name and here(str(l.name), gym) == "":
		names.append(plain_here(str(l.name), gym))
	for o in l.get("options", []):
		names.append(str(o.name))
	var out = []
	var keys = []
	for n in names:
		var n2 = here(n, gym) if n != "" else ""
		if n2 == "":
			continue
		var k = Xp.normalize_exercise(n2)
		if keys.has(k):
			continue
		keys.append(k)
		out.append(option(n2, hist))
	l["gym"] = str(gym.name)
	if keep_name:
		var own = Xp.normalize_exercise(str(l.name))
		out = out.filter(func(o): return Xp.normalize_exercise(str(o.name)) != own)
		out.push_front(option(str(l.name), hist))
		l["options"] = out
		return
	if out.is_empty():
		l["notHere"] = true
		return
	# (the lift itself at this gym when the gym has it, even the first time there; else the first way there done
	# before, else the first there)
	var pick = out[0]
	if here(str(l.name), gym) == "" and plain_here(str(l.name), gym) == "":
		for o in out:
			if not bool(o.new):
				pick = o
				break
	out.erase(pick)
	out.push_front(pick)
	if Xp.normalize_exercise(str(pick.name)) != Xp.normalize_exercise(str(l.name)):
		l["planned_as"] = str(l.name)
		l["name"] = str(pick.name)
		l["last"] = {"date": str(pick.lastDate), "sets": pick.last}
		l["new"] = bool(pick.new)
	# (the first time at this gym: a guess from the same lift at the other one, Stations.guess)
	for o in out:
		if bool(o.new):
			var gs = Stations.guess(str(o.name), hist, step_kg)
			if gs != null:
				o["guess"] = gs
	if bool(pick.new) and pick.has("guess"):
		l["guess"] = pick.guess
	l["options"] = out


## The movement to try (Missions.day_plan's `new`, with its `alts`) made fit for the gym: written as done there, or
## its first alternative that is there. Null when none is.
static func fit_new(nw, gym: Dictionary):
	if not (nw is Dictionary):
		return nw
	var cands = [nw] + Array(nw.get("alts", []))
	var fitted = []
	for c in cands:
		var n2 = here(str(c.name), gym)
		if n2 == "":
			continue
		var one = c.duplicate()
		one.erase("alts")
		var sp = LiftNames.split(n2)
		one["name"] = n2
		one["variation"] = str(sp.variation)
		fitted.append(one)
	if fitted.is_empty():
		return null
	var first = fitted[0]
	first["alts"] = fitted.slice(1)
	return first
