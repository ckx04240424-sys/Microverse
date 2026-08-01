extends RefCounted
class_name PlaceFeatureSystem
## PlaceFeatureSystem.gd - 天宝城场所功能系统（静态库）
## 让每一个地图、每一个地方都有功能、有作用：
## 玩家进入某房间（RoomManager 判定）→ HUD 显示该场所的功能按钮 → 点击执行。
## 统一执行器：扣资源（cost）→ 发奖励（元石/修为经验/真元/回血）→ 每日限次记录。
## 特殊联动：ledger（姻缘簿面板）/ wed（拜堂完婚）/ market（蛊市面板）由 TianbaoCity 界面分发。

# 每日限次记录：玩家实体 place_daily = {功能id: "YYYY-MM-DD"}
const DAILY_FIELD := "place_daily"

# 场所功能表（场所名 -> 功能列表；name 显示在按钮，desc 是悬浮说明）
# 通用功能带 cost/reward；特殊功能带 special 标记，由 execute 内部分发
const FEATURES = {
	"刑堂": [
		{"id": "duty",  "name": "领差役", "desc": "每日领一桩差役，办结得元石与经验", "daily": true, "reward": {"元石": 25, "xp": 30}},
	],
	"学堂": [
		{"id": "study", "name": "温书", "desc": "花 10 元石请先生指点，得修为经验", "cost": {"元石": 10}, "reward": {"xp": 40}},
	],
	"工堂": [
		{"id": "alchemy", "name": "炼蛊", "desc": "在炼炉前炼蛊（打开炼蛊面板）", "special": true},
	],
	"商堂": [
		{"id": "market", "name": "对账", "desc": "查看蛊市行情（打开蛊市交易面板）", "special": true},
	],
	"客堂": [
		{"id": "gift",  "name": "送礼", "desc": "花 15 元石给族中长辈送礼，消解戒心", "special": true},
	],
	"膳堂": [
		{"id": "meal",  "name": "用膳", "desc": "花 5 元石饱餐一顿，恢复些许精神", "cost": {"元石": 5}, "reward": {"zhenyuan": 5}},
	],
	"医庐": [
		{"id": "heal",  "name": "疗伤", "desc": "花 10 元石请嬴草家老诊治，伤势尽愈", "special": true},
	],
	"演武场": [
		{"id": "drill", "name": "演武", "desc": "花 10 元石请兵堂子弟陪练，得经验", "cost": {"元石": 10}, "reward": {"xp": 50}},
	],
	"宗祠": [
		{"id": "incense", "name": "敬香", "desc": "花 5 元石上香祈福，心神安定、真元微涨", "cost": {"元石": 5}, "reward": {"zhenyuan": 3, "xp": 5}},
	],
	"内议堂": [
		{"id": "council", "name": "旁听议事", "desc": "每日一次，旁听族议，长见识得经验", "daily": true, "reward": {"xp": 25}},
	],
	"族长府邸": [
		{"id": "audience", "name": "拜见族长", "desc": "每日一次，族长见你勤勉，赏元石", "daily": true, "reward": {"元石": 30, "xp": 10}},
	],
	"坊市": [
		{"id": "market", "name": "逛蛊市", "desc": "坊市即蛊市，查看行情买卖蛊材", "special": true},
	],
	"西南民宅": [
		{"id": "visit", "name": "探访民居", "desc": "每日一次，入户拜访或有所获", "daily": true, "special": true},
	],
	"东南民宅": [
		{"id": "visit", "name": "探访民居", "desc": "每日一次，入户拜访或有所获", "daily": true, "special": true},
	],
	# ==================== 北原官道 ====================
	"驿站": [
		{"id": "rest", "name": "打尖歇脚", "desc": "在驿站歇一宿，伤势体力尽复（每日一次）", "daily": true, "special": true},
		{"id": "buy_provision", "name": "买干粮", "desc": "花 5 元石买 2 份蛊麦干粮", "cost": {"元石": 5}, "reward": {"items": {"蛊麦": 2}}, "msg": "掌柜给你打包了两份干粮"},
		{"id": "tea", "name": "喝茶", "desc": "花 3 元石喝碗热茶，精神微振", "cost": {"元石": 3}, "reward": {"zhenyuan": 3}, "msg": "一碗热茶下肚"},
	],
	"茶棚": [
		{"id": "tea", "name": "喝茶", "desc": "花 3 元石喝碗热茶，精神微振", "cost": {"元石": 3}, "reward": {"zhenyuan": 3}, "msg": "一碗热茶下肚"},
	],
	"界碑": [
		{"id": "stele", "name": "阅碑", "desc": "读北原界碑碑文，知白秋原旧事", "special": true},
	],
	# ==================== 黑铁山矿脉 ====================
	"管事棚": [
		{"id": "get_tool", "name": "领矿具", "desc": "每日领一套矿具，得铁矿石 1", "daily": true, "reward": {"铁矿石": 1}, "msg": "监工递给你一套镐头箩筐"},
		{"id": "sell_ore", "name": "交矿", "desc": "交 2 块铁矿石换 30 元石", "cost": {"铁矿石": 2}, "reward": {"元石": 30}, "msg": "监工过了秤，按斤两付了元石"},
	],
	"矿区": [
		{"id": "prospect", "name": "矿脉探查", "desc": "每日一次，深入巷道碰碰运气", "daily": true, "special": true},
	],
	# ==================== 黑铁山梯田 ====================
	"田舍": [
		{"id": "harvest", "name": "帮农收谷", "desc": "每日一次，帮农堂收割蛊麦", "daily": true, "reward": {"items": {"蛊麦": 3}, "xp": 15}, "msg": "你帮着割了一垄蛊麦"},
		{"id": "ration", "name": "领口粮", "desc": "每日一次，凭族牌领 2 份口粮", "daily": true, "reward": {"items": {"蛊麦": 2}}, "msg": "田舍账房记了你的名，给了口粮"},
	],
	"田垄": [
		{"id": "ripen", "name": "催熟", "desc": "耗 10 真元催熟一垄蛊麦，得蛊麦 3 与经验", "special": true},
	],
	# ==================== 城内五子图 ====================
	"西市主街": [
		{"id": "market", "name": "逛蛊市", "desc": "西市即蛊市主街，看行情买卖蛊材", "special": true},
	],
	"商堂账房": [
		{"id": "market", "name": "对账", "desc": "在账房挂牌对账，买卖蛊材（打开蛊市面板）", "special": true},
	],
	"宗祠大殿": [
		{"id": "incense", "name": "敬香", "desc": "花 5 元石上香祭祖，心神安定、真元微涨", "cost": {"元石": 5}, "reward": {"zhenyuan": 3, "xp": 5}, "msg": "你在百岁碑前上了一炷香"},
	],
	"蛊虫库": [
		{"id": "heirloom", "name": "请传承蛊", "desc": "每日一次，向守库家老请一只祖传蛊虫", "daily": true, "reward": {"蛊虫": 1}, "msg": "守库家老从库中取出一只传承蛊虫与你"},
	],
	"府邸正厅": [
		{"id": "sword", "name": "参悟黑铁剑", "desc": "花 10 元石献礼，在族长剑前参悟剑意", "cost": {"元石": 10}, "reward": {"xp": 30}, "msg": "你望着那柄未出鞘的黑铁剑，似有所悟"},
	],
	"藏书阁": [
		{"id": "borrow", "name": "借阅功法", "desc": "花 8 元石借阅蛊谱功法，得经验", "cost": {"元石": 8}, "reward": {"xp": 35}, "msg": "你翻开一卷《玄金诀》批注"},
	],
	"左牢区": [
		{"id": "probe", "name": "探监", "desc": "每日一次，向狱卒打听狱中消息", "daily": true, "special": true},
	],
	"右牢区": [
		{"id": "probe", "name": "探监", "desc": "每日一次，向狱卒打听狱中消息", "daily": true, "special": true},
	],
	# ==================== 官道驿站 ====================
	"客栈": [
		{"id": "rest", "name": "打尖歇脚", "desc": "在客栈歇一宿，伤势体力尽复（每日一次）", "daily": true, "special": true},
		{"id": "buy_provision", "name": "买干粮", "desc": "花 5 元石买 2 份蛊麦干粮", "cost": {"元石": 5}, "reward": {"items": {"蛊麦": 2}}, "msg": "掌柜给你打包了两份干粮"},
	],
	"马厩": [
		{"id": "stable", "name": "照料马匹", "desc": "每日一次，帮马倌刷洗骡马，得元石", "daily": true, "reward": {"元石": 12}, "msg": "你帮着刷了两匹骡马，马倌塞给你赏钱"},
	],
	# ==================== 赤金/银星矿洞 ====================
	"赤金矿区": [
		{"id": "pan_gold", "name": "淘赤金砂", "desc": "每日一次，在赤金矿壁淘金砂", "daily": true, "reward": {"金砂": 2}, "msg": "你从矿壁缝里淘出一撮赤金砂"},
	],
	"银星矿区": [
		{"id": "silver", "name": "采银星矿", "desc": "每日一次，采银星矿石换钱", "daily": true, "reward": {"元石": 20}, "msg": "银星矿石在月光下泛着碎光，你换了一笔元石"},
	],
	# ==================== 黑铁山村 ====================
	"村街": [
		{"id": "village_fair", "name": "逛村市", "desc": "花 3 元石在村口集市买口粮", "cost": {"元石": 3}, "reward": {"items": {"蛊麦": 2}}, "msg": "村市老妪匀了你 2 份蛊麦"},
	],
	# ==================== 牧野/猎场/哨所 ====================
	"牧场": [
		{"id": "herd", "name": "放牧", "desc": "每日一次，帮牧人赶铁蹄羊，得蛊麦与经验", "daily": true, "reward": {"items": {"蛊麦": 2}, "xp": 10}, "msg": "你挥着鞭子赶了一天羊"},
	],
	"猎场": [
		{"id": "hunt", "name": "围猎", "desc": "每日一次，随族兵围猎，看运气收获", "daily": true, "special": true},
	],
	"哨所木寨": [
		{"id": "patrol", "name": "巡哨", "desc": "每日一次，上瞭望台替哨卒值岗，得元石与经验", "daily": true, "reward": {"元石": 15, "xp": 10}, "msg": "你在瞭望台上望了一日的北原"},
	],
	# ==================== 赵家堡 / 周家堡 ====================
	"赵家堡": [
		{"id": "recon", "name": "探敌情", "desc": "每日一次，混在商队里探赵家堡动静，得元石与经验", "daily": true, "reward": {"元石": 22, "xp": 12}, "msg": "你听了一耳朵赵家的矿脉买卖"},
	],
	"周家堡": [
		{"id": "visit_zhou", "name": "走访", "desc": "每日一次，与周家散户蛊师闲聊，得元石", "daily": true, "reward": {"元石": 15}, "msg": "周家蛊师请你喝了碗茶，说了些北原闲话"},
	],
	# ==================== 南岭松林 / 白鹿渡口 / 白鹿水寨 / 北原雪岭 ====================
	"松林": [
		{"id": "log", "name": "伐木采药", "desc": "每日一次，入林伐木采药", "daily": true, "reward": {"药材": 1, "元石": 5}, "msg": "你扛回一段松木，顺带采了株药材"},
	],
	"渡口": [
		{"id": "porter", "name": "帮搬货", "desc": "每日一次，在码头帮船夫搬货，得元石", "daily": true, "reward": {"元石": 15}, "msg": "你搬了几趟货，船夫付了工钱"},
	],
	"水寨": [
		{"id": "toll", "name": "交买路钱", "desc": "花 10 元石过湖买路钱，长个记性", "cost": {"元石": 10}, "reward": {"xp": 8}, "msg": "水匪收了钱，还拍着你肩膀说下次常来"},
	],
	"雪岭古道": [
		{"id": "snow_probe", "name": "探雪岭", "desc": "每日一次，在雪岭里碰碰运气", "daily": true, "special": true},
	],
}

