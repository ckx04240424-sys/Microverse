extends Node
## EntityData.gd - 角色数据实体（Autoload）
## 固定 AI（嬴家八人）与随机 NPC 的数据层，与场景节点解耦：
## 角色数据全局持久，跨地图切换不丢失状态；随存档保存/恢复。

# 固定角色 -> 角色场景（后续替换美术只需换这里或角色 tscn 内部素材）
const FIXED_SCENES = {
	"嬴渊": "res://scene/characters/Stephen.tscn",
	"嬴战": "res://scene/characters/Tom.tscn",
	"嬴武": "res://scene/characters/Lea.tscn",
	"嬴富": "res://scene/characters/Alice.tscn",
	"嬴仲": "res://scene/characters/Grace.tscn",
	"嬴器": "res://scene/characters/Jack.tscn",
	"嬴谷": "res://scene/characters/Joe.tscn",
	"嬴草": "res://scene/characters/Monica.tscn",
	"嬴礼": "res://scene/characters/嬴礼.tscn",
}

# 固定角色实体：name -> {name, scene, map, pos, facing, tasks, ai_state, is_player_controlled}
var fixed_characters = {}
# 玩家角色实体（家族子弟）：{name, branch, aspiration, scene, cultivation, map, pos, facing, ...}
var player_character = {}
# 随机 NPC 数据：map_id -> [ {name, job, personality, speaking_style, scene, pos, map, ai_state, tasks} ]
var random_npcs = {}
# 当前所在地图
var current_map_id = "tianbao"

func _ready():
	_ensure_fixed_characters()
	# 玩家角色不在启动时自动创建：由出生引导（BirthStory）按玩家所选志向创建；
	# 仅作为读旧档（无玩家数据）时的兜底。见 _ensure_player_character()

# 初始化固定角色（首次启动 / 存档为空时）
func _ensure_fixed_characters():
	if fixed_characters.is_empty():
		for name in CharacterPersonality.PERSONALITY_CONFIG:
			fixed_characters[name] = {
				"name": name,
				"scene": FIXED_SCENES.get(name, "res://scene/characters/Joe.tscn"),
				"map": "tianbao",
				"pos": MapRegistry.CHARACTER_SPAWNS.get(name, Vector2(176, 336)),
				"facing": "down",
				"tasks": [],
				"ai_state": {},
				"is_player_controlled": false,
				"cultivation": CultivationSystem.FIXED_CULTIVATION.get(name, {"realm": 0, "stage": 0, "path": ""}),
				# 战斗/威胁：家老按堂口配蛊（战力来源），威胁值为 AI 私有数据库（不显示给玩家）
				"gu_beasts": CombatSystem.ELDER_GU.get(name, {}),
				"threats": {},
			}

# 初始化玩家角色（家族子弟）。未创建时生成；重名兜底避免与固定/随机角色撞名
func _ensure_player_character() -> void:
	if not player_character.is_empty():
		return
	var taken := []
	for n in fixed_characters:
		taken.append(n)
	for map_id in random_npcs:
		for npc in random_npcs[map_id]:
			taken.append(npc.get("name", ""))
	player_character = PlayerIdentity.create_identity("学堂", taken)
	print("[EntityData] 玩家角色已创建: ", player_character.get("name", ""), "（", player_character.get("position", ""), "）")

# 判断名字是否为随机 NPC
func is_random_npc(character_name: String) -> bool:
	for map_id in random_npcs:
		for npc in random_npcs[map_id]:
			if npc.get("name", "") == character_name:
				return true
	return false

# 从当前场景收集角色状态（位置/朝向/任务/AI 状态），写回实体
func collect_from_scene(scene_root: Node) -> void:
	if scene_root == null:
		return
	var chars = scene_root.get_tree().get_nodes_in_group("character")
	for c in chars:
		var name: String = c.name
		var entry = null
		if fixed_characters.has(name):
			entry = fixed_characters[name]
		elif not player_character.is_empty() and player_character.get("name", "") == name:
			entry = player_character
		else:
			for npc in random_npcs.get(MapRegistry.current_map_id, []):
				if npc.get("name", "") == name:
					entry = npc
					break
		if entry == null:
			continue
		entry["pos"] = c.global_position
		entry["map"] = MapRegistry.current_map_id
		var controller = c.get_node_or_null("CharacterController")
		if controller:
			if controller.has_property("facing_direction"):
				entry["facing"] = controller.facing_direction
			if controller.has_property("is_sitting"):
				entry["is_sitting"] = controller.is_sitting
		var ai_agent = c.get_node_or_null("AIAgent")
		if ai_agent:
			if ai_agent.has_property("current_state"):
				entry["ai_state"]["current_state"] = ai_agent.current_state
			if ai_agent.has_property("current_tasks"):
				entry["tasks"] = ai_agent.current_tasks.duplicate() if ai_agent.current_tasks else []

