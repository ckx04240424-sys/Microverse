extends Node
## QualSmoke.gd - 资质系统冒烟测试（headless 场景模式）
## 验证：①12 个抽奖函数都能跑且概率满足 10绝<甲<乙<丁<丙 ②generate() 档位/元海成数合法
## ③text()/color()/xp_mult()/breakthrough_bonus() 数值正确 ④存档往返保留资质
## 运行：godot --headless res://script/test/QualSmoke.tscn

const RANKS := ["10绝", "甲", "乙", "丁", "丙"]
const SAMPLES := 60000

var _fails := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# 1) 12 个函数概率分布
	for i in range(1, 13):
		_check_distribution(i)
	# 2) generate() 合法性
	_check_generate()
	# 3) 数值函数
	_check_math()
	# 4) 存档往返
	_check_save()
	var ms := Time.get_ticks_msec() - t0
	if _fails == 0:
		print("QUALSMOKE PASS (", ms, "ms)")
	else:
		print("QUALSMOKE FAIL (", _fails, " fails, ", ms, "ms)")
	get_tree().quit(0 if _fails == 0 else 1)

func _check_distribution(idx: int) -> void:
	var counts := {}
	for r in RANKS:
		counts[r] = 0
	var ok := true
	for _s in range(SAMPLES):
		var tier := _draw(idx)
		if not counts.has(tier):
			ok = false
			push_error("draw%d 返回非法档位: %s" % [idx, tier])
			continue
		counts[tier] = int(counts[tier]) + 1
	var pct := {}
	for r in RANKS:
		pct[r] = float(counts[r]) / float(SAMPLES)
	# 稀有度递增检查：pct[10绝] < pct[甲] < pct[乙] < pct[丁] < pct[丙]
	for j in range(1, RANKS.size()):
		if pct[RANKS[j - 1]] >= pct[RANKS[j]]:
			ok = false
			push_error("draw%d 概率顺序不满足: %s=%.4f >= %s=%.4f" % [
				idx, RANKS[j - 1], pct[RANKS[j - 1]], RANKS[j], pct[RANKS[j]]])
	# 每个档位至少抽到 5 次（防止某档完全抽不到导致统计不稳）
	for r in RANKS:
		if int(counts[r]) < 5:
			ok = false
			push_error("draw%d 档位 %s 抽到次数过少: %d" % [idx, r, counts[r]])
	if not ok:
		_fails += 1
		return
	print("draw%2d 分布: 10绝=%.3f 甲=%.3f 乙=%.3f 丁=%.3f 丙=%.3f" % [
		idx, pct["10绝"], pct["甲"], pct["乙"], pct["丁"], pct["丙"]])

func _draw(idx: int) -> String:
	match idx:
		1: return QualificationSystem.draw1()
		2: return QualificationSystem.draw2()
		3: return QualificationSystem.draw3()
		4: return QualificationSystem.draw4()
		5: return QualificationSystem.draw5()
		6: return QualificationSystem.draw6()
		7: return QualificationSystem.draw7()
		8: return QualificationSystem.draw8()
		9: return QualificationSystem.draw9()
		10: return QualificationSystem.draw10()
		11: return QualificationSystem.draw11()
		12: return QualificationSystem.draw12()
	return "丙"

func _check_generate() -> void:
	var tiers := {}
	for _s in range(2000):
		var q: Dictionary = QualificationSystem.generate()
		var tier := String(q.get("tier", ""))
		var yuanhai := int(q.get("yuanhai", 0))
		if not RANKS.has(tier):
			_fails += 1
			push_error("generate 非法档位: ", tier)
			return
		var range_a: Array = QualificationSystem.TIER_YUANHAI[tier]
		if yuanhai < int(range_a[0]) or yuanhai > int(range_a[1]):
			_fails += 1
			push_error("generate 元海成数越界: %s -> %d (应 %s)" % [tier, yuanhai, range_a])
			return
		tiers[tier] = int(tiers.get(tier, 0)) + 1
	var t: String = QualificationSystem.text(QualificationSystem.generate())
	if not t.contains("资质") or not t.contains("元海"):
		_fails += 1
		push_error("text() 格式异常: ", t)
	var c: Color = QualificationSystem.color(QualificationSystem.generate())
	if c.a <= 0.0:
		_fails += 1
		push_error("color() 返回透明色")
	print("generate 档位分布: ", tiers)

