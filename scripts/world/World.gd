extends Node2D
## 2.5D 像素世界主控制器
## 管理固定尺寸地圖、邊界、互動標記與 GameManager 同步。

@export var location_id: String = "dormitory"

@onready var background: Sprite2D = %Background
@onready var map_bounds: StaticBody2D = %MapBounds
@onready var tile_ground: TileMapLayer = %TileMapLayer
@onready var tile_objects: TileMapLayer = %TileMapLayer_Objects
@onready var player: CharacterBody2D = %Player
@onready var interactables_root: Node2D = %Interactables
@onready var world_hud: CanvasLayer = %CanvasLayer_UI

const SOURCE_ID: int = 0
const TILE_FLOOR := Vector2i(0, 0)
const TILE_WALL := Vector2i(1, 0)
const TILE_BED := Vector2i(2, 0)
const TILE_TRASH := Vector2i(3, 0)
const TILE_DOOR := Vector2i(4, 0)

const MARKER_COLORS: Dictionary = {
	"travel": Color(0.95, 0.75, 0.2, 0.9),
	"action": Color(0.3, 0.85, 0.95, 0.9),
	"escape": Color(0.95, 0.35, 0.35, 0.9),
}

var _current_interactable: Area2D = null
var _interactable_nodes: Array[Area2D] = []


func _ready() -> void:
	if GameManager.current_location != "intro":
		location_id = GameManager.current_location
	_setup_map_frame()
	_build_placeholder_map()
	_register_interactables()
	_connect_hud()
	_sync_location_state()
	GameManager.location_changed.connect(_on_location_changed)
	GameManager.inventory_changed.connect(_on_inventory_changed)


func _setup_map_frame() -> void:
	var rect := MapConfig.bounds_rect()
	if background:
		background.texture = load("res://assets/maps/map_background_placeholder.png")
		background.centered = true
		background.position = rect.get_center()
	if map_bounds and map_bounds.has_method("setup_bounds"):
		map_bounds.setup_bounds(rect)
	if player and player.has_method("setup_map_bounds"):
		player.setup_map_bounds(rect)
		player.global_position = MapConfig.get_spawn(location_id)


func _connect_hud() -> void:
	if world_hud and world_hud.has_method("setup_world"):
		world_hud.setup_world(self)
	if world_hud and world_hud.has_signal("interact_pressed"):
		world_hud.interact_pressed.connect(_on_hud_interact_pressed)
	if world_hud and world_hud.has_signal("quiz_choice_selected"):
		world_hud.quiz_choice_selected.connect(_on_quiz_choice_selected)


func _register_interactables() -> void:
	_interactable_nodes.clear()
	_scan_interactables(self)


func _scan_interactables(node: Node) -> void:
	if node is Area2D and node.has_method("interact"):
		var ia := node as Area2D
		if ia not in _interactable_nodes:
			_interactable_nodes.append(ia)
			if not ia.player_entered.is_connected(_on_interactable_entered):
				ia.player_entered.connect(_on_interactable_entered)
			if not ia.player_exited.is_connected(_on_interactable_exited):
				ia.player_exited.connect(_on_interactable_exited)
			if not ia.triggered.is_connected(_on_interactable_triggered):
				ia.triggered.connect(_on_interactable_triggered)
	for child in node.get_children():
		_scan_interactables(child)


func _clear_interactable_markers() -> void:
	# 不可在信號回調中 free()（物件仍被鎖定），改用 queue_free
	for child in interactables_root.get_children():
		interactables_root.remove_child(child)
		child.queue_free()


func _sync_location_state() -> void:
	_update_interactable_visibility()
	if player:
		player.set_process(GameManager.current_location != "intro")
		player.visible = GameManager.current_location != "intro"
		if GameManager.current_location != "intro":
			player.global_position = MapConfig.get_spawn(location_id)
	if world_hud and world_hud.has_method("show_intro"):
		world_hud.show_intro(GameManager.current_location == "intro")
	if world_hud and world_hud.has_method("refresh_location_ui"):
		world_hud.refresh_location_ui()


