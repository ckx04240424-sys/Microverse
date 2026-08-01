extends Node
## NetworkManager.gd - 联机管理（Autoload，房主权威）
## 架构：房主(HOST)持有完整世界（NPC AI/对话/任务本地跑），客户端(CLIENT)只跑自己的玩家
## 同步内容：
##   - 玩家：客户端每 0.1s 上报自己位置，房主每 0.15s 广播全体玩家位置（unreliable）
##   - NPC：房主每 0.2s 广播当前地图 NPC 状态（位置/朝向），客户端渲染远端副本
##   - 对话：客户端 T 键 → 房主在房主端跑 DialogService → 广播生成文本，全员显示气泡
## 联网：ENetMultiplayerPeer（UDP），公网直连需房主开放端口（默认 40000）

enum Mode { SINGLE, HOST, CLIENT }

const DEFAULT_PORT: int = 40000
const REMOTE_SYNC = preload("res://script/network/RemoteSync.gd")

var mode: int = Mode.SINGLE
var is_network_game: bool = false

# 房主侧：peer_id -> {name, scene, pos, facing, node(代理角色), info}
var players: Dictionary = {}
# 客户端侧：peer_id -> {name, scene, pos, facing}（房主与其它玩家的位置缓存）
var remote_players: Dictionary = {}
# 客户端侧：NPC 名 -> {name, scene, pos, facing}
var remote_npcs: Dictionary = {}

var host_ip: String = "127.0.0.1"
var host_port: int = DEFAULT_PORT

# 广播计时
var _player_broadcast_timer: float = 0.0
var _npc_broadcast_timer: float = 0.0
const PLAYER_BROADCAST_INTERVAL: float = 0.15
const NPC_BROADCAST_INTERVAL: float = 0.2
const POS_REPORT_INTERVAL: float = 0.1
var _pos_report_timer: float = 0.0

# 客户端本地玩家的 peer_id（注册后有效）
var my_peer_id: int = 0

# 连接结果（客户端加入：true=成功 false=失败）
signal game_connected(ok: bool)

func _ready() -> void:
	my_peer_id = multiplayer.get_unique_id()

func is_host() -> bool:
	return mode == Mode.HOST

func is_client() -> bool:
	return mode == Mode.CLIENT

# ================= 开房 / 加入 =================
func host_game(port: int = DEFAULT_PORT) -> bool:
	if mode != Mode.SINGLE:
		return false
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_server(port)
	if err != OK:
		push_error("[Network] 开房失败（端口 %d 可能被占用）：%d" % [port, err])
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	is_network_game = true
	host_port = port
	my_peer_id = 1
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	print("[Network] 已创建房间，端口=%d（公网需在路由器开放 UDP %d）" % [port, port])
	return true

func join_game(ip: String, port: int) -> bool:
	if mode != Mode.SINGLE:
		return false
	var peer = ENetMultiplayerPeer.new()
	var err = peer.create_client(ip, port)
	if err != OK:
		push_error("[Network] 加入失败：%d" % err)
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	is_network_game = true
	host_ip = ip
	host_port = port
	my_peer_id = multiplayer.get_unique_id()
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	print("[Network] 正在连接 %s:%d ..." % [ip, port])
	return true

func leave_game() -> void:
	if mode == Mode.SINGLE:
		return
	multiplayer.multiplayer_peer = null
	mode = Mode.SINGLE
	is_network_game = false
	players.clear()
	remote_players.clear()
	remote_npcs.clear()
	print("[Network] 已退出联机")

# ================= 网络回调 =================
func _on_connected_to_server() -> void:
	print("[Network] 已连接到服务器，等待进入世界...")
	game_connected.emit(true)

func _on_connection_failed() -> void:
	push_error("[Network] 连接失败")
	leave_game()
	game_connected.emit(false)

func _on_server_disconnected() -> void:
	print("[Network] 与房主断开连接")
	leave_game()

