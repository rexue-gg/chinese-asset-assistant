@tool
extends Window

signal interpret_requested(asset_id: int)
signal download_requested(asset_id: int)
signal install_requested(asset_id: int)
signal uninstall_requested(asset_id: int)

var _asset_id: int
var _title_label: Label
var _meta_label: Label
var _keywords_label: Label
var _brief_label: Label
var _desc_container: ScrollContainer
var _desc_label: RichTextLabel
var _loading_label: Label
var _interpret_label: RichTextLabel
var _interpret_loading: Label
var _download_progress_label: Label

# 全部按钮
var _interpret_btn: Button
var _download_btn: Button
var _install_btn: Button
var _uninstall_btn: Button


func _init() -> void:
	min_size = Vector2(620, 540)
	size = Vector2(680, 600)
	title = "资产详情"
	close_requested.connect(_on_closed)
	transient = true
	wrap_controls = false
	visible = false  # 初始隐藏，等待 popup_centered 调用再显示


func show_asset(asset: AssetModel) -> void:
	_asset_id = asset.id
	title = asset.title

	# 清除旧子节点
	for c in get_children():
		c.queue_free()

	var main_vbox := VBoxContainer.new()
	main_vbox.anchor_right = 1.0
	main_vbox.anchor_bottom = 1.0
	main_vbox.add_theme_constant_override("separation", 6)
	add_child(main_vbox)

	# ── 标题行 ──
	var header := HBoxContainer.new()
	main_vbox.add_child(header)

	_title_label = Label.new()
	var display_title := asset.title
	if not asset.title_zh.is_empty():
		display_title = "%s (%s)" % [asset.title, asset.title_zh]
	_title_label.text = display_title
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	_title_label.add_theme_font_size_override("font_size", 16)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 加粗
	var fv := FontVariation.new()
	fv.base_font = ThemeDB.fallback_font
	fv.variation_embolden = 1.2
	_title_label.add_theme_font_override("font", fv)
	header.add_child(_title_label)

	# ── 操作按钮行（仅保留智能解读） ──
	var action_bar := HBoxContainer.new()
	action_bar.add_theme_constant_override("separation", 6)
	main_vbox.add_child(action_bar)

	_interpret_btn = Button.new()
	_interpret_btn.text = "🧠 智能解读"
	_interpret_btn.tooltip_text = "调用 AI 对资产进行详细解读"
	_interpret_btn.pressed.connect(_on_interpret)
	_interpret_btn.custom_minimum_size.y = 24
	action_bar.add_child(_interpret_btn)

	_download_btn = Button.new()
	_download_btn.text = "⬇ 下载"
	_download_btn.tooltip_text = "下载此资产"
	_download_btn.pressed.connect(_on_download)
	_download_btn.custom_minimum_size.y = 24
	action_bar.add_child(_download_btn)

	_download_progress_label = Label.new()
	_download_progress_label.add_theme_font_size_override("font_size", 11)
	_download_progress_label.add_theme_color_override("font_color", Color(0.4, 0.8, 0.4))
	_download_progress_label.hide()
	action_bar.add_child(_download_progress_label)

	# ── 安装按钮（下载完成后显示） ──
	_install_btn = Button.new()
	_install_btn.text = "📦 安装"
	_install_btn.tooltip_text = "将下载的 zip 安装到项目目录"
	_install_btn.pressed.connect(_on_install)
	_install_btn.custom_minimum_size.y = 24
	_install_btn.hide()
	action_bar.add_child(_install_btn)

	# ── 卸载按钮（已安装后显示） ──
	_uninstall_btn = Button.new()
	_uninstall_btn.text = "🗑 卸载"
	_uninstall_btn.tooltip_text = "从项目中卸载此资产（删除已安装的文件）"
	_uninstall_btn.pressed.connect(_on_uninstall)
	_uninstall_btn.custom_minimum_size.y = 24
	_uninstall_btn.hide()
	action_bar.add_child(_uninstall_btn)

	# ── 元信息行 ──
	var rating_text := "★ %.1f" % asset.rating
	var downloads_text := "↓ %d" % asset.download_count
	_meta_label = Label.new()
	_meta_label.text = "版本: %s  分类: %s  许可: %s  作者: %s  评分: %s  下载: %s" % [
		asset.version, asset.category_name, asset.license,
		asset.author_name, rating_text, downloads_text
	]
	_meta_label.add_theme_font_size_override("font_size", 12)
	_meta_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_vbox.add_child(_meta_label)

	# ── 关键词标签 ──
	_keywords_label = Label.new()
	_keywords_label.add_theme_font_size_override("font_size", 12)
	_keywords_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.6))
	_keywords_label.hide()
	main_vbox.add_child(_keywords_label)

	# ── 简要说明 ──
	_brief_label = Label.new()
	_brief_label.add_theme_font_size_override("font_size", 13)
	_brief_label.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	_brief_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brief_label.hide()
	main_vbox.add_child(_brief_label)

	# ── 加载状态 ──
	_loading_label = Label.new()
	_loading_label.add_theme_font_size_override("font_size", 12)
	_loading_label.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	_loading_label.hide()
	main_vbox.add_child(_loading_label)

	# ── 分隔线 ──
	var sep := HSeparator.new()
	main_vbox.add_child(sep)

	# ── 完整描述 ──
	var desc_header := Label.new()
	desc_header.text = "完整描述"
	desc_header.add_theme_font_size_override("font_size", 13)
	desc_header.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	main_vbox.add_child(desc_header)

	_desc_container = ScrollContainer.new()
	_desc_container.custom_minimum_size.y = 180
	_desc_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(_desc_container)

	_desc_label = RichTextLabel.new()
	_desc_label.bbcode_enabled = true
	_desc_label.fit_content = true
	_desc_label.scroll_active = false
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc_label.add_theme_font_size_override("normal_font_size", 20)
	_desc_label.add_theme_color_override("default_color", Color(0.85, 0.85, 0.85))
	_desc_label.text = "[i][color=#666666]正在获取描述内容…[/color][/i]"
	_desc_container.add_child(_desc_label)

	# ── AI 智能解读区 ──
	var interp_sep := HSeparator.new()
	main_vbox.add_child(interp_sep)

	var interp_header := Label.new()
	interp_header.text = "AI 智能解读"
	interp_header.add_theme_font_size_override("font_size", 13)
	interp_header.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	main_vbox.add_child(interp_header)

	_interpret_loading = Label.new()
	_interpret_loading.text = "🔄 AI分析中……"
	_interpret_loading.add_theme_font_size_override("font_size", 12)
	_interpret_loading.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0))
	_interpret_loading.hide()
	main_vbox.add_child(_interpret_loading)

	var interp_scroll := ScrollContainer.new()
	interp_scroll.custom_minimum_size.y = 180
	interp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(interp_scroll)

	_interpret_label = RichTextLabel.new()
	_interpret_label.bbcode_enabled = true
	_interpret_label.fit_content = true
	_interpret_label.scroll_active = false
	_interpret_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_interpret_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_interpret_label.add_theme_font_size_override("normal_font_size", 20)
	_interpret_label.add_theme_color_override("default_color", Color(0.9, 0.8, 0.6))
	_interpret_label.text = "[i][color=#666666]点击「🧠 智能解读」按钮调用 AI 分析…[/color][/i]"
	interp_scroll.add_child(_interpret_label)

	# 窗口置顶
	grab_focus()


