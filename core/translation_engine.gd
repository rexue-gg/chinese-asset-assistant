class_name TranslationEngine
extends Node

# ── 翻译引擎调度 ──
# 协调：术语保护 → 翻译 → 术语还原
# 支持 Baidu / AI 两种引擎

signal batch_translated(results: Dictionary)  # {index: {"src": "...", "dst": "..."}}
signal translate_error(message: String)

var _settings: PluginSettings
var _glossary: Glossary
var _baidu: BaiduTranslator
var _ai: AITranslator

var _last_request_time: float = 0
const MIN_INTERVAL: float = 1.0  # QPS=1


func configure(settings: PluginSettings) -> void:
	_settings = settings
	_glossary = Glossary.new(settings.glossary_terms)

	# 百度翻译
	_baidu = BaiduTranslator.new()
	add_child(_baidu)
	_baidu.configure(settings.baidu_app_id, settings.baidu_secret_key, settings.request_interval)
	_baidu.batch_completed.connect(_on_baidu_completed)
	_baidu.batch_error.connect(_on_baidu_error)

	# AI 翻译
	_ai = AITranslator.new()
	add_child(_ai)
	_ai.configure(settings.ai_api_url, settings.ai_api_key, settings.ai_model, settings.ai_temperature, settings.ai_max_tokens)
	_ai.batch_completed.connect(_on_ai_completed)
	_ai.batch_error.connect(_on_ai_error)


# ── 翻译入口 ──
# texts: 需要翻译的字符串数组（当前为资产标题）
func translate(texts: Array[String]) -> void:
	if texts.is_empty():
		batch_translated.emit({})
		return

	# 1. 术语保护（根据配置决定是否启用）
	var protected_texts: Array[String] = []
	protected_texts.resize(texts.size())

	var use_protection := _settings.glossary_protect_title

	for i in texts.size():
		if use_protection:
			protected_texts[i] = _glossary.protect(texts[i])
		else:
			protected_texts[i] = texts[i]

	# 2. 限速：QPS=1
	var elapsed := Time.get_unix_time_from_system() - _last_request_time
	if elapsed < MIN_INTERVAL:
		await get_tree().create_timer(MIN_INTERVAL - elapsed).timeout

	# 3. 调度到对应引擎
	_last_request_time = Time.get_unix_time_from_system()
	match _settings.translation_engine:
		"baidu":
			_baidu.translate_batch(protected_texts)
		"ai":
			_ai.translate_batch(protected_texts)
		_:
			translate_error.emit("未知翻译引擎: %s" % _settings.translation_engine)

	# 保存本次是否使用了保护（供回调用）
	_was_protected = use_protection


# 记录本次翻译是否应用了术语保护
var _was_protected: bool = true


# ── 百度回调 ──

func _on_baidu_completed(results: Dictionary) -> void:
	# 3. 术语还原（仅当本次应用了保护时执行）
	var restored := {}
	for idx in results:
		var item = results[idx]
		restored[idx] = {
			"src": item["src"],
			"dst": _glossary.restore(item["dst"]) if _was_protected else item["dst"]
		}

	batch_translated.emit(restored)


func _on_baidu_error(message: String) -> void:
	translate_error.emit(message)


# ── AI 回调 ──

func _on_ai_completed(results: Dictionary) -> void:
	var restored := {}
	for idx in results:
		var item = results[idx]
		restored[idx] = {
			"src": item["src"],
			"dst": _glossary.restore(item["dst"]) if _was_protected else item["dst"]
		}

	batch_translated.emit(restored)


func _on_ai_error(message: String) -> void:
	translate_error.emit(message)
