class_name InventorySystem
## InventorySystem.gd - 三背包系统（正式版核心）
## 三层物品体系（世界观对应蛊师的身体与传承）：
##  ① 装备栏（身上穿的）：护体/持器两个槽位，定攻防数值，出战即生效
##  ② 空窍（体内元海）：开窍后人人皆有，存真元（臻元），资质决定大小：
##       · 真元上限 = 元海成数 × 50（打坐产真元，突破耗真元）
##       · 蛊虫容量 = 元海成数 × 2 只（蛊虫收空窍不占身外，也可拿手上/放肩上）
##  ③ 物品栏（随身之物）：上限 10 格，额外背包每个 +5 格
## 数据存于 EntityData.player_character（equipment / kongqiao / inventory），随存档保存。

# ──────────────────── 装备 ────────────────────
# 装备槽位（身上穿的 / 手拿的）
const EQUIP_SLOTS := ["护体", "持器"]

# 装备定义：名字 -> {槽位, 攻, 防, 描述}（数值即战力加成，接入切磋 battle_power）
const EQUIPMENT = {
	"粗布衣":   {"slot": "护体", "atk": 0, "def": 3,  "desc": "粗麻织就，聊胜于无"},
	"皮甲":     {"slot": "护体", "atk": 0, "def": 6,  "desc": "鞣制牛皮，寻常护身"},
	"铁鳞甲":   {"slot": "护体", "atk": 0, "def": 12, "desc": "铁片缀鳞，工堂打造"},
	"玄铁重甲": {"slot": "护体", "atk": 0, "def": 20, "desc": "玄铁浇铸，重若山岳"},
	"木剑":     {"slot": "持器", "atk": 2, "def": 0,  "desc": "木剑练手，堪堪可用"},
	"铁剑":     {"slot": "持器", "atk": 5, "def": 0,  "desc": "百炼铁剑，锋刃初成"},
	"玄金剑":   {"slot": "持器", "atk": 12, "def": 0, "desc": "玄金铸剑，金道契合，攻再+3"},
}

# 穿/换装备：返回 {"ok", "msg", "old"}；替换下的旧装备进物品栏
static func equip(slot: String, equip_name: String) -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	var eq: Dictionary = pc.get("equipment", {})
	var def: Dictionary = EQUIPMENT.get(equip_name, {})
	if def.is_empty() or String(def.get("slot", "")) != slot:
		return {"ok": false, "msg": "没有这件装备或槽位不符"}
	var old: String = String(eq.get(slot, ""))
	eq[slot] = equip_name
	pc["equipment"] = eq
	if old != "":
		add_item(old, 1)
	return {"ok": true, "msg": "已换上%s" % equip_name, "old": old}

# 卸下装备：装备回物品栏，槽位置空
static func unequip(slot: String) -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	var eq: Dictionary = pc.get("equipment", {})
	var cur: String = String(eq.get(slot, ""))
	if cur == "":
		return {"ok": false, "msg": "该槽位没有装备"}
	eq[slot] = ""
	pc["equipment"] = eq
	add_item(cur, 1)
	return {"ok": true, "msg": "已卸下%s" % cur}

# 当前装备总攻防
static func equipment_stats() -> Dictionary:
	var stats := {"atk": 0, "def": 0}
	var pc: Dictionary = EntityData.player_character
	var eq: Dictionary = pc.get("equipment", {})
	for slot in EQUIP_SLOTS:
		var e: Dictionary = EQUIPMENT.get(String(eq.get(slot, "")), {})
		if e.is_empty():
			continue
		stats["atk"] += int(e.get("atk", 0))
		stats["def"] += int(e.get("def", 0))
		if String(eq.get(slot, "")) == "玄金剑":
			stats["atk"] += 3  # 金道契合（见 EQUIPMENT 描述）
	return stats

# ──────────────────── 空窍（体内元海） ────────────────────
# 空窍蛊虫容量：元海成数 × 2 只
static func kongqiao_capacity(qualification: Dictionary) -> int:
	return int(qualification.get("yuanhai", 0)) * 2

# 真元上限：元海成数 × 50
static func zhenyuan_max(qualification: Dictionary) -> int:
	return int(qualification.get("yuanhai", 0)) * 50

# 当前真元
static func zhenyuan() -> int:
	var pc: Dictionary = EntityData.player_character
	return int(pc.get("kongqiao", {}).get("zhenyuan", 0))

# 当前空窍已收蛊虫数（slot == 空窍）
static func kongqiao_used() -> int:
	var used := 0
	for b in EntityData.player_character.get("gu_beasts", {}).values():
		if b is Dictionary and b.get("slot", "kongqiao") == "kongqiao":
			used += int(b.get("count", 0))
	return used

# 蛊虫位置：kongqiao（空窍内）/ hand（手上）/ shoulder（肩上）
static func gu_slot(beast: Dictionary) -> String:
	return String(beast.get("slot", "kongqiao"))

