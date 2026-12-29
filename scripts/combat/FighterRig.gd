class_name FighterRig
extends Control

# Hero rigs articulate individual pieces of their painting. Enemies and
# companions use a five-bone mesh with linear blend skinning.
const GRID_X := 6
const GRID_Y := 6
const HeroMotion = preload("res://scripts/combat/motion/HeroMotion.gd")
const MOTIONS := {
	"badger": preload("res://scripts/combat/motion/BadgerMotion.gd"),
	"tiger": preload("res://scripts/combat/TigerMotion.gd"),
	"chimp": preload("res://scripts/combat/motion/ChimpMotion.gd"),
	"eagle": preload("res://scripts/combat/motion/EagleMotion.gd"),
	"shark": preload("res://scripts/combat/motion/SharkMotion.gd"),
	"wolf": preload("res://scripts/combat/motion/WolfMotion.gd"),
	"anteater": preload("res://scripts/combat/motion/AnteaterMotion.gd"),
	"duo": preload("res://scripts/combat/motion/DuoMotion.gd"),
	"armadillo": preload("res://scripts/combat/motion/ArmadilloMotion.gd"),
	"python": preload("res://scripts/combat/motion/PythonMotion.gd"),
}
var motion: HeroMotion
var _contacts: Array[Dictionary] = []
var _recoil_duration := 0.0
var _recoil_weight := 1.0
var _tint_tween: Tween
const EnemyDefeat = preload("res://scripts/combat/motion/EnemyDefeat.gd")
var defeat: EnemyDefeat

var facing_right: bool = true
var _tex: Texture2D = null
var _draw_offset: Vector2 = Vector2.ZERO
var _tint: Color = Color.WHITE

# Rest-pose vertex positions & normalized UVs (0..1)
var _rest_verts: PackedVector2Array = PackedVector2Array()
var _uvs: PackedVector2Array = PackedVector2Array()
var _deformed_verts: PackedVector2Array = PackedVector2Array()
var _triangle_indices: PackedInt32Array = PackedInt32Array()
var _weights: Array = [] # Array of 5 PackedFloat32Arrays (one per bone)

# 5-bone rest local positions & inverse rest transforms
var _rest_local_pos: Array[Vector2] = []
var _rest_inv: Array[Transform2D] = []

var _t: float = 0.0
var _anim_state: String = "idle" # idle | attack | defend | roar | hit | death
var _anim_time: float = 0.0
var _anim_duration: float = 0.0

