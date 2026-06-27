class_name AITranslator
extends Node

# ── AI 模型翻译适配器 ──
#
# 对接任意 OpenAI-compatible Chat Completion API
# 将所有文本用 \n 拼接为一条请求，逐行翻译后还原

signal batch_completed(results: Dictionary)  # {index: {"src": "...", "dst": "..."}}
signal batch_error(message: String)

var _api_url: String = ""
var _api_key: String = ""
var _model: String = ""
var _temperature: float = 0.3
var _max_tokens: int = 512

var _http: HTTPRequest
var _pending_texts: Array[String] = []


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func configure(api_url: String, api_key: String, model: String, temperature: float, max_tokens: int) -> void:
	_api_url = api_url
	_api_key = api_key
	_model = model
	_temperature = temperature
	_max_tokens = max_tokens


# ── 批量翻译 ──
# texts: 待翻译文本数组，用 \n 拼接为一条请求，让模型逐行翻译
func translate_batch(texts: Array[String]) -> void:
	if texts.is_empty():
		batch_completed.emit({})
		return

	if _api_url.is_empty() or _api_key.is_empty():
		batch_error.emit("AI 翻译未配置")
		return

	_pending_texts = texts

	var system_prompt := "You are a professional translator. Translate each line of the following English text to Chinese. Return only the translations, one per line, preserving the original line count. Do not add explanations or extra text."

	var query := "\n".join(texts)

	var request_body := JSON.stringify({
		model = _model,
		messages = [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": query}
		],
		temperature = _temperature,
		max_tokens = mini(_max_tokens * max(texts.size(), 1), 4096)
	})

	var headers := [
		"Content-Type: application/json",
		"Authorization: Bearer %s" % _api_key
	]

	var err := _http.request(_api_url, headers, HTTPClient.METHOD_POST, request_body)
	if err != OK:
		batch_error.emit("HTTP 请求失败 (code=%d)" % err)


func _on_request_completed(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var body_str := body.get_string_from_utf8()

	if code != 200:
		# 截取前 200 字符用于调试
		var snippet := body_str.left(200).strip_edges()
		batch_error.emit("HTTP %d%s" % [code, (": " + snippet) if not snippet.is_empty() else ""])
		return

	var json := JSON.new()
	var parse_err := json.parse(body_str)
	if parse_err != OK:
		batch_error.emit("JSON 解析失败")
		return

	var data = json.data
	if not (data is Dictionary):
		batch_error.emit("响应格式异常")
		return

	if data.has("error"):
		var msg = data["error"]
		if msg is Dictionary:
			msg = msg.get("message", str(msg))
		batch_error.emit("AI API 错误: %s" % msg)
		return

	if not data.has("choices") or not (data["choices"] is Array) or data["choices"].is_empty():
		batch_error.emit("AI 响应无 choices")
		return

	var content: String = data["choices"][0].get("message", {}).get("content", "")
	var lines := content.split("\n", false)

	var results := {}
	for i in _pending_texts.size():
		var translated := lines[i].strip_edges() if i < lines.size() else _pending_texts[i]
		results[i] = {
			"src": _pending_texts[i],
			"dst": translated
		}

	batch_completed.emit(results)
