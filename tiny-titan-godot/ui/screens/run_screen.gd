class_name RunScreen
extends UiScreen
## The Run tab (2026-12-18, the user: "make the running section separate and a training thing for marathon in 2027
## october 10th"): running has a tab of its own, built around the race being trained for.
##
##   Plan   the race plan (MarathonView.fill_plan): countdown, goal time, this week's runs with their ticks and
##          "Log it" keys, the long runs as a chart, every week by phase, the plan's own advice.
##   Watch  the watch's numbers (WatchView.fill): VO2 max, race predictions, resting heart rate... typed by day.
##   Stats  the running card, the miles of each plan week, the latest runs (MarathonView.fill_stats).
##
## The sub-tab is App.run_tab ("plan" | "watch" | "stats"; App.go("run", sub)). A page is built from the log each
## time: nothing here is kept but what the pages' own statics say (a picked bar, a folded phase).

func build() -> void:
	add_child(Kit.h1("Run"))
	add_child(Kit.sub_tabs([
		{"value": "plan", "label": "Plan"},
		{"value": "watch", "label": "Watch"},
		{"value": "stats", "label": "Stats"},
	], App.run_tab, App.set_run_tab))
	match App.run_tab:
		"watch":
			WatchView.fill(self)
		"stats":
			MarathonView.fill_stats(self)
		_:
			MarathonView.fill_plan(self)
