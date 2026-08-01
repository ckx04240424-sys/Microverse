extends Control

func _ready():
	# 连接地图选择按钮信号
	$MarginContainer/ScrollContainer/GridContainer/PanelContainer/VBoxContainer/OfficeButton.pressed.connect(_on_office_selected)
	$BackButton.pressed.connect(_on_back_pressed)

func _on_office_selected():
	# 设置天宝城·嬴家的故事背景
	BackgroundStoryManager.set_background("天宝城")
	# 加载天宝城场景
	get_tree().change_scene_to_file("res://scene/maps/Office.tscn")

func _on_back_pressed():
	# 返回主菜单
	get_tree().change_scene_to_file("res://scene/ui/MainMenu.tscn")