# 某场所的功能列表（无则空）
static func features_of(room_name: String) -> Array:
	return FEATURES.get(room_name, [])

# 是否可以执行（每日限次检查）
static func can_use(feature_id: String, cfg: Dictionary) -> Dictionary:
	if not cfg.get("daily", false):
		return {"ok": true}
	var pc: Dictionary = EntityData.player_character
	var daily: Dictionary = pc.get(DAILY_FIELD, {})
	if String(daily.get(feature_id, "")) == _today():
		return {"ok": false, "msg": "今日已办，明日再来"}
	return {"ok": true}

# 执行功能（特殊功能分发 → 通用流程）
static func execute(feature_id: String, cfg: Dictionary) -> Dictionary:
	if EntityData.player_character.is_empty():
		return {"ok": false, "msg": "尚无身份"}
	if cfg.get("special", false):
		match feature_id:
			"gift": return _gift(cfg)
			"heal": return _heal(cfg)
			"visit": return _visit(cfg)
			"rest": return _rest(cfg)
			"stele": return _stele(cfg)
			"prospect": return _prospect(cfg)
			"ripen": return _ripen(cfg)
			"probe": return _probe(cfg)
			"hunt": return _hunt(cfg)
			"snow_probe": return _snow_probe(cfg)
			"market": return {"ok": true, "open": "market", "msg": "蛊市"}
			"alchemy": return {"ok": true, "open": "alchemy", "msg": "炼蛊"}
			"ledger": return {"ok": true, "open": "marriage", "msg": "姻缘簿"}
			"wed": return _wed(cfg)
	return _generic(feature_id, cfg)

