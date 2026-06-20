extends CharacterBody2D
## 2.5D 像素玩家控制器
## 接收虛擬搖桿向量，四方向移動，預留動畫接口。

signal movement_state_changed(is_moving: bool, facing: Vector2)

@export var move_speed: float = 140.0
@export var acceleration: float = 1200.0
@export var friction: float = 1400.0
@export var use_eight_directions: bool = false

@onready var sprite: Sprite2D = %Sprite2D
@onready var animation_player: AnimationPlayer = %AnimationPlayer

var _input_vector: Vector2 = Vector2.ZERO
var _facing: Vector2 = Vector2.DOWN
var _was_moving: bool = false
var _map_bounds: Rect2 = Rect2()


@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	add_to_group("player")
	# 2.5D：精靈腳底對齊碰撞點，Y 排序才準確
	if sprite and sprite.texture:
		var tex_h: float = sprite.texture.get_height()
		sprite.offset.y = -tex_h * 0.5 + 2.0


func _physics_process(delta: float) -> void:
	var target_velocity: Vector2 = _get_target_velocity()
	if target_velocity.length() > 0.0:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
		_facing = _resolve_facing(_input_vector)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	move_and_slide()
	_clamp_to_map_bounds()
	_update_animation_state()


func setup_map_bounds(bounds: Rect2) -> void:
	_map_bounds = bounds
	if camera:
		camera.limit_left = int(bounds.position.x)
		camera.limit_top = int(bounds.position.y)
		camera.limit_right = int(bounds.position.x + bounds.size.x)
		camera.limit_bottom = int(bounds.position.y + bounds.size.y)
		camera.limit_smoothed = true


func _clamp_to_map_bounds() -> void:
	if _map_bounds.size == Vector2.ZERO:
		return
	var margin := 10.0
	position.x = clampf(position.x, _map_bounds.position.x + margin, _map_bounds.position.x + _map_bounds.size.x - margin)
	position.y = clampf(position.y, _map_bounds.position.y + margin, _map_bounds.position.y + _map_bounds.size.y - margin)


## 由虛擬搖桿或外部系統注入移動向量
func set_input_vector(direction: Vector2) -> void:
	_input_vector = direction
	if _input_vector.length() > 1.0:
		_input_vector = _input_vector.normalized()


func _get_target_velocity() -> Vector2:
	if _input_vector.length() <= 0.0:
		return Vector2.ZERO
	var dir := _input_vector
	if not use_eight_directions:
		dir = _to_four_direction(dir)
	return dir.normalized() * move_speed


func _to_four_direction(dir: Vector2) -> Vector2:
	if absf(dir.x) > absf(dir.y):
		return Vector2(signf(dir.x), 0.0)
	return Vector2(0.0, signf(dir.y))


func _resolve_facing(dir: Vector2) -> Vector2:
	if dir.length() <= 0.0:
		return _facing
	if not use_eight_directions:
		return _to_four_direction(dir)
	return dir.normalized()


func _update_animation_state() -> void:
	var moving := velocity.length() > 8.0
	_play_anim(moving, _facing)
	if moving != _was_moving:
		_was_moving = moving
		movement_state_changed.emit(moving, _facing)


## 預留動畫接口：之後把 SpriteFrames 接上 idle_*/walk_* 即可
func _play_anim(moving: bool, facing: Vector2) -> void:
	if animation_player == null:
		return
	var anim_name := _build_anim_name(moving, facing)
	if animation_player.has_animation(anim_name):
		if animation_player.current_animation != anim_name:
			animation_player.play(anim_name)


func _build_anim_name(moving: bool, facing: Vector2) -> String:
	var prefix := "walk" if moving else "idle"
	var suffix := "down"
	if absf(facing.x) > absf(facing.y):
		suffix = "right" if facing.x > 0.0 else "left"
	elif facing.y < 0.0:
		suffix = "up"
	return "%s_%s" % [prefix, suffix]
