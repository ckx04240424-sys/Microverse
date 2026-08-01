extends Node
## GuAlchemy.gd - 炼蛊系统（Autoload）
## 世界观：炼蛊如炼丹，配方是千百次试错"试"出来的，没有现成天书；纵有配方也有成功几率。
## 两种炼法：
##   法一「蛊引合炼」：以低品蛊虫为引 + 蛊材，成功率稳，但需二转以上方能压住蛊性（二转以下蛊引反噬）。
##   法二「纯材孤炼」：全以蛊材堆炼，不需蛊引，成功率大幅折损（×0.45）。
## 成功率 = 多因子复合：基础 × 炼法 × 修为压制 × 流派契合 × 工堂地利 × 配方悟透 × 连败保底 × 资质 × 天时扰动。
## 配方试炼：每次炼蛊（成败皆可）积累试炼进度，进度满 100 配方"悟透"（显示完整材料、成功率回升）。

# ── 蛊材表（道具：金砂/铁矿石/蛊麦/药材/蛊虫 即蛊市商品，可市购；庚金砂为稀世材料） ──
const MATERIALS = {
	"金砂":   {"kind": "矿", "desc": "黑铁山金沙矿粉，金道蛊通用引料", "price": 12},
	"铁矿石": {"kind": "矿", "desc": "黑铁山原矿石，铁性蛊材", "price": 5},
	"蛊麦":   {"kind": "粮", "desc": "蛊麦，温养蛊虫与催熟之用", "price": 3},
	"药材":   {"kind": "药", "desc": "白秋原药草，药性蛊材", "price": 8},
	"蛊虫":   {"kind": "虫", "desc": "未祭炼的普通蛊虫，可作炼蛊之引", "price": 30},
	"庚金砂": {"kind": "矿", "desc": "庚金粉末，金道高品蛊引，矿脉深处方有", "price": 300},
}

