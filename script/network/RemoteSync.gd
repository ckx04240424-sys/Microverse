extends Node
## RemoteSync.gd - 远端角色副本驱动（挂在远端玩家/NPC 副本根节点上）
## 每帧从 source 字典（NetworkManager 缓存）读取目标位置/朝向，插值移动并播动画。
## 注意：source 是 Dictionary 引用（同进程内由 NetworkManager 更新），副本自身不移动。
var source: Dictionary = {}

func _process(_delta: float) -> void:
	var parent = get_parent()
	if parent == null or not is_instance_valid(parent):
		return
	if source == null or source.is_empty():
		return
	var target: Vector2 = source.get("pos", parent.global_position)
	var facing: String = source.get("facing", "down")
	if parent.global_position.distance_to(target) > 1.0:
		parent.global_position = parent.global_position.lerp(target, 0.35)
	else:
		parent.global_position = target
	var anim = parent.get_node_or_null("AnimatedSprite2D")
	if anim:
		var target_anim: String = "idle_" + facing
		if anim.animation != target_anim:
			anim.play(target_anim)
