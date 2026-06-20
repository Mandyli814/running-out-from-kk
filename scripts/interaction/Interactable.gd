extends Area2D
class_name Interactable
## 可互動物體 / NPC 觸發器
## 玩家進入範圍時通知 World 顯示「互動」按鈕；離開時隱藏。

signal player_entered(interactable: Interactable)
signal player_exited(interactable: Interactable)
signal triggered(interactable: Interactable)

## 互動動作 ID（由 World.gd 路由到 GameActions）
@export var action_id: String = ""
## 互動按鈕上顯示的提示（例如「翻垃圾桶」）
@export var prompt_text: String = "互動"
## 互動圖標文字（手機端常用「！」）
@export var prompt_icon: String = "！"
## 是否啟用（可用於劇情解鎖後才開放）
@export var enabled: bool = true

var player_inside: bool = false

@onready var _visual: Node2D = get_node_or_null("Visual")


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	monitorable = false
	collision_layer = 0
	collision_mask = 1  # Player 預設在第 1 層
	_apply_enabled_state()


func set_enabled_state(value: bool) -> void:
	enabled = value
	_apply_enabled_state()


func _apply_enabled_state() -> void:
	monitoring = enabled
	if _visual:
		_visual.visible = enabled
	if not enabled and player_inside:
		player_inside = false
		player_exited.emit(self)


func _on_body_entered(body: Node2D) -> void:
	if not enabled:
		return
	if not body.is_in_group("player"):
		return
	player_inside = true
	player_entered.emit(self)


func _on_body_exited(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	player_inside = false
	player_exited.emit(self)


## 由 UI 互動按鈕或玩家腳本呼叫
func interact() -> void:
	if not enabled or GameManager.is_game_over or GameManager.is_game_won:
		return
	triggered.emit(self)
