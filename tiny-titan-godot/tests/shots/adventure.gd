extends RefCounted
## Adventure tab walkthrough: the first page, quests (+ claim), trophies
## (+ filters, a trophy sheet), and the first page once in the Ember theme.
## Run with new / week / year; shots are prefixed with the data size.
##
## The first page is the weekly bounty while the campaign is off the screens
## (Campaign.ON_SCREEN false, since 2026-11-25): its sub-tab says "Bounty", it
## shows the big bounty card, the record and the past weeks, no boss, and a tap
## on the card opens the bounty's sheet. With ON_SCREEN true it is the campaign
## again (scrolled, a boss sheet), as before.

var fails = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _sheet_open() -> bool:
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			return true
	return false


## The first page while the campaign is off the screens: the weekly boss (WeeklyBossView, 2026-12-04).
func _bounty_page(main: Node, tree: SceneTree, tag: String) -> void:
	await ShotHelper.snap(tree, "adv_%s_boss_1" % tag)
	var keys = ShotHelper.walk(main).filter(func(n): return n is Button).map(func(n): return str(n.text))
	check(keys.has("Boss") and not keys.has("Campaign") and not keys.has("Bounty"), "the first page is called Boss")
	var rec = App.boss()
	check(rec != null, "there is a boss this week")
	if rec == null:
		return
	var name_label = null
	for n in ShotHelper.walk(main):
		if n is Label and n.text == str(rec.name):
			name_label = n
	check(name_label != null, "this week's boss is on it (%s)" % rec.name)
	check(ShotHelper.find_text(main, "FELLED") != null and ShotHelper.find_text(main, "CRUSHED") != null and ShotHelper.find_text(main, "BEST RUN") != null, "with the record: felled, crushed, best run")
	var words = ShotHelper.all_text(main)
	var named = Campaign.bosses().filter(func(b): return words.contains(str(b.name))).map(func(b): return str(b.name))
	check(named.is_empty() and not words.to_lower().contains("bounty") and not words.to_lower().contains("coin"), "no campaign boss, no bounty, no coins %s" % str(named))
	var views = ShotHelper.walk(main).filter(func(n): return n is BossView)
	check(not views.is_empty() and views.all(func(v): return str(v._boss_id).begins_with("wk_")), "every monster drawn is a weekly one (%d)" % views.size())
	ShotHelper.scroll_main(main, 700)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "adv_%s_boss_2" % tag)
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 3)
	# Tap the monster: its sheet opens.
	var head = ShotHelper.walk(main).filter(func(n): return n.has_meta("boss_head"))
	if not head.is_empty():
		head[0]._tap.call()
		await ShotHelper.wait(tree, 0.5)
		check(_sheet_open(), "a tap on the monster opens its sheet")
		await ShotHelper.snap(tree, "adv_%s_boss_sheet" % tag)
		_close_sheets()
		await ShotHelper.wait(tree, 0.3)


func _close_sheets() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()


func _first_card_with_tooltip(root: Node, tip: String):
	for n in ShotHelper.walk(root):
		if n is Card and n.tooltip_text.begins_with(tip):
			return n
	return null


