@tool
extends Node

# ── 资产下载器 ──
# 使用 HTTPRequest 从 Asset Library 的 download_url 下载 zip 文件
# 保存到 user://asset_zh/downloads/ 目录

signal download_progress(asset_id: int, received: int, total: int)
signal download_completed(asset_id: int, file_path: String)
signal download_error(asset_id: int, message: String)
signal install_completed(asset_id: int, path: String, created_dirs: Array, external_files: Array)
signal install_error(asset_id: int, message: String)

var _http: HTTPRequest
var _asset_id: int = 0
var _asset_title: String = ""
var _download_url: String = ""


func _init() -> void:
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_download_completed)

	# 确保下载目录存在
	DirAccess.make_dir_recursive_absolute("user://asset_zh/downloads")


# 取消当前下载（例如关闭详情页或重复点击下载时）
func cancel() -> void:
	if _http and _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		print("[AssetZH] downloader: cancelling request for asset_id=%d" % _asset_id)
		_http.queue_free()
		_http = HTTPRequest.new()
		add_child(_http)
		_http.request_completed.connect(_on_download_completed)


func start_download(asset_id: int, title: String, download_url: String) -> void:
	# 先取消任何进行中的请求
	cancel()

	_asset_id = asset_id
	_asset_title = title
	_download_url = download_url

	if download_url.is_empty():
		download_error.emit(asset_id, "下载地址为空")
		return

	_http.download_file = ""
	var headers := PackedStringArray([
		"User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36",
		"Accept: application/octet-stream"
	])
	var err := _http.request(download_url, headers)
	if err != OK:
		download_error.emit(asset_id, "请求失败: " + error_string(err))


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		download_error.emit(_asset_id, "网络错误: %s" % _http_result_string(result))
		return

	if response_code != 200:
		download_error.emit(_asset_id, "服务器错误: HTTP %d" % response_code)
		return

	if body.is_empty():
		download_error.emit(_asset_id, "下载内容为空")
		return

	# 保存到文件
	var safe_name := _asset_title.strip_edges().replace(" ", "_").replace("/", "_").replace("\\", "_")
	var file_path := "user://asset_zh/downloads/%s_%d.zip" % [safe_name, _asset_id]

	var f := FileAccess.open(file_path, FileAccess.WRITE)
	if f == null:
		download_error.emit(_asset_id, "无法创建文件: " + file_path)
		return

	f.store_buffer(body)
	f.close()

	print("[AssetZH] download completed: asset_id=%d, path=%s, size=%d bytes" % [_asset_id, file_path, body.size()])
	download_completed.emit(_asset_id, file_path)


func _http_result_string(result: int) -> String:
	match result:
		HTTPRequest.RESULT_SUCCESS: return "成功"
		HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH: return "分块大小不匹配"
		HTTPRequest.RESULT_CANT_CONNECT: return "无法连接"
		HTTPRequest.RESULT_CANT_RESOLVE: return "无法解析域名"
		HTTPRequest.RESULT_CONNECTION_ERROR: return "连接错误"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "TLS 握手失败"
		HTTPRequest.RESULT_NO_RESPONSE: return "无响应"
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED: return "响应体超限"
		HTTPRequest.RESULT_REQUEST_FAILED: return "请求失败"
		HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN: return "无法打开下载文件"
		HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR: return "下载文件写入错误"
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: return "重定向次数超限"
		HTTPRequest.RESULT_TIMEOUT: return "超时"
	return "未知错误 (%d)" % result


# ── 安装：将 zip 解压到项目目录 ──

func install_to_project(asset_id: int, zip_path: String) -> void:
	if not FileAccess.file_exists(zip_path):
		install_error.emit(asset_id, "文件不存在: %s" % zip_path)
		return

	var reader := ZIPReader.new()
	var open_err := reader.open(zip_path)
	if open_err != OK:
		install_error.emit(asset_id, "无法打开 zip 文件")
		return

	var files := reader.get_files()
	var project_root := ProjectSettings.globalize_path("res://")
	var prefix := ""
	var installed_count := 0

	# 记录新建的目录和外部文件
	var created_dirs: Array[String] = []
	var external_files: Array[String] = []

	# 检测 zip 中是否包含顶级目录（GitHub 归档风格）
	if files.size() > 0:
		var first := files[0]
		var slash_idx := first.find("/")
		if slash_idx > 0:
			# 检查是否所有文件都在同一目录下
			var top_dir := first.left(slash_idx + 1)
			var all_under := true
			for f in files:
				if not f.begins_with(top_dir):
					all_under = false
					break
			if all_under:
				prefix = top_dir

	for file_path in files:
		if file_path.ends_with("/") or file_path.is_empty():
			continue

		var relative_path := file_path
		if not prefix.is_empty():
			relative_path = file_path.trim_prefix(prefix)

		var target_path := project_root + relative_path
		var target_dir := target_path.get_base_dir()

		# 检查是否为插件目录外的文件（外部文件）
		if not relative_path.begins_with("addons"):
			external_files.append(relative_path)

		# 确保目标目录存在，并记录新创建的目录
		var dir := DirAccess.open(project_root)
		if dir == null:
			install_error.emit(asset_id, "无法访问项目目录: %s" % project_root)
			reader.close()
			return

		if not DirAccess.dir_exists_absolute(target_dir):
			var mkdir_err := dir.make_dir_recursive(target_dir)
			if mkdir_err != OK:
				install_error.emit(asset_id, "无法创建目录: %s" % target_dir)
				reader.close()
				return
			created_dirs.append(target_dir)
		else:
			var mkdir_err := dir.make_dir_recursive(target_dir)
			if mkdir_err != OK and mkdir_err != ERR_ALREADY_EXISTS:
				install_error.emit(asset_id, "无法创建目录: %s" % target_dir)
				reader.close()
				return

		var data := reader.read_file(file_path)
		if data == null or data.is_empty():
			continue

		var f := FileAccess.open(target_path, FileAccess.WRITE)
		if f == null:
			continue
		f.store_buffer(data)
		f.close()
		installed_count += 1

	reader.close()

	# 去重新建目录列表
	var unique_dirs: Array[String] = []
	for d in created_dirs:
		if not unique_dirs.has(d):
			unique_dirs.append(d)

	print("[AssetZH] install completed: asset_id=%d, files=%d, new dirs=%d, external files=%d" % [
		asset_id, installed_count, unique_dirs.size(), external_files.size()
	])
	install_completed.emit(asset_id, project_root, unique_dirs, external_files)
