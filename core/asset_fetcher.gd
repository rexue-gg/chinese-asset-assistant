@tool
extends Node

signal fetch_completed(assets: Array, total_pages: int, api_page: int)
signal fetch_error(message: String)
signal detail_fetched(asset_id: int, description: String, short_description: String, download_url: String)

const BASE_URL := "https://godotengine.org/asset-library/api/asset"
const GODOT_VERSION := "4.4"
const REQUEST_TIMEOUT := 15.0  # 请求超时时间（秒）

var _http: HTTPRequest
var _timeout_timer: Timer
var _is_detail_request: bool = false
var _pending_detail_id: int = 0
var _current_page: int = 0


func _init() -> void:
	_http = HTTPRequest.new()
	_http.name = "AssetZH_HTTP"
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	
	# 创建超时计时器
	_timeout_timer = Timer.new()
	_timeout_timer.name = "RequestTimeout"
	_timeout_timer.one_shot = true
	_timeout_timer.timeout.connect(_on_request_timeout)
	add_child(_timeout_timer)


# 请求资产列表（api_page 从 0 开始）
func fetch(api_page: int, max_results: int = 20) -> void:
	var url := "%s?max_results=%d&page=%d&godot_version=%s" % [BASE_URL, max_results, api_page, GODOT_VERSION]
	print("[AssetZH] fetching: %s" % url)

	_is_detail_request = false
	_current_page = api_page
	
	# 启动超时计时器
	_timeout_timer.start(REQUEST_TIMEOUT)
	
	var err := _http.request(url)
	if err != OK:
		_timeout_timer.stop()
		emit_signal("fetch_error", "请求失败: " + error_string(err))


# 请求单个资产详情
func fetch_detail(asset_id: int) -> void:
	var url := "%s/%d" % [BASE_URL, asset_id]
	print("[AssetZH] fetching detail: %s" % url)

	_is_detail_request = true
	_pending_detail_id = asset_id

	# 停止旧的超时定时器
	_timeout_timer.stop()

	# 如果 HTTPRequest 正忙，先取消旧请求
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.queue_free()
		_http = HTTPRequest.new()
		_http.name = "AssetZH_HTTP"
		add_child(_http)
		_http.request_completed.connect(_on_request_completed)

	var err := _http.request(url)
	if err != OK:
		emit_signal("fetch_error", "详情请求失败: " + error_string(err))
	else:
		# 启动新的超时定时器
		_timeout_timer.start(REQUEST_TIMEOUT)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_timeout_timer.stop()
	
	if result != HTTPRequest.RESULT_SUCCESS:
		emit_signal("fetch_error", "网络错误 (code=%d)" % result)
		return

	if response_code != 200:
		emit_signal("fetch_error", "服务器返回 %d" % response_code)
		return

	var json := JSON.parse_string(body.get_string_from_utf8())
	if json == null:
		emit_signal("fetch_error", "JSON 解析失败")
		return

	# 详情请求：返回单个资产对象
	if _is_detail_request:
		_is_detail_request = false
		var asset_id := _pending_detail_id
		var desc := ""
		var short_desc := ""
		var dl_url := ""
		if json is Dictionary:
			desc = str(json.get("description", ""))
			short_desc = str(json.get("short_description", ""))
			dl_url = str(json.get("download_url", ""))
		print("[AssetZH] detail fetched: asset_id=%d, description length=%d" % [asset_id, desc.length()])
		emit_signal("detail_fetched", asset_id, desc, short_desc, dl_url)
		return

	# 列表请求：返回数组
	if json is Dictionary and json.has("result"):
		var items: Array = json["result"]
		var page: int = json.get("page", 0)
		var pages: int = json.get("pages", 0)

		var assets: Array = []
		for item in items:
			assets.append(AssetModel.from_json(item))

		print("[AssetZH] fetched %d assets (api_page=%d, pages=%d)" % [assets.size(), page, pages])
		emit_signal("fetch_completed", assets, pages, page)
	else:
		emit_signal("fetch_error", "响应格式异常")


func _on_request_timeout() -> void:
	# 取消当前请求
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()
	
	var error_msg := "请求超时（页面 %d）" % _current_page
	print("[AssetZH] %s" % error_msg)
	emit_signal("fetch_error", error_msg)
