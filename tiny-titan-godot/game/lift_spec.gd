class_name LiftSpec
extends RefCounted
## A lift in THREE parts, as the player picks it (2026-12-15, the user: "Should be able to click a seated row then
## choose machine or cable then choose type of machine or cable. Instead there are some that just are machine and some
## specific machine and some machine with 1 arm etc... it should have variation, machine/cable/dumbbell/BW, and then the
## type of machine if applicable like brand... Instead of having 30 combinations for every exercise it will clean it up
## a lot").
##
##   style   how it is done: a position, a grip, an attachment ("Bayesian", "Single arm", "Rope", "Incline 30"); "" is
##           the plain movement
##   equip   the equipment, as LiftNames.VOCAB writes it ("Cable", "Machine", "Dumbbell", "EZ bar", "Bodyweight"...);
##           "" for none (a stretch)
##   brand   whose cable or machine it is: a place of VOCAB ("LF", "Nautilus", "Hammer Strength", "Home"...); only for
##           a cable or a machine
##
## The log still stores ONE name per lift ("Movement - Variation", LiftNames), written by LiftNames.canon, so the rules,
## records and history are untouched and a name typed by hand and one picked on the dials are the same lift. `of`
## reads a name into its parts (an equipment the name leaves unsaid comes from the movement: a Lat Pulldown's is a
## cable); `make` writes the parts back. Pure: tests/lift_spec_test.gd.

## The equipment on the dial, in its order: [as written, family]. A family colours the variation's box on screen.
const EQUIP = [
	["Dumbbell", "dumbbell"],
	["Barbell", "barbell"],
	["Cable", "cable"],
	["Machine", "machine"],
	["Bodyweight", "bodyweight"],
	["Band", "band"],
	["Kettlebell", "kettlebell"],
	["EZ bar", "barbell"],
	["Smith machine", "machine"],
	["Trap bar", "barbell"],
	["Plate", "other"],
	["Landmine", "barbell"],
]
## Attachments of a cable: a style, the equipment is the cable.
const ATTACH = ["Rope", "Straight bar", "V bar"]
## Which equipment word wins when a name has two ("Lying EZ bar plate": the EZ bar; the plate stays in the style).
const RANK = ["machine", "cable", "barbell", "dumbbell", "kettlebell", "band", "bodyweight", "other"]
## The equipment a brand goes with.
const BRANDED = ["cable", "machine"]
## Brands the player may not have used yet, in this order (Stations.COMMON's places).
const BRANDS = ["Home", "LF", "Nautilus", "Hammer Strength", "Cybex", "Matrix", "Precor", "Technogym", "Hoist",
	"Freemotion", "Keiser", "Star Trac", "Gym"]

static var _cache = {}


## {move, style, equip, brand, family} of a stored name. "Bicep Curl - Bayesian LF cable" -> Bicep Curl / Bayesian /
## Cable / LF; "Lat Pulldown - Single arm home" -> Lat Pulldown / Single arm / Cable / Home (the cable is the only way
## the library has it); "Bench Press - Incline" -> Bench Press / Incline / Barbell (its usual).
static func of(lift_name: String) -> Dictionary:
	if _cache.has(lift_name):
		return _cache[lift_name].duplicate()
	var sp = LiftNames.split(lift_name)
	var move = str(sp.move)
	var entry = LiftNames.movement(move)
	var words = LiftMatch.words(str(sp.variation))
	var parsed = LiftNames.parse(words)
	var style_bits = []
	var gear = []
	var brand = ""
	# (positions, colours and words VOCAB does not know are the style, in the order written; equipment and places
	# are taken out)
	for vi in parsed.picked:
		var kind = str(LiftNames.VOCAB[vi][2])
		var said = str(LiftNames.VOCAB[vi][1])
		if kind == "place":
			if brand == "":
				brand = said
		elif kind == "equip":
			if ATTACH.has(said):
				style_bits.append(said)
				gear.append("Cable")
			else:
				gear.append(said)
		else:
			style_bits.append(said)
	var style = _style_text(style_bits, parsed.unknown, str(sp.variation))
	var equip = ""
	var best = 999
	for g in gear:
		var r = RANK.find(family(str(g)))
		if r < 0:
			r = RANK.size()
		if r < best:
			best = r
			equip = str(g)
	# (a second equipment word stays in the style: "Lying EZ bar plate" is Lying plate on an EZ bar)
	for g in gear:
		if str(g) != equip and str(g) != "Cable" and not style.to_lower().contains(str(g).to_lower()):
			style = (style + " " + str(g).to_lower()).strip_edges()
	if equip == "" and entry != null:
		var only: Array = entry.get("only", [])
		for o in only:
			if _equip_word(str(o)):
				equip = str(o)
				break
		if equip == "" and str(entry.get("usual", "")) != "" and _equip_word(str(entry.usual)):
			equip = str(entry.usual)
	if equip == "" and brand != "":
		# (a gym's name and no equipment: a cable, as Gyms.kind_of reads it)
		equip = "Cable"
	var out = {"move": move, "style": style, "equip": equip, "brand": brand if BRANDED.has(family(equip)) else "",
		"family": family(equip)}
	# (a brand on free weights is kept as part of the style, so nothing typed is lost)
	if brand != "" and out.brand == "":
		out.style = (out.style + " " + brand).strip_edges()
	_cache[lift_name] = out
	return out.duplicate()


