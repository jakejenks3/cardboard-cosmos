class_name GymKit
extends RefCounted
## What each gym has, piece by piece, and what each lift needs (2026-11-30, the user: "Add an area that I can customize
## the equipment I have at each gym with some cool animations/visuals. One to look at stuff I'm adding up as I go, also
## so I can customize what's there. For example, I don't have a way to do dips at home but it's giving a lot of dip
## options for my prep tomorrow").
##
## A gym (Gyms) may carry `kit` = [item ids] once the player has set it up; without one, nothing but its cables and
## machines is checked (as before). With one, a lift is there only when everything it `needs` is in the kit
## (Gyms.here), so a day at that gym never plans, offers or swaps in a dip without dip bars. What the player logs at a
## gym adds what it needed to that gym's kit (`missing`, App: "adding up as I go"); `learned` is what the workouts at a
## gym show it has, offered when a kit is first set up. Pure.

const KEY = "kit"

## Every piece, in the order the room and the list show them: [id, name, group].
const ITEMS = [
	["dumbbells", "Dumbbells", "free"],
	["barbell", "Barbell & plates", "free"],
	["kettlebells", "Kettlebells", "free"],
	["ez_bar", "EZ bar", "free"],
	["trap_bar", "Trap bar", "free"],
	["bench", "Bench", "stations"],
	["rack", "Squat rack", "stations"],
	["pullup", "Pull-up bar", "stations"],
	["dip", "Dip bars", "stations"],
	["landmine", "Landmine", "stations"],
	["box", "Box or step", "stations"],
	["cable", "Cables", "machines"],
	["machines", "Machines", "machines"],
	["smith", "Smith machine", "machines"],
	["leg_press", "Leg press", "machines"],
	["ghd", "GHD / back extension", "machines"],
	["bands", "Bands", "small"],
	["rings", "Rings or straps", "small"],
	["ab_wheel", "Ab wheel", "small"],
	["med_ball", "Medicine ball", "small"],
	["stability_ball", "Stability ball", "small"],
	["foam_roller", "Foam roller", "small"],
	["slant_board", "Slant board", "small"],
]
const GROUPS = [["free", "FREE WEIGHTS"], ["stations", "BENCHES, RACKS & BARS"], ["machines", "CABLES & MACHINES"], ["small", "SMALL STUFF"]]

## What an equipment word of a variation (LiftNames.VOCAB, as it is said) needs.
const WORD_KIT = {"Smith machine": ["smith"], "Trap bar": ["trap_bar"], "EZ bar": ["ez_bar"], "Safety bar": ["barbell", "rack"],
	"Straight bar": ["cable"], "V bar": ["cable"], "Rope": ["cable"], "Leg press": ["leg_press"], "Barbell": ["barbell"],
	"Dumbbell": ["dumbbells"], "Kettlebell": ["kettlebells"], "Cable": ["cable"], "Machine": ["machines"], "Landmine": ["landmine", "barbell"],
	"Band": ["bands"], "Plate": ["barbell"], "GHD": ["ghd"], "TRX": ["rings"], "Rings": ["rings"], "Bench": ["bench"],
	"Ab wheel": ["ab_wheel"], "Medicine ball": ["med_ball"], "Stability ball": ["stability_ball"], "Foam roller": ["foam_roller"],
	"Slant board": ["slant_board"]}
## What a movement needs whatever its variation (normalized movement name: items).
const MOVE_NEEDS = {"pull-up": ["pullup"], "pullup": ["pullup"], "chin-up": ["pullup"], "chinup": ["pullup"], "muscle-up": ["pullup"],
	"toes-to-bar": ["pullup"], "dead hang": ["pullup"], "hanging leg raise": ["pullup"], "hanging knee raise": ["pullup"],
	"dip": ["dip"], "box jump": ["box"], "step-up": ["box"], "hip thrust": ["bench"], "back extension": ["ghd"],
	"leg press": ["leg_press"], "hack squat": ["machines"]}
## A barbell lift that needs more than the bar (normalized movement name).
const BAR_NEEDS = {"bench press": ["bench", "rack"], "squat": ["rack"]}
## Position words that need a bench under them.
const BENCH_WORDS = ["incline", "decline", "seated", "flat", "chest supported"]


static func item_name(id: String) -> String:
	for it in ITEMS:
		if str(it[0]) == id:
			return str(it[1])
	return id


static func ids() -> Array:
	return ITEMS.map(func(it): return str(it[0]))