func setup(tex: Texture2D, target_w: float, target_h: float, is_facing_right: bool, mirror_texture: bool = false) -> void:
	defeat = null
	facing_right = is_facing_right
	_contacts.clear()
	motion = null
	_tex = tex
	_tint = Color.WHITE
	_anim_state = "idle"
	custom_minimum_size = Vector2(target_w, target_h)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_t = randf() * TAU

	if _tex == null:
		return

	var tex_size := _tex.get_size()
	var scale_f := minf(target_w / maxf(1.0, tex_size.x), target_h / maxf(1.0, tex_size.y))
	var draw_w := tex_size.x * scale_f
	var draw_h := tex_size.y * scale_f
	_draw_offset = Vector2((target_w - draw_w) * 0.5, target_h - draw_h)

	if tex.resource_path.begins_with("res://assets/art/heroes/hero_"):
		var id := tex.resource_path.get_file().get_basename().trim_prefix("hero_")
		if MOTIONS.has(id):
			motion = MOTIONS[id].new(tex, scale_f, _draw_offset)
			queue_redraw()
			return

	var dir := 1.0 if facing_right else -1.0
	var cx := draw_w * 0.5

	# 5-bone hierarchy local rest positions:
	# 0: Root (feet/ground), 1: Torso, 2: Head, 3: FrontLimb (claws/weapon), 4: BackTail (tail/cloak)
	var p_root := Vector2(cx, draw_h * 0.88)
	var p_torso := Vector2(0.0, -draw_h * 0.34)
	var p_head := Vector2(dir * draw_w * 0.08, -draw_h * 0.28)
	var p_arm := Vector2(dir * draw_w * 0.26, -draw_h * 0.02)
	var p_tail := Vector2(-dir * draw_w * 0.28, draw_h * 0.06)
	_rest_local_pos = [p_root, p_torso, p_head, p_arm, p_tail]

	var bworld: Array[Vector2] = [
		p_root,
		p_root + p_torso,
		p_root + p_torso + p_head,
		p_root + p_torso + p_arm,
		p_root + p_torso + p_tail,
	]
	_rest_inv.clear()
	for bp in bworld:
		_rest_inv.append(Transform2D(0.0, bp).affine_inverse())

	# Build 6x6 mesh vertices and normalized 0..1 UVs
	_rest_verts = PackedVector2Array()
	_uvs = PackedVector2Array()
	for iy in range(GRID_Y + 1):
		var vy := float(iy) / float(GRID_Y)
		for ix in range(GRID_X + 1):
			var vx := float(ix) / float(GRID_X)
			_rest_verts.append(Vector2(vx * draw_w, vy * draw_h))
			_uvs.append(Vector2(1.0 - vx if mirror_texture else vx, vy))
	_deformed_verts = _rest_verts.duplicate()
	# Static poses never enter the animation loop. Ground the initial mesh too.
	for i in _deformed_verts.size():
		_deformed_verts[i] += _draw_offset
	_triangle_indices.clear()
	var stride := GRID_X + 1
	for iy in range(GRID_Y):
		for ix in range(GRID_X):
			var i := iy * stride + ix
			_triangle_indices.append_array([
				i, i + 1, i + stride + 1,
				i, i + stride + 1, i + stride,
			])

	# Precompute smooth Gaussian bone weights per vertex (feet anchored to Root)
	var n_verts := _rest_verts.size()
	var w0 := PackedFloat32Array(); w0.resize(n_verts)
	var w1 := PackedFloat32Array(); w1.resize(n_verts)
	var w2 := PackedFloat32Array(); w2.resize(n_verts)
	var w3 := PackedFloat32Array(); w3.resize(n_verts)
	var w4 := PackedFloat32Array(); w4.resize(n_verts)

	var sigma := maxf(draw_w, draw_h) * 0.28
	for vi in range(n_verts):
		var p := _rest_verts[vi]
		var wsum := 0.0
		var raw: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
		var foot_bias := clampf((p.y / draw_h - 0.72) / 0.28, 0.0, 1.0)
		for bi in range(5):
			var d := p.distance_to(bworld[bi])
			var w := exp(-(d * d) / (2.0 * sigma * sigma))
			if bi == 0:
				w += foot_bias * 2.2
			else:
				w *= (1.0 - foot_bias * 0.75)
			raw[bi] = w
			wsum += w
		if wsum < 0.0001:
			raw[0] = 1.0
			wsum = 1.0
		w0[vi] = raw[0] / wsum
		w1[vi] = raw[1] / wsum
		w2[vi] = raw[2] / wsum
		w3[vi] = raw[3] / wsum
		w4[vi] = raw[4] / wsum
	_weights = [w0, w1, w2, w3, w4]

	queue_redraw()

func playing_combo() -> bool:
	return motion != null and _anim_state == "attack" and motion.hits > 1

func set_strike_hits(count: int) -> void:
	motion.hits = count
	_anim_duration = motion.duration()

func cancel_contacts() -> void:
	_contacts.clear()

func at_contact(hit: int, callback: Callable) -> void:
	_contacts.append({"time": motion.impact_time(hit), "callback": callback})

func time_to_last_contact() -> float:
	if _anim_state != "attack" or _contacts.is_empty():
		return 0.0
	return maxf(0.0, _contacts.back().time - _anim_time)

func finish_contacts(until := INF) -> void:
	while not _contacts.is_empty() and _contacts.front().time <= until + 0.000001:
		var cue: Callable = _contacts.pop_front().callback
		if cue.is_valid():
			cue.call()

func play_strike(card: Dictionary, distance: float) -> void:
	finish_contacts()
	_anim_state = "attack"
	_anim_time = 0.0
	_anim_duration = motion.start(card, distance)

func play_attack() -> void:
	if motion:
		play_strike({}, 78.0)
		return
	_anim_state = "attack"
	_anim_time = 0.0
	_anim_duration = 0.42

func play_dodge() -> void:
	finish_contacts()
	_anim_state = "dodge"
	_anim_time = 0.0
	_anim_duration = 0.43

func play_defend() -> void:
	finish_contacts()
	_anim_state = "defend"
	_anim_time = 0.0
	_anim_duration = 0.445 if motion else 0.36

func play_roar() -> void:
	finish_contacts()
	_anim_state = "roar"
	_anim_time = 0.0
	_anim_duration = 0.57 if motion else 0.50

