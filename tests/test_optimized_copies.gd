# Copias optimizadas del Mundo 6 (paso 3 de docs/propuesta-mundo-6.md §11; reglas de §3.3,
# efecto 2 de §3.1 y pruebas de §10.4): los cinco enemigos con optimized = true van x1,25
# (o esperan / 1,25), no suenan (AudioManager ignora sus senales y las de lo que lanzan),
# conservan su aviso visual de al menos 6 cuadros y destellan el filo del color de su mundo
# mientras avisan; las que persiguen o apuntan pierden el rastro con Isak dentro de una zona
# sin senal (se paran 1 s con un «?» y no lo vuelven a buscar hasta que sale). Sin
# optimized nada cambia. Parametros propios: pre_trigger_tiles (Feed), appear = front
# (Chat), pull_scale y no_blink (Tienda). La sala copias_test carga.
extends GutTest

const IsakSim = preload("res://tests/support/isak_sim.gd")
const BUBBLE_SCENE: PackedScene = preload("res://scenes/enemies/alert_bubble.tscn")
const VIDEO_SCENE: PackedScene = preload("res://scenes/enemies/autoplay_video.tscn")
const INFLUENCER_SCENE: PackedScene = preload("res://scenes/enemies/influencer_bot.tscn")
const GHOST_SCENE: PackedScene = preload("res://scenes/enemies/ghost.tscn")
const OFFER_SCENE: PackedScene = preload("res://scenes/enemies/offer_sign.tscn")
const SWITCH_SCENE: PackedScene = preload("res://scenes/levels/airplane_switch.tscn")
const ROOM_SCENE: String = "res://scenes/levels/copias_test.tscn"
const DT: float = 1.0 / 60.0
const EPS: float = 0.01
const T: float = 64.0

var _sim: IsakSim
var _isak: Isak
var _world: Node2D
var _in_view := Rect2(Vector2(-4000.0, -2000.0), Vector2(8000.0, 4000.0))


func before_each() -> void:
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	DebugMode.input_enabled = false
	DebugMode.reset()
	AudioManager.set_external_dir("")
	AudioManager.load_catalog(AudioManager.DATA_PATH)
	AudioManager.history.clear()
	_sim = IsakSim.new(DT)
	_world = _sim.build_flat_world()
	add_child_autofree(_world)
	_sim.take_manual_control()
	_isak = _sim.isak
	_isak.global_position = Vector2(-3000.0, 0.0)
	await wait_physics_frames(1)
	_sim.settle()


func after_each() -> void:
	DebugMode.reset()
	DebugMode.input_enabled = true
	GameState.sync_rate = GameState.SYNC_RATE_MAX
	AudioManager.set_external_dir(null)
	AudioManager.load_catalog(AudioManager.DATA_PATH)


# --- Utilidades ---

func _stand_at(col: float) -> void:
	_isak.global_position = Vector2((col + 0.5) * T, 0.0)
	_isak.velocity = Vector2.ZERO
	_sim.settle()


func _add(scene: PackedScene, col: float, optimized: bool) -> Node2D:
	var node := scene.instantiate() as Node2D
	node.position = Vector2((col + 0.5) * T, 0.0)
	_world.add_child(node)
	node.set_physics_process(false)
	node.set("target", _isak)
	if optimized:
		node.set("optimized", true)
		node.call("apply_optimized")
	return node


## Interruptor Modo Avion con la celda de abajo en `col`; abierto si `open`.
func _switch(col: float, open: bool = true) -> AirplaneSwitch:
	var sw := SWITCH_SCENE.instantiate() as AirplaneSwitch
	sw.position = Vector2(col * T, -T)
	sw.target = _isak
	_world.add_child(sw)
	sw.set_physics_process(false)
	if open:
		sw.activate()
	return sw


func _steps(node: Node, seconds: float, sw: AirplaneSwitch = null) -> void:
	for i: int in roundi(seconds / DT):
		if sw != null:
			sw.advance(DT)
		node.call("step", DT)


