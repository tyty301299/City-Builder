extends SceneTree
## Executed externally against an exported PCK; never shipped in the game.


func _init() -> void:
	var errors: Array[String] = []
	var expected: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--expected-version="):
			expected = argument.trim_prefix("--expected-version=")
	var version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	if expected.is_empty() or version != expected:
		errors.append("export version %s differs from source %s" % [version, expected])
	for path: String in ["res://scenes/main.tscn", "res://scripts/builder.gd", "res://scripts/city_game.gd", "res://scripts/city_life.gd", "res://scripts/city_traffic.gd", "res://scripts/city_neighborhood.gd", "res://scripts/city_service_view.gd", "res://models/modern/hatch.tscn", "res://models/modern/house_a.tscn", "res://models/modern/toy_material.tres", "res://content/campaign.tres", "res://content/development.tres"]:
		if not ResourceLoader.exists(path):
			errors.append("missing gameplay resource: " + path)
	for path: String in ["res://tests/verify_game.gd", "res://tests/session_checks.gd", "res://tests/audit_export.gd", "res://scenes/ui_review.tscn", "res://scenes/service_review.tscn", "res://scenes/life_review.tscn", "res://scenes/development_review.tscn", "res://scenes/interaction_review.tscn", "res://scenes/world_review.tscn", "res://scripts/ui_review.gd", "res://scripts/service_review.gd", "res://scripts/life_review.gd", "res://scripts/development_review.gd", "res://scripts/interaction_review.gd", "res://scripts/world_review.gd"]:
		if ResourceLoader.exists(path):
			errors.append("test fixture shipped in normal export: " + path)
	for path: String in ["res://scenes/performance_review.tscn", "res://scripts/performance_review.gd", "res://tests/frame_statistics.gd", "res://tests/investment_checks.gd", "res://scenes/investment_review.tscn", "res://scripts/investment_review.gd"]:
		if ResourceLoader.exists(path):
			errors.append("benchmark fixture shipped in normal export: " + path)
	for path: String in ["res://scripts/city_growth_choices.gd", "res://scripts/city_growth_panel.gd"]:
		if not ResourceLoader.exists(path):
			errors.append("missing growth guidance resource: " + path)
	for path: String in ["res://tests/growth_choice_checks.gd", "res://scenes/growth_review.tscn", "res://scripts/growth_review.gd"]:
		if ResourceLoader.exists(path):
			errors.append("growth fixture shipped in normal export: " + path)
	for error: String in errors:
		push_error("FAIL: " + error)
	print("CITY EXPORT AUDIT: %s · %s" % ["PASS" if errors.is_empty() else "FAIL", version])
	quit(0 if errors.is_empty() else 1)
