extends RefCounted

# Joint positions and cut lines in the original 476 x 498 Bengal Ravager art.
# Articulate whole pieces around their joints, with overlap inside fur and armor.
const HIP := Vector2(221, 273)
const NECK := Vector2(276, 123)
const SHOULDER := Vector2(170, 123)
const ELBOW := Vector2(94, 159)
const LEAD := Vector2(330, 174)
const WRIST := Vector2(352, 238)
const TAIL := Vector2(137, 358)
const BEAT := 0.145

var contact := 0.16
var hits := 1
var travel := 78.0
var leap := false
var heavy := false
var bite := false
var bleeds := false
var sweep := false
var reverse := false
var recoil := 0.0
var guarding := false
var force := 1.0
var _pieces := {}
var shadow: Control
var _scale: float
var _offset: Vector2
var _texture: Texture2D
var _canvas: RID
var _tint: PackedColorArray

func _init(tex: Texture2D, scale_factor: float, offset: Vector2) -> void:
	_texture = tex
	_scale = scale_factor
	_offset = offset
	_cut("tail", [0,275, 107,275, 95,350, 144,325, 143,376, 104,400, 0,420])
	_cut("legs", [52,411, 105,390, 123,355, 125,266, 166,227, 283,225, 307,276, 384,307, 403,498, 50,498])
	_cut("chest", [165,78, 193,58, 265,25, 283,96, 385,105, 388,198, 341,208, 308,222, 281,239, 280,271, 164,276, 150,210, 154,169, 158,135])
	_cut("head", [245,0, 387,0, 387,106, 357,114, 339,121, 342,142, 322,159, 303,153, 287,165, 253,130, 239,95])
	_cut("upper", [62,141, 113,94, 158,74, 183,75, 204,87, 215,115, 204,139, 171,152, 148,181, 92,217, 48,194])
	_cut("claw", [44,0, 167,0, 173,66, 117,100, 123,148, 114,176, 94,188, 45,176])
	_cut("lead", [301,165, 354,158, 364,215, 378,255, 349,275, 310,271, 295,207])
	_cut("paw", [322,211, 380,201, 387,156, 476,146, 476,272, 348,275, 327,259])

func _cut(key: String, xy: Array) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		var p := Vector2(xy[i], xy[i + 1])
		points.append(p)
		uv.append(p / _texture.get_size())
	_pieces[key] = [points, uv, Geometry2D.triangulate_polygon(points)]

func start(card: Dictionary, distance: float) -> float:
	var id: String = card.get("id", "")
	hits = maxi(1, card.get("hits", 1))
	leap = id in ["pounce", "reckless_charge", "king_slayer", "maul"]
	heavy = leap or int(card.get("damage", 0)) >= 12 or id == "rending_claw"
	bite = id == "savage_bite"
	bleeds = card.get("debuffs", {}).has("bleed")
	sweep = card.get("target") == "all_enemies"
	reverse = id in ["bleed_slash", "rending_claw"]
	travel = distance
	contact = 0.265 if leap else (0.205 if heavy else 0.165)
	return contact + BEAT * (hits - 1) + (0.32 if heavy else 0.235)

func _pivot(point: Vector2, angle: float) -> Transform2D:
	return Transform2D(angle, point - point.rotated(angle))

func _part(key: String, xf: Transform2D, bend := 0.0, step := Vector2.ZERO) -> void:
	var piece: Array = _pieces[key]
	var points: PackedVector2Array = xf * piece[0]
	if key == "legs":
		# Hold the feet on the ground while the hips sink or shift forward.
		for i in points.size():
			var rest: Vector2 = piece[0][i]
			points[i] = points[i].lerp(rest, smoothstep(282.0, 440.0, rest.y))
			if rest.y > 300 and rest.y < 414:
				points[i].x += bend
	for i in points.size():
		points[i] = (points[i] + step) * _scale + _offset
	RenderingServer.canvas_item_add_triangle_array(_canvas, piece[2], points, _tint, piece[1],
		PackedInt32Array(), PackedFloat32Array(), _texture.get_rid())