## Emite `signal_name` en `node`: verdadero si AudioManager reproduce `sound`.
func _sounds(node: Node, signal_name: StringName, args: Array, sound: StringName) -> bool:
	AudioManager.history.clear()
	node.callv("emit_signal", [signal_name] + args)
	return AudioManager.history.has(sound)


func _edge_color(world: int) -> Color:
	var hud: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hud.json"))
	return Color(String((hud as Dictionary)["debug_colors"][str(world)]))


# --- Comun ---

func test_without_optimized_nothing_changes() -> void:
	for scene: PackedScene in [BUBBLE_SCENE, VIDEO_SCENE, INFLUENCER_SCENE, GHOST_SCENE, OFFER_SCENE]:
		var node: Node2D = _add(scene, 4.0, false)
		await wait_physics_frames(1)
		assert_null(node.call("get_optimized_copy"), "%s: sin copia" % node.name)
		assert_false(OptimizedCopy.is_silenced(node), "%s: suena" % node.name)
		assert_null(node.get_node_or_null(OptimizedCopy.FX_NAME), "%s: sin filo" % node.name)
		assert_null(node.material, "%s: sin plata" % node.name)
		node.queue_free()
	var bubble := _add(BUBBLE_SCENE, 4.0, false) as AlertBubble
	assert_almost_eq(bubble.speed_px_s, 80.0, EPS, "Velocidad de su JSON")
	var ghost := _add(GHOST_SCENE, 8.0, false) as Ghost
	assert_eq(ghost.appear, Ghost.APPEAR_BEHIND, "Reaparece detras por defecto")
	var video := _add(VIDEO_SCENE, 12.0, false) as AutoplayVideo
	assert_eq(video.pre_trigger_tiles, 0, "Sin activacion anticipada")
	var offer := _add(OFFER_SCENE, 16.0, false) as OfferSign
	assert_almost_eq(offer.pull_scale, 1.0, EPS)
	assert_false(offer.no_blink)


func test_catalog_lists_the_five_copies_with_their_world_edge() -> void:
	var types: PackedStringArray = OptimizedCopy.type_ids()
	for id: String in ["alert_bubble", "autoplay_video", "influencer_bot", "ghost", "offer_sign"]:
		assert_true(types.has(id), "%s admite optimized" % id)
	assert_eq(types.size(), 5, "Solo los cinco de §3.3")
	for world: int in range(1, 6):
		assert_eq(OptimizedCopy.edge_color_for(world), _edge_color(world), "Filo = debug_colors del Mundo %d" % world)


func test_every_copy_is_silver_silent_with_its_edge_and_keeps_its_warning() -> void:
	var cases: Array = [[BUBBLE_SCENE, 1], [VIDEO_SCENE, 2], [INFLUENCER_SCENE, 3], [GHOST_SCENE, 4], [OFFER_SCENE, 5]]
	var col: float = 2.0
	for c: Array in cases:
		var node: Node2D = _add(c[0], col, true)
		col += 6.0
		var copy: OptimizedCopy = node.call("get_optimized_copy")
		assert_not_null(copy, "%s: copia" % node.name)
		assert_true(OptimizedCopy.is_optimized(node), "Marcada")
		assert_true(OptimizedCopy.is_silenced(node), "Sin sonido propio")
		assert_eq(copy.world, int(c[1]), "Mundo de origen")
		assert_eq(copy.edge_color, _edge_color(int(c[1])), "Filo del color de su mundo")
		assert_ne(copy.edge_color, Color("#ff4a2a"), "Nunca rojo")
		assert_not_null(node.get_node_or_null(OptimizedCopy.FX_NAME), "Dibuja su filo")
		assert_true(node.material is ShaderMaterial, "Plata")
		if "anticipation_frames" in node:
			assert_true(int(node.get("anticipation_frames")) >= 6, "Aviso de al menos 6 cuadros")
		node.call("apply_optimized")
		assert_eq(node.call("get_optimized_copy"), copy, "Se aplica una sola vez")


