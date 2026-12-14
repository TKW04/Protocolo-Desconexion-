## Grabadora REC (rec_recorder): lente que flota quieta y GRABA el recorrido de Isak cuando lo ve, y
## despues lo REPRODUCE con una Repeticion (silueta roja translucida) mas rapida que dana al tocarle
## (Kernel M2, 2026-11-12; comportamiento y valores en data/enemies/rec_recorder.json).
## Estados: idle (flota y busca a Isak) -> record (record_s guardando el centro de Isak cada cuadro;
## se completa aunque Isak salga de la vista) -> play (play_delay_s con el «▶» y la Repeticion recorre
## lo grabado a play_speed, loops vueltas con loop_gap_s entre ellas) -> cooldown -> idle. stunned
## (pulso: cancela la grabacion y borra la Repeticion) y defeated (laser: vida health). Tiempo del
## mundo. Origen: pies de su celda E. Arte provisional por codigo (_draw).
class_name RecRecorder
extends Node2D

signal state_changed(previous: StringName, current: StringName)
signal record_started
signal play_started
signal hit_player(amount: float)
signal stunned
signal damaged(amount: float, health_left: float)
signal defeated
signal deflected

const STATE_IDLE: StringName = &"idle"
const STATE_RECORD: StringName = &"record"
const STATE_PLAY: StringName = &"play"
const STATE_COOLDOWN: StringName = &"cooldown"
const STATE_STUNNED: StringName = &"stunned"
const STATE_DEFEATED: StringName = &"defeated"

const DEFAULT_DATA_PATH: String = "res://data/enemies/rec_recorder.json"
const GROUP: StringName = &"enemy"
const TYPE_GROUP: StringName = &"rec_recorder"
const LAYER_WORLD: int = 1
const LAYER_ENEMY: int = 4
const TILE: float = 64.0

# Colores de assets/palettes/mundo2.gpl.
const COLOR_NIGHT := Color("#0d0b24")
const COLOR_CARD := Color("#221e46")
const COLOR_RIM := Color("#a9a6f2")
const COLOR_ALERT := Color("#ff4a2a")
const COLOR_WHITE := Color("#f2f2fa")

@export var data_path: String = DEFAULT_DATA_PATH

var center_y_px: float = 40.0
var body_size: Vector2 = Vector2(56.0, 44.0)
var lens_offset: Vector2 = Vector2.ZERO
var bob_px: float = 3.0
var bob_s: float = 1.8
var sight_tiles: float = 6.0
var record_s: float = 1.5
var play_delay_s: float = 0.4
var play_speed: float = 1.6
var loops: int = 2
var loop_gap_s: float = 0.3
var ghost_size_px: Vector2 = Vector2(40.0, 72.0)
## Cuerpo que cuenta para la Repeticion: la caja de Isak sin [x a cada lado, y por arriba].
var hurt_inset: Vector2 = Vector2(6.0, 8.0)
var contact_damage: float = 10.0
var cooldown_s: float = 2.0
var stun_s: float = 2.5
var deflect_s: float = 0.25
var anim_fps: float = 12.0
var z_index_ghost: int = 40
var damage_flash_s: float = 0.3
var start_delay_s: float = 0.0
var drops: Dictionary = {}
var max_health: float = 3.0:
	set(value):
		max_health = maxf(value, 1.0)
		if _health != null and _health.health >= _health.max_health:
			_health.reset(max_health)
## Alias del esquema: params.health.
var health: float:
	get:
		return max_health
	set(value):
		max_health = value

## Isak al que graba (si es null se busca en el nivel).
var target: Isak

var _state: StringName = &""
var _state_t: float = 0.0
var _time: float = 0.0
## Tiempo del mundo desde el ultimo reinicio (para start_delay_s, que el nivel fija tras _ready).
var _alive_t: float = 0.0
var _stun_left: float = 0.0
var _deflect_left: float = 0.0
var _flash_left: float = 0.0
var _fade_left: float = 0.0
var _fade_rect: Rect2 = Rect2()
var _spawn: Vector2 = Vector2.ZERO
var _ready_ok: bool = false
var _health: EnemyHealth
var _body: StaticBody2D
var _ghost_layer: Node2D
## Recorrido grabado: centro de Isak y su instante (tiempo del mundo desde el inicio de la grabacion).
var _points: PackedVector2Array = PackedVector2Array()
var _times: PackedFloat32Array = PackedFloat32Array()
## Reproduccion: vuelta actual (0..loops-1) y tiempo de la vuelta (incluye la espera inicial).
var _loop_index: int = 0
var _loop_t: float = 0.0
var _plays: int = 0
var _hits: int = 0


