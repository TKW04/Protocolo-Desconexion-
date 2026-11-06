## Aviso (warning_sign): notificacion grande ambar con un ⚠ que apunta y dispara un rayo (Kernel M1,
## 2026-11-05; comportamiento y valores en data/enemies/warning_sign.json). Reutiliza el patron de la
## mira de la Copia de Vitrina (InfluencerBot.copy_aim): sigue a Isak track_s, se fija lock_s y
## dispara; aqui el rayo va en la DIRECCION fijada (del ojo, pasando por el punto fijado, hasta
## beam_range_tiles o el terreno), no a un circulo.
## Estados: patrol (flota de lado a lado) -> aim (la linea sigue a Isak) -> lock (linea gruesa que
## parpadea; ya no lo sigue) -> disparo instantaneo -> cooldown -> patrol. stunned (pulso; cancela la
## mira) y defeated (laser: vida health). Tiempo del mundo. Origen: pies de su celda E.
## MIRA DE JEFE (Kernel M1, 2026-11-06; Alerta Mayor de Kernel): con `manual` no busca a Isak solo (quien lo
## maneja llama a begin_aim()), no patrulla (se coloca con place_eye()) y con `bodyless` no tiene cuerpo ni arte:
## solo la mira y el rayo (ni el laser ni el pulso le afectan). `overrides` (claves de su JSON) se aplica tras
## cargar los datos. Sin estos campos (todos los Avisos de los niveles) se comporta igual que siempre.
class_name WarningSign
extends Node2D

signal state_changed(previous: StringName, current: StringName)
signal aim_started
signal aim_locked
signal aim_lost
signal fired(hit_player: bool)
signal stunned
signal damaged(amount: float, health_left: float)
signal defeated
signal deflected

const STATE_PATROL: StringName = &"patrol"
const STATE_AIM: StringName = &"aim"
const STATE_LOCK: StringName = &"lock"
const STATE_COOLDOWN: StringName = &"cooldown"
const STATE_STUNNED: StringName = &"stunned"
const STATE_DEFEATED: StringName = &"defeated"

const DEFAULT_DATA_PATH: String = "res://data/enemies/warning_sign.json"
const GROUP: StringName = &"enemy"
const TYPE_GROUP: StringName = &"warning_sign"
const LAYER_WORLD: int = 1
const LAYER_ENEMY: int = 4
const TILE: float = 64.0

@export var data_path: String = DEFAULT_DATA_PATH
## Mira de jefe: sin busqueda propia (begin_aim) ni patrulla (place_eye).
var manual: bool = false
## Sin cuerpo ni arte (solo la mira y el rayo): ni laser ni pulso.
var bodyless: bool = false
## Valores que sustituyen a los del JSON (mismas claves), tras cargarlo.
var overrides: Dictionary = {}
## Mira de jefe: el terreno por encima de esta y (global) no corta la vista ni el rayo (las plataformas de la
## arena no tapan); INF = todo el terreno corta (lo de siempre).
var pierce_above_y: float = INF

var patrol_range_px: float = 192.0
var patrol_speed_px_s: float = 60.0
var start_direction: int = 1
var sight_tiles: float = 8.5
var track_s: float = 0.8
var lock_s: float = 0.35
var cooldown_s: float = 1.5
var lost_cooldown_s: float = 0.5
var start_delay_s: float = 0.0
var beam_s: float = 0.18
var beam_range_tiles: float = 14.0
var beam_half_width_px: float = 10.0
var beam_damage: float = 10.0
## Cuerpo que cuenta para el rayo: la caja de Isak sin [x a cada lado, y por arriba] (el rayo es fino).
var hurt_inset: Vector2 = Vector2(10.0, 16.0)
var stun_s: float = 2.5
var deflect_s: float = 0.25
var center_y_px: float = 32.0
var body_size: Vector2 = Vector2(72.0, 64.0)
var eye_offset: Vector2 = Vector2(0.0, 2.0)
var bob_px: float = 3.0
var bob_s: float = 1.6
var anim_fps: float = 12.0
var damage_flash_s: float = 0.3
var z_index_aim: int = 40
var drops: Dictionary = {}
var sprite_dir: String = ""
var sprite_prefix: String = "warning_sign"
var sprite_anims: Dictionary = {}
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