func test_level_param_applies_after_the_other_params() -> void:
	# GeneratedLevel aplica los params en orden de claves (optimized antes que
	# patrol_speed_px_s): la copia se aplica diferida, sobre la velocidad del nivel.
	var bubble := BUBBLE_SCENE.instantiate() as AlertBubble
	_world.add_child(bubble)
	bubble.set_physics_process(false)
	bubble.optimized = true
	bubble.speed_px_s = 100.0
	assert_null(bubble.get_optimized_copy(), "Aun no")
	await wait_frames(1)
	assert_not_null(bubble.get_optimized_copy(), "Aplicada tras los params")
	assert_almost_eq(bubble.speed_px_s, 160.0, EPS, "x1,6 de la velocidad del nivel (2026-11-04)")


# --- Copia de Notificacion (Burbuja) ---

func test_notification_copy_is_faster_silent_and_flashes_its_warning() -> void:
	var normal := _add(BUBBLE_SCENE, 2.0, false) as AlertBubble
	var copy := _add(BUBBLE_SCENE, 8.0, true) as AlertBubble
	assert_almost_eq(copy.speed_px_s, normal.speed_px_s * 1.6, EPS, "x1,6 (2026-11-04)")
	assert_false(_sounds(copy, &"stunned", [], &"sfx_pulse_hit_enemy"), "La copia no suena")
	assert_false(_sounds(copy, &"popped", [], &"sfx_enemy_popped"), "Ni al reventar")
	if AudioManager.has_stream(&"sfx_pulse_hit_enemy"):
		assert_true(_sounds(normal, &"stunned", [], &"sfx_pulse_hit_enemy"), "La de siempre si")
	copy.stun()
	assert_false(copy.get_optimized_copy().is_warning(), "Aturdida no avisa")
	_steps(copy, 3.0 - copy.get_anticipation_s() + DT)
	assert_eq(copy.get_state(), AlertBubble.STATE_ANTICIPATE, "Aviso visual de siempre")
	assert_true(copy.get_anticipation_s() >= 6.0 / 12.0 - EPS, "Al menos 6 cuadros")
	assert_true(copy.get_optimized_copy().is_warning(), "El filo destella en el aviso")


func test_notification_copy_does_not_track_so_the_zone_does_not_stop_it() -> void:
	var copy := _add(BUBBLE_SCENE, 6.0, true) as AlertBubble
	_stand_at(3.0)
	var sw := _switch(3.0)
	assert_true(sw.is_isak_inside(), "Isak en la zona")
	var x0: float = copy.global_position.x
	_steps(copy, 0.5, sw)
	assert_false(copy.get_optimized_copy().is_confused(), "Sin «?»: no buscaba")
	assert_ne(copy.global_position.x, x0, "Sigue patrullando")


# --- Copia de Chat (Fantasma) ---

func test_chat_copy_appears_in_front() -> void:
	_stand_at(5.0)
	_isak.facing = 1
	var normal := _add(GHOST_SCENE, 12.0, false) as Ghost
	var copy := _add(GHOST_SCENE, 12.0, true) as Ghost
	copy.appear = Ghost.APPEAR_FRONT
	assert_lt(normal.compute_appear_point().x, _isak.global_position.x, "El de siempre, detras")
	assert_gt(copy.compute_appear_point().x, _isak.global_position.x, "La copia, delante")
	assert_almost_eq(copy.speed_px_s, normal.speed_px_s * 1.5, EPS, "Patrulla x1,5 (2026-11-04)")
	assert_almost_eq(copy.charge_speed_px_s, normal.charge_speed_px_s * 1.5, EPS, "Embestida x1,5 (2026-11-04)")
	assert_false(_sounds(copy, &"appearing", [Vector2.ZERO], &"sfx_w4_ghost_appear"), "Sin sonido")