# ── 蛊虫配方表（蛊名 -> 配方）共 92 种（86 一/二转 + 4 三转 + 2 四转；特殊不入品不可炼）
# m: 法一主材（另需蛊虫×1 作引）   p: 法二纯蛊材   b: 法一基础成功率（法二 = b×0.45）
# 配材按流派：金/兵/剑→铁矿石金砂，木/毒→药材蛊麦，食/水→蛊麦药材，风→药材金砂，火→金砂蛊麦，土→蛊麦铁矿石，音/律→药材金砂，运→金砂药材，蛊兽→蛊麦药材
const RECIPES = {
	# ════════ 一转蛊（40） ════════
	"玄金蛊":   {"m": {"金砂": 2, "铁矿石": 1}, "p": {"金砂": 3, "蛊麦": 2}, "b": 0.62},
	"铜皮蛊":   {"m": {"铁矿石": 2, "蛊麦": 1}, "p": {"铁矿石": 4, "蛊麦": 2}, "b": 0.58},
	"砺锋蛊":   {"m": {"金砂": 1, "铁矿石": 2}, "p": {"金砂": 2, "铁矿石": 3}, "b": 0.60},
	"牵引蛊":   {"m": {"金砂": 3},             "p": {"金砂": 5, "蛊麦": 2}, "b": 0.56},
	"铁线蛊":   {"m": {"铁矿石": 3},           "p": {"铁矿石": 5, "药材": 1}, "b": 0.55},
	"鸣铁蛊":   {"m": {"金砂": 2, "药材": 1},  "p": {"金砂": 3, "药材": 2}, "b": 0.54},
	"碎岩蛊":   {"m": {"铁矿石": 2, "金砂": 1}, "p": {"铁矿石": 4, "蛊麦": 2}, "b": 0.56},
	"熔渣蛊":   {"m": {"铁矿石": 2, "药材": 1}, "p": {"铁矿石": 3, "药材": 2}, "b": 0.54},
	"秤砣蛊":   {"m": {"金砂": 2, "铁矿石": 1}, "p": {"铁矿石": 3, "蛊麦": 2}, "b": 0.53},
	"凿岩蛊":   {"m": {"铁矿石": 3},           "p": {"铁矿石": 4, "药材": 2}, "b": 0.55},
	"铁刷蛊":   {"m": {"铁矿石": 2},           "p": {"铁矿石": 4, "蛊麦": 1}, "b": 0.52},
	"磨盘蛊":   {"m": {"铁矿石": 2, "金砂": 1}, "p": {"铁矿石": 4, "蛊麦": 2}, "b": 0.54},
	"砂轮蛊":   {"m": {"铁矿石": 2, "金砂": 1}, "p": {"铁矿石": 3, "药材": 2}, "b": 0.53},
	"铁钉蛊":   {"m": {"铁矿石": 2},           "p": {"铁矿石": 4, "金砂": 1}, "b": 0.52},
	"绊索蛊":   {"m": {"铁矿石": 2, "药材": 1}, "p": {"铁矿石": 3, "药材": 2}, "b": 0.51},
	"锁链蛊":   {"m": {"铁矿石": 3, "药材": 1}, "p": {"铁矿石": 5, "药材": 2}, "b": 0.55},
	"斗升蛊":   {"m": {"金砂": 2},             "p": {"金砂": 4, "蛊麦": 1}, "b": 0.52},
	"筹码蛊":   {"m": {"金砂": 2, "蛊麦": 1},  "p": {"金砂": 3, "蛊麦": 2}, "b": 0.51},
	"火折蛊":   {"m": {"金砂": 1, "蛊麦": 2},  "p": {"金砂": 2, "蛊麦": 4}, "b": 0.52},
	"田蚯蛊":   {"m": {"蛊麦": 2, "药材": 1},  "p": {"蛊麦": 4, "药材": 1}, "b": 0.52},
	"驱雀蛊":   {"m": {"蛊麦": 2},             "p": {"蛊麦": 4, "药材": 1}, "b": 0.51},
	"采药蛊":   {"m": {"药材": 2, "蛊麦": 1},  "p": {"药材": 3, "蛊麦": 2}, "b": 0.55},
	"止血蛊":   {"m": {"药材": 3},             "p": {"药材": 5, "蛊麦": 1}, "b": 0.56},
	"凉血蛊":   {"m": {"药材": 3, "蛊麦": 1},  "p": {"药材": 4, "蛊麦": 3}, "b": 0.54},
	"锄头蛊":   {"m": {"蛊麦": 2, "铁矿石": 1}, "p": {"蛊麦": 3, "铁矿石": 2}, "b": 0.51},
	"醒神蛊":   {"m": {"药材": 2, "蛊麦": 2},  "p": {"药材": 3, "蛊麦": 3}, "b": 0.54},
	"热羹蛊":   {"m": {"蛊麦": 3},             "p": {"蛊麦": 5, "药材": 1}, "b": 0.53},
	"保鲜蛊":   {"m": {"蛊麦": 3, "药材": 1},  "p": {"蛊麦": 5, "药材": 2}, "b": 0.53},
	"驱虫蛊":   {"m": {"蛊麦": 2, "药材": 1},  "p": {"蛊麦": 3, "药材": 2}, "b": 0.51},
	"暖手蛊":   {"m": {"蛊麦": 2, "金砂": 1},  "p": {"蛊麦": 3, "金砂": 2}, "b": 0.50},
	"烽烟蛊":   {"m": {"药材": 2, "金砂": 1},  "p": {"药材": 3, "金砂": 2, "蛊麦": 1}, "b": 0.54},
	"号角蛊":   {"m": {"药材": 2, "蛊麦": 2},  "p": {"药材": 3, "蛊麦": 4}, "b": 0.55},
	"报时蛊":   {"m": {"金砂": 2, "药材": 1},  "p": {"金砂": 3, "药材": 2}, "b": 0.53},
	"夜光蛊":   {"m": {"蛊麦": 2, "药材": 2},  "p": {"蛊麦": 3, "药材": 3}, "b": 0.54},
	"指路蛊":   {"m": {"药材": 2, "蛊麦": 2},  "p": {"药材": 3, "蛊麦": 3}, "b": 0.52},
	"辟尘蛊":   {"m": {"蛊麦": 2, "铁矿石": 1}, "p": {"蛊麦": 3, "铁矿石": 2}, "b": 0.51},
	"和声蛊":   {"m": {"药材": 2, "蛊麦": 1},  "p": {"药材": 3, "蛊麦": 3}, "b": 0.53},
	"留声蛊":   {"m": {"药材": 3, "蛊麦": 2},  "p": {"药材": 4, "蛊麦": 3}, "b": 0.55},
	"仪仗蛊":   {"m": {"金砂": 2, "药材": 1},  "p": {"金砂": 3, "药材": 2, "蛊麦": 1}, "b": 0.52},
	"账目蛊":   {"m": {"金砂": 2, "蛊麦": 2},  "p": {"金砂": 3, "蛊麦": 3}, "b": 0.53},
	# ════════ 二转蛊（46） ════════
	"噬矿蛊":   {"m": {"铁矿石": 4, "金砂": 2}, "p": {"铁矿石": 7, "金砂": 4, "蛊麦": 3}, "b": 0.40},
	"锻铁蛊":   {"m": {"铁矿石": 5, "药材": 2}, "p": {"铁矿石": 8, "药材": 3, "蛊麦": 3}, "b": 0.38},
	"算盘蛊":   {"m": {"金砂": 4, "铁矿石": 2}, "p": {"金砂": 6, "铁矿石": 4, "蛊麦": 3}, "b": 0.37},
	"铁蒺藜蛊": {"m": {"铁矿石": 5, "金砂": 3}, "p": {"铁矿石": 8, "金砂": 5, "蛊麦": 3}, "b": 0.35},
	"淬火蛊":   {"m": {"铁矿石": 4, "金砂": 3}, "p": {"铁矿石": 7, "金砂": 5, "药材": 2}, "b": 0.38},
	"百锻蛊":   {"m": {"铁矿石": 6, "金砂": 3}, "p": {"铁矿石": 9, "金砂": 5, "药材": 3}, "b": 0.36},
	"铸模蛊":   {"m": {"铁矿石": 5, "金砂": 2}, "p": {"铁矿石": 8, "金砂": 4, "蛊麦": 3}, "b": 0.36},
	"铣刃蛊":   {"m": {"铁矿石": 5, "金砂": 4}, "p": {"铁矿石": 8, "金砂": 6, "药材": 2}, "b": 0.34},
	"焊甲蛊":   {"m": {"铁矿石": 5, "药材": 3}, "p": {"铁矿石": 8, "药材": 4, "蛊麦": 3}, "b": 0.36},
	"磁针蛊":   {"m": {"金砂": 5, "铁矿石": 2}, "p": {"金砂": 7, "铁矿石": 4, "蛊麦": 3}, "b": 0.35},
	"金刚蛊":   {"m": {"铁矿石": 6, "金砂": 3, "药材": 2}, "p": {"铁矿石": 9, "金砂": 5, "药材": 3}, "b": 0.33},
	"铁骨蛊":   {"m": {"铁矿石": 6, "药材": 3}, "p": {"铁矿石": 9, "药材": 5, "蛊麦": 3}, "b": 0.34},
	"箭羽蛊":   {"m": {"铁矿石": 4, "金砂": 4}, "p": {"铁矿石": 7, "金砂": 6, "蛊麦": 3}, "b": 0.35},
	"锁子甲蛊": {"m": {"铁矿石": 7, "金砂": 3}, "p": {"铁矿石": 10, "金砂": 5, "蛊麦": 3}, "b": 0.33},
	"拒马蛊":   {"m": {"铁矿石": 6, "蛊麦": 2}, "p": {"铁矿石": 9, "蛊麦": 4, "金砂": 2}, "b": 0.34},
	"账房蛊":   {"m": {"金砂": 5, "铁矿石": 3}, "p": {"金砂": 7, "铁矿石": 5, "蛊麦": 3}, "b": 0.36},
	"库银蛊":   {"m": {"金砂": 6, "铁矿石": 4}, "p": {"金砂": 9, "铁矿石": 6, "药材": 3}, "b": 0.32},
	"秤金蛊":   {"m": {"金砂": 6},             "p": {"金砂": 9, "蛊麦": 3, "药材": 2}, "b": 0.34},
	"铁犁蛊":   {"m": {"铁矿石": 5, "蛊麦": 3}, "p": {"铁矿石": 8, "蛊麦": 5, "金砂": 2}, "b": 0.36},
	"枷锁蛊":   {"m": {"铁矿石": 5, "金砂": 4, "药材": 2}, "p": {"铁矿石": 8, "金砂": 6, "药材": 3}, "b": 0.33},
	"玄铁盾蛊": {"m": {"铁矿石": 8, "金砂": 4, "药材": 2}, "p": {"铁矿石": 11, "金砂": 6, "药材": 3}, "b": 0.30},
	"熔金蛊":   {"m": {"铁矿石": 5, "金砂": 3, "药材": 1}, "p": {"铁矿石": 8, "金砂": 5, "药材": 2, "蛊麦": 3}, "b": 0.35},
	"烽火蛊":   {"m": {"蛊麦": 4, "药材": 2, "金砂": 1}, "p": {"蛊麦": 6, "药材": 4, "金砂": 2}, "b": 0.34},
	"斥候蛊":   {"m": {"药材": 4, "金砂": 2}, "p": {"药材": 7, "金砂": 4, "蛊麦": 3}, "b": 0.39},
	"烟幕蛊":   {"m": {"药材": 4, "蛊麦": 3}, "p": {"药材": 6, "蛊麦": 5, "金砂": 2}, "b": 0.35},
	"货郎蛊":   {"m": {"蛊麦": 4, "金砂": 2}, "p": {"蛊麦": 6, "金砂": 4, "药材": 2}, "b": 0.36},
	"迎宾蛊":   {"m": {"药材": 3, "蛊麦": 4}, "p": {"药材": 5, "蛊麦": 6, "金砂": 2}, "b": 0.35},
	"续脉蛊":   {"m": {"药材": 5, "蛊麦": 2}, "p": {"药材": 8, "蛊麦": 4, "金砂": 2}, "b": 0.38},
	"清瘟蛊":   {"m": {"药材": 5, "蛊麦": 3}, "p": {"药材": 8, "蛊麦": 5, "金砂": 2}, "b": 0.36},
	"催芽蛊":   {"m": {"蛊麦": 6, "药材": 2}, "p": {"蛊麦": 10, "药材": 4, "金砂": 2}, "b": 0.42},
	"驱蝗蛊":   {"m": {"蛊麦": 5, "药材": 3}, "p": {"蛊麦": 8, "药材": 5, "金砂": 2}, "b": 0.35},
	"续骨蛊":   {"m": {"药材": 6, "蛊麦": 3}, "p": {"药材": 9, "蛊麦": 5, "金砂": 2}, "b": 0.36},
	"安神蛊":   {"m": {"药材": 6, "蛊麦": 2}, "p": {"药材": 9, "蛊麦": 4, "金砂": 2}, "b": 0.37},
	"粮畜蛊":   {"m": {"蛊麦": 6, "药材": 2}, "p": {"蛊麦": 10, "药材": 4, "金砂": 2}, "b": 0.42},
	"庖丁蛊":   {"m": {"蛊麦": 5, "药材": 3}, "p": {"蛊麦": 8, "药材": 5, "金砂": 2}, "b": 0.34},
	"储粮蛊":   {"m": {"蛊麦": 7, "药材": 2}, "p": {"蛊麦": 11, "药材": 4, "金砂": 2}, "b": 0.36},
	"铁蹄羊":   {"m": {"蛊麦": 8, "药材": 3}, "p": {"蛊麦": 12, "药材": 5, "金砂": 3}, "b": 0.36},
	"陷坑蛊":   {"m": {"铁矿石": 5, "蛊麦": 3}, "p": {"铁矿石": 8, "蛊麦": 5, "药材": 2}, "b": 0.35},
	"沃田蛊":   {"m": {"蛊麦": 5, "铁矿石": 2, "药材": 1}, "p": {"蛊麦": 8, "铁矿石": 4, "药材": 2}, "b": 0.34},
	"铁骑蛊":   {"m": {"铁矿石": 6, "蛊麦": 4}, "p": {"铁矿石": 9, "蛊麦": 7, "药材": 2}, "b": 0.32},
	"拔毒蛊":   {"m": {"药材": 6, "蛊麦": 2}, "p": {"药材": 9, "蛊麦": 4, "金砂": 2}, "b": 0.35},
	"清淤蛊":   {"m": {"蛊麦": 5, "药材": 3}, "p": {"蛊麦": 8, "药材": 5, "金砂": 2}, "b": 0.36},
	"礼乐蛊":   {"m": {"药材": 4, "蛊麦": 4}, "p": {"药材": 7, "蛊麦": 6, "金砂": 2}, "b": 0.36},
	"拷问蛊":   {"m": {"金砂": 5, "药材": 4}, "p": {"金砂": 8, "药材": 6, "蛊麦": 3}, "b": 0.33},
	"金蟾蛊":   {"m": {"金砂": 6, "药材": 4}, "p": {"金砂": 9, "药材": 6, "蛊麦": 3}, "b": 0.32},
	"剑胚蛊":   {"m": {"金砂": 5, "铁矿石": 4, "药材": 2}, "p": {"金砂": 8, "铁矿石": 7, "药材": 3}, "b": 0.34},
	# ════════ 三转蛊（4，需庚金砂） ════════
	"铁壁蛊":   {"m": {"庚金砂": 2, "铁矿石": 8, "金砂": 4}, "p": {"庚金砂": 4, "铁矿石": 12, "药材": 6}, "b": 0.18},
	"固元蛊":   {"m": {"庚金砂": 2, "药材": 8, "蛊麦": 4},  "p": {"庚金砂": 4, "药材": 12, "蛊麦": 6}, "b": 0.16},
	"剑胎蛊":   {"m": {"庚金砂": 3, "金砂": 6, "药材": 4},  "p": {"庚金砂": 5, "金砂": 10, "药材": 6}, "b": 0.14},
	"玄铁印蛊": {"m": {"庚金砂": 3, "铁矿石": 10, "金砂": 5}, "p": {"庚金砂": 5, "铁矿石": 14, "金砂": 8}, "b": 0.12},
	# ════════ 四转蛊（2，存世之影） ════════
	"玄金剑蛊": {"m": {"庚金砂": 6, "金砂": 12, "药材": 8},  "p": {"庚金砂": 10, "金砂": 18, "药材": 12}, "b": 0.08},
	"不灭铁蛊": {"m": {"庚金砂": 6, "铁矿石": 16, "金砂": 8}, "p": {"庚金砂": 10, "铁矿石": 22, "金砂": 12}, "b": 0.07},
}

