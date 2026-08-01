extends Node
## AccountManager.gd - 账号系统（Autoload，正式版）
## 手机号一键登录（验证码由 SmsManager 校验，本地账号库 user://accounts.cfg）：
##   手机号即账号（id=phone_+手机号），首次登录自动注册，之后自动登录。
## 用途：联机身份识别——房主按 account_id 区分玩家（NetworkManager 接入）。

signal account_changed(account: Dictionary)

const ACCOUNTS_FILE := "user://accounts.cfg"

# 账号库结构：{"accounts": {"id": {"id","name","wechat"}}, "last_account": "id"}
var _store: Dictionary = {}
var current_account: Dictionary = {}   # {"id","name","wechat","login_time"}

func _ready() -> void:
	_load()
	_restore_last()
	print("[AccountManager] 账号系统已初始化，当前账号：", display_name())

# ================= 查询 =================
func is_logged_in() -> bool:
	return not current_account.is_empty()

func account_id() -> String:
	return str(current_account.get("id", ""))

func account_name() -> String:
	return str(current_account.get("name", ""))

# 当前账号显示名（联机/UI 用）：手机号脱敏
func display_name() -> String:
	if current_account.is_empty():
		return "未登录"
	return _mask_phone(str(current_account.get("name", "无名")))

# ================= 手机号一键登录 =================
# 手机号 + 验证码登录（验证码已由 SmsManager 校验通过后调用）
func login_by_phone(phone: String) -> Dictionary:
	var p := phone.strip_edges()
	var id := "phone_" + p
	if _store["accounts"].has(id):
		var acc: Dictionary = _store["accounts"][id]
		_store["last_account"] = id
		_save()
		_set_current(acc)
		return {"ok": true, "msg": "欢迎回来，" + _mask_phone(p), "account": acc}
	# 首次登录：自动注册（手机号即账号）
	var acc := {"id": id, "name": p, "wechat": ""}
	_store["accounts"][id] = acc
	_store["last_account"] = id
	_save()
	_set_current(acc)
	return {"ok": true, "msg": "登录成功，欢迎来到天宝城", "account": acc}

# 退出登录
func logout() -> void:
	current_account = {}
	account_changed.emit(current_account)

# ================= 微信绑定 =================
# 绑定微信标识到当前账号（真微信=openid；过渡模式=微信号文本）
func bind_wechat(wechat_id: String) -> Dictionary:
	if current_account.is_empty():
		return {"ok": false, "msg": "请先登录账号，再绑定微信"}
	var wid := wechat_id.strip_edges()
	if wid == "":
		return {"ok": false, "msg": "微信标识不能为空"}
	var owner := _find_by_wechat(wid)
	if owner != "" and owner != current_account["id"]:
		return {"ok": false, "msg": "该微信已绑定其它账号"}
	current_account["wechat"] = wid
	_store["accounts"][current_account["id"]]["wechat"] = wid
	_save()
	account_changed.emit(current_account)
	return {"ok": true, "msg": "微信绑定成功"}

# 解除微信绑定
func unbind_wechat() -> Dictionary:
	if str(current_account.get("wechat", "")) == "":
		return {"ok": false, "msg": "当前账号未绑定微信"}
	current_account["wechat"] = ""
	_store["accounts"][current_account["id"]]["wechat"] = ""
	_save()
	account_changed.emit(current_account)
	return {"ok": true, "msg": "已解除微信绑定"}

# ================= 内部 =================
func _find_by_wechat(wid: String) -> String:
	for id in _store["accounts"]:
		if str(_store["accounts"][id].get("wechat", "")) == wid:
			return id
	return ""

func _mask_phone(phone: String) -> String:
	if phone.length() != 11 or not phone.is_valid_int():
		return phone
	return phone.substr(0, 3) + "****" + phone.substr(7)

func _set_current(acc: Dictionary) -> void:
	current_account = acc.duplicate()
	current_account["login_time"] = Time.get_datetime_string_from_system()
	account_changed.emit(current_account)

func _load() -> void:
	_store = {"accounts": {}, "last_account": ""}
	if FileAccess.file_exists(ACCOUNTS_FILE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(ACCOUNTS_FILE))
		if data is Dictionary:
			_store = data
	if not _store.has("accounts") or not (_store["accounts"] is Dictionary):
		_store["accounts"] = {}
	if not _store.has("last_account"):
		_store["last_account"] = ""

func _restore_last() -> void:
	var id := str(_store.get("last_account", ""))
	if id != "" and _store["accounts"].has(id):
		_set_current(_store["accounts"][id])

func _save() -> void:
	var f := FileAccess.open(ACCOUNTS_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_store))
		f.close()