func test_chat_copy_loses_track_in_a_no_signal_zone() -> void:
	_stand_at(5.0)
	var copy := _add(GHOST_SCENE, 7.0, true) as Ghost
	var sw := _switch(5.0)
	assert_true(sw.is_isak_inside(), "Isak en la zona")
	var x0: float = copy.global_position.x
	_steps(copy, 0.5, sw)
	assert_true(copy.get_optimized_copy().is_confused(), "Se para con el «?»")
	assert_almost_eq(copy.global_position.x, x0, EPS, "Parado")
	assert_eq(copy.get_state(), Ghost.STATE_PATROL, "No lo detecta a 2 tiles")
	_steps(copy, 2.0, sw)
	assert_false(copy.get_optimized_copy().is_confused(), "1 s de «?»")
	assert_eq(copy.get_state(), Ghost.STATE_PATROL, "No lo vuelve a buscar dentro de la zona")
	assert_ne(copy.global_position.x, x0, "Vuelve a patrullar")
	# La zona se cierra: lo busca otra vez.
	_steps(copy, 6.0, sw)
	assert_false(sw.is_active(), "Zona cerrada")
	_stand_at(copy.global_position.x / T - 0.5 - 2.0)
	_steps(copy, 0.1, sw)
	assert_ne(copy.get_state(), Ghost.STATE_PATROL, "Fuera de la zona lo detecta")


func test_chat_copy_hidden_when_the_zone_opens_returns_visible() -> void:
	_stand_at(5.0)
	var copy := _add(GHOST_SCENE, 7.0, true) as Ghost
	var sw := _switch(5.0, false)
	var t: float = 0.0
	while copy.get_state() != Ghost.STATE_HIDDEN and t < 3.0:
		copy.step(DT)
		t += DT
	assert_eq(copy.get_state(), Ghost.STATE_HIDDEN, "Esfumado buscando a Isak")
	var vanish: Vector2 = copy.get_vanish_point()
	sw.activate()
	_steps(copy, DT, sw)
	assert_eq(copy.get_state(), Ghost.STATE_PATROL, "Pierde el rastro: vuelve a patrullar")
	assert_true(copy.is_visible_ghost(), "Visible")
	assert_almost_eq(copy.global_position.distance_to(vanish), 0.0, 1.0, "Donde se esfumo")


func test_chat_copy_finishes_an_announced_charge() -> void:
	_stand_at(5.0)
	var copy := _add(GHOST_SCENE, 7.0, true) as Ghost
	var sw := _switch(5.0, false)
	var t: float = 0.0
	while copy.get_state() != Ghost.STATE_WARN and t < 4.0:
		copy.step(DT)
		t += DT
	assert_eq(copy.get_state(), Ghost.STATE_WARN, "Reaparece con su aviso")
	assert_true(copy.get_optimized_copy().is_warning(), "El filo destella")
	sw.activate()
	_steps(copy, DT, sw)
	assert_ne(copy.get_state(), Ghost.STATE_PATROL, "Lo ya avisado sigue")


# --- Copia de Vitrina (Influencer) ---

func test_vitrine_copy_has_no_jokes_nor_hearts_and_waits_less() -> void:
	var normal := _add(INFLUENCER_SCENE, 2.0, false) as InfluencerBot
	var copy := _add(INFLUENCER_SCENE, 8.0, true) as InfluencerBot
	assert_eq(copy.speech, "", "Sin bocadillo")
	assert_false(copy.countdown_text.has("¡Sonríe!"), "Sin «¡Sonrie!»")
	assert_eq(copy.heart_drops, 0, "No pierde likes")
	assert_almost_eq(copy.cooldown_s, normal.cooldown_s / 1.5, EPS, "Espera / 1,5 (2026-11-04)")
	assert_false(_sounds(copy, &"flashed", [true], &"sfx_w3_flash"), "Sin sonido")


func test_vitrine_copy_does_not_charge_with_isak_in_a_no_signal_zone() -> void:
	var copy := _add(INFLUENCER_SCENE, 4.0, true) as InfluencerBot
	copy.reset_patrol()
	_stand_at(9.0)
	var sw := _switch(9.0)
	assert_true(copy.can_see_isak(), "Lo ve")
	_steps(copy, 0.5, sw)
	assert_false(copy.is_charging(), "Sin senal: no carga")
	assert_true(copy.get_optimized_copy().is_confused(), "«?»")
	_steps(copy, 6.0, sw)
	assert_false(sw.is_active(), "Zona cerrada")
	_steps(copy, DT, sw)
	assert_true(copy.is_charging(), "Fuera de la zona vuelve a cargar")
	assert_true(copy.get_optimized_copy().is_warning(), "Y el filo destella")


