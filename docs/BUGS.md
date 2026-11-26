# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never run on a physical phone or tablet. | Dragging parts onto the robot and timing BOOST depend on a real screen and real fingers. | Run `docs/MANUAL_TEST.md` on real devices. |
| 2 | "Failure stays funny, not frustrating" (T06) is only checked for its ingredients. | The bot checks every failure gives a stamp, a reason, the stat involved, no penalty and RETRY in under two seconds; whether it is funny is for people to say. | Watch five players fail a test. |
| 3 | Audio has not been listened to by a person. | All sounds are synthesised by code and checked only numerically. | Listen on a phone; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.junkbotgarage`). | It cannot be changed after the first store upload. | Decide the final id. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore and a Mac with Xcode for iOS. | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 6 | The physics is deliberately simple. | One rigid body with a springy lean, no joints; it is predictable and explainable by design (the blueprint excludes complex joints). |
| 7 | Launch content is the blueprint's release set: three courses, eight unlockable parts, three stats. | New component slots and chapters are not built. |
| 8 | When to press BOOST is learned by trying. | Each course's tip line hints at it; the reference timings are in `data/courses.json`. |
| 9 | Scrap can run past what there is to buy. | After all eight parts are bought, scrap has no further use. |
| 10 | "Larger text" applies from the next screen. | A toast says so. |
| 11 | English only. | All text is in code and data. |
| 12 | The debug APK manifest lists `android.permission.DUMP` (from Godot's debug template). | Confirm it is absent from the release build. |
| 13 | Safe-area insets were only exercised with simulated values. | Check on a notched device. |
