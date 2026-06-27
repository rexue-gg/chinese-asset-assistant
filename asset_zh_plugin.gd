@tool
extends EditorPlugin

const PLUGIN_TITLE = "AssetZH"

var _dock: Control
var _settings_dialog: AcceptDialog
var _help_dialog: AcceptDialog
var _fetcher: Node
var _engine: TranslationEngine
var _cache: CacheManager
var _settings: PluginSettings
var _summarizer: Node
var _detail_window: Window
var _network: Node
var _downloader: Node

# 当前页资产列表（供翻译回调做 asset_id 映射）
var _current_assets: Array = []


func _enter_tree() -> void:
	# 0. 初始化配置与缓存
	_settings = PluginSettings.new()
	_cache = CacheManager.new()

	# 1. 注册「项目 → 工具」菜单项
	add_tool_menu_item(PLUGIN_TITLE, _on_tool_pressed)

	# 2. 使用 main_dock 作为底部面板
	_dock = preload("ui/main_dock.gd").new()
	_dock.open_settings.connect(_on_open_settings)
	_dock.open_help.connect(_on_open_help)
	_dock.page_changed.connect(_on_page_changed)
	_dock.page_size_changed.connect(_on_page_size_changed)
	_dock.search_changed.connect(_on_search_changed)
	_dock.tab_changed.connect(_on_tab_changed)
	_dock.card_clicked.connect(_on_card_clicked)
	_dock.summarize_requested.connect(_on_summarize)
	_dock.resummarize_requested.connect(_on_resummarize)
	_dock.interpret_requested.connect(_on_interpret)
	_dock.retry_translate_requested.connect(_on_retry_translate)
	add_control_to_bottom_panel(_dock, PLUGIN_TITLE)
	make_bottom_panel_item_visible(_dock)

	# 3. 懒加载设置对话框
	_settings_dialog = preload("ui/settings_dialog.gd").new()
	_settings_dialog._settings = _settings  # 共享同一个 PluginSettings 实例
	_settings_dialog.clear_cache_requested.connect(_on_clear_cache_requested)
	_settings_dialog.settings_saved.connect(_update_help_button_state)
	get_editor_interface().get_base_control().add_child(_settings_dialog)

	# 3.5. 帮助对话框
	_help_dialog = preload("ui/help_dialog.gd").new()
	get_editor_interface().get_base_control().add_child(_help_dialog)

	# 4. 创建详情弹窗
	_detail_window = preload("ui/asset_detail.gd").new()
	_detail_window.interpret_requested.connect(_on_interpret)
	_detail_window.download_requested.connect(_on_download)
	_detail_window.install_requested.connect(_on_install_asset)
	_detail_window.uninstall_requested.connect(_on_uninstall_asset)
	_detail_window.close_requested.connect(_on_detail_closed)
	get_editor_interface().get_base_control().add_child(_detail_window)

	# 5. 创建资产数据获取器（挂到 dock 下）
	_fetcher = preload("core/asset_fetcher.gd").new()
	_dock.add_child(_fetcher)
	_fetcher.fetch_completed.connect(_on_fetch_completed)
	_fetcher.fetch_error.connect(_on_fetch_error)
	_fetcher.detail_fetched.connect(_on_detail_fetched)

	# 6. 创建翻译引擎（共享配置）
	_engine = preload("core/translation_engine.gd").new()
	_engine.configure(_settings)
	_dock.add_child(_engine)
	_engine.batch_translated.connect(_on_translated)
	_engine.translate_error.connect(_on_translate_error)

	# 7. 创建总结器
	_summarizer = preload("core/summarizer.gd").new()
	_dock.add_child(_summarizer)
	_summarizer.summarize_completed.connect(_on_summarize_completed)
	_summarizer.summarize_error.connect(_on_summarize_error)
	_summarizer.interpret_completed.connect(_on_interpret_completed)
	_summarizer.interpret_error.connect(_on_interpret_error)

	# 8. 创建下载器
	_downloader = preload("download/asset_downloader.gd").new()
	_dock.add_child(_downloader)
	_downloader.download_progress.connect(_on_download_progress)
	_downloader.download_completed.connect(_on_download_completed)
	_downloader.download_error.connect(_on_download_error)
	_downloader.install_completed.connect(_on_install_completed)
	_downloader.install_error.connect(_on_install_error)

	# 9. 创建网络检测器
	_network = preload("core/network_checker.gd").new()
	_dock.add_child(_network)
	_network.network_unavailable.connect(_on_network_unavailable)
	_network.network_available.connect(_on_network_available)

	# 9. 触发首次数据加载
	var api_page: int = int(_dock.get_current_page() - 1)
	_fetcher.fetch(api_page, int(_dock.get_page_size()))

	# 10. 首次使用检查
	_check_first_use()

	print("[AssetZH] loaded")


func _exit_tree() -> void:
	remove_tool_menu_item(PLUGIN_TITLE)

	if is_instance_valid(_dock):
		remove_control_from_bottom_panel(_dock)
		_dock.queue_free()

	if is_instance_valid(_settings_dialog):
		_settings_dialog.queue_free()

	if is_instance_valid(_help_dialog):
		_help_dialog.queue_free()

	if is_instance_valid(_detail_window):
		_detail_window.queue_free()

	print("[AssetZH] unloaded")


# ── 首次使用引导 ──

var _first_use_checked: bool = false

func _check_first_use() -> void:
	if _first_use_checked:
		return
	_first_use_checked = true

	_settings.load_settings()
	_update_help_button_state()

	var has_config := false
	match _settings.translation_engine:
		"baidu":
			has_config = not _settings.baidu_app_id.is_empty() and not _settings.baidu_secret_key.is_empty()
		"ai":
			has_config = not _settings.ai_api_url.is_empty() and not _settings.ai_api_key.is_empty()

	if not has_config:
		_dock.show_banner("💡 首次使用请先在「设置」中配置翻译 API（百度或 AI 模型），才能进行中文翻译", "info")


# ── 网络状态 ──

func _on_network_unavailable() -> void:
	if is_instance_valid(_dock):
		_dock.show_banner("🌐 网络不可用，无法获取资产数据。请检查网络连接后重试", "error")
	print("[AssetZH] network unavailable")


