extends Node
## MapRegistry.gd - 多地图注册表（Autoload）
## 集中管理：地图清单、图集路径表、出口格、房间区域、固定角色出生点
## 天宝城为程序化生成的核心大城（60×50），外围资源区（矿脉/梯田/官道）为独立子图

const TILE_SIZE = 32

# 图集注册（atlas key -> 图片路径 / 每行瓦片数）
const ATLASES = {
	"floor":     {"path": "res://asset/maps/common/floor_atlas3.png",      "per_row": 5},
	"wall_c":    {"path": "res://asset/maps/common/wall_c3.png",          "per_row": 4},
	"wall_i":    {"path": "res://asset/maps/tianbao/wall_i3.png",         "per_row": 4},
	# AI 生成的 12 件家具（4列x3行）：0桌案 1柜台 2炼炉 3书架 / 4长桌 5药柜 6兵器架 7百岁碑 / 8座椅 9圆凳 10匾 11灯笼
	"furniture": {"path": "res://asset/maps/tianbao/furniture_atlas3.png", "per_row": 4},
	"seats":     {"path": "res://asset/maps/tianbao/furniture_atlas3.png", "per_row": 4},
	"deco":      {"path": "res://asset/maps/tianbao/furniture_atlas3.png", "per_row": 4},
	# 连续纹理采样的平铺地面/墙面（32×32，8列x2行）：从木头/青石地板/青石头/石头板/floor/wall/GPT大图 采样
	# 供外围地图（矿脉/梯田/官道）基底与新区铺图使用，待③补生成的正式瓦片集替换
	"ground_wood":     {"path": "res://asset/tiles/ground/wood.png",            "per_row": 8},
	"ground_bstone_floor": {"path": "res://asset/tiles/ground/blue_stone_floor.png", "per_row": 8},
	"ground_bstone_wall":  {"path": "res://asset/tiles/ground/blue_stone_wall.png",  "per_row": 8},
	"ground_stone":    {"path": "res://asset/tiles/ground/stone_plate.png",     "per_row": 8},
	"ground_floor":    {"path": "res://asset/tiles/ground/floor_plain.png",     "per_row": 8},
	"ground_wall":     {"path": "res://asset/tiles/ground/wall_plain.png",      "per_row": 8},
	"ground_gpt":      {"path": "res://asset/tiles/ground/gpt_scene.png",       "per_row": 8},
	# 外围三图素材（用户 GPT Image 生成大图 → 切格 32×32；未生成时生成器用现有图集兜底）
	# 北原官道
	"road_floor":  {"path": "res://asset/maps/north_road/road_floor.png",  "per_row": 8},
	"road_wall":   {"path": "res://asset/maps/north_road/road_wall.png",   "per_row": 4},
	"inn_furniture": {"path": "res://asset/maps/north_road/inn_furniture.png", "per_row": 4},
	"road_deco":   {"path": "res://asset/maps/north_road/road_deco.png",   "per_row": 4},
	# 黑铁山矿脉
	"mine_floor":  {"path": "res://asset/maps/mine/mine_floor.png",  "per_row": 8},
	"mine_wall":   {"path": "res://asset/maps/mine/mine_wall.png",   "per_row": 4},
	"mine_furniture": {"path": "res://asset/maps/mine/mine_furniture.png", "per_row": 4},
	"mine_deco":   {"path": "res://asset/maps/mine/mine_deco.png",   "per_row": 4},
	# 黑铁山梯田
	"terra_floor": {"path": "res://asset/maps/terrace/terra_floor.png", "per_row": 8},
	"terra_wall":  {"path": "res://asset/maps/terrace/terra_wall.png",  "per_row": 4},
	"terra_furniture": {"path": "res://asset/maps/terrace/terra_furniture.png", "per_row": 4},
	"terra_deco":  {"path": "res://asset/maps/terrace/terra_deco.png",  "per_row": 4},
	# 城内五子图（西市/宗祠内殿/族长府邸/藏书阁/刑堂地牢）素材（用户 GPT Image 生成后放入对应目录即生效）
	"wm_floor": {"path": "res://asset/maps/west_market/wm_floor.png", "per_row": 8},
	"wm_wall":  {"path": "res://asset/maps/west_market/wm_wall.png",  "per_row": 4},
	"wm_furn":  {"path": "res://asset/maps/west_market/wm_furn.png",  "per_row": 4},
	"ah_floor": {"path": "res://asset/maps/ancestral_hall/ah_floor.png", "per_row": 8},
	"ah_wall":  {"path": "res://asset/maps/ancestral_hall/ah_wall.png",  "per_row": 4},
	"ah_furn":  {"path": "res://asset/maps/ancestral_hall/ah_furn.png",  "per_row": 4},
	"pm_floor": {"path": "res://asset/maps/patriarch_manor/pm_floor.png", "per_row": 8},
	"pm_wall":  {"path": "res://asset/maps/patriarch_manor/pm_wall.png",  "per_row": 4},
	"pm_furn":  {"path": "res://asset/maps/patriarch_manor/pm_furn.png",  "per_row": 4},
	"lb_floor": {"path": "res://asset/maps/library/lb_floor.png", "per_row": 8},
	"lb_wall":  {"path": "res://asset/maps/library/lb_wall.png",  "per_row": 4},
	"lb_furn":  {"path": "res://asset/maps/library/lb_furn.png",  "per_row": 4},
	"dg_floor": {"path": "res://asset/maps/dungeon/dg_floor.png", "per_row": 8},
	"dg_wall":  {"path": "res://asset/maps/dungeon/dg_wall.png",  "per_row": 4},
	"dg_furn":  {"path": "res://asset/maps/dungeon/dg_furn.png",  "per_row": 4},
	# 城外新图素材（驿站/赤金矿/银星矿/矿工村/牧场/猎场/哨所/松林/渡口/水寨/赵家堡/周家堡/雪岭）
	"inn_floor": {"path": "res://asset/maps/inn/inn_floor.png", "per_row": 8},
	"inn_wall":  {"path": "res://asset/maps/inn/inn_wall.png",  "per_row": 4},
	"inn_furn2": {"path": "res://asset/maps/inn/inn_furn2.png", "per_row": 4},
	"rgm_floor": {"path": "res://asset/maps/red_gold_mine/rgm_floor.png", "per_row": 8},
	"rgm_wall":  {"path": "res://asset/maps/red_gold_mine/rgm_wall.png",  "per_row": 4},
	"rgm_furn":  {"path": "res://asset/maps/red_gold_mine/rgm_furn.png",  "per_row": 4},
	"svm_floor": {"path": "res://asset/maps/silver_mine/svm_floor.png", "per_row": 8},
	"svm_wall":  {"path": "res://asset/maps/silver_mine/svm_wall.png",  "per_row": 4},
	"svm_furn":  {"path": "res://asset/maps/silver_mine/svm_furn.png",  "per_row": 4},
	"mv_floor": {"path": "res://asset/maps/miner_village/mv_floor.png", "per_row": 8},
	"mv_wall":  {"path": "res://asset/maps/miner_village/mv_wall.png",  "per_row": 4},
	"mv_furn":  {"path": "res://asset/maps/miner_village/mv_furn.png",  "per_row": 4},
	"pa_floor": {"path": "res://asset/maps/pasture/pa_floor.png", "per_row": 8},
	"pa_wall":  {"path": "res://asset/maps/pasture/pa_wall.png",  "per_row": 4},
	"pa_furn":  {"path": "res://asset/maps/pasture/pa_furn.png",  "per_row": 4},
	"hg_floor": {"path": "res://asset/maps/hunting_ground/hg_floor.png", "per_row": 8},
	"hg_wall":  {"path": "res://asset/maps/hunting_ground/hg_wall.png",  "per_row": 4},
	"hg_furn":  {"path": "res://asset/maps/hunting_ground/hg_furn.png",  "per_row": 4},
	"op_floor": {"path": "res://asset/maps/outpost/op_floor.png", "per_row": 8},
	"op_wall":  {"path": "res://asset/maps/outpost/op_wall.png",  "per_row": 4},
	"op_furn":  {"path": "res://asset/maps/outpost/op_furn.png",  "per_row": 4},
	"pf_floor": {"path": "res://asset/maps/pine_forest/pf_floor.png", "per_row": 8},
	"pf_wall":  {"path": "res://asset/maps/pine_forest/pf_wall.png",  "per_row": 4},
	"pf_furn":  {"path": "res://asset/maps/pine_forest/pf_furn.png",  "per_row": 4},
	"fr_floor": {"path": "res://asset/maps/ferry/fr_floor.png", "per_row": 8},
	"fr_wall":  {"path": "res://asset/maps/ferry/fr_wall.png",  "per_row": 4},
	"fr_furn":  {"path": "res://asset/maps/ferry/fr_furn.png",  "per_row": 4},
	"ls_floor": {"path": "res://asset/maps/lake_stronghold/ls_floor.png", "per_row": 8},
	"ls_wall":  {"path": "res://asset/maps/lake_stronghold/ls_wall.png",  "per_row": 4},
	"ls_furn":  {"path": "res://asset/maps/lake_stronghold/ls_furn.png",  "per_row": 4},
	"zf_floor": {"path": "res://asset/maps/zhao_fort/zf_floor.png", "per_row": 8},
	"zf_wall":  {"path": "res://asset/maps/zhao_fort/zf_wall.png",  "per_row": 4},
	"zf_furn":  {"path": "res://asset/maps/zhao_fort/zf_furn.png",  "per_row": 4},
	"zof_floor": {"path": "res://asset/maps/zhou_fort/zof_floor.png", "per_row": 8},
	"zof_wall":  {"path": "res://asset/maps/zhou_fort/zof_wall.png",  "per_row": 4},
	"zof_furn":  {"path": "res://asset/maps/zhou_fort/zof_furn.png",  "per_row": 4},
	"sp_floor": {"path": "res://asset/maps/snow_pass/sp_floor.png", "per_row": 8},
	"sp_wall":  {"path": "res://asset/maps/snow_pass/sp_wall.png",  "per_row": 4},
	"sp_furn":  {"path": "res://asset/maps/snow_pass/sp_furn.png",  "per_row": 4},
}

# 带碰撞的图集（墙体）
const COLLISION_ATLASES = ["wall_c", "wall_i", "ground_bstone_wall", "ground_wall", "road_wall", "mine_wall", "terra_wall",
	"wm_wall", "ah_wall", "pm_wall", "lb_wall", "dg_wall",
	"inn_wall", "rgm_wall", "svm_wall", "mv_wall", "pa_wall", "hg_wall", "op_wall", "pf_wall", "fr_wall", "ls_wall", "zf_wall", "zof_wall", "sp_wall"]
# 带导航的图集（可走地板）
const NAVIGATION_ATLASES = ["floor", "ground_wood", "ground_bstone_floor", "ground_stone", "ground_floor", "ground_gpt", "road_floor", "mine_floor", "terra_floor",
	"wm_floor", "ah_floor", "pm_floor", "lb_floor", "dg_floor",
	"inn_floor", "rgm_floor", "svm_floor", "mv_floor", "pa_floor", "hg_floor", "op_floor", "pf_floor", "fr_floor", "ls_floor", "zf_floor", "zof_floor", "sp_floor"]

# 铺图时按此顺序创建图层
const LAYER_ORDER = ["WallAndFloor", "furniture", "seats", "deco"]

# 当前地图 ID（跨场景全局）
var current_map_id = "tianbao"

