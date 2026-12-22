extends Node3D

@onready var _player: PlayerController = $PlayerController
@onready var _world: WorldManager = $WorldManager
@onready var _controls: DriveControls = $DriveControls

var _is_paused := false
var _pause_layer: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_controls.process_mode = Node.PROCESS_MODE_ALWAYS
	_controls.steer_changed.connect(_player.set_steering)
	_controls.action_changed.connect(_player.set_action_axis)
	_controls.pause_requested.connect(_toggle_pause)
	_player.state_changed.connect(_on_player_state_changed)
	_controls.set_speed(_player.speed_kmh)
	_build_pause_overlay()


func _physics_process(delta: float) -> void:
	if not _is_paused:
		_world.advance_world(delta, _player.speed_kmh)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_toggle_pause()
		get_viewport().set_input_as_handled()


func _on_player_state_changed(speed_kmh: float, _distance_m: float) -> void:
	_controls.set_speed(speed_kmh)


func _toggle_pause() -> void:
	if _is_paused:
		_resume_run()
		return

	_is_paused = true
	_player.set_steering(0.0)
	_player.set_action_axis(0.0)
	_controls.set_controls_enabled(false)
	_pause_layer.visible = true
	get_tree().paused = true


func _resume_run() -> void:
	get_tree().paused = false
	_is_paused = false
	_pause_layer.visible = false
	_controls.set_controls_enabled(true)


func _build_pause_overlay() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseOverlay"
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.008, 0.018, 0.035, 0.78)
	backdrop.anchor_right = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(backdrop)

	var panel := PanelContainer.new()
	panel.name = "PausePanel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -190.0
	panel.offset_top = -112.0
	panel.offset_right = 190.0
	panel.offset_bottom = 112.0
	backdrop.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	panel.add_child(column)

	var title := Label.new()
	title.text = "TẠM DỪNG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	column.add_child(title)

	var resume_button := Button.new()
	resume_button.text = "TIẾP TỤC"
	resume_button.custom_minimum_size = Vector2(260.0, 62.0)
	resume_button.pressed.connect(_resume_run)
	column.add_child(resume_button)

	_pause_layer.visible = false
