extends Control
## 主遊戲界面控制器
## 負責：狀態欄刷新、動態行動按鈕、劇情流程、日誌輸出

# ── 節點引用（與 MainGame.tscn 對應） ───────────────────────────────────────
@onready var hp_bar: ProgressBar = %HPBar
@onready var hunger_bar: ProgressBar = %HungerBar
@onready var sanity_bar: ProgressBar = %SanityBar
@onready var money_label: Label = %MoneyLabel
@onready var boss_favor_label: Label = %BossFavorLabel
@onready var scene_description: RichTextLabel = %SceneDescription
@onready var action_container: VBoxContainer = %ActionContainer
@onready var log_label: RichTextLabel = %LogLabel

# ── 詐騙上班隨機題庫 ─────────────────────────────────────────────────────────
const SCAM_QUIZZES: Array[Dictionary] = [
	{
		"question": "客戶發現你是騙子，你該怎麼做？",
		"choices": ["A. 動之以情", "B. 威逼利誘", "C. 直接掛斷"],
		"correct": 0,
		"correct_log": "你聲淚俱下地訴說「家人生病」，客戶心軟轉帳了。",
		"wrong_log": "老闆叫人把你拖進水牢，你的手指少了一截……",
	},
	{
		"question": "目標要求視訊確認身份，你該？",
		"choices": ["A. 找同事假扮警察", "B. 坦白實情", "C. 發預錄影片"],
		"correct": 2,
		"correct_log": "預錄影片蒙混過關，今日業績達標。",
		"wrong_log": "你被帶去「手術室」，醒來時渾身疼痛……",
	},
	{
		"question": "客戶說要報警，你第一反應是？",
		"choices": ["A. 恐嚇對方家人", "B. 假裝客服回電", "C. 立刻刪除聊天記錄"],
		"correct": 1,
		"correct_log": "假客服成功安撫客戶，老闆對你點了點頭。",
		"wrong_log": "操作太拙劣，你被切了一刀作為警告。",
	},
]

var _current_quiz: Dictionary = {}
var _waiting_quiz_answer: bool = false


func _ready() -> void:
	_connect_signals()
	_refresh_all_ui()
	_rebuild_actions()
	add_log("遊戲開始。你醒來時發現自己身處異國園區……")


func _connect_signals() -> void:
	GameManager.stat_changed.connect(_on_stat_changed)
	GameManager.player_died.connect(_on_player_died)
	GameManager.player_escaped.connect(_on_player_escaped)
	GameManager.location_changed.connect(_on_location_changed)
	GameManager.inventory_changed.connect(_on_inventory_changed)


# ── UI 刷新 ─────────────────────────────────────────────────────────────────

func _refresh_all_ui() -> void:
	_update_stat_bars()
	_update_money_label()
	_update_boss_favor_label()
	_update_scene_description()


func _update_stat_bars() -> void:
	hp_bar.value = GameManager.hp
	hunger_bar.value = GameManager.hunger
	sanity_bar.value = GameManager.moral_value


func _update_money_label() -> void:
	money_label.text = "金錢：$%.0f" % GameManager.money


func _update_boss_favor_label() -> void:
	var show_boss: bool = GameManager.near_boss or GameManager.current_location == "scam_office"
	boss_favor_label.visible = show_boss
	if show_boss:
		boss_favor_label.text = "老闆好感：%.0f" % GameManager.boss_favor


func _update_scene_description() -> void:
	var text: String = GameManager.get_location_description()
	if GameManager.current_job != "":
		text += "\n\n[職業] %s" % GameManager.get_job_display_name()
	if GameManager.scammed_reason != "":
		text += "\n[來因] %s" % GameManager.scammed_reason
	scene_description.text = text


func add_log(message: String) -> void:
	var timestamp: String = "[Day ?] "
	log_label.append_text(timestamp + message + "\n")
	# 自動滾動到底部
	await get_tree().process_frame
	log_label.scroll_to_line(log_label.get_line_count())


# ── 動態行動按鈕 ─────────────────────────────────────────────────────────────

func _clear_actions() -> void:
	for child in action_container.get_children():
		child.queue_free()
	_waiting_quiz_answer = false


func _add_action_button(label_text: String, callback: Callable) -> void:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 56)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(callback)
	action_container.add_child(btn)


