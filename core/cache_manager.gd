class_name CacheManager
extends RefCounted

# ── 翻译/总结 本地缓存管理 ──
#
# 存储结构（user://asset_zh/cache/）：
#   translations.cfg  - 翻译缓存
#   summaries.cfg     - AI 总结缓存（预留，阶段 8 使用）
#
# 每个条目 key 格式：asset_id
# 条目字段：title_zh, desc_zh, version, timestamp

const CACHE_DIR := "user://asset_zh/cache"
const TRANS_FILE := "user://asset_zh/cache/translations.cfg"
const SUMM_FILE := "user://asset_zh/cache/summaries.cfg"
const INTERP_FILE := "user://asset_zh/cache/interpretations.cfg"

var _trans_config: ConfigFile
var _summ_config: ConfigFile
var _interp_config: ConfigFile


func _init() -> void:
	# 确保目录存在
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)

	_trans_config = ConfigFile.new()
	_trans_config.load(TRANS_FILE)

	_summ_config = ConfigFile.new()
	_summ_config.load(SUMM_FILE)

	_interp_config = ConfigFile.new()
	_interp_config.load(INTERP_FILE)


# ── 翻译缓存 ──

# lookup(asset_id, version) → {"title_zh": ..., "desc_zh": ...} | null
func lookup(asset_id: int, version: String = "") -> Dictionary:
	var key := str(asset_id)
	if not _trans_config.has_section(key):
		return {}

	# 版本校验：如果传入非空 version，检查是否匹配
	if not version.is_empty():
		var cached_ver := _trans_config.get_value(key, "version", "")
		if cached_ver != version:
			return {}

	return {
		"title_zh": str(_trans_config.get_value(key, "title_zh", "")),
		"desc_zh": str(_trans_config.get_value(key, "desc_zh", ""))
	}


func save(asset_id: int, version: String, title_zh: String, desc_zh: String) -> void:
	var key := str(asset_id)
	_trans_config.set_value(key, "title_zh", title_zh)
	_trans_config.set_value(key, "desc_zh", desc_zh)
	_trans_config.set_value(key, "version", version)
	_trans_config.set_value(key, "timestamp", Time.get_unix_time_from_system())
	_trans_config.save(TRANS_FILE)


# ── 缓存管理 ──

func get_cached_count(type: String = "translation") -> int:
	match type:
		"translation":
			return len(_trans_config.get_sections())
		"summary":
			return len(_summ_config.get_sections())
		"interpretation":
			return len(_interp_config.get_sections())
	return 0


func get_all_ids(type: String) -> Array[String]:
	var result: Array[String] = []
	match type:
		"translation":
			result.assign(_trans_config.get_sections())
		"summary":
			result.assign(_summ_config.get_sections())
		"interpretation":
			result.assign(_interp_config.get_sections())
	return result


func get_entry(type: String, asset_id: String) -> Dictionary:
	var key := asset_id
	match type:
		"translation":
			if not _trans_config.has_section(key):
				return {}
			return {
				"title_zh": str(_trans_config.get_value(key, "title_zh", "")),
				"version": str(_trans_config.get_value(key, "version", "")),
				"timestamp": _trans_config.get_value(key, "timestamp", 0)
			}
		"summary":
			if not _summ_config.has_section(key):
				return {}
			return {
				"brief": str(_summ_config.get_value(key, "brief", "")),
				"version": str(_summ_config.get_value(key, "version", "")),
				"timestamp": _summ_config.get_value(key, "timestamp", 0)
			}
		"interpretation":
			if not _interp_config.has_section(key):
				return {}
			return {
				"text_len": len(str(_interp_config.get_value(key, "text", ""))),
				"version": str(_interp_config.get_value(key, "version", "")),
				"timestamp": _interp_config.get_value(key, "timestamp", 0)
			}
	return {}


