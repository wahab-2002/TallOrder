extends Node2D

signal fruit_collected
signal sound_requested(name: String, pitch: float)
signal stage_finishing
signal stage_cleared
signal points_earned(points: int, location: Vector2)
signal popup_requested(text: String)
signal growth_collected
signal perk_collected(kind: String, message: String)
signal enemy_defeated(kind: String, method: String, points: int, location: Vector2)

const Enemy := preload("res://scripts/level/enemy.gd")
const SpikeHead := preload("res://scripts/level/spike_head.gd")
const RideablePlatform := preload("res://scripts/level/rideable_platform.gd")
const StageOneObject := preload("res://scripts/level/stage_one_object.gd")
const STAGE_ONE_OBJECTS := ["F", "A", "S", "O", "X", "1", "2", "3", "T"]
const FRUIT_POINTS := {"a": 100, "c": 200, "s": 300, "o": 500, "b": 500, "k": 500, "p": 1000, "m": 5000}

const AnimationStrips := preload("res://scripts/animation_library.gd")
const Pip := preload("res://scripts/player/pip.gd")
const PLAYER := preload("res://scenes/player/player.tscn")
const TILE := 16
const ROWS := 40
const FLOOR_ROW := 35
const FLOOR_Y := FLOOR_ROW * TILE
const TERRAIN := preload("res://assets/pixel_adventure_1/Terrain/Terrain (16x16).png")
const BLOCK := preload("res://assets/pixel_adventure_1/Traps/Blocks/Idle.png")
const SPIKE := preload("res://assets/pixel_adventure_1/Traps/Spikes/Idle.png")
const GOLD_METAL_TILE := Vector2i(17, 9)
const TERRAIN_ORIGIN := [Vector2i(6, 0), Vector2i(6, 4), Vector2i(12, 5), Vector2i(6, 8)]
const FRUITS := {"a": "Apple", "b": "Bananas", "c": "Cherries", "k": "Kiwi",
	"m": "Melon", "o": "Orange", "p": "Pineapple", "s": "Strawberry"}
const OBJECT_KEYS := {"S": "saws", "O": "balls", "E": "elevators", "H": "spike_heads",
	"_": "falling_platforms", "L": "movers", "X": "fires"}

class Beat:
	var rows: PackedStringArray
	var settings: Dictionary
	var offset: int
	var falling_popup_shown: bool

class ReleasedFruit extends CharacterBody2D:
	func _physics_process(delta: float) -> void:
		velocity.y += 800.0 * delta
		move_and_slide()


class Prompt:
	var x: float
	var text: String
	var spent: bool

var pip: Pip
var bounds: Rect2i
var show_collision: bool
var fruit_total: int
var beat_ends: Array[float]
var beat_ids: Array[String]
var _spike_heads: Array[SpikeHead]
var _platforms: Array[RideablePlatform]
var _enemies: Array[Enemy]
var _enemy_spawns: Array[Dictionary]
var _objects: Array[StageOneObject]
var _stage_number: int
var _growth_popup: String
var _terrain: TileMapLayer
var _props: Node2D
var _geometry: Array[Rect2]
var _blocks: Dictionary[Vector2i, StaticBody2D]
var _cleared_arenas: Array[String]
var _gates: Dictionary[String, Array]
var _sensors: Array[Area2D]
var _prompts: Array[Prompt]
var _active_prompt: Prompt
var _animations: Dictionary[String, SpriteFrames]
var _spawn: Vector2
var _start_size: int


