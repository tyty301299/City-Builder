extends Node

var passed := 0
var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	if condition:
		passed += 1
	else:
		failures.append(message)


func _ready() -> void:
	if not OS.has_feature("ios") or not OS.has_environment("SIMULATOR_UDID"):
		return
	var folder := "user://session-" + str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	# Exercise game logic and storage independently of the software renderer.
	RenderingServer.render_loop_enabled = false
	await SessionChecks.new().run(self, folder)
	RenderingServer.render_loop_enabled = true
	var result := FileAccess.open(folder.path_join("result.json"), FileAccess.WRITE)
	result.store_string(JSON.stringify({"passed": passed, "failures": failures}))
	result.close()
	var label := Label.new()
	label.text = "Simulator QA · %d passed · %d failed" % [passed, failures.size()]
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(label)
