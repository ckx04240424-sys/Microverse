extends RefCounted
class_name GuCatalog
## GuCatalog.gd - 蛊谱（蛊虫系统：蛊谱 + 背包展示）
## 蛊虫按转分品（一转蛊~四转蛊），蛊师只能驾驭不超过自身转数的蛊虫（蛊真人设定）。
## 玩家修为一转至六转（每转初阶/中阶/高阶/巅峰），蛊谱一至四转蛊皆可驾驭；四转以上是"看得见用不了"的世界观高级存在。
## 命名/功效自创，但贴天宝城金道家族设定：金/铁/剑为主，八堂口各有归属，品级越高越稀有。
## 蛊材（GU_MATERIALS）是流派炼制材料，蛊虫（本表）是活物，二者不同。
## 炼蛊配方见 GuAlchemy.RECIPES（86 只一/二转蛊皆有配方，可试炼解锁）。
## 民间精神象征「希望蛊」不入蛊谱、不可炼、不可驭（见 HOPE_SYMBOL），是城民心中的灯火，非实战蛊虫。

# 天宝城民间精神象征：希望蛊（城民心中不灭的灯火，源自《人祖传》"希望蛊"的传说）
# 不入蛊谱：不可炼、不可驾驭、无市价。HopeGarden（希望园）是收集希望之光的仪式场景，非实战。
const HOPE_SYMBOL := "希望蛊"

