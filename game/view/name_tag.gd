class_name NameTag extends Node2D
## A pull of the brush over the caster with the card's picture and name.

var card: String
var until := 0.0
var born := 0.0
var unit: Stage.Unit
var _run := 0.0

func follow(stage: Stage) -> void:
	var t := stage.clock - born
	var left := until - stage.clock
	if left <= 0.0:
		queue_free()
		return
	_run = 1.0 - pow(1.0 - clampf(t / 0.22, 0.0, 1.0), 3.0)
	modulate.a = clampf(left / 0.2, 0.0, 1.0)
	position = unit.rig.position + Vector2(0, unit.rig.data.box.position.y * unit.size - 46.0)
	position.y = maxf(position.y, (30.0 - stage.position.y) / stage.scale.y)      # never above the picture
	queue_redraw()

func _draw() -> void:
	var info := Cards.info(card)
	var w := Look.wide(info.name, 21)
	var x := -(w + 46.0) / 2.0
	Look.stroke(self, Rect2(x - 26, -23, w + 150, 46), Color(Look.INK, 0.78), _run)
	var pic := Rect2(x, -16, 36, 32)
	Look.framed(self, Cards.picture(card), pic, Rect2(28, 22, 234, 208), 7.0, Color(Look.tone(info.cls)[2].lerp(Look.IVORY, 0.5), 0.9 * _run), 1.5, Color(1, 1, 1, _run))
	Look.text(self, Vector2(pic.end.x + 10 - 12.0 * (1.0 - _run), 7.5), info.name, 21, Color(Look.IVORY, _run))
