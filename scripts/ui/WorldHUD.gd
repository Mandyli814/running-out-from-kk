extends CanvasLayer
## 2.5D 世界 HUD：狀態欄、虛擬搖桿、互動按鈕、日誌、開局與答題面板。

signal interact_pressed
signal quiz_choice_selected(index: int)

@onready var hp_bar: ProgressBar = %HPBar
@onready var hunger_bar: ProgressBar = %HungerBar
@onready var sanity_bar: ProgressBar = %SanityBar
@onready var money_label: Label = %MoneyLabel
@onready var boss_favor_label: Label = %BossFavorLabel
@onready var location_label: Label = %LocationLabel
@onready var log_label: RichTextLabel = %LogLabel
@onready var joystick: Control = %Joystick
@onready var interact_button: Button = %InteractButton
@onready var interact_icon: Label = %InteractIcon
@onready var intro_panel: PanelContainer = %IntroPanel
@onready var quiz_panel: PanelContainer = %QuizPanel
@onready var quiz_question: Label = %QuizQuestion
@onready var quiz_choices: VBoxContainer = %QuizChoices
@onready var end_panel: PanelContainer = %EndPanel
@onready var end_message: Label = %EndMessage

var _world: Node = null


func _ready() -> void:
	interact_button.visible = false
	quiz_panel.visible = false
	end_panel.visible = false
	joystick.output_changed.connect(_on_joystick_output_changed)
	interact_button.pressed.connect(func(): interact_pressed.emit())
	GameManager.stat_changed.connect(_on_stat_changed)
	GameManager.location_changed.connect(_on_location_changed)
	GameManager.player_died.connect(_on_player_died)
	GameManager.player_escaped.connect(_on_player_escaped)
	GameActions.quiz_started.connect(_on_quiz_started)
	_refresh_stats()
	refresh_location_ui()


func setup_world(world: Node) -> void:
	_world = world
	var player: Node = _world.get_node_or_null("YSortEntities/Player")
	if player and player.has_method("set_input_vector"):
		if not joystick.output_changed.is_connected(player.set_input_vector):
			joystick.output_changed.connect(player.set_input_vector)
	add_log("移動：左下搖桿（桌面可用 WASD）。靠近「！標記」後點擊下方互動鈕。")
	add_log("宿舍出口：上方=辦公區，右=食堂，左=廁所。")


func show_intro(visible_state: bool) -> void:
	intro_panel.visible = visible_state
	if visible_state:
		interact_button.visible = false


func show_interact_prompt(icon_text: String, prompt: String) -> void:
	interact_icon.text = icon_text
	interact_button.text = prompt
	interact_button.visible = true


func hide_interact_prompt() -> void:
	interact_button.visible = false


func refresh_location_ui() -> void:
	var desc: String = GameManager.get_location_description()
	location_label.text = desc.split("\n")[0]
	_update_boss_favor_label()


func add_log(message: String) -> void:
	log_label.append_text("[Day ?] " + message + "\n")
	call_deferred("_scroll_log")


func add_logs(lines: Array[String]) -> void:
	for line in lines:
		add_log(line)


func _scroll_log() -> void:
	log_label.scroll_to_line(log_label.get_line_count())


func _refresh_stats() -> void:
	hp_bar.value = GameManager.hp
	hunger_bar.value = GameManager.hunger
	sanity_bar.value = GameManager.moral_value
	money_label.text = "金錢：$%.0f" % GameManager.money
	_update_boss_favor_label()


func _update_boss_favor_label() -> void:
	var show_boss := GameManager.near_boss or GameManager.current_location == "scam_office"
	boss_favor_label.visible = show_boss
	if show_boss:
		boss_favor_label.text = "老闆好感：%.0f" % GameManager.boss_favor


func _on_joystick_output_changed(output: Vector2) -> void:
	# 備用：若 setup_world 尚未完成，仍嘗試把向量傳給玩家
	if _world == null:
		return
	var player: Node = _world.get_node_or_null("YSortEntities/Player")
	if player and player.has_method("set_input_vector"):
		player.set_input_vector(output)


func _on_stat_changed(_n: String, _nv: float, _ov: float) -> void:
	_refresh_stats()


func _on_location_changed(_id: String) -> void:
	refresh_location_ui()


func _on_player_died(reason: String) -> void:
	add_log("══ GAME OVER ══")
	add_log(reason)
	quiz_panel.visible = false
	_show_end_panel(reason, false)


func _on_player_escaped() -> void:
	add_log("══ 通關成功 ══")
	add_log("你逃出園區，發誓：我再都唔會比人呃！")
	quiz_panel.visible = false
	_show_end_panel("你成功逃離園區！", true)


func _show_end_panel(message: String, is_win: bool) -> void:
	end_message.text = message
	end_panel.visible = true
	intro_panel.visible = false
	interact_button.visible = false


func _on_restart_pressed() -> void:
	GameManager.reset_game()
	log_label.text = ""
	end_panel.visible = false
	quiz_panel.visible = false
	_refresh_stats()
	if _world and _world.has_method("_reload_world_map"):
		_world.call_deferred("_reload_world_map", "intro")
	add_log("新的一局開始。請選擇來因。")


func _on_quiz_started(question: String, choices: PackedStringArray) -> void:
	quiz_panel.visible = true
	quiz_question.text = question
	for child in quiz_choices.get_children():
		child.queue_free()
	for i in choices.size():
		var idx := i
		var btn := Button.new()
		btn.text = choices[i]
		btn.custom_minimum_size = Vector2(0, 48)
		btn.pressed.connect(func(): _on_quiz_button(idx))
		quiz_choices.add_child(btn)


func _on_quiz_button(index: int) -> void:
	quiz_panel.visible = false
	quiz_choice_selected.emit(index)


func _on_intro_high_salary() -> void:
	_run_intro("intro_high_salary")


func _on_intro_cheap_tour() -> void:
	_run_intro("intro_cheap_tour")


func _on_intro_kidnap() -> void:
	_run_intro("intro_kidnap")


func _run_intro(action_id: String) -> void:
	var logs := GameActions.handle_action(action_id)
	add_logs(logs)
	intro_panel.visible = false
	if _world and _world.has_method("_reload_world_map"):
		_world.call_deferred("_reload_world_map", "dormitory")