func play_hit(damage := 6, blocked := false, timed := false) -> void:
	if _anim_state == "death":
		return
	if motion:
		_recoil_duration = 0.19 if blocked or damage < 10 else 0.34
		motion.recoil = 1.0
		motion.guarding = blocked
		motion.force = 0.54 if blocked or damage < 10 else 1.15
	else:
		_anim_state = "hit"
		_anim_time = 0.0
		_recoil_weight = clampf(damage / 10.0, 0.66, 1.42) if timed else 1.0
		_anim_duration = 0.30 * _recoil_weight
	if _tint_tween:
		_tint_tween.kill()
	_tint = Color(1.3, 1.7, 2.0) if blocked else Color(1.9, 0.42, 0.42, 1.0)
	_tint_tween = create_tween()
	_tint_tween.tween_property(self, "_tint", Color.WHITE, 0.12 if timed or motion else 0.24)

func play_enemy_defeat(id: String, ground: Control, on_done: Callable) -> void:
	if defeat: return
	defeat = EnemyDefeat.new(id, GameData.ENEMIES.get(id, {}).get("is_boss", false), ground)
	_anim_state = "death"
	_anim_time = 0.0
	_anim_duration = defeat.duration
	if _tint_tween: _tint_tween.kill()
	_tint_tween = create_tween()
	_tint_tween.tween_interval(_anim_duration)
	_tint_tween.tween_callback(on_done)

func play_death(on_done: Callable, dramatic := false) -> void:
	finish_contacts()
	_anim_state = "death"
	_anim_time = 0.0
	_anim_duration = 0.68 if dramatic or motion else 0.52
	if _tint_tween:
		_tint_tween.kill()
	_tint_tween = create_tween()
	if dramatic or motion:
		_tint_tween.tween_property(self, "_tint", Color.WHITE, 0.13)
	_tint_tween.tween_property(self, "_tint", Color(0.45, 0.12, 0.12, 0.0), _anim_duration - (0.13 if dramatic or motion else 0.02)).set_ease(Tween.EASE_IN)
	_tint_tween.tween_callback(on_done)

