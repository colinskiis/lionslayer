extends "res://scripts/combat/motion/HeroMotion.gd"

# The scarf and both paws pivot separately as Bristle ducks into a guard.
func _build() -> void:
	accent = Color("ffa43c")
	_cut("scarf", [0,30, 162,38, 214,113, 176,163, 0,165])
	_cut("legs", [0,600, 62,439, 122,335, 339,302, 415,361, 543,600])
	_cut("lead", [311,244, 417,205, 460,229, 488,157, 600,157, 600,333, 478,363, 319,341])
	_cut("body", [58,229, 159,108, 284,0, 506,0, 487,115, 423,204, 401,286, 357,377, 259,382, 144,354])
	_cut("head", [194,98, 277,0, 520,0, 543,160, 450,223, 320,189, 222,148])
	_cut("paw", [8,203, 114,149, 168,165, 184,260, 242,288, 220,434, 85,405, 0,301])

func _configure() -> void:
	leap = move_id in ["badger_charge", "badger_leap", "badger_dash"]
	bite = move_id in ["badger_twist", "badger_fang"]
	effect = "slam" if heavy else "rake"
	cadence = 0.26
	recovery = 0.34
	accent = Color("b3da4a") if move_id in ["badger_musk", "badger_flee", "badger_fang"] else Color("ffa43c")

func _pose() -> void:
	var base := _root(stride, flight * (64 if leap else 10) + 12 * reload)
	var hips := Vector2(267,373)
	var body := base * _offset_by(0, 18*guard + 4*breath + 45*fall) * _pivot(hips, 0.13*strike - 0.11*gather - 0.14*flinch + 0.35*fall)
	_part("scarf", body * _pivot(Vector2(176,129), 0.07*sin(4*cycle) + 0.21*reach))
	_part("legs", body, 9*guard)
	_part("lead", body * _pivot(Vector2(345,267), -0.45*guard - 0.36*strike + 0.24*cut - 0.04*breath))
	_part("body", body)
	_part("head", body * _pivot(Vector2(323,161), 0.026*breath - 0.15*power + 0.085*guard))
	_part("paw", body * _pivot(Vector2(112,224), -0.71*guard - 1.04*strike + 0.22*gather - 0.03*breath))
