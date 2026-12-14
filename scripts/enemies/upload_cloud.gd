## Subida (upload_cloud): nube del M2 en Kernel (2026-11-12; comportamiento y valores en
## data/enemies/upload_cloud.json). Flota quieta sobre los pies de su celda E y, con un reloj libre
## desde el inicio del nivel (ciclo = (tiempo del mundo - offset_s) mod interval_s, como el
## Comentarista), avisa warn_s (barra «Subiendo…» y columna punteada) y suelta una publicacion que cae
## en su columna hasta fall_range_tiles o el terreno y se rompe. La publicacion dana una vez al cortar
## la caja de Isak (el dash protege). Pulso: aturdida stun_s (la publicacion en el aire se disuelve;
## el reloj sigue). Laser: vida health; a 0, derrotada con drops. El cuerpo no dana. Tiempo del mundo.
## Arte provisional por codigo.
class_name UploadCloud
extends Node2D

signal state_changed(previous: StringName, current: StringName)
signal warn_started
signal dropped
signal hit_player(amount: float)
signal stunned
signal damaged(amount: float, health_left: float)
signal defeated
signal deflected

const STATE_REST: StringName = &"rest"
const STATE_WARN: StringName = &"warn"
const STATE_DROP: StringName = &"drop"
const STATE_STUNNED: StringName = &"stunned"
const STATE_DEFEATED: StringName = &"defeated"

const DEFAULT_DATA_PATH: String = "res://data/enemies/upload_cloud.json"
const GROUP: StringName = &"enemy"
const TYPE_GROUP: StringName = &"upload_cloud"
const LAYER_WORLD: int = 1
const LAYER_ENEMY: int = 4
const TILE: float = 64.0

@export_file("*.json") var data_path: String = DEFAULT_DATA_PATH

var center_y_px: float = 32.0
var body_size: Vector2 = Vector2(72.0, 48.0)
var interval_s: float = 3.2
var warn_s: float = 1.0
var offset_s: float = 0.0:
	set(value):
		offset_s = maxf(value, 0.0)
		# Los params del nivel llegan tras _ready: el ciclo en curso no suelta si ya paso el aviso.
		if _ready_ok:
			_skip_current_cycle_if_past_warn()
var min_rest_s: float = 0.25
var post_size_px: Vector2 = Vector2(48.0, 48.0)
var fall_speed_px_s: float = 480.0
var fall_range_tiles: int = 10
var shatter_s: float = 0.25
var contact_damage: float = 10.0
var stun_s: float = 3.0
var deflect_s: float = 0.25
var anim_fps: float = 12.0
var z_index_post: int = 40
var damage_flash_s: float = 0.3
var drops: Dictionary = {}
var draw_cfg: Dictionary = {}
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

## Isak al que dana (si es null se busca en el nivel).
var target: Isak

var _state: StringName = &""
## Tiempo del mundo desde el inicio del nivel (no se reinicia: reloj libre).
var _clock: float = 0.0
var _time: float = 0.0
var _stun_left: float = 0.0
var _deflect_left: float = 0.0
var _flash_left: float = 0.0
var _defeat_t: float = 0.0
## Indice del ultimo ciclo que ya solto (o que se salta).
var _last_drop_cycle: int = -1
var _post_alive: bool = false
var _post_center: Vector2 = Vector2.ZERO
var _post_travel: float = 0.0
## Rotura: tiempo restante, centro y si es disolucion (pulso/derrota) en vez de pedazos.
var _shatter_left: float = 0.0
var _shatter_center: Vector2 = Vector2.ZERO
var _shatter_dissolve: bool = false
var _column_end: Vector2 = Vector2.ZERO
var _drops_count: int = 0
var _hits: int = 0
var _ready_ok: bool = false
var _health: EnemyHealth
var _body: StaticBody2D
var _post_layer: Node2D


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
	_post_layer = _PostLayer.new()
	_post_layer.name = "PostLayer"
	(_post_layer as _PostLayer).cloud = self
	_post_layer.top_level = true
	_post_layer.z_as_relative = false
	_post_layer.z_index = z_index_post
	add_child(_post_layer)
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
	_deflect_left = maxf(_deflect_left - dt, 0.0)
	_flash_left = maxf(_flash_left - dt, 0.0)
	_shatter_left = maxf(_shatter_left - dt, 0.0)
	if _state == STATE_DEFEATED:
		_defeat_t += dt
		queue_redraw()
		return
	_clock += dt
	if _stun_left > 0.0:
		_stun_left = maxf(_stun_left - dt, 0.0)
	var phase: float = _phase()
	var cycle: int = _cycle_index()
	if _stun_left > 0.0:
		# Aturdida: el ciclo en curso no suelta si su aviso termina mientras tanto.
		if phase >= get_warn_s():
			_last_drop_cycle = cycle
	elif phase >= get_warn_s() and cycle != _last_drop_cycle:
		_last_drop_cycle = cycle
		_drop()
	_step_post(dt)
	_update_column()
	_refresh_state()
	queue_redraw()