# 跨场景传送点（切换地图后玩家出生位置）
var pending_spawn: Vector2 = Vector2.INF
# 跨场景恢复的玩家控制角色
var player_character_name = ""

# 地图清单
var maps = {}

func _ready():
	_init_maps()

func _init_maps():
	maps = {
		"tianbao": {
			"name": "天宝城",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "这里是北原白秋原的天宝城，嬴家的根基之地。城墙以黑铁矿石熔铸，三面环水、一面靠山。城内有十字主街连通四门，坊市街热闹喧嚣，刑堂、学堂、商堂、工堂、膳堂、医庐、演武场、内议堂与族长府邸沿街而立，宗祠百岁碑立在东南。",
			"spawn": Vector2(976, 816),
			"exits": [
				{"cell": Vector2i(0, 25), "target_map": "north_road", "target_cell": Vector2i(47, 12), "label": "走出西门，前往北原官道"},
				{"cell": Vector2i(59, 25), "target_map": "mine", "target_cell": Vector2i(35, 6), "label": "走出东门，前往黑铁山矿脉"},
				{"cell": Vector2i(30, 49), "target_map": "terrace", "target_cell": Vector2i(17, 18), "label": "走出南门，前往黑铁山梯田"},
				{"cell": Vector2i(7, 13), "target_map": "west_market", "target_cell": Vector2i(47, 12), "label": "进商堂账房，前往西市坊市街"},
				{"cell": Vector2i(52, 27), "target_map": "ancestral_hall", "target_cell": Vector2i(0, 9), "label": "进宗祠，前往宗祠内殿"},
				{"cell": Vector2i(38, 39), "target_map": "patriarch_manor", "target_cell": Vector2i(0, 9), "label": "进族长府邸"},
				{"cell": Vector2i(16, 6), "target_map": "library", "target_cell": Vector2i(0, 9), "label": "进学堂书阁，前往藏书阁"},
				{"cell": Vector2i(14, 6), "target_map": "dungeon", "target_cell": Vector2i(0, 9), "label": "下刑堂地牢"},
			]
		},
		"north_road": {
			"name": "北原官道",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "天宝城外的北原官道，一条石板长路向白秋原深处延伸。道北设驿站与茶棚，行商在此歇脚打尖；道南立界碑，碑文记着北原地志。道旁是荒芜的原野，偶有行商车队与巡查卫队往来。",
			"spawn": Vector2(1408, 400),
			"exits": [
				{"cell": Vector2i(47, 12), "target_map": "tianbao", "target_cell": Vector2i(0, 25), "label": "沿官道返回天宝城"},
				{"cell": Vector2i(0, 12), "target_map": "inn", "target_cell": Vector2i(35, 9), "label": "向西，前往官道驿站"},
				{"cell": Vector2i(24, 0), "target_map": "snow_pass", "target_cell": Vector2i(17, 18), "label": "向北，深入北原雪岭"}
			]
		},
		"mine": {
			"name": "黑铁山矿脉",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "黑铁山矿脉，嬴家三条矿脉的源头，黑铁矿石在此开采。矿洞里凿痕密布，矿晶在壁缝中闪光，矿车在窄轨上往来。管事棚设在洞口，监工记着每担矿石的斤两。",
			"spawn": Vector2(1056, 208),
			"exits": [
				{"cell": Vector2i(35, 6), "target_map": "tianbao", "target_cell": Vector2i(59, 25), "label": "沿矿道返回天宝城"},
				{"cell": Vector2i(17, 0), "target_map": "red_gold_mine", "target_cell": Vector2i(17, 18), "label": "向北，深入赤金矿洞"},
				{"cell": Vector2i(17, 18), "target_map": "silver_mine", "target_cell": Vector2i(17, 0), "label": "向南，深入银星矿洞"},
				{"cell": Vector2i(0, 9), "target_map": "miner_village", "target_cell": Vector2i(35, 9), "label": "出矿，前往黑铁山村"}
			]
		},
		"terrace": {
			"name": "黑铁山梯田",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "黑铁山脚梯田百亩，农堂家老嬴谷在此以粮畜蛊虫催熟蛊麦、养铁蹄羊，是八万人口口粮的根基。田舍的谷仓堆满新粮，田埂间水渠潺潺，麦浪随风起伏。",
			"spawn": Vector2(560, 560),
			"exits": [
				{"cell": Vector2i(17, 18), "target_map": "tianbao", "target_cell": Vector2i(30, 49), "label": "沿田埂返回天宝城"},
				{"cell": Vector2i(0, 9), "target_map": "pasture", "target_cell": Vector2i(35, 9), "label": "出田埂，前往白秋原牧场"}
			]
		},
		# ── 城内五子图（进建筑切换地图） ──
		"west_market": {
			"name": "西市坊市街",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "天宝城西市坊市街，店铺摊位沿街而设，商堂账房坐落其间。蛊市交易便在这里的账房挂牌，逢五开市，人声鼎沸。",
			"spawn": Vector2(704, 576),
			"exits": [
				{"cell": Vector2i(47, 12), "target_map": "tianbao", "target_cell": Vector2i(7, 13), "label": "出西市，返回商堂门前"}
			]
		},
		"ancestral_hall": {
			"name": "宗祠内殿",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "嬴家宗祠内殿，长房嫡宗执掌之所。族印供于案上，祖传蛊虫库深藏后室，百岁碑立于殿前。每逢考核放榜与祭祖大典，族人在此聚首。",
			"spawn": Vector2(576, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "tianbao", "target_cell": Vector2i(52, 27), "label": "出宗祠，返回宗祠门前"}
			]
		},
		"patriarch_manor": {
			"name": "族长府邸",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "族长嬴渊的府邸。院中悬一柄未出鞘的黑铁剑，正厅陈列《玄金诀》剑谱，内议堂在宅院深处，兵、刑、商三堂常在此共议大事。",
			"spawn": Vector2(576, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "tianbao", "target_cell": Vector2i(38, 39), "label": "出府邸，返回府邸门前"}
			]
		},
		"library": {
			"name": "藏书阁",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "嬴家藏书阁，四壁书阁堆满《玄金诀》批注、蛊谱与族中典籍。学堂家老嬴仲兼管此处，族中子弟凭身份玉牌入内借阅功法蛊谱。",
			"spawn": Vector2(576, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "tianbao", "target_cell": Vector2i(16, 6), "label": "出藏书阁，返回学堂门前"}
			]
		},
		"dungeon": {
			"name": "刑堂地牢",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "刑堂地牢，刑堂家老嬴武执掌的律法之地。石阶往下是幽暗牢房，铁栏森然，墙上挂着刑蛊与铁索。触犯族规的族人、细作与叛族者皆关押于此。",
			"spawn": Vector2(576, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "tianbao", "target_cell": Vector2i(14, 6), "label": "上石阶，返回刑堂门前"}
			]
		},
		# ── 城外新图（官道/矿山/牧野/敌堡/雪岭） ──
		"inn": {
			"name": "官道驿站",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "北原官道西段的驿站，马厩与客栈连成一片，行商走卒在此歇脚换马。柜台后堆着干粮，茶炉日夜不熄，是出白秋原前的最后一站。",
			"spawn": Vector2(560, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "north_road", "target_cell": Vector2i(0, 12), "label": "出驿站，沿官道返回天宝城"}
			]
		},
		"red_gold_mine": {
			"name": "赤金矿洞",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "黑铁山腹的赤金矿洞，赤金矿石在壁缝中闪着暗红光。噬矿蛊在矿壁上啃食赤金矿，碎矿成粉。矿洞较浅，是嬴家第二条金道矿脉。",
			"spawn": Vector2(560, 528),
			"exits": [
				{"cell": Vector2i(17, 18), "target_map": "mine", "target_cell": Vector2i(17, 0), "label": "沿矿道返回黑铁山矿脉"}
			]
		},
		"silver_mine": {
			"name": "银星矿洞",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "黑铁山深处的银星矿洞，银星矿石如碎星嵌在岩壁，月光下熠熠生辉。矿洞幽深，只放老练矿工进去，是嬴家第三条金道矿脉。",
			"spawn": Vector2(560, 144),
			"exits": [
				{"cell": Vector2i(17, 0), "target_map": "mine", "target_cell": Vector2i(17, 18), "label": "沿矿道返回黑铁山矿脉"}
			]
		},
		"miner_village": {
			"name": "黑铁山村",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "黑铁山下的矿工村，百来户人家靠矿山过活。低矮的石屋错落，村口的管事棚发领矿具、记矿石斤两，酒肆茶寮在收工后热闹起来。",
			"spawn": Vector2(560, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "mine", "target_cell": Vector2i(0, 9), "label": "出村，沿矿道进黑铁山"}
			]
		},
		"pasture": {
			"name": "白秋原牧场",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "白秋原上的牧场，铁蹄羊漫坡啃食蛊麦茬，农堂牧人驱羊放牧。羊圈木栅连片，草垛堆在场院，是粮畜蛊虫催生铁蹄羊的牧区。",
			"spawn": Vector2(560, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "terrace", "target_cell": Vector2i(0, 9), "label": "回梯田，返回天宝城"},
				{"cell": Vector2i(17, 0), "target_map": "hunting_ground", "target_cell": Vector2i(17, 18), "label": "北上，前往白秋原猎场"},
				{"cell": Vector2i(0, 9), "target_map": "pine_forest", "target_cell": Vector2i(35, 9), "label": "西行，进入南岭松林"}
			]
		},
		"hunting_ground": {
			"name": "白秋原猎场",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "白秋原猎场，荒草齐腰，灌丛连片。兵堂家老嬴战操练族兵围猎之处，箭靶与猎棚散落其间，偶有野彘与荒狼出没。",
			"spawn": Vector2(560, 528),
			"exits": [
				{"cell": Vector2i(17, 18), "target_map": "pasture", "target_cell": Vector2i(17, 0), "label": "南下，返回牧场"},
				{"cell": Vector2i(17, 0), "target_map": "outpost", "target_cell": Vector2i(17, 18), "label": "北上，前往白秋原哨所"}
			]
		},
		"outpost": {
			"name": "白秋原哨所",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "白秋原北沿的哨所，木寨瞭望台高耸，防着赵家与周家的斥候越界。哨卒轮班放哨，夜里烽火台可望见北原深处的动静。",
			"spawn": Vector2(560, 528),
			"exits": [
				{"cell": Vector2i(17, 18), "target_map": "hunting_ground", "target_cell": Vector2i(17, 0), "label": "南下，返回猎场"},
				{"cell": Vector2i(35, 9), "target_map": "zhao_fort", "target_cell": Vector2i(0, 9), "label": "东行，逼近赵家堡"},
				{"cell": Vector2i(0, 9), "target_map": "zhou_fort", "target_cell": Vector2i(35, 9), "label": "西行，逼近周家堡"}
			]
		},
		"zhao_fort": {
			"name": "赵家堡",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "赵家的堡城，白秋原另一支金道势力。堡墙以土石夯筑，箭楼森然，商队入堡要验路引。赵家与嬴家明面结亲、暗里争矿脉。",
			"spawn": Vector2(704, 576),
			"exits": [
				{"cell": Vector2i(0, 9), "target_map": "outpost", "target_cell": Vector2i(35, 9), "label": "出堡，返回白秋原哨所"}
			]
		},
		"zhou_fort": {
			"name": "周家堡",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "周家的堡城，白秋原西缘的蛊师聚落。堡中多散户蛊师，客堂礼单常送至堡内。周家与嬴家若即若离，旁支散脉最易被其收买。",
			"spawn": Vector2(704, 576),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "outpost", "target_cell": Vector2i(0, 9), "label": "出堡，返回白秋原哨所"}
			]
		},
		"pine_forest": {
			"name": "南岭松林",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "南岭松林，黑松参天，落叶铺地。客堂采买常来伐木取材、采撷药材，林间偶有山匪与野兽。白鹿渡口就在林子南边。",
			"spawn": Vector2(560, 288),
			"exits": [
				{"cell": Vector2i(35, 9), "target_map": "pasture", "target_cell": Vector2i(0, 9), "label": "出松林，返回牧场"},
				{"cell": Vector2i(17, 18), "target_map": "ferry", "target_cell": Vector2i(17, 0), "label": "南行，前往白鹿渡口"}
			]
		},
		"ferry": {
			"name": "白鹿渡口",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "白鹿渡口，三面环水的水路码头。木栈道伸进湖里，客货船在这里靠岸，船夫吆喝着搬货。湖心隐约可见白鹿水寨的影子。",
			"spawn": Vector2(560, 144),
			"exits": [
				{"cell": Vector2i(17, 0), "target_map": "pine_forest", "target_cell": Vector2i(17, 18), "label": "离渡口，进南岭松林"},
				{"cell": Vector2i(17, 18), "target_map": "lake_stronghold", "target_cell": Vector2i(17, 0), "label": "登船，前往白鹿水寨"}
			]
		},
		"lake_stronghold": {
			"name": "白鹿水寨",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "湖心的白鹿水寨，水匪据岛而居。竹楼木寨围成环形，码头泊着快船，寨里囤着劫来的货物。嬴家商队过湖常要交买路钱。",
			"spawn": Vector2(560, 144),
			"exits": [
				{"cell": Vector2i(17, 0), "target_map": "ferry", "target_cell": Vector2i(17, 18), "label": "登船，返回白鹿渡口"}
			]
		},
		"snow_pass": {
			"name": "北原雪岭",
			"scene_name": "TianbaoCity",
			"data_path": "",
			"description": "北原深处的雪岭古道，积雪没踝，寒风刺骨。雪松挂满冰凌，脚印在雪地里很快被新雪覆上。传说雪岭深处有上古蛊仙洞府。",
			"spawn": Vector2(560, 528),
			"exits": [
				{"cell": Vector2i(17, 18), "target_map": "north_road", "target_cell": Vector2i(24, 0), "label": "沿雪岭返回北原官道"}
			]
		}
	}

