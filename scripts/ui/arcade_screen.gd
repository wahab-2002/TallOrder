extends Control

enum Screen { TITLE, MENU, HERO, PRACTICE, INTRO, PLAY, PAUSE, SETTINGS, CONTROLS,
	GROWTH, TALLY, GAME_OVER, SCORECARD, INITIALS, SCORES, CREDITS }

const PixelText := preload("res://scripts/ui/pixel_text.gd")
const ART := "res://assets/pixel_adventure_1/"
const TERRAIN := preload("res://assets/pixel_adventure_1/Terrain/Terrain (16x16).png")
const LOGO := preload("res://ui/logo_tall_order_4x.png")
const SMALL_LOGO := preload("res://ui/logo_tall_order_2x.png")
const HERO_HEAD_REGION := Rect2(4, 6, 24, 14)
const UP := preload("res://ui/arrow_up_2x.png")
const DOWN := preload("res://ui/arrow_down_2x.png")
const WIPE := preload("res://assets/pixel_adventure_1/Other/Transition.png")
const INK := Color8(24, 22, 38)
const DIM := Color8(150, 146, 176)
const GOLD := Color8(255, 216, 60)
const PANEL := Color8(38, 36, 58)
const OVERLAY := Color8(12, 10, 24, 150)
const STAGES := ["SPROUT", "GROWING UP", "BIG TIME", "BIGGEST"]
const BACKGROUNDS := ["Green", "Yellow", "Gray", "Purple"]
const HEROES := ["Ninja Frog", "Mask Dude", "Pink Man", "Virtual Guy"]
const MENU := ["ARCADE", "PRACTICE", "HIGH SCORES", "SETTINGS", "CREDITS", "QUIT"]
const PAUSE := ["RESUME", "RESTART STAGE", "SETTINGS", "QUIT TO TITLE"]
const SETTINGS := ["MUSIC", "SOUND", "FULLSCREEN", "CRT FILTER", "CONTROLS", "BACK"]
const STATS := ["TIME", "DEATHS", "CONTINUES", "FRUIT", "ENEMIES", "BEST COMBO", "BIGGEST SIZE"]

var screen := Screen.TITLE
var age: float
var choice: int
var hero: int
var stage_number := 1
var lives := 3
var score: int
var high_score: int
var scores: Array[Dictionary]
var practice: bool
var attract: bool
var opening_wipe: bool
var initials := [0, 0, 0]
var settings: Dictionary
var growth_text: String
var countdown := 9
var tally_labels: PackedStringArray
var tally_values: Array[int]
var stat_values: PackedStringArray
var rank := "C"
var _textures: Dictionary[String, Texture2D]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	age += delta
	if screen != Screen.PLAY or (opening_wipe and age < 0.34):
		queue_redraw()


func show_screen(next: Screen) -> void:
	screen = next
	age = 0.0
	choice = 0
	queue_redraw()


func _draw() -> void:
	match screen:
		Screen.TITLE: _title()
		Screen.MENU: _menu()
		Screen.HERO: _heroes()
		Screen.PRACTICE: _practice()
		Screen.INTRO: _intro()
		Screen.PAUSE: _pause()
		Screen.SETTINGS: _settings()
		Screen.CONTROLS: _controls()
		Screen.GROWTH: _growth()
		Screen.TALLY: _tally()
		Screen.GAME_OVER: _game_over()
		Screen.SCORECARD: _scorecard()
		Screen.INITIALS: _initials()
		Screen.SCORES: _scores()
		Screen.CREDITS: _credits()
	if opening_wipe and age < 0.3:
		_transition(1.0 - age / 0.3)


func _title() -> void:
	_backdrop()
	draw_texture(LOGO, Vector2(98, 20))
	_text("HI %06d" % high_score, 8, 6, 1, DIM)
	_center("GROW UP. GET BIG. SCORE HIGH.", 86)
	if fposmod(age, 1.0) < 0.5:
		_center("PRESS START", 102, 2)
	for index in 3:
		var origins := [Vector2(34, 190), Vector2(64, 158), Vector2(124, 126)]
		_draw_hero(0, origins[index], index + 1)
	for index in 4:
		_strip("Items/Fruits/Apple.png", Vector2(232 + index * 30, 186 - index * 8),
			Vector2(32, 32), 1, int(age * 20.0) + index)
	_strip("Items/Fruits/Melon.png", Vector2(396, 128), Vector2(32, 32), 1, int(age * 20.0))
	_strip("Items/Checkpoints/End/End (Idle).png", Vector2(380, 158), Vector2(64, 64))
	_center("2026 ABDUL WAHAB AHMED", 252)


