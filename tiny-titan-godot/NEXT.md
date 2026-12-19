# Next up (handoff written 2026-11-29, updated 2026-12-18)

Read CLAUDE.md first: it holds every feature, rule and change so far. This file is only the to-do list the last
session left.

## Polish (DONE 2026-11-29, second round: see CLAUDE.md "Polish, second round"; the user asked for "QOL or visual improvements for the workout/today/mission/challenge
sections"; a first round shipped in build 20261129-084331, see CLAUDE.md "Polish (2026-11-29)")
1. [x] Missions: one "Collect all" key when two or more missions are done, and a claimed "from yesterday" mission
   stays as a DONE row for the rest of the day instead of vanishing (rows must not move under the finger).
2. [x] The perfect-day chest (TodayView._perfect_row): say what is left in words ("Left: your run, PT"), and open as a
   full-screen moment (LootPop-like) instead of a small row at the very bottom of the card.
3. [x] Results reel after a workout: a "MISSION DONE" card for the day's challenge with its Claim key.
4. [x] Today card: a small checklist of the day's lifts under "TODAY'S WORKOUT" (one cell each: done tick or not) when
   there are 3 or more lifts, so the day reads at a glance without scrolling.
5. [x] A newcomer's first day: the Today card says "Start with one workout" with a Log key instead of "No pattern yet".
6. [x] Missions on the Hero tab in plain groups: FROM YESTERDAY ("gone at midnight"), TODAY, THIS WEEK (weekly ones can
   only be claimed on the Adventure tab today).
7. [x] "Swap one" as a real key with the trade shown before it is made.
8. [x] The goal block on a Today row reads like the tile tapped ("55 lb" big, "GOAL · 8 REPS" small; it says "1×8").
9. [x] Coming up tiles: say how big each day is ("4 lifts + run", "PREPPED").

## Also done 2026-11-29 (asked after the list)
- [x] Swap or skip a lift of today on the Today card (SwapView; see CLAUDE.md "SWAP OR SKIP A LIFT OF TODAY").
- [x] Swap on every lift of the prep sheet too.
- [x] The Realm's second season: stats from best lifts for the body weight, stats decide fights, a longer road, a
  fresh start with the old progress archived (CLAUDE.md "THE SECOND SEASON"). Ask the user how the first region
  or two feel on the phone; tune REF_STAT if region 3 or 4 is a wall or a walk.
- [x] 2026-11-30: (workout minutes added and taken out again the same day: NO TIME IN THE APP) UNDER WAY on Today rows, the full swap list in the Log tab's More sheet.
- [x] 2026-11-30: the daily deck: named challenge shapes (Tonnage Quest, Encore, Last Stand, Summit, Prove It, Rep Bank) beside a record. Ask the user how they feel in the gym; more shapes are one row each in Challenges.

- [x] 2026-11-30: edit a past day from a lift's page (Edit keys, the doubled-dumbbell hint).
- [x] 2026-11-30: gyms for cable and machine lifts (Home, LF, Nautilus and common brands): the Log tab's AT line, a
  lift's page by gym, the user's lifts renamed by gym; named gyms (home and their two gyms) picked for a day in its prep or
  the Log tab, the day's plan offering only what is there. Open: one machine lift has no gym yet; the Today card shows
  no gym key of its own (its Prep key leads to one); whether Home also has a bar and plates was assumed (free weights
  are at every gym).
- [x] 2026-11-30: a lift's page as one scroll (LiftPage): record tiles (heaviest, best tonnage, most reps, days), today
  against last time, a tap-to-read bar chart, the reps at each weight, every day written out, extras folded; a History
  key on every exercise card in the Log tab. Ask how it reads on the phone. Open: "Bicep Curl - Reclined" has no
  dumbbell word, so its weight moved counts once (ask whether it is two dumbbells). Answered: two dumbbells (set).
- [x] 2026-11-30: what each gym has, piece by piece (GymKit, GymRoomView): a pixel room per gym filled by tapping
  tiles, YOUR GYMS on the Log tab, plans / preps / swaps at a set-up gym only offer what it has, a workout logged there
  adds what it needed. Home set up from its workouts; the two gyms are the user's to set up.
- [x] 2026-11-30: the gym batch: GYM row on the Today card, heaviest dumbbells per gym (aims ask for reps there),
  first-time weights guessed from the other gym, AT keys in the exercise library, swaps that learn, LAST WEEK review
  card, photo tilt in the line-up. Done the same night: the user's 9 photos (3 check-ins x front / side / back) lined
  up with the newest of each angle from landmarks read off the pictures (front: eyes and belly button; side: shoulder
  and front of the waistband; back: nape and waistband), checked by blending each pair, and only the numbers sent
  through the sync (settings.photoAlign); every copy of the photos on the PC deleted.
- [x] 2026-11-30, night: Nov 15 is the reference for progress photos, Nov 22 and Nov 28 archived (kept, hidden from the
  compare), every line-up undone (raw photos). The phone app's check-in opens a ghost camera: the Nov 15 photo faint over
  the live camera with two green rings on the body points, a timer, flip, Library. The line-up can be done by two taps
  per photo. Waiting: how the camera behaves on the real iPhone (permission, back camera in a mirror).