# ── 更新描述 ──

func set_description(description: String, short_description: String) -> void:
	if not is_instance_valid(_desc_label):
		return
	var desc_text := ""
	var show_desc := description if not description.is_empty() else short_description
	if not show_desc.is_empty():
		desc_text = "[color=#bbbbbb]" + _escape_bbcode(show_desc) + "[/color]"
	_desc_label.text = desc_text if not desc_text.is_empty() else "[i][color=#666666]（无描述内容）[/color][/i]"


func set_description_zh(description_zh: String, original: String) -> void:
	if not is_instance_valid(_desc_label):
		return
	var desc_text := ""
	if not description_zh.is_empty():
		desc_text = "[color=#bbbbbb]" + _escape_bbcode(description_zh) + "[/color]"
	if not original.is_empty():
		if not desc_text.is_empty():
			desc_text += "\n\n[i][color=#666666]" + _escape_bbcode(original) + "[/color][/i]"
		else:
			desc_text = _escape_bbcode(original)
	if desc_text.is_empty():
		desc_text = "[i][color=#666666]（无描述内容）[/color][/i]"
	_desc_label.text = desc_text


# ── AI 智能解读 ──

func set_interpretation(text: String) -> void:
	hide_interpret_loading()
	if is_instance_valid(_interpret_label):
		if not text.is_empty():
			_interpret_label.text = _escape_bbcode(text)
		else:
			_interpret_label.text = "[i][color=#666666]AI 解读返回为空[/color][/i]"


