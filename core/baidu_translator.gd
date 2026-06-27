class_name BaiduTranslator
extends Node

# ── 百度翻译 API 适配器 ──
#
# 对接 https://fanyi-api.baidu.com/api/trans/vip/translate
# 通用翻译 API（标准版 / 尊享版）

signal batch_completed(results: Dictionary)  # {index: {"src": "...", "dst": "..."}}
signal batch_error(message: String)

const API_URL := "https://fanyi-api.baidu.com/api/trans/vip/translate"

var _app_id: String = ""
var _secret_key: String = ""
var _request_interval: float = 1.0

var _http: HTTPRequest
var _last_request_time: float = 0

# 当前批量上下文
var _pending_count: int = 0
var _pending_texts: Array[String] = []


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func configure(app_id: String, secret_key: String, interval: float) -> void:
	_app_id = app_id
	_secret_key = secret_key
	_request_interval = maxf(interval, 0.5)


# ── 批量翻译 ──
# texts: 待翻译文本数组，每条将被 \n 合并后一次 API 请求
func translate_batch(texts: Array[String]) -> void:
	if texts.is_empty():
		batch_completed.emit({})
		return

	if _app_id.is_empty() or _secret_key.is_empty():
		batch_error.emit("百度翻译未配置")
		return

	# 限速：距离上次请求不足间隔时等待
	var elapsed := Time.get_unix_time_from_system() - _last_request_time
	if elapsed < _request_interval:
		await get_tree().create_timer(_request_interval - elapsed).timeout

	_pending_texts = texts
	_pending_count = texts.size()

	# 用 \n 拼接，百度 API 支持一次性翻译多条
	var query := "\n".join(texts)
	var salt := str(Time.get_unix_time_from_system())
	var raw := _app_id + query + salt + _secret_key
	var sign := raw.md5_text()

	var body := "q=%s&from=en&to=zh&appid=%s&salt=%s&sign=%s" % [
		_uri_encode(query),
		_app_id,
		salt,
		sign
	]

	var headers := ["Content-Type: application/x-www-form-urlencoded"]
	var err := _http.request(API_URL, headers, HTTPClient.METHOD_POST, body)

	_last_request_time = Time.get_unix_time_from_system()

	if err != OK:
		batch_error.emit("HTTP 请求失败 (code=%d)" % err)


func _on_request_completed(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		batch_error.emit("HTTP %d" % code)
		return

	var json := JSON.new()
	var parse_err := json.parse(body.get_string_from_utf8())
	if parse_err != OK:
		batch_error.emit("JSON 解析失败")
		return

	var data = json.data
	if not (data is Dictionary):
		batch_error.emit("响应格式异常")
		return

	# 检查百度 API 报错码
	if data.has("error_code"):
		var err_msg := str(data.get("error_msg", "未知错误"))
		batch_error.emit("百度 API 错误(%s): %s" % [data["error_code"], err_msg])
		return

	var trans_result = data.get("trans_result", [])
	if not (trans_result is Array) or trans_result.is_empty():
		batch_error.emit("翻译结果为空")
		return

	# 构建结果字典
	var results := {}
	for i in trans_result.size():
		var item = trans_result[i]
		if item is Dictionary:
			results[i] = {
				"src": item.get("src", ""),
				"dst": item.get("dst", "")
			}

	batch_completed.emit(results)


# ── 工具 ──

func _uri_encode(text: String) -> String:
	# RFC 3986 百分比编码
	var result := ""
	for c in text:
		var code := c.unicode_at(0)
		# 不编码的字符：字母、数字、- . _ ~
		if (code >= 48 and code <= 57) or \
		   (code >= 65 and code <= 90) or \
		   (code >= 97 and code <= 122) or \
		   code == 45 or code == 46 or code == 95 or code == 126:
			result += c
		else:
			var bytes := c.to_utf8_buffer()
			for b in bytes:
				result += "%%%02X" % b
	return result
