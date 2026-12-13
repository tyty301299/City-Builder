class_name CitySlots
extends RefCounted
## Keep the legacy campaign filename; creative cities have independent backups.

const MODES: Array[String] = ["campaign", "sandbox", "showcase"]
const NAMES: Dictionary = {"campaign": "Chiến dịch", "sandbox": "Xây tự do", "showcase": "Bản mẫu"}
var _campaign_path: String


func _init(campaign_path: String = "user://city-v1.json") -> void:
	_campaign_path = campaign_path


func path_for(mode: String) -> String:
	match mode:
		"campaign": return _campaign_path
		"sandbox": return _campaign_path.get_base_dir().path_join("city-sandbox-v1.json")
		"showcase": return _campaign_path.get_base_dir().path_join("city-showcase-v1.json")
	return ""


func availability() -> Dictionary:
	var result: Dictionary = {}
	for mode: String in MODES:
		var path: String = path_for(mode)
		result[mode] = FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")
	return result
