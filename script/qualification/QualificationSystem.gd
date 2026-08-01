class_name QualificationSystem
## QualificationSystem.gd - 资质抽奖系统（正式版核心）
## 资质 = 纯随机匹配：12 个抽奖函数（数学个性各异，概率均满足稀有度递增），
## 出生引导结束（15 岁）进入园子演出后随机挑一个函数抽档位 → 档内随机元海成数。
## 资质影响修炼速度（打坐经验倍率）与突破成功率；显示按世界观分级。
##
## 档位顺序（照用户定义，稀有度降序，丙最好抽到=最低资质）：
##   10绝(十成圆满) > 甲(8-9成) > 乙(6-7成) > 丁(4-5成) > 丙(2-3成)

# 档位 -> 元海成数范围
const TIER_YUANHAI = {
	"10绝": [10, 10],   # 元海十成圆满，凌驾甲等，天地不容
	"甲": [8, 9],
	"乙": [6, 7],
	"丁": [4, 5],
	"丙": [2, 3],
}

# 档位显示名（世界观分级）
const TIER_DISPLAY = {
	"10绝": "十绝体",
	"甲": "甲等",
	"乙": "乙等",
	"丁": "丁等",
	"丙": "丙等",
}

# 档位 -> 显示颜色（面板/揭晓 UI）
const TIER_COLOR = {
	"10绝": Color(1.0, 0.85, 0.3),
	"甲": Color(1.0, 0.72, 0.38),
	"乙": Color(0.92, 0.86, 0.52),
	"丁": Color(0.78, 0.8, 0.66),
	"丙": Color(0.62, 0.62, 0.56),
}

const RANKS: Array = ["10绝", "甲", "乙", "丁", "丙"]

# LCG 状态（函数11）
static var _lcg_state: int = 0

# ==================== 对外接口 ====================
# 生成资质：抽档位 → 档内随机元海成数
static func generate() -> Dictionary:
	var tier := draw()
	var range_a: Array = TIER_YUANHAI[tier]
	var yuanhai := randi_range(int(range_a[0]), int(range_a[1]))
	return {"tier": tier, "yuanhai": yuanhai}

# 随机挑一个抽奖函数并返回档位
static func draw() -> String:
	var idx := randi_range(1, 12)
	match idx:
		1: return draw1()
		2: return draw2()
		3: return draw3()
		4: return draw4()
		5: return draw5()
		6: return draw6()
		7: return draw7()
		8: return draw8()
		9: return draw9()
		10: return draw10()
		11: return draw11()
		12: return draw12()
	return "丙"

# 资质文本（"乙等资质·元海六成"）
static func text(qualification: Dictionary) -> String:
	if qualification.is_empty():
		return "尚未开窍"
	var tier := String(qualification.get("tier", "丙"))
	var yuanhai := int(qualification.get("yuanhai", 0))
	return "%s资质·元海%s成" % [TIER_DISPLAY.get(tier, tier), _num_to_chinese(yuanhai)]

# 资质档位颜色（无资质时灰白）
static func color(qualification: Dictionary) -> Color:
	if qualification.is_empty():
		return Color(0.75, 0.75, 0.72)
	return TIER_COLOR.get(String(qualification.get("tier", "丙")), Color.WHITE)

# 玩家当前资质（快捷取）
static func player_qualification() -> Dictionary:
	if EntityData.player_character.is_empty():
		return {}
	return EntityData.player_character.get("qualification", {})

# 元海成数 → 档位（战斗死亡掉落 / 挂机池恢复时重算档位）
static func tier_for_yuanhai(yuanhai: int) -> String:
	if yuanhai >= 10:
		return "10绝"
	if yuanhai >= 8:
		return "甲"
	if yuanhai >= 6:
		return "乙"
	if yuanhai >= 4:
		return "丁"
	return "丙"

# 资质完整文本（含死亡掉落信息，挂机池/面板用；与 text() 无变化时一致）
static func text_detailed(qualification: Dictionary) -> String:
	if qualification.is_empty():
		return "尚未开窍"
	var base := QualificationSystem.text(qualification)
	var lost := int(qualification.get("lost", 0))
	var deaths := int(qualification.get("deaths", 0))
	if lost > 0:
		base += "（死亡掉落%d成，挂机池静养可恢复）" % lost
	if deaths > 0:
		base += "　殁%d次" % deaths
	return base

# ==================== 修炼联动 ====================
# 打坐经验倍率：0.5 + 元海成数 * 0.05（丙2成=0.6 → 十绝10成=1.0，资质越高练得越快）
static func xp_mult(qualification: Dictionary) -> float:
	return 0.5 + int(qualification.get("yuanhai", 0)) * 0.05

# 突破成功率加成：以元海五成为基准，每成 ±3%（丙= -9% ~ 十绝= +15%）
static func breakthrough_bonus(qualification: Dictionary) -> float:
	var yuanhai := int(qualification.get("yuanhai", 0))
	return clampf(float(yuanhai - 5) * 0.03, -0.15, 0.15)

# ==================== 12 个抽奖函数 ====================
## 概率约束：P(10绝) < P(甲) < P(乙) < P(丁) < P(丙)

# 函数1：斐波那契取整权重 [2,3,5,8,13]
static func draw1() -> String:
	return _weighted([2.0, 3.0, 5.0, 8.0, 13.0])