func _on_network_available() -> void:
	if is_instance_valid(_dock):
		_dock.hide_banner()
		if _current_tab == "installed":
			_show_installed_assets()
		else:
			var api_page: int = int(_dock.get_current_page() - 1)
			_fetcher.fetch(api_page, int(_dock.get_page_size()))
	print("[AssetZH] network available, refreshing")


# ── 工具菜单 ──

func _on_tool_pressed() -> void:
	print("[AssetZH] menu pressed")


func _on_open_settings() -> void:
	_settings.load_settings()
	_update_help_button_state()
	_settings_dialog.popup_centered()
	_dock.hide_banner()


func _on_open_help() -> void:
	_help_dialog.popup_centered()


func _update_help_button_state() -> void:
	var baidu_configured := not _settings.baidu_app_id.is_empty() and not _settings.baidu_secret_key.is_empty()
	var ai_configured := not _settings.ai_api_url.is_empty() and not _settings.ai_api_key.is_empty()

	# 连接测试结果权重：配置了但测试失败 → 视为不可用
	var baidu_ok := baidu_configured and _settings.baidu_test_ok
	var ai_ok := ai_configured and _settings.ai_test_ok

	if not baidu_ok:
		_dock.set_help_button_color("red")
	elif not ai_ok:
		_dock.set_help_button_color("yellow")
	else:
		_dock.set_help_button_color("green")


func _on_page_changed(_page: int) -> void:
	var api_page: int = int(_page - 1)
	print("[AssetZH] page changed to %d (api_page=%d)" % [_page, api_page])
	_fetcher.fetch(api_page, int(_dock.get_page_size()))


func _on_page_size_changed(size: int) -> void:
	var api_page: int = int(_dock.get_current_page() - 1)
	print("[AssetZH] page size changed to %d" % size)
	_fetcher.fetch(api_page, size)


var _current_tab: String = "all"

# 全部资产页面缓存
var _all_assets_cache: Array = []
var _all_assets_total_pages: int = 0
var _all_assets_api_page: int = 0

# 搜索结果缓存（跨标签页保存）
var _search_result_cache: Array = []

func _on_tab_changed(tab: String) -> void:
	_current_tab = tab
	if tab == "all":
		print("[AssetZH] switching to 'all' tab")
		_search_mode = false
		_current_search = ""
		if is_instance_valid(_dock):
			_dock.hide_search_progress()
		# 如果有缓存数据，直接使用缓存
		if _all_assets_cache.size() > 0:
			print("[AssetZH] using cached all assets data")
			_current_assets = _all_assets_cache.duplicate()
			if is_instance_valid(_dock):
				_dock.set_page_info(_all_assets_api_page + 1, _all_assets_total_pages)
				_dock.set_assets(_current_assets)
			_restore_cached_data()
		else:
			var api_page: int = int(_dock.get_current_page() - 1)
			_fetcher.fetch(api_page, int(_dock.get_page_size()))
	elif tab == "search":
		print("[AssetZH] switching to 'search' tab")
		if is_instance_valid(_dock):
			_dock.hide_search_progress()
		# 显示搜索结果缓存，没有结果则显示空页
		if _search_result_cache.size() > 0:
			_current_assets = _search_result_cache.duplicate()
			if is_instance_valid(_dock):
				_dock.set_page_info(1, 1)
				_dock.set_assets(_current_assets)
			_restore_cached_data()
		elif is_instance_valid(_dock):
			_dock.set_page_info(0, 1)
			_dock.set_assets([])
	else:
		print("[AssetZH] switching to 'installed' tab")
		_search_mode = false
		if is_instance_valid(_dock):
			_dock.hide_search_progress()
		# 仅在搜索模式下保存搜索结果缓存，避免覆盖为全部资产数据
		if _search_mode and _search_result_cache.size() > 0:
			_search_result_cache = _current_assets.duplicate()
			print("[AssetZH] saved %d search results to cache" % _search_result_cache.size())
		_show_installed_assets()


func _show_installed_assets() -> void:
	var installed_ids: Array = []
	var installed_assets: Array = []

	var all_ids := _cache.get_all_ids("translation")
	for aid_str in all_ids:
		var aid := int(aid_str)
		if _cache.is_installed(aid):
			installed_ids.append(aid)

	print("[AssetZH] found %d installed assets" % installed_ids.size())

	if installed_ids.is_empty():
		_current_assets = []
		if is_instance_valid(_dock):
			_dock.set_page_info(0, 1)
			_dock.set_assets([])
		return

	for aid in installed_ids:
		var cached := _cache.lookup(aid)
		if not cached.is_empty():
			var asset := AssetModel.new()
			asset.id = aid
			asset.title = str(cached.get("title_zh", "") if cached.get("title_zh", "") else "未知")
			asset.title_zh = str(cached.get("title_zh", ""))
			asset.description_zh = str(cached.get("desc_zh", ""))
			asset.version = str(cached.get("version", ""))
			installed_assets.append(asset)

	_current_assets = installed_assets

	if is_instance_valid(_dock):
		_dock.set_page_info(1, 1)
		_dock.set_assets(installed_assets)

	var cached_mapping := {}
	var summary_mapping := {}
	for asset in installed_assets:
		var cached := _cache.lookup(asset.id, asset.version)
		if not cached.is_empty():
			cached_mapping[asset.id] = {"title_zh": cached["title_zh"], "desc_zh": cached["desc_zh"]}
		var cached_sum := _cache.lookup_summary(asset.id, asset.version)
		if not cached_sum.is_empty():
			summary_mapping[asset.id] = {
				"keywords": cached_sum.get("keywords", []),
				"brief": str(cached_sum.get("brief", ""))
			}

	if not cached_mapping.is_empty():
		_dock.update_asset_translations(cached_mapping)
		var done_states := {}
		for aid in cached_mapping:
			done_states[aid] = {"state": "done"}
		_dock.update_card_translate_state_batch(done_states)

	if not summary_mapping.is_empty():
		_dock.update_asset_summaries(summary_mapping)


