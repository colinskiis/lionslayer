class_name MapScreen
extends Control

signal node_selected(node_data: Dictionary)
signal peek_closed

var can_choose := true
var party = null
var _peek_mode: bool = false
var _close_peek_btn: Button
var _boss_preview_box: VBoxContainer
var _boss_portrait: TextureRect
var _boss_name_lbl: Label

const NODE_META := {
	"combat": {"icon": "⚔", "label": "Combat", "color": Color(0.86, 0.36, 0.24)},
	"elite": {"icon": "💀", "label": "Elite", "color": Color(0.92, 0.20, 0.32)},
	"rest": {"icon": "🔥", "label": "Rest Site", "color": Color(0.98, 0.65, 0.22)},
	"shop": {"icon": "💰", "label": "Merchant", "color": Color(0.95, 0.82, 0.26)},
	"treasure": {"icon": "🎁", "label": "Treasure", "color": Color(0.32, 0.82, 0.92)},
	"event": {"icon": "❓", "label": "Mystery", "color": Color(0.72, 0.45, 0.95)},
	"boss": {"icon": "👑", "label": "Act Boss", "color": Color(1.0, 0.25, 0.20)},
}

var _bg_rect: TextureRect
var _title_label: Label
var _sub_label: Label
var _scroll: ScrollContainer
var _canvas: Control
var ink := preload("res://scripts/ui/MapInk.gd").new()