# 通用流程：扣费 → 发奖 → 记日
static func _generic(feature_id: String, cfg: Dictionary) -> Dictionary:
	var can := can_use(feature_id, cfg)
	if not can.get("ok", false):
		return can
	var pc: Dictionary = EntityData.player_character
	var cost: Dictionary = cfg.get("cost", {})
	if cost.size() > 0 and not CultivationSystem.has_resources(pc.get("resources", {}), cost):
		return {"ok": false, "msg": _cost_text(cost) + "，囊中羞涩"}
	if cost.size() > 0:
		pc["resources"] = CultivationSystem.deduct_resources(pc.get("resources", {}), cost)
	var msg: String = _apply_reward(cfg.get("reward", {}), cfg.get("msg", ""))
	if cfg.get("daily", false):
		_mark_daily(feature_id)
	return {"ok": true, "msg": msg, "reward": cfg.get("reward", {})}

# 客堂送礼：花 15 元石，随机一位家老对玩家的戒心（威胁值）稍减
static func _gift(cfg: Dictionary) -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	if not CultivationSystem.has_resources(pc.get("resources", {}), {"元石": 15}):
		return {"ok": false, "msg": "需元石 15，囊中羞涩"}
	pc["resources"] = CultivationSystem.deduct_resources(pc.get("resources", {}), {"元石": 15})
	var elders: Array = EntityData.fixed_characters.keys()
	if elders.is_empty():
		return {"ok": true, "msg": "你备了薄礼，却不知送给谁，只好留着自己用"}
	var elder: String = String(elders[randi() % elders.size()])
	var pname: String = String(pc.get("name", ""))
	if pname != "":
		ThreatSystem.reduce(elder, pname, 5)
	return {"ok": true, "msg": "你给%s家老送了一份薄礼，礼多人不怪，戒心稍减" % elder}