## The items a lift needs, from its variation's equipment words, else its movement's own equipment, plus what the
## movement needs whatever its variation ("Dip": dip bars; "Pull-up": a bar; a barbell bench press: a bench and a rack;
## an incline lift: a bench). [] for a lift that needs nothing (a push-up).
static func needs(lift_name: String) -> Array:
	var sp = LiftNames.split(lift_name)
	var move = str(sp.move)
	var mk = Xp.normalize_exercise(move)
	var e = LiftNames.movement(move)
	var out = []
	var vwords = LiftMatch.words(str(sp.variation))
	var parsed = LiftNames.parse(vwords)
	for vi in parsed.picked:
		if str(LiftNames.VOCAB[vi][2]) == "equip":
			for k in WORD_KIT.get(str(LiftNames.VOCAB[vi][1]), []):
				if not out.has(k):
					out.append(k)
	if out.is_empty() and e != null:
		var own = Array(e.get("only", []))
		if own.is_empty() and str(e.get("usual", "")) != "":
			own = [str(e.usual)]
		for w in own:
			for k in WORD_KIT.get(str(w), []):
				if not out.has(k):
					out.append(k)
	var key = Xp.normalize_exercise(str(e.name)) if e != null else mk
	for k in MOVE_NEEDS.get(key, MOVE_NEEDS.get(mk, [])):
		if not out.has(k):
			out.append(k)
	if out.has("barbell"):
		for k in BAR_NEEDS.get(key, []):
			if not out.has(k):
				out.append(k)
	# (a machine of its own, a leg press, a Smith machine, a GHD, is that piece, not "machines" in general)
	if out.has("leg_press") or out.has("smith") or out.has("ghd"):
		out.erase("machines")
	var vtext = " ".join(PackedStringArray(vwords))
	if (out.has("barbell") or out.has("dumbbells")) and BENCH_WORDS.any(func(w): return vtext.contains(w)) and not out.has("bench"):
		out.append("bench")
	return out


## The gym's kit as set up by the player, or null (not set up: nothing but its cables and machines is checked).
static func kit_of(gym) -> Variant:
	if gym is Dictionary and gym.get(KEY) is Array:
		return gym[KEY]
	return null


## Is everything the lift needs in the kit (null kit: yes).
static func has_all(lift_name: String, kit) -> bool:
	if not (kit is Array):
		return true
	for k in needs(lift_name):
		if not kit.has(k):
			return false
	return true


## What the lift needs that the kit lacks.
static func missing(lift_name: String, kit: Array) -> Array:
	return needs(lift_name).filter(func(k): return not kit.has(k))


## Is a day's workout at this gym: the day's gym picked (settings.dayGyms), or a lift of it written with this gym's
## station ("Chest Fly - Nautilus cable" is the Nautilus gym's).
static func at_gym(session: Dictionary, gym: Dictionary, settings: Dictionary) -> bool:
	var days = settings.get(Gyms.DAY_KEY, {})
	if days is Dictionary and days.has(str(session.get("date", ""))):
		return str(days[str(session.date)]) == str(gym.id)
	# (any of its brands, 2026-12-15: a gym may have several)
	var have = Gyms.all_brands(gym)
	if have.is_empty() and str(gym.get("station", "")) != "":
		have = [str(gym.station)]
	if have.is_empty():
		return false
	for ex in session.get("exercises", []):
		if have.has(Stations.of_name(str(ex.get("name", "")))):
			return true
	return false


## What the workouts at a gym show it has: {item id: times seen}.
static func learned(sessions: Array, gym: Dictionary, settings: Dictionary) -> Dictionary:
	var out = {}
	for s in sessions:
		if str(s.get("discipline", "")) != "lift" or not at_gym(s, gym, settings):
			continue
		var seen = {}
		for ex in s.get("exercises", []):
			for k in needs(str(ex.get("name", ""))):
				seen[k] = true
		for k in seen:
			out[k] = int(out.get(k, 0)) + 1
	return out


## A kit to start from when a gym is set up the first time: what its workouts show, its cables and machines, and for a
## gym with machines (a commercial gym) everything else too; for home only what was seen plus dumbbells.
static func starting_kit(gym: Dictionary, sessions: Array, settings: Dictionary) -> Array:
	var out = learned(sessions, gym, settings).keys()
	var gear = Array(gym.get("gear", []))
	if gear.has("cable") and not out.has("cable"):
		out.append("cable")
	if gear.has("machine"):
		for k in ids():
			if not out.has(k):
				out.append(k)
	elif not out.has("dumbbells"):
		out.append("dumbbells")
	var order = ids()
	out.sort_custom(func(a, b): return order.find(a) < order.find(b))
	return out


## The cables / machines a kit means for the stations' check (Gyms: gym.gear).
static func gear_of(kit: Array) -> Array:
	var out = []
	if kit.has("cable"):
		out.append("cable")
	if kit.has("machines") or kit.has("smith") or kit.has("leg_press") or kit.has("ghd"):
		out.append("machine")
	return out


## The kit with `id` put in or taken out, in the catalog's order.
static func with_item(kit: Array, id: String, on: bool) -> Array:
	var out = kit.filter(func(k): return str(k) != id)
	if on and ids().has(id):
		out.append(id)
	var order = ids()
	out.sort_custom(func(a, b): return order.find(a) < order.find(b))
	return out