func load_stage(number: int, character := "Ninja Frog") -> bool:
	_stage_number = number
	var folder := "res://levels/stage%d/" % number
	var files := DirAccess.get_files_at(folder)
	files.sort()
	var beats: Array[Beat] = []
	var grid: Array[String] = []
	grid.resize(ROWS)
	var width := 0
	for file: String in files:
		if not file.begins_with("%d-" % number) or not file.ends_with(".txt"):
			continue
		var beat := Beat.new()
		beat.rows = FileAccess.get_file_as_string(folder + file).strip_edges().split("\n")
		var sidecar: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(folder + file.get_basename() + ".json"))
		if beat.rows.size() != ROWS or not sidecar is Dictionary:
			push_error("Invalid beat %s" % file)
			return false
		beat.settings = sidecar
		beat.offset = width
		for row in ROWS:
			var line := beat.rows[row].strip_edges()
			if line.length() != int(beat.settings["width"]):
				push_error("Invalid row %d in %s" % [row, file])
				return false
			beat.rows[row] = line
			grid[row] += line
		width += int(beat.settings["width"])
		beats.append(beat)
		beat_ends.append(width * TILE)
		beat_ids.append(str(beat.settings["id"]))

	if beats.is_empty():
		push_error("No beats found for Stage %d" % number)
		return false

	bounds = Rect2i(0, 0, width * TILE, ROWS * TILE)
	_terrain = TileMapLayer.new()
	_terrain.tile_set = _tileset(number)
	_terrain.z_index = -1
	add_child(_terrain)
	_props = Node2D.new()
	add_child(_props)
	for beat: Beat in beats:
		_build_beat(beat, grid, number)
	_terrain.update_internals()

	pip = PLAYER.instantiate() as Pip
	pip.character = character
	pip.largest_size = mini(2, number - 1)
	pip.left_bound = bounds.position.x
	pip.right_bound = bounds.end.x
	pip.pit_depth = bounds.end.y
	add_child(pip)
	var half_width: float = Pip.BOXES[_start_size].x / 2.0
	_spawn.x = clampf(_spawn.x, half_width, bounds.end.x - half_width)
	pip.place(_spawn, _start_size)
	for spike_head: SpikeHead in _spike_heads:
		spike_head.pip = pip
		pip.died.connect(spike_head.reset)
	for platform: RideablePlatform in _platforms:
		platform.pip = pip
		if platform.reset_on_checkpoint_retry:
			pip.died.connect(platform.reset_for_checkpoint_retry)
	for object: StageOneObject in _objects:
		object.pip = pip
	for enemy: Enemy in _enemies:
		enemy.pip = pip
	pip.died.connect(_reset_enemies)
	pip.moved.connect(_check_objects)
	pip.slam_landed.connect(_on_slam)
	return true