func run(main: Node, tree: SceneTree) -> void:
	var n = App.sessions().size()
	var tag = "new" if n == 0 else ("week" if n < 20 else "year")

	App.go("adventure", "campaign")
	await ShotHelper.wait(tree, 0.7)
	if not Campaign.ON_SCREEN:
		await _bounty_page(main, tree, tag)
	else:
		await ShotHelper.snap(tree, "adv_%s_campaign_1" % tag)
		for y in [800, 1700, 2600]:
			ShotHelper.scroll_main(main, y)
			await ShotHelper.frames(tree, 3)
			await ShotHelper.snap(tree, "adv_%s_campaign_%d" % [tag, y])

	# Tap the current boss's portrait tile: its sheet opens (only while the campaign is shown).
	var cur = Campaign.boss_at(int(App.state.campaign.index))
	var tile = _first_card_with_tooltip(main, cur.name) if Campaign.ON_SCREEN else null
	if tile != null and not Campaign.is_echo(int(App.state.campaign.index)):
		ShotHelper.reveal(tile)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, tile)
		await ShotHelper.wait(tree, 0.4)
		var sheet_open = false
		for c in Kit.overlay_root.get_children():
			if c is Sheet:
				sheet_open = true
		print("CHECK boss sheet: open=%s" % sheet_open)
		await ShotHelper.snap(tree, "adv_%s_boss_sheet" % tag)
		_close_sheets()
		await ShotHelper.wait(tree, 0.3)

	App.set_adventure_tab("quests")
	await ShotHelper.wait(tree, 0.7)
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 2)
	await ShotHelper.snap(tree, "adv_%s_quests" % tag)
	var claim = ShotHelper.find_button(main, "Claim")
	if claim != null:
		var claims_before = App.claims().size()
		var xp_before = int(App.state.levels.hero.total)
		ShotHelper.press(claim)
		await ShotHelper.frames(tree, 6)
		print("CHECK claim: claims %d -> %d, hero xp %d -> %d" % [claims_before, App.claims().size(), xp_before, int(App.state.levels.hero.total)])
		await ShotHelper.snap(tree, "adv_%s_quests_claimed" % tag)
	else:
		print("no claimable quest with this data")
	ShotHelper.scroll_main(main, 600)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "adv_%s_quests_2" % tag)

	App.set_adventure_tab("trophies")
	await ShotHelper.wait(tree, 0.7)
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 2)
	await ShotHelper.snap(tree, "adv_%s_trophies" % tag)
	ShotHelper.scroll_main(main, 1500)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "adv_%s_trophies_scrolled" % tag)
	ShotHelper.scroll_main(main, 0)
	ShotHelper.press(ShotHelper.find_button(main, "Lifting"))
	await ShotHelper.frames(tree, 4)
	var txt = ShotHelper.all_text(main)
	print("CHECK filter lift: has 'Iron Curious'=%s has 'First Step'=%s" % [txt.contains("Iron Curious"), txt.contains("First Step")])
	await ShotHelper.snap(tree, "adv_%s_trophies_lift" % tag)
	# Tap a trophy tile: its sheet opens.
	var tt = ShotHelper.find_text(main, "Iron Curious")
	while tt != null and not (tt is Card):
		tt = tt.get_parent()
	if tt != null:
		ShotHelper.reveal(tt)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, tt)
		await ShotHelper.wait(tree, 0.4)
		await ShotHelper.snap(tree, "adv_%s_trophy_sheet" % tag)
		_close_sheets()
		await ShotHelper.wait(tree, 0.3)
	# (2026-12-04) The campaign's group is the weekly boss's: its chip says so, only the bounty_* trophies (weekly
	# bosses felled) are in it, and no trophy of the campaign, gear, companions or the shop is shown anywhere.
	check(ShotHelper.find_button(main, "Collection") == null, "no Collection chip (gear, companions, the shop are off the screens)")
	var wb_chip = ShotHelper.find_button(main, "Weekly boss")
	check(wb_chip != null, "the campaign's group is called Weekly boss")
	if wb_chip != null:
		ShotHelper.press(wb_chip)
		await ShotHelper.frames(tree, 4)
		await ShotHelper.snap(tree, "adv_%s_trophies_campaign_group" % tag)
		check(ShotHelper.find_text(main, "Boss Hunter") != null, "the weekly boss trophies are in it")
		var hidden_shown = Achievements.all().filter(func(a): return not Achievements.shown(a) and ShotHelper.find_text(main, Icons.strip_emoji(str(a.name))) != null)
		check(hidden_shown.is_empty(), "no campaign trophy in it (%s)" % str(hidden_shown.map(func(a): return a.id)))

	# The first page in another theme: nothing may stay blue.
	App.update_settings({"theme": "ember"})
	await ShotHelper.frames(tree, 4)
	App.go("adventure", "campaign")
	await ShotHelper.wait(tree, 0.7)
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 2)
	await ShotHelper.snap(tree, "adv_%s_%s_ember" % [tag, "campaign" if Campaign.ON_SCREEN else "bounty"])
	App.set_adventure_tab("trophies")
	await ShotHelper.wait(tree, 0.7)
	await ShotHelper.snap(tree, "adv_%s_trophies_ember" % tag)
	App.update_settings({"theme": "arcade"})
	await ShotHelper.frames(tree, 4)
	print("ADVENTURE DONE, failures: %d" % fails)
