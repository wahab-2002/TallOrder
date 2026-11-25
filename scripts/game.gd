extends Node2D

const LevelLoader := preload("res://scripts/level/level_loader.gd")
const Pip := preload("res://scripts/player/pip.gd")
const BACKGROUNDS := ["Green", "Yellow", "Gray", "Purple"]
const HALF_VIEW := Vector2(240, 135)

var _stage: LevelLoader
var _stage_number: int
var _fruit: int
var _all_sizes: bool
var _collision_debug: bool
var _stats_debug: bool
var _look_ahead: float
var _shake_time: float
var _drift: float

@onready var _camera: Camera2D = $Camera2D
@onready var _pattern: Sprite2D = $Backdrop/Pattern
@onready var _status: Label = $HUD/Status
@onready var _prompt: Label = $HUD/Prompt
@onready var _stats: Label = $HUD/Stats


func _ready() -> void:
	_load_stage(1)


func _load_stage(number: int) -> void:
	var next := LevelLoader.new()
	next.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(next)
	if not next.load_stage(number):
		next.queue_free()
		return
	if is_instance_valid(_stage):
		remove_child(_stage)
		_stage.queue_free()
	get_tree().paused = false
	_stage = next
	_stage_number = number
	_fruit = 0
	_look_ahead = 0.0
	_shake_time = 0.0
	_stage.show_collision = _collision_debug
	if _all_sizes:
		_stage.pip.largest_size = 2
	_stage.fruit_collected.connect(_count_fruit)
	_stage.pip.slam_landed.connect(_on_slam)
	_pattern.texture = load("res://assets/pixel_adventure_1/Background/%s.png" % BACKGROUNDS[number - 1])
	_update_view(0.0)


func _count_fruit() -> void:
	_fruit += 1


func _on_slam(_landing_rectangle: Rect2) -> void:
	_shake_time = 0.25


func _process(delta: float) -> void:
	if not get_tree().paused and is_instance_valid(_stage):
		_update_view(delta)


func _update_view(delta: float) -> void:
	var pip := _stage.pip
	_look_ahead = move_toward(_look_ahead, pip.velocity.x * 0.18, delta * 150.0)
	var center := pip.position + Vector2(_look_ahead, -60)
	_shake_time = maxf(_shake_time - delta, 0.0)
	if _shake_time > 0.0:
		center += Vector2.from_angle(_shake_time * 140.0) * 3.0
	_camera.position = center.clamp(Vector2(_stage.bounds.position) + HALF_VIEW,
		Vector2(_stage.bounds.end) - HALF_VIEW).round()
	_drift += delta * 3.0
	var scroll := _camera.position * 0.3 + Vector2(_drift, 0)
	_pattern.position = -Vector2(fposmod(scroll.x, 64), fposmod(scroll.y, 64)).floor()
	_status.text = "Fruit %d    Hearts %d" % [_fruit, pip.hearts]
	_prompt.text = _stage.nearby_prompt()
	if _stats_debug:
		_stats.text = "%s   Velocity %.0f, %.0f px/s\nLast jump %.2f high · %.2f across (tiles)" % [
			Pip.SIZE_NAMES[pip.size_index], pip.velocity.x, pip.velocity.y,
			pip.last_jump.x, pip.last_jump.y]
	if _collision_debug:
		_stage.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_tree().paused = not get_tree().paused
		if get_tree().paused:
			_prompt.text = "PAUSED"
		get_viewport().set_input_as_handled()
	if not OS.is_debug_build() or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo or not is_instance_valid(_stage):
		return
	match key.physical_keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			_load_stage(key.physical_keycode - KEY_1 + 1)
		KEY_F1:
			_all_sizes = true
			_stage.pip.largest_size = 2
		KEY_F2:
			_collision_debug = not _collision_debug
			_stage.show_collision = _collision_debug
			_stage.queue_redraw()
		KEY_F3:
			_stats_debug = not _stats_debug
			_stats.visible = _stats_debug
