extends Control

# All dimensions are local to the glass. The cable, jaws and prize move together.
var head := Vector2(118, 22):
	set(value):
		head = value
		queue_redraw()
var grip := 0.0:
	set(value):
		grip = value
		queue_redraw()
var prize: Texture2D
var motion: Tween

func reset() -> void:
	if motion:
		motion.kill()
	prize = null
	grip = 0
	head = Vector2(118, 22)

func grab(texture: Texture2D, reveal: Callable) -> void:
	motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(self, "head:y", 94.0, .44)
	motion.tween_property(self, "grip", 1.0, .16)
	motion.tween_callback(func():
		AudioManager.play("block")
		prize = texture
		queue_redraw()
	)
	motion.tween_property(self, "head", Vector2(118, 29), .52)
	motion.tween_interval(.3)
	motion.tween_callback(func():
		prize = null
		queue_redraw()
		reveal.call()
	)
	motion.tween_property(self, "grip", 0.0, .18)
	motion.tween_property(self, "head:y", 22.0, .08)

func _draw() -> void:
	var brass := Color("e4a248")
	var light := Color("ffedac")
	var shadow := Color("28162a")
	if not prize:
		var pos := Vector2(118, 136)
		var color := Color("20c7b1")
		for r in range(45,31,-3):
			draw_circle(pos, r, Color(color, .12))
		draw_circle(pos, 32, light, true, -1, true)
		draw_circle(pos, 29, color.darkened(.53), true, -1, true)
		draw_circle(pos + Vector2.UP*3, 26, color, true, -1, true)
		draw_arc(pos + Vector2.UP*29, 36, .71, 2.43, 26, shadow, 6, true)
		draw_arc(pos + Vector2.UP*30, 36, .71, 2.43, 26, brass, 3, true)
		draw_circle(pos + Vector2(-9,-14), 6, Color(1,1,1,.76), true, -1, true)
	var top := Vector2(head.x, -5)
	draw_line(top, head, shadow, 9)
	draw_line(top, head, brass, 4)
	for i in range(0, int(head.y + 9), 6):
		draw_line(top + Vector2(-3,i), top + Vector2(3,i+2), light, 1.5)
	var center := head + Vector2(0,44)
	if prize:
		for i in range(64, 30, -4):
			draw_circle(center, i, Color(0.16, 1, .94, .07))
		draw_circle(center, 33, Color("152239"))
		draw_arc(center, 33, 0, TAU, 60, light, 2, true)
		draw_texture_rect(prize, Rect2(center - Vector2.ONE * 30, Vector2.ONE * 60), false)
	for side in [-1,1]:
		var elbow := head + Vector2(side * (39 - 10 * grip), 17)
		var wrist := head + Vector2(side * (54 - 18 * grip), 47)
		var tip := head + Vector2(side * (43 - 23 * grip), 69)
		var points := PackedVector2Array([head, elbow, wrist, tip])
		draw_polyline(points, shadow, 13, true)
		draw_polyline(points, brass, 9, true)
		draw_polyline(points, light, 3, true)
		draw_circle(tip, 6, brass, true, -1, true)
		draw_circle(tip, 3, light)
		for joint in [elbow, wrist]:
			draw_circle(joint, 8, shadow)
			draw_circle(joint, 6, brass)
			draw_circle(joint, 3, Color("205355"))
			draw_circle(joint - Vector2.ONE, 1.5, light)
	for r in [22,19,15,11,7]:
		draw_circle(head, r, {22:shadow,19:brass,15:light,11:Color("17565c"),7:Color("7ffff4")}[r])
