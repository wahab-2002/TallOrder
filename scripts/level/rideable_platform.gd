extends AnimatableBody2D

signal dropped_under_normal
signal sound_requested(name: String, pitch: float)
const ArcadeAudio := preload("res://scripts/arcade_audio.gd")

const AnimationStrips := preload("res://scripts/animation_library.gd")
const Pip := preload("res://scripts/player/pip.gd")
const CHAIN := preload("res://assets/pixel_adventure_1/Traps/Platforms/Chain.png")
const FALL_TIME := 3.0

var pip: Pip
var dropped: bool
var reset_on_checkpoint_retry: bool
var _falling: bool
var _elevator: bool
var _top_limit: float
var _bottom_limit: float
var _slam_pending: bool
var _start: Vector2
var _end: Vector2
var _speed: float
var _elapsed: float
var _standing_time: float
var _wobble_time: float
var _fall_time: float
var _art: AnimatedSprite2D
var _collider: CollisionShape2D
var _dimensions: Vector2


var _ambient: AudioStreamPlayer2D


func _ready() -> void:
	if _elevator:
		_ambient = ArcadeAudio.ambient(self, "grind")


func setup(symbol: String, top_left: Vector2, record: Dictionary) -> void:
	sync_to_physics = false
	collision_mask = 0
	_falling = symbol == "_"
	var brown := not str(record.get("type", "")).begins_with("grey")
	_dimensions = Vector2(32, 10 if _falling else 8)
	position = top_left + _dimensions / 2.0
	_start = position
	var art_path := "Traps/Falling Platforms/On (32x10).png"
	if not _falling:
		var path: Array = record["path_cells"]
		_end = _start + Vector2(float(path[1]["x"]) - float(path[0]["x"]),
			float(path[1]["row"]) - float(path[0]["row"])) * 16.0
		_speed = float(record["speed_px_s"])
		art_path = "Traps/Platforms/%s On (32x8).png" % ("Brown" if brown else "Grey")
	_setup_body(art_path, _falling or brown)


func setup_elevator(center_x: float, floor_y: float, record: Dictionary) -> void:
	sync_to_physics = false
	collision_mask = 0
	_elevator = true
	reset_on_checkpoint_retry = bool(record.get("reset_on_checkpoint_retry", false))
	_dimensions = Vector2.ONE * float(record["size_px"])
	var half_height := _dimensions.y / 2.0
	position = Vector2(center_x, floor_y - float(record["bottom_px_above_floor"]) - half_height)
	_start = position
	_top_limit = floor_y - float(record["max_bottom_px"]) - half_height
	_bottom_limit = floor_y - float(record["min_bottom_px"]) - half_height
	_speed = float(record["speed_px_s"])
	_setup_body("Traps/Rock Head/Idle.png", false)


func reset_for_checkpoint_retry(_cause: String) -> void:
	if pip.checkpoint_x() < _start.x:
		position = _start
		_slam_pending = false


func _setup_body(art_path: String, one_way: bool) -> void:
	_collider = CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = _dimensions
	_collider.shape = rectangle
	_collider.one_way_collision = one_way
	add_child(_collider)
	_art = AnimatedSprite2D.new()
	_art.sprite_frames = SpriteFrames.new()
	AnimationStrips.add_strip(_art.sprite_frames, "idle", art_path, Vector2i(_dimensions), true)
	add_child(_art)
	_art.play(&"idle")


func _physics_process(delta: float) -> void:
	if not is_instance_valid(pip):
		return
	if _falling:
		_update_falling(delta)
		return
	if _elevator:
		var previous := position.y
		if _slam_pending:
			position.y = _bottom_limit
			_slam_pending = false
			sound_requested.emit("crash", 0.9)
		elif absf(pip.position.y - (position.y - _dimensions.y / 2.0)) <= 1.0 \
				and pip.stands_on(self):
			var target := _bottom_limit if pip.size_index >= 2 else _top_limit
			position.y = move_toward(position.y, target, _speed * delta)
		ArcadeAudio.set_ambient(_ambient, previous != position.y)
		return
	var distance := _start.distance_to(_end)
	if distance > 0.0:
		_elapsed += delta
		position = _start.lerp(_end, pingpong(_elapsed * _speed, distance) / distance)
		queue_redraw()


func _update_falling(delta: float) -> void:
	if dropped:
		_fall_time += delta
		_art.position.y = 500.0 * _fall_time * _fall_time
		if _fall_time >= FALL_TIME and not pip.body_rect().intersects(
				Rect2(position - _dimensions / 2.0, _dimensions)):
			dropped = false
			_art.position.y = 0.0
			_collider.disabled = false
		return
	var occupied := pip.stands_on(self)
	if occupied and pip.size_index == 0:
		_wobble_time += delta
		_art.rotation = sin(_wobble_time * TAU * 4.0) * 0.07
		_standing_time = 0.0
		return
	_wobble_time = 0.0
	_art.rotation = 0.0
	if not occupied:
		_standing_time = 0.0
		return
	_standing_time += delta
	if pip.size_index == 2 or _standing_time >= 0.4:
		drop()
		if pip.size_index == 1:
			dropped_under_normal.emit()


func drop() -> void:
	if dropped:
		return
	_standing_time = 0.0
	_fall_time = 0.0
	dropped = true
	_art.rotation = 0.0
	_collider.disabled = true


func on_slam() -> void:
	if not pip.stands_on(self):
		return
	if _elevator:
		_slam_pending = true
	elif _falling:
		drop()


func _draw() -> void:
	if _falling or _elevator:
		return
	var start := _start - position
	var end := _end - position
	for index in range(0, ceili(start.distance_to(end)), CHAIN.get_height()):
		draw_texture(CHAIN, start.move_toward(end, index).round() - CHAIN.get_size() / 2.0)