func _ready() -> void:
	if not _load_data():
		set_physics_process(false)
		return
	add_to_group(GROUP)
	add_to_group(TYPE_GROUP)
	_health = EnemyHealth.new(max_health)
	_body = StaticBody2D.new()
	_body.name = "Body"
	_body.collision_layer = LAYER_ENEMY
	_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = body_size
	shape.shape = rect
	shape.position = Vector2(0.0, -center_y_px)
	_body.add_child(shape)
	add_child(_body)
	_ghost_layer = _GhostLayer.new()
	_ghost_layer.name = "GhostLayer"
	(_ghost_layer as _GhostLayer).recorder = self
	_ghost_layer.top_level = true
	_ghost_layer.z_as_relative = false
	_ghost_layer.z_index = z_index_ghost
	add_child(_ghost_layer)
	_spawn = position
	EventBus.pulse_fired.connect(_on_pulse_fired)
	_ready_ok = true
	reset_patrol()


func _physics_process(delta: float) -> void:
	step(delta)


## Un paso con `delta` real (se escala aqui). Publico para las pruebas.
func step(delta: float) -> void:
	if not _ready_ok:
		return
	var dt: float = WorldTime.scaled_delta(delta)
	_time += dt
	_alive_t += dt
	_state_t += dt
	_deflect_left = maxf(_deflect_left - dt, 0.0)
	_flash_left = maxf(_flash_left - dt, 0.0)
	_fade_left = maxf(_fade_left - dt, 0.0)
	match _state:
		STATE_IDLE:
			if _alive_t >= start_delay_s and can_see_isak():
				_start_record()
		STATE_RECORD:
			_record_point()
			if _state_t >= record_s:
				_start_play()
		STATE_PLAY:
			_play(dt)
		STATE_COOLDOWN:
			if _state_t >= cooldown_s:
				_clear_recording()
				_change_state(STATE_IDLE)
		STATE_STUNNED:
			_stun_left -= dt
			if _stun_left <= 0.0:
				_stun_left = 0.0
				_change_state(STATE_COOLDOWN)
	_update_position()
	queue_redraw()


# --- Consultas ---

func get_state() -> StringName:
	return _state


func is_recording() -> bool:
	return _state == STATE_RECORD


func is_playing() -> bool:
	return _state == STATE_PLAY


func is_stunned() -> bool:
	return _state == STATE_STUNNED


func is_defeated() -> bool:
	return _state == STATE_DEFEATED


## El cuerpo no dana al contacto: solo la Repeticion.
func is_dangerous() -> bool:
	return false


func is_combat_active() -> bool:
	return _state == STATE_RECORD or _state == STATE_PLAY


func is_help_available() -> bool:
	return _state != STATE_DEFEATED


func is_laser_vulnerable() -> bool:
	return _state != STATE_DEFEATED


func get_health() -> float:
	return _health.health if _health != null else 0.0


func get_center() -> Vector2:
	return global_position + Vector2(0.0, -center_y_px)


## Lente: origen de la vista.
func get_lens_point() -> Vector2:
	return get_center() + lens_offset


func get_body_rect() -> Rect2:
	return Rect2(get_center() - body_size * 0.5, body_size)


func get_record_points() -> PackedVector2Array:
	return _points


## Reproducciones empezadas (cada vuelta cuenta).
func get_play_count() -> int:
	return _plays


func get_hit_count() -> int:
	return _hits


## Segundos hasta que la Repeticion empieza a moverse en la vuelta actual (0 si ya se mueve o no reproduce).
func get_play_left() -> float:
	if _state != STATE_PLAY:
		return 0.0
	return maxf(_loop_wait() - _loop_t, 0.0)


