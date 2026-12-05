extends Node2D

signal sound_requested(name: String, pitch: float)
signal defeated(enemy: Node2D, method: String)

const PlantSeed := preload("res://scripts/level/plant_seed.gd")
const Pip := preload("res://scripts/player/pip.gd")
const AnimationStrips := preload("res://scripts/animation_library.gd")
const ART := "res://assets/pixel_adventure_2/Enemies/"
const POINTS := {"mushroom": 100, "turtle": 200, "plant": 200, "rino": 400,
	"rock1": 500, "rock2": 200, "rock3": 100}
const TURTLE_FIRST_EXTENDED_FRAME := 3
const TURTLE_LAST_RETRACTING_SPIKE_FRAME := 5
const PLANT_MIN_RANGE := 32.0
const PLANT_RELEASE_FRAME := 4

var pip: Pip
var kind: String
var enemy_class: int
var alive := true
var asleep: bool
var spikes_out: bool:
	get:
		match _art.animation:
			&"out": return true
			&"extend": return _art.frame >= TURTLE_FIRST_EXTENDED_FRAME
			&"retract": return _art.frame <= TURTLE_LAST_RETRACTING_SPIKE_FRAME
		return false
var beat_id: String
var root_index: int
var _direction: float
var _clock: float
var _hitbox: Rect2
var _art: AnimatedSprite2D
var _popup: String
var _stunned: bool
var _speed: float
var _fire_interval: float
enum RinoPhase { PATROL, WINDUP, CHARGE, STUN }
var _rino_phase: RinoPhase
var _rino_charge_speed: float
var _windup_time: float
var _stun_time: float
var _charge_range: float
var _rock_vertical: float
var _split_kick: float

signal popup_requested(message: String)


func setup(record: Dictionary, feet: Vector2, popup: String) -> void:
	kind = record["type"]
	position = feet
	_direction = 1.0 if record["facing"] == "right" else -1.0
	_popup = popup
	var frame: Vector2i
	var path: String
	var idle: String
	var hit: String
	var scale_factor := 1
	match kind:
		"mushroom":
			frame = Vector2i(32, 32)
			path = "Mushroom/"
			idle = "Run (32x32).png"
			hit = "Hit.png"
			_hitbox = Rect2(-11, -17, 22, 17)
			_speed = float(record.get("speed_px_s", 40))
		"turtle":
			frame = Vector2i(44, 26)
			path = "Turtle/"
			idle = "Idle 2 (44x26).png"
			hit = "Hit (44x26).png"
			scale_factor = 2
			enemy_class = 1
			asleep = record.get("asleep", false)
			_hitbox = Rect2(-36, -46, 72, 46)
		"plant":
			frame = Vector2i(44, 42)
			path = "Plant/"
			idle = "Idle (44x42).png"
			hit = "Hit (44x42).png"
			enemy_class = 1
			_hitbox = Rect2(-14, -35, 28, 35)
			_speed = float(record.get("seed_speed_px_s", 140))
			_fire_interval = float(record.get("fire_interval_s", 2.0))
		"rino":
			frame = Vector2i(52, 34)
			path = "Rino/"
			idle = "Idle (52x34).png"
			hit = "Hit (52x34).png"
			enemy_class = 1
			_hitbox = Rect2(-24, -30, 48, 30)
			_speed = float(record.get("patrol_speed_px_s", 40))
			_rino_charge_speed = float(record.get("charge_speed_px_s", 220))
			_windup_time = float(record.get("windup_s", 0.5))
			_stun_time = float(record.get("stun_s", 2.0))
			_charge_range = float(record.get("charge_range_tiles", 10)) * 16.0
		"rock1", "rock2", "rock3":
			var tier := int(kind.right(1)) - 1
			var frames := [Vector2i(38, 34), Vector2i(32, 28), Vector2i(22, 18)]
			var sizes := [Vector2(90, 93), Vector2(48, 48), Vector2(14, 15)]
			frame = frames[tier]
			var dimensions: Vector2 = sizes[tier]
			path = "Rocks/Rock%d_" % (tier + 1)
			idle = "Run (%dx%d).png" % [frame.x, frame.y]
			hit = "Hit.png" if tier == 0 else "Hit (%dx%d).png" % [frame.x, frame.y]
			scale_factor = 3 - tier
			enemy_class = 2 - tier
			_hitbox = Rect2(Vector2(-dimensions.x / 2.0, -dimensions.y), dimensions)
			_speed = float(record.get("speed_px_s", [30, 45, 60][tier]))
	_art = AnimatedSprite2D.new()
	_art.sprite_frames = SpriteFrames.new()
	_art.scale = Vector2.ONE * scale_factor
	_art.position.y = -frame.y * scale_factor / 2.0
	_art.flip_h = _direction > 0.0
	_clip("idle", path + idle, frame)
	_clip("hit", path + hit, frame, false)
	if kind == "turtle" and not asleep:
		_clip("out", path + "Idle 1 (44x26).png", frame)
		_clip("extend", path + "Spikes out (44x26).png", frame, false)
		_clip("retract", path + "Spikes in (44x26).png", frame, false)
	if kind == "plant":
		_clip("attack", path + "Attack (44x42).png", frame, false)
		_art.frame_changed.connect(_release_seed)
		_art.animation_finished.connect(_resume_plant_idle)
	if kind == "rino":
		_clip("run", path + "Run (52x34).png", frame)
		_clip("stun", path + "Hit Wall (52x34).png", frame, false)
	add_child(_art)
	if kind == "turtle" and not asleep:
		_cycle_spikes()
	else:
		_art.play(&"idle")