func draw(view: Control, clock: float, state: String, time: float, duration: float, tint: Color) -> void:
	_canvas = view.get_canvas_item()
	_tint = PackedColorArray([tint])
	var breath := sin(clock * 2.7)
	var weight := sin(clock * 1.48)
	var look := smoothstep(0.78, 1.0, sin(clock * 1.23))
	var hips := Vector2(3.0 * weight, -2.0 * breath)
	var lean := weight * 0.022
	var nod := 0.03 * sin(clock * 2.7 - 0.5) - 0.068 * look
	var arm := 0.034 * breath
	var claw := 0.06 * sin(clock * 2.7 - 0.6)
	var lead := 0.055 * sin(clock * 2.7 + 0.5)
	var paw := 0.07 * sin(clock * 2.7 - 0.35)
	var tail := 0.17 * sin(clock * 2.25) + 0.09 * sin(clock * 4.5 + 0.6)
	var advance := 0.0
	var lift := 0.0
	var brace := 0.0
	var progress := clampf(time / maxf(duration, 0.01), 0.0, 1.0)
	match state:
		"attack":
			var end := contact + (hits - 1) * BEAT
			var wind := contact * 0.41
			var load_up := smoothstep(0.0, wind, time) - smoothstep(wind, contact, time)
			var drive := smoothstep(wind, contact, time)
			var recover := smoothstep(end + (0.055 if heavy else 0.028), duration, time)
			var reach := drive - recover
			var swipe := reach
			# Open the shoulder again between rakes. Each contact has its own hold.
			for i in range(hits - 1):
				var beat := time - contact - i * BEAT
				swipe -= 0.89 * (smoothstep(0.013, 0.079, beat) - smoothstep(0.079, BEAT, beat))
			advance = travel * reach - load_up * 10.0
			lift = (46.0 if leap else 10.0) * sin(PI * drive) + (18.0 if leap else 6.0) * sin(PI * recover)
			hips += Vector2(14 * swipe, (42 if leap else 24) * load_up + 13 * reach)
			lean += -0.13 * load_up + (0.36 if bite else 0.23) * reach + 0.09 * swipe
			nod += -0.13 * reach + (0.27 if bite else 0.05) * swipe
			arm += 0.24 * load_up - (0.38 if bite else 2.56) * swipe
			if reverse:
				claw += 0.67 * load_up - 0.49 * swipe
			if sweep:
				arm += 0.24 * swipe
				claw += 0.27 * swipe
			claw += -0.26 * load_up + (0.23 if bite else 1.40) * swipe
			lead += 0.32 * load_up - 0.78 * (reach - swipe) - 0.31 * swipe
			paw += -0.45 * load_up + (0.48 if sweep else 0.26) * swipe
			tail += 0.31 * load_up - 0.37 * reach + 0.24 * sin(recover * TAU)
		"defend":
			brace = smoothstep(0.0, 0.22, progress) - smoothstep(0.54, 1.0, progress)
		"roar":
			var roar := sin(PI * progress)
			lean -= 0.105 * roar
			nod -= 0.26 * roar
			arm += 0.28 * roar
			claw -= 0.24 * roar
			paw += 0.35 * roar
			hips.y -= 9 * roar
			tail += 0.32 * roar
		"death":
			var fall := smoothstep(0.04, 0.85, progress)
			hips.y += 75.0 * fall
			lean += 0.52 * fall
			nod += 0.4 * fall
			arm -= 0.78 * fall
			claw -= 1.36 * fall
			paw += 0.84 * fall
	# Hits can coincide with a strike (Thorns). Layer recoil over the action.
	var flinch := recoil * (1.0 - recoil) * 4.0 * force
	brace += flinch if guarding else 0.0
	hips += Vector2(-12 * brace - 18 * flinch, 30 * brace)
	lean += 0.09 * brace - (0.06 if guarding else 0.21) * flinch
	nod += 0.12 * brace - 0.14 * flinch
	arm -= 1.18 * brace
	claw += 0.55 * brace
	lead -= 0.26 * brace
	paw -= 0.94 * brace

	if shadow:
		shadow.position.x = advance
		shadow.pivot_offset = shadow.size * 0.5
		shadow.scale.x = 1.0 - lift / 155.0
		shadow.modulate.a = (1.0 - lift / 78.0) * tint.a
	var base := Transform2D(0.0, Vector2(advance, -lift) / _scale)
	var pelvis := Transform2D(0.0, hips)
	var chest := base * pelvis * _pivot(HIP, lean)
	chest.origin.y -= 4.5 * breath
	var front := chest * _pivot(LEAD, lead)
	var back := chest * _pivot(SHOULDER, arm)
	back.origin.x += 43 * smoothstep(1.1, 2.48, -arm)
	_part("tail", base * pelvis * _pivot(TAIL, tail))
	# The legs use local coordinates to keep the toes planted during the crouch.
	_part("legs", pelvis, hips.y * 0.4, base.origin)
	_part("lead", front)
	_part("paw", front * _pivot(WRIST, paw))
	_part("chest", chest)
	_part("head", chest * _pivot(NECK, nod))
	_part("upper", back)
	_part("claw", back * _pivot(ELBOW, claw - arm))
