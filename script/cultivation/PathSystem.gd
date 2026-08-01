extends RefCounted
class_name PathSystem
## PathSystem.gd - 流派系统（真实数据：worldview/data/schools.json）
## 34 个常见流派。每个流派 = 主题色/亮色 + 特效风格 + 稀有度 + 简述。
## rarity: common 常见 / rare 稀有（需特殊途径获取）/ unique 唯一（全图仅一处传承）
## 一套特效引擎按配置驱动全部流派，五行相克影响切磋胜率。

# 流派 -> 配置
# effect: beam 光束冲击（攻伐类）/ particle 粒子爆发（其他）
const PATHS = {
	# ── 五行 ──
	"金道": {"color": Color(1.0, 0.82, 0.28), "light": Color(1.0, 0.93, 0.55), "effect": "beam", "rarity": "common", "desc": "金属锋锐，专破防御"},
	"木道": {"color": Color(0.42, 0.82, 0.42), "light": Color(0.7, 0.95, 0.6), "effect": "particle", "rarity": "common", "desc": "草木生机，缠困治疗"},
	"水道": {"color": Color(0.35, 0.62, 0.95), "light": Color(0.65, 0.85, 1.0), "effect": "particle", "rarity": "common", "desc": "柔水多变，可攻可守"},
	"火道": {"color": Color(0.95, 0.42, 0.18), "light": Color(1.0, 0.7, 0.35), "effect": "particle", "rarity": "common", "desc": "烈焰焚天，正面对抗强势"},
	"土道": {"color": Color(0.75, 0.58, 0.34), "light": Color(0.9, 0.78, 0.55), "effect": "particle", "rarity": "common", "desc": "厚土镇守，防御困敌"},
	# ── 攻伐 ──
	"力道": {"color": Color(0.85, 0.3, 0.22), "light": Color(1.0, 0.6, 0.5), "effect": "beam", "rarity": "common", "desc": "肉身极致，近战无敌"},
	"剑道": {"color": Color(0.85, 0.88, 0.95), "light": Color(1.0, 1.0, 1.0), "effect": "beam", "rarity": "common", "desc": "以剑为媒，单体杀伤极致"},
	"刀道": {"color": Color(0.55, 0.6, 0.75), "light": Color(0.8, 0.85, 0.95), "effect": "beam", "rarity": "common", "desc": "大刀阔斧，霸气磅礴"},
	"兵道": {"color": Color(0.6, 0.65, 0.7), "light": Color(0.85, 0.88, 0.9), "effect": "beam", "rarity": "common", "desc": "万兵归宗，团战优势"},
	"气道": {"color": Color(0.7, 0.85, 0.9), "light": Color(0.9, 0.97, 1.0), "effect": "beam", "rarity": "common", "desc": "借天地元气，与自然共鸣"},
	"雷道": {"color": Color(0.85, 0.55, 1.0), "light": Color(1.0, 0.85, 1.0), "effect": "beam", "rarity": "common", "desc": "雷霆爆发，速度极快"},
	"风道": {"color": Color(0.55, 0.8, 0.75), "light": Color(0.8, 1.0, 0.95), "effect": "beam", "rarity": "common", "desc": "疾风迅捷，范围广阔"},
	"音道": {"color": Color(0.95, 0.5, 0.75), "light": Color(1.0, 0.7, 0.9), "effect": "particle", "rarity": "common", "desc": "音波攻心，可攻可惑"},
	"冰道": {"color": Color(0.6, 0.85, 1.0), "light": Color(0.85, 0.95, 1.0), "effect": "beam", "rarity": "common", "desc": "冻结冰封，凝固万物"},
	"光道": {"color": Color(1.0, 0.95, 0.7), "light": Color(1.0, 1.0, 0.9), "effect": "beam", "rarity": "common", "desc": "光耀侦查，特殊攻伐"},
	"暗道": {"color": Color(0.3, 0.25, 0.4), "light": Color(0.6, 0.55, 0.75), "effect": "particle", "rarity": "common", "desc": "潜行暗杀，暗处无敌"},
	"影道": {"color": Color(0.4, 0.4, 0.5), "light": Color(0.7, 0.7, 0.85), "effect": "particle", "rarity": "common", "desc": "控影遁形，影遁无踪"},
	"骨道": {"color": Color(0.85, 0.82, 0.72), "light": Color(1.0, 0.98, 0.9), "effect": "particle", "rarity": "common", "desc": "控骨御骸，攻防一体"},
	"毒道": {"color": Color(0.55, 0.8, 0.3), "light": Color(0.8, 1.0, 0.6), "effect": "particle", "rarity": "common", "desc": "用毒奇诡，常破常规防御"},
	"血道": {"color": Color(0.8, 0.15, 0.15), "light": Color(1.0, 0.45, 0.4), "effect": "particle", "rarity": "common", "desc": "以血换力，魔道之属"},
	"幻道": {"color": Color(0.85, 0.6, 0.9), "light": Color(1.0, 0.8, 0.95), "effect": "particle", "rarity": "common", "desc": "幻象迷心，真假难辨"},
	# ── 特殊 ──
	"魂道": {"color": Color(0.45, 0.5, 0.95), "light": Color(0.7, 0.75, 1.0), "effect": "particle", "rarity": "common", "desc": "魂魄攻伐，噬魂斩魂"},
	"智道": {"color": Color(0.4, 0.6, 0.95), "light": Color(0.7, 0.85, 1.0), "effect": "particle", "rarity": "common", "desc": "推算预知，算无遗策"},
	"运道": {"color": Color(0.95, 0.7, 0.3), "light": Color(1.0, 0.85, 0.55), "effect": "particle", "rarity": "common", "desc": "掌控气运，逢凶化吉"},
	"律道": {"color": Color(0.9, 0.85, 0.6), "light": Color(1.0, 0.97, 0.8), "effect": "particle", "rarity": "common", "desc": "规则束缚，以律克敌"},
	"宇道": {"color": Color(0.25, 0.35, 0.7), "light": Color(0.55, 0.65, 1.0), "effect": "particle", "rarity": "common", "desc": "掌控空间，传送折叠"},
	"变化道": {"color": Color(0.6, 0.7, 1.0), "light": Color(0.85, 0.9, 1.0), "effect": "particle", "rarity": "common", "desc": "一道映万道，化万物"},
	"梦道": {"color": Color(0.65, 0.5, 0.95), "light": Color(0.85, 0.75, 1.0), "effect": "particle", "rarity": "common", "desc": "以梦炼蛊，幻梦入道"},
	"阵道": {"color": Color(0.3, 0.7, 0.7), "light": Color(0.6, 0.95, 0.9), "effect": "particle", "rarity": "common", "desc": "蛊阵叠加，威能倍增"},
	"人道": {"color": Color(0.95, 0.78, 0.5), "light": Color(1.0, 0.9, 0.7), "effect": "particle", "rarity": "rare", "desc": "人气所向，需特殊途径得传"},
	"偷道": {"color": Color(0.35, 0.45, 0.3), "light": Color(0.6, 0.75, 0.5), "effect": "particle", "rarity": "unique", "desc": "盗天魔尊独传，全图仅一处"},
	# ── 辅助 ──
	"炼道": {"color": Color(0.6, 0.45, 0.9), "light": Color(0.8, 0.7, 1.0), "effect": "particle", "rarity": "common", "desc": "炼制蛊虫，无炼则无蛊"},
	"丹道": {"color": Color(0.9, 0.55, 0.3), "light": Color(1.0, 0.8, 0.55), "effect": "particle", "rarity": "common", "desc": "炼丹济世，配方火候"},
	"食道": {"color": Color(0.9, 0.7, 0.45), "light": Color(1.0, 0.85, 0.65), "effect": "particle", "rarity": "common", "desc": "丹食之道，濒临泯灭"},
	"奴道": {"color": Color(0.6, 0.5, 0.3), "light": Color(0.85, 0.75, 0.55), "effect": "particle", "rarity": "common", "desc": "驭兽为兵，兽群制胜"},
}