## Isak al que mira (si es null se busca en el nivel).
var target: Isak

var _state: StringName = &""
var _state_t: float = 0.0
var _time: float = 0.0
var _stun_left: float = 0.0
var _deflect_left: float = 0.0
var _flash_left: float = 0.0
var _beam_left: float = 0.0
var _beam_from: Vector2 = Vector2.ZERO
var _beam_to: Vector2 = Vector2.ZERO
var _aim_point: Vector2 = Vector2.ZERO
var _dir: float = 1.0
var _spawn: Vector2 = Vector2.ZERO
var _offset_x: float = 0.0
var _ready_ok: bool = false
var _health: EnemyHealth
var _body: StaticBody2D
var _aim_layer: Node2D
var _art_cache: Dictionary = {}
var _shots: int = 0
var _hits: int = 0


func _ready() -> void:
	if not _load_data():
		set_physics_process(false)
		return
	if not bodyless:
		add_to_group(GROUP)
	add_to_group(TYPE_GROUP)
	_health = EnemyHealth.new(max_health)
	_body = StaticBody2D.new()
	_body.name = "Body"
	_body.collision_layer = 0 if bodyless else LAYER_ENEMY
	_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = body_size
	shape.shape = rect
	shape.position = Vector2(0.0, -center_y_px)
	_body.add_child(shape)
	add_child(_body)
	_aim_layer = _AimLine.new()
	_aim_layer.name = "AimLine"
	(_aim_layer as _AimLine).sign = self
	_aim_layer.top_level = true
	_aim_layer.z_as_relative = false
	_aim_layer.z_index = z_index_aim
	add_child(_aim_layer)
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
	_state_t += dt
	_deflect_left = maxf(_deflect_left - dt, 0.0)
	_flash_left = maxf(_flash_left - dt, 0.0)
	_beam_left = maxf(_beam_left - dt, 0.0)
	match _state:
		STATE_PATROL:
			if not manual:
				_patrol(dt)
				if can_see_isak():
					_start_aim()
		STATE_AIM:
			var isak: Isak = _find_player()
			if not can_see_isak():
				_change_state(STATE_COOLDOWN)
				_state_t = maxf(cooldown_s - lost_cooldown_s, 0.0)
				aim_lost.emit()
			else:
				_aim_point = _isak_center(isak)
				if _state_t >= track_s:
					_change_state(STATE_LOCK)
					aim_locked.emit()
		STATE_LOCK:
			if _state_t >= lock_s:
				_fire()
		STATE_COOLDOWN:
			if _state_t >= cooldown_s:
				_change_state(STATE_PATROL)
		STATE_STUNNED:
			_stun_left -= dt
			if _stun_left <= 0.0:
				_stun_left = 0.0
				_change_state(STATE_COOLDOWN)
				_state_t = maxf(cooldown_s - lost_cooldown_s, 0.0)
	if not manual:
		_update_position()
	queue_redraw()


# --- Consultas ---

func get_state() -> StringName:
	return _state


func is_aiming() -> bool:
	return _state == STATE_AIM or _state == STATE_LOCK


func is_locked() -> bool:
	return _state == STATE_LOCK


func is_stunned() -> bool:
	return _state == STATE_STUNNED


func is_defeated() -> bool:
	return _state == STATE_DEFEATED


## El cuerpo no dana al contacto: solo el rayo.
func is_dangerous() -> bool:
	return false


## Mira de jefe: empieza a apuntar ya (si ve a Isak). Verdadero si empieza.
func begin_aim() -> bool:
	if not _ready_ok or _state == STATE_DEFEATED or is_aiming() or not can_see_isak():
		return false
	_start_aim()
	return true


