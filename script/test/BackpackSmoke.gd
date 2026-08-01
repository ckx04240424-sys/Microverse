extends Node
## BackpackSmoke.gd - 三背包系统冒烟：空窍容量/真元/蛊虫三态/装备数值/物品栏扩容/战力联动/存档往返
## 运行：godot --headless --path D:\guzhenrenyouxi\Microverse res://script/test/BackpackSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()

	# ── 玩家身份初始化带三背包 ──
	var pc: Dictionary = PlayerIdentity.create_identity("工堂", [])
	EntityData.player_character = pc
	_check(InventorySystem.EQUIPMENT.size() >= 7, "装备表定义完整")
	_check(String(EntityData.player_character.get("equipment", {}).get("护体", "")) == "粗布衣", "出生护体粗布衣")
	_check(EntityData.player_character.get("kongqiao", {}).has("zhenyuan"), "出生空窍带真元字段")
	_check(int(EntityData.player_character.get("kongqiao", {}).get("zhenyuan", -1)) == 0, "出生真元为 0")
	_check(int(EntityData.player_character.get("inventory", {}).get("extra_bags", -1)) == 0, "出生无额外背包")
	_check(InventorySystem.inventory_max() == 10, "物品栏基础 10 格")

	# ── 空窍容量：元海成数×2；真元上限：元海成数×50 ──
	_check(InventorySystem.kongqiao_capacity({"yuanhai": 2}) == 4, "元海2成空窍容量4")
	_check(InventorySystem.kongqiao_capacity({"yuanhai": 10}) == 20, "元海10成空窍容量20")
	_check(InventorySystem.zhenyuan_max({"yuanhai": 2}) == 100, "元海2成真元上限100")
	_check(InventorySystem.zhenyuan_max({"yuanhai": 10}) == 500, "元海10成真元上限500")

	# ── 蛊虫三态切换 ──
	EntityData.player_character["gu_beasts"] = {"玄金蛊": {"count": 3, "satiety": 80.0, "realm": 1, "starve": 0, "slot": "kongqiao"}}
	EntityData.player_character["qualification"] = {"tier": "乙", "yuanhai": 6}
	_check(InventorySystem.kongqiao_used() == 3, "空窍已收 3 只")
	var r_hand: Dictionary = InventorySystem.set_gu_slot("玄金蛊", "hand")
	_check(r_hand.get("ok", false), "玄金蛊拿上手上")
	_check(InventorySystem.gu_slot(EntityData.player_character["gu_beasts"]["玄金蛊"]) == "hand", "玄金蛊位置=手上")
	_check(InventorySystem.kongqiao_used() == 0, "拿手上后空窍清空")
	# 手上已满，另一只蛊不能再上手
	EntityData.player_character["gu_beasts"]["铁蹄羊"] = {"count": 1, "satiety": 80.0, "realm": 2, "starve": 0, "slot": "kongqiao"}
	var r_hand2: Dictionary = InventorySystem.set_gu_slot("铁蹄羊", "hand")
	_check(not r_hand2.get("ok", true), "手上已占不可再上手")
	_check(InventorySystem.gu_slot(EntityData.player_character["gu_beasts"]["铁蹄羊"]) == "kongqiao", "铁蹄羊仍在空窍")
	# 肩上另放
	var r_shoulder: Dictionary = InventorySystem.set_gu_slot("铁蹄羊", "shoulder")
	_check(r_shoulder.get("ok", false), "铁蹄羊放肩上")
	_check(InventorySystem.gu_slot(EntityData.player_character["gu_beasts"]["铁蹄羊"]) == "shoulder", "铁蹄羊位置=肩上")
	# 空窍容量限制：元海6成 → 容量 12
	var r_back: Dictionary = InventorySystem.set_gu_slot("玄金蛊", "kongqiao")
	_check(r_back.get("ok", false), "玄金蛊收回空窍")
	var r_back2: Dictionary = InventorySystem.set_gu_slot("铁蹄羊", "kongqiao")
	_check(r_back2.get("ok", false), "铁蹄羊收回空窍")
	_check(InventorySystem.kongqiao_used() == 4, "空窍 3+1=4 只（容量12，未满）")
	# 塞满：玄金蛊改 12 只（+铁蹄羊1=13 超），放肩上 1 只后空窍恰 12
	EntityData.player_character["gu_beasts"]["玄金蛊"] = {"count": 12, "satiety": 80.0, "realm": 1, "starve": 0, "slot": "kongqiao"}
	_check(InventorySystem.kongqiao_used() == 13, "空窍 12+1=13 只（超容量12）")
	var r_overflow: Dictionary = InventorySystem.set_gu_slot("铁蹄羊", "shoulder")
	_check(r_overflow.get("ok", false), "铁蹄羊放出肩上（空窍12只仍满）")
	_check(InventorySystem.kongqiao_used() == 12, "放出后空窍恰 12 只")
	var r_over2: Dictionary = InventorySystem.set_gu_slot("铁蹄羊", "kongqiao")
	_check(not r_over2.get("ok", true), "空窍满（12/12）拒收")
	_check(InventorySystem.gu_slot(EntityData.player_character["gu_beasts"]["铁蹄羊"]) == "shoulder", "铁蹄羊仍留肩上")

	# ── 装备：数值 + 换装 ──
	EntityData.player_character["inventory"] = {"items": {}, "extra_bags": 0}
	_check(InventorySystem.equipment_stats() == {"atk": 0, "def": 3}, "粗布衣防+3")
	var r_equip: Dictionary = InventorySystem.equip("护体", "铁鳞甲")
	_check(r_equip.get("ok", false), "换上铁鳞甲")
	_check(String(EntityData.player_character["equipment"]["护体"]) == "铁鳞甲", "护体槽=铁鳞甲")
	_check(InventorySystem.equipment_stats().get("def", 0) == 12, "铁鳞甲防+12")
	_check(int(EntityData.player_character["inventory"]["items"].get("粗布衣", 0)) == 1, "换下粗布衣进物品栏")
	var r_unequip: Dictionary = InventorySystem.unequip("护体")
	_check(r_unequip.get("ok", false), "卸下铁鳞甲")
	_check(String(EntityData.player_character["equipment"]["护体"]) == "", "护体槽空")
	# 槽位不符拒绝
	var r_wrong: Dictionary = InventorySystem.equip("持器", "皮甲")
	_check(not r_wrong.get("ok", true), "皮甲不能进持器槽")

	# ── 物品栏：增删/扩容 ──
	EntityData.player_character["inventory"] = {"items": {}, "extra_bags": 0}
	for i in range(10):
		var ra: Dictionary = InventorySystem.add_item("杂物%d" % i, 1)
		_check(ra.get("ok", false), "物品栏加第%d件" % (i + 1))
	var r_full: Dictionary = InventorySystem.add_item("满一件", 1)
	_check(not r_full.get("ok", true), "10 格满后拒绝新增")
	_check(InventorySystem.inventory_used() == 10, "占用 10 格")
	var r_bag: Dictionary = InventorySystem.gain_bag()
	_check(r_bag.get("ok", false), "获得额外背包")
	_check(InventorySystem.inventory_max() == 15, "额外背包后 15 格")
	var r_after_bag: Dictionary = InventorySystem.add_item("满一件", 1)
	_check(r_after_bag.get("ok", false), "扩容后可继续放")
	var r_rm: Dictionary = InventorySystem.remove_item("杂物0", 1)
	_check(r_rm.get("ok", false), "扣除物品")
	_check(not InventorySystem.remove_item("不存在的", 1).get("ok", true), "不足物品拒绝扣除")

	# ── 战力联动：修为+装备+手肩蛊 ──
	EntityData.player_character["cultivation"] = {"realm": 1, "stage": 0, "path": "金道"}
	EntityData.player_character["equipment"] = {"护体": "粗布衣", "持器": "铁剑"}
	EntityData.player_character["gu_beasts"] = {"玄金蛊": {"count": 1, "satiety": 80.0, "realm": 1, "starve": 0, "slot": "hand"}}
	var base_bp: float = CultivationSystem.battle_power({"realm": 1, "stage": 0, "path": "金道"})
	var cb: Dictionary = InventorySystem.combat_bonus()
	_check(int(cb.get("atk", 0)) == 8, "铁剑攻+5 + 手上金道一转蛊攻+3 = 8")
	_check(int(cb.get("def", 0)) == 3, "粗布衣防+3")
	_check(is_equal_approx(InventorySystem.player_battle_power(), base_bp + 8.0 + 3.0), "总战力=修为+装备+蛊")
	# 肩上蛊加防御
	EntityData.player_character["gu_beasts"]["玄金蛊"] = {"count": 1, "satiety": 80.0, "realm": 1, "starve": 0, "slot": "shoulder"}
	var cb2: Dictionary = InventorySystem.combat_bonus()
	_check(int(cb2.get("def", 0)) == 5, "肩上金道一转蛊防+2 → 3+2=5")
	_check(int(cb2.get("atk", 0)) == 5, "肩上蛊不加工")

	# ── 打坐产真元 / 突破耗真元 ──
	EntityData.player_character["qualification"] = {"tier": "甲", "yuanhai": 8}
	EntityData.player_character["kongqiao"] = {"zhenyuan": 0}
	EntityData.player_character["resources"] = {"元石": 500, "蛊虫": 10, "金砂": 5}
	EntityData.player_character["xp"] = 0
	EntityData.player_character["cultivation"] = {"realm": 1, "stage": 0, "path": "金道"}
	var zy0: int = int(EntityData.player_character["kongqiao"]["zhenyuan"])
	var r_cult: Dictionary = PlayerCultivation.cultivate()
	_check(r_cult.get("ok", false), "打坐成功")
	var zy1: int = int(EntityData.player_character["kongqiao"]["zhenyuan"])
	_check(zy1 == 12, "打坐产真元 +12（4+元海8）")
	_check(zy1 <= InventorySystem.zhenyuan_max(EntityData.player_character["qualification"]), "真元不超上限")
	# 打坐填满真元
	for _i in range(100):
		EntityData.player_character["resources"] = {"元石": 999, "蛊虫": 99, "金砂": 5}
		PlayerCultivation.cultivate()
	_check(int(EntityData.player_character["kongqiao"]["zhenyuan"]) == 400, "真元顶到上限 8×50=400")
	# 突破：真元不足拒绝（需一转巅峰才能尝试突破）
	EntityData.player_character["kongqiao"] = {"zhenyuan": 0}
	EntityData.player_character["xp"] = 99999
	EntityData.player_character["cultivation"] = {"realm": 1, "stage": 3, "path": "金道"}
	var r_break_short: Dictionary = PlayerCultivation.advance()
	_check(not r_break_short.get("ok", true) and r_break_short.get("msg", "").contains("真元"), "真元不足拒绝突破")
	# 真元足够可尝试突破（成功/失败都扣真元）
	EntityData.player_character["kongqiao"] = {"zhenyuan": 200}
	EntityData.player_character["xp"] = 99999
	var r_break: Dictionary = PlayerCultivation.advance()
	_check(r_break.has("ok"), "突破可执行")
	var zy_after: int = int(EntityData.player_character["kongqiao"]["zhenyuan"])
	_check(zy_after < 200, "突破后真元消耗")

	# ── 存档往返 ──
	EntityData.player_character["equipment"] = {"护体": "玄铁重甲", "持器": "玄金剑"}
	EntityData.player_character["kongqiao"] = {"zhenyuan": 123}
	EntityData.player_character["inventory"] = {"items": {"蛊麦": 3, "药材": 1}, "extra_bags": 2}
	var saved: Dictionary = EntityData.to_save_data()
	EntityData.player_character = {}
	EntityData.load_save_data(saved)
	var restored: Dictionary = EntityData.player_character
	_check(String(restored.get("equipment", {}).get("护体", "")) == "玄铁重甲", "存档往返保留装备")
	_check(String(restored.get("equipment", {}).get("持器", "")) == "玄金剑", "存档往返保留玄金剑")
	_check(int(restored.get("kongqiao", {}).get("zhenyuan", 0)) == 123, "存档往返保留真元")
	_check(int(restored.get("inventory", {}).get("extra_bags", 0)) == 2, "存档往返保留额外背包")
	_check(int(restored.get("inventory", {}).get("items", {}).get("蛊麦", 0)) == 3, "存档往返保留物品")
	# 旧档兼容：无 equipment/kongqiao/inventory
	var old_pc: Dictionary = restored.duplicate(true)
	old_pc.erase("equipment")
	old_pc.erase("kongqiao")
	old_pc.erase("inventory")
	EntityData.player_character = {}
	EntityData.load_save_data({"player_character": old_pc, "current_map": "tianbao", "player_character_name": "嬴戟"})
	_check(String(EntityData.player_character.get("equipment", {}).get("护体", "")) == "粗布衣", "旧档缺装备 → 默认粗布衣")
	_check(int(EntityData.player_character.get("kongqiao", {}).get("zhenyuan", -1)) == 0, "旧档缺空窍 → 真元 0")
	_check(EntityData.player_character.get("inventory", {}).has("items"), "旧档缺物品栏 → 空物品栏")

	print("BACKPACKSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