## La Repeticion se esta moviendo (no en la espera inicial ni entre vueltas).
func is_ghost_active() -> bool:
	return _state == STATE_PLAY and _loop_t >= _loop_wait() and not _points.is_empty()


## Caja global de la Repeticion; Rect2() si no hay Repeticion en marcha.
func get_ghost_rect() -> Rect2:
	if not is_ghost_active():
		return Rect2()
	return Rect2(_ghost_center() - ghost_size_px * 0.5, ghost_size_px)


## Velocidad de la Repeticion en px/s del mundo (Vector2.ZERO si no se mueve).
func get_ghost_velocity() -> Vector2:
	if not is_ghost_active():
		return Vector2.ZERO
	var t: float = _rec_time()
	var i: int = _segment_index(t)
	if i < 0:
		return Vector2.ZERO
	var span: float = _times[i + 1] - _times[i]
	if span <= 0.0:
		return Vector2.ZERO
	return (_points[i + 1] - _points[i]) / span * play_speed


## Primer punto grabado (donde sale el «▶»), o la lente si no hay.
func get_play_start() -> Vector2:
	return _points[0] if not _points.is_empty() else get_lens_point()


## Rectangulo de la Repeticion que se disuelve tras dar (Rect2() si no).
func get_fade_rect() -> Rect2:
	return _fade_rect if _fade_left > 0.0 else Rect2()


func get_fade_left() -> float:
	return _fade_left


## Ve a Isak: su centro a <= sight_tiles de la lente y la linea lente-Isak no cruza terreno (no mientras
## entra o sale por un vortice ni oculto).
func can_see_isak() -> bool:
	var isak: Isak = _find_player()
	if isak == null or isak.is_dead() or isak.is_warping() or not is_inside_tree() or GameState.is_player_hidden():
		return false
	var lens: Vector2 = get_lens_point()
	var c: Vector2 = _isak_center(isak)
	if lens.distance_to(c) > sight_tiles * TILE:
		return false
	return _terrain_hit(lens, c).is_empty()


## Parte de Isak que cuenta para la Repeticion (su caja sin hurt_inset).
func get_hurt_rect(isak: Isak) -> Rect2:
	var r: Rect2 = LevelLookup.isak_body_rect(isak)
	return Rect2(r.position + Vector2(hurt_inset.x, hurt_inset.y),
		Vector2(maxf(r.size.x - hurt_inset.x * 2.0, 2.0), maxf(r.size.y - hurt_inset.y, 2.0)))


# --- Acciones ---

func on_laser_hit(damage: float, _source: Node) -> void:
	if not _ready_ok or _state == STATE_DEFEATED:
		return
	if not is_laser_vulnerable():
		_deflect_left = deflect_s
		deflected.emit()
		return
	take_damage(damage)


func take_damage(amount: float) -> bool:
	if not _ready_ok or _state == STATE_DEFEATED or amount <= 0.0:
		return false
	var dies: bool = _health.take_damage(amount)
	_flash_left = damage_flash_s
	damaged.emit(amount, _health.health)
	if dies:
		_defeat()
	return true


## Aturde stun_s x `duration_scale`: cancela la grabacion y borra la Repeticion.
func stun(duration_scale: float = 1.0) -> void:
	if not _ready_ok or _state == STATE_DEFEATED:
		return
	_stun_left = stun_s * maxf(duration_scale, 0.0)
	_clear_recording()
	_change_state(STATE_STUNNED)
	stunned.emit()


func receive_pulse(area: Area2D) -> bool:
	if _state == STATE_DEFEATED or not PulseReceiver.pulse_reaches(area, get_body_rect()):
		return false
	stun(GameState.get_pulse_stun_multiplier())
	if GameState.claim_pulse_return(self) > 0.0:
		UpgradeFx.spawn(get_parent(), UpgradeFx.ENERGY_RETURN, get_center())
	return true


## Estado inicial (reaparicion de Isak). Derrotada sigue derrotada.
func reset_patrol() -> void:
	if not _ready_ok:
		return
	position = _spawn
	_stun_left = 0.0
	_flash_left = 0.0
	_fade_left = 0.0
	_alive_t = 0.0
	_clear_recording()
	_health.reset(max_health)
	if _state != STATE_DEFEATED:
		_change_state(STATE_IDLE)
	queue_redraw()


