extends Node2D

const TAIL := preload("res://assets/art/ui/python_tail.png")
const ART := preload("res://assets/art/ui/party_hands.png")
const HEROES := ["tiger","chimp","eagle","shark","wolf","anteater","duo","armadillo","python","badger"]
const ROWS := [0,215,414,619,814,1024]
const TIPS := [85,65,97,68,75,112,70,69,100,78]
const COLORS := [Color("#ffca59"),Color("#62e5ef"),Color("#bba2ff"),Color("#ff917c")]
var row: HBoxContainer
var party
var targets := {}
var next_send := 0

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not party or not party.active or row.size.x < 1:
		targets.clear()
		return
	var rect := row.get_global_rect()
	var mouse := row.get_global_mouse_position()
	var now := Time.get_ticks_msec()
	if now >= next_send:
		# Relative to the choices so different window sizes line up.
		party.point_chest((mouse - rect.position) / rect.size)
		next_send = now + 40
	for slot in party.party_size:
		var goal := mouse
		if slot != party.my_slot:
			var rest := Vector2((slot + 0.5) / party.party_size, 1.24)
			goal = rect.position + party.chest_points.get(slot, rest) * rect.size
		if party.chest_picks.has(slot):
			var rid: String = party.chest_picks[slot]
			if rid.is_empty():
				targets.erase(slot)
				continue
			for item in row.get_children():
				if item.get_meta("relic_id") == rid:
					var art: TextureRect = item.get_meta("art")
					goal = art.get_global_rect().get_center() + Vector2((slot - (party.party_size-1)*0.5)*36, 40)
		goal = goal.clamp(Vector2(0,94), get_viewport_rect().size)
		var start := Vector2(goal.x, get_viewport_rect().size.y + 70)
		targets[slot] = targets.get(slot, start).lerp(goal, 1.0-exp(-delta*32))
	queue_redraw()

func _draw() -> void:
	if not party: return
	var screen := get_viewport_rect().size
	for slot in targets:
		if slot >= party.party_ids.size(): continue
		var hero := HEROES.find(party.party_ids[slot])
		if hero < 0: continue
		var tip: Vector2 = targets[slot]
		var side := 1 if slot % 2 == 0 else -1
		var tint: Color = COLORS[slot]
		var locked: bool = party.chest_picks.has(slot)
		draw_arc(tip, 12 if locked else 7, 0, TAU, 32, tint, 2.5, true)
		draw_circle(tip, 3, tint)
		# Slide the elbow along the lower edge. Keep the entire limb at one scale
		# and let the viewport crop it as the player pulls back.
		var angle := -PI/2 + side * (0.50 if slot < 2 else 0.15)
		var length := (screen.y - tip.y + 62) / absf(sin(angle))
		var width := maxf(420, length)
		draw_set_transform(tip, angle, Vector2(1,side))
		if hero == 8:
			var height := width * TAIL.get_height() / TAIL.get_width()
			draw_texture_rect(TAIL, Rect2(-width-8, -height*0.43, width, height), false)
		elif hero == 6:
			_arm(9, width, Vector2(-10, 29))
			_arm(6, width*0.83, Vector2(-25, -38))
		else:
			_arm(hero, width, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)

func _arm(hero: int, width: float, offset: Vector2) -> void:
	var y: int = ROWS[hero/2]
	var height: int = ROWS[hero/2+1]-y
	var x := (hero%2)*768
	var factor := width / 768.0
	var origin := offset + Vector2(-width, -TIPS[hero]*factor)
	draw_texture_rect_region(ART, Rect2(origin,width*Vector2(1,height/768.0)),Rect2(x,y,768,height))
