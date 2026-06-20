extends Node
## 共用遊戲行為層（不修改 GameManager，只調用其 API）
## 純 UI 版 MainGame 與 2.5D World 共用同一套劇情結果。

signal log_requested(message: String)
signal quiz_started(question: String, choices: PackedStringArray)
signal game_flow_changed()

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
var waiting_quiz_answer: bool = false


func travel(location_id: String) -> String:
	return SceneManager.travel_blindfolded(location_id)


func choose_intro(reason: String) -> Array[String]:
	GameManager.set_scammed_reason(reason)
	var logs: Array[String] = [
		"你選擇了：%s" % reason,
		"你被分配為：%s" % GameManager.get_job_display_name(),
	]
	var msg := travel("dormitory")
	logs.append(msg)
	logs.append("鐵門在身後鎖上，你開始了園區生活……")
	game_flow_changed.emit()
	return logs


func eat_meal() -> String:
	if GameManager.money < 5.0:
		return "金錢不足，買不了飯。"
	GameManager.change_stat("money", -5.0)
	GameManager.change_stat("hunger", 25.0)
	return "你吃了一頓寡淡的飯，飢餓感稍減。"


func start_work_quiz() -> Dictionary:
	_current_quiz = SCAM_QUIZZES[randi() % SCAM_QUIZZES.size()]
	waiting_quiz_answer = true
	var choices := PackedStringArray()
	for c in _current_quiz["choices"]:
		choices.append(c)
	quiz_started.emit(_current_quiz["question"], choices)
	game_flow_changed.emit()
	return _current_quiz


func answer_work_quiz(choice_index: int) -> Array[String]:
	waiting_quiz_answer = false
	var logs: Array[String] = []
	var correct: int = _current_quiz["correct"]
	if choice_index == correct:
		GameManager.change_stat("boss_favor", 8.0)
		GameManager.change_stat("money", 15.0)
		GameManager.change_stat("moral_value", -3.0)
		logs.append(_current_quiz["correct_log"])
		logs.append("老闆好感 +8，金錢 +$15")
	else:
		GameManager.change_stat("hp", -35.0)
		GameManager.change_stat("boss_favor", -5.0)
		logs.append(_current_quiz["wrong_log"])
		logs.append("HP -35，老闆好感 -5")
	game_flow_changed.emit()
	return logs


func search_trash() -> Array[String]:
	if GameManager.is_game_over or GameManager.is_game_won:
		return ["遊戲已結束。"]
	var logs: Array[String] = []
	var roll: float = randf()
	if roll < 0.35:
		GameManager.add_item("碎玻璃")
		GameManager.unlock_location("dock")
		logs.append("你在垃圾深處摸到一片锋利的碎玻璃！已收入背包。")
	elif roll < 0.55:
		GameManager.add_item("船票")
		GameManager.unlock_location("dock")
		logs.append("你找到一張沾滿污漬的船票！也許能用在碼頭……")
		logs.append("你記下了通往碼頭的路線。")
	elif roll < 0.75:
		GameManager.change_stat("hp", -10.0)
		logs.append("垃圾桶裡有老鼠和碎玻璃，你被劃傷了。HP -10")
		if GameManager.is_game_over:
			logs.append("══ GAME OVER ══")
			return logs
	else:
		logs.append("翻遍了垃圾桶，只找到發臭的紙巾，一無所獲。")
	GameManager.change_stat("moral_value", -5.0)
	logs.append("理智 -5")
	if GameManager.is_game_over:
		logs.append("══ GAME OVER ══")
		return logs
	if GameManager.has_escape_item():
		logs.append("【下一步】左下移動，點擊「回宿舍」標記。")
		logs.append("回宿舍後找下方「鐵絲網缺口」去碼頭（需老闆好感>30，先去辦公區上班）。")
	else:
		logs.append("【提示】可再翻一次，或左下「回宿舍」。")
	game_flow_changed.emit()
	return logs


func attempt_escape() -> Array[String]:
	var logs: Array[String] = []
	var has_item: bool = GameManager.has_escape_item()
	var low_suspicion: bool = GameManager.boss_favor > 30.0
	if has_item and low_suspicion:
		logs.append("你趁保安換班，用%s衝向小船……" % _escape_item_name())
		logs.append("船離岸了。你自由了。")
		GameManager.trigger_escape_success()
		game_flow_changed.emit()
		return logs
	if not has_item:
		logs.append("你空手來到碼頭，無法突破封鎖。")
	elif not low_suspicion:
		logs.append("老闆早就注意到你的異常，保安早有準備。")
	if randi() % 2 == 0:
		GameManager.trigger_game_over("你被保安抓到，送進了焚化爐……")
	else:
		GameManager.trigger_game_over("你被拖進器官手術室，再也沒有醒來……")
	game_flow_changed.emit()
	return logs


func handle_action(action_id: String) -> Array[String]:
	match action_id:
		"intro_high_salary":
			return choose_intro("高薪海外工作")
		"intro_cheap_tour":
			return choose_intro("平價旅行團")
		"intro_kidnap":
			return choose_intro("街頭被拐")
		"travel_cafeteria":
			return [travel("cafeteria")]
		"travel_toilet":
			return [travel("public_toilet")]
		"travel_office":
			var logs: Array[String] = [travel("scam_office")]
			logs.append("老闆冷冷地看了你一眼：「今天做不完業績，有你好看。」")
			return logs
		"travel_dock":
			return [travel("dock"), "你趁夜色溜向碼頭，心跳如鼓……"]
		"travel_dormitory":
			return [travel("dormitory")]
		"eat_meal":
			return [eat_meal()]
		"search_trash":
			return search_trash()
		"start_work":
			start_work_quiz()
			return ["── 工作事件 ──", _current_quiz.get("question", "")]
		"attempt_escape":
			return attempt_escape()
		"talk_guard":
			return ["保安瞪了你一眼：「少廢話，回去干活！」"]
		"talk_victim":
			return ["受害者低声说：「别信他们……厕所那边或许有路……」"]
		_:
			return ["（尚未實作的互動：%s）" % action_id]


func _escape_item_name() -> String:
	if GameManager.has_item("船票"):
		return "船票"
	if GameManager.has_item("碎玻璃"):
		return "碎玻璃"
	return "道具"