const METHOD_A := 1   # 蛊引合炼（蛊虫 + 蛊材）
const METHOD_B := 2   # 纯材孤炼（全蛊材）

const PURE_METHOD_MULT := 0.45   # 法二成功率折损
const PROGRESS_PER_ATTEMPT := 8  # 每次失败试炼进度
const PROGRESS_ON_SUCCESS := 18  # 每次成功试炼进度
const FULL_LEARN := 100          # 配方悟透所需进度

# ── 配方与进度 ──
static func recipe(gu_name: String) -> Dictionary:
	return RECIPES.get(gu_name, {})

static func is_refinable(gu_name: String) -> bool:
	return RECIPES.has(gu_name)

# 可炼蛊列表（蛊谱中有配方者，按品级升序）
static func refinable(player_realm: int) -> Array:
	var out := []
	for name in RECIPES:
		if GuCatalog.realm(name) <= player_realm and GuCatalog.realm(name) > 0:
			out.append(name)
	out.sort_custom(func(a, b): return GuCatalog.realm(a) < GuCatalog.realm(b))
	return out

func _get_records() -> Dictionary:
	return EntityData.player_character.get("recipes", {})

func _save_records(records: Dictionary) -> void:
	EntityData.player_character["recipes"] = records

# 配方试炼进度（0~100）
func progress(gu_name: String) -> int:
	return clamp(int(_get_records().get(gu_name, {}).get("progress", 0)), 0, FULL_LEARN)

