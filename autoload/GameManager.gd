extends Node
## 全域遊戲數據單例（Autoload）
## 所有玩家屬性、地圖狀態、職業、劇情變量集中於此。
## 未來 2.5D 像素角色只需讀取本單例即可同步狀態。

# ── 信號：供 UI 監聽數值變化 ──────────────────────────────────────────────
signal stat_changed(stat_name: String, new_value: float, old_value: float)
signal player_died(reason: String)
signal player_escaped()
signal location_changed(location_id: String)
signal inventory_changed()

# ── 玩家基礎屬性 ────────────────────────────────────────────────────────────
var hp: float = 100.0
var hunger: float = 80.0
var moral_value: float = 70.0  ## 道德值（UI 狀態欄顯示為「理智」）
var money: float = 0.0

# ── 園區 / 世界狀態 ─────────────────────────────────────────────────────────
var current_location: String = "intro"
var current_job: String = ""  ## scam | adult | casino

# ── 隱藏屬性 ─────────────────────────────────────────────────────────────────
var boss_favor: float = 10.0
var near_boss: bool = false  ## 靠近老闆時 UI 才顯示好感度

# ── 劇情定量 ─────────────────────────────────────────────────────────────────
var scammed_reason: String = ""
var unlocked_locations: Array[String] = []
var inventory: Array[String] = []
var is_game_over: bool = false
var is_game_won: bool = false
var has_chosen_intro: bool = false

# ── 數值上下限 ───────────────────────────────────────────────────────────────
const STAT_LIMITS: Dictionary = {
	"hp": {"min": 0.0, "max": 100.0},
	"hunger": {"min": 0.0, "max": 100.0},
	"moral_value": {"min": 0.0, "max": 100.0},
	"money": {"min": 0.0, "max": 99999.0},
	"boss_favor": {"min": 0.0, "max": 100.0},
}

# ── 地點描述文案（純文字，未來由 SceneManager 接入 2.5D 地圖） ─────────────
const LOCATION_DESCRIPTIONS: Dictionary = {
	"intro": "選擇你來到這裡的原因……",
	"dormitory": (
		"[宿舍區]\n"
		+ "狹窄的鐵架床擠了十二個人，空氣混濁。\n"
		+ "牆上貼著「不准私自離開」的警告，窗外是鐵絲網。"
	),
	"cafeteria": (
		"[食堂]\n"
		+ "長桌擺著稀飯和發霉的鹹菜，打飯窗口排著長隊。\n"
		+ "守衛盯著每一個人，不允許帶食物回宿舍。"
	),
	"public_toilet": (
		"[公共廁所]\n"
		+ "沒有監控，角落堆著發臭的垃圾桶。\n"
		+ "據說有人曾在這裡找到逃生的線索……"
	),
	"scam_office": (
		"[詐騙辦公區]\n"
		+ "密密麻麻的電腦螢幕，電話鈴聲不斷。\n"
		+ "老闆在走道上來回踱步，眼神像刀子一樣。"
	),
	"dock": (
		"[碼頭]\n"
		+ "夜色籠罩的河岸，遠處有微弱的船燈。\n"
		+ "保安在巡邏，這是你唯一的機會。"
	),
}

# ── 被騙原因對應的職業權重池 ─────────────────────────────────────────────────
const REASON_JOB_POOL: Dictionary = {
	"高薪海外工作": ["scam", "scam", "casino"],
	"平價旅行團": ["casino", "adult", "scam"],
	"街頭被拐": ["adult", "adult", "scam"],
}

const JOB_NAMES: Dictionary = {
	"scam": "詐騙話務員",
	"adult": "色色直播員",
	"casino": "賭場荷官",
}


func _ready() -> void:
	reset_game()


## 重置整局遊戲數據（新開局）
func reset_game() -> void:
	hp = 100.0
	hunger = 80.0
	moral_value = 70.0
	money = 0.0
	current_location = "intro"
	current_job = ""
	boss_favor = 10.0
	near_boss = false
	scammed_reason = ""
	unlocked_locations = []
	inventory.clear()
	is_game_over = false
	is_game_won = false
	has_chosen_intro = false


## 統一數值增減入口，並處理死亡 / 崩潰判定
func change_stat(stat_name: String, value: float) -> void:
	if is_game_over or is_game_won:
		return

	var old_value: float = _get_stat(stat_name)
	var new_value: float = old_value + value

	if STAT_LIMITS.has(stat_name):
		var limits: Dictionary = STAT_LIMITS[stat_name]
		new_value = clampf(new_value, limits["min"], limits["max"])

	_set_stat(stat_name, new_value)
	stat_changed.emit(stat_name, new_value, old_value)

	# 飢餓過低持續扣血
	if stat_name == "hunger" and hunger <= 0.0:
		change_stat("hp", -5.0)

	_check_death_conditions()


func _get_stat(stat_name: String) -> float:
	match stat_name:
		"hp": return hp
		"hunger": return hunger
		"moral_value": return moral_value
		"money": return money
		"boss_favor": return boss_favor
		_: return 0.0


func _set_stat(stat_name: String, value: float) -> void:
	match stat_name:
		"hp": hp = value
		"hunger": hunger = value
		"moral_value": moral_value = value
		"money": money = value
		"boss_favor": boss_favor = value


## 死亡與崩潰判定
func _check_death_conditions() -> void:
	if hp <= 0.0:
		trigger_game_over("你的生命走到了盡頭……")
		return
	if moral_value <= 0.0:
		trigger_game_over("你的理智徹底崩潰，再也無法逃離這裡……")


func trigger_game_over(reason: String) -> void:
	if is_game_over:
		return
	is_game_over = true
	player_died.emit(reason)


func trigger_escape_success() -> void:
	if is_game_won:
		return
	is_game_won = true
	player_escaped.emit()


## 設定被騙原因並隨機分配職業
func set_scammed_reason(reason: String) -> void:
	scammed_reason = reason
	var pool: Array = REASON_JOB_POOL.get(reason, ["scam", "adult", "casino"])
	current_job = pool[randi() % pool.size()]
	has_chosen_intro = true
	unlock_location("dormitory")


func unlock_location(location_id: String) -> void:
	if location_id not in unlocked_locations:
		unlocked_locations.append(location_id)


func travel_to(location_id: String) -> void:
	if location_id not in unlocked_locations and location_id != "intro":
		unlock_location(location_id)
	current_location = location_id
	near_boss = location_id == "scam_office"
	location_changed.emit(location_id)


func get_location_description() -> String:
	return LOCATION_DESCRIPTIONS.get(current_location, "未知區域")


func get_job_display_name() -> String:
	return JOB_NAMES.get(current_job, "未分配")


func add_item(item_name: String) -> void:
	if item_name not in inventory:
		inventory.append(item_name)
		inventory_changed.emit()


func has_item(item_name: String) -> bool:
	return item_name in inventory


func has_escape_item() -> bool:
	return has_item("碎玻璃") or has_item("船票")