func _process(delta: float) -> void:
	if _tex == null or (not motion and _rest_verts.is_empty()):
		return
	if defeat:
		if _anim_time < _anim_duration:
			_anim_time = minf(_anim_duration, _anim_time + delta)
			defeat.pose(self, _anim_time / _anim_duration)
			queue_redraw()
		return
	_t += delta
	if motion:
		if motion.recoil > 0.0:
			motion.recoil = maxf(0.0, motion.recoil - delta / _recoil_duration)
		if _anim_state != "idle":
			_anim_time += delta
			finish_contacts(_anim_time)
			if _anim_time >= _anim_duration and _anim_state != "death":
				_anim_state = "idle"
		queue_redraw()
		return
	var dir := 1.0 if facing_right else -1.0

	# Organic idle breathing pose
	var breath := sin(_t * 2.5)
	var sway := sin(_t * 1.65 + 0.7)
	var tail_wave := sin(_t * 3.1 + 1.4)

	var root_off := Vector2.ZERO
	var root_rot := 0.0
	var torso_off := Vector2(0.0, breath * -3.5)
	var torso_rot := sway * 0.032 * dir
	var torso_scale := Vector2(1.0 + breath * 0.020, 1.0 + breath * 0.026)
	var head_rot := sin(_t * 2.1 + 0.4) * 0.055 * dir
	var head_off := Vector2(0.0, breath * -2.0)
	var arm_rot := sin(_t * 2.5 - 0.5) * 0.085 * dir
	var arm_off := Vector2(dir * breath * 2.5, breath * -2.0)
	var tail_rot := tail_wave * 0.15 * dir

	if _anim_state != "idle":
		_anim_time += delta
		var p := clampf(_anim_time / maxf(0.01, _anim_duration), 0.0, 1.0)
		match _anim_state:
			"attack":
				# The left-facing enemy rigs need a shorter limb swing to keep the mesh from folding.
				var limb_rotation := 0.65 if facing_right else 0.30
				var limb_reach := 24.0 if facing_right else 10.0
				if p < 0.30:
					var k := p / 0.30
					root_off.x -= dir * 14.0 * k
					torso_rot -= dir * 0.16 * k
					torso_scale = Vector2(1.0 + 0.06 * k, 1.0 - 0.08 * k)
					arm_rot -= dir * 0.52 * k
					arm_off.y -= 14.0 * k
					head_rot -= dir * 0.12 * k
				elif p < 0.58:
					var k := (p - 0.30) / 0.28
					var swing := sin(k * PI * 0.5)
					root_off.x += dir * lerpf(-14.0, 56.0, swing)
					root_off.y -= sin(k * PI) * 16.0
					torso_rot += dir * lerpf(-0.16, 0.22, swing)
					torso_scale = Vector2(1.0 + 0.08 * swing, 1.0 + 0.04 * swing)
					arm_rot += dir * lerpf(-0.52, limb_rotation, swing)
					arm_off.x += dir * limb_reach * swing
					head_rot += dir * 0.14 * swing
				else:
					var k := (p - 0.58) / 0.42
					var ease_out := 1.0 - pow(1.0 - k, 2.0)
					root_off.x += dir * lerpf(56.0, 0.0, ease_out)
					torso_rot += dir * lerpf(0.22, 0.0, ease_out)
					arm_rot += dir * lerpf(limb_rotation, 0.0, ease_out)
					arm_off.x += dir * lerpf(limb_reach, 0.0, ease_out)
					head_rot += dir * lerpf(0.14, 0.0, ease_out)
			"defend":
				var pulse := sin(p * PI)
				torso_off.y += 10.0 * pulse
				torso_scale = Vector2(1.0 + 0.08 * pulse, 1.0 - 0.09 * pulse)
				arm_rot -= dir * 0.32 * pulse
				arm_off.x -= dir * 10.0 * pulse
			"roar":
				var pulse := sin(p * PI)
				torso_rot -= dir * 0.18 * pulse
				torso_scale = Vector2(1.0 + 0.09 * pulse, 1.0 + 0.08 * pulse)
				head_rot -= dir * 0.34 * pulse
				head_off.y -= 10.0 * pulse
				arm_rot -= dir * 0.28 * pulse
			"hit":
				var rec := sin(p * PI) * _recoil_weight
				root_off.x -= dir * 22.0 * rec
				torso_rot -= dir * 0.22 * rec
				head_rot -= dir * 0.26 * rec
				torso_scale = Vector2(1.0 - 0.08 * rec, 1.0 + 0.06 * rec)
			"death":
				var fall := ease(p, 2.0)
				root_off.y += 38.0 * fall
				root_rot -= dir * 0.55 * fall
				torso_rot -= dir * 0.35 * fall
				head_rot += dir * 0.25 * fall

		if p >= 1.0 and _anim_state != "death":
			_anim_state = "idle"

	# Forward kinematics for all 5 bones
	var xf_root := Transform2D(root_rot, _rest_local_pos[0] + root_off)
	var xf_torso := xf_root * Transform2D(torso_rot, torso_scale, 0.0, _rest_local_pos[1] + torso_off)
	var xf_head := xf_torso * Transform2D(head_rot, _rest_local_pos[2] + head_off)
	var xf_arm := xf_torso * Transform2D(arm_rot, _rest_local_pos[3] + arm_off)
	var xf_tail := xf_torso * Transform2D(tail_rot, _rest_local_pos[4])

	var skin: Array[Transform2D] = [
		xf_root * _rest_inv[0],
		xf_torso * _rest_inv[1],
		xf_head * _rest_inv[2],
		xf_arm * _rest_inv[3],
		xf_tail * _rest_inv[4],
	]

	var w0: PackedFloat32Array = _weights[0]
	var w1: PackedFloat32Array = _weights[1]
	var w2: PackedFloat32Array = _weights[2]
	var w3: PackedFloat32Array = _weights[3]
	var w4: PackedFloat32Array = _weights[4]

	for i in range(_rest_verts.size()):
		var v := _rest_verts[i]
		var res := (
			(skin[0] * v) * w0[i] +
			(skin[1] * v) * w1[i] +
			(skin[2] * v) * w2[i] +
			(skin[3] * v) * w3[i] +
			(skin[4] * v) * w4[i]
		)
		_deformed_verts[i] = res + _draw_offset

	queue_redraw()

func _draw() -> void:
	if _tex == null or (not motion and _deformed_verts.is_empty()):
		return
	if motion:
		motion.draw(self, _t, _anim_state, _anim_time, _anim_duration, _tint)
		return
	# Use the rest mesh's triangles throughout the animation.
	RenderingServer.canvas_item_add_triangle_array(
		get_canvas_item(), _triangle_indices, _deformed_verts, defeat.colors if defeat and not defeat.colors.is_empty() else PackedColorArray([_tint]), _uvs,
		PackedInt32Array(), PackedFloat32Array(), _tex.get_rid()
	)
	if defeat: defeat.draw_trail(self)