func is_learned(gu_name: String) -> bool:
	return progress(gu_name) >= FULL_LEARN

# ── 复杂度函数：多因子复合成功率 ──
# ctx: {"workshop": bool}（realm/path/资质 从 EntityData 读取）
func success_chance(gu_name: String, method: int, ctx: Dictionary = {}) -> float:
	var r: Dictionary = RECIPES.get(gu_name, {})
	if r.is_empty():
		return 0.0
	var pc: Dictionary = EntityData.player_character
	var player_realm: int = int(pc.get("cultivation", {}).get("realm", 0))
	var player_path: String = String(pc.get("cultivation", {}).get("path", "金道"))
	var yuanhai: int = int(pc.get("qualification", {}).get("yuanhai", 5))

	var chance: float = float(r.get("b", 0.2))
	# 1) 炼法：纯材孤炼成功率折损
	if method == METHOD_B:
		chance *= PURE_METHOD_MULT
	# 2) 修为压制：同级顺手、高转轻松、低转强炼极险（低转强炼被 refine 拒绝，此因子作保险）
	var gu_realm: int = GuCatalog.realm(gu_name)
	var diff: int = player_realm - gu_realm
	if diff > 0:
		chance *= 1.15
	elif diff == 0:
		chance *= 1.05
	else:
		chance *= pow(0.6, -diff)
	# 3) 流派契合：蛊随主人，同流+8%
	var gu_path: String = GuCatalog.path(gu_name)
	if gu_path != "" and gu_path == player_path:
		chance *= 1.08
	elif gu_path != "" and PathSystem.COUNTERS.get(player_path, "") == gu_path:
		chance *= 0.92   # 玩家流派被蛊所属流派克制
	# 4) 工堂地利：炉火纯熟之地 +10%
	if ctx.get("workshop", false):
		chance *= 1.10
	# 5) 配方悟透：残缺配方（0.65）随试炼渐次明悟至全开（1.0）
	var pg: int = progress(gu_name)
	chance *= 0.65 + 0.35 * float(pg) / float(FULL_LEARN)
	# 6) 连败保底：连败越多，心火愈盛，渐次摸到门径（每次 +4%，封顶 +30%）
	var streak: int = int(pc.get("alchemy_streak", 0))
	chance *= 1.0 + min(0.3, float(streak) * 0.04)
	# 7) 资质（元海成数）：操控入微，一成 0.92 → 十成 1.10
	chance *= 0.9 + float(yuanhai) * 0.02
	# 8) 天时扰动：成事在天
	chance *= randf_range(0.92, 1.08)
	return clampf(chance, 0.03, 0.97)