- [x] 2026-12-02: a fourth photo kind, Relaxed (not posed; no XP of its own), and the user's three old pictures as a
  check-in on 2025-01-01 (front, back, relaxed). Waiting: the user adding the photos file on the phone (Restore ->
  Add photos).
- [x] 2026-12-02: two old body scans were added as check-ins and taken out again on the user's word (pictures only).
- [x] 2026-12-03: any progress photo can be framed by hand: tap it, "Adjust framing", drag / zoom / turn, Save. Not tried
  on the iPhone.
- [x] 2026-12-03: a superset is logged as ROUNDS: one card, each round the set of every lift in turn, + Round, Lock in
  for the whole superset; "Cards" for the full cards. Not tried on the iPhone.
- [x] 2026-12-03: tapping a weight or reps box on the phone selects its number, so typing replaces it.
- [x] 2026-12-03: Hero tab consolidated: TODAY = the lifts, each with its mission; CHALLENGES right under it with the
  day's challenge deck (26 cards in 8 families, 4 a day) and the other goals. Ask how the deck feels in the gym; tune or
  add cards in game/day_deck.gd (one entry in CARDS and a branch in `card`).
- [x] 2026-12-03 (evening): the deck starts 2026-12-04 (today keeps its old missions); "Prep tomorrow" on the Today
  card once today's workout is in, and TOMORROW'S DECK under CHALLENGES shows tomorrow's cards from that prep.
- [x] 2026-12-02: every progress photo framed to the body (the stored line-up transform; pictures unchanged; tap shows
  all). Waiting: the Jan 2025 back photo still to be added on the phone (Restore -> Add photos from the earlier file).
- [x] 2026-12-04: the Realm and gear / companions / shop / coins taken off the screens (flags, nothing deleted); the
  weekly boss rebuilt from the ground up (parts broken by kinds of training, a TODAY line per part, Monster Hunter
  style; first boss the week of Nov 30); the challenge deck remade with 30 cards that ask for shapes of training
  (poker hands, exact numbers, rules, new / old lifts, supersets, the boss). See CLAUDE.md "FOCUS ON TRAINING". Ask
  how the boss's numbers feel after a week (too easy / too hard: `WeeklyBoss._need`), and which deck cards are fun or
  annoying in the gym (cut freely).

- [x] 2026-12-06: the push-up scoreboard (Adventure -> Games) and to-dos dragged into order. Asked 2026-12-15: a
  game's ticked push-ups are now a Push-up workout in the log ("They can count as a workout"), kept out of the plan.
- [x] 2026-12-15: THE SLIM-DOWN (CLAUDE.md "SLIMMED TO TRAINING"): goals, missions, the deck, the boss, Almost there and
  the big Today card off the screens (flags in game/slim.gd); the Hero tab is TODAY'S WORKOUT (the prep or the
  suggestion, Prep, Start), Coming up, BODY, recent. A lift is picked on three swipe wheels (variation, equipment,
  brand); a gym has brands for its cables and for its machines; variation tags coloured by equipment. The day's
  suggestion copies the player's last day of that kind (PrepGuess), leaves out a lift taken out twice, and suggests one
  or two other ways. The user's log cleaned (sync rev 226): their third gym's Freemotion names to LF cable / Hammer Strength
  machine, seven lifts renamed. Ask: how the suggestion does in the gym for a week (the PC's check on December's days:
  36 lifts exactly right against 20 before, of about 76 suggested); whether the wheels feel right on the iPhone (never
  tried there); whether "Lat Pulldown - LF machine" at the third gym was really a machine or the LF cable stack; whether the
  heavy / light rep switch in the aims (2x6 after 10, 9) is part of why preps got retyped.

