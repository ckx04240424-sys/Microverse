extends Control
## MainMenu.gd - 服务器大厅（出生引导之后）
## 必须通过服务器进入游戏：
##   - 生成服务器（房主）：第 1 个服务器免费，生成 6 位服务器 ID，局域网自动发现
##   - 加入服务器：输入服务器 ID（局域网内自动定位）或 IP:端口
## 联机：房主即服务器（P2P），房主权威。房主端完整世界本地跑；客户端只显示房主广播的世界。

var _status_label: Label
var _server_name_edit: LineEdit
var _port_edit: LineEdit
var _join_edit: LineEdit
var _discover_list: ItemList
var _refresh_btn: Button

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	var bg = ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var bg_tex := _load_menu_bg()
	if bg_tex:
		var bg_rect = TextureRect.new()
		bg_rect.texture = bg_tex
		bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg_rect)

	var scroll = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var root = VBoxContainer.new()
	root.custom_minimum_size = Vector2(460, 0)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 12)
	scroll.add_child(root)
	root.add_child(_make_vspace(40))

	var title = Label.new()
	title.text = "嬴惑守心"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	title.add_theme_constant_override("outline_size", 4)
	root.add_child(title)

	var en_title = Label.new()
	en_title.text = "Mars Stationed at Antares"
	en_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	en_title.add_theme_font_size_override("font_size", 18)
	en_title.add_theme_color_override("font_color", Color(0.75, 0.7, 0.55))
	root.add_child(en_title)

	var acc_label = Label.new()
	acc_label.text = "账号：%s" % AccountManager.display_name()
	acc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	acc_label.add_theme_font_size_override("font_size", 16)
	acc_label.add_theme_color_override("font_color", Color(0.6, 0.6, 0.7))
	root.add_child(acc_label)

	var pc = EntityData.player_character
	if not pc.is_empty():
		var id_label = Label.new()
		id_label.text = "%s　·　%s" % [pc.get("name", ""), pc.get("position", "嬴家子弟")]
		id_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		id_label.add_theme_font_size_override("font_size", 20)
		id_label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
		root.add_child(id_label)

	root.add_child(_make_vspace(10))

	# ---- 生成服务器（第 1 个免费） ----
	var host_title = _make_caption("── 生成服务器（第 1 个免费，内测每台机器限 1 个）──")
	host_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(host_title)

	var name_row = HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 8)
	root.add_child(name_row)
	name_row.add_child(_make_caption("服务器名"))
	_server_name_edit = LineEdit.new()
	_server_name_edit.text = "嬴家·" + (AccountManager.display_name() if AccountManager.is_logged_in() else "天宝城")
	_server_name_edit.custom_minimum_size = Vector2(240, 40)
	_server_name_edit.add_theme_font_size_override("font_size", 18)
	name_row.add_child(_server_name_edit)

	var port_row = HBoxContainer.new()
	port_row.alignment = BoxContainer.ALIGNMENT_CENTER
	port_row.add_theme_constant_override("separation", 8)
	root.add_child(port_row)
	port_row.add_child(_make_caption("端口"))
	_port_edit = LineEdit.new()
	_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_port_edit.custom_minimum_size = Vector2(120, 40)
	_port_edit.add_theme_font_size_override("font_size", 18)
	port_row.add_child(_port_edit)

	var host_btn = _make_button("生成服务器", "开服后获得服务器 ID，朋友凭 ID 加入")
	host_btn.pressed.connect(_start_host)
	root.add_child(host_btn)

	root.add_child(_make_vspace(6))

	# ---- 加入服务器 ----
	var join_title = _make_caption("── 加入服务器 ──")
	join_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(join_title)

	_join_edit = LineEdit.new()
	_join_edit.placeholder_text = "服务器 ID（如 S3F7KA）或 IP:端口（如 192.168.1.10:40000）"
	_join_edit.custom_minimum_size = Vector2(420, 40)
	_join_edit.add_theme_font_size_override("font_size", 17)
	_join_edit.text_submitted.connect(func(_t: String): _start_join())
	root.add_child(_join_edit)

	var join_btn = _make_button("加入服务器", "凭服务器 ID 或 IP:端口 加入")
	join_btn.pressed.connect(_start_join)
	root.add_child(join_btn)

	# ---- 局域网发现 ----
	_refresh_btn = _make_button("刷新附近服务器", "局域网内广播查找已开服的服务器")
	_refresh_btn.pressed.connect(_refresh_list)
	root.add_child(_refresh_btn)

	_discover_list = ItemList.new()
	_discover_list.custom_minimum_size = Vector2(420, 120)
	_discover_list.add_theme_font_size_override("font_size", 16)
	_discover_list.item_activated.connect(_on_list_join)
	_discover_list.item_selected.connect(func(_i: int): _status_label.text = "双击上方条目即可加入该服务器")
	root.add_child(_discover_list)

	# ---- 状态与帮助 ----
	_status_label = Label.new()
	_status_label.text = ""
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size = Vector2(430, 0)
	_status_label.add_theme_font_size_override("font_size", 17)
	_status_label.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	root.add_child(_status_label)

	var help = Label.new()
	help.text = "联机提示：\n· 开服的玩家即服务器（房主），同一局域网内的玩家点「刷新附近服务器」即可看到并加入。\n· 跨网络需知道房主外网 IP 并开放 UDP 端口（默认 %d），格式：IP:端口。\n· 服务器上限 %d 人。" % [NetworkManager.DEFAULT_PORT, ServerManager.MAX_PLAYERS]
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size = Vector2(430, 0)
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6))
	root.add_child(help)
	root.add_child(_make_vspace(30))

