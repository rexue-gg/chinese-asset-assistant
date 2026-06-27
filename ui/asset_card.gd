@tool
extends PanelContainer

signal card_clicked(asset_id: int)
signal summarize_requested(asset_id: int)
signal retry_translate_requested(asset_id: int)

var _asset_id: int
var _original_title: String = ""
var _title_label: Label
var _id_label: Label
var _meta_label: Label
var _keywords_label: Label
var _brief_label: Label
var _loading_label: Label
var _summary_btn: Button
var _status_label: Label

# 翻译状态: "waiting" | "translating" | "done" | "error"
var _translate_state: String = "waiting"
var _translate_error_msg: String = ""


func _init() -> void:
	custom_minimum_size = Vector2(280, 100)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_BEGIN
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.15, 0.15, 0.15, 0.9)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.3, 0.3, 0.3)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	add_theme_stylebox_override("panel", style)

	gui_input.connect(_on_card_input)


func setup(asset: AssetModel) -> void:
	_asset_id = asset.id
	_original_title = asset.title
	_translate_state = "waiting"
	_translate_error_msg = ""

	for c in get_children():
		c.queue_free()

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	# ── 标题行 ──
	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(title_row)

	_title_label = Label.new()
	_title_label.text = _original_title
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	_title_label.add_theme_font_size_override("font_size", 14)
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = 1.2
	_title_label.add_theme_font_override("font", fv)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title_label)

	# ID 标签
	_id_label = Label.new()
	_id_label.text = "#%d" % asset.id
	_id_label.add_theme_font_size_override("font_size", 10)
	_id_label.add_theme_color_override("font_color", Color(0.3, 0.7, 1.0))
	_id_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_id_label.tooltip_text = "asset_id: %d（缓存管理搜索用）" % asset.id
	_id_label.custom_minimum_size = Vector2(36, 14)
	title_row.add_child(_id_label)

	# ── 翻译状态指示器 ──
	_status_label = Label.new()
	_status_label.text = "⌛"
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	_status_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_status_label.tooltip_text = "等待翻译…"
	_status_label.custom_minimum_size = Vector2(20, 16)
	_status_label.gui_input.connect(_on_status_input)
	title_row.add_child(_status_label)

	# 📝 特性分析按钮
	_summary_btn = Button.new()
	_summary_btn.text = "📝 特性分析"
	_summary_btn.tooltip_text = "AI 特性分析"
	_summary_btn.pressed.connect(_on_summary_pressed)
	_summary_btn.custom_minimum_size.y = 22
	_summary_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	title_row.add_child(_summary_btn)

	# ── 元信息行 ──
	var meta_row := HBoxContainer.new()
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(meta_row)

	var rating_text := "★ %.1f" % asset.rating
	var downloads_text := "↓ %d" % asset.download_count
	_meta_label = Label.new()
	_meta_label.text = "👤 %s   %s   %s" % [asset.author_name, rating_text, downloads_text]
	_meta_label.add_theme_font_size_override("font_size", 12)
	_meta_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	_meta_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_child(_meta_label)

	# ── 总结 ──
	_keywords_label = Label.new()
	_keywords_label.add_theme_font_size_override("font_size", 12)
	_keywords_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.6))
	_keywords_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keywords_label.hide()
	vbox.add_child(_keywords_label)

	_brief_label = Label.new()
	_brief_label.add_theme_font_size_override("font_size", 13)
	_brief_label.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	_brief_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brief_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brief_label.max_lines_visible = 3
	_brief_label.hide()
	vbox.add_child(_brief_label)

	_loading_label = Label.new()
	_loading_label.add_theme_font_size_override("font_size", 12)
	_loading_label.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_label.hide()
	vbox.add_child(_loading_label)


# ── 翻译状态更新 ──

func set_translate_state(state: String, error_msg: String = "") -> void:
	_translate_state = state
	_translate_error_msg = error_msg
	if not is_instance_valid(_status_label):
		return
	match state:
		"waiting":
			_status_label.text = "⌛"
			_status_label.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
			_status_label.tooltip_text = "等待翻译…"
		"translating":
			_status_label.text = "⌛"
			_status_label.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
			_status_label.tooltip_text = "翻译中…"
		"done":
			_status_label.text = "✅"
			_status_label.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
			_status_label.tooltip_text = "已翻译"
		"error":
			_status_label.text = "⚠️"
			_status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.2))
			_status_label.tooltip_text = "翻译失败: %s\n点击重试" % error_msg


# ── 信号处理 ──

func _on_card_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_clicked.emit(_asset_id)


func _on_summary_pressed() -> void:
	summarize_requested.emit(_asset_id)


func _on_status_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _translate_state == "error":
			retry_translate_requested.emit(_asset_id)


# ── 更新翻译结果 ──

func set_translation(title_zh: String, desc_zh: String) -> void:
	if not title_zh.is_empty() and is_instance_valid(_title_label):
		_title_label.text = "%s (%s)" % [_original_title, title_zh]


# ── 更新总结结果 ──

func show_loading() -> void:
	if is_instance_valid(_loading_label):
		_loading_label.text = "🔄 AI分析中……"
		_loading_label.show()


func set_summary(keywords: Array, brief: String) -> void:
	if is_instance_valid(_loading_label):
		_loading_label.hide()
	if not keywords.is_empty() and is_instance_valid(_keywords_label):
		_keywords_label.text = "🏷 " + "  ".join(keywords)
		_keywords_label.show()
	if not brief.is_empty() and is_instance_valid(_brief_label):
		_brief_label.text = brief
		_brief_label.show()
