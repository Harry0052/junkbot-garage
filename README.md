# Junkbot Garage

**[Play it in your browser](https://harry0052.github.io/junkbot-garage/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original building-and-testing mobile game built with **Godot 4.7** and
GDScript.

Build a robot from three bits of junk - a head, a body and a base - and send
it down a 15-second test course. Pram wheels are quick but slip on the ramp;
tank treads climb anything but cannot jump the gap; only something heavy will
shift the 120 kg crate. When a test goes wrong the robot leaves a blueprint
stamp on the garage wall, the results say exactly why, and one part swap is
usually enough. Earn scrap, buy new parts, collect medals.

Portrait, fully offline. No accounts, ads, analytics or purchases.

| Home | Garage | Up the ramp | Finished | Wobbling | Slid back | Over the gap | Trophy shelf |
|---|---|---|---|---|---|---|---|
| ![Home](store/screenshots/01_home.png) | ![Garage](store/screenshots/02_garage.png) | ![Ramp](store/screenshots/03_up_the_ramp.png) | ![Finished](store/screenshots/04_finished.png) | ![Wobbling](store/screenshots/05_wobbling.png) | ![Slid back](store/screenshots/06_slid_back.png) | ![Gap](store/screenshots/07_over_the_gap.png) | ![Shelf](store/screenshots/08_trophy_shelf.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:** automated tests of the robot rules and the course
  physics (a complete robot is required, part swaps change capabilities, a
  reset restores every value exactly, no medal after a timeout, the exact
  robot survives a save, the same result at 30 and 60 fps), a sweep of all
  420 robot-and-course combinations, an automated play-through with real
  touch input (drags, a timed BOOST tap) at four screen sizes, with larger
  text and on a notched phone, a 20-minute random-input soak, and a debug
  Android build. Numbers and raw evidence are in
  [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:** play on a physical phone or tablet, whether failures
  really feel funny rather than frustrating to people (the blueprint's T06 is
  checked by the bot for its ingredients - no penalty, a stamp, a reason,
  RETRY in under two seconds - but needs watching players), and how the sound
  actually sounds. See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and
  the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- Drag a part from the tray onto the robot (or tap it); tap a part on the robot
  to take it off. A robot with an empty slot cannot be tested.
- Pick a course and press **TEST**. The robot drives itself; **BOOST** is a
  burst of speed (wheels, treads, plough), a hop (pogo, spider) or a jet (jet
  skates). Toasters and radar dishes give two boosts.
- A test ends at the flag (or with the crate in the zone), or when the robot
  tips over, falls in the gap, slides back, gets stuck, runs flat or runs out
  of time. The results say which, why, and the stat that mattered.
- Finishing pays scrap; bolts picked up on the way pay a little more. Bronze
  for any finish, silver and gold for fast ones - each paid once. A timeout or
  a crash pays no medal.

| Stat | Comes from |
|---|---|
| Speed | the base |
| Grip | the base (and weight presses it down) |
| Balance | how steady the base, body and head are, and how tall the robot is |
| Battery | the body |

## Run it

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

```bash
tools/run_bot.sh bot_smoke.gd /tmp/junkbot-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`;
`tools/make_test_report.py` rebuilds `docs/TEST_REPORT.md`.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, garage, test, results, trophies (thin wrappers around scripts/ui)
scripts/core/           boot, palette, content loading, the save model
scripts/game/           robot stats, the test-course physics, the run session (no rendering code)
scripts/ui/             screens and all drawing code
kit/                    shared foundation: save file, audio, screen flow, widgets, test tools
data/                   tuning.json, parts.json, courses.json
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (audio, icons, robot sweep, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

The course physics is a small, deterministic model (`scripts/game/test_run.gd`)
stepped at a fixed 1/60 s - not the engine's physics. The same robot on the
same course always does the same thing, a restart is exact, and every ending
has a reason that names the stat involved.

## Tuning and content

- Parts are in `data/parts.json`, courses (ground shape, gaps, crate, bolts,
  medal times) in `data/courses.json`, everything else in `data/tuning.json`.
- After changing them, check every combination:

```bash
godot --headless --path . --script res://tools/robot_report.gd
```

  It rewrites `docs/robot_report.txt` and fails if a course cannot be finished
  with the starter parts.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, code, art and audio in this repository are original to this
project. See [LICENSE.md](LICENSE.md) for terms and third-party notices
(Godot Engine, and the Nunito and Lilita One fonts under the SIL Open Font
License). The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
