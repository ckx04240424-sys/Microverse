extends Node
## BeastManager.gd - 野外兽群管理（Autoload）
## 兽潮爆发时（大兽潮/小兽潮），在玩家身处战场地图时生成兽群：
##   - 小兽潮：4 只百兽王（二转）
##   - 大兽潮：6 只千兽王（三转） + 1 只万兽王（四转·兽潮头领）
## 野兽被玩家击杀（CombatDirector 判野兽分支）→ 累计剿灭数；全部剿灭 → 发悬赏。
## 兽潮结束 / 离开战场图 → 清场。野兽数据不入存档（随兽潮临时存在）。

# 野兽名（品种）
const BEAST_NAMES := ["野狼", "黑风兽", "铁背熊", "荒原豹", "岩猪", "雪狐"]
# 外观占位精灵（复用现有角色精灵表；野兽专属美术生成后按品种自动替换，见 BeastController._swap_beast_sprite）
const BEAST_SCENES := ["Tom", "Jack", "Joe", "Monica", "Grace"]
# 品种 -> 专属精灵表文件名（asset/characters/beasts/<key>.png，用户 GPT Image 出图+切格后放入即生效，未生成时回退角色精灵）
const BEAST_SHEETS := {"野狼": "wolf", "黑风兽": "dark_wind", "铁背熊": "bear", "荒原豹": "leopard", "岩猪": "boar", "雪狐": "fox"}
# 兽王谱系称呼（按转数下标：0=无转野兽，1=十兽王，2=百兽王，3=千兽王，4=万兽王，5=兽皇）
const BEAST_TITLES := ["野兽", "十兽王", "百兽王", "千兽王", "万兽王", "兽皇"]

var _beasts := {}       # 野兽名 -> {name, cultivation:{realm,stage,path}}（供战斗数值查询）
var _killed := 0        # 本轮兽潮已剿灭数
var _spawned_map := ""  # 已生成兽群的地图（本轮）
var _cleared_map := ""  # 已剿灭的地图（本轮，避免剿灭后立刻刷新）

func _process(_delta):
	var map_id: String = MapRegistry.current_map_id
	if EventSystem.beast_tide_active() and EventSystem.tide_maps().has(map_id):
		if _spawned_map != map_id and _cleared_map != map_id:
			_spawned_map = map_id
			_spawn_tide(map_id)
	else:
		if not _beasts.is_empty():
			_clear_tide()
		_spawned_map = ""
		_cleared_map = ""

# ==================== 生成 ====================
func _spawn_tide(map_id: String) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	_beasts.clear()
	_killed = 0
	var great: bool = EventSystem.great_tide_active()
	var count := 6 if great else 4
	var base_realm := 3 if great else 2
	for i in range(count):
		_spawn_one(scene_root, map_id, base_realm, false)
	if great:
		_spawn_one(scene_root, map_id, 4, true)  # 四转万兽王（兽潮头领）
	print("[BeastManager] 兽潮兽群已生成：%s（%s，共 %d 只）" % [map_id, "大兽潮" if great else "小兽潮", _beasts.size()])

func _spawn_one(scene_root: Node, map_id: String, realm: int, is_king: bool) -> void:
	var base: String = BEAST_NAMES[randi() % BEAST_NAMES.size()]
	# 名字带兽王谱系称呼：一转=十兽王、二转=百兽王、三转=千兽王、四转=万兽王、五转=兽皇
	var title: String = "·" + BEAST_TITLES[clampi(realm, 0, 5)]
	var beast_name := base + title
	var guard := 0
	while _beasts.has(beast_name) and guard < 50:
		beast_name = base + str(randi() % 100) + title
		guard += 1
	var scene_file: String = BEAST_SCENES[randi() % BEAST_SCENES.size()]
	var packed = load("res://scene/characters/" + scene_file + ".tscn")
	if packed == null:
		return
	var inst = packed.instantiate()
	inst.set_script(load("res://script/combat/BeastController.gd"))
	inst.name = beast_name
	inst.realm = realm
	inst.is_king = is_king
	inst.base_species = base
	inst.position = RandomNPCManager._random_floor_pos(map_id)
	scene_root.add_child(inst)
	_beasts[beast_name] = {"name": beast_name, "cultivation": {"realm": realm, "stage": randi() % 4, "path": ""}}

# ==================== 查询（供 CombatSystem 战斗数值） ====================
func has_beast(character_name: String) -> bool:
	return _beasts.has(character_name)

func beast_entity(character_name: String) -> Dictionary:
	return _beasts.get(character_name, {})

# ==================== 击杀 / 剿灭 ====================
func on_beast_killed(victim: Node2D, killer: Node2D) -> void:
	_beasts.erase(victim.name)
	_killed += 1
	victim.queue_free()
	if _beasts.is_empty():
		_reward_clearance(killer)

func _reward_clearance(killer: Node2D) -> void:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return
	var great: bool = EventSystem.great_tide_active()
	var reward: int = 150 if great else 80
	var xp: int = 150 if great else 80
	var res: Dictionary = pc.get("resources", {})
	res["元石"] = int(res.get("元石", 0)) + reward
	pc["resources"] = res
	pc["xp"] = int(pc.get("xp", 0)) + xp
	_cleared_map = MapRegistry.current_map_id
	var map_name: String = String(MapRegistry.get_map_info(MapRegistry.current_map_id).get("name", "战场"))
	var ev := get_node_or_null("/root/EventSystem")
	if ev and ev.has_method("post_event"):
		ev.post_event("兽潮剿灭", "%s的兽群已肃清！剿兽义士论功行赏：元石 +%d、经验 +%d。" % [map_name, reward, xp], "good")
	if killer:
		CultivationFX.floating_text(killer, "兽潮剿灭！元石+%d 经验+%d" % [reward, xp], Color(1, 0.85, 0.4))
	# 主线：剿兽潮（剿灭兽群即达成）
	var qs := get_node_or_null("/root/QuestSystem")
	if qs and qs.has_method("notify"):
		qs.notify("tide_clear")
	print("[BeastManager] 兽潮剿灭，悬赏发放：元石+%d 经验+%d" % [reward, xp])

# ==================== 清场 ====================
func _clear_tide() -> void:
	for c in get_tree().get_nodes_in_group("beast"):
		c.queue_free()
	_beasts.clear()
	_killed = 0
