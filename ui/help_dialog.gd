@tool
extends AcceptDialog


func _init() -> void:
	title = "帮助 - 中文资产助手 使用说明"
	min_size = Vector2(960, 640)
	size = Vector2(960, 640)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)# 垞加间距
	scroll.add_child(vbox)

	# 标题
	var title_label := Label.new()
	title_label.text = "AssetZH - 中文资产助手 "
	title_label.add_theme_font_size_override("font_size", 26)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_label)

	vbox.add_child(_make_separator())

	# 功能说明列表
	var items := [
		"浏览：从 Godot 官方资产商店拉取资产列表，展示为卡片形式。",
		"翻译：自动将英文名称和说明翻译为中文，支持百度翻译和 AI 模型翻译。",
		"特性分析：调用 AI 对资产进行快速的特性分析和关键词提取。",
		"智能解读：调用 AI 对资产进行详细解读，输出功能介绍、使用说明等。",
		"搜索：按名称搜索资产，自动收集所有页面并筛选匹配结果。",
		"下载与安装：一键下载和安装资产到当前项目。",
		"已安装管理：查看已安装的资产列表，支持卸载。",
		"术语管理：可添加自定义术语以确保翻译准确。",
	]

	var section_label := Label.new()
	section_label.text = "主要功能"
	section_label.add_theme_font_size_override("font_size", 20)
	vbox.add_child(section_label)

	for item in items:
		var item_label := Label.new()
		item_label.text = "  •  %s" % item
		item_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_label.add_theme_font_size_override("font_size", 18)
		vbox.add_child(item_label)

	vbox.add_child(_make_separator())

	# 使用提示
	var tip_label := Label.new()
	tip_label.text = "使用提示：首次使用请先点击右上角 ⚙ 设置按钮，配置翻译 API。"
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.add_theme_font_size_override("font_size", 20)
	tip_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vbox.add_child(tip_label)

	var config_item :=[
		"翻译 API 配置：在设置中选择翻译 API，支持百度翻译和 AI 模型,默认使用百度翻译。",
		"百度翻译：只翻译资产名称和详细说明（点击资产卡片弹出详情页面后才翻译详细说明）。",		
		"AI 模型翻译：默认值进行特性分析和智能解读，若选择作为翻译模型，会调用 AI 模型进行翻译。",
		"AI模型支持自定义：在设置中添加自定义 AI 模型，在预设模型中选择。",
		"AI 模型测试：配置完模型后，点击 测试连接 按钮，检查模型是否正常工作。",
		"术语管理：在设置中添加自定义术语，用于翻译资产名称和说明。",
	]
	for item in config_item:
		var item_label := Label.new()
		item_label.text = "  •  %s" % item
		item_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_label.add_theme_font_size_override("font_size", 18)
		vbox.add_child(item_label)

	

	get_ok_button().text = "知道了"
	get_ok_button().add_theme_font_size_override("font_size", 20)



func _make_separator() -> HSeparator:
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 8)
	return sep