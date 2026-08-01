extends Node
## MenuBgSmoke.gd - 主菜单背景临时验证：加载 MainMenu 场景，断言背景 TextureRect 与生成的夜空纹理有效
## 运行：godot --headless res://script/test/MenuBgSmoke.tscn

var _fail := 0

func _ready() -> void:
	var packed = load("res://scene/ui/MainMenu.tscn")
	_check(packed != null, "MainMenu.tscn 可加载")
	if packed == null:
		_finish()
		return
	var menu = packed.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var found := false
	var tex_ok := false
	for c in menu.get_children():
		if c is TextureRect:
			found = true
			var t: Texture2D = c.texture
			tex_ok = t != null and t.get_width() > 0 and t.get_height() > 0
			_check(tex_ok, "背景 TextureRect 纹理有效（%dx%d）" % [t.get_width() if t else 0, t.get_height() if t else 0])
	_check(found, "主菜单含背景 TextureRect")
	# 程序生成夜空兜底直接调用验证
	var gd = menu
	var tex2: Texture2D = gd._gen_night_bg()
	_check(tex2 != null and tex2.get_width() == 640 and tex2.get_height() == 360, "程序夜空背景 640x360 生成成功")
	_finish()

func _finish() -> void:
	print("MENUBG %s" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
