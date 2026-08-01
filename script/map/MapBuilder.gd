class_name MapBuilder
## MapBuilder.gd - 运行时地图铺图
## 读取地图数据（JSON / 程序生成），动态构建 TileSet + TileMapLayer

# 在指定父节点下铺图
static func build_map(parent: Node, map_id: String) -> void:
	var data = MapRegistry.get_map_data(map_id)
	if data.is_empty():
		push_error("MapBuilder: 地图数据为空 " + map_id)
		return

	var layers_data: Dictionary = data.get("layers", {})
	for layer_name in MapRegistry.LAYER_ORDER:
		if not layers_data.has(layer_name):
			continue
		var cells: Dictionary = layers_data[layer_name]
		if cells.is_empty():
			continue
		var tml = TileMapLayer.new()
		tml.name = layer_name
		tml.tile_set = _build_tileset(cells)
		parent.add_child(tml)
		_apply_cells(tml, cells)

# 当前这批瓦片用到了哪些图集（按 MapRegistry.ATLASES 注册顺序）
static func _used_atlases(cells: Dictionary) -> Array:
	var used := []
	for atlas_key in MapRegistry.ATLASES:
		if _atlas_used(cells, atlas_key):
			used.append(atlas_key)
	return used

static func _atlas_used(cells: Dictionary, atlas_key: String) -> bool:
	for key in cells:
		if cells[key].get("atlas", "") == atlas_key:
			return true
	return false

# 为一批瓦片构建 TileSet（多个图集合并为一个 TileSet）
static func _build_tileset(cells: Dictionary) -> TileSet:
	var ts = TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	# 碰撞层（墙）与导航层（地板）
	ts.add_physics_layer()
	ts.add_navigation_layer(0)

	var used_atlases := _used_atlases(cells)
	var source_ids := {}
	for i in range(used_atlases.size()):
		source_ids[used_atlases[i]] = i

	# 每个图集创建 TileSetAtlasSource，逐个瓦片设置碰撞/导航
	for atlas_key in used_atlases:
		var src_id: int = source_ids[atlas_key]
		var info: Dictionary = MapRegistry.ATLASES[atlas_key]
		var src = TileSetAtlasSource.new()
		var tex = load(info["path"])
		if tex == null:
			push_error("MapBuilder: 无法加载图集 " + str(info["path"]))
			continue
		src.texture = tex
		src.texture_region_size = Vector2i(32, 32)
		ts.add_source(src, src_id)

		var is_wall = atlas_key in MapRegistry.COLLISION_ATLASES
		var is_floor = atlas_key in MapRegistry.NAVIGATION_ATLASES
		for key in cells:
			var t: Dictionary = cells[key]
			if t.get("atlas", "") != atlas_key:
				continue
			var index: int = t.get("index", 0)
			var at := Vector2i(index % info["per_row"], index / info["per_row"])
			if not src.has_tile(at):
				src.create_tile(at)
			if is_wall or is_floor:
				var td = src.get_tile_data(at, 0)
				if is_wall:
					td.add_collision_polygon(0)
					td.set_collision_polygon_points(0, 0, PackedVector2Array([
						Vector2(0, 0), Vector2(32, 0), Vector2(32, 32), Vector2(0, 32)
					]))
				if is_floor:
					var nav_poly = NavigationPolygon.new()
					nav_poly.vertices = PackedVector2Array([
						Vector2(0, 0), Vector2(32, 0), Vector2(32, 32), Vector2(0, 32)
					])
					nav_poly.add_polygon(PackedInt32Array([0, 1, 2, 3]))
					td.set_navigation_polygon(0, nav_poly)
	return ts

# 将瓦片写入 TileMapLayer
static func _apply_cells(tml: TileMapLayer, cells: Dictionary) -> void:
	var used_atlases := _used_atlases(cells)
	var atlas_source_ids := {}
	for i in range(used_atlases.size()):
		atlas_source_ids[used_atlases[i]] = i

	for key in cells:
		var parts: PackedStringArray = key.split(",")
		if parts.size() != 2:
			continue
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var t: Dictionary = cells[key]
		var atlas_key: String = t.get("atlas", "")
		if not atlas_source_ids.has(atlas_key):
			continue
		var info: Dictionary = MapRegistry.ATLASES[atlas_key]
		var index: int = t.get("index", 0)
		var at := Vector2i(index % info["per_row"], index / info["per_row"])
		tml.set_cell(cell, atlas_source_ids[atlas_key], at)
