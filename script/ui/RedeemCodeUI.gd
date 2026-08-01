extends Control
## RedeemCodeUI.gd - 兑换码面板（纯代码构建）
## 凭专属兑换码（家族秘令）领取活动赏赐。
## 当前活动未开启：确认一律提示"无效/未开启"；后续启用只需向 ACTIVE_CODES 登记
## code -> 奖励描述，并在 _on_confirm 的兑换分支发放奖励即可。

# 有效兑换码表：兑换码 -> 奖励描述（当前为空，活动开启后登记）
const ACTIVE_CODES := {}

var _input: LineEdit
var _msg_label: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()

# 打开时重置输入与提示
func reset() -> void:
	if _input:
		_input.text = ""
	if _msg_label:
		_msg_label.text = ""

func _build_ui() -> void:
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.size = Vector2(480, 300)
	panel.position = Vector2(-240, -150)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.05, 0.97)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.8, 0.62, 0.25, 1)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var title := Label.new()
	title.text = "兑 换 码"
	title.position = Vector2(24, 16)
	title.size = Vector2(400, 36)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	panel.add_child(title)

	var tip := Label.new()
	tip.text = "凭专属兑换码（家族秘令）可领取活动赏赐。\n活动暂未开启，敬请期待。"
	tip.position = Vector2(24, 60)
	tip.size = Vector2(430, 56)
	tip.add_theme_font_size_override("font_size", 15)
	tip.add_theme_color_override("font_color", Color(0.85, 0.82, 0.75))
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(tip)

	var input_label := Label.new()
	input_label.text = "兑换码："
	input_label.position = Vector2(24, 128)
	input_label.size = Vector2(80, 36)
	input_label.add_theme_font_size_override("font_size", 16)
	panel.add_child(input_label)

	_input = LineEdit.new()
	_input.position = Vector2(104, 126)
	_input.size = Vector2(280, 40)
	_input.placeholder_text = "请输入兑换码"
	_input.add_theme_font_size_override("font_size", 16)
	_input.text_changed.connect(func(_t): _clear_msg())
	_input.text_submitted.connect(func(_t): _on_confirm())
	panel.add_child(_input)

	var confirm := _make_button(panel, "确 认 兑 换", Vector2(392, 126), Vector2(66, 40), Color(0.55, 0.4, 0.15))
	confirm.pressed.connect(_on_confirm)

	_msg_label = Label.new()
	_msg_label.position = Vector2(24, 180)
	_msg_label.size = Vector2(430, 36)
	_msg_label.add_theme_font_size_override("font_size", 15)
	_msg_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	panel.add_child(_msg_label)

	var close := _make_button(panel, "关 闭", Vector2(376, 244), Vector2(80, 36), Color(0.2, 0.2, 0.24))
	close.pressed.connect(func(): hide())

func _on_confirm() -> void:
	var code := _input.text.strip_edges()
	if code == "":
		_show_msg("请输入兑换码")
		return
	if ACTIVE_CODES.has(code):
		# TODO: 活动开启后，按 ACTIVE_CODES[code] 描述的奖励发放到玩家背包/资源
		_show_msg("兑换成功！获得：" + String(ACTIVE_CODES[code]))
	else:
		_show_msg("兑换码无效或已失效")

func _show_msg(text: String) -> void:
	_msg_label.text = text

func _clear_msg() -> void:
	if _msg_label:
		_msg_label.text = ""

func _make_button(parent: Control, text: String, pos: Vector2, size: Vector2, color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = size
	btn.add_theme_font_size_override("font_size", 15)
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = Color(1, 1, 1, 0.25)
	var hover := normal.duplicate()
	hover.bg_color = color.lightened(0.15)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(btn)
	return btn
