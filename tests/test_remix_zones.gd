# Zonas remix, galeria y terminal del Protocolo del Mundo 6 (paso 4 de
# docs/propuesta-mundo-6.md §11; §3.4-§3.6 y pruebas de §10.4): dentro de una zona remix el
# Debug toma el color de su mundo (tinte de la pantalla y contorno de lo revelado) y suena su
# capa de musica; fuera, el Lavanda; el fondo deja ver el de ese mundo al 30 %; solo estetico.
# La foto de la galeria es solida y encendida solo con su recuerdo y se enciende al obtenerlo.
# La terminal con skin protocol llena las cinco ranuras en 3 s, dice «Protocolo de
# Desconexión: listo» y sale por el vortice. La sala galeria_test carga.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const ZONE_SCENE: PackedScene = preload("res://scenes/levels/remix_zone.tscn")
const PHOTO_SCENE: PackedScene = preload("res://scenes/levels/gallery_photo.tscn")
const TERMINAL_SCENE: PackedScene = preload("res://scenes/levels/exit_terminal.tscn")
const ROOM_SCENE: String = "res://scenes/levels/galeria_test.tscn"
const PATH: String = "user://test_remix_zones.json"
const DT: float = 1.0 / 60.0
const T: float = 64.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D
var _saved_path: String
var _saved_world: int


func before_each() -> void:
	_saved_path = GameState.save_path
	_saved_world = GameState.current_world
	GameState.use_save_path(PATH, true)
	GameState.current_world = 6
	EventBus.world_changed.emit(6)
	_sim = IsakSim.new(DT)
	_world = _sim.build_flat_world()
	add_child_autofree(_world)
	_sim.take_manual_control()
	_isak = _sim.isak
	await wait_physics_frames(1)
	_sim.settle()


func after_each() -> void:
	SaveFile.delete(PATH)
	GameState.reset_progress()
	GameState.save_path = _saved_path
	GameState.current_world = _saved_world
	EventBus.world_changed.emit(_saved_world)


func _color(world: int) -> Color:
	return HudConfig.shared().debug_color_for_world(world)


## Zona remix de `world` con su esquina en la celda (col, -6), 6 x 6 (Isak en y = 0).
func _zone(col: int, world: int) -> RemixZone:
	var z := ZONE_SCENE.instantiate() as RemixZone
	z.zone = [col, -6, 6, 6]
	z.world = world
	z.position = Vector2(col * T, -6.0 * T)
	z.target = _isak
	_world.add_child(z)
	z.set_physics_process(false)
	return z


func _stand_at(col: float) -> void:
	_isak.global_position = Vector2((col + 0.5) * T, 0.0)
	_isak.velocity = Vector2.ZERO


# --- Zonas remix ---

func test_debug_takes_the_zone_world_color_and_lavender_outside() -> void:
	var z1 := _zone(2, 1)
	var z5 := _zone(10, 5)
	watch_signals(EventBus)
	_stand_at(-4.0)
	z1.advance(DT)
	z5.advance(DT)
	assert_eq(RemixZone.debug_world(), 0, "Fuera de las zonas")
	assert_eq(RemixZone.debug_color(), _color(6), "Lavanda del Mundo 6")
	assert_eq(_color(6), Color("#b7a2ff"))
	_stand_at(4.0)
	z1.advance(DT)
	assert_true(z1.is_isak_inside(), "Dentro de la del Mundo 1")
	assert_eq(RemixZone.debug_world(), 1)
	assert_eq(RemixZone.debug_color(), _color(1), "Cian")
	assert_signal_emitted_with_parameters(EventBus, "remix_world_changed", [1])
	_stand_at(12.0)
	z1.advance(DT)
	z5.advance(DT)
	assert_eq(RemixZone.debug_color(), _color(5), "Blanco en la del Mundo 5")
	_stand_at(-4.0)
	z5.advance(DT)
	assert_eq(RemixZone.debug_world(), 0, "Al salir, otra vez el Lavanda")
	assert_signal_emitted_with_parameters(EventBus, "remix_world_changed", [0])


