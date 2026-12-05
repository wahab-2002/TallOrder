extends Control

const PixelText := preload("res://scripts/ui/pixel_text.gd")
const FULL_HEART := preload("res://ui/heart_full.png")
const EMPTY_HEART := preload("res://ui/heart_empty.png")
const BAND := Color8(24, 22, 38, 210)
const ArcadeScreen := preload("res://scripts/ui/arcade_screen.gd")
const KIWI := preload("res://assets/pixel_adventure_1/Items/Fruits/Kiwi.png")
const BANANAS := preload("res://assets/pixel_adventure_1/Items/Fruits/Bananas.png")
const MELON := preload("res://assets/pixel_adventure_1/Items/Fruits/Melon.png")
const GOLD := Color8(255, 216, 60)
const SCORE_RISE_TIME := 0.5
const SCORE_FADE_TIME := 0.2
const SCORE_STACK_TIME := 0.3

var score: int
var high_score: int
var hero_idle: Texture2D
var stage_number: int
var _prompt_text: String
var _prompt_position: float
var lives: int
var kiwi: float
var bananas: float
var mega: float
var hearts: int
var max_hearts: int
var size_index: int
var largest_size: int
var prompt: String
var popup: String

class ScorePopup:
	var location: Vector2
	var combo: int
	var points: int
	var elapsed: float
	var stack_height: float

var score_popups: Array[ScorePopup]
var _world_to_canvas: Transform2D


func show_points(location: Vector2, points: int, combo: int) -> void:
	var item := ScorePopup.new()
	item.location = location
	item.combo = combo
	item.points = points
	for previous: ScorePopup in score_popups:
		if previous.elapsed <= SCORE_STACK_TIME and previous.location.distance_squared_to(location) <= 64.0:
			var height := previous.stack_height + _score_rise(previous.elapsed)
			item.stack_height = maxf(item.stack_height, height + location.y - previous.location.y + 8.0)
			# The incoming score takes the space above the earlier score.
			previous.combo = 0
	score_popups.append(item)


func update_score_popups(delta: float, world_to_canvas: Transform2D) -> void:
	_world_to_canvas = world_to_canvas
	for item: ScorePopup in score_popups.duplicate():
		item.elapsed += delta
		if item.elapsed >= SCORE_RISE_TIME + SCORE_FADE_TIME:
			score_popups.erase(item)


func _score_rise(elapsed: float) -> float:
	return 12.0 * ease(minf(1.0, elapsed / SCORE_RISE_TIME), 0.5)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func update_prompt(delta: float) -> void:
	if not prompt.is_empty():
		_prompt_text = prompt
	_prompt_position = move_toward(_prompt_position, 0.0 if prompt.is_empty() else 1.0, delta / 0.2)


func _draw() -> void:
	PixelText.paint(self, "SCORE %06d" % score, Vector2(8, 6))
	PixelText.paint(self, "HI %06d" % maxi(high_score, score), Vector2(8, 19), 1, Color8(150, 146, 176))
	PixelText.paint(self, "STAGE %d" % stage_number, Vector2(8, 32), 1, Color8(150, 146, 176))
	_draw_perk(KIWI, Rect2(9, 9, 14, 14), Vector2(196, 4), kiwi)
	_draw_perk(BANANAS, Rect2(9, 8, 14, 14), Vector2(252, 4), bananas)
	_draw_perk(MELON, Rect2(7, 10, 18, 12), Vector2(308, 4), mega)
	for index in max_hearts:
		var heart := FULL_HEART if index < hearts else EMPTY_HEART
		draw_texture(heart, Vector2(463 - (max_hearts - index - 1) * 11, 7))
	if hero_idle != null:
		draw_texture_rect_region(hero_idle, Rect2(420, 18, 24, 14), ArcadeScreen.HERO_HEAD_REGION)
	PixelText.paint(self, "X%d" % lives, Vector2(450, 20))
	for index in 3:
		var x := 8 + 18 * index
		var fill := GOLD if index == size_index else Color8(150, 146, 176) if index <= largest_size else BAND
		draw_rect(Rect2(x, 248, 16, 16), fill)
		PixelText.paint(self, "SNB"[index], Vector2(x + 5, 251),
			1, Color8(58, 45, 59) if index <= largest_size else Color8(150, 146, 176))
	if _prompt_position > 0.0:
		_banner(_prompt_text, roundf(lerpf(270, 236, _prompt_position)))
	for item: ScorePopup in score_popups:
		var rise := _score_rise(item.elapsed)
		var origin := _world_to_canvas * item.location - Vector2(0, rise + item.stack_height)
		var opacity := 1.0 - clampf((item.elapsed - SCORE_RISE_TIME) / SCORE_FADE_TIME, 0.0, 1.0)
		var points := "+%d" % item.points
		var tone := GOLD if item.points >= 500 else Color.WHITE
		PixelText.paint(self, points, origin - Vector2(PixelText.width(points) / 2.0, 5), 1,
			Color(tone, opacity))
		if item.combo > 0:
			var combo := "X%d!" % item.combo
			PixelText.paint(self, combo, origin - Vector2(PixelText.width(combo) / 2.0, 16), 1,
				Color(GOLD, opacity))
	if not popup.is_empty():
		_banner(popup, 191)


func _draw_perk(icon: Texture2D, crop: Rect2, origin: Vector2, time_ratio: float) -> void:
	if time_ratio <= 0.0:
		return
	draw_texture_rect_region(icon, Rect2(origin, Vector2(14, 14)), crop)
	var bar := origin + Vector2(17, 6)
	draw_rect(Rect2(bar, Vector2(32, 6)), Color8(33, 31, 48))
	draw_rect(Rect2(bar + Vector2.ONE, Vector2(ceilf(30 * time_ratio), 4)), GOLD)


func _banner(message: String, y: float) -> void:
	var width := PixelText.width(message) + 16
	draw_rect(Rect2(floorf((480 - width) / 2.0), y, width, 16), BAND)
	PixelText.paint(self, message, Vector2(floorf((480 - PixelText.width(message)) / 2.0), y + 3))
