extends Sprite2D

const BULLET := preload("res://assets/pixel_adventure_2/Enemies/Plant/Bullet.png")
const PIECES := preload("res://assets/pixel_adventure_2/Enemies/Plant/Bullet Pieces.png")
const Pip := preload("res://scripts/player/pip.gd")

const HITBOX := Rect2(-4, -4, 8, 8)

var pip: Pip
var speed: float


func _ready() -> void:
	texture = BULLET


func _physics_process(delta: float) -> void:
	if not _on_screen():
		queue_free()
		return
	var motion := speed * delta
	var query := PhysicsRayQueryParameters2D.create(global_position,
		global_position + Vector2(motion + signf(speed) * 4.0, 0.0), 1)
	var impact := get_world_2d().direct_space_state.intersect_ray(query)
	if not impact.is_empty():
		shatter()
		return
	var start := global_position
	position.x += motion
	if not _on_screen():
		queue_free()
		return
	var sweep := Rect2(Vector2(minf(start.x, global_position.x) - 4.0, start.y - 4.0),
		Vector2(absf(motion) + 8.0, 8.0))
	if sweep.intersects(pip.body_rect()):
		pip.hurt("seed")
		shatter()


func _on_screen() -> bool:
	return get_viewport_rect().intersects(get_global_transform_with_canvas() * HITBOX)


func shatter() -> void:
	set_physics_process(false)
	texture = PIECES
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.15)
	fade.tween_callback(queue_free)