func delete_entry(type: String, asset_id: String) -> void:
	var key := asset_id
	match type:
		"translation":
			if _trans_config.has_section(key):
				_trans_config.erase_section(key)
				_trans_config.save(TRANS_FILE)
		"summary":
			if _summ_config.has_section(key):
				_summ_config.erase_section(key)
				_summ_config.save(SUMM_FILE)
		"interpretation":
			if _interp_config.has_section(key):
				_interp_config.erase_section(key)
				_interp_config.save(INTERP_FILE)


func get_cache_size(type: String) -> int:
	var path := ""
	match type:
		"translation":
			path = TRANS_FILE
		"summary":
			path = SUMM_FILE
		"interpretation":
			path = INTERP_FILE
	if path.is_empty() or not FileAccess.file_exists(path):
		return 0
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return 0
	var sz := f.get_length()
	f.close()
	return sz


func clear(type: String = "all") -> void:
	match type:
		"translation":
			_trans_config = ConfigFile.new()
			_trans_config.save(TRANS_FILE)
		"summary":
			_summ_config = ConfigFile.new()
			_summ_config.save(SUMM_FILE)
		"interpretation":
			_interp_config = ConfigFile.new()
			_interp_config.save(INTERP_FILE)
		"all":
			_trans_config = ConfigFile.new()
			_trans_config.save(TRANS_FILE)
			_summ_config = ConfigFile.new()
			_summ_config.save(SUMM_FILE)
			_interp_config = ConfigFile.new()
			_interp_config.save(INTERP_FILE)


# ── 总结缓存（预留，阶段 8 使用） ──

func save_summary(asset_id: int, version: String, keywords: Array, brief: String) -> void:
	var key := str(asset_id)
	_summ_config.set_value(key, "keywords", keywords)
	_summ_config.set_value(key, "brief", brief)
	_summ_config.set_value(key, "version", version)
	_summ_config.set_value(key, "timestamp", Time.get_unix_time_from_system())
	_summ_config.save(SUMM_FILE)


func lookup_summary(asset_id: int, version: String = "") -> Dictionary:
	var key := str(asset_id)
	if not _summ_config.has_section(key):
		return {}
	if not version.is_empty():
		var cached_ver := _summ_config.get_value(key, "version", "")
		if cached_ver != version:
			return {}
	return {
		"keywords": _summ_config.get_value(key, "keywords", []),
		"brief": str(_summ_config.get_value(key, "brief", ""))
	}


# ── 检查是否有缓存 ──

func has_summary(asset_id: int) -> bool:
	return _summ_config.has_section(str(asset_id))


func has_interpretation(asset_id: int) -> bool:
	return _interp_config.has_section(str(asset_id))


# ── 智能解读缓存 ──

func save_interpretation(asset_id: int, version: String, text: String) -> void:
	var key := str(asset_id)
	_interp_config.set_value(key, "text", text)
	_interp_config.set_value(key, "version", version)
	_interp_config.set_value(key, "timestamp", Time.get_unix_time_from_system())
	_interp_config.save(INTERP_FILE)


func lookup_interpretation(asset_id: int, version: String = "") -> String:
	var key := str(asset_id)
	if not _interp_config.has_section(key):
		return ""
	if not version.is_empty():
		var cached_ver := _interp_config.get_value(key, "version", "")
		if cached_ver != version:
			return ""
	return str(_interp_config.get_value(key, "text", ""))


# ── 安装状态标记 ──

func mark_installed(asset_id: int, installed: bool = true) -> void:
	_trans_config.set_value(str(asset_id), "installed", installed)
	_trans_config.save(TRANS_FILE)


func is_installed(asset_id: int) -> bool:
	return _trans_config.get_value(str(asset_id), "installed", false)


# ── 安装目录记录（用于卸载时清理空目录） ──

func save_install_dirs(asset_id: int, dirs: Array) -> void:
	_trans_config.set_value(str(asset_id), "install_dirs", dirs)
	_trans_config.save(TRANS_FILE)


func get_install_dirs(asset_id: int) -> Array:
	var val = _trans_config.get_value(str(asset_id), "install_dirs", [])
	if val is Array:
		return val
	return []
