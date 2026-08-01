extends Node
## EventSystem.gd - 天宝历日历 + 随机事件系统（Autoload）
## 天宝历：1 年 12 月 30 日（一年 360 天）
## 兽潮：一年一度大兽潮（每年第 355 天爆发、持续 5 天，兽群多为千兽王·三转，偶有万兽王·四转）
##       大兽潮之外，野兽聚集还会随机涌出小股兽潮（百兽王·二转上下强度，发悬赏剿灭）
## 日常：每日概率触发普通事件（丰收/商队被劫/庆功宴/考核放榜等），好事得利、坏事损财
## 状态存玩家实体 event_state（随档自动保存）；通报经 pending_banners + banner_posted 信号派发

signal banner_posted(title: String, body: String, kind: String)

const DAYS_PER_MONTH := 30
const MONTHS_PER_YEAR := 12
const YEAR_DAYS := 360
const GREAT_TIDE_START := 355   # 每年第 355 天起大兽潮爆发
const GREAT_TIDE_DAYS := 5      # 大兽潮持续天数
const SMALL_TIDE_CHANCE := 0.06 # 每日小兽潮触发概率
const SMALL_TIDE_DAYS := 2      # 小兽潮持续天数
const EVENT_CHANCE := 0.14      # 每日普通事件触发概率

# 兽潮可爆发的野外地图（剿灭战场）
const TIDE_MAPS := ["hunting_ground", "pine_forest", "snow_pass", "outpost", "pasture"]

# 普通事件池：kind 决定通报配色（good/warn/bad）；cost 扣资源、reward 发奖
const EVENTS = {
	"harvest":    {"title": "蛊麦丰收", "body": "农堂报喜：今秋蛊麦大熟，粮仓满溢，族中上下同喜。", "kind": "good", "reward": {"蛊麦": 3}},
	"feast":      {"title": "族中庆功宴", "body": "兵堂剿匪有功，族中设宴犒赏，你蹭了一顿好的，涨了见识。", "kind": "good", "reward": {"xp": 25}},
	"exam":       {"title": "学堂考核放榜", "body": "学堂考核放榜，你名列前茅，先生当众夸赞，名声微涨。", "kind": "good", "reward": {"xp": 20}},
	"guest":      {"title": "客堂迎客", "body": "白秋原行商过境，客堂忙不过来，赏了你一笔跑腿钱。", "kind": "good", "reward": {"元石": 15}},
	"convoy_raid": {"title": "商队被劫", "body": "北原官道有商队被劫，族里加捐修路，你也被摊了一笔。", "kind": "bad", "cost": {"元石": 20}},
	"collapse":   {"title": "矿洞塌方", "body": "黑铁山一处巷道塌方，压了半日矿工，族中按损补缴，你捐了些矿石。", "kind": "bad", "cost": {"铁矿石": 2}},
	"qi_deviation": {"title": "走火入魔传闻", "body": "坊间传某蛊师练功走火入魔、经脉逆行，你听得心惊，行气时也岔了几分。", "kind": "warn", "cost": {"zhenyuan": 10}},
	"tide_portent": {"title": "兽潮前兆", "body": "猎户来报：白秋原野兽躁动南迁，恐有兽潮，族中已加派巡哨。", "kind": "warn"},
}

# 待展示通报（TianbaoCity 每帧取走显示）
var pending_banners: Array = []

func _ready() -> void:
	pending_banners.clear()

# ==================== 日历 ====================
func day_count() -> int:
	return int(_state().get("day_count", 0))

func date_text() -> String:
	var d: int = day_count()
	var y: int = d / YEAR_DAYS + 1
	var m: int = (d % YEAR_DAYS) / DAYS_PER_MONTH + 1
	var dd: int = d % DAYS_PER_MONTH + 1
	return "天宝历 %d 年 %d 月 %d 日" % [y, m, dd]

func _day_in_year() -> int:
	return day_count() % YEAR_DAYS

# ==================== 兽潮状态 ====================
func great_tide_active() -> bool:
	return int(_state().get("great_left", 0)) > 0

func small_tide_active() -> bool:
	return int(_state().get("small_left", 0)) > 0

func beast_tide_active() -> bool:
	return great_tide_active() or small_tide_active()

# 当前兽潮强度（转数）：大兽潮千兽王·三转（偶有万兽王·四转），小兽潮百兽王·二转
func tide_power() -> int:
	if great_tide_active():
		return 3
	if small_tide_active():
		return 2
	return 0

