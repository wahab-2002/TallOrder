extends Node2D

signal sound_requested(name: String, pitch: float)
signal points_earned(points: int, location: Vector2)
signal fruit_released(fruit: String, center: Vector2)
signal popup_requested(text: String)

const AnimationStrips := preload("res://scripts/animation_library.gd")
const ArcadeAudio := preload("res://scripts/arcade_audio.gd")
const Pip := preload("res://scripts/player/pip.gd")

var kind: String
var pip: Pip
var _art: AnimatedSprite2D
var _box: StaticBody2D
var _hitbox: Rect2
var _draft: Rect2
var _anchor: Vector2
var _rail_end: Vector2
var _distance: float
var _speed: float
var _arc: float
var _period: float
var _chain_texture: Texture2D
var _elapsed: float
var _return_in: float
var _used: bool
var _popup: String
var _drops: int
var _drop_kind: String
var _box_hits: int
var _fire_off: float
var _fire_on: float
var _fire_warning: float


var _ambient: AudioStreamPlayer2D


func _ready() -> void:
	var cue: String = {"F": "fan", "S": "saw", "X": "fire"}.get(kind, "")
	if not cue.is_empty():
		_ambient = ArcadeAudio.ambient(self, cue)
		ArcadeAudio.set_ambient(_ambient, kind != "X")


func setup(symbol: String, center: Vector2, record: Dictionary, popup: String) -> void:
	kind = symbol
	position = center
	_anchor = center
	_popup = popup
	match kind:
		"F":
			_sprite("Traps/Fan/On (24x8).png", Vector2i(24, 8), Vector2(0, 4))
			var lift := float(record["updraft_tiles"]) * 16.0
			_draft = Rect2(0, center.y + 8.0 - lift, 0, lift)
		"A":
			_sprite("Traps/Arrow/Idle (18x18).png", Vector2i(18, 18))
			_add_clip(&"hit", "Traps/Arrow/Hit (18x18).png", Vector2i(18, 18), false)
			_hitbox = Rect2(-9, -9, 18, 18)
			_art.animation_finished.connect(_art.hide)
		"S":
			_sprite("Traps/Saw/On (38x38).png", Vector2i(38, 38))
			_chain_texture = preload("res://assets/pixel_adventure_1/Traps/Saw/Chain.png")
			var path: Array = record["path_cells"]
			var marker := Vector2(float(record["x"]), float(record["row"]))
			var start := Vector2(float(path[0]["x"]), float(path[0]["row"]))
			var end := Vector2(float(path[1]["x"]), float(path[1]["row"]))
			if record.has("center_height_px_above_floor"):
				center.y = 560.0 - float(record["center_height_px_above_floor"])
			_anchor = center + (start - marker) * 16.0
			_rail_end = center + (end - marker) * 16.0
			_distance = _anchor.distance_to(_rail_end)
			_speed = float(record["speed_px_s"])
			_elapsed = center.distance_to(_anchor) / _speed
			position = center
		"X":
			_sprite("Traps/Fire/Off.png", Vector2i(16, 32))
			_add_clip(&"warning", "Traps/Fire/Hit (16x32).png", Vector2i(16, 32), true)
			_add_clip(&"fire", "Traps/Fire/On (16x32).png", Vector2i(16, 32), true)
			_fire_off = float(record.get("off_s", 1.5))
			_fire_on = float(record.get("on_s", 1.0))
			_fire_warning = float(record.get("flicker_s", 0.3))
			_elapsed = float(record.get("phase_s", 0.0))
			_hitbox = Rect2(-8, -15, 16, 15)
		"O":
			_sprite("Traps/Spiked Ball/Spiked Ball.png", Vector2i(28, 28))
			_chain_texture = preload("res://assets/pixel_adventure_1/Traps/Spiked Ball/Chain.png")
			_distance = float(record["chain_tiles"]) * 16.0
			_arc = deg_to_rad(float(record["arc_deg"])) * 0.5
			_period = float(record["period_s"])
			position.y += _distance
		"1", "2", "3":
			var directory := "Items/Boxes/Box%s/" % kind
			_sprite(directory + "Idle.png", Vector2i(28, 24), Vector2(0, -12))
			_add_clip(&"hit", directory + "Hit (28x24).png", Vector2i(28, 24), false)
			_add_clip(&"break", directory + "Break.png", Vector2i(28, 24), false)
			_art.animation_finished.connect(_finish_box_animation)
			_box_hits = int(kind)
			_box = StaticBody2D.new()
			_box.collision_mask = 0
			var collider := CollisionShape2D.new()
			var rectangle := RectangleShape2D.new()
			rectangle.size = Vector2(28, 24)
			collider.shape = rectangle
			collider.position.y = -12.0
			_box.add_child(collider)
			add_child(_box)
			var drop := str(record["drop"])
			_drop_kind = drop.get_slice(" x", 0)
			_drops = int(drop.get_slice(" x", 1)) if drop.contains(" x") else 1
		"T":
			_sprite("Traps/Trampoline/Idle.png", Vector2i(28, 28), Vector2(0, -14))
			_add_clip(&"bounce", "Traps/Trampoline/Jump (28x28).png", Vector2i(28, 28), false)
			_art.animation_finished.connect(_art.play.bind(&"idle"))
			_hitbox = Rect2(-12, -11, 24, 11)

