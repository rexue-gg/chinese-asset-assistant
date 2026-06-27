@tool
extends Node

# ── 网络状态检测 ──
# 每隔 30 秒检测一次连接状态
# 通过请求 godotengine.org（HEAD 方式）判断网络可达性

signal network_available()
signal network_unavailable()

var _is_available: bool = true
var _timer: Timer
var _http: HTTPRequest


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = 30.0
	_timer.one_shot = false
	_timer.timeout.connect(_check)
	add_child(_timer)
	_timer.start()

	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_checked)


func is_available() -> bool:
	return _is_available


func _check() -> void:
	var err := _http.request("https://godotengine.org/asset-library/api/asset?max_results=1&page=0&godot_version=4.4")
	if err != OK:
		if _is_available:
			_is_available = false
			network_unavailable.emit()


func _on_checked(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var ok := (result == HTTPRequest.RESULT_SUCCESS and code == 200)
	if ok and not _is_available:
		_is_available = true
		network_available.emit()
	elif not ok and _is_available:
		_is_available = false
		network_unavailable.emit()
