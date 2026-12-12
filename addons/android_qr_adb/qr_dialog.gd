@tool
extends AcceptDialog

const QREncoder = preload("res://addons/android_qr_adb/qr_encoder.gd")
const WINDOW_SIZE := Vector2i(400, 300) # 4:3

var _qr_rect: TextureRect
var _status_label: Label
var _poll_timer: Timer

var _adb_path: String = ""
var _service_name: String = ""
var _password: String = ""
var _state: String = "IDLE" # IDLE, PAIRING, CONNECTING, DONE
var _worker_thread: Thread


func _init() -> void:
	title = "Android Wireless Debugging"
	ok_button_text = "Close"
	unresizable = true
	size = WINDOW_SIZE

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	var instructions := Label.new()
	instructions.text = "Developer Options > Wireless debugging > Pair with QR code"
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(instructions)

	_qr_rect = TextureRect.new()
	_qr_rect.custom_minimum_size = Vector2(160, 160)
	_qr_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_qr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_qr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vbox.add_child(_qr_rect)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_status_label)

	_poll_timer = Timer.new()
	_poll_timer.wait_time = 1.2
	_poll_timer.timeout.connect(_on_poll_timeout)
	add_child(_poll_timer)

	confirmed.connect(_stop_session)
	canceled.connect(_stop_session)


func open_pairing() -> void:
	_stop_session()

	_adb_path = _get_adb_path()
	if _adb_path.is_empty():
		_status_label.text = "ADB path not set (Editor Settings > Export > Android > Adb)."
		_qr_rect.texture = null
		popup_centered(WINDOW_SIZE)
		return

	_service_name = "studio-" + _random_hex(8)
	_password = _random_hex(10)

	var qr_payload := "WIFI:T:ADB;S:%s;P:%s;;" % [_service_name, _password]
	_qr_rect.texture = QREncoder.generate_texture(qr_payload, 6)

	_state = "PAIRING"
	_status_label.text = "Waiting for device..."
	_poll_timer.start()
	popup_centered(WINDOW_SIZE)


func _stop_session() -> void:
	_state = "IDLE"
	if _poll_timer:
		_poll_timer.stop()
	if _worker_thread and _worker_thread.is_started():
		_worker_thread.wait_to_finish()


func _get_adb_path() -> String:
	var settings := EditorInterface.get_editor_settings()
	if settings.has_setting("export/android/adb"):
		var path: String = settings.get_setting("export/android/adb")
		if not path.is_empty() and FileAccess.file_exists(path):
			return path
	return "adb"


func _random_hex(length: int) -> String:
	const CHARS := "0123456789abcdef"
	var out := ""
	for i in length:
		out += CHARS[randi() % CHARS.length()]
	return out


func _on_poll_timeout() -> void:
	if _state == "IDLE" or _state == "DONE":
		return
	if _worker_thread and _worker_thread.is_alive():
		return
	if _worker_thread and _worker_thread.is_started():
		_worker_thread.wait_to_finish()

	_worker_thread = Thread.new()
	_worker_thread.start(_poll_adb_mdns)


func _poll_adb_mdns() -> void:
	var output := []
	var exit_code := OS.execute(_adb_path, ["mdns", "services"], output, true)
	if exit_code != 0 or output.is_empty():
		return

	var lines: PackedStringArray = String(output[0]).split("\n", false)

	if _state == "PAIRING":
		for line in lines:
			if line.contains(_service_name) and line.contains("_adb-tls-pairing._tcp"):
				var addr := _extract_address(line)
				if not addr.is_empty():
					_run_pair(addr)
					return

	elif _state == "CONNECTING":
		for line in lines:
			if line.contains("_adb-tls-connect._tcp"):
				var addr := _extract_address(line)
				if not addr.is_empty():
					_run_connect(addr)
					return


func _extract_address(line: String) -> String:
	var parts := line.strip_edges().split("\t", false)
	if parts.size() >= 3:
		return parts[2].strip_edges()
	var space_parts := line.strip_edges().split(" ", false)
	if space_parts.size() >= 1:
		return space_parts[-1].strip_edges()
	return ""


func _run_pair(addr: String) -> void:
	call_deferred("_set_status", "Pairing with %s..." % addr)
	var out := []
	var code := OS.execute(_adb_path, ["pair", addr, _password], out, true)
	var msg := String(out[0]) if not out.is_empty() else ""

	if code == 0 and msg.to_lower().contains("successfully paired"):
		_state = "CONNECTING"
		call_deferred("_set_status", "Paired! Connecting...")
	else:
		call_deferred("_set_status", "Pairing failed: " + msg.strip_edges())


func _run_connect(addr: String) -> void:
	var out := []
	var code := OS.execute(_adb_path, ["connect", addr], out, true)
	var msg := String(out[0]) if not out.is_empty() else ""

	if code == 0 and (msg.to_lower().contains("connected to") or msg.to_lower().contains("already connected")):
		_state = "DONE"
		call_deferred("_on_connected_success", addr)


func _set_status(text: String) -> void:
	_status_label.text = text


func _on_connected_success(addr: String) -> void:
	_stop_session()
	print("[Android QR ADB] Connected to %s! You can now use Remote Deploy." % addr)
	hide()