func _build_beat(beat: Beat, grid: Array[String], stage: int) -> void:
	for row in ROWS:
		for col in beat.rows[row].length():
			var cell := Vector2i(beat.offset + col, row)
			var top := Vector2(cell * TILE)
			var symbol := beat.rows[row][col]
			if symbol in "#X~%":
				_terrain.set_cell(cell, 0, _terrain_tile(grid, cell, stage))
				_geometry.append(Rect2(top, Vector2(16, 16)))
			match symbol:
				"_", "L", "E":
					var record := _object_record(beat, symbol, col, row)
					if not record.is_empty():
						var platform := RideablePlatform.new()
						if symbol == "E":
							platform.setup_elevator(top.x + 8.0, FLOOR_Y, record)
						else:
							platform.setup(symbol, top, record)
						if symbol == "_":
							platform.dropped_under_normal.connect(_on_falling_platform_drop.bind(beat))
						platform.sound_requested.connect(sound_requested.emit)
						_props.add_child(platform)
						_platforms.append(platform)
				"H":
					var spike_head := SpikeHead.new()
					spike_head.setup(top.x + 8.0, beat.offset * TILE, FLOOR_Y,
						_object_record(beat, symbol, col, row))
					spike_head.sound_requested.connect(sound_requested.emit)
					_props.add_child(spike_head)
					_spike_heads.append(spike_head)
				"X":
					_build_stage_one_object(symbol, top, beat, col, row)
				"=", "B", "D":
					var body := _build_ledge_or_block(symbol, top)
					if symbol == "B":
						_blocks[cell] = body
					elif symbol == "D":
						var id := str(beat.settings["id"])
						if not _gates.has(id):
							_gates[id] = []
						_gates[id].append(body)
				"@", "C", "G":
					_build_marker(symbol, top + Vector2(8, 16), beat.settings)
				"^", "v":
					var spike := _sprite(SPIKE, top + Vector2(8, 8))
					spike.flip_v = symbol == "v"
					# The opaque pixels occupy [0, 15) by [9, 16) in the source tile.
					var visible := Rect2(0, 0 if spike.flip_v else 9, 15, 7).grow(-2)
					_sensor(top + visible.get_center(), visible.size).body_entered.connect(_on_hazard)
				_:
					if FRUITS.has(symbol):
						var pickup := _cell_record(beat, "fruit_pickups", col, row)
						_build_fruit(symbol, top + Vector2(8, 8), float(pickup.get("width_px", 16)))
						fruit_total += 1
						if symbol == "m":
							_growth_popup = str(_cell_record(beat, "popups", col, row)["text"])
					elif symbol in STAGE_ONE_OBJECTS:
						_build_stage_one_object(symbol, top, beat, col, row)
					elif symbol in ["M", "U", "P", "R", "K"]:
						var record := _cell_record(beat, "enemies", col, row)
						var popup := _cell_record(beat, "popups", col, row)
						_enemy_spawns.append({"record": record, "feet": top + Vector2(8, 16),
							"beat": beat.settings["id"], "popup": popup.get("text", "")})
						_spawn_enemy(_enemy_spawns.size() - 1)
	for record: Dictionary in beat.settings.get("prompts", []):
		var prompt := Prompt.new()
		prompt.x = (beat.offset + int(record["x"])) * TILE + 8
		prompt.text = record["text"]
		_prompts.append(prompt)


func beat_at(x: float) -> String:
	for index in beat_ends.size():
		if x < beat_ends[index]:
			return beat_ids[index]
	return beat_ids.back()


func _build_stage_one_object(symbol: String, top: Vector2, beat: Beat, col: int, row: int) -> void:
	var key: String = OBJECT_KEYS.get(symbol, "")
	match symbol:
		"F": key = "fans"
		"1", "2", "3": key = "boxes"
	var record := _cell_record(beat, key, col, row)
	var popup := _cell_record(beat, "popups", col, row)
	var center := top + Vector2(8, 0 if symbol == "X" else (8 if symbol in ["A", "S", "O", "F"] else 16))
	var object := StageOneObject.new()
	object.setup(symbol, center, record, popup.get("text", ""))
	if symbol == "F":
		var lip := beat.rows[row + 1 - int(record["updraft_tiles"])]
		var limits := "#B"
		if beat.rows[row].contains("^"):
			lip = beat.rows[row]
			limits = "."
		var left := col
		var right := col + 1
		while left > 0 and lip[left - 1] not in limits:
			left -= 1
		while right < lip.length() and lip[right] not in limits:
			right += 1
		object.set_draft_edges((beat.offset + left) * TILE, (beat.offset + right) * TILE)
	object.points_earned.connect(points_earned.emit)
	object.popup_requested.connect(popup_requested.emit)
	object.sound_requested.connect(sound_requested.emit)
	object.fruit_released.connect(_spawn_box_fruit)
	_props.add_child(object)
	_objects.append(object)
	if key == "boxes":
		var drop := str(record["drop"])
		fruit_total += int(drop.get_slice(" x", 1)) if drop.contains(" x") else 1


func _spawn_box_fruit(kind: String, center: Vector2) -> void:
	for symbol: String in FRUITS:
		if str(FRUITS[symbol]).to_lower() == kind:
			_build_fruit(symbol, center, 16.0, true)
			return


func _spawn_enemy(index: int) -> Enemy:
	var spawn := _enemy_spawns[index]
	return _add_enemy(index, spawn["record"], spawn["feet"], spawn["popup"])


