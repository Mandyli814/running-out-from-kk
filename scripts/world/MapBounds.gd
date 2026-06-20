extends StaticBody2D
## 地圖邊界碰撞牆 — 限制玩家不可走出背景範圍。

@export var wall_thickness: float = 16.0


func _ready() -> void:
	_rebuild_walls(MapConfig.bounds_rect())


func setup_bounds(rect: Rect2) -> void:
	_rebuild_walls(rect)


func _rebuild_walls(rect: Rect2) -> void:
	for child in get_children():
		child.queue_free()
	var t := wall_thickness
	_add_wall(rect.position + Vector2(rect.size.x * 0.5, -t * 0.5), Vector2(rect.size.x + t * 2.0, t))
	_add_wall(rect.position + Vector2(rect.size.x * 0.5, rect.size.y + t * 0.5), Vector2(rect.size.x + t * 2.0, t))
	_add_wall(rect.position + Vector2(-t * 0.5, rect.size.y * 0.5), Vector2(t, rect.size.y + t * 2.0))
	_add_wall(rect.position + Vector2(rect.size.x + t * 0.5, rect.size.y * 0.5), Vector2(t, rect.size.y + t * 2.0))


func _add_wall(center: Vector2, size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	shape.position = center
	add_child(shape)
