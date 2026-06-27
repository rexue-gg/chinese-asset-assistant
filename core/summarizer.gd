class_name Summarizer
extends Node

# ── AI 资产总结生成器 ──
#
# 对单个资产调用 AI API 生成中文关键词和简要说明
# 输出 JSON: {"keywords": [...], "brief": "..."}

signal summarize_completed(asset_id: int, keywords: Array, brief: String)
signal summarize_error(asset_id: int, message: String)
signal interpret_completed(asset_id: int, text: String)
signal interpret_error(asset_id: int, message: String)

var _http: HTTPRequest
var _pending_asset_id: int
var _is_interpret_mode: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


# ── 发起总结请求 ──
# asset: 待总结的资产
# settings: 读取 AI API 配置
func summarize(asset: AssetModel, settings: PluginSettings) -> void:
	_is_interpret_mode = false
	_pending_asset_id = asset.id

	if settings.ai_api_url.is_empty() or settings.ai_api_key.is_empty():
		summarize_error.emit(asset.id, "AI 翻译未配置，请在设置中填写 API 地址和 Key")
		return

	# 构建 Prompt
	var prompt := "You are a Godot engine expert. Analyze the following Godot Engine asset and provide a Chinese summary.\n\n"
	prompt += "Asset Title: %s\n" % asset.title
	prompt += "Category: %s\n" % asset.category_name
	prompt += "Description: %s\n\n" % asset.description
	prompt += "Respond in JSON format only (no markdown, no extra text):\n"
	prompt += '{"keywords": ["3-5 relevant Chinese keywords"], "brief": "One-sentence Chinese summary of what this asset does."}'

	var body_request := JSON.stringify({
		model = settings.ai_model if not settings.ai_model.is_empty() else "gpt-3.5-turbo",
		messages = [
			{"role": "system", "content": "You are a Godot engine technical expert. Always respond in valid JSON only."},
			{"role": "user", "content": prompt}
		],
		temperature = settings.ai_temperature,
		max_tokens = 512
	})

	var headers := [
		"Content-Type: application/json",
		"Authorization: Bearer %s" % settings.ai_api_key
	]

	var err := _http.request(settings.ai_api_url, headers, HTTPClient.METHOD_POST, body_request)
	if err != OK:
		summarize_error.emit(asset.id, "HTTP 请求失败 (code=%d)" % err)


# ── AI 智能解读 —— 收集资料，深度分析资产，输出中文解读 ──

func interpret(asset: AssetModel, settings: PluginSettings) -> void:
	_is_interpret_mode = true
	_pending_asset_id = asset.id

	if settings.ai_api_url.is_empty() or settings.ai_api_key.is_empty():
		interpret_error.emit(asset.id, "AI 未配置，请在设置中填写 API 地址和 Key")
		return

	var desc_text := asset.description
	if desc_text.is_empty():
		desc_text = asset.short_description

	var prompt := "你是 Godot 游戏引擎专家。请根据以下 Godot 资产信息进行详细的中文分析和解读。\n\n"
	prompt += "资产名称：%s\n" % asset.title
	prompt += "作者：%s\n" % asset.author_name
	prompt += "分类：%s\n" % asset.category_name
	prompt += "许可证：%s\n" % asset.license
	prompt += "版本：%s\n" % asset.version
	prompt += "评分：%.1f / 5.0\n" % asset.rating
	prompt += "下载量：%d\n\n" % asset.download_count
	prompt += "英文描述：\n%s\n\n" % desc_text
	prompt += "请用中文输出，内容应包含以下几部分（如信息足够）：\n"
	prompt += "1. **功能概述** — 这个资产的主要用途是什么\n"
	prompt += "2. **核心特性** — 主要功能和亮点\n"
	prompt += "3. **使用说明** — 基本的使用方法\n"
	prompt += "4. **适用场景** — 适合在什么情况下使用\n\n"
	prompt += "重要要求：\n"
	prompt += "- 如果某些信息是根据上下文推测而非确定，请明确标注「推测」\n"
	prompt += "- 如果提供的资产信息太少，无法做出有意义的分析，请直接回复「已知信息太少，很抱歉，未能提供帮助！」并跳过后续分析\n"
	prompt += "- 请用 Markdown 格式输出，清晰分段\n\n"
	prompt += "在分析内容**之后**，单独输出以下摘要 JSON（不要 markdown 包裹）：\n"
	prompt += "---SUMMARY_START---\n"
	prompt += '{"keywords": ["3-5个中文关键词", "概括资产主要功能"], "brief": "一句话中文简介"}\n'
	prompt += "---SUMMARY_END---"

	var body_request := JSON.stringify({
		model = settings.ai_model if not settings.ai_model.is_empty() else "gpt-3.5-turbo",
		messages = [
			{"role": "system", "content": "你是 Godot 引擎技术专家。请用中文输出详细的分析解读，使用 Markdown 格式。"},
			{"role": "user", "content": prompt}
		],
		temperature = settings.ai_temperature,
		max_tokens = 2048
	})

	var headers := [
		"Content-Type: application/json",
		"Authorization: Bearer %s" % settings.ai_api_key
	]

	var err := _http.request(settings.ai_api_url, headers, HTTPClient.METHOD_POST, body_request)
	if err != OK:
		interpret_error.emit(asset.id, "HTTP 请求失败 (code=%d)" % err)


