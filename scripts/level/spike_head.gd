extends Node2D

signal sound_requested(name: String, pitch: float)
const ArcadeAudio := preload("res://scripts/arcade_audio.gd")

const Pip := preload("res://scripts/player/pip.gd")
const AnimationStrips := preload("res://scripts/animation_library.gd")
const ART := "Traps/Spike Head/"
const SIZE := Vector2(54, 52)
const DROP_SPEED := 500.0

enum Phase { WAITING, DELAY, DROPPING, LANDED, RISING }

var pip: Pip
var _phase: Phase
var _rest: Vector2
var _floor_y: float
var _trigger_x: float
var _trigger_range: float
var _wave_delay: float
var _wait: float
var _rise_speed: float
var _timer: float
var _wave: bool
var _wave_armed := true
var _art: AnimatedSprite2D
var _ambient: AudioStreamPlayer2D


func _ready() -> void:
	_ambient = ArcadeAudio.ambient(self, "grind")


func setup(center_x: float, beat_left: float, floor_y: float, record: Dictionary) -> void:
	_floor_y = floor_y
	_rest = Vector2(center_x, floor_y - float(record["bottom_px_above_floor"]))
	position = _rest
	_wait = float(record["wait_s"])
	_rise_speed = float(record["rise_px_s"])
	_wave = record["mode"] == "wave"
	if _wave:
		_trigger_x = beat_left + float(record["wave_trigger_x"]) * 16.0
		# The head drops as the advancing wave clears its footprint.
		_wave_delay = (center_x + SIZE.x / 2.0 - _trigger_x) / float(record["wave_speed_px_s"])
	else:
		_trigger_range = 96.0 if str(record["trigger"]).ends_with("within 6 tiles") else INF
	_art = AnimatedSprite2D.new()
	_art.position.y = -SIZE.y / 2.0
	_art.sprite_frames = SpriteFrames.new()
	AnimationStrips.add_strip(_art.sprite_frames, "idle", ART + "Idle.png", Vector2i(SIZE), true)
	AnimationStrips.add_strip(_art.sprite_frames, "land", ART + "Bottom Hit (54x52).png",
		Vector2i(SIZE), false)
	add_child(_art)
	_art.play(&"idle")


func _physics_process(delta: float) -> void:
	if pip == null:
		return
	var player := pip.body_rect()
	match _phase:
		Phase.WAITING:
			if _wave:
				if pip.position.x < _trigger_x:
					_wave_armed = true
				elif _wave_armed and pip.position.x < position.x + SIZE.x / 2.0:
					_wave_armed = false
					_timer = _wave_delay
					_phase = Phase.DELAY
			else:
				var distance := player.position.y - position.y
				if absf(pip.position.x - position.x) < SIZE.x / 2.0 \
						and player.end.y > position.y and distance <= _trigger_range:
					_phase = Phase.DROPPING
		Phase.DELAY:
			_timer -= delta
			if _timer <= 0.0:
				_phase = Phase.DROPPING
		Phase.DROPPING:
			var next_y := minf(_floor_y, position.y + DROP_SPEED * delta)
			var ray := PhysicsRayQueryParameters2D.create(position, Vector2(position.x, next_y + 0.1), 1)
			var impact := get_world_2d().direct_space_state.intersect_ray(ray)
			position.y = next_y if impact.is_empty() else Vector2(impact["position"]).y
			if not impact.is_empty() or next_y == _floor_y:
				_phase = Phase.LANDED
				_timer = _wait
				_art.play(&"land")
				if absf(pip.position.x - position.x) < 240.0:
					sound_requested.emit("crash", 0.8)
		Phase.LANDED:
			_timer -= delta
			if _timer <= 0.0:
				_phase = Phase.RISING
				_art.play(&"idle")
		Phase.RISING:
			position.y = move_toward(position.y, _rest.y, _rise_speed * delta)
			if position.y == _rest.y:
				_phase = Phase.WAITING
	ArcadeAudio.set_ambient(_ambient, _phase in [Phase.DROPPING, Phase.RISING])
	var hurtbox := Rect2(position - Vector2(24, 50), Vector2(48, 50))
	if hurtbox.intersects(player):
		pip.hurt("spike_head")


func reset(_cause: String) -> void:
	position = _rest
	_wave_armed = true
	_phase = Phase.WAITING
	_art.play(&"idle")
