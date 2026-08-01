extends Node
## ServerManager.gd - 服务器体系（Autoload，房主即服务器 P2P）
## - 服务器 ID：S + 6 位（去除易混字符 0O1I）
## - 免费额度：每台机器第 1 个服务器免费（user://server_quota.cfg），此后需付费（内测暂不开放）
## - 局域网发现：UDP 广播 40001 端口。房主响应 PONG（名称|ID|IP|端口|人数|上限）
## - 容量：MAX_PLAYERS（当前 P2P 房主权威架构建议上限，超员拒绝）

signal server_created(server_name: String, server_id: String, port: int)
signal servers_found(list: Array)

const DISCOVERY_PORT := 40001
const PING_MSG := "WD_PING"
const PONG_PREFIX := "WD_PONG|"
const QUOTA_FILE := "user://server_quota.cfg"
const MAX_PLAYERS := 8

var _udp_server: UDPServer = null
var _discovering := false
var _server_name := ""
var _server_id := ""
var _server_port := 0

# ================= 服务器 ID =================
func generate_server_id() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var s := "S"
	for i in 6:
		s += chars[rng.randi_range(0, chars.length() - 1)]
	return s

# 校验服务器 ID 格式（S + 6 位）
func is_valid_server_id(id: String) -> bool:
	var i := id.strip_edges().to_upper()
	return i.length() == 7 and i.begins_with("S")

# ================= 免费额度 =================
# 尝试创建服务器（额度校验），成功返回 ok
func try_consume_quota() -> Dictionary:
	var quota := _load_quota()
	if int(quota.get("created", 0)) >= 1:
		return {"ok": false, "msg": "第 1 个服务器免费已用完\n内测期间每台机器限开 1 个服务器，后续开服功能敬请期待"}
	quota["created"] = int(quota.get("created", 0)) + 1
	_save_quota(quota)
	return {"ok": true, "msg": "第 1 个服务器免费开通"}

func _load_quota() -> Dictionary:
	if FileAccess.file_exists(QUOTA_FILE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(QUOTA_FILE))
		if data is Dictionary:
			return data
	return {"created": 0}

func _save_quota(quota: Dictionary) -> void:
	var f := FileAccess.open(QUOTA_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(quota))
		f.close()

# ================= 局域网发现（房主侧） =================
func start_discovery(server_name: String, server_id: String, port: int) -> void:
	stop_discovery()
	_server_name = server_name
	_server_id = server_id
	_server_port = port
	_udp_server = UDPServer.new()
	var err := _udp_server.listen(DISCOVERY_PORT)
	if err != OK:
		push_warning("[Server] 发现端口 %d 被占用，局域网自动发现不可用（可直接输 IP 加入）" % DISCOVERY_PORT)
		_udp_server = null
		return
	set_process(true)
	_discovering = true
	print("[Server] 服务器发现已启动（UDP %d），服务器 ID：%s" % [DISCOVERY_PORT, server_id])

func stop_discovery() -> void:
	if _udp_server != null:
		_udp_server.stop()
		_udp_server = null
	_discovering = false
	set_process(false)

func _process(_delta: float) -> void:
	if not _discovering or _udp_server == null:
		return
	_udp_server.poll()
	while _udp_server.is_connection_available():
		var peer := _udp_server.take_connection()
		if peer.get_available_packet_count() > 0:
			var data: PackedByteArray = peer.get_packet()
			if data.get_string_from_utf8() == PING_MSG:
				var players := NetworkManager.players.size() + 1  # 含房主自己
				var pong := "%s%s|%s|%s|%d|%d" % [PONG_PREFIX, _server_name, _server_id, _local_ip(), _server_port, players, MAX_PLAYERS]
				peer.put_packet(pong.to_utf8_buffer())
		peer.close()

# ================= 局域网发现（客户端侧） =================
# 广播查询附近服务器，timeout 秒后返回列表
func discover(timeout := 1.5) -> Array:
	var results: Array = []
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	if udp.bind(0) != OK:
		return results
	udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	udp.put_packet(PING_MSG.to_utf8_buffer())
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(timeout * 1000):
		while udp.get_available_packet_count() > 0:
			var data: PackedByteArray = udp.get_packet()
			var txt := data.get_string_from_utf8()
			if txt.begins_with(PONG_PREFIX):
				var parts := txt.split("|")
				if parts.size() >= 6:
					results.append({
						"name": parts[1],
						"id": parts[2],
						"ip": parts[3],
						"port": int(parts[4]),
						"players": int(parts[5]),
						"max": int(parts[6]) if parts.size() > 6 else MAX_PLAYERS,
					})
		OS.delay_msec(40)
	udp.close()
	servers_found.emit(results)
	return results

func _local_ip() -> String:
	for addr in IP.get_local_addresses():
		if not addr.begins_with("127.") and not addr.begins_with("::"):
			return addr
	return "127.0.0.1"
