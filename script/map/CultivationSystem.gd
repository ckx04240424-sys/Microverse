class_name CultivationSystem
## CultivationSystem.gd - 修炼体系（静态工具）
## 修为模型：转数（realm 0=凡人,1-9转）+ 阶段（stage 初阶/中阶/高阶/巅峰）+ 流派（path）
## 流派唯一数据源：PathSystem（worldview/data/schools.json），rare/unique 流派不参与随机。
## 固定角色修为取 FIXED_CULTIVATION，随机 NPC 按职业随机，修为随存档保存。

# 转数名称（索引即转数，0 为凡人）
const REALMS = [
	"凡人", "一转", "二转", "三转", "四转", "五转",
	"六转", "七转", "八转", "九转",
]

# 阶段
const STAGES = ["初阶", "中阶", "高阶", "巅峰"]

# 玩家可修炼上限：一转至六转，每转分初阶/中阶/高阶/巅峰四境（六转巅峰为修行之巅）
# 世界观：天宝城立族三百余年，四转断层仅族长一人，五转以上是供奉/外界大能；玩家作为嫡传子弟可一路修至六转
const MAX_PLAYER_REALM := 6

# 阶段经验表（转数 -> [初阶, 中阶, 高阶, 巅峰]，1~6 转）—— 修行艰难，越往上越是天堑
const STAGE_XP = {
	1: [800, 1400, 2000, 2600],
	2: [1600, 2400, 3200, 4000],
	3: [3200, 4600, 6000, 7400],
	4: [5600, 7600, 9600, 11600],
	5: [9000, 12000, 15000, 18000],
	6: [13500, 17400, 21300, 25200],
}

# 固定角色修为（嬴家八人，与 CharacterPersonality 职位一致）
# stage: 0初阶 1中阶 2高阶 3巅峰
const FIXED_CULTIVATION = {
	"嬴渊": {"realm": 4, "stage": 1, "path": "金道"},   # 四转中阶金道
	"嬴战": {"realm": 3, "stage": 3, "path": "金道"},   # 三转巅峰金道
	"嬴武": {"realm": 3, "stage": 3, "path": "金道"},   # 三转巅峰金道（兼修剑道）
	"嬴富": {"realm": 3, "stage": 1, "path": "金道"},   # 三转中阶金道
	"嬴仲": {"realm": 3, "stage": 2, "path": "金道"},   # 三转高阶金道
	"嬴器": {"realm": 3, "stage": 2, "path": "金道"},   # 三转高阶金道（兼修炼道）
	"嬴谷": {"realm": 3, "stage": 1, "path": "金道"},   # 三转中阶金道（兼修食道）
	"嬴草": {"realm": 3, "stage": 1, "path": "金道"},   # 三转中阶金道（兼修木道，医堂治伤）
	"嬴礼": {"realm": 3, "stage": 1, "path": "金道"},   # 三转中阶金道（司礼外交）
}

# 职业 -> 修为范围（随机 NPC 用）
# min/max：转数范围；paths：主修流派池
const JOB_CULTIVATION = {
	"巡城卫":   {"min": 1, "max": 2, "paths": ["金道", "力道", "剑道"]},
	"矿工":     {"min": 0, "max": 1, "paths": ["金道", "土道"]},
	"蛊师学徒": {"min": 1, "max": 1, "paths": ["金道", "火道", "木道"]},
	"商贩":     {"min": 0, "max": 1, "paths": ["金道", "水道"]},
	"仆役":     {"min": 0, "max": 0, "paths": []},
	"铁匠":     {"min": 1, "max": 2, "paths": ["金道", "炼道"]},
	"郎中":     {"min": 1, "max": 2, "paths": ["木道"]},   # 木道主治疗（草木生机）
	"裁缝":     {"min": 0, "max": 1, "paths": ["金道", "木道"]},
}

# 修为 dict -> 显示字符串（"四转中阶金道" / "二转巅峰（未定道）" / "未入流（凡人）"）
static func describe(cult: Dictionary) -> String:
	var realm: int = int(cult.get("realm", 0))
	var stage: int = int(cult.get("stage", 1))
	var path: String = cult.get("path", "")
	if realm <= 0:
		return "未入流（凡人）"
	var s = REALMS[clamp(realm, 0, REALMS.size() - 1)] + STAGES[clamp(stage, 0, STAGES.size() - 1)]
	if path != "":
		s += path
	else:
		# 世界观：四五六转才正式定道，六转必选；此前为未定道
		s += "（未定道）"
	return s

