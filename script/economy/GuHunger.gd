extends Node
## GuHunger.gd - 蛊虫饥饿机制（Autoload）
## 每只蛊虫带饱食度（0~100），随游戏日结算逐日消耗（品级越高吃得越多）。
## 严格模式：饱食耗尽持续数日 → 饿死；长期半饥饿 → 品级跌落一转（无保护，可一路跌至一转）。
## 喂养：蛊麦（+25）/ 元石（+8），从玩家 resources 扣除。
## 结算挂接：GuMarket.advance_day()（蛊市"过一日"），与行情同频。
## 蛊虫背包结构：gu_beasts = {蛊名: {"count": int, "satiety": float, "realm": int, "starve": int}}

# 每日饱食消耗（按品级转数；0=特殊不入品兜底）
const DAILY_COST := {0: 6, 1: 6, 2: 10, 3: 15, 4: 22}

# 喂养补给（食物名 -> 饱食恢复量），从 resources 扣 1 单位
const FEED := {"蛊麦": 25, "元石": 8}

const INIT_SATIETY := 80.0   # 新蛊虫初始饱食
const MAX_SATIETY := 100.0
const HUNGRY := 20.0         # 饱食低于此视为饥饿
const STARVE_DAYS := 3       # 饱食耗尽持续天数 → 饿死（严格）
const DROP_DAYS := 3         # 饥饿持续天数 → 品级跌落（严格）
const DROP_SATIETY := 60.0   # 跌落后重置饱食
const MIN_REALM := 1         # 最低品级（一转蛊不再跌落，饿死为止）

# 当前玩家蛊虫背包（gu_beasts 结构）
func get_beasts() -> Dictionary:
	return EntityData.player_character.get("gu_beasts", {})

func save_beasts(beasts: Dictionary) -> void:
	EntityData.player_character["gu_beasts"] = beasts

## 每日结算：扣饱食 → 判定跌落/饿死。返回事件列表供 UI 播报。
## 严格规则：饱食低于 HUNGRY 计为断粮日（starve 累计，恢复即清零）。
##   品级高于一转 → 断粮 DROP_DAYS 日跌一品（本源换命，最多跌到一转，期间不会饿死）；
##   一转蛊/特殊蛊 → 断粮 STARVE_DAYS 日饿死。
func settle_day() -> Dictionary:
	var beasts: Dictionary = get_beasts()
	var died := []
	var dropped := []
	for name in beasts:
		var b: Dictionary = beasts[name]
		var count: int = int(b.get("count", 0))
		if count <= 0:
			continue
		var realm: int = clamp(int(b.get("realm", GuCatalog.realm(name))), 0, 4)
		var satiety: float = float(b.get("satiety", INIT_SATIETY))
		var starve: int = int(b.get("starve", 0))
		satiety -= float(DAILY_COST.get(realm, 6))
		if satiety < 0.0:
			satiety = 0.0
		if satiety < HUNGRY:
			starve += 1
			if realm > MIN_REALM and starve >= DROP_DAYS:
				dropped.append({"name": name, "from": realm, "to": realm - 1})
				realm -= 1
				satiety = DROP_SATIETY
				starve = 0
			elif realm <= MIN_REALM and starve >= STARVE_DAYS:
				died.append({"name": name, "realm": realm, "count": count})
				beasts.erase(name)
				continue
		else:
			starve = 0
		b["realm"] = realm
		b["satiety"] = satiety
		b["starve"] = starve
	save_beasts(beasts)
	var result := {"died": died, "dropped": dropped}
	if not died.is_empty() or not dropped.is_empty():
		print("[GuHunger] 日结算：饿死 %d 组，跌落 %d 组" % [died.size(), dropped.size()])
	return result

## 喂养：从 resources 扣 1 单位食物，恢复该蛊饱食
func feed(name: String, item: String) -> Dictionary:
	if not FEED.has(item):
		return {"ok": false, "msg": "未知的食物"}
	var beasts: Dictionary = get_beasts()
	if not beasts.has(name):
		return {"ok": false, "msg": "背包中没有这只蛊虫"}
	var b: Dictionary = beasts[name]
	if int(b.get("count", 0)) <= 0:
		return {"ok": false, "msg": "这只蛊虫数量为 0"}
	var res: Dictionary = EntityData.player_character.get("resources", {})
	if int(res.get(item, 0)) < 1:
		return {"ok": false, "msg": "没有 %s，可去蛊市购买" % item}
	res[item] = int(res.get(item, 0)) - 1
	EntityData.player_character["resources"] = res
	b["satiety"] = minf(MAX_SATIETY, float(b.get("satiety", INIT_SATIETY)) + float(FEED[item]))
	save_beasts(beasts)
	return {"ok": true, "msg": "以%s喂养%s，饱食 +%d" % [item, name, FEED[item]]}

## 该蛊当前品级（可因饥饿跌落）
static func current_realm(name: String, b: Dictionary) -> int:
	return clamp(int(b.get("realm", GuCatalog.realm(name))), 0, 4)

## 饱食状态描述（面板显示）
static func satiety_text(satiety: float) -> String:
	if satiety <= 0.0:
		return "濒死"
	if satiety < HUNGRY:
		return "饥饿"
	if satiety < 60.0:
		return "偏虚"
	return "饱食"

# 饿死描述（本地变体模板，随机措辞 + 具体数值，非单一固定文案）
static func death_desc(d: Dictionary) -> String:
	var name: String = d.get("name", "蛊")
	var realm: int = int(d.get("realm", 0))
	var count: int = int(d.get("count", 1))
	var templates := [
		["%d只%s终因久旷无食，元力散尽而亡。蛊非死物，断粮数日便如灯枯油尽。", [count, name]],
		["你盒中的%d只%s饿毙了——蛊虫食量随品级而增，%d转之蛊更难供养。", [count, name, realm]],
		["连日未喂，%d只%s身形僵缩，没了气息。养蛊如同养虎，不可一日断食。", [count, name]],
	]
	var picked: Array = templates[randi() % templates.size()]
	return picked[0] % picked[1]

# 跌落描述（本地变体模板）
static func drop_desc(d: Dictionary) -> String:
	var name: String = d.get("name", "蛊")
	var from: int = int(d.get("from", 0))
	var to: int = int(d.get("to", 0))
	var templates := [
		"%s长期半饥，品级由%d转跌至%d转。若再不喂养，恐有饿毙之虞。",
		"%s受饥饿所困，道基不稳，从%d转退化为%d转蛊。",
	]
	return templates[randi() % templates.size()] % [name, from, to]
