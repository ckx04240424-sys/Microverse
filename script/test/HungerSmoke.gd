extends Node
## HungerSmoke.gd - 蛊虫饥饿机制冒烟：每日消耗 / 喂养 / 严格模式跌落与饿死 / 描述模板
## 运行：godot --headless --path D:\guzhenrenyouxi\Microverse res://script/test/HungerSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()

	# 基准备份：每段用例重新构造玩家背包
	var pc: Dictionary = PlayerIdentity.create_identity("工堂", [])
	EntityData.player_character = pc

	# ── 每日消耗：1 转玄金蛊（每日 6 点饱食） ──
	var beasts: Dictionary = {
		"玄金蛊": {"count": 3, "satiety": 80.0, "realm": 1, "starve": 0},
	}
	EntityData.player_character["gu_beasts"] = beasts
	GuHunger.settle_day()
	_check(is_equal_approx(float(beasts["玄金蛊"]["satiety"]), 74.0), "1转蛊每日扣 6 饱食（80→74）")
	_check(int(beasts["玄金蛊"]["starve"]) == 0, "饱食充足不累计断粮日")

	# ── 喂养：蛊麦 +25、元石 +8，扣资源 ──
	EntityData.player_character["resources"] = {"元石": 200, "蛊麦": 5, "金砂": 5}
	beasts["玄金蛊"]["satiety"] = 10.0
	var r: Dictionary = GuHunger.feed("玄金蛊", "蛊麦")
	_check(r.get("ok", false), "蛊麦喂养成功")
	_check(is_equal_approx(float(beasts["玄金蛊"]["satiety"]), 35.0), "蛊麦 +25 饱食")
	_check(int(EntityData.player_character["resources"].get("蛊麦", 0)) == 4, "喂养扣除 1 蛊麦")
	r = GuHunger.feed("玄金蛊", "元石")
	_check(is_equal_approx(float(beasts["玄金蛊"]["satiety"]), 43.0), "元石 +8 饱食")
	_check(int(EntityData.player_character["resources"].get("元石", 0)) == 199, "喂养扣除 1 元石")
	# 上限 100
	beasts["玄金蛊"]["satiety"] = 98.0
	GuHunger.feed("玄金蛊", "蛊麦")
	_check(is_equal_approx(float(beasts["玄金蛊"]["satiety"]), 100.0), "饱食封顶 100")
	# 无粮不可喂
	EntityData.player_character["resources"] = {"元石": 0, "蛊麦": 0, "金砂": 0}
	r = GuHunger.feed("玄金蛊", "蛊麦")
	_check(not r.get("ok", false), "无蛊麦不可喂养")

	# ── 严格模式·二转蛊饥饿跌落（断粮 3 日跌一品） ──
	beasts = {
		"铁蹄羊": {"count": 1, "satiety": 19.0, "realm": 2, "starve": 2},
	}
	EntityData.player_character["gu_beasts"] = beasts
	var res: Dictionary = GuHunger.settle_day()
	_check(res["dropped"].size() == 1 and int(res["dropped"][0]["from"]) == 2 and int(res["dropped"][0]["to"]) == 1,
		"二转蛊断粮 3 日跌落为一转")
	_check(res["died"].is_empty(), "跌落不伴随饿死")
	_check(int(beasts["铁蹄羊"]["realm"]) == 1, "跌落写回品级")
	_check(is_equal_approx(float(beasts["铁蹄羊"]["satiety"]), 60.0), "跌落后饱食重置 60")
	_check(int(beasts["铁蹄羊"]["starve"]) == 0, "跌落后断粮日清零")

	# ── 严格模式·一转蛊饿死（断粮 3 日饿毙） ──
	beasts = {
		"玄金蛊": {"count": 2, "satiety": 19.0, "realm": 1, "starve": 2},
	}
	EntityData.player_character["gu_beasts"] = beasts
	res = GuHunger.settle_day()
	_check(res["died"].size() == 1 and int(res["died"][0]["count"]) == 2, "一转蛊断粮 3 日饿死（整组）")
	_check(beasts.is_empty(), "饿死的蛊虫移出背包")

	# ── 严格模式·高品蛊只跌不死（本源换命，可一路跌到一转） ──
	beasts = {
		"铁壁蛊": {"count": 1, "satiety": 19.0, "realm": 3, "starve": 2},
	}
	EntityData.player_character["gu_beasts"] = beasts
	for i in range(2):
		res = GuHunger.settle_day()
		_check(res["died"].is_empty(), "高品蛊断粮不饿死（第 %d 次）" % (i + 1))
		beasts["铁壁蛊"]["satiety"] = 19.0
		beasts["铁壁蛊"]["starve"] = 2
	_check(int(beasts["铁壁蛊"]["realm"]) == 1, "三转蛊两次跌落至一转")
	# 一转后再断粮 → 饿死
	res = GuHunger.settle_day()
	_check(res["died"].size() == 1, "跌到一转后断粮 3 日饿死")

	# ── 恢复即清零断粮日 ──
	beasts = {"玄金蛊": {"count": 1, "satiety": 19.0, "realm": 1, "starve": 2}}
	EntityData.player_character["gu_beasts"] = beasts
	EntityData.player_character["resources"] = {"元石": 10, "蛊麦": 1, "金砂": 0}
	GuHunger.feed("玄金蛊", "蛊麦")   # 44
	GuHunger.settle_day()            # 44-6=38 >20 → starve 清零
	_check(int(beasts["玄金蛊"]["starve"]) == 0 and is_equal_approx(float(beasts["玄金蛊"]["satiety"]), 38.0),
		"喂饱后断粮日清零")

	# ── 描述模板非空且带数值 ──
	_check(not GuHunger.death_desc({"name": "玄金蛊", "realm": 1, "count": 2}).is_empty(), "饿死描述非空")
	_check(not GuHunger.drop_desc({"name": "铁壁蛊", "from": 3, "to": 2}).is_empty(), "跌落描述非空")
	_check(GuHunger.satiety_text(0.0) == "濒死", "饱食 0 显示濒死")
	_check(GuHunger.satiety_text(10.0) == "饥饿", "饱食 10 显示饥饿")
	_check(GuHunger.satiety_text(50.0) == "偏虚", "饱食 50 显示偏虚")
	_check(GuHunger.satiety_text(90.0) == "饱食", "饱食 90 显示饱食")

	print("HUNGERSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