# 按职业随机生成修为（随机 NPC 用）
static func random_for_job(job: String) -> Dictionary:
	var conf: Dictionary = JOB_CULTIVATION.get(job, {"min": 0, "max": 1, "paths": ["金道"]})
	var realm: int = randi_range(int(conf.get("min", 0)), int(conf.get("max", 1)))
	var stage: int = randi() % STAGES.size()
	var path := ""
	var paths: Array = conf.get("paths", [])
	if realm > 0:
		if paths.size() > 0:
			path = paths[randi() % paths.size()]
		else:
			# 未指定流派池的职业回退随机常见流派（rare/unique 需特殊途径，不参与随机）
			path = PathSystem.random_common_path()
	return {"realm": realm, "stage": stage, "path": path}

# 职位显示串：修为并入职位名（"巡城卫·二转中阶金道"；凡人则只显示职业）
static func describe_position(job: String, cult: Dictionary) -> String:
	var desc = describe(cult)
	if desc == "未入流（凡人）":
		return job
	return job + "·" + desc

# 修为比较：a 是否高于 b（用于后续突破/交手逻辑）
static func is_stronger(a: Dictionary, b: Dictionary) -> bool:
	var a_score: int = int(a.get("realm", 0)) * 10 + int(a.get("stage", 0))
	var b_score: int = int(b.get("realm", 0)) * 10 + int(b.get("stage", 0))
	return a_score > b_score

# 修为评分（连续数值，用于胜负判定加权）
static func power_score(cult: Dictionary) -> float:
	var realm: int = int(cult.get("realm", 0))
	var stage: int = int(cult.get("stage", 0))
	return realm * 100.0 + stage * 25.0

# 战力（战斗系统用；金道主修略强）
static func battle_power(cult: Dictionary) -> float:
	var bp := power_score(cult)
	if cult.get("path", "") == "金道":
		bp += 15.0
	return bp

# ==================== 修炼 / 突破数值 ====================
# 阶段（初阶→中阶→高阶→巅峰）修炼所需经验
static func stage_xp_needed(realm: int, stage: int) -> int:
	var list: Array = STAGE_XP.get(clamp(realm, 1, MAX_PLAYER_REALM), STAGE_XP[MAX_PLAYER_REALM])
	return int(list[clamp(stage, 0, 3)])

# 从当前阶段突破到下个阶段所需的经验（巅峰阶段则用于突破转数）
static func current_xp_needed(cult: Dictionary) -> int:
	var realm: int = int(cult.get("realm", 1))
	var stage: int = int(cult.get("stage", 0))
	if stage >= 3:
		return breakthrough_xp_needed(realm)
	return stage_xp_needed(realm, stage)

# 突破转数所需经验（巅峰 → 下一转）—— 1→2 四千，2→3 八千，3→4 一万六，4→5 三万二，5→6 六万四
static func breakthrough_xp_needed(realm: int) -> int:
	return 2000 * int(pow(2, clamp(realm, 1, 5)))

# 突破成功率（1转→2转为 60%，逐转锐减；三转→四转仅 15%，五转→六转仅 6%——天宝城三百年只有一个四转）
# 突破只靠经验圆满 + 成功率判定，不耗资源（低转未定道，不绑流派蛊材）
static func breakthrough_chance(realm: int) -> float:
	var rates := [0.6, 0.35, 0.15, 0.1, 0.06]
	return rates[clamp(realm - 1, 0, rates.size() - 1)]

# 打坐修炼一次消耗的资源（蛊虫辅助运转金气 + 元石）—— 修行耗资巨大
const CULTIVATE_COST := {"元石": 15, "蛊虫": 1}

# 打坐修炼一次获得的经验
static func cultivate_xp_gain(realm: int) -> int:
	return 30 + 20 * max(1, realm)

# 资源是否足够
static func has_resources(resources: Dictionary, cost: Dictionary) -> bool:
	for key in cost:
		if int(resources.get(key, 0)) < int(cost[key]):
			return false
	return true

# 扣除资源（返回实际扣除后的剩余资源）
static func deduct_resources(resources: Dictionary, cost: Dictionary) -> Dictionary:
	var out := resources.duplicate()
	for key in cost:
		out[key] = int(out.get(key, 0)) - int(cost[key])
	return out
