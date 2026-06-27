class_name PluginSettings
extends RefCounted

# ── 运行时配置持久化 ──
# 存储路径：user://asset_zh_settings.cfg

const SETTINGS_FILE := "user://asset_zh_settings.cfg"

# 翻译 API
var translation_engine: String = "baidu"  # "baidu" | "ai"
var baidu_app_id: String = ""
var baidu_secret_key: String = ""
var request_interval: float = 1.0  # 秒

# AI 模型
var ai_api_url: String = "https://api.openai.com/v1/chat/completions"
var ai_api_key: String = ""
var ai_model: String = "gpt-3.5-turbo"
var ai_temperature: float = 0.3
var ai_max_tokens: int = 512

# 术语（运行时加载自 default_glossary.json + 用户自定义）
var glossary_terms: PackedStringArray = []

# 其他
var disable_translate: bool = false  # 禁止翻译（名称+描述）
var force_translate: bool = false  # 跳过缓存，强制翻译
var glossary_protect_title: bool = true  # 名称翻译时保护术语
var glossary_protect_body: bool = true  # 正文翻译时保护术语（预留）

# 连接测试状态（运行时，不持久化）
var baidu_test_ok: bool = true   # 默认可用，测试失败后设为 false
var ai_test_ok: bool = true      # 默认可用，测试失败后设为 false

var _config: ConfigFile


func _init() -> void:
	_config = ConfigFile.new()
	load_settings()


# ── 加载 / 保存 ──

func load_settings() -> void:
	# 先加载默认术语
	_load_default_glossary()

	var err := _config.load(SETTINGS_FILE)
	if err != OK:
		# 首次使用，用默认值
		save_settings()
		return

	# 翻译 API
	translation_engine = _config.get_value("translation", "engine", "baidu")
	baidu_app_id = _config.get_value("translation", "baidu_app_id", "")
	baidu_secret_key = _config.get_value("translation", "baidu_secret_key", "")
	request_interval = _config.get_value("translation", "request_interval", 1.0)

	# AI 模型
	ai_api_url = _config.get_value("ai", "api_url", "https://api.openai.com/v1/chat/completions")
	ai_api_key = _config.get_value("ai", "api_key", "")
	ai_model = _config.get_value("ai", "model", "gpt-3.5-turbo")
	ai_temperature = _config.get_value("ai", "temperature", 0.3)
	ai_max_tokens = _config.get_value("ai", "max_tokens", 512)

	# 术语
	var saved_terms := _config.get_value("glossary", "extra_terms", [])
	for t in saved_terms:
		if str(t) not in glossary_terms:
			glossary_terms.append(str(t))

	# 其他
	disable_translate = _config.get_value("other", "disable_translate", false)
	force_translate = _config.get_value("other", "force_translate", false)
	glossary_protect_title = _config.get_value("other", "glossary_protect_title", true)
	glossary_protect_body = _config.get_value("other", "glossary_protect_body", true)


func save_settings() -> void:
	_config.set_value("translation", "engine", translation_engine)
	_config.set_value("translation", "baidu_app_id", baidu_app_id)
	_config.set_value("translation", "baidu_secret_key", baidu_secret_key)
	_config.set_value("translation", "request_interval", request_interval)

	_config.set_value("ai", "api_url", ai_api_url)
	_config.set_value("ai", "api_key", ai_api_key)
	_config.set_value("ai", "model", ai_model)
	_config.set_value("ai", "temperature", ai_temperature)
	_config.set_value("ai", "max_tokens", ai_max_tokens)

	_config.set_value("glossary", "extra_terms", glossary_terms)

	_config.set_value("other", "disable_translate", disable_translate)
	_config.set_value("other", "force_translate", force_translate)
	_config.set_value("other", "glossary_protect_title", glossary_protect_title)
	_config.set_value("other", "glossary_protect_body", glossary_protect_body)

	_config.save(SETTINGS_FILE)


# ── 术语管理 ──

func _load_default_glossary() -> void:
	# 硬编码默认术语（对应 SPECIFICATION 第9节）
	var defaults := PackedStringArray([
		"GDScript", "Godot", "Node", "Node2D", "Node3D", "Signal", "Resource",
		"Scene", "Shader", "Mesh", "RigidBody2D", "CharacterBody2D", "TileMap",
		"TileSet", "C#", "GLSL", "API", "UI", "UX", "2D", "3D", "4.x",
		"GitHub", "MIT", "GPL", "Area2D", "StaticBody2D", "CollisionShape2D",
		"Sprite2D", "AnimatedSprite2D", "AnimationPlayer", "AudioStreamPlayer",
		"Viewport", "Control", "Panel", "MarginContainer", "VBoxContainer",
		"HBoxContainer", "ScrollContainer", "Label", "Button", "RichTextLabel",
		"LineEdit", "TextEdit", "OptionButton", "CheckBox", "HSlider", "VSlider",
		"ProgressBar", "ColorRect", "TextureRect", "TextureButton", "HTTPRequest",
		"Timer", "Tween", "FileDialog", "JSON", "ConfigFile", "EditorPlugin",
		"EditorScript", "EditorImportPlugin", "EditorExportPlugin"
	])

	glossary_terms.clear()
	glossary_terms.append_array(defaults)


func add_glossary_term(term: String) -> void:
	var t := term.strip_edges()
	if t.is_empty() or t in glossary_terms:
		return
	glossary_terms.append(t)
	save_settings()


func remove_glossary_term(term: String) -> void:
	glossary_terms.erase(term)
	save_settings()


func reset_glossary() -> void:
	_load_default_glossary()
	save_settings()