func test_overlay_and_revealed_outline_follow_the_zone() -> void:
	var saved_contrast: bool = GameState.debug_high_contrast_outline
	GameState.debug_high_contrast_outline = false
	var z := _zone(2, 3)
	var overlay: DebugOverlay = DebugMode.get_overlay()
	var hidden := HiddenPlatform.new()
	_world.add_child(hidden)
	_stand_at(4.0)
	z.advance(DT)
	assert_eq(hidden.get_outline_color(), _color(3), "Lo revelado, en verde acido")
	assert_eq(overlay.get_tint_color(), _color(3), "Tinte de la pantalla")
	_stand_at(-4.0)
	z.advance(DT)
	assert_eq(hidden.get_outline_color(), _color(6), "Fuera, Lavanda")
	assert_eq(overlay.get_tint_color(), _color(6))
	GameState.debug_high_contrast_outline = saved_contrast


func test_music_layer_and_background_glitch() -> void:
	var z := _zone(2, 2)
	watch_signals(z)
	_stand_at(4.0)
	z.advance(DT)
	assert_signal_emitted_with_parameters(z, "layer_started", [&"mus_w6_layer_w2"])
	_stand_at(-4.0)
	z.advance(DT)
	assert_signal_emitted_with_parameters(z, "layer_stopped", [&"mus_w6_layer_w2"])
	assert_almost_eq(z.get_glitch_alpha(), 0.3, 0.001, "Capa del fondo al 30 %")
	var rects: Array[Rect2] = z.get_glitch_rects()
	assert_gt(rects.size(), 0, "Franjas de glitch")
	var local: Rect2 = z.get_zone_rect()
	local.position -= z.global_position
	for r: Rect2 in rects:
		assert_true(local.grow(0.5).encloses(r), "Dentro de la zona")
	assert_lt(z.z_index, 0, "Detras de lo jugable")
	z.advance(0.6)
	assert_ne(z.get_glitch_rects()[0], rects[0], "Los glitches cambian con el tiempo")


func test_zone_is_only_aesthetic() -> void:
	var z := _zone(2, 4)
	var drain: float = DebugMode.get_drain_per_second()
	var world_scale: float = DebugMode.get_world_time_scale()
	_stand_at(4.0)
	z.advance(DT)
	assert_true(z.is_isak_inside())
	assert_eq(DebugMode.get_drain_per_second(), drain, "Mismo gasto del Debug")
	assert_eq(DebugMode.get_world_time_scale(), world_scale, "Mismo tiempo del mundo con el Debug")
	assert_false(z.has_method("receive_pulse"), "No es un objetivo del pulso")
	assert_eq(z.find_children("*", "CollisionObject2D").size(), 0, "Sin colision propia")


# --- Galeria ---

func test_photo_is_solid_and_lit_only_with_its_memory() -> void:
	var photo := PHOTO_SCENE.instantiate() as GalleryPhoto
	photo.memory = &"boss_w2_l1"
	photo.position = Vector2(0.0, 0.0)
	_world.add_child(photo)
	assert_eq(photo.get_memory_world(), 2)
	assert_false(photo.is_lit(), "Sin el recuerdo: apagada")
	assert_false(photo.is_solid(), "Sin colision")
	watch_signals(photo)
	GameState.obtain_memory(&"boss_w2_l1")
	assert_true(photo.is_lit(), "Se enciende al obtenerlo")
	assert_true(photo.is_solid(), "Solida")
	assert_eq(photo.get_frame_color(), _color(2), "Marco del color de su mundo")
	assert_signal_emitted_with_parameters(photo, "lit_changed", [true])
	assert_eq(photo.get_size(), Vector2(3.0 * T, 32.0), "3 x 1")


