extends Node
## SmsManager.gd - 手机验证码（腾讯云短信，Autoload）
## 配置（user://settings.cfg，登录页可填写）：
##   sms_secret_id / sms_secret_key / sms_sdk_app_id / sms_sign_name / sms_template_id
## 已配置 → 走腾讯云真实短信（TC3-HMAC-SHA256 签名直调 API）；
## 未配置 → 演示模式：验证码直接显示在登录界面，保证内测可跑。
## 验证码本地校验：5 分钟有效。

signal code_sent(phone: String, ok: bool, msg: String, demo_code: String)

const API_HOST := "sms.tencentcloudapi.com"
const API_URL := "https://sms.tencentcloudapi.com/"
const ACTION := "SendSms"
const API_VERSION := "2021-01-11"
const REGION := "ap-guangzhou"
const SERVICE := "sms"

var _pending: Dictionary = {}  # phone -> {"code": String, "expire": int}

var _crypto := Crypto.new()

# 是否已配置真实短信（密钥齐备）
func is_configured() -> bool:
	var s: Dictionary = SettingsManager.current_settings
	return str(s.get("sms_secret_id", "")).strip_edges() != "" \
		and str(s.get("sms_secret_key", "")).strip_edges() != "" \
		and str(s.get("sms_sdk_app_id", "")).strip_edges() != "" \
		and str(s.get("sms_sign_name", "")).strip_edges() != "" \
		and str(s.get("sms_template_id", "")).strip_edges() != ""

# 发送验证码（真实短信 / 演示模式）
func send_code(phone: String) -> void:
	if not _is_valid_phone(phone):
		code_sent.emit(phone, false, "手机号格式不正确（需 11 位大陆手机号）", "")
		return
	var code := str(randi_range(100000, 999999))
	_pending[phone] = {"code": code, "expire": Time.get_unix_time_from_system() + 300}
	if not is_configured():
		code_sent.emit(phone, true, "演示模式：验证码 %s（未配置短信服务，请看下方提示）" % code, code)
		return
	_send_tencent(phone, code)

# 校验验证码（登录时调用）
func verify_code(phone: String, code: String) -> bool:
	var phone_key := phone.strip_edges()
	var code_key := code.strip_edges()
	if not _pending.has(phone_key):
		return false
	var p: Dictionary = _pending[phone_key]
	if Time.get_unix_time_from_system() > int(p.get("expire", 0)):
		_pending.erase(phone_key)
		return false
	return str(p.get("code", "")) == code_key

func _is_valid_phone(phone: String) -> bool:
	var p := phone.strip_edges()
	return p.length() == 11 and p.is_valid_int() and p.begins_with("1")

# ================= 腾讯云 TC3-HMAC-SHA256 =================
func _send_tencent(phone: String, code: String) -> void:
	var s: Dictionary = SettingsManager.current_settings
	var secret_id := str(s.get("sms_secret_id", ""))
	var secret_key := str(s.get("sms_secret_key", ""))
	var payload := JSON.stringify({
		"PhoneNumberSet": ["+86" + phone],
		"SmsSdkAppId": str(s.get("sms_sdk_app_id", "")),
		"SignName": str(s.get("sms_sign_name", "")),
		"TemplateId": str(s.get("sms_template_id", "")),
		"TemplateParamSet": [code],
		"SessionContext": "",
	})
	var ts := str(Time.get_unix_time_from_system())
	var date := Time.get_datetime_string_from_system(true, true).substr(0, 10).replace("-", "")

	var canonical_headers := "content-type:application/json; charset=utf-8\nhost:" + API_HOST + "\n"
	var signed_headers := "content-type;host"
	var canonical_request := "POST\n/\n\n" + canonical_headers + "\n" + signed_headers + "\n" + _sha256_hex(payload)

	var credential_scope := date + "/" + SERVICE + "/tc3_request"
	var string_to_sign := "TC3-HMAC-SHA256\n" + ts + "\n" + credential_scope + "\n" + _sha256_hex(canonical_request)

	var secret_date := _hmac(("TC3" + secret_key).to_utf8_buffer(), date)
	var secret_service := _hmac(secret_date, SERVICE)
	var secret_signing := _hmac(secret_service, "tc3_request")
	var signature := _hmac(secret_signing, string_to_sign).hex_encode()

	var authorization := "TC3-HMAC-SHA256 Credential=" + secret_id + "/" + credential_scope \
		+ ", SignedHeaders=" + signed_headers + ", Signature=" + signature

	var http := HTTPRequest.new()
	add_child(http)
	var headers := [
		"Content-Type: application/json; charset=utf-8",
		"Host: " + API_HOST,
		"X-TC-Action: " + ACTION,
		"X-TC-Version: " + API_VERSION,
		"X-TC-Timestamp: " + ts,
		"X-TC-Region: " + REGION,
		"Authorization: " + authorization,
	]
	http.request_completed.connect(_on_sms_result.bind(phone, code, http))
	var err := http.request(API_URL, headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		code_sent.emit(phone, false, "短信请求发起失败（错误码 %d）" % err, "")
		http.queue_free()

func _on_sms_result(result: int, _code: int, _headers: PackedStringArray, body: PackedByteArray, phone: String, code: String, http: HTTPRequest) -> void:
	http.queue_free()
	var text := body.get_string_from_utf8()
	if result != HTTPRequest.RESULT_SUCCESS:
		code_sent.emit(phone, false, "短信发送失败：网络错误（%d）" % result, "")
		return
	var data = JSON.parse_string(text)
	# 腾讯云返回体：{"Response": {"Error": {"Code","Message"},"SendStatusSet":[...]}}
	var resp: Dictionary = data.get("Response", {}) if data is Dictionary else {}
	if resp.has("Error"):
		var err: Dictionary = resp.get("Error", {})
		code_sent.emit(phone, false, "短信发送失败：" + str(err.get("Code", "")) + " " + str(err.get("Message", "")), "")
		return
	code_sent.emit(phone, true, "验证码已发送至手机 %s（短信验证码 %s）" % [_mask(phone), code], "")

func _sha256_hex(s: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(s.to_utf8_buffer())
	return ctx.finish().hex_encode()

func _hmac(key: PackedByteArray, msg: String) -> PackedByteArray:
	return _crypto.hmac_digest(HashingContext.HASH_SHA256, key, msg.to_utf8_buffer())

func _mask(phone: String) -> String:
	if phone.length() != 11:
		return phone
	return phone.substr(0, 3) + "****" + phone.substr(7)