# 把实体数据同步到当前场景（同地图恢复存档 / 切换地图后生成角色）
func sync_to_scene(scene_root: Node) -> void:
	if scene_root == null:
		return
	# 联机客户端模式：世界（NPC/固定角色）由房主广播，本地只生成自己的玩家
	if NetworkManager.is_network_game and NetworkManager.is_client():
		_sync_player_to_scene(scene_root)
		return
	var chars_node = scene_root.get_node_or_null("Characters")
	if chars_node == null:
		chars_node = Node2D.new()
		chars_node.name = "Characters"
		scene_root.add_child(chars_node)

	# 已存在的角色
	var existing = {}
	for c in scene_root.get_tree().get_nodes_in_group("character"):
		existing[c.name] = c

	# 固定角色
	for name in fixed_characters:
		var d: Dictionary = fixed_characters[name]
		if d.get("map", "") != MapRegistry.current_map_id:
			continue
		if existing.has(name):
			_apply_entity_to_node(existing[name], d)
		else:
			var inst = _instantiate(d, chars_node)
			if inst:
				_apply_entity_to_node(inst, d)

	# 随机 NPC
	for npc in random_npcs.get(MapRegistry.current_map_id, []):
		var name: String = npc.get("name", "")
		if name == "" or existing.has(name):
			continue
		var inst = _instantiate(npc, chars_node)
		if inst:
			inst.add_to_group("random_npc")
			_apply_entity_to_node(inst, npc)
			# 注入随机 NPC 人设（position 已含修为，如"巡城卫·二转中阶金道"）
			CharacterPersonality.register_dynamic(name, {
				"position": npc.get("position", npc.get("job", "天宝城散人")),
				"personality": npc.get("personality", "普通的族人"),
				"speaking_style": npc.get("speaking_style", "正常的交谈方式")
			})

	# 玩家角色（家族子弟）
	if not player_character.is_empty() and player_character.get("map", "") == MapRegistry.current_map_id:
		var pname: String = player_character.get("name", "")
		if pname != "" and not existing.has(pname):
			var pinst = _instantiate(player_character, chars_node)
			if pinst:
				_apply_entity_to_node(pinst, player_character)
				CharacterPersonality.register_dynamic(pname, {
					"position": player_character.get("position", "嬴家子弟"),
					"personality": "年轻的嬴家家族子弟，二房或三房的少年，初涉金道修行，对族中事务既敬畏又好奇，想在这座城里闯出自己的名号。",
					"speaking_style": "年轻子弟的谈吐，带着几分朝气和拘谨。"
				})

# 联机客户端模式：只把玩家角色同步到当前场景（世界其余部分由房主广播）
func _sync_player_to_scene(scene_root: Node) -> void:
	var chars_node = scene_root.get_node_or_null("Characters")
	if chars_node == null:
		chars_node = Node2D.new()
		chars_node.name = "Characters"
		scene_root.add_child(chars_node)
	var existing = {}
	for c in scene_root.get_tree().get_nodes_in_group("character"):
		existing[c.name] = c
	if not player_character.is_empty() and player_character.get("map", "") == MapRegistry.current_map_id:
		var pname: String = player_character.get("name", "")
		if pname != "" and not existing.has(pname):
			var pinst = _instantiate(player_character, chars_node)
			if pinst:
				_apply_entity_to_node(pinst, player_character)
				CharacterPersonality.register_dynamic(pname, {
					"position": player_character.get("position", "嬴家子弟"),
					"personality": "年轻的嬴家家族子弟，初涉金道修行，对族中事务既敬畏又好奇。",
					"speaking_style": "年轻子弟的谈吐，带着几分朝气和拘谨。"
				})

# 实例化角色场景
func _instantiate(data: Dictionary, parent: Node) -> Node:
	var scene_path: String = data.get("scene", "res://scene/characters/Joe.tscn")
	var packed = load(scene_path)
	if packed == null:
		push_error("EntityData: 无法加载角色场景 " + scene_path)
		return null
	var inst = packed.instantiate()
	inst.name = data.get("name", "角色")
	inst.add_to_group("character")
	parent.add_child(inst)
	return inst