func _on_search_changed(query: String) -> void:
	_current_search = query.strip_edges()
	_search_mode = not _current_search.is_empty()
	if _search_mode:
		print("[AssetZH] search: '%s' (collecting all pages)" % query)
		_search_collected.clear()
		_search_page = 0
		_search_total_pages = 0
		_search_page_times.clear()
		_search_failed_pages = 0
		_search_start_time = Time.get_ticks_msec() / 1000.0
		if is_instance_valid(_dock):
			_dock.show_search_progress(0, 0)
		_fetcher.fetch(0, 500)
	else:
		print("[AssetZH] search cleared, switching to all tab")
		if is_instance_valid(_dock):
			_dock.hide_search_progress()
		_search_result_cache.clear()
		if is_instance_valid(_dock):
			_dock.set_tab("all")
		_on_tab_changed("all")


func _on_fetch_completed(assets: Array, total_pages: int, api_page: int) -> void:
	_settings.load_settings()
	_engine.configure(_settings)

	if _search_mode:
		_search_collected.append_array(assets)
		if _search_total_pages == 0:
			_search_total_pages = total_pages
		_search_page += 1

		# 记录每页完成的时间
		var current_time := Time.get_ticks_msec() / 1000.0
		var page_duration := current_time - _search_start_time
		_search_page_times.append(page_duration)
		_search_start_time = current_time

		# 更新搜索进度，传递耗时信息
		if _search_total_pages > 0 and is_instance_valid(_dock):
			_dock.show_search_progress(_search_page, _search_total_pages, page_duration)

		if _search_page < _search_total_pages:
			print("[AssetZH]   collecting page %d/%d (%d assets so far)..." % [
				_search_page + 1, _search_total_pages, _search_collected.size()
			])
			_fetcher.fetch(_search_page, 500)
			return

		# 所有页面已完成，结束搜索
		_finish_search()
		return

	_current_assets = assets

	# 更新全部资产页面缓存
	_all_assets_cache = assets.duplicate()
	_all_assets_total_pages = total_pages
	_all_assets_api_page = api_page

	var ui_page := api_page + 1
	_dock.set_page_info(ui_page, total_pages)

	var skip_cache := _settings.force_translate

	# 禁止翻译模式：不调用翻译 API，仅显示原文
	if _settings.disable_translate:
		print("[AssetZH] translation disabled, showing original text")
		_dock.set_assets(assets)
		_restore_cached_data()
		# 恢复总结缓存
		var summary_mapping := {}
		for asset in assets:
			var cached_sum := _cache.lookup_summary(asset.id, asset.version)
			if not cached_sum.is_empty():
				summary_mapping[asset.id] = {
					"keywords": cached_sum.get("keywords", []),
					"brief": str(cached_sum.get("brief", ""))
				}
		if not summary_mapping.is_empty():
			_dock.update_asset_summaries(summary_mapping)
		return

	var cached_mapping := {}
	var to_translate_texts: Array[String] = []
	var to_translate_indices: Array[int] = []

	for i in assets.size():
		var asset: AssetModel = assets[i]
		if not skip_cache:
			var cached := _cache.lookup(asset.id, asset.version)
			if not cached.is_empty():
				asset.title_zh = cached["title_zh"] as String
				asset.description_zh = cached["desc_zh"] as String
				cached_mapping[asset.id] = {"title_zh": asset.title_zh, "desc_zh": asset.description_zh}
				continue

		to_translate_texts.append(asset.title)
		to_translate_indices.append(i)

	_dock.set_assets(assets)

	# 恢复总结缓存
	var summary_mapping := {}
	for asset in assets:
		var cached_sum := _cache.lookup_summary(asset.id, asset.version)
		if not cached_sum.is_empty():
			summary_mapping[asset.id] = {
				"keywords": cached_sum.get("keywords", []),
				"brief": str(cached_sum.get("brief", ""))
			}
	if not summary_mapping.is_empty():
		_dock.update_asset_summaries(summary_mapping)

	# 恢复翻译状态
	_restore_cached_data()

	print("[AssetZH] === FETCH COMPLETED: %d assets (page %d/%d, cached=%d, translate=%d) ===" % [
		assets.size(), ui_page, total_pages, cached_mapping.size(), to_translate_texts.size()
	])
	for asset in assets:
		print("[AssetZH]   [%d] %s  |  by %s  |  ★ %.1f  |  ↓ %d" % [
			asset.id, asset.title, asset.author_name, asset.rating, asset.download_count
		])
	print("[AssetZH] === END ===")

	if not cached_mapping.is_empty():
		_dock.update_asset_translations(cached_mapping)
		# 设置缓存命中的卡片为 done
		var done_states := {}
		for aid in cached_mapping:
			done_states[aid] = {"state": "done"}
		_dock.update_card_translate_state_batch(done_states)

	if not to_translate_texts.is_empty():
		_translate_indices = to_translate_indices
		_engine.translate(to_translate_texts)
		# 设置等待翻译的卡片为 translating
		for idx in to_translate_indices:
			if idx < assets.size():
				var a = assets[idx]
				_dock.set_card_translate_state(a.id, "translating")
		print("[AssetZH] translating %d assets" % to_translate_texts.size())
	else:
		print("[AssetZH] all assets cached, no translation needed")


func _restore_cached_data() -> void:
	"""根据缓存恢复卡片的翻译文本、总结和翻译状态"""
	if _current_assets.is_empty():
		return

	var cached_mapping := {}
	var summary_mapping := {}
	var done_states := {}

	for a in _current_assets:
		if not (a is AssetModel):
			continue
		# 恢复翻译文本
		var cached := _cache.lookup(a.id, a.version)
		if not cached.is_empty():
			a.title_zh = str(cached.get("title_zh", ""))
			a.description_zh = str(cached.get("desc_zh", ""))
			cached_mapping[a.id] = {"title_zh": a.title_zh, "desc_zh": a.description_zh}
			done_states[a.id] = {"state": "done"}
		# 恢复总结
		var cached_sum := _cache.lookup_summary(a.id, a.version)
		if not cached_sum.is_empty():
			summary_mapping[a.id] = {
				"keywords": cached_sum.get("keywords", []),
				"brief": str(cached_sum.get("brief", ""))
			}

	if not cached_mapping.is_empty() and is_instance_valid(_dock):
		_dock.update_asset_translations(cached_mapping)
		_dock.update_card_translate_state_batch(done_states)

	if not summary_mapping.is_empty() and is_instance_valid(_dock):
		_dock.update_asset_summaries(summary_mapping)


