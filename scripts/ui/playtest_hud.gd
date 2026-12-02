extends Control

const PixelText := preload("res://scripts/ui/pixel_text.gd")
const FULL_HEART := preload("res://ui/heart_full.png")
const EMPTY_HEART := preload("res://ui/heart_empty.png")
const BAND := Color8(24, 22, 38, 210)
const PIP_IDLE := preload("res://assets/pixel_adventure_1/Main Characters/Ninja Frog/Idle (32x32).png")
const KIWI := preload("res://assets/pixel_adventure_1/Items/Fruits/Kiwi.png")
const BANANAS := preload("res://assets/pixel_adventure_1/Items/Fruits/Bananas.png")
const MELON := preload("res://assets/pixel_adventure_1/Items/Fruits/Melon.png")
const GOLD := Color8(255, 216, 60)

var score: int
var lives: int
var kiwi: float
var bananas: float
var mega: float
var continue_countdown := -1
var final_score: int
var final_results: PackedStringArray
var hearts: int
var max_hearts: int
var size_index: int
var largest_size: int
var prompt: String
var popup: String
var flash: float
var results: PackedStringArray
var last_stage: bool

class ScorePopup:
	var location: Vector2
	var combo: int
	var points: int
	var elapsed: float

var score_popups: Array[ScorePopup]
var _world_to_canvas: Transform2D


func show_defeat(location: Vector2, combo: int, points: int) -> void:
	var item := ScorePopup.new()
	item.location = location
	item.combo = combo
	item.points = points
	score_popups.append(item)


func update_combos(delta: float, world_to_canvas: Transform2D) -> void:
	_world_to_canvas = world_to_canvas
	for item: ScorePopup in score_popups.duplicate():
		item.elapsed += delta
		if item.elapsed >= 0.6:
			score_popups.erase(item)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	PixelText.paint(self, "SCORE %06d" % score, Vector2(8, 6))
	_draw_perk(KIWI, Rect2(9, 9, 14, 14), Vector2(196, 4), kiwi)
	_draw_perk(BANANAS, Rect2(9, 8, 14, 14), Vector2(252, 4), bananas)
	_draw_perk(MELON, Rect2(7, 10, 18, 12), Vector2(308, 4), mega)
	for index in max_hearts:
		var heart := FULL_HEART if index < hearts else EMPTY_HEART
		draw_texture(heart, Vector2(463 - (max_hearts - index - 1) * 11, 7))
	draw_texture_rect_region(PIP_IDLE, Rect2(420, 18, 24, 14), Rect2(4, 6, 24, 14))
	PixelText.paint(self, "X%d" % lives, Vector2(450, 20))
	for index in 3:
		var x := 8 + 18 * index
		var fill := GOLD if index == size_index else Color8(150, 146, 176) if index <= largest_size else BAND
		draw_rect(Rect2(x, 248, 16, 16), fill)
		PixelText.paint(self, "SNB"[index], Vector2(x + 5, 251),
			1, Color8(58, 45, 59) if index <= largest_size else Color8(150, 146, 176))
	if not prompt.is_empty():
		_banner(prompt, 236)
	for item: ScorePopup in score_popups:
		var origin := _world_to_canvas * item.location - Vector2(0, item.elapsed * 20.0)
		var opacity := 1.0 - item.elapsed / 0.6
		var points := str(item.points)
		var combo := "X%d!" % item.combo
		PixelText.paint(self, points, origin - Vector2(PixelText.width(points) / 2.0, 24), 1,
			Color(Color.WHITE, opacity))
		PixelText.paint(self, combo, origin - Vector2(PixelText.width(combo) / 2.0, 12), 1,
			Color(GOLD, opacity))
	if flash > 0.0:
		draw_rect(Rect2(0, 0, 480, 270), Color(1, 1, 1, flash))
	if not popup.is_empty():
		_banner(popup, 191)
	if not results.is_empty():
		draw_rect(Rect2(0, 0, 480, 270), BAND)
		draw_rect(Rect2(127, 64, 226, 140), Color8(38, 36, 58))
		_center("STAGE CLEAR", 81, 2, GOLD)
		for index in results.size():
			_center(results[index], 113 + index * 16)
		_center("Z: SCORECARD" if last_stage else "Z: NEXT STAGE", 178)
	if continue_countdown >= 0:
		draw_rect(Rect2(0, 0, 480, 270), BAND)
		_center("GAME OVER", 46, 4, Color8(241, 98, 76))
		_center("CONTINUE?", 128, 2)
		_center(str(continue_countdown), 156, 4, GOLD)
		_center("Z: CONTINUE", 232)
	if not final_results.is_empty():
		draw_rect(Rect2(0, 0, 480, 270), Color8(24, 22, 38))
		_center("FINAL SCORE", 12, 2)
		_center("%06d" % final_score, 38, 4, GOLD)
		for index in final_results.size():
			_center(final_results[index], 106 + index * 15)
		_center("Z: PLAY AGAIN", 244)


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
	_center(message, y + 3)


func _center(message: String, y: float, scale: int = 1, color := Color.WHITE) -> void:
	var x := floorf((480 - PixelText.width(message) * scale) / 2.0)
	PixelText.paint(self, message, Vector2(x, y), scale, color)
