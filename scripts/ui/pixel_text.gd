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
		canvas.draw_texture_rect_region(BLACK, Rect2(cursor + Vector2.ONE, destination.size),
			region, Color(1.0, 1.0, 1.0, color.a))
		canvas.draw_texture_rect_region(WHITE, destination, region, color)
		cursor.x += (region.size.x + 1) * scale


static func paint_bands(canvas: CanvasItem, message: String, origin: Vector2, scale: int,
		red := false) -> void:
	_prepare()
	var gold := [Color8(255, 247, 160), Color8(255, 232, 92), Color8(255, 216, 60),
		Color8(255, 196, 46), Color8(255, 172, 36), Color8(255, 150, 30), Color8(250, 126, 30),
		Color8(240, 100, 32), Color8(226, 78, 36), Color8(200, 56, 40)]
	var reds := [Color8(255, 200, 184), Color8(255, 158, 142), Color8(255, 124, 108),
		Color8(247, 95, 81), Color8(233, 76, 65), Color8(217, 61, 57), Color8(190, 48, 50),
		Color8(163, 40, 46), Color8(144, 34, 45), Color8(122, 29, 42)]
	var palette := reds if red else gold
	var cursor := origin.round()
	for glyph in message:
		if not _glyphs.has(glyph):
			cursor.x += 4 * scale
			continue
		var region := _glyphs[glyph]
		for offset in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1),
				Vector2(1, 2)]:
			canvas.draw_texture_rect_region(WHITE, Rect2(cursor + offset * scale,
				region.size * scale), region, Color8(33, 31, 48))
		for row in 10:
			var strip := Rect2(region.position + Vector2(0, row), Vector2(region.size.x, 1))
			canvas.draw_texture_rect_region(WHITE, Rect2(cursor + Vector2(0, row * scale),
				strip.size * scale), strip, palette[row])
		cursor.x += (region.size.x + 1) * scale
