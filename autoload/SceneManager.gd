extends Node
## 場景切換器（預留接口）
## MVP 階段僅輸出文字描述；未來在此接入 2.5D 像素地圖場景。

signal scene_transition_started(from_id: String, to_id: String, message: String)
signal scene_transition_finished(location_id: String)

const LOCATION_DISPLAY_NAMES: Dictionary = {
	"intro": "入口",
	"dormitory": "宿舍區",
	"cafeteria": "食堂",
	"public_toilet": "公共廁所",
	"scam_office": "詐騙辦公區",
	"dock": "碼頭",
}

## 各地點對應的 2.5D 場景（目前共用 World.tscn，由 World.gd 依 location 換佈局）
const WORLD_SCENE_PATH: String = "res://scenes/world/World.tscn"


## 蒙眼切換場景 — 更新 GameManager 並載入 / 刷新 2.5D 世界
func travel_blindfolded(to_location_id: String) -> String:
	var from_id: String = GameManager.current_location
	var display_name: String = LOCATION_DISPLAY_NAMES.get(to_location_id, to_location_id)
	var message: String = "你被蒙眼帶到了：[%s]" % display_name

	scene_transition_started.emit(from_id, to_location_id, message)
	GameManager.travel_to(to_location_id)
	scene_transition_finished.emit(to_location_id)
	return message
