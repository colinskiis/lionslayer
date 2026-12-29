extends "res://scripts/ui/PartyPointers.gd"

const SCREEN := -1
const ENEMIES := 4 # 0–3 are absolute party slots, regardless of local drawing order.
var _fight: CombatScreen
var _pending := false
var _position := Vector2.ZERO
var _next_send := 0

func setup(fight: CombatScreen) -> void:
	_fight = fight
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 96
	set_party([])

func set_party(ids: Array) -> void:
	super.set_party(ids)
	_pending = false
	_next_send = 0
	visible = not ids.is_empty()
	set_process_input(visible)
	set_process(visible)

func _input(event: InputEvent) -> void:
	if not event is InputEventMouse or not is_visible_in_tree() or _fight.input_blocked or _fight.combat_over: return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not click and not event is InputEventMouseMotion: return
	_position = get_global_transform_with_canvas().affine_inverse() * event.position
	_pending = Rect2(Vector2.ZERO, size).has_point(_position)
	if _pending and click: _send(true)

func _process(delta: float) -> void:
	super._process(delta)
	if _pending and Time.get_ticks_msec() >= _next_send:
		_send(false)

func _send(click: bool) -> void:
	_pending = false
	if not is_visible_in_tree() or _fight.input_blocked or _fight.combat_over: return
	_next_send = Time.get_ticks_msec() + 55
	var point := get_global_transform() * _position
	# Share a position relative to the fighter when possible. The front hero
	# on one screen may be at the very back on another.
	for target in range(ENEMIES + _fight.enemies.size()):
		var view := _fighter(target)
		if not view or not view.visible: continue
		var rect := view.get_global_rect()
		if rect.has_point(point):
			_fight.network.point_fight(target, (point - rect.position) / rect.size, click)
			return
	_fight.network.point_fight(SCREEN, _position / size, click)

func _fighter(target: int) -> FighterView:
	if target >= ENEMIES: return _fight.enemies[target - ENEMIES]
	if target == _fight.network.my_slot: return _fight.player_view
	return _fight.formation.fighters.get(target)

func receive(slot: int, target: int, point: Vector2, click: bool) -> void:
	if not is_visible_in_tree() or _fight.input_blocked or _fight.combat_over: return
	if target == SCREEN:
		pointer(slot, point * size, click)
	else:
		var view := _fighter(target)
		if not view or not view.visible: return
		var rect := view.get_global_rect()
		pointer(slot, get_global_transform().affine_inverse() * (rect.position + point * rect.size), click)

func _draw() -> void:
	if not _fight.input_blocked and not _fight.combat_over:
		_draw_pointers()
	else:
		pointers.clear()
