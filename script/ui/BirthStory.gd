extends Control
## BirthStory.gd - 出生引导（新游戏开场）
## 全黑屏幕 → 选择志向堂口 → 调 AI 生成 1~15 岁人生小传（一次生成 15 段）
## → 黑屏打字机逐字播放，读完一岁闪白转场到下一岁 → 15 岁结束进入天宝城
## 玩家身份（房支/名字/志向）在此按 PlayerIdentity 创建并写入 EntityData。
## 世界观：低转未定道（四五六转才正式确定流派），出生不选流派。

enum Phase { SELECTION, LOADING, AGE, FLASH, DONE }

# ---- 播放节奏（headless 测试可调小）----
var char_interval: float = 0.05     # 每个字的间隔（秒）
var age_hold_time: float = 1.4      # 读完一岁后停顿（秒）
var flash_in_time: float = 0.15     # 白闪渐入
var flash_hold_time: float = 0.35   # 白屏停留
var flash_out_time: float = 0.45    # 白闪渐出
var instant_type: bool = false      # 测试用：立即输出全文

# ---- 状态 ----
var _phase: Phase = Phase.SELECTION
var _segments: Array = []           # [{"age": int, "text": String}, ...] 1~15
var _age_index: int = 0
var _story_text: String = ""
var _type_index: int = 0
var _char_accum: float = 0.0
var _typing: bool = false
var _hold_timer: float = 0.0
var story_finished: bool = false    # 测试用：整段故事播完标志

# ---- UI 节点 ----
var _bg: ColorRect
var _flash: ColorRect
var _selection_box: VBoxContainer
var _gender_box: HBoxContainer
var _aspiration_grid: GridContainer
var _loading_label: Label
var _age_label: Label
var _story_label: Label
var _hint_label: Label
var _skip_all_button: Button

# ---- 开局选择状态 ----
var _gender: String = "男"

const ASPIRATION_ORDER = ["兵堂", "刑堂", "工堂", "学堂", "商堂", "客堂", "农堂", "医堂"]

const TANG_DESC = {
	"兵堂": "兵堂·嬴战家老——执掌家族武力，刀兵弓马",
	"刑堂": "刑堂·嬴武家老——执掌族规律法，铁面无私",
	"工堂": "工堂·嬴器家老——炼蛊锻器，炉火不息",
	"学堂": "学堂·嬴仲家老——启蒙传法，栽培子弟",
	"商堂": "商堂·嬴富家老——打理账目，往来商贾",
	"客堂": "客堂·嬴礼家老——司礼外交，迎来送往",
	"农堂": "农堂·嬴谷家老——耕种催粮，养铁蹄羊",
	"医堂": "医堂·嬴草家老——悬壶济世，医蛊并修",
}

func _ready() -> void:
	_build_ui()
	# 已有玩家身份（读档/已创建）→ 直接进城，不再播出生
	if not EntityData.player_character.is_empty():
		_enter_city()
	else:
		_show_selection()