# --- Interno ---

func _change_state(next: StringName) -> void:
	var previous: StringName = _state
	_state = next
	_state_t = 0.0
	if previous != next:
		state_changed.emit(previous, next)


func _update_position() -> void:
	var bob: float = 0.0
	if _state != STATE_DEFEATED and bob_s > 0.0:
		bob = sin(_time * TAU / bob_s) * bob_px
	position = _spawn + Vector2(0.0, bob)


func _clear_recording() -> void:
	_points = PackedVector2Array()
	_times = PackedFloat32Array()
	_loop_index = 0
	_loop_t = 0.0


func _start_record() -> void:
	_clear_recording()
	_change_state(STATE_RECORD)
	_record_point()
	record_started.emit()


## Guarda el centro de Isak ahora (el ultimo punto si no hay Isak).
func _record_point() -> void:
	var isak: Isak = _find_player()
	var p: Vector2
	if isak != null and not isak.is_dead():
		p = _isak_center(isak)
	elif not _points.is_empty():
		p = _points[_points.size() - 1]
	else:
		return
	_points.append(p)
	_times.append(_state_t)


func _start_play() -> void:
	_loop_index = 0
	_loop_t = 0.0
	if _points.is_empty():
		_change_state(STATE_COOLDOWN)
		return
	_change_state(STATE_PLAY)


## Espera antes de que la Repeticion se mueva en la vuelta actual.
func _loop_wait() -> float:
	return play_delay_s if _loop_index == 0 else loop_gap_s


## Duracion grabada (tiempo original).
func _rec_duration() -> float:
	return float(_times[_times.size() - 1]) if not _times.is_empty() else 0.0


## Instante original que toca ahora en la Repeticion.
func _rec_time() -> float:
	return maxf(_loop_t - _loop_wait(), 0.0) * play_speed


## Indice i del tramo [i, i+1] que contiene `t` (-1 si hay menos de dos puntos).
func _segment_index(t: float) -> int:
	var n: int = _times.size()
	if n < 2:
		return -1
	var i: int = clampi(_times.bsearch(t, true) - 1, 0, n - 2)
	return i


func _ghost_center() -> Vector2:
	var t: float = _rec_time()
	var i: int = _segment_index(t)
	if i < 0:
		return _points[0]
	var span: float = _times[i + 1] - _times[i]
	var k: float = clampf((t - _times[i]) / span, 0.0, 1.0) if span > 0.0 else 1.0
	return _points[i].lerp(_points[i + 1], k)


func _play(dt: float) -> void:
	var was_waiting: bool = _loop_t <= 0.0 or _loop_t < _loop_wait()
	_loop_t += dt
	if was_waiting and _loop_t >= _loop_wait():
		_plays += 1
		play_started.emit()
	if _loop_t < _loop_wait():
		return
	if _check_ghost_hit():
		return
	if _rec_time() >= _rec_duration():
		_loop_index += 1
		_loop_t = 0.0
		if _loop_index >= loops:
			_change_state(STATE_COOLDOWN)


## La Repeticion corta el cuerpo de Isak: golpe, se disuelve y enfriamiento. Verdadero si dio.
func _check_ghost_hit() -> bool:
	var isak: Isak = _find_player()
	if isak == null or isak.is_dead():
		return false
	var ghost: Rect2 = get_ghost_rect()
	if not ghost.intersects(get_hurt_rect(isak)):
		return false
	var push: float = signf(isak.global_position.x - ghost.get_center().x)
	if not isak.take_hit(push if push != 0.0 else 1.0):
		return false
	GameState.apply_enemy_damage(contact_damage)
	_hits += 1
	hit_player.emit(contact_damage)
	_fade_rect = ghost
	_fade_left = damage_flash_s
	_change_state(STATE_COOLDOWN)
	return true


func _defeat() -> void:
	_stun_left = 0.0
	_clear_recording()
	_change_state(STATE_DEFEATED)
	_body.collision_layer = 0
	defeated.emit()
	EventBus.enemy_defeated.emit(self)
	RechargePickup.spawn_drops(get_parent() if get_parent() != null else self, get_center(), drops)