# 流派 -> 专属蛊材（炼制/突破该流派所需的核心蛊材，蛊真人风命名）
# 每个流派蛊材对应一条修行主线：突破转数需献祭自身流派蛊材
const GU_MATERIALS = {
	# 五行
	"金道": "铁壁蛊",
	"木道": "青藤蛊",
	"水道": "柔水蛊",
	"火道": "赤焰蛊",
	"土道": "厚土蛊",
	# 攻伐
	"力道": "蛮牛蛊",
	"剑道": "锋刃蛊",
	"刀道": "开山蛊",
	"兵道": "万兵蛊",
	"气道": "元息蛊",
	"雷道": "紫雷蛊",
	"风道": "疾风蛊",
	"音道": "迷音蛊",
	"冰道": "玄冰蛊",
	"光道": "曜光蛊",
	"暗道": "玄影蛊",
	"影道": "遁影蛊",
	"骨道": "白骨蛊",
	"毒道": "蚀毒蛊",
	"血道": "血煞蛊",
	"幻道": "幻心蛊",
	# 特殊
	"魂道": "摄魂蛊",
	"智道": "天机蛊",
	"运道": "气运蛊",
	"律道": "律法蛊",
	"宇道": "虚空蛊",
	"变化道": "万象蛊",
	"梦道": "梦蝶蛊",
	"阵道": "阵基蛊",
	"人道": "人气蛊",
	"偷道": "盗天蛊",
	# 辅助
	"炼道": "炉火蛊",
	"丹道": "丹火蛊",
	"食道": "食香蛊",
	"奴道": "驭兽蛊",
}