# ── 执行炼蛊 ──
# 返回 {ok, success, chance, progress, learned, msg, cost}
func refine(gu_name: String, method: int, ctx: Dictionary = {}) -> Dictionary:
	var r: Dictionary = RECIPES.get(gu_name, {})
	if r.is_empty():
		return {"ok": false, "msg": "此蛊没有配方"}
	if method != METHOD_A and method != METHOD_B:
		return {"ok": false, "msg": "未知炼法"}
	var pc: Dictionary = EntityData.player_character
	var player_realm: int = int(pc.get("cultivation", {}).get("realm", 0))
	var gu_realm: int = GuCatalog.realm(gu_name)
	# 修为限制：低转不可炼高品蛊（蛊性压不住）
	if player_realm < gu_realm:
		return {"ok": false, "msg": "以你%d转修为，压不住%d转蛊的性子，强行炼蛊只会反噬" % [player_realm, gu_realm]}
	# 法一需二转及以上（蛊引合炼，二转以下蛊引反噬）
	if method == METHOD_A and player_realm < 2:
		return {"ok": false, "msg": "蛊引合炼需二转以上压住蛊引，你尚无此火候；可试纯材孤炼"}
	# 材料校验（法一：m 主材 + 蛊虫×1 作引；法二：p 纯材）
	var needs: Dictionary
	if method == METHOD_A:
		needs = _merge_needs(r.get("m", {}), {"蛊虫": 1})
	else:
		needs = r.get("p", {})
	var lack: String = _missing_material(pc, needs)
	if lack != "":
		return {"ok": false, "msg": "缺少 %s，可去蛊市购买" % lack}
	# 扣材料
	_consume_materials(pc, needs)
	# 成功率判定
	var chance: float = success_chance(gu_name, method, ctx)
	var success: bool = randf() < chance
	# 结算产出/进度
	var records: Dictionary = _get_records()
	var entry: Dictionary = records.get(gu_name, {})
	var pg: int = clamp(int(entry.get("progress", 0)) + (PROGRESS_ON_SUCCESS if success else PROGRESS_PER_ATTEMPT), 0, FULL_LEARN)
	entry["progress"] = pg
	records[gu_name] = entry
	_save_records(records)
	var msg: String = ""
	if success:
		var beasts: Dictionary = pc.get("gu_beasts", {})
		if beasts.has(gu_name):
			beasts[gu_name]["count"] = int(beasts[gu_name].get("count", 0)) + 1
		else:
			beasts[gu_name] = {"count": 1, "satiety": GuHunger.INIT_SATIETY, "realm": gu_realm, "starve": 0}
		pc["gu_beasts"] = beasts
		pc["alchemy_streak"] = 0
		msg = "炉火一收，%s 成了！" % gu_name
	else:
		pc["alchemy_streak"] = int(pc.get("alchemy_streak", 0)) + 1
		msg = "炉中爆响，%s 炼废了…… 但你对配方的领会又多了一分" % gu_name
	return {
		"ok": true, "success": success, "chance": chance,
		"progress": pg, "learned": pg >= FULL_LEARN, "msg": msg,
		"cost": needs, "method": method,
	}

