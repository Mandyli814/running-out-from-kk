extends RefCounted
class_name MapConfig
## 地圖尺寸配置 — 與背景圖像素對齊，後續替換背景只需保持相同尺寸。

const TILE_SIZE: int = 32
const MAP_TILES: Vector2i = Vector2i(15, 11)
const MAP_SIZE: Vector2 = Vector2(480, 352)

## 各地點玩家出生點（世界座標，原點為地圖中心）
const SPAWN_POINTS: Dictionary = {
	"dormitory": Vector2(0, 90),
	"cafeteria": Vector2(-170, 30),
	"public_toilet": Vector2(170, 30),
	"scam_office": Vector2(0, 90),
	"dock": Vector2(-170, 30),
}

## 各地點互動標記：action_id → {pos, name, prompt}
const LOCATION_MARKERS: Dictionary = {
	"dormitory": [
		{"id": "travel_office", "pos": Vector2(0, -120), "name": "辦公區門", "prompt": "去上班"},
		{"id": "travel_cafeteria", "pos": Vector2(190, 0), "name": "食堂門", "prompt": "去食堂"},
		{"id": "travel_toilet", "pos": Vector2(-190, 0), "name": "廁所門", "prompt": "去廁所"},
		{"id": "travel_dock", "pos": Vector2(0, 130), "name": "鐵絲網缺口", "prompt": "去碼頭", "conditional": "escape_item"},
	],
	"cafeteria": [
		{"id": "eat_meal", "pos": Vector2(0, -40), "name": "打飯窗口", "prompt": "吃飯"},
		{"id": "travel_dormitory", "pos": Vector2(0, 130), "name": "宿舍方向", "prompt": "回宿舍"},
	],
	"public_toilet": [
		{"id": "search_trash", "pos": Vector2(120, 40), "name": "垃圾桶", "prompt": "翻垃圾桶"},
		{"id": "travel_dormitory", "pos": Vector2(-160, 130), "name": "宿舍方向", "prompt": "回宿舍"},
	],
	"scam_office": [
		{"id": "start_work", "pos": Vector2(0, -50), "name": "工位", "prompt": "開始上班"},
		{"id": "travel_dormitory", "pos": Vector2(0, 130), "name": "宿舍方向", "prompt": "回宿舍"},
	],
	"dock": [
		{"id": "attempt_escape", "pos": Vector2(160, 0), "name": "小船", "prompt": "嘗試逃生"},
		{"id": "travel_dormitory", "pos": Vector2(-170, 130), "name": "園區方向", "prompt": "回宿舍"},
	],
}


static func bounds_rect() -> Rect2:
	var half := MAP_SIZE * 0.5
	return Rect2(-half.x, -half.y, MAP_SIZE.x, MAP_SIZE.y)


static func get_spawn(location: String) -> Vector2:
	return SPAWN_POINTS.get(location, Vector2.ZERO)


static func get_markers(location: String) -> Array:
	return LOCATION_MARKERS.get(location, [])