func set_draft_edges(left: float, right: float) -> void:
	_draft.position.x = left
	_draft.size.x = right - left


func _sprite(path: String, frame: Vector2i, offset := Vector2.ZERO) -> void:
	_art = AnimatedSprite2D.new()
	_art.sprite_frames = SpriteFrames.new()
	_art.position = offset
	_add_clip(&"idle", path, frame, true)
	add_child(_art)
	_art.play(&"idle")


func _add_clip(clip: StringName, path: String, frame: Vector2i, loop: bool) -> void:
	AnimationStrips.add_strip(_art.sprite_frames, clip, path, frame, loop)


func _physics_process(delta: float) -> void:
	if _used or not is_instance_valid(pip):
		return
	_elapsed += delta
	match kind:
		"F":
			if _draft.grow_individual(0, 2, 0, 1).has_point(pip.position):
				pip.fan_ceiling = _draft.position.y - 1.0
		"A":
			if _return_in > 0.0:
				_return_in = maxf(0.0, _return_in - delta)
				if _return_in == 0.0:
					_art.show()
					_art.play(&"idle")
		"S":
			position = _anchor.lerp(_rail_end, pingpong(_elapsed * _speed, _distance) / _distance)
			queue_redraw()
		"O":
			var angle := sin(_elapsed * TAU / _period) * _arc
			position = _anchor + Vector2(sin(angle), cos(angle)) * _distance
			queue_redraw()
		"X":
			var phase := fposmod(_elapsed, _fire_off + _fire_on)
			ArcadeAudio.set_ambient(_ambient, phase >= _fire_off)
			if phase >= _fire_off:
				_art.play(&"fire")
			elif phase >= _fire_off - _fire_warning:
				_art.play(&"warning")
			else:
				_art.play(&"idle")

func _draw() -> void:
	if _chain_texture == null:
		return
	var start := _anchor - position
	var end := _rail_end - position if kind == "S" else Vector2.ZERO
	var length := start.distance_to(end)
	var step := float(_chain_texture.get_height())
	var half := _chain_texture.get_size() * 0.5
	for offset in range(0, ceili(length), ceili(step)):
		draw_texture(_chain_texture, start.move_toward(end, offset).round() - half)


func check_player(previous_feet: Vector2, approach_y: float) -> void:
	if _used:
		return
	var player_box := pip.body_rect()
	match kind:
		"A":
			if _return_in == 0.0 and player_box.intersects(_hitbox_at_position()):
				_return_in = 3.0
				_art.play(&"hit")
				sound_requested.emit("arrow", 1.0)
				pip.launch(4.0, true)
		"X":
			if _art.animation == &"fire" and player_box.intersects(_hitbox_at_position()):
				pip.hurt("fire")
		"S", "O":
			var closest := position.clamp(player_box.position, player_box.end)
			var radius := 17.0 if kind == "S" else 13.0
			if position.distance_squared_to(closest) < radius * radius:
				pip.hurt("saw" if kind == "S" else "spiked_ball")
		"T":
			_check_top_contact(player_box, previous_feet, approach_y)
		"1", "2", "3":
			_check_box(previous_feet, approach_y)


func _hitbox_at_position() -> Rect2:
	return Rect2(position + _hitbox.position, _hitbox.size)


func _check_top_contact(player_box: Rect2, previous_feet: Vector2, approach_y: float) -> void:
	var target := _hitbox_at_position()
	var aligned := player_box.end.x > target.position.x and player_box.position.x < target.end.x
	var stomp_limit := target.position.y + 1.0
	if aligned and approach_y > 0.0 and previous_feet.y <= stomp_limit \
			and pip.position.y >= target.position.y:
		pip.position.y = target.position.y
		_art.play(&"bounce")
		sound_requested.emit("trampoline", 1.0)
		var heights := [4.0, 7.0, 3.0]
		var slamming := pip.is_slamming()
		if slamming:
			pip.finish_slam()
		pip.launch(12.0 if slamming else heights[pip.size_index])


func _check_box(previous_feet: Vector2, approach_y: float) -> void:
	for index in pip.get_slide_collision_count():
		var impact := pip.get_slide_collision(index)
		if impact.get_collider() != _box:
			continue
		if pip.size_index == 0:
			if absf(impact.get_normal().x) > 0.5 or impact.get_normal().y > 0.5 or (
					approach_y > 0.0 and previous_feet.y < position.y - 24.5):
				_show_popup()
		elif pip.size_index == 2 or (absf(impact.get_normal().y) > 0.5 and absf(approach_y) > 20.0):
			_box_hits -= 1
			if _box_hits <= 0 or pip.size_index >= 2:
				break_box()
			else:
				_art.play(&"hit")
		break


func _finish_box_animation() -> void:
	if _used:
		queue_free()
	else:
		_art.play(&"idle")


func break_box() -> void:
	if _used:
		return
	_used = true
	_box.queue_free()
	_art.play(&"break")
	points_earned.emit(50, to_global(_art.position))
	sound_requested.emit("box", 1.0)
	for index in _drops:
		fruit_released.emit(_drop_kind, position + Vector2((index - (_drops - 1) * 0.5) * 18.0, -24.0))


func _show_popup() -> void:
	if not _popup.is_empty():
		popup_requested.emit(_popup)
		_popup = ""
