extends RefCounted
class_name CombatSystem
## CombatSystem.gd - 战斗数值（静态库）
## 实时战斗的血量/战力/伤害模型（正式版核心）：
##   - 血量：80 + 转数×40（凡人 80，一转 120，三转家老 200，四转族长 240）
##   - 战力：玩家 = 修为战力 + 装备攻防 + 手/肩蛊（复用 InventorySystem）；
##           家老/NPC = 修为战力 + 自身蛊虫加成（家老按堂口配蛊）
##   - 伤害：攻击方战力 × 0.08 × 波动 - 守方防御 × 0.2，最低 2 点
## 血量运行时由 CombatDirector 持有（不入档，读档/回城回满），本类只提供数值。

const HP_BASE := 80
const HP_PER_REALM := 40

# 家老持蛊（按堂口归属配蛊，取自 GuCatalog 蛊谱；slot 默认 hand 备战）
const ELDER_GU = {
	"嬴渊": {"玄铁盾蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}, "铁壁蛊": {"count": 1, "satiety": 90.0, "realm": 3, "starve": 0, "slot": "hand"}},
	"嬴战": {"箭羽蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "hand"}, "铁蒺藜蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}},
	"嬴武": {"枷锁蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "hand"}, "拷问蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}},
	"嬴富": {"库银蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "hand"}, "金蟾蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}},
	"嬴仲": {"铁线蛊": {"count": 1, "satiety": 90.0, "realm": 1, "starve": 0, "slot": "hand"}},
	"嬴器": {"锻铁蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "hand"}, "铣刃蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}},
	"嬴谷": {"催芽蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "hand"}, "粮畜蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}},
	"嬴草": {"续脉蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "hand"}, "拔毒蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}},
	"嬴礼": {"迎宾蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "hand"}, "礼乐蛊": {"count": 1, "satiety": 90.0, "realm": 2, "starve": 0, "slot": "shoulder"}},
}

# 按名字找实体字典（兽潮野兽 / 固定角色 / 随机 NPC / 玩家）
static func find_entity(character_name: String) -> Dictionary:
	var beast := _beast_entity(character_name)
	if not beast.is_empty():
		return beast
	if EntityData.fixed_characters.has(character_name):
		return EntityData.fixed_characters[character_name]
	for map_id in EntityData.random_npcs:
		for npc in EntityData.random_npcs[map_id]:
			if npc.get("name", "") == character_name:
				return npc
	if not EntityData.player_character.is_empty() and EntityData.player_character.get("name", "") == character_name:
		return EntityData.player_character
	return {}

# 兽潮野兽实体（由 BeastManager 运行时持有；不存在时返回空）
static func _beast_entity(character_name: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	var bm = tree.root.get_node_or_null("BeastManager")
	if bm and bm.has_method("has_beast") and bm.has_beast(character_name):
		return bm.beast_entity(character_name)
	return {}

# 实体转数（凡人 0）
static func realm_of(character_name: String) -> int:
	var e: Dictionary = find_entity(character_name)
	return int(e.get("cultivation", {}).get("realm", 0))

# 最大血量：80 + 转数×40
static func max_hp(character_name: String) -> int:
	return HP_BASE + realm_of(character_name) * HP_PER_REALM

# 战力：玩家复用三背包战力；家老/NPC = 修为战力 + 自身蛊加成（凡人给 20 点体魄保底）
static func battle_power_of(character_name: String) -> float:
	if not EntityData.player_character.is_empty() and EntityData.player_character.get("name", "") == character_name:
		return InventorySystem.player_battle_power()
	var e: Dictionary = find_entity(character_name)
	var cult: Dictionary = e.get("cultivation", {})
	var bp: float = CultivationSystem.battle_power(cult)
	if int(cult.get("realm", 0)) <= 0:
		bp = maxf(bp, 20.0)  # 凡人也有体魄
	bp += gu_bonus(e.get("gu_beasts", {})).atk
	return bp

# 防御：转数×3 + 肩蛊防御（玩家再叠装备防御）
static func defense_of(character_name: String) -> int:
	var e: Dictionary = find_entity(character_name)
	var def: int = realm_of(character_name) * 3
	if not EntityData.player_character.is_empty() and EntityData.player_character.get("name", "") == character_name:
		def += int(InventorySystem.combat_bonus().get("def", 0))
	else:
		def += gu_bonus(e.get("gu_beasts", {})).def
	return def

# 蛊虫战力加成（与 InventorySystem.combat_bonus 同规则：手上持攻、肩上主守）
static func gu_bonus(beasts: Variant) -> Dictionary:
	var atk := 0
	var def := 0
	if not beasts is Dictionary:
		return {"atk": atk, "def": def}
	for name in beasts:
		var b: Variant = beasts[name]
		if not b is Dictionary:
			continue
		var slot: String = String(b.get("slot", "kongqiao"))
		var gu_realm: int = clamp(int(b.get("realm", GuCatalog.realm(String(name)))), 0, 4)
		if slot == "hand":
			atk += gu_realm * (3 if GuCatalog.path(String(name)) == "金道" else 2)
		elif slot == "shoulder":
			def += gu_realm * 2
	return {"atk": atk, "def": def}

# 伤害：攻方战力 × 0.08 × (0.7~1.3 波动) - 守方防御 × 0.2，最低 2
static func damage(attacker_power: float, defender_def: int) -> int:
	var v := 0.7 + randf() * 0.6
	return maxi(2, int(round(attacker_power * 0.08 * v - float(defender_def) * 0.2)))

# 是否凡人（无修为）
static func is_mortal(character_name: String) -> bool:
	return realm_of(character_name) <= 0

# 是否家老/族长（固定角色）
static func is_elder(character_name: String) -> bool:
	return EntityData.fixed_characters.has(character_name)