const CATALOG = {
	# ════════════ 一转蛊（凡蛊，40 只：城中蛊师学徒人手皆有，20~35 两） ════════════
	# ── 金道（18）· 工堂/兵堂/商堂/刑堂 铁器工具 ──
	"玄金蛊":   {"realm": 1, "path": "金道", "effect": "修炼辅助：打坐时催动金气入脉", "source": "工堂量产", "price": 30},
	"铜皮蛊":   {"realm": 1, "path": "金道", "effect": "防御：铁壁蛊的幼体，护体铜皮", "source": "工堂量产", "price": 25},
	"砺锋蛊":   {"realm": 1, "path": "金道", "effect": "攻伐：磨砺金气成刃", "source": "工堂量产", "price": 35},
	"牵引蛊":   {"realm": 1, "path": "金道", "effect": "搬运：磁吸铁器矿石，学徒背矿省力", "source": "工堂量产", "price": 28},
	"铁线蛊":   {"realm": 1, "path": "金道", "effect": "束缚：吐铁线捆物捆人，刑堂捆犯用", "source": "刑堂配发", "price": 32},
	"鸣铁蛊":   {"realm": 1, "path": "金道", "effect": "警示：铁鸣报更，巡夜示警", "source": "兵堂配发", "price": 26},
	"碎岩蛊":   {"realm": 1, "path": "金道", "effect": "采矿：碎开岩层，矿工破壁", "source": "工堂量产", "price": 27},
	"熔渣蛊":   {"realm": 1, "path": "金道", "effect": "冶炼：吞食炉渣，护炉壁不裂", "source": "工堂量产", "price": 24},
	"秤砣蛊":   {"realm": 1, "path": "金道", "effect": "称量：身沉如砣，衡器校准", "source": "商堂配发", "price": 22},
	"凿岩蛊":   {"realm": 1, "path": "金道", "effect": "采矿：凿击矿脉，精准开缝", "source": "工堂量产", "price": 29},
	"铁刷蛊":   {"realm": 1, "path": "金道", "effect": "清洗：铁鬃刷洗锈迹，翻新旧器", "source": "工堂量产", "price": 21},
	"磨盘蛊":   {"realm": 1, "path": "金道", "effect": "研磨：磨碎矿石成粉，省人工", "source": "工堂量产", "price": 26},
	"砂轮蛊":   {"realm": 1, "path": "金道", "effect": "打磨：旋转砂轮，磨刃抛光", "source": "工堂量产", "price": 25},
	"铁钉蛊":   {"realm": 1, "path": "金道", "effect": "筑防：吐铁钉钉固梁柱，守城设障", "source": "兵堂配发", "price": 23},
	"绊索蛊":   {"realm": 1, "path": "金道", "effect": "布防：地下吐索绊马绊人", "source": "兵堂配发", "price": 24},
	"锁链蛊":   {"realm": 1, "path": "金道", "effect": "束缚：吐粗铁链，刑堂重犯所系", "source": "刑堂配发", "price": 33},
	"斗升蛊":   {"realm": 1, "path": "金道", "effect": "量器：化形斗升，商市量谷分毫不差", "source": "商堂配发", "price": 22},
	"筹码蛊":   {"realm": 1, "path": "金道", "effect": "计数：化作筹码，赌市商账两用", "source": "商堂配发", "price": 20},
	# ── 火道（1） ──
	"火折蛊":   {"realm": 1, "path": "火道", "effect": "点火：吐火星引火，灶房营火急用", "source": "膳堂配发", "price": 21},
	# ── 木道（7）· 农堂/医堂 生机草木 ──
	"田蚯蛊":   {"realm": 1, "path": "木道", "effect": "农桑：钻土松田，蚯蚓之能", "source": "农堂配发", "price": 22},
	"驱雀蛊":   {"realm": 1, "path": "木道", "effect": "农桑：放雀影驱啄谷之鸟", "source": "农堂配发", "price": 20},
	"采药蛊":   {"realm": 1, "path": "木道", "effect": "采药：辨药草气息，循香采药", "source": "医堂配发", "price": 27},
	"止血蛊":   {"realm": 1, "path": "木道", "effect": "疗伤：凝血封创，外伤急用", "source": "医堂配发", "price": 30},
	"凉血蛊":   {"realm": 1, "path": "木道", "effect": "疗伤：镇金气燥热，防走火入魔", "source": "医堂配发", "price": 28},
	"锄头蛊":   {"realm": 1, "path": "木道", "effect": "农桑：化形锄头，垦荒除草", "source": "农堂配发", "price": 20},
	"醒神蛊":   {"realm": 1, "path": "木道", "effect": "提神：清心醒脑，熬夜温书不困", "source": "学堂配发", "price": 25},
	# ── 食道（4）· 膳堂日用 ──
	"热羹蛊":   {"realm": 1, "path": "食道", "effect": "膳食：保温热羹，膳堂常年有热食", "source": "膳堂配发", "price": 24},
	"保鲜蛊":   {"realm": 1, "path": "食道", "effect": "储食：抑腐保鲜，果蔬肉食经久不坏", "source": "膳堂配发", "price": 26},
	"驱虫蛊":   {"realm": 1, "path": "食道", "effect": "防疫：驱蚊蝇鼠蚁，宅院清净", "source": "庶务配发", "price": 22},
	"暖手蛊":   {"realm": 1, "path": "食道", "effect": "日用：吐暖气暖手，冬日取暖", "source": "庶务配发", "price": 21},
	# ── 风道（3）· 巡防传讯 ──
	"烽烟蛊":   {"realm": 1, "path": "风道", "effect": "示警：喷烟报信，烽火传警", "source": "兵堂配发", "price": 28},
	"号角蛊":   {"realm": 1, "path": "风道", "effect": "传讯：吹响如号角，军营号令", "source": "兵堂配发", "price": 30},
	"报时蛊":   {"realm": 1, "path": "风道", "effect": "计时：报更打点，城中守夜人随行", "source": "庶务配发", "price": 26},
	# ── 水道（2） ──
	"夜光蛊":   {"realm": 1, "path": "水道", "effect": "照明：水凝成光，夜路照明", "source": "庶务配发", "price": 29},
	"指路蛊":   {"realm": 1, "path": "水道", "effect": "引路：水汽化箭指路，夜行不迷", "source": "庶务配发", "price": 25},
	# ── 土道（1） ──
	"辟尘蛊":   {"realm": 1, "path": "土道", "effect": "净室：吸尘纳垢，居室无尘", "source": "庶务配发", "price": 23},
	# ── 音道（2）· 客堂礼乐 ──
	"和声蛊":   {"realm": 1, "path": "音道", "effect": "礼乐：协音和调，婚丧礼乐不破音", "source": "客堂配发", "price": 28},
	"留声蛊":   {"realm": 1, "path": "音道", "effect": "记事：录声复放，口供传话", "source": "刑堂配发", "price": 34},
	# ── 律道（2） ──
	"仪仗蛊":   {"realm": 1, "path": "律道", "effect": "礼制：化作仪仗，迎宾排场", "source": "客堂配发", "price": 26},
	"账目蛊":   {"realm": 1, "path": "律道", "effect": "记账：墨迹防改，账目铁证", "source": "商堂配发", "price": 25},

	# ════════════ 二转蛊（城中中坚，46 只：堂口所用，90~150 两） ════════════
	# ── 金道（21）· 工堂/兵堂/商堂/刑堂 主力 ──
	"噬矿蛊":   {"realm": 2, "path": "金道", "effect": "采矿：啃食黑铁矿/赤金矿，碎矿成粉", "source": "工堂", "price": 120},
	"锻铁蛊":   {"realm": 2, "path": "金道", "effect": "锻造：淬炼铁器，兵器蛊虫胎胚", "source": "工堂（嬴器）", "price": 130},
	"算盘蛊":   {"realm": 2, "path": "金道", "effect": "记账：账册分毫不差，防蛀防改", "source": "商堂（嬴富）", "price": 105},
	"铁蒺藜蛊": {"realm": 2, "path": "金道", "effect": "布防：撒地成刺，守城拒马", "source": "兵堂（嬴战）", "price": 110},
	"淬火蛊":   {"realm": 2, "path": "金道", "effect": "锻造：淬火定型，铁器坚韧", "source": "工堂", "price": 125},
	"百锻蛊":   {"realm": 2, "path": "金道", "effect": "锻造：千锤百炼，去杂存精", "source": "工堂", "price": 135},
	"铸模蛊":   {"realm": 2, "path": "金道", "effect": "铸造：吐模铸形，器胚成型", "source": "工堂", "price": 118},
	"铣刃蛊":   {"realm": 2, "path": "金道", "effect": "锻造：铣削刃口，利刃开锋", "source": "工堂（嬴器）", "price": 140},
	"焊甲蛊":   {"realm": 2, "path": "金道", "effect": "锻造：焊接铁甲，裂甲缝合", "source": "工堂", "price": 115},
	"磁针蛊":   {"realm": 2, "path": "金道", "effect": "定向：定南北磁极，矿洞寻路", "source": "工堂", "price": 108},
	"金刚蛊":   {"realm": 2, "path": "金道", "effect": "防御：化金刚膜，护身硬壳", "source": "工堂", "price": 132},
	"铁骨蛊":   {"realm": 2, "path": "金道", "effect": "防御：铁骨附体，筋骨如铁", "source": "兵堂", "price": 128},
	"箭羽蛊":   {"realm": 2, "path": "金道", "effect": "攻伐：吐铁羽箭，攒射成雨", "source": "兵堂（嬴战）", "price": 122},
	"锁子甲蛊": {"realm": 2, "path": "金道", "effect": "防御：吐锁子甲衣，护军士周体", "source": "兵堂", "price": 126},
	"拒马蛊":   {"realm": 2, "path": "金道", "effect": "布防：化拒马桩，阵前阻骑", "source": "兵堂", "price": 112},
	"账房蛊":   {"realm": 2, "path": "金道", "effect": "理财：吞吐金银，账目自清", "source": "商堂", "price": 110},
	"库银蛊":   {"realm": 2, "path": "金道", "effect": "镇库：守库镇银，盗不得近", "source": "商堂（嬴富）", "price": 138},
	"秤金蛊":   {"realm": 2, "path": "金道", "effect": "称金：称量赤金，纤毫不差", "source": "商堂", "price": 115},
	"铁犁蛊":   {"realm": 2, "path": "金道", "effect": "农桑：化铁犁头，深翻硬土", "source": "农堂", "price": 95},
	"枷锁蛊":   {"realm": 2, "path": "金道", "effect": "刑具：化枷锁，锁修为封蛊力", "source": "刑堂（嬴武）", "price": 135},
	"玄铁盾蛊": {"realm": 2, "path": "金道", "effect": "防御：玄铁盾墙，城防重器", "source": "兵堂", "price": 145},
	# ── 火道（2） ──
	"熔金蛊":   {"realm": 2, "path": "火道", "effect": "冶炼：熔金化铁，炉火纯青", "source": "工堂", "price": 120},
	"烽火蛊":   {"realm": 2, "path": "火道", "effect": "示警：烽火冲天，百里可见", "source": "兵堂", "price": 105},
	# ── 风道（4） ──
	"斥候蛊":   {"realm": 2, "path": "风道", "effect": "侦查：巡城瞭望，千里传音", "source": "兵堂", "price": 95},
	"烟幕蛊":   {"realm": 2, "path": "风道", "effect": "遁形：吐烟幕障目，撤退掩身", "source": "兵堂", "price": 100},
	"货郎蛊":   {"realm": 2, "path": "风道", "effect": "行商：日行百里，货走四方", "source": "商堂", "price": 92},
	"迎宾蛊":   {"realm": 2, "path": "风道", "effect": "迎客：乘风引路，接引贵宾", "source": "客堂（嬴礼）", "price": 98},
	# ── 木道（6）· 医堂/农堂 ──
	"续脉蛊":   {"realm": 2, "path": "木道", "effect": "疗伤：接续金气反噬之伤的经脉", "source": "医堂（嬴草）", "price": 110},
	"清瘟蛊":   {"realm": 2, "path": "木道", "effect": "防疫：吞瘴气疫毒，防时疫", "source": "医堂", "price": 100},
	"催芽蛊":   {"realm": 2, "path": "木道", "effect": "农桑：催熟蛊麦，沃田增产", "source": "农堂（嬴谷）", "price": 105},
	"驱蝗蛊":   {"realm": 2, "path": "木道", "effect": "农桑：驱蝗虫，保苗全收", "source": "农堂", "price": 98},
	"续骨蛊":   {"realm": 2, "path": "木道", "effect": "疗伤：接骨续筋，跌打损伤", "source": "医堂", "price": 112},
	"安神蛊":   {"realm": 2, "path": "木道", "effect": "调养：镇心宁神，稳道基", "source": "医堂", "price": 108},
	# ── 食道（3）· 膳堂/农堂 ──
	"粮畜蛊":   {"realm": 2, "path": "食道", "effect": "催熟：催熟蛊麦，沃田增产", "source": "农堂（嬴谷）", "price": 100},
	"庖丁蛊":   {"realm": 2, "path": "食道", "effect": "庖厨：解牛切脍，刀工入化", "source": "膳堂", "price": 90},
	"储粮蛊":   {"realm": 2, "path": "食道", "effect": "储粮：粮仓恒温防蛀，陈粮如新", "source": "膳堂", "price": 95},
	# ── 蛊兽（1） ──
	"铁蹄羊":   {"realm": 2, "path": "蛊兽", "effect": "千头养殖，肉毛兼用，蹄铁如刃", "source": "农堂", "price": 90},
	# ── 土道（2） ──
	"陷坑蛊":   {"realm": 2, "path": "土道", "effect": "布防：化陷坑，人马陷落", "source": "兵堂", "price": 102},
	"沃田蛊":   {"realm": 2, "path": "土道", "effect": "农桑：肥田沃土，地力不竭", "source": "农堂", "price": 96},
	# ── 兵道（1） ──
	"铁骑蛊":   {"realm": 2, "path": "兵道", "effect": "骑战：化铁骑坐骑，冲锋陷阵", "source": "兵堂（嬴战）", "price": 130},
	# ── 毒道（1） ──
	"拔毒蛊":   {"realm": 2, "path": "毒道", "effect": "解毒：拔蛊毒外伤，以毒攻毒", "source": "医堂", "price": 115},
	# ── 水道（1） ──
	"清淤蛊":   {"realm": 2, "path": "水道", "effect": "疏通：清淤通渠，水道不堵", "source": "农堂", "price": 92},
	# ── 音道（1） ──
	"礼乐蛊":   {"realm": 2, "path": "音道", "effect": "礼乐：鼓乐齐鸣，大典迎宾", "source": "客堂", "price": 105},
	# ── 律道（1） ──
	"拷问蛊":   {"realm": 2, "path": "律道", "effect": "刑律：镇魂逼供，律堂问案", "source": "刑堂（嬴武）", "price": 120},
	# ── 运道（1） ──
	"金蟾蛊":   {"realm": 2, "path": "运道", "effect": "聚财：招财进宝，商贾至爱", "source": "坊市秘传", "price": 150},
	# ── 剑道（1） ──
	"剑胚蛊":   {"realm": 2, "path": "剑道", "effect": "孕剑：蕴养剑胚，剑道雏形", "source": "《秋风落叶剑》残典", "price": 140},

	# ════════════ 三转蛊（家老级，城中罕见，600~900 两） ════════════
	"铁壁蛊":   {"realm": 3, "path": "金道", "effect": "防御：天宝城招牌，嬴器已改良至四转初阶", "source": "工堂（嬴器）", "price": 600},
	"剑胎蛊":   {"realm": 3, "path": "剑道", "effect": "孕剑：蕴养剑意胎胚，剑道嫡系所用", "source": "《秋风落叶剑》残典传承", "price": 800},
	"玄铁印蛊": {"realm": 3, "path": "金道", "effect": "镇封：以玄铁印镇封禁地要所", "source": "宗祠·祖传蛊虫库", "price": 900},
	"固元蛊":   {"realm": 3, "path": "木道", "effect": "护脉：突破时护住元海，抑反噬", "source": "医堂秘制", "price": 750},
	# ════════════ 四转蛊（族长级，传说之物，3000+ 两） ════════════
	"玄金剑蛊": {"realm": 4, "path": "金道", "effect": "杀伐：金气剑意合一，剑出断金", "source": "族长嬴渊本命蛊", "price": 3000},
	"不灭铁蛊": {"realm": 4, "path": "金道", "effect": "保命：身化不灭玄铁，重伤不倒", "source": "供奉堂秘藏", "price": 3500},
}

