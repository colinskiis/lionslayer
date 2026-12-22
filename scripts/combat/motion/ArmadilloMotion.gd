extends "res://scripts/combat/motion/HeroMotion.gd"

const CENTER := Vector2(300,320)
func _build() -> void:
	accent = Color("ffce72")
	_cut("tail", [0,386, 85,332, 58,400, 104,435, 135,411, 155,498, 94,524, 0,478])
	_cut("boots", [64,600, 111,492, 141,401, 298,348, 433,367, 506,446, 462,509, 557,590, 387,590, 376,492, 310,554, 247,504, 193,506, 189,600])
	_cut("shell", [89,337, 114,242, 176,140, 259,52, 385,46, 492,201, 480,289, 428,309, 385,407, 246,425, 121,462])
	_cut("head", [355,198, 388,108, 379,0, 552,0, 580,265, 431,229, 390,233])
	_cut("lead", [413,315, 472,275, 600,275, 600,454, 502,426, 477,368, 443,354])
	_cut("arm", [120,284, 176,219, 285,256, 299,399, 246,416, 157,352])
	_cut("scarf", [0,77, 130,91, 168,179, 238,183, 336,228, 313,246, 192,208, 92,236, 0,295])
	# A strip of the original shell wraps around the tucked body.
	_cut("plate", [208,111, 252,88, 312,85, 391,106, 364,193, 314,210, 239,205],
		[249,110, 275,86, 300,74, 337,73, 326,165, 298,173, 269,194])

func _configure() -> void:
	leap = move_id == "armadillo_meteor_roll"
	heavy = move_id != "armadillo_strike"
	effect = "slam" if heavy else "rake"
	contact = 0.335 if leap else 0.285
	recovery = 0.40
	cadence = 0.32

func _pose() -> void:
	var claw := strike if effect == "rake" else 0.0
	var tuck := gather + reach if effect == "slam" else 0.0
	var curl := minf(1.0, maxf(tuck, guard))
	var roll := smoothstep(0.34, 0.98, curl)
	var spin := (stride - 12 * reload) / (_scale * 235.0)
	var base := _root(stride, flight * (55 if leap else 8) + 16 * reload + 11 * sin(PI * back))
	var ball := base * _offset_by(0, 35 * curl + 66 * fall) * _pivot(CENTER, spin * roll + 0.39 * fall - 0.14 * flinch)
	var body := ball * _pivot(CENTER, 0.19 * claw) * _resize(CENTER, 1 - 0.28 * curl, 1 - 0.26 * curl) * _pivot(CENTER, 0.021 * breath - 0.1 * power)
	if roll > 0:
		_canvas_view.draw_circle(ball * CENTER * _scale + _offset, 160 * _scale, Color("402510", roll * _tint[0].a))
	_part("tail", body * _pivot(Vector2(126, 455), 0.15 * breath + 1.06 * curl))
	_part("boots", body * _resize(CENTER, 1 - 0.31 * curl, 1 - 0.38 * curl))
	_part("lead", body * _pivot(Vector2(437, 321), 1.18 * curl - 0.92 * claw + 0.45 * cut - 0.4 * power + 0.06 * breath))
	_part("shell", body)
	_part("scarf", body * _pivot(Vector2(290, 220), 0.08 * sin(3.4 * cycle) - 0.65 * curl))
	_part("head", body * _pivot(Vector2(408, 193), 0.045 * breath + 0.63 * curl - 0.24 * power) * _resize(Vector2(399, 195), 1 - 0.5 * curl, 1 - 0.6 * curl))
	_part("arm", body * _pivot(Vector2(191, 277), -0.68 * curl - 1.18 * claw + 0.07 * breath + 0.27 * power))
	if roll > 0:
		var color := _tint[0]
		_tint[0].a *= roll
		for i in 9:
			_part("plate", ball * _pivot(CENTER, i * TAU / 9) * _resize(CENTER, 0.85 + 0.15 * roll, 0.85 + 0.15 * roll))
		_tint[0] = color