func _build_placeholder_map() -> void:
	_ensure_tileset()
	tile_ground.clear()
	tile_objects.clear()
	var ht := MapConfig.MAP_TILES
	for x in range(-ht.x / 2, ht.x / 2 + 1):
		for y in range(-ht.y / 2, ht.y / 2 + 1):
			tile_ground.set_cell(Vector2i(x, y), SOURCE_ID, TILE_FLOOR)
	_place_location_props()


func _place_location_props() -> void:
	# 室內牆壁（比地圖邊界再縮一圈）
	_paint_room(Vector2i(-6, -4), Vector2i(6, 4))
	for data in MapConfig.get_markers(location_id):
		if data.get("conditional", "") == "escape_item" and not GameManager.has_escape_item():
			continue
		_spawn_marker(
			String(data["id"]),
			data["pos"],
			String(data["name"]),
			String(data["prompt"])
		)


func _paint_room(min_cell: Vector2i, max_cell: Vector2i) -> void:
	for x in range(min_cell.x, max_cell.x + 1):
		tile_objects.set_cell(Vector2i(x, min_cell.y), SOURCE_ID, TILE_WALL)
		tile_objects.set_cell(Vector2i(x, max_cell.y), SOURCE_ID, TILE_WALL)
	for y in range(min_cell.y, max_cell.y + 1):
		tile_objects.set_cell(Vector2i(min_cell.x, y), SOURCE_ID, TILE_WALL)
		tile_objects.set_cell(Vector2i(max_cell.x, y), SOURCE_ID, TILE_WALL)
	if location_id == "dormitory":
		tile_objects.set_cell(Vector2i(-2, 2), SOURCE_ID, TILE_BED)
		tile_objects.set_cell(Vector2i(2, 2), SOURCE_ID, TILE_BED)
	if location_id == "public_toilet":
		tile_objects.set_cell(Vector2i(3, 1), SOURCE_ID, TILE_TRASH)
	tile_objects.set_cell(Vector2i(0, min_cell.y), SOURCE_ID, TILE_DOOR)


func _spawn_marker(action_id: String, pos: Vector2, object_name: String, prompt: String) -> void:
	var marker := Area2D.new()
	marker.set_script(load("res://scripts/interaction/Interactable.gd"))
	marker.name = object_name
	marker.position = pos
	marker.action_id = action_id
	marker.prompt_text = prompt
	marker.collision_layer = 0
	marker.collision_mask = 1

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 56.0
	shape.shape = circle
	marker.add_child(shape)

	var visual := Node2D.new()
	visual.name = "Visual"
	visual.y_sort_enabled = false
	marker.add_child(visual)

	var marker_type := "action"
	if action_id.begins_with("travel"):
		marker_type = "travel"
	elif action_id in ["attempt_escape", "travel_dock"]:
		marker_type = "escape"
	var color: Color = MARKER_COLORS.get(marker_type, MARKER_COLORS["action"])

	# 地面光暈圓
	var glow := Polygon2D.new()
	var glow_pts: PackedVector2Array = []
	for i in range(16):
		var a := TAU * float(i) / 16.0
		glow_pts.append(Vector2(cos(a), sin(a)) * 22.0)
	glow.polygon = glow_pts
	glow.color = Color(color.r, color.g, color.b, 0.35)
	visual.add_child(glow)

	# 感嘆號圖標
	var icon := Label.new()
	icon.text = "！"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 28)
	icon.add_theme_color_override("font_color", color)
	icon.position = Vector2(-16, -52)
	icon.custom_minimum_size = Vector2(32, 32)
	visual.add_child(icon)

	# 常駐文字標籤（方便測試時找到）
	var name_label := Label.new()
	name_label.text = prompt
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	name_label.add_theme_constant_override("outline_size", 4)
	name_label.position = Vector2(-60, 8)
	name_label.custom_minimum_size = Vector2(120, 24)
	visual.add_child(name_label)

	# 箭頭指向標記點
	var arrow := Label.new()
	arrow.text = "▼"
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.add_theme_font_size_override("font_size", 20)
	arrow.add_theme_color_override("font_color", color)
	arrow.position = Vector2(-10, -30)
	visual.add_child(arrow)

	interactables_root.add_child(marker)


