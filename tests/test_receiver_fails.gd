# Receptor que falla (paso 3 de docs/propuesta-kernel.md §8, 2026-11-04): con
# fails el pulso que alcanza al receptor solo da la chispa gris (failed) y no lo
# activa; su puente no se extiende. Sin fails, el receptor de siempre.
extends GutTest

const RECEIVER: PackedScene = preload("res://scenes/levels/receiver.tscn")


func _pulse_at(pos: Vector2) -> Area2D:
	var area := Area2D.new()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 96.0
	shape.shape = circle
	area.add_child(shape)
	add_child_autofree(area)
	area.global_position = pos
	return area


func _receiver(fails: bool) -> PulseReceiver:
	var receiver: PulseReceiver = RECEIVER.instantiate()
	receiver.target_id = &"puente_1"
	receiver.fails = fails
	add_child_autofree(receiver)
	return receiver


func test_failing_receiver_only_sparks() -> void:
	var receiver: PulseReceiver = _receiver(true)
	watch_signals(receiver)
	assert_false(receiver.receive_pulse(_pulse_at(receiver.get_hit_rect().get_center())))
	assert_false(receiver.is_active(), "No se activa")
	assert_signal_emitted(receiver, "failed", "Chispa gris")
	assert_signal_not_emitted(receiver, "activated", "El puente no se extiende")
	receiver.activate()
	assert_false(receiver.is_active(), "Tampoco sin pulso")


func test_normal_receiver_is_unchanged() -> void:
	var receiver: PulseReceiver = _receiver(false)
	watch_signals(receiver)
	assert_true(receiver.receive_pulse(_pulse_at(receiver.get_hit_rect().get_center())))
	assert_true(receiver.is_active())
	assert_signal_emitted_with_parameters(receiver, "activated", [&"puente_1"])
	assert_signal_not_emitted(receiver, "failed")