## Mira de jefe: pone el ojo en `eye` (global).
func place_eye(eye: Vector2) -> void:
	global_position = eye - Vector2(0.0, -center_y_px) - eye_offset


## Mira de jefe: cancela la mira y el rayo (cambio de fase, ventana).
func cancel_aim() -> void:
	if not _ready_ok or _state == STATE_DEFEATED:
		return
	_beam_left = 0.0
	_change_state(STATE_PATROL)


func is_combat_active() -> bool:
	return is_aiming()


func is_help_available() -> bool:
	return _state != STATE_DEFEATED and not bodyless


func is_laser_vulnerable() -> bool:
	return _state != STATE_DEFEATED and not bodyless


func get_health() -> float:
	return _health.health if _health != null else 0.0


func get_center() -> Vector2:
	return global_position + Vector2(0.0, -center_y_px)


## Ojo (centro del ⚠): origen de la mira y del rayo.
func get_eye_point() -> Vector2:
	return get_center() + eye_offset


func get_body_rect() -> Rect2:
	return Rect2(get_center() - body_size * 0.5, body_size)


func get_aim_point() -> Vector2:
	return _aim_point


## Segundos que faltan para el disparo (0 si no apunta).
func get_fire_left() -> float:
	if _state == STATE_AIM:
		return maxf(track_s - _state_t, 0.0) + lock_s
	if _state == STATE_LOCK:
		return maxf(lock_s - _state_t, 0.0)
	return 0.0


## Segmento [desde, hasta] que barre el rayo si dispara ahora (en la direccion de la mira,
## cortado por el terreno). Lo usa el bot para esquivar.
func get_beam_segment() -> Array:
	var from: Vector2 = get_eye_point()
	var dir: Vector2 = _aim_point - from
	if dir.length() < 0.5:
		dir = Vector2.DOWN
	var to: Vector2 = from + dir.normalized() * beam_range_tiles * TILE
	if is_inside_tree():
		var res: Dictionary = _terrain_hit(from, to)
		if not res.is_empty():
			to = res["position"]
	return [from, to]


## Primer choque con el terreno de `from` a `to` ({} si nada), sin el de por encima de pierce_above_y.
func _terrain_hit(from: Vector2, to: Vector2) -> Dictionary:
	var a: Vector2 = from
	var dir: Vector2 = (to - from).normalized()
	for i: int in 6:
		var params := PhysicsRayQueryParameters2D.create(a, to, LAYER_WORLD)
		var res: Dictionary = get_world_2d().direct_space_state.intersect_ray(params)
		if res.is_empty():
			return {}
		var hit: Vector2 = res["position"]
		if is_inf(pierce_above_y) or hit.y >= pierce_above_y:
			return res
		a = hit + dir * 4.0
		if (to - a).dot(dir) <= 0.0:
			return {}
	return {}


## El rayo se ve (beam_s tras dispararlo): [desde, hasta] o [].
func get_beam() -> Array:
	return [_beam_from, _beam_to] if _beam_left > 0.0 else []


func get_shot_count() -> int:
	return _shots


func get_hit_count() -> int:
	return _hits


## Ve a Isak: su centro a <= sight_tiles del ojo y el rayo del ojo no cruza terreno (no mientras entra o sale
## por un vortice).
func can_see_isak() -> bool:
	var isak: Isak = _find_player()
	if isak == null or isak.is_dead() or isak.is_warping() or not is_inside_tree() or GameState.is_player_hidden():
		return false
	var eye: Vector2 = get_eye_point()
	var c: Vector2 = _isak_center(isak)
	if eye.distance_to(c) > sight_tiles * TILE:
		return false
	return _terrain_hit(eye, c).is_empty()


## Parte de Isak que cuenta para el rayo (su caja sin hurt_inset).
func get_hurt_rect(isak: Isak) -> Rect2:
	var r: Rect2 = LevelLookup.isak_body_rect(isak)
	return Rect2(r.position + Vector2(hurt_inset.x, hurt_inset.y),
		Vector2(maxf(r.size.x - hurt_inset.x * 2.0, 2.0), maxf(r.size.y - hurt_inset.y, 2.0)))