# --- Copia de Feed (video) ---

func test_feed_copy_starts_before_being_fully_in_view() -> void:
	var normal := _add(VIDEO_SCENE, 10.0, false) as AutoplayVideo
	var copy := _add(VIDEO_SCENE, 10.0, true) as AutoplayVideo
	copy.pre_trigger_tiles = 3
	# La vista termina justo donde empieza la tarjeta (su borde lejano, a 2 tiles).
	var card: Rect2 = copy.get_card_rect()
	var view := Rect2(Vector2(card.position.x - 2000.0, -2000.0), Vector2(2000.0, 4000.0))
	normal.view_rect_override = view
	copy.view_rect_override = view
	assert_false(normal.is_fully_in_view(), "El de siempre aun no")
	assert_true(copy.is_fully_in_view(), "La copia, 3 tiles antes")
	assert_almost_eq(copy.shot_speed_px_s, normal.shot_speed_px_s * 1.25, EPS, "Proyectiles x1,25")


func test_feed_copy_and_what_it_launches_are_silent() -> void:
	var copy := _add(VIDEO_SCENE, 10.0, true) as AutoplayVideo
	assert_true(OptimizedCopy.is_silenced(copy.get_banner()), "La ola no suena")
	assert_true(OptimizedCopy.is_silenced(copy.get_bell()), "El rayo no suena")
	assert_false(_sounds(copy, &"clip_started", [&"ray"], &"sfx_w2_autoplay_start"), "Sin sonido de clip")
	assert_false(_sounds(copy.get_bell(), &"state_changed", [&"idle", &"warn"], &"sfx_alarm_bell_warn"),
		"Ni el aviso del rayo")
	copy.clip = "count"
	copy.view_rect_override = _in_view
	copy.reset_patrol()
	var t: float = 0.0
	while copy.get_state() != AutoplayVideo.STATE_ATTACK and t < 3.0:
		copy.step(DT)
		t += DT
	assert_false(copy.get_shots().is_empty(), "Abanico")
	for shot: NotificationShot in copy.get_shots():
		assert_true(OptimizedCopy.is_silenced(shot), "Proyectiles sin sonido")


func test_feed_copy_ray_does_not_aim_without_signal() -> void:
	_stand_at(4.0)
	var copy := _add(VIDEO_SCENE, 10.0, true) as AutoplayVideo
	copy.clip = "ray"
	copy.facing = -1
	copy.view_rect_override = _in_view
	copy.reset_patrol()
	var sw := _switch(4.0)
	_steps(copy, DT, sw)
	assert_eq(copy.get_state(), AutoplayVideo.STATE_WARN, "Empieza su clip con la miniatura")
	assert_true(copy.get_optimized_copy().is_warning(), "El filo destella en la miniatura")
	var isak_col := Vector2((4.0 + 0.5) * T, -10.0)
	assert_false(copy.get_bell().get_wave_rect().has_point(isak_col), "No apunta a la columna de Isak")
	# Fuera de la zona, apunta otra vez.
	_steps(copy, 7.0, sw)
	assert_false(sw.is_active(), "Zona cerrada")
	copy.reset_patrol()
	_steps(copy, DT, sw)
	assert_true(copy.get_bell().get_wave_rect().has_point(isak_col), "Con senal, en su columna")


# --- Copia de Tienda (Oferta) ---

func test_shop_copy_pulls_harder_without_blink() -> void:
	var normal := _add(OFFER_SCENE, 10.0, false) as OfferSign
	var copy := _add(OFFER_SCENE, 10.0, true) as OfferSign
	copy.pull_scale = 1.5
	copy.no_blink = true
	var p := Vector2(8.0 * T, -40.0)
	assert_almost_eq(copy.get_pull_weight(p), normal.get_pull_weight(p) * 1.5, EPS, "Tira x1,5")
	assert_false(_sounds(copy, &"pull_changed", [true], &"sfx_w5_temptation_pull"), "Sin sonido")


