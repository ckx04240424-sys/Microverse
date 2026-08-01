extends Node
## GuSmoke.gd - 蛊虫系统冒烟：蛊谱完整性 + 品级规则（蛊分转，蛊师只能驾驭≤自身转数）+ 背包存取
## 运行：godot --headless --path D:\guzhenrenyouxi\Microverse res://script/test/GuSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()

	# ── 蛊谱完整性 ──
	_check(GuCatalog.CATALOG.size() == 92, "蛊谱共 92 种蛊（40 一转 + 46 二转 + 4 三转 + 2 四转）")
	_check(GuCatalog.low_realm_count() == 86, "一/二转蛊共 86 只（玩家封顶二转全可用）")
	for name in GuCatalog.CATALOG:
		var d: Dictionary = GuCatalog.get_gu_data(name)
		_check(d.has("realm") and d.has("path") and d.has("effect") and d.has("source"), "蛊 %s 字段齐全" % name)
	_check(GuCatalog.realm("玄金蛊") == 1, "玄金蛊一转")
	_check(GuCatalog.realm("噬矿蛊") == 2, "噬矿蛊二转")
	_check(GuCatalog.realm("铁壁蛊") == 3, "铁壁蛊三转（嬴器改良至四转初阶）")
	_check(GuCatalog.realm("玄金剑蛊") == 4, "玄金剑蛊四转（族长本命）")
	_check(not GuCatalog.is_valid("希望蛊"), "希望蛊不入蛊谱（民间精神象征，非实战蛊虫）")
	_check(GuCatalog.path("铁壁蛊") == "金道", "铁壁蛊属金道")
	_check(GuCatalog.path("剑胎蛊") == "剑道", "剑胎蛊属剑道（嫡系兼修）")
	_check(GuCatalog.is_valid("玄金蛊") and not GuCatalog.is_valid("未知蛊"), "is_valid 校验")

	# ── 品级规则：蛊师只能驾驭不超过自身转数的蛊虫 ──
	_check(GuCatalog.can_use(1, "玄金蛊"), "一转可用一转蛊")
	_check(not GuCatalog.can_use(1, "噬矿蛊"), "一转不可驾驭二转蛊")
	_check(GuCatalog.can_use(2, "铁蹄羊"), "二转可用二转蛊")
	_check(not GuCatalog.can_use(2, "铁壁蛊"), "二转不可驾驭三转蛊")
	_check(GuCatalog.can_use(3, "铁壁蛊"), "三转可驾驭三转蛊")
	_check(not GuCatalog.can_use(3, "玄金剑蛊"), "三转不可驾驭四转蛊")
	_check(GuCatalog.can_use(4, "玄金剑蛊"), "四转可驾驭四转蛊")
	_check(not GuCatalog.can_use(1, "希望蛊"), "希望蛊不入谱不可用")
	_check(not GuCatalog.can_use(0, "玄金蛊"), "凡人不可驾驭一转蛊")

	# ── 可用蛊列表 ──
	_check(GuCatalog.usable(1).size() == 40, "一转可用 40 种")
	_check(GuCatalog.usable(2).size() == 86, "二转可用 86 种")
	_check(GuCatalog.usable(3).size() == 90, "三转可用 90 种（+4 三转）")
	_check(GuCatalog.usable(4).size() == 92, "四转可用全部 92 种")
	_check(not GuCatalog.usable(2).has("铁壁蛊"), "二转可用列表不含三转蛊")
	_check(not GuCatalog.usable(1).has("希望蛊"), "可用列表不含希望蛊")
	_check(GuCatalog.all().size() == 92, "all() 返回全部 92 种")

	# ── 玩家身份初始化带蛊虫背包（新结构：蛊名 -> {count, satiety, realm, starve}） ──
	var pc: Dictionary = PlayerIdentity.create_identity("工堂", [])
	var beasts: Dictionary = pc.get("gu_beasts", {})
	_check(int(beasts.get("玄金蛊", {}).get("count", 0)) == 3, "出生携带 3 只玄金蛊")
	_check(float(beasts.get("玄金蛊", {}).get("satiety", 0.0)) == GuHunger.INIT_SATIETY, "出生玄金蛊初始饱食 %d" % GuHunger.INIT_SATIETY)
	_check(int(beasts.get("玄金蛊", {}).get("realm", 0)) == 1, "出生玄金蛊一转")
	_check(beasts.size() == 1, "出生背包仅玄金蛊")

	# ── 存档往返：gu_beasts 保存与还原 ──
	EntityData.player_character = PlayerIdentity.create_identity("工堂", [])
	EntityData.player_character["gu_beasts"] = {"玄金蛊": 5, "铁蹄羊": 1}   # 故意用旧结构，验证 _normalize 升级
	EntityData.player_character["resources"] = {"元石": 300, "蛊虫": 2, "金砂": 7}
	var saved: Dictionary = EntityData.to_save_data()
	EntityData.load_save_data(saved)
	var restored: Dictionary = EntityData.player_character.get("gu_beasts", {})
	_check(int(restored.get("玄金蛊", {}).get("count", 0)) == 5, "存档往返保留蛊虫背包（旧结构自动升级）")
	_check(int(restored.get("玄金蛊", {}).get("satiety", 0.0)) == GuHunger.INIT_SATIETY, "升级后的玄金蛊带初始饱食")
	_check(int(restored.get("铁蹄羊", {}).get("count", 0)) == 1, "铁蹄羊升级保留")
	_check(int(EntityData.player_character.get("resources", {}).get("元石", 0)) == 300, "存档往返保留资源")

	# ── 旧档兼容：无 gu_beasts 字段 → 默认玄金蛊×3 ──
	var old_save: Dictionary = saved.duplicate(true)
	var old_pc: Dictionary = old_save["player_character"].duplicate(true)
	old_pc.erase("gu_beasts")
	old_save["player_character"] = old_pc
	EntityData.load_save_data(old_save)
	var fallback: Dictionary = EntityData.player_character.get("gu_beasts", {})
	_check(int(fallback.get("玄金蛊", {}).get("count", 0)) == 3, "旧档缺蛊虫背包 → 默认玄金蛊×3")

	print("GUSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
