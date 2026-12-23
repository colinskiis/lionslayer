extends RefCounted

# Joint positions use the original sprite coordinates, or a 600-unit width
# for the large illustrations. Each piece has a fixed UV map and draw order.
# Seconds between contacts. The same clock drives joints, claw arcs, sound and HP.
const BEAT := 0.30

var contact := 0.16
var hits := 1
var travel := 78.0
var leap := false
var heavy := false
var bite := false
var poisons := false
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
var _canvas_view: Control
var _canvas: RID
var _tint: PackedColorArray

var _size: Vector2
var move_id := ""
var partner := ""
var accent := Color("ffb53e")
var cadence := BEAT
var recovery := 0.315
var effect := "rake"

func _init(tex: Texture2D, scale_factor: float, offset: Vector2) -> void:
	_texture = tex
	var ratio := maxf(1.0, tex.get_width() / 600.0)
	_size = tex.get_size() / ratio
	_scale = scale_factor * ratio
	_offset = offset
	_build()

func _build() -> void:
	pass

func _cut(key: String, xy: Array, sample: Array = []) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		var p := Vector2(xy[i], xy[i + 1])
		points.append(p)
		uv.append((p if sample.is_empty() else Vector2(sample[i], sample[i + 1])) / _size)
	_pieces[key] = [points, uv, Geometry2D.triangulate_polygon(points)]

func set_card(card: Dictionary) -> void:
	move_id = card.get("id", "")
	partner = card.get("partner", "")

func start(card: Dictionary, distance: float) -> float:
	set_card(card)
	hits = maxi(1, card.get("hits", 1))
	heavy = int(card.get("damage", 0)) >= 12
	poisons = card.get("debuffs", {}).has("poison")
	bleeds = card.get("debuffs", {}).has("bleed")
	sweep = card.get("target") == "all_enemies"
	travel = distance
	contact = 0.255 if heavy else 0.21
	recovery = 0.365 if heavy else 0.315
	_configure()
	return duration()

func _configure() -> void:
	pass

func impact_time(index: int) -> float:
	return contact + cadence * index

func duration() -> float:
	return impact_time(hits - 1) + recovery

func upswing(index: int) -> bool:
	return (index % 2 == 1) != reverse

# A continuous pulse with a short hold. Negative time lets a joint lead contact.
func _pulse(t: float, start: float, peak: float, release: float, end: float) -> float:
	return smoothstep(start, peak, t) - smoothstep(release, end, t)

func _pivot(point: Vector2, angle: float) -> Transform2D:
	return Transform2D(angle, point - point.rotated(angle))

func _offset_by(x: float, y: float) -> Transform2D:
	return Transform2D(0.0, Vector2(x,y))

func _resize(anchor: Vector2, x: float, y: float) -> Transform2D:
	var factor := Vector2(x, y)
	return Transform2D(0.0, factor, 0.0, anchor * (Vector2.ONE - factor))

func _part(key: String, xf: Transform2D, bend := 0.0, step := Vector2.ZERO) -> void:
	var piece: Array = _pieces[key]
	var points: PackedVector2Array = xf * piece[0]
	if key in ["legs", "trouser", "knee"]:
		_pin_feet(piece[0], points, bend)
	for i in points.size():
		points[i] = (points[i] + step) * _scale + _offset
	RenderingServer.canvas_item_add_triangle_array(_canvas, piece[2], points, _tint, piece[1],
		PackedInt32Array(), PackedFloat32Array(), _texture.get_rid())

func _pin_feet(rest: PackedVector2Array, points: PackedVector2Array, bend: float) -> void:
	for i in points.size():
		var lock := smoothstep(_size.y * 0.61, _size.y * 0.86, rest[i].y)
		points[i] = points[i].lerp(rest[i], lock)
		points[i].x += sin(PI * lock) * bend

func _ground(x: float, height: float) -> void:
	if shadow:
		shadow.position.x = x
		shadow.pivot_offset = shadow.size * 0.5
		shadow.scale.x = 1.0 - minf(0.58, height / 155.0)
		shadow.modulate.a = maxf(0.16, 1.0 - height / 108.0) * _tint[0].a

# Pose channels. Distances in the attack path are screen pixels. Local joint
# displacements below the root are in artwork units. The idle cycle never stops.
var cycle: float
var breath: float
var gather: float
var drive: float
var back: float
var reach: float
var strike: float
var follow: float
var reload: float
var cut: float
var guard: float
var power: float
var evade: float
var flinch: float
var fall: float
var land: float
var stride: float
var flight: float

func draw(view: Control, clock: float, state: String, time: float, length: float, tint: Color) -> void:
	_canvas = view.get_canvas_item()
	_canvas_view = view
	_tint = PackedColorArray([tint])
	cycle = clock
	breath = sin(clock * 2.6)
	var p := clampf(time / maxf(length, 0.01), 0, 1)
	guard = _pulse(p, 0, 0.29, 0.55, 1) if state == "defend" else 0.0
	power = _pulse(p, 0, 0.42, 0.54, 1) if state == "roar" else 0.0
	evade = sin(PI * p) if state == "dodge" else 0.0
	fall = smoothstep(0, 0.85, p) if state == "death" else 0.0
	flinch = recoil * (1.0 - recoil) * 4.0 * force
	if guarding:
		guard += flinch
		flinch *= 0.33
	var t := time if state == "attack" else 0.0
	var wind := contact * 0.40
	gather = _pulse(t, 0, wind, wind, contact)
	drive = smoothstep(wind, contact, t)
	back = smoothstep(impact_time(hits - 1) + 0.072, length, t) if state == "attack" else 0.0
	reach = drive - back
	reload = 0.0
	follow = 0.0
	cut = 0.0
	if state == "attack":
		for i in hits:
			var dt := t - impact_time(i)
			if i + 1 < hits:
				reload += _pulse(dt, 0.045, cadence * 0.50, cadence * 0.57, cadence)
			follow += _pulse(dt, 0, 0.06, 0.074, 0.175)
			cut += (-1 if upswing(i) else 1) * (_pulse(dt, -0.02, 0.07, 0.08, 0.17) - _pulse(dt, -0.17, -0.09, -0.06, 0.02))
	strike = reach - reload
	land = sin(PI * smoothstep(0.68, 1.0, back))
	stride = travel * reach - 10 * gather - 13 * reload - 9 * flinch
	flight = sin(PI * drive)
	_pose()

func _root(x: float, height: float) -> Transform2D:
	_ground(x, height)
	return _offset_by(x / _scale, -height / _scale)

func _pose() -> void:
	pass