func _rebuild_actions() -> void:
	_clear_actions()

	if GameManager.is_game_over or GameManager.is_game_won:
		_add_action_button("重新開始", _on_restart_pressed)
		return

	match GameManager.current_location:
		"intro":
			_build_intro_actions()
		"dormitory":
			_build_dormitory_actions()
		"cafeteria":
			_build_cafeteria_actions()
		"public_toilet":
			_build_toilet_actions()
		"scam_office":
			_build_office_actions()
		"dock":
			_build_dock_actions()
		_:
			_add_action_button("返回宿舍區", _travel_to_dormitory)


func _build_intro_actions() -> void:
	_add_action_button("高薪海外工作", func(): _on_intro_chosen("高薪海外工作"))
	_add_action_button("平價旅行團", func(): _on_intro_chosen("平價旅行團"))
	_add_action_button("街頭被拐", func(): _on_intro_chosen("街頭被拐"))


func _build_dormitory_actions() -> void:
	_add_action_button("去食堂（需金錢 $5）", _on_go_cafeteria)
	_add_action_button("去公共廁所（翻垃圾桶）", _on_go_toilet)
	_add_action_button("去詐騙辦公區（上班）", _on_go_office)
	if GameManager.has_escape_item():
		_add_action_button("偷偷前往碼頭", _on_go_dock)


func _build_cafeteria_actions() -> void:
	_add_action_button("吃飯（-$5，+飢餓）", _on_eat_meal)
	_add_action_button("返回宿舍區", _travel_to_dormitory)


func _build_toilet_actions() -> void:
	_add_action_button("翻垃圾桶（尋找逃出道具）", _on_search_trash)
	_add_action_button("返回宿舍區", _travel_to_dormitory)


func _build_office_actions() -> void:
	if _waiting_quiz_answer:
		for i in _current_quiz["choices"].size():
			var idx: int = i
			_add_action_button(_current_quiz["choices"][i], func(): _on_quiz_answer(idx))
	else:
		_add_action_button("開始上班（觸發工作事件）", _on_start_work)
		_add_action_button("返回宿舍區", _travel_to_dormitory)


func _build_dock_actions() -> void:
	_add_action_button("嘗試碼頭逃生", _on_attempt_escape)
	_add_action_button("放棄，返回宿舍區", _travel_to_dormitory)


# ── 流程：開局選擇 ───────────────────────────────────────────────────────────

func _on_intro_chosen(reason: String) -> void:
	GameManager.set_scammed_reason(reason)
	add_log("你選擇了：%s" % reason)
	add_log("你被分配為：%s" % GameManager.get_job_display_name())

	var msg: String = SceneManager.travel_blindfolded("dormitory")
	add_log(msg)
	add_log("鐵門在身後鎖上，你開始了園區生活……")

	_refresh_all_ui()
	_rebuild_actions()


# ── 流程：地點移動 ───────────────────────────────────────────────────────────

func _travel_to_dormitory() -> void:
	var msg: String = SceneManager.travel_blindfolded("dormitory")
	add_log(msg)
	_refresh_all_ui()
	_rebuild_actions()


func _on_go_cafeteria() -> void:
	var msg: String = SceneManager.travel_blindfolded("cafeteria")
	add_log(msg)
	_refresh_all_ui()
	_rebuild_actions()


func _on_go_toilet() -> void:
	var msg: String = SceneManager.travel_blindfolded("public_toilet")
	add_log(msg)
	_refresh_all_ui()
	_rebuild_actions()


func _on_go_office() -> void:
	var msg: String = SceneManager.travel_blindfolded("scam_office")
	add_log(msg)
	add_log("老闆冷冷地看了你一眼：「今天做不完業績，有你好看。」")
	_refresh_all_ui()
	_rebuild_actions()


func _on_go_dock() -> void:
	var msg: String = SceneManager.travel_blindfolded("dock")
	add_log(msg)
	add_log("你趁夜色溜向碼頭，心跳如鼓……")
	_refresh_all_ui()
	_rebuild_actions()


# ── 流程：食堂 ───────────────────────────────────────────────────────────────

func _on_eat_meal() -> void:
	if GameManager.money < 5.0:
		add_log("金錢不足，買不了飯。")
		return
	GameManager.change_stat("money", -5.0)
	GameManager.change_stat("hunger", 25.0)
	add_log("你吃了一頓寡淡的飯，飢餓感稍減。")
	_refresh_all_ui()


