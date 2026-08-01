extends Control
## LoginScene.gd - 登录界面（游戏启动第一屏）
## 手机号一键登录 + 短信验证（腾讯云短信 / 演示模式，SmsManager）
## 登录成功 → 主菜单（服务器大厅）

var _login_box: VBoxContainer
var _session_box: VBoxContainer
var _phone_edit: LineEdit
var _code_edit: LineEdit
var _send_btn: Button
var _demo_label: Label
var _session_label: Label
var _msg_dialog: AcceptDialog

# 短信配置折叠区
var _config_panel: VBoxContainer
var _sms_id_edit: LineEdit
var _sms_key_edit: LineEdit
var _sms_app_edit: LineEdit
var _sms_sign_edit: LineEdit
var _sms_tpl_edit: LineEdit

var _countdown := 0.0
var _cooldown_seconds := 60

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	AccountManager.account_changed.connect(func(_a: Dictionary): _refresh())
	SmsManager.code_sent.connect(_on_code_sent)
	_refresh()
	if not AccountManager.is_logged_in():
		_phone_edit.grab_focus()

func _process(delta: float) -> void:
	if _countdown > 0:
		_countdown = max(0.0, _countdown - delta)
		_send_btn.text = "获取验证码（%ds）" % int(ceil(_countdown))
		_send_btn.disabled = true
	else:
		_send_btn.text = "获取验证码"
		_send_btn.disabled = false

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(420, 0)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_theme_constant_override("separation", 12)
	scroll.add_child(root)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 60)
	root.add_child(spacer)

	var title := Label.new()
	title.text = "天宝城 · 嬴家"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	title.add_theme_constant_override("outline_size", 4)
	root.add_child(title)

	var sub := Label.new()
	sub.text = "正式版 · 金道世家修炼之旅"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	root.add_child(sub)

	root.add_child(_make_vspace(16))

	# ---- 未登录区（手机号一键登录） ----
	_login_box = VBoxContainer.new()
	_login_box.add_theme_constant_override("separation", 10)
	root.add_child(_login_box)

	_phone_edit = LineEdit.new()
	_phone_edit.placeholder_text = "请输入 11 位手机号"
	_phone_edit.custom_minimum_size = Vector2(400, 44)
	_phone_edit.add_theme_font_size_override("font_size", 20)
	_phone_edit.max_length = 11
	_phone_edit.text_submitted.connect(func(_t: String): _do_login())
	_login_box.add_child(_phone_edit)

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	_login_box.add_child(code_row)
	_code_edit = LineEdit.new()
	_code_edit.placeholder_text = "短信验证码"
	_code_edit.custom_minimum_size = Vector2(230, 44)
	_code_edit.add_theme_font_size_override("font_size", 20)
	_code_edit.max_length = 6
	_code_edit.text_submitted.connect(func(_t: String): _do_login())
	code_row.add_child(_code_edit)
	_send_btn = _make_button("获取验证码", "向手机发送短信验证码", Vector2(160, 44), 18)
	_send_btn.pressed.connect(_do_send_code)
	code_row.add_child(_send_btn)

	var login_btn := _make_button("一键登录", "手机号 + 短信验证码登录", Vector2(400, 48), 21)
	login_btn.pressed.connect(_do_login)
	_login_box.add_child(login_btn)

	_demo_label = Label.new()
	_demo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_demo_label.add_theme_font_size_override("font_size", 16)
	_demo_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_demo_label.text = ""
	_login_box.add_child(_demo_label)

	# ---- 短信服务配置（折叠） ----
	var cfg_btn := _make_button("短信服务配置（腾讯云）", "未配置时走演示模式", Vector2(400, 40), 17)
	cfg_btn.toggle_mode = true
	cfg_btn.toggled.connect(_on_config_toggled)
	root.add_child(cfg_btn)

	_config_panel = VBoxContainer.new()
	_config_panel.visible = false
	_config_panel.add_theme_constant_override("separation", 8)
	root.add_child(_config_panel)

	_config_panel.add_child(_make_caption("SecretId（密钥ID）"))
	_sms_id_edit = _make_edit(str(SettingsManager.current_settings.get("sms_secret_id", "")))
	_config_panel.add_child(_sms_id_edit)
	_config_panel.add_child(_make_caption("SecretKey（密钥）"))
	_sms_key_edit = _make_edit(str(SettingsManager.current_settings.get("sms_secret_key", "")))
	_sms_key_edit.secret = true
	_config_panel.add_child(_sms_key_edit)
	_config_panel.add_child(_make_caption("SDKAppID（应用 ID）"))
	_sms_app_edit = _make_edit(str(SettingsManager.current_settings.get("sms_sdk_app_id", "")))
	_config_panel.add_child(_sms_app_edit)
	_config_panel.add_child(_make_caption("签名（SignName）"))
	_sms_sign_edit = _make_edit(str(SettingsManager.current_settings.get("sms_sign_name", "")))
	_config_panel.add_child(_sms_sign_edit)
	_config_panel.add_child(_make_caption("模板 ID（TemplateId，内容含 {1} 验证码）"))
	_sms_tpl_edit = _make_edit(str(SettingsManager.current_settings.get("sms_template_id", "")))
	_config_panel.add_child(_sms_tpl_edit)
	var save_cfg := _make_button("保存短信配置", "", Vector2(400, 40), 17)
	save_cfg.pressed.connect(_do_save_sms_config)
	_config_panel.add_child(save_cfg)

	# ---- 已登录区 ----
	_session_box = VBoxContainer.new()
	_session_box.add_theme_constant_override("separation", 10)
	root.add_child(_session_box)

	_session_label = Label.new()
	_session_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_session_label.add_theme_font_size_override("font_size", 20)
	_session_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	_session_box.add_child(_session_label)

	var enter_btn := _make_button("进入游戏", "前往服务器大厅", Vector2(400, 48), 21)
	enter_btn.pressed.connect(_enter_game)
	_session_box.add_child(enter_btn)
	var switch_btn := _make_button("切换账号", "退出当前账号，重新登录", Vector2(400, 40), 18)
	switch_btn.pressed.connect(_do_logout)
	_session_box.add_child(switch_btn)

	# 底部说明
	var tip := Label.new()
	tip.text = "手机号登录：验证码通过腾讯云短信发送；未配置短信服务时为演示模式（验证码直接显示）。"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(400, 0)
	tip.add_theme_font_size_override("font_size", 13)
	tip.add_theme_color_override("font_color", Color(0.5, 0.5, 0.55))
	root.add_child(tip)
	root.add_child(_make_vspace(40))

	# 消息弹窗
	_msg_dialog = AcceptDialog.new()
	_msg_dialog.title = "提示"
	add_child(_msg_dialog)