- [x] 2026-12-16: SECOND CLEANUP (CLAUDE.md "THE SECOND ROUND"): push day no longer suggests leg lifts (a day's kind by its
  working sets, the first lifts counting more; a lift must fit the day's kind); "YOUR PUSH DAY LIFTS" to replace one in
  the prep, the Log tab and the swap sheet; the Log tab's two plan lists made one row with "Add all"; heavy / light
  aims, the LAST WEEK review and Coming up's target tags off; Journey -> Stats starts with lifting. Ask: does push / pull
  / legs now match what they would have picked for a week; anything else that feels like clutter.

## Ideas the user has seen and not yet picked (for giving the app to other people)
First run that asks what they do and their focus (today it defaults to the owner's "upper body first"); a warning
that Safari and the Home Screen app keep separate data; a short "how it works" page; hide the PC / Google-script
settings on the phone; units from the phone's region; strength standards that are not men-only.

## Working rules learned the hard way (also in memory)
- NO TIME anywhere: no workout timers, durations, minute estimates, time in recaps or stats (asked several times; a run's own time for pace is kept).
- No helper-agent fan-outs unless the user asks: they burned the weekly allowance overnight on 2026-11-28/29.
- When the user is gaming on the PC: nothing that runs the game, not even headless tests. Check idle time first.
- Publish to the phone and push the branch without asking (standing permission), after testing.
- [x] 2026-12-17: five improvements picked by Claude on "make a list of improvements and then go through them" (CLAUDE.md
  "FIVE IMPROVEMENTS"): the Hero tab's plan work three times faster, goal leftovers gone, bars and a word for how
  each lift is going on Today's workout, a quick weigh-in on the BODY card, shorter exercise cards in the Log tab
  (a known lift's keys behind More -> Change). Ask: do the shorter cards feel right in the gym, or is a key missed;
  does the phone feel quicker after saving a workout. Ideas not built: a "use the aim" key in the prep sheet, the
  Training focus settings trimmed further, the run rows of Settings reworded now that run goals are off.

## 2026-12-18: the Run tab and the marathon plan (see CLAUDE.md "THE RUN TAB AND A RACE PLAN")
- [x] A fifth tab, Run: the race plan (countdown, this week, long-run chart, phases, the plan's advice), watch
  numbers (VO2 max, predictions, resting HR and more), running stats. The user's 42-week plan is in their save.
- [ ] Ask how it reads on the iPhone (five tabs on the bar, the Plan page's length, the watch form with the keyboard).
- [ ] Ideas not built: the goal-pace Mondays as their own kind of run (they are a week's note now); a checkpoint
  card on May 1 and Sep 4 ("reset your goal"); the plan's gym-session counts tying into the split (they are only
  shown); a miss handled the plan's way ("repeat the week" as a key that shifts the weeks); Garmin numbers read from
  a screenshot.

## 2026-12-18, later: the run in the day, a run moved, best times (see CLAUDE.md "THE RUN IN THE DAY, A RUN MOVED")
- [x] "0 runs but 4 miles": the plan's runs and the player's own are counted apart.
- [x] A planned run moves to another day of its own week (Move key, "Run it today"); nothing else moves.
- [x] The day's run is in the Hero tab's TODAY card and first on the Log tab (TODAY IN YOUR PLAN).
- [x] YOUR BEST TIMES on Run -> Plan from every run in the log, and a time typed from before the app.
- Ask: is one week enough room to move a run (a long run pushed to the next Monday is not possible), and do they
  want the lift day changed for a day AHEAD too (today has the split's keys and Rest; a coming day only Rest / Lift).
- Not built: a planned run SKIPPED on purpose (it shows "missed" once its week is over); Coming up says "climb" on
  every coming day for this player (older behaviour, not asked about).

## 2026-12-18, evening: a calmer Workshop (see CLAUDE.md "A CALMER WORKSHOP")
- [x] Calm wall, thin frames, soft rims, 12 px floor for text, tan crosses on set rows, SET / REPS / LB captions,
  one colour a job, done lifts folded on the Hero tab, short prep intro, stale habits out of Coming up, even pixels
  on the phone (Settings -> Phone app has the switch).
- [ ] ASKED, waiting for a yes: download the Jersey pixel font (Google Fonts, OFL) for the words, as in the mock-up
  they picked. Then: Kit.theme's font, sizes snapped to the font's own (a pixel font only looks right at multiples
  of its design size), SymbolFont as its fallback, every walkthrough for widths.
- [ ] Ask how the phone looks with even pixels (soft? slower?) and whether the calmer frames read right.
- Ideas not built: the "Lock in" key is greyed until a set is ticked (a big grey bar on every card: let it lock
  every set with reps at once?); a Finish key that stays in reach while a long workout scrolls; the Hero top bar
  slimmer; set rows without the "x" between reps and weight now that the columns are named.

## 2026-12-19: runs from Strava (see CLAUDE.md "RUNS FROM STRAVA")

- Built and tested against a stand-in Strava (strava_test 73/73, the strava walkthrough at both sizes, and the phone
  build's own sign-in round trip in a hidden Edge, tests/strava_web.js; published as build 20261219-105517): the set-up
  sheet, the sign-in (the page coming back with its code, or a pasted code), the runs of before by one tap, new runs
  by themselves with a held reel, best efforts in the background, a run taken out staying out.
- WAITING ON THE USER: they have to make their own Strava API application (strava.com/settings/api, callback domain
  = the app's host) and type its Client ID and Client Secret into the app (Run -> Stats -> Strava, or Settings).
  Nothing was tried against the real Strava, and not on an iPhone. First things to ask about if it fails:
  what the sheet's red line says; whether Strava's page came back into the app or showed the code to copy.
- Stale walkthroughs seen on the way, not from this change: `tidy` (a tap on an exercise card's title opens the
  dials now, the check still expects the name box) and `home` (the old Hero order with missions and the boss).
- Ideas not built: rides and walks from Strava (not asked: "no walks or other workouts"); a run's map or its mile
  splits; telling the app the moment a run is uploaded (needs a server; now it looks when the app is open).
