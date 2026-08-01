extends RefCounted
class_name WeChatAuth
## WeChatAuth.gd - 微信登录（正式版，真微信 OAuth）
## 微信开放平台「网站应用」扫码登录流程：
##   1) 游戏生成授权 URL → 系统浏览器打开 → 用户扫码并确认
##   2) 微信回调到服务器回调页（redirect_uri），携带 code
##   3) 服务器用 code + AppSecret 换取 openid（GET https://api.weixin.qq.com/sns/oauth2/access_token）
##   4) 游戏轮询服务器（或 WebSocket 推送）拿到 openid → AccountManager.bind_wechat(openid)
## 配置：settings.cfg 的 wechat_appid / wechat_secret / wechat_callback（SettingsManager 读取）。
## 当前阶段：AppID 由用户申请中（wechat_configured()==false）→ 登录界面走「本地过渡绑定」；
## 拿到 AppID 后填入 settings.cfg 并部署回调页，即可开启真微信扫码。

# 微信开放平台网站应用扫码授权地址
const OAUTH_AUTHORIZE := "https://open.weixin.qq.com/connect/qrconnect"
# 换取 openid 的接口（服务器端调用，secret 不能放客户端）
const ACCESS_TOKEN_URL := "https://api.weixin.qq.com/sns/oauth2/access_token"

# 微信配置是否就绪（有 AppID + 回调地址）
static func configured() -> bool:
	var s := _settings()
	var appid := str(s.get("wechat_appid", "")).strip_edges()
	var cb := str(s.get("wechat_callback", "")).strip_edges()
	return appid != "" and cb != ""

# 生成扫码授权 URL（未配置返回空串）
static func authorize_url() -> String:
	if not configured():
		return ""
	var s := _settings()
	var appid := str(s.get("wechat_appid", "")).strip_edges()
	var cb := str(s.get("wechat_callback", "")).strip_edges()
	return "%s?appid=%s&redirect_uri=%s&response_type=code&scope=snsapi_login&state=guzhen_%d" % [
		OAUTH_AUTHORIZE, appid, cb.uri_encode(), int(Time.get_unix_time_from_system())]

# 启动扫码登录：已配置 → 打开浏览器；未配置 → 返回错误提示（调用方应走本地过渡绑定）
static func start_oauth() -> Dictionary:
	if not configured():
		return {"ok": false, "msg": "微信登录待接入：需在 settings.cfg 配置微信开放平台 AppID/回调地址"}
	var url := authorize_url()
	if url == "":
		return {"ok": false, "msg": "微信登录配置不完整"}
	OS.shell_open(url)
	return {"ok": true, "msg": "请在打开的微信扫码页面完成授权", "url": url}

# 运行时读取设置（避免编译期依赖 autoload 全局名，headless 脚本模式亦可编译）
static func _settings() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return {}
	var sm := tree.root.get_node_or_null("SettingsManager")
	return sm.current_settings if sm else {}
