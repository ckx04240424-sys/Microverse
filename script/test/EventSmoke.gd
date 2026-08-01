extends Node
## EventSmoke.gd - 日历 + 兽潮 + 随机事件冒烟测试
## 覆盖：① 天宝历推进/日期文本 ② 一年一度大兽潮（第 355 天爆发、持续 5 天）
##       ③ 小兽潮状态/强度/战场地图 ④ 普通事件池（结算影响：奖励入包、惩罚扣款）
## 运行：godot --headless res://script/test/EventSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# 构造玩家（事件状态存于玩家实体）
	EntityData.player_character = {
		"name": "测试子弟",
		"resources": {"元石": 100, "蛊虫": 5, "铁矿石": 10, "蛊麦": 5},
		"xp": 0, "kongqiao": {"zhenyuan": 50},
		"event_state": {},
	}
	var es = get_node_or_null("/root/EventSystem")
	_check(es != null, "EventSystem Autoload 已注册")
	if es == null:
		print("EVENTSMOKE FAIL (无 EventSystem)")
		get_tree().quit(1)
		return

	# ── ① 日历 ──
	_check(es.day_count() == 0, "初始第 0 天")
	_check(es.date_text() == "天宝历 1 年 1 月 1 日", "日期文本：" + es.date_text())

	# ── ② 一年一度大兽潮：直接推进到第 355 天 ──
	for i in range(355):
		es.advance_day()
	_check(es.day_count() == 355, "推进到第 355 天")
	_check(es.great_tide_active(), "第 355 天大兽潮爆发")
	_check(es.tide_power() == 3, "大兽潮强度三转（实际 %d）" % es.tide_power())
	var banners: Array = es.take_banners()
	var has_great := false
	for b in banners:
		if String(b.get("title", "")).contains("兽潮"):
			has_great = true
	_check(has_great, "大兽潮已发通报")
	# 兽潮持续 5 天，结束后消退
	for i in range(5):
		es.advance_day()
	_check(es.day_count() == 360, "推进到第 360 天（一年期满）")
	_check(not es.great_tide_active(), "大兽潮 5 天后消退")

	# 下一年第 355 天再次爆发（一年一度）：360 之后再过 355 天 = 第 715 天
	for i in range(355):
		es.advance_day()
	_check(es.day_count() == 360 + 355, "推进到第二年大兽潮日（第 715 天）")
	_check(es.great_tide_active(), "第二年大兽潮如期而至（一年一度）")
	# 清空大兽潮再测小兽潮
	EntityData.player_character["event_state"]["great_left"] = 0
	EntityData.player_character["event_state"]["small_left"] = 0

	# ── ③ 小兽潮：手动置状态验证 ──
	var st: Dictionary = EntityData.player_character.get("event_state", {})
	st["small_left"] = 2
	st["small_map"] = "snow_pass"
	EntityData.player_character["event_state"] = st
	_check(es.small_tide_active(), "小兽潮激活")
	_check(es.tide_power() == 2, "小兽潮强度二转（实际 %d）" % es.tide_power())
	var tmaps: Array = es.tide_maps()
	_check(tmaps.size() == 1 and String(tmaps[0]) == "snow_pass", "小兽潮战场地图 snow_pass")
	st["small_left"] = 0
	EntityData.player_character["event_state"] = st

	# ── ④ 普通事件池：重置数值后强制逐个结算影响（推进期间随机事件已污染，重置再验） ──
	EntityData.player_character["resources"] = {"元石": 100, "蛊虫": 5, "铁矿石": 10, "蛊麦": 5}
	EntityData.player_character["xp"] = 0
	EntityData.player_character["kongqiao"] = {"zhenyuan": 50}
	es.take_banners()
	var xp_before: int = int(EntityData.player_character.get("xp", 0))
	var stones_before: int = int(EntityData.player_character["resources"].get("元石", 0))
	# 调用内部 _apply_effect 验证结算（不依赖随机）
	es._apply_effect(EventSystem.EVENTS["harvest"])
	_check(int(EntityData.player_character["resources"].get("蛊麦", 0)) == 8, "丰收：蛊麦 +3")
	es._apply_effect(EventSystem.EVENTS["feast"])
	_check(int(EntityData.player_character.get("xp", 0)) == xp_before + 25, "庆功宴：经验 +25")
	es._apply_effect(EventSystem.EVENTS["convoy_raid"])
	_check(int(EntityData.player_character["resources"].get("元石", 0)) == stones_before - 20, "商队被劫：元石 -20")
	es._apply_effect(EventSystem.EVENTS["qi_deviation"])
	_check(int(EntityData.player_character["kongqiao"].get("zhenyuan", 0)) == 40, "走火入魔：真元 -10")
	# 事件池完整（8 个）且字段齐全
	_check(EventSystem.EVENTS.size() == 8, "事件池 8 个事件")
	for key in EventSystem.EVENTS:
		var e: Dictionary = EventSystem.EVENTS[key]
		_check(e.has("title") and e.has("body") and e.has("kind"), "事件 %s 字段齐全" % key)

	print("EVENTSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