func _update_interactable_visibility() -> void:
	for ia in _interactable_nodes:
		var action_id: String = String(ia.get("action_id"))
		var should_enable := true
		if action_id == "travel_dock":
			should_enable = GameManager.has_escape_item()
		# 宿舍作為樞紐：所有 travel 出口預設可用（修復先前被 unlocked_locations 誤禁用的問題）
		if ia.has_method("set_enabled_state"):
			ia.set_enabled_state(should_enable)
		else:
			ia.set("enabled", should_enable)
		ia.visible = should_enable


func _on_interactable_entered(ia: Area2D) -> void:
	_current_interactable = ia
	if world_hud and world_hud.has_method("show_interact_prompt"):
		world_hud.show_interact_prompt(String(ia.get("prompt_icon")), String(ia.get("prompt_text")))


func _on_interactable_exited(ia: Area2D) -> void:
	if _current_interactable == ia:
		_current_interactable = null
		if world_hud and world_hud.has_method("hide_interact_prompt"):
			world_hud.hide_interact_prompt()


func _on_hud_interact_pressed() -> void:
	if _current_interactable and _current_interactable.has_method("interact"):
		_current_interactable.interact()


func _on_interactable_triggered(ia: Area2D) -> void:
	if GameManager.is_game_over or GameManager.is_game_won:
		return
	var action_id: String = String(ia.get("action_id"))
	var logs: Array[String] = GameActions.handle_action(action_id)
	_push_logs(logs)
	# 傳送類行動會觸發 location_changed → 延遲重載地圖，勿在此刷新已銷毀的標記
	if not action_id.begins_with("travel_"):
		call_deferred("_refresh_interact_prompt_after_action", ia)


func _on_quiz_choice_selected(index: int) -> void:
	var logs := GameActions.answer_work_quiz(index)
	_push_logs(logs)


func _on_location_changed(new_location: String) -> void:
	if new_location == location_id:
		_sync_location_state()
		return
	# 必須延遲：避免在 Interactable.triggered 回調中銷毀觸發者
	_current_interactable = null
	if world_hud and world_hud.has_method("hide_interact_prompt"):
		world_hud.hide_interact_prompt()
	call_deferred("_reload_world_map", new_location)


func _on_inventory_changed() -> void:
	if location_id == "dormitory" and GameManager.has_escape_item():
		var has_dock := false
		for ia in _interactable_nodes:
			if String(ia.get("action_id")) == "travel_dock":
				has_dock = true
				break
		if not has_dock:
			_spawn_marker("travel_dock", Vector2(0, 130), "鐵絲網缺口", "去碼頭")
			_register_interactables()
	_update_interactable_visibility()


func _refresh_interact_prompt_after_action(ia: Area2D) -> void:
	if ia == null or not is_instance_valid(ia):
		return
	if ia.get("player_inside"):
		_current_interactable = ia
		if world_hud and world_hud.has_method("show_interact_prompt"):
			world_hud.show_interact_prompt(String(ia.get("prompt_icon")), String(ia.get("prompt_text")))


func _reload_world_map(new_location: String) -> void:
	location_id = new_location
	tile_objects.clear()
	_clear_interactable_markers()
	_interactable_nodes.clear()
	_current_interactable = null
	_build_placeholder_map()
	_register_interactables()
	_sync_location_state()
	if world_hud and world_hud.has_method("hide_interact_prompt"):
		world_hud.hide_interact_prompt()


func _ensure_tileset() -> void:
	if tile_ground.tile_set != null:
		return
	var tile_set := TileSet.new()
	var atlas := TileSetAtlasSource.new()
	atlas.texture = load("res://assets/tiles/placeholder_atlas.png")
	atlas.texture_region_size = Vector2i(32, 32)
	for i in range(5):
		atlas.create_tile(Vector2i(i, 0))
	tile_set.add_source(atlas, SOURCE_ID)
	tile_ground.tile_set = tile_set
	tile_objects.tile_set = tile_set
	tile_ground.y_sort_enabled = false
	tile_objects.y_sort_enabled = true


func _push_logs(lines: Array[String]) -> void:
	if world_hud and world_hud.has_method("add_logs"):
		world_hud.add_logs(lines)
