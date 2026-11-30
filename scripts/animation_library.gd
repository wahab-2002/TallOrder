extends RefCounted

const ART := "res://assets/pixel_adventure_1/"


static func add_strip(frames: SpriteFrames, animation: StringName, path: String,
		frame_size: Vector2i, loop: bool) -> void:
	var sheet: Texture2D = load(path if path.begins_with("res://") else ART + path)
	frames.add_animation(animation)
	frames.set_animation_speed(animation, 20.0)
	frames.set_animation_loop(animation, loop)
	for x in range(0, sheet.get_width(), frame_size.x):
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(Vector2(x, 0), Vector2(frame_size))
		frame.filter_clip = true
		frames.add_frame(animation, frame)