func _add_enemy(index: int, record: Dictionary, feet: Vector2, popup := "") -> Enemy:
	var enemy := Enemy.new()
	enemy.root_index = index
	enemy.beat_id = _enemy_spawns[index]["beat"]
	enemy.pip = pip
	enemy.setup(record, feet, popup)
	enemy.defeated.connect(_on_enemy_defeated)
	enemy.popup_requested.connect(popup_requested.emit)
	enemy.sound_requested.connect(sound_requested.emit)
	_props.add_child(enemy)
	_enemies.append(enemy)
	return enemy


func _on_enemy_defeated(node: Node2D, method: String) -> void:
	var enemy := node as Enemy
	var top := Vector2(enemy.position.x, enemy.bounds().position.y)
	enemy_defeated.emit(enemy.kind, method, int(Enemy.POINTS[enemy.kind]), top)
	if enemy.kind in ["rock1", "rock2"]:
		var next := "rock%d" % (int(enemy.kind.right(1)) + 1)
		for direction in [-1.0, 1.0]:
			var child := _add_enemy(enemy.root_index,
				{"type": next, "facing": "left" if direction < 0.0 else "right"},
				enemy.position + Vector2(direction * 2.0, -1.0))
			child.pop_out()
	if _gates.has(enemy.beat_id):
		for member: Enemy in _enemies:
			if member.alive and member.beat_id == enemy.beat_id:
				return
		open_arena_gate(enemy.beat_id)


func _reset_enemies(_cause: String) -> void:
	var first := minf(pip.position.x, pip.checkpoint_x())
	var last := maxf(pip.position.x, pip.checkpoint_x())
	for index in _enemy_spawns.size():
		var feet: Vector2 = _enemy_spawns[index]["feet"]
		if feet.x < first or feet.x > last or str(_enemy_spawns[index]["beat"]) in _cleared_arenas:
			continue
		for enemy: Enemy in _enemies.duplicate():
			if enemy.root_index == index:
				_enemies.erase(enemy)
				enemy.queue_free()
		_spawn_enemy(index)


func _check_objects(previous_feet: Vector2, approach_y: float) -> void:
	if pip.size_index >= 2:
		_break_blocks_on_impact()
	var feet := pip.position
	for object: StageOneObject in _objects:
		if is_instance_valid(object) and absf(object.position.x - feet.x) < 64.0:
			object.check_player(previous_feet, approach_y)
			if pip.position.distance_squared_to(feet) > 256.0:
				return
	for enemy: Enemy in _enemies.duplicate():
		if absf(enemy.position.x - feet.x) >= 96.0:
			continue
		enemy.check_player(previous_feet, approach_y)
		if pip.position != feet:
			break


func _tileset(stage: int) -> TileSet:
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(TILE, TILE)
	tiles.add_physics_layer()
	tiles.set_physics_layer_collision_layer(0, 1)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = TERRAIN
	atlas.texture_region_size = tiles.tile_size
	tiles.add_source(atlas, 0)
	var origin: Vector2i = TERRAIN_ORIGIN[stage - 1]
	var span := 1 if stage == 3 else 3
	for y in span:
		for x in span:
			var coordinate := origin + Vector2i(x, y)
			_add_terrain_tile(atlas, coordinate)
	if stage == 4:
		_add_terrain_tile(atlas, GOLD_METAL_TILE)
	return tiles


func _add_terrain_tile(atlas: TileSetAtlasSource, coordinate: Vector2i) -> void:
	atlas.create_tile(coordinate)
	var tile := atlas.get_tile_data(coordinate, 0)
	tile.add_collision_polygon(0)
	tile.set_collision_polygon_points(0, 0,
		PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))



