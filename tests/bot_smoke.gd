extends Bot
## Play-test bot: starts the real game and plays it with real touch events -
## a robot with an empty slot refused (T01), a part dragged on, a test run,
## RETRY, pause, a part swap that changes the ending (T02), a failure that
## stays funny (T06), the gap course with a real BOOST tap, the shop, the
## crate, the trophy shelf, the app sent to the background (T05).
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844


func _text(node_name: String) -> String:
	var n := find(node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _sim() -> TestRun:
	return App.current.get("sim") if App.screen_name == "test" else null


func _fit(part: String) -> void:
	var slot := str(GameData.part(part)["slot"])
	await tap_node("Tab%sButton" % slot.to_pascal_case())
	await wait(0.2)
	var card := await wait_for("Part%s" % part.to_pascal_case())
	if card == null:
		return
	var p := card.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	if p != null:
		(p as ScrollContainer).ensure_control_visible(card)
		await wait(0.2)
	var slot_rect: Rect2 = App.current.call("slot_rects")[slot]
	await drag(card.get_global_rect().get_center(), slot_rect.get_center(), 0.35)
	await wait(0.3)


func _test_and_wait(timeout: float = 25.0) -> void:
	await tap_node("TestButton")
	await wait_screen("test")
	await wait_screen("results", timeout)
	await wait(0.8)


func run() -> void:
	step("cold start: home screen")
	await wait_state("HOME")
	await wait(0.8)
	audit_layout()
	await shot("home")
	expect(_text("PlayButton") == "PLAY", "a new player is offered PLAY")

	step("settings from home")
	await tap_node("SettingsButton")
	await wait_for("SettingsModal")
	await wait(0.4)
	audit_layout()
	await tap_node("ReducedMotionToggle")
	expect(bool(Save.setting("reduced_motion")), "reduce-motion toggle switches on")
	await tap_node("ReducedMotionToggle")
	expect(not bool(Save.setting("reduced_motion")), "and off again")
	var slider := await wait_for("SfxSlider")
	if slider != null:
		var r := slider.get_global_rect()
		await drag(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y), Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 0.2)
		expect(float(Save.setting("sfx")) < 0.6, "dragging the SFX slider lowers the volume (now %.2f)" % float(Save.setting("sfx")))
	await tap_node("DoneButton")
	await wait(0.3)

	# ---- T01 --------------------------------------------------------------------------------------
	step("a robot with an empty slot cannot be tested (T01)")
	await tap_node("PlayButton")
	await wait_screen("garage")
	await wait(0.8)
	audit_layout()
	await shot("garage_first")
	expect(App.state == "TUTORIAL", "a first visit is guided")
	await tap_node("TestButton")
	await wait(0.4)
	expect(App.screen_name == "garage", "TEST does not start")
	expect(_text("NoteLabel").contains("needs a base"), "and says what is missing: %s" % _text("NoteLabel"))
	expect(int(Save.data["tests"]) == 0, "no test was counted")
	await shot("refused")

	step("drag a base on, then TEST")
	await _fit("treads")
	expect(str(Progress.build(Save.data)["base"]) == "treads", "the Tank Treads are on the robot")
	await shot("treads_fitted")
	await tap_node("TestButton")
	await wait_screen("test")
	await wait(1.2)
	audit_layout()
	await shot("first_test")
	var sim := _sim()
	expect(sim != null and sim.time > 0.2, "the robot is driving")

	step("pause and resume in the middle of a test")
	await tap_node("PauseButton")
	await wait_state("PAUSED")
	var held := sim.time
	await wait(0.6)
	expect(is_equal_approx(sim.time, held), "the course clock stops while paused")
	await tap_node("ResumeButton")
	await wait(0.4)
	expect(sim.time > held, "and runs again")
	await wait_screen("results", 25.0)
	await wait(0.8)
	audit_layout()
	await shot("first_results")
	expect(_text("Heading") == "FINISHED!", "the treads climb the ramp: %s" % _text("Heading"))
	expect(App.state == "RESULTS" and bool(_disk()["tutorial_complete"]), "the tutorial is over and saved")
	expect(Progress.record(Save.data, "ramp")["finished"] and int(Save.data["scrap"]) > 0, "the finish and its scrap are recorded")

	step("RETRY is straight back on the course (well inside two seconds)")
	var before := Time.get_ticks_msec()
	await tap_node("RetryButton")
	await wait_screen("test")
	var took := float(Time.get_ticks_msec() - before) / 1000.0
	expect(took < 2.0, "back on the course in %.2f s" % took)
	await wait_screen("results", 25.0)
	await wait(0.6)

	# ---- T02 and T06 ---------------------------------------------------------------------------------
	step("swap one part: pram wheels slide back down the ramp (T02), and it stays funny (T06)")
	await tap_node("PartsButton")
	await wait_screen("garage")
	await wait(0.5)
	var grip_before := float(Robot.ratings(Robot.stats(Progress.build(Save.data), GameData.parts(), GameData.tuning()))["grip"])
	await _fit("wheels")
	var grip_after := float(Robot.ratings(Robot.stats(Progress.build(Save.data), GameData.parts(), GameData.tuning()))["grip"])
	expect(grip_after < grip_before, "the grip bar drops (%.1f to %.1f)" % [grip_before, grip_after])
	var scrap := int(Save.data["scrap"])
	var medals: Array = (Progress.record(Save.data, "ramp")["medals"] as Array).duplicate()
	await _test_and_wait()
	audit_layout()
	await shot("slid_back")
	expect(_text("Heading") == "SLID BACK", "the same course, a different ending: %s" % _text("Heading"))
	expect(_text("ReasonLabel").contains("grip"), "the reason names grip: %s" % _text("ReasonLabel"))
	expect(_text("StatLabel").contains("grip"), "and shows this robot's grip: %s" % _text("StatLabel"))
	expect(find("BlueprintStamp") != null and _text("NoMedalLabel").contains("nothing lost"), "a blueprint stamp, and no penalty (T06)")
	expect(int(Save.data["scrap"]) >= scrap and Progress.record(Save.data, "ramp")["medals"] == medals, "no scrap lost, no medal granted (T04)")
	expect((Save.data["stamps"] as Array).size() >= 1, "the stamp goes on the garage wall")

	# ---- the gap, with a real BOOST tap ------------------------------------------------------------------
	step("the gap course: pram wheels and a well-timed BOOST")
	await tap_node("PartsButton")
	await wait_screen("garage")
	await wait(0.4)
	await tap_node("CourseGapButton")
	await wait(0.2)
	await tap_node("TestButton")
	await wait_screen("test")
	await wait_until(func() -> bool: return _sim() != null and _sim().x >= 4.0, 8.0)
	await tap_node("BoostButton")
	await wait(0.3)
	expect(_sim() != null and _sim().boosts_used == 1, "the BOOST button fires a burst")
	await shot("gap_boost")
	await wait_until(func() -> bool: return _sim() != null and not _sim().grounded, 6.0)
	await shot("gap_flying")
	await wait_screen("results", 20.0)
	await wait(0.8)
	expect(_text("Heading") == "FINISHED!", "over the gap: %s" % _text("Heading"))
	await shot("gap_results")

	# ---- the shop and the crate ---------------------------------------------------------------------------
	step("buy a part with scrap")
	await tap_node("PartsButton")
	await wait_screen("garage")
	await wait(0.4)
	Save.data["scrap"] = maxi(int(Save.data["scrap"]), 120)   # the bot is given scrap so it need not grind
	await tap_node("TabHeadButton")
	await wait(0.2)
	var have := int(Save.data["scrap"])
	var card := await wait_for("PartGyro")
	var p := card.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	if p != null:
		(p as ScrollContainer).ensure_control_visible(card)
		await wait(0.2)
	await tap_node("PartGyro")
	await wait_for("ConfirmModal")
	await wait(0.3)
	audit_layout()
	await shot("buy")
	await tap_node("YesButton")
	await wait(0.4)
	expect(Progress.owns(Save.data, "gyro") and int(Save.data["scrap"]) == have - 40, "the Gyro Dome is bought for 40")
	expect(str(Progress.build(Save.data)["head"]) == "gyro", "and fitted")

	step("the crate: a light robot is stuck, a heavy one pushes it")
	await tap_node("CoursePushButton")
	await wait(0.2)
	await _test_and_wait()
	expect(_text("Heading") == "STUCK", "barrel on wheels cannot move 120 kg: %s" % _text("Heading"))
	expect(_text("ReasonLabel").contains("needs more than"), "and says by how much: %s" % _text("ReasonLabel"))
	await tap_node("PartsButton")
	await wait_screen("garage")
	await wait(0.4)
	await _fit("fridge")
	await _fit("treads")
	await shot("pusher")
	await _test_and_wait()
	expect(_text("Heading") == "FINISHED!", "the fridge on treads pushes it home: %s" % _text("Heading"))

	# ---- the shelf, the save --------------------------------------------------------------------------------
	step("the trophy shelf and the wall of failures")
	await tap_node("PartsButton")
	await wait_screen("garage")
	await wait(0.4)
	await tap_node("TrophiesButton")
	await wait_screen("trophies")
	await wait(0.6)
	audit_layout()
	await shot("trophies")
	expect(_text("MedalCount").begins_with("%d of 9" % Progress.medal_count(Save.data)) and Progress.medal_count(Save.data) >= 3, "the shelf counts the medals: %s" % _text("MedalCount"))
	expect(find("StampWall") != null, "the failed tests are on the wall")
	await tap_node("BackButton")
	await wait_screen("garage")
	await wait(0.4)

	step("app sent to the background: paused and saved, robot and all (T05)")
	App.notification(NOTIFICATION_APPLICATION_PAUSED)
	Save.notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait_frames(4)
	var saved := _disk()
	expect(saved["build"] == Progress.build(Save.data), "the robot on the bench is in the save file exactly: %s" % JSON.stringify(saved["build"]))
	expect(int(saved["scrap"]) == int(Save.data["scrap"]) and (saved["owned"] as Array).has("gyro"), "with the scrap and the parts bought")
	if App.state == "PAUSED":
		await tap_node("ResumeButton")
		await wait(0.3)

	step("home shows what was done")
	await tap_node("HomeButton")
	await wait_screen("home")
	await wait(0.6)
	audit_layout()
	await shot("home_end")
	expect(_text("PlayButton") == "CONTINUE", "home offers CONTINUE")
	expect(_text("MedalCount").contains("of 9 medals"), "and counts the medals: %s" % _text("MedalCount"))
	audit_touch_targets()