# 获取地图数据（JSON 文件 或 程序生成）
func get_map_data(map_id: String) -> Dictionary:
	if not maps.has(map_id):
		push_error("MapRegistry: 未知地图 " + map_id)
		return {}
	var info = maps[map_id]
	if info.data_path != "":
		var f = FileAccess.open(info.data_path, FileAccess.READ)
		if f:
			var text = f.get_as_text()
			f.close()
			# 去掉 BOM（UTF-8 BOM 会导致 JSON 解析失败）
			if text.begins_with("\uFEFF"):
				text = text.substr(1)
			var data = JSON.parse_string(text)
			if data is Dictionary:
				return data
			push_error("MapRegistry: JSON 解析失败 " + info.data_path)
			return {}
	match map_id:
		"tianbao":
			return _generate_tianbao_city()
		"north_road":
			return _generate_north_road()
		"mine":
			return _generate_mine()
		"terrace":
			return _generate_terrace()
		# 城内五子图 + 城外十三图：统一走配置生成器
		_:
			var cfg: Dictionary = _map_cfg(map_id)
			if not cfg.is_empty():
				return _generate_from_cfg(cfg)
	return {}

# ============================================================
# 天宝城：程序化城市生成器（60×50）
# 布局：十字主街（3 格宽）分四象限 + 次级街道网格（1 格宽）
#       每个街区 = 一个房间区（开放地板），四边隔墙段围合，门洞统一朝街道
# 生成顺序：全图铺石板街道 -> 房间区地板 -> 隔墙段（门洞后置）-> 黑铁城墙 -> 城门 -> 家具
# ============================================================
const CITY_W = 60
const CITY_H = 50

# 街道网格（生成器内保证为地板，房间区矩形避开它们）：
#   横主街 y=24,25,26   竖主街 x=29,30,31
#   次级横街 y=12,38    次级竖街 x=15,45
# 房间区定义：rect = 内部地板区（含端点），floor = 地板索引，doors = 门洞格（在围墙上，朝街道）
const CITY_ROOMS = [
	{"name": "刑堂",   "rect": Rect2i(2, 2, 12, 9),   "floor": 0, "doors": [Vector2i(7, 11), Vector2i(14, 6)]},
	{"name": "学堂",   "rect": Rect2i(17, 2, 11, 9),  "floor": 0, "doors": [Vector2i(22, 11), Vector2i(16, 6)]},
	{"name": "工堂",   "rect": Rect2i(33, 2, 11, 9),  "floor": 0, "doors": [Vector2i(38, 11), Vector2i(32, 6)]},
	{"name": "演武场", "rect": Rect2i(47, 2, 11, 9),  "floor": 3, "doors": [Vector2i(52, 11), Vector2i(46, 6)]},
	{"name": "商堂",   "rect": Rect2i(2, 14, 12, 9),  "floor": 4, "doors": [Vector2i(7, 13), Vector2i(14, 18)]},
	{"name": "客堂",   "rect": Rect2i(17, 14, 11, 9), "floor": 4, "doors": [Vector2i(22, 13), Vector2i(16, 18)]},
	{"name": "膳堂",   "rect": Rect2i(33, 14, 11, 9), "floor": 4, "doors": [Vector2i(38, 13), Vector2i(32, 18)]},
	{"name": "医庐",   "rect": Rect2i(47, 14, 11, 9), "floor": 4, "doors": [Vector2i(52, 13), Vector2i(46, 18)]},
	{"name": "民居",   "rect": Rect2i(2, 28, 12, 9),  "floor": 4, "doors": [Vector2i(7, 27), Vector2i(14, 32)]},
	{"name": "民居",   "rect": Rect2i(17, 28, 11, 9), "floor": 4, "doors": [Vector2i(22, 27), Vector2i(16, 32)]},
	{"name": "内议堂", "rect": Rect2i(33, 28, 11, 9), "floor": 0, "doors": [Vector2i(38, 27), Vector2i(32, 32)]},
	{"name": "宗祠",   "rect": Rect2i(47, 28, 11, 9), "floor": 0, "doors": [Vector2i(52, 27), Vector2i(46, 32)]},
	{"name": "民居",   "rect": Rect2i(2, 40, 12, 8),  "floor": 4, "doors": [Vector2i(7, 39), Vector2i(14, 44)]},
	{"name": "证婚所", "rect": Rect2i(17, 40, 11, 8), "floor": 4, "doors": [Vector2i(22, 39), Vector2i(16, 44)]},
	{"name": "族长府邸", "rect": Rect2i(33, 40, 11, 8), "floor": 4, "doors": [Vector2i(38, 39), Vector2i(32, 44)]},
	{"name": "民居",   "rect": Rect2i(47, 40, 11, 8), "floor": 4, "doors": [Vector2i(52, 39), Vector2i(46, 44)]},
]

# 家具（furniture）/ 座位（seats）/ 装饰（deco）——坐标对应新房间区
const CITY_FURNITURE = [
	# 刑堂
	{"layer": "furniture", "cell": Vector2i(5, 4),  "index": 0},   # 审案桌
	{"layer": "seats",     "cell": Vector2i(3, 8),  "index": 8},   # 座椅
	# 学堂
	{"layer": "furniture", "cell": Vector2i(22, 3), "index": 3},   # 书架
	# 商堂
	{"layer": "furniture", "cell": Vector2i(7, 16), "index": 1},   # 柜台
	# 礼宾堂
	{"layer": "furniture", "cell": Vector2i(22, 16), "index": 0},   # 礼案
	{"layer": "deco",      "cell": Vector2i(18, 14), "index": 10},  # 匾
	# 工堂
	{"layer": "furniture", "cell": Vector2i(36, 4), "index": 2},   # 炼炉
	{"layer": "furniture", "cell": Vector2i(40, 6), "index": 0},   # 工作台
	{"layer": "furniture", "cell": Vector2i(43, 3), "index": 2},   # 锻造台
	{"layer": "seats",     "cell": Vector2i(36, 7), "index": 9},
	{"layer": "seats",     "cell": Vector2i(37, 7), "index": 9},
	# 膳堂
	{"layer": "furniture", "cell": Vector2i(38, 17), "index": 4},  # 长桌
	# 医庐
	{"layer": "furniture", "cell": Vector2i(52, 16), "index": 5},  # 药柜
	# 演武场
	{"layer": "furniture", "cell": Vector2i(50, 5),  "index": 6},  # 兵器架
	{"layer": "furniture", "cell": Vector2i(52, 5),  "index": 6},
	# 内议堂
	{"layer": "furniture", "cell": Vector2i(38, 30), "index": 0},  # 中央长案
	{"layer": "seats",     "cell": Vector2i(35, 32), "index": 8},
	{"layer": "seats",     "cell": Vector2i(41, 32), "index": 8},
	{"layer": "deco",      "cell": Vector2i(43, 28), "index": 10},  # 匾
	# 宗祠
	{"layer": "furniture", "cell": Vector2i(52, 30), "index": 7},  # 百岁碑
	# 族长府邸
	{"layer": "furniture", "cell": Vector2i(38, 42), "index": 0},  # 书案
	{"layer": "furniture", "cell": Vector2i(42, 44), "index": 1},  # 案几
	{"layer": "seats",     "cell": Vector2i(40, 42), "index": 8},
	{"layer": "deco",      "cell": Vector2i(33, 40), "index": 10},  # 匾
	# 坊市摊位（街道上）
	{"layer": "furniture", "cell": Vector2i(7, 25),  "index": 0},
	{"layer": "furniture", "cell": Vector2i(22, 25), "index": 1},
	{"layer": "furniture", "cell": Vector2i(30, 6),  "index": 0},
	{"layer": "furniture", "cell": Vector2i(30, 32), "index": 1},
	{"layer": "furniture", "cell": Vector2i(45, 18), "index": 0},
	{"layer": "furniture", "cell": Vector2i(15, 25), "index": 1},
	# 证婚所（南门内中轴，客堂执礼）
	{"layer": "furniture", "cell": Vector2i(22, 43), "index": 0},   # 礼案（婚书案）
	{"layer": "deco",      "cell": Vector2i(20, 43), "index": 10},  # 花烛
	{"layer": "deco",      "cell": Vector2i(24, 43), "index": 10},  # 花烛
	{"layer": "seats",     "cell": Vector2i(22, 45), "index": 8},   # 执礼座
	{"layer": "deco",      "cell": Vector2i(17, 40), "index": 10},  # 门楣匾
	{"layer": "furniture", "cell": Vector2i(18, 41), "index": 5},   # 姻缘簿柜（药柜样式代用）
	# 城墙内侧灯笼
	{"layer": "deco", "cell": Vector2i(1, 5),  "index": 11},
	{"layer": "deco", "cell": Vector2i(1, 20), "index": 11},
	{"layer": "deco", "cell": Vector2i(1, 30), "index": 11},
	{"layer": "deco", "cell": Vector2i(1, 43), "index": 11},
	{"layer": "deco", "cell": Vector2i(58, 5),  "index": 11},
	{"layer": "deco", "cell": Vector2i(58, 20), "index": 11},
	{"layer": "deco", "cell": Vector2i(58, 30), "index": 11},
	{"layer": "deco", "cell": Vector2i(58, 43), "index": 11},
	{"layer": "deco", "cell": Vector2i(30, 1),  "index": 11},
	{"layer": "deco", "cell": Vector2i(30, 48), "index": 11},
]