func _terrain_tile(grid: Array[String], cell: Vector2i, stage: int) -> Vector2i:
	var origin: Vector2i = TERRAIN_ORIGIN[stage - 1]
	if stage == 3:
		return origin
	if stage == 4 and cell.y < FLOOR_ROW:
		return GOLD_METAL_TILE
	var x := cell.x
	var y := cell.y
	var column := 1
	var row := 1
	if not _is_ground(grid, x - 1, y):
		column = 0
	elif not _is_ground(grid, x + 1, y):
		column = 2
	if not _is_ground(grid, x, y - 1):
		row = 0
	elif y < FLOOR_ROW and not _is_ground(grid, x, y + 1):
		row = 2
	return origin + Vector2i(column, row)


func _is_ground(grid: Array[String], x: int, y: int) -> bool:
	if y < 0 or y >= ROWS:
		return false
	return x < 0 or x >= grid[y].length() or grid[y][x] in "#X~%"


func _build_ledge_or_block(symbol: String, top: Vector2) -> StaticBody2D:
	var dimensions := Vector2(16, 16)
	if symbol == "=":
		dimensions.y = 5
		var region := AtlasTexture.new()
		region.atlas = TERRAIN
		region.region = Rect2(272, 16, 16, dimensions.y)
		_sprite(region, top + dimensions / 2.0)
	var body := StaticBody2D.new()
	body.position = top + dimensions / 2.0
	body.collision_mask = 0
	_props.add_child(body)
	var shape := _add_rectangle(body, dimensions)
	shape.one_way_collision = symbol == "="
	if symbol == "=":
		_geometry.append(Rect2(top, dimensions))
	else:
		var art := Sprite2D.new()
		art.texture = BLOCK
		body.add_child(art)
	return body


func _break_blocks_on_impact() -> void:
	for index in pip.get_slide_collision_count():
		var impact := pip.get_slide_collision(index)
		if absf(impact.get_normal().x) < 0.5:
			continue
		var body := impact.get_collider() as StaticBody2D
		if body == null:
			continue
		var cell := Vector2i((body.position / TILE).floor())
		if _blocks.get(cell) != body:
			continue
		var player := pip.body_rect()
		for row in range(floori(player.position.y / TILE), ceili(player.end.y / TILE)):
			_break_block(Vector2i(cell.x, row))


func _on_slam(player: Rect2) -> void:
	for platform: RideablePlatform in _platforms:
		platform.on_slam()
	var first_row := floori((player.end.y + 0.2) / TILE)
	var range_left := floori((player.position.x - 3 * TILE) / TILE)
	var range_right := ceili((player.end.x + 3 * TILE) / TILE)
	if not pip.slam_passed_floor:
		var through_floor := false
		for row in range(first_row, first_row + 2):
			for col in range(range_left, range_right):
				var cell := Vector2i(col, row)
				if row == first_row and _blocks.has(cell) and col * TILE < player.end.x \
						and (col + 1) * TILE > player.position.x:
					through_floor = true
				_break_block(cell)
		if through_floor:
			pip.continue_slam_through_floor()
	var shockwave := Rect2(Vector2(player.position.x - 3 * TILE, player.end.y - 3 * TILE),
		Vector2(player.size.x + 6 * TILE, 5 * TILE))
	for enemy: Enemy in _enemies.duplicate():
		if enemy.enemy_class < 2 and shockwave.has_point(enemy.position) \
				and enemy != pip.slam_target:
			enemy.defeat("shockwave")
	for object: StageOneObject in _objects:
		if is_instance_valid(object) and object.kind in ["1", "2", "3"] \
				and shockwave.has_point(object.position):
			object.break_box()


func _break_block(cell: Vector2i) -> void:
	if _blocks.has(cell):
		_blocks[cell].queue_free()
		_blocks.erase(cell)
		points_earned.emit(20, Vector2.INF)
		sound_requested.emit("block", 1.0)


func open_arena_gate(beat_id: String) -> void:
	for body: StaticBody2D in _gates.get(beat_id, []):
		body.queue_free()
	_gates.erase(beat_id)
	_cleared_arenas.append(beat_id)