func test_lit_photo_holds_isak() -> void:
	GameState.obtain_memory(&"boss_w1_l1")
	var photo := PHOTO_SCENE.instantiate() as GalleryPhoto
	photo.memory = &"boss_w1_l1"
	photo.position = Vector2(20.0 * T, -3.0 * T)
	_world.add_child(photo)
	await wait_physics_frames(1)
	_isak.global_position = Vector2(21.5 * T, -3.0 * T - 40.0)
	_isak.velocity = Vector2.ZERO
	for i: int in 40:
		_sim.step()
	assert_almost_eq(_isak.global_position.y, -3.0 * T, 2.0, "De pie sobre la foto")


# --- Terminal del Protocolo ---

func test_protocol_terminal_fills_five_slots_then_warps() -> void:
	for w: int in range(1, 6):
		GameState.obtain_memory(StringName("boss_w%d_l1" % w))
	var term := TERMINAL_SCENE.instantiate() as ExitTerminal
	term.skin = ExitTerminal.SKIN_PROTOCOL
	term.level_id = "galeria_test"
	term.position = Vector2(3.0 * T, -2.0 * T)
	_world.add_child(term)
	term.set_process(false)
	watch_signals(term)
	assert_true(term.is_protocol())
	assert_true(term.activate(_isak), "El pulso la activa")
	var t: float = 0.0
	while term.get_state() != ExitTerminal.State.PROTOCOL and t < 5.0:
		term.advance(DT)
		t += DT
	assert_eq(term.get_state(), ExitTerminal.State.PROTOCOL, "Tras el giro, el Protocolo")
	assert_true(_isak.is_facing_back(), "Isak de espaldas")
	assert_eq(term.get_protocol_filled(), 0)
	var p: float = 0.0
	var filled_at: Array[float] = []
	while term.get_state() == ExitTerminal.State.PROTOCOL and p < 5.0:
		var before: int = term.get_protocol_filled()
		term.advance(DT)
		p += DT
		if term.get_protocol_filled() > before:
			filled_at.append(p)
	assert_eq(filled_at.size(), 5, "Cinco ranuras, una a una")
	assert_signal_emit_count(term, "protocol_slot_filled", 5)
	assert_signal_emitted_with_parameters(term, "protocol_ready", ["Protocolo de Desconexión: listo"])
	assert_almost_eq(p, 3.0, 0.05, "3 s de escena")
	assert_true(term.is_protocol_ready(), "Placa del sistema")
	assert_eq(term.get_state(), ExitTerminal.State.WARP, "Despues, el vortice de salida")


func test_other_skins_skip_the_protocol() -> void:
	var term := TERMINAL_SCENE.instantiate() as ExitTerminal
	term.position = Vector2(3.0 * T, -2.0 * T)
	_world.add_child(term)
	term.set_process(false)
	term.activate(_isak)
	var seen: bool = false
	for i: int in roundi(4.0 / DT):
		term.advance(DT)
		seen = seen or term.get_state() == ExitTerminal.State.PROTOCOL
	assert_false(seen, "La terminal de siempre no pasa por el Protocolo")


# --- Sala ---

func test_room_loads() -> void:
	var room: Node = (load(ROOM_SCENE) as PackedScene).instantiate()
	add_child_autofree(room)
	await wait_physics_frames(2)
	var worlds: Array = []
	for n: Node in get_tree().get_nodes_in_group(RemixZone.GROUP):
		worlds.append((n as RemixZone).world)
	worlds.sort()
	assert_eq(worlds, [1, 5], "Zonas de los Mundos 1 y 5")
	assert_eq(get_tree().get_nodes_in_group(GalleryPhoto.GROUP).size(), 5, "Cinco fotos")
	var protocol: int = 0
	for n: Node in get_tree().get_nodes_in_group(ExitTerminal.GROUP):
		if (n as ExitTerminal).is_protocol():
			protocol += 1
	assert_eq(protocol, 1, "La terminal del Protocolo")