# 切换蛊虫位置（手上/肩上各限 1 只；收空窍受容量限制；其余蛊须先在空窍才能外放）
static func set_gu_slot(gu_name: String, new_slot: String) -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	var beasts: Dictionary = pc.get("gu_beasts", {})
	if not beasts.has(gu_name):
		return {"ok": false, "msg": "没有这只蛊虫"}
	var b: Dictionary = beasts[gu_name] if beasts[gu_name] is Dictionary else {"count": int(beasts[gu_name])}
	var count: int = int(b.get("count", 0))
	if count <= 0:
		return {"ok": false, "msg": "蛊虫数量为零"}
	var cur: String = gu_slot(b)
	if cur == new_slot:
		return {"ok": false, "msg": "蛊虫已在此处"}
	var qual: Dictionary = pc.get("qualification", {})
	match new_slot:
		"kongqiao":
			var used := kongqiao_used()
			var cap: int = kongqiao_capacity(qual)
			if used + count > cap:
				return {"ok": false, "msg": "空窍已满（%d/%d），放不下%d只" % [used, cap, count]}
		"hand", "shoulder":
			# 身外限 1 只：该位置已有别的蛊则拒绝
			for name in beasts:
				if name == gu_name:
					continue
				var o: Dictionary = beasts[name] if beasts[name] is Dictionary else {"count": int(beasts[name])}
				if gu_slot(o) == new_slot and int(o.get("count", 0)) > 0:
					return {"ok": false, "msg": "%s已占%s，需先收回空窍" % [name, "手上" if new_slot == "hand" else "肩上"]}
		_:
			return {"ok": false, "msg": "未知位置"}
	b["slot"] = new_slot
	beasts[gu_name] = b
	pc["gu_beasts"] = beasts
	return {"ok": true, "msg": "%s已%s" % [gu_name, _slot_name(new_slot)]}

static func _slot_name(slot: String) -> String:
	match slot:
		"kongqiao": return "收入空窍"
		"hand": return "拿在手上"
		"shoulder": return "放在肩上"
	return slot

# ──────────────────── 物品栏（随身之物） ────────────────────
const BASE_INVENTORY_SLOTS := 10
const SLOTS_PER_BAG := 5

# 物品栏上限：10 + 额外背包×5
static func inventory_max(pc: Dictionary = {}) -> int:
	if pc.is_empty():
		pc = EntityData.player_character
	var inv: Dictionary = pc.get("inventory", {})
	return BASE_INVENTORY_SLOTS + int(inv.get("extra_bags", 0)) * SLOTS_PER_BAG

# 当前物品栏占用格数（不同物品种类计数）
static func inventory_used(pc: Dictionary = {}) -> int:
	if pc.is_empty():
		pc = EntityData.player_character
	return int(pc.get("inventory", {}).get("items", {}).size())

# 加物品（可叠加同种）：返回 {"ok", "msg"}
static func add_item(item_name: String, count: int = 1) -> Dictionary:
	if count <= 0:
		return {"ok": false, "msg": "数量无效"}
	var pc: Dictionary = EntityData.player_character
	var inv: Dictionary = pc.get("inventory", {})
	var items: Dictionary = inv.get("items", {})
	var max_slots: int = inventory_max(pc)
	if not items.has(item_name) and items.size() >= max_slots:
		return {"ok": false, "msg": "物品栏已满（%d/%d）" % [items.size(), max_slots]}
	items[item_name] = int(items.get(item_name, 0)) + count
	inv["items"] = items
	pc["inventory"] = inv
	return {"ok": true, "msg": "获得%s×%d" % [item_name, count]}

# 扣物品：返回 {"ok", "msg"}；不足则失败
static func remove_item(item_name: String, count: int = 1) -> Dictionary:
	if count <= 0:
		return {"ok": false, "msg": "数量无效"}
	var pc: Dictionary = EntityData.player_character
	var inv: Dictionary = pc.get("inventory", {})
	var items: Dictionary = inv.get("items", {})
	var cur: int = int(items.get(item_name, 0))
	if cur < count:
		return {"ok": false, "msg": "物品不足"}
	cur -= count
	if cur <= 0:
		items.erase(item_name)
	else:
		items[item_name] = cur
	inv["items"] = items
	pc["inventory"] = inv
	return {"ok": true, "msg": "消耗%s×%d" % [item_name, count]}

# 拥有额外背包数
static func extra_bags() -> int:
	return int(EntityData.player_character.get("inventory", {}).get("extra_bags", 0))

# 获得一个额外背包（物品栏 +5 格）
static func gain_bag() -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	var inv: Dictionary = pc.get("inventory", {})
	inv["extra_bags"] = int(inv.get("extra_bags", 0)) + 1
	pc["inventory"] = inv
	return {"ok": true, "msg": "获得额外背包，物品栏扩容至%d格" % inventory_max(pc)}

# ──────────────────── 战力（接入切磋） ────────────────────
# 玩家总战力 = 修为战力 + 装备攻防 + 手上/肩上蛊虫加成（金道蛊更契合）
# 返回修为战力之外的加成 {"atk", "def"}
static func combat_bonus() -> Dictionary:
	var bonus := {"atk": 0, "def": 0}
	var eq := equipment_stats()
	bonus["atk"] += int(eq.get("atk", 0))
	bonus["def"] += int(eq.get("def", 0))
	# 手上/肩上蛊：手上持攻（金道攻+转数×3，其余+转数×2）；肩上主守（防+转数×2）
	for name in EntityData.player_character.get("gu_beasts", {}):
		var b: Dictionary = EntityData.player_character["gu_beasts"][name] if EntityData.player_character["gu_beasts"][name] is Dictionary else {"count": int(EntityData.player_character["gu_beasts"][name])}
		var slot: String = gu_slot(b)
		if slot != "hand" and slot != "shoulder":
			continue
		var gu_realm: int = GuHunger.current_realm(name, b)
		var path: String = GuCatalog.path(name)
		var atk: int = gu_realm * (3 if path == "金道" else 2) if slot == "hand" else 0
		var def: int = gu_realm * 2 if slot == "shoulder" else 0
		bonus["atk"] += atk
		bonus["def"] += def
	return bonus

# 玩家总战力（修为 + 装备 + 蛊虫）
static func player_battle_power() -> float:
	var pc: Dictionary = EntityData.player_character
	var bp: float = CultivationSystem.battle_power(pc.get("cultivation", {}))
	var cb := combat_bonus()
	return bp + float(int(cb.get("atk", 0)) + int(cb.get("def", 0)))