func _menu() -> void:
	_backdrop()
	draw_texture(SMALL_LOGO, Vector2(169, 12))
	_panel(Rect2(152, 52, 176, 144))
	_list(MENU, Vector2(196, 72), 16, 174)
	_center("UP DOWN: CHOOSE   Z: SELECT", 204)
	_draw_hero(0, Vector2(34, 190), 1)
	_draw_hero(0, Vector2(64, 158), 2)


func _heroes() -> void:
	_backdrop()
	_heading("CHOOSE YOUR HERO", 20, 2)
	_center("LEFT RIGHT: CHOOSE   Z: START", 56)
	for index in HEROES.size():
		var left := 52 + 106 * index
		_draw_hero(index, Vector2(left, 158), 2)
		_center(HEROES[index].to_upper(), 230, 1, GOLD if index == choice else Color.WHITE, left + 32)
		if index == choice:
			draw_texture(DOWN, Vector2(left + 23, 136))


func _practice() -> void:
	_backdrop(true)
	_heading("PRACTICE", 12, 2)
	for index in 4:
		var card := Rect2(40 + (index % 2) * 216, 46 + floori(index / 2.0) * 96, 184, 64)
		_pattern(BACKGROUNDS[index], card)
		_ground(Rect2(card.position + Vector2(0, 42), Vector2(184, 22)), index)
		_draw_hero(hero, card.position + Vector2(16, 10), 1)
		if index == choice:
			draw_rect(card.grow(1), GOLD, false, 2)
		_text("STAGE %d %s" % [index + 1, STAGES[index]], card.position.x,
			card.end.y + 4, 1, GOLD if index == choice else Color.WHITE)
	_center("SCORES ARE NOT SAVED IN PRACTICE", 238, 1, DIM)
	_center("Z: PLAY   X: BACK", 256)


func _intro() -> void:
	_cover()
	_heading("STAGE %d" % stage_number, 60, 3)
	_center(STAGES[stage_number - 1], 118, 2)
	_text("SIZES", 176, 164, 1, DIM)
	_draw_hero(hero, Vector2(222, 152), 1)
	_text(["SMALL", "SMALL NORMAL", "SMALL NORMAL BIG", "SMALL NORMAL BIG"][stage_number - 1], 258, 164)
	draw_texture_rect_region(hero_idle_texture(), Rect2(200, 196, 24, 14), HERO_HEAD_REGION)
	_text("X %d" % lives, 230, 198)
	_center("SCORE %06d" % score, 236, 1, DIM)
	if age >= 2.0:
		_transition((age - 2.0) / 0.3)


func _pause() -> void:
	_cover(OVERLAY)
	_heading("PAUSED", 46, 2)
	_panel(Rect2(152, 76, 176, 112))
	_list(PAUSE, Vector2(196, 98), 16, 174)


func _settings() -> void:
	_backdrop(true)
	_heading("SETTINGS", 16, 2)
	_panel(Rect2(96, 48, 288, 176))
	_list(SETTINGS, Vector2(136, 72), 20, 114)
	for row in 2:
		var volume: int = settings["music" if row == 0 else "sound"]
		for index in 8:
			draw_rect(Rect2(248 + index * 12, 71 + row * 20, 10, 11),
				GOLD if index < volume else Color8(76, 70, 98))
	_text("ON" if settings["fullscreen"] else "OFF", 248, 112)
	_text("ON" if settings["crt"] else "OFF", 248, 132)
	_center("LEFT RIGHT: CHANGE   Z: SELECT", 236)


func _controls() -> void:
	_backdrop(true)
	_heading("CONTROLS", 16, 2)
	_panel(Rect2(96, 48, 288, 176))
	var lines := ["ARROWS OR WASD: MOVE", "Z OR SPACE: JUMP", "X OR E: GROW",
		"C OR Q: SHRINK", "DOWN OR S: SLAM", "ENTER OR ESC: PAUSE",
		"PAD: STICK OR D PAD TO MOVE", "A: JUMP   RB: GROW   LB: SHRINK"]
	for index in lines.size():
		_center(lines[index], 68 + index * 17)
	_center("Z: BACK", 236)


func _growth() -> void:
	var center := Vector2(240, 222)
	for index in 12:
		var angle := index * TAU / 12.0 + minf(age, 2.0) * 0.4
		draw_colored_polygon(PackedVector2Array([center,
			center + Vector2.from_angle(angle) * 570.0,
			center + Vector2.from_angle(angle + 0.25) * 570.0]), Color(1, 1, 1, 0.23))
	draw_rect(Rect2(0, 26, 480, 74), Color8(24, 22, 38, 220))
	_heading("GROWTH!" if growth_text != "MEGA!" else "MEGA!", 30, 3)
	if growth_text != "MEGA!":
		_center(growth_text, 76, 2)
		_center("X: GROW   C: SHRINK", 106)
	_strip("Items/Fruits/Collected.png", Vector2(224, 120), Vector2(32, 32), 1, int(age * 20))
	var form := mini(4, stage_number + 1)
	var factor := lerpf(form - 1.0, form, smoothstep(0.0, 0.15, age))
	_draw_hero(hero, Vector2(240 - factor * 16, 222 - factor * 32), factor)
	if age <= 1.0 / 60.0:
		_cover(Color.WHITE)


