extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Build a robot from three parts: a head, a body and a base. Drag a part from the tray onto the robot, or tap it. Tap a part on the robot to take it off.\n\nPick a course and press TEST. The robot drives by itself for up to 15 seconds; your one button is BOOST - a burst of speed, a hop or a jet, depending on the base.\n\nIf it tips over, slides back, falls in the gap or gets stuck, the results say why and which stat to improve. Change one part and try again!\n\nFinishing earns scrap (and the bolts you pick up). Buy new parts in the tray. Medals: bronze for finishing, silver and gold for finishing fast. A test that runs out of time earns no medal."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/LilitaOne-Regular.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), display, 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"garage": load("res://scenes/garage.tscn"),
			"test": load("res://scenes/test.tscn"),
			"results": load("res://scenes/results.tscn"),
			"trophies": load("res://scenes/trophies.tscn"),
		},
		"first": "home",
		"bg": Pal.PAPER,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Junkbot Garage %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Junkbot Garage\nGame design, code, art and sound are original to this project.\n\nFonts: Nunito and Lilita One, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	if App.current != null and App.current.has_method("restart"):
		m.add_action("Start over", "secondary", func() -> void:
			App.resume()
			App.current.call("restart"), "retry", "PauseRestart")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Back to the garage", "ghost", func() -> void:
		App.resume()
		if App.current != null and App.current.has_method("leave_to_home"):
			App.current.call("leave_to_home")
		else:
			App.go("garage", {}), "home", "PauseHome")
	return m
