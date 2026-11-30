extends RefCounted

const FOLDER := "user://playtest_logs"

var seconds: float
var deaths: int
var _current_beat: String
var _beats: Dictionary[String, BeatStats]
var _events: FileAccess
var _summary_path: String


class BeatStats:
	var seconds: float
	var deaths: int
	var hits: int


func start(beat_ids: Array[String]) -> void:
	for id in beat_ids:
		_beats[id] = BeatStats.new()
	var path := ProjectSettings.globalize_path(FOLDER)
	var error := DirAccess.make_dir_recursive_absolute(path)
	if error != OK:
		push_warning("Could not create playtest log folder %s: %s" % [path, error_string(error)])
		return

	var timestamp := Time.get_datetime_string_from_system().replace(":", "-")
	var base := FOLDER.path_join("session_" + timestamp)
	var stem := base
	var suffix := 2
	while FileAccess.file_exists(stem + ".csv"):
		stem = "%s_%d" % [base, suffix]
		suffix += 1
	_summary_path = stem + "_summary.csv"
	_events = FileAccess.open(stem + ".csv", FileAccess.WRITE)
	if _events == null:
		push_warning("Could not open playtest event log: %s" % error_string(FileAccess.get_open_error()))
		return
	_events.store_csv_line(PackedStringArray(["time", "beat_id", "event", "detail", "pip_x", "pip_y"]))
	_events.flush()


func advance(delta: float) -> void:
	seconds += delta
	if not _current_beat.is_empty():
		_beats[_current_beat].seconds += delta


func record(beat_id: String, location: Vector2, event: String = "", detail: String = "") -> void:
	if beat_id != _current_beat:
		_current_beat = beat_id
		_write("beat_enter", "", location)
	match event:
		"death":
			deaths += 1
			_beats[beat_id].deaths += 1
		"hit":
			_beats[beat_id].hits += 1
	if not event.is_empty():
		_write(event, detail, location)


func _write(event: String, detail: String, location: Vector2) -> void:
	if _events != null:
		_events.store_csv_line(PackedStringArray(["%.3f" % seconds, _current_beat,
			event, detail, "%.2f" % location.x, "%.2f" % location.y]))
		_events.flush()


func finish() -> void:
	if _events == null:
		return
	_events.close()
	_events = null
	var summary := FileAccess.open(_summary_path, FileAccess.WRITE)
	if summary == null:
		push_warning("Could not open playtest summary: %s" % error_string(FileAccess.get_open_error()))
		return
	summary.store_csv_line(PackedStringArray(["beat_id", "seconds", "deaths", "hits"]))
	for id in _beats:
		var beat: BeatStats = _beats[id]
		summary.store_csv_line(PackedStringArray([id, "%.3f" % beat.seconds, str(beat.deaths), str(beat.hits)]))