# 医庐疗伤：花 10 元石，血回满（战斗后实用）
static func _heal(cfg: Dictionary) -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	if not CultivationSystem.has_resources(pc.get("resources", {}), {"元石": 10}):
		return {"ok": false, "msg": "需元石 10，囊中羞涩"}
	pc["resources"] = CultivationSystem.deduct_resources(pc.get("resources", {}), {"元石": 10})
	var pname: String = String(pc.get("name", ""))
	if pname != "" and CombatDirector:
		CombatDirector._hp[pname] = CombatDirector.max_hp_of(pname)
	return {"ok": true, "msg": "嬴草家老以续脉蛊为你诊治，伤势尽愈，气血回满"}

# 探访民居：每日一次，随机收获
static func _visit(cfg: Dictionary) -> Dictionary:
	var can := can_use("visit", cfg)
	if not can.get("ok", false):
		return can
	var roll := randi_range(1, 5)
	var pc: Dictionary = EntityData.player_character
	match roll:
		1:
			var g := randi_range(5, 25)
			var res: Dictionary = pc.get("resources", {})
			res["元石"] = int(res.get("元石", 0)) + g
			pc["resources"] = res
			_mark_daily("visit")
			return {"ok": true, "msg": "民宅老妪感激你平日的照拂，塞给你 %d 块元石" % g}
		2:
			pc["xp"] = int(pc.get("xp", 0)) + 20
			_mark_daily("visit")
			return {"ok": true, "msg": "你与民宅匠人闲谈半日，听他讲矿脉旧事，经验 +20"}
		3:
			var kq: Dictionary = pc.get("kongqiao", {})
			var max_zy: int = InventorySystem.zhenyuan_max(pc.get("qualification", {}))
			kq["zhenyuan"] = clamp(int(kq.get("zhenyuan", 0)) + 10, 0, max_zy)
			pc["kongqiao"] = kq
			_mark_daily("visit")
			return {"ok": true, "msg": "民宅蛊师指点你行气，真元 +10"}
		4:
			InventorySystem.add_item("蛊麦", 2)
			_mark_daily("visit")
			return {"ok": true, "msg": "主人家客气，匀了你 2 份蛊麦"}
		_:
			_mark_daily("visit")
			return {"ok": true, "msg": "民宅人家都在忙，你问了个好便告辞"}