# 把实体数据应用到角色节点
func _apply_entity_to_node(character: Node, data: Dictionary) -> void:
	if data.has("pos"):
		character.global_position = data["pos"]
	if data.has("cultivation"):
		character.set_meta("cultivation", data["cultivation"])
	var controller = character.get_node_or_null("CharacterController")
	if controller:
		if data.has("facing") and controller.has_property("facing_direction"):
			controller.facing_direction = data["facing"]
		if data.has("is_sitting") and controller.has_property("is_sitting"):
			controller.is_sitting = data["is_sitting"]
	var ai_agent = character.get_node_or_null("AIAgent")
	if ai_agent:
		if data.has("is_player_controlled") and ai_agent.has_method("toggle_player_control"):
			ai_agent.toggle_player_control(data["is_player_controlled"])
		if data.get("ai_state", {}).has("current_state") and ai_agent.has_property("current_state"):
			ai_agent.current_state = data["ai_state"]["current_state"]
		if data.has("tasks"):
			if ai_agent.has_property("current_tasks"):
				ai_agent.current_tasks = (data["tasks"] as Array).duplicate() if data["tasks"] else []
			elif ai_agent.has_property("tasks"):
				ai_agent.tasks = (data["tasks"] as Array).duplicate() if data["tasks"] else []

# 序列化（存档）
func to_save_data() -> Dictionary:
	# 先确保实体里有最新位置
	collect_from_scene(get_tree().current_scene)
	var fixed_ser := {}
	for name in fixed_characters:
		fixed_ser[name] = _serialize_pos(fixed_characters[name])
	var npcs_ser := {}
	for map_id in random_npcs:
		var list = []
		for npc in random_npcs[map_id]:
			list.append(_serialize_pos(npc))
		npcs_ser[map_id] = list
	return {
		"fixed_characters": fixed_ser,
		"random_npcs": npcs_ser,
		"player_character": _serialize_pos(player_character) if not player_character.is_empty() else {},
		"current_map": MapRegistry.current_map_id,
		"player_character_name": MapRegistry.player_character_name,
	}

# 反序列化（读档）
func load_save_data(data: Dictionary) -> void:
	var fixed_ser: Dictionary = data.get("fixed_characters", {})
	fixed_characters = {}
	for name in fixed_ser:
		var d: Dictionary = fixed_ser[name]
		fixed_characters[name] = {
			"name": name,
			"scene": FIXED_SCENES.get(name, d.get("scene", "res://scene/characters/Joe.tscn")),
			"map": d.get("map", "tianbao"),
			"pos": _deserialize_pos(d.get("pos", {})),
			"facing": d.get("facing", "down"),
			"tasks": d.get("tasks", []),
			"ai_state": d.get("ai_state", {}),
			"is_player_controlled": d.get("is_player_controlled", false),
			"cultivation": d.get("cultivation", CultivationSystem.FIXED_CULTIVATION.get(name, {"realm": 0, "stage": 0, "path": ""})),
			# 战斗/威胁：缺省按堂口补蛊；威胁值为 AI 私有数据库（跨存档保留）
			"gu_beasts": d.get("gu_beasts", CombatSystem.ELDER_GU.get(name, {})),
			"threats": d.get("threats", {}),
		}
	var npcs_ser: Dictionary = data.get("random_npcs", {})
	random_npcs = {}
	for map_id in npcs_ser:
		var list = []
		for npc in npcs_ser[map_id]:
			var nd: Dictionary = npc
			var job: String = nd.get("job", "散人")
			var cultivation: Dictionary = nd.get("cultivation", {})
			if cultivation.is_empty():
				# 旧档兼容：无修为数据则按职业补一个
				cultivation = CultivationSystem.random_for_job(job)
			list.append({
				"name": nd.get("name", "路人"),
				"job": job,
				"position": nd.get("position", CultivationSystem.describe_position(job, cultivation)),
				"personality": nd.get("personality", "普通的族人"),
				"speaking_style": nd.get("speaking_style", "正常的交谈方式"),
				"scene": nd.get("scene", "res://scene/characters/Joe.tscn"),
				"pos": _deserialize_pos(nd.get("pos", {})),
				"map": nd.get("map", map_id),
				"ai_state": nd.get("ai_state", {}),
				"tasks": nd.get("tasks", []),
				"cultivation": cultivation,
			})
		random_npcs[map_id] = list
	var pc: Dictionary = data.get("player_character", {})
	if pc.is_empty():
		_ensure_player_character()
	else:
		player_character = {
			"name": pc.get("name", ""),
			"gender": pc.get("gender", "男"),
			"branch": pc.get("branch", ""),
			"aspiration": pc.get("aspiration", "学堂"),
			"position": pc.get("position", "嬴家子弟"),
			"scene": pc.get("scene", "res://scene/characters/Joe.tscn"),
			"cultivation": pc.get("cultivation", PlayerIdentity.PLAYER_CULTIVATION.duplicate()),
			"map": pc.get("map", "tianbao"),
			"pos": _deserialize_pos(pc.get("pos", {})),
			"facing": pc.get("facing", "down"),
			"ai_state": pc.get("ai_state", {}),
			"tasks": pc.get("tasks", []),
			"xp": int(pc.get("xp", 0)),
			"qualification": IdlePoolSystem.normalize_qualification(pc.get("qualification", {})),
			"resources": _merge_resources(pc.get("resources", {"元石": 200, "蛊虫": 3, "金砂": 5})),
			"gu_beasts": _normalize_gu_beasts(pc.get("gu_beasts", {"玄金蛊": {"count": 3, "satiety": 80.0, "realm": 1, "starve": 0}})),
			"recipes": pc.get("recipes", {}),
			"alchemy_streak": int(pc.get("alchemy_streak", 0)),
			"spouse": pc.get("spouse", ""),
			"spouse_prospect": pc.get("spouse_prospect", ""),
			# 三背包（InventorySystem）：equipment 装备栏 / kongqiao 空窍(真元) / inventory 物品栏
			"equipment": _normalize_equipment(pc.get("equipment", {})),
			"kongqiao": {"zhenyuan": max(0, int(pc.get("kongqiao", {}).get("zhenyuan", 0)))},
			"inventory": _normalize_inventory(pc.get("inventory", {})),
			# 日历事件状态（兽潮/随机事件）与主线任务进度：随档保存
			"event_state": pc.get("event_state", {}),
			"quest_state": pc.get("quest_state", {}),
		}
	if data.has("current_map"):
		current_map_id = data["current_map"]
		MapRegistry.current_map_id = current_map_id
	if data.has("player_character_name"):
		MapRegistry.player_character_name = data["player_character_name"]