## The style's words as they read in the name: VOCAB's spelling for what it knows, the rest as typed.
static func _style_text(bits: Array, unknown: Array, variation: String) -> String:
	var said = []
	for b in bits:
		said.append(str(b))
	# (words VOCAB does not know keep the player's own spelling: "Incline 30", "Booty builder")
	var typed = variation.split(" ", false)
	for u in unknown:
		var found = str(u)
		for t in typed:
			var tw = LiftMatch.words(str(t))
			if tw.size() == 1 and str(tw[0]) == str(u):
				found = str(t)
				break
		said.append(found)
	if said.is_empty():
		return ""
	var s = " ".join(PackedStringArray(said))
	return s.substr(0, 1).to_upper() + s.substr(1)


static func _equip_word(said: String) -> bool:
	for e in EQUIP:
		if str(e[0]) == said:
			return true
	for v in LiftNames.VOCAB:
		if str(v[2]) == "equip" and str(v[1]) == said:
			return true
	return false


## The family of an equipment word: dumbbell, barbell, cable, machine, bodyweight, band, kettlebell, other ("" none).
static func family(equip: String) -> String:
	if equip == "":
		return ""
	for e in EQUIP:
		if str(e[0]) == equip:
			return str(e[1])
	if ATTACH.has(equip):
		return "cable"
	for v in LiftNames.VOCAB:
		if str(v[2]) == "equip" and str(v[1]) == equip:
			return str(v[3])
	return "other"


## The stored name of a lift picked in parts, written the one way (LiftNames.canon): a brand only on a cable or a
## machine. make("Seated Row", "", "Machine", "Hammer Strength") -> "Seated Row - Hammer Strength machine".
static func make(move: String, style: String, equip: String, brand: String = "") -> String:
	var ws = LiftMatch.words(style).duplicate()
	if brand != "" and BRANDED.has(family(equip)):
		ws.append_array(LiftMatch.words(brand))
	if equip != "":
		ws.append_array(LiftMatch.words(equip))
	var entry = LiftNames.movement(move)
	var v = LiftNames.canon(ws, entry) if not ws.is_empty() else ""
	# (canon leaves out the usual equipment when nothing else is written ... and says it when it is alone: a plain
	# movement picked with its usual equipment is that variation)
	return LiftNames.join(move, v)


## The same lift with one part changed: "style", "equip" or "brand".
static func with_part(lift_name: String, part: String, value: String) -> String:
	var s = of(lift_name)
	s[part] = value
	return make(str(s.move), str(s.style), str(s.equip), str(s.brand))


## The styles of a movement to pick from: "" (plain) first, then those the player has done (`done`: names, newest
## first), then the library's.
static func styles(move: String, done: Array) -> Array:
	var out = [""]
	for n in done:
		var s = of(str(n))
		if Xp.normalize_exercise(str(s.move)) == Xp.normalize_exercise(move) and not _has_ci(out, str(s.style)):
			out.append(str(s.style))
	var entry = LiftNames.movement(move)
	if entry != null:
		for v in entry.get("vars", []):
			var s = of(LiftNames.join(move, str(v)))
			if not _has_ci(out, str(s.style)):
				out.append(str(s.style))
	return out


## The equipment of a movement to pick from: the dial's list, then any other the player or the library used for it,
## then "" (none) for a movement done with nothing at all.
static func equips(move: String, done: Array) -> Array:
	var out = []
	for e in EQUIP:
		out.append(str(e[0]))
	var extra = []
	for n in done:
		var s = of(str(n))
		if Xp.normalize_exercise(str(s.move)) == Xp.normalize_exercise(move):
			extra.append(str(s.equip))
	var entry = LiftNames.movement(move)
	if entry != null:
		for v in entry.get("vars", []):
			extra.append(str(of(LiftNames.join(move, str(v))).equip))
	for x in extra:
		if x != "" and not out.has(x):
			out.append(x)
	out.append("")
	return out


## The brands for a cable or a machine: `first` (the day's gym's) first, then the player's own (`mine`), then the
## rest of BRANDS; "" (none) at the end.
static func brands(first: Array, mine: Array) -> Array:
	var out = []
	for b in first + mine + BRANDS:
		if str(b) != "" and not out.has(str(b)):
			out.append(str(b))
	out.append("")
	return out


static func _has_ci(list: Array, s: String) -> bool:
	for x in list:
		if str(x).to_lower() == s.to_lower():
			return true
	return false


## How a lift's parts read, short: "Bayesian · LF cable", "Incline · Dumbbell", "Machine".
static func said(lift_name: String) -> String:
	var s = of(lift_name)
	var gear = str(s.equip)
	if str(s.brand) != "":
		gear = "%s %s" % [s.brand, gear.to_lower()] if gear != "" else str(s.brand)
	if str(s.style) == "":
		return gear
	return str(s.style) if gear == "" else "%s · %s" % [s.style, gear]