func _generate_tianbao_city() -> Dictionary:
	var wf := {}
	var W := CITY_W
	var H := CITY_H
	# 1) 全图铺石板（街道地面：主街/次级街/房间外空地，房间区随后覆盖）
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			wf["%d,%d" % [x, y]] = {"atlas": "floor", "index": 7}
	# 2) 收集全部门洞（跨房间统一开洞，避免相邻共墙把门堵上）
	var city_doors := {}
	for b in CITY_ROOMS:
		for d in b.get("doors", []):
			city_doors["%d,%d" % [d.x, d.y]] = true
	# 3) 房间区（内部地板 + 四边隔墙段，门洞格跳过不铺墙）
	for b in CITY_ROOMS:
		_build_room(wf, b)
	# 4) 统一开洞：所有门洞格铺石板（覆盖任何残留墙格）
	for key in city_doors:
		wf[key] = {"atlas": "floor", "index": 7}
	# 5) 黑铁城墙（顶行墙顶收尾 / 底行基座收尾）
	for x in range(W):
		wf["%d,0" % x] = {"atlas": "wall_i", "index": 3}
		wf["%d,%d" % [x, H - 1]] = {"atlas": "wall_i", "index": 4}
	for y in range(1, H - 1):
		wf["0,%d" % y] = {"atlas": "wall_i", "index": 0}
		wf["%d,%d" % [W - 1, y]] = {"atlas": "wall_i", "index": 0}
	wf["0,%d" % (H - 2)] = {"atlas": "wall_i", "index": 4}
	wf["%d,%d" % [W - 1, H - 2]] = {"atlas": "wall_i", "index": 4}
	# 6) 城门：西门 / 东门 / 南门（墙开洞铺石板，直通主街）
	wf["0,25"] = {"atlas": "floor", "index": 7}
	wf["59,25"] = {"atlas": "floor", "index": 7}
	wf["30,49"] = {"atlas": "floor", "index": 7}
	# 7) 家具 / 座位 / 装饰
	var furniture := {}
	var seats := {}
	var deco := {}
	for f in CITY_FURNITURE:
		var layer: String = f["layer"]
		var cell: Vector2i = f["cell"]
		var entry = {"atlas": _atlas_for_layer(layer), "index": f["index"]}
		match layer:
			"furniture":
				furniture["%d,%d" % [cell.x, cell.y]] = entry
			"seats":
				seats["%d,%d" % [cell.x, cell.y]] = entry
			"deco":
				deco["%d,%d" % [cell.x, cell.y]] = entry
	return {
		"width": W,
		"height": H,
		"layers": {
			"WallAndFloor": wf,
			"furniture": furniture,
			"seats": seats,
			"deco": deco
		}
	}

# 铺一个房间区：内部地板 -> 四边隔墙段（青石墙）-> 门洞（铺石板）
# 隔墙段收尾：顶边墙顶 / 底边基座 / 左右墙身
static func _build_room(wf: Dictionary, b: Dictionary) -> void:
	var rect: Rect2i = b["rect"]
	var floor_idx: int = b["floor"]
	var doors: Array = b.get("doors", [])
	var x0: int = rect.position.x
	var y0: int = rect.position.y
	var x1: int = rect.position.x + rect.size.x - 1
	var y1: int = rect.position.y + rect.size.y - 1
	# 内部地板
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			wf["%d,%d" % [x, y]] = {"atlas": "floor", "index": floor_idx}
	# 隔墙段（外圈 1 格；顶边墙顶收尾、底边基座收尾、左右墙身）
	var wall_cells := {}
	for x in range(x0 - 1, x1 + 2):
		wall_cells["%d,%d" % [x, y0 - 1]] = 2
		wall_cells["%d,%d" % [x, y1 + 1]] = 3
	for y in range(y0 - 1, y1 + 2):
		wall_cells["%d,%d" % [x0 - 1, y]] = 0
		wall_cells["%d,%d" % [x1 + 1, y]] = 0
	# 门洞：墙格让位，铺石板（后置统一处理）
	for d in doors:
		wall_cells.erase("%d,%d" % [d.x, d.y])
		wf["%d,%d" % [d.x, d.y]] = {"atlas": "floor", "index": 7}
	# 写入墙
	for key in wall_cells:
		wf[key] = {"atlas": "wall_c", "index": wall_cells[key]}

static func _atlas_for_layer(layer: String) -> String:
	match layer:
		"furniture":
			return "furniture"
		"seats":
			return "seats"
		"deco":
			return "deco"
	return "furniture"

# ============================================================
# 北原官道（48×24）：东西向石板官道 + 道北驿站/茶棚 + 道南界碑 + 荒原装饰
# 素材未生成时：地板/墙用现有图集兜底，家具装饰不铺（保证可玩可跑）
# ============================================================
const ROAD_W = 48
const ROAD_H = 24

# 素材是否已生成（用户 GPT Image 大图切格后放入对应目录即生效）
static func _atlas_available(atlas_key: String) -> bool:
	return ResourceLoader.exists(String(ATLASES.get(atlas_key, {}).get("path", "")))

func _generate_north_road() -> Dictionary:
	var W := ROAD_W
	var H := ROAD_H
	var wf := {}
	var furniture := {}
	var seats := {}
	var deco := {}
	var floor_key := "road_floor" if _atlas_available("road_floor") else "floor"
	var wall_key := "road_wall" if _atlas_available("road_wall") else "wall_c"
	var inn_key := "inn_furniture" if _atlas_available("inn_furniture") else "furniture"
	var deco_on := _atlas_available("road_deco")
	# 1) 全图荒原泥土
	for y in range(H):
		for x in range(W):
			wf["%d,%d" % [x, y]] = {"atlas": floor_key, "index": 1 if floor_key == "road_floor" else 7}
	# 2) 官道（三格宽石板路，直通东西）
	for y in range(11, 14):
		for x in range(1, W - 1):
			wf["%d,%d" % [x, y]] = {"atlas": floor_key, "index": 0}
	# 3) 道北驿站与茶棚（内部地板 + 外圈墙 + 门洞朝官道）
	_build_road_building(wf, Rect2i(6, 3, 12, 8), Vector2i(12, 11), floor_key, wall_key)
	_build_road_building(wf, Rect2i(28, 3, 10, 8), Vector2i(32, 11), floor_key, wall_key)
	# 4) 边界墙（顶行墙顶 / 底行基座 / 左右墙身），东端开官道口（返回天宝城）
	for x in range(W):
		wf["%d,0" % x] = {"atlas": wall_key, "index": 2}
		wf["%d,%d" % [x, H - 1]] = {"atlas": wall_key, "index": 3}
	for y in range(1, H - 1):
		wf["0,%d" % y] = {"atlas": wall_key, "index": 0}
		wf["%d,%d" % [W - 1, y]] = {"atlas": wall_key, "index": 0}
	wf["0,%d" % (H - 2)] = {"atlas": wall_key, "index": 3}
	wf["%d,%d" % [W - 1, H - 2]] = {"atlas": wall_key, "index": 3}
	wf["%d,12" % (W - 1)] = {"atlas": floor_key, "index": 0}
	# 新出口：西端开官道口（前往官道驿站）/ 北端开官道口（前往北原雪岭）
	wf["0,12"] = {"atlas": floor_key, "index": 0}
	wf["24,0"] = {"atlas": floor_key, "index": 0}
	# 5) 家具 / 座位 / 装饰
	# 驿站：柜台 / 床 / 长桌 / 茶炉 / 货架 / 座椅
	furniture["6,4"] = {"atlas": inn_key, "index": 0}
	furniture["9,4"] = {"atlas": inn_key, "index": 1}
	furniture["13,5"] = {"atlas": inn_key, "index": 2}
	furniture["7,8"] = {"atlas": inn_key, "index": 3}
	furniture["16,4"] = {"atlas": inn_key, "index": 4}
	seats["11,7"] = {"atlas": "seats", "index": 8}
	seats["12,7"] = {"atlas": "seats", "index": 8}
	# 茶棚：茶炉 / 桌凳
	furniture["30,5"] = {"atlas": inn_key, "index": 3}
	furniture["34,6"] = {"atlas": inn_key, "index": 2}
	seats["33,8"] = {"atlas": "seats", "index": 8}
	seats["35,8"] = {"atlas": "seats", "index": 8}
	if deco_on:
		# 界碑区：界碑 / 枯树 / 荒草 / 碎石 / 木栅栏
		deco["23,17"] = {"atlas": "road_deco", "index": 0}
		deco["21,15"] = {"atlas": "road_deco", "index": 1}
		deco["26,19"] = {"atlas": "road_deco", "index": 1}
		deco["20,19"] = {"atlas": "road_deco", "index": 2}
		deco["24,21"] = {"atlas": "road_deco", "index": 3}
		deco["27,16"] = {"atlas": "road_deco", "index": 4}
		# 荒原散布（避开路与建筑）
		deco["2,5"] = {"atlas": "road_deco", "index": 2}
		deco["3,15"] = {"atlas": "road_deco", "index": 2}
		deco["4,20"] = {"atlas": "road_deco", "index": 1}
		deco["14,15"] = {"atlas": "road_deco", "index": 2}
		deco["18,18"] = {"atlas": "road_deco", "index": 1}
		deco["24,5"] = {"atlas": "road_deco", "index": 2}
		deco["36,15"] = {"atlas": "road_deco", "index": 3}
		deco["38,19"] = {"atlas": "road_deco", "index": 2}
		deco["40,21"] = {"atlas": "road_deco", "index": 1}
		deco["43,5"] = {"atlas": "road_deco", "index": 2}
		deco["44,15"] = {"atlas": "road_deco", "index": 3}
		deco["45,19"] = {"atlas": "road_deco", "index": 2}
	return {
		"width": W,
		"height": H,
		"layers": {
			"WallAndFloor": wf,
			"furniture": furniture,
			"seats": seats,
			"deco": deco
		}
	}

# 野外建筑：内部地板 + 外圈墙（顶边墙顶/底边基座/左右墙身）+ 门洞铺地板
static func _build_road_building(wf: Dictionary, rect: Rect2i, door: Vector2i, floor_key: String, wall_key: String) -> void:
	var x0: int = rect.position.x
	var y0: int = rect.position.y
	var x1: int = x0 + rect.size.x - 1
	var y1: int = y0 + rect.size.y - 1
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			wf["%d,%d" % [x, y]] = {"atlas": floor_key, "index": 0}
	var wall_cells := {}
	for x in range(x0 - 1, x1 + 2):
		wall_cells["%d,%d" % [x, y0 - 1]] = 2
		wall_cells["%d,%d" % [x, y1 + 1]] = 3
	for y in range(y0 - 1, y1 + 2):
		wall_cells["%d,%d" % [x0 - 1, y]] = 0
		wall_cells["%d,%d" % [x1 + 1, y]] = 0
	wall_cells.erase("%d,%d" % [door.x, door.y])
	wf["%d,%d" % [door.x, door.y]] = {"atlas": floor_key, "index": 0}
	for key in wall_cells:
		wf[key] = {"atlas": wall_key, "index": wall_cells[key]}

# ============================================================
# 黑铁山矿脉（36×19）：矿洞地面 + 矿晶柱障碍（巷道）+ 管事棚 + 矿车轨道
# ============================================================
const MINE_W = 36
const MINE_H = 19

