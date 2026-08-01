extends Node
## AudioSmoke.gd - 程序合成音效与 BGM 冒烟测试
## 覆盖：① AudioManager Autoload + 双播放器 ② 8 种 SFX 合成缓存（PCM 非空）
##       ③ BGM 循环流（LOOP_FORWARD + 循环区间 + 播放中） ④ 任意 Button 自动接点击音
##       ⑤ 玩法钩子：蛊市交易(coin) / 主线达成(levelup) / 事件通报(alert)
## 运行：godot --headless res://script/test/AudioSmoke.tscn

var _fail := 0

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var am = get_node_or_null("/root/AudioManager")
	_check(am != null, "AudioManager Autoload 已注册")
	if am == null:
		print("AUDIOSMOKE FAIL (无 AudioManager)")
		get_tree().quit(1)
		return
	_check(am.get_node_or_null("SfxPlayer") != null, "SFX 播放器存在")
	_check(am.get_node_or_null("BgmPlayer") != null, "BGM 播放器存在")

	# ── ② 8 种 SFX 合成 ──
	var names := ["click", "meditate", "hit", "swing", "kill", "coin", "levelup", "alert"]
	for nm in names:
		am.play_sfx(nm)
		var stream: AudioStreamWAV = am._cache.get(nm)
		_check(stream != null and stream.data.size() > 100, "合成音效 %s（%d 字节）" % [nm, stream.data.size() if stream else 0])

	# ── ③ BGM 循环流 ──
	var bgm: AudioStreamWAV = am._bgm_player.stream
	_check(bgm != null and bgm.data.size() > 1000, "BGM 已合成（%d 字节）" % (bgm.data.size() if bgm else 0))
	_check(bgm != null and bgm.loop_mode == AudioStreamWAV.LOOP_FORWARD, "BGM 循环播放（LOOP_FORWARD）")
	_check(bgm != null and bgm.loop_end > 0, "BGM 循环区间有效")
	_check(am._bgm_player.playing, "BGM 播放中")

	# ── ④ 任意 Button 自动点击音 ──
	var btn := Button.new()
	add_child(btn)
	await get_tree().process_frame
	btn.pressed.emit()
	_check(am._sfx_player.stream == am._cache.get("click"), "Button 自动接点击音")

	# ── ⑤ 玩法钩子 ──
	# 蛊市交易 → coin
	var gm = get_node_or_null("/root/GuMarket")
	if gm and gm.has_method("buy"):
		gm.buy("gu", 1)
		_check(am._sfx_player.stream == am._cache.get("coin"), "蛊市买入播放 coin")
	# 主线达成 → levelup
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
		"event_state": {}, "quest_state": {"completed": [], "index": 0},
	}
	var qs = get_node_or_null("/root/QuestSystem")
	if qs:
		qs.notify("enter_school_room")
		# 主线达成内部：levelup 先播，随后 post_event 的 alert 再播（用播放日志验证）
		_check("levelup" in am._played_log, "主线达成播放 levelup")
		_check("alert" in am._played_log, "主线达成通报播放 alert")
	# 事件通报 → alert
	var es = get_node_or_null("/root/EventSystem")
	if es:
		es.post_event("测试通报", "这是一条测试通报", "warn")
		_check(am._sfx_player.stream == am._cache.get("alert"), "事件通报播放 alert")

	print("AUDIOSMOKE %s (%dms)" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