func show_interpret_loading() -> void:
	if is_instance_valid(_interpret_loading):
		_interpret_loading.show()


func hide_interpret_loading() -> void:
	if is_instance_valid(_interpret_loading):
		_interpret_loading.hide()


# ── 更新总结 ──

func set_summary(keywords: Array, brief: String) -> void:
	if is_instance_valid(_loading_label):
		_loading_label.hide()
	if not keywords.is_empty() and is_instance_valid(_keywords_label):
		_keywords_label.text = "🏷 " + "  ".join(keywords)
		_keywords_label.show()
	if not brief.is_empty() and is_instance_valid(_brief_label):
		_brief_label.text = brief
		_brief_label.show()


func show_loading() -> void:
	if is_instance_valid(_loading_label):
		_loading_label.text = "🔄 AI分析中……"
		_loading_label.show()


func show_download_progress(received: int, total: int) -> void:
	if is_instance_valid(_download_progress_label):
		var pct := 0.0
		if total > 0:
			pct = float(received) / float(total) * 100.0
		_download_progress_label.text = "⬇ %.0f%%" % pct
		_download_progress_label.show()


func hide_download_progress() -> void:
	if is_instance_valid(_download_progress_label):
		_download_progress_label.hide()


func show_download_complete() -> void:
	if is_instance_valid(_download_progress_label):
		_download_progress_label.hide()
	show_install_button()


func show_install_button() -> void:
	if is_instance_valid(_install_btn):
		_install_btn.show()


func show_download_error(msg: String) -> void:
	if is_instance_valid(_download_progress_label):
		_download_progress_label.text = "❌ %s" % msg
		_download_progress_label.show()


func hide_install_button() -> void:
	if is_instance_valid(_install_btn):
		_install_btn.hide()


func show_uninstall_button() -> void:
	if is_instance_valid(_uninstall_btn):
		_uninstall_btn.show()


func hide_uninstall_button() -> void:
	if is_instance_valid(_uninstall_btn):
		_uninstall_btn.hide()


# ── 信号处理 ──

func _on_closed() -> void:
	hide()


func _on_interpret() -> void:
	if _asset_id > 0:
		show_interpret_loading()
		interpret_requested.emit(_asset_id)


func _on_download() -> void:
	if _asset_id > 0:
		download_requested.emit(_asset_id)


func _on_install() -> void:
	if _asset_id > 0:
		install_requested.emit(_asset_id)


func _on_uninstall() -> void:
	if _asset_id > 0:
		uninstall_requested.emit(_asset_id)


# ── 工具 ──

func _escape_bbcode(text: String) -> String:
	text = text.replace("[", "[lb]")
	text = text.replace("]", "[rb]")
	return text
