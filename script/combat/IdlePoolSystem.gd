extends RefCounted
class_name IdlePoolSystem
## IdlePoolSystem.gd - 挂机池（静态库）
## 每个人的生命只有一条，但死后可在挂机池（宗祠灵石池）复活；
## 复活会掉落部分资质——资质分两种：
##   - "掉的资质"（因死亡掉落，元海成数下降）→ 挂机池静养可缓缓恢复回出生值；
##   - "本来就没有的资质"（先天缺失，出生值以外的元海）→ 挂机池补不回来。
## 资质字段（存玩家实体的 qualification）：
##   {tier, yuanhai(当前), base(出生成数=天花板), lost(死亡掉落可恢复), deaths(死亡次数)}

# 每次死亡掉落的元海成数
const DEATH_LOSS := 2
# 恢复节奏：pool_tick() 每次恢复的成数（CombatDirector 每 6 秒调一次）
const RECOVER_PER_TICK := 1

# 规范化资质（旧档/缺字段兜底）：保证 base ≥ 当前 yuanhai，lost 只认可差额
static func normalize_qualification(q: Variant) -> Dictionary:
	if not q is Dictionary:
		q = {}
	var y: int = clamp(int(q.get("yuanhai", 0)), 0, 10)
	if y <= 0:
		return q  # 未开窍
	var base: int = clamp(int(q.get("base", y)), y, 10)
	var lost: int = clamp(int(q.get("lost", base - y)), 0, base - y)
	var deaths: int = maxi(0, int(q.get("deaths", 0)))
	return {
		"tier": QualificationSystem.tier_for_yuanhai(y),
		"yuanhai": y,
		"base": base,
		"lost": lost,
		"deaths": deaths,
	}

# 玩家当前资质（快捷取，自动规范化）
static func player_qualification() -> Dictionary:
	if EntityData.player_character.is_empty():
		return {}
	var q: Dictionary = normalize_qualification(EntityData.player_character.get("qualification", {}))
	EntityData.player_character["qualification"] = q
	return q

# 死亡结算：元海掉 DEATH_LOSS 成（最低 1 成），掉落的成数记入 lost（挂机池可恢复）
static func on_player_death() -> Dictionary:
	var q: Dictionary = player_qualification()
	if q.is_empty():
		return {"ok": false, "msg": "尚未开窍，无从掉落"}
	var y: int = int(q["yuanhai"])
	var base: int = int(q["base"])
	var new_y: int = maxi(1, y - DEATH_LOSS)
	q["yuanhai"] = new_y
	q["lost"] = base - new_y
	q["tier"] = QualificationSystem.tier_for_yuanhai(new_y)
	q["deaths"] = int(q.get("deaths", 0)) + 1
	EntityData.player_character["qualification"] = q
	return {"ok": true, "msg": "魂归挂机池，元海由%d成跌至%d成（%s），可静养恢复" % [y, new_y, q["tier"]], "lost": q["lost"]}

# 挂机池恢复：静养一息，恢复 1 成死亡掉落的资质（不超过出生值）。
# 返回变化描述字符串（无变化返回空串）。
static func pool_tick() -> String:
	var q: Dictionary = player_qualification()
	if q.is_empty():
		return ""
	if int(q.get("lost", 0)) <= 0:
		return ""
	var y: int = int(q["yuanhai"])
	q["yuanhai"] = y + RECOVER_PER_TICK
	q["lost"] = int(q["lost"]) - RECOVER_PER_TICK
	q["tier"] = QualificationSystem.tier_for_yuanhai(int(q["yuanhai"]))
	EntityData.player_character["qualification"] = q
	return "挂机池静养，元海恢复至%d成（%s），还需%d成复原" % [
		int(q["yuanhai"]), q["tier"], maxi(0, int(q.get("lost", 0)))]

# 是否仍在恢复（还有掉落资质未复原）
static func still_recovering() -> bool:
	var q: Dictionary = EntityData.player_character.get("qualification", {})
	return int(q.get("lost", 0)) > 0

# 挂机池说明（UI 用）
static func describe_pool() -> String:
	var q: Dictionary = player_qualification()
	if q.is_empty():
		return "尚未开窍，无缘入池"
	var y: int = int(q["yuanhai"])
	var base: int = int(q["base"])
	var lost: int = int(q["lost"])
	var deaths: int = int(q.get("deaths", 0))
	var s := "资质：%s（元海%d成）\n" % [q["tier"], y]
	s += "出生元海：%d成（此为上限，先天缺失不可恢复）\n" % base
	if lost > 0:
		s += "死亡掉落：%d成（挂机静养可恢复）\n" % lost
	else:
		s += "死亡掉落：无\n"
	s += "死亡次数：%d\n" % deaths
	s += "每个人的命只有一条，入池静养可缓缓复原因死亡而掉的资质。"
	return s