## Primer choque con el terreno de `from` a `to` ({} si nada).
func _terrain_hit(from: Vector2, to: Vector2) -> Dictionary:
	var params := PhysicsRayQueryParameters2D.create(from, to, LAYER_WORLD)
	return get_world_2d().direct_space_state.intersect_ray(params)


func _isak_center(isak: Isak) -> Vector2:
	if isak == null:
		return get_lens_point()
	return LevelLookup.isak_body_rect(isak).get_center()


func _find_player() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = LevelLookup.find_isak(self)
	return target


func _on_pulse_fired(area: Area2D) -> void:
	receive_pulse(area)


## Parpadeo (encendido / apagado) a anim_fps / 6 ciclos por segundo.
func _blink_on(t: float) -> bool:
	return int(floor(t * anim_fps / 3.0)) % 2 == 0


# --- Dibujo (arte provisional por codigo) ---

func _draw() -> void:
	if _state == STATE_DEFEATED and _state_t > 0.5:
		return
	var center := Vector2(0.0, -center_y_px)
	var alpha: float = 1.0
	if _flash_left > 0.0 and int(floor(_flash_left * 25.0)) % 2 == 0:
		alpha = 0.45
	var r := Rect2(center - body_size * 0.5, body_size)
	# Carcasa (tarjeta) con aro.
	draw_rect(r.grow(2.0), Color(COLOR_NIGHT, alpha))
	draw_rect(r, Color(COLOR_CARD, alpha))
	draw_rect(r, Color(COLOR_RIM, alpha), false, 2.0)
	# Lente redonda.
	var lens: Vector2 = center + lens_offset
	var lr: float = minf(body_size.x, body_size.y) * 0.34
	draw_circle(lens, lr + 3.0, Color(COLOR_RIM, alpha))
	draw_circle(lens, lr, Color(COLOR_NIGHT, alpha))
	var eye_col: Color = COLOR_ALERT
	if _state == STATE_STUNNED:
		eye_col = Color(COLOR_RIM, 0.5).darkened(0.4)
	elif _state == STATE_DEFEATED:
		eye_col = Color(COLOR_RIM, 0.3)
	draw_circle(lens, lr * 0.45, Color(eye_col, alpha))
	draw_circle(lens + Vector2(-lr * 0.25, -lr * 0.25), lr * 0.15, Color(COLOR_WHITE, alpha * 0.7))
	# Punto REC (parpadea al grabar) y texto «REC».
	var dot := Vector2(r.position.x + 7.0, r.position.y + 7.0)
	var rec_on: bool = _state != STATE_RECORD or _blink_on(_state_t)
	if _state != STATE_STUNNED and _state != STATE_DEFEATED and rec_on:
		draw_circle(dot, 3.5, Color(COLOR_ALERT, alpha))
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(r.end.x - 26.0, r.position.y + 11.0), "REC", HORIZONTAL_ALIGNMENT_LEFT,
			-1.0, 9, Color(COLOR_WHITE, alpha))
	# Aturdida: rayitas grises; derrotada: chispas.
	if _state == STATE_STUNNED:
		var a: float = _time * TAU
		for k: int in 3:
			var p: Vector2 = center + Vector2(0.0, -body_size.y * 0.7) + Vector2(cos(a + k * TAU / 3.0), sin(a + k * TAU / 3.0) * 0.4) * 14.0
			draw_circle(p, 2.5, COLOR_RIM)
	elif _state == STATE_DEFEATED:
		var f: float = clampf(_state_t / 0.5, 0.0, 1.0)
		for k: int in 6:
			var ang: float = k * TAU / 6.0 + 0.4
			var p0: Vector2 = center + Vector2(cos(ang), sin(ang)) * (body_size.x * 0.3 + f * 30.0)
			draw_line(p0, p0 + Vector2(cos(ang), sin(ang)) * 6.0, Color(COLOR_ALERT if k % 2 == 0 else COLOR_WHITE, 1.0 - f), 2.0)


