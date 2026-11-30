extends RefCounted

const WHITE := preload("res://assets/pixel_adventure_1/Menu/Text/Text (White) (8x10).png")
const BLACK := preload("res://assets/pixel_adventure_1/Menu/Text/Text (Black) (8x10).png")
const ROWS := ["ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZ", "0123456789", ".,:?!()+-"]

static var _glyphs: Dictionary[String, Rect2]


static func _prepare() -> void:
	if not _glyphs.is_empty():
		return
	var pixels := WHITE.get_image()
	for row in ROWS.size():
		for column in ROWS[row].length():
			var origin := Vector2i(column * 8, row * 10)
			var ink := pixels.get_region(Rect2i(origin, Vector2i(8, 10))).get_used_rect()
			_glyphs[ROWS[row][column]] = Rect2(origin + Vector2i(ink.position.x, 0),
				Vector2i(ink.size.x, 10))


static func width(message: String) -> int:
	_prepare()
	var advance := 0
	for glyph in message:
		if _glyphs.has(glyph):
			advance += int(_glyphs[glyph].size.x) + 1
		else:
			advance += 4
	return maxi(0, advance - 1)


static func paint(canvas: CanvasItem, message: String, position: Vector2, scale: int = 1,
		color: Color = Color.WHITE) -> void:
	_prepare()
	var cursor := position.round()
	for glyph in message:
		if not _glyphs.has(glyph):
			cursor.x += 4 * scale
			continue
		var region := _glyphs[glyph]
		var destination := Rect2(cursor, region.size * scale)
		canvas.draw_texture_rect_region(BLACK, Rect2(cursor + Vector2.ONE, destination.size), region)
		canvas.draw_texture_rect_region(WHITE, destination, region, color)
		cursor.x += (region.size.x + 1) * scale
