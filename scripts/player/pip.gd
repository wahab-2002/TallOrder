extends CharacterBody2D

signal slam_landed(landing_rectangle: Rect2)
signal moved(previous_feet: Vector2, approach_y: float)
signal hit(cause: String)
signal died(cause: String)
signal size_changed(new_size: int)
signal no_room
signal sound_requested(name: String, pitch: float)
signal life_lost(cause: String)

const AnimationStrips := preload("res://scripts/animation_library.gd")
const DUST := preload("res://assets/pixel_adventure_1/Other/Dust Particle.png")
const SIZE_NAMES := ["Small", "Normal", "Big"]
const BOXES := [Vector2(14, 22), Vector2(28, 44), Vector2(42, 66)]
const SPEEDS := [120.0, 150.0, 90.0]
const MEGA_BOX := Vector2(56, 88)
const HEIGHTS := [48.0, 64.0, 32.0]
# Approximate flat-ground travel at full speed, before accounting for edge overlap.
const JUMP_TRAVEL := [66.0, 91.0, 32.0]
const APEX_SPEED := 24.0
const APEX_GRAVITY := 0.5
const FALL_GRAVITY := 1.4
const WALL_KICK_SPEED := 240.0
const WALL_KICK_DISTANCE := 48.0
const WALL_REACH := 2.0
const WALL_COYOTE_TIME := 0.1

var character := "Ninja Frog"
var size_index: int = 0
var largest_size: int = 0
var hearts: int = 3
var game_over: bool
var speed_time: float
var _afterimage_delay: float
var shield_time: float
var mega_time: float
var max_hearts: int = 3
var playtest_feedback: bool
var fan_ceiling: float = INF
var _launched: bool
var _fan_fall_speed: float
var _fan_bob_phase: float
var _fan_bob_weight: float
var left_bound: float
var right_bound: float
var pit_depth: float = 640.0
var last_jump := Vector2.ZERO

var _checkpoint: Vector2
var _checkpoint_size: int
var _invulnerable: float
var _switch_cooldown: float
var _feedback_time: float
var _no_room_count: int
var _coyote: float
var _buffer: float
var _can_double: bool
var _used_shrink_refresh: bool
var _jump_cut_speed: float
var _slamming: bool
var slam_passed_floor: bool
var slam_target: Node2D
var _kick_remaining: float
var _kick_direction: float
var _last_wall: float
var _near_wall: float
var _wall_coyote: float
var _jump_start: Vector2
var _jump_peak: float
var _tracking_jump: bool
var _size_tween: Tween
var _jump_tween: Tween
var _mega_return_size: int

@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _feedback: Label = $Feedback


func _ready() -> void:
	var frames := SpriteFrames.new()
	for clip: String in ["Idle", "Run", "Jump", "Fall", "Double Jump", "Wall Jump", "Hit"]:
		AnimationStrips.add_strip(frames, clip,
			"Main Characters/%s/%s (32x32).png" % [character, clip], Vector2i(32, 32),
			clip in ["Idle", "Run", "Jump", "Fall"])
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_ADD_UPWARD_VELOCITY
	_sprite.sprite_frames = frames
	_sprite.play(&"Idle")


func place(feet: Vector2, initial_size: int) -> void:
	_apply_size(initial_size)
	global_position = feet
	save_checkpoint(feet)


func save_checkpoint(feet: Vector2) -> void:
	# A marker near a wall can be touched from a position that the saved size fits.
	var center: Vector2 = feet - Vector2(0.0, BOXES[size_index].y / 2.0)
	_checkpoint = feet if _has_room(BOXES[size_index], center) else global_position
	_checkpoint_size = _mega_return_size if mega_time > 0.0 else size_index


func checkpoint_x() -> float:
	return _checkpoint.x


func hurt(cause: String = "spikes") -> void:
	if _invulnerable > 0.0 or shield_time > 0.0 or mega_time > 0.0:
		return
	hearts -= 1
	_invulnerable = 1.2
	_sprite.play(&"Hit")
	hit.emit(cause)
	if hearts == 0:
		_respawn(cause)


