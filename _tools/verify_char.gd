extends SceneTree

func _init():
	for p in [
		"res://scene/characters/Stephen.tscn", "res://scene/characters/Tom.tscn",
		"res://scene/characters/Lea.tscn", "res://scene/characters/Alice.tscn",
		"res://scene/characters/Grace.tscn", "res://scene/characters/Jack.tscn",
		"res://scene/characters/Joe.tscn", "res://scene/characters/Monica.tscn",
		"res://scene/characters/嬴礼.tscn"]:
		var packed = load(p)
		if packed == null:
			print("FAIL load: ", p)
			continue
		var inst = packed.instantiate()
		root.add_child(inst)
		var spr = inst.get_node("AnimatedSprite2D").sprite_frames
		var names = spr.get_animation_names()
		print("OK ", p, " 动画数=", names.size())
		# 播放每个动画第一帧，确认帧纹理非空
		for n in names:
			var tx = spr.get_frame_texture(n, 0)
			if tx == null:
				print("  FAIL 空帧: ", n)
		inst.queue_free()
	quit()
