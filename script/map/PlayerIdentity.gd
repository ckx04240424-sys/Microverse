extends RefCounted
class_name PlayerIdentity
## PlayerIdentity.gd - 玩家身份模型（家族子弟）
## 玩家 = 嬴家家族子弟（二房铁脉 / 三房衡脉），出生即被写入房支烙印：
## 名字按房支字库取用字（符合"名字第二字=房支标识"的命名逻辑），志向决定其堂口归属。

# 志向（对应堂口）-> 房支
const BRANCH_BY_ASPIRATION = {
	"兵堂": "二房",
	"刑堂": "二房",
	"工堂": "二房",
	"学堂": "二房",
	"商堂": "三房",
	"客堂": "三房",
	"农堂": "三房",
	"医堂": "三房",
}

# 志向 -> 出生格（堂内，避开家老中心位）
const SPAWN_BY_ASPIRATION = {
	"兵堂": Vector2(1600, 160),   # 演武场 (50,5)
	"刑堂": Vector2(128, 160),    # 刑堂   (4,5)
	"工堂": Vector2(1120, 160),   # 工堂   (35,5)
	"学堂": Vector2(640, 160),    # 学堂   (20,5)
	"商堂": Vector2(128, 544),    # 商堂   (4,17)
	"客堂": Vector2(608, 544),    # 客堂   (19,17)
	"农堂": Vector2(1120, 544),   # 膳堂   (35,17)
	"医堂": Vector2(1568, 544),   # 医庐   (49,17)
}

# 志向 -> 外观场景（暂复用同房支家老的精灵表，玩家专属素材后续替换）
const SCENE_BY_ASPIRATION = {
	"兵堂": "res://scene/characters/Tom.tscn",
	"刑堂": "res://scene/characters/Lea.tscn",
	"工堂": "res://scene/characters/Jack.tscn",
	"学堂": "res://scene/characters/Grace.tscn",
	"商堂": "res://scene/characters/Alice.tscn",
	"客堂": "res://scene/characters/嬴礼.tscn",
	"农堂": "res://scene/characters/Joe.tscn",
	"医堂": "res://scene/characters/Monica.tscn",
}

# 女性外观场景（美术占位：目前仅嬴武(Lea)一套女性精灵；选女即用，后续按志向补女性素材）
const FEMALE_SCENES = [
	"res://scene/characters/Lea.tscn",
]

# 房支字库（取名用；已排除家老占用的字：长房渊烈锐锋 / 二房战武器仲 / 三房富礼谷草）
const NAME_CHARS_BY_BRANCH = {
	"二房": ["戟", "盾", "矛", "铠", "剑", "镞"],
	"三房": ["丰", "穗", "帛", "锦", "禾", "财"],
}

# 家族子弟修为起点：一转初阶，未定道（世界观：四五六转才正式确定流派，六转必选）
# 玩家在低转期不绑定任何流派，修行/突破靠经验与通用资源；定道机制待版本放开
const PLAYER_CULTIVATION = {"realm": 1, "stage": 0, "path": ""}

# 志向池（创建界面可选）
const ASPIRATIONS = [
	"兵堂", "刑堂", "工堂", "学堂", "商堂", "客堂", "农堂", "医堂",
]

# 性别选项（开局选择；字库男女通用，性别影响小传与婚配对象筛选）
const GENDERS = ["男", "女"]

# 生成家族子弟身份实体（taken：已占用名字表，由调用方传入保证不重名；gender："男"/"女"）
static func create_identity(aspiration: String, taken: Array = [], gender: String = "男") -> Dictionary:
	if not ASPIRATIONS.has(aspiration):
		aspiration = "学堂"
	if not GENDERS.has(gender):
		gender = "男"
	var branch: String = BRANCH_BY_ASPIRATION[aspiration]
	var chars: Array = NAME_CHARS_BY_BRANCH[branch]
	var name: String = "嬴" + chars[randi() % chars.size()]
	while taken.has(name):
		name = "嬴" + chars[randi() % chars.size()]
	# 外观：女性玩家用女性精灵（目前仅一套，先统一），男性按志向堂口选
	var scene: String = SCENE_BY_ASPIRATION[aspiration]
	if gender == "女":
		scene = FEMALE_SCENES[randi() % FEMALE_SCENES.size()]
	return {
		"name": name,
		"gender": gender,
		"branch": branch,
		"aspiration": aspiration,
		"position": _position_text(branch, aspiration),
		"scene": scene,
		"cultivation": PLAYER_CULTIVATION.duplicate(),
		"map": "tianbao",
		"pos": SPAWN_BY_ASPIRATION[aspiration],
		"facing": "down",
		"ai_state": {},
		"tasks": [],
		"xp": 0,
		"qualification": {},   # 资质：出生引导结束后的园子试炼随机生成（QualificationSystem）
		"resources": {"元石": 200, "蛊虫": 3, "金砂": 5},
		"gu_beasts": {"玄金蛊": {"count": 3, "satiety": 80.0, "realm": 1, "starve": 0, "slot": "kongqiao"}},   # 蛊虫背包：蛊名 -> {数量/饱食/品级/饥饿天数/位置}（蛊谱见 GuCatalog；位置 kongqiao/hand/shoulder）
		"recipes": {},              # 炼蛊试炼进度：蛊名 -> {"progress": 0~100}（GuAlchemy 写入）
		"alchemy_streak": 0,        # 炼蛊连败计数（连败保底成功率用）
		"spouse": "",               # 婚配：已完婚配偶名（证婚所系统）
		"spouse_prospect": "",      # 婚配：已定亲对象名（证婚所系统）
		# ── 三背包（InventorySystem）──
		"equipment": {"护体": "粗布衣", "持器": ""},   # 身上穿的：槽位 -> 装备名（定攻防数值，出战生效）
		"kongqiao": {"zhenyuan": 0},                    # 空窍：真元存量（上限=元海成数×50，打坐产/突破耗）；蛊虫位置见 gu_beasts.slot（kongqiao/hand/shoulder）
		"inventory": {"items": {}, "extra_bags": 0},    # 物品栏：{物品名: 数量}，上限 10 格 + 额外背包×5
	}

# 身份描述（对话栏/UI 用）
static func _position_text(branch: String, aspiration: String) -> String:
	var branch_name := "二房铁脉" if branch == "二房" else "三房衡脉"
	return "嬴家" + branch_name + "·" + aspiration + "子弟·一转初阶"