var _translate_indices: Array[int] = []

var _translating_desc: bool = false
var _translating_desc_asset: int = 0

var _pending_interpret_id: int = 0
var _pending_download_id: int = 0
var _last_downloaded_path: String = ""
var _fresh_download: bool = false

# 搜索
var _current_search: String = ""
var _search_mode: bool = false
var _search_collected: Array[AssetModel] = []
var _search_page: int = 0
var _search_total_pages: int = 0
var _search_page_times: Array[float] = []  # 记录每页完成的时间
var _search_start_time: float = 0.0
var _search_failed_pages: int = 0  # 记录失败的页面数


func _on_fetch_error(message: String) -> void:
	print("[AssetZH] ERROR: %s" % message)
	
	# 如果在搜索模式下，继续搜索下一个页面
	if _search_mode:
		_search_failed_pages += 1
		_search_page += 1
		
		# 更新进度条（即使失败也要推进）
		if _search_total_pages > 0 and is_instance_valid(_dock):
			_dock.show_search_progress(_search_page, _search_total_pages, 0.0)
		
		# 如果还有更多页面，继续搜索
		if _search_page < _search_total_pages:
			print("[AssetZH]   page %d failed, continuing to next page..." % _search_page)
			_fetcher.fetch(_search_page, 500)
			return
		
		# 所有页面已完成（包括失败的），结束搜索
		_finish_search()
		return
	
	# 非搜索模式下，显示错误横幅
	if is_instance_valid(_dock):
		_dock.show_banner("⚠️ 获取资产失败: %s" % message, "error")


func _finish_search() -> void:
	print("[AssetZH]   all %d pages collected (failed: %d, %d assets)" % [
		_search_total_pages, _search_failed_pages, _search_collected.size()
	])
	
	var query_lower := _current_search.to_lower()
	var filtered: Array[AssetModel] = []
	for a in _search_collected:
		if a is AssetModel and a.title.to_lower().contains(query_lower):
			filtered.append(a)

	# 隐藏搜索进度
	if is_instance_valid(_dock):
		_dock.hide_search_progress()

	_current_assets = filtered
	_search_result_cache = filtered.duplicate()
	var has_results := not filtered.is_empty()
	_dock.set_page_info(1 if has_results else 0, 1)
	print("[AssetZH] search filter: %d/%d matched '%s'" % [filtered.size(), _search_collected.size(), _current_search])
	_dock.set_assets(_current_assets)

	# 自动切换到搜索条目标签页
	_dock.show_search_tab()

	# 翻译缓存查找 + 触发翻译（与正常分页流程一致）
	var skip_cache := _settings.force_translate

	# 禁止翻译模式：不调用翻译 API，仅显示原文
	if _settings.disable_translate:
		print("[AssetZH] search: translation disabled, showing original text")
		# 恢复总结缓存
		var summary_map := {}
		for a in filtered:
			var cached := _cache.lookup_summary(a.id, a.version)
			if not cached.is_empty():
				summary_map[a.id] = cached
		if not summary_map.is_empty():
			_dock.update_asset_summaries(summary_map)
		return

	var cached_mapping := {}
	var to_translate_texts: Array[String] = []
	var to_translate_indices: Array[int] = []

	for i in filtered.size():
		var asset: AssetModel = filtered[i]
		if not skip_cache:
			var cached := _cache.lookup(asset.id, asset.version)
			if not cached.is_empty():
				asset.title_zh = cached["title_zh"] as String
				asset.description_zh = cached["desc_zh"] as String
				cached_mapping[asset.id] = {"title_zh": asset.title_zh, "desc_zh": asset.description_zh}
				continue
		to_translate_texts.append(asset.title)
		to_translate_indices.append(i)

	if not cached_mapping.is_empty():
		_dock.update_asset_translations(cached_mapping)
		var done_states := {}
		for aid in cached_mapping:
			done_states[aid] = {"state": "done"}
		_dock.update_card_translate_state_batch(done_states)

	if not to_translate_texts.is_empty():
		_translate_indices = to_translate_indices
		_engine.translate(to_translate_texts)
		for idx in to_translate_indices:
			if idx < filtered.size():
				var a = filtered[idx]
				_dock.set_card_translate_state(a.id, "translating")
		print("[AssetZH] search: translating %d assets" % to_translate_texts.size())
	else:
		print("[AssetZH] search: all assets cached, no translation needed")

	# 恢复总结缓存
	var summary_map := {}
	for a in filtered:
		var cached := _cache.lookup_summary(a.id, a.version)
		if not cached.is_empty():
			summary_map[a.id] = cached
	if not summary_map.is_empty():
		_dock.update_asset_summaries(summary_map)
	
	# 如果有失败的页面，显示提示信息
	if _search_failed_pages > 0:
		if is_instance_valid(_dock):
			_dock.show_banner("⚠️ 部分节点没有反馈信息，您可等一段时间再次搜索！", "warning")


# ── 重试翻译 ──

func _on_retry_translate(asset_id: int) -> void:
	"""卡片 ⚠️ 状态点击重试"""
	var asset := _find_asset(asset_id)
	if not asset:
		return

	# 清除该资产的缓存，强制重新翻译
	_cache.delete_entry("translation", str(asset_id))

	# 标记为 translating
	_dock.set_card_translate_state(asset_id, "translating")

	# 调用翻译引擎
	_translate_indices = []
	for i in _current_assets.size():
		var a = _current_assets[i]
		if a is AssetModel and a.id == asset_id:
			_engine.translate([a.title])
			_translate_indices.append(i)
			print("[AssetZH] retry translating: asset_id=%d" % asset_id)
			return


# ── 详情 API 回调 ──