class MapCanvas extends Control:
	var node_positions: Dictionary = {}
	var available_ids: Array = []
	var _progress := 1.0
	var _reveal: Tween

	func reveal_paths(animate: bool) -> void:
		if _reveal:
			_reveal.kill()
		_progress = 1.0
		if animate and node_positions.has(RunState.current_node_id):
			_progress = 0.0
			_reveal = create_tween()
			_reveal.tween_method(func(t: float):
				_progress = t
				queue_redraw()
			, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		queue_redraw()

	func _draw() -> void:
		if RunState.map_rows.is_empty():
			return
		# Draw connecting paths first
		for row in RunState.map_rows:
			for n in row:
				var p1: Vector2 = node_positions.get(n["id"], Vector2.ZERO)
				for nxt_id in n["next"]:
					var p2: Vector2 = node_positions.get(nxt_id, Vector2.ZERO)
					var is_active_edge: bool = (n["id"] == RunState.current_node_id and available_ids.has(nxt_id))
					var is_visited_edge: bool = (n["visited"] and RunState.visited_node_ids.has(nxt_id))
					var base := Color(0.55, 0.82, 0.45, 0.7) if is_visited_edge else Color(0.68, 0.56, 0.42, 0.45)
					draw_line(p1, p2, base, 2.5, true)
					if is_active_edge and _progress > 0.0:
						var tip := p1.lerp(p2, _progress)
						draw_line(p1, tip, Color("ffce52"), 4.5, true)
						if _progress < 1.0:
							draw_circle(tip, 10, Color(1, 0.82, 0.34, 0.25), true, -1, true)
							draw_circle(tip, 4, Color("fff4cc"), true, -1, true)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_bg_rect)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.08, 0.05, 0.05, 0.72)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_top = 94
	vbox.offset_left = 28
	vbox.offset_right = -28
	vbox.offset_bottom = -16
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_title_label.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.02))
	_title_label.add_theme_constant_override("outline_size", 4)
	vbox.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.add_theme_font_size_override("font_size", 14)
	_sub_label.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	vbox.add_child(_sub_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	vbox.add_child(body)

	# Parchment map scroll area
	var map_panel := PanelContainer.new()
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.14, 0.10, 0.08, 0.88), UITheme.COL_GOLD_DIM, 12, 3))
	body.add_child(map_panel)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stack := VBoxContainer.new()
	map_panel.add_child(stack)
	stack.add_child(_scroll)

	_canvas = MapCanvas.new()
	_canvas.custom_minimum_size = Vector2(860, 1180)
	_scroll.add_child(_canvas)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.add_child(ink)
	ink.setup(stack)
	visibility_changed.connect(func():
		if not visible:
			ink.reset())

	# Legend sidebar
	var legend := PanelContainer.new()
	legend.custom_minimum_size = Vector2(210, 0)
	legend.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_PANEL, UITheme.COL_GOLD_DIM, 10, 2))
	body.add_child(legend)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	legend.add_child(lv)

	var ltitle := Label.new()
	ltitle.text = "MAP LEGEND"
	ltitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ltitle.add_theme_font_size_override("font_size", 16)
	ltitle.add_theme_color_override("font_color", UITheme.COL_GOLD)
	lv.add_child(ltitle)

	for k in ["combat", "elite", "rest", "shop", "treasure", "event", "boss"]:
		var m: Dictionary = NODE_META[k]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(UITheme.make_icon("map", k, 22))
		var lb := Label.new()
		lb.text = m["label"]
		lb.add_theme_font_size_override("font_size", 14)
		lb.add_theme_color_override("font_color", m["color"])
		row.add_child(lb)
		lv.add_child(row)

	var tip := Label.new()
	tip.text = "\nChoose a glowing node connected to your path to ascend toward the Act Boss."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 12)
	tip.add_theme_color_override("font_color", UITheme.COL_TEXT_DIM)
	lv.add_child(tip)

	# Act Boss Preview portrait at bottom of legend sidebar
	var sep := HSeparator.new()
	lv.add_child(sep)

	_boss_preview_box = VBoxContainer.new()
	_boss_preview_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_preview_box.add_theme_constant_override("separation", 4)
	lv.add_child(_boss_preview_box)

	var bhdr := Label.new()
	bhdr.text = "ACT BOSS"
	bhdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bhdr.add_theme_font_size_override("font_size", 13)
	bhdr.add_theme_color_override("font_color", Color(1.0, 0.35, 0.28))
	_boss_preview_box.add_child(bhdr)

	_boss_portrait = TextureRect.new()
	_boss_portrait.custom_minimum_size = Vector2(120, 110)
	_boss_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_boss_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_boss_preview_box.add_child(_boss_portrait)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boss_name_lbl.add_theme_font_size_override("font_size", 13)
	_boss_name_lbl.add_theme_color_override("font_color", UITheme.COL_GOLD)
	_boss_preview_box.add_child(_boss_name_lbl)

	_close_peek_btn = Button.new()
	_close_peek_btn.text = "✕ Return to Room"
	_close_peek_btn.visible = false
	_close_peek_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(_close_peek_btn, UITheme.COL_GOLD)
	_close_peek_btn.pressed.connect(func():
		AudioManager.play("click")
		peek_closed.emit()
	)
	lv.add_child(_close_peek_btn)

