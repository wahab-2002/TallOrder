extends RefCounted

const SCORES := "user://highscores.json"
const SETTINGS := "user://settings.cfg"
const DEFAULT_SETTINGS := {"music": 3, "sound": 8, "fullscreen": false, "crt": false}
const VOLUME_SETTINGS_VERSION := 1

var scores: Array[Dictionary]
var settings: Dictionary


func load_all() -> void:
	settings = DEFAULT_SETTINGS.duplicate()
	var config := ConfigFile.new()
	if config.load(SETTINGS) == OK:
		for key: String in settings:
			var value: Variant = config.get_value("arcade", key, settings[key])
			if typeof(value) == typeof(settings[key]):
				settings[key] = clampi(value, 0, 8) if value is int else value
		var volume_version: Variant = config.get_value("arcade", "volume_settings_version", 0)
		if not volume_version is int or volume_version < VOLUME_SETTINGS_VERSION:
			settings["music"] = DEFAULT_SETTINGS["music"]
			settings["sound"] = DEFAULT_SETTINGS["sound"]
			save_settings()
	if not FileAccess.file_exists(SCORES):
		return
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCORES))
	if not rows is Array:
		return
	for row: Variant in rows:
		if not row is Dictionary or not row.get("name") is String or not (
				row.get("score") is float or row.get("score") is int) or not (
				row.get("stage") is float or row.get("stage") is int):
			continue
		var name: String = row["name"]
		var stage := int(row["stage"])
		var points := int(row["score"])
		if name.length() == 3 and name.is_valid_identifier() and name == name.to_upper() \
				and stage >= 1 and stage <= 4 and points >= 0:
			scores.append({"name": name, "score": points, "stage": stage})
	_sort_scores()


func save_settings() -> void:
	var config := ConfigFile.new()
	for key: String in settings:
		config.set_value("arcade", key, settings[key])
	config.set_value("arcade", "volume_settings_version", VOLUME_SETTINGS_VERSION)
	if config.save(SETTINGS) != OK:
		push_warning("Could not save arcade settings.")


func high_score() -> int:
	return 0 if scores.is_empty() else int(scores.front()["score"])


func qualifies(points: int) -> bool:
	return scores.size() < 10 or points > int(scores.back()["score"])


func add_score(initials: String, points: int, stage: int) -> void:
	if not qualifies(points):
		return
	scores.append({"name": initials, "score": points, "stage": stage})
	_sort_scores()
	var output := FileAccess.open(SCORES + ".tmp", FileAccess.WRITE)
	if output == null:
		push_warning("Could not write arcade high scores.")
		return
	output.store_string(JSON.stringify(scores))
	output.close()
	var error := DirAccess.rename_absolute(ProjectSettings.globalize_path(SCORES + ".tmp"),
		ProjectSettings.globalize_path(SCORES))
	if error != OK:
		push_warning("Could not save arcade high scores: " + error_string(error))


func _sort_scores() -> void:
	scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	if scores.size() > 10:
		scores.resize(10)
