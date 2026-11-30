extends RefCounted
## A newcomer's first day (2026-11-29 polish; run with the "fresh" data, also --fingers): the Today card says
## "Start with one workout" with a Log key (it said "No pattern for today yet"), and the key opens the Log tab.
## Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func run(m: Node, t: SceneTree) -> void:
	main = m
	tree = t
	# (the fresh data starts at hero creation: a hero is made as the onboarding makes one)
	if App.profile() == null:
		App.set_profile({"name": "Newbie", "skin": 0, "hairStyle": 0, "hairColor": 0, "createdAt": App.now_ms()})
		await ShotHelper.wait(tree, 0.8)
	App.go("home")
	await ShotHelper.wait(tree, 0.8)
	var row = ShotHelper.walk(main).filter(func(n): return n.has_meta("first_day"))
	var key = ShotHelper.walk(main).filter(func(n): return n is Button and n.has_meta("first_day_log"))
	check(App.sessions().is_empty() and row.size() == 1 and key.size() == 1, "no workouts yet: the Today card says Start with one workout, with a Log key")
	check(ShotHelper.find_text(main, "No pattern for today yet") == null, "and not \"No pattern for today yet\"")
	await ShotHelper.snap(tree, "newcomer_1_today")
	if not key.is_empty():
		await ShotHelper.click(tree, key[0])
		await ShotHelper.wait(tree, 0.8)
		check(App.tab == "log", "the key opens the Log tab (%s)" % App.tab)
		await ShotHelper.snap(tree, "newcomer_2_log")
	# A newcomer's save has the training focus on ("upper": App.empty_saved), which can plan lifts with no log:
	# the first-day row is still there.
	App.update_settings({"focus": "upper"})
	App.go("home")
	await ShotHelper.wait(tree, 0.8)
	var row2 = ShotHelper.walk(main).filter(func(n): return n.has_meta("first_day"))
	check(App.sessions().is_empty() and row2.size() == 1, "with the training focus on too (%d lifts planned)" % App.plan().lifts.size())
	await ShotHelper.snap(tree, "newcomer_3_focus")
	print("NEWCOMER %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
