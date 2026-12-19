# Tiny Titan — notes for Claude sessions

Godot 4.7 game (GDScript). The open to-do list of the last session is NEXT.md. A pixel-RPG fitness tracker: the user logs lifting, bouldering,
runs, rides and body check-ins; a pixel hero levels up, fights bosses, earns trophies, gear
and pets. Read README.md first. It was built in a long cloud session on Linux; this folder
is the Windows handoff.

## About the user and how to work

- Not a programmer. Give short, plain updates and small steps. Don't ask lots of
  questions: make a sensible call, do it, say what you chose.
- Limited usage. Work economically; no fan-out of parallel agents unless the job needs it.
- Test before saying something works, and say plainly what you couldn't test.
- When you change how something looks, show a screenshot.
- What matters: it should look and feel like a satisfying game (vivid, colour-coded,
  things react when clicked), NOT a wall of small text and not one colour washed over
  everything. Logging a workout must be fast, and clicking "+ Set" or "Add" several
  times must never move the screen under the cursor.

- NO TIME IN THE APP (the user, 2026-11-30, after a "~15 min" estimate was added: "I've asked multiple times to take
  all the time out of the app, no timing lifts, sessions, having it on recaps etc"). Never build or bring back: a
  workout timer, time boxes or quick time picks on a lift or climb, a session's minutes on its row, sheet or tiles, time
  on the results reel, minute estimates, hours trained in Journey or a recap, session lengths in the training summary.
  Kept on purpose: a run's, ride's or walk's own total time (pace and best splits come from it; asked for on 2026-11-26).
  The rules still pay 2 XP a minute for a session that HAS a time (parity-locked); the XP list says "The session" for
  that line (`Parts.xp_label_no_time`). Times already logged stay in the save, unseen.

## What exists (all working as of the handoff)

- `game/`    Rules engine: XP, levels, PRs, 24-boss campaign, 187 trophies, 124 items,
             16 pets, quests, streaks, loot. Everything is derived by replaying the log,
             never stored. Ported from a TypeScript version and locked to it by fixtures
             in `tests/parity/`. Don't change rules or numbers unless asked; if you do,
             the parity tests fail by design.
- `avatar/`  Procedural pixel art (hero body from training levels, gear, pets, bosses,
             home gym). Pixel-exact parity test.
- `app/`     `app.gd` (autoload App: save file, derived state, all commands, navigation),
             `sfx.gd` (synthesized sounds), `inbox.gd` (phone inbox).
- `ui/`      `pal.gd` (colours: the one Workshop theme, see "THE WORKSHOP LOOK"), `ink.gd` (readable words),
             `pix_box.gd` (pixel-art 9-patch panels/buttons), `kit.gd` (toolkit),
             `widgets/`, `parts.gd` (shared rows/tiles), `icons.gd` (86 pixel icons, no
             emoji anywhere), `pixel_font.gd`, `backdrop.gd` (pixel sky),
             `ui_screen.gd` (base class), `screens/` (one script per screen).
- `main.gd`  The shell: column, tab bar, overlays, theme switching.
- Phone inbox: the user jots workouts in shorthand in a Google Doc on their phone; the
  game reads the doc (Settings -> Phone inbox), shows what it understood, imports what
  they confirm. Parser: `game/quick_log.gd`. A Google Doc is fetched as its zip export
  (HTML + `images/`), not plain text: `PhoneInbox.html_to_text` turns each picture into a
  `photo images/imageN.jpg` line, the parser puts up to three under a date into that day's
  body check-in (`data.photoRefs`), the review sheet shows them as thumbnails, and
  `import_entries` stores them as front/side/back photos via `App.import_photo_bytes`.
  Pictures stay in memory until import; the zip is a temp file in the data folder.
- Every screen is built in code (no .tscn per screen).
- Climb sessions (added 2026-11-15, after the handoff) can also hold roped routes and
  hangboard hangs, both inside the climb discipline so no new discipline was added:
  a route is a `climbs` entry with `style: "rope"` and `yds: "5.10a"` (its `grade` is
  the boulder grade it is worth, from `Xp.YDS_TO_V`); hangs live in an optional
  `hangs` array of `{edgeMm, sec, arms, addKg, count}`. New stats / PR / totals keys
  stay null until first used, because the parity tests compare dictionaries by key
  set and null counts as absent. Walkthrough: `tests/shots/climb_more.gd`.
- 15 "card hand" climbing trophies (ids `hand_*`: pair, straight, flush, blackjack…)
  were added 2026-11-15 on top of the ported 114. They read `s.hands`, filled by
  `Derive._deal_hands`. The parity test replays with only the fixture's 114 trophies
  (`Achievements.restrict_to`) and drops `hands` before comparing, so adding more
  trophies later means: add them, and they are simply outside parity. Unit test:
  `tests/hands_test.gd`.
- Added 2026-11-15 (afternoon): phone-note days edited after import now update the
  session/check-in they came from (sessions carry `inboxKey`; `PhoneInbox._resolve_updates`,
  entry field `replaces`); a Home card says "safe to clear it" once the whole note is imported
  (`PhoneInbox.note_all_in`); a "This week" card on Home (XP vs last week, sessions per
  discipline, PRs); hangboard records per edge (`prs.hangEdge`, `prs.hangOneArm`,
  `prs.longestHangSec`, 7 `hang_*` trophies, Journey chips); photo milestones
  (`s.body.photoSpanDays` / `photoMonths`, 5 `body_*` trophies, a "One month on" reel moment
  from `Diff.PHOTO_MILESTONES`). Parity strips `body.*` photo keys via dotted
  `POST_PORT_STATE_KEYS`. Unit test: `tests/extras_test.gd`.
- Lift library (added 2026-11-15, evening; rebuilt 2026-11-20 around movements, see "Movement
  and variation" below): Journey → Lifts. `game/lift_library.gd` holds the catalog (`MOVES`:
  101 movements, 339 variations, rows of [name, part, usual, only, also-works, tip, variations,
  other names]) and the pure logic: `catalog()`, `stats(sessions)` (per full lift name),
  `rows(sessions)` (one row per MOVEMENT, `done` = the variations logged, `st` merged; unknown
  logged movements appear as "Your own"), `variation_list(row)`, `query` filters/sorts,
  `rep_bests`. `ui/screens/journey_lifts.gd` is the screen and the movement's page (variation
  chips at the top switch it); typing in the search box refills only the list. "Add to today's
  workout" sets `App.pending_exercise`, which `LogLiftEditor.build` consumes. Tests:
  `tests/lift_library_test.gd`, walkthrough `tests/shots/lifts.gd` (year data).
- Movement and variation (2026-11-20, the user's rule): the exercise NAME is the movement,
  the VARIATION is the position or equipment. A lift is stored as ONE name, "Movement -
  Variation" (`LiftNames.SEP` = " - "), or the movement alone ("Pull-up", "Calf Raise"). The
  rules engine is untouched: it keys PRs by that name, so each variation has its own records
  and parity does not move. Screens split it (`LiftNames.split`): the movement big, the
  variation as a chip (`SessionView.variation_tag`, `Kit.clip_fit`).
  - `game/lift_names.gd` (`LiftNames`, pure): `VOCAB` (variation words: positions, grips,
    band colours, equipment), `canon(words, move)` writes a variation one way (positions
    first, then colours, then equipment: "Single arm cable", "Incline dumbbell"). A movement's
    `only` equipment is never said (Lat Pulldown is a cable, Pull-up bodyweight, Face Pull cable
    + rope); its `usual` equipment is the variation when nothing is written ("squat" is Squat -
    Barbell) and is dropped next to another word ("front squat" is Squat - Front). `ALIASES`:
    names that hide a variation (pec deck, skull crusher, slant board).
  - `resolve(typed, own)` -> {name, move, variation, kind, closest}: "exact" (one of the
    player's lifts, an alias, or a movement found by its words), "match" (found through one
    word several movements share, "row" / "curl" / "fly", or a typo: the review asks), "new"
    (`plain`: their words in title case without plural endings, equipment words moved to the
    variation; `closest` when one movement is clearly nearest). `QuickLog.pick_exercise` and
    `App.absorb_pt` (names typed in the Log tab) go through it, so a lift is filed the same way
    from the note, a table row or the Log tab.
  - `migrate(old, specials)` turns an old-style name into this form; it was run once on the
    user's real save (2026-11-20, backup in Documents\Tiny Titan backups), with the user's own
    shorthand passed as `specials` (never committed). The demo data uses the new names.
  - The Log tab's exercise keys show movement + variation; its search matches every typed
    word. The review's "pick another lift" lists every movement with its variations.
  - Where a lift was done is part of its variation (2026-11-21, "home cable is different than
    gym cable"): `VOCAB` has "home" (and "home gym") and "gym" as kind "place", written just
    before the equipment ("Chest Fly - Home cable", "Chest Fly - Gym cable", "Lat Pulldown -
    Single arm home"); `LiftMatch.STOP` no longer drops "home"; `LiftNames.plain` moves place
    words to the variation (`PLACE_WORDS`). A remembered name decision that only left the place
    out (made before) is worked out again (`QuickLog.pick_exercise`); one picked on purpose
    stays. Lifts logged before this keep their names ("Chest Fly - Cable").
  - Tests: `tests/lift_names_test.gd` (catalog sanity, every variation reads back as itself,
    the ways of writing a lift, migration), `tests/lift_library_test.gd`.
- 19 more chase trophies (ids `quirk_*`: Five by Five, Ladder, Pyramid, Streak Week,
  On the Nose, Commuter, Friday the 13th…) read `s.quirks`, filled by
  `Derive._deal_quirks`; also dropped by parity. Unit test: `tests/quirks_test.gd`.
- Weekly bounty, coins, shop, recaps (added 2026-11-15, night):
  - `game/bounty.gd`: a small boss every Monday-week. HP = 90% of the average session XP of
    the four weeks before (floor 500); the week's session XP is the damage (x1.5 for its
    weak discipline); beating it pays coins, 150% of its HP "crushes" it. It is a pure
    function of the log, run at the end of `Derive.derive` (`Bounty.settle` fills
    `s.weekly`); wins are NOT in `s.chronicle` (the Story page joins `Bounty.chronicle`).
    Screens: `ui/screens/bounty_view.gd` (card on Hero and Adventure, detail sheet), reel
    card type `bounty`. 18 monsters, three new boss sprites (mimic, bat, eye).
  - `game/wallet.gd`: coins are counted from the log (`Wallet.tally` fills `s.coins`;
    1 coin per 10 XP, plus bounties, bosses, trophies, quests). Purchases ARE stored:
    `saved.purchases` = [{id, itemId, cost, at, date}], replayed as steps
    (`Derive._apply_purchase`, item `how: "shop"`). `App.buy_item(id)`. Shop items are
    catalog items with `unlock.kind == "shop"`; one is 30% off each week (`Wallet.deal_id`).
    Screen: Armory -> Shop (`ui/screens/armory.gd`, buy sheet in `armory_detail.gd`);
    unowned shop gear is drawn on the hero with `Art.item_tryon_texture`.
  - 47 more pieces of gear (catalog 122): 33 in the shop, 8 for bounty wins (`bounty_*`),
    6 for hangboard / routes / photos / lift variety / card hands / Friday the 13th. New
    drawing kinds are listed at the top of `game/items.gd`; all are new `match` branches in
    `avatar/equipment.gd`, so the ported art is untouched. 11 more trophies (`bounty_*`,
    `shop_*`, `items_80`): catalog 171.
  - Parity: `Items.restrict_to(ids)` pins the 75 ported items the way
    `Achievements.restrict_to` pins the trophies, and `weekly` / `coins` are in
    `POST_PORT_STATE_KEYS`. The reel's new events come from `Diff.diff_extras`, called by
    `App`, so `diff_states` / `diff_bulk` / `diff_body` still match the fixtures.
  - `game/recap.gd` + `ui/screens/recap_sheet.gd`: a week or month as one poster (Journey ->
    Stats -> Recaps, the Hero tab's "This week" card, and a "recap is ready" card at the
    start of a week / month). "Save picture" renders the poster off screen to a PNG in
    Pictures/Tiny Titan (`App.recap_dir()`; inside the data folder during tests).
  - Shared widgets moved into `ui/kit.gd`: `pill`, `icon_chip`, `coin_pill`, `big_number`,
    `passthrough`, `hp_bar`, `switch` (`ui/widgets/pix_switch.gd`). Icons `coin`, `bag`.
  - Tests: `tests/bounty_test.gd` (bounty, coins, shop, new art), walkthroughs
    `tests/shots/shop.gd` (year and week data) and `tests/shots/bounty.gd` (year).

- Screenshots in the phone note (added 2026-11-16): a picture in the Google Doc is read, not
  just stored. `app/ocr.gd` (`Ocr`) has the text reader that is part of Windows
  (Windows.Media.Ocr) read the pictures through a PowerShell script it writes into
  `<data>/reading/` (removed afterwards; no window, nothing leaves the machine; other systems:
  `Ocr.available()` is false and every picture stays a progress photo). `PhoneInbox` starts it
  after unzipping (`_read_pictures`), polls it in `_process`, and keeps what was found per
  picture (md5 of its bytes) in `<data>/inbox_pictures.json` with the day it was first seen,
  so a picture is read once. `game/shot_reader.gd` (`ShotReader`, pure) turns the words and
  their positions into a reading: `run` / `ride` (labels Distance, Moving Time, Elevation
  Gain... with the number under or beside each), `body` (weight, body fat, the rest as a
  note), `text` (a screenshot it cannot use: shown as a "Picture left out" card with the
  reason, e.g. a walk) or `photo`. `QuickLog` gets the readings as `opts.shots` and turns a
  `photo images/x.png` line with a reading into that entry (`_shot_session`, `_shot_body`,
  `shot_date`). Dates: printed on the picture > the note's date line > the day first seen.
  Keys: a picture's entry is keyed by what it says (`shot_tag`), so a different picture is
  never an "edit" of an imported one. Entries carry `shots` (picture names) and `extras`
  for the review sheet. Tests: `tests/shot_reader_test.gd` (made-up pages laid out like real
  screenshots), walkthrough `tests/shots/pictures.gd` (`new` data; draws fake screenshots and
  runs them through the real Windows reader). The real doc was checked with `realdoc`
  (`TINY_TITAN_UNITS=lb,mi` shows pounds and miles).
- Also 2026-11-16: an undated typed line changed on a LATER day is a new entry, not an edit
  of the old one (`PhoneInbox._resolve_updates` compares the dates).
- Also 2026-11-16: one climb in the note can hold several results (`QuickLog._climb_item`).
  Every result word is its own tally with the number beside it: `v3 send 3 attempts` is
  1 send + 3 attempts (an attempt is a try that did not go, as in the Log tab), `v4 5 attempts`
  is attempts only, `v3 3rd go` / `send in 3` is a send on that go (N-1 attempts), `no send`
  makes it all attempts, and `3 attempts` with no grade after a comma belongs to the climb
  before it. What it cannot tell apart stays a problem line, never a guess.
- Also 2026-11-16: a vest walk may be written as a sentence (`2.5 mile walk with 30 lb vest`).
  `QuickLog._misc_kind` accepts a misc activity's words anywhere in a line that has a distance
  and no `NxM` sets, so `weighted vest walking lunge 3x10` stays a lift.
- Also 2026-11-17, two things the phone note could not read:
  - A decimal typed without its zero (`.75 mile walk 15lb vest`, `@ .5`): `QuickLog.lead_zeros`,
    applied in `_line` BELOW the title / note lines, so a note keeps its words and an entry
    imported earlier keeps its key (the key is made from the normalised lines).
  - A number inside an exercise name (`neck 4 way - 3x20@10`, `1 arm row 3x10 @ 40`). A lifting
    line is still cut at its first number; only when that does not read, `_later_cut` tries a
    later start, and takes it only when the words before it are clearly a name: an exercise
    already logged (`_knows_exercise`), a name cut off by a dash or a colon, or a number followed
    by a word from `NAME_NUMBER_WORDS` ("way", "arm", "degree"...) or a short form names use
    (`LiftMatch.WORDS`: "1UE"). Amounts (`AMOUNT_WORDS`: `bench 3 sets of 5 at 80`,
    `bench 80 - 3x5`) stay problem lines, with the same message.
  - The review sheet says WHY a line was not read (`InboxSheet._unread_card`: the line and its
    reason, which carries an example); the reason used to sit in a tooltip.
- Lift names that are not exact (added 2026-11-17): `game/lift_match.gd` (`LiftMatch`, pure).
  A typed lift name is compared by its WORDS: order, dashes, commas, plurals, short forms
  (`WORDS`: db, 1UE, pulley...), words written apart (`PAIRS`, `TAILS`: "push down") and one
  typo in a word of five letters or more do not count; a word that only says a library lift's
  equipment or body part is not held against it ("chest fly - cable" is Cable Fly), other
  equipment costs (`WRONG_GEAR`). `find(typed, known)` scores candidates: `SAME` (0.95) and up
  is the same lift, `CLOSE` (0.5) and up is offered as closest.
  - `QuickLog.pick_exercise(typed, ctx)` returns {key, typed, name, kind, closest}: a name
    already decided, else `LiftNames.resolve` (since 2026-11-20; see "Movement and
    variation"). Needs `opts.own` (lifts actually logged) and `opts.names` (decisions).
    `LiftMatch` now only reads words (`tokens`, `words`, `key`, `typo`, `alike`) and ranks
    names for the picker (`find(typed, names)`).
  - A lift entry carries `names` (the picks that are not exact). The review sheet shows a row
    per name (`InboxSheet._name_row`): what was written, what it is taken as, and three keys:
    yes / no (a lift of its own) / another (`_pick_other`: nearest lifts, search, or a typed
    name). An answer is stored at once in `saved.inbox.names` = {`LiftMatch.key(typed)`: lift
    name, "" = its own lift} (`PhoneInbox.name_lift`), the note is read again
    (`PhoneInbox.reparse`, nothing is fetched) and the sheet is rebuilt in place (`_fill` /
    `_refill`: ticks and moved dates are kept, the answered row stays put). A row imported as
    shown is remembered too (`import_entries`), so the same words are asked about once.
    Settings -> Phone inbox shows the count with a Forget key. A decision never changes an
    entry's key (keys are made from the typed lines).
  - `Sheet` (ui/widgets/sheet.gd): the slide-in now goes through `_layout` (`_rise`). Before,
    a sheet whose wrapped text settled after opening (the review sheet) was left hanging above
    the bottom edge, and jumped down the first time its content changed.
  - Tests: `tests/lift_match_test.gd`, more in `tests/quick_log_test.gd`, walkthrough
    `tests/shots/names.gd` (`new` data).
- What you did, trends, physical therapy (added 2026-11-19):
  - `ui/screens/session_view.gd` (`SessionView`). `lift_rows(data, opts)` lists a lift session
    exercise by exercise: name, sets, and a tag from `LiftTrend.compare` (NEW, PR, +2.5 lb,
    -4 reps, same); a row opens the lift's page. The phone note's review uses it for a lift
    entry (no longer one paragraph; `opts.pending`, `opts.skip_id` for an edited day), and so
    does `SessionView.open(session)`: the detail sheet a session row now opens
    (`Parts.session_row`; the Edit key is inside the sheet).
  - `game/lift_trend.gd` (`LiftTrend`, pure): `day`, `by_day`, `series(history, "weight" |
    "reps" | "volume" | "e1rm" | "hold")`, `per_week`, `weekly_rate`, `compare`, `change`.
    `ui/charts/week_bars.gd` (`WeekBars`, and `WeekBars.Dots` for one week) draws days done
    per week.
  - The lift page (`JourneyLifts.open_detail`, or `open_named(name, opts)` from any list of
    exercises): the movement, its variation chips (only the ones done and "+N more" when
    there are many), three view keys (see "Three views of a lift" below), the physical
    therapy card, "How to do it", the Add key.
  - Physical therapy: `game/pt.gd` (`Pt`). Which lifts are PT is STORED, not derived:
    `saved.pt` = {normalized lift name: {name, perWeek}} (`App.pt()`, `set_pt`, `set_pt_goal`).
    A lift gets there by "(PT)" in front of an exercise in the phone note (`Pt.untag` in
    `QuickLog._parse_lift`; the exercise carries a transient `pt: true`) or typed in the Log
    tab, both through `App.absorb_pt` (called by `commit_sessions` / `update_session`: the tag
    comes off the name, the lift is marked, the flag is dropped), or by the switch on the
    lift's page. Names: the tag is part of the decision's key (`pick_exercise(typed, ctx, pt)`:
    "ptsquat"), a lift the player already does and tags for the first time is a "match" (the
    review asks once), and "no" keeps it apart as "PT <name>" (`_apart_name`).
    `Pt.status(sessions, marks, today)` gives a row per PT lift: this week's days (Monday
    first), days left, state done / on / behind, eight weeks against the goal, the run of
    weeks on target; a mark on another name of a library lift covers the lift (`Pt.mark_of`).
    UI: `ui/screens/pt_view.gd` (`PtView.card()` on the Hero tab under the bounty, only when a
    lift is marked; `PtView.open()` the sheet with a goal per lift, 3 days a week to start
    with), PT badges in exercise rows and the lift library, colour `Pal.PT`, icon `pt`.
    Being PT changes no XP and no rule, so parity is untouched.
  - Tests: `tests/lift_trend_test.gd` (trends and `Pt`), more in `tests/quick_log_test.gd`,
    walkthrough `tests/shots/detail.gd` (year data).
- Holds and tables in the phone note (added 2026-11-19):
  - A hold (a stretch): a set with `holdSec` (seconds each rep is held) and no weight:
    `{reps, weightKg: 0, holdSec}`. In the note seconds are written `30"` (also `30''`, `30s`,
    `30 sec`), where a weight would be or as the set itself: `3x1@30"`, `3@30"`, `3x30"`,
    `30" x3` (`QuickLog.parse_sets` turns them into a `30sec` token: `hold_token`,
    `_hold_item`). The rules engine does not know holds: a hold counts as the rep it is
    stored as, so no XP number changed and parity is untouched. What does know them:
    `LiftTrend` (`is_hold`, `hold_text`, `held`, `day().holdSec` / `holdTotal`, series
    "hold", `compare().sec`), `LiftHistory.describe_sets` ("3 x 30 s hold"),
    `LiftLibrary.stats` (keeps `holdSec`), the lift page (a Hold trend and "s longest hold"
    where the weight would be) and `LogLiftEditor.draft_from_sets` / `sets_from_draft`, which
    carry the seconds through an edit (the editor has no field for them yet).
  - Google's export writes some characters as codes (`3x30&rdquo;` for the curly quote a
    phone types after 30): `PhoneInbox.decode_entities` (named, decimal and hex codes) runs at
    the end of `html_to_text`. An undecoded code is why a line can look fine in the doc and
    still be "not read": print `App.inbox.last_text` (the `realdoc` walkthrough does).
  - A table: `PhoneInbox.html_to_text` turns every table of the Google Doc into one line per
    row, `| cell | cell |` (`_tables_to_rows`). `QuickLog._table_line` reads those: a row
    naming its columns is a header (`table_role`: date, exercise, variation, pt, weight, hold,
    sets, reps, "Set 1"..., note), the rows under it become ordinary lines (`table_row`:
    `<exercise> - <variation> - <reps> @ <weight>`, a date cell as a date line, a PT cell
    as "(PT)", a note cell as `note:`), so names, PT and holds work as in typed lines. Rows
    that are empty are skipped; a row that cannot be read is a problem with its reason; a
    table without a header is read row by row as a line. Typed `| a | b |` lines work too.
    A row with one filled cell is that cell typed as a line (a date that starts a day),
    unless it is just words in the Exercise column (`_lone_exercise`: an exercise with no
    sets yet, reported as "no sets or reps in this row").
  - Table rows as they get filled in mid-workout (2026-11-20): a row with numbers and no
    exercise goes on with the exercise of the row above (`ctx.table_last`; a date row or a
    header ends it), so a second weight is its own row; words in the Weight cell ("blue
    band") are the resistance: they join the variation and the sets get `@ bw`, so no
    "no weight given" warning. `table_row` writes `name ¦ sets` (`TABLE_MARK`): the lift
    parser cuts the name there instead of at the first number (a "1 arm" variation is
    safe), and `_line` sends such a line straight to the lift parser (`_lift_line`), so
    "rope pushdown" or "dead hang" in the Exercise column is never read as a climb or a hang.
    Verified 2026-11-19 on the real doc: it now begins with a `#` hint line (skipped, like
    every `#` line) and a table headed Exercise, Variation, Weight, Set 1 to Set 4 with empty
    rows; the typed lines under it read exactly as before (same entries, same keys).
- THE LIFT PAGE IS ONE SCROLL (2026-11-30, the user: "Want it to be really easy to click on an exercise (either when
  doing it that day or looking at history or looking at our full exercise library) and look at all the days it's been
  done, the max weight, the max tonnage, and looking at all the reps at any given weight. It's getting better but still
  clunky to look at. That's the main thing I care about"). `ui/screens/lift_page.gd` (`LiftPage`) replaced the three
  views below (Compare / Progress / Logbook keys are gone; `opts.view` is no longer read). Under the variations
  (`JourneyLifts.open_detail`, which calls `LiftPage.build(box, ctx)`; `LiftPage.redraw(ctx)` after a switch on the page):
  - RECORDS: four tiles two by two (`_records`, metas `lift_records`, `lift_record` = heaviest | tonnage | reps | done,
    band | hold | hold_day | reps_day by what the lift is about, `record_value`): heaviest set (per dumbbell: "lb each"),
    best tonnage (a day's weight moved, as the rules count it, whole numbers), most reps in a set ("MOST REPS (L+R)"),
    days done (since, last). A tap opens that day's session sheet. Then jump keys (meta `lift_jump` = chart | weights |
    days) that scroll the sheet there.
  - The DAY: "TODAY VS LAST TIME" (meta `lift_section` = today) when the page is about a day (today's workout, a session
    it was opened from, the phone note's sets, or the Log tab's typed sets): `LiftViews.compare` with `lite` (no
    best-day switch, no ghost, no strength level, no plateau: those are under MORE). Otherwise "Last done <day>: <sets>"
    (meta `lift_past`) and the NEXT TIME card.
  - CHART (`ui/charts/lift_bars.gd`, `LiftBars`): one bar a workout, evenly spaced, its number on top when there is
    room (else the picked, the best and the last, never overlapping), new bests gold, the note's day green; NO hover: a
    TAP picks a bar and the line under it says that day (meta `chart_day` = date). Metrics (meta `chart_metric`):
    weights Heaviest / Tonnage / Total reps; bodyweight Best set / Total reps (+ Tonnage with body load); bands Band /
    Best set / Total reps; holds Longest hold / Time in all. Last 12 / All N (meta `chart_range`). Remembered while the
    game runs (`chart_metric`, `chart_range`).
  - REPS AT EACH WEIGHT (`weight_rows`, metas `weight_row` = the weight as written, `weight_open`, `weight_best`): every
    weight ever used (bands: "REPS WITH EACH BAND"), heaviest first, BEST n (gold with NEW when the latest day set it),
    "n days · last", every day's reps on one line; a tap opens the row into a line a day. 8 then "Show all" (meta
    `weights_all`).
  - EVERY DAY (`_day_row`, metas `day_row` = session id, `day_sets`, `days_month`, `day_pr` on the compare tag,
    `log_edit`, `days_total` on the head = the weight moved in all): newest first by month, each weight written once with
    its reps ("135 lb × 5 · 225 lb × 5, 5"), "N lb moved · N reps", the change against the day before
    (`SessionView.compare_tag`), Edit; 10 then all (meta `days_all`).
  - MORE (folded, `LiftPage.more_open`, meta `lift_more`): plateau, ghost duel, strength level, the calendar
    (`LiftViews.calendar`, split out of the logbook). Then "SETTINGS FOR THIS LIFT" (PT, L+R, weight jumps, dumbbells),
    the goal, how to do it, Add, Rename.
  - The variations at the top: done ones by gym when there are several (`JourneyLifts.gym_words`: "AT SOUTH GYM · LF" by the
    player's gym, "AT HOME", "ANY GYM" for free weights, "NO GYM SAID"); the ones not tried behind one key "Other ways to
    try · N" (meta `variation_more`) when some are done.
  - Opened from: the library, a session's exercise rows, the Today card, Coming up, PT, goals, missions, and now the
    Log tab: every exercise card of a lift done before has a "History" key (meta `history_key`,
    `LogLiftEditor._open_history`): a saved workout opens on that session, a new one passes the typed sets as
    `opts.pending` with `word` "This workout" (`LiftViews.note_word`: "THIS WORKOUT VS LAST TIME").
  - `LiftTrend.SAME_KG` 0.02: two weights closer than that are the same in `compare`, `pairs` and the heaviest record
    (a weight typed in pounds comes back a few grams off; it read "-0 lb, a lighter day").
  - The Log tab: a dumbbell lift switched to BW / Band / Hold keeps its ×2 line, switched off (`_pair_kept`): the line
    going away moved the keys above it when the page was at its end.
  - Tests: walkthroughs `tests/shots/liftpage.gd` (year data, also --fingers), progress, rungs, detail, curls, sides,
    dumbbells, bands, lifts (updated); `tests/shots/lifts_own.gd` (LIFTS_OWN_SAVE = a save kept OUTSIDE the project:
    snaps the player's own lifts' pages into the run's shots folder; delete it after).
- (Replaced by the one-scroll page above, 2026-11-30.) Three views of a lift (added 2026-11-20, after "still not great how it shows exercise
  progress"; modelled on Hevy's "previous" column, Fitbod's "estimated strength" and time
  ranges, PR crowns on charts, heatmap calendars): `ui/screens/lift_views.gd` (`LiftViews`).
  Three keys under the variation chips; only the part under them is rebuilt when one is
  picked; `LiftViews.last_view` remembers the last one (from a list of exercises the page
  opens on Compare: `opts.view`). `ctx` = {sheet, lift, history (newest first, the note's
  sets among them), cur, st, wu, goal}; `opts.session_id` makes a logged session `cur`.
  - Compare: a versus card (last time or the best day, chips to switch, against this time,
    "IN YOUR NOTE" for the note's sets), a verdict banner (record gold, up green, down
    orange, same grey), the sets side by side with a change pill each (`LiftTrend.pairs`),
    three total tiles, the records beaten (`LiftTrend.records`) or the best still to beat,
    and a "Next time" target (`LiftTrend.next_target`, double progression: +1 rep on the
    weakest working set until all match, then +2.5 kg / 5 lb). No target for a PT lift.
  - Progress: a metric picker (Top set, Strength = estimated 1RM, Reps, Moved; holds: Hold,
    Reps; bodyweight: Best set, Reps in all), range chips 1M / 3M / 1Y / All (only those
    shorter than the history), a headline (change, sessions, per month), `ProgressChart`
    (`ui/charts/progress_chart.gd`: line, the day's work as bars, gold squares on new bests
    from `LiftTrend.record_points` over ALL the history, a crown on the best, the note's
    point green), the records tiles (`JourneyLifts._records`) and `RepLadder`
    (`LiftTrend.rep_ladder`: heaviest weight for 1, 2-3... reps).
  - Logbook: `LiftCalendar` (`LiftTrend.calendar`: 8 to 16 weeks depending on how long the
    lift has been done, bigger days brighter, new bests ringed gold), WeekBars with the goal
    for a PT lift, then sessions month by month as `SetBlocks` (a block per set, height =
    weight against the lift's best, reps on top), 10 then "Show all".
  - `SparkBars` (`ui/charts/spark_bars.gd`): the last 7 times + this time as small bars,
    beside every exercise in `SessionView.lift_rows` (the review: green, gold for a record)
    and every movement in Journey -> Lifts.
  - Tests: more in `tests/lift_trend_test.gd`; walkthrough `tests/shots/progress.gd` (year
    data; it logs a lighter day and a day of 8s first, since the demo bench only goes up).

- Missions, the day's plan, morning goals on the phone (added 2026-11-20, after "there's
  always a time task but we never input workout time"):
  - `game/missions.gd` (`Missions`, pure) replaces the ported quests IN THE GAME;
    `game/quests.gd` stays only for the parity test. `day_plan(sessions, today, marks)` is
    worked out from the log BEFORE today (so it does not move while the day is logged):
    `likely_lifts` (done on this weekday before, or due by the lift's usual gap; a lift with
    a weekday habit is not "due" on other days), the day's body area (`GROUP`, "Back day"),
    a movement of that area never done (`STAPLES` first, three to pick from by the date),
    PT still to do this week, `likely_others` (climb, run, ride, misc).
  - `daily(today, data, state, claims)`: show up, "Beat it" on the two likeliest non-PT
    lifts (done when today's sets compare "up" or set a record; `aim` = next_target),
    try something new, physical therapy, the likely climb / run / ride, read; "XP hunter"
    only on a day with fewer than three. `weekly(...)`: days, set a record, explore (a new
    movement), PT on target, the main other activity of the last four weeks, XP, body
    check-in. Ids `t:<date>:<slug>` / `tw:<week>:<slug>`. NO mission is about minutes.
    Missions use the Quests dictionary shape (+ `lift`, `aim`, `why`), so `Parts.quest_list`,
    claims, coins and the replay are unchanged (a claim stores its own XP).
  - `App.quests()` = {daily, weekly, yesterday (done, unclaimed: workouts are often imported
    the day after)}, `App.plan()`, `App.mission_data()`; both cached until the data changes.
  - `ui/screens/today_view.gd` (`TodayView.card()`): first on the Hero tab, then "From
    yesterday" and "Missions". A lift row opens its page on Compare; a mission with `lift`
    does too (`Parts.quest_list`). The Adventure tab shows missions with their words.
  - Morning message: `app/morning_alert.gd` (`MorningAlert`) + `tools/morning.gd`. Windows Task
    Scheduler runs `godot --headless --path <project> --script res://tools/morning.gd` daily
    (Settings -> Morning goals: switch, time, Send a test, Copy topic; `settings.morning` =
    {on, topic, time ("00:00" by default, up to 11:30), server}). The tool reads save.json itself (never writes; `App._ready`
    returns at once when the command line has `res://tools/morning.gd`) and posts
    `Missions.morning_text` to ntfy (https://ntfy.sh/<topic>; the phone runs the ntfy app).
    `-- --dry-run` prints, `-- --test` sends even when off; after noon it sends nothing.
    Verified 2026-11-20 against a local stand-in server and a copy of the real save; the
    task itself was NOT created (the switch is the user's to flip; `schedule_command` was
    checked by building its objects without `Register-ScheduledTask`).
  - Tests: `tests/missions_test.gd`; walkthrough `tests/shots/today.gd` (year data).
  - Training split (2026-11-21, "I do a pull day, push day, then leg day, in that cycle"):
    `settings.split` (`Missions.SPLITS`: "auto" = none, "pull_push_legs", "push_pull_legs",
    "upper_lower"; Settings -> Training split). With a split, `Missions.day_kind` takes the
    kind of the last lift day before today (`kind_of_day`: the kind most of its working,
    non-PT exercises belong to; `kind_of(lift)` from the body part, face pulls and rear delts
    pull) and plans the next one in the cycle; only lifts of that kind are planned (forearms,
    core, stretches go with any day), "try something new" comes from that kind's staples.
    `settings.dayPick` = {date, kind}: the Today card's chips plan today as another kind
    (that date only; tapping the split's own kind drops it). Plan fields `split`, `cycle`,
    `kind`, `after`, `afterDate`, `picked`; `Missions.kind_why` ("Yesterday was a pull day").
    Rest, with or without a split: a non-PT lift done under `REST` (half) of its usual gap
    ago is not planned unless it has a weekday habit (2+ times on this weekday); before, one
    Saturday squat made a squat "due" two days after the last one. The user's save has
    "pull_push_legs" (set 2026-11-21, backup "2026-11-21 before training split").
  - The ways to do a goal (2026-11-21; a Gym / Home switch with home equipment was tried the
    same day and REMOVED: "I never asked to have separate gym and home exercises as a
    dichotomy... I want those variations to be how I used them"). `likely_lifts` plans a
    MOVEMENT (all its variations' dates together; `name` = the variation done last,
    `variations` the latest first; a PT lift stays on its own). `options_for(l, hist, avoid,
    marks)`: the lift, the other variations the player logged (all history), then one other
    movement of the same part and kind they have done and that is not in the day's plan;
    each with its own last sets and aim. The "Beat it" mission (`lift` = the first, "Or: ...",
    `ways`, id still from the planned name) is done by any way or ANY variation of the
    movement, beaten or done for the first time (`beat_any`). The Today row shows the others
    as chips; the morning message lists every way with its own aim ("  or ..."). Nothing is
    suggested from equipment the player has not used ("Try something new" aside).
    A planned lift is also done by a movement STANDING IN for it (`stands_in` / `same_of`: the
    same body part and kind, not itself a movement of the day's plan, `plan.moves`): cable
    tricep extensions tick the pushdown row.
  - Done boxes (2026-11-21, "hard to tell which ones have been completed"): every Today row
    ends in `TodayView._tick` (empty while to do, a green tick once done today; meta
    `done_tick`), the same for every colour; the card no longer turns a done lift green. "Try
    something new" ticks when its mission is done. The PT row and mission are about TODAY
    ("PHYSICAL THERAPY TODAY", done/needed today; mission "Do today: ..."). The Adventure tab
    says "Missions" (it said "Quests": the same thing).
- Clearing the note's table (2026-11-21, "takes a long time to manually clear each section"
  on mobile; "as long as it doesn't mess with the current workout I'm inputting"): the game
  only READS the doc, so `app/doc_clear.gd` (`DocClear`) holds a Google Apps Script
  (`SCRIPT`, with a token from `new_token`) the player pastes into the doc once and deploys
  as a web app ("Execute as me, anyone"; `/** @OnlyCurrentDoc */` keeps Google's consent to that
  one doc); its link and the token are `saved.inbox.clear` =
  {url, token, on} (Settings -> Phone inbox -> "Clear the table after import": switch,
  Set up sheet with Copy the script, the link, Test, Clear now). `PhoneInbox._tables`
  (`DocClear.table_rows` of the last export) + `clear_rows()` -> `DocClear.plan`: a table
  row goes when its line is in an imported entry's `raw` and in no entry not imported (the
  same text in both: neither); headers never; a date row only when its day is before today
  and every row under it is empty or going. Each row is sent as `table.row.hash` (md5 of
  `row_text`: filled cells, lower case, spaces collapsed, " | "); the script empties it only
  when its text there still hashes the same, so rows typed or changed since the note was
  read stay. `import_entries` ends with `_clear_after_import` (when on). GET, not POST
  (Apps Script answers a POST with a redirect). Not set up on the user's save: they do the
  Google part (authorising the script is theirs). Test: `tests/doc_clear_test.gd` (needs
  Node.js for the script part: `tests/doc_clear_stub.js` runs SCRIPT on a pretend doc).
- The day's plan in the note (2026-11-21): script VERSION 2 (`DocClear.SCRIPT_VERSION`; a ping
  says which; Settings' Test asks for an update when old) also writes plans (`writePlan`):
  a date row and a row per lift ([exercise, variation, weight]: `DocClear.plan_rows`, the
  weight to aim for in the player's unit; then the movement to try, then PT as "(PT) ...")
  under the table's last filled row, by its header's columns, rows added when short, never
  twice for a date. Every row it writes starts with `QuickLog.PLAN_MARK` ("▸"):
  `QuickLog._table_line` strips it and skips a marked row with no sets without a problem;
  `DocClear.row_line` strips it too (so a filled plan row clears like any other) and `plan`
  also clears marked rows never filled in (`_unfilled_plan`: only Exercise / Variation /
  Weight hold anything) once their day is over. `tools/morning.gd` writes the plan before
  the push when `saved.inbox.clear.plan` (default on) and adds "Today's plan is in your
  note"; Settings has the switch and "Write today's plan now" (`PhoneInbox.write_plan_now`).
  The user must paste the new script and deploy a new version (same link) for it to work.
- Muscle map (2026-11-21): `game/recovery.gd` (`Recovery.heat(sessions, today)`): per body part
  a heat 1 = worked hard today, fading over RECOVER_BIG (3) / RECOVER_SMALL (2) days; a lift
  warms its part fully per FULL_SETS (4) sets and the library's "also works" parts by half;
  climbs / runs / rides warm parts (`OTHER`). `HeroBody.draw_muscle_map` (the bare figure,
  parts tinted amber to red by `fig.owner` names: pec, delt, upper / peak, fore, thigh,
  calf, neck, torso = core in the middle and back at the sides), `Art.muscle_texture`
  (cached by heat). `ui/screens/recovery_view.gd` (`RecoveryView.row()` on the Today card
  when the player lifts, `open()` the sheet). Test: `tests/recovery_test.gd`.
- Perfect day (2026-11-21): `Missions.day_boxes(plan, sessions, today)` = the Today card's boxes,
  ticked the same way (`new_done` for the movement to try); a daily mission `t:<date>:perfect`
  (`perfect: true`, PERFECT_XP 300, one step per box) when there are two boxes or more.
  `TodayView._perfect_row`: a chest that fills, "Open the chest" (bursts, floaters,
  `Sfx.level_up`, `App.claim_quest`), then "Opened". Walkthrough: `tests/shots/today.gd`.
- Pushes that open the note, and an evening check (2026-11-21): `MorningAlert.send(..., click)`
  adds ntfy `Click` and an "Open note" action with the Google Doc link (`note_link`), for the
  morning push and Settings' test. Evening: `settings.morning.evening` / `eveningTime` (19:00;
  12:00 to 23:30), its own task `TASK_EVENING` running `tools/morning.gd -- --evening`
  (`schedule(on, time, task, extra)`): it reads the save and the note (`note_sessions`: what
  is typed there for today, imported or not) and sends `Missions.evening_text` (what of
  `day_boxes` is still open, "open your chest" when all are ticked, nothing when there is
  nothing to say). The switch is the user's to flip (it registers a Windows task).
- Weekly recap to the phone (2026-11-21): `app/recap_push.gd` (`RecapPush`). `main.gd` calls
  `send_if_due` 6 s after start (`MorningAlert.recap_due`, pure): Morning goals on, `settings.morning.recap` (default on), last
  week not yet sent (`recapSent`) and not empty -> the poster without progress photos
  (`r.photos = null`: ntfy.sh is public and keeps attachments a while), saved to its own
  file (`RecapSheet.save_picture(r, file_name)`) and PUT as an attachment
  (`MorningAlert.send_picture`), then deleted. Never with TINY_TITAN_DATA set (tests,
  scratch copies) unless `--recap-push-test`. Checked 2026-11-21 against a stand-in server.
- Bigger record moments (2026-11-21): a "pr" card in the results reel adds `Sfx.level_up`,
  confetti, `_shake()` (kills a running shake first) and `_fireworks(card)`.
- Hero mood (2026-11-21): `Recovery.mood(sessions, today)`: "tired" after TIRED_STREAK (6) days
  in a row with a workout (a rest day ends it), "pumped" on a day with a workout, else "".
  `App` sets `Art.mood` whenever it derives; `Art.body_input` passes `mood` and `_hero_sig`
  includes it. `HeroFigure`: pumped = lift +0.07 / bulk +0.03, a flushed skin, a grin; tired
  = shoulders a pixel lower, heavy lids, a sweat drop, paler skin (`_mood_skin`). The classic
  look ignores it (parity_art unchanged).
- Ghost rival (2026-11-21): `LiftTrend.ghost(history, cur)` = the session closest to GHOST_DAYS
  (28) before `cur`, 3 to 6 weeks back, scored by `ghost_score` (estimated 1RM, else the
  longest hold, else the most reps in a set): {ghost, days, you, them, pct, won, tie}. The
  Compare view adds `LiftViews._ghost_card` (the hero against a see-through, flipped copy, a
  bar each, the verdict; a burst on a win through a weak reference, since the page can be
  rebuilt before it fires). Tests: lift_trend_test, the progress walkthrough.
- The phone logger (2026-11-21, "I want the typing/clicking process to be as easy and smooth as
  possible"): the note's script (now `app/doc_script.js`, VERSION 3; `DocClear.script_for`
  puts `app/doc_logger.html` into it as `PAGE` and the token everywhere) serves a mobile page
  at `?page=log&token=` (`DocClear.logger_url`, `MorningAlert.logger_link`). It calls the
  script with `google.script.run` (`apiToday`, `apiLogSet`, `apiAddRow`, `apiAddLine`,
  `apiClearCell`, `apiSetCell`, `apiFeel`; in a test stand-in `?api=` with fetch) and only
  ever writes TABLE rows under today's date row, so the game imports and clears them as
  typed rows: a set goes in the next empty Set cell of the exercise's last row when the
  weight is that row's (or the row has no set yet: its weight is replaced), else a new
  row under it (a row without a name = more sets of the one above); holds are `30"` in
  Weight and times in the Set cells; bodyweight is "bw"; added exercises are marked like
  plan rows (skipped until a set is logged); climbs / pages / weigh-ins / runs / rides /
  notes are single-cell rows ("v4 send", "read 20 pages", "weight 182.4", "run 3.1 mi
  28:00", "note: ..."), which the parser reads as typed lines. The page: cards with
  steppers (only the number redraws; a redrawn button never hears the finger lift, which
  made a hold run away), LOG SET, chips to undo, a rest timer (vibrate, beep, -15/+15),
  the screen kept awake, auto-scroll to the next exercise when one reaches its sets, an
  add sheet (the player's lifts), quick adds and Tired / Okay / Strong. The game sends what
  it needs with the plan (`DocClear.plan_info`: unit, step, the day's label, the player's
  lifts with their last weight, an aim per planned lift and PT; kept under `INFO_MAX` in a
  link). Pushes carry "Log workout" (tap) and "Open note" actions; Settings -> Phone inbox
  has "Phone logger: Send to phone / Copy". Tests: `tests/doc_clear_test.gd` (the calls on
  a pretend doc, what the game reads back), and the page was driven in a browser at phone
  size against `tests/doc_clear_stub.js` (it serves `?page=log`).
- Warm-ups and plates (2026-11-21): `game/plates.gd` (`Plates`): `is_barbell(lift)`, `per_side` /
  `text` (a 45 lb or 20 kg bar and the usual plates), `warmups` / `warmup_text` (the bar
  for 10, then 40 / 60 / 80 %). Shown under barbell rows of the Today card and sent to the
  phone logger (`plan_info` aims: `warm`, `plates`). Test: `tests/plates_test.gd`.
- Importing on its own (2026-11-21): `saved.inbox.autoImport` (default on; Settings -> Phone inbox
  "Import on its own"; kept by `parse_saved`). After a check, `PhoneInbox._auto_import`
  imports `auto_pick(fresh, today, quiet_ms)`: nothing to ask (no `names`, no warnings, not
  an edit: `replaces` / `replaces_key`, no pictures, not left out) and the day `settled`
  (an earlier day, or the note unchanged for QUIET_MS = 90 min, so a workout still being
  logged on the phone is never imported, and so never cleared, under the player's thumb).
  The rest waits for the review. The note is read again every RECHECK_SEC (10 min) while
  the game is open (with Auto-check). The inbox walkthrough turns it off for the review
  and checks it at the end.
- (2026-11-22: how you feel is now ONLY A MARK. The user: "I don't want to change the goals based on
  feeling strong, okay etc. want to mark it still but don't have it change goals, it's fine not to hit
  goals sometimes." `Missions.easy_day`, `easy_sets`, `lighter_week_due` and the Today card's lighter
  week card are gone, `settings.deloadUntil` is ignored, the note's phone logger no longer starts
  lighter on a tired day. `Missions.feel_of` and the Feeling row stay. The next bullet is how it was.)
- How you feel (2026-11-21): `settings.feels` = {date: 1 tired, 2 okay, 3 strong}. Set by the
  morning push's three ntfy "http" buttons (`MorningAlert.send(..., feel)`: `feel_link` =
  the script link with the token; the script's `?feel=` keeps it in its properties), the
  phone logger's buttons (`apiFeel`) or the Today card's Feeling row (`TodayView._feel_row`).
  `PhoneInbox.fetch_feels` (after each check) merges the script's into settings (a ping
  returns `feels`). `Missions.easy_day` (tired, or `settings.deloadUntil` = a lighter week):
  the Beat it missions become "Easy day" (`easy_sets`: about EASY_SHARE 0.9 of last time)
  and are done by doing the lift any way; strong aims one `next_target` further.
  `lighter_week_due` (tired 2 of the last 3 days): a card offers 7 lighter days. The
  logger starts 10% lighter on a tired day. Mission ids do not change.
- Plateau buster (2026-11-21): `LiftTrend.plateau(history)`: the last STUCK_AFTER (3) days of at
  least 5 no better than the best before them (`ghost_score`, 1% slack); `plateau_fixes`: a
  reset week at 90%, a variation swap, another rep range. The lift page's Compare view adds
  `LiftViews._stuck_card` (not for PT); Today rows get a STUCK tag. Tests: lift_trend_test.
- Strength standards (2026-11-21): `game/standards.gd` (`Standards`): `bodyweight(body)` (the newest
  check-in with a weight), `rate(lift, e1rm_kg, best_reps, bw)` -> level 0-4 (Beginner to
  Elite) from general standards for men: one-rep max / bodyweight for barbell bench,
  squat, deadlift, overhead press, row, RDL, hip thrust (`RATIO`); reps in a set for
  pull-up, chin-up, push-up, dip (`REPS`). The Compare view adds `_standard_card` (five
  coloured steps, what the next level needs). Tests in `tests/plates_test.gd`.
- Body-part bosses (2026-11-21): every weekly bounty monster is also weak to a muscle group
  (`Bounty.weak_part_for(wk)`, one of MUSCLE_GROUPS: legs, back, chest, shoulders, arms,
  core): a session with WEAK_SETS (3) working sets or more of it (`muscles_of`, stored in
  `weeks_of` lists as `muscles`) hits for WEAK_MULT, the best of that and the weak
  discipline (never both). Records carry `weakPart`; the card and sheet show a muscle pill
  (`BountyView.part_pill`). It only ever adds damage, so no past win was lost; weekly and
  coins stay outside parity. Tests: bounty_test.
- Split combos (2026-11-21): `Missions.combo(sessions, today, cycle, marks)`: the week's lift days
  (Monday on) by `kind_of_day`; a day that is the next kind after the one before adds to
  the chain, another starts it again ({now, best, kinds}). The Today card shows "×N" (with
  embers) beside the split chips from 2; a weekly mission "Combo week" (3 in order, 300 XP)
  when a split is set. Tests: missions_test.
- The gym follows the split (2026-11-21): `GymScene.draw_focus(p, focus)` (the game's own look):
  a chalkboard top right with the day in 3x5 chalk letters (`GLYPHS`, `FOCUS_WORDS`) and its
  kit: a bench and a loaded bar (push / upper), a pull-up bar on the rack (pull / upper),
  plates piled on the rack's bar (legs / lower), a crash pad and a chalk bucket (climb).
  `Art.focus` (set by App when it derives: the plan's kind, else "climb" on a climbing day
  with no lifts) goes to the scene and into `_scene_sig`. parity_art untouched.
- Trophy room (2026-11-21): `ui/screens/trophy_room.gd` (`TrophyRoom.open`, a key on Adventure ->
  Trophies): the newest trophies on four wooden shelves (tier-coloured slots, gold and
  platinum twinkle), record plaques (the four strongest lifts by estimated 1RM, the longest
  run and ride, the hardest send, the longest hang) and the companions strolling on a floor.
- Workout replay (2026-11-21): the results reel of ONE lift session has `replay`
  (`App.replay_moves`: up to REPLAY_MAX 5 exercises {move, variation, sets, pose, n, vol});
  the hero at the top does two reps of each (`Missions.pose_of`: "press" push, "pull",
  "squat" legs, "curl" biceps / forearms, else "flex"; the poses are `HeroFigure`'s, the
  classic look draws them as idle) with the name and sets under it (a caption of fixed
  height), then "Workout done · 4 exercises · 20 sets · 14,000 kg moved". A skip ends it.
- Climbing projects (2026-11-21): `game/projects.gd` (`Projects`, pure). STORED in
  `saved.projects` = [{id, grade, yds ("" = boulder), name, since, sent, sessionId, aside}]
  (kept by `App.parse_saved`; nothing is deleted: a project is sent or set aside, "Back on"
  reopens it). Progress is from the log: every climb session since `since` with an entry of
  its grade (`matches`: a boulder's V grade, a route's YDS) is a session on it, attempts are
  its tries, until the send (`status`). `App.add_project` (MAX_OPEN 6), `send_project` (pays
  SEND_XP 250 as a claim, questId `project:<id>`, once), `set_project_aside`. The reel:
  `App._project_events` -> card "project" (`ResultsOverlay._project_card`): a send of its
  grade asks "Was it your project?" (yes: gold, fanfare, fireworks, +XP; "Not this one"),
  a session that only tried it says which session it was. UI: `ui/screens/projects_view.gd`
  (`ProjectsView.card()` on the Hero tab under PT, for a player who climbed in the last 45
  days; `open()` the sheet: open ones with "I sent it!" (the last session that sent its grade)
  and "Set aside", the form under them (the sheet grows from the bottom, and `_keep_form`
  scrolls when it is full, so adding one never moves the form), then Sent and Set aside).
  The Today card's climb row names the open project. Tests: `tests/projects_test.gd`,
  walkthrough `tests/shots/projects.gd` (year data).
- The Journey climbing card (2026-11-21, "a flash is a send, just not every send is a flash"):
  `ui/screens/climb_card.gd` (`ClimbCard`) from `game/climb_ladder.gd` (`ClimbLadder.ladder(sessions,
  routes)`, pure). Three outcomes in the Log tab's colours: flash (gold, sent first go), send (climbing
  colour, sent after tries), didn't go (`Pal.SECOND`, attempts); "sent" = flash + send, as
  `totals.climbSends` counts it, and "tries" = all three. Boulders / Routes chips (when both were
  logged), three tiles, `OutcomeBar` (`ui/charts/outcome_bar.gd`: every try, a bracket "SENT n · p%"),
  `GradeLadder` (`ui/charts/grade_ladder.gd`: a bar per grade from the hardest tried to the easiest,
  "sent/tries", a hover tip; a click picks the grade and only the detail under it is redrawn), the
  records. `ClimbCard.mode` / `picks` are static, so a rebuild keeps them. The send pyramid
  (`PyramidChart`, `Charts.pyramid`, `Charts.flash`) is gone. The Log form's climb line says "N flashed ·
  N sent after tries · N didn't go" (`st.sends` counts flashes too). Tests: `tests/climb_ladder_test.gd`,
  walkthrough `tests/shots/climbs.gd` (year data).
- Also 2026-11-21: `ShotHelper.snap` also fails when a column runs past the window's right edge (a row
  that is too wide makes the whole ScrollContainer grow, which the older check missed: the Journey
  page was 514 of 440 px since the hero was redrawn). The "Day 1 / Today" heroes are drawn x2 when two
  at x3 would not fit (`JourneyScreen._hero_scale`). The same check found the shop's "For sale" grid
  (470 px: `ArmoryScreen._zoomed(tex, slot, max_w)` trims a view wider than 112 px by a few columns at
  its sides) and the recap sheet (448 px: `RecapSheet.POSTER_W` 380, the XP number at most 110 px wide,
  the level and coin pills in a flow).
- The phone app (2026-11-21, "the end goal is to have this all on an app on my iPhone or a bookmark";
  no Mac, so no native iOS app): the game itself, exported for the web and opened from the iPhone's Home
  Screen, sharing one save with the PC through the note's script.
  - Build: `export_presets.cfg` ("Web": no threads, so no special server headers; tests/tools/web/build
    excluded), page `web/shell.html` (Godot's shell plus iPhone meta tags, a pixel loading screen, the
    typing bar `#tt-type`, the action button `#tt-act`), `web/tt.js` (ttSafe: notch / home-bar insets;
    ttApp: touch, iOS, standalone, the link's #part, wake lock; ttKb: typing; ttFile: share / pick a
    file; registers `sw.js`). `python tools/build_web.py` exports to `build/web` (`build/.gdignore` keeps
    Godot out), adds the icons (from icon.svg), `manifest.json` (no start_url: the Home Screen keeps
    the link it was added from, #c= and all), `sw.js` (offline; a new build replaces the old one the
    next time the app opens) and `.nojekyll`. `tools/publish_web.py <clone> [--push]` copies the build
    into the GitHub Pages repo: published 2026-11-21 to `jakejenks3/tiny-titan`, branch gh-pages,
    local clone `C:/Users/jdjen/Documents/tiny-titan-pages`, live at
    https://jakejenks3.github.io/tiny-titan/ (= `CloudSync.APP_URL`). To update the phone app:
    build_web.py, then publish_web.py with --push (no need to ask: 2026-11-22, "You can always publish
    to phone in future"; build and test first, then check the live site serves that build).
    The pack holds no save, no link, no token (checked 2026-11-21).
  - Phone handling: `ui/touch_scroll.gd` (`TouchScroll`, added by main.gd on any touch screen; rewritten
    2026-11-21 after "after I release it scrolls a bit and THEN the tooltip pops up, sometimes it clicks").
    It switches `Input.emulate_mouse_from_touch` OFF and swallows every raw touch in `_input` (with
    emulation off Godot's buttons act on raw touches by themselves: taps counted twice), then makes the
    clicks itself: a tap = press + release on the lift (`TAP_SEC`); a hold (`HOLD_SEC` still) = the press
    starts under the finger (a stepper repeats); a drag past `SLOP` scrolls the nearest ScrollContainer
    that can, calling off a press under way with a MOTION far away and then the release (a Button only
    learns the pointer left from a motion); the lift glides (`_fling`, own speed from the last 90 ms,
    float position); a finger on a gliding page only stops it; a swipe where nothing scrolls is not a
    tap. A text box is pressed as the finger lands (the keyboard must open inside the touch). After a
    click the pointer is moved off screen (`LINGER_SEC`), so nothing stays hovered; no motion is sent
    for a tap, so no tooltip timer starts; `HoverCard` stays shut while `TouchScroll.active`. Before,
    the emulated mouse stayed parked where the finger had been, and what glided under it was hovered
    and sometimes pressed; Godot's own ScrollContainer touch drag also fought this one. `Stepper` on a
    phone (`_touch`) steps when the finger lifts on the key (`TouchScroll.last_release_pos`). Walkthrough
    with real touch events, PC build: `tests/shots/touch.gd` (year data).
    Settings -> Phone app shows the build's date (`ttApp.build`, written into the page by build_web.py)
    and a "Show speed" switch (`main.show_speed`: frames a second and the slowest half second, in the
    corner). A frame costs about 0.5 ms and 100 draw calls on the PC, so a slow phone is not the drawing:
    look at Low Power Mode (Safari then runs pages at 30 frames a second) first. `web/tt.js` caps
    `devicePixelRatio` at 2 on touch devices.
    THE REAL CAUSE on an iPhone (found the same evening, "the hover tooltip still shows up every
    time", "like a cogwheel"): Godot's web layer takes mouse motion from the browser's `pointermove`,
    and a real finger sends those (a made-up TouchEvent does not, so every test passed). The engine's
    mouse followed the finger: a hover storm during a drag, a parked pointer and a tooltip after it.
    Now `web/tt.js` stops non-mouse pointer events before the engine sees them; `only_fingers` (set by
    main.gd when `ttApp.noHover`) drops every mouse event not made by TouchScroll (`MY_DEVICE`) and
    moves the pointer away again (hover is worked out before `_input` runs); project.godot has
    `gui/timers/tooltip_delay_sec.web` = a day (read it with `get_setting_with_override`); the page
    follows the finger in parts of a unit (`_scroll_to` returns where it is, `tt_fine` / `tt_base`
    metas, `_placed` after `sort_children`); `TouchScroll.scrolling` pauses Fx, Bar and Stage
    animations. When testing touch in a browser, ALSO dispatch `PointerEvent('pointermove',
    {pointerType: 'touch'})` on window: that is what a phone does.
    NEVER leave a file with the user's data in the project folder: a build exports every resource
    (a backup JSON saved there on 2026-11-21 got into an UNPUBLISHED build). Guards: export excludes
    `*.json`; `build_web.check_pack` stops a build whose pack holds anything but the game's own
    folders (publish_web.py checks again); Export backup opens in Documents.
    In the web build only: `app/web_keys.gd` (`WebKeys`: a focused LineEdit / TextEdit shows the page's real field at the top,
    which the phone's keyboard types into; text goes back as it is typed, Done / return submits; the
    field is focused inside the tap's touchend so iOS opens its keyboard, and tapping the field always
    does); `ui/symbol_font.gd` (`SymbolFont`: → ← ↑ ▲ ▼ ▾ ✓ as a small MSDF fallback font from
    `ui/symbol_font_data.gd`, made by `tools/make_symbol_font.gd` from Droid Sans Fallback, Apache 2.0,
    `ui/fonts/LICENSE-DroidSansFallback.txt`; Godot's own font lacks them and a browser has no system
    fallback); main.gd fits the column between the status bar and the home bar (`_read_insets`);
    `Stepper` steps on a tap's lift and repeats on a hold, so a scroll that starts on a key changes
    nothing (`TouchScroll.last_cancel_msec`); `app/web_files.gd` (`WebFiles`: recap pictures and backups
    go to the share sheet, backups come from the file chooser). Hidden on the web: the phone inbox (a
    browser cannot fetch a Google Doc: the PC reads the note), morning goals, Open data folder, Import
    from phone; `RecapPush` does not send. `?debug=1` in the link: `window.ttEval("expr")` evaluates a
    GDScript expression (names main, App) into `window.ttOut`; `main.debug_rect(text)` finds a button.
  - Sync: `app/cloud_sync.gd` (`CloudSync`, `App.cloud`, a child of App; reaches App as `_app()` so the
    class compiles in --script tests). The note's script, VERSION 4 (`DocClear.SCRIPT_VERSION`), keeps
    the save: GET `?save=get|head`, POST `{token, save: "put", base, data, by}` (gzip + base64, in 8000
    character script properties, two slots so the copy before stays whole; a put whose base is not the
    current rev is turned down and the game merges). A Google POST answers with a redirect: the PC
    fetches it itself (`max_redirects = 0`), a browser follows it. Local files `sync.json` ({on, url,
    token, rev, at}; on the PC the link and token come from the phone note's settings) and
    `sync_base.json` (the copy last agreed on). `game/save_merge.gd` (`SaveMerge.merge(base, mine,
    theirs)`): records by id (a change outweighs a delete; both changed: the newer save), pages read
    added up per day, everything else key by key. Guards: an empty save never goes over a full one (a
    new phone or a reset takes the copy instead); a sync that would remove more than `MAX_GONE` (10)
    sessions at once is not made; the save is copied to `backups/sync-*.json` before a merge is taken
    on (`App.apply_synced`). It syncs a moment after start, a few seconds after each change, every 3
    minutes and when the app comes back. Settings -> PHONE APP (`ui/screens/phone_app_card.gd`): the
    switch (off until the user flips it), the state, Sync now, Send to phone (an ntfy push with
    `APP_URL#c=<code>`; the code is the script's link and token), Copy; in the phone app a paste box to
    connect, and the onboarding offers "Already have a hero on your PC?". `tools/morning.gd` merges the
    script's copy in memory (never writes), so the morning plan and evening check see what the phone
    logged. Tests: `tests/sync_test.gd` (merges, and CloudSync against the real script in the Node stub,
    which now answers POSTs with a redirect like Google and keeps properties).
  - Progress photos (2026-11-21, "everything transferred except my progress pictures... blank"): the
    script, VERSION 5, keeps them as files `<id>.jpg` in a folder of the user's Google Drive, "Tiny
    Titan photos" (`photoFolder`: its id in the script's properties, else found by name, else made;
    GET `?photo=list` / `?photo=get&id=`, POST `{photo: "put", id, data}`; never deletes). DriveApp
    means Google asks for Drive when the new version is authorised: the script has `authorize()` to
    run once from the editor BEFORE deploying (an unauthorised version answers nothing at all, the
    logger included). `CloudSync._sync_photos` runs after every good sync: photos the save names
    that are missing here are fetched (checked to be a JPEG, then written to `App.photo_path`,
    `App.photos_arrived` redraws), photos here that the folder lacks are sent; one listing, and only
    when there is something to do; `sync.json` `photos` remembers what the folder has;
    `cloud.photo_note` says what is in the way (shown in Settings -> Phone app). The phone app adds
    photos itself: `LogBodyForm.pick_photo` -> `WebFiles.pick("image/*", ..., 1600)`: the page shrinks
    the picture on a canvas (which also turns a phone photo the right way up) before the game
    stores it. Tests: sync_test (the stub has a pretend Drive, `/drive`).
  - Phone only, backups by hand (2026-11-21, evening: "I don't need my pc version to stay synced...
    goal is to just have it on phone"; "I will just backup by hand from phone"). The user chose NOT to
    keep the script as a backup: the sync and the Drive photos stay in the code but are theirs to leave
    off, and script version 5 was never deployed by them. So the phone app's backup file is the only
    second copy: `App.note_backup` / `backup_info` (`backup.json` next to the save), `backup_age_text`,
    `backup_due` (a log worth keeping, changed since the last file, `BACKUP_EVERY_DAYS` 7 or never).
    On the web: Settings -> DATA shows "Last backup: ..." with Back up now (the JSON with photos, to
    the share sheet) and Restore; the Hero tab shows a "Back up your log" card when due; the first
    screen offers "Restore from a backup" (how the log and photos get into a new phone or the Home
    Screen app, whose storage is its own). The PC's photos reach the phone the same way: Export
    backup on the PC, Restore on the phone. `main.debug_do` drives these from ttEval.
  - Tried 2026-11-21 in a phone-size browser (Chromium, touch emulation) against the stub: connecting by
    link, the whole save arriving (184 sessions), logging on the phone reaching the PC copy, touch
    scrolling, taps, steppers, the typing bar. NOT tried on a real iPhone (Safari's keyboard, the Home
    Screen's handling of #c=, audio): the first real test is the user's.
- Phone only, the next batch (2026-11-21, night: "do all besides the rest timer and the walks"):
  - Start workout: the Today card's key (`TodayView._start_row`, meta `start_workout`) sends the day's
    lifts and PT still to do (`TodayView.workout_names`) as `App.pending_workout`; `LogLiftEditor.build`
    adds each with last time's sets, marked `planned: true` until touched (a quiet card edge;
    `_touched`). Finish asks once about lifts still planned ("Done as shown?",
    `LogSessionForm._save_planned`), so a skipped lift is not logged by accident. With a lift already
    saved today the key says "Continue workout" and opens that session with what is left.
  - The kept draft: a NEW lift or climb is written to `<data>/draft-lift.json` / `draft-climb.json` as it
    is entered (`App.draft_store` / `draft_load`, from `LogSessionForm.refresh`), because a phone closes
    the app between sets. Opening the form again the same day brings it back (`restored`, a "Picked up
    where you left off" card with Start over); saving drops it. Edits of a saved session are not kept.
  - Hold seconds in the lift editor: an exercise has `timed` (the "Hold" chip; a hold from the note
    arrives timed), its sets a `hold` String; a seconds stepper (step 5, starts at last time's or 30)
    takes the weight's place, "+5 s" bumps all, the note compares seconds held.
  - Finger sizes: `Kit.fingers` (main.gd: a touch screen on web / mobile, or `--fingers` after the
    data kind in a walkthrough): stepper keys 40 x 40, mini chips 38 tall, chips and small buttons
    taller, icon buttons at least 38, the weight unit dropped from set rows. Any new small key must
    look at it. `tests/shots/workout.gd` snaps every tab with it on (the snap's width check).
  - Rename or move a lift: the key at the foot of a lift's page -> `JourneyLifts.open_rename` (movement
    and variation boxes, nearest movements as chips, what will happen said first) -> `App.rename_lift`
    (every session's exercise of that name, the PT mark, `inbox.names`; an existing name = the two
    become one lift; a copy of the save in backups/save-<day>-before-rename-*). Renaming to a new
    name changes no XP; joining two lifts can (records are per name).
  - Sharper picture: `web/tt.js` caps `devicePixelRatio` at 3 (was 2) unless `localStorage.tt_sharp`
    is "0" (Settings -> Phone app -> "Sharper picture", shown when the screen has more than 2; the
    page reloads). Buzzes: `Sfx.buzz(n)` -> `ttApp.buzz` (navigator.vibrate, or on an iPhone a hidden
    switch checkbox clicked, which ticks on iOS 17.4+); with `Sfx.pr`, `level_up`, `claim`, `error`,
    + Set and Finish; `settings.haptics` (default on). NOT felt on a real iPhone by anyone yet.
  - Backups: `App.export_backup(path, with_photos)`. The phone's "Back up now" (`SettingsPanel.pick_export`)
    puts the photos in only when some are in no backup made here (`App.photos_unsaved`, from
    `backup.json` `photoIds` / `photosDay`); otherwise the log alone, and "Back up with photos" for a
    full one. Restoring a log-only file leaves the device's photos; restoring a file OLDER than the
    log that holds photos missing here offers "Add photos" only (`App.take_photos`).
  - Morning message without the PC: `app/phone_push.gd` (`PhonePush`, `App.push`; web, or
    `--phone-push-test`). The app leaves the next mornings' plans with ntfy as held messages (JSON to
    the server's root, `delay` = unix time, no headers so no CORS preflight). ntfy.sh cannot replace
    or take back a held message (tried 2026-11-21: same `sequence_id` twice = two deliveries, DELETE
    does not stop one), so it is ONE message per morning, written as if the days before go as planned
    (`forecast`: pretend sessions on days the player usually lifts, `lift_likely`) and at most one
    "(updated)" correction, a minute later, once the day before is settled. `settings.morning.phone`
    is the phone's switch (the PC's stays `on`); state in `<data>/push.json`. Settings -> MORNING GOALS
    on the web is `_build_morning_phone`. Tests: `tests/phone_push_test.gd`, walkthrough
    `tests/shots/phone.gd` (needs `node tests/push_stub.js 8799` and `--phone-push-test`).
  - `PhoneAppCard` in a phone app that is not connected shows its own switches first; sharing with a
    PC is behind "Share my log with a PC…".
  - Where this batch stands (2026-11-21, 22:05): all 24 unit suites and every walkthrough pass, and
    the walkthroughs were also run with `--fingers` after the data kind (detail, progress, settings,
    armory, climbs, reading, projects, lifts, climb_more, misc, log, shop, bounty, adventure, journey,
    today, workout). That run found two things, both fixed: a set row in pounds was 4 px too wide
    (at finger sizes the badge beside a set drops its unit: "+12.5"), and a toast took the click
    meant for a key under it (its row is now `Kit.passthrough`). Build 20261121-220221 has it all and
    was opened at phone size (Start workout). Published 2026-11-22 (the user's "Publish.").
    Walkthroughs open a window: run them only once the user says they are off the computer. A copy
    of the project with a no-focus window far off screen still went over their game; `--headless`
    does not work for walkthroughs (clicks are not delivered; `ShotHelper.snap` skips the picture).
    (2026-12-17, more exactly: a walkthrough DOES run with `--headless`, with no window and no picture, and every
    CHECK and each snap's layout check still runs. Only real mouse and finger events go nowhere, so the ones that
    click with `ShotHelper.click` fail at those steps (bands, sides, dumbbells, gyms, ahead's sheet, touch) and the
    ones that press keys by their signal pass whole (logplus, lockin, workout, rounds, prepday, tracking,
    long_names; slim's newer parts through its `_click`). With the user at the PC and not gaming, run them
    headless first; a windowed run that starts after 45 s of idle can still land on their screen.)
- Typing and taps on the phone, overhauled (2026-11-22, "body check in page on mobile is all kinds of
  messed up... keyboard pops up... up or down buttons keep spamming"). What was wrong, all in the web
  build only:
  - The ENGINE has a hidden typing box of its own (`div.ime`, Godot's web IME): while a LineEdit has the
    focus it takes the page's focus every 100 ms, pulling the keyboard from `#tt-input` and pushing the
    page about. `web/tt.js` puts class `tt-touch` on the page and `web/shell.html` keeps `.ime` at
    `display: none !important` there (an element not displayed cannot take the focus).
  - The engine also focuses its canvas on every touchstart, which blurred the field: keyboard down and
    up again with each touch. While typing, `canvas.focus` is a no-op (`cv.ttFocus` keeps the real one).
  - The page opened the keyboard on the lift of ANY tap while a box was active, and the body check-in
    put the cursor in the weight box by itself. Now the keyboard belongs to a tap on a text box only:
    `TouchScroll._finger_down` calls `WebKeys.finger_on(box)`; `WebKeys._on_focus` holds a box only
    within `FINGER_MS` of that, takes over a box rebuilt under the typing (`_hold(c, true)`, `GRACE_SEC`),
    and makes any other box that got the focus from the game let go again; `kb.fresh` (set by `want`,
    `arm`) is the only thing the touchend handler opens the keyboard for. A tap or press elsewhere ends
    the typing (`TouchScroll._leave_text` -> `WebKeys.tap_away`), and so does the phone putting its
    keyboard away (`kb.onClose`). `LogBodyForm` no longer grabs the focus on a touch screen.
  - A tap's click is made INSIDE the finger's lift (press and release together; `_flash` shows the key
    pressed, a Card squashes by itself), because a phone only opens a file chooser, the share sheet or
    the clipboard from inside the finger's own event: `ttFile.pick` / `save` / `ttCopy` act at once
    when `live()` (the `#tt-act` button is the fallback; for a chooser it shows as well, and it goes
    with the next touch of the game). One tap on a photo tile opens the chooser.
  - A lift that never arrives must not leave a key held: `ttApp.fingers()` (touch events' own count,
    plus a pointer that went up with no touch event since), `TouchScroll._lost_lift` at the next touch
    or from the `_watch` in `_process`; `TouchScroll.holding` / `no_mouse`: a Stepper on a finger-only
    screen repeats only while a finger really holds it.
  - Tried in a phone-size browser with made-up touch events (ttEval helpers `main.debug_where(kind, nth)`,
    `main.debug_touch()`): no bar on opening the check-in, + / − step once, typing ends on a tap
    elsewhere, a touch of the screen keeps the field's focus, a held key with no lift is let go, the
    photo tile calls `ttFile.pick` inside the touchend. NOT tried on a real iPhone: a made-up event
    carries no "user activation", so the chooser itself opening in one tap is unproven.
  - `tests/shots/touch.gd` sets `Engine.max_fps = 120`: at 1,800 frames a second (a PC with no vsync)
    a flick's moves fell inside the 4 ms `_speed` does not read, and the glide check failed at random.
  - Published 2026-11-22 as build 20261122-071629 (the user's "Yes"); the live pack was checked to be
    the tested one. Still waiting for the user's word on how it feels on the real iPhone.
- Long lift names and the iPhone's short page (2026-11-22, "first page isn't fitting right", a
  screenshot of the Hero tab cut off at the right with a dead band under the tab bar):
  - The width: a Today row holding "Romanian Deadlift" + a four-word variation + PT + the aim + the
    tick needed about 480 of 440 px, and one row too wide widens the whole page. The demo lifts are
    short, so no walkthrough saw it. `ui/widgets/squeeze_row.gd` (`SqueezeRow`, `Kit.squeeze(sep)`): a
    row whose soft parts (`Kit.soft_name`, `SessionView.variation_tag(v, size, true)`) are cut off with
    "…" when it is short of room, the last soft part first (the variation before the movement). Used
    by the Today card's lift and "try something new" rows, `SessionView._lift_row`, the review's pick
    row. A movement name beside a variation tag goes in a squeeze row, never a plain hbox.
    Walkthrough `tests/shots/long_names.gd` (year data, also with `--fingers`): gives the planned
    lifts long variations, marks them PT and snaps every screen that lists lifts.
  - The band: WebKit bug 301994 (iOS 26.0 to 26.1, back in iOS 27, still open in Nov 2026). A Home
    Screen app with the black-translucent status bar gets a page SHORTER than the screen by the
    status bar (874 screen, 812 page on an iPhone 16 Pro); the system draws the band under it and no
    element can reach it, so the page cannot fill it (the status bar style is fixed when the app is
    added to the Home Screen, and adding it again starts with empty storage: do not suggest that).
    What the game does: `ttSafe()` (web/tt.js) reports no bottom inset in that state (the home bar
    lies in the band, not on the page), so the tab bar sits at the page's bottom edge and 34 pt come
    back. Settings -> Phone app shows "Screen WxH · page WxH · bars top / bottom · N short" under the
    version: ask for a screenshot of that line when the phone app does not fit.
  - Published 2026-11-22 as build 20261122-102403 (the user's "Yes"). How the band and the lower tab
    bar look on the real iPhone is not known yet.
- Real lifts, not estimates (2026-11-22, "it's using some of my estimated 1rm instead of my real ones
  for plaques... in some of my lift graphs too which doesn't make sense"): an estimated one-rep max
  is never shown as if it were lifted. The trophy room's lift plaques are the heaviest set really done
  ("230 lb × 5", by `bestKg` then reps); the Journey -> Stats lifting chart plots the heaviest set of
  each session (it plotted the estimate, said only in a tooltip, which a phone never shows). Where
  the estimate stays it says so in words on screen: the lift page's metric key is "Est. 1RM" (was
  "Strength") with a line under the chart, the records tile "est. 1RM", the strength-level card's
  heading, the ghost card, the reel's "est. 1RM PR". The default metric is Top set. A new number
  that is worked out and not lifted must be labelled the same way, on screen, not in a tooltip.
  Published as build 20261122-104529.
- "Try something new" with options (2026-11-22, a screenshot of Hip Thrust ticked though it was never
  logged; then "that's fine actually, if it's a new movement with same goal... give a few options
  because I only didn't do it because of equipment"): `plan.new.alts` = `NEW_ALTS` (2) more movements
  never done (the same body part first, other equipment first), shown as OR chips under the row
  (meta `new_alt`) and named in the mission and the morning / evening text (`Missions.new_words`).
  `Missions.new_by(sessions, today, plan)` = the lift that did it: one of the movements offered, else
  another never-done movement with the same goal (`same_goal`: the split's kind, else the day's area;
  not a stretch, not a PT exercise, not another area), and only with sets really logged. The mission
  carries `by`; when another movement did it the Today row names THAT lift ("SOMETHING NEW · DONE",
  a "First time" tag), so a tick never stands beside a movement that was not done. The plan carries
  `marks`. Tests: missions_test; the today walkthrough snaps the chips.
- Training summary as text (2026-11-22, "break down my exercise dosage... a pastable text I can send to
  a normal Claude chat... main goal of the app is to track and see how well I'm planning and dosing to
  improve physique"): `game/dosage.gd` (`Dosage`, pure). `text(saved, today)`: the period, body weight
  and fat (first and latest), a typical week (per week = the last `WINDOW_DAYS` 28 days, or the whole
  log when shorter, never under 7, scaled to 7; and the last 7 days as they were), working sets per
  muscle group per week (direct, with indirect = half a set per set of a lift whose library "also
  works" names it, days a week, reps a set, weight moved), sets by rep range, every lift (days, latest,
  first, heaviest REAL set: no estimates), PT and stretches apart (`is_mobility`: a PT mark, "stretch"
  in the name, or holds only), climbing (boulders and routes by grade), runs, rides, vest walks, a day
  by day list, what the log lacks, and what to analyse. A session's length is only said when most
  sessions have one. `figures()` holds the numbers. Journey -> Stats has the "Training summary" card
  with Copy (`JourneyScreen._copy_dosage`, meta `copy_dosage`; on the phone `WebFiles.copy`). The
  phone's log is the only complete one, so the text is made there. Test: `tests/dosage_test.gd` (with
  DOSAGE_SAVE / DOSAGE_TODAY it prints the text of a save kept outside the project).
- Training focus (2026-11-22, the user's priorities: 1 muscle up and fat down, the upper body most; 2 keep
  climbing and the legs, no leg size; 3 one run a week, further; "do an overhaul of my daily goals... to
  push me to add more chest exercises... I still will probably need options some days due to
  equipment"). `game/dose.gd` (`Dose`, pure), OFF unless `settings.focus` is a `PLANS` id ("upper" =
  Upper body first: chest, back, shoulders, biceps, triceps "build"; forearms, core and the legs "keep";
  "balanced" = Whole body); Settings -> TRAINING FOCUS (`SettingsPanel._build_focus`, meta
  `focus_section`). With it off nothing below happens and every older test is unchanged.
  - A week is the LAST 7 DAYS (`Dose.window`), never Monday to Sunday. A set counts 1 for the lift's main
    muscle (`Dosage.part`), a half for each muscle its library row "also works", a climbing session
    `CLIMB_SETS` = forearms 4 and NOTHING for the back or the biceps (the user, 2026-11-22: "Don't count
    back together with climbing, climbing really doesn't work that way, it's way more fingers and much
    less back in practice"); PT, stretches and holds-only exercises count nothing
    (`Dosage.is_mobility`). Targets are [least, most, mode]; state short / ok / plenty.
  - "keep" means NO SETS ARE ADDED for that muscle, nothing else: its lifts still get Beat it missions
    and aims like any other (the user, same day: "leg stuff can still have goals to beat, I just don't
    plan on adding more volume... I still want to improve the lifting but not have it take the focus").
    A "Keep it: match last time" mission was built first and taken out again.
  - The plan (`Missions.day_plan`) gets EXTRA lifts (`Dose.extras`, at most `EXTRA_LIFTS` 2, put FIRST in
    `plan.lifts`, each with `dose` {part, sets 3-5, have, cover, need, min, mode, anchor, moves}): for a
    "build" muscle of the day's kind that is still short after the day's usual lifts, or one whose
    ANCHOR was not done in `ANCHOR_DAYS` 14 (the chest's press: Bench Press, Push-up, Dip; offered as
    barbell, incline dumbbell, machine, weighted push-up, dip, the player's own first). Their movements
    go into `plan.moves`, so "try something new" and the other lifts' options never offer them. Every
    lift has `mode` ("build" / "keep" / "").
  - `Missions.lift_done(l, plan, sessions, today)` is now the ONE place that says whether a planned lift
    was done (PT, an extra lift once its sets are in: an anchor only by a lift of its sort, anything
    else as before); `day_boxes` and TodayView use it.
  - Missions: `t:<date>:dose:<part>` ("Chest: add a press", "More for your triceps"; target = the sets,
    250 XP); Beat it goes to "build" lifts first (a leg day's two go to its leg lifts); (TAKEN OUT 2026-11-23, see "EVERY DAY IS A LIFT DAY": the rest mission is now only for a day the player calls rest) after `REST_AFTER` 5 hard days in a row (`Dose.is_hard`: a
    walk, PT and stretches are not) the day's first mission is `t:<date>:rest` IN PLACE of Show up, done
    once the day is over (`data.now`, from `App.mission_data`; claimed from "From yesterday"); weekly
    `tw:<wk>:dose` "Dosed right" (every build muscle on target at once, any day of the week). The run:
    see "The run has its own day" below.
  - Screens: `ui/screens/dose_view.gd` (`DoseView.row(plan)` on the Today card, meta `dose_row`: the
    day's muscles, sets of 7 days against the least; `open()` the sheet: every muscle, what counted,
    rest, the next run). Today card: "YOUR FOCUS ADDS" rows before "PROBABLY TODAY" (a "FOR CHEST" tag,
    "ADD · N SETS", the other ways as chips), a rest banner (meta
    `rest_row`). The morning text says the same.
  - The run has its own day (2026-11-22, "make sure run goals only show up on Monday, giving them a few
    goals if needed like mileage or speed. Don't want them on most days because I specially will only
    run Mondays"). With the run being built up (`Dose.run_on`: a focus and `settings.runGoal`, on by
    default) `Dose.run_day(sessions, settings, today)` = `settings.runDay` (0 Monday .. 6 Sunday; Settings
    -> Training focus -> Run day chips, meta `run_days`) or, on "Auto" (-1), the weekday most runs of the
    last 56 days were on. `day_plan` then takes "run" OUT of `plan.others` on every other day (however
    overdue) and puts it first on the run day (`plan.runToday`, `plan.run` = `Dose.run_goal`, null on
    other days: 10% past the last run within 10 days, the same after a longer gap, 80% after 21 days,
    plus `paceSec` / `paceM`). That day has two run missions to pick from: `t:<date>:run` "Run a little
    further" (the distance; "Run day: log a run" with none to go by) and `t:<date>:pace` "Run a little
    faster" (`Dose.run_quick`: at least 75% of the last distance at a quicker pace; only when the last
    run was timed). The day's other activity (a climb) keeps its own mission. There is NO weekly run
    mission (a "Long run" one was built and taken out: it showed all week). Without a focus runs are
    as before (by habit).
  - `LiftTrend.next_target`: a weighted lift whose every working set is at `HIGH_REPS` 15 or more goes a
    step heavier and down to `DOWN_TO` 10 reps (`heavier: true`), always, focus or not: the aim used to
    be a 25th rep at a weight that is too light.
  - (It first had to be switched on in Settings; since later the same day it is on by default, see
    "Options for every movement" below.) It was tried
    on a copy of the PC's log: push days get the press, pull and leg days nothing extra.
  - Tests: `tests/dose_test.gd`, more in lift_trend_test; walkthrough `tests/shots/focus.gd` (`new` data,
    makes its own log; also with `--fingers`).
- Coming up, the days ahead (2026-11-22, "preview the next few days, so I can look ahead and make
  decisions on what lifts... and just to mentally prepare and get excited without messing with any
  inputting of data yet"). `Missions.ahead(sessions, today, marks, settings, days = AHEAD_DAYS 6)` ->
  [{date, plan, rest, lift, others}]: from today on each day's plan is PRETENDED done
  (`pretend_lift`: its lifts and PT as last time, a lift never done left out; `pretend_other`: the last
  climb / run / ride again, a run at the plan's aim), unless it is a rest day (a focus's rest due:
  nothing is pretended) or already logged, and the next day's plan is made from that: the split goes
  on, rest comes due, a muscle that got its sets stops asking. (TAKEN OUT 2026-11-23, see "EVERY DAY IS A LIFT DAY": no rest comes due and no weekday habit is needed, every day is a lift day.) `lift` needs `lift_habit` (the weekday
  rule that was PhonePush.lift_likely; PhonePush.forecast now calls these two). Another activity
  counts on its weekday or once its usual gap has passed (score 1 or more) and not within half its gap
  of the last one (`_too_soon`), so a weekly run is not shown a day early and then again. Nothing is
  stored and no session is made. `App.ahead()` caches it (cleared with the plan); it costs about seven
  day plans (48 ms on the PC for 184 sessions: on the phone several times that, once per change of
  the log). `ui/screens/ahead_view.gd` (`AheadView.card()` under the Today card, meta `ahead_card`:
  the next 4 days in a word each, `Missions.ahead_word`; `open()` the sheet: a card a day, meta
  `ahead_day`, lift rows that open the lift's page, the other ways under an extra lift, "Try:", PT,
  the climb or run, a rest day). Read only on purpose: no ticks, no Start key, no picking a day's kind.
  Tests: `tests/ahead_test.gd`; walkthrough `tests/shots/ahead.gd` (year data, then a log of its own
  with a focus).
- A to-do list, apart from the game (2026-11-22, "A separate section for random things I need to do. I
  usually do them in my notes... doesn't need to connect. Goals or points or anything, just to keep a
  list and check boxes"). `game/todos.gd` (`Todos`, pure). STORED: `saved.todos` = [{id, text, done, at,
  doneOn}] in the order added (kept by `App.parse_saved`, merged record by record: in
  `SaveMerge.RECORD_LISTS`). Nothing in the game reads it: no XP, no mission, no streak, and a change
  only saves and redraws (`App.add_todo`, `set_todo_done`, `remove_todo`, `clear_done_todos`: no
  `_recompute`). `ui/screens/todo_view.gd` (`TodoView.card()` on the Hero tab after Coming up, meta
  `todo_card`: the open items and the ones ticked TODAY, `Todos.shown`, at most `CARD_ROWS` 3, a tap
  ticks one; `open()` the sheet: every item, a cross to take one off, "Clear done", the box and Add
  key at the bottom). Nothing may move under the finger: a ticked item stays in its place, the status
  line is always there, the box is at the bottom of a sheet that grows upward (`_keep_form` once it
  scrolls), and after an item is taken off taps are ignored for `QUIET_MS`. Keep it a plain list.
  - A SMALL BONUS FOR A TICK (2026-11-23, "Add some small bonuses for doing to do list tasks, changed my
    mind about that"), so "no XP" above no longer holds. Ticking an item off pays `Todos.BONUS_XP` 20
    hero XP (and so 2 coins), ONCE per item and for at most `BONUS_A_DAY` 5 items a day; unticking takes
    nothing back and ticking again pays nothing more. It is a claim (`saved.claims`, questId
    "todo:<item id>", like a sent project), so the XP and coins come from the replay and stay when the
    item is taken off the list. `Todos.bonus_for(claims, id, day)`, `paid`, `paid_on`, `left_on`;
    `App.set_todo_done` returns the XP paid and only a tick that pays works the hero out again
    (`_commit`, `announce_unlocks`). Still no mission, streak or plan reads the list. Screen: every row
    has a "+20 XP" chip in a slot that is always there (meta `todo_bonus` = open / earned / none: bright,
    quiet, unseen), the XP rises from the row (`TodoView._tap_fx`, called BEFORE the list changes; the
    row reaches the tap as its FIRST argument, since a later `bind` goes in front), and the sheet has a
    line "+20 XP for each one ticked off · N of 5 left today" (meta `todo_pays`). Keep it small.
  - THE ORDER IS THE PLAYER'S (2026-12-06, "Add ability to move tasks around to prioritize order"): every row of
    the sheet starts with a grip (`TodoView.Grip`, six dots, meta `todo_grip` = the item's id; meta `tt_pan` +
    `pan_by`, so a finger's drag comes from TouchScroll, a mouse's through its `_gui_input`). A drag lifts the row
    (gold, a little bigger, drawn over the others, `_drag_row`) and it follows the finger; the others step aside a
    place at a time once it is `SWAP_AT` (0.25) of their height past their middle (a click each); held within
    `EDGE_PX` of the sheet's top or bottom the sheet scrolls (`EDGE_SPEED`, the grip's `_process`). On the lift
    `App.order_todos(ids)` (`Todos.reorder`) stores the order and the sheet is rebuilt with the row where it was
    let go; taps are ignored for QUIET_MS. A tap on a grip only says how it works (a toast). New items go to the
    bottom; the Hero card shows the first rows of the order. Sync keeps the newer save's order.
  Tests: `tests/todos_test.gd`; walkthrough `tests/shots/todo.gd` (year data, also --fingers).
- A --script test that needs the App autoload must wait a frame and take `root.get_node_or_null("App")`
  (as doc_clear_test and todos_test do): `load("res://app/app.gd")` in `_init` fails to compile
  ("Identifier not found: Sfx"), and a test that errors there never quits. Run tests under `timeout`.
- Options for every movement, and a fuller day (2026-11-22, a screenshot of Coming up with "or Shrug
  (barbell)" under a lat pulldown and nothing under a GHD sit-up: "are there options like asked for,
  because GHD is only at gym and the home cable is there for lat pulldown so that's why I needed
  options... Want to display the movements and options for that movement"; and "will it only give me
  4 strength exs?").
  - `Missions.options_for` (at most `OPTIONS` 5), in order: the lift as done last; the player's other
    variations of the movement (two, never a PT one); the same lift at the other place
    (`other_place`: "... - Single arm home" <-> "... - Single arm gym", through `LiftNames.canon`);
    with none of those, a library variation on other equipment (`other_gear`: a plain sit-up beside
    the GHD one); then up to two movements of its FAMILY (`Missions.FAMILIES`, `family_of`: lat
    pulldown / pull-up / chin-up; row / seated row...; fly / pullover; press / push-up / dip...), the
    player's own first, then the library's on other equipment (`gear_of_lift`). One never done is
    `new` with no sets. The old "another movement of the same body part they have done" is GONE: it
    made a shrug a way to do a lat pulldown.
  - `stands_in` / `same_of`: a library movement is stood in for by its family only (`same.known`,
    `same.family`); a movement of the player's own, which has none, by the body part and kind as
    before. So a push-up no longer ticks a chest fly row, and a shrug never a pulldown.
  - `way_word(o, main_move)`: a way beside its movement's name ("dumbbell", "bodyweight" for a plain
    one, "Pull-up"). Missions say "Or: home cable, Pullover (dumbbell)"; the morning text lists only
    ways done before (an extra lift of the focus: all).
  - Screens: the Today card's OR chips (meta `lift_option`); Coming up shows the MOVEMENT, then its
    ways as tags (meta `lift_ways`): the one done last lit, "or", the others (never done yet: blue).
  - A fuller day: `PLAN_LIFTS` 6 STRENGTH lifts; physical therapy no longer takes one of those
    places (a PT lift ranking in the first six of everything is listed beside them, `PLAN_PT` 2 at
    most; the PT row has them all). A lift done only ONCE has no usual gap: on a day of its own
    kind (a split) it is planned as soon as it is two days old (it used to "rest" for half a week,
    so a lift tried on the last pull day was missing from the next).
  - The training focus is ON by default: `App.empty_saved()` settings have `focus: "upper"`, so a save
    that never chose gets it (the user had asked for the overhaul and found nothing changed: it had
    to be switched on). "" (From my log) is a choice and stays. `ShotHelper.demo_saved` and the
    walkthrough runner set "" so the walkthroughs start without one.
  - Tests: missions_test (options, families, stand-ins, six lifts, a once-done lift).
- THE DAY'S PLAN COMES FROM THE WEEKLY SET TARGETS (2026-11-22, after the options: "that doesn't seem to
  line up with getting enough volume... You planned out sets of volume for those areas based on my
  priorities and was that ignored for this?... the plan should go based off that"). It had been: the
  lifts from habit, the targets only a top-up when a muscle's week fell short, and none of it shown.
  - `Dose.day_target(t, have, freq)`: a muscle being built has a SHARE to get on a day that trains it:
    its weekly least / the days a week it is trained (`freq_of`: the 14 days before, 1 to 3), or what
    the week lacks when that is more; never past its weekly most, never over `DAY_CAP` 8.
    `Dose.extras` adds a movement when the day's usual lifts leave a muscle a set or more under that
    share (it used to wait until the week itself was short), not when that would pass the most.
  - `Dose.day_dose(lifts, ...)` -> `plan.doseToday`: per muscle of the day {have (six days before),
    today (the plan's sets: `planned_sets`, a half for "also works"), share, after, min, max, mode,
    state}. The Today card's row (`DoseView.row`, `DoseView.cell`) is the plan's sum: "Chest 3 -> 10 /
    10" = now, after today's plan, the weekly least; the colour is where the plan leaves it.
  - Coming up: every day carries `week` ({part: sets in the seven days ending that evening}); a day
    card has tags "Chest +7 -> 13/10" (meta `ahead_dose`); the sheet opens with "IF IT GOES AS PLANNED
    · SETS A WEEK" (meta `ahead_week`: the average of the days' weeks, since one day's seven days dip
    whenever a rest day falls in them). For that, `Missions.pretend_lift(..., with_new = true)` also
    pretends an extra lift never done (8 reps, no weight; named in `invented`) and `_as_planned`
    marks it new again in later plans (`planned` = its sets; shown as "4 sets", no weight to aim for).
    PhonePush.forecast does not pretend new lifts.
  - On a copy of the user's log the planned week came to chest 11.5, back 17.5, biceps 13, triceps
    13 sets (all in range), shoulders 23 (over, mostly half sets from rows and presses), legs kept.
  - A change to the plan must keep this true: what is planned has to add up to the targets, and the
    screens have to show the sum. Tests: dose_test (day_target, freq_of, day_dose), ahead_test (week).
- EVERY DAY IS A LIFT DAY; A REST DAY IS ONLY EVER THE PLAYER'S TAP (2026-11-23). Asked for in two
  steps the same day. First: "Need to be able to easily adjust strength days and rest days and move them
  back a day... feeling sore today so want to use today as rest day from strength, so I'll still run and
  do PT, but want to easily be able to push back the split one day, moving today's planned strength to
  tomorrow and having everything move back accordingly 1 day". The first version still planned a rest
  day by itself after five lifting days in a row and guessed days off from the weekdays lifted on, so a
  rest called today swallowed the one due tomorrow instead of moving everything. Then: "Don't need to
  adjust where rest days are planned, just have every day be a planned strength day but be able to kick a
  button to make a rest day for that day and push the split all back a day... I know that will mess up
  the planned sets of each muscle group a week, so it might be that in the plan I have a few groups that
  will exceed the number of volume, but I don't know when rest days will need to happen so it'll equal
  itself out".
  - NO RULE PLANS A REST DAY, and no day off is guessed. Gone: `Dose.REST_AFTER`, the "5 days in a row"
    rest day and its mission, `Missions.lift_habit` / `PhonePush.lift_likely` (the weekday rule of the
    look-ahead and of the phone's morning messages), a "lift" call. Whatever this file says above about
    a rest day coming due or a lift needing a weekday habit no longer holds. `Dose.rest` only counts
    lifting days in a row ({run, today}), for a line in the Weekly sets sheet. Do not bring a planned
    rest day back to make the weekly sets fit.
  - A rest day is a rest from LIFTING: `Dose.is_hard` / `hard_on` mean strength work only (a lift with
    more than PT and stretches). A run, a ride, a climb, a walk and PT are fine on one.
  - `settings.dayCalls` = {date: "rest"} (`Missions.call_of` -> "rest" or ""; `with_call(settings, date,
    rest: bool, today)` adds or takes back a call, and drops calls older than `CALLS_KEPT` 30 days and
    anything that is not a rest call: the first version stored "lift" too).
  - NOTHING IS MOVED BY HAND: the split goes by the last day really lifted (`day_kind`), so a day
    called rest leaves its lifts to the day after and every day after that follows, exactly one day
    later (on a copy of the user's log: Mon Pull, Tue Push, Wed Legs... becomes Mon rest, Tue Pull, Wed
    Push...).
  - `Missions.day_plan`: `plan.off` = called rest and no strength work logged that day (lifting on it
    makes it a lift day again), `plan.call`, `plan.set_aside` (strength lifts left out), `plan.rest` =
    {due (= off), call}. On an off day `plan.lifts` holds only the PT, there are no extras, no "try
    something new", no `doseToday`; `others` (the run on its day, the climb) and `pt` stay; `kind` /
    `label` still name the day that waits (`off_what`, `off_moves`: "Push day moves to tomorrow";
    `kind_why`: "Your call: push day moves to tomorrow").
  - Missions: on an off day `t:<date>:rest` is first IN PLACE of Show up ("Your call. No lifting
    today..."; done once the day is over without lifting), and there is no Beat it / dose / new
    mission. `morning_text` opens with "Rest day from lifting: your call. ..." and lists no lift.
  - `Missions.ahead`: `lift` = not called rest and `can_lift` (the plan has strength lifts), on every
    weekday; `rest` = the plan is off; each day carries `call` and `can_lift`. On a rest day the PT
    and the others are pretended. Without a training split a day still only has lifts when some are
    likely (by weekday or by their usual gap), so such a player sees days with nothing to plan.
    `PhonePush.forecast` pretends every day not yet lifted; `settled` also counts a day called rest.
  - With a split a day never comes out without its lifts. When no real lift of the day's kind is
    likely because they all still rest by their usual gap (lifts done once a week, and the split came
    round sooner), `day_plan` asks `likely_lifts(..., no_rest = true)`: a lift of the kind then counts
    once it is two days old. A stretch, a lift that goes with any day and PT are not the day's work
    (`day_work`): a day with only those would not move the split on (it showed with the demo data:
    two leg days in a row).
  - The weekly sets are planned as if every day is lifted, so "If it goes as planned" can read over a
    muscle's range (on the user's log: shoulders and triceps over, chest and back near their most).
    That is wanted; the card says "Counts a lift every day. A rest day you call brings these down."
  - Screens: the Today card's chip row is `TodayView._day_row`: the split's kinds and "Rest" (meta
    `rest_chip`; without a split: Lift and Rest). Rest tapped again, a kind, or the banner's "Lift
    today" (meta `lift_today`) makes it a lift day again; `_call_day`, `_pick_kind`. The header tag
    reads "Rest day"; the banner (`_rest_row(plan)`, meta `rest_row`) says "REST DAY · YOUR CALL",
    what moves, and that the run, PT and a walk are fine. Coming up (`AheadView`): every day card has
    a key in a slot of one width (`KEY_W`; a button with an icon sets its own width), "Rest" on a lift
    day and "Lift" on a day called rest (meta `ahead_call` = "<date>:<want>"); `_call` stores it and
    `_fill(sh)` rebuilds the sheet in place (the box never gets shorter while it is open; taps are
    ignored for `QUIET_MS` after one, since the opposite key is then under the finger).
  - Tests: dose_test (the off plan, calls, with_call, the rest mission, the morning text), ahead_test
    (every day a lift day, a call moves the split a day, a Sunday never lifted on), phone_push_test,
    walkthroughs focus, ahead and today.
- Cycling and vest walks are in a Miscellaneous corner (2026-11-23, "Move cycling and weighted vest
  walks completely to their own little miscellaneous area, don't have them as daily goals or as a main
  section anywhere, just as something I still can add or track but very sporadically").
  - Never a goal: `Missions.OTHER` is ["climb", "run"], so a ride or a vest walk is never in
    `plan.others`, never a daily or weekly mission, never in Coming up or the morning text, however
    often it was done. From the week of 2026-11-23 on no bounty monster is weak to cycling
    (`Bounty.SIDE_OUT_FROM`; the weeks before keep their weakness, so no past bounty changed).
  - Never a main section: `Misc.MAIN` = ["lift", "climb", "run"] is what a screen lists (the Log tab's
    three big keys, the Hero tab's three level tiles); `Misc.SIDE` = ["ride"]. The Log tab ends in
    "Miscellaneous": small keys for Cycling (meta `side_tile`) and each misc kind (`_small_tile`, meta
    `misc_tile`, the kind's short name). Journey -> Stats ends in "Miscellaneous" (meta `misc_area`):
    one line per activity ever logged (`_side_row`, meta `side_row` = "ride" | "misc:<kind>") that
    opens a sheet with its numbers (`_open_side`: the old cycling / vest walk card, the cycling level)
    and "Log one". Gone from the main screens: the cycling card, the "Longest ride" then-and-now
    chip and trophy-room plaque, the "ridden" fact. `App.next_goals` (the Hero tab's "Almost
    there") leaves out the goals of a `Misc.SIDE` discipline (the ported `NextUp` is untouched, for
    parity); the trophy cabinet's Cycling chip goes last.
  - The RULES are untouched: cycling is still one of `TT.DISCIPLINES` (level, records, trophies, gear,
    campaign bosses weak to it, parity), a ride or a walk earns exactly what it did, shows in the
    history, the week card, recaps and the reel, and still counts as load in the muscle map. A new
    main list must loop over `Misc.MAIN`, not `TT.DISCIPLINES`.
  - Tests: ahead_test (rides and walks never planned), bounty_test, walkthrough misc.
- Best splits inside a run (2026-11-23, "add an area to runs for certain splits within that run. So if I
  run 13.1 miles, game will automatically know to add a field to input my best mile, 5k, 10k split etc.
  Normal distances within that distance I ran"). `game/run_splits.gd` (`RunSplits`, pure).
  - STORED on the run: `session.splits` = {id: seconds}, only what was typed, absent when none. The rules
    do not read it (no XP, level or trophy), so parity is untouched. `DISTS`: 1k (asked of km players),
    mile and 10mi (asked of mile players), 5k, 10k, half, full; a split stored under any id is shown.
  - A run from `SHORT` 0.25% under a distance to `NEAR` 1% past it IS that distance (13.1 miles is a
    half marathon, 3.1 miles a 5K; 13.0 miles is not, see "A race distance counts from the miles it is
    written as"): `whole(distance_m)`. Its time is the run's own, with nothing to type (`of_session`
    adds it).
    `offered(distance_m, du, also)` = the distances clearly inside the run (`fits`), for the player's
    unit plus any that already has a time: 13.1 miles asks for the mile, 5K, 10K and 10 mile.
  - `parse_time`: a phone's number pad has a dot and no colon, so "7:45", "7.45", "7 45" and "745" are
    all 7:45; "1.02.03" / "10203" an hour more; one or two digits alone are minutes; seconds of 60 or
    more are no time. `fmt_time`, `pace`, `rows(session)`, `bests(sessions)` ({id: {sec, date,
    sessionId}}, of equal times the earlier), `records(before, fresh)` (only where there was a time to
    beat), `slower_than_run` (a BEST split slower than the run's average pace is a typing slip).
  - The run form (`LogSessionForm`: `splits` = {id: typed text}, `_split_ids`, `_fill_splits`,
    `_split_row`): a card "BEST SPLITS IN THIS RUN" (meta `splits_card`, hidden until the distance has
    one) under the distance, a row per distance (meta `split_row`; box fkey "split.<id>"), the time as
    read and its pace beside the box (meta `split_echo`; empty: "avg 8:48", what the run's average
    pace would make of it; "?" when it is no time or slower than the run), a line for what the run
    itself is (meta `split_whole`), a note when one is too slow (meta `split_note`). `refresh` brings
    the words up to date on every keystroke but refills the rows ONLY when the distances change, so a
    box is never rebuilt while it is typed in. `draft()` keeps the times of the distances that still
    fit, so making a run shorter drops what is no longer inside it. Only runs: not rides, not walks.
  - Shown: a session's sheet (`SessionView.split_rows`, meta `split_rows`: time, pace, a BEST tag, the
    run itself among them), Journey -> Stats' running card ("Fastest mile", "Fastest 5K"... chips), and
    the results reel (`App._split_events`: a "pr" card "Fastest 5K!" with the time it beat).
  - Tests: `tests/run_splits_test.gd`; walkthrough `tests/shots/splits.gd` (year data, also with
    `--fingers`). `ShotHelper.walk` only sees what is on screen: a hidden card is not found.
- Reps logged as both sides added up, "L+R" (2026-11-23, "There are some exercises where I am putting
  the total reps because they're split between two single arm movements. For example, my cable lateral
  raises, not dumbbell raises... I think I've done 12 and 13 reps in a set before, so I usually put the
  combined total... Need that to be differentiated somehow so that you or the app doesn't think I need
  to increase the weight because my reps are at 25... Add that differentiation for the single arm lat
  pull down... and add an option for the future when adding new exercises"). `game/sides.gd` (`Sides`,
  pure).
  - STORED: `settings.bothSides` = {normalized lift name: {name, on}}, ONLY where the player's switch
    differs from `Sides.USUAL`. A lift with no mark goes by USUAL: a Lateral Raise whose variation
    holds "cable" and a Lat Pulldown whose variation holds "single arm" are both sides with nothing
    stored (the phone's save could not be reached, so the two lifts the user named are a rule, not
    data), and switching one off sticks. A mark is on one lift, movement and variation together (the
    dumbbell raise is plain reps). `Sides.both(settings, name)`, `n` (1 or 2), `with_mark`, `renamed`.
  - The RULES do not know it and need not: a rep is a rep, so XP, records and the weight moved are
    right for the total, and parity is untouched. What goes by ONE side: the aim
    (`LiftTrend.next_target`: "too light, go heavier" only past `HIGH_REPS` a side = 30, and down to
    `DOWN_TO` a side = 20; before, sets of about 25 on a cable raise were told to go heavier and down
    to 10 reps), the estimated one-rep max (`LiftTrend.day().e1rm`), the rep ladder, the "change the reps"
    advice, and the training summary (`Dosage`: a part's "reps a set" and the rep bands count one
    side, each such lift is marked "[.., L+R]" with "(both sides added up: 12 to 13 a side)", and two
    lines say what L+R means so a chat does not read 25 as a set of 25).
  - HOW THEY KNOW: the SETS say so. `Sides.tag_sets(sets, 2)` / `tagged(history, 2)` make COPIES of a
    lift's sets with `"sides": 2`, and the tag travels with them: `Missions.day_plan` tags the planned
    lifts and every way to do them (`_tag_sides`: `l.last.sets`, `o.last`, and `l.sides` / `o.sides`),
    so the Today card, Coming up, the missions, the morning text and the note's plan need no change
    to aim right; the lift's page tags its history (`JourneyLifts.open_detail`), TodayView its STUCK
    check. Stored sets are NEVER tagged (the tests check the log after a plan and a save). A new
    place that makes an aim from a lift's sets must get them through a plan or tag them itself.
  - Screens: the lift's page has an "L+R" tag and a card "Reps are both sides added up" with a switch
    (`JourneyLifts._sides_block`, metas `sides_card`, `sides_switch`, `sides_tag`); a tap stores it
    (`App.set_both_sides`: no derive, the plan and missions are made again), draws the views above
    again and scrolls by what they grew or shrank (`_keep_in_place`), so the switch stays under the
    finger. "Next time" says "Both sides added up: 12 to 13 a side." (meta `sides_words`); Progress:
    "lb x 20 L+R best", "est. 1RM a side", "Best for reps a side" (meta `ladder_title`). The Log
    tab's exercise card has an "L+R" key beside BW and Hold (meta `both_chip`; a line "L+R · reps
    are both sides added up", meta `both_hint`; "Last ... · 12 to 13 a side"): it is part of the
    workout's draft (`exercises[i].both`, only once touched) and is stored when the workout is
    SAVED: `session_exercises` leaves `bothSides` on the exercise, `App.absorb_pt` stores it under
    the lift's final name and takes the flag off. The Today row's aim is capped "AIM · L+R".
    `App.rename_lift` keeps a lift what it was.
  - The results reel: the rules' "est. 1RM PR" card counts reps as logged, so `Sides.fix_estimates`
    (called in `App.commit_sessions`) works it out again for one side, or drops it when one side's
    estimate is no new best.
  - Tests: `tests/sides_test.gd`; walkthrough `tests/shots/sides.gd` (year data, also with
    `--fingers`). `Kit.section_title` is drawn in the pixel font: `ShotHelper.all_text` does not see
    it, so check a meta.
- Dumbbells typed PER DUMBBELL, totals doubled (2026-11-28, the user: "I want to input dumbbell numbers as each
  individual dumbbell, but when listing total weight for records or total weight lifted for tonnage and stuff like that
  make sure they get doubled to account for total weight lifted"). `game/pairs.gd` (`Pairs`).
  - A set is stored as typed (50 lb = a 50 in each hand). A lift is "two dumbbells" by `Pairs.usual`: its variation names
    dumbbells, it is not a one-dumbbell lift (`ONE_MOVES`: pullover, squat (goblet), hip thrust, swing, snatch, get-up,
    calf raise; `ONE_WORDS`: single arm / leg, concentration, overhead) and its reps are not both sides added up
    (Sides: an alternating curl typed as left + right moved one dumbbell a rep). STORED: `settings.dumbbells` = {normalized
    name: {name, on}} only where the player's switch differs (`with_mark`, `renamed`, as Sides keeps its marks).
  - DOUBLED: everything that adds up weight lifted. The RULES too, on request: `Xp.session_stats` volumeKg x
    `Pairs.n_ex(ex)`, so the XP for volume, `totals.liftVolumeKg` (lifetime, its trophies, fun facts, Journey, the
    discipline sheet), `bests.sessionVolumeKg` and the session summary count both. Also `LiftLibrary.stats` volumeKg
    ("lifted in all"), `Dosage` weight moved (lines marked "per DB" and a line saying what it means), `App.receipt_of`
    and `App.replay_moves`, the Log tab's "+N volume" against last time (`LogLiftEditor._pair_n`). Sets that only know
    themselves read a "dumbbells": 2 tag on COPIES (`Pairs.tag_sets` / `tagged`; `LiftTrend.day`, `LiftHistory.volume_kg`):
    the lift's page tags its history (`JourneyLifts.open_detail`, `_set_pairs`). Stored sets are never tagged.
  - PER DUMBBELL: the sets, the heaviest set and its records ("50 lb each × 10" on the lift's page), the estimated 1RM, the
    aims, the challenges, the strength standards, `maxSetKg` and the "Lift X in a set" trophies.
  - ON ONLY THROUGH APP: `Pairs.use(settings)` (static, `active`) is called by `App._recompute` before every replay and
    by `MorningAlert.derive`; off by default (`Pairs.off()`), so the parity fixtures and every rules test without App
    replay as before. A new place that derives state from a save must call `Pairs.use` first.
  - Retroactive: every dumbbell workout already logged now counts both. On the PC's Nov 21 backup: lift XP 5,943 ->
    6,244, hero XP +301, coins +30, levels, trophies and bounty wins unchanged (this week's bounty HP 4,100 -> 4,250).
  - Screens: the Log tab's exercise card of a dumbbell lift has a line under its keys, a "×2" key and its words (metas
    `pair_chip`, `pair_hint`; draft key "dumbbells", saved on the exercise and stored for the lift by `App.absorb_pt`,
    which takes the flag off); it is there for every dumbbell lift whatever the key says, so a tap moves nothing. The
    lift's page has a "Weight is per dumbbell" card with a switch (metas `pairs_card`, `pairs_switch`; only for a
    dumbbell lift or one switched on) -> `App.set_pairs` (stores, works the hero out again).
  - Tests: `tests/pairs_test.gd`; walkthrough `tests/shots/dumbbells.gd` (year data, also `--fingers`).
- Bodyweight lifts count the BODY WEIGHT in the weight moved (2026-11-28, picked from a list of ideas: "Pull-ups, dips
  and push-ups add nothing to tonnage right now"). `game/body_load.gd` (`BodyLoad`).
  - `SHARE` by movement (the library's name; other spellings through `LiftNames.movement`): pull-up, chin-up, muscle-up,
    dip, handstand push-up 1.0; push-up 0.65; inverted row 0.6. `LESS`: a variation that says assisted, machine or bench
    counts nothing, a kneeling or incline push-up half. Not a hold, not a band on a hanging lift or a dip, never leg or
    core work. The body weight is the weigh-in on or before the workout's day, else the first after it (`kg_in`); none
    at all: nothing is added. Added weight is the set's own weightKg, as before.
  - APART FROM THE XP: `Xp.session_stats` gives it as `bodyVolumeKg` (null unless there is some, so parity's key sets
    hold), never inside `volumeKg`; a bodyweight rep keeps its own XP (LIFT_XP_PER_BW_REP). `Xp.moved_kg(st)` is the
    weight a session moved: `Derive` (lifetime `totals.liftVolumeKg`, `bests.sessionVolumeKg`, the quirk "Ton Up" set),
    `Summary`, `Recap`, `Parts.session_numbers`, `SessionView.lift_tiles`, the Log form's preview, the receipt and the
    replay (`BodyLoad.of_exercise`), `LiftLibrary.stats` ("lifted in all"), `Dosage` (pure, from the save's check-ins).
    Tonnage trophies can therefore come sooner (and a trophy pays XP), and a first weigh-in counts every earlier set.
  - On only through App: `BodyLoad.use(saved.body)` in `App._recompute` and `MorningAlert.derive`; `off()` otherwise.
    Sets that only know themselves read a "bodyKg" tag on COPIES (`tag_sets`, `tagged`: the lift's page).
  - Screens: the lift's page has a "Counts your body weight" card (meta `body_card`) and, under Compare's tiles, "Moved
    N, your body weight counted" (meta `body_moved`). A dumbbell on such a lift is ONE (Pairs.usual: a movement whose
    `only` is Bodyweight). Test: `tests/body_load_test.gd`.
- A lift's own WEIGHT JUMP, and big jumps (2026-11-28, picked: "The aim always asks for +5 lb, whatever the lift. For
  lateral raises, +5 lb per dumbbell is a huge jump"). `game/steps.gd` (`Steps`).
  - A lift's step: the player's own (`settings.liftSteps` = {normalized name: {name, step, unit}}), else `inferred`
    from the weights used for it (the smallest gap between two of its last 12 days' weights when equipment comes in
    it, `OPTIONS`; a gap past 10 lb / 5 kg only when seen twice; never for a barbell lift), else 2.5 kg / 5 lb.
    `Steps.of(settings, lift, history)` -> {step, kg, unit, how: set | log | default}; `App.lift_step`, `lift_step_kg`,
    `lift_step_auto`, `set_lift_step`; `App.rename_lift` carries the mark.
  - It TRAVELS WITH THE SETS, as Sides' and the rep range's tags do: `Steps.tag_sets` puts "step" (kg) and "stepBase"
    (the kg of body a rep carries, BodyLoad, so a weighted pull-up's +5 lb is a small jump) on COPIES;
    `LiftTrend.next_target` reads them (`Steps.of_sets`, `base_of`). Tagged only where the step is not the usual one
    or a body is carried: `Missions._tag_steps` (the day's plan: every planned lift and every way), `App.step_tagged`
    (aim_for, the prep sheet, prep_goal / prep_way), `JourneyLifts._step_tagged` (the lift's page). Challenges get it
    as their `step_kg` (`Steps.of_sets(main.last, ...)` in Missions.daily, `App.lift_step_kg` elsewhere).
  - BIG JUMPS (`LiftTrend.BIG_JUMP` 0.1 of the load, `BIG_DOWN_TO` 8, `ready_reps`): when the next weight up is more
    than a tenth of the load, the aim keeps adding a rep until every working set has the reps that make the heavier
    weight for 8 reps about as hard (the same estimated 1RM; never past HIGH_REPS 15, where the old "too light" rule
    takes over), then steps up and comes down to 8. `t.big`, `t.ready`. On a heavy / light day the top of the range
    waits the same way (`_range_target`: `hi_go`; past the range's top the "6-8" cap is dropped). This changes aims
    for light lifts whether or not a step is set (40 lb x 12 on every set now asks for a 13th rep, not 45 lb).
  - Screens: the lift's page has a "Weight jumps" card (metas `steps_card` = how, `steps_value`; keys `step_chip` =
    auto | the number, `step_on`): `JourneyLifts.step_chips(lift, after)` / `step_words`; the Log tab's More sheet has
    the same keys ("WEIGHT JUMPS", meta `menu_steps`); an exercise card's weight steppers and "+N" key go by the
    lift's step (`LogLiftEditor._step_for`; the tab's "± 5 lb" key stays the default); the prep sheet's steppers too.
    "Next time" says why ("The next weight up is a big jump for this lift, so the reps go to 13 a set first.").
  - Test: `tests/steps_test.gd`.
- OPTIONAL LIFTS when a muscle has had its week (2026-11-28, picked: "The plan keeps listing your usual lifts even when
  that muscle is past its weekly range, as with shoulders at 30 of 16"). `Dose.mark_optional`, called by
  `Missions.day_plan` with a focus on a day that is not off and not prepped.
  - A planned lift of a muscle being BUILT is optional when the muscle's sets of the six days before today plus the
    sets of the lifts planned before it today are at or past its weekly most: `l.optional` = {part, have, min, max}
    (`Missions.is_optional`, `optional_why`: "Triceps: 19 of 8-16 sets this week already"). Never an extra lift of
    the focus, PT, a stretch, or a KEPT muscle's lift (the legs keep the volume they have); one strength lift of a day
    always stays required. `settings.optionalLifts == false` switches it off (Settings -> Training focus, meta
    `optional_lifts`). From `before` only, so the marks do not move while the day is logged.
  - It stays in `plan.lifts`, in its place, with its aim. What treats it differently: `Dose.planned_sets` (0, so
    `doseToday` and the look-ahead's weeks leave it out), `day_boxes` (no box, so not part of the perfect day),
    `Missions.daily` (no challenge), `picks` (kind "optional", last), `morning_text` ("Optional today: ..."),
    `pretend_lift`, `_mark_rotation`, `Prep.from_plan` (not prepped by itself; a way or record tapped on its own
    row still adds it), `DocClear.plan_rows`, `TodayView` (rows last under "OPTIONAL TODAY", metas `optional_head`,
    `optional_line`, `today_optional`, `optional_aim`; not in `workout_names`; "N of M done" counts the others),
    `LogPlanCard` (kicker "OPTIONAL · ENOUGH THIS WEEK", not in its counts), `AheadView` (tag, meta `ahead_optional`).
  - Review fixes (2026-11-29): what stays required must be the day's own kind (`mark_optional(..., kind)`: a core
    lift does not keep the split moving); the marks are made once before `Dose.extras` (which counts an optional
    lift as 0 sets, `planned_sets`) and again with the extras in front; a prep the GAME makes for a way or record
    tapped on the Today card keeps the optional lifts with their mark (`Prep.from_plan(..., keep_optional)`,
    `with_prep` and `plan_lifts` carry `optional`) and makes the other lifts with the usual step; the prep SHEET
    leaves them out (what the player saves there is what they mean to do).
  - Test: `tests/optional_test.gd`.
- The Today card's lifts as separate cards (2026-11-29, "All the boxes and colors just get a bit jumbled together and
  hard to tell when one stops and another starts"): `TodayView._lift_row(..., num)` is a framed paper card
  (`Kit.card` + `accent`: its muscle's colour, green once done; it was a flat slip) with its number on a plate in
  that colour (meta `today_num`), and a little air between two lifts (`Kit.gap(4)`).
- PROGRESS PHOTOS, compared (2026-11-29; the user picked all of a list: "overlays and stuff to help see difference").
  - `game/photo_pick.gd` (`PhotoPick`, pure): check-ins with a photo of an angle (`with_angle`), the pair (`resolve`,
    `step`), QUICK picks (First vs latest, 4 weeks, 12 weeks, Same weight: `quick`, `quick_options`, `quick_id`), the
    caption (`caption`: apart, weights and change, body fat), the photo-day reminder (`reminder`: 28 days or more since
    the last photos), the last photo of an angle (`last_of`), the LINE-UP transform {x, y, zoom} (`clean_align`,
    `nudge`, `align_words`, `with_align`, `dest_rect`: the one place that says where a photo is drawn in its frame).
  - `app/photo_store.gd` (`PhotoStore`): SMALL PICTURES for lists (`thumb(id, side)`: made once from the full photo,
    kept as `<data>/thumbs/<id>_<side>.jpg`, NOT the photos folder, so backups, sync and `_prune_photos` never see them;
    `prune_once` drops those of photos that are gone), a few FULL ones (`full`), and `settings.photoAlign` =
    {photo id: {x, y, zoom}} (`aligns`, `align_of`, `set_aligns`: drops photos the log no longer names).
  - `ui/widgets/photo_frame.gd` (`PhotoFrame`): a photo in a 3:4 frame drawn with its transform, an optional second
    photo over it (`set_over`, `set_over_alpha`), guides; a small one is made when it comes on screen; a tap acts on
    the LIFT (a scroll that starts on a photo no longer opens it). `ui/widgets/repeat_key.gd` (`RepeatKey`): a key
    that steps on a tap and repeats while held (the Stepper's touch rules).
  - `ui/screens/photo_compare.gd` (`PhotoCompare`, static state kept while the game runs: angle, dates, view, fade):
    Journey -> Body's THEN & NOW. Angle chips, quick picks (meta `photo_quick`), views Side by side | Overlay |
    Flip-book (meta `photo_view`); each date with previous / next keys (meta `photo_step` = "then:-1") and a tap for the
    list; Overlay: THEN under, NOW faded in by keys THEN / 25 / 50 / 75 / NOW (meta `photo_fade`; the box refills in
    place) and "Hold to flip" (button_down / up, meta `photo_flip_hold`); Flip-book: every photo of the angle, Play /
    Pause at 0.7 s, previous / next (`FlipPlayer`, meta `photo_flip_words`); the caption (meta `photo_caption`); Line up
    (meta `photo_lineup`): a sheet moving the NOW (or THEN) photo over a 45% ghost of the other with nudge keys (meta
    `photo_nudge` = left | right | up | down | in | out | reset), saved (meta `photo_lineup_save`); Save picture (meta
    `photo_save`): the pair lined up with dates, weights and the change, rendered off screen to a PNG in
    `App.recap_dir()` (`last_saved`), the share sheet on the phone. The viewer has a caption and previous / next.
  - The body check-in form says the advice in words (meta `photo_tips`), how to stand under each tile, and for an
    empty tile the last photo of that angle, small (meta `photo_ref`). The Hero tab's notices: "4 weeks since your last
    photos" with Check in (meta `photo_reminder`).
  - Tests: `tests/photo_pick_test.gd`; the journey walkthrough drives every view, the line-up and the saved picture.
    Not tried on an iPhone.
- Polish (2026-11-29): challenge tiles of a rep record read weight x reps (`ChallengeView._tile_words`), a foot
  line says what a tap does (meta `challenge_foot` = pick | goal, with the record's tip); a done Today row says the
  gain (`LiftProgress.change`, meta `today_gain`) and last time on its own line; `Parts.goal_line` on every open
  mission tile (meta `mission_goal`); `Parts._claim` floats +XP and +coins from the key; a Log tab TRY key sets the
  lift's goal (`e.goal`) on the LAST set still to do (`LogLiftEditor._use_try`).
- Polish, second round (2026-11-29, NEXT.md items 1-9):
  - "Collect all" (`Parts.collect_all(list, scope)`, meta `collect_all` = how many, anchor_id `collect_all:<scope>`):
    a full-width key at the top of the Hero tab's MISSIONS and of the Adventure tab's Missions page when two or more
    missions are done (not the perfect-day chest). `App.claim_quests` claims them in one save, one sound, one toast.
    Once shown, its place stays for the day as a greyed key ("Collected +1,900 XP", "1 left to claim, in its row",
    "All claimed"; static `Parts.collected` / `_collect_shown`, kept while the game runs), so neither it nor a single
    Claim moves the rows under the thumb.
  - Yesterday's missions: one claimed today stays in `App.quests().yesterday` (claims carry `date`) and shows as a
    DONE row for the rest of the day instead of vanishing.
  - Hero tab MISSIONS in plain groups (meta `mission_group` on each head): FROM YESTERDAY ("gone at midnight"),
    TODAY ("N of M done"; done ones as rows, open ones as tiles; a line says lift challenges are in their Today
    rows, meta `challenges_above`), THIS WEEK ("N days left": the weekly ones, claimable here now too).
  - "Swap one" is a real key in the head (meta `mission_swap`); its sheet shows each trade before it is made: OUT
    the mission, IN what takes its place (`App.reroll_preview(id)`, `Missions.rerolled` on today's list; meta
    `swap_into` on the row) and a Swap key (meta `swap_pick`).
  - Perfect day (`TodayView._perfect_row`): says what is left in words ("Left: Bench Press, your run, PT";
    `TodayView.left_words` / `box_word`, meta `perfect_left`); "Open the chest" claims it quietly
    (`App.claim_quest(q, true)`) and opens a LootPop ("Perfect day": +XP, +coins, "Every box ticked: ...").
  - Results reel: a MISSION DONE card (`App._mission_events`, type "mission", last in the reel) for each challenge
    the workout finished, with the record it set and a Claim key on the card (meta `reel_mission`, `reel_claim`);
    after the tap a greyed "Claimed" key takes its place.
  - Today card: a checklist under TODAY'S WORKOUT when the day asks for 3 or more lifts (`TodayView._checklist`,
    meta `today_checklist`, `check_cell` = done): a cell per lift with its tick; a tap glides its row up
    (`_reveal_row`).
  - A newcomer (no sessions at all): the Today card says "Start with one workout" with a Log a workout key (meta
    `first_day`, `first_day_log`) instead of "No pattern for today yet".
  - The gold goal block reads like the tile tapped: the weight big, "GOAL · 8 REPS" small (it said "1×8" over
    "GOAL @ 55 lb"); a band goal "12 reps" over "GOAL · GREEN BAND".
  - Coming up tiles say how big each day is (`AheadView.size_words`: "4 lifts + run", "run only", "no lifting",
    "a free day"; meta `ahead_size`) and PREPPED on a green tag (meta `ahead_prepped`).
  - Walkthroughs: today (the groups, a claim of yesterday's in place, Collect all, the reel card, the chest's words
    and moment, a four-lift checklist, the Coming up tiles), tracking (the swap's preview), newcomer (`fresh` data).
- SWAP OR SKIP A LIFT OF TODAY (2026-11-29, the user: "For workouts I don't have equipment for, can we make a swap
  exercise option. That way on the today that it gets moved for something else instead of showing as not done at all.
  Sometimes I won't do something at all, but sometimes I do a similar thing given the equipment I have").
  - Every Today row not done yet has a Swap key (`TodayView._swap_key`, meta `today_swap` = the plan's lift, anchor_id
    `today_swap:<lift>`): at the end of its TODAY'S WAY line, or on a line of its own. It opens `SwapView`
    (ui/screens/swap_view.gd, sheet meta `swap_lift_sheet`): "Back to <the lift planned>" (meta `swap_back`), SAME LIFT,
    OTHER EQUIPMENT (`LogLiftMenu.swap_ways`), SAME MUSCLE (`Prep.area_lifts` of the lift's part), ANOTHER LIFT (a
    search of everything, `LiftLibrary.search`, or a name typed in, `Prep.typed_lift`; key meta `swap_use`, line meta
    `swap_new`), NOT TODAY ("Skip it today", meta `swap_skip`; not for the day's only lift). A candidate is a row (meta
    `swap_to`) with its last time or "New to you" and a Swap key (meta `swap_key`). Never a lift already on the day's list.
  - Stored in TODAY'S PREP (`settings.preps`), as a way or a goal is: `Prep.with_swap` (the prep made from the plan
    first; the new lift in the old one's place, its superset kept, its sets the aim after its last time, its `from` =
    the lift the day planned, dropped when swapped back), `Prep.without` (out of the prep, its planned name in the prep's
    `skipped`), `Prep.with_back`, `Prep.skipped_of`; `with_prep` keeps `skipped` (a name back in the lifts is no longer
    skipped) and each entry's `from`; `plan_lifts` carries `from` with why "Instead of <lift>". App: `swap_lift`,
    `skip_lift` (false for the only lift), `unskip_lift`, `skipped_on`. The prep sheet keeps `from` too.
  - So the day's plan, boxes, perfect day, checklist, missions, Start workout, the Log tab's plan card and the morning
    text all follow: the swapped lift ticks when it is logged; a skipped one is no box. The Today card lists skipped
    lifts under the others, "SKIPPED" with Put back (`TodayView._skipped_row`, metas `today_skipped`, `today_unskip`).
  - The PREP SHEET has the same Swap key on every lift (meta `prep_swap`, at the end of its WAY line): `SwapView.open_pick(lift, from, taken, on_pick)` opens the same lists over it (no Skip: the prep has its cross); a pick is `PrepView._swap_to` (place, superset and `from` kept; saved with Save prep).
  - Tests: prep_test (swap, back, a second swap, skip, the only lift, put back, kept on save); walkthrough
    `tests/shots/swap.gd` (year data, also --fingers).
  - DONE INSTEAD (2026-12-05, the user: "When I swap in a lift after a prep, it gives me challenges saying that the
    thing I swapped beat the original exercise mission"). A swap in the Log tab (More sheet: another way, or "Another
    lift") of a lift of today's plan also goes into today's prep (`LogLiftEditor.swap_exercise` -> `App.swap_lift(..,
    exact)` with the workout's own sets, `Prep.with_swap(..., exact)`; a never-done lift's empty card loses "planned" so
    `sync_with_prep` leaves it). And `Missions.daily`: when the planned lift itself has no sets today and another lift
    did it (`lift_done`), the challenge becomes THAT lift's own (`lift`, its options, `instead` = the planned lift; the
    same id): done by one of its records, any record of it (hit "record"), or its first time (hit "first"); a prep's
    goal does not follow it. The old "other" hit ("Done another way: it beat its last time") is gone: another way
    beating its last time no longer does the planned lift's challenge. Words: the Today row "Done instead of X." (also
    for a lift swapped in the prep, `l.from`), the strip's line under its tiles (meta `challenge_instead`), the reel
    "First time: X" / "X: a new record". Tests: missions_test, the swap walkthrough.
    The deck's By the Book is the prep AS WRITTEN (the same day: "And I got the mission for doing my lifts as prepped"):
    `DayDeck.as_prepped(row)`: not swapped in (`from`) and done as itself, not another way; its words name the swaps.
    Test: day_deck_test.
- Workout updates (2026-11-30, the user: "Think of and implement a few updates for workout section including prep,
  logging, hero tab"; a Realm card for stats a workout raised was started and dropped on the user's word, "No realm stat
  more"):
  - (REMOVED the same day, see NO TIME IN THE APP at the top) How long the day takes: `Prep.minutes(sets)` = 5 to warm up + 2.5 a set with its rest, to 5 minutes. The Today card's
    TODAY'S WORKOUT head says "0 of 4 done · ~45 min" ("~25 min left" once a lift is done; meta `today_minutes`, sets from
    `TodayView.sets_planned`: the prepped sets, an extra lift's dose, else last time's count). The prep sheet ends in
    "4 lifts · 14 sets · about 40 min with rests" (meta `prep_size`).
  - A workout under way: a Today row whose lift (or a way of it, or its movement) has sets ticked in the Log tab's kept
    draft says "UNDER WAY · 2/3 SETS" first on its second line (`TodayView._under_way`, `_draft_ex` read once a card;
    meta `today_underway`).
  - The Log tab's More sheet ends its "swap for another way" list with "Another lift: same muscle or search" (meta
    `swap_more`): `SwapView.open_pick` with the workout's lifts, the pick goes to `LogLiftEditor.swap_exercise`.
  - Walkthrough: swap (year data, also --fingers); prep_test (`minutes`).
- THE DAILY DECK (2026-11-30, the user: "Can you work on improving suggestions for increases in weight and reps... the
  reps and weight schemes to beat seem bland and boring. Nothing fun or exciting about them, I want the app to feel alive
  and like it's paging you to do new, fun, different challenges each day"; no internet needed, all from the log).
  - `Challenges.options` for a weighted lift is ONE record (`_weighted_records`: heavier, a rep record, a best for N;
    one of them by the date) and TWO challenges of another shape (`_formats`, `FORMATS`, drawn by the date and the lift
    from the ones its history allows, so the days and the lifts differ; over two weeks every one comes up):
    `volume` Tonnage Quest (the day's kg x reps over the best day's, +5%, `kg` = the total), `encore` Encore (last
    time's working sets, `WORKING` 0.95 of its top, plus one, at its weight and fewest reps; `n` = the sets),
    `last_stand` Last Stand (the FINAL set at last time's top weight, its final set's reps + 2), `summit` Summit (three
    sets climbing, the last at last time's top set), `prove_it` Prove It (the heaviest set ever, twice), `rep_bank`
    Rep Bank (the day's reps over the best day's, +10% and at least 3; only for a lift done for `BANK_REPS` 10 a set
    or more). Every option is `_dress`ed: `name` (`NAMES`: New Peak, Plus One, Best For N, Max Set, Band Up, Hold
    Fast...), `vibe` (`VIBES`, a line of what it is), `heat` 1-3 (`HEAT`), a tip (`TIPS`). `hit` checks each from the
    day's sets, so the mission ticks by itself; `same_option` also compares `n`; `DAY_TYPES` (day_reps, volume,
    rep_bank) mark no goal set.
  - A goal of several sets: `Prep.apply_goal` (Encore: all of the last `n` sets at its weight and reps; Summit: the last
    three climbing, a step or a tenth lighter each and two reps more a step down; Prove It: the last two) and
    `LogLiftEditor._use_try` (the sets still to do, as many as it needs). `Prep.clean_goal` keeps `name`, `vibe`, `n`.
  - Screens: `ChallengeView.look` gives each shape its icon and colour (Tonnage orange, Encore periwinkle, Last Stand
    deep red with a flame, Summit cyan with a trophy, Prove It coral with a target, Rep Bank lemon with a bolt);
    `HEADS` puts the name on the tile's strip (NEW PEAK, PLUS ONE, TONNAGE, ENCORE, LAST STAND, SUMMIT, PROVE IT,
    REP BANK), `_tile_words` the target (the weight big; "4×7", "×9+", "3 sets climbing", "twice in a day"), `WORDS`
    the prep's and Log tab's keys. `TodayView._goal_parts` / `goal_words` for the gold goal block. The mission's words
    and the morning message name them: "Challenge, Bench Press: Summit (Climb 3 sets up to 135 lb × 6) or ...".
  - Tests: `tests/challenges_test.gd` (the deck, every shape's target and hit, variety over 14 days, prep goals),
    missions_test; walkthroughs challenges, goals (also --fingers).
- EDIT A PAST DAY FROM A LIFT'S PAGE (2026-11-30, the user: "my prior dumbbell shrug says 105lbs instead of 52.5x2 and so
  it looks like I went down 50 pounds today... Allow me to click on past numbers for previous lifts and edit... it shows
  me I've done it once before and shows the weight but I can't go back and edit it, just remove or move").
  `LiftViews.edit_day(session_id)` closes every sheet and opens that day's workout in the Log tab for editing. Keys: under
  the Compare card, "Edit Nov 23" (the day compared with, left) and "Edit today" (right) (`_edit_keys`, meta
  `lift_edit_day` = the session id; not for a day in the phone note); in the Logbook, "Edit" on every day (meta
  `log_edit`; the row itself still opens the day's sheet). A dumbbell lift (`Pairs.n` 2) whose day compared with is 1.7
  times today's top weight or more says it was probably typed as both dumbbells together, with half its weight to type
  (`_doubled_hint`, meta `lift_doubled`). Walkthrough `tests/shots/editday.gd` (year data, also --fingers).
- GYMS FOR CABLE AND MACHINE LIFTS (2026-11-30, the user: "I'm currently switching between a few gyms... For dumbbells
  everything is the same of course. But for machine and cable exercises there are always variations... give me the
  option to select between common machine and cable brands only when inputting those during a workout"; their gyms:
  Home, LF (Life Fitness), Nautilus; "no plain cable, want all labeled"). `game/stations.gd` (`Stations`, pure).
  - A gym is a PLACE word of the variation, as home / gym were (2026-11-21): `LiftNames.VOCAB` has the brands as kind
    "place" with a fourth field "brand" (LF / "life fitness", Nautilus, Hammer Strength, Cybex, Matrix, Precor,
    Technogym, Hoist, Freemotion, Keiser, Star Trac), written just before the equipment and keeping their capitals
    after the first word (`_written`: "Bicep Curl - Bayesian Nautilus cable", "Lat Pulldown - Single arm LF");
    `PLACE_WORDS` has the one-word ones. Each gym's variation has its own history, records, aim and challenges. Nothing
    new is stored on a session.
  - `Stations.of_name`, `applies` (cable or machine by the variation's words, else the movement's equipment; or a name
    that says a gym), `at(lift, gym)` (the place words out, the gym's in, `LiftNames.canon`), `uses`, `listed(settings,
    sessions)` (Home first, then by name, Gym last), `with_station`, `COMMON`, `full_name`. STORED: `settings.stations`
    = gyms put on the list before they were used (`App.stations()` cached, `App.set_station`).
  - The Log tab: a cable or machine exercise card has an AT line under its keys (`LogLiftEditor._station_line`, meta
    `station_line` = the gym its name says; keys `station_key` = the gym, `station_on`; "+ Gym" meta `station_add`). A
    tap is `set_station_of(i, gym)`: the exercise becomes that gym's variation; its last sets there come in when it was
    done there and no set is ticked yet, else the sets stay; draft field `_station` keeps the card's title (`_named`).
    "+ Gym" opens `open_stations` (sheet meta `stations_sheet`; YOUR GYMS with uses, a cross on one never used, meta
    `station_drop`; ADD ONE, the common brands; rows meta `station_pick`). Not for dumbbells, barbells or bodyweight.
  - A lift's page lists its variations BY GYM when they were done at two or more (`JourneyLifts._variation_chips`,
    captions meta `variation_gym`: "AT LF · Life Fitness", "AT NAUTILUS", "NO GYM SAID" last).
  - `App.rename_lift` now also moves a lift's goals with a date and the days prepped with it (lifts, `from`, `skipped`).
  - The user's own lifts were put under their gyms on 2026-11-30 (on a scratch copy of the phone's synced save, every
    total checked unchanged, then sent through the note's script; backup "2026-11-30 before gym names (phone copy rev
    9)"): 15 lifts renamed (the old "Gym" ones to Nautilus, the LF ones written one way, one plain lift given its
    equipment), the map kept outside the project. One machine lift was left without a gym (not asked about).
  - Tests: `tests/stations_test.gd`; walkthrough `tests/shots/stations.gd` (year data, also --fingers).
  - NAMED GYMS AND THE GYM OF A DAY (the same day: the user trains at home (a home cable) and at two gyms, one with
    Nautilus and one with LF cables and machines: "Make that an option when doing a day prep or when going to log stuff
    for a day. Then the all should automatically pool options that are available there, like their machines or cables
    along with each place also having dumbbells and barbells"). The user's own gym names are kept out of the repo. `game/gyms.gd` (`Gyms`, pure). STORED:
    `settings.gyms` = [{id, name, station (the place word its cables and machines are written with), gear: "cable" /
    "machine"}]; `settings.dayGyms` = {date: gym id} (`KEPT_DAYS` 30). Free weights, bodyweight and bands are at every
    gym. `Gyms.here(lift, gym)`: itself when it needs no cable or machine, written with the gym's station when the gym
    has its kind, "" when not (a machine at home); `plain_here`: the movement on the gym's cable when the gym lacks its
    machine ("Lat Pulldown - Home"); `kind_of`, `gear_words`, `fit_lift`, `fit_new`, `with_day`, `with_gym`, `new_id`.
    `Stations.listed` also lists the gyms' stations, and the AT keys are named by gym (the gym's name, not "LF").
  - The DAY'S PLAN with a gym (`Missions.day_plan` -> `Gyms.fit_lift` on every lift, `fit_new` on "try something new";
    `plan.gym`): the ways are the ones there; the lift becomes itself at that gym (even the first time there: no last
    sets), else the movement on its cable, else the first way there done before; `l.planned_as` = the name planned
    without the gym, and the day's challenge keeps its id by it. A prepped lift stays the player's pick (only its ways
    are fitted). So the Today card, Start workout, the Log tab's plan card, missions and Coming up follow the gym.
  - Screens: `ui/screens/gyms_view.gd` (`GymsView.picker(date, on_pick)`: "GYM [Home][..][..] Edit" and a line of what
    the gym has; metas `gym_picker` = date, `gym_key` = id, `gym_on`, `gym_edit`, `gym_words`; the lit one tapped again
    = no gym. `GymsView.open()`: the gyms sheet, meta `gyms_sheet`, rows `gym_row`, form `gym_name_box`, `gym_brand`,
    `gym_gear`, `gym_save`, `gym_remove`). The prep sheet has the row under its intro (`PrepView._on_gym`: every lift
    not there becomes its way there; `_ways` offers only what is there). The Log tab's lift form has it in a card at the
    top (meta `log_gym`; `LogLiftEditor._on_gym_picked`: exercises with no set ticked switch, `_to_name`), and a lift
    added there is that gym's (`add_exercise`). With no gyms neither row is shown.
  - Set up on the user's save the same day: Home (cable) and their two gyms (Nautilus, and LF, both cables and
    machines).
  - WHAT EACH GYM HAS, PIECE BY PIECE (the same evening, the user: "Add an area that I can customize the equipment I
    have at each gym with some cool animations/visuals. One to look at stuff I'm adding up as I go, also so I can
    customize what's there. For example, I don't have a way to do dips at home but it's giving a lot of dip options for
    my prep tomorrow"). `game/gym_kit.gd` (`GymKit`, pure): `ITEMS` (23 pieces: dumbbells, barbell & plates,
    kettlebells, EZ bar, trap bar, bench, squat rack, pull-up bar, dip bars, landmine, box, cables, machines, Smith
    machine, leg press, GHD, bands, rings, ab wheel, medicine ball, stability ball, foam roller, slant board; `GROUPS`),
    `needs(lift)` (the variation's equipment words, `WORD_KIT`, else the movement's own equipment, plus `MOVE_NEEDS`:
    a dip needs dip bars, a pull-up or toes-to-bar a bar, a box jump a box; `BAR_NEEDS`: a barbell bench press a bench
    and a rack, a squat a rack; an incline / decline / seated free-weight lift a bench; a leg press, a Smith machine or
    a GHD is that piece, not "machines"), `kit_of(gym)` (null = not set up), `has_all`, `missing`, `at_gym(session,
    gym, settings)` (the day's gym, else a lift written with the gym's station), `learned` (what a gym's workouts show
    it has), `starting_kit` (learned + its cable; everything for a gym with machines), `gear_of`, `with_item`.
    STORED: a gym's `kit` = [item ids] (Gyms.list keeps it and derives `gear` from it); `settings.gymFresh` = {gym id:
    [items a workout added]}.
  - `Gyms.here` with a kit: every need must be in it, else "" (so `fit_lift`, the prep's `_ways`, the plan's extras and
    "try something new" drop it); `plain_here` too. Without a kit nothing changed (cables and machines only).
    `Gyms.gear_words` names a set-up gym's first pieces. SwapView filters its lists by the day's gym (`_here`;
    `open_pick(..., date)` from the prep and the Log tab; line meta `swap_gym`), and so does the Log tab's More sheet.
  - "Adding up as I go": `App._learn_gym_kit` (in `commit_sessions`): a lift workout at a set-up gym adds what its lifts
    needed and the kit lacked, a toast says so, they are NEW (`App.gym_fresh`, cleared when the room is looked at).
    `App.set_gym_kit(id, kit)`.
  - Screens: `avatar/gym_room.gd` (`GymRoom`): the room 120 x 72 (home: wood floor and a window; a gym: rubber floor,
    lights and a stripe in its brand's colour, `BRAND`), every piece a sprite of its own at its `SPOTS` place,
    `draw_order`, `full(gym, kit)`. `ui/screens/gym_room_view.gd` (`GymRoomView.open(gym_id)`, sheet meta
    `gym_room_sheet`): gym keys (`room_gym`), + Gym (`room_add`), the room at x3 (`gym_room`, pieces `room_item`; a
    piece put in drops in with a bounce and a burst, one taken out shrinks away; NEW tags `room_new`), the count
    (`kit_count`), one note of one height ("not set up yet" while a guess, meta `kit_guess`), tiles by group (`kit_tile`
    = id, `kit_on`, "used ×N" from the workouts there), and the gym's details (`room_details`: GymsView's form). The
    GYM row's Edit opens it on the day's gym; the Log tab's first page has YOUR GYMS (`GymRoomView.section()`, section
    `log_gyms`, tiles `gym_tile` with each room small and "N new").
  - On the user's save the same evening: Home's kit set up from what its workouts showed (dumbbells, barbell, bench,
    pull-up bar, home cable, bands: no dip bars); their two gyms left "not set up" (everything offered) for them to fix.
  - Tests: `tests/gym_kit_test.gd`; walkthrough `tests/shots/gymroom.gd` (made-up gyms; year data, also --fingers);
    gyms walkthrough updated (Edit opens the room).
  - THE GYM BATCH (the same night; the user picked from a list: the gym on the Today card, dumbbell sizes per gym,
    cross-gym equivalents, "what can I do here" in the library, swaps that learn, a weekly review; and asked for help
    lining up old progress photos):
    - The Today card has the GYM row under its day row (meta `today_gym`; GymsView.picker for today).
    - The heaviest dumbbells at a gym: `gym.dbMax` (kg, kept by Gyms.list; `App.set_gym_db_max`; the room's row under
      FREE WEIGHTS, metas `db_max_row`, `db_minus`, `db_plus`, `db_value`; 5 lb / 2.5 kg a tap, the first tap 25 lb /
      10 kg). `Gyms.tag_cap(sets, gym, lift)` tags COPIES of a dumbbell lift's sets with `maxKg`; `LiftTrend.max_of`;
      `LiftTrend.next_target` is now a wrapper of `_next_target` that, at the cap, asks a rep more on the weakest
      working set (`capped`, `capKg`) instead of a heavier pair. Tagged: the day's plan at a gym (lifts and ways),
      `App.step_tagged(lift, sets, date)` (the date's gym; the prep sheet passes its day), and challenges heavier than
      the cap are dropped (Missions.daily, App.challenge_options).
    - Cross-gym equivalents: `Stations.ratio(hist, from, to)` (the median, over lifts done at both, of best estimated
      1RM at `to` over `from`; {r 0.5-2, n}) and `Stations.guess(lift, hist, step_kg)` (never done at its station: the
      same lift's latest sets at the station done last, scaled and snapped; {from, ratio, n, sets, name}).
      `App.first_guess`. Used by `Gyms.fit_lift` (options `guess`, l.guess), the Today card's aim ("GUESS FROM <gym>"),
      `Prep.from_plan`, and the Log tab (`LogLiftEditor._guessed` for a never-done lift, `_to_name` on an AT switch;
      a line "First time at <gym>: weights guessed from <gym>", meta `guess_line`; draft field `guess`).
    - The library: Journey -> Lifts has AT keys for the gyms (meta `library_gym`; `st.gym`), `JourneyLifts.can_do(e,
      gym)` (any way of the movement the gym has everything for).
    - Swaps that learn: `settings.swapLog` = {movement swapped out: {lift picked: times}} (`App.note_swap`, called by
      SwapView._swap and the Log tab More sheet's ways; `App.usual_swaps`, `Missions.usual_swaps`). SwapView shows YOUR
      USUAL SWAPS first (meta `swap_usual`; the day's gym and the plan's lifts filter them); `Missions.day_plan` puts
      the two most usual among a lift's ways right after it (`usual` on the option), before the gym fit.
    - The weekly review: `ui/screens/week_review.gd` (`WeekReview.data(...)`, `card()`): LAST WEEK under TODAY on the
      Hero tab from Monday until "Got it" (`settings.reviewSeen` = the week's Sunday): days lifted, weight moved,
      records (LiftTrend.records against the days before), each muscle with a target against it (Dose.window of that
      Monday-week; DoseView colours). Metas: section `week_review`, `review_part`, `review_state`, `review_record`,
      `review_ok`.
    - Photo tilt: `PhotoPick` transform has `rot` (degrees clockwise, ±ROT_MAX 15, ROT_STEP 0.5; nudge "cw" / "ccw";
      `align_words` "turned 2° right"); `PhotoFrame._draw_photo` turns the picture about the frame's middle; the
      line-up sheet has Turn left / Turn right keys (meta `photo_nudge` = ccw / cw).
    - Tests: gym_kit_test (the cap), stations_test (ratio, guess); walkthrough `tests/shots/gymplus.gd` (year data,
      also --fingers); journey (the tilt). A walkthrough must not leave a lambda of its own in a static var of the game
      (SwapView._on_pick): the engine crashed at exit when it was freed after the script. Tests: `tests/gyms_test.gd`; walkthrough `tests/shots/gyms.gd` (made-up gyms; year data, also --fingers).
- PROGRESS PHOTOS AGAINST A REFERENCE DAY, the two-tap line-up and the ghost camera (2026-11-30, night; the user: "Is
  there any way to help lining them up in future. Like little key points or something when taking the picture... I'm
  struggling to get them to look the same", then "use the first day of pictures as reference for future ones. The other
  ones can be deleted or just archived... undo the edits... so that way they're the raw pictures and I will just take my
  pictures as close to that as possible from now on").
  - `PhotoPick` (pure): `REF_KEY` settings.photoRef = the reference DAY (`ref_entry(body, angle, settings)`: that day's
    check-in with a photo of the angle, else the earliest; not called `reference`: RefCounted has a method of that name);
    `ARCHIVE_KEY` settings.photoArchive = check-in ids hidden from the compare (`archived`, `shown(body, angle, settings,
    with_archived)`, `with_archive`; the check-in, its weight and its photos stay in the log and every backup);
    `POINTS_KEY` settings.photoPoints = {photo id: [[x, y], [x, y]]} two body points in shares of the picture, upper
    first (`POINT_WORDS` per angle: front eyes / belly button, side back of the shoulder / front of the waistband, back
    nape / middle of the waistband; `points_of`, `with_points`); `apply(t, p, frame, tex)` (a photo point to where it is
    drawn, shares of the frame), `unapply` (the other way), `from_points(src, dst, frame, tex)` (the move, zoom and turn
    that put two points on two others; the middle of the pair on the middle; `short` when the zoom had to stop at 1:
    the photo was taken closer). `PhotoStore.ref_entry`, `reference_photo`, `set_reference`, `is_archived`,
    `set_archived`, `points_of`, `set_points`, `reference_points(angle)` (the reference's points as drawn).
  - THEN & NOW (`PhotoCompare`): THEN starts on the reference day (tag REF, meta `photo_is_ref`); a line under the angles
    (meta `photo_ref_row`): "Reference: Nov 15", a chip "Archived · N" that shows them (meta `photo_show_archived`,
    static `show_archived`), and "Days" (meta `photo_manage`) -> the "Photo days" sheet (meta `photo_manage_sheet`, rows
    `photo_day` = check-in id, keys `photo_ref_key` and `photo_archive_key`; the reference cannot be archived).
  - The line-up sheet has "Move by keys | Two taps" (meta `photo_mode`). Two taps (`_fill_taps`, frame meta
    `photo_tap_frame` = other | moving, the step `photo_tap_step`): the other photo's two points first when it has none
    (kept, asked once), then this photo's; the sheet goes back to the keys with the result and a note (meta
    `photo_tap_note`) to check, nudge and save. With both photos' points the frame shows rings where the other's are
    and dots where this one's are (`PhotoFrame.set_marks(pins, targets)`, `on_point` for taps), and "Match points"
    (meta `photo_match_points`). "Retap the other" forgets the other's points.
  - The GHOST CAMERA (web build): `web/tt.js` `ttCam.open(json, cb)` / `can()` / `close()`: getUserMedia in a 3:4 box
    (the back camera first, "Flip camera"; the front one is mirrored, preview and picture), the reference photo faint
    over it (`ghost` base64 JPEG, `align`; "Ghost 35%" cycles 35 / 55 / 20 / off), a dashed line down the middle, a
    green ring and a line at each point with its name, a line of what to do (`hint`), "Timer off / 3s / 10s" (big
    numbers, a beep a second), the shutter (the frame's 3:4 middle of the video, at most maxSide high, JPEG 0.9, cb like
    a picked file; `ttFile._file` cleared so `again` never reads an older picked file), "Library" (ttFile.pick inside
    the same tap), Close. The camera is let go when the app goes to the back. `WebFiles.camera(opts, done)`;
    `LogBodyForm.pick_photo` opens it on the web with `camera_opts(angle)` (the reference's photo bytes, its points and
    names; none when this check-in IS the reference), else the chooser. An empty tile of the check-in shows the
    reference small, "match: Nov 15" (meta `photo_ref`).
  - Tried in the phone build at phone size with a pretend camera (a canvas stream for getUserMedia): the overlay, ghost,
    rings, timer, flip, the photo arriving in the tile through the game, Library opening the chooser. NOT tried on an
    iPhone (its camera permission in a Home Screen app is the first real test).
  - On the user's save the same night (phone copy rev 31, backup "2026-11-30 before photo reference (phone copy rev
    31)"): photoAlign emptied (every photo as it came), photoRef 2026-11-15, the Nov 22 and Nov 28 check-ins archived,
    the Nov 15 photos' points from the landmarks measured before.
  - Tests: photo_pick_test (reference, archive, points, apply / unapply / from_points); walkthrough
    `tests/shots/photoref.gd` (made-up photos with marks; year data, also --fingers).
- A RELAXED PHOTO, and old photos added later (2026-12-02, the user, with three old pictures: "add these pictures to a
  date back at 1/1/25... 1 as front pose like normal and the back pose, and add a 3rd option for one that isn't posed,
  just static").
  - `TT.PHOTO_KINDS` = front, side, back, relaxed: what the SCREENS show and store (the check-in's four tiles,
    `LogBodyForm.ANGLE_HINT` shortened to fit four across: "Facing you", "Not posed"; THEN & NOW's chips; the Photo days
    sheet; Journey -> Body's check-in rows; `PhotoPick.count`; `PhotoStore.owner_of`; `POINT_WORDS.relaxed` = eyes /
    belly button). `TT.PHOTO_ANGLES` stays front, side, back: what the RULES know (Derive pays a photo of each once a week,
    counts a full set, photo milestones), so a relaxed photo pays no XP of its own and parity is untouched. The phone
    note's pictures still fill front / side / back.
  - THE REPLAY GOES BY `createdAt`, not by date: a check-in added today but dated long ago is replayed as today's step
    (its photo-span trophies were not earned). An old check-in put in by hand is given `createdAt` = noon of its own
    day, so it is replayed there: it is then the first step of the log and the Story begins with it. Journey's THEN &
    NOW "Day 1" is the first WORKOUT when there is one (`JourneyScreen._then_now`), so an old photo does not make the
    hero's journey two years long.
  - On the user's save the same day: a check-in on 2025-01-01 with their front pose, back pose and a relaxed front
    (trimmed of a screenshot's black bands, 960 x 1280), the relaxed photo's two points measured (it is the relaxed
    reference); sent through the note's script (backup "2026-12-02 before Jan 2025 photos"). The phone gets the photos
    from a backup file holding only those three (its log a minute older than the phone's, so Settings -> Restore offers
    "Add photos" and keeps the log). It earned One Month On, Three Months On, A Year in Frames and Photo Album.
  - Walkthrough photoref (the Relaxed tile, no XP for it, an old check-in not moving Day 1, the chip).
  - Also 2026-12-02: two old gym body scans were put in as check-ins and TAKEN OUT AGAIN the same day at the user's word
    ("Don't worry about adding the body comp check ins at all actually, just the pictures"); synced rev 57 has neither.
    Do not add body scans unless asked again.
- PHOTOS FRAMED TO THE BODY (2026-12-02, the user: "look at all pictures and do some simple cropping, more of just body in
  picture vs surrounding so it's easier to see without clicking into picture"). The crop is the line-up transform
  (settings.photoAlign), never a change to the picture: `PhotoFrame.framed` (on by default) draws a photo with
  `PhotoStore.align_of(id)` unless `align` is set by hand after make(), so every list, tile and compare shows the
  body big (the check-in tiles and the recap poster now use PhotoFrame too); the viewer (`contain`) shows the whole
  picture; Line up changes a crop, Reset undoes it. THEN & NOW says "Framed: drawn cropped and lined up. Tap a photo to
  see all of it". On the user's save (rev 59, backup "2026-12-02 before photo crops (phone copy rev 58)"): all 15 photos
  framed from a box read off each picture (top of the hair, waistband, outer arms): a 3:4 crop with a little room,
  the whole pose kept (fronts about 1.2x, sides 1.7x, backs 1.3-1.5x); the relaxed reference's two points put back under
  the id it got when the user picked it again on the phone. The user's Jan 2025 back photo was not on the phone (the
  earlier photos file holds it; Restore -> Add photos). Walkthrough photoref checks every frame of a framed photo.
- FRAMING A PHOTO BY HAND (2026-12-03, the user: "Add a way for me to shift the preview in the body area, still not
  cropped well in preview"). The viewer (a tap on any photo) has "Adjust framing" (meta `photo_frame_key` = the photo
  id) -> `PhotoCompare.open_framing(pid, after)` (sheet meta `photo_framing`): the photo in a 3:4 frame as the small
  pictures cut it (meta `photo_framing_frame`), a DRAG moves it, arrows a step, - / + zoom 4% a tap, Turn left / right
  (metas `photo_framing_nudge` = left | right | up | down | in | out | ccw | cw), a small copy and the words beside it
  (metas `photo_framing_mini`, `photo_framing_words`), "As taken" (meta `photo_framing_reset`) and Save (meta
  `photo_framing_save`: `PhotoStore.set_aligns`, the same settings.photoAlign every PhotoFrame reads). The move is kept so
  the picture covers the frame (`PhotoPick.covered`: no dark band; at zoom 1 a 3:4 photo cannot move), `PhotoPick.panned`
  (a drag turned back by the photo's own turn). DRAGS: `PhotoFrame.set_pannable(cb)` (meta `tt_pan`, `pan_by(px, done)`);
  a mouse drags it in `_gui_input`; a finger through TouchScroll, which hands a drag that starts on a `tt_pan` control to
  it instead of scrolling (`_t.pan`; a press under way is called off; no glide), and the frame ignores the clicks
  TouchScroll makes (`MY_DEVICE`). Any control can be made draggable the same way. THEN & NOW's line says "Tap a photo to
  see all of it or to frame it". Walkthrough `tests/shots/framing.gd` (year data, also --fingers). Not tried on an iPhone.
- A SUPERSET IS LOGGED AS ROUNDS (2026-12-03, the user: "Too much scrolling when doing a superset, any way to make that
  a bit cleaner and easier during logging"). Two linked lifts were two full cards: a set of the first, scroll down about
  490 px, a set of the second, scroll back. `LogLiftEditor._rounds_card(first, last)` (built by `build` when
  `_rounds_end(i)` > i: the first lift of a superset, none of its lifts locked in, none without a name, none with
  `cards`): ONE card, plate "SUPERSET A" (meta `superset_card` = the letter, `superset_of`), "One set of each, in turn
  · N rounds" and a "Cards" key (meta `superset_view` = cards); a slip per lift (meta `superset_member`: its tag, name and
  variation, HOW HARD, its volume note (the `_deltas` slot), More; "Last ... · Aim ..." meta `superset_ref`; its goal
  meta `superset_goal`; its note `lift_note`); then ROUND 1, 2... (meta `superset_round`, a tick once every set of it is
  done) with every lift's set of that round, one under the other (meta `round_row` = "i:j", the lift's tag then the SAME
  row a card has: `_set_row(i, j, lp, label_name, fill)`, taken out of `_exercise_card`); "+ Round" (meta
  `superset_add_round`, `add_round`: a set more of each, a copy of its last) and "Lock in" (meta `superset_lock`,
  `lock_group`: every lift's sets with reps, each folds into its bar; its anchor is the last lift's bar). Every list kept
  per exercise (`_badges`, `_wsteps`, `_deltas`, `_cards`...) still gets each lift's place in order, so
  `_refresh_exercise` works as for a card. "Cards" (`set_cards_view`, draft field `cards`, kept by the draft, never
  saved) shows the full cards (mode keys, L+R, PT, TRY keys, up / down), and the superset line between them has a
  "Rounds" key (meta `superset_view` = rounds). No "Next: ..." toast in the rounds card (`_in_rounds`: the next set is the
  next row). A lift of it locked in by its own card shows the cards as before. Measured: A2's first set 34 px under A1's
  (it was 490). Walkthrough `tests/shots/rounds.gd` (year data, also --fingers); logplus now expects the rounds card.
- A tap on a number box REPLACES its number (2026-12-03, the user: "when you click in a box to change weight or reps,
  have it automatically replace what's in the box instead of adding to it"). On the PC every `Kit.input` already had
  `select_all_on_focus`; on the phone the typing bar (`web/tt.js` ttKb) put the cursor at the end. Now `kb.want` sets
  `kb.pick` for a NUMBER box tapped anew (not a box rebuilt under the typing, not a second tap on the same box) and the
  touchend that focuses the field selects all of it. Text boxes (a name, a note) keep the cursor at the end. Tried in
  the phone build at phone size with made-up taps: reps "8" and weight "132.28" opened selected, typing replaced them, a
  second tap kept what was typed. Not tried on an iPhone (Safari's selection).
- THE HERO TAB CONSOLIDATED, AND THE CHALLENGE DECK (2026-12-03, the user: "Let's work on consolidating this home screen.
  There seems to be a lot of overlap between missions and the today tab. Maybe let's make the today tab just the exercises
  we prep with their individual missions, and the challenges at the bottom having little challenges that are separate based
  on what we prep... more varied (besides keeping the daily reading one)... beating a few different mission types or a few
  of the same type or total tonnage or estimated 1rm things... a bunch of variations").
  - TODAY is the day's lifts only: every lift row has its own mission (`Missions.BEAT_MISSIONS` 8, `BEAT_XP` 200; it was
    3 at 250), an extra lift of the focus its dose mission as a strip in its row (`ChallengeView.strip`: "· CHEST: ADD A
    PRESS", a bar and "N / M sets", meta `challenge_dose`). Gone from the card (and from today_view.gd): the movement to
    try, PT and run / climb rows (`_new_row`, `_pt_row`, `_other_row`) and the chest; they are missions of CHALLENGES.
    With no lifts planned it says so (meta `today_no_lifts`). A lift row's part word is 12 px (the line keeps one height
    with or without its reason), the under-way tag "UNDER WAY 1/2 SETS".
  - CHALLENGES (home.gd `_missions`; the section id stays "missions") comes RIGHT UNDER TODAY: Collect all, FROM
    YESTERDAY, TODAY'S DECK (meta `mission_group` "deck", line meta `deck_line`), ALSO TODAY (the other goals: new
    movement, PT (unit "sets" now: "0 / 3 sets"), climb / run / run day, reading, a lift mission no row shows; done ones
    as rows, open ones as tiles), the perfect-day chest (`TodayView.perfect_row`, public now), THIS WEEK.
  - `game/day_deck.gd` (`DayDeck`, pure): `deal(today, plan, sessions, marks, settings, lift_missions, claims)` ->
    {deck, spare}. 26 CARDS in 8 FAMILIES (mix: Mixed Bag, Double <kind>, Hat Trick, Clean Sweep, Called Shot; tonnage:
    Tonnage Target, Bigger <Push> Day; strength: Strength Surge, Double Surge, Power Total (est. 1RMs, said as estimates);
    volume: Rep River, Set Stacker, Bodyweight Blitz; order: Fast Start, Strong Finish, Tag Team, Hold the Line; records:
    Record Hunter / Double / Spree; shape: Pyramid, Back-Off Set, Straight Shooter; complete: By the Book, Beat 'Em All,
    Full Coverage). `context` (the plan's strength lifts as rows with their history, today's exercises), `card(slug,
    ctx, claims)` -> a mission or null. DECK_SIZE 4, drawn by a seed of the date and the card, one per family, HOT_MAX 1
    of heat 3, a claimed card always kept; XP by heat (150 / 200 / 300). Whether a card can be drawn depends only on the
    plan and the log before today (editing the prep can change it). Ids `t:<date>:deck:<card>`; fields deck, card,
    family, name, vibe, ask, heat. It replaces "Show up" (kept only on a day with no deck) and "Record hunter" (a card
    now). The free swap takes an undrawn card first (`Missions.rerolled`). `morning_text`: "Today's challenges: ...".
    Weights: lifted = weight x reps (dumbbells x2 via Pairs), body weight not counted; units via Fmt.
  - `ui/screens/deck_view.gd` (`DeckView`): `grid(cards)` two across, `tile(m)` (a strip in the family's colour,
    `color_of`, with the icon, the name and 1-3 flames, meta `deck_heat`; the ask bold, the vibe, a bar and "x / y",
    a slot of one height whatever is in it: reward, Claim (meta `deck_claim`), DONE; metas `deck_card`, `deck_family`,
    `deck_done`), `open(m)` the sheet (meta `deck_sheet`). `Parts.quest_progress_text` knows units "reps" and "sets".
  - Tests: `tests/day_deck_test.gd`; walkthrough `tests/shots/deck.gd` (year data, also --fingers); home, today, focus,
    goals, challenges, swap updated (no Show up on a lift day, a challenge per lift, rows moved).
  - THE DECK STARTS 2026-12-04 (the same evening, after it was published mid-day: "Just make sure it doesn't override my
    workout from today, have it start that way and allow me to prep for tomorrow for it"). `DayDeck.FROM` "2026-12-04",
    `DayDeck.from_day` (static: tests and the walkthrough runner set "" = every day), `dealt_on(day)`: a day before it
    keeps the missions it had (Show up, `Missions.OLD_BEATS` 3 lift challenges at `OLD_BEAT_XP` 250, Record hunter; no
    deck), so the day of the update (and "From yesterday" the day after) is unchanged. Nothing of the log is touched.
  - PREP TOMORROW: once a lift workout is saved today (`App.lift_today()`) or today is a rest day, the Today card's prep
    key is for tomorrow ("Prep tomorrow" / "Edit tomorrow", meta `prep_next` = prepped). CHALLENGES then has TOMORROW'S
    DECK (home.gd `_tomorrow`, group meta `mission_group` "next"; also shown whenever tomorrow is prepped): a line where
    it comes from with a Prep it / Edit key (meta `deck_prep_next`), and tomorrow's cards small (`DeckView.next_grid`,
    meta `deck_next`; a tap is `DeckView.open(m, true)`, sheet meta `deck_sheet_ahead`, nothing to claim). The cards
    are `App.tomorrow_deck()` = `Missions.daily(tomorrow)`'s deck, cached in `quests()` (key "tomorrowDeck"): the same
    cards the day will deal unless the log or the prep changes.
- FOCUS ON TRAINING: NO REALM, NO GEAR, A NEW WEEKLY BOSS, A NEW DECK (2026-12-04, the user: "Take realm out completely
  for now and the equipment stuff. Want to focus on exercise, logging, progression, challenges. 2. Your challenge
  additions didn't really do anything, all they were was 'be better'... Get more creative with them, do some research
  and look at video games... 3. Weekly boss things need reworked, they don't give me any incentive to actually look at
  them... Want to have a reason to train maybe more reps or higher weight or new exercises etc to chip away at them.
  Reset them completely and start ground up").
  - OFF THE SCREENS, NOT DELETED: `RpgDefs.ON_SCREEN` false (no Realm tab, nothing drawn, saved.rpg kept) and
    `Items.ON_SCREEN` false (no Armory tab, the hero drawn in the starting clothes with no companion: `App.shown_loadout`
    / `shown_pet`; no gear / companion / coin / bounty card in the reel, no coin pill or "+N coins" anywhere, no gear goal
    in Almost there, `App.open_shop` does nothing, `App.go` to a hidden tab goes Home). `main.tabs()` leaves both tabs
    off the bar (four tabs). The rules still run (parity, coins, loot, the old Bounty): true brings each back.
    `Achievements.shown(a)` / `shown_all` / `shown_groups` / `shown_earned`: the trophy cabinet, its counts and points,
    the trophy room (no companions' floor), Almost there and the reel's trophy cards leave out the "collection" group
    (gear, companions, the shop) and the campaign's own trophies; the "campaign" group is called "Weekly boss". Walkthroughs
    of hidden screens (armory, shop, realm, battle, and the other Realm ones) do not work while the flags are off.
  - THE WEEKLY BOSS (`game/weekly_boss.gd`, `WeeklyBoss`, pure; its head comment is the contract): from START 2026-11-30
    (this week is the first) a monster a Monday-week with PARTS_A_WEEK 4 breakable PARTS, each broken by ONE kind of
    training said in words with a number (KINDS: muscle "<Chest> armor" working sets, heavy "Horns" heavier sets than
    ever, reps "Eyes" rep records, beat "Claws" lifts that beat last time, new "Wings" lifts never logged, volume
    "Shell" weight moved, days "Tail" lifting days, low "Fangs" sets of 1-6, pump "Hide" sets of 15+, climb "Crest",
    run "Heart"). XP and levels do NOT hurt it. The muscle part comes first (the focus's muscle furthest short last
    week), then the monster's two weaknesses (WEAK), then one by the seed; every number from the four weeks before
    (`_need`: a little more than usual). Parts are decided before the week and do not move. Felled = every part broken;
    crushed = every part at CRUSH 1.5x. Rewards are claimed missions (`missions(rec, claims)`, ids
    `boss:<wk>:<part|down|crush>`: PART_XP 100 a part, DOWN_XP 400, CRUSH_XP 200), in `App.claimable_quests` and
    "Collect all"; last week's unclaimed ones show in the section until claimed (`App.boss_rewards()` {now, last}).
    `settle` (end of Derive) fills `s.boss` {wins, crushes, streak, bestStreak, history, current}; the trophies
    `bounty_*` (now sword icons) count WEEKLY BOSSES felled, so the old bounty wins no longer earn them (trophy XP from
    them left the replay: the user asked for a reset). `chronicle(s)` (kind "wboss") is in Journey's story. The old
    `Bounty` still runs unseen (coins).
  - Screens: `ui/screens/weekly_boss_view.gd` (`WeeklyBossView`). The Hero tab's WEEKLY BOSS section right under
    CHALLENGES (section `weekly_boss`; head `boss_head` opens the sheet `boss_sheet`); a slip a part (`boss_part` = id,
    `boss_part_done`, `boss_words`, `boss_progress`) with a "TODAY:" line (`boss_tip`, `tip_for`: the day's planned lifts
    that would hit it, e.g. "Bench Press at 170 lb", in the lift's own step and the player's unit; "TO CRUSH:" once
    broken), its reward or Claim key in one slot (`DeckView._slot`), then FELL IT / CRUSH IT. The Adventure tab's first
    page ("Boss") is the section, YOUR RECORD (`boss_record`) and the bosses before (`boss_past`). The reel's "wboss" card
    (`ResultsOverlay._wboss_card`, `reel_wboss` = parts hit, rows `reel_wboss_part`): the HP bar dropping, each part
    hit with its progress and BROKEN, "BOSS FELLED" / "CRUSHED" (`App._boss_events`, added before the records so it
    comes after them). The recap says bosses felled / parts broken; the morning message has "Weekly boss, <name>: ..."
    (`Missions.morning_text(..., boss)`). `WeeklyBoss.TRIM_FROM` 2026-12-07: from that Monday the weekly missions
    Record week, Explore and a muscle's week are left out (the boss asks the same).
  - THE DECK, REMADE (`DayDeck`, its head comment lists every card): 30 cards in 8 families, none asks to beat last
    time or a record: poker (Full House, Straight, Four of a Kind, Blackjack, Flush), bullseye (Hundred Club, Half
    Century, Lucky Sevens, Copycat: exact, over is a bust), rule (Free Weight Day, One Side at a Time, Iron Twins, Odd
    Squad, By the Book), explore (Explorer, New Angle, Old Friend, Wild Card), combo (Push-Pull Combo, Giant Set, Combo
    Chain), shape (Pyramid, Back-Off Set, Drop Set, Five by Five), endurance (Century, Deep Water, Full Coverage), hunt
    (Boss Hunt, Part Breaker: the weekly boss). `deal(..., claims, boss)`; colours by family in `DeckView.color_of`.
    Researched from Balatro, darts, Hitman, fighting-game combos, Slay the Spire's daily runs, Monster Hunter.
  - Tests: `tests/weekly_boss_test.gd`, `tests/day_deck_test.gd` (rewritten), bounty_test; walkthrough
    `tests/shots/boss.gd` (year data, also --fingers): the section, the sheet, a workout made to hit it, the reel card,
    a claim in place, the Adventure page. home, adventure, bounty, misc walkthroughs updated.
- SLIMMED TO TRAINING (2026-12-15, the user: "Slim down app. Want pure progression and logging of exercises and body process
  and weight stuff. Take out goals, the big daily tab thing that is redundant now, etc. want to focus on workout prepping,
  logging, and in workout logging", with the lift dials and the guesses below in the same message).
  - OFF THE SCREENS, NOT DELETED: `game/slim.gd` (`Slim.GOALS`, `Slim.TODAY_CARD`, both false). With GOALS off: no missions,
    deck, challenges (the Log tab's TRY keys, `_try_options` returns []; goal sets and banners, `_goal_shown`), no records to
    beat or goals in the prep sheet, no weekly boss, no goals with a date (the lift page's block), no Almost there, no
    mission / boss / goal cards in the reel (`App.commit_sessions`), no mission dot (`claimable_quests` 0), nothing of them in
    the morning message (`Missions.morning_text`); Adventure has Trophies and Games only. The rules still run (parity, XP,
    claims made). true brings each back. Walkthroughs of the hidden screens (today, deck, boss, goals, challenges, home's old
    order, swap's Today keys) do not work while the flags are off.
  - THE HERO TAB (`HomeScreen._build_slim`): TODAY'S WORKOUT (`ui/screens/workout_card.gd`, `WorkoutCard.card()`, section
    `workout`: the day's kind and Rest, the gym, then the day's prep or else the suggestion as a prep starts
    (`Prep.from_plan`), a row a lift (metas `workout_lift` = name, `workout_done`, `workout_idea`; head `workout_head`, line
    `workout_why`), Prep today / Edit prep (Prep tomorrow once today's lifting is in) and Start / Continue workout), COMING
    UP (no Prep today key of its own), BODY (`WorkoutCard.body_card()`, section `body_card`: the latest weight, the trend a
    week from `TrainingReport.body_trend`, the last photos, Check in), last week's review, RECENT, PT, projects, to-do,
    reading, your week. No hero card.
  - A LIFT IS MOVEMENT + VARIATION + EQUIPMENT + BRAND: `game/lift_spec.gd` (`LiftSpec`, pure) reads a stored name into
    {move, style, equip, brand, family} and writes one back (`make`, through `LiftNames.canon`, so names stay as before:
    "Seated Row - Hammer Strength machine", "Seated Row - LF" (a cable, its only equipment unsaid), "Bicep Curl - Bayesian
    LF cable"); `with_part`, `styles`, `equips` (`EQUIP`, families `RANK`), `brands`, `said` ("Bayesian · LF cable"). A
    brand is only for cable and machine (`BRANDED`). VOCAB gained "Iso-lateral". Test: `tests/lift_spec_test.gd`.
  - THE DIALS: `ui/widgets/roller.gd` (`Roller`): a wheel like a lotto machine's: a finger or mouse drag spins it (meta
    `tt_pan`, `pan_by`), it glides and snaps, a tap or the mouse wheel steps it, a click a word passed, long words shrink to
    fit; meta `roller` = its id, `roller_value`; signal `picked`. `ui/screens/lift_dial.gd` (`LiftDial.open(name, on_pick,
    opts)`, sheet meta `lift_dial` = the movement): YOURS (the ways done, meta `dial_yours`), three wheels VARIATION /
    EQUIPMENT / BRAND (ids style, equip, brand; the brand wheel dimmed for equipment without brands, its list the day's gym's
    brands first), what it will be (meta `dial_result`, `dial_last`), the key (meta `dial_use`), "Type another name instead"
    (meta `dial_rename`). Opened by a Log tab exercise's title (`LogLiftEditor.open_dial`; the AT line is gone,
    `STATION_LINE` false), a movement found by the search (one key a movement, meta `move_chip`, `open_move`,
    `start_name`), and the prep sheet's way key (meta `prep_dial`; the WAY chips are gone).
  - COLOURS BY EQUIPMENT: `SessionView.variation_tag(variation, size, soft, move)` colours a variation by its equipment's
    family (`LiftDial.family_color`: dumbbell blue, barbell red, cable orange, machine purple, bodyweight green, band...;
    meta `equip_family`). Pass the movement where it is known.
  - SEVERAL BRANDS PER GYM: a gym has `brands` = {cable: [...], machine: [...]} (`Gyms.brands_of`, `all_brands`,
    `with_brands`; `station` = the first, for older code; a gym without `brands` reads its station as before). `Gyms.here`
    keeps a lift whose brand is one of the gym's for its kind; `GymKit.at_gym` and `Stations.listed` read every brand. The
    gyms sheet has a row of brand chips for cables and one for machines (metas `gym_brand`, `gym_brand_kind`); `_save`
    keeps the kit and the heaviest dumbbells. A brand used at the day's gym and not listed is added by itself, with a
    toast (`App._learn_gym_brands`). The user's third gym: cables LF, machines Hammer Strength and LF.
  - THE DAY'S SUGGESTION FROM THE PLAYER'S OWN DAYS: `game/prep_guess.gd` (`PrepGuess`, pure). On with `settings.guess` ==
    "recent" (the default from `App.empty_saved`). `Missions.day_plan` asks `PrepGuess.likely` first: the day's kind's
    recent days (how it picks since 2026-12-16: see "THE SECOND ROUND" below); each the way done last (there first);
    `MAX_LIFTS` 8; entries flagged `fromDays`. `plan.guessed`; then no focus extras, no
    optional marks, no rest-by-gap retry. With no day of the kind, the old guess. `Prep.from_plan` keeps a `fromDays` lift
    as it is (and its `idea`), WITH LAST TIME'S SETS, every one (the warm-up too), not an aim: the user's sets are steady
    ("135, 185, 225 for 5") and the aim's heavy / light switch made "2x6 @ 55" of a day of 10s. The step up is the Log
    tab's AIM line and its Fill key.
    - Taken out: `settings.prepDrops` = {movement: [dates]} (`PrepGuess.with_drop`, `DROP_DAYS` 30): a suggested lift
      taken out of the prep sheet before Save (`PrepView._guessed`) or an untouched planned card taken out in the Log tab
      on a day not prepped (`App.note_prep_drop`). `DROPS_TO_SKIP` 2 drops and not logged since: no longer suggested
      (`skipped`); logging it again brings it back.
    - Ideas: at most `IDEAS` 2 lifts done the same way `SAME_RUN` 3 times running get `idea` {name, why}: the player's
      own other way not done for 21 days, else a library way on the same equipment, else other equipment, fitted to the
      gym. Shown under the row (Hero card) and as a link in the prep sheet (meta `prep_idea`; a tap makes it the way).
    - On the user's December days (a read-only check, `guess_eval.gd` in the scratchpad): 36 of the lifts they did were
      suggested exactly, against 20 by the old guess.
  - The user's log, the same day (backup "2026-12-15 before lift name cleanup (phone copy rev 225)", sent as rev 226):
    the third gym's brands set; Lateral Raise / Rear Delt Fly "Freemotion cable" -> "LF cable", "Leg Curl - Lying Freemotion" ->
    "Leg Curl - Lying Hammer Strength", "Tricep Extension - Hammer Strength cable" -> "LF cable", "Iso-lateral Row -
    Hammer Strength" -> "Seated Row - Iso-lateral Hammer Strength machine", "Bent Over Row - LF 1/2 kneel cable" -> "Bent
    Over Row - Half kneel LF cable", "Rear Delt Fly - LF pec dec" -> "Rear Delt Fly - LF machine", that gym's day's
    Bayesian curl -> LF cable. 55 sessions and the weight moved unchanged; +300 hero XP (two lifts at that gym now beat the same
    LF lifts done at their LF gym).
  - Tests: lift_spec_test, prep_guess_test, gyms_test (brands), day_deck_test and weekly_boss_test (the morning text
    follows Slim); walkthrough `tests/shots/slim.gd` (year data, also --fingers).
  - THE SECOND ROUND (2026-12-16, the user: "go through another round of cleanups... suggestions still don't work. it gave
    me a bunch of leg stuff on push day. and then no good suggestions otherwise to replace those").
    - WHY LEGS ON A PUSH DAY: the user's Dec 13 (a squat, calf raises and a press tacked on at the end) was read as a push
      day: `Missions.kind_of_day` counted EXERCISES and an oblique raise was guessed "shoulders" (push). Now it counts
      WORKING SETS of each kind, the first two kinded lifts of the day ×1.5 (what a day starts with is what it is for),
      a tie goes to the kind seen first; `LiftLibrary.guess_part` has oblique, side bend, sit-up and ab wheel as core.
    - THE SUGGESTION (`PrepGuess`, its head comment is the contract): the newest `DAYS` 4 days of the kind (any gym: the
      gym-first pick pulled month-old home days), each movement tallied with how many of those days had it; a lift must
      FIT the day: `fit_of(lift, kind, moved)` = "in" (its kind is the day's: on the newest day, or 2+ days), "any" (core,
      forearms, stretches: 2+ days, or the one day there is), "off" (another kind: only when it was on at least
      `OFF_SHARE` 0.75 of the days, so a wrist curl done every push day stays and a squat done once never comes). Ranked by
      days (+0.5 on the newest), `MAX_LIFTS` 8, in the order they are usually done (average place). A lift the day's gym
      cannot do becomes a movement of its family done there (`_family_here`: a machine row at home -> the bent over row),
      else the movement on the gym's own cable. The why: "Your last 4 push days". On a copy of the user's log: push = chest
      fly, tricep extension, lateral raise, incline bench, overhead press, lying tricep extension; no leg lift.
    - REPLACEMENTS: `PrepGuess.usual(...)` = the day kind's lifts the player did on the last `USUAL_DAYS` 8 days of that kind,
      the most done first, fitted to the gym, none already in the day (`App.usual_lifts(date, taken, limit)`,
      `App.kind_name_on(date)`). Shown as "YOUR PUSH DAY LIFTS": first under the prep sheet's Add a lift (meta
      `prep_usual`, chips `prep_usual_lift`, also `prep_suggest`; a lift taken out of the suggestion is there to put
      back), the Log tab's Add exercise (meta `area_usual`, chips `area_lift`) and the swap sheet (meta
      `swap_kind_usual`; FIRST, instead of SAME MUSCLE, when the lift being swapped is of another kind). `Prep.area_parts`
      (SAME MUSCLES) leaves out the parts of a lift that does not fit the day's kind.
    - THE LOG TAB: one row, not two plan lists. The lift form's plan card (`LogPlanCard.build` -> `_today_row`, section
      `plan_card` "TODAY'S WORKOUT": "YOUR PREP / SUGGESTED · PULL DAY", "N to add", an "Add all N" key while the workout is
      empty (meta `plan_add_all`, `LogLiftEditor.add_planned`), a chip a lift not in the workout yet (`plan_pick`,
      `plan_state` "add"; a tap adds it planned). The first page's `picker()` is gone (null) while the goals are off.
      `WorkoutCard.today_list()` is the one list both read.
    - OFF WITH THE GOALS: heavy / light day aims (`Missions.ranges_on(settings)`: `settings.repRanges` when set, else
      `Slim.GOALS`; Settings' switch reads it); the Hero tab's LAST WEEK review; Coming up's per-day target tags, its
      "What counts?" key and "IF IT GOES AS PLANNED"; the weeks-on-target row (`TrackingViews.streak_row`).
    - JOURNEY -> STATS (`JourneyScreen._build_stats`, split into `_stats_*` parts): slimmed it starts with LIFTING and the
      LIFT REPORT, then climbing, running, sets a week, totals, consistency, reading, misc, the summary, recaps, then & now;
      no weekly XP chart, no IN PERSPECTIVE. With the goals the old order.
    - Tests: prep_guess_test (30), tracking_test (ranges switched on); walkthroughs slim (the Log row, Add all, the put-back
      chip), ahead, journey, tracking (follow the flags); picks only runs with the goals (its card is the old one).
  - FIVE IMPROVEMENTS (2026-12-17, the user: "make a list of improvements and then go through them"; the list was mine):
    - SPEED. A change of the log made the Hero tab work out today's plan and six days ahead: about 310 ms on the PC
      (42 + 270), several times that on a phone. Now about 95 ms (20 + 74). What did it: `Pairs.n_of` remembers its
      answer per lift name (dropped when settings.dumbbells or settings.bothSides change: `_memo`, `_memo_sig`; it was
      most of `LiftLibrary.stats`); `Missions.move_of` / `part_of` / `kind_of` remember theirs per name (they read only
      the name and the library); `Missions.day_plan` makes `LiftLibrary.stats(before)` once and hands it to
      `PrepGuess.likely(..., gym, stats)`, and asks `likely_lifts` only when PrepGuess has nothing; `Pt.mark_of` returns
      at once with no marks; `Missions.ahead(..., days, first_plan)` takes today's plan from the caller (a copy) and
      `App.ahead(days)` works out only the days asked for (the Hero card its `STRIP_DAYS` 4, the sheet all 6;
      `App.plan_on(date)` no further than its day). A new per-name lookup the plan calls for every exercise of the log
      should be remembered the same way; one that reads settings needs its memory dropped when they change.
    - GOAL LEFTOVERS (off with `Slim.GOALS`): the "×N" combo flame beside the split's keys (`TodayView._day_row`), the
      receipt card's target column (it says "LAST 7 DAYS" and "N sets", meta `receipt_week`), Settings -> Training
      focus -> Optional lifts. The gym row's hint is shorter ("Pick a gym: only what it has is offered.").
    - HOW A LIFT IS GOING, on the Hero tab's workout rows (`WorkoutCard.trend(lift)`, `TREND_DAYS` 6): beside the sets
      a word for how its latest time did against the one before (`LiftProgress.change`: "▲ +1 rep at 50 lb last time",
      "= same as the time before", "▼ 2 reps short last time"; today's own once done; gold for a best ever; meta
      `workout_trend` = up | same | down) and at the row's end `SparkBars` of its last days (`LiftProgress.ranks`; meta
      `workout_bars`). The sets and the word share a squeeze row (the word is cut first).
    - QUICK WEIGH-IN, on the Hero tab's BODY card (`WorkoutCard._weigh_row`, metas `quick_weigh` = weighed today,
      `quick_weight_box`, `quick_weight_save`): a number box that starts on the latest weight and Save (Update once
      weighed today; Done on the keyboard saves too). `App.quick_weigh(kg)`: into today's check-in when there is one
      (photos, body fat and note stay), else a check-in with only the weight; no form, no results reel, a toast
      ("Weighed in: 171.2 lb · -0.4 lb since monday"), trophies as toasts. The row is always there and of one height.
      `WorkoutCard.typed` keeps what is typed across a rebuild. Above it `WeightSpark` (ui/charts/weight_spark.gd; meta
      `body_line`): the weigh-ins of the last `SPARK_DAYS` 60 days as a line, with the highest and lowest beside it,
      from three weigh-ins on. Check in (the full form) is a wooden key now; Save is the green one.
    - SHORTER EXERCISE CARDS in the Log tab: a lift done before (`LogLiftEditor.can_fold(i)`) has its keys folded off
      the card (Weight / BW / Band / Hold, L+R, PT, the ×2 line and their hints). A plain weighted lift has no line at
      all; anything else says how it is logged in a few words (`options_words`, meta `options_line`: "Weight · per
      dumbbell ×2", "Weight · L+R reps", "Band", "Bodyweight · PT"). The keys come back from the card's More sheet:
      HOW IT IS LOGGED first, with a Change / Hide keys key (meta `options_key` = the exercise, `options_open`;
      `toggle_options`, draft field "opts", kept while the form is open, never saved). A new lift shows its keys as
      before. `LogLiftEditor.fold_options` (static, true) is switched OFF by the walkthrough runner (tests/shots.gd) and
      by bands_test, so the walkthroughs written for the open cards still find the keys; slim.gd switches it on again
      and checks the folded cards. A new walkthrough about the Log tab's cards must know which it is looking at.
    - Tests: every unit suite; slim walkthrough (bars and word on the rows, no flame, the weigh-in typed twice and a
      wrong weight turned down, folded cards, More -> Change -> Hide). Tried in the phone build at phone size with
      made-up touches: the weigh-in, the folded cards, More -> Change.
- THE RUN TAB AND A RACE PLAN (2026-12-18, the user, with a 42-week plan as a PDF and a CSV for a marathon on 2027-10-10:
  "add a marathon training section incorporating these plans and schedule as a goal and areas to add in my times etc.
  basically make the running section separate and a training thing for marathon... add in area to put in predicted vo2
  max and anything else my garmin might tell").
  - A FIFTH TAB, "Run" (`main.TABS`, `ui/screens/run_screen.gd` `RunScreen`; five equal tabs, the Log key in the middle;
    `Pal.TAB_ACCENT.run`): sub-tabs Plan | Watch | Stats (`App.run_tab`, `App.go("run", "plan" | "watch" | "stats")`).
    The running card left Journey -> Stats (a notice there, meta `run_moved`, leads to Run -> Stats).
  - THE PLAN IS THE PLAYER'S DATA: `settings.race` = {name, date, distanceM, goalSec (0 = open), optional (count the
    optional runs), weeks [{n, phase, start, cutback, gym, note, runs [{date, m, kind short | easy | long | race,
    optional}]}], guide [{title, text}] (the plan's own advice, shown as written), at}. The user's plan and its advice
    are in THEIR SAVE only, never in the repo or a build; tests use a made-up one. A week numbered 0 is a lead-in
    ("Before week 1"), not one of the plan's weeks.
  - `game/race_plan.gd` (`RacePlan`, pure; its head comment is the contract): `from_csv(text, name, date)` reads a
    table (the user's columns: week, phase, week_start, monday_run_date, monday_miles, thursday_miles,
    thursday_optional, long_run_date, long_run_miles, cut_back_week, gym_sessions, notes; or run1_date / run1_miles /
    run1_kind / run1_optional up to run4; the run on race day is kind "race"; a distance through `RunSplits.counted`).
    `status(plan, sessions, today)`: each week with its runs' states (done | short | today | todo | open | missed |
    skipped) and its own (ahead | now | done | part | missed), totals, the phases, the next run and long run. WHICH
    LOGGED RUN IS WHICH PLANNED ONE: inside a plan week the days run are paired with the planned runs by `_cost`
    (days apart + `OFF_DAYS` 1.5 x how far off the distance, a little more for an optional run), cheapest first; a
    run logged BEFORE a planned run's day is that run only from `EARLY_SHARE` 0.75 of its distance (`can_be`: Monday's
    4 miles are never Saturday's 9 cut short, 9 of 10 on Friday are the long run); done from `DONE_SHARE` 0.95. Runs
    that pair with nothing are the week's extra miles. `due_on(plan, sessions, day)`, `as_goal` (Dose.run_goal's
    shape, step "plan"), `parse_goal` ("430" = 4:30:00), `goal_pace`, `predict` (Riegel from the best run of the last
    84 days, SAID AS AN ESTIMATE that assumes more running), `long_bars`, `dist`.
  - THE DAY'S PLAN FOLLOWS IT: with a race plan covering the day, `Missions.day_plan` takes the run out of
    `plan.others` on every day but a planned run's (never by habit, never `Dose.run_day`), and on that day `plan.run`
    is the planned run (`runToday`); the morning text says "Long run: 10 mi, easy". An optional run is only due with
    `race.optional`. The plan's "Sunday off" and gym-session counts are SHOWN (a week's note, "Gym: 3 of 5 sessions"),
    never applied: a rest day is still only the player's tap.
  - App: `race()`, `race_on()`, `race_status()` (cached), `set_race(plan)` (keeps the goal and the switch for a race
    of the same day), `remove_race()`, `set_race_goal(sec)`, `set_race_optional(on)`, `log_planned_run(date, m)`
    (`App.pending_run`: the run form opens on that day, never later than today, with the distance in; a line "From
    your plan", meta `planned_run_note`).
  - WATCH NUMBERS: `game/watch_stats.gd` (`WatchStats`, pure). STORED `saved.watch` = [{id, date, at, <field>: value}]
    one entry a day (kept by `App.parse_saved`, in `SaveMerge.RECORD_LISTS`), `FIELDS`: vo2, marathonSec, halfSec,
    restHr (the four always shown), hrv, tenKSec, fiveKSec, ltPace (stored s/km, typed per the player's unit), ltHr,
    endurance, hill, load. `read(id, text, du)` (a time typed with dots, "4.40" = 4:40:00; out of range = not read),
    `said`, `change`, `series`, `with_day` (an emptied box takes a number off the day). `App.watch()`,
    `set_watch(date, values)`, `remove_watch(id)`. A run's own `avgHr` and `cadence` are optional fields on the run
    session (the run form's FROM YOUR WATCH card, meta `watch_card`, boxes `watch_box` = hr | cadence). Nothing in the
    rules reads any of it (no XP, no trophy); parity is untouched.
  - Screens: `ui/screens/marathon_view.gd` (`MarathonView`): `card()` on the Hero tab under TODAY'S WORKOUT (section
    `marathon`: days to go, this week's runs each with a Log it key, the week's miles); `fill_plan` (sections `race`
    with the countdown, the goal time (`open_goal`, sheet `race_goal_sheet`), "Your runs say about..." and what the
    watch predicts; `race_week`; `race_numbers`; `race_chart` = `PlanBars` (ui/charts/plan_bars.gd: the long runs
    planned and done, phase bands, a tap says the week); a `race_phase` section a phase, the one going on open, the
    others behind Show; a week row opens `open_week(n)`; `race_guide`; `race_manage`: the optional runs' switch,
    Another plan (`open_import`: a name and a CSV file, FileDialog on the PC, the file chooser on the phone), Take it
    off (the runs stay in the log)); `fill_stats` (the running card, miles a week against the plan, the latest runs).
    `ui/screens/watch_view.gd` (`WatchView.fill`, `open_form(date)`: a box a number, the day stepped back and forth,
    a wrong number named in a toast and the sheet kept). Metas are listed in each file's head.
  - On the user's save (2026-12-18, backup "2026-12-18 before marathon plan (phone copy rev 240)"): their plan put in
    from their CSV with nine notes of the PDF's advice as `guide` (sent as rev 241); goal time left open, as the plan
    says; sessions, XP and trophies checked unchanged. Their file has a week 0 ("Before week 1": one long run).
  - `Missions.ahead` keeps a run of the race plan (`race: true` in `plan.others`) on its day whatever was run two days
    before (the `_too_soon` rule is for runs by habit): Monday's run after Saturday's long run was missing from Coming
    up on the user's own plan.
  - Tests: `tests/race_plan_test.gd` (a made-up "Lakeside Half"); walkthrough `tests/shots/marathon.gd` (year data,
    also --fingers; keys pressed by their signal, so it runs headless). splits.gd looks at Run -> Stats now.
  - THE RUN IN THE DAY, A RUN MOVED, BEST TIMES (2026-12-18, later; the user: "work on combining the running part into
    the logging step as well. Instead of telling me if it's pull, push, leg, or run day, still tell me what it is in the
    plan, but if I want to change what I'm doing that day, I want to be able to do that easily and have it update and not
    mess up the timing of things. Also, pull in my old running numbers as far as my best times... it says I've done 0
    runs, but for some reason it says I've also ran 4 miles").
    - A RUN MOVED: `race.moves` = {the day planned: the day it is run instead}, ALWAYS inside the run's own plan week, so
      no other week moves. `RacePlan.moved_week` / `weeks_now` put a week's runs on their new days (a moved run keeps
      `was`; `planned_day(r)`); `status` and `due_on` read the weeks that way, so the day's plan, Coming up, the morning
      text and every screen follow. `with_move(settings, was, to)` (a run already on that day swaps with it; `to` ==
      `was` = the move is gone; race day never moves; outside the week refused), `move_days(plan, was, today)` (here |
      planned | taken | free | past | race). `App.move_run(was, to)`; `App.set_race` keeps the moves of a race of the same
      day. A run row not done has a Move key (meta `race_move` = the day planned) -> `MarathonView.open_move(was)` (sheet
      `race_move_sheet`, chips `race_move_day` / `race_move_state`, "Back to ..." `race_move_back`); a moved row says
      "moved from Sat" (meta `race_run_was`). A run logged on another day WITHOUT a move still pairs as before.
    - THE DAY'S RUN WHERE THE DAY IS: `MarathonView.today_block()` (meta `run_today` = planned | open | next | clear):
      the rows of the runs planned today or still open this week (Log it, Move), else a line naming the week's next
      run with "Run it today" (meta `run_today_pull`: moves it to today), else "This week's runs are done". It is in the
      Hero tab's card, now titled TODAY (section id still `workout`; the band says "Pull day + run", meta `today_band`,
      `WorkoutCard.day_words`; the lifts' head reads "LIFTS · SUGGESTED" beside a run), and first on the Log tab:
      section `log_today` "TODAY IN YOUR PLAN" (`LogScreen._today_section`: the split's kinds and Rest, the lifting in
      a line with Start / Continue, `WorkoutCard.lift_line`, metas `log_lift_line` = off | prep | plan, `log_start`;
      then the run block). The Log tab's first page now rebuilds on `App.changed` (`LogScreen._on_app_changed`: it holds
      no half-filled form), so a kind, Rest or a move tapped there shows at once. The run form opened plainly (the
      Running key) on a day the plan still has a run offers it: "In your plan: Long run · 9 mi [Use 9 mi]" (meta
      `planned_run_offer`, `LogSessionForm.plan_offer`, `MarathonView.due_today`).
    - THE PLAN'S RUNS AND THE PLAYER'S OWN, APART: a run that pairs with no planned run (4 miles on a Monday of a week
      that plans only Saturday's 9) was in the miles and not in the runs: "0 runs, 4 miles". `week_status` has
      `extraRuns`, `runCount`, `longestM`; `status` has `runsAll`, `pairedM`, `extraM`, `extraRuns`, `runsLogged`. SO FAR
      reads "0/16 planned runs done", "0 of 147 planned mi" and a line "Since the plan began: 1 run, 4 mi in all. 1 of
      them is your own, not one of the plan's" (metas `race_runs_done`, `race_runs_all`, `race_all_runs`,
      `race_own_runs`); a week's miles line "0 of 9 mi planned this week · plus 4 mi of your own" (the bar is the
      plan's own miles; metas `race_week_miles`, `race_week_extra`).
    - YOUR BEST TIMES on Run -> Plan (section `run_bests`, `MarathonView.bests_section`): the best over each distance
      from EVERY run in the log, the ones before the plan too (`RunSplits.bests`; rows meta `best_row` = the distance's
      id, `best_from` log | old; a tap opens the run), the longest run, "40 runs in your log since Feb 24 · 174.8 mi · 35
      before the plan began" (meta `run_all_time`). "Add a time from before the app" (meta `old_best_add`) ->
      `open_old_best(id)`: a distance chip, a time ("2410" = 24:10; `RacePlan.parse_goal`), a word on when. STORED
      `settings.runBests` = {id: {sec, when, at}} (`RunSplits.old_bests`, `with_old_best`, `App.set_old_best`). Shown
      beside the log's best (it leads when faster, tagged BEFORE THE APP); NO rule, record card or estimate reads it.
    - No run listed twice on the Hero tab: the marathon card lists only the week's runs that are not rows of TODAY
      (`MarathonView.in_today_block`; sub-head ALSO THIS WEEK when both have some). A Coming up tile has a line "Run 9
      mi" for a run of the plan (meta `ahead_run`, `AheadView.race_run`; `size_words` no longer says "run" for it: the
      word was cut off at the tile's edge).
    - Published 2026-12-18 as build 20261218-164852-403ec9bc ("Dec 18, 16:48"); a finger tap on Move and on a day chip
      was tried in the phone build at phone size. Nothing in the user's save was changed for it. Also repaired:
      tests/shots/e2e.gd (stale since the slim-down: a newcomer's key is "Log a workout", and a reel's Continue is
      found by its exact word, since `ShotHelper.find_button` matches "Continue workout" on the Hero tab too).
    - Tests: race_plan_test (84); the marathon walkthrough (94 checks: the move sheet, Run it today, a swap, back; the
      Log tab's section, Rest tapped there; the plain run form's offer; the counts with a run of the player's own; best
      times and one from before the app).
- RUNS FROM STRAVA (2026-12-19, the user: "Make it so I can sync my Strava for automatic uploading, as well as taking all
  my previous runs (no walks or other workouts)"). The head comments of `game/strava_runs.gd` and `app/strava.gd` are the
  contract.
  - ONLY RUNS: `StravaRuns.is_run` (sport Run, TrailRun, VirtualRun; 200 m or more). A walk, a hike, a ride, weights stay
    on Strava. A run is an ordinary run session: id `strava_<activity id>` (the same on every device), `source`
    "strava", `stravaId` (a String), `date` = the LOCAL day, `createdAt` = the moment it began (so an old run is replayed
    in its place), `durationSec` = Strava's MOVING time, elevation, `avgHr`, `cadence` (steps a minute: Strava counts one
    foot), `title` only when the runner named it, `splits` from the activity's best efforts (by distance, RunSplits ids).
    A run ALREADY IN THE LOG is never doubled: `StravaRuns.plan(sessions, activities, gone, since)` pairs a Strava run
    with a logged run of the same day within `NEAR_M` 250 m / `NEAR_SHARE` 4%, and that session is only LINKED (it gets
    the id and what it LACKS: a time, climb, heart rate, cadence, splits; nothing typed changes). A Strava run taken
    out of the log is remembered (`settings.stravaGone`, `App.delete_session`) and does not come back.
  - THE KEYS ARE THE PLAYER'S. Strava only lets an "API application" read activities; every runner makes their own at
    strava.com/settings/api (Client ID, Client Secret; "Authorization Callback Domain" = the app's host,
    `StravaSync.callback_domain()`). They are typed into the sheet and live in `strava.json` next to the save with the
    tokens: NEVER in the source, a build, the save, a backup or the sync (the test checks the save holds none of it).
    So each device connects for itself. Nothing but Strava is talked to, straight from the device (Strava answers pages:
    checked 2026-12-19 with made-up values, `access-control-allow-origin: *` on /oauth/token and /api/v3).
  - THE SIGN-IN: `StravaSync.sign_in()` opens Strava's own page; it comes back to the app's link with ?state&code.
    `web/tt.js` `ttStrava` {redirect(), begin(url, state), take()}: when THIS page began it (state in localStorage) the
    code is kept for the game (`_link_code`, `_finish_link`, signal `connected_now` -> main.gd opens the sheet); when it
    did not (it came back in Safari instead of the Home Screen app, or in the PC's browser for the PC game) the page
    shows the code to copy (`#tt-strava`) and it is pasted into the sheet (`finish(text)`: the code or the whole link).
    The link is cleaned at once. `begin` only ever goes to www.strava.com (or a stand-in on this machine).
  - WHAT HAPPENS: after the sign-in the whole list is read and shown as a count (`found`); the player's tap brings the
    runs in quietly (`take_found` -> `App.add_strava_runs`: the save copied to backups/save-<day>-before-strava-*, one
    `_commit`, no reel; a LootPop says runs, miles, hero levels, trophies) or "Only runs from today on" (`only_new`,
    cfg.history "new" + since). After that (`history` "all" / "new") a check 2.5 s after start, when the app comes
    back, and every `CHECK_SEC` 600: runs of the last `LOOK_BACK_DAYS` 14 not in the log come in BY THEMSELVES
    (cfg.auto, the sheet's switch): up to `REEL_MAX` 3 one by one with their details, each through
    `App.commit_sessions([s], title, true)` = its reel is HELD (`App.held_results`, `play_held`) and the Hero tab shows
    a notice "New run from Strava ... See it" (meta `strava_notice`); more than 3 quietly as a lot. Nothing is ever put
    in front of what the player is doing. `rescan()` reads every activity again (a run uploaded weeks late).
  - Best efforts need one request a run and Strava allows about 100 reads in 15 minutes, 1,000 a day: `_details` reads
    the old runs' in the background, newest first, `DETAIL_SHARE` 0.6 of the allowance (`StravaRuns.limits` from the
    answer's headers; a 429 pauses to the next quarter hour, cfg.paused), written with `App.patch_sessions(.., true)`
    (no rule reads splits: nothing is worked out again, no screen redrawn until all are in). One token renewal at a
    time (`_renewing`): a renewal makes the old refresh word worthless.
  - Screens: `ui/screens/strava_view.gd` (`StravaView`; metas in its head): `card()` on Run -> Stats (first) and in
    Settings (it follows `status_changed` by itself); `open()` the sheet: set-up steps with the domain to copy and
    the two boxes; Connect with Strava and "Came back with a code?"; once on: who, Sync now, the runs that wait
    (Bring in N / Only runs from today on), the switch, how many best times are read, Look through all my runs
    again, Disconnect (the runs stay; "forget my keys too"). A run's sheet has a STRAVA tag (meta `session_strava`).
    Run -> Stats shows YOUR BEST TIMES when there is no race plan.
  - Tests: `tests/strava_test.gd` (72: the pure part, then the whole flow against `tests/strava_stub.js`, a stand-in
    Strava the test starts with Node); walkthrough `tests/shots/strava.gd` (year data, also --fingers; starts the
    stub itself; keys pressed by their signal, so it runs headless). `App.strava.use_base(url, keep)` points it at a
    stand-in (kept across a page load only for one on this machine).
  - THE PHONE BUILD'S SIGN-IN was tried in a hidden Edge (`tests/strava_web.js`, its head says how; 18 checks): the
    page goes to the stand-in's sign-in page, comes back to the app's own link with the code, the link is cleaned,
    the keys typed before are still there after the page load, it signs in and opens the sheet by itself, the old
    runs come in, their best efforts are read (a request with the token in its header, from a browser), a run
    uploaded meanwhile comes in at the next start as a Hero notice, and a code that arrives where no sign-in
    began is shown to copy. The built-in browser could NOT do this while its pane was hidden or the screen asleep:
    a page there draws no frames, so the game's timers stand still and nothing reaches the browser's storage
    (keys "lost" on reload were that, not a bug). Published 2026-12-19 as build 20261219-105517-f39ac013.
  - NOT tried against the real Strava or on an iPhone: the user has to make their keys first. Whether an iPhone's
    Home Screen app comes back into itself from Strava's page (then it connects by itself) or lands in a browser
    sheet (then the code is copied and pasted) is not known; both ways are built.
- A CALMER WORKSHOP (2026-12-18, the user: "It still looks a bit weird. I like the pixel look but something seems off
  and weird compared to normal gym apps. Think about that and make improvements, AND go through a big list of
  improvements"). What was off, as I read it: a busy brick wall behind everything, boxes in boxes each with a
  near-black outline and a shadow, 14 px of wooden frame round every card, a red block at the end of every set row,
  9 to 11 px captions, words cut off, the same job in different colours, sets not read as a table, and on the phone
  pixel-art pixels of uneven size. The look itself (wood, parchment, solid keys, vivid colour coding) is KEPT: the
  user likes it. Do not answer "looks off" by washing colours out.
  - The wall (`PixBox.planks`): long quiet boards, a faint seam, a little grain; no board ends, no nails.
  - The frame: `Pal.MATERIALS.wood` is four rings (8 px; it was seven, 14), its LAST ring the inner line
    (`Card._wood_rings`); `Card.FRAME` 8, `Card.INNER` 6 (room between the frame and what is in the window: it was 2);
    sheets `Sheet.PAD_H` / `PAD_V` 15. Content is a few px wider and has air round it.
  - Rims: a row's slip `b08c5c` (was `7a5230`), a card inside a window `8c6840` (was near black), its faint base
    lighter; a paper tile on the dark page keeps the dark rim (`MATERIALS.card_tile`).
  - Text: `Kit.MIN_TEXT` 12: `Kit.label` (so clip, para, tag words...) never draws smaller. A caption that was sized
    for 10 or 11 px may need shorter words (the Log card's "LAST · TUE", `LogLiftEditor._short_day`; "Tap a number
    when done").
  - Set rows: the cross at the end of a set row is a TAN key with a red cross (`LogWidgets.quiet_icon(..., soft =
    true)`, meta `cross_soft`; the Log tab's and the prep sheet's); taking out a whole exercise stays red. Over the
    rows `SetCaptions` (ui/widgets/set_captions.gd, meta `set_captions` = "SET|REPS|LB"): each name centred over the
    control it names in the first open row ("LB EACH" for a dumbbell pair, "SEC", "BAND"); always one line tall. Not
    on a superset's rounds card.
  - One colour a job: the prep sheet's "+ Set" is green as in the Log tab; the Log tab's Reading key is cream like
    Body check-in beside it.
  - The Hero tab: once EVERY lift of the day is done (two or more) its rows fold into one line "All 6 lifts done"
    with a Show key (`WorkoutCard._all_done_row`, metas `workout_all_done`, `workout_show_done`; `shown_on` keeps them
    open for the day; `WorkoutCard.fold_done` is switched OFF by the walkthrough runner, which reads the done rows).
  - The prep sheet's intro is two short lines (it was five).
  - Coming up: a habit that went quiet is not looked ahead to (`Missions._stale`: not done for `STALE_DAYS` 14 and
    more than three of its usual gaps, by the real log), and after its first day in the look-ahead an activity by
    habit only comes again on a weekday it was really done on (score 1.5). "climb" stood on every coming day.
  - EVEN PIXELS on the phone (`web/tt.js`): the game is 440 units wide and a phone narrower (402 points x 3 = 1206
    px = 2.74 px a unit), so the engine drew one art pixel 2 px wide here and 3 there. Now the engine is told a
    pixel ratio of k x 440 / the page's width (`drawnDpr`, a getter on window.devicePixelRatio: 3.28 on that
    phone), so its canvas is 1320 px wide, exactly 3 px a unit, and the browser fits it to the screen. Upright touch
    screens narrower than 440 only. `ttApp.even`, `ttApp.drawn()`, `ttApp.setEven`; Settings -> Phone app "Even
    pixels" (meta `even_row`; localStorage `tt_even` "0" = off). About 20% more pixels drawn. NOT seen on an iPhone:
    if the picture looks soft or scrolling is slower, that switch is the first thing to try.
  - Published 2026-12-18 as build 20261218-201258-6facaccf ("Dec 18, 20:12"). Checked: every unit suite touched, 30
    walkthrough runs at both sizes, and in the phone build at 402 x 874 the canvas is a whole 440 x k wide and a
    finger tap still lands on its key. The games walkthrough now starts with an empty today (it failed on the demo
    player's lift days, Mondays and Fridays).
  - STILL OPEN: the mock-up the user picked on 2026-11-27 used the Jersey pixel font for its words and the game
    never got it (Godot's own smooth font beside pixel captions). Downloading a font needs their yes; asked
    2026-12-18.
- MINI GAMES: THE PUSH-UP SCOREBOARD (2026-12-06, the user: "I want to add a mini game section... a push-up challenge for a
  football game I want to watch. Every point scored by a team, I will do that many push-ups up to the score that they have
  at that moment... adding up throughout the entire game for both teams... put in the date and who's playing... something
  I can set up for different games"). `game/score_game.gd` (`ScoreGame`, pure; its head comment is the contract).
  - STORED: `saved.games` = [{id, kind "pushups", date, away / home {name, abbr, color}, scores [{id, team "away" |
    "home", pts, done, joined?}], ended, at}] (kept by `App.parse_saved`, in `SaveMerge.RECORD_LISTS`). A score's
    push-ups are NOT stored: `sets(g)` = the scoring team's score once it went in, so taking a score out puts every later
    count right. `TEAMS` = the 32 NFL teams [abbr, nickname, city, colour] (`suggest`, `team_of`: a typed name that is
    not one keeps its words and gets a colour of `OTHER_COLORS` by its letters).
  - Keys +7 TD, +3 FG, +6 TD, +8 TD, +2, +1 (`KEYS`). A +1 / +2 right after the same team's TD +6 that is still to do
    JOINS it (one set of 7 / 8: the extra point or the two-point try); any other time it is a score of its own.
  - THE PUSH-UPS ARE A WORKOUT (2026-12-15, asked "should they count as a workout?", the user: "They can count as a
    workout"). A game's ticked sets are ONE lift session (`ScoreGame.sync_game`, called by `App._game_changed` after every
    tick, untick, score or score taken out): id `ScoreGame.session_id` "game_<game id>" (the same on every device),
    `source` "game", `game` = its id, one exercise "Push-up" with a set a ticked score in the order scored (weight 0),
    on the game's day, notes "Push-up scoreboard: Jaguars @ Bears", no gear bonus. No set ticked: no session. It pays
    XP, levels, records, streaks and weekly sets as any workout; the Games page's "+N XP" is its `ScoreGame.session_xp`
    and a tick floats `App.game_tick_xp`; a line under the bar links to its sheet (meta `game_workout`). Taking a game
    off the list leaves its workout. NOT for the plan: `Missions.training_of(sessions)` drops game sessions at the
    top of day_plan, ahead, day_kind, combo, done_kinds, lift_done, new_by, picks, pt_today (so a football Sunday is
    never a push day of the split, never copied by PrepGuess, never ticks a planned push-up); `Dose.is_hard` is false
    for one (a rest day stays one), `App.lift_today()` and `WorkoutCard._done_today` skip it.
    Before that a ticked set paid `XP_PER_PUSHUP` 3 a push-up as a claim (questId "game:<game id>:<score id>").
    `ScoreGame.migrate` (in `App.parse_saved`) turns a game with such claims into its workout once (createdAt = its
    first claim's time) and drops the claims; reading a save without them never puts a workout back. On a copy of the
    user's log: the Dec 6 game became a workout of 7 sets (323 XP of its own, the claims had paid 288; hero +185).
  - App: `games()`, `add_game(date, away_typed, home_typed)`, `game_score(id, team, pts)`, `game_set_done(id, sid, done)`
    (returns the XP), `game_remove_score`, `game_end(id, ended)`, `remove_game` (the XP stays), `game_on()` (the
    scoreboard's game: `game_open`, else `ScoreGame.current`: today's not over, else today's final, else the next to
    come, else the newest played), `open_game(id)`.
  - Screens: Adventure -> Games (fourth sub-tab, `AdventureScreen`; `ui/screens/games_view.gd`, `GamesView.page`): the
    SCOREBOARD (metas in the file's head comment: team plates in their colours with the score big, each team's keys in
    its colour with anchor_id "game_key:<team>:<pts>", "N PUSH-UPS" rising from the key, DO NOW with Done (one height),
    the push-ups done with a bar and the XP paid, every set newest first (a tap ticks, a cross takes the score out with
    taps ignored for QUIET_MS), End game / Back on (FINAL keeps the board, no keys) and Delete); YOUR GAMES (New game,
    a row a game, lifetime). The new-game sheet: the day (< >), the two teams typed with NFL chips under each (a row of
    one height; the team the words say is lit). The Hero tab's notices: "Game day: Bills @ Chiefs" with the push-ups to
    do (meta `game_notice`), for today's games not over. Icon `football`.
  - Tests: `tests/score_game_test.gd`; walkthrough `tests/shots/games.gd` (year data, also --fingers).
- Overnight 2026-11-28/29: helper workflows ran into the 5-hour limit and took the weekly allowance from 51% to 97% while
  building little. Do not start agent fan-outs for this user unless they ask for one in so many words.
- A `*_local*` file is never in a build (2026-11-28: the owner's one-off book repair, app/fixes_local.gd, had been
  shipping in the public pack and would have given a newcomer their eight books): `export_presets.cfg` leaves
  `*_local*` out and `build_web.check_pack` stops a build whose pack holds one. `App._local_fixes` finds no file and
  does nothing.
- The player's units where the rules write kg and km (2026-11-23, after I pointed out that the record
  cards said kg to a player who logs in lb: "Yeah always lbs"). `game/units.gd` (`Units`, pure).
  - The ported rules count in kg and km and their TEXTS say so: the results reel's record cards
    ("104.3 kg (was 102 kg)", "Longest run! 21.1 km", "Fastest pace (5 km+)!"), the XP labels ("12,340
    kg volume", "5.2 km", "80 m climbed"), the trophies ("Lift 100 kg in a set."), what unlocks gear and
    companions ("Run 100 km lifetime"). Those texts are NOT changed (parity compares them); the SCREENS
    show them through `Units`, by `settings.weightUnit` and `settings.distanceUnit` each on its own. A
    kg and km player sees everything as before.
  - `Units.text(s, settings)`: a text of the rules with its kg, km, km/h, "m:ss /km" and metres of
    elevation ("N m of elevation", "N m climbed") in the player's units. Numbers are as exact as a
    threshold needs ("Ride 62.14 mi in one go.", "Lift 132.3 lb in a set.", "Lift 2,204,623 lb
    lifetime."), but a race on foot is said in the miles it is written as ("Run 13.1 mi in one go.":
    `RACE_MILES`, see the next block); a text that says "exactly" (the on-the-nose trophies) is left
    alone; "Ride 160 km (100
    miles)" reads "Ride 100 mi" (`WHOLE`). Used for a trophy's words (the cabinet's tile and sheet, meta
    `trophy_desc`; the reel's trophy card), `Items.unlock_hint`, a companion's hint, flavour lines, the
    Almost there rows (`goal.sub`), the reel's XP tooltip.
  - `Units.records(events, before.prs, state.prs, settings)` (in `App.commit_sessions`, before
    `Sides.fix_estimates`): the reel's record cards written again FROM THE RECORDS, so 230 lb is not
    229.9 from a kg rounded to one decimal: a lift's weight and estimate, the heaviest hang, the
    longest run and ride, the fastest pace (its title too: "Fastest pace (3.1 mi+)!") and ride. Cards
    are found by the rules' own titles. `Sides.fix_estimates` writes its one-side card in the unit too.
  - `Units.xp_label(session, label, settings)`: a session's XP chips (`SessionView`) from the
    session's own numbers (a lift's volume, a run's distance and climb, a vest walk's load).
  - A NEW text with a weight or a distance must be made with `Fmt.*` and the settings, never with a
    unit typed into the string; a text of the rules shown somewhere new goes through `Units.text`.
  - Tests: `tests/units_test.gd` (it also sweeps every trophy, gear hint and companion hint for a kg
    or km left over); walkthrough `tests/shots/units.gd` (year data).
- A race distance counts from the miles it is written as (2026-11-23, afternoon). With the trophies
  now reading in miles it showed that a run typed as 13.1 miles is 15 m short of the Half Marathon
  trophy's 21,097 m. Asked whether runs typed as 3.1, 6.2, 13.1 and 26.2 miles should earn the race
  trophies and gear, the user said "Yes". This IS a change to the ported rules, made on request.
  - `RunSplits.SHORT` (0.25%) and `RunSplits.counted(distance_m)`: a run up to SHORT under one of
    `RunSplits.DISTS` counts as that distance: 3.1 miles (4,989 m) is a 5K, 6.2 a 10K, 13.1 a half
    marathon, 26.2 a marathon; 3.0, 6.1, 13.0 and 26.1 miles are not; in kilometres 4.99 counts and
    4.98 does not. Any other value comes back as it went in (a whole number stays one). It is used
    by the getters of the trophies `run_5k`, `run_10k`, `run_half`, `run_marathon`, of the gear
    `race_bib`, `carbon_racers`, `marathon_medal`, and by the pace record in `Derive`
    (`bestPaceSecPerKm`, runs of a 5K or more: so a 3.1 mile run counts for it and for the
    `run_pace_*` trophies, at the pace it was really run). `prs.longestRunM` and every other record
    stay as typed. Everything is replayed from the log, so such runs already logged earn their
    trophies the next time the game works the hero out; nothing has to be entered again.
  - NOT changed: sums ("Marathon Month", lifetime kilometres), the secret "exactly 5.00 km" trophy,
    and every ride (a ride typed as 62.1 miles is still short of the 100 km trophy; cycling is a side
    area and was not asked about).
  - `RunSplits.whole` has the same lower edge (SHORT under, NEAR past), so a run the run form calls
    a half marathon is one that earns the trophy. Before, 13.0 and 26.1 miles were "a half" and "a
    marathon" for the best times.
  - Words: `Units.RACE_MILES` says those four distances as 3.1 / 6.2 / 13.1 / 26.2 mi, only in a text
    about ONE run (`Units._one_run`: "in one go", "km+", the marathon medal's line; never a ride, a
    month or a lifetime, which stay exact: "26.22 mi"). units_test checks that every race trophy and
    piece of race gear is earned by the miles its words say and not by a tenth of a mile less.
  - Parity still passes: no fixture has a run in those few metres. Tests: run_splits_test (the rules
    through `Derive.derive`), units_test; walkthrough units.
- "From today's plan" in the Log tab's lift form, and exercises moved up and down (2026-11-23, late
  afternoon). The user, in the middle of a workout: "it's annoying to have to click on it, press add
  to workout, then go back to hero page, then repeat. When going to log, have it maybe have an area
  that says 'from suggested workouts' based on the goals and volume we have planned and easily be
  able to add/remove from workout as I go", then "Add a way to bump exercises up and down in order
  too, helps to decrease scrolling while super setting".
  - `Missions.picks(plan, sessions, today)` (pure): the day's plan as rows in the Today card's order:
    what the focus adds ("extra"), the likely lifts ("lift"; a PT lift of the plan is "pt"), the
    movement to try ("new", its `alts` as ways), then PT still needed that has no row. A row: {kind,
    name (the way it was done last), move, variation, new, pt, part, last, sides, why, ways [{name,
    word, new}], done (the lift it was done as today, any way: `lift_done` / `new_by`), lift (the
    plan's lift; null for "new" and a bare PT row)}. `Missions.way_label` words a way.
  - `ui/screens/log_plan_card.gd` (`LogPlanCard.build(editor)`, meta `plan_card`): under the workout's
    exercise cards and above "Add exercise"; first of all (before "Repeat a workout") while the
    workout is empty. Only for a workout dated today: a new one, or today's saved one opened again
    (then the session in the form is left out of what counts as done). Header: the day's label, rows
    seen to / rows (meta `plan_count`), Hide / Show (`LogPlanCard.folded`, static; meta `plan_fold`).
    A row is one wide key (`LogWidgets.key`; meta `plan_pick` = the lift, `plan_state` = add / in /
    done): a box (plus, tick), the movement and its variation in a squeeze row, a tag (FOR CHEST, NEW,
    PT) and what to aim for on a line of its own (`TodayView.aim_words`, which the Today card's rows
    use too). Under it the other ways as chips (meta `plan_way`), each a key of its own.
  - `LogLiftEditor.plan_toggle(name)`: not in the workout -> added with last time's sets, `planned:
    true` (Finish asks "Done as shown?" about the ones never touched, as after Start workout); in it
    and still planned -> taken out; in it with the player's own numbers -> a toast, it stays (its
    card has the cross).
  - Up and down: every exercise card has two keys in its foot row, after "+ Set" and the bump chips
    (`_move_key`; metas `move_key` = up / down, `move_of` = its place; only with two exercises or
    more; the first one's up and the last one's down are there, switched off). NOT at the row's right
    end: that is under the column of the set rows' crosses, and the foot row slides there when the
    last set is taken off. `move_exercise(i, d)` swaps the exercise with its neighbour: its sets,
    `planned`, the records already celebrated (`_pr_done`) and the typing cursor go along.
  - Nothing moves under the finger. A plan key's unseen Button text ("Plan: <lift>"), a way chip's
    word and a move key's tooltip ("Move <lift> up") are the same in every state and name the LIFT,
    so `UiScreen` finds the key of the same lift again after the rebuild and keeps it where it was:
    the cards above come and go, a moved card takes the view with it, and a second tap on its up key
    moves the same exercise again. A new key here must keep to that: never change a key's text with
    its state, never name it by its place.
  - Where the page cannot follow (a card moved to the top with the page at its top, a lift taken back
    with little above it, a picker key that is gone once tapped) the key cannot stay, and the next
    tap would land on whatever slid there: a stepper, another card's key. `UiScreen.guard_shifts`
    (on for `LogScreen` only): after a rebuild that could not keep the pressed control in place
    (`_anchor_moved`), left presses are dropped for `QUIET_MS` 350 (`UiScreen.quiet_until`, read in
    `_input`). A walkthrough that makes real clicks on the Log tab waits that long after a tap that
    shifts the page (`tap` in picks.gd).
  - On the Log tab's FIRST screen too (the same evening; the user, looking for it there after the
    publish: "shouldn't it pop up as suggested like I asked earlier when going to log a workout?").
    `LogPlanCard.picker()` (meta `plan_picker`, count meta `plan_left`), between Reading and
    Miscellaneous, lists the rows still to do today (the done ones are left out; a lift the kept
    draft already holds is ticked). A row's key or a way's chip is `_open_with(lift)`:
    `App.pending_workout = [lift]` and `App.open_log("lift")`, so the lift form opens (the kept
    workout, else a new one) with that lift in it, planned. `LogLiftEditor.build` now marks a
    never-done lift that comes from `pending_workout` planned too. Both cards are filled by one
    builder (`_fill`, `_row(ctx, r, here)`; `ctx` = {wu, sessions, last, tap}).
  - Also fixed: `App.set_pt` / `set_pt_goal` clear the cached plan, missions and look-ahead (a lift
    marked PT kept its old row on the Today card until something else changed).
  - With the plan card the lift form is long enough to scroll even with one exercise: the touch
    walkthrough waits for its drag's glide to end before it holds a stepper.
  - Tests: missions_test and dose_test (`picks`); walkthrough `tests/shots/picks.gd` (year data, also
    `--fingers`): add, take back, the other way, a touched lift stays, every key under the pointer on
    every frame, up and down, the guarded second tap, fold, done after saving, no card on another
    day. long_names snaps the card with long names.
  - Held back while it was built: the user was in the middle of a workout ("Don't push anything to
    phone yet... don't wanna mess with refreshing the app"). Published and pushed that evening on
    their word ("go ahead and publish all the unpublished changes"), as build 20261123-170924-4f7936e5.
- How a new exercise's name will be filed, said as it is typed (2026-11-23, evening). The user: "If I
  want to add new exercises, how do I add the variations? Like I don't just type in 'March - banded'
  right because it takes that as the full name and not the exercise plus the variation modifier?" It
  does not: `App.absorb_pt` files a name typed in the Log tab through `LiftNames.resolve` when the
  workout is saved ("March - banded" -> "March - Band": the dash splits movement and variation;
  equipment and place words need no dash, so "banded march" is the same lift; other words without a
  dash are the movement: "High Knee March"). But nothing said so until after the save.
  - `LogLiftEditor.filed_as(typed)` (the same steps as `absorb_pt`: `Pt.untag`, a lift of the log
    keeps its name, else `LiftNames.resolve(n, App.lift_names())`; null for an empty name, a lift of
    the log, and a session from the phone note, whose names are not filed), `filed_words`,
    `filed_tip` (a movement of the player's own typed without a variation: "A variation goes after a
    dash: <Movement> - banded").
  - Under an exercise's name (`_refresh_filed(i)`, slot `_filed[i]`, metas `filed_as` = the name it
    will have, `filed_tip`): "SAVED AS", the movement, the variation as a tag, a PT tag. Only for a
    name that is new to the log; it follows the name as it is typed (`_on_name_typed`).
  - Under the search box (`_no_match`, now a label that wraps; meta `filed_as`): "New exercise: tap
    Add. It is saved as March, variation Band." when no key matches what is typed.
  - `LiftNames.resolve` takes 1 to 5 ms on the PC and now runs on each keystroke of a new name.
  - Walkthrough: `tests/shots/filed.gd` (year data, also `--fingers`): what the line says is what the
    saved workout holds.
  - Also that evening: `LogSessionForm._set_date` rebuilds the lift form when the date leaves or
    reaches today, so "From today's plan" goes (or comes back) at once. It used to stay until the
    next tap and vanish under the finger.
- "New version ready" in the phone app (2026-11-23, late evening). After a publish the user did not
  see the change, then: "its up there now, i must not have updated it correctly before". The service
  worker fetches a new build in the background and the page on screen stays the old one until the
  app is started again, and nothing said so.
  - `web/tt.js`: `window.ttUpdate` = {can, ready(), check(), restart()}. `ready()` turns true when a
    worker takes over from another one (`controllerchange` with a controller there before: the first
    worker ever is not an update). The page also asks the site for a newer worker when the app comes
    back to the front, at most every 10 minutes (a Home Screen app can stay open for days, and the
    browser itself only asks when a page is loaded). `restart()` reloads after 900 ms (the last save
    is still on its way into the browser's storage). Nothing restarts by itself.
  - `app/web_update.gd` (`WebUpdate`: `can`, `ready`, `check`, `restart`; `pretend` = "idle" | "ready"
    for a walkthrough on the PC). `main.gd` asks every 4 s on the web (`_ask_update`): once it is
    ready, one toast and `App.changed`, so the Hero tab shows `PhoneAppCard.update_card()` (meta
    `update_card`, key meta `update_restart`) above the backup card, and Settings -> Phone app its
    row (`PhoneAppCard.update_row()`, metas `update_row`, `update_key` = restart | check: "Check now"
    while there is nothing newer).
  - Tried for real 2026-11-23 in a hidden Edge on the PC (the built-in browser cannot register a
    service worker; `msedge --headless=new --remote-debugging-port` with a scratch profile, driven
    by a Node script over the DevTools port, the build folder served on http://localhost): build A
    open and kept by its worker, build B made, `check()`, B fetched, `ready()` true while the page
    still shows A, `restart()` loads B, the old build's files gone a moment after the switch. In
    the built-in browser with `ttUpdate.ready` stubbed: the toast, the Hero card, and Restart
    loading the page again. Such a hidden Edge leaves helper processes behind: stop every
    `msedge.exe` whose command line holds the scratch profile folder, and only those. NOT tried on
    an iPhone (Safari's worker).
  - The build a phone is on when this is published has no notice yet: that one update still needs
    the app closed and opened again (twice at worst).
  - Walkthrough: `tests/shots/update.gd` (year data, also `--fingers`).
- Softer clicks, and a tick in the hand with every tap (2026-11-23, night). The user: "work on the
  sound effect of clicks. The sound is really jarring, make it more satisfying/clicky/bubbly. I like
  the Stardew Valley sound effects when harvesting... Also can you add some haptic feeling during a
  click or not on iPhone".
  - What grated: every key played `tick` as it went down (`Kit.juice`), a bare 880 Hz SQUARE wave. At
    22,050 samples a second a square's overtones fold back, and a fifth of its energy sat above
    2.5 kHz. And a key's own tick and the sound its handler asked for played on top of each other.
  - `Sfx.CLICKS` (app/sfx.gd): `tick` (a key going down), `tap` (opening, moving on), `pop`
    (something added: a set, an exercise, a lift from the plan), `unpop` (taken away again). All
    sine: a soft pop whose pitch glides up (a bubble) or down, with a quiet octave over it for the
    click. Nothing above 2.5 kHz. A note of `_render` can now glide (`{"to", "glide", "attack"}`,
    the phase added up sample by sample). Each click is played a little higher or lower than the
    last (`CLICK_DRIFT`); `Sfx.step(dir)` (a stepper) is higher for plus than for minus.
  - One click a frame: `_click_sound` only notes what was asked for, `_process` plays the LAST one
    (so a key's tick and its handler's `pop` are one sound, the handler's). A new click sound goes
    in `CLICKS`; do not use square or sawtooth for anything heard at every tap.
  - The fanfares (xp, claim, level up, record, drops...) are as they were: square and triangle
    notes. Not asked about.
  - Haptics: `Sfx.click()` (a key going down: `Kit.juice`, a `Card`) and `Sfx.step` also ask for
    `buzz(1)`. `Sfx.buzz` asks AT ONCE, never a frame later: an iPhone only ticks from inside the
    finger's own event (web/tt.js clicks a hidden `<input type="checkbox" switch>`, which ticks on
    iOS 17.4 and later; Android: `navigator.vibrate`), and a tap's click is made inside the lift
    (TouchScroll). Buzzes `BUZZ_GAP_MS` (90) apart or less are one: a tap is one tick, and a longer
    buzz right after it only adds what is missing (`ttApp.buzz(n, felt)`). Settings -> Phone app:
    "Taps you can feel" (`settings.haptics`, as before).
  - Checked 2026-11-23 in a phone-size browser with made-up touches and `ttApp.buzz` wrapped: a key,
    a stepper and "+ Set" each ask for exactly one tick, from inside the touchend; a tap on empty
    space asks for none; Finish asks for 1 then 2 (one more, 110 ms later). `window.ttEval` runs
    its GDScript at once, inside the JS call: that is how to tell what happens inside an event.
    Whether the iPhone really ticks can only be felt on one: NOT felt by anyone yet. The second
    tick of a longer buzz comes from a timer, outside the event, and may not tick at all there.
  - The sounds were measured, not heard: `tests/sfx_test.gd` renders them and checks they are sine,
    quiet, short, start at once and have nothing above 2.5 kHz, that a pop rises and an unpop falls,
    and that a frame plays one click (the last asked for). A before / after WAV made from the same
    renderings was sent to the user for a listen.
- One exercise under two names, and where a muscle's sets come from (2026-11-23, night). The user,
  with a screenshot of Coming up (a push day: "Shoulders +9 -> 30.5/8", a Tricep Pushdown row AND a
  Tricep Extension - Cable row): "Why is shoulders so high? Is it just from secondary movements.
  Also, Tricep extension and push down are the same thing but both are listed in same workout."
  - `Missions.SAME_MOVES` and `Missions.move_of(lift)`: two entries of the lift library that are one
    exercise in the gym are PLANNED as one movement. A Tricep Extension whose variation holds
    "cable", "rope" or "bar" (and not "overhead", "lying", "incline") is a Tricep Pushdown. Every
    place the plan asks which movement a lift is goes through `move_of` (`likely_lifts`' groups,
    `options_for`, `stands_in` / `same_of`, `done_of`, `new_by`, `lift_done`, the missions), so the
    day lists it once (named as it was done last, the other name among its ways), either name ticks
    the row, and it is one row in `Dose.sources`. Nothing in the log is renamed: history and
    records stay per name, and Journey -> Lifts still shows two movements (the user can join them
    with "Rename or move this lift"). Another such pair is one more row in `SAME_MOVES`.
  - The shoulder number was real, not a slip of the count: on a copy of the PC's log, the week had
    lateral raises and an overhead press on each push day (three push days inside the seven days)
    plus face pulls, about two thirds of the sets; the rest were half sets from flyes and presses
    (front of the shoulder) and rows (rear). Half sets are not counted twice for a lift's own
    muscle (`Dose.add_lift`).
  - `Dose.sources(sessions, marks, today)`: {part: [{move, direct, half}]}, the most first; it adds
    up to `Dose.window`. The Weekly sets sheet (`DoseView.open`) lists them under every muscle:
    "Direct: Lateral Raise 9, Overhead Press 6" and "Half sets from: Chest Fly 4.5, Bent Over Row 3"
    (metas `dose_direct`, `dose_half`).
  - Coming up: a day's tags say the week against its WHOLE range ("Shoulders +9 -> 30.5/8-16"; the
    least alone read like thirty of eight) and end in a "What counts?" key (meta `ahead_why`) that
    opens the Weekly sets sheet.
  - NOT done, and asked of the user: the plan does not drop or mark as optional a lift whose muscle
    is already past its weekly most. Usual lifts are planned whatever the week holds; only the
    focus's extra lifts look at the range.
  - Tests: missions_test (`move_of`, a day planned once, either name ticks it), dose_test
    (`sources`); walkthroughs focus and ahead.
- The weekly sets count the shoulders as three, and the plan follows where a lift is done (2026-11-23,
  night). The user, with the Weekly sets sheet (back 28.5, shoulders 23, biceps 19, chest 7.5): "the
  only real lateral delts I do are lateral raises so the number just is so high... more specific for
  shoulders like posterior anterior lateral... Should I shift 1 shoulder activity to my pull day to
  open space for another chest/Tricep on push day?"
  - `Dose.PARTS` (this count only): chest, back, front_delts, side_delts, rear_delts, traps, biceps,
    triceps, forearms, core and the legs. `Dose.main_part(lift)`: the body part (`Dosage.part`), a
    shoulder lift as its head (`HEADS` by movement, else `head_of` by its words: rear / front, else
    side), a shrug as traps (`TRAPS_MOVES`). `Dose.also_of(lift)`: {part: share} from the library's
    "also works" (`Dose.ALSO_WORDS`, the most precise words first), half a set each unless `TOUCH`
    says otherwise (a fly gives the front delts a quarter; an overhead press also gives the side
    delts a half; a rear delt fly the back a quarter), never the main muscle. `add_lift` uses both.
  - Targets ("upper" and "balanced"): side delts [8, 16, build], rear delts [6, 16, build], front
    delts [0, 12, keep] (every press works them), traps [0, 12, keep]. `Dose.NOTES` puts a line under
    each in the Weekly sets sheet. `Dose.KIND_PARTS` (push: chest, front and side delts, triceps;
    pull: back, rear delts, traps, biceps), `Dose.AREA`, `Dose.NAMES`. `parts_today(kind, group,
    lifts, marks)` also takes the main muscle of every strength lift planned.
  - The plan's body parts, the muscle map (Recovery) and the training summary (Dosage) still say
    "shoulders". The half-set rule itself stays: it is how volume is usually counted (a row trains
    the biceps about half as much as a curl), so the biceps' "from other lifts" is real.
  - `Missions.done_kinds(sessions, today, marks)`: a movement whose last 3 times were on days of one
    kind (kind_of_day with pull, push, legs) at least twice, while days of its own kind were lifted
    without it meanwhile, is planned on that kind of day (`likely_lifts`, and the focus's
    `more_options`). Lateral raises moved to the pull day go there after two pull days; a full-body
    day (a "leg" day by its majority) moves nothing; done on push days again, they go back.
  - On a copy of the PC's log (Nov 15-21): side delts 10.5, rear 5, front 5.3, traps 1, where one
    "shoulders" number had been about 21.
  - The Today card's row (`DoseView.row`) shows the muscles being built first; a muscle with least 0
    (front delts, traps) only when there is room, and is read against its most ("3 -> 9.5").
  - Tests: dose_test (heads, `also_of`, `done_kinds`), missions_test, ahead_test; the walkthroughs
    were held while the user played a game on the PC and run once they were off it.
- Books: a shelf of finished books and a bookmark that does the page math (2026-11-23, night). The
  user: "create a bookshelf with my finished books. And to not have to figure out the number of pages
  each day, just putting the page number I finished on when I do read and have the app do the math."
  - `game/books.gd` (`Books`, pure). STORED: `saved.books` = [{id, title, author, series, num, pages
    (its length, 0 unknown), status "reading" | "finished", finished (day or ""), page (the bookmark),
    log {day: [from, to]}, at}] (kept by `App.parse_saved`, in `SaveMerge.RECORD_LISTS`). Nothing in
    the rules reads it.
  - The page math: `Books.set_page(book, page, day)`: a day's pages of a book are `to - from`, `from`
    being the bookmark as the day began (`start_of`); typing again the same day replaces the day's
    end (a correction corrects, `delta` can be negative); the next day starts where the last ended.
    `App.set_book_page(id, page)` puts the `delta` into today's reading (`set_reading`), so XP, the
    level and the streak work as for any pages; pages typed by hand (+N) stay beside it.
  - Books added as finished (read before the game) add NO pages to the log: the shelf only says them.
    A book started with a page ("reading, page 249") has that bookmark and nothing read yet today.
  - `Books.parse_list(text)`: books split by ";" or new lines (the phone's typing field is one line),
    `Title | Author | Series 1 | 541 pages | reading, page 249`; only the title is needed, finished
    unless it says reading or a page. `App.add_books` leaves out a book already there (title and
    author, any case). Also `set_book_finished`, `update_book` (the bookmark set there moves no
    pages), `remove_book` (its pages stay in the reading log).
  - Screens: `ui/screens/book_view.gd` (`BookView`). The Hero tab's reading card shows the book being
    read (`card_rows`, meta `book_row`: title, series tag, progress, "+51 pages today (from p. 249)",
    "Stopped on page [box] Save", metas `book_page_box`, `book_page_save`) IN PLACE of the +N keys;
    Done on the keyboard saves too. Its last page asks "Finished ...?" (`finish`: the shelf, a
    fanfare). The reading sheet: "Reading now" cards (meta `book_card`, "Finished it"), the bookshelf
    (meta `bookshelf`: `ReadingView.Shelf` now draws real spines, `Books.spine`: thicker for a longer
    book, a series keeps its colour; the titles under it, newest first, meta `shelf_book`, a tap opens
    the book's sheet `open_book`: title, author, series, length, bookmark, Finished / Reading it again,
    Remove), "Add a book" (meta `book_add`: title, author, length, on page; Start reading / Already
    read) with "Add several at once" (meta `book_paste`). The old shelf of "a book per 100 pages" is
    gone from the screen; `Reading.books` stays for its trophies.
  - The user never pasted their books, and with no book being read typed the page they stopped on as
    the day's pages. Repaired once by `app/fixes_local.gd` (LOCAL ONLY, never committed: it holds
    their books and that day's numbers; `sync_clone.py` skips every `*_local.*` file): the day's
    pages set right, their books added, the book being read given its bookmark and that day's log.
    `App._local_fixes` runs it at start in the web build only (`TINY_TITAN_FIX_TEST=1` on a scratch
    save), after the daily backup, once (`settings.fixes`). Test: `tests/fixes_local_test.gd` (local
    too). Built into 20261123-220030. Delete both files once the user confirms it is right.
  - Since then: with no book being read the reading card has "+ Add the book you're reading", and the
    day editor says its box is a count of pages, not a page number.
  - Tests: `tests/books_test.gd`; walkthrough `tests/shots/books.gd` (year data, also `--fingers`).
- Physical therapy is ONE goal, not single lifts of the plan (2026-11-24). The user: "Make it so individual
  PT exs don't go into the missions or plan for the day. There are individual ones and also a goal for
  doing 5+ etc, just keep that one."
  - `Missions.day_plan` leaves every PT lift out of `plan.lifts` (`PLAN_PT` is gone): no PT row among
    "PROBABLY TODAY", no box of its own, no line of its own in the morning message, none in Coming up's
    lift rows. What stays: `plan.pt` (the PT still needed this week) and everything made of it as a
    whole: the Today card's PT row and box, the daily "Physical therapy" mission (target = how many),
    the weekly "PT on target", the "PT:" line of the morning and evening messages and of Coming up.
  - Also out: the Log tab's "From today's plan" has no row per PT exercise (`Missions.picks`), and Start
    workout sends no PT (`TodayView.workout_names`). PT exercises are added from "Add exercise".
  - A rest day's plan therefore has no lifts at all; its PT row stays.
  - Tests: missions_test (one row, one box, one mission, the morning text); walkthroughs picks (a
    PT-marked lift has no key) and today (does every planned lift before the chest: a lift due by its
    gap shows up on some weekdays, which made it fail on a Tuesday).
  - THREE A DAY, NOT ALL (2026-11-24, "Make it so I'm not having to do every single PT exercise each
    day, aiming for 3+ per day"). `Missions.PT_A_DAY` 3; `pt_goal(plan)` = 3, or fewer when fewer are
    still needed this week (`plan.pt`, furthest behind first); `pt_today(plan, sessions, today)` = the
    PT lifts done today with sets, each once, ANY of the player's PT lifts (one already on target this
    week counts too); `pt_left` = the ones still needed and not done today. The daily mission's target
    is the goal ("Do 3 today, any of: ..."; the id is unchanged), the Today box and row tick at the goal
    (pips of the goal, "Any 2 of: ..."), the morning text says "PT: 3 of ...", the evening "PT: 1 more,
    any of ...", the look-ahead pretends only the goal's worth (the furthest behind). The weekly "PT on
    target" (every lift's days a week) is unchanged: with many PT lifts it may not be reachable at three
    a day; the per-lift goals are on the PT sheet.
  - COUNTED IN SETS (2026-11-25, "making it total sets instead of exercises. Sometimes I'll just do a set
    and want to make sure that doesn't get counted as much as if I did 3 sets of the same thing"; their
    PT is nearly always 3 sets an exercise). `Pt.SETS_A_DAY` 3: a day of a PT lift counts up to 3 of its
    real sets, so one set is a third of a day. The stored goal stays `perWeek` DAYS; the week's target is
    perWeek x 3 sets. `Pt.status` rows add `daySets`, `sets` (this week's credit), `setsGoal`,
    `weekShare` (7 shares 0..1: `WeekBars.Dots` part-fills a day); `left`, `state`, `weeks[].n` / `hit`
    and `Pt.summary` are in SETS; `thisWeek` (days) stays. `Pt.row_of(sessions, marks, lift, today)`.
    The day: `Missions.pt_goal` = min(9, the sets the PT lifts still need, at most 3 each), `pt_today` =
    today's sets per PT mark, each capped at 3 (two sessions of a day add up), `pt_left` = PT lifts under
    3 sets today. The mission "Do 9 sets today, up to 3 of each exercise: ...", the Today row "4 of 9
    sets" with "Up to 3 sets of each count. Any of: ...", morning "PT: 9 sets, up to 3 of each: ...",
    evening "PT: 5 more sets, any of ...". The PT sheet, the Hero's PT section, the lift page's PT card
    ("N of M sets this week", `PtView.aim_words`: "days · 3 sets a day"; the longer "days a week · 3 sets a day"
    was cut off beside its stepper, 2026-11-27) and the Logbook's PT
    bars all count sets.
- Resistance bands instead of a weight (2026-11-25, "can we add a way to add bands to exs, instead of
  weight for resistances"). `game/bands.gd` (`Bands`, pure): the ladder light to heavy yellow, orange,
  red, green, blue, black, purple, silver, gold (most therapy bands; a brand may differ), `DEFAULT`
  red, `level`, `name_of`, `words`, `color_of` (real-world swatches, consts), `text_color`, `step`,
  `is_band`, `top`, `of_name` (a colour in the variation), `says_band`. STORED on a set: `{reps,
  weightKg: 0.0, band: "<id>"}`: the rules see a bodyweight set (no XP or parity change). Carried like
  `holdSec` wherever sets are copied (LiftLibrary.stats, SessionView, the kept draft in
  `LogSessionForm._take_draft`). The phone note's "blue band" in a Weight cell still becomes part of
  the name (unchanged; the note is PC only).
  - The Log tab's exercise card (rebuilt 2026-11-25 for the PT key below): the name and the cross on
    their own line; under them a pick-one track `Kit.choice_track` of `LogLiftEditor.MODES` (Weight,
    BW, Band, Hold; meta `mode_key`; the Band key also `band_chip`), then L+R (switched off, not
    hidden, for a hold) and PT. Every key is always there, so none moves when one is tapped.
    `_mode_of(e)`, `_set_mode(i, m)` (the lit key tapped again goes back to Weight; `_toggle_bw` /
    `_toggle_timed` / `_toggle_band` call it). Draft `band: true`, set rows `band`; into Band every set
    gets this lift's last band, else the name's colour, else the band used last, else red. A new lift
    that `says_band` starts with a band. The set row: `BandPicker` (`ui/widgets/band_picker.gd`:
    lighter key, a fixed-width pill in the band's colour, heavier key; metas `band_of` "i:j",
    `band_key`) changes the band IN PLACE (`_on_band`), "+1 band" (meta `band_bump`), "+ Set" copies.
    Badges "+1 band" / "-1 band", "PR!" for a heavier band than ever.
  - `LiftHistory.describe_sets`: "3×15 · green band", "15, 15, 12 · red band". `LiftTrend`: `day().band`
    (level) / `bandId`, series "band", compare / pairs by band then reps, `records` "Heaviest band",
    `next_target` kind "band" (+1 rep to `BAND_HIGH_REPS` 20, then the next band at `BAND_DOWN_TO`
    12), `banded`, `main_value` / `best_row` with `in_band` (an older weightless day of the lift ranks
    below every band day); no ghost, plateau or strength-standard card for a band lift. The lift page:
    band words and pills, Progress metrics Band / Reps, Logbook blocks by band level, records tiles.
    The Beat it mission says "Past 20 reps a set the band is too light: the next band up".
  - Tests: `tests/bands_test.gd`; walkthrough `tests/shots/bands.gd` (year data, also `--fingers`).
- The PT key (2026-11-25, "a way to tick an exercise as PT while adding it, instead of having to go back
  and do it after logging"): on every exercise card, beside L+R (meta `pt_chip`). Lit when the lift is
  PT, or "(PT)" is typed in front of the name, or the key was tapped (draft `pt`, only once touched;
  `LogLiftEditor._pt_on`). A line says what saving will do (meta `pt_hint`, `_pt_words`).
  `session_exercises` passes `pt` true / false; `App.absorb_pt` marks the lift, or takes its mark off
  (off also drops a typed "(PT)"). Tests in bands_test and the bands walkthrough.
- The Hero tab's look (2026-11-24). The user: "Visuals are getting clunky with everything we've added... Things kinda
  blend together and are hard to look at and get a clear idea of each section and thing within them". Three design reviews,
  a mock-up the user approved ("Looks good. Can add all, plus take out the how am I feeling question"). Nothing removed but
  the Feeling row; no rule or number changed.
  - Shared pieces (ui/kit.gd, top comment; ui/widgets/card.gd): `Kit.section(id, title, icon, color, right, tap, sep, pad)`
    = one Card with a band across its top (`Pal.band(color)`, the title in pixel letters, `right` at its end: a count, a
    link, a key) and a frame in that colour; `Card.with_head` makes `add()` fill the body; meta `section` = id (pixel
    letters are not Label text: tests find a section by this meta). `Kit.row(tap, stripe, tint, pad, sep, amount)` /
    `Card.flat`: a row INSIDE a section is a flat `Pal.slot()` fill with a 4 px stripe down its left edge, never a raised
    card in a card. `Kit.sub_head` (a group inside a section), `Kit.choice` + `Kit.choice_track` (pick one: a sunken track,
    the picked key raised, both the same height), `Kit.option_chip` (an OR alternative: outlined, neutral, blue = never
    done), `Kit.tick_box` (every done box: an empty well, solid green with a tick), `Kit.pips`, `Kit.notice` (the slim rows
    above Today). `Bar.extra` (faded: today's plan after what is done) and `Bar.mark` (a target line). `Kit.link(..., color)`.
  - The colour rule (top of ui/pal.gd): gold is a reward or THE main action (XP, coins, the level, the chest, Claim, Start
    workout), never a target or a frame for everything (aims are white now); a section's colour is what it is about or the
    tab it leads to; GOOD = done, ACCENT2 = a warning, DANGER = stuck.
  - The page (`HomeScreen`, `SECTION_GAP` 22 between sections, 6 to 8 inside them): top bar; notices (phone note, new
    version, backup, recap); TODAY (`TodayView.card`: the date and why, the split track with Rest, the body row = muscle tile
    `RecoveryView.tile` + `DoseView.row(plan, true)` + a "Recovering: ..." line, YOUR FOCUS ADDS, PROBABLY TODAY with the
    shared reason and "N of M done" in its sub-head, the lift rows (name, then cap + aim on their own line, OR chips), try
    something new, physical therapy, Start workout, run / climb, the perfect-day chest with pips); COMING UP
    (`AheadView.card`, a section of its own); TO DO; READING (moved up: its page box is filled daily); MISSIONS (`_missions`:
    yesterday's and today's done ones as `Parts.quest_list(..., true, true)` rows with their Claim key, the rest as
    `Parts.mission_grid` tiles two across; the perfect-day mission is the Today chest, not listed here); the hero card (no
    ring; the companion's line in a quiet bubble inside it); ADVENTURE (`_boss_row`, red, and `BountyView.card(false)`, now a
    violet row); PT THIS WEEK; PROJECTS; YOUR WEEK (level tiles, streak row, This week row); ALMOST THERE; RECENT.
  - Gone: the Feeling row (`TodayView._feel_row`) and the PC morning message's "How do you feel?" buttons. `settings.feels`,
    `Missions.feel_of` and the note's phone logger buttons are untouched (it is a mark the player already made).
  - `quest_list`, `goal_tile`, `session_row` keep their old look by default (Adventure, Journey); `flat = true` is the Hero
    tab's. The other tabs were not restyled this time.
  - A new Hero card must be a `Kit.section` (or a `Kit.row` inside one), take its colour by the rule, use `Kit.clip` for any
    text in a row, and keep its metas. The home walkthrough checks the section order, the gap, and that MISSIONS repeats no
    Today done box.
- A run's total time is a labelled row (2026-11-26, "add a total time to runs, that got deleted somehow.
  And that I can edit my previous runs to add that time"). It was never deleted: the three small
  unlabelled boxes beside the date read as a clock, not a field. For a run, a ride and a vest walk
  `LogSessionForm.build` now puts the same three boxes (fkeys `dur.h` / `dur.m` / `dur.s`, big, with h /
  min / sec chips) in the distance card under "Total time" (meta `time_row`); lifts and climbs keep the
  small ones with their quick picks. Tab order: distance, elevation, h, m, s. A run / ride / walk with no
  time says so in its sheet with an "Add total time" key that opens it for editing (`SessionView.open`,
  metas `add_time`, `add_time_key`). Walkthroughs: splits, log.
- THE REALM, a turn-based RPG in a sixth tab (2026-11-25 to 27; "use this hero in an RPG style game...
  lifts and running and reading etc to raise player stats... turn based combat... really expansive...
  Do not touch main game besides taking out the campaign for now"). THE CONTRACT IS `RPG_PLAN.md` in the
  project root, and the head comment of `game/rpg/rpg_battle.gd` is the last word on the vocabulary
  (moves, effects, passives, foe rows): read both before touching `game/rpg/`, `ui/rpg/`, `avatar/foe_*`.
  - It only READS the log. Its own progress is `saved.rpg` (`RpgSave`: `empty` / `parse` and every change
    as a pure function returning {"ok", "why", "rpg"}); `App.rpg()` / `set_rpg()` emit `rpg_changed`, never
    `changed`, and nothing replays. A battle half way is the draft "battle" (`RpgUi.kept_battle`).
  - The main game changed only by: `Campaign.ON_SCREEN = false` (the 24-boss campaign is off every
    screen; the rules still run, so parity and everything earned are untouched; true brings it all back;
    Adventure's first sub-tab keeps the id "campaign" and is labelled "Bounty"), the sixth tab
    (`main.TAB_STRETCH`: the Log key did not move; a dot while a training chest waits), `Pal.PUSH / PULL /
    LEGS / GRIT / REALM`, the App plumbing above, 89 icons (`RpgDefs.ICONS`), five hero poses (strike,
    kick, guard, cast, hurt; the game's look only).
  - Pure logic, `game/rpg/`: `RpgDefs` (every id, constant and formula: tune numbers THERE), `RpgStats`
    (twelve stats from the log, never falling), `RpgBoosts` (boosts of today and yesterday, training
    chests), `RpgBattle` (the engine: one JSON-safe dictionary B, deterministic, resumable), `RpgAi`
    (foe intents; hero policies heuristic / random / loop for the simulator), `RpgHero` (`build`,
    `reference_hero(t, archetype)`, `power`), `RpgMoves` (90: 8 starters, 58 on boards, 8 ultimates, 16
    scrolls), `RpgPassives` (24), `RpgSkills` (eight boards, `can_learn`, `points`), `RpgGear` (battle
    stats for the game's 124 items by id, 30 uniques, 7 sets, runes), `RpgRelics` (24), `RpgItems` (8),
    `RpgPets` (16 kits), `RpgFoes` (56 foes, 162 foe moves), `RpgWorld` (8 regions x 10 stages, stars,
    hunt, rival = the week's bounty monster read only, Spire, echo regions, `setup`), `RpgLoot`.
  - Screens, `ui/rpg/`: `RpgUi` (look helpers and THE ONLY code that touches App: `sheet`, `boosts`,
    `hero`, `save`, `apply(result)`, `fight(what)`, `finish` (pays once), `resume`), `RealmScreen` (first
    visit, banner, notices, boosts, sub-tabs), `RealmMap`, `RealmHero`, `RealmMoves`, `RealmSkills`,
    `RealmGear` (each `static fill(box, screen)`), `BattleView` (a full-column overlay on
    `Kit.overlay_root`; nothing scrolls or moves between turns), `BattleWidgets`, `BattleResult`.
    Art: `avatar/foe_sprites.gd`, `foe_view.gd`, `realm_scenes.gd`.
  - Tests (headless): rpg_shell, rpg_stats, rpg_boosts, rpg_battle (562), rpg_moves, rpg_gear, rpg_foes,
    rpg_world, rpg_save, rpg_content (cross-catalog), rpg_sim (balance bands; `tests/rpg_sim.gd` is the
    simulator, `tools/rpg_balance.gd` the full sweep), rpg_art, rpg_icons, rpg_battle_ui, rpg_hub,
    rpg_pages. Walkthroughs: `realm` (first visit, hub, chest, pages, map, prep, cache), `battle`.
    `tools/rpg_sheet.gd` prints the sheet of a save given in RPG_SHEET_SAVE (a log kept OUTSIDE the project).
  - The user's real log is short (it started mid November 2026): calibrate on it, not on the demo year.
  - Known gaps: engine wishes the builders listed (a "first move of a wave is free" passive, companion
    charge rate, a foe trigger on break / recover, quicken reset by a slow); gear uniques `negative_split`
    and `rally` share ids with moves and foe move `grind` with a starter (different catalogs, harmless);
    the hub's sub-tabs sit under the boosts, so a page starts a scroll down; nothing was tried on a real
    iPhone.
  - HOW A FIGHT FEELS (2026-11-26, the user: "feels like stuff is missing. Not sure if it's combinations of
    animations, sounds and visual effects... keep working on improvements"). Three modules, all optional to
    the logic (nothing of them runs in an `instant` playback, which is what the headless tests use):
    - `ui/rpg/rpg_sfx.gd` (`RpgSfx`): the Realm's own sounds, `SOUNDS` (about 75: a hit per school, crit,
      weak, resist, miss, heal, buff, debuff, shield, guard, block, break, ko, hurt, charge, boss, victory,
      defeat, star, loot, chest, learn, upgrade, equip...). `RpgSfx.play(name, pitch, drift)`, `hit(school,
      crit, weak, resist)`, `star(n)`, `buzz(n)`. Rendered by `Sfx.play_notes` (app/sfx.gd got a "noise" wave:
      white noise through a one-pole low-pass, opts `lp`, its own generator so a sound is the same every
      time). Sine, triangle and soft noise only; `tests/rpg_sfx_test.gd` measures them and checks that every
      sound a screen asks for by name exists (it reads the scripts in its `USERS` list: add a new screen there).
    - `ui/rpg/battle_fx.gd` (`BattleFx`): pixel effects on a grid of 3 screen pixels that free themselves:
      `at(layer, kind, pos, colour, secs, opts)` with `KINDS` (impact, slash, stomp, streaks, claw, ring,
      spark, heal, up, down, shield, shards, poof, flame, drops, gather, rays, block, stars, dust, sparkle,
      orb, bite, notes, aura), `strike(layer, school, mid, feet, colour, big)` (`SCHOOL_FX`), `bolt` (a thrown
      orb), `number` (pops, hops aside, falls), `word`, `flash`, `dim`, `cutin` (an ultimate's or a boss's
      name across the arena), `knock`, `tint`, and the classes `Ambient` (a scene's air: `BattleView.AMBIENT`
      per scene: dust, leaves, snow, embers, fireflies, rain with lightning, stars) and `Vignette` (a red edge
      that beats under `LOW_HP` 30%). `BattleFx.speed` is the battle's x1 / x2.
    - `app/realm_music.gd` (`RealmMusic`, a Node made on demand under Sfx by `RpgSfx.music()`): synthesized
      looping tunes, "hub", "result", "battle" / "boss" for regions 0..7, rendered a few ms a frame and
      crossfaded. `RpgSfx.tune(theme, region)`, `tune_ready`, `hold(+1 / -1, battle)` (the Realm's screen and
      a battle hold the music; with no holder it fades out), `music_on()` = Settings' sound AND
      `settings.realmMusic` (on unless switched off; the key is on the hub's banner, meta `realm_music`,
      icons `music` / `music_off`). In a browser a looping sound restarts with a small gap and every tune
      played stays in memory (about 9 MB), so there the loop dies away at its end (`breath`), "result" plays
      the hub's tune and at most `RpgSfx.WEB_TUNES` 5 different tunes are made per visit. Test:
      `tests/realm_music_test.gd` (269 checks; `tools/realm_music_wav.gd` writes WAVs to REALM_MUSIC_OUT).
      NOBODY HAS HEARD the music or the sounds: they were measured, not listened to.
    - `BattleView`: `_intro` (the screen comes out of the dark, the hero runs in; the opening's events play
      after it), `_hero_attack` (a step in of `STEP_IN` 26 px, never under a foe's plate: a hop for legs, a
      blur for speed, a thrown orb for mind; self moves get an aura), foes lunge or cast by their move's
      kind, `_show_dmg` (the school's effect, knockback, a number, WEAK / CRIT / BLOCK words, shake and flash
      by size), a foe goes down WITH the blow that fells it (`_ko_ahead`, `_ko_done`), a boss gets a cut-in (an elite and the week's rival a shorter one, tagged ELITE / RIVAL)
      and its own sound, the keys dim while something plays (`_dim_keys`) and a chime says it is the
      player's turn, the gauge announces itself when full. The fighters' HP bars leave a pale trail where
      the bar was (`Bar.ghost`, off for every other bar). A shake moves the arena by parts of a pixel, so
      `_end_playback` sets its size again and `Arena.ground()` rounds (a foe was once 1 px off the ground).
    - `BattleResult`: with `info.hero` / `info.scene` / `info.hero_fit` (BattleView adds them) its head is a
      picture, the hero where the fight was beside the words (`_tableau`, meta `br_tableau`); stars slam in
      a step higher each, the three numbers count up, the loot comes one piece after the other.
    - The hub's boosts are two across (a tap opens a boost in full), so the tabs and the map come up.
    - More of the same day: the arena's plain sky has clouds by day and stars at night (`BattleFx.SkyBand`; not over the scenes of `BattleView.INDOORS`,
      only where the arena is taller than its picture); a foe about to hit for a quarter of the hero's HP or
      with a charged blow has an intent that beats red (`BattleView._mark_danger`, `FoePlate.set_danger`,
      meta `bv_danger`); a move or action key blinks and clicks when pressed (a blink, never a pop: a key
      must not change its size even for a moment, and the test checks it), a move refused for energy
      blinks the pips red; the timeline's tiles slide one place on. In an `instant` playback no plate pops
      either (the test checks the layout right after a press).
    - Lasting statuses stay drawn on a fighter (`BattleView.STATUS_LOOPS`, `_status_fx`, meta `bv_status_fx`):
      flames while it burns, drops while it bleeds, stars round a stunned or broken head, a faint bubble for a
      shield, green motes for regeneration; a foe winding up a blow gathers red motes, a charged one blazes.
    - The hub's sub-tabs are the FIRST thing on the Realm's screen (they never move when a page is picked; a
      test checks it). Under them the Map page has the banner, the notices and the boosts; the other pages
      have one slim line (`RealmScreen._slim`, section `realm_slim`: level, its bar, points, ore), so a page
      starts at the top of the screen, not a screen down.
    - THE LINE THAT SAYS WHAT HAPPENED WAS BLANK on every tall screen (a phone's among them) until
      2026-11-26: in the two-line box its label wraps and clips, such a label asks for one pixel of height,
      and it was left to shrink. `_line.size_flags_vertical = SIZE_FILL` now; the battle test checks the
      label's height and its visible lines (`_layout_wrong`). A label that wraps AND clips must be given its
      height (fill, or a minimum size): it will not ask for one.
    - AUTO (`bv_key` "auto", top bar, lit gold while on; `BattleView.auto`, static `auto_kept` for the next
      fight of the visit): the hero plays `RpgAi.hero_action(B, "heuristic")` a breath after each playback,
      waits while a sheet is open, never in the taught first fight; a tap on AUTO takes over again, Flee
      turns it off. The battle walkthrough wins a pack with it.
    - The bestiary: `ui/rpg/realm_bestiary.gd` (`RealmBestiary.card(rpg)` at the foot of the Map, section
      `map_bestiary`; `open()` the sheet: every foe by region, the ones met as they are with the weaknesses
      learned, the rest as dark shapes "???"). Nothing new is stored: met = a weakness learned
      (`saved.rpg.seen`) or standing in a stage that was won (`RealmBestiary.met`).
    - A PHONE'S SPEAKER plays next to nothing under about 250 Hz, and the phone is where this is heard: a
      thud is never only a low sine. Every hit, block, break and drum of `RpgSfx.SOUNDS` has a knock in the
      middle (a sine falling through 300 to 700 Hz), and the sound test fails a sound with less than 30% of
      its energy above 250 Hz. (The music was measured the same way: 56 to 82% above 250 Hz. It plays at
      `RpgSfx.MUSIC_VOLUME` 1.0: peaks about -18 dBFS.)
    - A tap on the fight's message line opens the log (`BattleView._open_log`, sheet meta `bv_sheet` "log",
      the last `LOG_MAX` 60 things said, newest first). An ultimate's first hit lands as a storm of bursts.
    - The Hero page ends in THE JOURNEY SO FAR (`RealmHero.journey(rpg)`, section `realm_journey`, six tiles
      `journey_num`): stars, stages won, bosses felled, foes met, relics found, the Spire. Counted from the
      save; nothing new is stored.
    - `ShotHelper.snap` also fails a label that is on screen with words and shows none of them (5 px high or
      no visible line): every walkthrough is a check for text that cannot be seen.
    - Training shows in the Realm the day it is done: `RpgUi.gains()` (today's training, else yesterday's:
      the stats it raised by `GAIN_MIN` 0.1 or more, from `RpgStats.scan_pair` / `raws_of`) is a green row
      under the hub's banner ("Today's training made you stronger", a chip a stat, metas `realm_gains`,
      `realm_gain`). And `saved.rpg.statsSeen` = {stat: whole points as the Realm last showed them}
      (`RpgSave.note_stats(rpg, values)` -> {rpg, changed, rose}; kept by `RpgSave.parse`; stored with
      `RpgUi.commit_quiet` = `App.set_rpg(d, true)`, which emits nothing): a stat that has reached a new whole
      point since the last visit gets a "Stronger" LootPop when the hub is drawn (`RealmScreen._note_stats`,
      deferred; never the first time, never during a battle).
    - `ui/rpg/realm_help.gd` (`RealmHelp.link()` at the foot of the Map, meta `realm_help`; `open()` the
      sheet "How fights work": `POINTS`, their numbers filled in from RpgDefs; also a key in a fight's log).
      The hub banner's hero stands in the furthest region the road has reached (`RealmMap.furthest`,
      `BattleWidgets.Arena` + `BattleFx.Ambient` in the well, a tag with its name; metas `realm_place`,
      `realm_where`). A move of three energy or more (or rank 1.35+) lands heavier (`_act_heavy`). A fight's
      music is made ready when its prep sheet opens (`RpgSfx.tune_ready`).
    - `tests/shots/realm_own.gd` (any data kind; env `REALM_OWN_SAVE` = a save or backup file kept OUTSIDE
      the project, read only, loaded into the run's throwaway data folder): the Realm with the player's own
      log: the stats and boosts printed, the first fight, the hub, the Hero page, r1s2 and the first boss on
      AUTO ("OWN ..." lines say how each went). Delete the run's data and shots folders afterwards: they hold
      a copy of the log. It found that the hub kept offering "Continue the battle" after a paid fight's
      result was left (the hub had been drawn while the draft was still kept): `RpgUi._after` now emits
      `rpg_changed` once the draft is cleared. With the Nov 23 backup: first fights 1 to 2 turns, the first
      boss won on AUTO in 9 turns with 61% of the HP lost and nothing learned yet.
    - After a LOST fight the result has "What would help" (`RpgUi.tips(B, stage, summary)`, at most
      `TIPS_MAX` 4, in `info.tips`; `BattleResult._tips`, meta `br_tips`): a weakness not found yet, or found
      and no move of that school in the build; skill points unspent; power under the stage's `rec`; never
      guarded; an untouched belt; no boost today; the lowest body stat when it is far under the others and
      what it is for (`STAT_GIVES`: for a low Core, "it is your armour and your guard").
    - The hours of a road (`BattleView.HOURS`, `hour()`, meta `bv_hour` on the arena): stages 1 to 3 by day,
      4 to 6 at dusk, 7 to 9 at night (the sky band shows stars when the lit sky is dark), a fight with a boss
      at the boss's own dark hour; hunts, the rival and the Spire by day. The light is the arena's
      `self_modulate` (its backdrop, sky and shadows; never the fighters) and goes to the result's picture
      as `info.light`.
    - FEATS (`game/rpg/rpg_feats.gd`, `RpgFeats`, pure): `LADDERS` = 12 ladders of steps over one count each
      (stars, stages, bosses, foes met = `RpgFeats.met`, weaknesses found, fighter level, skills learned, gear
      upgrades, relics, the Spire's best floor, days trained and Might from the stat sheet). Nothing is
      counted specially; only the steps claimed are stored: `saved.rpg.feats` = {ladder: steps claimed}
      (kept by `RpgSave.parse`). `rows(rpg, sheet)` (the ones ready first, done ones last), `ready`, `tally`;
      `RpgSave.claim_feat(rpg, id, sheet)` pays the step's ore once. Screens: the Hero page's FEATS section
      (`realm_feats`; rows `feat` / `feat_state`, key `feat_claim`), a dot on the Hero tab and a row on the
      front page (`realm_feat_notice`) while one can be claimed. Test: `tests/rpg_feats_test.gd`.
    - The fight's top bar: Flee, the stage's name, the wave (only when there is more than one), the turn,
      AUTO, x1 / x2, and the music's switch (`bv_key` "music", the same setting as the banner's key).
    - What is learned on the Skills page goes straight into the build when a slot of its kind is EMPTY
      (`RealmSkills._into_empty_slot`: the first ultimate, a passive once a slot is open, a move when one
      stands free); nothing is ever pushed out for it (a full build keeps the tile's "Equip it now").
    - The front page's first row under the banner is the way on (`RealmScreen._next_row`, metas
      `realm_next`, `realm_next_go`): the next place of the road (`RealmMap.next_place`: the first open stage
      of the furthest region that is not won, a cache included) and a key that goes there
      (`RealmMap.go_to`); not shown while a fight waits to be continued. Keys that hand something out
      (the training chest, a ready star chest, a feat to claim) have `Fx.shine`.
    - Hints given ONCE EVER in a fight (`BattleView.HINTS`, `_teach(id)`, the band `_tip`, meta `bv_tip`):
      the first time a foe winds up, counts down, shows a red intent, is broken, resists, calls for help or
      shields itself, the hero burns / bleeds or is stunned, a boss changes, the gauge is full, the
      companion is charged. One at a time (a second one within 3.5 s waits for its next occasion), over
      the foes' plates when there is sky there, else at the arena's foot; never in the taught first fight
      (it has its own band) or an `instant` playback. `saved.rpg.hints` = {id: true}
      (`RpgSave.note_hint`), handed to a fight as `opts.hints`, told back through `opts.on_hint`
      (`RpgUi._hint_given`, a quiet commit).
    - "New in the Realm" (`RealmScreen.NEWS` = [icon, chip words, sentence]; `NEWS_ID` "news_3"; `_news_card`,
      metas `realm_news`, `realm_news_ok`, `realm_news_chip`): a SHORT card of chips on the front page (it had
      grown into seven lines of small text); a tap opens the sentences (`_news_open`, sheet meta
      `realm_news_sheet`, lines `realm_news_line`); "Got it" on either puts it away for good
      (`saved.rpg.hints[NEWS_ID]`). For a later batch of news: new rows and a new id.
    - `BattleFx.flash` never strobes: at most one flash in `FLASH_GAP_MS` 450 and none past `FLASH_MAX`
      0.45 (flashing light several times a second is unpleasant for anyone and unsafe for some). Keep it so.
    - `RpgUi.purse_pill(amount)` (the banner's and the slim line's ore): counts up from what it last
      showed when there is more, not while a fight covers the page (`RpgSfx.battles`). A page of the Realm
      fades in only when its tab was just picked (`_page_fresh`). `BattleView.speed_kept` (static): x1 / x2
      as picked last, for the next fight of the visit.
    - A win that brought skill points (a level, a boss, enough stars) says so in the result (`info.points`
      from `RpgUi.finish`, a row with meta `br_points` between LEVEL UP and the loot).
    - How the player likes a fight is kept in the Realm's own save: `saved.rpg.prefs` = {"auto", "fast",
      "light"}, each only while on (`RpgSave.PREFS`, `set_pref`; kept by `parse`). `RpgUi.use_prefs()` hands
      them to a fight (`BattleView.auto_kept`, `speed_kept`, `BattleFx.light`), a fight tells of a change
      through `opts.on_pref` (`RpgUi._pref_set`, a quiet commit). LIGHT (`BattleFx.light`; the switch
      "Effects: Full | Light" is in the fight's log sheet, meta `bv_fx`): no particle effect is made at all
      (`BattleFx.at` returns null), no flash, no shake, the air and the sky are hidden; numbers, words,
      cut-ins and the fighters' own moves stay. It is there for a phone that stutters: nobody has measured
      a fight on the iPhone.
    - `RealmScreen.go_page(page, focus = "")`: another page always begins at its top (`scroll_to_top`,
      deferred after the rebuild: the key that led there may be a row half way down the front page), and
      with `focus` the section of that id is brought to the top of the view (`_show_section`: the feats row
      goes to the Hero page's FEATS).
    - The map's stages are a ROAD: `ui/rpg/road_map.gd` (`RoadMap`, `RoadMap.Place` = a Button with the
      old metas `map_stage`, `map_state`, `map_stage_stars`; the road has `map_road_path`). Three places to
      a row, every other row right to left, the boss alone at the end; the path swings out round the names
      at a row's end; walked stones are green, the stretch to the next place marches in gold, a marker hops
      over it. `RoadMap._seen` / `_fresh` (static): a place that changed since the road was last drawn
      lights up (coming back from a win). The ground takes its colour from the region's picture. A few small
      things of the region lie on it (`PROPS`, `SCENE_PROPS`, never on a place or its name). Wearing a piece of
      gear makes the Gear page's doll hop and glint (`RealmGear.just_wore`).
    - `ui/rpg/loot_pop.gd` (`LootPop.open(title, icon, lines, colour, sound)`): whatever is opened (a
      training chest, a star chest, a cache, a hunt's prize, a NEW REGION: `RealmMap._greet_new_region`) gets
      the whole screen: it drops in, rattles, opens in light, its lines come one at a time; a tap shows all,
      the next closes. It takes every tap while it is up: a walkthrough that makes real clicks calls
      `LootPop.close_all()` first (`_pops_off` in realm.gd). What was won is in the save before it opens.
    - A move shows what kind it is (`BattleView._act_tags`, the move's tags from `RpgMoves`): each hit of
      one action rings a little higher (`RpgSfx.hit(..., step)`, `_act_hits`), a move that goes for every foe
      sends a wave along the ground under them (`BattleFx` kind "sweep"), and a finisher that fells its foe
      says "FINISHED!".
    - A tall arena (a phone's) is not all sky: `BattleView.FLOOR_SHARE` 0.42 of the room over `ARENA_H`
      (`FLOOR_MAX` 136 at most) is ground IN FRONT of the fighters (`BattleWidgets.Arena.floor_h`,
      `_draw_floor`: the colour of the picture's lowest row, speckled, darker towards the edge), so they
      stand in the middle of the arena. `Arena.ground()` and the effects' layer go up with it. Before,
      more than half of a phone's arena was empty sky with the fight at its foot.
    - HIT STOP (`BattleView._hit_stop(kind)`, `STOP_MS`: crit 70, heavy 60, ult 120, ko 80, hurt 70 ms; half
      at x2): a blow that matters stops everything for a blink. It sets `Engine.time_scale` to `STOP_SCALE`
      (the WHOLE game's clock; sound is not touched) `STOP_LEAD` ms after the blow, and `_process` sets it
      back by the REAL clock (`_stop_end`, also in `_exit_tree`). Never in an instant playback or with
      light effects. Nothing else in the game may set `Engine.time_scale`.
    - The result's picture grows into the room its page does not need (`BattleResult._fit_tableau`,
      `TABLEAU_MORE` 110): on a phone the whole scene shows, and there is less of a hole over the keys.
    - PERFECT GUARD (2026-11-27, gameplay; RPG_PLAN.md 4.3): a Guard that takes a blow the foe had CHARGED (a
      wind-up) or a bomb going off. The foe loses `RpgDefs.PERFECT_CHIP` (1) guard pip, which can break it,
      the gauge gains `GAUGE_PERFECT` (12) and the hero gets `PERFECT_FOCUS` (1) stack of Focus (the riposte:
      his next hit is a sure crit). Engine: in `RpgBattle._foe_act`, event `perfect {src, chip,
      guard}`, `summary.perfect`. Screen: a "PERFECT GUARD" banner, sound "perfect", a hit stop, hint
      "perfect". AUTO (the heuristic) was not changed: it guards a charged blow when the blow is
      dangerous, and so lands about two perfect guards in a boss fight (simulated, the reference hero, all
      eight bosses: wins 70 to 98%, ending on 16 to 31% HP). A hero made to guard EVERY charged blow does no
      better and on two bosses worse: the perfect guard is a bonus for reading the fight, not a winning trick.
      The balance bands (rpg_sim_test) did not move. `saved.rpg.tally` = {perfect, breaks} (`RpgSave.TALLY`,
      added up by `RpgSave.finish`, won or lost) feeds two more feats: Stone Wall and Breaker (14 ladders).
      Walkthrough `tests/shots/perfect.gd` (year data). The news card is `NEWS_ID` "news_2".
    - MOVE MASTERY (2026-11-27, gameplay; RPG_PLAN.md 5): a move gets better as it is USED in fights.
      `saved.rpg.mastery` = {move id: uses} (`RpgSave.finish` adds `summary.moves`, the engine's count of each
      move's uses, won or lost, at most 99 a fight; ultimates are not counted). `RpgDefs.MASTERY_AT` [8, 25,
      60] uses = levels 1 to 3 (Practiced, Seasoned, Mastered), `MASTERY_PCT` 3% a level: `RpgMoves.mastered(id,
      lvl)` is a COPY of the row with more power, or bigger heals and shields (`mastery_kind` "power" / "help"),
      or, for a move with no such number ("cd"), a turn off its cooldown at level 3. `RpgWorld.setup` puts the
      equipped moves that have a level into the battle as `custom.moves`, so the engine needed no new rule
      and a stored battle keeps the rows it began with. The reference heroes of the balance have none.
      Screens: the Moves page's tiles (`RealmMoves.mastery_row`: three stars, the name, what it gives, uses to
      the next; metas `move_mastery`, `move_mastery_of`; the Power tag is the power it is played at), the
      result (`info.mastery` from `RpgUi.finish`, rows `br_mastery`), the help sheet, the news card, and gold
      pips at the foot of a move key's icon in a fight (`MoveKey.set_mastery`, meta `bv_mastery`; the levels
      come as `opts.mastery` from `RpgUi.mastery_levels`). The feat Craftsman counts the stars.
      Walkthrough `tests/shots/mastery.gd` (year data).
    - DARES (2026-11-27, gameplay; RPG_PLAN.md 8.4): a road stage that is WON can be fought again as a dare:
      its own foes raised to the HERO'S OWN STRENGTH (the highest of the stage's index, `RpgWorld.best_n` +
      `DARE_OVER` 2 and `n_for_power(power)`: the highest index whose recommended power the hero has; at
      most `DARE_TOP` 110; `RpgUi._full` puts the hero's power into `what` for a dare, so the prep sheet says
      "even") and one rule of `RULES` (by the stage's place, `_echo_rule`). `RpgWorld.dare(stage_id, rpg,
      power)` makes
      the stage ({"id": "dare:<id>", "kind": "dare", "of", "of_kind", "rule", "first": ore, and a rune for an
      elite's or a boss's}); `stage_of` / `is_open` know "dare:"; `RpgLoot.is_first` and `RpgSave.finish` have
      a "dare" branch: a win adds 1 to `saved.rpg.stages[of].dares` (kept by `parse` and by a later win of
      the stage itself), the first pays `first`. No stars, no next stage. `RpgWorld.dared`, `dare_count`; the
      feat Daredevil (15 ladders). Screens: a row on a won stage's prep sheet (`RealmMap._dare_row`, metas
      `prep_dare`, `prep_dare_won`) opens the dare's own prep sheet; a flame on the stage's medal
      (`RoadMap.Place.dared`, meta `map_stage_dare`). A REGION'S DARES: `RpgWorld.dare_progress(rpg, region)` ({won, of 9, next}); the region's
      card has a row "Dares N of 9" (`RealmMap._dares_row`, metas `map_dares`, `map_dares_won`) with a "Next
      dare" key (meta `dare_next`) and, with all nine won, the DARE CHEST (`RpgLoot.dare_chest`: ore, a rune,
      three of the region's belt item; `RpgSave.open_dare_chest`, kept as `starChests["<region>:dare"]`; key
      metas `dare_chest`, `dare_chest_state`). Walkthrough `tests/shots/dares.gd` (year data). Why:
      the player's real stats make the first regions a turn or two a fight; a dare gives a won stage a
      second life at his own level.
    - THE STAGE SHEET'S "YOUR MOVES" (2026-11-27): `RealmMap._moves_block(waves, rpg)`: a chip a move of the build
      (meta `prep_move`, `prep_move_weak`), lit and marked WEAK when a foe of the stage is KNOWN to be weak
      to its school (`weak_marks`); with weaknesses known and no such move, a line sends the player to the
      Moves page (meta `prep_moves_tip`). Walkthrough `tests/shots/prep.gd` (year data).
    - THE HUNT STREAK (2026-11-27): days in a row with the day's hunt won. `saved.rpg.hunt` also keeps
      `streak` (as of its `date`, the last hunt won) and `best`. `RpgWorld.hunt_streak(rpg, today)` (alive
      while the last win was today's or yesterday's), `hunt_streak_next`, `hunt_streak_ore` (`HUNT_STREAK_ORE`
      20 a day after the first, `HUNT_STREAK_MAX` 5 days' worth): `RpgLoot.rewards` adds it to the day's
      first win (`rewards.streak`), `RpgSave.finish` keeps it. The hunt's row has an "N days" tag (meta
      `map_hunt_streak`), its sheet a line (meta `prep_streak`); the feat Tracker reads `best`. A day
      missed costs only the bonus.
    - THE ORE MOLE (2026-11-27, gameplay; RPG_PLAN.md 8.4): a treasure foe that stands with a plain pack about
      one fight in eight (`RpgDefs.TREASURE_CHANCE` 0.12, by the battle's seed: `RpgWorld.treasure_entry`; never
      in r1s1, an elite's or a boss's fight, the hunt, the rival, the Spire, or where the first wave is full).
      It does no harm: its one move counts down (`TREASURE_TURNS` 4) and then it is gone (the new effect
      `flee`: the foe leaves, not felled, event `flee {dst}`, no kill counted). Felled first, the win pays
      `RpgDefs.treasure_ore(n)` (`summary.treasure` -> `rewards.treasure`, a line in the result's loot, meta
      `br_treasure`). It is NOT a foe of the catalog (the 56 stay 56): `RpgWorld.setup` brings its foe row and
      move row along as `custom` (`treasure_rows`), its two weak schools are shown from the start, and its
      look is `FoeSprites.EXTRA_LOOKS` (the rat's shape in gold). The fight: `BattleView._is_mole`, the hint
      "treasure", "ORE!" when it is caught, "digs away, ore and all" when it is not. The simulator's fights
      have none. Walkthrough `tests/shots/mole.gd` (year data).
    - SPIRE BLESSINGS (2026-11-27, gameplay; RPG_PLAN.md 8.4): for every `RpgDefs.BLESSING_EVERY` (5) floors of
      the Spire climbed, one of three blessings is picked (`RpgDefs.BLESSINGS`, 8 of them: damage, starting
      energy, starting gauge, guard, healing, lifesteal, a wave shield, ore; up to `BLESSING_STACKS` 3 of each).
      They hold IN THE SPIRE only: `RpgWorld.setup` adds `blessing_fx(rpg)` to a COPY of the hero's `fx` for
      kind "spire" (only kinds the engine reads from fx, never a baked one). `saved.rpg.spire.bless` = {id:
      stacks} (`RpgSave.take_blessing`; `parse` and a floor's win keep it). `RpgWorld.blessings_held`,
      `blessings_owed`, `blessing_options` (three, by how many are held: the same until one is taken).
      Screens: the Spire's section (`RealmMap._blessings_row`: tags of the ones held, the floors to the next,
      a "Pick one" key; metas `map_bless`, `map_bless_owed`, `bless_pick`, `bless_held`), the sheet
      `open_blessings` (meta `bless_option`). The events walkthrough covers it. The news card is `NEWS_ID`
      "news_3".
    - THE PRACTICE YARD (2026-11-27): `RpgWorld.practice(rpg)`, a stage of kind "practice" (id `PRACTICE_ID`) with
      one Sparring Dummy (`PRACTICE_FOE`, custom rows: a jab, then a heavy blow it winds up, over and over;
      five times a tank's HP; index = the player's reach). For trying a build and the perfect guard. It
      pays NOTHING and NOTHING is kept: `RpgLoot.rewards` returns zeros and `RpgSave.finish` turns the kind
      down (so no XP, ore, weakness, mastery use or count comes of it). Opened from the Map's foot
      (`RealmHelp.yard_link`, meta `realm_practice`) and from "How fights work" (meta `help_practice`). A
      fight can open with a line of its own (`opts.opening_line`). Walkthrough `tests/shots/yard.gd`.
    - THE HARDEST HIT (2026-11-27): the engine keeps the fight's hardest single hit on a foe (`summary.best_hit`);
      `RpgSave.finish` keeps the most ever in `saved.rpg.tally.best_hit` (`TALLY_BEST`: a record, not a sum).
      Beaten, the result has a line (`info.record_hit` {now, was}, meta `br_record`; not for the very first
      one). The Hero page's journey has ten tiles now: + hardest hit, perfect guards, dares won, mastery stars.
    - TOP MOVE (2026-11-27): the engine adds up what each move (and Strike) dealt (`summary.by_move`); when
      two or more dealt something, the result names the one that did the most with its share (`info.top_move`,
      row meta `br_top_move`, under the three numbers). An ultimate's uses are NOT counted for mastery
      (`RpgSave.finish` skips them).
    - THE WEEKLY GAUNTLET (2026-11-27, gameplay; RPG_PLAN.md 8.4): `RpgWorld.gauntlet(week, rpg, power)`, kind
      "gauntlet", id "gauntlet:<Monday of the week>": three waves in one battle (a pack of two, a pack of
      three, the elite of the furthest region reached with a helper), at the hero's own strength (the reach
      of the road + `GAUNTLET_AHEAD` 3, or `n_for_power`). Open once r1s10 is won. The week's first win pays
      `first` (ore, a rune, two belt items); `saved.rpg.gauntlet` = {week, won}. For the reference hero the
      simulator wins it 95 to 100% of the time in 13 to 23 turns with a quarter to four fifths of his HP
      left. Row in the HUNTS section (`RealmMap._gauntlet_row`, metas `map_gauntlet`, `map_gauntlet_state`).
      The events walkthrough covers it.
    - CUT-OFF TITLES: with the environment variable `TINY_TITAN_CLIPS` set, every `ShotHelper.snap` also lists the
      labels of 13 px or more whose words do not fit ("CLIP <shot>: "Dai…" (56 of 114 px...)", from
      `ShotHelper.clipped`). It is an audit to read, not a failure. It found the hunt row's title squeezed by
      a tag, and the fight's title squeezed by the wave counter (a multi-wave fight now says its turn as
      "T4"; a stage may carry a short `title` for the fight's top bar: a dare's is its stage's name, the
      gauntlet's "Gauntlet"). Run it after adding a tag or a key to a row that has a title.
    - TRAINING OPENS NEXT (2026-11-27): `RpgSkills.next_unlocks(rpg, sheet)`: for every real stat a skill asks
      for, the nearest mark of `RpgDefs.REQ` it has not reached and the unlearned skills behind it, the
      nearest first. The Hero page shows the first `RealmHero.UNLOCK_ROWS` (3) under BODY (section
      `realm_unlocks`, rows `unlock_row`): "Chest 39 · at 46: <skill> and 2 more", a bar, how far, and what
      raises the stat in real life (`RealmHero.STAT_FROM`). A tap opens the stat's sheet. It ties what to
      train to what the Realm gives.
    - A SUGGESTED SKILL (2026-11-27): `RpgSkills.suggested(rpg, sheet, level, days)`: of the skills that can be
      learned now, the one that suits the hero's real stats best (score = the stat's value + 3 a tier - 6 for
      every skill already learned on that board). With points to spend the Skills page's head has a row
      "Suggested: <skill> · <school> move · your Back is 39" with a Learn key (`RealmSkills._head`, metas
      `skill_suggest`, `suggest_learn`; the key shows the page the skill's board), and the tile wears the
      points' mark (meta `node_suggested`). The row sits ABOVE the "Learned ..." notice so its key does
      not move when it is used. The steady walkthrough covers it.
    - WHAT IS OPEN TODAY (2026-11-27): `RealmMap.today_strip(rpg)`, a strip of small keys on the Map under "Next
      on the road" (meta `realm_today`; keys `today_chip` = hunt | prize | rival | gauntlet | spire | blessing,
      `today_state` open | done): each opens its thing's sheet. The things themselves are far down a page
      that has grown long.
    - Walkthrough `tests/shots/fx.gd` (year data): it does not snap screens but cuts the arena out of
      frames every few hundredths of a second into sheets (`fx_sheet_N.png`), plays a result, and draws every
      effect at three moments (`fx_catalogue_N.png`). Look at those when changing an effect. A walkthrough
      that waits for a playback must wait by the clock, not by frames (a PC with no vsync draws a
      thousand frames a second): `_wait_idle` in fx.gd and battle.gd.
  - THE SECOND SEASON (2026-11-29, the user: "I've only been working out in app for 2 weeks and only played realm like
    twice and I'm easily at region 8 without dying. Do a massive overhaul. You can reset my characters boosts and stuff from
    workout, maybe just starting by using my current best lifts and relative strengths for my base stats... I want to work on
    steadily getting stronger to improve my power over time and take a while to be able to beat all 8 regions").
    - WHY IT WAS EASY (found with tools/rpg_sheet.gd on his Nov 21 backup and tools/rpg_balance.gd `player`): the stats
      ramped from 1 to about 35 in his first 8 days (`ramp(days)` and points for sets), and a stat barely moved a fight:
      offence was (20 + stat + gear) x (1 + 0.03 per level) and HP was mostly 8 a level, so 16 points under the road's
      stat cost 16% of the damage while levels, gear at +10 (x6 a line), relics and items made it up.
    - STATS ARE STRENGTH (`RpgStats`): a body stat = 1 + `STR_PTS` 95 x (the blended strength score - `STR_FLOOR` 0.1) /
      0.9, no ramp, no points for sets (`body_raw` ignores days and work; the sheet's lines say "Strength for your body
      weight (192 lb): 54% of elite"). An anchor is for a lifter of `ANCHOR_BW` 80 kg, times (bw / 80)^`BW_POW` 0.67 at
      the bodyweight of the set's day (`bw_scale`; before the first check-in, the first check-in; none at all: 80, so
      nothing is scaled). Traits: the best pace, the longest run and the hardest send count at once (no ramp); the
      counts (runs, km, sends, pages, PT sets, days) are as they were. His Nov 21 log: legs 53, back 46, shoulders 46,
      grip 43, arms 33, endurance 28, speed 19, chest 15, core 4.
    - STATS DECIDE THE FIGHT (`RpgDefs`): offence = (`OFF_BASE` 8 + `OFF_STAT` 2 x stat + gear) x (1 + `LEVEL_STEP`
      0.015 a level); HP = `HP_BASE` 60 + `HP_LEVEL` 4 a level + 2.5 endurance + 1.5 legs + 1.5 core; every stat counts at
      least `FIGHT_FLOOR` 10 in a fight (`RpgHero._assemble`; `ref_side` too); `STATUS_PER_POINT` 0.0038 (was 0.005).
      `REF_STAT` = [10, 30, 42, 50, 56, 61, 65, 69] (was 12 to 52): the Rustyard's boss asks for a beginner's logged
      lifts, the Chalk Cliffs a solid intermediate, Titan's Rest near the elite. Foes are still solved from the reference
      hero, so its road and every band of rpg_sim_test hold (78/78).
    - Where he stands (`rpg_balance player`, PLAYER_RAW = his Nov 21 sheet, gear x0.75): regions 1-2 easy; the region 3
      boss 25% at the road's level, 65% with a day's boost; region 4's 13% / 63% with a boost / 90% with five levels more;
      region 5 and 6 bosses 0-3% unless levels, the reference's gear AND a boost (30-45%); 7 and 8 out of reach. Getting
      stronger (a heavier best, a second and third movement for a part, the chest and core he barely trains) is the way on.
    - A FRESH START, ONCE (`RpgSave.SEASON` 2, `RpgSave.new_season`, called by App.parse_saved): a Realm played under the
      first season (no "season" key) starts again: fighter XP, ore, skills, gear upgrades, stages, everything; opened
      stays true, `prefs` and `hints` carry over. The whole old Realm is kept in `saved.rpg.past` = {season, save (as it
      was), level, stages, stars}: nothing is lost (it could be put back). Gear and companions come from the main game
      and are untouched. Never twice. The front page's news card is `NEWS_ID` "news_4" (a new season, real strength,
      bests count at once, a longer road). `RealmHero.STAT_FROM` says "a heavier ..." instead of the lift kinds.
    - Tests: rpg_stats_test (the curve, body-weight scaling, no points for sets), rpg_save_test (the new season),
      rpg_battle_test, rpg_foes_test; every Realm suite passes.
- Reading: the page of an EARLIER day (2026-11-27, "Allow me to go back to previous day to put what page I
  ended on... I can add pages but then game gets confused about the following day"). `Books.set_page_on(b,
  page, day)`: the day starts where the last logged day before it ended, and the next logged day after it
  now starts on this page (deltas per day); `App.set_book_page(id, page, on = "")` moves each affected
  day's reading. The Hero tab's reading card has a Today / Yesterday / weekday track under the page box
  (`BookView.day_row`, meta `book_day`; `BookView.days_back` goes back to today after a save).
- The Hero tab's level tiles open a sheet (2026-11-27, "click on the main boxes (reading, running etc) on
  hero page to go deeper"): `ui/screens/discipline_sheet.gd` (no class_name; `open(d)` for lift / climb /
  run): level and XP bar, four headline tiles, the same card Journey -> Stats shows (`JourneyScreen.lift_card`
  / `run_card` are static now), week bars, the last five sessions, "Log one" and "All stats". The tiles
  used to open the log form; `Parts.stat_tile(d, level, tap)`. Test: `tests/discipline_sheet_test.gd`.
- Progress photos on the iPhone (2026-11-27, "could not load image... when I try to take picture for progress
  pictures or take one from my photos"). Never reproduced: on the PC every kind of file went through. What
  was certain: the page had handed the game the RAW file (it does that when its one way of drawing the
  picture failed), and the game cannot open a HEIC or a camera's full picture. `web/tt.js` `ttFile.pick` with
  `maxSide` now makes the JPEG three ways in turn (`<img>` from the file's blob link, `<img>` from the file
  read into a data: link, `createImageBitmap`), each at maxSide, then 1024, then 640; only when all fail
  does it look at the raw file, and it hands that over only if it is a JPEG / PNG / WebP of 6 MB or less,
  else it says why (`cb(name, b64, why)` -> `WebFiles.last_error`; the toast "Could not use that picture:
  ..."). `window.ttFile.last` says what became of the last pick (kind, size, each step tried):
  Settings -> Phone app shows it as "Last photo: ..." (`WebFiles.last_pick`, meta `last_pick`). ASK FOR A
  SCREENSHOT OF THAT LINE if photos still fail. Tried in the browser with made-up files (a 12 MP JPEG, one
  with no type, a PNG, a HEIC, garbage, and with each way forced to fail): `HTMLInputElement.prototype.click`
  replaced so the chooser "returns" a file. Test a rebuilt page with the browser's copy of tt.js refreshed
  (`fetch('tt.js', {cache: 'reload'})`): it is cached.
  - Still failing on the iPhone 2026-11-28 ("Can upload the first (usually front view) but then the other 2...
    'couldn't load image' regardless of if I take photo then or choose from library"); three in a row worked in
    Chromium. Best guess: memory (an iPhone keeps a decoded 12 MP photo, ~48 MB, until it gets round to it).
    `ttFile.read(file, maxSide, cb, done)` (the pipeline, out of `pick`) now lets go of every decoded <img> at once
    (`free`), shrinks canvases in a `finally`; `ttFile.again(maxSide, cb)` reads the picture picked last again
    (`ttFile._file`). The game (`LogBodyForm._photo_arrived`, PHOTO_SIDE 1600, PHOTO_SIDE_SMALL 900) forgets the
    photo textures before a pick (`App.forget_photo_textures`), and when a picture does not go in it is tried once
    more at 900 (`WebFiles.again`); only then the toast, which now ends in the page's notes (`[...]`, the same as
    "Last photo:"). Tried in the browser: three photos in a row; a failure retried smaller and went in; both
    failing gives the toast with its reason. NOT tried on an iPhone: ask for a screenshot of that toast if it fails.
  - The screenshot came (2026-11-28, still the build before that: "Could not read that image (jpeg, 373 KB)"): the page
    HAD made a good JPEG; the GAME's import failed. It used to open it (1600 px), shrink it with Lanczos (a float buffer
    of 1280 x 1200 x 3) and encode it again: tens of MB of the WebAssembly heap for a moment, which an iPhone may refuse
    once a photo or two are already shown (the first went in). Now the page makes the JPEG at the size photos are kept
    at (`LogBodyForm.PHOTO_SIDE` 1280 = `App.PHOTO_MAX_SIDE`) and `App.import_photo_bytes` stores a JPEG no longer
    than that AS IT IS (`WebFiles.jpeg_size`: the size from its header, SOF0-2 and an end marker; nothing decoded);
    anything else goes the old way. `App.photo_error` says why an import failed ("it could not be saved (error N)",
    "the game could not open it (WxH)"), and the toast uses it. Tried in the phone build at phone size: a 4032 x 3024
    camera-sized file picked three times in a row, all three in, the heap unchanged. Test: `tests/photo_test.gd`.
    `main.debug_do("photo_in")` imports base64 left in `window.ttIn` (the way a picked photo arrives); the heap is
    `engine.rtenv.HEAPU8.length`.
  - `sw.js` (tools/build_web.py) now fetches every file with `cache: 'reload'` when a new build installs: two
    builds published minutes apart could leave the newer worker holding the older build's files.
- The Hero tab's lifts, cleaned up (2026-11-27; the user: "a jumbled mess and hard to look and see and
  differentiate different types of lifts and ways that you can beat those types of lifts that day"; "today I
  did Bayesian curls for the first time... it says I beat my lift for that day, even though it was my first
  one, and underneath it has the last time I did reclined curls"; "in the history of a lift it says you beat
  something that day, but the date says a week prior").
  - THE BUG: `Missions.beat_any` counts a lift done for the first time as beaten (on purpose: the "Beat it"
    MISSION is done by trying a new variation too), and the Today row printed it as "DONE · BEAT IT". The row
    now asks `TodayView.done_words(done_name, sessions, today)`: the lift done (movement AND variation)
    against ITSELF before today: "DONE · FIRST TIME" (blue), "DONE · BEAT LAST TIME" / "DONE · RECORD"
    (green), "DONE · SAME AS LAST TIME", "DONE · LIGHTER THAN LAST TIME" (meta `today_done` = first | up |
    same | down), then TODAY (its sets) and LAST (the sets it is compared with, and when). Done another
    way than planned: a line "Planned: <lift>. Done another way, so it counts." The mission is unchanged.
  - THE LIFT PAGE when the lift was not done today (and not opened from a session or the note): ctx
    `past`; a line "Not done today. Your latest time was Fri, Nov 20, against the time before it." (meta
    `lift_past`), the versus card and the set table say LATEST / TIME BEFORE (not THIS TIME / LAST TIME),
    the verdict and the records card name the day ("Fri, Nov 20: a new record!...").
  - THE TODAY ROW (`TodayView._lift_row`, meta `today_lift` = the planned name): the stripe is the BODY
    PART's colour (green once done; a focus lift's muscle), the part named in its colour on the second line
    (meta `today_part`) with why it is likely; not done: LAST (sets · when, meta `today_last`), AIM (meta
    `today_aim`), the warm-up; then "OR ANOTHER WAY": each way a chip WITH ITS OWN AIM ("Dumbbell · aim 3×9
    @ 60 lb", "Push-up · new to you"; meta `lift_option` as before). STUCK is not shown on a done row.
  - THE VARIATIONS on a lift's page (`JourneyLifts._variation_chips`, now a vbox): "YOUR VARIATIONS", a row
    each (meta `variation_row`, `variation_here`): name, "3 times · Nov 20", "Last: 3×10 @ 11 kg"; a tap
    opens that variation's page; then "NOT TRIED" chips (a few, "+N more").
  - Walkthrough `tests/shots/curls.gd` (`new` data, also `--fingers`): the user's case, end to end.
- Searching for and naming exercises on the phone, and a page that keeps its place (2026-11-27; the user: "the
  keyboard gets in the way of what you're trying to see come up if you're searching"; "when I change/edit/remove
  a set and exercise the log page jumps around in a weird way and you have to rescroll a bunch").
  - THE SEARCH FINDS THE WHOLE LIBRARY: `LiftLibrary.search(query, mine, limit)`: the player's own lifts first
    (in their order), then every movement and variation of the library (`search_index`: the movement's,
    the variation's and the other names' words); every typed word must meet a word of the name
    (`word_hit`: whole 3, start 2, inside or one typo in a word of five letters or more 1). The Log tab's
    "Add exercise" (`LogLiftEditor._fill_chips`) uses it when something is typed. Before, only the
    player's lifts and a short default list could be found: a Bayesian curl never done could not.
  - THE KEYBOARD: `WebKeys._reveal(c)` (after `_hold`, and again `SETTLE_SEC` 0.45 later) moves the page so
    the box being typed in can be seen: a box with meta `type_top` (the exercise search, an exercise's name)
    right under the typing bar, so its matches show between it and the keyboard; any other box only when the
    keyboard would cover it. `WebKeys.room()` = [top, bottom] of what is left to see, from `ttKb.room()`
    (web/tt.js: the typing bar's bottom, `visualViewport`), else `KEYBOARD_SHARE` 0.42 of the screen. A page
    too short to scroll that far gets a spacer (meta `kb_spacer`) until the typing ends.
  - KEEPING THE PLACE: an exercise added from the list keeps the SEARCH BOX where it was
    (`UiScreen.hold_anchor_id`, set by `LogLiftEditor.add_exercise`; the search box's `anchor_id`
    "log_search"): the chip tapped is gone after the rebuild, so the page had nothing to hold and the new
    card pushed the search (and, with the keyboard up, its list) down out of sight. The picker's head says
    "Add exercise · N in this workout" (meta `picker_count`), since the new card is above, out of view.
  - A BUG FOUND ON THE WAY: a text box that already had the game's focus (left by a redraw) opened no keyboard
    when tapped (a tap brought no focus change, and WebKeys only listened for one). `WebKeys.finger_on` now
    holds such a box at once.
  - Tried in the phone build at phone size (2026-11-27): the search, tapped half way down the page, went to
    just under the typing bar; "curl" showed 11 curl variations under it, above the keyboard's share;
    tapping one added its card and closed the keyboard.
  - The jumping itself was NOT reproduced: set taps, a set's cross, a weight's +, an exercise's cross all
    keep their place with finger events on the PC (`tests/shots/logjump.gd`) and in the phone build in a
    phone-size browser. The search-and-add path above is the one found that moved the page.
- THE "BUILD ALL" BATCH (2026-11-27; I listed 20 ideas for logging, tracking, progression and missions and the
  user said "Build all"):
  - Set ticks (Log tab): a set's number is its tick (`LogLiftEditor._tick_key`, metas `set_tick` "i:j", `set_done`;
    `Kit.tick_box` 20 px, 18 at finger sizes). `toggle_set_done`: an empty set is filled from last time first; a
    tick touches a planned lift; the first tick starts `LogLiftEditor.started` (kept in the draft as "started").
    Draft set field `done` (never saved). The card's edge is the muscle's colour (`_edge_color`: quiet while
    planned, green once every set is ticked; `JourneyLifts.part_color`). Finish asks about sets with reps left
    unticked in lifts that were being ticked (`LogSessionForm._ask_unticked`, metas `unticked_sheet`,
    `unticked_key` all | only). The badge slot beside a set is in a clipping Control that asks for no width:
    a set row can no longer widen the page.
  - (REMOVED 2026-11-30: NO TIME IN THE APP) Workout length: with no time typed, a new lift workout of today gets the time from its first tick to now
    (`LogSessionForm.auto_duration`, 5 min to 5 h), in `draft()`, so the XP preview has it too.
  - The aim on a card (`_aim_of`, meta `aim_line`) with a Fill key (`fill_aim`, meta `fill_aim`): `App.aim_for(name,
    both)` = the day's plan's aim when the lift (or a way of a planned lift) is planned, else one step past its
    last time (`LiftLibrary.stats` cached on `saved.updatedAt`). Plates on a barbell card (`_refresh_plates`, meta
    `plates_line`, `Plates.text` of the heaviest set).
  - The card's More key (meta `more_key`) opens `LogLiftMenu` (ui/screens/log_lift_menu.gd, sheet meta
    `lift_menu`): a superset with the next lift (`superset_key` link | unlink | leave), a note for next time
    (`lift_note_box`, `lift_note_save`), how hard it was (`effort_key` "" | easy | hard | fail), then Swap for
    another way (`swap_ways`: Missions.options_for, then the movement's library variations, 6 at most; rows meta
    `swap_way`; `LogLiftEditor.swap_exercise` keeps its place, its number of sets, the superset and "planned").
  - Supersets: draft field `ss` (a group number); exercises next to each other with the same `ss` are a
    superset (`linked_next`, `_group_labels` "A1", "A2", "B1"...; `link_next`, `unlink`, `_tidy_groups`). A line
    between linked cards (meta `superset_line`), a tag on the card (meta `superset_tag`), and after a tick a toast
    "Next: <lift>, set N". Saved on the exercise as `superset: "A"`; `effort` likewise. Both are shown in a
    session's sheet (`SessionView._lift_row`: metas `session_superset`, `session_effort`) and the effort in the
    training summary's day by day list. Neither changes any aim or XP.
  - Notes per lift: `game/lift_notes.gd` (`LiftNotes`), STORED in `settings.liftNotes` = {normalized name: {name,
    text, at}}; `App.lift_note`, `set_lift_note`; shown on the card (meta `lift_note`); `App.rename_lift` moves it.
  - Heavy and light days: `LiftTrend.RANGES` {heavy [6, 8], light [10, 12]} (a side for L+R). `next_range(sets)`
    (after 9 or fewer reps a side: light, else heavy). `Missions._tag_ranges` tags the planned sets of a lift whose
    `mode` is "build" (and of every way of it) with `range`, like Sides tags `sides`: COPIES, never the log; every
    place that makes an aim through `next_target` follows (`_range_target`: same range as last time = double
    progression inside it; the other range = the weight the best set's estimated 1RM gives for the range's bottom,
    `switch: true`). `LiftTrend.aim_cap(t)` ("HEAVY DAY · 6-8", "AIM · L+R"). Off with `settings.repRanges ==
    false` (Settings -> Training focus, meta `rep_ranges`). Kept muscles, PT, bands, holds, bodyweight: never.
  - Try a change: `Missions._mark_rotation`: a lift done the same way ROTATE_AFTER (6) times in a row whose
    movement has another way offered gets `rotate` (that way) and `rotateRun`; only the longest run of the day
    keeps it. The Today card's chip says "TRY A CHANGE" (meta `rotate_option`). A suggestion only.
  - Goals with a date: `game/lift_goals.gd` (`LiftGoals`), STORED in `saved.goals` = [{id, lift, kg, reps, by,
    at, start, done}] (kept by `parse_saved`, in `SaveMerge.RECORD_LISTS`). Reached by a set of at least that
    weight for at least those reps on or after `at`; `status` forecasts from a straight line through the lift's
    daily best estimated 1RM of the last 56 days (said as an estimate on screen). `App.add_goal` (MAX_OPEN 8),
    `remove_goal`, `_goal_events` (in `commit_sessions`: marks it done, a reel card "goal"). Screens
    (`ui/screens/tracking_views.gd`, `TrackingViews`): a lift's page has the Goal block (`goal_block`, metas
    `goal_add`, `goal_row`, `goal_remove`) and the sheet (`open_goal_sheet`: weight, reps, 4 / 8 / 12 / 16 weeks;
    metas `goal_sheet`, `goal_weeks`, `goal_save`); the Hero tab has a GOALS section after Coming up (section
    `lift_goals`) once one is set.
  - The workout's receipt: `App.receipt_of(session, events)` adds a reel card "receipt" to a single lift
    workout (`ResultsOverlay._receipt_card`, meta `reel_receipt`): the muscle map of that workout, each muscle's
    sets today and its 7 days against the target, the sets, weight moved, time and records.
  - `game/training_report.gd` (`TrainingReport`, pure): `weekly_sets` (the sets of the 7 days ending each of the
    last 8 weeks, a muscle with a target each; `ui/charts/dose_weeks.gd` `DoseWeeks` draws a muscle's bars against
    its band), `streak` (Monday-weeks in a row with every built muscle at its least; badges Bronze 3, Silver 6,
    Gold 12, Platinum 26), `lift_report` (best of the last 28 days against the 28 before: up, down, stuck by
    `LiftTrend.plateau`, holding, new; PT and stretches left out), `body_trend` (a 7-day average, the change a
    week from a straight line of 28 days, the main lifts meanwhile). Screens: Journey -> Stats' "SETS A WEEK · 8
    WEEKS" (section `weekly_sets`, rows `weekly_part`, the streak row `target_streak`) and "LIFT REPORT"
    (`lift_report`, rows `report_row`); the Weekly sets sheet (DoseView.open) has the streak and the 8 weeks
    (meta `weekly_block`); Journey -> Body has "TREND · 4 WEEKS" (section `body_trend`, metas `body_avg`,
    `body_rate`), over 1% a week down is said to be fast.
  - Missions: one free swap a day (`settings.rerolls` = {date: id}; `Missions.can_reroll`, `rerolled`, `spares`:
    twelve sets, a check-in, any workout, XP hunter; `with_reroll`; `App.reroll_mission`, `reroll_left`; the Hero
    MISSIONS header's "Swap one" link, meta `mission_swap`, sheet `swap_sheet`, rows `swap_pick`). A muscle's week
    (`Missions.challenge_part`: the built muscle furthest short the week before): weekly `tw:<wk>:mus:<part>`,
    its least in the Monday-week, 300 XP. `App.mission_data` now carries `body`.
  - Look: the Log tab's first page is sections (`log_workout`, `log_daily`, `log_misc` with meta `misc_section`);
    Journey -> Stats' Recaps, Training summary, Weekly XP and Consistency are sections too.
  - Tests: `tests/tracking_test.gd`; walkthroughs `tests/shots/logplus.gd` (year, also --fingers) and
    `tests/shots/tracking.gd` (year). picks.gd's "a moment later a tap counts again" now taps the second
    exercise's up key wherever the cards put it (the cards grew).
- THE LOG AND THE HISTORY, TIDIED (2026-11-27, evening; the user: "Go through again and work on visual and QOL
  changes for exercise logging, history sections. Want it continue to look more clean and crisp and easier to use").
  - An exercise card's title: a lift that will be saved under the name shown (one of the player's, or a library
    lift written as the library writes it: `LogLiftEditor._named`) is the movement with its variation as a tag
    (`_name_title`, meta `name_title`, tooltip "Rename <lift>"); a tap brings the name box back (`_rename`: draft
    field `_rename`, never saved) and leaving it puts the title back. A new name keeps the box and its "SAVED AS"
    line. A walkthrough that needs a known lift's name box must tap the title first; find a card by its
    `exercise_card` meta, not by the name box (tests/shots/log.gd does).
  - Last time, the best and the aim in ONE sunken box (`_ref_block`, meta `ref_block`): LAST · <when> with the
    best as a gold word (`best_tag`), the sets (`last_line`), a line, AIM (`aim_line`) and Fill (`fill_aim`).
  - A ticked set's row sits on a green wash (`_set_bg`, meta `set_row_done`; no margins, so a tick never changes
    the row's size).
  - (REMOVED 2026-11-30: NO TIME IN THE APP) The time: a new lift workout of today with no time typed says "Time counts from your first ticked set" /
    "Timing: 12 min since your first tick" (`LogSessionForm._times_itself`, `_time_note`, meta `time_note`) and
    keeps the quick picks behind "Set time" (meta `set_time`, `_show_picks`). The minutes box's placeholder is
    "00" there (it said 45).
  - "From today's plan": the lifts done today go LAST under "DONE TODAY", one short line each with their sets
    (`LogPlanCard._done_row`, metas `plan_done_head`, `plan_done_sets`; still a key, plan_state "done"), no OR
    chips. A row only becomes done when a workout is saved, so nothing moves while one is logged.
  - A workout's row (`Parts.session_row`, used by Journey -> Log, the Hero tab's Recent, the discipline sheets):
    the title with the day's kind ("PULL", only with a training split: `Parts.day_kind_word`) and a "PR" / "2 PR"
    tag (`Parts.pr_count`: the replay's "pr" moments of that day and discipline, cached), a lift's movements on a
    line of their own (`Parts.lift_moves`, meta `session_moves`), then its numbers (`Parts.session_numbers`:
    sets, weight moved, BW reps, time; `Summary.summarize_session` is untouched, parity reads it). Row meta
    `session_row` = the session id.
  - Journey -> Log: a filter track All / Lifting / Climbing / Running / Other (`JourneyScreen.HIST_FILTERS`,
    `hist_filter`, meta `hist_filter`), then a section a week (`week_title`: THIS WEEK, LAST WEEK, "NOV 9 - 15";
    meta `hist_week`; the count and XP at its end), `HIST_WEEKS` (6) at a time and "Show older weeks" (meta
    `hist_more`). It used to be a date heading over every workout, all of them at once.
  - A workout's sheet (`SessionView.open`): the date is the title (meta `session_sheet`), the name with its kind
    and PR tags, number tiles for a lift (`SessionView.lift_tiles`: sets, reps, weight moved, minutes; meta
    `session_tiles`), and "WHERE THE XP CAME FROM" as a plain list (meta `xp_parts`; it was brown chips).
  - Walkthrough `tests/shots/tidy.gd` (year data, also --fingers).
- PROGRESS COUNTED THE WAY IT IS EARNED (2026-11-27, night; the user: "History still is weird. Same line graph for
  doing an extra rep at same weight. Progress doesn't feel important. Do a deep dive into this, you keep making small
  unsatisfying changes"). What the deep dive found: the game's own aims are double progression (a rep more at the same
  weight, then a step heavier), but nearly every screen measured a lift by its HEAVIEST SET: eight workouts that each
  added a rep at 60 kg drew a flat line ("+2.5 kg since Oct 18" for twelve workouts that all beat the one before), flat
  spark bars, no "new best" ring on the calendar, a flat line on Journey -> Stats' lifting card, and the reel said
  nothing (the rules only call a heavier set or a higher estimate a record). Only Compare saw the rep.
  - `game/lift_progress.gd` (`LiftProgress`, pure, REAL numbers only): a day's `key` = {rung, reps}: the rung is the
    heaviest weight (a band's level, a hold's seconds, 0 for bodyweight) and reps are every rep AT that rung. `cmp`:
    a higher rung wins, else more reps there. `days(history)` (oldest first: beat / record / rung_up / reps_up /
    rung_index), `ranks` (bar heights that climb with every gain), `summary` (beat, streak, best_streak, rungs, the
    current rung's first and last reps), `change(sets, before, fmt_rung)` ("+1 rep at 62.5 kg", "New rung: 62.5 kg", "2
    reps short of last time"), `beat_counts(sessions)` ({session id: {beat, of}}). Unit test: `tests/lift_progress_test.gd`.
  - `ui/charts/rung_chart.gd` (`RungChart`): a STAIRCASE. Every workout is a bar; each weight is a step (the heavier,
    the higher: `_height_of`, the distinct rungs `levels`) and the reps fill the bar within its step, so a rep more is a
    taller bar and a heavier weight lifts it a whole step. Bands behind runs of one weight with the weight on top (gold
    with an arrow for a new one); green = beat the time before (a gold top when it beat every day before), gold = a step
    up, grey = the same, orange = short; the reps over each bar; a dashed blue bar "next" = next time's aim
    (`LiftTrend.next_target` of the newest sets, not for PT).
  - The lift page's Progress view opens on "Beat it" (`LiftViews.metric_options`: value "rungs" first for every mode;
    kg lifts: Beat it, Top set, Est. 1RM, Moved: "Reps" left kg lifts) = `LiftViews._rungs`: three tiles (beat last time
    N of M, steps up "60 kg to 62.5 kg", reps on this step "+3"; metas `progress_beat`, `progress_steps`,
    `progress_gain`), a banner (streak "Beat last time 11 times in a row", meta `progress_banner`), range chips, the
    chart (meta `rung_chart`), a legend and how to read it; then `_tail` (records, rep ladder) as under every metric.
    `LiftViews.rung_fmt(mode, wu)` says a rung.
  - Journey -> Stats' lifting card: the step chart of the chosen lift (last 16 workouts, meta `stats_rungs`) with "N of
    M beat last time" and "N steps up" tags; it was a line of the heaviest set.
  - The reel: `App.beat_event(session, others)` -> a "beat" card after a lift workout where something beat the time
    before (`ResultsOverlay._beat_card`, meta `reel_beat`, rows `beat_row` = up | same | down): "+1" plate, "You beat
    last time on every lift!" / "2 of 3 lifts beat last time", a row per lift with its change (gold for a new step or a
    best ever). Level-up sound and confetti; a shake and fireworks when it holds a new step or a best ever (`big`).
  - Lists: spark bars (the session sheet's exercise rows, Journey -> Lifts) use `LiftProgress.ranks`; the Logbook
    calendar rings every best-ever day (`LiftTrend.calendar` reads `LiftProgress.days`); a workout's row in the history
    and on the Hero tab has a green "▲ 2/3" tag (`Parts.beat_of`, cached; meta `session_beat`), and its sheet a banner
    "Beat last time on 2 of 3 lifts" (meta `session_beat_line`).
  - REP RECORDS (the same night, the user: "you want to see your heaviest go up and that when you go for reps you can
    do more at a given weight, that's how you show progress"): `LiftProgress.rep_records(sets, before)` = more reps
    in one set at a weight than ever before at that weight or heavier, only where that weight (or heavier) was done
    before (a new weight is the rules' weight record), working sets only (`WORKING_SHARE` 0.8 of the day's top: a
    warm-up is none), not for holds. `days()` rows carry `rep_records`; `best_reps(history)` = the most reps in a set
    at each weight, heaviest first. The reel: `App.rep_record_event` -> a gold "REP RECORD" card ("Bench Press: 10
    reps at 62.5 kg", "Most ever at that weight was 9"; `ResultsOverlay._rep_card`, meta `reel_reprec`; the PR
    fanfare, fireworks). The chart: a gold star and a gold number over a day with one. The Beat it view: "BEST REPS
    AT EACH WEIGHT" (`LiftViews._best_reps_card`, section `best_reps`, meta `rep_table`, rows `rep_row` =
    "<weight>:<reps>", a gold NEW on the latest workout's). History rows: a gold "REP PR" tag (`beat_counts` "reps",
    meta `session_rep_pr`).
  - NOT changed: the rules (records, XP, trophies, parity), the Compare view, the lift report (it goes by the estimated
    one-rep max, which rises with reps too). A new screen that shows how a lift is going must use LiftProgress, never
    the heaviest set alone.
  - Walkthrough `tests/shots/rungs.gd` (`new` data, also --fingers): a bench press done by double progression; the
    progress, journey, detail walkthroughs now open Progress on Beat it and press Top set for the line.
- DAILY CHALLENGES ARE RECORDS TO GO FOR (2026-11-27, night; the user: "Make sure those get built into daily
  challenges. The whole goal is to give me variation to either increase weight or try to put up more reps at a weight
  I've done before... Daily challenges are boring right now, they don't give me things to work at like that. Do a big
  dive into those and make them give me some variance and things to think about trying when I go to gym"). The "Beat
  it: <lift>" missions (beat last time) are GONE; the Today card's AIM is still last time + a step.
  - `game/challenges.gd` (`Challenges`, pure): `options(lift, history before today (newest first), today, step_kg,
    fmt_w)` -> up to 3 records to pick from, rotated by a seed of the date and the lift so the days differ:
    `heavier` (the heaviest weight + a step, for its reps there - 2, 1 to 8), `reps` (one more rep in a set than ever at a
    working weight done before: the last workout's top weight every other day, else one of the heaviest few),
    `ladder` (the best for N reps + a step, N of 1, 3, 5, 8, 10, 12 whose best is BELOW the heaviest weight);
    bodyweight `set_reps` / `day_reps`, bands `band` (the next band) / `reps`, holds `hold` (+5 s). Each has a title,
    words, what it beats (`sub`), a short `chip` and a `tip` (`TIPS`, something to try). `hit(o, sets)`, `hits`,
    `any_record(sets, before)` (a rep record or a heavier set than ever). Unit test: `tests/challenges_test.gd`.
  - Missions (`Missions.daily`): for the BEAT_MISSIONS (2) likeliest non-PT lifts a "<Movement> challenge" (id still
    `t:<date>:beat:<lift>`, 250 XP, `challenge: true`, `options`, `hit` = the types done, "other"): done by hitting any
    option on the lift itself, or on another way of the movement by beating its last time / doing it a first time
    (`beat_any(..., exclude)`: the planned lift itself must set a record). A lift never done keeps the old words.
    "Record hunter" (`t:<date>:records`, 150 XP): any record on any lift today. Weekly "Record week"
    (`tw:<wk>:record`): RECORDS_A_WEEK (3) records, one per lift a day. `morning_text` lists "Challenge, <lift>: ...".
  - Screens (2026-11-28: the CHALLENGES section was merged into the Today card's lift rows, see "GOALS, ONE WORKOUT
    LIST, LOCK-IN"; what follows is how it was): the Hero tab's CHALLENGES section right under TODAY (`ChallengeView.section`, section `challenges`; a card
    a challenge, meta `challenge` = its id: the lift, "PICK ONE", a row an option (meta `challenge_option` = type,
    `challenge_hit`) with its icon and colour (`ChallengeView.look`: gold up arrow heavier, green plus rep record, blue
    crown best for N), a tick, "Try: ...", and its Claim key (meta `challenge_claim`)). MISSIONS no longer lists them.
    The Log tab's exercise card (a workout of today, a lift in the log): a "TRY" row of keys (`LogLiftEditor._refresh_try`,
    metas `try_row`, `try_key` = type, `try_hit`; `App.challenge_options(lift)`, cached): a tap puts the record into the
    next set not ticked (`_use_try`), and a key lights up the moment the sets do it (burst, the PR sound, a toast, once).
  - Walkthrough `tests/shots/challenges.gd` (year data, also --fingers); the home walkthrough's section order has
    "challenges" after "today".
- THE WORKSHOP LOOK, the whole game's look since 2026-11-27 (night). The user, after the first mock-ups (Kit.look
  variants of the old blue panels): "Those look barely different... It's the blue boxes over slightly blue background...
  STOP. Completely new direction... Go find some games online of some idle games or some rpg games... and look at their
  menus". Four HTML mock-ups were made from real game menus (Idle Slayer, Stardew, Loop Hero, card-table and cozy
  styles); the user picked the first: "Let's go with #1". Kit.look, its four variants, Settings' "Look (trying out)"
  and the theme picker are GONE; there is one theme.
  - Colours (`ui/pal.gd`): the page is dark planks (BG #2b1a12), windows are sand parchment (PANEL) in wooden frames,
    rows and cards on them cream paper (PANEL2), TEXT dark ink, MUTED brown ink, `Pal.CREAM` words on wood, keys, the
    page and dark wells, `Pal.GOLD_TEXT` gold numbers there. `Pal.MATERIALS` = the mock-up's materials as rings (wood,
    plate, board, slip, card, note, chip, track, well, cap, slot), `Pal.BLOCKS` its keys (green, gold, red, orange,
    wood, purple, blue, tan), `Pal.SHADOW`. `Pal.apply(any id)` sets the one theme: an old save's "theme" is ignored.
  - Boxes (`ui/pix_box.gd`): `PixBox.nine(rings, fill, opts)` (a port of the mock-up's canvas 9-slice: rings outside
    in, a ring a colour or a bevel `bev(lit, shade)` or `sides(t, l, b, r)`, nipped corners `cut`, rows `below` (a
    key's lip, a shadow), `gap` (a pressed key sinks)); every box carries meta "bg" = its fill. `make()`, `panel()`,
    `well()`, `button_set()` keep the old API (120 calls took the look at once); `material(name, opts)`,
    `window()`, `block_set(face, pad_h, pad_v, lip)` (a Pal.BLOCKS name or any Color), `block_colors`, `dark_words`,
    `slot(color, small)`, `planks()` (the page's tile).
  - Cards (`ui/widgets/card.gd`): a card on the page is a WOODEN WINDOW (sand inside a 14 px frame, a shadow); inside a
    window, a sheet (meta `tt_paper`) or another card it is CREAM PAPER; on the page but in a grid or a row (stat
    tiles) paper with a shadow (`_tile`); decided in `_enter_tree`. `Kit.section` = a window whose frame is drawn
    (`_draw`) from half way down its head, so the SIGN (a plate in a deep shade of the section's colour, the title in
    cream pixel letters, `Kit.sign_box`) sits on the frame's top edge; `right` is pinned on a paper note; the line
    inside the frame is the section's colour. `Kit.row` = a cream slip (the stripe down the left edge is gone; `stripe`
    is ignored, `tint` tints the slip).
  - Keys (`ui/kit.gd`): `Kit.button` variants are blocks: primary gold, good green, danger red, ghost tan, "blue",
    "orange", "purple", and the default (secondary) wood. `Kit.key_words(b, face, px)`: dark ink on a light face (gold,
    tan), cream with a dark outline (`outline_for(px)`) on the others. Chips: tan, the active one a key in its colour.
    `Kit.tag` / `icon_chip` / `disc_tag` / `pill`: small bevelled tags, words by `Kit.on_color`. `choice_track` and
    Segmented: a dark track, the picked key raised. `tick_box` / `pips`: green keys and pale paper boxes
    (`Kit.empty_box`). `sub_head`: a colour square, brown words, a dotted rule (`DottedRule`). `badge`: an icon in a
    framed slot. `coin_pill`: gold numbers in a dark cap. `Kit.outlined(text, px, color)`: cream words with a dark
    outline. Inputs and steppers: dark wells with cream numbers, tan -/+ keys. Bars: a dark inset track. Sheets: a
    wooden window sliding up. Tooltips: a note.
  - The shell (`main.gd`): the planks tile behind everything (the sky, ui/backdrop.gd, was deleted), side margins 8,
    the tab bar a wooden board with each tab's icon in a framed slot (the chosen one lifted, its ring the tab's colour,
    its name gold) and the Log key a big green block. The Hero tab's top bar (`HomeScreen._top_bar`, meta `top_bar`): a
    board with the hero's face (the top of `Art.hero_texture`) in a gold slot, LV on a gold key, the name and title in
    cream, the coins, the settings key and the hero's XP bar; the hero card below no longer repeats the level.
  - READABILITY (`ui/ink.gd`, `Ink`, added by main.gd): the screens were written for light words on dark panels and set
    many colours by hand, so every Label, flat Button and pixel-font caption that enters the tree is checked a moment
    later against the surface under it (`Ink.surface`: the nearest ancestor with a fill: a StyleBoxFlat's bg_color, a
    box's meta "bg", a ColorRect, meta `ink_bg`; see-through fills blended; the page at the root). Under MIN_SMALL 4.2
    (MIN_BIG 3 for 18 px or bold 15 px, MIN_PIXEL 4 for pixel letters) the colour moves towards dark ink or cream
    (whichever reads better): plain words (chroma under NEUTRAL) and words that need a big move all the way, coloured
    words only as far as needed. Skipped: an outline of 3 px or more, meta `ink_keep` on it or an ancestor, a colour
    set again after the check (call `Ink.check(node)`). A control that DRAWS its own surface under words must set meta
    `ink_bg`; a caption that sits across two surfaces (a bar's numbers) gets `ink_keep` and cream with a shadow.
    `PixelFont.rect` leaves metas `pf_text`, `pf_color`, `pf_shadow` so Ink can draw it again; a dark caption gets a
    faint light shadow.
  - The Today card as in the mock-up: `TodayView._day_head` (a calendar in a slot, the date big, the kind of day or
    why under it, "REST DAY · ..." on a day called rest), Start / Continue workout (a green key) right under the body
    row, and each likely lift (`_lift_row`) a slip with the body part's icon in a slot ringed in its colour
    (`TodayView.part_icon`: the Realm's st_* icons), the lift and how it stands in the middle, and a block on the right
    (`BLOCK_W` 100): ORANGE with the aim's numbers big and "AIM @ 85 kg" under them (`_aim_block`; blue for a first
    time, the PT colour for PT) or GREEN "DONE" with the sets done (`_done_block`). The blocks carry `done_tick` (and
    `today_aim`); the done status is a tag (`today_done`). A section's sign is centred by `SignRow` (ui/widgets).
  - After a review of every screenshot by reviewer agents (182 findings), the shared pieces were tightened:
    `Kit.section_title` (a heading between windows) is a small wooden sign plate with cream pixel letters and a
    dotted rule, never coloured letters on the planks; `Kit.sign_box` stays wood (the section's colour a ring
    inside its rim: a blue tab gave navy plates); windows keep the wood's own dark inner line (no coloured line);
    `Kit.option_chip` is a small tan key (a colour tints its face light: blue = new to you); `Kit.tag_words`:
    cream words with a dark shadow on darker faces, ink on light ones (Ink skips words with a shadow); a
    notice is an untinted slip; a slip tinted blue or cyan stays nearly cream (`Card._row_box`); a disabled
    key keeps solid, dimmed words (`Kit.key_words` font_disabled_color; a half-clear fill over a full outline
    smeared); `Kit._button_icon` switches off the hidden text's outline (it drew a ghost of the words under
    the icon); dark pixel captions have no shadow and Ink drops the shadow of any pixel caption on paper;
    Ink darkens a coloured word in its own hue (`Color.darkened`: gold becomes deep gold, not khaki), flips
    dark words with a dark outline to cream (and light ones with a light outline to ink), and checks a
    RichTextLabel's default colour; Segmented's picked key is orange (not the tab's colour); the tab bar's
    icons are in their colours; `Kit.h1` (a page title on the planks) is outlined cream.
  - Fonts: the mock-up used Jersey 10 / 15 (Google Fonts, OFL). The game still uses its own pixel font for captions
    and Godot's fallback font for words: downloading a font needs the user's OK.
- PREP A DAY AHEAD, AND THE SAME MUSCLES' LIFTS IN THE LOG TAB (2026-11-27, night; the user: "I want to be able to
  plan my workout based on variation and equipment for the next day so I can look ahead at weights, reps, and
  equipment. I can still change once I go to log it, but like tomorrow the plan for me has a bunch of stuff I can't
  use... Add a prep next day plan in the planning/future days area. 2. When logging, add a few recommended other lifts
  that cover the same area at the bottom so that I have to type less").
  - `game/prep.gd` (`Prep`, pure). STORED in `settings.preps` = {date: {lifts: [{name, sets: [{reps, weightKg[, band]
    [, holdSec]}], ss}], at}} (`with_prep` drops days older than KEPT_DAYS 14; `of`, `lifts_of`, `lift_on`).
    `from_plan(plan_lifts, step_kg)`: a prep to start from (each lift the way done last, its next_target aim; never
    done: START_SETS x START_REPS). `plan_lifts(prep, before, today, marks)`: likely_lifts-shaped entries with
    "prep", "aimSets", "ss", "why": "Your prep". `describe(sets, lift, fmt_w)`: "3x8, pick the weight" for a weighted
    lift prepped without one. Unit test: `tests/prep_test.gd`.
  - A PREPPED DAY'S PLAN IS THE PREP: `Missions.day_plan` replaces its lifts with `Prep.plan_lifts` (the game's guess
    and the focus's extra lifts left out; `plan.prepped`), options as usual (the prepped way first). The aim of a
    prepped lift is its prepped sets everywhere: `TodayView.aim_words` ("YOUR PREP"), `App.aim_for`, the challenge's
    `aim`, `AheadView._aim`, the morning text; `Missions.pretend_lift` pretends it as prepped; no rotation hint.
    `LogLiftEditor._prepped_draft`: Start workout, the plan card's keys and `App.pending_workout` bring a prepped lift
    with its sets and its superset (prep groups as 100 + ss).
  - `ui/screens/prep_view.gd` (`PrepView.open(date)`, sheet meta `prep_sheet`): a card a lift (meta `prep_lift`): its
    WAY chips (meta `prep_way`: `_ways` = itself, Missions.options_for, the library's variations, MAX_WAYS 8), LAST
    and BEST, RECORDS TO BEAT (Challenges.options, meta `prep_record`: a tap puts it in set 1), sets as reps / weight
    steppers (metas `prep_reps`, `prep_weight`), + Set, "Superset with next" (meta `prep_ss`; a line between, meta
    `prep_superset_line`), up / down / remove; "Add a lift" (search, or the same muscles: `Prep.area_lifts`, metas
    `prep_area`, `prep_suggest`); Save prep (meta `prep_save`, `App.set_prep`) and "Use the game's plan" (meta
    `prep_clear`). Opened from Coming up: the card's "Prep tomorrow's workout" key (meta `prep_tomorrow` = prepped)
    and each lift day's "Prep this day" / "Edit prep" in the sheet (meta `ahead_prep`); a prepped day says so.
  - The same muscles: `Prep.area_parts(lift_names, kind)` (the day kind's parts and the lifts' own) and
    `Prep.area_lifts(parts, sessions, taken, marks, limit)` (the player's own lifts of those parts, the most done first,
    one variation a movement, then the library's STAPLES; never a movement in `taken`, never PT). The Log tab's
    Add exercise card ends in "SAME MUSCLES · CHEST, SHOULDERS, TRICEPS" and a key a lift (`LogLiftEditor._fill_area`,
    metas `area_caption`, `area_lift`; hidden while a search is typed; not the keys already listed above it).
  - Walkthrough `tests/shots/prepday.gd` (year data, also --fingers).
  - A NEW LIFT TYPED INTO THE PREP (2026-11-28, "when I type in a new lift there's no way to actually add it": the
    search only showed lifts it knew). The add card's box has an Add key beside it (meta `prep_add_typed`, off while
    nothing is typed) and Done / return adds too (`PrepView._on_submit`); a line under the results says what goes in
    (meta `prep_new`: "New lift: tap Add. It is saved as March, variation Band.", "Not one of these? ...", "... is in
    this prep already."). The name is `Prep.typed_lift(typed, own)`: the Log tab's filing (App.absorb_pt: a lift of
    the log keeps its name, else LiftNames.resolve), a "(PT)" tag dropped, so the prep and the workout saved from it
    name the lift the same (`known` also when resolve comes back with one of the player's lifts: "db bench").
    Never twice in one prep. An added lift goes in above the add card and `_keep_add` scrolls by as much, keyboard
    up or not; the line then says "Added March (Band) above." (meta `prep_added`). Add taps are ignored for
    `QUIET_MS` 350 after one.
  - Keys held in place in the prep sheet (same day, found by the review: "+ Set" tapped twice in a full sheet put the
    second tap on the new set's minus key): `PrepView._change_holding(meta, value)` rebuilds and scrolls by what the
    key moved (`_keep_key`): "+ Set" (meta `prep_add_set` = the lift) after adding or taking out a set, up / down
    (meta `prep_move` = "<lift>:<-1|1>", the card goes with the finger). A set's cross and a lift's cross ignore a
    second tap for QUIET_MS (`_busy`), since the next row / card comes up under the finger.
  - The phone's keyboard in a SHEET (same day): `WebKeys._spacer` gives a Sheet room under its content
    (`Sheet.set_kb_room`: the pad's bottom margin, counted in `_layout`, so the sheet grows upward, then scrolls; not
    a child of `box`, so a sheet that rebuilds its content keeps it) and the room STAYS until the sheet closes, so
    the tap that ends the typing moves nothing. `_reveal` never puts a box above the top of its ScrollContainer (in
    a sheet that was under the title, out of sight). So the prep's search box comes up under the sheet's title
    with its matches, its Add key and its line above the keyboard; afterwards the sheet has blank room at its foot
    until it is closed. The same for every sheet with a text box (to-do, books, goals, notes). Tried in the phone
    build at phone size (typing bar, Done, Add with the keyboard up and a quick second tap, "+ Set" twice, the
    to-do sheet, the Log tab's search unchanged); not on an iPhone.
- GOALS, ONE WORKOUT LIST, LOCK-IN (2026-11-28). The user: "Still not understanding and liking the daily workout
  stuff. I want it to show the exercises I might do that day at the top, and be able to prep my day from there or from
  the coming up section... I can't prep one for TODAY... Give me a mission for 3 things, and be able to pick and choose
  each a mission ahead of time that gets put into my prep and then into my workout... click on chest fly dumbbell for
  today because that's the equipment I have, and then click on the heavier challenge... with a twinkle or highlighted
  overlay... editable but shows the specific exercises I have missions for"; then "too muddled"; then "Make a way to
  finish or complete each set and rep... locks in that set and then the exercise... maybe changing that boxes color".
  - A GOAL (game/prep.gd) = a Challenges option picked for a prepped lift: the entry's `goal` (Prep.clean_goal: type,
    kind, title, words, sub, kg, reps, band, sec) and its LAST set the record, `"goal": true` (Prep.apply_goal; the
    user, the same day: "It should become the last set not the first... the first 2 sets should work towards it"; a
    set before it that would already meet the goal is eased just under it, `Prep.ease_under`: a step lighter, or two
    reps fewer; a "day_reps" goal marks no set). `Prep.with_goal(settings, date, lift, option, today, plan_lifts, step_kg, last_sets)`
    (option {} takes it off), `Prep.with_way(...)` (the movement's prepped lift done another way, no goal), both making
    the day's prep FROM THE PLAN when it has none; `goal_of`. `with_prep` keeps goals; `plan_lifts` carries "goal".
    App: `prep_goal(lift, option, date)`, `prep_way(planned, way, date)`, `goal_on(lift, date)`, `plan_on(date)`.
    `Challenges.same_option`, `Challenges.WEIGHT_SLACK` 0.02 kg (a weight typed in pounds comes back a few grams off).
  - Missions: `BEAT_MISSIONS` 3 (was 2); a lift with a goal is challenged first and its goal is its first record
    (mission field `goal`); the desc says "Your goal: ...".
  - The Hero tab's TODAY card (TodayView) is ONE list: the day head, the split track, the day's lifts ("TODAY'S
    WORKOUT", "YOUR PREP FOR TODAY" when prepped; the focus's extra lifts first, tagged), then "Prep today" / "Edit
    prep" (meta `prep_today`) and Start / Continue workout, then the body row, try something new, PT, run / climb, the
    chest. Each lift row: "TODAY'S WAY" keys (`challenge_way` = `lift_option` = the way; a tap = App.prep_way; order kept
    by `_stable_ways`), its aim block (gold with a star and twinkle for a goal, meta `today_goal`), and for the day's
    challenge lifts a MISSION strip in the row (`ChallengeView.strip`, meta `challenge`: "PICK ONE" / "YOUR GOAL",
    three record tiles, `challenge_option`, `challenge_picked`, `challenge_claim`; a tap = App.prep_goal, again = off).
    The separate CHALLENGES section is GONE (`ChallengeView.section` / `card` removed; look, chip_text, way_key, strip,
    pick_way stay); MISSIONS leaves out the challenges the card drew (`TodayView.shown_challenges`); "Swap one" counts
    all of today's missions. Coming up has "Prep today" too (meta `ahead_prep_today`). Its card's middle is the Prep
    keys: a test opens the sheet by a day tile.
  - The prep sheet (PrepView) works for today ("(today)" in its title); RECORDS TO BEAT (`prep_record`) set the lift's
    goal (gold, twinkle, `prep_goal`), set 1 gets a gold wash and a star (`prep_goal_set`), a line under the name
    (`prep_goal_line`); switching the way or removing the goal set drops the goal; Save keeps it.
  - The Log tab: `LogLiftEditor._prepped_draft` brings a lift's goal and its set's mark (draft "goal"); a gold MISSION
    banner under the card's head (`goal_banner`; "MISSION DONE" in green once a TICKED set meets it, a cheer), the goal
    set gold with a star (`goal_set` "i:j"), its TRY key lit gold (`try_goal`), the plan card's row a GOAL tag
    (`plan_goal`). `sync_with_prep()`: a kept draft's untouched planned lifts follow today's prep. None of it is saved
    (session_exercises builds sets from scratch).
  - LOCK-IN: a set ticked by its number (draft "done") is a slim green LINE of the same height (`SET_ROW_H` 30, 40 at
    finger sizes; the number key and the line share anchor `set:<name>:<j>`); a tap unlocks it; a locked goal set has a
    gold rim and "GOAL MET" / "GOAL". Every card of a new workout ends in a full-width "Lock in" key (meta
    `lock_exercise`; wood, green and shining once all sets with reps are locked); it locks them and folds the card into
    ONE green bar (meta `exercise_done`, same anchor as the key; "MISSION DONE" in gold when met); a tap reopens it.
    Draft "closed" (kept in draft-lift.json, never saved). The form's head shows "N of M exercises done" with pips
    (`LogLiftEditor.progress_row`, meta `lock_progress`). +1 rep / +step / +1 band / Fill skip locked sets; + Set never
    copies "done". Folding the FIRST card near the page's top cannot keep the bar under the finger (no scroll room).
  - Tests: prep_test, missions_test, dose_test; walkthroughs `goals` (the whole flow: way, goal, prep, workout, save,
    prep tomorrow; year, also --fingers) and `lockin` (year, also --fingers); challenges, today, home updated.
- Also 2026-11-23, found by running the walkthroughs on a Monday:
  - An exercise key of the Log tab's "Add exercise" list wrote the whole variation: a long one
    ("Single arm incline home cable") made the key, the card and so the page wider than the window
    (470 of 440 px). The movement and the variation are now `Kit.clip_fit` labels
    (`LogLiftEditor.CHIP_MOVE_W` 150, `CHIP_VARIATION_W` 120). It only showed on a day the demo
    player had already done the long-named lift, so the long_names walkthrough should also be run
    at normal size, not only with `--fingers`.
  - The bounty walkthrough pretends it is the Tuesday of next week to see last week's recap offered;
    when that Tuesday is in the first week of a month the month's recap comes first. It now takes
    that one as opened.
  - The touch walkthrough set `scroll_vertical = 0` before checking that the page follows the finger
    in parts of a unit; the glide before it had stopped between two units (the page was long enough
    for it not to reach the end), and that part of a unit stayed (`tt_fine`). It now goes back to
    the top with `ts._scroll_to`.
  - The touch walkthrough reveals the Log tab's Deadlift key and the stepper before it taps them
    (2026-11-24: on a Tuesday the day's plan card above them was long enough to push the key below
    the window, and the tap landed on nothing).
  - The demo player trains by the weekday (lifts on Mondays and Fridays), and `ShotHelper.demo_saved`
    logs today too. The `today` and `workout` walkthroughs failed on those days (rows already ticked,
    "Continue workout", the plan full of the demo's own lifts): both now take out the demo's sessions
    of today's weekday first. A walkthrough about the day's plan must do the same.
- Also 2026-11-21: switching tabs kept the old tab's scroll position (the new screen's first build in
  `UiScreen` kept what it found); `main._refresh` now resets it before adding the screen (anchor walkthrough).
- Miscellaneous activities (added 2026-11-16): `game/misc.gd` (`Misc`) is a catalog of
  activities outside the four disciplines; for now one row, `vest_walk` (weighted vest walk).
  A misc activity is a normal session in `saved.sessions` with `discipline: "misc"`
  (`TT.MISC`), a `kind`, `distanceM`, `elevationM`, `loadKg`. "misc" is NOT in
  `TT.DISCIPLINES` (it has no level, rank, quest or boss weakness) but it IS in
  `TT.SESSION_KINDS` and `TT.DISCIPLINE_META` (name "Misc", colour `Pal.MISC`, icons `misc`
  and `vest`). It goes through `Derive._apply_session` like any session (hero XP, boss and
  bounty damage, coins, loot, weekly goal, streak) with three guards there: no `s.xp[disc]`,
  no `byDiscipline[disc]`, no quirks; its totals and records are `state.misc`
  (`Misc.record`), a key that only exists once a misc session was logged, so parity is
  untouched. XP: `Misc.xp_parts` (per km and per metre climbed, times `load_mult`). Adding
  an activity = one more row in `Misc.KINDS` + its id in `Misc.ORDER` (fields "distance",
  "elevation", "load"; `words` / `loadWord` for the phone note): the Log picker's
  Miscellaneous section, the form (`LogSessionForm` with `kind`; `App.open_log("misc:<kind>")`),
  the history row, the Stats card, the reel and the recap all read the catalog. Phone note:
  `vest walk 3km 40:00 10kg`, a `vest 10kg` line under one, and a walk screenshot
  (`ShotReader` kind "walk") all become vest walks; with no weight written the last one
  logged is used (`opts.lastLoadKg`). Tests: `tests/misc_test.gd`, walkthrough
  `tests/shots/misc.gd` (year data).

- Equipped view and hover cards (added 2026-11-16, evening): the Armory's hero card is a
  paper doll: the hero on a `Stage` (`ui/widgets/stage.gd`) with a slot tile on each side for
  the nine gear slots and the companion (`ArmoryScreen._slot_tile`, `DOLL_LEFT` / `DOLL_RIGHT`).
  A slot shows the item by itself (`Art.item_icon_pix`: the mannequin drawn with and without
  the item, the difference cropped; back gear is drawn alone, hands with the forearm, an aura
  round a dark figure). The Armory opens on the "Equipped" tab: one row per slot with where it
  came from and what it does, and an "Active effects" card (`ArmoryScreen.effect_sources`).
  `HoverCard.attach(control, builder, ring, beside)` (`ui/widgets/hover_card.gd`) shows a
  floating card while the mouse is over a control; the builders are `ArmoryDetail.hover_item`
  / `hover_pet` / `hover_empty`, and `ArmoryDetail.item_origin` / `pet_origin` say how and when
  something was obtained (from `state.items[id]` = {at, how, sessionId} and `saved.purchases`).
  Gear tiles of a slot's grid zoom in on that part of the hero (`ArmoryScreen.slot_view`).
  `PixFit` (`ui/widgets/pix_fit.gd`) shows any texture at the largest whole-number scale that
  fits a box. Walkthrough: `tests/shots/armory.gd`.
- Reading (added 2026-11-16, evening): `game/reading.gd` (`Reading`). The log is
  `saved.reading` = [{id, date, pages, createdAt, inbox?}], ONE entry per day; each is a step
  of the replay (`Derive._apply_reading`). It is NOT a session: no boss damage, no loot, no
  workout streak. It pays 2 hero XP a page for the first 100 pages of a day (and coins through
  `Wallet.tally`, `coins.by.reading`), has its own level (`Reading.level`, in pages), a day
  streak, and counts days with both reading and a workout. `state.reading` only exists once
  pages were logged (parity untouched). 16 `read_*` trophies in a new group
  (`Achievements.MORE_GROUPS`; the UI uses `Achievements.groups()`), the owl companion
  (`Pets`, pinned for parity with `Pets.restrict_to`), two pieces of gear (`read_glasses`,
  `read_satchel`). `App.add_reading` / `set_reading` / `import_reading`; unlocks are announced
  as toasts (`App.announce_unlocks`), there is no results reel. UI: `ui/screens/reading_view.gd`
  (`ReadingView.card()` on the Hero tab with +1 / +5 / +10 / +25, `ReadingView.open()` the sheet
  with the bookshelf, the day editor, two weeks of bars and the daily goal
  `settings.readingGoal`), a key on the Log tab, a card in Journey -> Stats, a tile in the
  recap. Phone note: `read 20 pages` / `20 pages` (`QuickLog._parse_reading`, entry kind
  "reading"); an edited line changes the day by the difference (`inbox` map on the day's
  entry). Tests: `tests/reading_test.gd`, walkthrough `tests/shots/reading.gd` (year data).
- The look (2026-11-16, evening): `Pix.classic` picks between the original port (true: what
  `tests/parity_art.gd` sets and compares with the TypeScript renders) and the game's own look
  (false, the default): the reworked face (`HeroBody._draw_head_lit`), `Pix.light()` (parts lit
  from the top left), `Pix.bevel()` (pets, bosses), `Pix.outline_tinted()`, the fuller gym
  (`GymScene._draw_scene_lit`). New drawing code must keep the classic branch pixel-identical.
  Everything is shown at WHOLE-number scales: `Icons.rect(icon, px)` snaps to 16 / 32 / 48 and
  never stretches, `PetView` / `BossView` / `HeroView` / `PixFit` floor their scale. Motion:
  `ui/widgets/fx.gd` (`Fx.shine`, `embers`, `twinkle`, `flicker`), `Kit.floater` ("+20 XP"
  rising from a key), `Kit.purse_pill` (coins count up), glints on thick bars (`Bar.glint`),
  the pixel `Ring`, pets that hop, bosses that float over a shadow, the sky's clouds / stars
  (`Backdrop.SkyFx`), the tab icon bounce and tab fade in `main.gd`.
- The hero, redrawn (2026-11-20, "looks awful, blocky and weird as it gets bigger"):
  in the game's own look (Pix.classic false) the hero is `avatar/hero_figure.gd`
  (`HeroFigure`), a 64 x 70 figure of about 5 heads (Slynyrd's 6-head model shrunk; the
  user's progress photos as the reference for build, hair and mustache). The body is
  parts on a skeleton from the levels (tapered capsules with bulges, ellipses, rows for
  the torso and head), filled pixel by pixel with a surface normal each: lit from the top
  left with a 5-step hue-shifted ramp (`skin_ramp`, `ramp`, `hair_ramp`), limbs banded
  across their width (`_band_limbs`), a 1px shadow where a part overlaps another, lone
  pixels cleaned (`_clean`), definition (sternum, abs, obliques) as the hero trains.
  `metrics(i)` returns the same Metrics fields as HeroBody (so Equipment still fits) plus
  `g` (the skeleton) and `fig` (part owner and normals per pixel). `HeroBody.width()` /
  `height()` give the canvas of the look being drawn; `GymScene.hero_x()` / `hero_y()`
  place it. `HeroBody._draw_figure` composes: back item, body, clothes from
  `avatar/figure_gear.gd` (`FigureGear`: a garment is the pixels of the parts it covers,
  shaded by the body under it: shorts, tights, harness, kilt, shirt and its patterns,
  tank, singlet, armor, gi, gloves, wraps, chalk, boxing, shoes, climbshoes, sandals,
  boots, backpack straps, saddlebag), the rest from Equipment, face, hair, hats; then
  `Pix.light()` on the gear only (pixels the figure painted are kept) and the outline.
  No legs item: plain shorts (`HeroFigure.PLAIN_SHORTS`). Profile `facialHair` (0 none,
  1 stubble, 2 mustache, 3 beard; Armory -> Look and Settings) is the game's look only.
  The classic branch (48 x 60, `parity_art`) is untouched. Test: `tests/figure_test.gd`.
- Every walkthrough screenshot is also a layout check: `ShotHelper.snap` prints a CHECK FAIL
  when anything is wider than the column it scrolls in (a non-clipped long label once pushed
  the Adventure page off the right edge: use `Kit.clip`, not `Kit.muted`, in a row).

## Rules that matter in this codebase

- A session's discipline may be "misc": never index a four-key table with
  `session.discipline` (use `.get`, or `TT.SESSION_KINDS` for lists and charts), and never
  let an `else:` mean "it must be a ride".

- Never use `:=`. Make one operand a float when dividing. Optional dictionary fields
  need `.get()`. Stored callables are invoked with `.call()`.
- Never show a number with `str(float)`; use `Fmt.*`, `Xp.fmt_int` or `TTUtil.num_str`.
- Colours come from `Pal` and change with the theme: never copy one into a const, never
  hard-code a hex colour for a surface or text.
- No emoji on screen: use `Icons.rect(name, px)`.
- Any Control showing a PixBox style needs `texture_filter = NEAREST`; anything drawing a
  photo needs LINEAR.
- Screens extend `UiScreen` and build in `build()`. The base class keeps the scroll
  position and keeps the control under the mouse in place across rebuilds;
  `tests/shots/anchor.gd` proves it and finds buttons by their text.
- The user's real save lives in Godot's user-data folder for "Tiny Titan", outside this
  project. NEVER run tests against it: set the `TINY_TITAN_DATA` environment variable to
  a throwaway folder for every test run. The walkthrough runner (`tests/shots.tscn`) REPLACES
  the whole save with demo data when it starts. When the user asks for something to be put
  into the real save: back that folder up, do the work on a copy of it with a runner that
  loads no demo data, check the result, and only then copy the changed files back (the game
  must not be running).

## How to check your work

Godot 4.7 on this machine (use the console build so output is captured):

```
C:\Users\jdjen\Downloads\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64_console.exe
```

```
godot --headless --path . --import
godot --headless --path . --script res://tests/parity_derive.gd
godot --headless --path . --script res://tests/parity_misc.gd
godot --headless --path . --script res://tests/parity_art.gd
godot --headless --path . --script res://tests/quick_log_test.gd
godot --headless --path . --script res://tests/shot_reader_test.gd
godot --headless --path . --script res://tests/misc_test.gd
godot --headless --path . --script res://tests/reading_test.gd
godot --headless --path . --script res://tests/lift_match_test.gd
godot --headless --path . --script res://tests/lift_names_test.gd
godot --headless --path . --script res://tests/lift_library_test.gd
godot --headless --path . --script res://tests/lift_trend_test.gd
godot --headless --path . --script res://tests/missions_test.gd
godot --headless --path . --script res://tests/figure_test.gd
godot --headless --path . --script res://tests/doc_clear_test.gd
godot --headless --path . --script res://tests/recovery_test.gd
godot --headless --path . --script res://tests/plates_test.gd
godot --headless --path . --script res://tests/projects_test.gd
godot --headless --path . --script res://tests/climb_ladder_test.gd
godot --headless --path . --script res://tests/sync_test.gd
godot --headless --path . --script res://tests/phone_push_test.gd
godot --headless --path . --script res://tests/dosage_test.gd
godot --headless --path . --script res://tests/dose_test.gd
godot --headless --path . --script res://tests/ahead_test.gd
godot --headless --path . --script res://tests/todos_test.gd
godot --headless --path . --script res://tests/run_splits_test.gd
godot --headless --path . --script res://tests/sides_test.gd
godot --headless --path . --script res://tests/units_test.gd
godot --headless --path . --script res://tests/sfx_test.gd
godot --headless --path . --script res://tests/books_test.gd
godot --headless --path . --script res://tests/bands_test.gd
godot --headless --path . --script res://tests/tracking_test.gd
godot --headless --path . --script res://tests/lift_progress_test.gd
godot --headless --path . --script res://tests/challenges_test.gd
godot --headless --path . --script res://tests/prep_test.gd
godot --headless --path . --script res://tests/photo_test.gd
godot --headless --path . --script res://tests/pairs_test.gd
godot --headless --path . --script res://tests/body_load_test.gd
godot --headless --path . --script res://tests/steps_test.gd
godot --headless --path . --script res://tests/optional_test.gd
godot --headless --path . --script res://tests/photo_pick_test.gd
godot --headless --path . --script res://tests/stations_test.gd
godot --headless --path . --script res://tests/gyms_test.gd
godot --headless --path . --script res://tests/gym_kit_test.gd
godot --headless --path . --script res://tests/day_deck_test.gd
godot --headless --path . --script res://tests/weekly_boss_test.gd
godot --headless --path . --script res://tests/score_game_test.gd
godot --headless --path . --script res://tests/lift_spec_test.gd
godot --headless --path . --script res://tests/prep_guess_test.gd
godot --headless --path . --script res://tests/race_plan_test.gd
godot --headless --path . --script res://tests/strava_test.gd
godot --headless --path . --script res://tests/rpg_shell_test.gd
godot --headless --path . --script res://tests/rpg_stats_test.gd
godot --headless --path . --script res://tests/rpg_boosts_test.gd
godot --headless --path . --script res://tests/rpg_art_test.gd
godot --headless --path . --script res://tests/rpg_icons_test.gd
(set TINY_TITAN_CLIPS=1 for a walkthrough to list cut-off titles; and rpg_sfx_test, realm_music_test, rpg_feats_test, rpg_battle_test, rpg_moves_test, rpg_gear_test, rpg_foes_test, rpg_world_test, rpg_save_test,
 rpg_content_test, rpg_sim_test, rpg_battle_ui_test, rpg_hub_test, rpg_pages_test, discipline_sheet_test)
```

After adding a script with a `class_name`, run the `--import` line first: until then other
scripts cannot see the new class and every run fails with "Identifier not declared".

Walkthroughs that drive the real UI and save screenshots (set `TINY_TITAN_DATA` and
`TINY_TITAN_SHOTS` to temp folders first):

```
godot --path . res://tests/shots.tscn -- res://tests/shots/e2e.gd fresh
```

Scenarios: e2e, anchor, home, log, adventure, results, journey, armory, shop, bounty, settings, inbox,
themes, climb_more (routes and hangboard), pictures (screenshots in the note, `new` data, Windows only),
misc (the Miscellaneous section and vest walks), reading (pages read, year data),
names (lift names that are not exact: the review's yes / no / another, `new` data),
detail (a session's detail, a lift's trends, physical therapy, year data),
progress (a lift's three views: Compare, Progress, Logbook, and the review's history bars, year data),
today (the Today card, missions, claiming, yesterday's missions, the Morning goals card, year data),
projects (climbing projects: the card, the sheet, the reel's "was it your project?", year data),
climbs (the Journey climbing card: flashes, sends, tries that did not go, per grade, routes, year data),
touch (fingers: flick, glide, stop, tap, hold, drags from keys and text boxes, year data),
workout (Start workout from the Today card, the kept draft, hold seconds, finger sizes, year data),
phone (rename a lift, small backups, the phone's own morning message: see above, year data),
long_names (long lift names on every screen that lists lifts: nothing wider than the column, year data),
focus (the training focus: an added press, weekly sets, no rest day by itself, the Rest chip / Lift today, a leg day left alone, Settings; `new` data),
ahead (the Coming up card and sheet: the next days as they will probably go, and a day's Rest / Lift key; year data),
todo (the to-do list: the card, the sheet, adding without the Add key moving, rows dragged into a new order by mouse and finger; year data, also --fingers),
splits (a run's best splits: the fields that come with the distance, the sheet, Journey, the record; year data),
sides (reps logged as both sides added up: the lift page's switch, the Log tab's L+R key, the Today aim; year data),
dumbbells (a dumbbell lift typed per dumbbell: totals and XP count both, the lift page's switch, the Log tab's ×2 line; year data, also --fingers),
units (pounds and miles where the rules write kg and km: record cards, XP chips, trophies; year data),
picks (the Log form's "From today's plan" card and an exercise card's up / down keys; year data),
filed (how a new exercise typed in the Log tab will be filed: the note at the search box, the line under its name; year data),
update (the phone app's "new version ready" card and its Settings row, pretended on the PC; year data),
books (books pasted in, the page box on the reading card doing the page math, finishing one, the bookshelf; year data),
bands (a band instead of a weight in the Log tab, the band picker, the PT key on an exercise card, the band words on the lift page; year data),
realm (the Realm: first visit, hub, training chest, the five pages, map, prep sheet, cache; year data),
battle (a fight played by its keys to the result, a pack, the first boss; year data),
realm_own (the Realm with the player's own log, from the file in REALM_OWN_SAVE; see THE REALM),
realm_touch (the Realm under real finger events, as a phone sends them: tabs, the chest's moment, Go, Fight,
  a move, the log, AUTO, the music key, a fight won by taps; year data, run it with --fingers),
tour (the elite and the boss of every region on AUTO at x2 for a while, every effect on, a hero who cannot
  fall: the rarer events drawn and sounded once, "TOUR ..." lines say which; needs G_TIMEOUT 560; year data),
events (the daily hunt with its prize, the week's rival and a floor of the Spire, each opened from the
  map's own row, won, and the hub checked after; year data),
steady (nothing moves under the finger on the Realm's pages: Learn, Buy three times at one point, the build
  keys, the school chips, a feat claimed; year data. A click right after a redraw is dropped on purpose
  for 350 ms, so it waits; where the Learn key was, a learned node has "Equip it now"),
flows (the Realm's fights as a player goes through them: win and Next stage, the app closed mid-fight and
  Continue, flee, lose and Again, with the hub's state checked after each; year data),
perfect (a boss's charged blow guarded: the perfect guard; year data),
mastery (a move's stars on the Moves page, on a fight's keys and in the result; the hardest hit, the top move; year data),
dares (a won stage's dare, the region's dares row and its dare chest; year data),
mole (the Ore Mole: left alone it digs away, felled it pays; year data),
yard (the practice yard: a perfect guard, and nothing kept; year data),
prep (a stage's sheet: the build's moves against known weaknesses; year data),
logjump (a workout edited with finger events: + Set, a set's cross, a weight's +, an exercise's cross, a search and an add keep their place; year data, --fingers),
curls (a lift done for the first time by another variation: FIRST TIME, not beat it; a page about a past day says so; `new` data),
logplus (the Log tab's set ticks, aim and Fill, plates, the More sheet: superset, note, how hard, swap; unticked sets at Finish; year data, also --fingers),
tracking (a goal with a date set and reached, the reel's receipt, Journey's weekly sets / lift report / body trend, the mission swap; year data),
prepday (prep tomorrow from Coming up: ways, records, a superset, saved; the day's plan and the Log tab start from it; the same muscles' keys; year data, also --fingers),
goals (a way and a record picked on the Today card into today's prep, the prep sheet, the workout with its goal set, saved, tomorrow prepped; year data, also --fingers),
lockin (sets locked in as green lines, an exercise folded into a green bar, the progress line, saved clean; year data, also --fingers),
challenges (the day's lift challenges: the Hero section, the Log tab's TRY keys, done and claimed; year data, also --fingers),
rungs (a lift done by double progression: every day a rep more, the reps at each weight, the reel's Beat last time card, beat tags in the history; `new` data, also --fingers),
liftpage (a lift's one-scroll page: record tiles, the chart tapped, the reps at each weight, every day, MORE, the Log tab's History key; year data, also --fingers),
lifts_own (the player's own lifts' pages, from the save in LIFTS_OWN_SAVE kept outside the project; delete its shots afterwards),
tidy (the exercise card's title, last / aim box and green done sets, the plan's done rows, Journey -> Log by week with a filter, a workout's sheet; year data, also --fingers),
fx (a fight's effects filmed frame by frame into sheets, the result as it plays, every effect on a catalogue page; year data),
editday (a past day of a lift edited from its page: the doubled-dumbbell hint, Edit keys, the Logbook's; year data, also --fingers),
newcomer (a first day with no workouts: the Today card's "Start with one workout" and its Log key; `fresh` data, also --fingers),
stations (a cable or machine lift at different gyms: the Log tab's AT line, + Gym, saved by gym, the lift page by gym; year data, also --fingers),
gyms (named gyms: the Log tab's GYM row switching a workout's cables, the prep sheet's row, the gyms sheet; year data, also --fingers),
gymroom (a gym's equipment piece by piece: YOUR GYMS on the Log tab, the room filled tile by tile, no dips at home, a workout adding a piece; year data, also --fingers),
gymplus (the Today card's GYM row, a gym's heaviest dumbbells capping the aim, the library's AT keys, a swap remembered, a first time at another gym's cable guessed, LAST WEEK; year data, also --fingers),
framing (a photo framed by hand: the viewer's Adjust framing, zoom, a mouse drag and a finger drag, kept covering the frame, Save used by the small pictures; year data, also --fingers),
rounds (a superset logged as rounds: one card, a set of each lift in turn, + Round under the finger, Cards and back, Lock in; year data, also --fingers),
boss (the weekly boss: the Hero section and its TODAY lines, the sheet, a workout that hits it, the reel card, a claim in place, the Adventure page; year data, also --fingers),
deck (the Hero tab's challenge deck: Today holds the lifts, CHALLENGES under it, cards tick by themselves and keep their size, a claim in place; year data, also --fingers),
photoref (progress photos against a reference day: Days sheet, archive, THEN on the reference, the two-tap line-up, the check-in's reference tile and the ghost camera's options; year data, also --fingers),
games (the push-up scoreboard: a game set up with the NFL chips, scores for both teams under the finger, +1 joining a TD, Done paying XP once, a score taken out, the Hero notice, End game, a second game; year data, also --fingers),
slim (the slimmed Hero tab, the lift dials by mouse and finger, a movement from the search, the prep's dial keys and a lift taken out, gym brands, equipment colours; year data, also --fingers),
marathon (the Run tab: a made-up race plan, the Hero card, the Plan page's chart, phases, week sheet and goal time, a planned run logged from its key, the Watch page's numbers, Stats, the plan taken off; year data, also --fingers),
strava (runs from Strava against a stand-in the walkthrough starts: the set-up sheet, keys, a pasted code, the runs of before brought in, a new run as a Hero notice, its reel, disconnect; year data, also --fingers),
swap (a lift of today swapped on the Today card: same lift other equipment, same muscle, typed; back; logged and ticked; skipped and put back; the prep sheet's Swap; year data, also --fingers),
realdoc (the real Google Doc, see below). Demo data: fresh, new, week, year.

To check the phone inbox against the user's real Google Doc, set `TINY_TITAN_INBOX_URL`
to the doc link and run the `realdoc` scenario with `new` data: it prints the text the
game received, every entry it understood, and saves a screenshot of the review sheet.
Verified 2026-11-15: the link, fetch and export all work; the doc was still empty then.

`--check-only` does not work for scripts that use the App/Sfx autoloads; a real run is
the check.

The phone app (web build): `python tools/build_web.py`, then serve `build/web` on this PC
(`python -m http.server 8765 --bind 127.0.0.1 --directory build/web`) and open it in the built-in
browser at phone size (resize_window preset mobile; add `?v=<anything>` to force a reload). For
sync, run the note's script in the stub (`DocClear.script_for(token)` written to a file, then
`node tests/doc_clear_stub.js script.js doc.json <port>`), give a "PC" copy its save with a
scenario that sets `App.cloud._cfg` and calls `sync_now`, and open the web app with
`#c=<App.cloud.connect_code()>`. Synthetic touches: dispatch `TouchEvent`s on the canvas.

## Known rough edges

- The phone app (web build): photo sync and the Drive consent were only tried against the stub, never
  against Google itself (the first real run is the user's); the phone cannot read the Google Doc (the PC imports
  it, and the import reaches the phone through the sync); its keys are sized for a 440 px column,
  so the compact −/+ steppers are small for fingers.
- The phone's morning message needs the app to have been opened in the two days before; a message
  already waiting keeps its time and cannot be stopped (a new time or the switch counts from the
  mornings not left yet). The evening check and the weekly recap picture are PC only.
- A lift logged as both sides added up (Sides) is still ONE lift to the rules: its records and the
  Journey page's four strongest lifts go by the reps as typed. An older day typed a side (before
  the player started adding both arms up) is read as a total like the rest: it has to be edited.
- Ride trophies and gear go by metres with no slack: a ride typed as 62.1 miles is 60 m short of
  the 100 km trophy (62.2 earns it). Runs were given the slack on 2026-11-23, rides were not asked
  about.
- Chronicle titles, a boss's lines and other flavour that names a unit in WORDS ("kilometre
  thirty-two") stay as written.
- A hold earns XP as the reps it is stored as (a 30 second stretch is one rep): the rules
  have no timed sets.
- Switching "Physical therapy" on a lift's page does not redraw the view above it (the
  Logbook's goal bars and the Compare target change the next time the page opens).
- "Next time" is a rule of thumb (one more rep, then more weight), not a programme; the
  weight step is 2.5 kg or 5 lb whatever the lift.
- The day's plan is a guess from weekdays and gaps unless a training split is picked;
  "From my log" does not work out a cycle by itself. A lift done once in six weeks on this
  weekday counts. A day mixing two kinds (push with a squat added) counts as the kind most
  of its exercises are.
- The morning message only goes out when the computer is on or asleep (woken by the task)
  at that time; a run after noon sends nothing. It runs the Godot editor's exe headless, so
  moving Godot or the project folder needs the switch turned off and on again.
- Lift names are filed when a lift is imported or saved, not afterwards: changing `MOVES`,
  `VOCAB` or `ALIASES` does not rename what is already in a save. To bring a save in line,
  run `LiftNames.migrate` over it on a copy (as was done 2026-11-20) and check XP is unchanged.
- A "no" in the review keeps a lift as a movement of its own ("Jefferson Curl"); it can be renamed or
  moved under another movement afterwards from its page (Rename or move this lift).
- A note line whose date header was used before is checked against what was imported under
  it (`PhoneInbox.split_entries` / `_resolve_updates`): the same day changed is an edit that
  REPLACES the session it came from. The user clears the note between visits and may write
  the same date again for another workout, so for lifts `PhoneInbox.same_workout` decides:
  an edit keeps the exercises, adds to them or drops some (by `LiftMatch.key`); a workout
  sharing few is a second session, and the review says "A second lift on this day"
  (`SECOND_LIFT`, also shown for any new lift on a day that already has one). Found
  2026-11-20 on a copy of the real save, before it happened: a new table under 11/19 would
  have replaced that day's earlier lift. Climbs under a reused date still count as an edit.
- Editing a day in the phone note after it was imported updates that session only when it
  carries `inboxKey` (imports from 2026-11-15 on); older imports still get the "adds it
  again" warning and are left unticked.
- In the Armory, clicking owned gear or a pet equips it at once; the small "i" opens
  details.
- A walkthrough that hits a script error still prints its checks: read the log for
  `ERROR` as well as for failed checks.
- The e2e walkthrough is for the normal size only. With `--fingers` the body check-in does not
  take the typing focus by itself (as on a phone), the walkthrough's typed weight goes nowhere and
  four checks fail. Seen 2026-11-23; it is not a bug of the game.
- Logging an old session for an earlier week changes the bounty HP of the weeks after it
  (the HP is built from the four weeks before), so a past bounty can flip. By design:
  the bounties are a pure function of the log.
- Strava (the API) only brings in RUNS (see RUNS FROM STRAVA); rides and walks are not asked for. Strava
  SCREENSHOTS in the phone note are still read. A new run only arrives while the app is open (there is no
  server to be told by Strava).
- Misc activities have no trophies, gear or pets of their own yet, and a walk screenshot
  is always taken as a weighted vest walk (there is no plain walk).
- Screenshot reading needs Windows. Only runs, rides, walks and weigh-ins are read; the layouts it
  was tried on are Strava's activity page and one smart-scale app (the user's own). A new
  layout that fails shows up as "Picture left out": get the words with `realdoc`
  (`App.inbox._readings`) and extend the label tables in `game/shot_reader.gd`.
- A picture that only says "Today" is dated by the day the game first saw it, which is wrong
  if the game is opened days later (the review sheet has arrows to move it).

## Git

- Source of truth is GitHub: `jakejenks3/cardboard-cosmos`, branch
  `claude/strava-fitness-gamification-9nu1t4`, draft PR #1, folder `tiny-titan-godot/`.
  The repo root is a different game: never touch it.
- This local folder is an unzipped copy, not a git clone (checked 2026-11-15).
- Pushing the source needs no asking any more (2026-11-22: asked "yes for these, or yes and always
  push source after publishing from now on?", the user answered "Always push"). After a change is
  tested and the phone app is published, commit it in the clone and `git push` the branch, then say
  so. It covers this branch only; anything else on GitHub (another branch, the repo root, a force
  push, the PR itself) is still asked first.
- Commits are made in a clone at `C:\Users\jdjen\Documents\cardboard-cosmos` (same branch):
  copy the changed files into its `tiny-titan-godot/` folder (keep the clone's own
  `project.godot`; skip `.godot/` and `shots-today/`) and commit there. `export_presets.cfg` is
  ignored by the repo's root `.gitignore`: add it with `git add -f` (it holds no secret). Before
  committing, look through what is staged for links, tokens, the ntfy topic, an email address or
  names taken from the user's own log; tests use made-up names.