# --- Consultas ---

func get_state() -> StringName:
	return _state


## Segundos dentro del ciclo (0 = empieza el aviso); -1 si esta derrotada.
func get_cycle_time() -> float:
	if _state == STATE_DEFEATED:
		return -1.0
	return _phase()


## Ciclo: interval_s, o lo minimo para avisar y reposar.
func get_interval_s() -> float:
	return maxf(interval_s, warn_s + min_rest_s)


func get_warn_s() -> float:
	return warn_s


func is_warning() -> bool:
	return _state == STATE_WARN


func is_post_falling() -> bool:
	return _post_alive


## Caja global de la publicacion que cae (Rect2() si no cae ninguna).
func get_post_rect() -> Rect2:
	if not _post_alive:
		return Rect2()
	return Rect2(_post_center - post_size_px * 0.5, post_size_px)


## Velocidad de la publicacion en px/s del mundo (cero si no cae ninguna).
func get_post_velocity() -> Vector2:
	return Vector2(0.0, fall_speed_px_s) if _post_alive else Vector2.ZERO


## Segundos hasta soltar (0 si no avisa).
func get_warn_left() -> float:
	if not is_warning():
		return 0.0
	return maxf(get_warn_s() - _phase(), 0.0)


func get_stun_left() -> float:
	return _stun_left


func is_stunned() -> bool:
	return _state == STATE_STUNNED


func is_defeated() -> bool:
	return _state == STATE_DEFEATED


## El cuerpo no dana al contacto: solo la publicacion.
func is_dangerous() -> bool:
	return false


func is_combat_active() -> bool:
	return is_warning() or _post_alive


func is_help_available() -> bool:
	return _state != STATE_DEFEATED


func is_laser_vulnerable() -> bool:
	return _state != STATE_DEFEATED


func get_health() -> float:
	return _health.health if _health != null else 0.0


func get_center() -> Vector2:
	return global_position + Vector2(0.0, -center_y_px)


func get_body_rect() -> Rect2:
	return Rect2(get_center() - body_size * 0.5, body_size)


## Centro global donde nace la publicacion (pegada al borde de abajo de la nube).
func get_post_spawn() -> Vector2:
	return get_center() + Vector2(0.0, body_size.y * 0.5 + post_size_px.y * 0.5)


## Columna del aviso: [desde el borde de abajo de la nube, hasta el terreno o el alcance].
func get_column_segment() -> Array:
	var from: Vector2 = get_center() + Vector2(0.0, body_size.y * 0.5)
	return [from, _column_end]


func get_drop_count() -> int:
	return _drops_count


func get_hit_count() -> int:
	return _hits


## Rotura en curso (para el dibujo): [centro, fraccion 0..1, disolucion] o [].
func get_shatter() -> Array:
	if _shatter_left <= 0.0 or shatter_s <= 0.0:
		return []
	return [_shatter_center, 1.0 - _shatter_left / shatter_s, _shatter_dissolve]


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


## Aturde stun_s x `duration_scale`: la publicacion en el aire se disuelve; el reloj sigue.
func stun(duration_scale: float = 1.0) -> void:
	if not _ready_ok or _state == STATE_DEFEATED:
		return
	_stun_left = stun_s * maxf(duration_scale, 0.0)
	_break_post(true)
	if _phase() >= get_warn_s():
		_last_drop_cycle = _cycle_index()
	_refresh_state()
	stunned.emit()
	queue_redraw()


func receive_pulse(area: Area2D) -> bool:
	if _state == STATE_DEFEATED or not PulseReceiver.pulse_reaches(area, get_body_rect()):
		return false
	stun(GameState.get_pulse_stun_multiplier())
	if GameState.claim_pulse_return(self) > 0.0:
		UpgradeFx.spawn(get_parent(), UpgradeFx.ENERGY_RETURN, get_center())
	return true