## Corta el rayo (segmento con grosor beam_half_width_px) la caja `r`?
static func segment_hits_rect(a: Vector2, b: Vector2, half_width: float, r: Rect2) -> bool:
	var grown: Rect2 = r.grow(half_width)
	if grown.has_point(a) or grown.has_point(b):
		return true
	var corners := [grown.position, Vector2(grown.end.x, grown.position.y), grown.end,
		Vector2(grown.position.x, grown.end.y)]
	for i: int in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false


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


## Aturde stun_s x `duration_scale` y cancela la mira y el disparo.
func stun(duration_scale: float = 1.0) -> void:
	if not _ready_ok or _state == STATE_DEFEATED:
		return
	_stun_left = stun_s * maxf(duration_scale, 0.0)
	_change_state(STATE_STUNNED)
	stunned.emit()


func receive_pulse(area: Area2D) -> bool:
	if bodyless or _state == STATE_DEFEATED or not PulseReceiver.pulse_reaches(area, get_body_rect()):
		return false
	stun(GameState.get_pulse_stun_multiplier())
	if GameState.claim_pulse_return(self) > 0.0:
		UpgradeFx.spawn(get_parent(), UpgradeFx.ENERGY_RETURN, get_center())
	return true


## Estado inicial (reaparicion de Isak). Derrotado sigue derrotado.
func reset_patrol() -> void:
	if not _ready_ok:
		return
	position = _spawn
	_offset_x = 0.0
	_dir = 1.0 if start_direction >= 0 else -1.0
	_stun_left = 0.0
	_beam_left = 0.0
	_flash_left = 0.0
	_health.reset(max_health)
	if _state != STATE_DEFEATED:
		_change_state(STATE_PATROL)
		if start_delay_s > 0.0:
			_change_state(STATE_COOLDOWN)
			_state_t = cooldown_s - start_delay_s
	queue_redraw()


# --- Interno ---

func _change_state(next: StringName) -> void:
	var previous: StringName = _state
	_state = next
	_state_t = 0.0
	if previous != next:
		state_changed.emit(previous, next)


func _patrol(dt: float) -> void:
	var half: float = patrol_range_px * 0.5
	if half <= 0.0 or patrol_speed_px_s <= 0.0:
		return
	_offset_x += _dir * patrol_speed_px_s * dt
	if _offset_x >= half:
		_offset_x = half
		_dir = -1.0
	elif _offset_x <= -half:
		_offset_x = -half
		_dir = 1.0


func _update_position() -> void:
	var bob: float = 0.0
	if _state == STATE_PATROL and bob_s > 0.0:
		bob = sin(_time * TAU / bob_s) * bob_px
	position = _spawn + Vector2(_offset_x, bob)


func _start_aim() -> void:
	_aim_point = _isak_center(_find_player())
	_change_state(STATE_AIM)
	aim_started.emit()


func _fire() -> void:
	var seg: Array = get_beam_segment()
	_beam_from = seg[0]
	_beam_to = seg[1]
	_beam_left = beam_s
	_shots += 1
	var hit: bool = false
	var isak: Isak = _find_player()
	if isak != null and not isak.is_dead() \
			and segment_hits_rect(_beam_from, _beam_to, beam_half_width_px, get_hurt_rect(isak)):
		var push: float = signf(isak.global_position.x - global_position.x)
		if isak.take_hit(push if push != 0.0 else 1.0):
			GameState.apply_enemy_damage(beam_damage)
			hit = true
			_hits += 1
	_change_state(STATE_COOLDOWN)
	fired.emit(hit)


func _defeat() -> void:
	_stun_left = 0.0
	_beam_left = 0.0
	_change_state(STATE_DEFEATED)
	_body.collision_layer = 0
	defeated.emit()
	EventBus.enemy_defeated.emit(self)
	RechargePickup.spawn_drops(get_parent() if get_parent() != null else self, get_center(), drops)