# ================= UI 搭建 =================
func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0, 1)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 1)
	_flash.modulate.a = 0.0
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)

	# 志向选择
	_selection_box = VBoxContainer.new()
	_selection_box.set_anchors_preset(Control.PRESET_CENTER)
	_selection_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_selection_box.add_theme_constant_override("separation", 18)
	add_child(_selection_box)

	var title = _make_label("你是嬴家的孩子", 44, Color(1, 1, 1))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selection_box.add_child(title)

	var sub = _make_label("——先定你的性别，再选择你将投身的堂口，这将决定你的名字与一生——", 18, Color(0.75, 0.75, 0.75))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selection_box.add_child(sub)

	# 性别选择（先选性别 → 再选志向）
	_gender_box = HBoxContainer.new()
	_gender_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_gender_box.add_theme_constant_override("separation", 20)
	for g in PlayerIdentity.GENDERS:
		var gbtn = _make_button(g, "你是%s孩子" % g)
		gbtn.custom_minimum_size = Vector2(180, 64)
		gbtn.pressed.connect(_on_gender_selected.bind(g))
		_gender_box.add_child(gbtn)
	_selection_box.add_child(_gender_box)

	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.visible = false
	for asp in ASPIRATION_ORDER:
		var btn = _make_button(asp, TANG_DESC.get(asp, ""))
		btn.pressed.connect(_on_aspiration_selected.bind(asp))
		grid.add_child(btn)
	_selection_box.add_child(grid)
	_aspiration_grid = grid

	var note = _make_label("名字将由房支字库按所选堂口自动赐名（有名者有命，无字者无根）", 16, Color(0.6, 0.6, 0.6))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selection_box.add_child(note)

	# 加载中
	_loading_label = _make_label("正在为你书写 1~15 岁的人生……", 30, Color(1, 1, 1))
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.set_anchors_preset(Control.PRESET_CENTER)
	_loading_label.visible = false
	add_child(_loading_label)

	var loading_sub = _make_label("首段需调用 AI（DeepSeek）生成，请稍候；未配置 API 时自动使用本地底稿", 16, Color(0.6, 0.6, 0.6))
	loading_sub.name = "LoadingSub"
	loading_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_sub.set_anchors_preset(Control.PRESET_CENTER)
	loading_sub.visible = false
	add_child(loading_sub)

	# 故事播放
	_age_label = _make_label("", 46, Color(1, 1, 1))
	_age_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_age_label.position = Vector2(-300, 90)
	_age_label.size = Vector2(600, 60)
	_age_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_age_label.visible = false
	add_child(_age_label)

	_story_label = _make_label("", 26, Color(1, 1, 1))
	_story_label.set_anchors_preset(Control.PRESET_CENTER)
	_story_label.size = Vector2(1100, 300)
	_story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_label.visible = false
	add_child(_story_label)

	_hint_label = _make_label("点击画面 或 按 空格/回车 继续", 16, Color(0.6, 0.6, 0.6))
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.position = Vector2(-300, -70)
	_hint_label.size = Vector2(600, 30)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.visible = false
	add_child(_hint_label)

	_skip_all_button = Button.new()
	_skip_all_button.text = "跳过全部"
	_skip_all_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_all_button.position = Vector2(-130, -50)
	_skip_all_button.size = Vector2(110, 36)
	_skip_all_button.pressed.connect(_skip_all)
	_skip_all_button.visible = false
	add_child(_skip_all_button)

func _make_label(text: String, font_size: int, color: Color) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.add_theme_constant_override("outline_size", 4)
	return l

