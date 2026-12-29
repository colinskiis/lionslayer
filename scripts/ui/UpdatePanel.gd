extends VBoxContainer

const VERSION = "application/config/version"
var _status := Label.new()
var _notes := RichTextLabel.new()
var _button := Button.new()
var _helper := {}
var _buffer := PackedByteArray()
var _state := "idle"

func _ready() -> void:
	set_process(false)
	var row := HBoxContainer.new()
	add_child(row)
	var version := Label.new()
	version.text = "Lion Slayer   ·   v" + str(ProjectSettings.get_setting(VERSION))
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.add_theme_color_override("font_color", UITheme.COL_TEXT)
	row.add_child(version)
	row.add_child(_button)
	_button.custom_minimum_size = Vector2(205, 38)
	UITheme.style_button(_button, UITheme.COL_GOLD)
	_button.pressed.connect(_pressed)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 14)
	_status.add_theme_color_override("font_color", UITheme.COL_GOLD)
	add_child(_status)
	_notes.custom_minimum_size.y = 86
	_notes.add_theme_font_size_override("normal_font_size", 14)
	_notes.selection_enabled = true
	add_child(_notes)
	visibility_changed.connect(_visibility)
	_visibility()

func _visibility() -> void:
	if _state == "restart":
		return
	if not is_visible_in_tree():
		if _state == "available":
			_command("cancel")
		_helper.clear()
		set_process(false)
		return
	_reset("Return to the main menu to update." if RunState.active else "")
	_button.disabled = RunState.active

func _reset(message: String) -> void:
	_helper.clear()
	_buffer.clear()
	set_process(false)
	_state = "idle"
	_button.text = "Check for Updates"
	_button.disabled = false
	_status.text = message
	_status.visible = not message.is_empty()
	_notes.hide()

func _command(value: String) -> void:
	var pipe: FileAccess = _helper.stdio
	pipe.store_line(value)
	pipe.flush()

func _pressed() -> void:
	if RunState.active:
		return
	if _state == "available":
		_state = "install"
		_button.disabled = true
		_status.text = "Downloading…"
		_notes.hide()
		_command("install")
		return
	var folder := OS.get_executable_path().get_base_dir()
	var path := folder.path_join("LionUpdater")
	var args := PackedStringArray()
	if OS.get_name() == "Windows":
		var installed := path + ".exe"
		if not FileAccess.file_exists(installed):
			_reset("Extract the full Lion Slayer Windows ZIP to enable updates.")
			return
		# Run a copy outside the installation so Windows can replace the helper too.
		path = ProjectSettings.globalize_path("user://LionUpdater.exe")
		if DirAccess.copy_absolute(installed, path) != OK:
			_reset("Couldn’t prepare the updater. Close other copies and try again.")
			return
		args.append(folder)
		args.append(str(ProjectSettings.get_setting(VERSION)))
	elif not FileAccess.file_exists(path):
		_reset("Updates require the installed Mac app.")
		return
	_helper = OS.execute_with_pipe(path, args, false)
	if _helper.is_empty():
		_reset("Couldn’t start the updater. Please try again.")
		return
	_state = "checking"
	_button.disabled = true
	_status.show()
	_status.text = "Checking GitHub for a new release…"
	set_process(true)

func _process(_delta: float) -> void:
	var pipe: FileAccess = _helper.stdio
	var chunk := pipe.get_buffer(8192)
	if chunk.is_empty():
		if not OS.is_process_running(_helper.pid):
			_reset("The updater stopped. Please try again.")
		return
	_buffer.append_array(chunk)
	while not _helper.is_empty():
		var end := _buffer.find(10)
		if end < 0:
			break
		var message = JSON.parse_string(_buffer.slice(0, end).get_string_from_utf8())
		_buffer = _buffer.slice(end + 1)
		if message is Dictionary:
			_receive(message)

func _receive(message: Dictionary) -> void:
	match message.state:
		"available":
			_state = "available"
			_button.text = "Install & Restart"
			_button.disabled = false
			_status.text = "Version %s is available. Your saved runs will be kept." % message.detail
			_notes.text = message.notes.strip_edges()
			_notes.visible = not _notes.text.is_empty()
			_notes.scroll_to_line(0)
		"progress":
			_status.text = message.detail
		"ready":
			if _state != "install" or RunState.active or not is_visible_in_tree():
				_command("cancel")
				_reset("Update cancelled.")
				return
			_state = "restart"
			set_process(false)
			AudioManager.save_settings()
			AudioManager.stop_score()
			_command("restart")
			get_tree().quit()
		_:
			_reset(message.detail)
