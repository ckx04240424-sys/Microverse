extends Node
## RandomNPCManager.gd - 随机 AI 管理（Autoload）
## 随机 NPC：固定的路人/族人，数据存于 EntityData 随存档保存；
## 行为受 AIAgent 控制（巡逻/闲逛/对话），人设由 DeepSeek 等 API 驱动。

# 每个地图的随机 NPC 数量
const NPC_COUNT = 20

# 名字池（男）：天宝城街坊
const MALE_NAMES = [
	"赵铁柱", "钱二牛", "李阿福", "周五郎", "郑石头", "王麻子", "冯掌柜",
	"陈铁匠", "褚裁缝", "卫郎中", "蒋小贩", "沈伙计", "韩巡卫", "杨蛊师",
	"曹车夫", "刘大力", "秦二郎", "尤老七", "江捕头", "鲁屠户", "方木匠",
	"高账房", "马铁头", "牛老栓", "孙猎户", "郭镖头", "何账房", "魏更夫",
	"杜瓦匠", "罗脚夫", "侯管库", "钟守门",
]

# 名字池（女）：天宝城街坊
const FEMALE_NAMES = [
	"孙小婉", "吴娘子", "何厨娘", "李三娘", "周绣娘", "王月娥", "陈桂英",
	"林杏儿", "苏巧儿", "韩秀娥", "赵翠花", "钱春桃", "郑兰芝", "高云娘",
	"冯秀芝", "褚杏花", "卫嫂", "蒋婶", "沈婆婆", "曹娘子", "秦绣兰",
	"尤彩蝶", "郭香君", "魏翠屏", "侯玉珍", "钟绣儿",
]

# 职业池
const JOB_POOL = [
	"巡城卫", "矿工", "蛊师学徒", "商贩", "仆役", "铁匠", "郎中", "裁缝",
]

# 职业 -> 天宝城活动场所（NPC 按职业去对应场所"上班"）
const WORK_PLACE_BY_JOB = {
	"巡城卫":   "坊市",   # 沿主街巡逻
	"矿工":     "工堂",   # 领矿石、交工
	"蛊师学徒": "工堂",   # 在炼炉旁打下手
	"商贩":     "坊市",   # 主街摆摊
	"仆役":     "膳堂",   # 帮厨打杂
	"铁匠":     "工堂",   # 打铁
	"郎中":     "医庐",   # 坐堂行医
	"裁缝":     "坊市",   # 街边裁缝摊
}

# 外观场景（男）：通用街坊/家老占位精灵
const MALE_SCENES = [
	"Joe", "Jack", "Grace", "Alice", "Stephen", "Tom", "Monica", "嬴礼",
]

# 外观场景（女）：目前仅嬴武(Lea)一套女性精灵
const FEMALE_SCENES = ["Lea"]

# 性格池（会拼入 AI prompt，让随机 NPC 行为有区分）
const PERSONALITY_POOL = [
	"老实本分，说话慢条斯理，见到家老会恭敬行礼。",
	"精明圆滑，爱打听城中消息，与人交谈总要占三分便宜。",
	"沉默寡言，埋头干活，问一句答一句，但从不说谎。",
	"热心肠，爱管闲事，看到族人有难处总想搭把手。",
	"胆小怕事，遇事爱往后缩，但涉及家族利益绝不退缩。",
	"爽朗豪迈，嗓门大，爱交朋友，在城里有不少人缘。",
]

# 性格 -> 说话风格
const STYLE_POOL = [
	"语速平缓，用词朴实，句尾常带'您说是不是'。",
	"语速快，爱用'我跟你说'开头，常引用市井见闻。",
	"惜字如金，答话简短，必要时才会多说两句。",
	"语气温和，常劝人'莫急莫急'，说话带着关切。",
	"声音不大，遇事先赔笑，谈正事时却意外的沉稳。",
	"声若洪钟，说话直来直去，爱拍人肩膀。",
]

var _used_names = {}

# 地图数据缓存（避免多次生成大城数据）
var _map_data_cache = {}

func _ready():
	pass

# 确保某地图的随机 NPC 已生成（首次进入/读档后缺失时生成；老档补全新字段）
func ensure_npcs(map_id: String) -> void:
	if not EntityData.random_npcs.has(map_id):
		EntityData.random_npcs[map_id] = _generate_npcs(map_id)
	else:
		_upgrade_npcs(EntityData.random_npcs[map_id])