func _isak_center(isak: Isak) -> Vector2:
	if isak == null:
		return get_eye_point() + Vector2.DOWN * TILE
	return LevelLookup.isak_body_rect(isak).get_center()


func _find_player() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = LevelLookup.find_isak(self)
	return target


func _on_pulse_fired(area: Area2D) -> void:
	receive_pulse(area)


# --- Dibujo ---

## [animacion, cuadro] que toca ahora.
func get_art_frame() -> Array:
	var anim: String = "idle"
	match _state:
		STATE_AIM:
			anim = "aim"
		STATE_LOCK:
			anim = "lock"
		STATE_STUNNED:
			anim = "stunned"
		STATE_DEFEATED:
			anim = "defeat"
		STATE_COOLDOWN:
			anim = "fire" if _state_t < 0.17 else "idle"
	var spec: Dictionary = sprite_anims.get(anim, {"frames": 1, "fps": anim_fps})
	var n: int = maxi(int(spec.get("frames", 1)), 1)
	var fps: float = float(spec.get("fps", anim_fps))
	var t: float = _state_t if anim in ["aim", "lock", "fire", "defeat"] else _time
	var k: int = floori(t * fps)
	if anim == "defeat" or anim == "fire":
		k = mini(k, n - 1)
	return [anim, posmod(k, n)]


func _art_texture(anim: String, frame: int) -> Texture2D:
	var path: String = sprite_dir + "%s_%s_%02d.png" % [sprite_prefix, anim, frame]
	if not _art_cache.has(path):
		_art_cache[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _art_cache[path]


func _draw() -> void:
	if bodyless:
		return
	var art: Array = get_art_frame()
	if _state == STATE_DEFEATED and _state_t > 0.5:
		return
	var tex: Texture2D = _art_texture(art[0], art[1])
	var center := Vector2(0.0, -center_y_px)
	var mod := Color.WHITE
	if _flash_left > 0.0 and int(floor(_flash_left * 25.0)) % 2 == 0:
		mod = Color(1.0, 1.0, 1.0, 0.45)
	if tex != null:
		# El arte mira a la derecha: se voltea si apunta (o apunto) a la izquierda.
		var look: float = -1.0 if _aim_point.x < get_eye_point().x - 1.0 else 1.0
		draw_set_transform(center, 0.0, Vector2(look, 1.0))
		draw_texture(tex, -tex.get_size() * 0.5, mod)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	# Respaldo por codigo (sin el arte): tarjeta ambar con un ⚠.
	var amber := Color("#ffa000") if _state != STATE_STUNNED else Color("#aeb8d2")
	var dark := Color("#0b0e1a")
	var r := Rect2(center - body_size * 0.5, body_size)
	draw_rect(r.grow(2.0), dark)
	draw_rect(r, Color(amber, mod.a))
	var h: float = body_size.y * 0.36
	draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -h), center + Vector2(h, h * 0.8),
		center + Vector2(-h, h * 0.8)]), dark)
	draw_rect(Rect2(center + Vector2(-3.0, -h * 0.45), Vector2(6.0, h * 0.75)), amber)
	draw_rect(Rect2(center + Vector2(-3.0, h * 0.45), Vector2(6.0, 6.0)), amber)


