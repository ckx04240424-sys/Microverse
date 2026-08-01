extends Node
## MapSmoke.gd - 二十二图冒烟测试（天宝城 + 城内五子图 + 城外十六图）
## 验证：①全部地图数据生成（尺寸/出口格为地板/房间定义）②逐图实例化 TianbaoCity 无报错
##       ③新场所功能 execute（驿站 rest / 茶棚 tea / 界碑 stele / 矿区 prospect / 田垄 ripen）
## 运行：godot --headless res://script/test/MapSmoke.tscn
## 坑：手动 root.add_child 避免 change_scene 销毁自身协程；显式类型 var pc: Dictionary

const MAP_CHECKS = [
	{"id": "tianbao",         "w": 60, "h": 50, "exit": Vector2i(0, 25),      "rooms": ["刑堂", "学堂", "宗祠", "族长府邸", "坊市"]},
	{"id": "north_road",      "w": 48, "h": 24, "exit": Vector2i(47, 12),     "rooms": ["驿站", "茶棚", "界碑"]},
	{"id": "mine",            "w": 36, "h": 19, "exit": Vector2i(35, 6),      "rooms": ["管事棚", "矿区"]},
	{"id": "terrace",         "w": 36, "h": 19, "exit": Vector2i(17, 18),     "rooms": ["田舍", "田垄"]},
	{"id": "west_market",     "w": 48, "h": 24, "exit": Vector2i(47, 12),     "rooms": ["西市主街", "商堂账房"]},
	{"id": "ancestral_hall",  "w": 36, "h": 19, "exit": Vector2i(0, 9),       "rooms": ["宗祠大殿", "蛊虫库"]},
	{"id": "patriarch_manor", "w": 36, "h": 19, "exit": Vector2i(0, 9),       "rooms": ["府邸正厅", "内议堂"]},
	{"id": "library",         "w": 36, "h": 19, "exit": Vector2i(0, 9),       "rooms": ["藏书阁"]},
	{"id": "dungeon",         "w": 36, "h": 19, "exit": Vector2i(0, 9),       "rooms": ["左牢区", "右牢区"]},
	{"id": "inn",             "w": 36, "h": 19, "exit": Vector2i(35, 9),      "rooms": ["客栈", "马厩"]},
	{"id": "red_gold_mine",   "w": 36, "h": 19, "exit": Vector2i(17, 18),     "rooms": ["赤金矿区"]},
	{"id": "silver_mine",     "w": 36, "h": 19, "exit": Vector2i(17, 0),      "rooms": ["银星矿区"]},
	{"id": "miner_village",   "w": 36, "h": 19, "exit": Vector2i(35, 9),      "rooms": ["管事棚", "村街"]},
	{"id": "pasture",         "w": 36, "h": 19, "exit": Vector2i(35, 9),      "rooms": ["牧场"]},
	{"id": "hunting_ground",  "w": 36, "h": 19, "exit": Vector2i(17, 18),     "rooms": ["猎场"]},
	{"id": "outpost",         "w": 36, "h": 19, "exit": Vector2i(17, 18),     "rooms": ["哨所木寨"]},
	{"id": "zhao_fort",       "w": 48, "h": 24, "exit": Vector2i(0, 9),       "rooms": ["赵家堡"]},
	{"id": "zhou_fort",       "w": 48, "h": 24, "exit": Vector2i(35, 9),      "rooms": ["周家堡"]},
	{"id": "pine_forest",     "w": 36, "h": 19, "exit": Vector2i(35, 9),      "rooms": ["松林"]},
	{"id": "ferry",           "w": 36, "h": 19, "exit": Vector2i(17, 0),      "rooms": ["渡口"]},
	{"id": "lake_stronghold", "w": 36, "h": 19, "exit": Vector2i(17, 0),      "rooms": ["水寨"]},
	{"id": "snow_pass",       "w": 36, "h": 19, "exit": Vector2i(17, 18),     "rooms": ["雪岭古道"]},
]

var _failures := 0