func _check_math() -> void:
	# 丙 2 成：倍率 0.6，加成 -9%
	var q_c := {"tier": "丙", "yuanhai": 2}
	if not is_equal_approx(QualificationSystem.xp_mult(q_c), 0.6):
		_fails += 1
		push_error("xp_mult(丙) = ", QualificationSystem.xp_mult(q_c), " 应 0.6")
	if not is_equal_approx(QualificationSystem.breakthrough_bonus(q_c), -0.09):
		_fails += 1
		push_error("breakthrough_bonus(丙) = ", QualificationSystem.breakthrough_bonus(q_c), " 应 -0.09")
	# 十绝体 10 成：倍率 1.0，加成 +15%
	var q_t := {"tier": "10绝", "yuanhai": 10}
	if not is_equal_approx(QualificationSystem.xp_mult(q_t), 1.0):
		_fails += 1
		push_error("xp_mult(10绝) = ", QualificationSystem.xp_mult(q_t), " 应 1.0")
	if not is_equal_approx(QualificationSystem.breakthrough_bonus(q_t), 0.15):
		_fails += 1
		push_error("breakthrough_bonus(10绝) = ", QualificationSystem.breakthrough_bonus(q_t), " 应 0.15")
	# 乙 6 成：倍率 0.8，加成 +3%
	var q_y := {"tier": "乙", "yuanhai": 6}
	if not is_equal_approx(QualificationSystem.xp_mult(q_y), 0.8):
		_fails += 1
		push_error("xp_mult(乙) = ", QualificationSystem.xp_mult(q_y), " 应 0.8")
	if not is_equal_approx(QualificationSystem.breakthrough_bonus(q_y), 0.03):
		_fails += 1
		push_error("breakthrough_bonus(乙) = ", QualificationSystem.breakthrough_bonus(q_y), " 应 0.03")
	print("数值函数检查通过：丙(0.6/-9%) 乙(0.8/+3%) 十绝(1.0/+15%)")

func _check_save() -> void:
	# 模拟玩家实体携带资质做存档往返（走 EntityData 序列化）
	EntityData.player_character = PlayerIdentity.create_identity("学堂", [])
	EntityData.player_character["qualification"] = {"tier": "甲", "yuanhai": 8}
	EntityData.player_character["pos"] = Vector2(640, 160)
	var save: Dictionary = EntityData.to_save_data()
	var pc_ser: Dictionary = save.get("player_character", {})
	var q1: Dictionary = pc_ser.get("qualification", {})
	if q1.get("tier", "") != "甲" or int(q1.get("yuanhai", 0)) != 8:
		_fails += 1
		push_error("存档序列化丢失资质: ", q1)
		return
	# 读档
	EntityData.player_character = {}
	EntityData.load_save_data(save)
	var q2: Dictionary = EntityData.player_character.get("qualification", {})
	if q2.get("tier", "") != "甲" or int(q2.get("yuanhai", 0)) != 8:
		_fails += 1
		push_error("读档还原资质失败: ", q2)
		return
	# 旧档兼容：无 qualification 字段
	pc_ser.erase("qualification")
	EntityData.player_character = {}
	EntityData.load_save_data({"player_character": pc_ser, "fixed_characters": {}, "random_npcs": {}})
	if not EntityData.player_character.get("qualification", {}).is_empty():
		_fails += 1
		push_error("旧档兼容：应无资质字段")
	print("存档往返检查通过：资质随档保存/还原，旧档兼容")