# 拜堂完婚（证婚所）：走婚姻系统
static func _wed(cfg: Dictionary) -> Dictionary:
	var r: Dictionary = MarriageSystem.wed()
	if r.get("ok", false):
		return {"ok": true, "msg": String(r.get("msg", ""))}
	return r

# 驿站打尖歇脚：每日一次，气血回满
static func _rest(cfg: Dictionary) -> Dictionary:
	var can := can_use("rest", cfg)
	if not can.get("ok", false):
		return can
	_mark_daily("rest")
	var pname: String = String(EntityData.player_character.get("name", ""))
	if pname != "" and CombatDirector:
		CombatDirector._hp[pname] = CombatDirector.max_hp_of(pname)
	return {"ok": true, "msg": "你在驿站歇了一宿，伤疲尽消，气血回满"}

# 北原界碑阅碑：白秋原世界观文本，可反复看
static func _stele(cfg: Dictionary) -> Dictionary:
	return {"ok": true, "msg": "碑文斑驳：白秋原地界碑。北原三镇——天宝城、北原渡、雪驼镇，皆出嬴家治下。当年嬴家先祖以金道蛊术在此开矿立城，至今已历七代。"}

# 矿区矿脉探查：每日一次，随机收获
static func _prospect(cfg: Dictionary) -> Dictionary:
	var can := can_use("prospect", cfg)
	if not can.get("ok", false):
		return can
	_mark_daily("prospect")
	var pc: Dictionary = EntityData.player_character
	var roll := randi_range(1, 4)
	match roll:
		1:
			var res: Dictionary = pc.get("resources", {})
			var n := randi_range(2, 5)
			res["铁矿石"] = int(res.get("铁矿石", 0)) + n
			pc["resources"] = res
			return {"ok": true, "msg": "你撬开一段矿脉，拾得铁矿石 %d 块" % n}
		2:
			var res: Dictionary = pc.get("resources", {})
			res["金砂"] = int(res.get("金砂", 0)) + randi_range(1, 3)
			pc["resources"] = res
			return {"ok": true, "msg": "壁缝里漏出一撮金砂，你小心收进袋中"}
		3:
			var res: Dictionary = pc.get("resources", {})
			res["蛊虫"] = int(res.get("蛊虫", 0)) + 1
			pc["resources"] = res
			return {"ok": true, "msg": "岩缝里蜷着一只野蛊虫，你眼疾手快收好"}
		_:
			return {"ok": true, "msg": "巷深矿稀，你只捡回一筐废石"}

