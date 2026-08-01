extends Node
## AuthServerSmoke.gd - 手机号登录 + 短信 + 服务器体系冒烟
## 验证：手机号一键登录 / 演示验证码 / 验证码校验 / 服务器ID / 免费额度 / 场景可加载

var _fails := 0

func _ready() -> void:
	await get_tree().process_frame
	_check("手机号登录（首次自动注册）", _t_phone_login())
	_check("重复登录返回同一账号", _t_phone_login_twice())
	_check("演示验证码发送与校验", await _t_sms_demo())
	_check("验证码错误应拒绝", _t_sms_wrong())
	_check("服务器 ID 格式", _t_server_id())
	_check("免费额度：第 1 个免费、第 2 个拒绝", _t_quota())
	_check("LoginScene 可加载", await _t_load_scene("res://scene/ui/LoginScene.tscn"))
	_check("MainMenu 可加载", await _t_load_scene("res://scene/ui/MainMenu.tscn"))
	if _fails == 0:
		print("AUTHSERVER PASS")
		get_tree().quit(0)
	else:
		print("AUTHSERVER FAIL %d" % _fails)
		get_tree().quit(1)

func _check(name: String, ok: bool) -> void:
	print("  %s %s" % ["[OK]" if ok else "[FAIL]", name])
	if not ok:
		_fails += 1

func _t_phone_login() -> bool:
	var r := AccountManager.login_by_phone("13800001111")
	if not r.get("ok", false):
		return false
	return AccountManager.account_id() == "phone_13800001111"

func _t_phone_login_twice() -> bool:
	AccountManager.logout()
	var r := AccountManager.login_by_phone("13800001111")
	return r.get("ok", false) and AccountManager.account_id() == "phone_13800001111"

func _t_sms_demo() -> bool:
	var got: Array = []
	SmsManager.code_sent.connect(func(_p: String, ok: bool, _m: String, dc: String): got.append([ok, dc]))
	AccountManager.logout()
	SmsManager.send_code("13800002222")
	await get_tree().process_frame
	if got.is_empty():
		return false
	if not got[0][0] or str(got[0][1]).length() != 6:
		return false
	return SmsManager.verify_code("13800002222", str(got[0][1]))

func _t_sms_wrong() -> bool:
	return not SmsManager.verify_code("13800002222", "000000")

func _t_server_id() -> bool:
	var id := ServerManager.generate_server_id()
	return id.length() == 7 and id.begins_with("S") and ServerManager.is_valid_server_id(id) \
		and not ServerManager.is_valid_server_id("S1234567")

func _t_quota() -> bool:
	# 清理额度记录，避免受历史影响
	var f := FileAccess.open("user://server_quota.cfg", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"created": 0}))
		f.close()
	var r1 := ServerManager.try_consume_quota()
	var r2 := ServerManager.try_consume_quota()
	return r1.get("ok", false) and not r2.get("ok", false)

func _t_load_scene(path: String) -> bool:
	var packed := load(path)
	if packed == null:
		return false
	var inst = packed.instantiate()
	get_tree().root.add_child(inst)
	await get_tree().process_frame
	var ok := inst != null
	inst.queue_free()
	await get_tree().process_frame
	return ok
