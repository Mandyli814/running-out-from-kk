extends CharacterBody2D
## 簡易 NPC：靜態站立，預留巡邏擴展。

@export var npc_name: String = "NPC"
@export var dialogue_action_id: String = "talk_victim"

@onready var sprite: Sprite2D = %Sprite2D
@onready var interactable: Area2D = %Interactable


func _ready() -> void:
	if sprite and sprite.texture:
		sprite.offset.y = -sprite.texture.get_height() * 0.5 + 2.0
	if interactable:
		interactable.action_id = dialogue_action_id
	var name_label: Label = get_node_or_null("NameLabel")
	if name_label:
		name_label.text = npc_name
