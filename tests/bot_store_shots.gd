extends Bot
## Captures the store-listing screenshots at full device resolution.
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932

const SIZE := Vector2i(1290, 2796)


func _sim() -> TestRun:
	return App.current.get("sim") if App.screen_name == "test" else null


func _garage_build(head: String, body: String, base: String) -> void:
	for p in [head, body, base]:
		if not Progress.owns(Save.data, p):
			(Save.data["owned"] as Array).append(p)
	Progress.set_part(Save.data, "head", head)
	Progress.set_part(Save.data, "body", body)
	Progress.set_part(Save.data, "base", base)


func _test(course: String, until: Callable, label: String) -> void:
	App.go("garage", {"course": course})
	await wait_screen("garage")
	await wait(0.4)
	await tap_node("TestButton")
	await wait_screen("test")
	App.current.set("autoplay", true)
	await wait_until(until, 12.0)
	await wait(0.05)
	await shot_hires(label, SIZE)
	await wait_screen("results", 20.0)
	await wait(1.4)


func run() -> void:
	await wait_state("HOME")
	Save.data["tutorial_complete"] = true
	_garage_build("bucket", "barrel", "pogo")
	App.go("home", {})
	await wait_screen("home")
	await wait(1.4)
	await shot_hires("01_home", SIZE)

	step("the garage")
	App.go("garage", {})
	await wait_screen("garage")
	await wait(0.8)
	await shot_hires("02_garage", SIZE)

	step("up the ramp")
	_garage_build("toaster", "barrel", "treads")
	await _test("ramp", func() -> bool: return _sim() != null and _sim().x > 8.2, "03_up_the_ramp")
	await shot_hires("04_finished", SIZE)

	step("a glorious failure")
	_garage_build("lamp", "fridge", "wheels")
	await _test("ramp", func() -> bool: return _sim() != null and _sim().x > 7.6, "05_wobbling")
	await shot_hires("06_slid_back", SIZE)

	step("over the gap")
	_garage_build("gyro", "barrel", "pogo")
	await _test("gap", func() -> bool: return _sim() != null and _sim().x > 9.4 and not _sim().grounded, "07_over_the_gap")

	step("the trophy shelf")
	App.go("trophies", {})
	await wait_screen("trophies")
	await wait(1.0)
	await shot_hires("08_trophy_shelf", SIZE)
