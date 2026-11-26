class_name RunSession
extends RefCounted
## One test of the robot on the bench: checks the robot is complete and the
## course open (blueprint T01), counts the attempt, and pays out once when it
## ends (T04: a timeout or a crash pays no medal).

var course_id: String
var build: Dictionary
var run: TestRun
var run_id: int = 0
var banked: Dictionary = {}
var finished: bool = false


func _init(p_course: String, p_build: Dictionary) -> void:
	course_id = p_course
	build = p_build.duplicate()


func start(d: Dictionary) -> Dictionary:
	var check := Robot.check(build, GameData.parts())
	if not bool(check["ok"]):
		return check
	if not Progress.course_open(d, course_id):
		return {"ok": false, "missing": [], "text": Progress.locked_text(course_id)}
	run_id = Progress.begin_run(d, course_id)
	run = TestRun.new(GameData.course(course_id), build, GameData.parts(), GameData.tuning())
	banked = {}
	finished = false
	return {"ok": true, "missing": [], "text": ""}


## Call when the run has ended. Pays out once, however often it is called.
func finish(d: Dictionary) -> Dictionary:
	if run == null or not run.dead:
		return {"banked": false, "scrap": 0, "new_medals": [], "first": false, "best": false}
	if finished:
		return banked
	finished = true
	banked = Progress.bank(d, run_id, course_id, run.result(), build)
	return banked