func _clip(clip: String, path: String, frame: Vector2i, loop := true) -> void:
	AnimationStrips.add_strip(_art.sprite_frames, clip, ART + path, frame, loop)


func bounds() -> Rect2:
	return Rect2(position + _hitbox.position, _hitbox.size)


func check_player(previous_feet: Vector2, approach_y: float) -> void:
	if not alive:
		return
	var player := pip.body_rect()
	var target := bounds()
	var aligned := player.end.x > target.position.x and player.position.x < target.end.x
	var stomp := aligned and approach_y > 0.0 and previous_feet.y <= target.get_center().y \
		and pip.position.y >= target.position.y
	if player.intersects(target) and (pip.mega_time > 0.0 or pip.shield_time > 0.0):
		defeat("mega" if pip.mega_time > 0.0 else "shield")
	elif stomp:
		if spikes_out and pip.size_index == 1:
			pip.hurt(kind)
			return
		var can_defeat := pip.size_index >= enemy_class or _stunned
		var direct_slam := pip.is_slamming()
		pip.position.y = target.position.y
		if direct_slam and can_defeat:
			pip.slam_target = self
			pip.finish_slam()
			pip.slam_target = null
			defeat("slam")
		else:
			pip.launch(5.0 if not can_defeat and kind == "turtle" else 2.5)
			if can_defeat:
				defeat("stomp")
			elif not _popup.is_empty():
				popup_requested.emit(_popup)
				_popup = ""
	elif player.intersects(target):
		if pip.size_index == 2 and enemy_class < 2:
			defeat("flatten")
		elif kind == "turtle" and asleep:
			var half_width := player.size.x / 2.0
			pip.position.x = target.position.x - half_width if previous_feet.x < position.x \
				else target.end.x + half_width
			pip.velocity.x = 0.0
		elif kind != "turtle" or spikes_out:
			pip.hurt(kind)


func defeat(method: String) -> void:
	if not alive:
		return
	alive = false
	_art.modulate = Color.WHITE
	_art.play(&"hit")
	_art.animation_finished.connect(_art.hide, CONNECT_ONE_SHOT)
	defeated.emit(self, method)


func _physics_process(delta: float) -> void:
	if not alive or not is_instance_valid(pip):
		return
	if kind == "plant" and not get_viewport_rect().intersects(
			get_global_transform_with_canvas() * _hitbox):
		return
	_clock += delta
	match kind:
		"mushroom":
			_walk(delta)
		"turtle":
			if not asleep:
				_cycle_spikes()
		"plant":
			if _art.animation == &"attack":
				if _art.frame < PLANT_RELEASE_FRAME and _player_in_plant_min_range():
					_art.play(&"idle")
			elif _clock >= _fire_interval and not _player_in_plant_min_range():
				_clock = 0.0
				_art.play(&"attack")
		"rino":
			_tick_rino(delta)
		"rock1", "rock2", "rock3":
			_tick_rock(delta)


func pop_out() -> void:
	_rock_vertical = -125.0
	_split_kick = 0.2


