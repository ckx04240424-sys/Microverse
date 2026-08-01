extends RefCounted
class_name MarriageSystem
## MarriageSystem.gd - 证婚所婚配系统（静态库）
## 玩家 15 岁入城，可在南门内的证婚所（客堂家老嬴礼执礼）翻姻缘簿、定亲、拜堂完婚。
## 婚配对象 = 旁支散脉适婚子弟（散脉无房支字，不占字库；名字随机取自池）。
## 数据存玩家实体：marriage_pool（候选名单，首次打开固定）/ spouse_prospect（定亲对象）/ spouse（配偶）。
## 存档：EntityData 序列化自动带上 marriage_pool/spouse_prospect/spouse（字典字段直通）。

# 旁支散脉适婚子弟（无字无名无根，最易被收买的一支；婚入嬴家正好扎根）
# 候选池分男女：姻缘簿只显示玩家异性的适婚之人（女玩家→男性候选，男玩家→女性候选）
const MALE_POOL_NAMES := ["嬴安", "嬴康", "嬴泰", "嬴和", "嬴顺", "嬴祺", "嬴隆", "嬴刚", "嬴远", "嬴策"]
const FEMALE_POOL_NAMES := ["嬴宁", "嬴瑞", "嬴婉", "嬴兰", "嬴秀", "嬴娟", "嬴清", "嬴萱", "嬴蕊", "嬴巧"]
const POOL_SIZE := 4               # 姻缘簿候选人数
const BETROTHAL_COST := {"元石": 50}
const WEDDING_COST := {"元石": 100}
const BETROTHAL_XP := 40
const WEDDING_XP := 80
const WEDDING_ITEM := "婚书"

# 姻缘簿：首次翻开固定 4 位玩家异性的旁支散脉适婚子弟，之后不变（存玩家实体）
static func ledger() -> Array:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return []
	var gender: String = String(pc.get("gender", "男"))
	var pool_names := FEMALE_POOL_NAMES if gender == "男" else MALE_POOL_NAMES
	var pool: Array = pc.get("marriage_pool", [])
	if pool.is_empty():
		var names := pool_names.duplicate()
		names.shuffle()
		pool = names.slice(0, POOL_SIZE)
		pc["marriage_pool"] = pool
	return pool.duplicate()

# 定亲：选定对象 → 出媒礼 → 换庚帖（记下 spouse_prospect，得经验）
static func betroth(target: String) -> Dictionary:
	if EntityData.player_character.is_empty():
		return {"ok": false, "msg": "尚无身份"}
	var pc: Dictionary = EntityData.player_character
	if String(pc.get("spouse", "")) != "":
		return {"ok": false, "msg": "你已完婚，姻缘簿上再无你名"}
	var prospect: String = String(pc.get("spouse_prospect", ""))
	if prospect != "":
		return {"ok": false, "msg": "你已与%s定亲，可去拜堂完婚" % prospect}
	if not ledger().has(target):
		return {"ok": false, "msg": "姻缘簿上并无此人"}
	var res: Dictionary = pc.get("resources", {})
	if not CultivationSystem.has_resources(res, BETROTHAL_COST):
		return {"ok": false, "msg": "媒礼需 50 元石，囊中羞涩"}
	pc["resources"] = CultivationSystem.deduct_resources(res, BETROTHAL_COST)
	pc["spouse_prospect"] = target
	pc["xp"] = int(pc.get("xp", 0)) + BETROTHAL_XP
	return {"ok": true, "msg": "你与%s换了庚帖、定了亲事，两家结好，修为经验 +%d" % [target, BETROTHAL_XP]}

# 完婚：需已定亲 → 出聘礼 → 拜堂 → 婚书入怀
static func wed() -> Dictionary:
	if EntityData.player_character.is_empty():
		return {"ok": false, "msg": "尚无身份"}
	var pc: Dictionary = EntityData.player_character
	var prospect: String = String(pc.get("spouse_prospect", ""))
	if prospect == "":
		return {"ok": false, "msg": "尚未定亲，拜不了堂"}
	var res: Dictionary = pc.get("resources", {})
	if not CultivationSystem.has_resources(res, WEDDING_COST):
		return {"ok": false, "msg": "聘礼需 100 元石，再攒些日子"}
	pc["resources"] = CultivationSystem.deduct_resources(res, WEDDING_COST)
	pc["spouse"] = prospect
	pc["spouse_prospect"] = ""
	pc["xp"] = int(pc.get("xp", 0)) + WEDDING_XP
	InventorySystem.add_item(WEDDING_ITEM, 1)
	return {"ok": true, "msg": "一拜天地、二拜高堂，你与%s拜堂成亲，婚书入怀，修为经验 +%d" % [prospect, WEDDING_XP]}

# 婚姻状态文本（证婚所面板 / 提示用）
static func describe() -> String:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return "尚无身份"
	var spouse: String = String(pc.get("spouse", ""))
	var prospect: String = String(pc.get("spouse_prospect", ""))
	if spouse != "":
		return "你已与%s结为夫妻，婚书在怀，鸳鸯成双。" % spouse
	if prospect != "":
		return "你已与%s定亲，只差一场拜堂（聘礼 100 元石）。" % prospect
	var gender: String = String(pc.get("gender", "男"))
	var suitor_word := "公子" if gender == "女" else "女郎"
	return "你尚未议亲。姻缘簿上记着城中适婚的旁支散脉%s，可择一人定亲。" % suitor_word
