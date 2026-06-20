extends Control
class_name VirtualJoystick
## 手機虛擬搖桿
## 在背景圓內拖動內圈，輸出標準化移動向量 Vector2。

signal output_changed(output: Vector2)

## 搖桿背景半徑（像素）
@export var outer_radius: float = 72.0
## 搖桿頭半徑（像素）
@export var inner_radius: float = 28.0
## 輸出死區（低於此值視為無輸入）
@export var deadzone: float = 0.15
## 是否允許鍵盤 WASD 作為桌面調試輸入
@export var keyboard_debug_enabled: bool = true

@onready var outer_circle: Panel = %OuterCircle
@onready var inner_circle: Panel = %InnerCircle

var _pointer_index: int = -1
var _center: Vector2 = Vector2.ZERO
var _output: Vector2 = Vector2.ZERO
var _keyboard_vector: Vector2 = Vector2.ZERO


func _ready() -> void:
	_center = outer_circle.size * 0.5
	_reset_knob()
	resized.connect(_on_resized)


func _on_resized() -> void:
	if outer_circle:
		_center = outer_circle.size * 0.5


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)
	elif keyboard_debug_enabled and event is InputEventKey:
		_handle_keyboard(event)


func _handle_touch(event: InputEventScreenTouch) -> void:
	var local_pos: Vector2 = _to_outer_local(event.position)
	if event.pressed:
		if _pointer_index == -1 and local_pos.distance_to(_center) <= outer_radius * 1.35:
			_pointer_index = event.index
			_update_knob(local_pos)
	else:
		if event.index == _pointer_index:
			_reset_knob()


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index != _pointer_index:
		return
	_update_knob(_to_outer_local(event.position))


func _handle_keyboard(event: InputEventKey) -> void:
	if not event.echo:
		_refresh_keyboard_vector()
		_apply_combined_output()


func _refresh_keyboard_vector() -> void:
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	_keyboard_vector = v.normalized() if v.length() > 0.0 else Vector2.ZERO


func _to_outer_local(screen_pos: Vector2) -> Vector2:
	return outer_circle.get_global_transform().affine_inverse() * screen_pos


func _update_knob(local_pos: Vector2) -> void:
	var offset: Vector2 = local_pos - _center
	var max_dist: float = maxf(outer_radius - inner_radius, 1.0)
	if offset.length() > max_dist:
		offset = offset.normalized() * max_dist
	inner_circle.position = _center + offset - Vector2(inner_radius, inner_radius)
	var raw: Vector2 = offset / max_dist
	_output = raw if raw.length() >= deadzone else Vector2.ZERO
	_apply_combined_output()


func _reset_knob() -> void:
	_pointer_index = -1
	_output = Vector2.ZERO
	inner_circle.position = _center - Vector2(inner_radius, inner_radius)
	_apply_combined_output()


func _apply_combined_output() -> void:
	var combined := _output
	if keyboard_debug_enabled and _keyboard_vector.length() > combined.length():
		combined = _keyboard_vector
	output_changed.emit(combined)


## 取得當前移動向量（長度 0~1）
func get_output_vector() -> Vector2:
	if keyboard_debug_enabled and _keyboard_vector.length() > _output.length():
		return _keyboard_vector
	return _output


func _process(_delta: float) -> void:
	if keyboard_debug_enabled:
		var before := _keyboard_vector
		_refresh_keyboard_vector()
		if before != _keyboard_vector:
			_apply_combined_output()