func _tick_rock(delta: float) -> void:
	_split_kick = maxf(0.0, _split_kick - delta)
	var step := _direction * (_speed + (50.0 if _split_kick > 0.0 else 0.0)) * delta
	var edge := position.x + _direction * _hitbox.size.x / 2.0
	var blocked := false
	for height in [2.0, _hitbox.size.y / 2.0, _hitbox.size.y - 1.0]:
		var y: float = position.y - height
		if _solid_between(Vector2(position.x, y), Vector2(edge + step, y)):
			blocked = true
			break
	if blocked:
		_direction *= -1.0
		_art.flip_h = _direction > 0.0
	else:
		position.x += step
	_rock_vertical += 750.0 * delta
	var motion := _rock_vertical * delta
	var height_offset := 0.0 if motion >= 0.0 else -_hitbox.size.y
	var origin := position + Vector2(0.0, height_offset)
	var ray := PhysicsRayQueryParameters2D.create(origin - Vector2(0, signf(motion) * 0.5),
		origin + Vector2(0, motion), 1)
	var impact := get_world_2d().direct_space_state.intersect_ray(ray)
	if impact.is_empty():
		position.y += motion
	else:
		position.y = Vector2(impact["position"]).y - height_offset
		_rock_vertical = 0.0


func _tick_rino(delta: float) -> void:
	match _rino_phase:
		RinoPhase.PATROL:
			_walk(delta)
			var offset := pip.position - position
			if pip.is_on_floor() and absf(offset.y) < 2.0 and absf(offset.x) <= _charge_range:
				_direction = 1.0 if offset.x >= 0.0 else -1.0
				_art.flip_h = _direction > 0.0
				_art.play(&"idle")
				_rino_phase = RinoPhase.WINDUP
				_clock = 0.0
			else:
				_art.play(&"run")
		RinoPhase.WINDUP:
			if _clock >= _windup_time:
				_rino_phase = RinoPhase.CHARGE
				_art.play(&"run")
		RinoPhase.CHARGE:
			var step := _direction * _rino_charge_speed * delta
			var front := position + Vector2(step + _direction * _hitbox.size.x / 2.0, -7)
			if _solid_between(position - Vector2(0, 7), front):
				_rino_phase = RinoPhase.STUN
				_stunned = true
				_clock = 0.0
				_art.play(&"stun")
			else:
				position.x += step
		RinoPhase.STUN:
			if _clock >= _stun_time:
				_stunned = false
				_direction *= -1.0
				_art.flip_h = _direction > 0.0
				_rino_phase = RinoPhase.PATROL


func _player_in_plant_min_range() -> bool:
	var offset := (pip.global_position.x - global_position.x) * _direction
	var half_width := pip.body_dimensions().x / 2.0
	return offset + half_width >= 0.0 and offset - half_width <= PLANT_MIN_RANGE


func _release_seed() -> void:
	if not alive or _art.animation != &"attack" or _art.frame != PLANT_RELEASE_FRAME:
		return
	if not is_instance_valid(pip) or _player_in_plant_min_range():
		return
	if not get_viewport_rect().intersects(get_global_transform_with_canvas() * _hitbox):
		return
	var seed := PlantSeed.new()
	seed.pip = pip
	seed.speed = _speed * _direction
	seed.position = Vector2(_direction * 14.0, -30.0)
	add_child(seed)
	sound_requested.emit("seed", 1.25)


func _resume_plant_idle() -> void:
	if alive:
		_art.play(&"idle")


func _cycle_spikes() -> void:
	var phase := fposmod(_clock, 4.0)
	var tick := floori(phase * 20.0)
	# Advance transition frames on the physics clock so contact uses the displayed frame.
	if tick < 5:
		_art.animation = &"extend"
		_art.pause()
		_art.frame = TURTLE_FIRST_EXTENDED_FRAME + tick
	elif tick < 34:
		_art.play(&"out")
	elif tick < 42:
		_art.animation = &"retract"
		_art.pause()
		_art.frame = tick - 34
	else:
		_art.play(&"idle")
	_art.modulate = Color(1.0, 0.5, 0.5) if phase >= 3.7 and int(phase * 30.0) % 2 != 0 else Color.WHITE


func _walk(delta: float) -> void:
	var distance := _speed * delta
	var front := position + Vector2(_direction * (_hitbox.size.x / 2.0 - 1.0 + distance), -1)
	if _solid_between(position - Vector2(0, 7), front - Vector2(0, 6)) or (
			not _solid_between(front, front + Vector2(0, 3))):
		_direction = -_direction
		_art.flip_h = _direction > 0.0
	position.x += _direction * distance


func _solid_between(from: Vector2, to: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, to, 1)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()