# 田垄催熟：耗 10 真元 → 蛊麦 3 + 经验 15
static func _ripen(cfg: Dictionary) -> Dictionary:
	var pc: Dictionary = EntityData.player_character
	var kq: Dictionary = pc.get("kongqiao", {})
	if int(kq.get("zhenyuan", 0)) < 10:
		return {"ok": false, "msg": "真元不足 10，无法催熟蛊麦"}
	kq["zhenyuan"] = int(kq.get("zhenyuan", 0)) - 10
	pc["kongqiao"] = kq
	InventorySystem.add_item("蛊麦", 3)
	pc["xp"] = int(pc.get("xp", 0)) + 15
	return {"ok": true, "msg": "你以金道真元催熟一垄蛊麦，蛊麦×3，经验+15"}

# 刑堂地牢探监：每日一次，随机收获（消息/元石/经验）
static func _probe(cfg: Dictionary) -> Dictionary:
	var can := can_use("probe", cfg)
	if not can.get("ok", false):
		return can
	_mark_daily("probe")
	var pc: Dictionary = EntityData.player_character
	var roll := randi_range(1, 4)
	match roll:
		1:
			var res: Dictionary = pc.get("resources", {})
			res["元石"] = int(res.get("元石", 0)) + randi_range(5, 15)
			pc["resources"] = res
			return {"ok": true, "msg": "狱卒收了你的好处，透了句赵家商队近日常过境的闲话，元石没白花"}
		2:
			pc["xp"] = int(pc.get("xp", 0)) + 20
			return {"ok": true, "msg": "你听狱中老囚讲了一桩旧年族案，长了见识，经验 +20"}
		3:
			return {"ok": true, "msg": "狱里静悄悄的，只有一个醉囚唱着北原小调，你听了一晌"}
		_:
			return {"ok": true, "msg": "狱卒摆摆手打发你走，你只得讪讪退出来"}

# 猎场围猎：每日一次，随机收获（蛊虫/元石/空手）
static func _hunt(cfg: Dictionary) -> Dictionary:
	var can := can_use("hunt", cfg)
	if not can.get("ok", false):
		return can
	_mark_daily("hunt")
	var pc: Dictionary = EntityData.player_character
	var roll := randi_range(1, 4)
	match roll:
		1:
			var res: Dictionary = pc.get("resources", {})
			res["蛊虫"] = int(res.get("蛊虫", 0)) + 1
			pc["resources"] = res
			return {"ok": true, "msg": "你射中一头野彘，兵堂子弟帮你剥了皮，猎得一只野蛊虫"}
		2:
			var res: Dictionary = pc.get("resources", {})
			res["元石"] = int(res.get("元石", 0)) + randi_range(10, 25)
			pc["resources"] = res
			return {"ok": true, "msg": "围猎得了张好皮子，卖给行商换了一笔元石"}
		3:
			pc["xp"] = int(pc.get("xp", 0)) + 15
			return {"ok": true, "msg": "你跟着族兵拉了一日弓，臂力见长，经验 +15"}
		_:
			return {"ok": true, "msg": "荒草里连只兔子都没惊起来，你空手而归"}