func _on_detail_fetched(asset_id: int, description: String, short_description: String, download_url: String) -> void:
	if is_instance_valid(_detail_window):
		_detail_window.set_description(description, short_description)

	for a in _current_assets:
		if a is AssetModel and a.id == asset_id:
			a.description = description
			a.short_description = short_description
			if not download_url.is_empty():
				a.download_url = download_url
			break

	# 处理暂存的下载请求
	if _pending_download_id == asset_id:
		_pending_download_id = 0
		if not download_url.is_empty():
			_on_download(asset_id)
		else:
			if is_instance_valid(_detail_window):
				_detail_window.show_download_error("该资产无可用下载地址")
			print("[AssetZH] download error: asset_id=%d has no download_url" % asset_id)

	# 检查缓存：是否有 description_zh
	var cached_desc := ""
	for a in _current_assets:
		if a is AssetModel and a.id == asset_id:
			cached_desc = a.description_zh
			break
	if not cached_desc.is_empty():
		if is_instance_valid(_detail_window):
			_detail_window.set_description_zh(cached_desc, description)
		return

	if description.is_empty():
		_check_pending_interpret(asset_id)
		return

	_settings.load_settings()
	_engine.configure(_settings)

	# 禁止翻译模式：不自动翻译描述文本
	if _settings.disable_translate:
		_check_pending_interpret(asset_id)
		return

	var can_translate := false
	match _settings.translation_engine:
		"baidu":
			can_translate = not _settings.baidu_app_id.is_empty() and not _settings.baidu_secret_key.is_empty()
		"ai":
			can_translate = not _settings.ai_api_url.is_empty() and not _settings.ai_api_key.is_empty()

	if not can_translate:
		_check_pending_interpret(asset_id)
		return

	# 已有描述翻译在进行中，跳过防止状态覆盖（用户可稍后重新点击详情页）
	if _translating_desc:
		print("[AssetZH] skipping desc translation for asset_id=%d, already translating asset_id=%d" % [asset_id, _translating_desc_asset])
		_check_pending_interpret(asset_id)
		return

	_translating_desc = true
	_translating_desc_asset = asset_id

	# 长描述分段翻译（每段不超过 500 字符）
	var seg_size := 500
	var text := description
	var segs: Array[String] = []
	while text.length() > seg_size:
		# 在最近的换行处切分
		var cut := text.rfind("\n", seg_size)
		if cut <= 0:
			cut = seg_size
		segs.append(text.substr(0, cut))
		text = text.substr(cut)
	if not text.is_empty():
		segs.append(text)
	_engine.translate(segs)
	print("[AssetZH] translating description: asset_id=%d, segments=%d" % [asset_id, segs.size()])

	_check_pending_interpret(asset_id)


func _on_translated(results: Dictionary) -> void:
	# 优先处理描述翻译
	if _translating_desc:
		_translating_desc = false
		var asset_id := _translating_desc_asset
		if not results.is_empty():
			var parts: Array[String] = []
			for i in range(results.size()):
				if results.has(i):
					parts.append(results[i].get("dst", ""))
			var dst := "\n".join(parts)
			if not dst.is_empty():
				for a in _current_assets:
					if a is AssetModel and a.id == asset_id:
						a.description_zh = dst
						_cache.save(asset_id, a.version, a.title_zh, dst)
						print("[AssetZH]   desc_zh saved: asset_id=%d, version='%s', desc_zh length=%d" % [
							asset_id, a.version, dst.length()
						])
						if is_instance_valid(_detail_window):
							_detail_window.set_description_zh(dst, a.description)
						break
				print("[AssetZH] description translated: asset_id=%d" % asset_id)
		return

	# 标题批量翻译
	var mapping := {}
	var done_states := {}
	for i in results:
		if not _translate_indices or i >= _translate_indices.size():
			continue
		var asset_idx: int = _translate_indices[i]
		if asset_idx >= _current_assets.size():
			continue

		var dst := results[i]["dst"] as String
		var asset: AssetModel = _current_assets[asset_idx]
		asset.title_zh = dst
		mapping[asset.id] = {"title_zh": dst, "desc_zh": ""}

		_cache.save(asset.id, asset.version, dst, "")
		done_states[asset.id] = {"state": "done"}

	_dock.update_asset_translations(mapping)
	_dock.update_card_translate_state_batch(done_states)
	_dock.hide_banner()
	print("[AssetZH] translated and cached %d titles" % results.size())


func _on_translate_error(message: String) -> void:
	print("[AssetZH] TRANSLATE ERROR: %s" % message)

	# 将所有正在翻译的卡片标记为 error
	var error_states := {}
	if _translating_desc:
		_translating_desc = false
		error_states[_translating_desc_asset] = {"state": "error", "error": message}
	else:
		for idx in _translate_indices:
			if idx < _current_assets.size():
				var a = _current_assets[idx]
				if a is AssetModel:
					error_states[a.id] = {"state": "error", "error": message}

	_dock.update_card_translate_state_batch(error_states)

	# 检查是否为额度耗尽
	if message.find("54003") >= 0 or message.find("rate") >= 0 or message.find("limit") >= 0:
		if is_instance_valid(_dock):
			_dock.show_banner("⚠️ 翻译 API 额度可能已耗尽，请检查配额或稍后重试", "warning")


func _on_clear_cache_requested() -> void:
	_cache.clear()
	print("[AssetZH] cache cleared")


func _on_card_clicked(asset_id: int) -> void:
	print("[AssetZH] card clicked: asset_id=%d" % asset_id)
	var asset := _find_asset(asset_id)
	if not asset:
		return

	_detail_window.show_asset(asset)

	var cached := _cache.lookup_summary(asset.id, asset.version)
	if not cached.is_empty():
		_detail_window.set_summary(cached.get("keywords", []), str(cached.get("brief", "")))
	var cached_interp := _cache.lookup_interpretation(asset.id, asset.version)
	if not cached_interp.is_empty():
		_detail_window.set_interpretation(cached_interp)
	var cached_trans := _cache.lookup(asset.id, asset.version)
	if not cached_trans.is_empty():
		var desc_zh := str(cached_trans.get("desc_zh", ""))
		print("[AssetZH]   cache lookup: title_zh='%s', desc_zh length=%d, asset.description length=%d" % [
			str(cached_trans.get("title_zh", "")), desc_zh.length(), asset.description.length()
		])
		if not desc_zh.is_empty():
			_detail_window.set_description_zh(desc_zh, asset.description)
	else:
		print("[AssetZH]   cache lookup: MISS (no entry for asset_id=%d)" % asset.id)

	_detail_window.popup_centered()
	_fetcher.fetch_detail(asset_id)

	# 检查安装/下载状态 → 显示相应按钮
	_check_downloaded_show_install(asset_id)


