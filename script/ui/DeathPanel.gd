extends Node
## DeathPanel.gd - 死亡惩罚与重开（Autoload）
## 野外战死：弹出全屏死亡面板，选①回档（最近自动存档 autosave，无档则置灰）②重开（重新出生引导）。
## 城内战死：轻惩罚（挂机池复活掉资质），不弹窗。
## 本节点为 Autoload，change_scene 切换场景时不会被销毁。

const BIRTH_SCENE := "res://scene/ui/BirthStory.tscn"
const ROLLBACK_SAVE := "autosave"

var _layer: CanvasLayer = null

# 打开死亡面板（仅野外战死弹窗；面板已开则先关闭旧的）
func open_death_panel(killer_name: String, in_wild: bool) -> void:
	if _layer != null:
		_close_panel()
	if not in_wild:
		return
	_build_panel(killer_name)

func _build_panel(killer_name: String) -> void:
	_layer = CanvasLayer.new()
	_layer.name = "DeathPanelLayer"
	_layer.layer = 100
	# 延迟挂树：避免场景根节点在 setup children 期间 add_child 失败（死亡可能在场景切换/初始化瞬间触发）
	get_tree().root.add_child.call_deferred(_layer)

	# 全屏暗幕
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0, 0, 0, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)

	# 面板
	var panel := Panel.new()
	panel.name = "DeathPanel"
	panel.position = Vector2(-330, -190)
	panel.size = Vector2(660, 380)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.06, 0.05, 0.96)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.8, 0.2, 0.15, 1)
	panel.add_theme_stylebox_override("panel", sb)
	_layer.add_child(panel)

	var title := Label.new()
	title.text = "野 外 身 陨"
	title.position = Vector2(0, 18)
	title.size = Vector2(660, 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1, 0.35, 0.28))
	panel.add_child(title)

	var body := Label.new()
	body.text = "你在野外被%s击倒，魂魄离体。\n\n天道无常，命数有尽——"
	body.text = body.text % killer_name
	body.position = Vector2(36, 86)
	body.size = Vector2(588, 90)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 20)
	body.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
	panel.add_child(body)

	var hint := Label.new()
	hint.text = "回档：回到进图前的最近一次存档（若存在）\n重开：忘却前尘，重新投生嬴家子弟"
	hint.position = Vector2(36, 176)
	hint.size = Vector2(588, 60)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.8, 0.72, 0.6))
	panel.add_child(hint)

	# 回档按钮
	var rollback := _make_button("回 档", Vector2(70, 258), Color(0.5, 0.6, 0.8))
	rollback.name = "RollbackButton"
	rollback.pressed.connect(_rollback)
	panel.add_child(rollback)
	# 重开按钮
	var restart := _make_button("重 开", Vector2(350, 258), Color(0.8, 0.45, 0.3))
	restart.name = "RestartButton"
	restart.pressed.connect(_restart)
	panel.add_child(restart)

	# 无存档则禁用回档
	var gsm := get_node_or_null("/root/GameSaveManager")
	if gsm == null or not _has_rollback_save():
		rollback.disabled = true
		rollback.text = "回 档（无存档）"

func _make_button(text: String, pos: Vector2, color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = pos
	btn.size = Vector2(240, 54)
	btn.add_theme_font_size_override("font_size", 22)
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.set_corner_radius_all(8)
	normal.set_border_width_all(2)
	normal.border_color = Color(1, 1, 1, 0.25)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal.duplicate())
	btn.add_theme_stylebox_override("pressed", normal.duplicate())
	btn.add_theme_stylebox_override("disabled", normal.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return btn

func _has_rollback_save() -> bool:
	var gsm := get_node_or_null("/root/GameSaveManager")
	if gsm == null:
		return false
	for f in gsm.get_save_files():
		if String(f) == ROLLBACK_SAVE:
			return true
	return false

# 回档：读取最近自动存档（内部会恢复实体并切换回存档地图）
func _rollback() -> void:
	_close_panel()
	var gsm := get_node_or_null("/root/GameSaveManager")
	if gsm == null:
		return
	# 先清战斗死亡状态并恢复玩家节点（同图回档时场景不重建，直接复位）
	CombatDirector.reset_all()
	_restore_player_node()
	if not gsm.load_game(ROLLBACK_SAVE):
		print("[DeathPanel] 回档失败：无可用存档")

# 恢复玩家节点可见/可控（跨图回档场景会重建，无需处理）
func _restore_player_node() -> void:
	var pn: String = String(EntityData.player_character.get("name", ""))
	if pn == "":
		return
	for c in get_tree().get_nodes_in_group("character"):
		if c.name == pn:
			c.visible = true
			c.set_physics_process(true)
			return

# 重开：重新出生（新档，旧存档保留）
func _restart() -> void:
	_close_panel()
	CombatDirector.reset_all()
	get_tree().change_scene_to_file(BIRTH_SCENE)

func _close_panel() -> void:
	if _layer != null:
		_layer.queue_free()
		_layer = null
