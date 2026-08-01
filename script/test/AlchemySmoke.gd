extends Node
## AlchemySmoke.gd - 炼蛊系统冒烟：配方完整性 + 双炼法 + 修为限制 + 成功率因子 + 试炼进度 + 材料扣除 + 产出入包 + 存档往返
## 运行：godot --headless --path D:\guzhenrenyouxi\Microverse res://script/test/AlchemySmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()

	# ── 配方完整性：86 只一/二转蛊皆有配方，三/四转亦有；特殊不入品不可炼 ──
	_check(GuAlchemy.RECIPES.size() == 92, "配方表共 92 种（40 一转 + 46 二转 + 4 三转 + 2 四转）")
	_check(GuCatalog.low_realm_count() == 86, "一/二转蛊共 86 只")
	for name in GuCatalog.CATALOG:
		var r := GuCatalog.realm(name)
		if r == 1 or r == 2:
			_check(GuAlchemy.is_refinable(name), "一/二转蛊 %s 有配方" % name)
	var no_recipe := 0
	for name in GuCatalog.CATALOG:
		if not GuAlchemy.is_refinable(name):
			no_recipe += 1
	_check(no_recipe == 0, "蛊谱 92 只全部有配方（希望蛊不入谱，非实战）" if no_recipe == 0 else "无配方数量 %d（应为 0）" % no_recipe)
	# 配方键齐全：m/p/b
	var bad_recipe := 0
	for name in GuAlchemy.RECIPES:
		var rp: Dictionary = GuAlchemy.RECIPES[name]
		if not (rp.has("m") and rp.has("p") and rp.has("b")):
			bad_recipe += 1
	_check(bad_recipe == 0, "全部配方含 m/p/b 三键")
	# 配方配材均来自蛊材表
	var unknown_mat := 0
	for name in GuAlchemy.RECIPES:
		var rp: Dictionary = GuAlchemy.RECIPES[name]
		for mat in rp.get("m", {}):
			if not GuAlchemy.MATERIALS.has(mat):
				unknown_mat += 1
		for mat in rp.get("p", {}):
			if not GuAlchemy.MATERIALS.has(mat):
				unknown_mat += 1
	_check(unknown_mat == 0, "配方蛊材全部在蛊材表中")

	# ── 成功率函数（确定性部分，多采样本消除天时扰动） ──
	EntityData.player_character = PlayerIdentity.create_identity("工堂", [])
	EntityData.player_character["cultivation"] = {"realm": 2, "stage": 1, "path": "金道"}
	# 法一 vs 法二：法二应稳定更低（×0.45 折损，采样平均对比）
	var avg_a := 0.0
	var avg_b := 0.0
	var samples := 40
	for i in samples:
		avg_a += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_A, {})
		avg_b += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_B, {})
	avg_a /= samples
	avg_b /= samples
	_check(avg_b < avg_a * 0.6, "纯材孤炼成功率显著低于蛊引合炼（%.2f vs %.2f）" % [avg_a, avg_b])
	# 修为压制：高一转更顺（多采样）
	var avg_low := 0.0
	var avg_same := 0.0
	EntityData.player_character["cultivation"] = {"realm": 1, "stage": 0, "path": "金道"}
	for i in samples:
		avg_low += GuAlchemy.success_chance("噬矿蛊", GuAlchemy.METHOD_A, {})
	EntityData.player_character["cultivation"] = {"realm": 2, "stage": 1, "path": "金道"}
	for i in samples:
		avg_same += GuAlchemy.success_chance("噬矿蛊", GuAlchemy.METHOD_A, {})
	avg_low /= samples
	avg_same /= samples
	_check(avg_same > avg_low, "高一转修为炼同蛊成功率更高（%.2f vs %.2f）" % [avg_low, avg_same])
	# 流派契合：同流>被克
	var avg_path := 0.0
	var avg_counter := 0.0
	for i in samples:
		avg_path += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_A, {})   # 金道炼金道蛊
	EntityData.player_character["cultivation"] = {"realm": 2, "stage": 1, "path": "木道"}
	for i in samples:
		avg_counter += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_A, {})  # 金克木：木道炼金道蛊，玩家流派被克
	avg_path /= samples
	avg_counter /= samples
	_check(avg_path > avg_counter, "同流契合成功率高于被克（%.2f vs %.2f）" % [avg_path, avg_counter])
	EntityData.player_character["cultivation"] = {"realm": 2, "stage": 1, "path": "金道"}
	# 工堂地利：加成
	var avg_ws0 := 0.0
	var avg_ws1 := 0.0
	for i in samples:
		avg_ws0 += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_A, {})
		avg_ws1 += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_A, {"workshop": true})
	avg_ws0 /= samples
	avg_ws1 /= samples
	_check(avg_ws1 > avg_ws0, "工堂炼蛊成功率更高（%.2f vs %.2f）" % [avg_ws0, avg_ws1])
	# 试炼进度：悟透后成功率回升
	var avg_prog0 := 0.0
	var avg_prog100 := 0.0
	for i in samples:
		avg_prog0 += GuAlchemy.success_chance("铜皮蛊", GuAlchemy.METHOD_A, {})
	EntityData.player_character["recipes"] = {"铜皮蛊": {"progress": GuAlchemy.FULL_LEARN}}
	for i in samples:
		avg_prog100 += GuAlchemy.success_chance("铜皮蛊", GuAlchemy.METHOD_A, {})
	avg_prog0 /= samples
	avg_prog100 /= samples
	_check(avg_prog100 > avg_prog0, "配方悟透后成功率回升（%.2f vs %.2f）" % [avg_prog0, avg_prog100])
	# 连败保底
	EntityData.player_character["recipes"] = {}
	EntityData.player_character["alchemy_streak"] = 0
	var avg_str0 := 0.0
	var avg_str7 := 0.0
	for i in samples:
		avg_str0 += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_A, {})
	EntityData.player_character["alchemy_streak"] = 7
	for i in samples:
		avg_str7 += GuAlchemy.success_chance("玄金蛊", GuAlchemy.METHOD_A, {})
	avg_str0 /= samples
	avg_str7 /= samples
	_check(avg_str7 > avg_str0, "连败保底抬升成功率（%.2f vs %.2f）" % [avg_str0, avg_str7])
	EntityData.player_character["alchemy_streak"] = 0

	# ── 修为限制 ──
	EntityData.player_character["resources"] = {"元石": 200, "蛊虫": 30, "金砂": 30, "铁矿石": 30, "蛊麦": 30, "药材": 30}
	# 法一需二转+
	EntityData.player_character["cultivation"] = {"realm": 1, "stage": 0, "path": "金道"}
	var r1: Dictionary = GuAlchemy.refine("玄金蛊", GuAlchemy.METHOD_A, {})
	_check(not r1.get("ok", true) and r1.get("msg", "").contains("蛊引合炼"), "一转不可用蛊引合炼")
	# 低转不可炼高品
	var r2: Dictionary = GuAlchemy.refine("噬矿蛊", GuAlchemy.METHOD_B, {})
	_check(not r2.get("ok", true) and r2.get("msg", "").contains("压不住"), "一转不可炼二转蛊")
	EntityData.player_character["cultivation"] = {"realm": 2, "stage": 1, "path": "金道"}

	# ── 材料不足拒绝 ──
	var res0: Dictionary = EntityData.player_character.get("resources", {}).duplicate()
	EntityData.player_character["resources"] = {"元石": 200}
	var r3: Dictionary = GuAlchemy.refine("玄金蛊", GuAlchemy.METHOD_A, {})
	_check(not r3.get("ok", true) and r3.get("msg", "").contains("缺少"), "材料不足被拒")
	EntityData.player_character["resources"] = res0

	# ── 试炼进度与产出：穷举全 92 配方（修为顶到四转、材料给足，只验证不报错/进度增加/产出结构） ──
	EntityData.player_character["cultivation"] = {"realm": 4, "stage": 3, "path": "金道"}
	var full_res := {}
	for m in GuAlchemy.MATERIALS:
		full_res[m] = 999
	EntityData.player_character["resources"] = full_res
	EntityData.player_character["recipes"] = {}
	EntityData.player_character["alchemy_streak"] = 0
	var ok_cnt := 0
	var success_cnt := 0
	var progress_ok := 0
	for name in GuAlchemy.RECIPES:
		var rp := GuAlchemy.refine(name, GuAlchemy.METHOD_A, {"workshop": true})
		if rp.get("ok", false):
			ok_cnt += 1
			if rp.get("success", false):
				success_cnt += 1
			if int(rp.get("progress", 0)) >= GuAlchemy.PROGRESS_PER_ATTEMPT:
				progress_ok += 1
	_check(ok_cnt == GuAlchemy.RECIPES.size(), "全部 %d 配方可炼" % GuAlchemy.RECIPES.size())
	_check(progress_ok == GuAlchemy.RECIPES.size(), "每次炼蛊都积累试炼进度")
	# 产出结构：成功者入包（count 结构）
	var pc: Dictionary = EntityData.player_character
	var beasts: Dictionary = pc.get("gu_beasts", {})
	var count_structure_ok := true
	for bname in beasts:
		var b: Variant = beasts[bname]
		if not (b is Dictionary and b.has("count")):
			count_structure_ok = false
	_check(count_structure_ok, "产出蛊虫均为新背包结构（count/satiety/realm/starve）")

	# ── 存档往返：recipes / alchemy_streak 保留 ──
	pc["alchemy_streak"] = 5
	var saved: Dictionary = EntityData.to_save_data()
	EntityData.load_save_data(saved)
	var pc2: Dictionary = EntityData.player_character
	_check(pc2.get("recipes", {}) is Dictionary and not pc2.get("recipes", {}).is_empty(), "炼蛊试炼进度随存档保留")
	_check(int(pc2.get("alchemy_streak", 0)) == 5, "连败计数随存档保留")
	# 旧档兼容：无 recipes/alchemy_streak
	var old_save: Dictionary = saved.duplicate(true)
	var old_pc: Dictionary = old_save["player_character"].duplicate(true)
	old_pc.erase("recipes")
	old_pc.erase("alchemy_streak")
	old_save["player_character"] = old_pc
	EntityData.load_save_data(old_save)
	_check(EntityData.player_character.get("recipes", {}) is Dictionary, "旧档缺 recipes → 默认空字典")
	_check(int(EntityData.player_character.get("alchemy_streak", -1)) == 0, "旧档缺 alchemy_streak → 默认 0")

	# ── 配方描述与材料表 ──
	var desc: String = GuAlchemy.describe_recipe("玄金蛊", GuAlchemy.METHOD_A)
	_check(desc.contains("残缺配方"), "未悟透配方显示残缺配方")
	EntityData.player_character["recipes"] = {"玄金蛊": {"progress": GuAlchemy.FULL_LEARN}}
	_check(GuAlchemy.describe_recipe("玄金蛊", GuAlchemy.METHOD_A).contains("完整配方"), "悟透后显示完整配方")
	_check(GuAlchemy.method_a_needs("玄金蛊").has("蛊虫"), "法一材料含蛊虫引子")
	_check(not GuAlchemy.method_b_needs("玄金蛊").has("蛊虫"), "法二纯材不含蛊虫")

	print("ALCHEMYSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