func _check_downloaded_show_install(asset_id: int) -> void:
	_last_downloaded_path = ""
	var download_dir := "user://asset_zh/downloads/"
	var dir := DirAccess.open(download_dir)
	if not dir:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while not file_name.is_empty():
		if file_name.ends_with("_%d.zip" % asset_id):
			_last_downloaded_path = download_dir.path_join(file_name)
			if is_instance_valid(_detail_window):
				if _cache.is_installed(asset_id):
					_detail_window.hide_install_button()
					_detail_window.show_uninstall_button()
				else:
					_detail_window.show_install_button()
					_detail_window.hide_uninstall_button()
			break
		file_name = dir.get_next()


# 关闭详情页时取消正在进行的下载
func _on_detail_closed() -> void:
	if is_instance_valid(_downloader):
		_downloader.cancel()


# ── 卡片「特性分析」：快速总结 ──

func _on_summarize(asset_id: int) -> void:
	if _cache.has_summary(asset_id):
		_confirm_redo("特性分析", "经查询，已有该插件特性分析内容，是否重新分析？", _do_summarize.bind(asset_id))
		return
	_do_summarize(asset_id)


func _do_summarize(asset_id: int) -> void:
	var asset: AssetModel = _find_asset(asset_id)
	if not asset:
		return

	_settings.load_settings()

	if _settings.ai_api_url.is_empty() or _settings.ai_api_key.is_empty():
		print("[AssetZH] SUMMARY ERROR: AI 未配置")
		_show_ai_config_warning()
		return

	_dock.show_card_loading(asset_id)
	_summarizer.summarize(asset, _settings)
	print("[AssetZH] summarizing asset_id=%d: %s" % [asset_id, asset.title])


func _show_ai_config_warning() -> void:
	var warning := AcceptDialog.new()
	warning.title = "配置提示"
	warning.dialog_text = "请先在设置中配置 AI 模型（API 地址和 Key）"
	warning.get_ok_button().text = "好的"
	get_editor_interface().get_base_control().add_child(warning)
	warning.popup_centered()
	warning.close_requested.connect(warning.queue_free)


# ── 通用确认弹窗 ──

func _confirm_redo(action_label: String, msg: String, on_yes: Callable) -> void:
	var win := Window.new()
	win.title = action_label
	win.min_size = Vector2(380, 130)
	win.transient = true
	if "exclusive" in win:
		win.exclusive = true
	win.wrap_controls = false

	var vbox := VBoxContainer.new()
	vbox.anchor_right = 1.0
	vbox.anchor_bottom = 1.0
	vbox.add_theme_constant_override("separation", 6)
	win.add_child(vbox)

	var label := Label.new()
	label.text = msg
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(label)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	hbox.size_flags_vertical = Control.SIZE_SHRINK_END
	hbox.custom_minimum_size.y = 30
	vbox.add_child(hbox)

	var yes_btn := Button.new()
	yes_btn.text = "是"
	yes_btn.pressed.connect(func():
		on_yes.call()
		win.queue_free()
	)
	hbox.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "否"
	no_btn.pressed.connect(win.queue_free)
	hbox.add_child(no_btn)

	win.close_requested.connect(win.queue_free)
	get_editor_interface().get_base_control().add_child(win)
	win.popup_centered()


func _on_summarize_completed(asset_id: int, keywords: Array, brief: String) -> void:
	var asset: AssetModel = _find_asset(asset_id)
	if asset:
		_cache.save_summary(asset.id, asset.version, keywords, brief)

	var data := {asset_id: {"keywords": keywords, "brief": brief}}
	_dock.update_asset_summaries(data)
	if is_instance_valid(_detail_window):
		_detail_window.set_summary(keywords, brief)
	print("[AssetZH] summarize completed: asset_id=%d, keywords=%s" % [asset_id, str(keywords)])


func _on_summarize_error(asset_id: int, message: String) -> void:
	print("[AssetZH] SUMMARIZE ERROR: [%d] %s" % [asset_id, message])
	var data := {asset_id: {"keywords": [], "brief": message}}
	_dock.update_asset_summaries(data)
	if is_instance_valid(_detail_window):
		_detail_window.set_summary([], message)


# ── 详情「智能解读」 ──

func _on_interpret(asset_id: int) -> void:
	if _cache.has_interpretation(asset_id):
		_confirm_redo("智能解读", "经查询，已有该插件智能解读内容，是否重新解读？", _do_interpret.bind(asset_id))
		return
	_do_interpret(asset_id)


func _do_interpret(asset_id: int) -> void:
	var asset: AssetModel = _find_asset(asset_id)
	if not asset:
		return

	_settings.load_settings()

	if _settings.ai_api_url.is_empty() or _settings.ai_api_key.is_empty():
		print("[AssetZH] INTERPRET ERROR: AI 未配置")
		_show_ai_config_warning()
		return

	if is_instance_valid(_detail_window):
		_detail_window.show_interpret_loading()

	if asset.description.is_empty():
		_pending_interpret_id = asset_id
		_fetcher.fetch_detail(asset_id)
		return

	_summarizer.interpret(asset, _settings)
	print("[AssetZH] interpreting asset_id=%d: %s" % [asset_id, asset.title])


func _on_interpret_completed(asset_id: int, text: String) -> void:
	var clean_text := text
	var summary_json_str := ""
	var start_tag := "---SUMMARY_START---"
	var end_tag := "---SUMMARY_END---"
	var start_idx := text.find(start_tag)
	var end_idx := text.find(end_tag)
	if start_idx >= 0 and end_idx > start_idx:
		var json_start := start_idx + start_tag.length()
		summary_json_str = text.substr(json_start, end_idx - json_start).strip_edges()
		clean_text = text.substr(0, start_idx) + text.substr(end_idx + end_tag.length())
		clean_text = clean_text.strip_edges()

	var keywords: Array = []
	var brief: String = ""
	if not summary_json_str.is_empty():
		var json := JSON.new()
		var parse_err := json.parse(summary_json_str)
		if parse_err == OK and json.data is Dictionary:
			keywords = json.data.get("keywords", [])
			brief = str(json.data.get("brief", ""))

	var asset: AssetModel = _find_asset(asset_id)
	if asset:
		_cache.save_interpretation(asset.id, asset.version, clean_text)
		if not keywords.is_empty() or not brief.is_empty():
			_cache.save_summary(asset.id, asset.version, keywords, brief)
			var summary_data := {asset_id: {"keywords": keywords, "brief": brief}}
			_dock.update_asset_summaries(summary_data)
			if is_instance_valid(_detail_window):
				_detail_window.set_summary(keywords, brief)
			print("[AssetZH] interpretation → summary saved: asset_id=%d, keywords=%s" % [asset_id, str(keywords)])

	if is_instance_valid(_detail_window):
		_detail_window.set_interpretation(clean_text)
	print("[AssetZH] interpretation completed: asset_id=%d, text length=%d" % [asset_id, clean_text.length()])


