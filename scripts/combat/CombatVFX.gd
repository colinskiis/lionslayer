class_name CombatVFX
extends Control

# Procedural painterly 2D impact VFX bursts (claw slashes, dagger arcs, venom clouds, roar shockwaves).

var _kind: String = "claw"
var _color: Color = Color(1.0, 0.55, 0.18)
var _progress: float = 0.0
var _duration: float = 0.36

static func spawn_on(parent: Control, global_center: Vector2, kind: String, col: Color = Color(1.0, 0.55, 0.18)) -> void:
	var fx := CombatVFX.new()
	fx._kind = kind
	fx._color = col
	fx._duration = 0.44 if kind in ["roar", "poison"] else 0.34
	fx.custom_minimum_size = Vector2(220, 220)
	fx.size = Vector2(220, 220)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 75
	fx.position = global_center - parent.global_position - Vector2(110, 110)
	parent.add_child(fx)

func _process(delta: float) -> void:
	_progress += delta / _duration
	if _progress >= 1.0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var p := clampf(_progress, 0.0, 1.0)
	var alpha := (1.0 - p) * minf(1.0, p * 5.0)
	var c := Vector2(110, 110)
	var col := Color(_color.r, _color.g, _color.b, alpha)
	var hot := Color(1.0, 0.96, 0.85, alpha)

	match _kind:
		"claw":
			# 3 fiery diagonal claw rakes
			for i in range(-1, 2):
				var off := Vector2(i * 18.0, i * -14.0)
				var len_f := lerpf(20.0, 74.0, minf(1.0, p * 2.2))
				var p1 := c + off + Vector2(-len_f, -len_f * 0.75)
				var p2 := c + off + Vector2(len_f, len_f * 0.75)
				draw_line(p1, p2, col, lerpf(11.0, 3.0, p), true)
				draw_line(p1, p2, hot, lerpf(4.5, 1.0, p), true)
		"dagger":
			# Swift criss-cross emerald slashes
			var len_f := lerpf(18.0, 68.0, minf(1.0, p * 2.5))
			draw_line(c + Vector2(-len_f, -len_f * 0.5), c + Vector2(len_f, len_f * 0.5), col, lerpf(8.0, 2.0, p), true)
			draw_line(c + Vector2(len_f, -len_f * 0.5), c + Vector2(-len_f, len_f * 0.5), hot, lerpf(6.0, 1.5, p), true)
		"poison":
			# Rising toxic bubbles & mist ring
			var rad := lerpf(16.0, 78.0, p)
			draw_arc(c, rad, 0.0, TAU, 28, col, 4.0 * (1.0 - p), true)
			for i in range(6):
				var ang := float(i) * TAU / 6.0 + p * 1.4
				var bpos := c + Vector2(cos(ang) * rad * 0.7, sin(ang) * rad * 0.5 - p * 32.0)
				draw_circle(bpos, lerpf(10.0, 3.0, p), col)
		"bleed":
			# Crimson droplets splashing outward
			for i in range(7):
				var ang := float(i) * TAU / 7.0 + 0.3
				var dist := lerpf(10.0, 68.0, p)
				var dpos := c + Vector2(cos(ang) * dist, sin(ang) * dist + p * p * 28.0)
				draw_circle(dpos, lerpf(8.0, 2.5, p), col)
		"roar":
			# Expanding golden/crimson shockwave rings
			var r1 := lerpf(18.0, 96.0, p)
			var r2 := lerpf(8.0, 68.0, p)
			draw_arc(c, r1, 0.0, TAU, 36, col, lerpf(9.0, 1.5, p), true)
			draw_arc(c, r2, 0.0, TAU, 32, hot, lerpf(5.0, 1.0, p), true)
