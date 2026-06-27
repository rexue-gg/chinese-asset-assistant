@tool
extends Control

signal open_settings
signal open_help
signal page_changed(page: int)
signal page_size_changed(size: int)
signal search_changed(query: String)
signal search_page_progress(current: int, total: int)
signal tab_changed(tab: String)

# 卡片信号转发
signal card_clicked(asset_id: int)
signal summarize_requested(asset_id: int)
signal summarize_started(asset_id: int)
signal resummarize_requested(asset_id: int)
signal interpret_requested(asset_id: int)
signal retry_translate_requested(asset_id: int)

const PAGE_SIZES := [20, 50, 100]
const DEFAULT_PAGE_SIZE := 50

# 子控件引用
var _title_label: Label
var _help_btn: Button
var _help_btn_style: StyleBoxFlat
var _settings_btn: Button
var _banner_label: Label
var _card_scroll: ScrollContainer
var _card_grid: GridContainer
var _prev_btn: Button
var _page_label: Label
var _next_btn: Button
var _page_size_opt: OptionButton
var _page_bar: HBoxContainer
var _search_edit: LineEdit
var _search_btn: Button
var _search_progress_bar: ProgressBar
var _search_progress_tween: Tween
var _current_progress: float = 0.0
var _search_progress_label: Label
var _current_search_keyword: String = ""  # 保存当前搜索关键词

# 标签页状态
var _current_tab: String = "all"
var _tab_all_btn: Button
var _tab_search_btn: Button
var _tab_installed_btn: Button

# 分页状态
var _current_page := 1
var _current_page_size := DEFAULT_PAGE_SIZE
var _current_assets: Array = []


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	# ── 根布局 ──
	var vbox := VBoxContainer.new()
	vbox.anchor_right = 1.0
	vbox.anchor_bottom = 1.0
	add_child(vbox)

	# ── 错误横幅（初始隐藏） ──
	_banner_label = Label.new()
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.custom_minimum_size.y = 28
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_banner_label.hide()
	vbox.add_child(_banner_label)

	# ── 标题栏 + 搜索进度 ──
	var title_vbox := VBoxContainer.new()
	title_vbox.add_theme_constant_override("separation", 2)
	vbox.add_child(title_vbox)

	var title_bar := HBoxContainer.new()
	title_bar.custom_minimum_size.y = 36
	title_bar.add_theme_constant_override("separation", 8)
	title_vbox.add_child(title_bar)

	_title_label = Label.new()
	_title_label.text = "中文资产助手 (Chinese Asset Assistant)"
	_title_label.theme_type_variation = &"HeaderSmall"
	title_bar.add_child(_title_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_bar.add_child(spacer)

	_help_btn = Button.new()
	_help_btn.text = "帮助"
	_help_btn.tooltip_text = "帮助"
	_help_btn.pressed.connect(_on_help_pressed)
	_help_btn_style = StyleBoxFlat.new()
	_help_btn_style.bg_color = Color(0.0, 0.3, 0.2)  # 墨绿色（默认）
	_help_btn_style.border_width_left = 1
	_help_btn_style.border_width_right = 1
	_help_btn_style.border_width_top = 1
	_help_btn_style.border_width_bottom = 1
	_help_btn_style.corner_radius_top_left = 4
	_help_btn_style.corner_radius_top_right = 4
	_help_btn_style.corner_radius_bottom_left = 4
	_help_btn_style.corner_radius_bottom_right = 4
	_help_btn.add_theme_stylebox_override("normal", _help_btn_style)
	_help_btn.add_theme_color_override("font_color", Color(1, 1, 1))
	title_bar.add_child(_help_btn)

	_settings_btn = Button.new()
	_settings_btn.text = "⚙"
	_settings_btn.tooltip_text = "设置"
	_settings_btn.pressed.connect(_on_settings_pressed)
	title_bar.add_child(_settings_btn)

	# ── 标签页按钮组 + 搜索栏（合并到同一行）──
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 6)
	search_row.alignment = BoxContainer.ALIGNMENT_CENTER  # 水平居中
	vbox.add_child(search_row)

	_tab_all_btn = Button.new()
	_tab_all_btn.text = "全部资产"
	_tab_all_btn.toggle_mode = true
	_tab_all_btn.set_pressed(true)
	_tab_all_btn.pressed.connect(_on_tab_all)
	search_row.add_child(_tab_all_btn)

	_tab_search_btn = Button.new()
	_tab_search_btn.text = "搜索条目"
	_tab_search_btn.toggle_mode = true
	_tab_search_btn.set_pressed(false)
	_tab_search_btn.pressed.connect(_on_tab_search)
	search_row.add_child(_tab_search_btn)

	_tab_installed_btn = Button.new()
	_tab_installed_btn.text = "已安装"
	_tab_installed_btn.toggle_mode = true
	_tab_installed_btn.set_pressed(false)
	_tab_installed_btn.pressed.connect(_on_tab_installed)
	search_row.add_child(_tab_installed_btn)

	# 搜索栏容器（PanelContainer 带边框 + 圆角）
	var search_panel := PanelContainer.new()
	search_panel.custom_minimum_size = Vector2(560, 28)
	search_row.add_child(search_panel)
	# PanelContainer 边框样式
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.15, 0.15, 0.15)
	panel_style.border_width_left = 1
	panel_style.border_width_right = 1
	panel_style.border_width_top = 1
	panel_style.border_width_bottom = 1
	panel_style.corner_radius_top_left = 4
	panel_style.corner_radius_top_right = 4
	panel_style.corner_radius_bottom_left = 4
	panel_style.corner_radius_bottom_right = 4
	search_panel.add_theme_stylebox_override("panel", panel_style)

	# 内部容器（进度条 + LineEdit 叠放）
	var search_container := Control.new()
	search_container.clip_contents = true
	search_panel.add_child(search_container)

	# 进度条（底层，anchor 填满）
	_search_progress_bar = ProgressBar.new()
	_search_progress_bar.anchor_right = 1.0
	_search_progress_bar.anchor_bottom = 1.0
	_search_progress_bar.max_value = 100
	_search_progress_bar.show_percentage = false
	_search_progress_bar.value = 0
	var progress_style := StyleBoxFlat.new()
	progress_style.bg_color = Color(0.2, 0.7, 0.3, 0.5)
	_search_progress_bar.add_theme_stylebox_override("fill", progress_style)
	var progress_bg_style := StyleBoxFlat.new()
	progress_bg_style.bg_color = Color(0, 0, 0, 0)
	_search_progress_bar.add_theme_stylebox_override("background", progress_bg_style)
	search_container.add_child(_search_progress_bar)

	# LineEdit（顶层，透明背景）
	_search_edit = LineEdit.new()
	_search_edit.anchor_right = 1.0
	_search_edit.anchor_bottom = 1.0
	_search_edit.placeholder_text = "按名称搜索资产…"
	_search_edit.text_submitted.connect(_on_search)
	var edit_style := StyleBoxEmpty.new()
	_search_edit.add_theme_stylebox_override("normal", edit_style)
	_search_edit.add_theme_stylebox_override("focus", edit_style)
	search_container.add_child(_search_edit)

	_search_btn = Button.new()
	_search_btn.text = "搜索"
	_search_btn.pressed.connect(_on_search)
	search_row.add_child(_search_btn)

	# ── 卡片容器 ──
	_card_scroll = ScrollContainer.new()
	_card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_card_scroll)

	_card_grid = GridContainer.new()
	_card_grid.columns = 2
	_card_grid.add_theme_constant_override("h_separation", 12)
	_card_grid.add_theme_constant_override("v_separation", 10)
	_card_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_scroll.add_child(_card_grid)

	# ── 分页栏 ──
	_page_bar = HBoxContainer.new()
	_page_bar.custom_minimum_size.y = 32
	_page_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_page_bar.add_theme_constant_override("separation", 8)
	vbox.add_child(_page_bar)

	_prev_btn = Button.new()
	_prev_btn.text = "« 上一页"
	_prev_btn.disabled = true
	_prev_btn.pressed.connect(_on_prev_page)
	_page_bar.add_child(_prev_btn)

	_page_label = Label.new()
	_page_label.text = "第 1/1 页"
	_page_bar.add_child(_page_label)

	_next_btn = Button.new()
	_next_btn.text = "下一页 »"
	_next_btn.disabled = true
	_next_btn.pressed.connect(_on_next_page)
	_page_bar.add_child(_next_btn)

	# ── 每页条数下拉 ──
	_page_size_opt = OptionButton.new()
	for size in PAGE_SIZES:
		_page_size_opt.add_item("%d 条/页" % size, size)

	_page_size_opt.select(PAGE_SIZES.find(DEFAULT_PAGE_SIZE))
	_page_size_opt.item_selected.connect(_on_page_size_changed)
	_page_bar.add_child(_page_size_opt)


# ── 错误横幅 ──

func show_banner(text: String, type: String = "warning") -> void:
	if not is_instance_valid(_banner_label):
		return
	_banner_label.text = text
	match type:
		"error":
			_banner_label.add_theme_stylebox_override("normal", _make_banner_style(Color(0.7, 0.2, 0.2)))
		"warning":
			_banner_label.add_theme_stylebox_override("normal", _make_banner_style(Color(0.7, 0.5, 0.1)))
		"info":
			_banner_label.add_theme_stylebox_override("normal", _make_banner_style(Color(0.2, 0.4, 0.7)))
	_banner_label.show()


func hide_banner() -> void:
	if is_instance_valid(_banner_label):
		_banner_label.hide()


func _make_banner_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


# ── 信号处理 ──

func _on_settings_pressed() -> void:
	open_settings.emit()


func set_help_button_color(state: String) -> void:
	if not is_instance_valid(_help_btn_style):
		return
	match state:
		"red":
			_help_btn_style.bg_color = Color(0.5, 0.1, 0.1)
		"yellow":
			_help_btn_style.bg_color = Color(0.6, 0.5, 0.1)
		"green":
			_help_btn_style.bg_color = Color(0.0, 0.3, 0.2)


func _on_help_pressed() -> void:
	open_help.emit()


func _on_prev_page() -> void:
	if _current_page > 1:
		_current_page -= 1
		page_changed.emit(_current_page)


func _on_next_page() -> void:
	_current_page += 1
	page_changed.emit(_current_page)


func _on_page_size_changed(index: int) -> void:
	_current_page_size = _page_size_opt.get_item_id(index)
	_current_page = 1
	print("[AssetZH] page size changed to %d" % _current_page_size)
	page_size_changed.emit(_current_page_size)


func _on_search(_text := "") -> void:
	var q := _search_edit.text.strip_edges()
	_current_page = 1
	_current_search_keyword = q
	search_changed.emit(q)


# ── 标签页切换 ──

func _on_tab_all() -> void:
	if _current_tab == "all":
		return
	_current_tab = "all"
	_tab_all_btn.set_pressed(true)
	_tab_search_btn.set_pressed(false)
	_tab_installed_btn.set_pressed(false)
	tab_changed.emit("all")


func _on_tab_search() -> void:
	if _current_tab == "search":
		return
	_current_tab = "search"
	_tab_all_btn.set_pressed(false)
	_tab_search_btn.set_pressed(true)
	_tab_installed_btn.set_pressed(false)
	tab_changed.emit("search")


func _on_tab_installed() -> void:
	if _current_tab == "installed":
		return
	_current_tab = "installed"
	_tab_all_btn.set_pressed(false)
	_tab_search_btn.set_pressed(false)
	_tab_installed_btn.set_pressed(true)
	tab_changed.emit("installed")


func get_current_tab() -> String:
	return _current_tab


func set_tab(tab: String) -> void:
	_current_tab = tab
	_tab_all_btn.set_pressed(tab == "all")
	_tab_search_btn.set_pressed(tab == "search")
	_tab_installed_btn.set_pressed(tab == "installed")


func show_search_tab() -> void:
	"""搜索完成后自动切换到搜索条目标签页"""
	_on_tab_search()


func clear_search() -> void:
	"""清空搜索栏"""
	if is_instance_valid(_search_edit):
		_search_edit.text = ""
	_current_search_keyword = ""


# ── 搜索进度条 ──

func show_search_progress(current: int, total: int, page_duration: float = 0.0) -> void:
	if not is_instance_valid(_search_progress_bar):
		return
	_search_progress_bar.show()
	if total > 0:
		var target_pct := float(current) / float(total) * 100.0
		# 使用 Tween 实现平滑推进动画
		if is_instance_valid(_search_progress_tween):
			_search_progress_tween.kill()
		_search_progress_tween = create_tween()
		# 根据实际耗时调整动画时长
		# 如果实际耗时较长，动画时长接近实际耗时；如果较短，使用最小值
		var duration := maxf(0.3, page_duration * 0.8) if page_duration > 0 else 0.5
		_search_progress_tween.tween_property(
			_search_progress_bar, 
			"value", 
			target_pct, 
			duration
		).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		# 更新搜索框文本显示进度
		_search_edit.text = " ”%s“ 搜索进度：已检索节点%d/%d" % [_current_search_keyword, current, total]
	else:
		_search_progress_bar.value = 0
		# 保存当前搜索关键词
		_current_search_keyword = _search_edit.text
		_search_edit.text = "等待反馈……"


func hide_search_progress() -> void:
	if is_instance_valid(_search_progress_tween):
		_search_progress_tween.kill()
	if is_instance_valid(_search_progress_bar):
		_search_progress_bar.hide()
		_search_progress_bar.value = 0
	# 恢复搜索栏文本为关键词
	if is_instance_valid(_search_edit) and not _current_search_keyword.is_empty():
		_search_edit.text = _current_search_keyword


# ── 公共方法 ──

func set_assets(assets: Array) -> void:
	_current_assets = assets.duplicate()

	for c in _card_grid.get_children():
		c.queue_free()

	var AssetCard := preload("res://addons/asset_zh/ui/asset_card.gd")

	for asset in assets:
		if not (asset is AssetModel):
			continue

		var card := AssetCard.new()
		card.setup(asset)
		card.card_clicked.connect(_on_card_clicked)
		card.summarize_requested.connect(_on_summarize)
		card.retry_translate_requested.connect(_on_retry_translate)
		_card_grid.add_child(card)


func set_page_info(current: int, total: int) -> void:
	_page_label.text = "第 %d/%d 页" % [current, total]
	_prev_btn.disabled = current <= 1
	_next_btn.disabled = current >= total


func get_current_page() -> int:
	return _current_page


func get_page_size() -> int:
	return _current_page_size


# ── 更新卡片状态 ──

func set_card_translate_state(asset_id: int, state: String, error_msg: String = "") -> void:
	for card in _card_grid.get_children():
		if card.has_method("set_translate_state") and card._asset_id == asset_id:
			card.set_translate_state(state, error_msg)
			break


func update_card_translate_state_batch(states: Dictionary) -> void:
	# states: {asset_id: {"state": "done"|"error", "error": "..."}}
	for card in _card_grid.get_children():
		if not card.has_method("set_translate_state"):
			continue
		var aid: int = card._asset_id
		if states.has(aid):
			var s = states[aid]
			card.set_translate_state(s.get("state", "waiting"), s.get("error", ""))


func set_card_translate_state_batch(state: String) -> void:
	for card in _card_grid.get_children():
		if card.has_method("set_translate_state"):
			card.set_translate_state(state)


# ── 卡片信号转发 ──

func _on_card_clicked(asset_id: int) -> void:
	card_clicked.emit(asset_id)


func _on_summarize(asset_id: int) -> void:
	summarize_requested.emit(asset_id)


func _on_retry_translate(asset_id: int) -> void:
	retry_translate_requested.emit(asset_id)


# ── 加载状态 ──

func show_card_loading(asset_id: int) -> void:
	var cards := _card_grid.get_children()
	for card in cards:
		if card.has_method("show_loading") and card._asset_id == asset_id:
			card.show_loading()
			break


# ── 翻译结果更新 ──

func update_asset_translations(translations: Dictionary) -> void:
	var cards := _card_grid.get_children()
	for card in cards:
		var asset_id: int = card._asset_id if card.has_method("set_translation") else -1
		if translations.has(asset_id):
			var data = translations[asset_id]
			card.set_translation(data.get("title_zh", ""), data.get("desc_zh", ""))


# ── 总结结果更新 ──

func update_asset_summaries(summaries: Dictionary) -> void:
	var cards := _card_grid.get_children()
	for card in cards:
		var asset_id: int = card._asset_id if card.has_method("set_summary") else -1
		if summaries.has(asset_id):
			var data = summaries[asset_id]
			card.set_summary(data.get("keywords", []), data.get("brief", ""))