# 兽潮爆发的战场地图（小兽潮随机一处，大兽潮全境）
func tide_maps() -> Array:
	if great_tide_active():
		return TIDE_MAPS
	var st: Dictionary = _state()
	var m: String = String(st.get("small_map", "hunting_ground"))
	return [m]

# ==================== 推进一日 ====================
func advance_day() -> void:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return
	var st: Dictionary = _state()
	st["day_count"] = day_count() + 1
	# 递减进行中的兽潮
	if int(st.get("great_left", 0)) > 0:
		st["great_left"] = int(st.get("great_left", 0)) - 1
	if int(st.get("small_left", 0)) > 0:
		st["small_left"] = int(st.get("small_left", 0)) - 1
	_set_state(st)
	# 一年一度大兽潮：每年第 GREAT_TIDE_START 天爆发
	if _day_in_year() == GREAT_TIDE_START:
		st["great_left"] = GREAT_TIDE_DAYS
		st["small_left"] = 0
		_set_state(st)
		_post("一年一度·兽潮来袭", "黑压压的兽群从白秋原深处涌出，直扑天宝城外围！猎场、松林、雪岭、哨所、牧场皆受冲击，家老号召全族蛊师出城剿兽！（兽群多为千兽王·三转，偶有万兽王·四转）", "danger")
		return
	# 小兽潮：非大兽潮期、无进行中兽潮时随机涌现
	if not great_tide_active() and int(st.get("small_left", 0)) <= 0 and randf() < SMALL_TIDE_CHANCE:
		st["small_left"] = SMALL_TIDE_DAYS
		st["small_map"] = TIDE_MAPS[randi() % TIDE_MAPS.size()]
		_set_state(st)
		_post("小股兽潮", "野兽在城外聚集，结成一股小兽潮，向%s涌去。族中发出悬赏：剿灭兽群者论功行赏！（兽群多为百兽王·二转）" % _map_name(String(st.get("small_map", "hunting_ground"))), "warn")
		return
	# 普通事件：每日至多一次
	if int(st.get("last_event_day", -1)) != day_count():
		st["last_event_day"] = day_count()
		_set_state(st)
		if randf() < EVENT_CHANCE:
			_roll_event()

func _roll_event() -> void:
	var keys: Array = EVENTS.keys()
	var id: String = String(keys[randi() % keys.size()])
	var e: Dictionary = EVENTS[id]
	_apply_effect(e)
	var kind: String = String(e.get("kind", "warn"))
	_post(String(e.get("title", "事件")), String(e.get("body", "")), kind)

# 结算事件影响：扣资源（cost）/ 发奖（reward）
func _apply_effect(e: Dictionary) -> void:
	var pc: Dictionary = EntityData.player_character
	var res: Dictionary = pc.get("resources", {})
	for k in e.get("cost", {}):
		res[k] = max(0, int(res.get(k, 0)) - int(e["cost"][k]))
	if e.get("cost", {}).has("zhenyuan"):
		var kq: Dictionary = pc.get("kongqiao", {})
		kq["zhenyuan"] = max(0, int(kq.get("zhenyuan", 0)) - int(e["cost"]["zhenyuan"]))
		pc["kongqiao"] = kq
	pc["resources"] = res
	pc["xp"] = int(pc.get("xp", 0)) + int(e.get("reward", {}).get("xp", 0))
	for k in e.get("reward", {}):
		if k == "xp":
			continue
		res[k] = int(res.get(k, 0)) + int(e["reward"][k])
	pc["resources"] = res

# ==================== 通报 ====================
func _post(title: String, body: String, kind: String) -> void:
	var item := {"title": title, "body": body, "kind": kind}
	pending_banners.append(item)
	emit_signal("banner_posted", title, body, kind)
	var am := get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("alert")

func take_banners() -> Array:
	var out: Array = pending_banners
	pending_banners = []
	return out

# 对外通报入口（BeastManager 等系统派发事件用）
func post_event(title: String, body: String, kind: String) -> void:
	_post(title, body, kind)

# ==================== 状态存取（存玩家实体，随档保存） ====================
func _state() -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return {}
	return pc.get("event_state", {})

func _set_state(st: Dictionary) -> void:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return
	pc["event_state"] = st

func _map_name(map_id: String) -> String:
	return String(MapRegistry.get_map_info(map_id).get("name", map_id))
