class_name TT
extends RefCounted
## Core data model (port of types.ts). Everything the player "owns" (levels,
## items, pets, achievements) is DERIVED by replaying the session log: the log
## itself, quest claims, cosmetic choices and settings are the only source of
## truth.
##
## Data is plain Dictionaries with the TypeScript field names:
##
## Session (all disciplines):
##   id: String, discipline: "lift"|"climb"|"run"|"ride", date: "YYYY-MM-DD"
##   (local calendar date), createdAt: int (epoch ms, replay order),
##   source: "manual"|"strava"
##   optional: durationSec, notes, title, stravaId,
##             bonusPct (XP multiplier from perks snapshotted at log time, 0.08 = +8%),
##             luckPct (loot-luck multiplier snapshotted at log time)
##   lift:   exercises: [{name: String, sets: [{reps: int, weightKg: number (0 = bodyweight)}]}]
##   climb:  climbs: [{grade: int (V-scale, -1 = VB), result: "flash"|"send"|"attempt", count: int}]
##   run/ride: distanceM: number, elevationM: number
##   misc (game/misc.gd; discipline "misc", not one of DISCIPLINES): kind ("vest_walk"),
##           distanceM, elevationM, loadKg (the weight carried)
##
## QuestClaim: id, questId ("d:2026-01-01:1" / "w:2026-01-05:2"), xp, claimedAt (epoch ms), date
##
## BodyEntry: id, date, createdAt, optional weightKg, bodyFatPct,
##   photos: {front?, side?, back?} (photo ids), note
##
## Loadout: {slot: item id or null} (every slot optional)
## Profile: name, skin, hairStyle, hairColor, createdAt, facialHair? (0 none,
## 1 stubble, 2 mustache, 3 beard; the game's own look only)
## Settings: weightUnit "kg"|"lb", distanceUnit "km"|"mi", sound: bool,
##   weeklyGoal: int (sessions per week needed to keep the streak alive),
##   optional weightStep (size of one +/- tap on a weight, in the chosen unit)

const DISCIPLINES = ["lift", "climb", "run", "ride"]
## Activities outside the four disciplines are sessions with this discipline
## (see game/misc.gd): hero XP only, no level track, none of the four's numbers.
const MISC = "misc"
## Everything a session can be, in the order lists and charts show them.
const SESSION_KINDS = ["lift", "climb", "run", "ride", "misc"]

# Colours validated as a categorical set on the app's dark surfaces
# (CVD-safe adjacent pairs, >= 3:1 contrast).
const DISCIPLINE_META = {
	"lift": {"name": "Lifting", "verb": "Lift", "icon": "🏋️", "color": "#d95926", "stat": "STR", "statName": "Strength"},
	"climb": {"name": "Climbing", "verb": "Climb", "icon": "🧗", "color": "#199e70", "stat": "GRIP", "statName": "Grip"},
	"run": {"name": "Running", "verb": "Run", "icon": "👟", "color": "#3987e5", "stat": "STAM", "statName": "Stamina"},
	"ride": {"name": "Cycling", "verb": "Ride", "icon": "🚴", "color": "#c98500", "stat": "PWR", "statName": "Power"},
	# Not a discipline (it is not in DISCIPLINES): here so a misc session has a name wherever one is shown.
	"misc": {"name": "Misc", "verb": "Log", "icon": "🦺", "color": "#f272b8", "stat": "MISC", "statName": "Misc"},
}

## The poses the RULES know (Derive pays a photo of each once a week and counts a full set; parity-locked).
const PHOTO_ANGLES = ["front", "side", "back"]
## What the SCREENS show and store (2026-12-02, the user: "add a 3rd option for one that isn't posed, just static"):
## the three poses and a relaxed front, standing as you are. A relaxed photo is kept, compared and backed up like
## the others; it pays no XP of its own (the rules above do not know it).
const PHOTO_KINDS = ["front", "side", "back", "relaxed"]
const PHOTO_ANGLE_NAMES = {"front": "Front", "side": "Side", "back": "Back", "relaxed": "Relaxed"}

const SLOTS = ["head", "face", "body", "hands", "legs", "feet", "back", "accessory", "aura"]
const SLOT_NAMES = {
	"head": "Head",
	"face": "Face",
	"body": "Body",
	"hands": "Hands",
	"legs": "Legs",
	"feet": "Feet",
	"back": "Back",
	"accessory": "Accessory",
	"aura": "Aura",
}

const RARITY_ORDER = ["common", "uncommon", "rare", "epic", "legendary"]
const RARITY_COLOR = {
	"common": "#b8c0cc",
	"uncommon": "#6fd37a",
	"rare": "#5aa9ff",
	"epic": "#c77dff",
	"legendary": "#ffc83d",
}

const WEIGHT_STEPS = {"kg": [1, 2.5, 5, 10], "lb": [2.5, 5, 10]}

## Read-only: use `TT.DEFAULT_SETTINGS.duplicate(true)` to get a mutable copy.
const DEFAULT_SETTINGS = {
	"weightUnit": "kg",
	"distanceUnit": "km",
	"sound": true,
	"weeklyGoal": 3,
}


## Size of one +/- tap on a weight: the chosen `weightStep` when it is one of
## the options for the unit, otherwise 2.5 (kg) / 5 (lb).
static func weight_step_of(settings: Dictionary) -> float:
	var unit = settings.weightUnit
	var opts: Array = WEIGHT_STEPS[unit]
	var step = settings.get("weightStep")
	if (step is int or step is float) and step != 0 and TTUtil.has_number(opts, step):
		return step
	return 2.5 if unit == "kg" else 5.0