func test_shop_copy_loses_track_in_a_no_signal_zone() -> void:
	_stand_at(8.0)
	var copy := _add(OFFER_SCENE, 10.0, true) as OfferSign
	var p: Vector2 = LevelLookup.isak_body_rect(_isak).get_center()
	_steps(copy, DT)
	assert_ne(copy.get_pull_weight(p), 0.0, "Tira de Isak")
	assert_true(copy.is_tempting_point(p), "Y le quitaria Sync")
	assert_true(copy.get_optimized_copy().is_warning(), "El filo destella mientras tira")
	var sw := _switch(8.0)
	_steps(copy, DT, sw)
	assert_almost_eq(copy.get_pull_weight(p), 0.0, EPS, "Sin senal no tira")
	assert_false(copy.is_tempting_point(p), "Ni quita Sync")
	assert_true(copy.get_optimized_copy().is_confused(), "«?»")


# --- Sala ---

func test_room_loads_with_the_five_copies() -> void:
	var room: Node = (load(ROOM_SCENE) as PackedScene).instantiate()
	add_child_autofree(room)
	await wait_physics_frames(3)
	var worlds: Array = []
	for node: Node in room.get_node("Enemies").get_children():
		assert_true(OptimizedCopy.is_optimized(node), "%s es copia" % node.name)
		var copy: OptimizedCopy = node.call("get_optimized_copy")
		if copy != null:
			worlds.append(copy.world)
	worlds.sort()
	assert_eq(worlds, [1, 2, 3, 4, 5], "Una copia de cada mundo")
	assert_eq(get_tree().get_nodes_in_group(AirplaneSwitch.GROUP).size(), 1, "Un interruptor")


# --- Copias mas duras y con movimientos propios (2026-11-04, ajustes del 6-1 tras la prueba del usuario) ---

func test_every_copy_has_more_health_than_its_original() -> void:
	var cases: Array = [BUBBLE_SCENE, VIDEO_SCENE, INFLUENCER_SCENE, GHOST_SCENE, OFFER_SCENE]
	var col: float = 2.0
	for scene: PackedScene in cases:
		var normal: Node2D = _add(scene, col, false)
		var copy: Node2D = _add(scene, col + 3.0, true)
		col += 7.0
		assert_gt(float(copy.call("get_health")), float(normal.call("get_health")), "%s: mas vida" % copy.name)
		assert_gte(float(copy.call("get_health")), 3.0, "%s: aguanta mas de 2 disparos" % copy.name)


func test_notification_copy_takes_four_shots() -> void:
	var copy := _add(BUBBLE_SCENE, 6.0, true) as AlertBubble
	assert_almost_eq(copy.get_health(), 4.0, EPS, "Vida 4")
	for i: int in 3:
		copy.take_damage(1.0)
	assert_ne(copy.get_state(), AlertBubble.STATE_POPPED, "Tres disparos no bastan")
	copy.take_damage(1.0)
	assert_eq(copy.get_state(), AlertBubble.STATE_POPPED, "Al cuarto revienta")


func test_notification_copy_bursts_after_a_visible_warning() -> void:
	var normal := _add(BUBBLE_SCENE, 2.0, false) as AlertBubble
	var copy := _add(BUBBLE_SCENE, 12.0, true) as AlertBubble
	copy.patrol_range_px = 512.0
	assert_false(normal.is_bursting() or normal.is_burst_warning(), "La Burbuja de siempre no acelera")
	var warned: bool = false
	var warn_s: float = 0.0
	var max_speed: float = 0.0
	var x: float = copy.global_position.x
	var inside: bool = true
	for i: int in roundi(copy.copy_burst_every_s * 2.0 / DT):
		copy.step(DT)
		if copy.is_burst_warning():
			warned = true
			warn_s += DT
			assert_true(copy.get_optimized_copy().is_warning(), "El filo destella en el aviso del aceleron")
		if copy.is_bursting():
			assert_true(warned, "El aceleron siempre va tras su aviso")
			max_speed = maxf(max_speed, absf(copy.global_position.x - x) / DT)
		x = copy.global_position.x
		inside = inside and absf(copy.global_position.x - (12.5 * T)) <= copy.patrol_range_px * 0.5 + 4.0
	assert_true(warned, "Avisa")
	assert_gte(warn_s, 6.0 / 12.0 - DT, "Aviso de al menos 6 cuadros")
	assert_gt(max_speed, copy.speed_px_s * 1.5, "Acelera (x%.1f)" % copy.copy_burst_scale)
	assert_true(inside, "Sin salir de su patrulla")