func _on_interpret_error(asset_id: int, message: String) -> void:
	print("[AssetZH] INTERPRET ERROR: [%d] %s" % [asset_id, message])
	if is_instance_valid(_detail_window):
		_detail_window.set_interpretation("解读失败：%s" % message)


func _find_asset(asset_id: int) -> AssetModel:
	for a in _current_assets:
		if a is AssetModel and a.id == asset_id:
			return a
	return null


# ── 重新总结（跳过缓存） ──

func _on_resummarize(asset_id: int) -> void:
	var asset: AssetModel = _find_asset(asset_id)
	if not asset:
		return

	_settings.load_settings()
	if _settings.ai_api_url.is_empty() or _settings.ai_api_key.is_empty():
		_show_ai_config_warning()
		return

	_summarizer.summarize(asset, _settings)
	print("[AssetZH] resummarizing asset_id=%d: %s" % [asset_id, asset.title])


# ── 下载资产 ──

func _on_download(asset_id: int) -> void:
	# 检查是否已下载过
	var download_dir := "user://asset_zh/downloads/"
	var dir := DirAccess.open(download_dir)
	if dir:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while not file_name.is_empty():
			if file_name.ends_with("_%d.zip" % asset_id):
				_confirm_redo("下载", "该资产已下载过，是否重新下载？", _do_download.bind(asset_id))
				return
			file_name = dir.get_next()

	_do_download(asset_id)


func _do_download(asset_id: int) -> void:
	var asset := _find_asset(asset_id)
	if not asset:
		print("[AssetZH] download error: asset_id=%d not found in current page" % asset_id)
		return

	if asset.download_url.is_empty():
		# 下载地址为空，先获取详情再下载
		if is_instance_valid(_detail_window):
			_detail_window.show_download_progress(0, 100)
		_pending_download_id = asset_id
		_fetcher.fetch_detail(asset_id)
		return

	_downloader.start_download(asset_id, asset.title, asset.download_url)
	if is_instance_valid(_detail_window):
		_detail_window.show_download_progress(0, 100)
	print("[AssetZH] download started: asset_id=%d, url=%s" % [asset_id, asset.download_url])


func _on_download_progress(asset_id: int, received: int, total: int) -> void:
	if is_instance_valid(_detail_window) and _detail_window._asset_id == asset_id:
		_detail_window.show_download_progress(received, total)


func _on_download_completed(asset_id: int, file_path: String) -> void:
	_last_downloaded_path = file_path
	_fresh_download = true
	if is_instance_valid(_detail_window) and _detail_window._asset_id == asset_id:
		_detail_window.show_download_complete()
	print("[AssetZH] download completed: %s" % file_path)


func _on_download_error(asset_id: int, message: String) -> void:
	if is_instance_valid(_detail_window) and _detail_window._asset_id == asset_id:
		_detail_window.show_download_error(message)
	print("[AssetZH] download error: asset_id=%d, %s" % [asset_id, message])


# ── 安装资产 ──
# 检查是否已安装:
		#为未安装状态 → 直接安装，不弹确认框;
		#若已安装 → 询问是否重新安装(是或否):
			#用户选择是 → 重新安装（删除原安装文件，再安装）
			#用户选择否 → 不安装
func _on_install_asset(asset_id: int) -> void:
	if _cache.is_installed(asset_id):
		_confirm_redo("安装", "该资产已安装过，是否重新安装？", _do_reinstall.bind(asset_id))
		return
	_do_install(asset_id)


func _do_install(asset_id: int) -> void:
	if _last_downloaded_path.is_empty():
		print("[AssetZH] install error: no downloaded file for asset_id=%d" % asset_id)
		return

	_downloader.install_to_project(asset_id, _last_downloaded_path)


# 重装：先删除旧文件再安装
func _do_reinstall(asset_id: int) -> void:
	if _last_downloaded_path.is_empty():
		print("[AssetZH] reinstall error: no downloaded file for asset_id=%d" % asset_id)
		return

	# 打开 zip 获取需要删除的文件列表
	var reader := ZIPReader.new()
	if reader.open(_last_downloaded_path) != OK:
		print("[AssetZH] reinstall error: cannot open zip, falling back to direct install")
		_do_install(asset_id)
		return

	var files := reader.get_files()
	var project_root := ProjectSettings.globalize_path("res://")
	var prefix := ""
	if files.size() > 0:
		var first := files[0]
		var slash_idx := first.find("/")
		if slash_idx > 0:
			var top_dir := first.left(slash_idx + 1)
			var all_under := true
			for f in files:
				if not f.begins_with(top_dir):
					all_under = false
					break
			if all_under:
				prefix = top_dir

	var deleted_count := 0
	for fp in files:
		if fp.ends_with("/") or fp.is_empty():
			continue
		var target := project_root + fp.trim_prefix(prefix)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)
			deleted_count += 1

	reader.close()
	print("[AssetZH] reinstall: deleted %d old files for asset_id=%d" % [deleted_count, asset_id])
	_cache.mark_installed(asset_id, false)  # 清除已安装标记
	_cache.save_install_dirs(asset_id, [])  # 清除目录记录
	_downloader.install_to_project(asset_id, _last_downloaded_path)


