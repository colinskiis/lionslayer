extends "res://scripts/combat/motion/HeroMotion.gd"

func _build() -> void:
	accent = Color("9af96b")
	_cut("tail", [0,392, 54,319, 86,267, 20,251, 28,217, 126,237, 114,332, 74,382, 109,415, 13,450])
	_cut("coils", [0,600, 0,442, 68,388, 155,382, 271,390, 384,417, 492,368, 600,405, 600,600])
	_cut("middle", [116,375, 145,294, 260,282, 362,324, 435,361, 476,413, 390,457, 250,439, 155,445])
	_cut("body", [142,358, 219,350, 324,330, 369,302, 348,266, 276,216, 281,161, 367,133, 433,190, 488,233, 517,315, 482,393, 420,436, 355,455, 224,436, 153,425])
	_cut("neck", [251,130, 271,52, 334,0, 431,0, 441,78, 367,82, 361,110, 399,159, 350,204, 270,181])
	_cut("scarf", [0,48, 111,42, 168,116, 231,87, 278,146, 371,158, 367,193, 288,221, 249,191, 207,223, 88,156, 0,242])
	_cut("head", [389,47, 403,15, 501,12, 560,54, 541,91, 476,80, 512,124, 487,129, 415,88])
	_cut("tongue", [480,87, 515,102, 600,98, 594,153, 552,117, 489,111])

func _configure() -> void:
	bite = move_id not in ["python_slap","python_constrict","python_crush"]
	contact = 0.18 if bite else 0.265
	cadence = 0.26
	effect = "slam"

func _pose() -> void:
	var sway := sin(2.2 * cycle)
	var coil := 0.29 * gather + 0.23 * reload + 0.27 * guard
	var squeeze := strike if not bite else 0.0
	var base := _root(stride - 39 * reach, 0) * _resize(Vector2(300, 581), 1 + 0.08 * squeeze, 1 - 0.17 * squeeze)
	var body := base * _pivot(Vector2(314, 388), 0.052 * sway + 0.34 * strike - coil - 0.11 * flinch + 0.46 * fall)
	var neck := body * _pivot(Vector2(349, 179), 0.08 * breath + 0.51 * strike - 0.52 * guard + 0.39 * follow + 0.45 * fall)
	var head := neck * _pivot(Vector2(412, 58), -0.08 * sway - 0.64 * strike + 0.34 * guard - 0.26 * power)
	var flick := smoothstep(0.32, 0.93, sin(4 * cycle))
	_part("tail", base * _pivot(Vector2(61, 411), 0.16 * sin(3 * cycle) - 0.25 * strike))
	_part("middle", base)
	_part("body", body)
	_part("neck", neck)
	_part("scarf", body * _pivot(Vector2(327, 168), 0.07 * breath + 0.17 * reach))
	_part("tongue", head * _pivot(Vector2(489, 99), 0.09 * sin(22 * cycle)) * _resize(Vector2(482, 95), 0.22 + 0.78 * maxf(flick, strike), 1))
	_part("head", head)
	_part("coils", base)