func test_feed_copy_drops_three_rays_at_once() -> void:
	var normal := _add(VIDEO_SCENE, 2.0, false) as AutoplayVideo
	normal.clip = "ray"
	var copy := _add(VIDEO_SCENE, 14.0, true) as AutoplayVideo
	copy.clip = "ray"
	assert_eq(normal.get_ray_bells().size(), 1, "El video de siempre: un rayo")
	var bells: Array[AlarmBell] = copy.get_ray_bells()
	assert_eq(bells.size(), 3, "La copia: tres rayos a la vez")
	_stand_at(20.0)
	copy.view_rect_override = _in_view
	copy.reset_patrol()
	_steps(copy, DT)
	_steps(copy, DT)
	assert_eq(copy.get_state(), AutoplayVideo.STATE_WARN, "Empieza el clip")
	var cols: Array = []
	for bell: AlarmBell in bells:
		assert_true(bell.is_warning(), "Todos avisan a la vez")
		cols.append(int(floor(bell.get_wave_rect().get_center().x / T)))
		assert_true(OptimizedCopy.is_silenced(bell), "Sin sonido")
	cols.sort()
	assert_eq(cols, [18, 20, 22], "La columna de Isak y dos a 2 columnas")


## Bug (2026-11-12, Kernel del Mundo 2): los rayos de mas de una Copia de Feed de ola o de cuenta (ray_count 3,
## nunca colocados por un rayo) nacian avisando (modo disparo puesto tras add_child) y dibujaban para siempre su
## linea roja discontinua bajo la tarjeta («4 lineas rojas» del 2-1k, 2-2k y 2-3k). Ahora nacen en reposo.
func test_feed_copy_extra_rays_start_at_rest() -> void:
	for clip: String in ["wave", "count"]:
		var copy := _add(VIDEO_SCENE, 14.0, true) as AutoplayVideo
		copy.clip = clip
		var bells: Array[AlarmBell] = copy.get_ray_bells()
		assert_eq(bells.size(), 3, "La copia de %s: tres rayos" % clip)
		_steps(copy, 0.5)
		for bell: AlarmBell in bells:
			assert_false(bell.is_combat_active(), "Rayo %s de la copia de %s en reposo sin clip" % [bell.name, clip])
		copy.queue_free()


func test_vitrine_copy_flashes_twice_before_cooling_down() -> void:
	var copy := _add(INFLUENCER_SCENE, 6.0, true) as InfluencerBot
	copy.facing = -1
	copy.reset_patrol()
	_stand_at(3.0)
	var flashes: Array[int] = [0]
	copy.flashed.connect(func(_b: bool) -> void: flashes[0] += 1)
	var charges: Array[int] = [0]
	copy.charge_started.connect(func() -> void: charges[0] += 1)
	for i: int in roundi((copy.get_warn_s() * 2.0 + 0.3) / DT):
		copy.step(DT)
	assert_eq(flashes[0], 2, "Dos flashes seguidos")
	assert_eq(charges[0], 2, "Cada uno con su aviso completo")
	# Desde el 2026-11-04 (pedido del usuario) lo ha visto: despues, la mira (tests/test_vitrine_copy_aim.gd).
	assert_eq(copy.get_state(), InfluencerBot.STATE_AIM, "Despues, la mira sobre Isak")