# ── 流程：詐騙上班（多選題） ─────────────────────────────────────────────────

func _on_start_work() -> void:
	_current_quiz = SCAM_QUIZZES[randi() % SCAM_QUIZZES.size()]
	_waiting_quiz_answer = true
	add_log("── 工作事件 ──")
	add_log(_current_quiz["question"])
	_rebuild_actions()


func _on_quiz_answer(choice_index: int) -> void:
	_waiting_quiz_answer = false
	var correct: int = _current_quiz["correct"]

	if choice_index == correct:
		GameManager.change_stat("boss_favor", 8.0)
		GameManager.change_stat("money", 15.0)
		GameManager.change_stat("moral_value", -3.0)
		add_log(_current_quiz["correct_log"])
		add_log("老闆好感 +8，金錢 +$15")
	else:
		GameManager.change_stat("hp", -35.0)
		GameManager.change_stat("boss_favor", -5.0)
		add_log(_current_quiz["wrong_log"])
		add_log("HP -35，老闆好感 -5")

	_refresh_all_ui()
	_rebuild_actions()


# ── 流程：翻垃圾桶 / 逃脫 ─────────────────────────────────────────────────────

func _on_search_trash() -> void:
	var roll: float = randf()
	if roll < 0.35:
		GameManager.add_item("碎玻璃")
		add_log("你在垃圾深處摸到一片锋利的碎玻璃！已收入背包。")
	elif roll < 0.55:
		GameManager.add_item("船票")
		add_log("你找到一張沾滿污漬的船票！也許能用在碼頭……")
		GameManager.unlock_location("dock")
		add_log("你記下了通往碼頭的路線。")
	elif roll < 0.75:
		GameManager.change_stat("hp", -10.0)
		add_log("垃圾桶裡有老鼠和碎玻璃，你被劃傷了。HP -10")
	else:
		add_log("翻遍了垃圾桶，只找到發臭的紙巾，一無所獲。")

	_refresh_all_ui()
	_rebuild_actions()


func _on_attempt_escape() -> void:
	var has_item: bool = GameManager.has_escape_item()
	var low_suspicion: bool = GameManager.boss_favor > 30.0

	if has_item and low_suspicion:
		add_log("你趁保安換班，用%s衝向小船……" % _get_escape_item_name())
		add_log("船離岸了。你自由了。")
		GameManager.trigger_escape_success()
		_rebuild_actions()
		return

	# 失敗分支
	if not has_item:
		add_log("你空手來到碼頭，無法突破封鎖。")
	elif not low_suspicion:
		add_log("老闆早就注意到你的異常，保安早有準備。")

	var brutal_roll: int = randi() % 2
	if brutal_roll == 0:
		GameManager.trigger_game_over("你被保安抓到，送進了焚化爐……")
	else:
		GameManager.trigger_game_over("你被拖進器官手術室，再也沒有醒來……")


func _get_escape_item_name() -> String:
	if GameManager.has_item("船票"):
		return "船票"
	if GameManager.has_item("碎玻璃"):
		return "碎玻璃"
	return "道具"


# ── 信號回調 ─────────────────────────────────────────────────────────────────

func _on_stat_changed(_stat_name: String, _new_value: float, _old_value: float) -> void:
	_update_stat_bars()
	_update_money_label()
	_update_boss_favor_label()


func _on_location_changed(_location_id: String) -> void:
	_update_scene_description()
	_update_boss_favor_label()


func _on_inventory_changed() -> void:
	if GameManager.has_escape_item() and GameManager.current_location == "dormitory":
		_rebuild_actions()


func _on_player_died(reason: String) -> void:
	add_log("══ GAME OVER ══")
	add_log(reason)
	scene_description.text = "[遊戲結束]\n\n" + reason
	_rebuild_actions()


func _on_player_escaped() -> void:
	add_log("══ 通關成功 ══")
	add_log("你逃出園區，發誓：我再都唔會比人呃！")
	scene_description.text = (
		"[通關]\n\n"
		+ "小船駛向黎明。\n"
		+ "你活下來了，也永遠記住了這段黑暗。"
	)
	_rebuild_actions()


func _on_restart_pressed() -> void:
	GameManager.reset_game()
	log_label.text = ""
	_refresh_all_ui()
	_rebuild_actions()
	add_log("新的一局開始。")