## Estado inicial (reaparicion de Isak): sin publicacion ni aturdimiento y con la vida llena. El
## reloj NO se reinicia (es libre desde el inicio del nivel). Derrotada sigue derrotada.
func reset_patrol() -> void:
	if not _ready_ok:
		return
	_post_alive = false
	_shatter_left = 0.0
	_stun_left = 0.0
	_flash_left = 0.0
	_deflect_left = 0.0
	_health.reset(max_health)
	if _state != STATE_DEFEATED:
		_skip_current_cycle_if_past_warn()
		_update_column()
		_refresh_state()
	queue_redraw()


# --- Interno ---

func _phase() -> float:
	return fposmod(_clock - offset_s, get_interval_s())


func _cycle_index() -> int:
	return floori((_clock - offset_s) / get_interval_s())


func _skip_current_cycle_if_past_warn() -> void:
	_last_drop_cycle = _cycle_index() if _phase() >= get_warn_s() else _cycle_index() - 1


func _refresh_state() -> void:
	var next: StringName = STATE_REST
	if _state == STATE_DEFEATED:
		next = STATE_DEFEATED
	elif _stun_left > 0.0:
		next = STATE_STUNNED
	elif _phase() < get_warn_s():
		next = STATE_WARN
	elif _post_alive:
		next = STATE_DROP
	_change_state(next)


func _change_state(next: StringName) -> void:
	if next == _state:
		return
	var previous: StringName = _state
	_state = next
	state_changed.emit(previous, next)
	if next == STATE_WARN:
		warn_started.emit()


func _drop() -> void:
	_post_alive = true
	_post_center = get_post_spawn()
	_post_travel = 0.0
	_drops_count += 1
	dropped.emit()


func _step_post(dt: float) -> void:
	if not _post_alive:
		return
	var move: float = fall_speed_px_s * dt
	var max_travel: float = float(fall_range_tiles) * TILE
	if _post_travel + move >= max_travel:
		move = maxf(max_travel - _post_travel, 0.0)
	_post_center.y += move
	_post_travel += move
	if _check_hit():
		return
	if _post_travel >= max_travel or _touches_terrain():
		_break_post(false)


## Corta la caja de Isak: le dana (si take_hit lo acepta) y se rompe. Verdadero si se rompio.
func _check_hit() -> bool:
	var isak: Isak = _find_player()
	if isak == null or isak.is_dead():
		return false
	if not get_post_rect().intersects(LevelLookup.isak_body_rect(isak)):
		return false
	var push: float = signf(isak.global_position.x - _post_center.x)
	if isak.take_hit(push if push != 0.0 else 1.0):
		var amount: float = GameState.apply_enemy_damage(contact_damage)
		_hits += 1
		hit_player.emit(amount)
		_break_post(false)
		return true
	return false


func _touches_terrain() -> bool:
	if not is_inside_tree():
		return false
	var query := PhysicsPointQueryParameters2D.new()
	query.position = _post_center + Vector2(0.0, post_size_px.y * 0.5)
	query.collision_mask = LAYER_WORLD
	return not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


## Quita la publicacion: pedazos (`dissolve` false) o disolucion (pulso, derrota).
func _break_post(dissolve: bool) -> void:
	if not _post_alive:
		return
	_post_alive = false
	_shatter_center = _post_center
	_shatter_left = shatter_s
	_shatter_dissolve = dissolve


## Fin de la columna del aviso: el primer terreno bajo la nube o el alcance de la caida.
func _update_column() -> void:
	var from: Vector2 = get_center() + Vector2(0.0, body_size.y * 0.5)
	var to: Vector2 = from + Vector2(0.0, post_size_px.y + float(fall_range_tiles) * TILE)
	_column_end = to
	if not is_inside_tree():
		return
	var params := PhysicsRayQueryParameters2D.create(from, to, LAYER_WORLD)
	var res: Dictionary = get_world_2d().direct_space_state.intersect_ray(params)
	if not res.is_empty():
		_column_end = res["position"]


func _defeat() -> void:
	_stun_left = 0.0
	_break_post(true)
	_defeat_t = 0.0
	_change_state(STATE_DEFEATED)
	_body.collision_layer = 0
	defeated.emit()
	EventBus.enemy_defeated.emit(self)
	RechargePickup.spawn_drops(get_parent() if get_parent() != null else self, get_center(), drops)
	queue_redraw()


func _find_player() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = LevelLookup.find_isak(self)
	return target


func _on_pulse_fired(area: Area2D) -> void:
	receive_pulse(area)


# --- Dibujo ---