func _tally() -> void:
	_cover(OVERLAY)
	_strip("Items/Checkpoints/End/End (Pressed) (64x64).png", Vector2(208, 0),
		Vector2(64, 64), 1, mini(7, int(age * 20)))
	_heading("STAGE CLEAR!", 63, 3)
	_draw_hero(hero, Vector2(54, 172), 1)
	_panel(Rect2(104, 110, 272, 144))
	for index in tally_labels.size():
		var y := 128 + index * 14
		var tone := GOLD if index == 5 else Color.WHITE
		_text(tally_labels[index], 128, y, 1, tone)
		_right(str(tally_shown(index)), 352, y, tone)
	_right("Z: %s" % ("CONTINUE" if practice or stage_number == 4 else "NEXT STAGE"), 352, 216)


func tally_shown(index: int) -> int:
	if index >= tally_values.size():
		return 0
	var fraction := clampf((age - index * 0.34) / 0.34, 0.0, 1.0)
	var value := tally_values[index]
	return value if fraction >= 1.0 else floori(value * fraction / 100.0) * 100


func _game_over() -> void:
	_cover(Color8(12, 10, 24, 195))
	_heading("GAME OVER", 46, 4, true)
	_draw_hero(hero, Vector2(224, 86), 1)
	_center("CONTINUE?", 128, 2)
	_heading(str(countdown), 156, 4)
	_center("Z: CONTINUE (COSTS 5000 POINTS)", 232)


func _scorecard() -> void:
	_cover()
	_center("FINAL SCORE", 12, 2)
	_heading("%06d" % roundi(score * clampf(age / 1.5, 0.0, 1.0)), 38, 4)
	_draw_hero(hero, Vector2(376, 78), 1)
	_panel(Rect2(32, 112, 288, 144))
	_panel(Rect2(336, 112, 112, 112))
	for index in stat_values.size():
		_text(STATS[index], 54, 130 + index * 14, 1, DIM)
		_right(stat_values[index], 290, 130 + index * 14)
	_center("RANK", 128, 1, DIM, 392)
	_heading(rank, 146, 6, false, 392)
	_center("Z: CONTINUE", 256)


func _initials() -> void:
	_cover()
	_heading("NEW HIGH SCORE!", 28, 2)
	_center("%06d" % score, 64, 2)
	for index in 3:
		var left := 168 + index * 56
		var selected := choice == index
		var letter := String.chr(65 + initials[index])
		if selected:
			if fposmod(age, 1.0) < 0.65:
				_heading(letter, 128, 4, false, left + 18)
			draw_texture(UP, Vector2(left + 9, 112))
			draw_texture(DOWN, Vector2(left + 9, 206))
		else:
			_center(letter, 128, 4, Color.WHITE, left + 18)
		draw_rect(Rect2(left + 2, 196, 33, 4), GOLD if selected else Color.WHITE)
	_center("UP DOWN: LETTER   Z: NEXT", 244)


func _scores() -> void:
	_backdrop(true)
	_heading("HIGH SCORES", 12, 2)
	_panel(Rect2(88, 40, 304, 208))
	for pair in [["RANK", 116], ["NAME", 160], ["SCORE", 224], ["STAGE", 330]]:
		_text(pair[0], pair[1], 58, 1, DIM)
	for index in scores.size():
		var row := scores[index]
		var y := 74 + index * 14
		var tone := GOLD if index == 0 else Color.WHITE
		_text(str(index + 1), 116, y, 1, tone)
		_text(row["name"], 160, y, 1, tone)
		_text("%06d" % row["score"], 224, y, 1, tone)
		_text(str(row["stage"]), 330, y, 1, tone)
	if not attract:
		_center("Z: BACK", 252)


func _credits() -> void:
	_cover()
	_heading("CREDITS", 14, 2)
	_center("GAME BY", 52, 1, DIM)
	_center("ABDUL WAHAB AHMED", 66)
	_center("ART", 86, 1, DIM)
	_center("PIXEL ADVENTURE 1 BY PIXEL FROG (CC0)", 100)
	_center("PIXEL ADVENTURE 2 BY PIXEL FROG (CC-BY 4.0)", 112)
	_center("MUSIC", 130, 1, DIM)
	_center("JUHANI JUNKALA (SUBSPACEAUDIO)", 144)
	_center("5 CHIPTUNES ACTION AND 4 CHIPTUNES ADVENTURE (CC0)", 156)
	_center("SOUND", 174, 1, DIM)
	_center("512 SOUND EFFECTS BY SUBSPACEAUDIO (CC0)", 188)
	_center("MADE WITH GODOT", 207, 1, DIM)
	_strip("Main Characters/%s/Run (32x32).png" % HEROES[hero],
		Vector2(224, 222), Vector2(32, 32), 1, int(age * 20.0))