# 把 Vector2 序列化为可 JSON 保存的字典
static func _serialize_pos(entry: Dictionary) -> Dictionary:
	var pos: Vector2 = entry.get("pos", Vector2.ZERO)
	var out := {}
	for k in entry:
		if k == "pos":
			out["pos"] = {"x": pos.x, "y": pos.y}
		else:
			out[k] = entry[k]
	return out

static func _deserialize_pos(p: Variant) -> Vector2:
	if p is Dictionary:
		return Vector2(float(p.get("x", 0)), float(p.get("y", 0)))
	if p is Vector2:
		return p
	return Vector2.ZERO

# 资源合并兜底（旧档缺字段时补默认，避免负数/缺失；保留全部现有字段含专属蛊材）
static func _merge_resources(res: Variant) -> Dictionary:
	var base := {"元石": 200, "蛊虫": 3, "金砂": 5}
	if not res is Dictionary:
		return base
	var out := {}
	for key in res:
		out[key] = int(res[key])
	for key in base:
		if not out.has(key):
			out[key] = base[key]
	return out

# 蛊虫背包兼容：旧档 {蛊名: 数量} 升级为 {蛊名: {count, satiety, realm, starve}}
static func _normalize_gu_beasts(beasts: Variant) -> Dictionary:
	var default := {"玄金蛊": {"count": 3, "satiety": 80.0, "realm": 1, "starve": 0, "slot": "kongqiao"}}
	if not beasts is Dictionary:
		return default
	var out := {}
	for name in beasts:
		var v = beasts[name]
		if v is Dictionary:
			var slot: String = String(v.get("slot", "kongqiao"))
			if not ["kongqiao", "hand", "shoulder"].has(slot):
				slot = "kongqiao"
			out[name] = {
				"count": int(v.get("count", 1)),
				"satiety": float(v.get("satiety", 80.0)),
				"realm": clamp(int(v.get("realm", GuCatalog.realm(name))), 0, 4),
				"starve": int(v.get("starve", 0)),
				"slot": slot,
			}
		else:
			out[name] = {
				"count": int(v),
				"satiety": 80.0,
				"realm": GuCatalog.realm(name),
				"starve": 0,
				"slot": "kongqiao",
			}
	return out

# 装备栏兼容：{槽位: 装备名}，未知槽位/未知装备剔除，护体默认粗布衣
static func _normalize_equipment(eq: Variant) -> Dictionary:
	if not eq is Dictionary:
		return {"护体": "粗布衣", "持器": ""}
	var out := {}
	for slot in InventorySystem.EQUIP_SLOTS:
		var name: String = String(eq.get(slot, ""))
		if name != "" and InventorySystem.EQUIPMENT.has(name) and String(InventorySystem.EQUIPMENT[name].get("slot", "")) == slot:
			out[slot] = name
		elif slot == "护体":
			out[slot] = "粗布衣"  # 护体默认粗布衣（身上总得有件衣裳）
		else:
			out[slot] = ""
	return out

# 物品栏兼容：{items: {物品名: 数量}, extra_bags: N}
static func _normalize_inventory(inv: Variant) -> Dictionary:
	var out := {"items": {}, "extra_bags": 0}
	if not inv is Dictionary:
		return out
	var items: Variant = inv.get("items", {})
	if items is Dictionary:
		var clean := {}
		for k in items:
			var c: int = int(items[k])
			if c > 0:
				clean[k] = c
		out["items"] = clean
	out["extra_bags"] = max(0, int(inv.get("extra_bags", 0)))
	return out
