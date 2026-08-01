extends Node
## LegacySystem.gd - 隐藏传承系统（Autoload）
## 四张地图各布一处隐藏传承点，均有历史渊源：传承者修为/身份/死亡缘由/距今年份/所留之物。
## 历史渊源由游戏内置 AI 生成（DeepSeek 在线；无密钥/离线走本地底稿，随机变体），非固定文案。
## 传承以高级为主（三转/四转蛊），有修为门槛；未达标可先发现记下，达标后再来领取。
## 状态：EntityData.player_character.legacies = {id: {"state": 0未发现/1已探究/2已领取, "story": 缓存}}

const LEGACIES = {
	"ancestor_vault": {
		"name": "宗祠·祖传蛊虫库夹层",
		"map": "tianbao",
		"cell": Vector2i(51, 30),
		"min_realm": 3,
		"hermit_realm": "三转",
		"reward_desc": "玄铁印蛊（三转·金道·镇封）",
		"reward": {"gu": {"玄铁印蛊": 1}},
		"map_desc": "天宝城宗祠百岁碑后的夹层暗室，立族初年所砌，蛛网积尘",
	},
	"mine_hermit": {
		"name": "矿脉·矿洞最深处",
		"map": "mine",
		"cell": Vector2i(7, 15),
		"min_realm": 3,
		"hermit_realm": "五转",
		"reward_desc": "不灭铁蛊（四转·金道·保命）",
		"reward": {"gu": {"不灭铁蛊": 1}},
		"map_desc": "黑铁山矿脉最深处，凿痕尽处有一方石室，入口被塌方掩了大半",
	},
	"terrace_cellar": {
		"name": "梯田·废弃石窖",
		"map": "terrace",
		"cell": Vector2i(13, 10),
		"min_realm": 2,
		"hermit_realm": "二转",
		"reward_desc": "固元蛊（三转·木道·护脉）",
		"reward": {"gu": {"固元蛊": 1}},
		"map_desc": "黑铁山梯田畔的废弃石窖，农堂故人储存种粮的老窖，窖门半塌",
	},
	"road_battlefield": {
		"name": "官道·古战场乱葬岗",
		"map": "north_road",
		"cell": Vector2i(20, 3),
		"min_realm": 3,
		"hermit_realm": "三转",
		"reward_desc": "剑胎蛊（三转·剑道·孕剑）",
		"reward": {"gu": {"剑胎蛊": 1}},
		"map_desc": "北原官道旁的古战场乱葬岗，枯骨半埋，野草没膝",
	},
}

# 某格是否有传承点（当前地图），返回传承 id；无则 ""
func get_legacy_at(cell: Vector2i) -> String:
	for id in LEGACIES:
		var l: Dictionary = LEGACIES[id]
		if l.get("map", "") == MapRegistry.current_map_id and l.get("cell", Vector2i.ZERO) == cell:
			return id
	return ""

func _get_states() -> Dictionary:
	return EntityData.player_character.get("legacies", {})

func _save_states(states: Dictionary) -> void:
	EntityData.player_character["legacies"] = states

func state(id: String) -> int:
	return int(_get_states().get(id, {}).get("state", 0))

## 探究传承：同步返回可展示内容（标题/故事/奖励/门槛）；AI 历史渊源异步刷新缓存
func explore(id: String) -> Dictionary:
	var l: Dictionary = LEGACIES.get(id, {})
	if l.is_empty():
		return {"ok": false, "msg": "此处并无传承"}
	var states: Dictionary = _get_states()
	var entry: Dictionary = states.get(id, {})
	var story: String = entry.get("story", "")
	if story.is_empty():
		story = _fallback_story(id)
		_request_ai_story(id)
	# 已领取：返回故事与状态，不重复发奖
	if int(entry.get("state", 0)) >= 2:
		entry["story"] = story
		states[id] = entry
		_save_states(states)
		return {
			"ok": true, "id": id, "name": l.get("name", ""), "story": story,
			"reward": l.get("reward_desc", ""), "can_claim": true, "claimed": true, "already": true,
		}
	# 修为门槛判定
	var pc: Dictionary = EntityData.player_character
	var realm: int = int(pc.get("cultivation", {}).get("realm", 0))
	var min_realm: int = int(l.get("min_realm", 3))
	var can_claim: bool = realm >= min_realm
	if can_claim:
		var grant: Dictionary = _grant_reward(id)
		entry["state"] = 2
		entry["story"] = story
		states[id] = entry
		_save_states(states)
		return {
			"ok": true, "id": id, "name": l.get("name", ""), "story": story,
			"reward": l.get("reward_desc", ""), "granted": grant, "can_claim": true, "claimed": true,
		}
	# 未达标：记下位置与所需修为
	entry["state"] = max(int(entry.get("state", 0)), 1)
	entry["story"] = story
	states[id] = entry
	_save_states(states)
	return {
		"ok": true, "id": id, "name": l.get("name", ""), "story": story,
		"reward": l.get("reward_desc", ""), "can_claim": false, "claimed": false,
		"need_realm": min_realm, "player_realm": realm,
	}

# 领取奖励（修为达标时）：把传承蛊虫加入背包
func _grant_reward(id: String) -> Dictionary:
	var l: Dictionary = LEGACIES.get(id, {})
	var reward: Dictionary = l.get("reward", {})
	var beasts: Dictionary = EntityData.player_character.get("gu_beasts", {})
	var gained := []
	for gu_name in reward.get("gu", {}):
		var count: int = int(reward["gu"][gu_name])
		if beasts.has(gu_name):
			beasts[gu_name]["count"] = int(beasts[gu_name].get("count", 0)) + count
		else:
			beasts[gu_name] = {"count": count, "satiety": GuHunger.INIT_SATIETY, "realm": GuCatalog.realm(gu_name), "starve": 0}
		gained.append(gu_name)
	EntityData.player_character["gu_beasts"] = beasts
	return {"gu": gained}