# ── 材料工具 ──
static func _merge_needs(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for k in a:
		out[k] = int(a[k])
	for k in b:
		out[k] = int(out.get(k, 0)) + int(b[k])
	return out

func _missing_material(pc: Dictionary, needs: Dictionary) -> String:
	var res: Dictionary = pc.get("resources", {})
	for m in needs:
		if int(res.get(m, 0)) < int(needs[m]):
			return m
	return ""

func _consume_materials(pc: Dictionary, needs: Dictionary) -> void:
	var res: Dictionary = pc.get("resources", {})
	for m in needs:
		res[m] = int(res.get(m, 0)) - int(needs[m])
	pc["resources"] = res

# ── 配方描述（UI 用：悟透前后文案不同） ──
func describe_recipe(gu_name: String, method: int) -> String:
	var r: Dictionary = RECIPES.get(gu_name, {})
	if r.is_empty():
		return "无配方"
	var learned: bool = is_learned(gu_name)
	var pg: int = progress(gu_name)
	var head: String = "残缺配方" if not learned else "完整配方"
	if method == METHOD_A:
		var main := _format_needs(r.get("m", {}))
		var line := "%s·蛊引合炼：%s + 蛊虫×1（引）" % [head, main]
		return line if learned else "%s（试炼 %d/%d 悟透）" % [line, pg, FULL_LEARN]
	var pure := _format_needs(r.get("p", {}))
	var line2 := "%s·纯材孤炼：%s" % [head, pure]
	return line2 if learned else "%s（试炼 %d/%d 悟透）" % [line2, pg, FULL_LEARN]

static func _format_needs(needs: Dictionary) -> String:
	var parts := []
	for m in needs:
		parts.append("%s×%d" % [m, int(needs[m])])
	return "　".join(parts)

# 法一所需材料（含引子）
func method_a_needs(gu_name: String) -> Dictionary:
	var r: Dictionary = RECIPES.get(gu_name, {})
	if r.is_empty():
		return {}
	return _merge_needs(r.get("m", {}), {"蛊虫": 1})

func method_b_needs(gu_name: String) -> Dictionary:
	return RECIPES.get(gu_name, {}).get("p", {})