func _generate_mine() -> Dictionary:
	var W := MINE_W
	var H := MINE_H
	var wf := {}
	var furniture := {}
	var seats := {}
	var deco := {}
	var floor_key := "mine_floor" if _atlas_available("mine_floor") else "floor"
	var wall_key := "mine_wall" if _atlas_available("mine_wall") else "wall_i"
	var furn_key := "mine_furniture" if _atlas_available("mine_furniture") else "furniture"
	# 1) 全图矿洞地面
	for y in range(H):
		for x in range(W):
			wf["%d,%d" % [x, y]] = {"atlas": floor_key, "index": 0}
	# 2) 边界墙（山体岩壁），东端开矿道口（返回天宝城）
	for x in range(W):
		wf["%d,0" % x] = {"atlas": wall_key, "index": 2}
		wf["%d,%d" % [x, H - 1]] = {"atlas": wall_key, "index": 3}
	for y in range(1, H - 1):
		wf["0,%d" % y] = {"atlas": wall_key, "index": 0}
		wf["%d,%d" % [W - 1, y]] = {"atlas": wall_key, "index": 0}
	wf["0,%d" % (H - 2)] = {"atlas": wall_key, "index": 3}
	wf["%d,%d" % [W - 1, H - 2]] = {"atlas": wall_key, "index": 3}
	wf["%d,6" % (W - 1)] = {"atlas": floor_key, "index": 0}
	# 新出口：北端赤金矿洞 / 南端银星矿洞 / 西端黑铁山村
	wf["17,0"] = {"atlas": floor_key, "index": 0}
	wf["17,18"] = {"atlas": floor_key, "index": 0}
	wf["0,9"] = {"atlas": floor_key, "index": 0}
	# 3) 管事棚（北侧洞口）：内地板 + 墙 + 门朝南
	_build_road_building(wf, Rect2i(4, 3, 9, 6), Vector2i(8, 9), floor_key, wall_key)
	# 4) 矿晶柱（带碰撞岩柱，围出巷道）
	for c in [Vector2i(13, 5), Vector2i(20, 4), Vector2i(27, 7), Vector2i(13, 11), Vector2i(20, 12), Vector2i(27, 12), Vector2i(10, 14), Vector2i(24, 15), Vector2i(32, 10)]:
		wf["%d,%d" % [c.x, c.y]] = {"atlas": wall_key, "index": 5}
	# 5) 家具：管事桌 / 矿车 / 工具箱 / 镐架 + 沿主巷的矿车轨道
	furniture["6,4"] = {"atlas": furn_key, "index": 4}
	furniture["10,6"] = {"atlas": furn_key, "index": 0}
	furniture["5,7"] = {"atlas": furn_key, "index": 2}
	furniture["11,4"] = {"atlas": furn_key, "index": 3}
	deco["5,4"] = {"atlas": "deco", "index": 11}
	for x in range(16, 34):
		furniture["%d,8" % x] = {"atlas": furn_key, "index": 1}
	return {
		"width": W,
		"height": H,
		"layers": {
			"WallAndFloor": wf,
			"furniture": furniture,
			"seats": seats,
			"deco": deco
		}
	}

# ============================================================
# 黑铁山梯田（36×19）：田舍 + 梯田田埂/水渠 + 田间装饰
# ============================================================
const TERRACE_W = 36
const TERRACE_H = 19

func _generate_terrace() -> Dictionary:
	var W := TERRACE_W
	var H := TERRACE_H
	var wf := {}
	var furniture := {}
	var seats := {}
	var deco := {}
	var floor_key := "terra_floor" if _atlas_available("terra_floor") else "floor"
	var wall_key := "terra_wall" if _atlas_available("terra_wall") else "wall_c"
	var furn_key := "terra_furniture" if _atlas_available("terra_furniture") else "furniture"
	# 1) 全图田土
	for y in range(H):
		for x in range(W):
			wf["%d,%d" % [x, y]] = {"atlas": floor_key, "index": 0}
	# 2) 梯田田埂（横条，泥土埂 / 水渠）
	for y in [11, 14, 17]:
		for x in range(1, W - 1):
			wf["%d,%d" % [x, y]] = {"atlas": floor_key, "index": 1}
	# 3) 边界墙，南端开田口（返回天宝城）
	for x in range(W):
		wf["%d,0" % x] = {"atlas": wall_key, "index": 2}
		wf["%d,%d" % [x, H - 1]] = {"atlas": wall_key, "index": 3}
	for y in range(1, H - 1):
		wf["0,%d" % y] = {"atlas": wall_key, "index": 0}
		wf["%d,%d" % [W - 1, y]] = {"atlas": wall_key, "index": 0}
	wf["0,%d" % (H - 2)] = {"atlas": wall_key, "index": 3}
	wf["%d,%d" % [W - 1, H - 2]] = {"atlas": wall_key, "index": 3}
	wf["17,%d" % (H - 1)] = {"atlas": floor_key, "index": 0}
	# 新出口：西端开田口（前往白秋原牧场）
	wf["0,9"] = {"atlas": floor_key, "index": 0}
	# 4) 田舍（北侧）：内地板 + 墙 + 门朝南
	_build_road_building(wf, Rect2i(10, 2, 14, 7), Vector2i(17, 9), floor_key, wall_key)
	# 5) 家具：谷仓 / 农具架 / 稻草堆 / 水车 / 打谷石
	furniture["11,3"] = {"atlas": furn_key, "index": 5}
	furniture["13,5"] = {"atlas": furn_key, "index": 1}
	furniture["18,3"] = {"atlas": furn_key, "index": 2}
	furniture["22,5"] = {"atlas": furn_key, "index": 3}
	furniture["16,7"] = {"atlas": furn_key, "index": 4}
	# 6) 田间装饰：稻草人 / 稻苗麦穗 / 篱笆（素材缺失不铺）
	if _atlas_available("terra_deco"):
		deco["8,13"] = {"atlas": "terra_deco", "index": 5}
		for c in [Vector2i(6, 10), Vector2i(14, 10), Vector2i(22, 10), Vector2i(30, 10), Vector2i(10, 16), Vector2i(18, 16), Vector2i(26, 16)]:
			deco["%d,%d" % [c.x, c.y]] = {"atlas": "terra_deco", "index": 0}
		for c in [Vector2i(9, 13), Vector2i(17, 13), Vector2i(25, 13), Vector2i(29, 13), Vector2i(12, 15), Vector2i(20, 15), Vector2i(28, 15)]:
			deco["%d,%d" % [c.x, c.y]] = {"atlas": "terra_deco", "index": 1}
		deco["5,11"] = {"atlas": "terra_deco", "index": 4}
		deco["33,11"] = {"atlas": "terra_deco", "index": 4}
		deco["4,17"] = {"atlas": "terra_deco", "index": 4}
		deco["32,17"] = {"atlas": "terra_deco", "index": 4}
	return {
		"width": W,
		"height": H,
		"layers": {
			"WallAndFloor": wf,
			"furniture": furniture,
			"seats": seats,
			"deco": deco
		}
	}

