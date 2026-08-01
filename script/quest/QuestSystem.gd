extends Node
## QuestSystem.gd - 新手主线引导（Autoload）
## 1.0 主线五步：拜学堂 → 领差役 → 逛蛊市 → 求传承蛊 → 剿兽潮
## 事件驱动推进（notify），完成发奖 + 通报；状态存玩家实体 quest_state 随档保存。

signal quest_changed

const QUESTS = [
	{"id": "q1", "title": "拜学堂", "desc": "去学堂拜见先生，领一份入门功课。", "event": "enter_school_room", "reward": {"xp": 30, "元石": 10}},
	{"id": "q2", "title": "领差役", "desc": "去族中坊市或工堂领一份差役，先熟悉营生。", "event": "do_chore", "reward": {"xp": 40, "元石": 20}},
	{"id": "q3", "title": "逛蛊市", "desc": "去西市蛊市看看行情，开一单买卖。", "event": "market_opened", "reward": {"xp": 50, "元石": 30}},
	{"id": "q4", "title": "求传承蛊", "desc": "寻一处家族传承，探究求蛊傍身。", "event": "legacy", "reward": {"xp": 60, "元石": 40}},
	{"id": "q5", "title": "剿兽潮", "desc": "兽潮来袭，出城剿灭兽群，一战成名。", "event": "tide_clear", "reward": {"xp": 200, "元石": 100}},
]

# 当前主线任务（全部完成返回空字典）
func current_quest() -> Dictionary:
	var st := _state()
	if st.is_empty():
		return {}
	var idx: int = int(st.get("index", 0))
	if idx >= QUESTS.size():
		return {}
	return QUESTS[idx]

# 主线下标（0 起；-1 表示全部完成/玩家缺失）
func quest_index() -> int:
	var st := _state()
	if st.is_empty():
		return -1
	var idx: int = int(st.get("index", 0))
	return idx if idx < QUESTS.size() else -1

# 事件驱动：当前任务的事件匹配则完成
func notify(event: String) -> void:
	var q := current_quest()
	if q.is_empty() or String(q.get("event", "")) != event:
		return
	_complete(q)

func _complete(q: Dictionary) -> void:
	var st := _state()
	var completed: Array = st.get("completed", [])
	completed.append(q.get("id", ""))
	st["completed"] = completed
	st["index"] = int(st.get("index", 0)) + 1
	EntityData.player_character["quest_state"] = st
	_grant_reward(q.get("reward", {}))
	var am := get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx("levelup")
	var ev := get_node_or_null("/root/EventSystem")
	if ev and ev.has_method("post_event"):
		ev.post_event("主线达成", "【%s】%s　奖励已发放。" % [q.get("title", ""), q.get("desc", "")], "good")
	print("[QuestSystem] 主线达成: ", q.get("title", ""))
	quest_changed.emit()

func _grant_reward(reward: Dictionary) -> void:
	var pc: Dictionary = EntityData.player_character
	var res: Dictionary = pc.get("resources", {})
	for k in reward:
		if k == "xp":
			pc["xp"] = int(pc.get("xp", 0)) + int(reward[k])
		else:
			res[k] = int(res.get(k, 0)) + int(reward[k])
	pc["resources"] = res

# 状态存取（存玩家实体 quest_state，随档保存）
# 规范化：缺字段/空字典时补默认（空字典不能当作"全部完成"）
func _state() -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	if pc.is_empty():
		return {}
	if not pc.has("quest_state"):
		pc["quest_state"] = {"completed": [], "index": 0}
	var st: Dictionary = pc["quest_state"]
	if not st.has("index"):
		st["index"] = 0
	if not st.has("completed"):
		st["completed"] = []
	return st