func _load_data() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not parsed is Dictionary:
		push_error("WarningSign: no se pudo leer '%s'." % data_path)
		return false
	var d: Dictionary = parsed
	center_y_px = float(d.get("center_y_px", center_y_px))
	var bs: Array = d.get("body_size", [72.0, 64.0])
	body_size = Vector2(float(bs[0]), float(bs[1]))
	var eo: Array = d.get("eye_offset", [0.0, 0.0])
	eye_offset = Vector2(float(eo[0]), float(eo[1]))
	if not get_meta(&"params", {}).has("patrol_range_px"):
		patrol_range_px = float(d.get("patrol_range_px", patrol_range_px))
	patrol_speed_px_s = float(d.get("patrol_speed_px_s", patrol_speed_px_s))
	start_direction = int(d.get("start_direction", start_direction))
	bob_px = float(d.get("bob_px", bob_px))
	bob_s = float(d.get("bob_s", bob_s))
	sight_tiles = float(d["sight_tiles"])
	track_s = float(d["track_s"])
	lock_s = float(d["lock_s"])
	cooldown_s = float(d["cooldown_s"])
	lost_cooldown_s = float(d.get("lost_cooldown_s", lost_cooldown_s))
	beam_s = float(d.get("beam_s", beam_s))
	beam_range_tiles = float(d.get("beam_range_tiles", beam_range_tiles))
	beam_half_width_px = float(d.get("beam_half_width_px", beam_half_width_px))
	beam_damage = float(d.get("beam_damage", beam_damage))
	var hi: Array = d.get("hurt_inset_px", [hurt_inset.x, hurt_inset.y])
	hurt_inset = Vector2(float(hi[0]), float(hi[1]))
	stun_s = float(d["stun_s"])
	max_health = float(d["health"])
	deflect_s = float(d.get("deflect_s", deflect_s))
	anim_fps = float(d.get("anim_fps", anim_fps))
	damage_flash_s = float(d.get("damage_flash_s", damage_flash_s))
	z_index_aim = int(d.get("z_index_aim", z_index_aim))
	drops = EnemyHealth.parse_drops(d.get("drops", {}))
	var sprites: Dictionary = d.get("sprites", {})
	sprite_dir = String(sprites.get("dir", ""))
	sprite_prefix = String(sprites.get("prefix", sprite_prefix))
	sprite_anims = sprites.get("animations", {})
	for key: Variant in overrides:
		var k: String = String(key)
		var v: Variant = overrides[key]
		if k == "hurt_inset_px":
			hurt_inset = Vector2(float((v as Array)[0]), float((v as Array)[1]))
		elif k == "health":
			max_health = float(v)
		elif k in self:
			var cur: Variant = get(k)
			set(k, int(v) if cur is int else (float(v) if cur is float else v))
	return true


## Mira y rayo del Aviso (por codigo, colores del Mundo 1), por encima del nivel: siguiendo a Isak,
## linea fina ambar del ojo al punto con un aro pequeno; fijada, linea gruesa que parpadea en rojo
## alerta / blanco y se alarga en la direccion del disparo; el rayo, rojo con nucleo claro.
class _AimLine:
	extends Node2D
	var sign: WarningSign

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if sign == null or not is_instance_valid(sign):
			return
		var amber := Color("#ffa000")
		var red := Color("#ff4a2a")
		var dark := Color("#0b0e1a")
		var light := Color("#f2f4f8")
		var beam: Array = sign.get_beam()
		if not beam.is_empty():
			var w: float = sign.beam_half_width_px * 2.0
			draw_line(beam[0], beam[1], dark, w + 4.0)
			draw_line(beam[0], beam[1], red, w)
			draw_line(beam[0], beam[1], light, maxf(w * 0.3, 2.0))
			draw_circle(beam[1], w * 0.6, red)
		if not sign.is_aiming():
			return
		var eye: Vector2 = sign.get_eye_point()
		var p: Vector2 = sign.get_aim_point()
		if sign.is_locked():
			var seg: Array = sign.get_beam_segment()
			var blink: bool = int(floor(sign.get_fire_left() * 20.0)) % 2 == 0
			var col: Color = red if blink else light
			draw_line(seg[0], seg[1], Color(dark, 0.8), 7.0)
			draw_line(seg[0], seg[1], col, 4.0)
		else:
			draw_line(eye, p, Color(dark, 0.6), 4.0)
			draw_line(eye, p, Color(amber, 0.85), 2.0)
			draw_arc(p, 14.0, 0.0, TAU, 20, amber, 2.0)