# ============================================================
# 通用地图生成器（18 张新图：城内五子图 + 城外十三图）
# cfg 字段：
#   w/h 尺寸；floor_key/wall_key/furn_key 专属图集（未生成时兜底 floor/wall_c/furniture）
#   fill_index 全图填充地板索引；border 四周边界墙；border_opens 边界门洞格（出口）
#   buildings=[{rect,door}] 建筑；collisions=障碍格（墙 index5）
#   furniture=[{cell,index,layer}] 家具/座位/装饰
# ============================================================
static func _map_cfg(map_id: String) -> Dictionary:
	match map_id:
		# ── 城内五子图（室内，边界墙 + 出口开西侧） ──
		"west_market":
			return {
				"w": 48, "h": 24, "floor_key": "wm_floor", "wall_key": "wm_wall", "furn_key": "wm_furn",
				"fill_index": 7, "border": true, "border_opens": [Vector2i(47, 12)],
				"buildings": [
					{"rect": Rect2i(18, 6, 12, 12), "door": Vector2i(24, 18), "floor_idx": 4},  # 商堂账房
					{"rect": Rect2i(4, 3, 8, 8), "door": Vector2i(8, 11), "floor_idx": 0},      # 西市东铺
					{"rect": Rect2i(34, 3, 9, 8), "door": Vector2i(38, 11), "floor_idx": 0},    # 西市西铺
				],
				"furniture": [
					{"cell": Vector2i(24, 8), "index": 1, "layer": "furniture"},   # 账房柜台
					{"cell": Vector2i(20, 10), "index": 0, "layer": "furniture"},  # 账案
					{"cell": Vector2i(28, 10), "index": 3, "layer": "furniture"},  # 账册架
					{"cell": Vector2i(8, 5), "index": 1, "layer": "furniture"},    # 东铺柜台
					{"cell": Vector2i(38, 5), "index": 1, "layer": "furniture"},   # 西铺柜台
				],
				# 街边摊位（街道行）
				"stalls": [Vector2i(6, 12), Vector2i(12, 12), Vector2i(14, 12), Vector2i(30, 12), Vector2i(34, 12), Vector2i(40, 12), Vector2i(43, 12), Vector2i(45, 12)],
			}
		"ancestral_hall":
			return {
				"w": 36, "h": 19, "floor_key": "ah_floor", "wall_key": "ah_wall", "furn_key": "ah_furn",
				"fill_index": 0, "border": true, "border_opens": [Vector2i(0, 9)],
				"buildings": [
					{"rect": Rect2i(10, 2, 16, 14), "door": Vector2i(17, 16), "floor_idx": 0},  # 宗祠大殿
					{"rect": Rect2i(26, 3, 8, 10), "door": Vector2i(26, 8), "floor_idx": 4},     # 蛊虫库
				],
				"furniture": [
					{"cell": Vector2i(17, 6), "index": 7, "layer": "furniture"},   # 百岁碑
					{"cell": Vector2i(14, 10), "index": 0, "layer": "furniture"},  # 族印案
					{"cell": Vector2i(20, 10), "index": 0, "layer": "furniture"},
					{"cell": Vector2i(14, 12), "index": 8, "layer": "seats"},
					{"cell": Vector2i(20, 12), "index": 8, "layer": "seats"},
					{"cell": Vector2i(29, 6), "index": 5, "layer": "furniture"},   # 蛊虫库药柜样式
					{"cell": Vector2i(29, 9), "index": 5, "layer": "furniture"},
					{"cell": Vector2i(16, 2), "index": 10, "layer": "deco"},       # 匾
					{"cell": Vector2i(18, 2), "index": 10, "layer": "deco"},
				],
			}
		"patriarch_manor":
			return {
				"w": 36, "h": 19, "floor_key": "pm_floor", "wall_key": "pm_wall", "furn_key": "pm_furn",
				"fill_index": 4, "border": true, "border_opens": [Vector2i(0, 9)],
				"buildings": [
					{"rect": Rect2i(8, 2, 20, 12), "door": Vector2i(17, 14), "floor_idx": 4},   # 府邸正厅
					{"rect": Rect2i(10, 4, 6, 8), "door": Vector2i(13, 12), "floor_idx": 0},    # 内议堂
				],
				"furniture": [
					{"cell": Vector2i(17, 5), "index": 0, "layer": "furniture"},  # 主案
					{"cell": Vector2i(13, 6), "index": 0, "layer": "furniture"},  # 内议长案
					{"cell": Vector2i(11, 9), "index": 8, "layer": "seats"},
					{"cell": Vector2i(15, 9), "index": 8, "layer": "seats"},
					{"cell": Vector2i(24, 6), "index": 3, "layer": "furniture"},  # 剑谱书阁
					{"cell": Vector2i(24, 9), "index": 6, "layer": "furniture"},  # 兵器架
					{"cell": Vector2i(8, 2), "index": 10, "layer": "deco"},
				],
			}
		"library":
			return {
				"w": 36, "h": 19, "floor_key": "lb_floor", "wall_key": "lb_wall", "furn_key": "lb_furn",
				"fill_index": 0, "border": true, "border_opens": [Vector2i(0, 9)],
				"buildings": [
					{"rect": Rect2i(6, 2, 24, 14), "door": Vector2i(17, 16), "floor_idx": 0},  # 书阁
				],
				"furniture": [
					{"cell": Vector2i(10, 5), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(14, 5), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(10, 10), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(14, 10), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(22, 5), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(26, 5), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(22, 10), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(26, 10), "index": 3, "layer": "furniture"},
					{"cell": Vector2i(17, 8), "index": 0, "layer": "furniture"},  # 阅案
					{"cell": Vector2i(15, 11), "index": 8, "layer": "seats"},
					{"cell": Vector2i(19, 11), "index": 8, "layer": "seats"},
				],
			}
		"dungeon":
			return {
				"w": 36, "h": 19, "floor_key": "dg_floor", "wall_key": "dg_wall", "furn_key": "dg_furn",
				"fill_index": 3, "border": true, "border_opens": [Vector2i(0, 9)],
				"buildings": [
					{"rect": Rect2i(4, 2, 12, 14), "door": Vector2i(10, 16), "floor_idx": 3},  # 左牢区
					{"rect": Rect2i(20, 2, 12, 14), "door": Vector2i(26, 16), "floor_idx": 3}, # 右牢区
				],
				"collisions": [
					Vector2i(10, 4), Vector2i(10, 6), Vector2i(10, 8), Vector2i(10, 10), Vector2i(10, 12),  # 铁栏
					Vector2i(26, 4), Vector2i(26, 6), Vector2i(26, 8), Vector2i(26, 10), Vector2i(26, 12),
				],
				"furniture": [
					{"cell": Vector2i(17, 4), "index": 6, "layer": "furniture"},   # 刑架
					{"cell": Vector2i(17, 8), "index": 0, "layer": "furniture"},   # 审案桌
					{"cell": Vector2i(17, 12), "index": 8, "layer": "seats"},
					{"cell": Vector2i(6, 3), "index": 2, "layer": "furniture"},    # 烙炉
					{"cell": Vector2i(30, 3), "index": 2, "layer": "furniture"},
				],
			}
		# ── 城外十三图（野外/矿区/城堡） ──
		"inn":
			return {
				"w": 36, "h": 19, "floor_key": "inn_floor", "wall_key": "inn_wall", "furn_key": "inn_furn2",
				"fill_index": 7, "border": true, "border_opens": [Vector2i(35, 9)],
				"buildings": [
					{"rect": Rect2i(4, 3, 14, 10), "door": Vector2i(11, 13), "floor_idx": 4},  # 客栈
					{"rect": Rect2i(24, 3, 8, 10), "door": Vector2i(28, 13), "floor_idx": 3},  # 马厩
				],
				"furniture": [
					{"cell": Vector2i(6, 5), "index": 1, "layer": "furniture"},   # 柜台
					{"cell": Vector2i(12, 5), "index": 4, "layer": "furniture"},  # 长桌
					{"cell": Vector2i(15, 5), "index": 4, "layer": "furniture"},
					{"cell": Vector2i(8, 10), "index": 3, "layer": "furniture"},   # 货架
					{"cell": Vector2i(26, 5), "index": 2, "layer": "furniture"},   # 草料槽
					{"cell": Vector2i(12, 8), "index": 8, "layer": "seats"},
					{"cell": Vector2i(15, 8), "index": 8, "layer": "seats"},
					{"cell": Vector2i(4, 3), "index": 10, "layer": "deco"},
				],
			}
		"red_gold_mine":
			return {
				"w": 36, "h": 19, "floor_key": "rgm_floor", "wall_key": "rgm_wall", "furn_key": "rgm_furn",
				"fill_index": 0, "border": true, "border_opens": [Vector2i(17, 18)],
				"collisions": [
					Vector2i(8, 4), Vector2i(14, 5), Vector2i(22, 4), Vector2i(28, 6),
					Vector2i(9, 12), Vector2i(16, 13), Vector2i(24, 12), Vector2i(30, 11),
					Vector2i(12, 8), Vector2i(26, 9),
				],
				"furniture": [
					{"cell": Vector2i(6, 8), "index": 2, "layer": "furniture"},   # 熔炉
					{"cell": Vector2i(32, 8), "index": 0, "layer": "furniture"},  # 置物台
					{"cell": Vector2i(17, 3), "index": 1, "layer": "furniture"},  # 矿车
					{"cell": Vector2i(30, 14), "index": 1, "layer": "furniture"},
				],
			}
		"silver_mine":
			return {
				"w": 36, "h": 19, "floor_key": "svm_floor", "wall_key": "svm_wall", "furn_key": "svm_furn",
				"fill_index": 0, "border": true, "border_opens": [Vector2i(17, 0)],
				"collisions": [
					Vector2i(7, 3), Vector2i(13, 4), Vector2i(21, 3), Vector2i(27, 5),
					Vector2i(8, 13), Vector2i(15, 14), Vector2i(23, 13), Vector2i(29, 12),
					Vector2i(11, 9), Vector2i(25, 10),
				],
				"furniture": [
					{"cell": Vector2i(17, 15), "index": 1, "layer": "furniture"},  # 矿车
					{"cell": Vector2i(5, 9), "index": 2, "layer": "furniture"},
					{"cell": Vector2i(31, 9), "index": 0, "layer": "furniture"},
				],
			}
		"miner_village":
			return {
				"w": 36, "h": 19, "floor_key": "mv_floor", "wall_key": "mv_wall", "furn_key": "mv_furn",
				"fill_index": 7, "border": true, "border_opens": [Vector2i(35, 9)],
				"buildings": [
					{"rect": Rect2i(3, 2, 9, 7), "door": Vector2i(7, 9), "floor_idx": 0},    # 村口管事棚
					{"rect": Rect2i(4, 12, 9, 6), "door": Vector2i(8, 12), "floor_idx": 4},  # 矿工屋
					{"rect": Rect2i(17, 3, 9, 7), "door": Vector2i(21, 10), "floor_idx": 4}, # 酒肆
					{"rect": Rect2i(18, 12, 9, 6), "door": Vector2i(22, 12), "floor_idx": 0},# 矿工屋
					{"rect": Rect2i(30, 3, 5, 8), "door": Vector2i(32, 11), "floor_idx": 4}, # 茶寮
				],
				"furniture": [
					{"cell": Vector2i(5, 3), "index": 1, "layer": "furniture"},   # 管事柜台
					{"cell": Vector2i(19, 5), "index": 4, "layer": "furniture"},  # 酒肆长桌
					{"cell": Vector2i(23, 5), "index": 4, "layer": "furniture"},
					{"cell": Vector2i(32, 5), "index": 2, "layer": "furniture"},   # 茶炉
					{"cell": Vector2i(21, 7), "index": 8, "layer": "seats"},
					{"cell": Vector2i(23, 7), "index": 8, "layer": "seats"},
				],
			}
		"pasture":
			return {
				"w": 36, "h": 19, "floor_key": "pa_floor", "wall_key": "pa_wall", "furn_key": "pa_furn",
				"fill_index": 1, "border": true, "border_opens": [Vector2i(35, 9), Vector2i(17, 0), Vector2i(0, 9)],
				"buildings": [
					{"rect": Rect2i(4, 13, 10, 5), "door": Vector2i(9, 13), "floor_idx": 4},   # 牧棚
					{"rect": Rect2i(24, 13, 8, 5), "door": Vector2i(28, 13), "floor_idx": 4},  # 羊圈棚
				],
				"furniture": [
					{"cell": Vector2i(17, 6), "index": 4, "layer": "furniture"},   # 草料长桌
					{"cell": Vector2i(17, 9), "index": 2, "layer": "furniture"},   # 饮水槽
					{"cell": Vector2i(6, 15), "index": 0, "layer": "furniture"},
					{"cell": Vector2i(28, 15), "index": 0, "layer": "furniture"},
					{"cell": Vector2i(30, 5), "index": 3, "layer": "furniture"},   # 储料架
				],
			}
		"hunting_ground":
			return {
				"w": 36, "h": 19, "floor_key": "hg_floor", "wall_key": "hg_wall", "furn_key": "hg_furn",
				"fill_index": 2, "border": true, "border_opens": [Vector2i(17, 18), Vector2i(17, 0)],
				"buildings": [
					{"rect": Rect2i(4, 3, 9, 7), "door": Vector2i(8, 10), "floor_idx": 3},   # 猎棚
				],
				"collisions": [
					Vector2i(12, 4), Vector2i(20, 5), Vector2i(27, 4), Vector2i(31, 6),
					Vector2i(10, 13), Vector2i(18, 14), Vector2i(26, 13), Vector2i(32, 12),
					Vector2i(14, 9), Vector2i(28, 9),
				],
				"furniture": [
					{"cell": Vector2i(8, 5), "index": 6, "layer": "furniture"},  # 兵器架（箭）
					{"cell": Vector2i(14, 7), "index": 4, "layer": "furniture"}, # 猎台
					{"cell": Vector2i(28, 7), "index": 4, "layer": "furniture"},
				],
			}
		"outpost":
			return {
				"w": 36, "h": 19, "floor_key": "op_floor", "wall_key": "op_wall", "furn_key": "op_furn",
				"fill_index": 2, "border": true, "border_opens": [Vector2i(17, 18), Vector2i(35, 9), Vector2i(0, 9)],
				"buildings": [
					{"rect": Rect2i(10, 2, 16, 9), "door": Vector2i(17, 11), "floor_idx": 3},   # 哨所木寨
				],
				"collisions": [
					Vector2i(17, 14), Vector2i(17, 15),   # 瞭望台柱
				],
				"furniture": [
					{"cell": Vector2i(14, 4), "index": 0, "layer": "furniture"},  # 值岗桌
					{"cell": Vector2i(20, 4), "index": 6, "layer": "furniture"},  # 兵器架
					{"cell": Vector2i(17, 16), "index": 2, "layer": "furniture"}, # 烽火台炉
					{"cell": Vector2i(13, 9), "index": 8, "layer": "seats"},
					{"cell": Vector2i(21, 9), "index": 8, "layer": "seats"},
					{"cell": Vector2i(12, 2), "index": 10, "layer": "deco"},       # 寨匾
				],
			}
		"zhao_fort":
			return {
				"w": 48, "h": 24, "floor_key": "zf_floor", "wall_key": "zf_wall", "furn_key": "zf_furn",
				"fill_index": 7, "border": true, "border_opens": [Vector2i(0, 9)],
				"buildings": [
					{"rect": Rect2i(6, 3, 14, 9), "door": Vector2i(13, 12), "floor_idx": 0},   # 赵府
					{"rect": Rect2i(28, 3, 14, 9), "door": Vector2i(35, 12), "floor_idx": 4},  # 商肆
					{"rect": Rect2i(6, 14, 14, 8), "door": Vector2i(13, 14), "floor_idx": 4},  # 民居
					{"rect": Rect2i(28, 14, 14, 8), "door": Vector2i(35, 14), "floor_idx": 0}, # 练蛊场
				],
				"furniture": [
					{"cell": Vector2i(13, 5), "index": 0, "layer": "furniture"},   # 府案
					{"cell": Vector2i(35, 5), "index": 1, "layer": "furniture"},   # 商肆柜台
					{"cell": Vector2i(30, 17), "index": 6, "layer": "furniture"},  # 练蛊兵器架
					{"cell": Vector2i(11, 9), "index": 8, "layer": "seats"},
					{"cell": Vector2i(6, 3), "index": 10, "layer": "deco"},
				],
			}
		"zhou_fort":
			return {
				"w": 48, "h": 24, "floor_key": "zof_floor", "wall_key": "zof_wall", "furn_key": "zof_furn",
				"fill_index": 7, "border": true, "border_opens": [Vector2i(35, 9)],
				"buildings": [
					{"rect": Rect2i(6, 3, 14, 9), "door": Vector2i(13, 12), "floor_idx": 4},   # 周府
					{"rect": Rect2i(28, 3, 14, 9), "door": Vector2i(35, 12), "floor_idx": 0},  # 客堂
					{"rect": Rect2i(6, 14, 14, 8), "door": Vector2i(13, 14), "floor_idx": 0},  # 蛊师聚落
					{"rect": Rect2i(28, 14, 14, 8), "door": Vector2i(35, 14), "floor_idx": 4}, # 集市
				],
				"furniture": [
					{"cell": Vector2i(13, 5), "index": 0, "layer": "furniture"},
					{"cell": Vector2i(35, 5), "index": 1, "layer": "furniture"},
					{"cell": Vector2i(11, 17), "index": 3, "layer": "furniture"},  # 蛊谱架
					{"cell": Vector2i(35, 17), "index": 4, "layer": "furniture"},
					{"cell": Vector2i(13, 9), "index": 8, "layer": "seats"},
					{"cell": Vector2i(30, 17), "index": 8, "layer": "seats"},
				],
			}
		"pine_forest":
			return {
				"w": 36, "h": 19, "floor_key": "pf_floor", "wall_key": "pf_wall", "furn_key": "pf_furn",
				"fill_index": 1, "border": true, "border_opens": [Vector2i(35, 9), Vector2i(17, 18)],
				"collisions": [
					Vector2i(6, 3), Vector2i(10, 5), Vector2i(16, 3), Vector2i(22, 4), Vector2i(28, 3), Vector2i(32, 5),
					Vector2i(5, 12), Vector2i(12, 14), Vector2i(20, 13), Vector2i(27, 15), Vector2i(33, 13),
					Vector2i(9, 9), Vector2i(25, 9),
				],
				"furniture": [
					{"cell": Vector2i(17, 6), "index": 4, "layer": "furniture"},   # 伐木台
					{"cell": Vector2i(17, 10), "index": 2, "layer": "furniture"},  # 篝火
					{"cell": Vector2i(30, 10), "index": 3, "layer": "furniture"},  # 药材架
				],
			}
		"ferry":
			return {
				"w": 36, "h": 19, "floor_key": "fr_floor", "wall_key": "fr_wall", "furn_key": "fr_furn",
				"fill_index": 3, "border": true, "border_opens": [Vector2i(17, 0), Vector2i(17, 18)],
				"buildings": [
					{"rect": Rect2i(4, 2, 10, 8), "door": Vector2i(9, 10), "floor_idx": 4},   # 渡口棚
				],
				"furniture": [
					{"cell": Vector2i(6, 4), "index": 1, "layer": "furniture"},   # 售票柜台
					{"cell": Vector2i(17, 12), "index": 4, "layer": "furniture"}, # 码头栈台
					{"cell": Vector2i(17, 14), "index": 4, "layer": "furniture"},
					{"cell": Vector2i(26, 6), "index": 2, "layer": "furniture"},  # 绞盘
					{"cell": Vector2i(30, 10), "index": 3, "layer": "furniture"}, # 货架
				],
			}
		"lake_stronghold":
			return {
				"w": 36, "h": 19, "floor_key": "ls_floor", "wall_key": "ls_wall", "furn_key": "ls_furn",
				"fill_index": 3, "border": true, "border_opens": [Vector2i(17, 0)],
				"buildings": [
					{"rect": Rect2i(8, 3, 20, 11), "door": Vector2i(17, 14), "floor_idx": 3},  # 水寨主楼
				],
				"furniture": [
					{"cell": Vector2i(17, 5), "index": 0, "layer": "furniture"},  # 寨主案
					{"cell": Vector2i(11, 8), "index": 4, "layer": "furniture"},
					{"cell": Vector2i(23, 8), "index": 4, "layer": "furniture"},
					{"cell": Vector2i(11, 11), "index": 8, "layer": "seats"},
					{"cell": Vector2i(23, 11), "index": 8, "layer": "seats"},
					{"cell": Vector2i(13, 3), "index": 2, "layer": "furniture"},   # 炉
					{"cell": Vector2i(25, 12), "index": 5, "layer": "furniture"},  # 赃物柜
				],
			}
		"snow_pass":
			return {
				"w": 36, "h": 19, "floor_key": "sp_floor", "wall_key": "sp_wall", "furn_key": "sp_furn",
				"fill_index": 4, "border": true, "border_opens": [Vector2i(17, 18)],
				"collisions": [
					Vector2i(5, 4), Vector2i(12, 3), Vector2i(20, 4), Vector2i(27, 3), Vector2i(32, 5),
					Vector2i(6, 14), Vector2i(14, 15), Vector2i(22, 14), Vector2i(29, 15),
					Vector2i(10, 9), Vector2i(26, 9),
				],
				"furniture": [
					{"cell": Vector2i(17, 5), "index": 2, "layer": "furniture"},  # 篝火
					{"cell": Vector2i(17, 10), "index": 4, "layer": "furniture"}, # 歇脚石台
					{"cell": Vector2i(30, 12), "index": 7, "layer": "furniture"}, # 雪岭碑
				],
			}
	return {}

