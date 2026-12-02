extends Control

const PixelText := preload("res://scripts/ui/pixel_text.gd")
const FULL_HEART := preload("res://ui/heart_full.png")
const EMPTY_HEART := preload("res://ui/heart_empty.png")
const BAND := Color8(24, 22, 38, 210)
const GOLD := Color8(255, 216, 60)

var score: int
var hearts: int
var max_hearts: int
var size_index: int
var largest_size: int
var prompt: String
var popup: String
var flash: float
var results: PackedStringArray
var last_stage: bool


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	PixelText.paint(self, "SCORE %06d" % score, Vector2(8, 6))
	for index in max_hearts:
		var heart := FULL_HEART if index < hearts else EMPTY_HEART
		draw_texture(heart, Vector2(463 - (max_hearts - index - 1) * 11, 7))
	for index in 3:
		var x := 8 + 18 * index
		var fill := GOLD if index == size_index else Color8(150, 146, 176) if index <= largest_size else BAND
		draw_rect(Rect2(x, 248, 16, 16), fill)
		PixelText.paint(self, "SNB"[index], Vector2(x + 5, 251),
			1, Color8(58, 45, 59) if index <= largest_size else Color8(150, 146, 176))
	if not prompt.is_empty():
		_banner(prompt, 236)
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
		_center("Z: PLAY AGAIN" if last_stage else "Z: NEXT STAGE", 178)


func _banner(message: String, y: float) -> void:
	var width := PixelText.width(message) + 16
	draw_rect(Rect2(floorf((480 - width) / 2.0), y, width, 16), BAND)
	_center(message, y + 3)


func _center(message: String, y: float, scale: int = 1, color := Color.WHITE) -> void:
	var x := floorf((480 - PixelText.width(message) * scale) / 2.0)
	PixelText.paint(self, message, Vector2(x, y), scale, color)