func _respawn(cause: String) -> void:
	died.emit(cause)
	if hearts <= 0:
		life_lost.emit(cause)
		if game_over:
			return
		hearts = max_hearts
	_restore_checkpoint()


func continue_from_checkpoint() -> void:
	game_over = false
	hearts = max_hearts
	_restore_checkpoint()


func _restore_checkpoint() -> void:
	if _size_tween:
		_size_tween.kill()
	mega_time = 0.0
	var size_changed_on_respawn := size_index != _checkpoint_size
	_apply_size(_checkpoint_size)
	global_position = _checkpoint
	if size_changed_on_respawn:
		size_changed.emit(size_index)
	_launched = false
	fan_ceiling = INF
	_fan_bob_weight = 0.0
	velocity = Vector2.ZERO
	_slamming = false
	_tracking_jump = false
	_can_double = false
	_used_shrink_refresh = false
	_coyote = 0.0
	_buffer = 0.0
	_kick_remaining = 0.0
	_last_wall = 0.0
	_wall_coyote = 0.0
	_jump_cut_speed = 0.0
	_switch_cooldown = 0.0
	_feedback_time = 0.0
	_invulnerable = 1.2
	_sprite.play(&"Idle")
	var effect := AnimatedSprite2D.new()
	effect.sprite_frames = SpriteFrames.new()
	AnimationStrips.add_strip(effect.sprite_frames, &"appear", "Main Characters/Appearing (96x96).png",
		Vector2i(96, 96), false)
	effect.position.y = -body_dimensions().y * 0.5
	add_child(effect)
	effect.play(&"appear")
	effect.animation_finished.connect(effect.queue_free, CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	if global_position.y - body_dimensions().y >= pit_depth:
		hearts -= 1
		_respawn("pit")
		return

	speed_time = maxf(speed_time - delta, 0.0)
	shield_time = maxf(shield_time - delta, 0.0)
	if mega_time > 0.0:
		mega_time = maxf(0.0, mega_time - delta)
		if mega_time == 0.0:
			_apply_size(_mega_return_size)
			size_changed.emit(size_index)
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	_switch_cooldown = maxf(_switch_cooldown - delta, 0.0)
	_feedback_time = maxf(_feedback_time - delta, 0.0)
	_feedback.visible = not playtest_feedback and _feedback_time > 0.0
	_sprite.visible = _invulnerable == 0.0 or int(_invulnerable * 20.0) % 2 == 0
	_sprite.modulate = Color(1.0, 0.28, 0.28) if _feedback_time > 0.52 else Color.WHITE

	var grounded := is_on_floor() and not _launched
	_launched = false
	var direction := Input.get_axis(&"move_left", &"move_right")
	if grounded:
		_coyote = 0.1
		_can_double = true
		_used_shrink_refresh = false
		_last_wall = 0.0
	else:
		_coyote = maxf(_coyote - delta, 0.0)
	_buffer = 0.12 if Input.is_action_just_pressed(&"jump") else maxf(_buffer - delta, 0.0)

	if Input.is_action_just_pressed(&"grow"):
		_switch_size(size_index + 1, grounded)
	elif Input.is_action_just_pressed(&"shrink"):
		_switch_size(size_index - 1, grounded)
	if size_index == 2 and mega_time == 0.0 and not grounded and Input.is_action_just_pressed(&"move_down"):
		if not _slamming:
			slam_passed_floor = false
		_slamming = true

	var speed: float = SPEEDS[size_index] * (1.4 if speed_time > 0.0 else 1.0)
	var gravity := _jump_gravity()
	velocity.x = direction * speed
	if _slamming:
		velocity = Vector2(velocity.x * 0.3, 600.0)
	else:
		var wall := _wall_in_reach() if size_index == 1 and not grounded else 0.0
		if wall != 0.0:
			_near_wall = wall
			_wall_coyote = WALL_COYOTE_TIME
		elif grounded or size_index != 1:
			_wall_coyote = 0.0
		else:
			_wall_coyote = maxf(0.0, _wall_coyote - delta)
		_update_jump(grounded, _near_wall if _wall_coyote > 0.0 else 0.0, gravity)
		if _kick_remaining > 0.0:
			velocity.x = _kick_direction * WALL_KICK_SPEED
			_kick_remaining -= absf(velocity.x) * delta
		var acceleration := gravity
		if absf(velocity.y) <= APEX_SPEED and not grounded:
			acceleration *= APEX_GRAVITY
		if velocity.y >= 0.0:
			acceleration *= FALL_GRAVITY
		velocity.y += acceleration * delta
		if size_index == 1 and not grounded and direction * wall < 0.0 and _kick_remaining <= 0.0:
			velocity.y = minf(velocity.y, 72.0)

	if fan_ceiling != INF:
		if size_index == 0:
			velocity.y = clampf((fan_ceiling - position.y) / delta, -145.0, 0.0)
			_can_double = true
		elif size_index == 1 and velocity.y > 0.0:
			# Advance the fall clock at quarter speed as well as scaling the motion.
			_fan_fall_speed += gravity * FALL_GRAVITY * delta * 0.25
			velocity.y = _fan_fall_speed * 0.25
		else:
			_fan_fall_speed = 0.0
	else:
		_fan_fall_speed = maxf(0.0, velocity.y)
	_update_fan_bob(delta, fan_ceiling != INF and size_index == 0)
	fan_ceiling = INF

	var previous_feet := global_position
	var approach_y := velocity.y
	move_and_slide()
	if is_on_wall() or is_on_floor():
		_kick_remaining = 0.0
	var half_width := body_dimensions().x / 2.0
	global_position.x = clampf(global_position.x, left_bound + half_width, right_bound - half_width)
	moved.emit(previous_feet, approach_y)
	if is_on_floor() and not grounded and approach_y > 40.0 and not _launched:
		sound_requested.emit("land_big" if size_index == 2 else "land", 1.0)
		_spawn_dust()
	if is_on_floor() and _slamming:
		finish_slam()
		if not _slamming:
			slam_passed_floor = false
	_measure_jump()
	_update_animation()
	_update_afterimage(delta)


func _update_fan_bob(delta: float, floating: bool) -> void:
	_fan_bob_weight = move_toward(_fan_bob_weight, 1.0 if floating else 0.0, delta / 0.15)
	if _fan_bob_weight == 0.0:
		_fan_bob_phase = 0.0
	else:
		_fan_bob_phase = fposmod(_fan_bob_phase + delta * TAU / 0.8, TAU)
	var pixels := roundf(sin(_fan_bob_phase) * 2.0 * smoothstep(0.0, 1.0, _fan_bob_weight))
	_sprite.offset.y = -32.0 + pixels / _sprite.scale.y


func begin_mega() -> void:
	_mega_return_size = size_index
	mega_time = 12.0
	_slamming = false
	if _size_tween:
		_size_tween.kill()
	_apply_size(2)
	size_changed.emit(size_index)


func body_dimensions() -> Vector2:
	return MEGA_BOX if mega_time > 0.0 else BOXES[size_index]


func body_rect() -> Rect2:
	var dimensions := body_dimensions()
	return Rect2(position - Vector2(dimensions.x * 0.5, dimensions.y), dimensions)


func stands_on(body: PhysicsBody2D) -> bool:
	if not is_on_floor() or _launched:
		return false
	for index in get_slide_collision_count():
		var contact := get_slide_collision(index)
		if contact.get_collider() == body and contact.get_normal().y < -0.5:
			return true
	return false


func is_slamming() -> bool:
	return _slamming


func continue_slam_through_floor() -> void:
	slam_passed_floor = true
	_slamming = true
	_launched = true


func finish_slam() -> void:
	_slamming = false
	slam_landed.emit(body_rect())


func launch(tiles: float, refresh_shrink := false) -> void:
	_start_jump(tiles * 16.0, _jump_gravity())
	_jump_cut_speed = 0.0
	_coyote = 0.0
	_can_double = true
	if refresh_shrink:
		_used_shrink_refresh = false
	_slamming = false
	_kick_remaining = 0.0
	_launched = true


func _jump_gravity() -> float:
	var height: float = HEIGHTS[size_index]
	var duration: float = JUMP_TRAVEL[size_index] / SPEEDS[size_index]
	var asymmetry := 1.0 + 1.0 / sqrt(FALL_GRAVITY)
	return 2.0 * height * pow(asymmetry / duration, 2.0)


func _launch_speed(height: float, gravity: float) -> float:
	var apex_correction := APEX_SPEED * APEX_SPEED * (1.0 / APEX_GRAVITY - 1.0)
	# Half-tick compensation for the velocity-first integration.
	return sqrt(2.0 * gravity * height - apex_correction) + gravity / Engine.physics_ticks_per_second / 2.0


func _wall_in_reach() -> float:
	var contact := KinematicCollision2D.new()
	for direction: float in [-1.0, 1.0]:
		if test_move(global_transform, Vector2(direction * WALL_REACH, 0.0), contact) \
				and contact.get_normal().x * direction < -0.5:
			return contact.get_normal().x
	return 0.0


func _update_jump(grounded: bool, wall: float, gravity: float) -> void:
	if _buffer > 0.0:
		if _coyote > 0.0:
			_coyote = 0.0
			_start_jump(HEIGHTS[size_index], gravity)
			sound_requested.emit("jump", [1.3, 1.0, 0.75][size_index])
			_jump_stretch()
		elif size_index == 1 and not grounded and wall != 0.0 and wall != _last_wall:
			_last_wall = wall
			_wall_coyote = 0.0
			_used_shrink_refresh = false
			_kick_direction = wall
			_kick_remaining = WALL_KICK_DISTANCE
			_start_jump(HEIGHTS[size_index], gravity, &"Wall Jump")
			sound_requested.emit("wall_jump", 1.1)
			_jump_stretch()
		elif size_index == 0 and not grounded and _can_double:
			_can_double = false
			_start_jump(40.0, gravity, &"Double Jump")
			sound_requested.emit("double_jump", 1.25)
			_jump_stretch()

	if not Input.is_action_pressed(&"jump") and _jump_cut_speed > 0.0:
		var remaining_speed := maxf(0.0, velocity.y * velocity.y - _jump_cut_speed * _jump_cut_speed / 2.0)
		if velocity.y < 0.0:
			velocity.y = -sqrt(remaining_speed)
		_jump_cut_speed = 0.0


func _jump_stretch() -> void:
	if _size_tween and _size_tween.is_running():
		return
	if _jump_tween:
		_jump_tween.kill()
	var base := Vector2.ONE * (4.0 if mega_time > 0.0 else size_index + 1.0)
	_sprite.scale = base * Vector2(0.9, 1.1)
	_jump_tween = create_tween()
	_jump_tween.tween_property(_sprite, "scale", base, 0.12)


func _start_jump(height: float, gravity: float, clip: StringName = &"Jump") -> void:
	_buffer = 0.0
	velocity.y = -_launch_speed(height, gravity)
	_jump_cut_speed = -velocity.y
	if clip != &"Double Jump" or not _tracking_jump:
		_jump_start = global_position
		_jump_peak = global_position.y
	_tracking_jump = true
	_sprite.play(clip)


func _measure_jump() -> void:
	if not _tracking_jump:
		return
	_jump_peak = minf(_jump_peak, global_position.y)
	if is_on_floor() and velocity.y >= 0.0:
		last_jump = Vector2(_jump_start.y - _jump_peak, absf(global_position.x - _jump_start.x)) / 16.0
		_tracking_jump = false


func _update_animation() -> void:
	if absf(velocity.x) > 0.1:
		_sprite.flip_h = velocity.x < 0.0
	if _sprite.is_playing() and _sprite.animation == &"Hit":
		return
	if is_on_floor():
		_sprite.play(&"Run" if absf(velocity.x) > 0.1 else &"Idle")
	elif not _sprite.is_playing() or _sprite.animation not in [&"Double Jump", &"Wall Jump"]:
		_sprite.play(&"Jump" if velocity.y < 0.0 else &"Fall")


func _switch_size(next_size: int, grounded: bool) -> void:
	if mega_time > 0.0 or _switch_cooldown > 0.0 or next_size < 0:
		return
	if next_size > largest_size:
		sound_requested.emit("locked", 1.0)
		return

	var old_box: Vector2 = BOXES[size_index]
	var new_box: Vector2 = BOXES[next_size]
	var new_feet := global_position
	if not grounded:
		new_feet.y += (new_box.y - old_box.y) / 2.0
	if next_size > size_index and not _has_room(new_box, new_feet - Vector2(0, new_box.y / 2.0)):
		sound_requested.emit("locked", 0.8)
		_no_room_count += 1
		_feedback.text = "NO ROOM" if _no_room_count <= 3 else ""
		_feedback_time = 0.65
		if playtest_feedback and _no_room_count <= 3:
			no_room.emit()
		return

	if _jump_tween:
		_jump_tween.kill()
	sound_requested.emit("grow" if next_size > size_index else "shrink", 1.0)
	var old_scale := _sprite.scale
	var sprite_y := global_position.y - new_feet.y
	global_position = new_feet
	_apply_size(next_size)
	size_changed.emit(size_index)
	_switch_cooldown = 0.2
	if not grounded and next_size == 0 and not _used_shrink_refresh:
		_can_double = true
		_used_shrink_refresh = true
	_slamming = not grounded and next_size == 2
	slam_passed_floor = false
	_kick_remaining = 0.0

	var target := Vector2.ONE * (next_size + 1)
	_sprite.scale = old_scale
	_sprite.position.y = sprite_y
	_size_tween = create_tween()
	_size_tween.tween_property(_sprite, "scale", target * Vector2(1.13, 0.87), 0.07)
	_size_tween.parallel().tween_property(_sprite, "position:y", 0.0, 0.07)
	_size_tween.tween_property(_sprite, "scale", target, 0.08).set_trans(Tween.TRANS_SINE)
	_spawn_dust()


func _apply_size(new_size: int) -> void:
	if _jump_tween:
		_jump_tween.kill()
	size_index = new_size
	var box := body_dimensions()
	var rectangle := _collision.shape as RectangleShape2D
	rectangle.size = box
	_collision.position.y = -box.y / 2.0
	var art_scale := 4.0 if mega_time > 0.0 else new_size + 1.0
	_sprite.scale = Vector2.ONE * art_scale
	# The source sheet reaches the last pixel row. Anchor the bottom throughout scaling.
	_sprite.position.y = 0.0
	_sprite.centered = false
	_sprite.offset = Vector2(-16.0, -32.0)
	_feedback.position.y = -32.0 * art_scale - 17.0


func _has_room(box: Vector2, center: Vector2) -> bool:
	if center.x - box.x / 2.0 < left_bound or center.x + box.x / 2.0 > right_bound:
		return false
	var shape := RectangleShape2D.new()
	# Keep a small contact tolerance so the floor Pip stands on is not an overlap.
	shape.size = box - Vector2(0.25, 0.25)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, center)
	query.collision_mask = collision_mask
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _update_afterimage(delta: float) -> void:
	_afterimage_delay = maxf(0.0, _afterimage_delay - delta)
	if speed_time <= 0.0 or _afterimage_delay > 0.0 or absf(velocity.x) < 1.0:
		return
	_afterimage_delay = 0.06
	var trail := Sprite2D.new()
	trail.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	trail.centered = _sprite.centered
	trail.offset = _sprite.offset
	trail.scale = _sprite.scale
	trail.flip_h = _sprite.flip_h
	trail.modulate = Color(0.7, 1.0, 0.55, 0.45)
	trail.z_index = -1
	add_sibling(trail)
	trail.global_position = _sprite.global_position
	var fade := trail.create_tween()
	fade.tween_property(trail, "modulate:a", 0.0, 0.15)
	fade.tween_callback(trail.queue_free)


func _spawn_dust() -> void:
	var dust := Sprite2D.new()
	dust.texture = DUST
	add_sibling(dust)
	dust.global_position = global_position - Vector2(0, 3)
	var fade := dust.create_tween()
	fade.tween_property(dust, "modulate:a", 0.0, 0.15)
	fade.tween_callback(dust.queue_free)