# 通用铺图：全图填充 -> 建筑 -> 障碍 -> 边界墙（开出口）-> 家具/座位/装饰 -> 街边摊位
static func _generate_from_cfg(cfg: Dictionary) -> Dictionary:
	var W: int = int(cfg.get("w", 36))
	var H: int = int(cfg.get("h", 19))
	var floor_key: String = String(cfg.get("floor_key", ""))
	var wall_key: String = String(cfg.get("wall_key", ""))
	var furn_key: String = String(cfg.get("furn_key", ""))
	var base_floor := "floor"
	var base_wall := "wall_c"
	if floor_key != "" and _atlas_available(floor_key):
		base_floor = floor_key
	if wall_key != "" and _atlas_available(wall_key):
		base_wall = wall_key
	if furn_key == "" or not _atlas_available(furn_key):
		furn_key = "furniture"
	var fill_index: int = int(cfg.get("fill_index", 0))
	var wf := {}
	var furniture := {}
	var seats := {}
	var deco := {}
	# 1) 全图填充
	for y in range(H):
		for x in range(W):
			wf["%d,%d" % [x, y]] = {"atlas": base_floor, "index": fill_index}
	# 2) 建筑（内地板 + 外圈墙 + 门洞）
	for b in cfg.get("buildings", []):
		_build_road_building(wf, b["rect"], b["door"], base_floor, base_wall)
	# 3) 障碍格（墙 index5，带碰撞）
	for c in cfg.get("collisions", []):
		wf["%d,%d" % [c.x, c.y]] = {"atlas": base_wall, "index": 5}
	# 4) 边界墙（顶行墙顶 / 底行基座 / 左右墙身），出口格开洞铺地板
	if cfg.get("border", true):
		for x in range(W):
			wf["%d,0" % x] = {"atlas": base_wall, "index": 2}
			wf["%d,%d" % [x, H - 1]] = {"atlas": base_wall, "index": 3}
		for y in range(1, H - 1):
			wf["0,%d" % y] = {"atlas": base_wall, "index": 0}
			wf["%d,%d" % [W - 1, y]] = {"atlas": base_wall, "index": 0}
		wf["0,%d" % (H - 2)] = {"atlas": base_wall, "index": 3}
		wf["%d,%d" % [W - 1, H - 2]] = {"atlas": base_wall, "index": 3}
		for open_cell in cfg.get("border_opens", []):
			wf["%d,%d" % [open_cell.x, open_cell.y]] = {"atlas": base_floor, "index": fill_index}
	# 5) 家具 / 座位 / 装饰
	for f in cfg.get("furniture", []):
		var layer: String = String(f.get("layer", "furniture"))
		var key := "%d,%d" % [f["cell"].x, f["cell"].y]
		var entry := {"atlas": furn_key, "index": int(f["index"])}
		match layer:
			"seats":
				seats[key] = entry
			"deco":
				deco[key] = entry
			_:
				furniture[key] = entry
	# 6) 街边摊位（仅西市等配置了 stalls）
	for s in cfg.get("stalls", []):
		furniture["%d,%d" % [s.x, s.y]] = {"atlas": furn_key, "index": 0}
	return {
		"width": W,
		"height": H,
		"layers": {
			"WallAndFloor": wf,
			"furniture": furniture,
			"seats": seats,
			"deco": deco
		}
	}


const ROOM_DEFS = {
	"刑堂":   {"name": "刑堂",   "rect": Rect2i(2, 2, 12, 9),    "desc": "刑堂家老嬴武执掌的律法之地，族规森严。堂中悬铁律匾额，两侧陈列刑蛊与族规卷宗。"},
	"学堂":   {"name": "学堂",   "rect": Rect2i(17, 2, 11, 9),   "desc": "学堂家老嬴仲的书房静室，四壁书阁堆满《玄金诀》批注与弟子习作，是族中子弟温书修习之地。"},
	"商堂":   {"name": "商堂",   "rect": Rect2i(2, 14, 12, 9),   "desc": "商堂账房，金算盘噼啪作响。嬴富在此调度矿产出货，账册堆得比人高。"},
	"客堂":   {"name": "客堂",   "rect": Rect2i(17, 14, 11, 9),  "desc": "客堂家老嬴礼执掌的外事之地，接待外族使节、操办婚丧大典。礼器与信物陈列其间，谱牒灯火长明。三房衡脉掌商、客、农、医四堂，客堂管的就是脸面与人情。"},
	"工堂":   {"name": "工堂",   "rect": Rect2i(33, 2, 11, 9),   "desc": "工堂家老嬴器主持的炼蛊工坊，炉火昼夜不熄。蛊虫罐与矿石堆满案台，天宝城七成蛊虫出自此处。"},
	"膳堂":   {"name": "膳堂",   "rect": Rect2i(33, 14, 11, 9),  "desc": "族人的膳堂，长桌几列。农堂家老嬴谷统筹全城口粮，膳堂每日供应热食。"},
	"医庐":   {"name": "医庐",   "rect": Rect2i(47, 14, 11, 9),  "desc": "医堂家老嬴草的药庐，蛊虫罐比药罐还多。天宝城唯一能治金道反噬之伤的地方。"},
	"演武场": {"name": "演武场", "rect": Rect2i(47, 2, 11, 9),   "desc": "兵堂家老嬴战操练族兵的演武场，沙土夯实，刀兵架列于旁。每日寅时弓弦声起。"},
	"内议堂": {"name": "内议堂", "rect": Rect2i(33, 28, 11, 9),  "desc": "族长嬴渊召集兵、刑、商三堂共议家族大事的内议堂。四转断层与供奉寿尽之患便在此议了三年。"},
	"宗祠":   {"name": "宗祠",   "rect": Rect2i(47, 28, 11, 9),  "desc": "嬴家宗祠，百岁碑立于堂前。族长每日清晨在此静立片刻，族人考核放榜亦在此处。"},
	"族长府邸": {"name": "族长府邸", "rect": Rect2i(33, 40, 11, 8), "desc": "族长嬴渊的府邸。院中悬一柄未出鞘的黑铁剑，族长常年以《玄金诀》演练金刃杀招。"},
	"坊市":   {"name": "坊市",   "rect": Rect2i(1, 24, 58, 3),   "desc": "天宝城横主街即坊市街，摊位沿街而设，商贩叫卖不绝。逢五开市，人声鼎沸。"},
	"证婚所": {"name": "证婚所", "rect": Rect2i(17, 40, 11, 8), "desc": "客堂家老嬴礼兼管的证婚所，红绸挂满梁柱，姻缘簿与婚书案摆在正中。族中子弟议亲、定亲、拜堂皆在此处，由客堂执礼。"},
	"西南民宅": {"name": "西南民宅", "rect": Rect2i(1, 27, 28, 21), "desc": "天宝城西南的民宅区，族人与凡人混居，青石小院错落。"},
	"东南民宅": {"name": "东南民宅", "rect": Rect2i(31, 27, 28, 21), "desc": "天宝城东南的民宅区，靠近宗祠与府邸，住着家老侍从与族中子弟。"},
}