# 生成一批随机 NPC（性别匹配名字与外观，职业决定活动场所）
func _generate_npcs(map_id: String) -> Array:
	var list = []
	var count = NPC_COUNT
	for i in range(count):
		var gender := "男" if (i % 2 == 0) else "女"
		var name = _pick_unique_name(gender)
		var job_idx = randi() % JOB_POOL.size()
		var style_idx = randi() % PERSONALITY_POOL.size()
		var job = JOB_POOL[job_idx]
		# 按职业随机修为，并拼入职位串（如"巡城卫·二转中阶金道"），AI 对话自动按修为说话
		var cultivation = CultivationSystem.random_for_job(job)
		var npc = {
			"name": name,
			"gender": gender,
			"job": job,
			"position": CultivationSystem.describe_position(job, cultivation),
			"personality": PERSONALITY_POOL[style_idx],
			"speaking_style": STYLE_POOL[style_idx],
			"scene": "res://scene/characters/" + _pick_scene_file(gender),
			"pos": _random_floor_pos(map_id),
			"map": map_id,
			"work_place": WORK_PLACE_BY_JOB.get(job, ""),
			"ai_state": {},
			"tasks": [],
			"cultivation": cultivation,
		}
		list.append(npc)
	return list

# 老档补全：旧 NPC 缺 gender/work_place/女性外观时按名字与职业补齐
func _upgrade_npcs(list: Array) -> void:
	for npc in list:
		if not npc.has("gender") or String(npc.get("gender", "")) == "":
			var n: String = String(npc.get("name", ""))
			npc["gender"] = "女" if FEMALE_NAMES.has(n) else "男"
		var job: String = String(npc.get("job", ""))
		if not npc.has("work_place"):
			npc["work_place"] = WORK_PLACE_BY_JOB.get(job, "")
		# 女性 NPC 一律用女性外观（旧档男性外观纠正）
		if String(npc.get("gender", "")) == "女":
			var scene: String = String(npc.get("scene", ""))
			if not scene.ends_with("/Lea.tscn"):
				npc["scene"] = "res://scene/characters/Lea.tscn"

# 随机选取角色外观场景（按性别：女只用女性精灵）
func _pick_scene_file(gender: String) -> String:
	var pool = FEMALE_SCENES if gender == "女" else MALE_SCENES
	return pool[randi() % pool.size()] + ".tscn"

# 生成不重复的名字（按性别取对应名字池）
func _pick_unique_name(gender: String) -> String:
	if _used_names.is_empty():
		for map_id in EntityData.random_npcs:
			for npc in EntityData.random_npcs[map_id]:
				_used_names[npc.get("name", "")] = true
	var pool = FEMALE_NAMES if gender == "女" else MALE_NAMES
	var attempts = 0
	while attempts < 200:
		var name = pool[randi() % pool.size()]
		if not _used_names.has(name):
			_used_names[name] = true
			return name
		attempts += 1
	# 兜底：带编号保证不重名
	attempts = 0
	while attempts < 200:
		var fallback = "路人" + str(randi() % 10000)
		if not _used_names.has(fallback):
			_used_names[fallback] = true
			return fallback
		attempts += 1
	return "路人" + str(randi() % 100000)

# 在指定地图随机找一个可行走位置（从地板格中随机选，保证可通行）
func _random_floor_pos(map_id: String) -> Vector2:
	if not _map_data_cache.has(map_id):
		_map_data_cache[map_id] = MapRegistry.get_map_data(map_id)
	var layer: Dictionary = _map_data_cache.get(map_id, {}).get("layers", {}).get("WallAndFloor", {})
	var floor_cells = []
	for key in layer:
		if layer[key].get("atlas", "") == "floor":
			floor_cells.append(key)
	if floor_cells.is_empty():
		return Vector2(176, 336)
	var key: String = floor_cells[randi() % floor_cells.size()]
	var parts: PackedStringArray = key.split(",")
	return Vector2(int(parts[0]) * 32 + 16, int(parts[1]) * 32 + 16)

# 供场景在生成随机 NPC 时统一调用（含人设注入）
func spawn_random_npcs(scene_root: Node) -> void:
	var map_id = MapRegistry.current_map_id
	ensure_npcs(map_id)
	EntityData.sync_to_scene(scene_root)
