extends TestCase
## Boots the real main scene headless and walks the whole flow:
## BOOT -> HOME -> garage (TUTORIAL) -> a refused TEST (T01) -> a test run ->
## RESULTS -> PAUSED during a run -> app closed and reopened -> HOME -> reset.
## On the way it checks, through the real screens and the real save file, that
## the exact robot survives a restart (T05) and a run pays once (T04).

var _main: Node


func _wait(cond: Callable, max_frames: int = 1800) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()





func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	eq((_button("PlayButton") as Button).text, "PLAY", "a new player is offered PLAY")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("garage"), "the garage")
	eq(App.state, "TUTORIAL", "a first visit is guided")
	# T01: no base, no test
	ok(await _press("TestButton"), "TEST with no base")
	eq(App.screen_name, "garage", "does not start")
	eq(int(Save.data["tests"]), 0, "and counts nothing")
	App.current.call("_fit", "treads")
	eq(str(Progress.build(Save.data)["base"]), "treads", "treads fitted")
	ok(await _press("TestButton"), "TEST")
	ok(await _on("test"), "on the course")
	for i in 20:
		await tree.process_frame
	App.handle_back()
	eq(App.state, "PAUSED", "the back button pauses a test")
	ok(tree.paused, "the scene tree is paused")
	ok(await _press("ResumeButton"), "Resume")
	ok(await _wait(func() -> bool: return App.screen_name == "results" and not App.transitioning, 3000), "the run ends")
	ok(bool(_disk()["tutorial_complete"]), "the tutorial is saved as done")
	var scrap := int(Save.data["scrap"])
	ok(scrap > 0, "the finish paid scrap (%d)" % scrap)
	var session: RunSession = App.current.get("_session")
	session.finish(Save.data)
	session.finish(Save.data)
	eq(int(Save.data["scrap"]), scrap, "a run pays once however often it is finished (T04)")
	# change the robot, then close the app
	Save.data["scrap"] = 200
	Progress.buy(Save.data, "gyro")
	Progress.set_part(Save.data, "head", "gyro")
	Progress.set_part(Save.data, "body", "fridge")
	var build := Progress.build(Save.data).duplicate()
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened to HOME")
	eq((_button("PlayButton") as Button).text, "CONTINUE", "CONTINUE is offered")
	eq(Progress.build(Save.data), build, "the exact robot is on the bench (T05)")
	ok(Progress.owns(Save.data, "gyro"), "with the part bought")
	ok(await _press("PlayButton"), "CONTINUE")
	ok(await _on("garage"), "the garage")
	eq(App.state, "HOME", "no tutorial again")
	# reset
	Save.reset_progress()
	App.go("home", {})
	ok(await _on("home"), "home after a reset")
	eq(Progress.build(Save.data), {"head": "bucket", "body": "barrel", "base": ""}, "a new robot with no base")
	eq(int(Save.data["scrap"]), 0, "no scrap")
	App.reset_for_tests()
	Save.path_override = ""