func _on_install_completed(asset_id: int, path: String, created_dirs: Array, external_files: Array) -> void:
	if is_instance_valid(_detail_window):
		if _detail_window._asset_id == asset_id:
			_detail_window.hide_install_button()
			_detail_window.show_uninstall_button()

	# 保存安装记录
	_cache.mark_installed(asset_id)
	if not created_dirs.is_empty():
		_cache.save_install_dirs(asset_id, created_dirs)

	# 如果当前在"已安装"标签页，刷新列表
	if _current_tab == "installed":
		_show_installed_assets()

	# 检查是否有插件目录外的文件
	var external_warning := ""
	if not external_files.is_empty():
		external_warning = "\n\n⚠️ 该资产安装了 %d 个位于 addons/ 目录外的文件（如下），请注意管理：\n" % external_files.size()
		var max_show := mini(external_files.size(), 5)
		for i in range(max_show):
			external_warning += "  • " + str(external_files[i]) + "\n"
		if external_files.size() > max_show:
			external_warning += "  …（共 %d 个）\n" % external_files.size()

	var dialog := AcceptDialog.new()
	dialog.title = "安装完成"
	dialog.dialog_text = "插件已安装到项目目录:\n%s%s\n请前往「项目设置 → 插件」中启用" % [path, external_warning]
	dialog.min_size = Vector2(520, 160)
	dialog.get_ok_button().text = "好的"
	# 挂到详情窗口下，避免与 exclusive detail_window 冲突
	if is_instance_valid(_detail_window):
		_detail_window.add_child(dialog)
	else:
		get_editor_interface().get_base_control().add_child(dialog)
	dialog.popup_centered()
	dialog.close_requested.connect(dialog.queue_free)
	print("[AssetZH] install completed: asset_id=%d, dirs=%d, external=%d" % [asset_id, created_dirs.size(), external_files.size()])


func _on_install_error(asset_id: int, message: String) -> void:
	if is_instance_valid(_detail_window):
		if _detail_window._asset_id == asset_id:
			_detail_window.show_download_error("安装失败: %s" % message)
	print("[AssetZH] install error: asset_id=%d, %s" % [asset_id, message])


# ── 卸载资产 ──

func _on_uninstall_asset(asset_id: int) -> void:
	if _last_downloaded_path.is_empty() or not FileAccess.file_exists(_last_downloaded_path):
		print("[AssetZH] uninstall error: no zip file found for asset_id=%d" % asset_id)
		return

	var reader := ZIPReader.new()
	if reader.open(_last_downloaded_path) != OK:
		print("[AssetZH] uninstall error: cannot open zip for asset_id=%d" % asset_id)
		return

	var files := reader.get_files()
	var project_root := ProjectSettings.globalize_path("res://")
	var prefix := ""
	if files.size() > 0:
		var first := files[0]
		var slash_idx := first.find("/")
		if slash_idx > 0:
			var top_dir := first.left(slash_idx + 1)
			var all_under := true
			for f in files:
				if not f.begins_with(top_dir):
					all_under = false
					break
			if all_under:
				prefix = top_dir

	var deleted_count := 0
	# 收集所有目录路径（用于清理空目录）
	var all_dirs: Array = []
	for fp in files:
		if fp.ends_with("/") or fp.is_empty():
			var dir_path := project_root + fp.trim_prefix(prefix).trim_suffix("/")
			if not all_dirs.has(dir_path):
				all_dirs.append(dir_path)
			continue
		var target := project_root + fp.trim_prefix(prefix)
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)
			deleted_count += 1
			# 也收集文件所在的目录
			var file_dir := target.get_base_dir()
			if not all_dirs.has(file_dir):
				all_dirs.append(file_dir)

	reader.close()

	# 清理空目录（按深度排序，最深优先，并递归清理父目录）
	all_dirs.sort_custom(func(a, b): return a.count("/") > b.count("/"))
	var dir_cleaned := 0
	for d in all_dirs:
		if _remove_empty_dir_recursive(d):
			dir_cleaned += 1

	_cache.mark_installed(asset_id, false)
	_cache.save_install_dirs(asset_id, [])  # 清除目录记录
	print("[AssetZH] uninstall completed: asset_id=%d, deleted %d files, cleaned %d dirs" % [asset_id, deleted_count, dir_cleaned])

	# 如果当前在"已安装"标签页，刷新列表
	if _current_tab == "installed":
		_show_installed_assets()

	# 更新详情页按钮状态
	if is_instance_valid(_detail_window) and _detail_window._asset_id == asset_id:
		_detail_window.hide_uninstall_button()
		_detail_window.show_install_button()

	# 弹出卸载完成提示
	var summary := "已从项目中删除 %d 个文件。" % deleted_count
	if dir_cleaned > 0:
		summary += "\n已清理 %d 个空目录。" % dir_cleaned
	summary += "\n安装信息已清除。"
	var dialog := AcceptDialog.new()
	dialog.title = "卸载完成"
	dialog.dialog_text = summary
	dialog.min_size = Vector2(400, 120)
	dialog.get_ok_button().text = "好的"
	if is_instance_valid(_detail_window):
		_detail_window.add_child(dialog)
	else:
		get_editor_interface().get_base_control().add_child(dialog)
	dialog.popup_centered()
	dialog.close_requested.connect(dialog.queue_free)


# ── 检查并触发暂存的智能解读 ──

# 尝试删除空目录，若成功则递归清理父目录
func _remove_empty_dir_recursive(abs_dir: String) -> bool:
	if not DirAccess.dir_exists_absolute(abs_dir):
		return false
	var check_dir := DirAccess.open(abs_dir)
	if not check_dir:
		return false
	check_dir.list_dir_begin()
	var entry := check_dir.get_next()
	var is_empty := true
	while not entry.is_empty():
		if entry != "." and entry != "..":
			is_empty = false
			break
		entry = check_dir.get_next()
	check_dir.list_dir_end()
	if not is_empty:
		return false
	# 删除当前空目录
	DirAccess.remove_absolute(abs_dir)
	# 递归尝试清理父目录
	var parent := abs_dir.get_base_dir()
	var res_root := ProjectSettings.globalize_path("res://")
	if parent.length() > res_root.length():
		_remove_empty_dir_recursive(parent)
	return true


func _check_pending_interpret(asset_id: int) -> void:
	if _pending_interpret_id == asset_id:
		_pending_interpret_id = 0
		_on_interpret(asset_id)
