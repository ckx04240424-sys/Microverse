extends SceneTree
## 临时诊断：生成各地图预览 PNG + 验证布局关键点

var ATLAS_PATH = {
	"floor": "res://asset/maps/common/floor_atlas3.png",
	"wall_c": "res://asset/maps/common/wall_c3.png",
	"wall_i": "res://asset/maps/tianbao/wall_i3.png",
	"furniture": "res://asset/maps/tianbao/furniture_atlas3.png",
	"seats": "res://asset/maps/tianbao/furniture_atlas3.png",
	"deco": "res://asset/maps/tianbao/furniture_atlas3.png",
}
var PER_ROW = {"floor": 5, "wall_c": 4, "wall_i": 4, "furniture": 4, "seats": 4, "deco": 4}

func _init():
	var reg = load("res://script/map/MapRegistry.gd").new()
	reg._init_maps()
	var atlas_cache = {}
	for key in ATLAS_PATH:
		var im = Image.load_from_file(ATLAS_PATH[key])
		if im == null:
			push_error("无法加载图集 " + ATLAS_PATH[key])
			quit()
			return
		atlas_cache[key] = im
	for map_id in ["tianbao", "north_road", "mine", "terrace"]:
		var data = reg.get_map_data(map_id)
		var w: int = data["width"]
		var h: int = data["height"]
		var img = Image.create_empty(w * 32, h * 32, false, Image.FORMAT_RGBA8)
		var cell_count := 0
		var layer_names: Array = ["WallAndFloor", "furniture", "seats", "deco"]
		for layer_name in layer_names:
			var layer: Dictionary = data["layers"][layer_name]
			for key in layer:
				var parts: PackedStringArray = key.split(",")
				var cx: int = int(parts[0])
				var cy: int = int(parts[1])
				var t: Dictionary = layer[key]
				var atlas: String = t["atlas"]
				var idx: int = t["index"]
				var src = Rect2i(idx % PER_ROW[atlas] * 32, idx / PER_ROW[atlas] * 32, 32, 32)
				img.blit_rect(atlas_cache[atlas], src, Vector2i(cx * 32, cy * 32))
				cell_count += 1
		img.save_png("d:/guzhenrenyouxi/_tools/preview_" + map_id + ".png")
		print("[%s] %dx%d 瓦片总数=%d 预览已生成" % [map_id, w, h, cell_count])
	# 布局关键点检查（天宝城，新"房间区+隔墙段"布局）
	var tdata = reg.get_map_data("tianbao")
	var wf: Dictionary = tdata["layers"]["WallAndFloor"]
	print("--- 天宝城关键格检查 ---")
	print("西门(0,25): ", wf.get("0,25", {}), " (应为地板)")
	print("东门(59,25): ", wf.get("59,25", {}), " (应为地板)")
	print("南门(30,49): ", wf.get("30,49", {}), " (应为地板)")
	print("主街西端(1,25): ", wf.get("1,25", {}), " (应为地板=西门连通)")
	print("主街东端(58,25): ", wf.get("58,25", {}), " (应为地板=东门连通)")
	print("十字路口(30,25): ", wf.get("30,25", {}), " (应为地板)")
	print("竖主街(30,6): ", wf.get("30,6", {}), " (应为地板,墙不与主街重叠)")
	print("次级竖街(15,6): ", wf.get("15,6", {}), " (应为地板)")
	print("次级竖街(45,18): ", wf.get("45,18", {}), " (应为地板)")
	print("次级横街(22,12): ", wf.get("22,12", {}), " (应为地板)")
	print("刑堂内部(7,6): ", wf.get("7,6", {}), " (应为地板0)")
	print("刑堂南门洞(7,11): ", wf.get("7,11", {}), " (应为地板=门洞朝街)")
	print("学堂内部(22,6): ", wf.get("22,6", {}), " (应为地板0)")
	print("工堂内部(38,6): ", wf.get("38,6", {}), " (应为地板0)")
	print("工堂西门洞(32,6): ", wf.get("32,6", {}), " (应为地板=门洞朝主街)")
	print("演武场内部(52,6): ", wf.get("52,6", {}), " (应为地板3)")
	print("商堂内部(7,18): ", wf.get("7,18", {}), " (应为地板4)")
	print("膳堂内部(38,18): ", wf.get("38,18", {}), " (应为地板4)")
	print("医庐内部(52,18): ", wf.get("52,18", {}), " (应为地板4)")
	print("内议堂内部(38,30): ", wf.get("38,30", {}), " (应为地板0)")
	print("宗祠内部(52,30): ", wf.get("52,30", {}), " (应为地板0)")
	print("府邸内部(38,42): ", wf.get("38,42", {}), " (应为地板4)")
	print("西南民居(22,32): ", wf.get("22,32", {}), " (应为地板4)")
	print("外墙(0,0): ", wf.get("0,0", {}), " (应为墙顶)")
	print("外墙(59,49): ", wf.get("59,49", {}), " (应为墙基座)")
	quit()
