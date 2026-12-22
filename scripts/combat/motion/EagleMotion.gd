extends "res://scripts/combat/motion/HeroMotion.gd"

func _build() -> void:
	accent = Color("92eaff")
	_cut("wing", [0,0, 195,0, 258,157, 239,186, 175,219, 89,187, 0,103])
	_cut("far", [328,125, 438,17, 492,19, 492,102, 370,171, 349,144])
	_cut("ribbon", [43,203, 155,210, 237,178, 194,230, 85,259, 40,267])
	_cut("tail", [62,369, 245,314, 226,353, 151,391, 121,422, 72,418],
		[62,369, 181,327, 172,352, 151,391, 121,422, 72,418])
	_cut("feet", [87,505, 152,388, 176,349, 209,356, 233,350, 249,324, 291,294, 382,348, 354,415, 419,466, 283,482, 279,395, 304,371, 243,353, 193,422, 186,505])
	_cut("body", [206,230, 225,171, 275,153, 354,210, 355,250, 302,289, 297,316, 246,326, 238,298, 218,292])
	_cut("head", [259,160, 280,94, 319,126, 337,136, 371,163, 392,208, 324,222, 294,207])
	_cut("arm", [140,259, 187,222, 218,182, 257,194, 265,231, 199,269, 211,300, 188,320, 142,297])
	_cut("claw", [177,313, 197,287, 247,294, 255,345, 217,361, 188,343])
	_cut("talon", [318,264, 349,238, 389,281, 450,277, 451,359, 381,344, 372,314, 332,305])

func _configure() -> void:
	leap = move_id in ["sky_dive","dive_bomb","stoop_strike"]
	contact = 0.325 if leap else 0.24
	recovery = 0.39
	effect = "slice"

func _pose() -> void:
	var beat := sin(4.5 * cycle)
	var lift := (10 + 5 * sin(4.5 * cycle - 0.9)) * (1 - fall)
	lift += (60 if leap else 32) * (gather + 0.15 * flight) + 17 * sin(PI * back)
	var base := _root(stride, lift + 23 * power + 13 * reload)
	var body := base * _offset_by(0, 61 * fall + 17 * guard) * _pivot(Vector2(246, 279), 0.38 * strike - 0.19 * gather - 0.25 * flinch + 0.54 * fall)
	var flap := 0.23 * beat + 0.48 * gather - 0.61 * strike + 0.43 * power - 0.65 * guard - 0.92 * fall
	_part("far", body * _pivot(Vector2(335, 154), -flap))
	_part("wing", body * _pivot(Vector2(226, 173), flap))
	_part("tail", base * _offset_by(-10 * reach, 42 * fall + 12 * guard) * _pivot(Vector2(226, 337), 0.07 * beat - 0.36 * reach))
	_part("feet", base * _offset_by(-10 * reach, 42 * fall + 12 * guard) * _pivot(Vector2(245, 314), 0.07 * breath + 0.19 * gather - 0.3 * strike + 0.51 * power))
	_part("ribbon", body * _pivot(Vector2(207, 204), 0.14 * sin(cycle * 5 - 0.7) + 0.25 * reach))
	_part("talon", body * _pivot(Vector2(339, 257), -0.93 * strike - 0.44 * guard + 0.08 * beat))
	_part("body", body)
	_part("head", body * _pivot(Vector2(313, 193), -0.27 * power - 0.18 * reach + 0.06 * breath + 0.18 * guard))
	var arm := body * _pivot(Vector2(225, 221), -1.73 * strike - 0.88 * guard + 0.06 * beat + 0.34 * cut)
	_part("arm", arm)
	_part("claw", arm * _pivot(Vector2(193, 305), 0.62 * strike + 0.35 * cut))