func _build_marker(symbol: String, feet: Vector2, settings: Dictionary) -> void:
	var markers := "Items/Checkpoints/"
	var clips: Dictionary
	match symbol:
		"@":
			_spawn = feet
			var start: Dictionary = settings["start"]
			_start_size = Pip.SIZE_NAMES.find(str(start["size"]).capitalize())
			if _start_size < 0:
				_start_size = 0
			clips = {"idle": [markers + "Start/Start (Idle).png", true],
				"moving": [markers + "Start/Start (Moving) (64x64).png", false]}
		"C":
			var flag := markers + "Checkpoint/Checkpoint "
			clips = {"idle": [flag + "(No Flag).png", true],
				"out": [flag + "(Flag Out) (64x64).png", false],
				"flag": [flag + "(Flag Idle)(64x64).png", true]}
		_:
			var goal := markers + "End/End "
			clips = {"idle": [goal + "(Idle).png", true],
				"pressed": [goal + "(Pressed) (64x64).png", false]}
	var marker := _animated(symbol, feet - Vector2(0, 32), Vector2i(64, 64), clips)
	if symbol == "@":
		marker.play(&"moving")
		marker.animation_finished.connect(marker.play.bind(&"idle"), CONNECT_ONE_SHOT)
	else:
		var sensor := _sensor(feet - Vector2(0, 15), Vector2(26, 30))
		sensor.body_entered.connect(_on_marker.bind(symbol, marker, sensor, feet))


func _on_marker(body: Node2D, symbol: String, sprite: AnimatedSprite2D, sensor: Area2D,
		feet: Vector2) -> void:
	if body != pip or sensor.get_meta(&"used", false):
		return
	sensor.set_meta(&"used", true)
	sensor.set_deferred("monitoring", false)
	if symbol == "C":
		pip.save_checkpoint(feet)
		sound_requested.emit("checkpoint", 1.0)
		points_earned.emit(500, sprite.global_position)
		sprite.play(&"out")
		sprite.animation_finished.connect(sprite.play.bind(&"flag"), CONNECT_ONE_SHOT)
	else:
		sprite.play(&"pressed")
		stage_finishing.emit()
		sprite.animation_finished.connect(_on_trophy_finished, CONNECT_ONE_SHOT)


func _on_trophy_finished() -> void:
	print("STAGE CLEAR")
	stage_cleared.emit()


func _build_fruit(symbol: String, center: Vector2, pickup_width := 16.0, released := false) -> void:
	var directory := "Items/Fruits/"
	var fruit := _animated(symbol, center, Vector2i(32, 32), {
		"idle": [directory + str(FRUITS[symbol]) + ".png", true],
		"collected": [directory + "Collected.png", false]})
	var sensor := _sensor(center, Vector2(pickup_width, 16))
	if released:
		var drop := ReleasedFruit.new()
		drop.position = center
		drop.collision_layer = 0
		drop.velocity.y = -90.0
		_add_rectangle(drop, Vector2(12, 16))
		_props.add_child(drop)
		fruit.reparent(drop)
		sensor.reparent(drop)
	sensor.body_entered.connect(_on_fruit.bind(fruit, sensor, symbol))


func _on_fruit(body: Node2D, fruit: AnimatedSprite2D, sensor: Area2D, symbol: String) -> void:
	if body != pip or fruit.animation == &"collected":
		return
	sensor.queue_free()
	fruit.play(&"collected")
	var drop := fruit.get_parent() as ReleasedFruit
	if drop != null:
		drop.set_physics_process(false)
		fruit.animation_finished.connect(drop.queue_free, CONNECT_ONE_SHOT)
	else:
		fruit.animation_finished.connect(fruit.queue_free, CONNECT_ONE_SHOT)
	fruit_collected.emit()
	if symbol in "acso":
		sound_requested.emit("fruit", 1.0)
	points_earned.emit(int(FRUIT_POINTS[symbol]), fruit.global_position)
	match symbol:
		"b":
			pip.shield_time = 8.0
			perk_collected.emit("Bananas", "BANANAS: SHIELD!")
		"k":
			pip.speed_time = 10.0
			perk_collected.emit("Kiwi", "KIWI: SPEED UP!")
		"p":
			if pip.hearts == pip.max_hearts:
				pip.max_hearts = mini(5, pip.max_hearts + 1)
				perk_collected.emit("Pineapple", "HEART UP")
			else:
				perk_collected.emit("Pineapple", "PINEAPPLE: HEART")
			pip.hearts = mini(pip.max_hearts, pip.hearts + 1)
		"m":
			pip.hearts = pip.max_hearts
			if _stage_number == 4:
				pip.begin_mega()
				perk_collected.emit("Mega", _growth_popup)
			else:
				pip.largest_size = maxi(pip.largest_size, mini(2, _stage_number))
				perk_collected.emit("Melon", _growth_popup)
			growth_collected.emit()