# 北原官道房间定义
const NORTH_ROAD_ROOMS = {
	"驿站": {"name": "驿站", "rect": Rect2i(6, 3, 12, 8), "desc": "官道旁的驿站，行商走卒在此打尖歇脚。柜台后堆着干粮，茶炉日夜不熄，掌柜记着来往客人的账。"},
	"茶棚": {"name": "茶棚", "rect": Rect2i(28, 3, 10, 8), "desc": "路边的茶棚，粗布棚下摆着长条桌凳，一壶热茶三个铜板，赶路人歇脚的地方。"},
	"界碑": {"name": "界碑", "rect": Rect2i(20, 15, 8, 8), "desc": "官道南侧立着北原界碑，碑身风化斑驳，碑文刻着白秋原地界与嬴家开拓的旧事。"},
}

# 黑铁山矿脉房间定义
const MINE_ROOMS = {
	"管事棚": {"name": "管事棚", "rect": Rect2i(4, 3, 9, 6), "desc": "矿洞口搭的管事棚，监工在此记矿石斤两、发领矿具。棚内堆着镐头与箩筐，矿灯昏黄。"},
	"矿区":   {"name": "矿区",   "rect": Rect2i(14, 2, 20, 14), "desc": "黑铁矿巷道，凿痕密布，矿晶在壁缝中闪光。矿车沿窄轨往来，叮当声在山腹里回荡。"},
}

# 黑铁山梯田房间定义
const TERRACE_ROOMS = {
	"田舍": {"name": "田舍", "rect": Rect2i(10, 2, 14, 7), "desc": "梯田边的田舍，谷仓堆满新粮，农具架靠墙而立。农堂在此记账放粮，催熟蛊麦全靠这里。"},
	"田垄": {"name": "田垄", "rect": Rect2i(8, 11, 20, 7), "desc": "黑铁山脚层层梯田，蛊麦随风起伏，水渠潺潺。农堂蛊师以粮畜蛊虫催熟，是八万人口口粮的根基。"},
}

# 按地图取房间定义（RoomArea / 场所功能共用；天宝城为默认）
const MAP_ROOMS_EXTRA = {
	"west_market": {
		"西市主街": {"name": "西市主街", "rect": Rect2i(2, 11, 44, 3), "desc": "西市坊市街的主街，摊位沿街而设，商贩叫卖不绝。商堂账房挂牌蛊市行情，逢五开市。"},
		"商堂账房": {"name": "商堂账房", "rect": Rect2i(18, 6, 12, 12), "desc": "商堂在西市的账房，金算盘噼啪作响，蛊市交易的挂牌处。嬴富在此调度矿产出货。"},
	},
	"ancestral_hall": {
		"宗祠大殿": {"name": "宗祠大殿", "rect": Rect2i(10, 2, 16, 14), "desc": "宗祠内殿大殿，族印供于案上，百岁碑立于殿中。考核放榜与祭祖大典皆在此举行。"},
		"蛊虫库": {"name": "蛊虫库", "rect": Rect2i(26, 3, 8, 10), "desc": "祖传蛊虫库，长房嫡宗执掌。蛊虫罐层层码放，库门以族印蛊锁封存，只有族长与家老能开。"},
	},
	"patriarch_manor": {
		"府邸正厅": {"name": "府邸正厅", "rect": Rect2i(8, 2, 20, 12), "desc": "族长嬴渊府邸正厅，悬一柄未出鞘的黑铁剑，《玄金诀》剑谱陈列在侧。"},
		"内议堂": {"name": "内议堂", "rect": Rect2i(10, 4, 6, 8), "desc": "府邸深处的内议堂，兵、刑、商三堂共议家族大事之地。四转断层之患便在此议了三年。"},
	},
	"library": {
		"藏书阁": {"name": "藏书阁", "rect": Rect2i(6, 2, 24, 14), "desc": "嬴家藏书阁，四壁书阁堆满《玄金诀》批注、蛊谱与族中典籍，学堂家老嬴仲兼管。"},
	},
	"dungeon": {
		"左牢区": {"name": "左牢区", "rect": Rect2i(4, 2, 12, 14), "desc": "地牢左牢区，铁栏森然，关押触犯族规的族人。"},
		"右牢区": {"name": "右牢区", "rect": Rect2i(20, 2, 12, 14), "desc": "地牢右牢区，铁栏后关着细作与叛族者，墙上挂着刑蛊与铁索。"},
	},
	"inn": {
		"客栈": {"name": "客栈", "rect": Rect2i(4, 3, 14, 10), "desc": "官道驿站客栈，柜台后堆着干粮，茶炉日夜不熄。行商走卒在此歇脚换马。"},
		"马厩": {"name": "马厩", "rect": Rect2i(24, 3, 8, 10), "desc": "驿站马厩，槽头拴着商队骡马，草料味混着汗味。出白秋原前的最后一站。"},
	},
	"red_gold_mine": {
		"赤金矿区": {"name": "赤金矿区", "rect": Rect2i(2, 2, 32, 15), "desc": "赤金矿洞，赤金矿石在壁缝中闪着暗红光。噬矿蛊啃食赤金矿，碎矿成粉。"},
	},
	"silver_mine": {
		"银星矿区": {"name": "银星矿区", "rect": Rect2i(2, 2, 32, 15), "desc": "银星矿洞，银星矿石如碎星嵌在岩壁。矿洞幽深，只放老练矿工进去。"},
	},
	"miner_village": {
		"管事棚": {"name": "管事棚", "rect": Rect2i(3, 2, 9, 7), "desc": "村口管事棚，发领矿具、记矿石斤两。棚内堆着镐头与箩筐。"},
		"村街": {"name": "村街", "rect": Rect2i(2, 10, 32, 7), "desc": "矿工村的村街，低矮石屋错落，酒肆茶寮在收工后热闹起来。"},
	},
	"pasture": {
		"牧场": {"name": "牧场", "rect": Rect2i(2, 2, 32, 15), "desc": "白秋原牧场，铁蹄羊漫坡啃食蛊麦茬，羊圈木栅连片，草垛堆在场院。"},
	},
	"hunting_ground": {
		"猎场": {"name": "猎场", "rect": Rect2i(2, 2, 32, 15), "desc": "白秋原猎场，荒草齐腰，灌丛连片。兵堂族兵围猎之处，偶有野彘与荒狼出没。"},
	},
	"outpost": {
		"哨所木寨": {"name": "哨所木寨", "rect": Rect2i(10, 2, 16, 9), "desc": "白秋原北沿哨所木寨，瞭望台高耸，防着赵家与周家的斥候越界。"},
	},
	"zhao_fort": {
		"赵家堡": {"name": "赵家堡", "rect": Rect2i(2, 2, 44, 20), "desc": "赵家堡城，土石夯筑，箭楼森然。赵家与嬴家明面结亲、暗里争矿脉。"},
	},
	"zhou_fort": {
		"周家堡": {"name": "周家堡", "rect": Rect2i(2, 2, 44, 20), "desc": "周家堡城，白秋原西缘的蛊师聚落，旁支散脉最易被其收买。"},
	},
	"pine_forest": {
		"松林": {"name": "松林", "rect": Rect2i(2, 2, 32, 15), "desc": "南岭松林，黑松参天，落叶铺地。客堂采买常来伐木取材、采撷药材。"},
	},
	"ferry": {
		"渡口": {"name": "渡口", "rect": Rect2i(2, 2, 32, 15), "desc": "白鹿渡口，木栈道伸进湖里，客货船在这里靠岸。湖心隐约可见白鹿水寨。"},
	},
	"lake_stronghold": {
		"水寨": {"name": "水寨", "rect": Rect2i(8, 3, 20, 11), "desc": "湖心白鹿水寨，竹楼木寨围成环形，水匪据岛而居，寨里囤着劫来的货物。"},
	},
	"snow_pass": {
		"雪岭古道": {"name": "雪岭古道", "rect": Rect2i(2, 2, 32, 15), "desc": "北原雪岭古道，积雪没踝，寒风刺骨。传说雪岭深处有上古蛊仙洞府。"},
	},
}

static func get_room_defs(map_id: String) -> Dictionary:
	match map_id:
		"north_road":
			return NORTH_ROAD_ROOMS
		"mine":
			return MINE_ROOMS
		"terrace":
			return TERRACE_ROOMS
	return MAP_ROOMS_EXTRA.get(map_id, ROOM_DEFS)

# 固定角色（嬴家八人）出生点（像素坐标 = 所在房间区中心）
const CHARACTER_SPAWNS = {
	"嬴渊": Vector2(1232, 1392),   # 族长府邸 (38,43)
	"嬴战": Vector2(1680, 208),    # 演武场 (52,6)
	"嬴武": Vector2(240, 208),     # 刑堂 (7,6)
	"嬴富": Vector2(240, 592),     # 商堂 (7,18)
	"嬴仲": Vector2(720, 208),     # 学堂 (22,6)
	"嬴器": Vector2(1232, 208),    # 工堂 (38,6)
	"嬴谷": Vector2(1232, 592),    # 膳堂 (38,18)
	"嬴草": Vector2(1680, 592),    # 医庐 (52,18)
	"嬴礼": Vector2(704, 576),     # 客堂 (22,18)
}

# 获取当前地图的出口（给定格子坐标）
func get_exit_at(cell: Vector2i) -> Dictionary:
	var map_info = maps.get(current_map_id, {})
	for exit_data in map_info.get("exits", []):
		if exit_data["cell"] == cell:
			return exit_data
	return {}

# 按地图 ID 查信息
func get_map_info(map_id: String) -> Dictionary:
	return maps.get(map_id, {})

# 场景名 -> 地图 ID
func get_map_id_by_scene(scene_name: String) -> String:
	for map_id in maps:
		if maps[map_id].get("scene_name", "") == scene_name:
			return map_id
	return current_map_id

# 房间定义转像素矩形（用于运行时生成 RoomArea）
static func room_pixel_rect(rect: Rect2i) -> Rect2:
	var min_p = Vector2(rect.position) * TILE_SIZE
	var size_p = Vector2(rect.size) * TILE_SIZE
	return Rect2(min_p, size_p)