func _make_button(text: String, tooltip: String) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.tooltip_text = tooltip
	btn.custom_minimum_size = Vector2(170, 60)
	btn.add_theme_font_size_override("font_size", 24)
	var normal = StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.12, 0.14, 1)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.35, 0.35, 0.4, 1)
	var hover = normal.duplicate()
	hover.bg_color = Color(0.2, 0.2, 0.26, 1)
	hover.border_color = Color(0.75, 0.6, 0.2, 1)
	var pressed = normal.duplicate()
	pressed.bg_color = Color(0.28, 0.28, 0.36, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn

# ================= 阶段流转 =================
func _show_selection() -> void:
	_phase = Phase.SELECTION
	_selection_box.visible = true
	_loading_label.visible = false
	get_node_or_null("LoadingSub").visible = false

# 选择性别 → 亮出志向堂口
func _on_gender_selected(gender: String) -> void:
	if _phase != Phase.SELECTION:
		return
	_gender = gender
	_gender_box.visible = false
	_aspiration_grid.visible = true
	print("[BirthStory] 玩家性别已定：", gender)

func _on_aspiration_selected(aspiration: String) -> void:
	if _phase != Phase.SELECTION:
		return
	# 创建玩家身份（房支/名字/出生点按志向定；性别已选；低转未定道，不选流派）
	var taken: Array = []
	for n in EntityData.fixed_characters:
		taken.append(n)
	for map_id in EntityData.random_npcs:
		for npc in EntityData.random_npcs[map_id]:
			taken.append(npc.get("name", ""))
	EntityData.player_character = PlayerIdentity.create_identity(aspiration, taken, _gender)
	MapRegistry.player_character_name = EntityData.player_character.get("name", "")
	print("[BirthStory] 玩家身份已定：", EntityData.player_character.get("name", ""),
		"（", EntityData.player_character.get("position", ""), "），性别：", _gender, "，志向：", aspiration)

	# 进入加载态
	_selection_box.visible = false
	_phase = Phase.LOADING
	_loading_label.visible = true
	get_node_or_null("LoadingSub").visible = true
	# 生成 1~15 岁故事
	var raw: String = await _request_story()
	_segments = _normalize_segments(_parse_segments(raw))
	print("[BirthStory] 故事段数：", _segments.size())
	_play_story()

# ================= AI 生成 =================
func _build_prompt() -> String:
	var pc = EntityData.player_character
	var name: String = pc.get("name", "嬴生")
	var gender: String = pc.get("gender", "男")
	var aspiration: String = pc.get("aspiration", "学堂")
	var branch: String = pc.get("branch", "二房")
	var branch_text := "二房铁脉（掌兵刑工学四堂，主执行）" if branch == "二房" else "三房衡脉（掌商客农医四堂，主供养）"
	var position: String = pc.get("position", "嬴家子弟")
	return "你是《蛊真人》世界观下的嬴家家族档案执笔人。请为嬴家新收的一名家族子弟书写 1~15 岁的人生小传。\n\n" \
		+ "【身份】\n- 姓名：" + name + "\n- 性别：" + gender + "\n- 房支：" + branch_text + "\n- 志向（即将投身）：" + aspiration + "\n- 完整身份：" + position + "\n\n" \
		+ "【世界观】\n北原白秋原天宝城，嬴家是金道蛊师家族。族长嬴渊四转中阶金道；二房掌兵刑工学四堂（家老嬴战/嬴武/嬴器/嬴仲），三房掌商客农医四堂（家老嬴富/嬴礼/嬴谷/嬴草）。族中子弟按房支字库赐名，有名者有命。低转不定道：蛊师通常在四五六转才正式确定自身流派，六转时身上会烙下道痕，届时必须选定流派。\n\n" \
		+ "【要求】\n" \
		+ "1. 以第一人称（我）口吻，写 1 岁到 15 岁，每年一小段，共 15 段。\n" \
		+ "2. 每段 1~2 句，口语化、有画面感，像长辈给晚辈讲当年的故事。\n" \
		+ "3. 情节贴合房支与志向：出生赐名、幼年开蒙、测蛊虫亲和、家老观其资质、渐生对「" + aspiration + "」的向往、15 岁正式成为" + aspiration + "子弟。\n" \
		+ "4. 只写该子弟自己的经历，不要创造其他有名有姓的族人（可提及嬴渊及各位家老本人）。\n" \
		+ "5. 只输出一个 JSON，不要输出任何其他文字或注释，格式：{\"story\":[{\"age\":1,\"text\":\"...\"},{\"age\":2,\"text\":\"...\"},...]}"

func _request_story() -> String:
	# 测试/无密钥时直接走本地底稿，避免发起无效请求
	if OS.get_environment("BIRTH_STORY_OFFLINE") == "1":
		return ""
	var settings: Dictionary = SettingsManager.get_settings()
	var api_type: String = settings.get("api_type", "Ollama")
	if APIConfig.requires_api_key(api_type) and String(settings.get("api_key", "")).strip_edges() == "":
		print("[BirthStory] 未配置 API 密钥，使用本地底稿")
		return ""
	var api = get_node_or_null("/root/APIManager")
	if api == null:
		return ""
	var req = await api.generate_dialog(_build_prompt())
	if req == null or not is_instance_valid(req):
		return ""
	req.request_timeout = 60
	var res = await req.request_completed
	if res is Array and res.size() >= 4 and res[0] == HTTPRequest.RESULT_SUCCESS:
		var response = JSON.parse_string(res[3].get_string_from_utf8())
		if response is Dictionary:
			return APIConfig.parse_response(api_type, response)
	print("[BirthStory] AI 请求失败，使用本地底稿")
	return ""

# 解析 AI 输出为 段列表（JSON 优先，失败按行兜底，最终归一化为 1~15 满段）
func _parse_segments(raw: String) -> Array:
	var result: Array = []
	if raw != "":
		var text := raw.strip_edges()
		if text.begins_with("```"):
			text = text.trim_prefix("```json").trim_prefix("```")
			var end := text.find("```")
			if end != -1:
				text = text.substr(0, end)
			text = text.strip_edges()
		var data = JSON.parse_string(text)
		if data is Dictionary and data.get("story") is Array:
			for seg in data["story"]:
				if seg is Dictionary:
					result.append({"age": int(seg.get("age", 0)), "text": str(seg.get("text", ""))})
		if result.is_empty():
			# 按行解析："1岁：xxx"
			for line in text.split("\n"):
				var m = RegEx.create_from_string("^\\s*(\\d{1,2})\\s*岁[：:]\\s*(.+)$").search(line.strip_edges())
				if m:
					result.append({"age": int(m.get_string(1)), "text": m.get_string(2).strip_edges()})
	return result

# 归一化：按 1~15 补齐缺失的岁段（AI 缺段时用本地底稿顶）
func _normalize_segments(list: Array) -> Array:
	var by_age := {}
	for seg in list:
		if seg is Dictionary and int(seg.get("age", 0)) >= 1 and int(seg.get("age", 0)) <= 15 and String(seg.get("text", "")).strip_edges() != "":
			by_age[int(seg["age"])] = seg
	var out: Array = []
	for age in range(1, 16):
		if by_age.has(age):
			out.append(by_age[age])
		else:
			out.append({"age": age, "text": _fallback_line(age)})
	return out

# 本地底稿（AI 不可用时兜底，按房支/志向给 15 段）
func _fallback_line(age: int) -> String:
	var pc = EntityData.player_character
	var name: String = pc.get("name", "嬴生") if not pc.is_empty() else "嬴生"
	var aspiration: String = pc.get("aspiration", "学堂") if not pc.is_empty() else "学堂"
	var branch: String = pc.get("branch", "二房") if not pc.is_empty() else "二房"
	var is_er := branch == "二房"
	match age:
		1:
			return "我出生在天宝城嬴家老宅，落地那日，族长嬴渊按房支字库亲自为我赐名「" + name + "」。"
		2:
			return "抓周时，面前摆着金算盘、铁矿石与蛊虫罐——我爬了半天，最后抱住了一枚铁矿石。"
		3:
			return "我被抱到宗祠百岁碑前开蒙认字，懵懵懂懂，只知道'有名者有命'这五个字烫得我手心发痒。"
		4:
			return "三房的叔伯们笑我性子像" + ("铁" if is_er else "泥") + "，说我长大了准是个" + ("能干活的好手" if is_er else "会过日子的主儿") + "。"
		5:
			return "第一次进" + aspiration + "的院子，我扒着门框看了半天，被" + ("家老" if is_er else "家老") + "揪着领子拎了出去。"
		6:
			return "这一年测蛊虫亲和，蛊虫在我掌心打了个转便不肯走——族里说我与蛊道有缘，是可造之材。低转不定道，流派来日再定。"
		7:
			return "我开始跟着族学念书，晨起抄《玄金诀》总纲，夜里抱着写得歪歪扭扭的字帖睡过去。"
		8:
			return "我和几个同龄子弟在演武场追跑打闹，摔破了膝盖也不敢哭，怕丢了" + ("铁脉" if is_er else "衡脉") + "的脸面。"
		9:
			return "家老们渐渐记住了我的名字，每次路过" + aspiration + "，都要多看我两眼，说'这孩子有股韧劲'。"
		10:
			return "这一年族学教算账与蛊术入门，我样样都想学，夜里偷偷多练一个时辰，被巡夜的堂叔撞见。"
		11:
			return "我在" + aspiration + "门外听了整整一个夏天的墙角，回家跟爹娘说：'我将来要进" + aspiration + "。'"
		12:
			return "娘笑着替我缝了件新衣裳，说进堂那天要穿得体面些——衣裳的线脚我数了三遍。"
		13:
			return "我开始跟着" + aspiration + "的师长打下手，端茶研墨，腿脚麻利，得了不少夸奖。"
		14:
			return "这一年我偷偷学着" + aspiration + "的本事，心里把十五岁进堂的日子一天天数着。"
		15:
			return "十五岁，我正式入了" + aspiration + "，拜过家老，领了" + ("铁脉" if is_er else "衡脉") + "的腰牌。从今往后，我嬴家子弟" + name + "，有名有命。"
	return "这是我" + str(age) + "岁那年，天宝城的雪落得又轻又密。"

# ================= 故事播放 =================
func _play_story() -> void:
	_age_index = 0
	_age_label.visible = true
	_story_label.visible = true
	_hint_label.visible = true
	_skip_all_button.visible = true
	_loading_label.visible = false
	get_node_or_null("LoadingSub").visible = false
	_start_age()

func _start_age() -> void:
	_phase = Phase.AGE
	var seg: Dictionary = _segments[_age_index]
	_age_label.text = "第 %d 岁" % int(seg.get("age", _age_index + 1))
	_story_text = String(seg.get("text", ""))
	_story_label.text = ""
	_type_index = 0
	_char_accum = 0.0
	_typing = true
	_hold_timer = 0.0

func _process(_delta: float) -> void:
	if _phase != Phase.AGE:
		return
	if _typing:
		_char_accum += _delta
		var safety := 0
		while _char_accum >= char_interval and _type_index < _story_text.length() and safety < 4096:
			_char_accum -= char_interval
			_type_index += 1
			safety += 1
		if instant_type:
			_type_index = _story_text.length()
		_story_label.text = _story_text.substr(0, _type_index)
		if _type_index >= _story_text.length():
			_typing = false
			_hold_timer = age_hold_time
	else:
		if _hold_timer > 0.0:
			_hold_timer -= _delta
			if _hold_timer <= 0.0:
				_transition_next()

# 读完一岁：白闪 → 下一岁 / 结束
func _transition_next() -> void:
	if _age_index + 1 >= _segments.size():
		_finish_story()
	else:
		_age_index += 1
		_do_flash(func(): _start_age())

func _finish_story() -> void:
	# 15 岁读完：拉长一点白闪再进城
	_do_flash(func(): _enter_city())

func _do_flash(after: Callable) -> void:
	_phase = Phase.FLASH
	_flash.visible = true
	_flash.modulate.a = 0.0
	var tween = create_tween()
	tween.tween_property(_flash, "modulate:a", 1.0, flash_in_time)
	tween.tween_interval(flash_hold_time)
	tween.tween_property(_flash, "modulate:a", 0.0, flash_out_time)
	await tween.finished
	_flash.visible = false
	if _phase == Phase.FLASH:
		after.call()

func _enter_city() -> void:
	story_finished = true
	MapRegistry.player_character_name = EntityData.player_character.get("name", "")
	# BIRTH_STORY_OFFLINE=1 为 headless 测试模式：不切换场景，便于断言
	if OS.get_environment("BIRTH_STORY_OFFLINE") == "1":
		return
	# 出生引导结束：服务器已就绪，直接进入天宝城；
	# 新出生的家族子弟先经「希望蛊园」抽资质再进城。
	var has_qualification: bool = not EntityData.player_character.get("qualification", {}).is_empty()
	if has_qualification:
		get_tree().change_scene_to_file("res://scene/maps/TianbaoCity.tscn")
	else:
		get_tree().change_scene_to_file("res://scene/qualification/HopeGarden.tscn")

func _skip_all() -> void:
	if _phase == Phase.AGE or _phase == Phase.FLASH:
		_skip_all_button.disabled = true
		_finish_story()

# 点击画面 / 空格 / 回车：打字中 → 立即读完；读完 → 立即进入下一岁
func _unhandled_input(event: InputEvent) -> void:
	if _phase != Phase.AGE:
		return
	var advance := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	elif event is InputEventKey and event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
		advance = true
	if not advance:
		return
	if _typing:
		_typing = false
		_type_index = _story_text.length()
		_story_label.text = _story_text
		_hold_timer = 0.2
	else:
		_hold_timer = 0.0