# 流派分组（出生选择界面用）：五行 / 攻伐 / 特殊 / 辅助
const PATH_GROUPS = {
	"金道": "五行", "木道": "五行", "水道": "五行", "火道": "五行", "土道": "五行",
	"力道": "攻伐", "剑道": "攻伐", "刀道": "攻伐", "兵道": "攻伐", "气道": "攻伐",
	"雷道": "攻伐", "风道": "攻伐", "音道": "攻伐", "冰道": "攻伐", "光道": "攻伐",
	"暗道": "攻伐", "影道": "攻伐", "骨道": "攻伐", "毒道": "攻伐", "血道": "攻伐",
	"幻道": "攻伐",
	"魂道": "特殊", "智道": "特殊", "运道": "特殊", "律道": "特殊", "宇道": "特殊",
	"变化道": "特殊", "梦道": "特殊", "阵道": "特殊", "人道": "特殊", "偷道": "特殊",
	"炼道": "辅助", "丹道": "辅助", "食道": "辅助", "奴道": "辅助",
}

# 五行相克：key 克 value（切磋时克制方获得胜率加成）
const COUNTERS = {
	"金道": "木道",
	"木道": "土道",
	"土道": "水道",
	"水道": "火道",
	"火道": "金道",
}

const COUNTER_BONUS := 0.18

# 流派数据（缺失时回退金道）
static func get_path_data(path: String) -> Dictionary:
	return PATHS.get(path, PATHS["金道"])

# 主题色
static func color(path: String) -> Color:
	return get_path_data(path).get("color", PATHS["金道"]["color"])

# 亮色（粒子用）
static func light(path: String) -> Color:
	return get_path_data(path).get("light", PATHS["金道"]["light"])

# 特效风格
static func effect_style(path: String) -> String:
	return get_path_data(path).get("effect", "particle")

# 稀有度
static func rarity(path: String) -> String:
	return get_path_data(path).get("rarity", "common")

# 简述
static func desc(path: String) -> String:
	return get_path_data(path).get("desc", "")

# 专属蛊材（炼制/突破该流派所需的核心蛊材）
static func gu_material(path: String) -> String:
	return GU_MATERIALS.get(path, GU_MATERIALS["金道"])

# 流派分组（出生选择界面用）
static func group(path: String) -> String:
	return PATH_GROUPS.get(path, "其他")

# 出生可选流派池（common；rare/unique 需特殊途径，不可出生直选）
static func common_paths() -> Array:
	var out := []
	for p in PATHS:
		if PATHS[p].get("rarity", "common") == "common":
			out.append(p)
	return out

# 相性加成：attacker 对 defender 是否克制
static func counter_bonus(attacker: String, defender: String) -> float:
	if COUNTERS.get(attacker, "") == defender:
		return COUNTER_BONUS
	return 0.0

# 随机流派（普通 NPC 用，rare/unique 不参与随机）
static func random_common_path() -> String:
	var pool := []
	for p in PATHS:
		if PATHS[p].get("rarity", "common") == "common":
			pool.append(p)
	return pool[randi() % pool.size()]