func _color(name: String, fallback: String) -> Color:
	return World2ObjectsConfig.color(name, Color(fallback))


func _draw_value(key: String, fallback: Variant) -> Variant:
	return draw_cfg.get(key, fallback)


func _draw() -> void:
	var center := Vector2(0.0, -center_y_px)
	var white: Color = _color("blanco", "#f2f2fa")
	var grey: Color = _color("gris", "#aeb0d2")
	var dark: Color = _color("feed_noche", "#0d0b24")
	var arrow: Color = _color("tarjeta_borde", "#a9a6f2")
	if _state == STATE_DEFEATED:
		var fade_s: float = float(_draw_value("defeat_fade_s", 0.5))
		if _defeat_t >= fade_s:
			return
		var k: float = _defeat_t / maxf(fade_s, 0.001)
		var amber: Color = _color("ambar", "#ffa000")
		var n: int = int(_draw_value("shard_count", 5))
		for i: int in n:
			var d := Vector2.RIGHT.rotated(TAU * float(i) / float(maxi(n, 1)))
			var a: Vector2 = center + d * body_size.x * 0.3 * (1.0 + k)
			draw_line(a, a + d * body_size.x * 0.2, Color(amber, 1.0 - k), 2.0)
		white = Color(grey, 1.0 - k)
		grey = Color(grey, 1.0 - k)
		dark = Color(dark, 1.0 - k)
		arrow = Color(arrow, 1.0 - k)
	elif _state == STATE_STUNNED:
		white = grey
		arrow = Color(grey, 0.8)
	var alpha: float = 1.0
	if _flash_left > 0.0 and int(floor(_flash_left * 25.0)) % 2 == 0:
		alpha = 0.45
	# Nube: cuatro circulos solapados con contorno.
	var w: float = body_size.x
	var h: float = body_size.y
	var puffs: Array = [
		[Vector2(-w * 0.28, h * 0.12), h * 0.32],
		[Vector2(w * 0.28, h * 0.12), h * 0.32],
		[Vector2(-w * 0.08, -h * 0.12), h * 0.4],
		[Vector2(w * 0.14, -h * 0.02), h * 0.36],
	]
	for p: Array in puffs:
		draw_circle(center + (p[0] as Vector2), float(p[1]) + 2.0, Color(dark, dark.a * alpha))
	for p: Array in puffs:
		draw_circle(center + (p[0] as Vector2), float(p[1]), Color(grey, grey.a * alpha))
	for p: Array in puffs:
		draw_circle(center + (p[0] as Vector2) + Vector2(0.0, -2.0), float(p[1]) - 3.0, Color(white, white.a * alpha))
	# Flecha hacia arriba.
	var ah: float = h * 0.28
	var tip: Vector2 = center + Vector2(0.0, -ah)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(ah * 0.7, ah * 0.7),
		tip + Vector2(-ah * 0.7, ah * 0.7)]), arrow)
	draw_rect(Rect2(tip + Vector2(-ah * 0.25, ah * 0.7), Vector2(ah * 0.5, ah * 0.9)), arrow)
	# Barra «Subiendo…».
	if _state == STATE_WARN:
		var bs: Vector2 = draw_cfg.get("bar_size_v", Vector2(64.0, 8.0))
		var gap: float = float(_draw_value("bar_gap_px", 6.0))
		var bar := Rect2(center + Vector2(-bs.x * 0.5, h * 0.5 + gap), bs)
		var fill: float = clampf(_phase() / maxf(get_warn_s(), 0.001), 0.0, 1.0)
		draw_rect(bar.grow(1.0), dark)
		draw_rect(bar, _color("tarjeta_base", "#221e46"))
		draw_rect(Rect2(bar.position, Vector2(bs.x * fill, bs.y)), _color("blanco", "#f2f2fa"))
		var text: String = String(_draw_value("warn_text", ""))
		if text != "":
			var fs: int = int(_draw_value("font_size", 12))
			draw_string(ThemeDB.fallback_font, Vector2(bar.position.x, bar.end.y + float(fs) + 2.0), text,
				HORIZONTAL_ALIGNMENT_CENTER, bs.x, fs, _color("blanco", "#f2f2fa"))


