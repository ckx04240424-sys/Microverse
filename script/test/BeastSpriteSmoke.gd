extends Node
## BeastSpriteSmoke.gd - 临时验证野兽专属精灵表挂载
## 运行：godot --headless res://script/test/BeastSpriteSmoke.tscn

var _fail := 0

func _ready() -> void:
	var cases := {
		"野狼": "wolf", "黑风兽": "dark_wind", "铁背熊": "bear",
		"荒原豹": "leopard", "岩猪": "boar", "雪狐": "fox",
	}
	for species in cases:
		var sheet_file: String = cases[species]
		var expect_sheet: bool = ResourceLoader.exists("res://asset/characters/beasts/" + sheet_file + ".png")
		var inst := _make_beast(species)
		add_child(inst)
		await get_tree().process_frame
		var spr := inst.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		var got_sheet := false
		if spr and spr.sprite_frames:
			var anim: String = spr.animation
			var f: AtlasTexture = spr.sprite_frames.get_frame_texture(anim, 0)
			if f and f.atlas:
				got_sheet = String(f.atlas.resource_path).contains("beasts/" + sheet_file)
		_check(got_sheet == expect_sheet, "%s：专属表=%s，实际挂载=%s" % [species, expect_sheet, got_sheet])
		inst.queue_free()
		await get_tree().process_frame
	print("BEASTSPRITE %s" % ["PASS" if _fail == 0 else "FAIL(%d)" % _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _make_beast(species: String) -> Node2D:
	var packed = load("res://scene/characters/Tom.tscn")
	var inst = packed.instantiate()
	inst.set_script(load("res://script/combat/BeastController.gd"))
	inst.name = species + "·千兽王"
	inst.realm = 3
	inst.is_king = false
	inst.base_species = species
	return inst

func _check(cond: bool, what: String) -> void:
	if cond:
		print("  [OK] " + what)
	else:
		_fail += 1
		print("  [NG] " + what)