# 函数2：e 的负幂权重 [e^-5, e^-4, e^-3, e^-2, e^-1]
static func draw2() -> String:
	return _weighted([exp(-5.0), exp(-4.0), exp(-3.0), exp(-2.0), exp(-1.0)])

# 函数3：斐波那契倒数权重 [1/34, 1/21, 1/13, 1/8, 1/5]
static func draw3() -> String:
	return _weighted([1.0 / 34.0, 1.0 / 21.0, 1.0 / 13.0, 1.0 / 8.0, 1.0 / 5.0])

# 函数4：均匀随机数 + 不等长区间（几何递减，丙占 73.9%）
static func draw4() -> String:
	var r := randf()
	if r < 0.001: return "10绝"
	if r < 0.011: return "甲"
	if r < 0.061: return "乙"
	if r < 0.261: return "丁"
	return "丙"

# 函数5：指数分布（λ=2），r 越大越稀有（丙 63% → 10绝 0.25%）
static func draw5() -> String:
	var r := -log(1.0 - randf()) / 2.0
	if r < 0.5: return "丙"
	if r < 1.0: return "丁"
	if r < 1.5: return "乙"
	if r < 3.0: return "甲"
	return "10绝"

# 函数6：正态分布（均值0.5，标准差0.15）截断 [0,1]，偏态映射
static func draw6() -> String:
	var r := clampf(randfn(0.5, 0.15), 0.0, 1.0)
	if r < 0.01: return "10绝"
	if r < 0.05: return "甲"
	if r < 0.15: return "乙"
	if r < 0.35: return "丁"
	return "丙"

# 函数7：Ψ(n) 绝对值对 100 取余再映射（素数计数 + 数字反转）
static func draw7() -> String:
	var n := randi_range(1, 2000)
	var v := absi(_psi(n)) % 100
	if v < 1: return "10绝"
	if v < 5: return "甲"
	if v < 15: return "乙"
	if v < 35: return "丁"
	return "丙"

# 函数8：均匀随机数叠加 Ψ 扰动后取余
static func draw8() -> String:
	var n := randi_range(1, 2000)
	var r := fmod(randf() + float(absi(_psi(n)) % 100) / 100.0, 1.0)
	if r < 0.001: return "10绝"
	if r < 0.011: return "甲"
	if r < 0.061: return "乙"
	if r < 0.261: return "丁"
	return "丙"

# 函数9：多次调用 Ψ 累加产生混沌随机数
static func draw9() -> String:
	var total := 0
	for _i in range(5):
		total += absi(_psi(randi_range(1, 1000)))
	total %= 100
	if total < 1: return "10绝"
	if total < 5: return "甲"
	if total < 15: return "乙"
	if total < 35: return "丁"
	return "丙"

# 函数10：毫秒种子 + Fisher-Yates 洗牌（按权重展开成 100 球池取首球）
static func draw10() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_msec()
	var pool: Array = []
	var weights := [1, 2, 5, 20, 72]
	for i in range(RANKS.size()):
		for _j in range(weights[i]):
			pool.append(RANKS[i])
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return pool[0]

# 函数11：自实现 LCG 线性同余（a=1664525, c=1013904223, m=2^32）
static func draw11() -> String:
	if _lcg_state == 0:
		_lcg_state = Time.get_ticks_msec() & 0xFFFFFFFF
	_lcg_state = (1664525 * _lcg_state + 1013904223) & 0xFFFFFFFF
	var r := float(_lcg_state) / 4294967296.0
	if r < 0.001: return "10绝"
	if r < 0.011: return "甲"
	if r < 0.061: return "乙"
	if r < 0.261: return "丁"
	return "丙"

# 函数12：哈希值映射（hash(随机数) 对 100 取余）
static func draw12() -> String:
	var h := absi(hash(randf())) % 100
	if h < 1: return "10绝"
	if h < 5: return "甲"
	if h < 15: return "乙"
	if h < 35: return "丁"
	return "丙"

# ==================== 内部工具 ====================
# 权重随机（weights 顺序对应 RANKS）
static func _weighted(weights: Array) -> String:
	var total := 0.0
	for w in weights:
		total += float(w)
	var r := randf() * total
	for i in range(weights.size()):
		r -= float(weights[i])
		if r <= 0.0:
			return RANKS[i]
	return RANKS[RANKS.size() - 1]

# Ψ 函数：Ψ(n) = (n + rev(n)) * π(n) - n²（π 为素数计数）
static func _psi(n: int) -> int:
	return (n + _reverse(n)) * _prime_count(n) - n * n

static func _reverse(n: int) -> int:
	var s := str(n)
	var rev := ""
	for i in range(s.length() - 1, -1, -1):
		rev += s[i]
	return int(rev)

static func _prime_count(n: int) -> int:
	var cnt := 0
	for x in range(2, n + 1):
		if _is_prime(x):
			cnt += 1
	return cnt

static func _is_prime(x: int) -> bool:
	if x < 2:
		return false
	for d in range(2, int(sqrt(float(x))) + 1):
		if x % d == 0:
			return false
	return true

static func _num_to_chinese(n: int) -> String:
	const DIGITS := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
	if n >= 0 and n <= 10:
		return DIGITS[n]
	return str(n)