func _ready() -> void:
	# 先造玩家身份（正常流程由登录+出生引导创建）
	if EntityData.player_character.is_empty():
		EntityData.player_character = PlayerIdentity.create_identity("学堂", [])
		MapRegistry.player_character_name = EntityData.player_character.get("name", "")

	await _check_map_data()
	if _failures > 0:
		_quit(1)
		return
	await _check_scene_loads()
	if _failures > 0:
		_quit(1)
		return
	await _check_place_features()
	_quit(1 if _failures > 0 else 0)

# ① 二十二图数据：尺寸 / 出口格为地板 / 房间定义
func _check_map_data() -> void:
	_check(MapRegistry.maps.size() == 22, "地图注册总数 = 22（实际 %d）" % MapRegistry.maps.size())
	for m in MAP_CHECKS:
		var mid: String = m["id"]
		var data: Dictionary = MapRegistry.get_map_data(mid)
		if data.is_empty():
			_fail("地图数据为空: " + mid)
			continue
		_check(int(data.get("width", -1)) == m["w"], "%s 宽=%d (期望 %d)" % [mid, data.get("width", -1), m["w"]])
		_check(int(data.get("height", -1)) == m["h"], "%s 高=%d (期望 %d)" % [mid, data.get("height", -1), m["h"]])
		var wf: Dictionary = data.get("layers", {}).get("WallAndFloor", {})
		_check(wf.size() > 100, "%s WallAndFloor 格子数=%d" % [mid, wf.size()])
		var ec: Vector2i = m["exit"]
		var exit_cell: Dictionary = wf.get("%d,%d" % [ec.x, ec.y], {})
		var atlas: String = String(exit_cell.get("atlas", ""))
		_check(atlas in MapRegistry.NAVIGATION_ATLASES, "%s 出口格(%d,%d) 为地板 atlas=%s" % [mid, ec.x, ec.y, atlas])
		var rooms: Dictionary = MapRegistry.get_room_defs(mid)
		_check(rooms.size() >= m["rooms"].size(), "%s 房间定义数=%d" % [mid, rooms.size()])
		for rname in m["rooms"]:
			_check(rooms.has(rname), "%s 含房间 %s" % [mid, rname])
		# 出口目标地图必须已注册，且目标落地格为地板（双向可走）
		for exit_data in MapRegistry.get_map_info(mid).get("exits", []):
			var tmid: String = exit_data["target_map"]
			_check(MapRegistry.maps.has(tmid), "%s 出口目标 %s 已注册" % [mid, tmid])
			if MapRegistry.maps.has(tmid):
				var tdata: Dictionary = MapRegistry.get_map_data(tmid)
				var tc: Vector2i = exit_data["target_cell"]
				var tcell: Dictionary = tdata.get("layers", {}).get("WallAndFloor", {}).get("%d,%d" % [tc.x, tc.y], {})
				var tatlas: String = String(tcell.get("atlas", ""))
				_check(tatlas in MapRegistry.NAVIGATION_ATLASES, "%s→%s 落地格(%d,%d) 为地板 atlas=%s" % [mid, tmid, tc.x, tc.y, tatlas])
		print("[MapSmoke] 数据 OK: ", mid)

# ② 逐图实例化 TianbaoCity（切 current_map_id），检查 RoomArea 区域生成
func _check_scene_loads() -> void:
	var packed = load("res://scene/maps/TianbaoCity.tscn")
	if packed == null:
		_fail("TianbaoCity.tscn 加载失败")
		return
	for m in MAP_CHECKS:
		var mid: String = m["id"]
		MapRegistry.current_map_id = mid
		var city = packed.instantiate()
		get_tree().root.call_deferred("add_child", city)
		await get_tree().process_frame
		await get_tree().create_timer(0.8).timeout
		var room_parent = city.get_node_or_null("RoomArea")
		var got := []
		if room_parent:
			for area in room_parent.get_children():
				got.append(String(area.name).trim_suffix("Area"))
		for rname in m["rooms"]:
			_check(rname in got, "[%s] 房间区域 %s 已生成" % [mid, rname])
		print("[MapSmoke] 场景加载 OK: ", mid, " 区域=", got)
		city.queue_free()
		await get_tree().create_timer(0.2).timeout
	MapRegistry.current_map_id = "tianbao"