func _on_peer_connected(peer_id: int) -> void:
	print("[Network] 玩家连入：", peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	print("[Network] 玩家断开：", peer_id)
	if players.has(peer_id):
		var info = players[peer_id]
		players.erase(peer_id)
		# 移除房主端代理角色
		if info.has("node") and is_instance_valid(info["node"]):
			info["node"].queue_free()
	rpc("remote_player_left", peer_id)

# ================= 注册握手 =================
# 客户端进城后调用（场景就绪）
func register_self() -> void:
	if not is_client() or mode == Mode.SINGLE:
		return
	if EntityData.player_character.is_empty():
		return
	var pc: Dictionary = EntityData.player_character
	rpc_id(1, "register_player", String(pc.get("name", "")), String(pc.get("scene", "res://scene/characters/Joe.tscn")),
		pc.get("pos", Vector2.ZERO).x, pc.get("pos", Vector2.ZERO).y, String(pc.get("facing", "down")),
		AccountManager.account_id(), AccountManager.account_name())

@rpc("any_peer", "reliable")
func register_player(p_name: String, p_scene: String, p_x: float, p_y: float, p_facing: String, p_account_id: String, p_account_name: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	# 满员限制（房主即服务器容量）
	if players.size() >= ServerManager.MAX_PLAYERS:
		rpc_id(from, "server_full")
		return
	# 账号冲突：同一登录账号已在游戏中 → 拒绝（联机身份识别）
	if p_account_id != "":
		for id in players:
			if String(players[id].get("account", {}).get("id", "")) == p_account_id:
				rpc_id(from, "account_conflict")
				return
	# 重名检测（与已有玩家 / 房主自己重名 → 拒绝，让客户端换名重试）
	for id in players:
		if String(players[id].get("name", "")) == p_name:
			rpc_id(from, "name_conflict")
			return
	players[from] = {
		"name": p_name, "scene": p_scene,
		"pos": Vector2(p_x, p_y), "facing": p_facing,
		"account": {"id": p_account_id, "name": p_account_name},
		"info": EntityData.player_character.duplicate() if not EntityData.player_character.is_empty() else {},
	}
	# 在房主端生成代理角色（供对话/距离判定）
	players[from]["node"] = _spawn_proxy(from, p_name, p_scene, p_x, p_y)
	# 给新人回当前世界玩家名单
	_send_world_snapshot(from)
	# 广播新人加入（不含自己，由快照覆盖；含房主自己以显示房主）
	rpc("remote_player_joined", from, p_name, p_scene, p_x, p_y, p_facing)
	print("[Network] 玩家 %s（%s，账号%s）已加入世界" % [p_name, from, p_account_name if p_account_name != "" else "未登录"])

@rpc("any_peer", "reliable")
func account_conflict() -> void:
	# 客户端：该账号已在其它设备登录
	if is_client():
		push_error("[Network] 该账号已在其它设备登录，请切换账号或使用游客模式")
		leave_game()

@rpc("any_peer", "reliable")
func server_full() -> void:
	# 客户端：服务器已满
	if is_client():
		push_error("[Network] 服务器已满（上限 %d 人），请稍后再试" % ServerManager.MAX_PLAYERS)
		leave_game()

@rpc("any_peer", "reliable")
func name_conflict() -> void:
	# 客户端收到重名：按字库换个名字重试
	if is_client() and not EntityData.player_character.is_empty():
		var taken: Array = []
		for n in EntityData.fixed_characters:
			taken.append(n)
		var new_pc: Dictionary = PlayerIdentity.create_identity(
			EntityData.player_character.get("aspiration", "学堂"), taken)
		new_pc["pos"] = EntityData.player_character.get("pos", Vector2(640, 160))
		new_pc["map"] = EntityData.player_character.get("map", "tianbao")
		new_pc["qualification"] = EntityData.player_character.get("qualification", {})
		EntityData.player_character = new_pc
		MapRegistry.player_character_name = new_pc.get("name", "")
		print("[Network] 名字被占用，已换名：", new_pc.get("name", ""))
		register_self()

# 房主本地玩家信息（作为 peer_id=1 参与广播，客户端才能看到房主）
func _host_self() -> Dictionary:
	var name: String = "房主"
	var scene: String = "res://scene/characters/Joe.tscn"
	var pos := Vector2.ZERO
	var facing: String = "down"
	if not EntityData.player_character.is_empty():
		name = String(EntityData.player_character.get("name", name))
		scene = String(EntityData.player_character.get("scene", scene))
		pos = EntityData.player_character.get("pos", pos)
	var cm = get_node_or_null("/root/CharacterManager")
	if cm and cm.current_character:
		pos = cm.current_character.global_position
		if "facing_direction" in cm.current_character:
			facing = cm.current_character.facing_direction
	return {"name": name, "scene": scene, "pos": pos, "facing": facing}

# 房主给新玩家发送当前玩家快照（含房主自己）
func _send_world_snapshot(to_id: int) -> void:
	var list := []
	var self_info := _host_self()
	list.append([1, self_info.get("name", ""), self_info.get("scene", ""),
		self_info.get("pos", Vector2.ZERO).x, self_info.get("pos", Vector2.ZERO).y, self_info.get("facing", "down")])
	for id in players:
		var p: Dictionary = players[id]
		list.append([id, p.get("name", ""), p.get("scene", ""), p.get("pos", Vector2.ZERO).x, p.get("pos", Vector2.ZERO).y, p.get("facing", "down")])
	rpc_id(to_id, "world_snapshot", list)

@rpc("any_peer", "reliable")
func world_snapshot(list: Array) -> void:
	# 客户端收到世界快照：刷新所有远端玩家
	for entry in list:
		if entry.size() < 6:
			continue
		var id: int = entry[0]
		if id == my_peer_id:
			continue
		var name: String = entry[1]
		var scene: String = entry[2]
		var pos := Vector2(float(entry[3]), float(entry[4]))
		var facing: String = entry[5]
		if not remote_players.has(id):
			remote_players[id] = {"name": name, "scene": scene, "pos": pos, "facing": facing, "node": null}
			_create_remote_body(name, scene, pos, _player_container(), remote_players[id])
		else:
			remote_players[id]["name"] = name
			remote_players[id]["pos"] = pos
			remote_players[id]["facing"] = facing

@rpc("any_peer", "reliable")
func remote_player_joined(id: int, p_name: String, p_scene: String, p_x: float, p_y: float, p_facing: String) -> void:
	if id == my_peer_id:
		return
	if not remote_players.has(id):
		var pos := Vector2(p_x, p_y)
		remote_players[id] = {"name": p_name, "scene": p_scene, "pos": pos, "facing": p_facing, "node": null}
		_create_remote_body(p_name, p_scene, pos, _player_container(), remote_players[id])

@rpc("any_peer", "reliable")
func remote_player_left(id: int) -> void:
	if remote_players.has(id):
		if remote_players[id]["node"] != null and is_instance_valid(remote_players[id]["node"]):
			remote_players[id]["node"].queue_free()
		remote_players.erase(id)

# ================= 位置同步 =================
# 客户端：上报自己的位置（本地权威）
func report_my_position() -> void:
	if not is_client() or mode == Mode.SINGLE:
		return
	var cm = get_node_or_null("/root/CharacterManager")
	if cm == null or cm.current_character == null:
		return
	var pos = cm.current_character.global_position
	var facing: String = cm.current_character.facing_direction if "facing_direction" in cm.current_character else "down"
	rpc_id(1, "report_player_pos", pos.x, pos.y, facing)

@rpc("any_peer", "unreliable")
func report_player_pos(x: float, y: float, facing: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	if not players.has(from):
		return
	players[from]["pos"] = Vector2(x, y)
	players[from]["facing"] = facing
	var node = players[from].get("node")
	if node != null and is_instance_valid(node):
		node.global_position = Vector2(x, y)
		if "facing_direction" in node:
			node.facing_direction = facing

# 房主：广播全体玩家位置（含房主自己）
func broadcast_players() -> void:
	if not is_host():
		return
	var list := []
	var self_pos: Vector2 = _host_self().get("pos", Vector2.ZERO)
	var self_facing: String = _host_self().get("facing", "down")
	list.append([1, self_pos.x, self_pos.y, self_facing])
	for id in players:
		var p: Dictionary = players[id]
		list.append([id, p.get("pos", Vector2.ZERO).x, p.get("pos", Vector2.ZERO).y, p.get("facing", "down")])
	rpc("sync_players", list)

@rpc("any_peer", "unreliable")
func sync_players(list: Array) -> void:
	for entry in list:
		if entry.size() < 4:
			continue
		var id: int = entry[0]
		if id == my_peer_id:
			continue
		var pos := Vector2(float(entry[1]), float(entry[2]))
		var facing: String = entry[3]
		if remote_players.has(id):
			remote_players[id]["pos"] = pos
			remote_players[id]["facing"] = facing

# ================= NPC 同步 =================
# 房主：收集当前地图 NPC 状态并广播
func broadcast_npcs() -> void:
	if not is_host():
		return
	var list := []
	for c in get_tree().get_nodes_in_group("character"):
		var cname: String = c.name
		var scene: String = ""
		if EntityData.fixed_characters.has(cname):
			scene = EntityData.fixed_characters[cname].get("scene", "")
		else:
			for npc in EntityData.random_npcs.get(MapRegistry.current_map_id, []):
				if npc.get("name", "") == cname:
					scene = npc.get("scene", "")
					break
		if scene == "":
			continue
		var facing: String = "down"
		if "facing_direction" in c:
			facing = c.facing_direction
		list.append([cname, scene, c.global_position.x, c.global_position.y, facing])
	rpc("sync_npcs", list)

@rpc("any_peer", "unreliable")
func sync_npcs(list: Array) -> void:
	if not is_client():
		return
	var seen := {}
	for entry in list:
		if entry.size() < 5:
			continue
		var cname: String = entry[0]
		var scene: String = entry[1]
		var pos := Vector2(float(entry[2]), float(entry[3]))
		var facing: String = entry[4]
		seen[cname] = true
		if not remote_npcs.has(cname):
			remote_npcs[cname] = {"name": cname, "scene": scene, "pos": pos, "facing": facing, "node": null}
			_create_remote_body(cname, scene, pos, _npc_container(), remote_npcs[cname])
		else:
			remote_npcs[cname]["pos"] = pos
			remote_npcs[cname]["facing"] = facing
	# 清理房主端已消失的 NPC 副本（如地图切换后）
	for cname in remote_npcs.keys():
		if not seen.has(cname):
			if remote_npcs[cname]["node"] != null and is_instance_valid(remote_npcs[cname]["node"]):
				remote_npcs[cname]["node"].queue_free()
			remote_npcs.erase(cname)

# ================= 对话同步 =================
# 客户端：请求与某 NPC 对话（由 DialogManager 调用）
func request_dialog(npc_name: String) -> void:
	if is_client():
		rpc_id(1, "request_dialog_rpc", npc_name)

@rpc("any_peer", "reliable")
func request_dialog_rpc(npc_name: String) -> void:
	var from := multiplayer.get_remote_sender_id()
	if not players.has(from):
		return
	var proxy = players[from].get("node")
	if proxy == null or not is_instance_valid(proxy):
		return
	var npc_node = null
	for c in get_tree().get_nodes_in_group("character"):
		if c.name == npc_name:
			npc_node = c
			break
	if npc_node == null:
		return
	var dm = get_node_or_null("/root/DialogManager")
	if dm and dm.dialog_service:
		dm.dialog_service.try_start_conversation(proxy, npc_node)
		print("[Network] %s 请求与 %s 对话" % [players[from].get("name", ""), npc_name])

# 房主：把生成的对话广播给所有客户端（由 DialogManager 生成回调里调用）
func broadcast_dialog(speaker_name: String, dialog_text: String) -> void:
	if is_host():
		rpc("show_remote_dialog", speaker_name, dialog_text)

@rpc("any_peer", "reliable")
func show_remote_dialog(speaker_name: String, dialog_text: String) -> void:
	if not is_client():
		return
	var speaker_node = null
	for c in get_tree().get_nodes_in_group("character"):
		if c.name == speaker_name:
			speaker_node = c
			break
	if speaker_node == null:
		# 可能是远端玩家
		for id in remote_players:
			if String(remote_players[id].get("name", "")) == speaker_name:
				speaker_node = remote_players[id].get("node")
				break
	if speaker_node == null:
		return
	var bubble_scene = preload("res://scene/ui/DialogBubble.tscn")
	var bubble = bubble_scene.instantiate()
	get_tree().root.add_child(bubble)
	bubble.target_node = speaker_node
	bubble.show_dialog(dialog_text)

# ================= 场景就绪（TianbaoCity._ready 调用） =================
func on_scene_ready() -> void:
	if is_client():
		_ensure_containers()
		register_self()
	elif is_host():
		_ensure_containers()

# 客户端注册后，主循环内定时上报位置
func _process(delta: float) -> void:
	if mode == Mode.SINGLE:
		return
	_pos_report_timer += delta
	if is_client() and _pos_report_timer >= POS_REPORT_INTERVAL:
		_pos_report_timer = 0.0
		report_my_position()
	if is_host():
		_player_broadcast_timer += delta
		_npc_broadcast_timer += delta
		if _player_broadcast_timer >= PLAYER_BROADCAST_INTERVAL:
			_player_broadcast_timer = 0.0
			broadcast_players()
		if _npc_broadcast_timer >= NPC_BROADCAST_INTERVAL:
			_npc_broadcast_timer = 0.0
			broadcast_npcs()

# ================= 容器与副本 =================
var _players_container: Node = null
var _npcs_container: Node = null

func _ensure_containers() -> void:
	var scene = get_tree().current_scene
	if scene == null:
		return
	_players_container = scene.get_node_or_null("NetworkRemotePlayers")
	if _players_container == null:
		_players_container = Node2D.new()
		_players_container.name = "NetworkRemotePlayers"
		scene.add_child(_players_container)
	_npcs_container = scene.get_node_or_null("NetworkRemoteNPCs")
	if _npcs_container == null:
		_npcs_container = Node2D.new()
		_npcs_container.name = "NetworkRemoteNPCs"
		scene.add_child(_npcs_container)

func _player_container() -> Node:
	return _players_container

func _npc_container() -> Node:
	return _npcs_container

# 房主端为客户端玩家生成代理角色（remote 模式，位置由 report 驱动）
func _spawn_proxy(peer_id: int, p_name: String, p_scene: String, p_x: float, p_y: float) -> Node:
	_ensure_containers()
	var packed = load(p_scene)
	if packed == null:
		return null
	var inst = packed.instantiate()
	inst.name = p_name
	inst.add_to_group("character")
	# 角色场景根节点即挂 CharacterController.gd 的 CharacterBody2D，直接标记远端副本
	if inst.has_method("set_remote"):
		inst.set_remote(true)
	else:
		inst.set("is_remote", true)
	_players_container.add_child(inst)
	inst.global_position = Vector2(p_x, p_y)
	# 挂 RemoteSync 让它跟随 players[id] 缓存
	var sync = Node.new()
	sync.set_script(REMOTE_SYNC)
	sync.source = players[peer_id]
	inst.add_child(sync)
	# 注册玩家人设，让 NPC 对话时知道玩家身份
	if not EntityData.player_character.is_empty():
		var pc: Dictionary = EntityData.player_character
		CharacterPersonality.register_dynamic(p_name, {
			"position": pc.get("position", "嬴家子弟"),
			"personality": "年轻的嬴家家族子弟，初涉金道修行，对族中事务既敬畏又好奇。",
			"speaking_style": "年轻子弟的谈吐，带着几分朝气和拘谨。"
		})
	return inst

# 客户端：创建远端玩家 / NPC 显示副本（remote 模式 + RemoteSync 插值）
func _create_remote_body(p_name: String, p_scene: String, p_pos: Vector2, container: Node, source: Dictionary) -> void:
	if container == null:
		return
	var packed = load(p_scene)
	if packed == null:
		return
	var inst = packed.instantiate()
	inst.name = p_name
	inst.add_to_group("character")
	# 角色场景根节点即挂 CharacterController.gd 的 CharacterBody2D，直接标记远端副本
	if inst.has_method("set_remote"):
		inst.set_remote(true)
	else:
		inst.set("is_remote", true)
	container.add_child(inst)
	inst.global_position = p_pos
	var sync = Node.new()
	sync.set_script(REMOTE_SYNC)
	sync.source = source
	inst.add_child(sync)
	source["node"] = inst
