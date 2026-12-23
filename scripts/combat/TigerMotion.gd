extends "res://scripts/combat/motion/HeroMotion.gd"

# Joint positions and cut lines in the original 476 x 498 Bengal Ravager art.
# Articulate whole pieces around their joints, with overlap inside fur and armor.
const HIP := Vector2(221, 273)
const NECK := Vector2(276, 123)
const SHOULDER := Vector2(170, 123)
const ELBOW := Vector2(94, 159)
const LEAD := Vector2(330, 174)
const WRIST := Vector2(352, 238)
const TAIL := Vector2(137, 358)

func _build() -> void:
	_cut("tail", [0,275, 107,275, 95,350, 144,325, 143,376, 104,400, 0,420])
	_cut("legs", [52,411, 105,390, 123,355, 125,266, 166,227, 283,225, 307,276, 384,307, 403,498, 50,498])
	_cut("chest", [165,78, 193,58, 265,25, 283,96, 385,105, 388,198, 341,208, 308,222, 281,239, 280,271, 164,276, 150,210, 154,169, 158,135])
	_cut("head", [245,0, 387,0, 387,106, 357,114, 339,121, 342,142, 322,159, 303,153, 287,165, 253,130, 239,95])
	_cut("upper", [62,141, 113,94, 158,74, 183,75, 204,87, 215,115, 204,139, 171,152, 148,181, 92,217, 48,194])
	_cut("claw", [44,0, 167,0, 173,66, 117,100, 123,148, 114,176, 94,188, 45,176])
	_cut("lead", [301,165, 354,158, 364,215, 378,255, 349,275, 310,271, 295,207])
	_cut("paw", [322,211, 380,201, 387,156, 476,146, 476,272, 348,275, 327,259])

func _configure() -> void:
	leap = move_id in ["pounce", "reckless_charge", "king_slayer", "maul"]
	heavy = leap or heavy or move_id == "rending_claw"
	bite = move_id == "savage_bite"
	reverse = move_id in ["bleed_slash", "rending_claw"]
	contact = 0.285 if leap else (0.235 if heavy else 0.20)
	recovery = 0.365 if heavy else 0.315

func _pin_feet(rest: PackedVector2Array, points: PackedVector2Array, bend: float) -> void:
	for i in points.size():
		points[i] = points[i].lerp(rest[i], smoothstep(282.0, 440.0, rest[i].y))
		if rest[i].y > 300 and rest[i].y < 414:
			points[i].x += bend