## Bug (2026-11-04): la Copia de Notificacion llevaba un recuadro alrededor (el filo era un rectangulo de su caja).
## Ahora el filo de las copias con dibujo es el contorno de la silueta (sombreador) y el del Fantasma, su forma; solo
## los cuerpos rectangulares (tarjeta del video, cartel de la oferta) lo llevan rectangular.
func test_notification_copy_edge_follows_the_bubble_not_a_box() -> void:
	var copy := _add(BUBBLE_SCENE, 6.0, true) as AlertBubble
	var opt: OptimizedCopy = copy.get_optimized_copy()
	assert_eq(opt.edge_mode, OptimizedCopy.EDGE_OUTLINE, "Contorno de la silueta")
	assert_false(opt.draws_box(), "Sin recuadro")
	var mat: ShaderMaterial = opt.get_material()
	assert_eq(mat.get_shader_parameter("edge_color"), _edge_color(1), "Filo cian del Mundo 1 en el sombreador")
	assert_true(mat.shader.code.contains("edge_texels"), "El sombreador dibuja el contorno")
	var sprite := copy.get_node(^"AnimatedSprite2D") as CanvasItem
	assert_eq(sprite.material, mat, "El sprite de la Burbuja lleva el contorno")
	opt._sync_material()
	assert_almost_eq(float(mat.get_shader_parameter("edge_texels")), opt.edge_px, EPS, "Filo fino")
	copy.stun()
	_steps(copy, 3.0 - copy.get_anticipation_s() + DT)
	assert_true(opt.is_warning(), "Avisa")
	var widest: float = 0.0
	for i: int in 12:
		_steps(copy, DT)
		opt._sync_material()
		widest = maxf(widest, float(mat.get_shader_parameter("edge_texels")))
	assert_almost_eq(widest, opt.edge_px + opt.flash_px, EPS, "El destello ensancha el contorno")


func test_copy_edges_by_shape() -> void:
	var modes: Dictionary = {}
	var col: float = 2.0
	for scene: PackedScene in [BUBBLE_SCENE, VIDEO_SCENE, INFLUENCER_SCENE, GHOST_SCENE, OFFER_SCENE]:
		var node: Node2D = _add(scene, col, true)
		col += 6.0
		modes[String((node.call("get_optimized_copy") as OptimizedCopy).type_id)] = \
			(node.call("get_optimized_copy") as OptimizedCopy).edge_mode
		if (node.call("get_optimized_copy") as OptimizedCopy).edge_mode == OptimizedCopy.EDGE_SHAPE:
			assert_true(node.has_method("draw_copy_edge"), "%s dibuja su forma" % node.name)
	assert_eq(modes, {"alert_bubble": "outline", "autoplay_video": "rect", "influencer_bot": "outline",
		"ghost": "shape", "offer_sign": "rect"})


# --- Kernel M1 (2026-11-05): la Copia de Notificación caza (hunt_tiles) ---

func test_hunting_copy_bursts_as_soon_as_isak_is_ahead() -> void:
	var copy := _add(BUBBLE_SCENE, 6.0, true) as AlertBubble
	copy.hunt_tiles = 6.0
	var dir: float = copy.get_direction()
	_stand_at(6.0 + 4.0 * dir)
	var hunts: Array[int] = [0]
	copy.hunt_started.connect(func() -> void: hunts[0] += 1)
	copy.step(1.0 / 60.0)
	assert_eq(hunts[0], 1, "Con Isak delante arranca el aceleron enseguida")
	assert_true(copy.is_burst_warning(), "Primero el aviso del filo")
	assert_eq(copy.get_direction(), dir, "Sin girarse")


func test_hunting_copy_ignores_isak_behind_and_cache_copies_never_hunt() -> void:
	var copy := _add(BUBBLE_SCENE, 6.0, true) as AlertBubble
	copy.hunt_tiles = 6.0
	_stand_at(6.0 - 4.0 * copy.get_direction())
	var hunts: Array[int] = [0]
	copy.hunt_started.connect(func() -> void: hunts[0] += 1)
	copy.step(1.0 / 60.0)
	assert_eq(hunts[0], 0, "Detras: no caza")
	var cache := _add(BUBBLE_SCENE, 12.0, true) as AlertBubble
	assert_eq(cache.hunt_tiles, 0.0, "Caché / Mundo 6: sin caza")
