class_name AssetModel
extends RefCounted

# AssetModel — 资产数据结构（映射 Godot AssetLib API 字段）

var id: int
var title: String
var description: String
var title_zh: String = ""      # 翻译后的中文标题
var description_zh: String = "" # 翻译后的中文描述
var short_description: String
var category_id: int
var category_name: String
var author_id: int
var author_name: String
var rating: float
var download_count: int
var version: String
var version_string: String
var license: String
var support_level: String
var icon_url: String
var browse_url: String
var download_url: String
var godot_version: String
var modified: String
var created: String
var cost: String
var sha256: String


static func from_json(data: Dictionary) -> AssetModel:
	var m := AssetModel.new()

	# list API 用 asset_id，详情 API 可能用 id
	m.id = _get_int(data, "asset_id", _get_int(data, "id", 0))
	m.title = _get_str(data, "title")
	m.description = _get_str(data, "description")
	m.short_description = _get_str(data, "short_description")

	# category: list API 是纯字符串，详情 API 可能是嵌套对象
	m.category_name = _resolve_nested(data, "category", "name")
	m.category_id = _get_int(data, "category_id", _resolve_nested_int(data, "category", "id"))

	# author: list API 是纯字符串，详情 API 可能是嵌套对象
	m.author_name = _resolve_nested(data, "author", "name")
	m.author_id = _get_int(data, "author_id", _resolve_nested_int(data, "author", "id"))

	m.rating = float(_get_str(data, "rating", "0"))
	m.download_count = _get_int(data, "download_count", 0)
	m.version = _get_str(data, "version")
	m.version_string = _get_str(data, "version_string")
	m.license = _get_str(data, "cost", _get_str(data, "license"))
	m.support_level = _get_str(data, "support_level")
	m.icon_url = _get_str(data, "icon_url")
	m.browse_url = _get_str(data, "browse_url")
	m.download_url = _get_str(data, "download_url")
	m.godot_version = _get_str(data, "godot_version")
	m.modified = _get_str(data, "modify_date", _get_str(data, "modified"))
	m.created = _get_str(data, "created")
	m.cost = _get_str(data, "cost")
	m.sha256 = _get_str(data, "sha256")
	return m


# ── 内部工具方法 ──

static func _get_str(d: Dictionary, key: String, fallback := "") -> String:
	var val = d.get(key, null)
	if val == null:
		return fallback
	return str(val)


static func _get_int(d: Dictionary, key: String, fallback := 0) -> int:
	var val = d.get(key, null)
	if val == null:
		return fallback
	return int(val)


# 当字段可能是字符串（list API）或嵌套 Dictionary（详情 API）时使用
static func _resolve_nested(d: Dictionary, key: String, sub_key: String, fallback := "") -> String:
	var val = d.get(key, null)
	if val == null:
		return fallback
	if val is String:
		# 直接返回字符串值（list API 场景：category="2D Tools" → sub_key 为 "name"）
		if sub_key == "name":
			return val
		return fallback
	if val is Dictionary:
		return str(val.get(sub_key, fallback))
	return fallback


static func _resolve_nested_int(d: Dictionary, key: String, sub_key: String, fallback := 0) -> int:
	var val = d.get(key, null)
	if val == null:
		return fallback
	if val is int or val is float:
		return int(val)
	if val is String:
		return int(val)
	if val is Dictionary:
		return int(val.get(sub_key, fallback))
	return fallback