# ── 内置 AI 生成历史渊源（在线） ──
func _request_ai_story(id: String) -> void:
	var l: Dictionary = LEGACIES.get(id, {})
	if l.is_empty():
		return
	var api = get_node_or_null("/root/APIManager")
	if api == null or not api.has_method("generate_dialog"):
		return
	var prompt := (
		"你是《嬴惑守心》游戏内置的历史故事生成器，为玩家刚发现的隐藏传承编一段有历史渊源的故事。\n"
		+ "世界观：北原·白秋原·天宝城，金道蛊师家族嬴家，立族317年，天宝历335年为今。蛊师转数一至九转，四转以上为一方高手，五转为供奉。\n"
		+ "传承点：%s（%s）\n" % [l.get("name", ""), l.get("map_desc", "")]
		+ "传承者修为：%s蛊师\n" % l.get("hermit_realm", "三转")
		+ "所留之物：%s\n" % l.get("reward_desc", "")
		+ "要求：1) 为传承者起名、设定身份（须贴北原/嬴家/白秋原背景）与死亡或离开缘由；2) 给出距今年份（天宝历X年，须合理；"
		+ "立族前或立族后皆可，不得早于天宝历前80年）；3) 说明传承为何留存至今未被取走；4) 200-300字，古风叙事。\n"
		+ "只输出故事正文，不要标题，不要JSON。"
	)
	var req: HTTPRequest = await api.generate_dialog(prompt, "")
	if req == null:
		return
	req.request_completed.connect(func(result, response_code, headers, body):
		var text := _parse_response(body)
		if text.is_empty():
			return
		var states: Dictionary = _get_states()
		var entry: Dictionary = states.get(id, {})
		entry["story"] = text
		states[id] = entry
		_save_states(states)
		print("[LegacySystem] 传承故事已由 AI 生成：%s" % l.get("name", ""))
	)

func _parse_response(body: PackedByteArray) -> String:
	if body.is_empty():
		return ""
	var json = JSON.new()
	if json.parse(body.get_string_from_utf8()) == OK and json.data is Dictionary:
		var data: Dictionary = json.data
		if data.has("response") and data["response"] is Dictionary and data["response"].has("content"):
			return str(data["response"]["content"]).strip_edges()
		if data.has("choices") and data["choices"] is Array and data["choices"].size() > 0:
			var first: Dictionary = data["choices"][0]
			if first.has("message") and first["message"].has("content"):
				return str(first["message"]["content"]).strip_edges()
	return body.get_string_from_utf8().strip_edges()

# ── 本地底稿（离线/无密钥兜底）：每处 2 套变体 + 随机年份，保证不固定 ──
func _fallback_story(id: String) -> String:
	var year := randi_range(190, 320)
	var base := _fallback_entries(id)
	if base.is_empty():
		return "残碑字迹漫漶，唯余一段模糊的往事。"
	return base[randi() % base.size()] % year

func _fallback_entries(id: String) -> Array:
	match id:
		"ancestor_vault":
			return [
				"天宝历%d年，立族第四代家主嬴宗武病危，将毕生积蓄的一只玄铁印蛊封入宗祠夹层，留书：'印镇族运，非三转以上不得启。'此后夹层被族谱柜挡住，三百余年无人察觉。",
				"约在天宝历%d年，工堂某代家老私自炼出一只玄铁印蛊，自觉僭越族印之权，遂藏入宗祠夹层并自毁炼蛊手记，此事随其暴毙成了族中悬案。",
			]
		"mine_hermit":
			return [
				"天宝历%d年，一位五转矿修散人路经黑铁山，见矿脉灵秀便入洞潜修。他一生痴铁，临终以自身铁躯炼成'不灭铁蛊'，封于石室，留字'铁心不死，后来者得之'。矿难年年有，这方石室却被塌方护了三百年。",
				"约在天宝历%d年，矿中塌方埋了一名五转矿工——他本是得罪仇家避祸而来的散修。临死前他将保命的不灭铁蛊埋进最深处的石壁，未及留下半句遗言，只以指力刻了个'铁'字。",
			]
		"terrace_cellar":
			return [
				"天宝历%d年，农堂一位老农在梯田边建了这口石窖存种粮。他暗中养着突破用的固元蛊，本待冲击三转时服用，却在灾年赈粮时耗尽心力，油尽灯枯。固元蛊随种粮一起封在了窖底。",
				"约在天宝历%d年，梯田畔的废窖曾住过一位犯事被逐的嬴家旁支。他偷藏了医堂的一只固元蛊想换钱赎罪，未及出手便病逝窖中，蛊虫与半袋陈谷同眠至今。",
			]
		"road_battlefield":
			return [
				"天宝历%d年，北原官道遭流寇劫掠，一名重伤的三转剑修死战不退，血染道旁。他随身的一只剑胎蛊随尸骨埋入乱葬岗，蛊虫以剑意续命，静待有缘人引剑气叩门。",
				"约在天宝历%d年，一位从白秋原深处逃婚的剑道女修殁于官道。她将剑胎蛊藏进断剑剑鞘，埋于乱葬岗，曾言'剑心不折者可得'。",
			]
	return []