func _load_data() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not parsed is Dictionary:
		push_error("UploadCloud: no se pudo leer '%s'." % data_path)
		return false
	var d: Dictionary = parsed
	center_y_px = float(d["center_y_px"])
	var bs: Array = d["body_size"]
	body_size = Vector2(float(bs[0]), float(bs[1]))
	interval_s = float(d["interval_s"])
	warn_s = float(d["warn_s"])
	offset_s = float(d.get("offset_s", 0.0))
	min_rest_s = float(d.get("min_rest_s", min_rest_s))
	var ps: Array = d["post_size_px"]
	post_size_px = Vector2(float(ps[0]), float(ps[1]))
	fall_speed_px_s = float(d["fall_speed_px_s"])
	fall_range_tiles = int(d["fall_range_tiles"])
	shatter_s = float(d["shatter_s"])
	contact_damage = float(d["contact_damage"])
	stun_s = float(d["stun_s"])
	max_health = float(d["health"])
	deflect_s = float(d.get("deflect_s", deflect_s))
	anim_fps = float(d.get("anim_fps", anim_fps))
	z_index_post = int(d.get("z_index_post", z_index_post))
	damage_flash_s = float(d.get("damage_flash_s", damage_flash_s))
	drops = EnemyHealth.parse_drops(d.get("drops", {}))
	draw_cfg = d.get("draw", {})
	var bar: Array = draw_cfg.get("bar_size_px", [64.0, 8.0])
	draw_cfg["bar_size_v"] = Vector2(float(bar[0]), float(bar[1]))
	return true


## Publicacion, columna punteada del aviso y pedazos (por encima del nivel, coordenadas globales).
class _PostLayer:
	extends Node2D
	var cloud: UploadCloud

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if cloud == null or not is_instance_valid(cloud):
			return
		var cfg: Dictionary = cloud.draw_cfg
		var base: Color = World2ObjectsConfig.color("tarjeta_base", Color("#221e46"))
		var border: Color = World2ObjectsConfig.color("tarjeta_borde", Color("#a9a6f2"))
		if cloud.is_warning():
			var seg: Array = cloud.get_column_segment()
			draw_dashed_line(seg[0], seg[1], World2ObjectsConfig.color("alerta", Color("#ff4a2a")),
				float(cfg.get("column_width_px", 2.0)), float(cfg.get("column_dash_px", 8.0)))
		if cloud.is_post_falling():
			_draw_post(cloud.get_post_rect(), 1.0)
		var sh: Array = cloud.get_shatter()
		if sh.is_empty():
			return
		var c: Vector2 = sh[0]
		var k: float = sh[1]
		var size: Vector2 = cloud.post_size_px
		if sh[2]:
			# Disolucion: la tarjeta se encoge y se apaga.
			var s: Vector2 = size * (1.0 - k)
			_draw_post(Rect2(c - s * 0.5, s), 1.0 - k)
			return
		var n: int = int(cfg.get("shard_count", 5))
		var speed: float = float(cfg.get("shard_speed_px_s", 140.0))
		var t: float = k * cloud.shatter_s
		var piece: Vector2 = size / 3.0
		for i: int in n:
			var ang: float = PI + PI * (float(i) + 0.5) / float(maxi(n, 1))
			var d := Vector2.RIGHT.rotated(ang)
			var p: Vector2 = c + d * speed * t
			var r := Rect2(p - piece * 0.5, piece)
			draw_rect(r, Color(base, 1.0 - k))
			draw_rect(r, Color(border, 1.0 - k), false, 2.0)

	func _draw_post(r: Rect2, alpha: float) -> void:
		if r.size.x <= 0.0:
			return
		var base: Color = World2ObjectsConfig.color("tarjeta_base", Color("#221e46"))
		var border: Color = World2ObjectsConfig.color("tarjeta_borde", Color("#a9a6f2"))
		var grey: Color = World2ObjectsConfig.color("gris", Color("#aeb0d2"))
		var amber: Color = World2ObjectsConfig.color("ambar", Color("#ffa000"))
		draw_rect(r, Color(base, alpha))
		draw_rect(r, Color(border, alpha), false, 2.0)
		# Icono de foto: sol y montana.
		var inner: Rect2 = r.grow(-r.size.x * 0.18)
		draw_circle(inner.position + inner.size * Vector2(0.75, 0.25), inner.size.x * 0.12, Color(amber, alpha))
		draw_colored_polygon(PackedVector2Array([
			inner.position + inner.size * Vector2(0.0, 1.0),
			inner.position + inner.size * Vector2(0.4, 0.4),
			inner.position + inner.size * Vector2(0.65, 0.75),
			inner.position + inner.size * Vector2(0.8, 0.6),
			inner.position + inner.size * Vector2(1.0, 1.0)]), Color(grey, alpha))