# 蛊虫数据（缺失回退空字典）
static func get_gu_data(name: String) -> Dictionary:
	return CATALOG.get(name, {})

static func is_valid(name: String) -> bool:
	return CATALOG.has(name)

# 品级转数（0 = 特殊不入品）
static func realm(name: String) -> int:
	return int(get_gu_data(name).get("realm", 0))

# 属性（所属流派/蛊兽）
static func path(name: String) -> String:
	return get_gu_data(name).get("path", "")

# 功效描述
static func effect(name: String) -> String:
	return get_gu_data(name).get("effect", "")

# 来源
static func source(name: String) -> String:
	return get_gu_data(name).get("source", "")

# 市价（两）
static func price(name: String) -> int:
	return int(get_gu_data(name).get("price", 0))

# 品级规则：蛊师只能驾驭不超过自身转数的蛊虫（不入蛊谱者不可用，希望蛊是民间象征非实战蛊）
static func can_use(player_realm: int, name: String) -> bool:
	if not CATALOG.has(name):
		return false
	return realm(name) <= player_realm

# 某修为可驾驭的蛊虫名列表
static func usable(player_realm: int) -> Array:
	var out := []
	for name in CATALOG:
		if can_use(player_realm, name):
			out.append(name)
	return out

# 全部蛊虫名（按品级升序）
static func all() -> Array:
	var names := []
	for name in CATALOG:
		names.append(name)
	names.sort_custom(func(a, b): return realm(a) < realm(b))
	return names

# 一转蛊数量 / 二转蛊数量（一转到二转共 86 只）
static func low_realm_count() -> int:
	var n := 0
	for name in CATALOG:
		var r := realm(name)
		if r == 1 or r == 2:
			n += 1
	return n