func draw(view: Control, clock: float, state: String, time: float, duration: float, tint: Color) -> void:
	_canvas = view.get_canvas_item()
	_tint = PackedColorArray([tint])
	var tiger_breath := sin(clock * 2.7)
	var weight := sin(clock * 1.48)
	var look := smoothstep(0.78, 1.0, sin(clock * 1.23))
	var hips := Vector2(3.0 * weight, -2.0 * tiger_breath)
	var lean := weight * 0.022
	var nod := 0.03 * sin(clock * 2.7 - 0.5) - 0.068 * look
	var arm := 0.034 * tiger_breath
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
			var end := impact_time(hits - 1)
			var wind := contact * 0.38
			var load_up := _pulse(time, 0.0, wind, wind, contact)
			var tiger_drive := smoothstep(wind, contact, time)
			var recover := smoothstep(end + 0.082, duration, time)
			var tiger_reach := tiger_drive - recover
			var pull := 0.0
			var arc := 0.0
			var finish := 0.0
			# Stay in range while the shoulder resets. The forearm sweeps through
			# contact, winds up low for a backhand, then rakes down on the finisher.
			for i in hits:
				var t := time - impact_time(i)
				var direction := -1.0 if upswing(i) else 1.0
				arc += direction * (_pulse(t, -0.035, 0.071, 0.084, 0.18) * 0.54
					- _pulse(t, -0.17, -0.09, -0.068, 0.022) * 0.43)
				finish += _pulse(t, 0.0, 0.066, 0.08, 0.176)
				if i < hits - 1:
					pull += _pulse(t, 0.048, 0.166, 0.184, BEAT)
			var swipe := smoothstep(wind + 0.018, contact, time) - recover - 0.78 * pull
			advance = travel * tiger_reach - load_up * 10.0
			lift = (48.0 if leap else 13.0) * sin(PI * tiger_drive) + (20.0 if leap else 9.0) * sin(PI * recover)
			var tiger_land := _pulse(time, duration - 0.098, duration - 0.047, duration - 0.04, duration)
			hips += Vector2(14 * swipe - 10 * pull, (42 if leap else 24) * load_up + 13 * tiger_reach + 9 * finish + 7 * tiger_land)
			lean += -0.13 * load_up + (0.36 if bite else 0.23) * tiger_reach + 0.09 * swipe - 0.14 * pull + 0.045 * finish
			nod += -0.13 * tiger_reach + (0.27 if bite else 0.05) * swipe + 0.09 * pull - 0.06 * finish
			arm += 0.24 * load_up - (0.38 if bite else 2.56) * swipe
			claw += -0.26 * load_up + (0.23 if bite else 1.40) * swipe
			if not bite:
				claw += arc
				arm += arc * 0.24
			if sweep:
				arm += 0.24 * swipe
				claw += 0.27 * swipe
			lead += 0.32 * load_up - 0.78 * (tiger_reach - swipe) - 0.31 * swipe
			paw += -0.45 * load_up + (0.48 if sweep else 0.26) * swipe - 0.28 * pull
			tail += 0.31 * load_up - 0.37 * tiger_reach + 0.24 * sin(recover * TAU) + 0.24 * pull - 0.12 * finish
		"defend":
			brace = _pulse(progress, 0.0, 0.30, 0.54, 1.0)
			# Compress on planting the guard, then ease the shoulders back up.
			hips.y += 7 * _pulse(progress, 0.14, 0.34, 0.35, 0.57)
			tail += 0.24 * _pulse(progress, 0.22, 0.51, 0.58, 1.0)
		"roar":
			var roar := _pulse(progress, 0.0, 0.38, 0.53, 1.0)
			nod += 0.09 * _pulse(progress, 0.0, 0.14, 0.15, 0.32)
			hips.y += 12 * _pulse(progress, 0.0, 0.16, 0.17, 0.37)
			lean -= 0.105 * roar
			nod -= 0.26 * roar
			arm += 0.28 * roar
			claw -= 0.24 * roar
			paw += 0.35 * roar
			hips.y -= 9 * roar
			tail += 0.32 * roar
		"death":
			var tiger_fall := smoothstep(0.04, 0.85, progress)
			hips.y += 75.0 * tiger_fall
			lean += 0.52 * tiger_fall
			nod += 0.4 * tiger_fall
			arm -= 0.78 * tiger_fall
			claw -= 1.36 * tiger_fall
			paw += 0.84 * tiger_fall
	# Hits can coincide with a strike (Thorns). Layer recoil over the action.
	var tiger_flinch := recoil * (1.0 - recoil) * 4.0 * force
	brace += tiger_flinch if guarding else 0.0
	hips += Vector2(-12 * brace - 18 * tiger_flinch, 30 * brace)
	lean += 0.09 * brace - (0.06 if guarding else 0.21) * tiger_flinch
	nod += 0.12 * brace - 0.14 * tiger_flinch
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
	chest.origin.y -= 4.5 * tiger_breath
	var front := chest * _pivot(LEAD, lead)
	var tiger_back := chest * _pivot(SHOULDER, arm)
	tiger_back.origin.x += 43 * smoothstep(1.1, 2.48, -arm)
	_part("tail", base * pelvis * _pivot(TAIL, tail))
	# The legs use local coordinates to keep the toes planted during the crouch.
	_part("legs", pelvis, hips.y * 0.4, base.origin)
	_part("lead", front)
	_part("paw", front * _pivot(WRIST, paw))
	_part("chest", chest)
	_part("head", chest * _pivot(NECK, nod))
	_part("upper", tiger_back)
	_part("claw", tiger_back * _pivot(ELBOW, claw - arm))
