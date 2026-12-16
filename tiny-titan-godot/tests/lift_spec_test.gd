extends SceneTree
## Unit test for game/lift_spec.gd: a lift in three parts (style, equipment, brand) and back.
##   godot --headless --path . --script res://tests/lift_spec_test.gd
## Prints LIFTSPEC: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func parts(n: String) -> String:
	var s = LiftSpec.of(n)
	return "%s|%s|%s|%s" % [s.move, s.style, s.equip, s.brand]


func _init() -> void:
	# --- names read into parts --------------------------------------------------------
	var want = {
		"Bicep Curl - Bayesian LF cable": "Bicep Curl|Bayesian|Cable|LF",
		"Bicep Curl - Reclined": "Bicep Curl|Reclined||",
		"Lat Pulldown - Single arm home": "Lat Pulldown|Single arm|Cable|Home",
		"Lat Pulldown - Nautilus machine": "Lat Pulldown||Machine|Nautilus",
		"Seated Row - Nautilus machine": "Seated Row||Machine|Nautilus",
		"Seated Row": "Seated Row||Cable|",
		"Bench Press - Incline": "Bench Press|Incline|Barbell|",
		"Bench Press - Barbell": "Bench Press||Barbell|",
		"Bench Press - Incline 30 dumbbell": "Bench Press|Incline 30|Dumbbell|",
		"Tricep Pushdown - Nautilus rope": "Tricep Pushdown|Rope|Cable|Nautilus",
		"Straight-Arm Pulldown - Home straight bar": "Straight-Arm Pulldown|Straight bar|Cable|Home",
		"Straight-Arm Pulldown - LF": "Straight-Arm Pulldown||Cable|LF",
		"Tricep Extension - Overhead Nautilus cable": "Tricep Extension|Overhead|Cable|Nautilus",
		"Bicep Curl - Hammer Strength machine": "Bicep Curl||Machine|Hammer Strength",
		"Pull-up - Wide grip": "Pull-up|Wide grip|Bodyweight|",
		"Dip": "Dip||Bodyweight|",
		"Shrug - Dumbbell": "Shrug||Dumbbell|",
		"Face Pull - Green band": "Face Pull|Green|Band|",
		"Chest Fly - Home cable": "Chest Fly||Cable|Home",
		"Squat - Barbell": "Squat||Barbell|",
		"Calf Stretch - Slant board": "Calf Stretch||Slant board|",
	}
	var wrong = []
	for n in want:
		if parts(n) != want[n]:
			wrong.append("%s -> %s (want %s)" % [n, parts(n), want[n]])
	ok(wrong.is_empty(), "names read into style, equipment and brand", wrong)

	# --- parts written back: the name it was ---------------------------------------
	var back = []
	for n in want:
		var s = LiftSpec.of(n)
		var again = LiftSpec.make(str(s.move), str(s.style), str(s.equip), str(s.brand))
		if Xp.normalize_exercise(again) != Xp.normalize_exercise(n):
			back.append("%s -> %s" % [n, again])
	ok(back.is_empty(), "a name read and written again is itself", back)

	# every variation of the library, read and written again
	var lib = []
	for e in LiftLibrary.catalog():
		for v in e.vars:
			var n = LiftNames.join(str(e.name), str(v))
			var s = LiftSpec.of(n)
			var again = LiftSpec.make(str(s.move), str(s.style), str(s.equip), str(s.brand))
			if Xp.normalize_exercise(again) != Xp.normalize_exercise(n):
				lib.append("%s -> %s" % [n, again])
	ok(lib.is_empty(), "every library variation round trips", lib.slice(0, 12))

	# --- picking parts -----------------------------------------------------------------
	ok(LiftSpec.make("Seated Row", "", "Machine", "Hammer Strength") == "Seated Row - Hammer Strength machine", "a seated row on a Hammer Strength machine", LiftSpec.make("Seated Row", "", "Machine", "Hammer Strength"))
	ok(LiftSpec.make("Seated Row", "", "Cable", "LF") == "Seated Row - LF", "a seated row on an LF cable (the cable is its usual)", LiftSpec.make("Seated Row", "", "Cable", "LF"))
	ok(LiftSpec.of(LiftSpec.make("Seated Row", "", "Cable", "LF")).equip == "Cable", "and it reads back as a cable")
	ok(LiftSpec.make("Bicep Curl", "Bayesian", "Cable", "LF") == "Bicep Curl - Bayesian LF cable", "a Bayesian curl on an LF cable", LiftSpec.make("Bicep Curl", "Bayesian", "Cable", "LF"))
	ok(LiftSpec.make("Shrug", "", "Dumbbell", "LF") == "Shrug - Dumbbell", "no brand on dumbbells", LiftSpec.make("Shrug", "", "Dumbbell", "LF"))
	ok(LiftSpec.make("Seated Row", "Iso-lateral", "Machine", "Hammer Strength") == "Seated Row - Iso-lateral Hammer Strength machine", "iso-lateral", LiftSpec.make("Seated Row", "Iso-lateral", "Machine", "Hammer Strength"))
	ok(LiftSpec.with_part("Lateral Raise - Freemotion cable", "brand", "LF") == "Lateral Raise - LF cable", "another brand", LiftSpec.with_part("Lateral Raise - Freemotion cable", "brand", "LF"))
	ok(LiftSpec.with_part("Lateral Raise - LF cable", "equip", "Dumbbell") == "Lateral Raise - Dumbbell", "cable to dumbbells drops the brand", LiftSpec.with_part("Lateral Raise - LF cable", "equip", "Dumbbell"))
	ok(LiftSpec.with_part("Bent Over Row - LF 1/2 kneel cable", "style", "Half kneel") == "Bent Over Row - Half kneel LF cable", "a style changed", LiftSpec.with_part("Bent Over Row - LF 1/2 kneel cable", "style", "Half kneel"))

	# --- the lists on the dials --------------------------------------------------------
	var st = LiftSpec.styles("Bicep Curl", ["Bicep Curl - Reclined", "Bicep Curl - Bayesian LF cable", "Shrug - Dumbbell"])
	ok(st[0] == "" and st[1] == "Reclined" and st[2] == "Bayesian", "styles: plain, then the player's, newest first", st)
	ok(st.has("Preacher") and st.has("Concentration"), "then the library's", st)
	var cnt = {}
	for x in st:
		cnt[str(x).to_lower()] = int(cnt.get(str(x).to_lower(), 0)) + 1
	ok(cnt.values().max() == 1, "no style twice", st)
	var eq = LiftSpec.equips("Calf Stretch", ["Calf Stretch - Slant board"])
	ok(eq.has("Slant board") and eq[eq.size() - 1] == "", "equipment: the dial's, the lift's own, then none", eq)
	var br = LiftSpec.brands(["Hammer Strength"], ["Home", "LF"])
	ok(br[0] == "Hammer Strength" and br[1] == "Home" and br[2] == "LF" and br.has("Cybex") and br[br.size() - 1] == "", "brands: the gym's, the player's, the rest", br)
	ok(LiftSpec.said("Bicep Curl - Bayesian LF cable") == "Bayesian · LF cable", "said short", LiftSpec.said("Bicep Curl - Bayesian LF cable"))
	ok(LiftSpec.family("EZ bar") == "barbell" and LiftSpec.family("Rope") == "cable" and LiftSpec.family("Slant board") == "other", "families")
	print("LIFTSPEC: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