# 雪岭探宝：每日一次，随机收获（药材/元石/传承线索）
static func _snow_probe(cfg: Dictionary) -> Dictionary:
	var can := can_use("snow_probe", cfg)
	if not can.get("ok", false):
		return can
	_mark_daily("snow_probe")
	var pc: Dictionary = EntityData.player_character
	var roll := randi_range(1, 4)
	match roll:
		1:
			var res: Dictionary = pc.get("resources", {})
			res["药材"] = int(res.get("药材", 0)) + 1
			pc["resources"] = res
			return {"ok": true, "msg": "你在雪松根下刨出一株雪参，塞进怀里"}
		2:
			var res: Dictionary = pc.get("resources", {})
			res["元石"] = int(res.get("元石", 0)) + randi_range(15, 35)
			pc["resources"] = res
			return {"ok": true, "msg": "雪地里埋着一只旧储物袋，里面有笔元石"}
		3:
			pc["xp"] = int(pc.get("xp", 0)) + 25
			return {"ok": true, "msg": "你循着雪痕走了一程，似有感悟，经验 +25"}
		_:
			return {"ok": true, "msg": "风雪太大，你只捡了几根冻柴便折返"}

# 发奖励（元石/修为经验/真元/资源/物品），返回实际提示文案
static func _apply_reward(reward: Dictionary, base_msg: String) -> String:
	if reward.is_empty():
		return base_msg
	var pc: Dictionary = EntityData.player_character
	var parts: Array = []
	if reward.has("元石"):
		var g: int = int(reward["元石"])
		var res: Dictionary = pc.get("resources", {})
		res["元石"] = int(res.get("元石", 0)) + g
		pc["resources"] = res
		parts.append("元石%+d" % g)
	if reward.has("xp"):
		var xp: int = int(reward["xp"])
		pc["xp"] = int(pc.get("xp", 0)) + xp
		parts.append("经验%+d" % xp)
	if reward.has("zhenyuan"):
		var zy: int = int(reward["zhenyuan"])
		var kq: Dictionary = pc.get("kongqiao", {})
		var max_zy: int = InventorySystem.zhenyuan_max(pc.get("qualification", {}))
		kq["zhenyuan"] = clamp(int(kq.get("zhenyuan", 0)) + zy, 0, max_zy)
		pc["kongqiao"] = kq
		parts.append("真元%+d" % zy)
	# 资源类奖励（铁矿石/金砂/蛊虫/药材 等，存在 resources 字典）
	for k in ["铁矿石", "金砂", "蛊虫", "药材"]:
		if reward.has(k):
			var n: int = int(reward[k])
			var res: Dictionary = pc.get("resources", {})
			res[k] = int(res.get(k, 0)) + n
			pc["resources"] = res
			parts.append("%s%+d" % [k, n])
	# 物品栏奖励（如蛊麦）
	if reward.has("items"):
		var items: Dictionary = reward["items"]
		for iname in items:
			InventorySystem.add_item(String(iname), int(items[iname]))
			parts.append("%s×%d" % [iname, int(items[iname])])
	if parts.is_empty():
		return base_msg
	return base_msg + "（" + "，".join(parts) + "）"

static func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost:
		parts.append("%s %d" % [k, int(cost[k])])
	return "需" + "、".join(parts)

static func _mark_daily(feature_id: String) -> void:
	var pc: Dictionary = EntityData.player_character
	var daily: Dictionary = pc.get(DAILY_FIELD, {})
	daily[feature_id] = _today()
	pc[DAILY_FIELD] = daily

static func _today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%d-%02d-%02d" % [d.year, d.month, d.day]