func _on_request_completed(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var asset_id := _pending_asset_id
	var was_interpret := _is_interpret_mode
	_is_interpret_mode = false  # 复位

	var body_str := body.get_string_from_utf8()
	var snippet := body_str.left(200).strip_edges()

	if code != 200:
		if was_interpret:
			interpret_error.emit(asset_id, "HTTP %d%s" % [code, (": " + snippet) if not snippet.is_empty() else ""])
		else:
			summarize_error.emit(asset_id, "HTTP %d%s" % [code, (": " + snippet) if not snippet.is_empty() else ""])
		return

	# 1. 解析 Chat Completion 响应
	var json := JSON.new()
	var parse_err := json.parse(body_str)
	if parse_err != OK:
		if was_interpret:
			interpret_error.emit(asset_id, "JSON 解析失败: %s" % json.err_msg)
		else:
			summarize_error.emit(asset_id, "JSON 解析失败: %s" % json.err_msg)
		return

	var wrapper = json.data
	if not (wrapper is Dictionary):
		if was_interpret:
			interpret_error.emit(asset_id, "响应不是 JSON 对象")
		else:
			summarize_error.emit(asset_id, "响应不是 JSON 对象")
		return

	if wrapper.has("error"):
		var msg = wrapper["error"]
		if msg is Dictionary:
			msg = msg.get("message", str(msg))
		if was_interpret:
			interpret_error.emit(asset_id, "AI API 错误: %s" % msg)
		else:
			summarize_error.emit(asset_id, "AI API 错误: %s" % msg)
		return

	if not wrapper.has("choices") or not (wrapper["choices"] is Array) or wrapper["choices"].is_empty():
		if was_interpret:
			interpret_error.emit(asset_id, "AI 响应无 choices")
		else:
			summarize_error.emit(asset_id, "AI 响应无 choices")
		return

	var content: String = wrapper["choices"][0].get("message", {}).get("content", "")
	if content.is_empty():
		if was_interpret:
			interpret_error.emit(asset_id, "AI 响应 content 为空")
		else:
			summarize_error.emit(asset_id, "AI 响应 content 为空")
		return

	# 智能解读模式：直接返回 content 文本
	if was_interpret:
		interpret_completed.emit(asset_id, content.strip_edges())
		return

	# 总结模式：从 content 中提取 JSON
	var raw := content.strip_edges()

	# 处理 AI 可能返回 markdown 代码块包裹的 JSON
	if raw.begins_with("```"):
		var start := raw.find("\n", raw.find("```")) + 1
		var end := raw.rfind("```")
		if start > 0 and end > start:
			raw = raw.substr(start, end - start)

	raw = raw.strip_edges()

	parse_err = json.parse(raw)
	if parse_err != OK:
		# 尝试在字符串中搜索 JSON 对象
		var brace_start := raw.find("{")
		var brace_end := raw.rfind("}")
		if brace_start >= 0 and brace_end > brace_start:
			raw = raw.substr(brace_start, brace_end - brace_start + 1)
			parse_err = json.parse(raw)

	if parse_err != OK:
		summarize_error.emit(asset_id, "JSON 解析失败: %s" % json.err_msg)
		return

	var data = json.data
	if not (data is Dictionary):
		summarize_error.emit(asset_id, "响应不是 JSON 对象")
		return

	var keywords: Array = data.get("keywords", [])
	var brief: String = str(data.get("brief", ""))

	if keywords.is_empty() and brief.is_empty():
		summarize_error.emit(asset_id, "响应中缺少 keywords 和 brief 字段")
		return

	summarize_completed.emit(asset_id, keywords, brief)
