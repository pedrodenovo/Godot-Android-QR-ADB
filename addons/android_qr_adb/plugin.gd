@tool
extends EditorPlugin

const QRDialog = preload("res://addons/android_qr_adb/qr_dialog.gd")

var _toolbar_btn: Button
var _dialog: AcceptDialog 


func _enter_tree() -> void:
	_toolbar_btn = Button.new()
	_toolbar_btn.tooltip_text = "Pair & Connect Android device via Wireless Debugging QR Code"
	_toolbar_btn.flat = true
	if EditorInterface.get_editor_theme().has_icon("Android", "EditorIcons"):
		_toolbar_btn.icon = EditorInterface.get_editor_theme().get_icon("Android", "EditorIcons")
	else:
		_toolbar_btn.text = "ADB QR"
	_toolbar_btn.pressed.connect(_on_toolbar_btn_pressed)

	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, _toolbar_btn)


func _exit_tree() -> void:
	if is_instance_valid(_toolbar_btn):
		remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, _toolbar_btn)
		_toolbar_btn.queue_free()
	if is_instance_valid(_dialog):
		_dialog.queue_free()


func _on_toolbar_btn_pressed() -> void:
	if not is_instance_valid(_dialog):
		_dialog = QRDialog.new()
		EditorInterface.get_base_control().add_child(_dialog)

	_dialog.open_pairing()