func _refresh() -> void:
	var logged := AccountManager.is_logged_in()
	_login_box.visible = not logged
	_session_box.visible = logged
	if logged:
		_session_label.text = "当前账号：%s" % AccountManager.display_name()
	else:
		_demo_label.text = ""

func _on_code_sent(phone: String, ok: bool, msg: String, demo_code: String) -> void:
	if ok and demo_code != "":
		_demo_label.text = "演示模式验证码：%s（请直接填入上方输入框）" % demo_code
		_code_edit.text = demo_code
		_show_msg(msg)
	else:
		_show_msg(msg)

func _do_send_code() -> void:
	var phone := _phone_edit.text.strip_edges()
	if phone == "":
		_show_msg("请先输入手机号")
		return
	_countdown = float(_cooldown_seconds)
	SmsManager.send_code(phone)

func _do_login() -> void:
	var phone := _phone_edit.text.strip_edges()
	var code := _code_edit.text.strip_edges()
	if phone == "":
		_show_msg("请先输入手机号")
		return
	if code == "":
		_show_msg("请先获取并输入短信验证码")
		return
	if not SmsManager.verify_code(phone, code):
		_show_msg("验证码错误或已过期，请重新获取")
		return
	var r := AccountManager.login_by_phone(phone)
	_show_msg(r.get("msg", ""))
	if r.get("ok", false):
		_refresh()
		_enter_game()

func _do_logout() -> void:
	AccountManager.logout()
	_refresh()

func _on_config_toggled(pressed: bool) -> void:
	_config_panel.visible = pressed

func _do_save_sms_config() -> void:
	var s: Dictionary = SettingsManager.current_settings.duplicate()
	s["sms_secret_id"] = _sms_id_edit.text.strip_edges()
	s["sms_secret_key"] = _sms_key_edit.text.strip_edges()
	s["sms_sdk_app_id"] = _sms_app_edit.text.strip_edges()
	s["sms_sign_name"] = _sms_sign_edit.text.strip_edges()
	s["sms_template_id"] = _sms_tpl_edit.text.strip_edges()
	SettingsManager.update_settings(s)
	_show_msg("短信配置已保存。" + ("已启用腾讯云真实短信" if SmsManager.is_configured() else "当前为演示模式，配置完整后自动启用真实短信"))

func _enter_game() -> void:
	get_tree().change_scene_to_file("res://scene/ui/MainMenu.tscn")

func _show_msg(text: String) -> void:
	_msg_dialog.dialog_text = text
	_msg_dialog.popup_centered()

func _make_caption(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	return l

func _make_edit(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size = Vector2(400, 36)
	e.add_theme_font_size_override("font_size", 16)
	return e

func _make_vspace(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func _make_button(text: String, tooltip: String, size: Vector2 = Vector2(160, 44), font_size: int = 20) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.tooltip_text = tooltip
	btn.custom_minimum_size = size
	btn.add_theme_font_size_override("font_size", font_size)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.12, 0.14, 1)
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(0.35, 0.35, 0.4, 1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.2, 0.2, 0.26, 1)
	hover.border_color = Color(0.75, 0.6, 0.2, 1)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.28, 0.28, 0.36, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn
