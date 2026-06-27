@tool
extends AcceptDialog

signal clear_cache_requested
signal settings_saved

var _settings: PluginSettings
var _cache: CacheManager
var _tab_container: TabContainer

# 翻译 API 控件
var _baidu_engine_radio: CheckBox
var _ai_engine_radio: CheckBox
var _app_id_edit: LineEdit
var _secret_key_edit: LineEdit
var _secret_visible_btn: Button
var _test_trans_btn: Button
var _test_trans_result: Label
var _interval_slider: HSlider
var _interval_label: Label

# AI 模型控件
var _api_url_edit: LineEdit
var _api_key_edit: LineEdit
var _api_key_visible_btn: Button
var _model_edit: LineEdit
var _refresh_models_btn: Button
var _preset_opt: OptionButton
var _temperature_slider: HSlider
var _temperature_label: Label
var _max_tokens_spin: SpinBox
var _test_ai_btn: Button
var _test_ai_result: Label
var _model_selector: AcceptDialog
var _model_list: ItemList

# 术语管理控件
var _term_item_list: ItemList
var _new_term_edit: LineEdit
var _add_term_btn: Button
var _reset_glossary_btn: Button

# 其他设置控件
var _disable_translate_cb: CheckBox
var _force_translate_cb: CheckBox
var _glossary_title_cb: CheckBox
var _glossary_body_cb: CheckBox
# 缓存管理控件
var _cache_filter_opt: OptionButton
var _cache_search_edit: LineEdit
var _cache_search_btn: Button
var _cache_result_list: ItemList
var _cache_delete_btn: Button
var _cache_stats_label: Label
var _clear_cache_trans_btn: Button
var _clear_cache_summ_btn: Button
var _clear_cache_interp_btn: Button
var _clear_cache_all_btn: Button


func _ready() -> void:
	if _settings == null:
		_settings = PluginSettings.new()
	_cache = CacheManager.new()
	title = "中文资产助手 设置"
	min_size = Vector2i(650, 480)

	_build_tabs()
	_load_values()

	# 对话框关闭/确定
	close_requested.connect(_on_close)
	confirmed.connect(_on_close)


func _build_tabs() -> void:
	var margin := MarginContainer.new()
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	_tab_container = TabContainer.new()
	_tab_container.anchor_right = 1.0
	_tab_container.anchor_bottom = 1.0
	margin.add_child(_tab_container)

	_build_translation_tab()
	_build_ai_tab()
	_build_glossary_tab()
	_build_other_tab()
	_build_cache_tab()
	_tab_container.current_tab = 0


# ═══════════════════════════════════════
#  标签页 1：翻译 API
# ═══════════════════════════════════════

func _build_translation_tab() -> void:
	var tab := VBoxContainer.new()
	tab.name = "翻译 API"
	_tab_container.add_child(tab)

	# 引擎选择
	var engine_group := VBoxContainer.new()
	engine_group.add_theme_constant_override("separation", 4)
	tab.add_child(engine_group)

	var engine_title := Label.new()
	engine_title.text = "翻译引擎"
	engine_title.add_theme_font_size_override("font_size", 14)
	engine_group.add_child(engine_title)

	var engine_row := HBoxContainer.new()
	engine_row.add_theme_constant_override("separation", 12)
	engine_group.add_child(engine_row)

	_baidu_engine_radio = CheckBox.new()
	_baidu_engine_radio.text = "百度翻译"
	_baidu_engine_radio.tooltip_text = "采用百度的通用翻译模型。注册有大量免费额度，点击前往注册获取 APP id 和 密钥。"
	_baidu_engine_radio.button_group = ButtonGroup.new()
	_baidu_engine_radio.toggled.connect(_on_engine_toggled.bind("baidu"))
	_baidu_engine_radio.pressed.connect(_on_baidu_engine_pressed)
	engine_row.add_child(_baidu_engine_radio)

	_ai_engine_radio = CheckBox.new()
	_ai_engine_radio.text = "AI 模型翻译"
	_ai_engine_radio.tooltip_text = "AI翻译更自然，但会消耗tokens，这是需要付费的。"
	_ai_engine_radio.button_group = _baidu_engine_radio.button_group
	_ai_engine_radio.toggled.connect(_on_engine_toggled.bind("ai"))
	engine_row.add_child(_ai_engine_radio)

	# 分隔
	tab.add_child(_make_separator())

	# ── 百度凭据 ──
	var baidu_section := VBoxContainer.new()
	baidu_section.name = "BaiduSection"
	baidu_section.add_theme_constant_override("separation", 6)
	tab.add_child(baidu_section)

	baidu_section.add_child(_make_label("APP ID"))
	_app_id_edit = LineEdit.new()
	_app_id_edit.placeholder_text = "输入百度翻译 APP ID"
	_app_id_edit.text_changed.connect(_on_app_id_changed)
	baidu_section.add_child(_app_id_edit)

	baidu_section.add_child(_make_label("密钥 Secret Key"))
	var secret_row := HBoxContainer.new()
	_secret_key_edit = LineEdit.new()
	_secret_key_edit.secret = true
	_secret_key_edit.placeholder_text = "输入百度翻译 Secret Key"
	_secret_key_edit.text_changed.connect(_on_secret_key_changed)
	secret_row.add_child(_secret_key_edit)
	secret_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_secret_visible_btn = Button.new()
	_secret_visible_btn.text = "👁"
	_secret_visible_btn.tooltip_text = "显示/隐藏密钥"
	_secret_visible_btn.custom_minimum_size.x = 32
	_secret_visible_btn.toggled.connect(_on_secret_visible_toggled)
	secret_row.add_child(_secret_visible_btn)
	baidu_section.add_child(secret_row)

	# 测试连接
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 8)
	baidu_section.add_child(test_row)

	_test_trans_btn = Button.new()
	_test_trans_btn.text = "测试连接"
	_test_trans_btn.disabled = true
	_test_trans_btn.pressed.connect(_on_test_translation)
	test_row.add_child(_test_trans_btn)

	_test_trans_result = Label.new()
	_test_trans_result.add_theme_font_size_override("font_size", 12)
	test_row.add_child(_test_trans_result)

	# 请求间隔
	baidu_section.add_child(_make_separator())
	baidu_section.add_child(_make_label("请求间隔"))

	var interval_row := HBoxContainer.new()
	_interval_label = Label.new()
	_interval_label.custom_minimum_size.x = 60
	_interval_label.text = "1.0 秒"
	interval_row.add_child(_interval_label)

	_interval_slider = HSlider.new()
	_interval_slider.min_value = 0.5
	_interval_slider.max_value = 3.0
	_interval_slider.step = 0.1
	_interval_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_interval_slider.value_changed.connect(_on_interval_changed)
	interval_row.add_child(_interval_slider)

	baidu_section.add_child(interval_row)

	# 弹性填充
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_child(spacer)


# ═══════════════════════════════════════
#  标签页 2：AI 模型
# ═══════════════════════════════════════

func _build_ai_tab() -> void:
	var tab := VBoxContainer.new()
	tab.name = "AI 模型"
	_tab_container.add_child(tab)

	# 预设
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	tab.add_child(preset_row)

	preset_row.add_child(_make_label("预设模板"))

	_preset_opt = OptionButton.new()
	_preset_opt.add_item("请选择...", -1)
	_preset_opt.add_item("OpenAI", 0)
	_preset_opt.add_item("DeepSeek", 1)
	_preset_opt.add_item("通义千问", 2)
	_preset_opt.add_item("硅基流动", 3)
	_preset_opt.add_item("自定义", 4)
	_preset_opt.item_selected.connect(_on_preset_selected)
	preset_row.add_child(_preset_opt)

	# API 地址
	tab.add_child(_make_label("API 地址"))
	_api_url_edit = LineEdit.new()
	_api_url_edit.placeholder_text = "https://api.openai.com/v1/chat/completions"
	_api_url_edit.text_changed.connect(_on_ai_url_changed)
	tab.add_child(_api_url_edit)

	# API Key
	tab.add_child(_make_label("API Key"))
	var key_row := HBoxContainer.new()
	_api_key_edit = LineEdit.new()
	_api_key_edit.secret = true
	_api_key_edit.placeholder_text = "sk-..."
	_api_key_edit.text_changed.connect(_on_ai_key_changed)
	key_row.add_child(_api_key_edit)
	key_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_api_key_visible_btn = Button.new()
	_api_key_visible_btn.text = "👁"
	_api_key_visible_btn.tooltip_text = "显示/隐藏 API Key"
	_api_key_visible_btn.custom_minimum_size.x = 32
	_api_key_visible_btn.toggled.connect(_on_ai_key_visible_toggled)
	key_row.add_child(_api_key_visible_btn)
	tab.add_child(key_row)

	# 模型名
	var model_row := HBoxContainer.new()
	model_row.add_theme_constant_override("separation", 6)
	tab.add_child(model_row)

	model_row.add_child(_make_label("模型名"))

	_model_edit = LineEdit.new()
	_model_edit.placeholder_text = "gpt-3.5-turbo"
	_model_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_edit.text_changed.connect(_on_model_changed)
	model_row.add_child(_model_edit)

	_refresh_models_btn = Button.new()
	_refresh_models_btn.text = "获取可用模型"
	_refresh_models_btn.disabled = true
	_refresh_models_btn.pressed.connect(_on_fetch_models)
	model_row.add_child(_refresh_models_btn)

	# Temperature
	tab.add_child(_make_separator())
	var temp_row := HBoxContainer.new()
	temp_row.add_theme_constant_override("separation", 8)
	tab.add_child(temp_row)

	temp_row.add_child(_make_label("Temperature"))

	_temperature_label = Label.new()
	_temperature_label.custom_minimum_size.x = 40
	_temperature_label.text = "0.3"
	temp_row.add_child(_temperature_label)

	_temperature_slider = HSlider.new()
	_temperature_slider.min_value = 0.0
	_temperature_slider.max_value = 1.5
	_temperature_slider.step = 0.05
	_temperature_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_temperature_slider.value_changed.connect(_on_temperature_changed)
	temp_row.add_child(_temperature_slider)

	# Max Tokens
	var tokens_row := HBoxContainer.new()
	tokens_row.add_theme_constant_override("separation", 8)
	tab.add_child(tokens_row)

	tokens_row.add_child(_make_label("Max Tokens"))

	_max_tokens_spin = SpinBox.new()
	_max_tokens_spin.min_value = 64
	_max_tokens_spin.max_value = 4096
	_max_tokens_spin.step = 64
	_max_tokens_spin.value = 512
	_max_tokens_spin.value_changed.connect(_on_max_tokens_changed)
	tokens_row.add_child(_max_tokens_spin)

	# 测试连接
	tab.add_child(_make_separator())
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 8)
	tab.add_child(test_row)

	_test_ai_btn = Button.new()
	_test_ai_btn.text = "测试连接"
	_test_ai_btn.disabled = true
	_test_ai_btn.pressed.connect(_on_test_ai)
	test_row.add_child(_test_ai_btn)

	_test_ai_result = Label.new()
	_test_ai_result.add_theme_font_size_override("font_size", 12)
	test_row.add_child(_test_ai_result)

	# 弹性填充
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_child(spacer)

	# ── 模型选择弹窗 ──
	_model_selector = AcceptDialog.new()
	_model_selector.title = "选择模型"
	_model_selector.min_size = Vector2i(450, 350)
	_model_selector.hide()
	tab.add_child(_model_selector)

	var ms_margin := MarginContainer.new()
	ms_margin.add_theme_constant_override("margin_left", 8)
	ms_margin.add_theme_constant_override("margin_right", 8)
	ms_margin.add_theme_constant_override("margin_top", 8)
	ms_margin.add_theme_constant_override("margin_bottom", 8)
	ms_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_model_selector.add_child(ms_margin)

	_model_list = ItemList.new()
	_model_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_model_list.select_mode = ItemList.SELECT_SINGLE
	_model_list.item_activated.connect(_on_model_selected)
	_model_list.item_selected.connect(_on_model_preview)
	ms_margin.add_child(_model_list)


# ═══════════════════════════════════════
#  标签页 3：术语管理
# ═══════════════════════════════════════

func _build_glossary_tab() -> void:
	var tab := VBoxContainer.new()
	tab.name = "术语管理"
	_tab_container.add_child(tab)

	var hint := Label.new()
	hint.text = "以下术语在翻译时将保持原文不翻译。可增删自定义术语。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(0.7, 0.7, 0.7)
	tab.add_child(hint)

	# 术语列表
	_term_item_list = ItemList.new()
	_term_item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_term_item_list.select_mode = ItemList.SELECT_SINGLE
	tab.add_child(_term_item_list)

	# 操作行：新增 + 删除 + 重置
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	tab.add_child(action_row)

	_new_term_edit = LineEdit.new()
	_new_term_edit.placeholder_text = "输入新术语"
	_new_term_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_term_edit.text_submitted.connect(_on_add_term)
	action_row.add_child(_new_term_edit)

	_add_term_btn = Button.new()
	_add_term_btn.text = "添加"
	_add_term_btn.pressed.connect(_on_add_term)
	action_row.add_child(_add_term_btn)

	action_row.add_child(_make_spacer())

	var remove_btn := Button.new()
	remove_btn.text = "删除选中"
	remove_btn.pressed.connect(_on_remove_term)
	action_row.add_child(remove_btn)

	_reset_glossary_btn = Button.new()
	_reset_glossary_btn.text = "恢复默认"
	_reset_glossary_btn.pressed.connect(_on_reset_glossary)
	action_row.add_child(_reset_glossary_btn)


# ═══════════════════════════════════════
#  标签页 4：其他设置
# ═══════════════════════════════════════

func _build_other_tab() -> void:
	var tab := VBoxContainer.new()
	tab.name = "其他设置"
	_tab_container.add_child(tab)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_child(scroll)

	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)

	# ── 禁止翻译 ──
	var dt_group := VBoxContainer.new()
	dt_group.add_theme_constant_override("separation", 4)
	inner.add_child(dt_group)

	_disable_translate_cb = CheckBox.new()
	_disable_translate_cb.text = "禁止翻译（不再自动翻译名称和描述文本）"
	_disable_translate_cb.toggled.connect(_on_disable_translate_toggled)
	dt_group.add_child(_disable_translate_cb)

	var dt_hint := Label.new()
	dt_hint.text = "启用后，翻译 API 不再自动翻译资产名称和详情说明，强制翻译不可用。"
	dt_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dt_hint.add_theme_font_size_override("font_size", 11)
	dt_hint.modulate = Color(0.7, 0.7, 0.7)
	dt_group.add_child(dt_hint)

	# ── 强制翻译 ──
	var ft_group := VBoxContainer.new()
	ft_group.add_theme_constant_override("separation", 4)
	inner.add_child(ft_group)

	_force_translate_cb = CheckBox.new()
	_force_translate_cb.text = "强制翻译（跳过缓存，始终调用翻译 API）"
	_force_translate_cb.toggled.connect(_on_force_translate_toggled)
	ft_group.add_child(_force_translate_cb)

	var ft_hint := Label.new()
	ft_hint.text = "启用后即使缓存中已有翻译结果，也会重新调用翻译 API 获取最新翻译。"
	ft_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ft_hint.add_theme_font_size_override("font_size", 11)
	ft_hint.modulate = Color(0.7, 0.7, 0.7)
	ft_group.add_child(ft_hint)

	# ── 术语保护 ──
	inner.add_child(_make_separator())

	var gs_title := Label.new()
	gs_title.text = "术语保护"
	gs_title.add_theme_font_size_override("font_size", 14)
	inner.add_child(gs_title)

	var gs_hint := Label.new()
	gs_hint.text = "勾选后，对应内容中的 GD 术语（如 GDScript、Node2D 等）在翻译时将保持原文不翻译。"
	gs_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gs_hint.add_theme_font_size_override("font_size", 11)
	gs_hint.modulate = Color(0.7, 0.7, 0.7)
	inner.add_child(gs_hint)

	var gs_row := HBoxContainer.new()
	gs_row.add_theme_constant_override("separation", 12)
	inner.add_child(gs_row)

	_glossary_title_cb = CheckBox.new()
	_glossary_title_cb.text = "名称"
	_glossary_title_cb.toggled.connect(_on_glossary_title_toggled)
	gs_row.add_child(_glossary_title_cb)

	_glossary_body_cb = CheckBox.new()
	_glossary_body_cb.text = "正文（预留）"
	_glossary_body_cb.toggled.connect(_on_glossary_body_toggled)
	gs_row.add_child(_glossary_body_cb)

	# ── 其他设置 ──
	inner.add_child(_make_separator())


# ═══════════════════════════════════════
#  标签页 5：缓存管理
# ═══════════════════════════════════════

func _build_cache_tab() -> void:
	var tab := VBoxContainer.new()
	tab.name = "缓存管理"
	_tab_container.add_child(tab)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_child(scroll)

	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inner)

	# ── 缓存统计 ──
	var stats_title := Label.new()
	stats_title.text = "缓存统计"
	stats_title.add_theme_font_size_override("font_size", 14)
	inner.add_child(stats_title)

	_cache_stats_label = Label.new()
	_cache_stats_label.text = "加载中…"
	_cache_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cache_stats_label.add_theme_font_size_override("font_size", 12)
	_cache_stats_label.modulate = Color(0.7, 0.7, 0.7)
	inner.add_child(_cache_stats_label)

	# ── 清除按钮 ──
	inner.add_child(_make_separator())

	var clear_title := Label.new()
	clear_title.text = "清除缓存"
	clear_title.add_theme_font_size_override("font_size", 14)
	inner.add_child(clear_title)

	var clear_row := HBoxContainer.new()
	clear_row.add_theme_constant_override("separation", 6)
	inner.add_child(clear_row)

	_clear_cache_trans_btn = Button.new()
	_clear_cache_trans_btn.text = "清除翻译缓存"
	_clear_cache_trans_btn.pressed.connect(_on_clear_cache.bind("translation"))
	clear_row.add_child(_clear_cache_trans_btn)

	_clear_cache_summ_btn = Button.new()
	_clear_cache_summ_btn.text = "清除总结缓存"
	_clear_cache_summ_btn.pressed.connect(_on_clear_cache.bind("summary"))
	clear_row.add_child(_clear_cache_summ_btn)

	_clear_cache_interp_btn = Button.new()
	_clear_cache_interp_btn.text = "清除解读缓存"
	_clear_cache_interp_btn.pressed.connect(_on_clear_cache.bind("interpretation"))
	clear_row.add_child(_clear_cache_interp_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_row.add_child(spacer)

	_clear_cache_all_btn = Button.new()
	_clear_cache_all_btn.text = "清除全部"
	_clear_cache_all_btn.modulate = Color(0.9, 0.4, 0.4)
	_clear_cache_all_btn.pressed.connect(_on_clear_cache.bind("all"))
	clear_row.add_child(_clear_cache_all_btn)

	# ── 搜索条目 ──
	inner.add_child(_make_separator())

	var search_title := Label.new()
	search_title.text = "搜索与逐条管理"
	search_title.add_theme_font_size_override("font_size", 14)
	inner.add_child(search_title)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	inner.add_child(filter_row)

	filter_row.add_child(_make_label("缓存类型"))

	_cache_filter_opt = OptionButton.new()
	_cache_filter_opt.add_item("翻译缓存", 0)
	_cache_filter_opt.add_item("总结缓存", 1)
	_cache_filter_opt.add_item("智能解读", 2)
	_cache_filter_opt.item_selected.connect(_on_cache_filter_changed)
	filter_row.add_child(_cache_filter_opt)

	inner.add_child(_make_label("资产 ID (支持部分匹配)"))

	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 6)
	inner.add_child(search_row)

	_cache_search_edit = LineEdit.new()
	_cache_search_edit.placeholder_text = "输入 asset_id 搜索…"
	_cache_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cache_search_edit.text_submitted.connect(_on_cache_search)
	search_row.add_child(_cache_search_edit)

	_cache_search_btn = Button.new()
	_cache_search_btn.text = "搜索"
	_cache_search_btn.pressed.connect(_on_cache_search)
	search_row.add_child(_cache_search_btn)

	_cache_delete_btn = Button.new()
	_cache_delete_btn.text = "删除选中条目"
	_cache_delete_btn.disabled = true
	_cache_delete_btn.pressed.connect(_on_cache_delete_selected)
	search_row.add_child(_cache_delete_btn)

	_cache_result_list = ItemList.new()
	_cache_result_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cache_result_list.custom_minimum_size.y = 120
	_cache_result_list.select_mode = ItemList.SELECT_SINGLE
	_cache_result_list.item_selected.connect(_on_cache_result_selected)
	inner.add_child(_cache_result_list)


# ═══════════════════════════════════════
#  值加载 / 保存
# ═══════════════════════════════════════

func _load_values() -> void:
	# 翻译引擎
	if _settings.translation_engine == "baidu":
		_baidu_engine_radio.button_pressed = true
	else:
		_ai_engine_radio.button_pressed = true

	_app_id_edit.text = _settings.baidu_app_id
	_secret_key_edit.text = _settings.baidu_secret_key
	_interval_slider.value = _settings.request_interval
	_update_interval_label()

	# AI
	_api_url_edit.text = _settings.ai_api_url
	_api_key_edit.text = _settings.ai_api_key
	_model_edit.text = _settings.ai_model
	_temperature_slider.value = _settings.ai_temperature
	_temperature_label.text = "%.2f" % _settings.ai_temperature
	_max_tokens_spin.value = _settings.ai_max_tokens

	# 术语
	_refresh_glossary_list()

	# 其他
	_disable_translate_cb.button_pressed = _settings.disable_translate
	_force_translate_cb.button_pressed = _settings.force_translate
	_force_translate_cb.disabled = _settings.disable_translate
	_glossary_title_cb.button_pressed = _settings.glossary_protect_title
	_glossary_body_cb.button_pressed = _settings.glossary_protect_body
	_cache_filter_opt.select(0)
	_refresh_cache_stats()


func _save() -> void:
	_settings.translation_engine = "baidu" if _baidu_engine_radio.button_pressed else "ai"
	_settings.baidu_app_id = _app_id_edit.text
	_settings.baidu_secret_key = _secret_key_edit.text
	_settings.request_interval = _interval_slider.value

	_settings.ai_api_url = _api_url_edit.text
	_settings.ai_api_key = _api_key_edit.text
	_settings.ai_model = _model_edit.text
	_settings.ai_temperature = _temperature_slider.value
	_settings.ai_max_tokens = int(_max_tokens_spin.value)

	_settings.disable_translate = _disable_translate_cb.button_pressed
	_settings.force_translate = _force_translate_cb.button_pressed
	_settings.glossary_protect_title = _glossary_title_cb.button_pressed
	_settings.glossary_protect_body = _glossary_body_cb.button_pressed

	_settings.save_settings()


# ═══════════════════════════════════════
#  信号处理
# ═══════════════════════════════════════

func _on_engine_toggled(_toggled: bool, engine: String) -> void:
	if engine == "baidu":
		_settings.translation_engine = "baidu"
	else:
		_settings.translation_engine = "ai"


func _on_baidu_engine_pressed() -> void:
	OS.shell_open("https://fanyi-api.baidu.com/?ext_channel=pcPinzhuan&fr=pcHeader")


func _on_app_id_changed(_new_text: String) -> void:
	_update_test_btn_state()
	_settings.baidu_test_ok = true  # 凭据变更，重置测试状态


func _on_secret_key_changed(_new_text: String) -> void:
	_update_test_btn_state()
	_settings.baidu_test_ok = true  # 凭据变更，重置测试状态


func _on_secret_visible_toggled(toggled: bool) -> void:
	_secret_key_edit.secret = not toggled


func _on_interval_changed(value: float) -> void:
	_settings.request_interval = value
	_update_interval_label()


func _update_interval_label() -> void:
	_interval_label.text = "%.1f 秒" % _interval_slider.value


func _on_test_translation() -> void:
	var app_id := _app_id_edit.text.strip_edges()
	var secret_key := _secret_key_edit.text.strip_edges()
	if app_id.is_empty() or secret_key.is_empty():
		_test_trans_result.text = "❌ 请先填入 APP ID 和 Secret Key"
		_test_trans_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.baidu_test_ok = false
		settings_saved.emit()
		return

	_test_trans_result.text = "测试中..."
	_test_trans_result.modulate = Color(0.8, 0.8, 0.2)

	var http := HTTPRequest.new()
	add_child(http)
	var query := "Hello World"
	var salt := str(Time.get_unix_time_from_system())
	var raw := app_id + query + salt + secret_key
	var sign := raw.md5_text()
	var body := "q=%s&from=en&to=zh&appid=%s&salt=%s&sign=%s" % \
		[query.uri_encode(), app_id.uri_encode(), salt.uri_encode(), sign.uri_encode()]
	var headers := ["Content-Type: application/x-www-form-urlencoded"]

	var err := http.request("https://fanyi-api.baidu.com/api/trans/vip/translate", headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_test_trans_result.text = "❌ 请求发起失败 (err=%d)" % err
		_test_trans_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.baidu_test_ok = false
		settings_saved.emit()
		http.queue_free()
		return

	var result = await http.request_completed
	http.queue_free()

	var response_code: int = result[1]
	var body_bytes: PackedByteArray = result[3]
	var body_str := body_bytes.get_string_from_utf8()

	if response_code != 200:
		_test_trans_result.text = "❌ HTTP %d" % response_code
		_test_trans_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.baidu_test_ok = false
		settings_saved.emit()
		return

	var json := JSON.new()
	var parse_err := json.parse(body_str)
	if parse_err != OK:
		_test_trans_result.text = "❌ 响应解析失败"
		_test_trans_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.baidu_test_ok = false
		settings_saved.emit()
		return

	var data: Dictionary = json.data
	if data.has("error_code"):
		var msg = data.get("error_msg", "未知错误")
		_test_trans_result.text = "❌ %s" % msg
		_test_trans_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.baidu_test_ok = false
		settings_saved.emit()
		return

	if data.has("trans_result"):
		var trans = data["trans_result"]
		if trans is Array and not trans.is_empty():
			var dst = trans[0].get("dst", "")
			_test_trans_result.text = "✅ 成功：%s" % dst
			_test_trans_result.modulate = Color(0.2, 0.8, 0.2)
			_settings.baidu_test_ok = true
			settings_saved.emit()
			return

	_test_trans_result.text = "❌ 未预期的响应格式"
	_test_trans_result.modulate = Color(0.8, 0.2, 0.2)
	_settings.baidu_test_ok = false
	settings_saved.emit()


func _on_ai_url_changed(_new_text: String) -> void:
	_update_ai_test_btn_state()


func _on_ai_key_changed(_new_text: String) -> void:
	_update_ai_test_btn_state()


func _on_model_changed(_new_text: String) -> void:
	_update_ai_test_btn_state()


func _on_ai_key_visible_toggled(toggled: bool) -> void:
	_api_key_edit.secret = not toggled


func _on_temperature_changed(value: float) -> void:
	_temperature_label.text = "%.2f" % value


func _on_max_tokens_changed(value: float) -> void:
	_settings.ai_max_tokens = int(value)


func _on_preset_selected(index: int) -> void:
	match _preset_opt.get_item_id(index):
		0:  # OpenAI
			_api_url_edit.text = "https://api.openai.com/v1/chat/completions"
			_model_edit.text = "gpt-3.5-turbo"
		1:  # DeepSeek
			_api_url_edit.text = "https://api.deepseek.com/v1/chat/completions"
			_model_edit.text = "deepseek-chat"
		2:  # 通义千问
			_api_url_edit.text = "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions"
			_model_edit.text = "qwen-turbo"
		3:  # 硅基流动
			_api_url_edit.text = "https://api.siliconflow.cn/v1/chat/completions"
			_model_edit.text = "Qwen/Qwen2.5-7B-Instruct"
		4:  # 自定义
			pass


func _on_test_ai() -> void:
	var api_url := _api_url_edit.text.strip_edges()
	var api_key := _api_key_edit.text.strip_edges()
	var model := _model_edit.text.strip_edges()

	if api_url.is_empty() or api_key.is_empty():
		_test_ai_result.text = "❌ 请先填入 API 地址和 API Key"
		_test_ai_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.ai_test_ok = false
		settings_saved.emit()
		return

	_test_ai_result.text = "测试中..."
	_test_ai_result.modulate = Color(0.8, 0.8, 0.2)

	var http := HTTPRequest.new()
	add_child(http)

	var request_body := JSON.stringify({
		model = model if not model.is_empty() else "gpt-3.5-turbo",
		messages = [{"role": "user", "content": "Respond with only the word: OK"}],
		max_tokens = 10,
		temperature = _temperature_slider.value
	})

	var headers := [
		"Content-Type: application/json",
		"Authorization: Bearer %s" % api_key
	]

	var err := http.request(api_url, headers, HTTPClient.METHOD_POST, request_body)
	if err != OK:
		_test_ai_result.text = "❌ 请求发起失败 (err=%d)" % err
		_test_ai_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.ai_test_ok = false
		settings_saved.emit()
		http.queue_free()
		return

	var result = await http.request_completed
	http.queue_free()

	var response_code: int = result[1]
	var body_bytes: PackedByteArray = result[3]
	var body_str := body_bytes.get_string_from_utf8()

	if response_code != 200:
		_test_ai_result.text = "❌ HTTP %d" % response_code
		_test_ai_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.ai_test_ok = false
		settings_saved.emit()
		return

	var json := JSON.new()
	var parse_err := json.parse(body_str)
	if parse_err != OK:
		_test_ai_result.text = "❌ 响应解析失败"
		_test_ai_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.ai_test_ok = false
		settings_saved.emit()
		return

	var data: Dictionary = json.data
	if data.has("error"):
		var msg = data["error"]
		if msg is Dictionary:
			msg = msg.get("message", str(msg))
		_test_ai_result.text = "❌ %s" % msg
		_test_ai_result.modulate = Color(0.8, 0.2, 0.2)
		_settings.ai_test_ok = false
		settings_saved.emit()
		return

	if data.has("choices") and data["choices"] is Array and not data["choices"].is_empty():
		var content = data["choices"][0].get("message", {}).get("content", "")
		_test_ai_result.text = "✅ 成功：%s" % content.strip_edges()
		_test_ai_result.modulate = Color(0.2, 0.8, 0.2)
		_settings.ai_test_ok = true
		settings_saved.emit()
		return

	_test_ai_result.text = "❌ 未预期的响应格式"
	_test_ai_result.modulate = Color(0.8, 0.2, 0.2)
	_settings.ai_test_ok = false
	settings_saved.emit()


func _on_fetch_models() -> void:
	var api_url := _api_url_edit.text.strip_edges()
	var api_key := _api_key_edit.text.strip_edges()
	if api_url.is_empty() or api_key.is_empty():
		return

	# 构造模型列表 API 地址
	var models_url := api_url.replace("chat/completions", "models")

	var http := HTTPRequest.new()
	add_child(http)

	var headers := [
		"Content-Type: application/json",
		"Authorization: Bearer %s" % api_key
	]

	var err := http.request(models_url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return

	var result = await http.request_completed
	http.queue_free()

	var response_code: int = result[1]
	var body_bytes: PackedByteArray = result[3]
	var body_str := body_bytes.get_string_from_utf8()

	if response_code != 200:
		return

	var json := JSON.new()
	var parse_err := json.parse(body_str)
	if parse_err != OK:
		return

	var data: Dictionary = json.data
	if not data.has("data"):
		return

	var models: Array = data["data"]
	if models.is_empty():
		return

	_model_list.clear()
	var i := 0
	for m in models:
		if m is Dictionary and m.has("id"):
			var mid := str(m["id"])
			# 只保留 chat/completion 类模型（过滤 embedding 等）
			var obj: String = m.get("object", "")
			if obj == "model" or obj.is_empty():
				_model_list.add_item(mid)
				i += 1

	if _model_list.item_count == 0:
		return

	_model_selector.popup_centered()


func _on_model_selected(index: int) -> void:
	# 双击确认：填入模型名并关闭
	var model_name := _model_list.get_item_text(index)
	if not model_name.is_empty():
		_model_edit.text = model_name
	_model_selector.hide()


func _on_model_preview(index: int) -> void:
	# 单击预览：临时填入模型名（不关闭）
	var model_name := _model_list.get_item_text(index)
	if not model_name.is_empty():
		_model_edit.text = model_name


func _on_add_term(_text := "") -> void:
	var term := _new_term_edit.text.strip_edges()
	if term.is_empty():
		return
	_settings.add_glossary_term(term)
	_new_term_edit.text = ""
	_refresh_glossary_list()


func _on_remove_term() -> void:
	var selected := _term_item_list.get_selected_items()
	if selected.is_empty():
		return
	if selected[0] >= 0 and selected[0] < len(_settings.glossary_terms):
		_settings.remove_glossary_term(_settings.glossary_terms[selected[0]])
		_refresh_glossary_list()


func _on_reset_glossary() -> void:
	_settings.reset_glossary()
	_refresh_glossary_list()


func _refresh_glossary_list() -> void:
	_term_item_list.clear()
	for term in _settings.glossary_terms:
		_term_item_list.add_item(term)


# ── 其他设置处理 ──

func _on_disable_translate_toggled(toggled: bool) -> void:
	_settings.disable_translate = toggled
	_force_translate_cb.disabled = toggled
	if toggled:
		_force_translate_cb.button_pressed = false
		_settings.force_translate = false


func _on_force_translate_toggled(toggled: bool) -> void:
	_settings.force_translate = toggled


func _on_glossary_title_toggled(toggled: bool) -> void:
	_settings.glossary_protect_title = toggled


func _on_glossary_body_toggled(toggled: bool) -> void:
	_settings.glossary_protect_body = toggled


# ── 缓存管理信号处理 ──

func _on_clear_cache(type: String) -> void:
	# 直接通过 CacheManager 清除指定类型
	_cache.clear(type)
	_refresh_cache_stats()
	_cache_result_list.clear()
	_cache_delete_btn.disabled = true
	_cache_search_edit.text = ""


func _refresh_cache_stats() -> void:
	var t_count := _cache.get_cached_count("translation")
	var s_count := _cache.get_cached_count("summary")
	var i_count := _cache.get_cached_count("interpretation")
	var t_size := _cache.get_cache_size("translation")
	var s_size := _cache.get_cache_size("summary")
	var i_size := _cache.get_cache_size("interpretation")

	_cache_stats_label.text = "翻译: %d 条 (%s)   |   总结: %d 条 (%s)   |   解读: %d 条 (%s)" % [
		t_count, _format_size(t_size),
		s_count, _format_size(s_size),
		i_count, _format_size(i_size)
	]


func _format_size(bytes: int) -> String:
	if bytes < 1024:
		return "%d B" % bytes
	elif bytes < 1024 * 1024:
		return "%.1f KB" % (bytes / 1024.0)
	else:
		return "%.1f MB" % (bytes / (1024.0 * 1024.0))


func _get_cache_type() -> String:
	match _cache_filter_opt.selected:
		0: return "translation"
		1: return "summary"
		2: return "interpretation"
	return "translation"


func _on_cache_filter_changed(_index: int) -> void:
	_cache_result_list.clear()
	_cache_delete_btn.disabled = true


func _on_cache_search(_text := "") -> void:
	var query := _cache_search_edit.text.strip_edges()
	if query.is_empty():
		return

	var cache_type := _get_cache_type()
	var all_ids := _cache.get_all_ids(cache_type)
	print("[AssetZH] cache search: type=%s | query='%s' | total_ids=%d" % [cache_type, query, all_ids.size()])
	_cache_result_list.clear()
	_cache_delete_btn.disabled = true

	for aid in all_ids:
		if query.is_empty() or aid.find(query) >= 0:
			var entry := _cache.get_entry(cache_type, aid)
			var label := "asset_id: %s" % aid
			if entry.has("title_zh") and not entry["title_zh"].is_empty():
				label += "  |  %s" % entry["title_zh"]
			if entry.has("brief") and not entry["brief"].is_empty():
				var brief := str(entry["brief"])
				if brief.length() > 40:
					brief = brief.left(40) + "..."
				label += "  |  %s" % brief
			if entry.has("text_len"):
				label += "  |  %d 字符" % entry["text_len"]
			_cache_result_list.add_item(label)
			print("[AssetZH]   match: %s" % label)


func _on_cache_result_selected(_index: int) -> void:
	_cache_delete_btn.disabled = false


func _on_cache_delete_selected() -> void:
	var selected := _cache_result_list.get_selected_items()
	if selected.is_empty():
		return

	var item_text := _cache_result_list.get_item_text(selected[0])
	# 从 item_text 提取 asset_id：格式 "asset_id: 123  |  title"
	var colon_idx := item_text.find(":")
	if colon_idx < 0:
		return
	# 找到 ":" 后的空格后数字
	var after_colon := item_text.substr(colon_idx + 1).strip_edges()
	var space_idx := after_colon.find(" ")
	var id_str := after_colon if space_idx < 0 else after_colon.substr(0, space_idx)
	id_str = id_str.strip_edges()
	if id_str.is_empty():
		return

	var cache_type := _get_cache_type()
	_cache.delete_entry(cache_type, id_str)

	# 刷新列表
	_cache_result_list.remove_item(selected[0])
	_cache_delete_btn.disabled = true
	_refresh_cache_stats()


func _update_test_btn_state() -> void:
	_test_trans_btn.disabled = _app_id_edit.text.is_empty() or _secret_key_edit.text.is_empty()


func _update_ai_test_btn_state() -> void:
	var has_creds := not _api_url_edit.text.is_empty() and not _api_key_edit.text.is_empty()
	_test_ai_btn.disabled = not has_creds
	_refresh_models_btn.disabled = not has_creds


func _on_close() -> void:
	_save()
	hide()
	settings_saved.emit()


# ═══════════════════════════════════════
#  工具方法
# ═══════════════════════════════════════

func _make_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.modulate = Color(0.8, 0.8, 0.8)
	return l


func _make_separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.custom_minimum_size.y = 8
	return sep


func _make_spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s