func _local_ip() -> String:
	for addr in IP.get_local_addresses():
		if not addr.begins_with("127.") and not addr.begins_with("::"):
			return addr
	return "127.0.0.1"

func _load_menu_bg() -> Texture2D:
	var p := "res://asset/ui/menu_bg.png"
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return _gen_night_bg()

func _gen_night_bg() -> Texture2D:
	var w := 640
	var h := 360
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var t := float(y) / float(h - 1)
		img.fill_rect(Rect2i(0, y, w, 1), Color(0.04 + 0.05 * (1.0 - t), 0.04 + 0.06 * (1.0 - t), 0.11 + 0.12 * (1.0 - t)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260802
	for i in 90:
		img.set_pixel(rng.randi_range(0, w - 1), rng.randi_range(0, int(h * 0.6)), Color(0.92, 0.92, 0.88))
	for i in 260:
		img.set_pixel(rng.randi_range(0, w - 1), rng.randi_range(int(h * 0.72), h - 1), Color(0.42, 0.1, 0.07))
	return ImageTexture.create_from_image(img)

func _make_button(text: String, tooltip: String) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.tooltip_text = tooltip
	btn.custom_minimum_size = Vector2(420, 48)
	btn.add_theme_font_size_override("font_size", 21)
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

func _make_caption(text: String) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	return l

func _make_vspace(h: int) -> Control:
	var c = Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

# ================= 生成服务器（房主） =================
func _start_host() -> void:
	var name := _server_name_edit.text.strip_edges()
	if name == "":
		_status_label.text = "请先填写服务器名"
		return
	var port: int = int(_port_edit.text.strip_edges()) if _port_edit.text.strip_edges().is_valid_int() else NetworkManager.DEFAULT_PORT
	# 免费额度校验（第 1 个服务器免费）
	var quota := ServerManager.try_consume_quota()
	if not quota.get("ok", false):
		_status_label.text = quota.get("msg", "")
		return
	var server_id := ServerManager.generate_server_id()
	if not NetworkManager.host_game(port):
		_status_label.text = "开服失败：端口 %d 可能被占用，换个端口试试" % port
		return
	ServerManager.start_discovery(name, server_id, port)
	var dlg := AcceptDialog.new()
	dlg.title = "服务器已创建"
	dlg.dialog_text = "服务器名：%s\n服务器 ID：%s\n本机 IP：%s : %d\n\n把这个 ID 发给朋友，他们输 ID 即可加入（同局域网可点「刷新附近服务器」）。" % [name, server_id, _local_ip(), port]
	dlg.ok_button_text = "进入游戏"
	add_child(dlg)
	dlg.confirmed.connect(_enter_tianbao)
	dlg.popup_centered()
	_status_label.text = "服务器已创建：%s（%s） 本机 %s:%d" % [name, server_id, _local_ip(), port]

# ================= 加入服务器 =================
func _start_join() -> void:
	var text := _join_edit.text.strip_edges()
	if text == "":
		_status_label.text = "请输入服务器 ID 或 IP:端口"
		return
	# 服务器 ID 模式（S + 6 位）：先局域网定位
	if ServerManager.is_valid_server_id(text):
		var id := text.strip_edges().to_upper()
		_status_label.text = "正在局域网内查找服务器 %s ..." % id
		var found: Array = await ServerManager.discover(2.0)
		var target = null
		for s in found:
			if String(s.get("id", "")).to_upper() == id:
				target = s
				break
		if target == null:
			_status_label.text = "局域网内未找到服务器 %s。请确认：房主已开服、你们在同一网络；或改用 IP:端口 方式加入。" % id
			return
		_join_server(target.get("ip", "127.0.0.1"), int(target.get("port", NetworkManager.DEFAULT_PORT)))
		return
	# IP[:端口] 模式
	var ip := text
	var port := NetworkManager.DEFAULT_PORT
	if text.contains(":"):
		var parts := text.split(":")
		if parts.size() == 2 and parts[1].is_valid_int():
			ip = parts[0].strip_edges()
			port = int(parts[1].strip_edges())
	_join_server(ip, port)

func _join_server(ip: String, port: int) -> void:
	if not NetworkManager.join_game(ip, port):
		_status_label.text = "加入失败"
		return
	_status_label.text = "正在连接服务器 %s:%d ..." % [ip, port]
	var ok: bool = await NetworkManager.game_connected
	if ok:
		_enter_tianbao()
	else:
		_status_label.text = "连接失败：检查 IP/端口，或房主是否开放了 UDP %d 端口" % port

# ================= 局域网发现 =================
func _refresh_list() -> void:
	_refresh_btn.disabled = true
	_refresh_btn.text = "正在查找..."
	_discover_list.clear()
	_status_label.text = "正在刷新附近服务器..."
	var found: Array = await ServerManager.discover(2.0)
	_refresh_btn.disabled = false
	_refresh_btn.text = "刷新附近服务器"
	if found.is_empty():
		_status_label.text = "未发现附近服务器。请确认房主已开服，或直接用 IP:端口 加入。"
		return
	for s in found:
		_discover_list.add_item("%s　[%s]　%s:%d　（%d/%d 人）" % [
			s.get("name", "未知服务器"), s.get("id", "??????"),
			s.get("ip", "?"), int(s.get("port", 0)),
			int(s.get("players", 0)), int(s.get("max", ServerManager.MAX_PLAYERS))])
	_status_label.text = "发现 %d 个服务器，双击条目加入。" % found.size()

func _on_list_join(index: int) -> void:
	var text := _discover_list.get_item_text(index)
	# 条目格式：名称　[ID]　IP:端口　（n/m 人） → 提取 IP:端口
	var idx := text.find("]　")
	if idx < 0:
		return
	var tail := text.substr(idx + 2)
	var end := tail.find("　（")
	if end < 0:
		end = tail.length()
	var addr := tail.substr(0, end).strip_edges()
	var parts := addr.split(":")
	if parts.size() == 2 and parts[1].is_valid_int():
		_join_edit.text = addr
		_join_server(parts[0].strip_edges(), int(parts[1].strip_edges()))

func _enter_tianbao() -> void:
	# 服务器已就绪（房主已开 / 客户端已连）：
	# 新玩家（尚无身份）先进出生引导（选志向 → 人生小传 → 希望蛊园抽资质），
	# 出生引导结束统一进天宝城；已有身份（老档）直接进城。
	if EntityData.player_character.is_empty():
		get_tree().change_scene_to_file("res://scene/ui/BirthStory.tscn")
	else:
		get_tree().change_scene_to_file("res://scene/maps/TianbaoCity.tscn")