# ③ 新场所功能（三图 special / 资源扣减）
func _check_place_features() -> void:
	var pc: Dictionary = EntityData.player_character
	if pc.get("qualification", {}).is_empty():
		pc["qualification"] = QualificationSystem.generate()
	var res: Dictionary = pc.get("resources", {})
	res["元石"] = int(res.get("元石", 0)) + 100
	res["铁矿石"] = int(res.get("铁矿石", 0)) + 5
	pc["resources"] = res
	var kq: Dictionary = pc.get("kongqiao", {})
	kq["zhenyuan"] = int(kq.get("zhenyuan", 0)) + 50
	pc["kongqiao"] = kq

	# 驿站：打尖歇脚（每日一次 + 回血）
	var r1: Dictionary = PlaceFeatureSystem.execute("rest", PlaceFeatureSystem.features_of("驿站")[0])
	_check(r1.get("ok", false), "驿站·打尖歇脚: " + str(r1.get("msg", "")))
	# 茶棚：喝茶（花 3 元石）
	var r2: Dictionary = PlaceFeatureSystem.execute("tea", PlaceFeatureSystem.features_of("茶棚")[0])
	_check(r2.get("ok", false), "茶棚·喝茶: " + str(r2.get("msg", "")))
	# 界碑：阅碑（世界观文本）
	var r3: Dictionary = PlaceFeatureSystem.execute("stele", PlaceFeatureSystem.features_of("界碑")[0])
	_check(r3.get("ok", false), "界碑·阅碑: " + str(r3.get("msg", "")))
	# 矿区：矿脉探查（每日一次）
	var r4: Dictionary = PlaceFeatureSystem.execute("prospect", PlaceFeatureSystem.features_of("矿区")[0])
	_check(r4.get("ok", false), "矿区·矿脉探查: " + str(r4.get("msg", "")))
	# 田垄：催熟（耗 10 真元）
	var r5: Dictionary = PlaceFeatureSystem.execute("ripen", PlaceFeatureSystem.features_of("田垄")[0])
	_check(r5.get("ok", false), "田垄·催熟: " + str(r5.get("msg", "")))
	# 管事棚：领矿具（每日一次，铁矿石+1）
	var r6: Dictionary = PlaceFeatureSystem.execute("get_tool", PlaceFeatureSystem.features_of("管事棚")[0])
	_check(r6.get("ok", false), "管事棚·领矿具: " + str(r6.get("msg", "")))
	# 管事棚：交矿（扣 2 铁矿石 → 30 元石）
	var r7: Dictionary = PlaceFeatureSystem.execute("sell_ore", PlaceFeatureSystem.features_of("管事棚")[1])
	_check(r7.get("ok", false), "管事棚·交矿: " + str(r7.get("msg", "")))
	# 田舍：帮农收谷（每日一次，蛊麦+3）
	var r8: Dictionary = PlaceFeatureSystem.execute("harvest", PlaceFeatureSystem.features_of("田舍")[0])
	_check(r8.get("ok", false), "田舍·帮农收谷: " + str(r8.get("msg", "")))
	# 驿站：买干粮（花 5 元石 → 蛊麦 2）
	var r9: Dictionary = PlaceFeatureSystem.execute("buy_provision", PlaceFeatureSystem.features_of("驿站")[1])
	_check(r9.get("ok", false), "驿站·买干粮: " + str(r9.get("msg", "")))

func _check(cond: bool, label: String) -> void:
	if cond:
		print("[MapSmoke]   OK: ", label)
	else:
		_fail(label)

func _fail(label: String) -> void:
	_failures += 1
	push_error("[MapSmoke] FAIL: " + label)

func _quit(code: int) -> void:
	if code == 0:
		print("[MapSmoke] MAP PASS")
	else:
		print("[MapSmoke] MAP FAIL")
	get_tree().quit(code)
