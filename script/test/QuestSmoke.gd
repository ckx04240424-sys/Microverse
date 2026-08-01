extends Node
## QuestSmoke.gd - 新手主线引导冒烟测试
## 覆盖：① 初始主线 q1 拜学堂 ② 事件驱动逐个推进（拜学堂→领差役→逛蛊市→求传承蛊→剿兽潮）
##       ③ 完成发奖（经验/元石入包） ④ 无效事件不推进 ⑤ 全部完成状态 ⑥ 读档保留 quest_state
## 运行：godot --headless res://script/test/QuestSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	EntityData.player_character = {
		"name": "嬴小试", "gender": "男", "branch": "二房铁脉", "aspiration": "学堂",
		"position": "嬴家子弟", "scene": "res://scene/characters/Tom.tscn",
		"cultivation": {"realm": 1, "stage": 0, "path": "金道"},
		"map": "tianbao", "pos": Vector2(0, 0), "facing": "down",
		"ai_state": {}, "tasks": [], "xp": 0, "qualification": {},
		"resources": {"元石": 200, "蛊虫": 3, "金砂": 5},
		"gu_beasts": {}, "recipes": {}, "alchemy_streak": 0,
		"spouse": "", "spouse_prospect": "",
		"equipment": {}, "kongqiao": {"zhenyuan": 0}, "inventory": {},
		"event_state": {}, "quest_state": {},
	}
	var qs = get_node_or_null("/root/QuestSystem")
	_check(qs != null, "QuestSystem Autoload 已注册")
	if qs == null:
		print("QUESTSMOKE FAIL (无 QuestSystem)")
		get_tree().quit(1)
		return

	# ── ① 初始主线 ──
	var q: Dictionary = qs.current_quest()
	_check(q.get("id", "") == "q1" and q.get("title", "") == "拜学堂", "初始主线：拜学堂")
	_check(qs.quest_index() == 0, "主线下标 0")

	# ── ② 事件驱动推进 ──
	var stones0: int = int(EntityData.player_character["resources"].get("元石", 0))
	var xp0: int = int(EntityData.player_character.get("xp", 0))
	# 无效事件不推进
	qs.notify("随便什么事件")
	_check(qs.quest_index() == 0, "无效事件不推进")
	# q1 拜学堂
	qs.notify("enter_school_room")
	_check(qs.current_quest().get("id", "") == "q2", "拜学堂达成 → 领差役")
	_check(int(EntityData.player_character.get("xp", 0)) == xp0 + 30, "拜学堂奖励经验 +30")
	_check(int(EntityData.player_character["resources"].get("元石", 0)) == stones0 + 10, "拜学堂奖励元石 +10")
	# 重复触发无效
	qs.notify("enter_school_room")
	_check(qs.current_quest().get("id", "") == "q2", "重复事件不重复推进")
	# q2 领差役
	qs.notify("do_chore")
	_check(qs.current_quest().get("id", "") == "q3", "领差役达成 → 逛蛊市")
	# q3 逛蛊市
	qs.notify("market_opened")
	_check(qs.current_quest().get("id", "") == "q4", "逛蛊市达成 → 求传承蛊")
	# q4 求传承蛊
	qs.notify("legacy")
	_check(qs.current_quest().get("id", "") == "q5", "求传承蛊达成 → 剿兽潮")
	# q5 剿兽潮
	var xp5: int = int(EntityData.player_character.get("xp", 0))
	var stones5: int = int(EntityData.player_character["resources"].get("元石", 0))
	qs.notify("tide_clear")
	_check(qs.current_quest().is_empty(), "剿兽潮达成 → 主线全通")
	_check(int(EntityData.player_character.get("xp", 0)) == xp5 + 200, "剿兽潮奖励经验 +200")
	_check(int(EntityData.player_character["resources"].get("元石", 0)) == stones5 + 100, "剿兽潮奖励元石 +100")
	_check(qs.quest_index() == -1, "全部完成下标 -1")

	# ── ③ 读档保留 quest_state（EntityData 修复） ──
	var save: Dictionary = EntityData.to_save_data()
	EntityData.load_save_data(save)
	_check(EntityData.player_character.has("quest_state"), "读档保留 quest_state")
	_check(int(EntityData.player_character["quest_state"].get("index", -1)) == 5, "读档后主线进度保留（index=5）")
	_check(EntityData.player_character.has("event_state"), "读档保留 event_state（日历）")

	print("QUESTSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