func _on_falling_platform_drop(beat: Beat) -> void:
	if beat.falling_popup_shown:
		return
	beat.falling_popup_shown = true
	for record: Dictionary in beat.settings.get("popups", []):
		if record.get("event") == "first platform drops under Normal":
			popup_requested.emit(str(record["text"]))


func _on_hazard(body: Node2D) -> void:
	if body == pip:
		pip.hurt.call_deferred()


func _object_record(beat: Beat, symbol: String, col: int, row: int) -> Dictionary:
	if not OBJECT_KEYS.has(symbol):
		return {}
	return _cell_record(beat, OBJECT_KEYS[symbol], col, row)


func _cell_record(beat: Beat, key: String, col: int, row: int) -> Dictionary:
	for record: Dictionary in beat.settings.get(key, []):
		if int(record["x"]) == col and int(record["row"]) == row:
			return record
	return {}


func _sprite(texture: Texture2D, center: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.position = center
	_props.add_child(sprite)
	return sprite


func _animated(key: String, center: Vector2, frame_size: Vector2i, clips: Dictionary) -> AnimatedSprite2D:
	if not _animations.has(key):
		var frames := SpriteFrames.new()
		for clip: String in clips:
			var config: Array = clips[clip]
			AnimationStrips.add_strip(frames, clip, config[0], frame_size, config[1])
		_animations[key] = frames
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _animations[key]
	sprite.position = center
	_props.add_child(sprite)
	sprite.play(&"idle")
	return sprite


func _sensor(center: Vector2, dimensions: Vector2) -> Area2D:
	var area := Area2D.new()
	area.position = center
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitorable = false
	_add_rectangle(area, dimensions)
	_props.add_child(area)
	_sensors.append(area)
	return area


func _add_rectangle(object: CollisionObject2D, dimensions: Vector2) -> CollisionShape2D:
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = dimensions
	collider.shape = rectangle
	object.add_child(collider)
	return collider


func nearby_prompt() -> String:
	if _active_prompt != null and absf(pip.position.x - _active_prompt.x) > 3 * TILE:
		_active_prompt.spent = true
		_active_prompt = null
	if _active_prompt == null:
		for prompt: Prompt in _prompts:
			if not prompt.spent and absf(pip.position.x - prompt.x) <= 3 * TILE:
				_active_prompt = prompt
				break
	return _active_prompt.text if _active_prompt != null else ""


func _draw() -> void:
	if not show_collision:
		return
	for rect: Rect2 in _geometry:
		draw_rect(rect, Color(0.1, 0.8, 1.0, 0.65), false)
	for area: Area2D in _sensors:
		if not is_instance_valid(area) or not area.monitoring:
			continue
		var collider := area.get_child(0) as CollisionShape2D
		var rectangle := collider.shape as RectangleShape2D
		draw_rect(Rect2(to_local(area.global_position) - rectangle.size / 2.0, rectangle.size),
			Color(1.0, 0.5, 0.15, 0.85), false)
	var box := pip.body_dimensions()
	draw_rect(Rect2(pip.position - Vector2(box.x / 2.0, box.y), box), Color.YELLOW, false)
