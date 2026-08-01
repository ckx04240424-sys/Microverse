extends RefCounted
class_name ThreatSystem
## ThreatSystem.gd - 家老威胁值数据库（静态库）
## 每个家老/族长对【每个角色】都暗中记着一个威胁值（0~100），只存于 AI 自己的数据库，
## 不显示在游戏界面上。威胁值越高，家老越可能出手"除去"此人。
## 判定 = 规则 + AI 混合：
##   - 规则端：事件（杀人/伤人/杀族中要员）按固定幅度自动累加（本类 notify）；
##   - AI 端：AIAgent 决策时把威胁值注入 LLM 上下文，由 AI 决定是否"出手惩戒"（选 3）。
## 存储：EntityData.fixed_characters[家老名]["threats"] = {目标名: 威胁值}，随存档保存。

const MAX_THREAT := 100

# 出手阈值：威胁值 ≥ 此值且被 AI 选中，家老才动用蛊虫
const STRIKE_THRESHOLD := 20

# 事件 → 涨幅（规则端基准；杀人凡人 1~2 点，伤族中要员重罚）
const EVENT_KILL_MORTAL := [1, 2]     # 杀凡人/无修为族人
const EVENT_KILL_FAMILY := [8, 15]    # 杀有修为的族人
const EVENT_KILL_ELDER := [20, 30]    # 杀家老/族长（天理难容）
const EVENT_HURT := [1, 1]            # 伤人（非致命）
const EVENT_OFFENSE := [2, 3]         # 冒犯家老（预留）

# 执法者（刑堂）对命案额外加码
const JUSTICE := "嬴武"
const JUSTICE_BONUS := 10

# 获取某家老对某目标的威胁值
static func get_threat(elder_name: String, target_name: String) -> int:
	if not EntityData.fixed_characters.has(elder_name):
		return 0
	var threats: Dictionary = EntityData.fixed_characters[elder_name].get("threats", {})
	return int(threats.get(target_name, 0))

# 抬高威胁值（0~100 封顶），返回当前值
static func raise(elder_name: String, target_name: String, points: int) -> int:
	if not EntityData.fixed_characters.has(elder_name):
		return 0
	var threats: Dictionary = EntityData.fixed_characters[elder_name].get("threats", {})
	threats[target_name] = clampi(int(threats.get(target_name, 0)) + points, 0, MAX_THREAT)
	EntityData.fixed_characters[elder_name]["threats"] = threats
	return threats[target_name]

# 清零（出手惩戒后了结）
static func reset(elder_name: String, target_name: String) -> void:
	if not EntityData.fixed_characters.has(elder_name):
		return
	var threats: Dictionary = EntityData.fixed_characters[elder_name].get("threats", {})
	threats[target_name] = 0
	EntityData.fixed_characters[elder_name]["threats"] = threats

# 降低威胁值（送礼消解戒心、和解等；不低于 0），返回当前值
static func reduce(elder_name: String, target_name: String, points: int) -> int:
	return raise(elder_name, target_name, -points)

# 家老当前威胁最高的目标（用于 AI 默认决策兜底）
static func highest_target(elder_name: String) -> Dictionary:
	if not EntityData.fixed_characters.has(elder_name):
		return {}
	var threats: Dictionary = EntityData.fixed_characters[elder_name].get("threats", {})
	var best_name := ""
	var best_val := 0
	for target in threats:
		var v: int = int(threats[target])
		if v > best_val:
			best_val = v
			best_name = String(target)
	if best_name == "":
		return {}
	return {"name": best_name, "value": best_val}

# 事件上报（规则端）：actor 做了某件事，所有家老对 actor 的威胁值按规则上涨。
# event 取值：kill（杀人，victim 传死者名）/ hurt（伤人，victim 传伤者名）/ offense
static func notify(event: String, actor_name: String, victim_name: String = "") -> void:
	for elder in EntityData.fixed_characters:
		var add := 0
		match event:
			"kill":
				if CombatSystem.is_elder(victim_name):
					add = randi_range(EVENT_KILL_ELDER[0], EVENT_KILL_ELDER[1])
				elif CombatSystem.is_mortal(victim_name):
					add = randi_range(EVENT_KILL_MORTAL[0], EVENT_KILL_MORTAL[1])
				else:
					add = randi_range(EVENT_KILL_FAMILY[0], EVENT_KILL_FAMILY[1])
				# 刑堂执法者对命案格外上心
				if elder == JUSTICE:
					add += JUSTICE_BONUS
			"hurt":
				add = randi_range(EVENT_HURT[0], EVENT_HURT[1])
			"offense":
				add = randi_range(EVENT_OFFENSE[0], EVENT_OFFENSE[1])
		if add <= 0:
			continue
		raise(elder, actor_name, add)

# 把某家老对目标的威胁值读成一句话（注入 AI prompt；AI 判断的上下文）
static func describe(elder_name: String, target_name: String) -> String:
	var v: int = get_threat(elder_name, target_name)
	if v <= 0:
		return "你对%s并无恶感" % target_name
	if v < STRIKE_THRESHOLD:
		return "你对%s怀有%d点戒心，此人行止需多留神" % [target_name, v]
	if v < 50:
		return "你对%s的威胁评估已达%d，若其再犯，你便忍不住出手惩戒" % [target_name, v]
	return "你对%s的威胁评估高达%d，此子不除，家族难安！" % [target_name, v]
