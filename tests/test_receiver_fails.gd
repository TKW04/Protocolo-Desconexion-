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


# --- Kernel M1, 2026-11-05 (prueba del usuario: «hay un puente al principio del 1-1 que no
# funciona»): el receptor del 2a del 1-1k falla a proposito y ahora se ve danado; su puente,
# bloqueado. El hueco (3 tiles) se cruza con Deslizar. ---

const LEVEL_1_1K: PackedScene = preload("res://scenes/levels/1-1k.tscn")


func test_failing_receiver_looks_damaged() -> void:
	var receiver: PulseReceiver = _receiver(true)
	var mark: BrokenMark = receiver.get_broken_mark()
	assert_not_null(mark, "Senal de danado encima")
	assert_eq(mark.kind, BrokenMark.KIND_DAMAGED)
	assert_eq(receiver.get_node("Sprite2D").modulate, BrokenMark.tint_color(), "Tinte apagado y rojizo")
	receiver.receive_pulse(_pulse_at(receiver.get_hit_rect().get_center()))
	assert_true(mark.is_flashing(), "La senal destella con el pulso")


func test_normal_receiver_has_no_mark() -> void:
	var receiver: PulseReceiver = _receiver(false)
	assert_null(receiver.get_broken_mark(), "Caché: sin senal")
	assert_eq(receiver.get_node("Sprite2D").modulate, Color.WHITE)


func test_1_1k_bridge_is_marked_blocked_and_never_extends() -> void:
	var level: GeneratedLevel = LEVEL_1_1K.instantiate()
	add_child_autofree(level)
	await wait_physics_frames(2)
	var receiver: PulseReceiver = null
	for node: Node in get_tree().get_nodes_in_group(PulseReceiver.GROUP):
		if node is PulseReceiver and (node as PulseReceiver).target_id == &"puente_1":
			receiver = node
	assert_not_null(receiver, "Receptor del 2a")
	if receiver == null:
		return
	assert_true(receiver.fails)
	var bridge: PulseBridge = null
	for node: Node in get_tree().get_nodes_in_group(PulseBridge.GROUP):
		if (node as PulseBridge).object_id == &"puente_1":
			bridge = node
	assert_not_null(bridge)
	assert_true(bridge.is_blocked(), "Puente bloqueado")
	assert_not_null(bridge.get_broken_mark(), "Senal de bloqueado sobre el tramo")
	assert_eq(bridge.get_broken_mark().kind, BrokenMark.KIND_BLOCKED)
	assert_eq(receiver.get_meta(&"help_id", ""), "receiver_broken", "Q propia de Eco")
	receiver.receive_pulse(_pulse_at(receiver.get_hit_rect().get_center()))
	assert_true(bridge.is_flickering(), "El primer tile asoma y se retrae")
	await wait_seconds(0.6)
	assert_false(bridge.is_extended(), "Nunca se tiende")
	assert_eq(bridge.get_solid_count(), 0)
	# Los demas puentes del 1-1k funcionan y no llevan senal.
	for node: Node in get_tree().get_nodes_in_group(PulseBridge.GROUP):
		if (node as PulseBridge).object_id != &"puente_1":
			assert_false((node as PulseBridge).is_blocked(), "%s no bloqueado" % (node as PulseBridge).object_id)