func _text(value: String, x: float, y: float, size := 1, tone := Color.WHITE) -> void:
	PixelText.paint(self, value, Vector2(x, y), size, tone)


func _center(value: String, y: float, size := 1, tone := Color.WHITE, center := 240.0) -> void:
	_text(value, center - PixelText.width(value) * size / 2.0, y, size, tone)


func _right(value: String, x: float, y: float, tone := Color.WHITE) -> void:
	_text(value, x - PixelText.width(value), y, 1, tone)


func _heading(value: String, y: float, size: int, red := false, center := 240.0) -> void:
	PixelText.paint_bands(self, value,
		Vector2(center - PixelText.width(value) * size / 2.0, y), size, red)


func _cover(color := INK) -> void:
	draw_rect(Rect2(0, 0, 480, 270), color)


func _panel(rect: Rect2) -> void:
	draw_rect(rect, PANEL)
	var widths := [8.0, rect.size.x - 16.0, 8.0]
	var heights := [8.0, rect.size.y - 16.0, 8.0]
	var y := rect.position.y
	for row in 3:
		var x := rect.position.x
		for col in 3:
			if row != 1 or col != 1:
				var src := Rect2(col * 16, 64 + row * 16, 16, 16)
				draw_texture_rect_region(TERRAIN, Rect2(x, y, widths[col], heights[row]), src)
			x += widths[col]
		y += heights[row]


func _list(items: Array, origin: Vector2, spacing: int, cursor_x: float) -> void:
	for index in items.size():
		_text(items[index], origin.x, origin.y + index * spacing, 1,
			GOLD if index == choice else Color.WHITE)
	_strip("Items/Fruits/Apple.png",
		Vector2(cursor_x - 10, origin.y + choice * spacing - 12 + roundf(sin(age * 5.0))),
		Vector2(32, 32), 1, int(age * 20))


func _backdrop(dimmed := false) -> void:
	_pattern("Blue", Rect2(0, 0, 480, 270))
	_ground(Rect2(0, 222, 480, 48))
	if dimmed:
		_cover(OVERLAY)


func _pattern(background: String, rect: Rect2) -> void:
	var tile := _texture("Background/%s.png" % background)
	for y in range(0, int(rect.size.y), 64):
		for x in range(0, int(rect.size.x), 64):
			var extent := Vector2(minf(64, rect.size.x - x), minf(64, rect.size.y - y))
			draw_texture_rect_region(tile, Rect2(rect.position + Vector2(x, y), extent),
				Rect2(Vector2.ZERO, extent))


func _ground(rect: Rect2, theme := 0) -> void:
	var origin: Vector2 = [Vector2(96, 0), Vector2(96, 64), Vector2(192, 80), Vector2(96, 128)][theme]
	for row in range(0, int(rect.size.y), 16):
		for col in range(0, int(rect.size.x), 16):
			var extent := Vector2(minf(16, rect.size.x - col), minf(16, rect.size.y - row))
			var source := origin + Vector2(16 if theme != 2 else 0, 16 if row > 0 and theme != 2 else 0)
			draw_texture_rect_region(TERRAIN, Rect2(rect.position + Vector2(col, row), extent),
				Rect2(source, extent))


func hero_idle_texture() -> Texture2D:
	return _texture(_hero_idle_path(hero))


func _hero_idle_path(index: int) -> String:
	return "Main Characters/%s/Idle (32x32).png" % HEROES[index]


func _draw_hero(index: int, origin: Vector2, size: float) -> void:
	_strip(_hero_idle_path(index), origin,
		Vector2(32, 32), size, int(age * 20.0))


func _strip(path: String, origin: Vector2, frame: Vector2, size := 1.0, index := 0) -> void:
	var texture := _texture(path)
	var count := int(texture.get_width() / frame.x)
	draw_texture_rect_region(texture, Rect2(origin.round(), (frame * size).round()),
		Rect2(Vector2(posmod(index, count) * frame.x, 0), frame))


func _texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load(ART + path)
	return _textures[path]


func _transition(progress: float) -> void:
	var size := roundf(44 * clampf(progress, 0, 1))
	for y in range(0, 270, 44):
		for x in range(0, 480, 44):
			draw_texture_rect(WIPE, Rect2(x + (44 - size) / 2, y + (44 - size) / 2, size, size), false)