func _load_data() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not parsed is Dictionary:
		push_error("RecRecorder: no se pudo leer '%s'." % data_path)
		return false
	var d: Dictionary = parsed
	center_y_px = float(d.get("center_y_px", center_y_px))
	var bs: Array = d.get("body_size", [body_size.x, body_size.y])
	body_size = Vector2(float(bs[0]), float(bs[1]))
	var lo: Array = d.get("lens_offset", [0.0, 0.0])
	lens_offset = Vector2(float(lo[0]), float(lo[1]))
	bob_px = float(d.get("bob_px", bob_px))
	bob_s = float(d.get("bob_s", bob_s))
	sight_tiles = float(d["sight_tiles"])
	record_s = float(d["record_s"])
	play_delay_s = float(d["play_delay_s"])
	play_speed = float(d["play_speed"])
	loops = int(d["loops"])
	loop_gap_s = float(d["loop_gap_s"])
	var gs: Array = d.get("ghost_size_px", [ghost_size_px.x, ghost_size_px.y])
	ghost_size_px = Vector2(float(gs[0]), float(gs[1]))
	var hi: Array = d.get("hurt_inset_px", [hurt_inset.x, hurt_inset.y])
	hurt_inset = Vector2(float(hi[0]), float(hi[1]))
	contact_damage = float(d["contact_damage"])
	cooldown_s = float(d["cooldown_s"])
	stun_s = float(d["stun_s"])
	max_health = float(d["health"])
	deflect_s = float(d.get("deflect_s", deflect_s))
	anim_fps = float(d.get("anim_fps", anim_fps))
	z_index_ghost = int(d.get("z_index_ghost", z_index_ghost))
	damage_flash_s = float(d.get("damage_flash_s", damage_flash_s))
	start_delay_s = float(d.get("start_delay_s", start_delay_s))
	drops = EnemyHealth.parse_drops(d.get("drops", {}))
	return true


## Capa por encima del nivel: marco «REC ●» alrededor de Isak y estela de puntos rojos al grabar, el «▶»
## en el inicio durante las esperas y la Repeticion (silueta roja translucida) al reproducir.
class _GhostLayer:
	extends Node2D
	var recorder: RecRecorder

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if recorder == null or not is_instance_valid(recorder):
			return
		var red := RecRecorder.COLOR_ALERT
		var white := RecRecorder.COLOR_WHITE
		var night := RecRecorder.COLOR_NIGHT
		var pts: PackedVector2Array = recorder.get_record_points()
		var state: StringName = recorder.get_state()
		if state == RecRecorder.STATE_RECORD:
			# Estela de puntos rojos.
			for i: int in range(0, pts.size(), 4):
				draw_circle(pts[i], 3.0, Color(red, 0.75))
			# Marco «REC ●» parpadeando alrededor de Isak.
			var isak: Isak = recorder.target
			if isak != null and is_instance_valid(isak) and recorder._blink_on(recorder._state_t):
				var body: Rect2 = LevelLookup.isak_body_rect(isak).grow(8.0)
				draw_rect(body, red, false, 2.0)
				var font: Font = ThemeDB.fallback_font
				if font != null:
					draw_string(font, body.position + Vector2(2.0, -4.0), "REC ●", HORIZONTAL_ALIGNMENT_LEFT,
						-1.0, 12, red)
		elif state == RecRecorder.STATE_PLAY:
			if recorder.is_ghost_active():
				var g: Rect2 = recorder.get_ghost_rect()
				draw_rect(g, Color(red, 0.55))
				draw_rect(g, Color(red.darkened(0.3), 0.9), false, 2.0)
			elif not pts.is_empty() and recorder._blink_on(recorder.get_play_left()):
				var p: Vector2 = recorder.get_play_start()
				var s: float = 12.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.6, -s), p + Vector2(s, 0.0),
					p + Vector2(-s * 0.6, s)]), night)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.4, -s * 0.7), p + Vector2(s * 0.7, 0.0),
					p + Vector2(-s * 0.4, s * 0.7)]), white)
		var fade: Rect2 = recorder.get_fade_rect()
		if fade.has_area():
			var k: float = recorder.get_fade_left() / maxf(recorder.damage_flash_s, 0.001)
			draw_rect(fade.grow((1.0 - k) * 10.0), Color(red, 0.55 * k))