func refresh_map(is_peek: bool = false) -> void:
	_peek_mode = is_peek
	_close_peek_btn.visible = is_peek
	var act := RunState.get_current_act()
	_bg_rect.texture = UITheme.load_tex(act["bg"])
	_title_label.text = act["name"] + ("  (Viewing Map)" if is_peek else "")
	_sub_label.visible = RunState.knows_path()

	var chest := false
	if RunState.knows_path():
		chest = RunState.peek_mystery_is_chest()
		_sub_label.text = "Next mystery · " + ("Chest" if chest else "No chest") + ("   /   Cross once" if RunState.can_cross() else "   /   Crossed")
	# Update Act Boss preview portrait
	var boss_enc_key: String = str(act.get("boss_encounter", "act1_boss"))
	var boss_ids: Array = GameData.ENCOUNTERS.get(boss_enc_key, ["boss_sun_mane"])
	if not boss_ids.is_empty() and GameData.ENEMIES.has(boss_ids[0]):
		var bdata: Dictionary = GameData.ENEMIES[boss_ids[0]]
		_boss_portrait.texture = UITheme.load_tex(bdata["sprite"])
		_boss_name_lbl.text = bdata["name"]

	ink.reset()
	for c in _canvas.get_children():
		if c != ink:
			c.queue_free()

	var mc := _canvas as MapCanvas
	mc.node_positions.clear()
	mc.available_ids = RunState.get_available_next_node_ids()

	var total_rows := RunState.map_rows.size()
	var row_spacing := 82.0
	var canvas_h: float = float(total_rows) * row_spacing + 130.0
	var canvas_w: float = 860.0
	mc.custom_minimum_size = Vector2(canvas_w, canvas_h)

	var target_scroll_y: float = canvas_h

	for r in range(total_rows):
		var row: Array = RunState.map_rows[r]
		var y: float = canvas_h - 75.0 - float(r) * row_spacing
		for n in row:
			var x: float = float(n["x_norm"]) * canvas_w
			var pos := Vector2(x, y)
			mc.node_positions[n["id"]] = pos

			var is_avail: bool = mc.available_ids.has(n["id"])
			var is_cur: bool = (n["id"] == RunState.current_node_id)
			var is_visited: bool = bool(n["visited"])
			if is_avail:
				target_scroll_y = minf(target_scroll_y, y)

			var ntype: String = str(n["type"])
			if ntype == "event" and chest and not is_visited: ntype = "treasure"
			var meta: Dictionary = NODE_META.get(ntype, NODE_META["combat"])
			var btn := Button.new()
			var bsize: float = 64.0 if ntype == "boss" else 50.0
			btn.custom_minimum_size = Vector2(bsize, bsize)
			btn.size = Vector2(bsize, bsize)
			btn.position = pos - Vector2(bsize * 0.5, bsize * 0.5)
			btn.text = "✓" if is_visited else ""
			UITheme.set_btn_icon(btn, "map", ntype, 34 if ntype == "boss" else 26)
			btn.add_theme_font_size_override("font_size", 14)
			btn.tooltip_text = "%s (Row %d)" % [meta["label"], r + 1]
			btn.disabled = (not is_avail) or _peek_mode or not can_choose

			var crossing: bool = is_avail and RunState.can_cross() and RunState.current_node_id != "" and n.id not in RunState.get_node_by_id(RunState.current_node_id).next
			if crossing: btn.tooltip_text += " · Uses Hidden Path for this act"
			var col: Color = meta["color"]
			var edge := UITheme.COL_GOLD if is_avail else (UITheme.COL_EMERALD if is_cur else col)
			if crossing: edge = UITheme.COL_EMERALD
			UITheme.style_button(btn, edge)
			var disc := UITheme.make_panel_style(Color("1b1111"), edge, int(bsize / 2))
			disc.set_content_margin_all(1)
			disc.shadow_size = 3
			if is_avail or is_cur:
				disc.set_border_width_all(3)
				disc.border_color = edge
				disc.shadow_color = Color(edge, .5)
				disc.shadow_size = 8
			btn.add_theme_stylebox_override("normal", disc)
			btn.add_theme_stylebox_override("disabled", disc)
			var hover := disc.duplicate() as StyleBoxFlat
			hover.bg_color = col.darkened(.65)
			hover.border_color = edge.lightened(.4)
			for state in ["hover", "pressed", "focus"]:
				btn.add_theme_stylebox_override(state, hover)
			btn.add_theme_color_override("icon_disabled_color", Color.WHITE if is_avail or is_cur else Color(1,1,1,.75))

			var nid: String = n["id"]
			btn.pressed.connect(func():
				AudioManager.play("click")
				if not can_choose or _peek_mode or ink.mode != "":
					return
				if party:
					party.vote(nid)
				else:
					node_selected.emit(RunState.visit_node(nid))
			)
			mc.add_child(btn)
			if is_avail or is_cur:
				btn.pivot_offset = btn.size * 0.5
				btn.scale = Vector2(0.65, 0.65)
				var reveal := btn.create_tween()
				reveal.tween_interval(0.12 if is_avail else 0.0)
				reveal.tween_property(btn, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	mc.move_child(ink, -1)
	# Keep the targets still for input while the route lights up beneath them.
	mc.reveal_paths(not is_peek and can_choose)
	await get_tree().process_frame
	_scroll.scroll_vertical = maxi(0, int(target_scroll_y - 300.0))
