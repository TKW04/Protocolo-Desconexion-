## Refresco (refresh_spinner): rueda de carga de «deslizar para refrescar» del Mundo 2 en Kernel
## (2026-11-12; comportamiento y valores en data/enemies/refresh_spinner.json). Flota quieta sobre los
## pies de su celda E y arrastra su BANDA (band_tiles celdas hacia direction, band_rows filas desde la
## de sus pies hacia arriba). Reloj libre desde el inicio del nivel (como el Comentarista):
## ciclo = (tiempo del mundo - offset_s) mod interval_s; 0 = empieza el aviso.
## Estados: rest -> warn (warn_s: la banda se perfila con flechas y «Actualizando…») -> push (push_s:
## la banda se arrastra; una vez por refresco golpea a Isak si la corta) -> rest. stunned (pulso: no
## refresca; el reloj sigue) y defeated (laser: vida health). Tiempo del mundo. Origen: pies de su celda E.
class_name RefreshSpinner
extends Node2D

signal state_changed(previous: StringName, current: StringName)
signal warn_started
signal push_started
signal hit_player(amount: float)
signal stunned
signal damaged(amount: float, health_left: float)
signal defeated
signal deflected

const STATE_REST: StringName = &"rest"
const STATE_WARN: StringName = &"warn"
const STATE_PUSH: StringName = &"push"
const STATE_STUNNED: StringName = &"stunned"
const STATE_DEFEATED: StringName = &"defeated"

const DEFAULT_DATA_PATH: String = "res://data/enemies/refresh_spinner.json"
const GROUP: StringName = &"enemy"
const TYPE_GROUP: StringName = &"refresh_spinner"
const LAYER_WORLD: int = 1
const LAYER_ENEMY: int = 4
const TILE: float = 64.0

@export var data_path: String = DEFAULT_DATA_PATH

var center_y_px: float = 32.0
var body_size: Vector2 = Vector2(48.0, 48.0)
var band_tiles: int = 6
var band_rows: int = 2
var direction: int = 1:
	set(value):
		direction = -1 if value < 0 else 1
var interval_s: float = 3.0
var warn_s: float = 0.8
var push_s: float = 0.5
var offset_s: float = 0.0:
	set(value):
		offset_s = maxf(value, 0.0)
var min_rest_s: float = 0.25
var contact_damage: float = 10.0
var stun_s: float = 3.0
var deflect_s: float = 0.25
var anim_fps: float = 12.0
var z_index_band: int = 39
var damage_flash_s: float = 0.3
var drops: Dictionary = {}
## Dibujo provisional por codigo (claves opcionales del JSON).
var spin_rest_turns_s: float = 0.5
var spin_warn_turns_s: float = 3.0
var wheel_radius_px: float = 18.0
var wheel_width_px: float = 6.0
var stripe_speed_px_s: float = 240.0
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

## Isak al que empuja (si es null se busca en el nivel).
var target: Isak

var _state: StringName = &""
var _state_t: float = 0.0
## Tiempo del mundo desde el inicio del nivel (el reloj del ciclo).
var _clock: float = 0.0
var _spin: float = 0.0
var _stun_left: float = 0.0
var _deflect_left: float = 0.0
var _flash_left: float = 0.0
var _hit_done: bool = false
var _pushes: int = 0
var _hits: int = 0
var _ready_ok: bool = false
var _health: EnemyHealth
var _body: StaticBody2D
var _band_layer: Node2D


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
	_band_layer = _BandLayer.new()
	_band_layer.name = "Band"
	(_band_layer as _BandLayer).spinner = self
	_band_layer.top_level = true
	_band_layer.z_as_relative = false
	_band_layer.z_index = z_index_band
	add_child(_band_layer)
	EventBus.pulse_fired.connect(_on_pulse_fired)
	_ready_ok = true
	_change_state(_phase_state())


func _physics_process(delta: float) -> void:
	step(delta)


## Un paso con `delta` real (se escala aqui). Publico para las pruebas.
func step(delta: float) -> void:
	if not _ready_ok:
		return
	var dt: float = WorldTime.scaled_delta(delta)
	_state_t += dt
	_deflect_left = maxf(_deflect_left - dt, 0.0)
	_flash_left = maxf(_flash_left - dt, 0.0)
	if _state == STATE_DEFEATED:
		queue_redraw()
		return
	_clock += dt
	match _state:
		STATE_STUNNED:
			_stun_left -= dt
			if _stun_left <= 0.0:
				_stun_left = 0.0
				# El refresco a medias se pierde: espera al ciclo siguiente.
				var next: StringName = _phase_state()
				_change_state(STATE_REST if next == STATE_PUSH else next)
		_:
			var next: StringName = _phase_state()
			if next != _state:
				if next == STATE_PUSH and _state != STATE_WARN:
					next = STATE_REST
				if next != _state:
					_change_state(next)
					if next == STATE_WARN:
						warn_started.emit()
					elif next == STATE_PUSH:
						_hit_done = false
						_pushes += 1
						push_started.emit()
			if _state == STATE_PUSH and not _hit_done:
				_try_hit()
	var turns: float = spin_warn_turns_s if _state == STATE_WARN else spin_rest_turns_s
	if _state != STATE_STUNNED:
		_spin = fposmod(_spin + turns * TAU * dt, TAU)
	queue_redraw()


# --- Consultas ---

func get_state() -> StringName:
	return _state


## Ciclo: interval_s, o lo minimo para avisar, refrescar y reposar.
func get_interval_s() -> float:
	return maxf(interval_s, warn_s + push_s + min_rest_s)


func get_warn_s() -> float:
	return warn_s


func get_push_s() -> float:
	return push_s


## Tiempo dentro del ciclo (0 = empieza el aviso); -1 derrotado.
func get_cycle_time() -> float:
	if _state == STATE_DEFEATED:
		return -1.0
	return fposmod(_clock - offset_s, get_interval_s())


func is_warning() -> bool:
	return _state == STATE_WARN


func is_pushing() -> bool:
	return _state == STATE_PUSH


func is_stunned() -> bool:
	return _state == STATE_STUNNED


func is_defeated() -> bool:
	return _state == STATE_DEFEATED


## El cuerpo no dana al contacto: solo el refresco de la banda.
func is_dangerous() -> bool:
	return false


func is_help_available() -> bool:
	return _state != STATE_DEFEATED


func is_laser_vulnerable() -> bool:
	return _state != STATE_DEFEATED


## Segundos hasta que empieza el refresco (0 si no avisa).
func get_warn_left() -> float:
	if _state != STATE_WARN:
		return 0.0
	return maxf(warn_s - get_cycle_time(), 0.0)


## Banda (global): band_tiles celdas tras la suya hacia direction, band_rows filas desde sus pies.
func get_band_rect() -> Rect2:
	var feet: Vector2 = global_position
	var near_x: float = feet.x + float(direction) * TILE * 0.5
	var far_x: float = near_x + float(direction) * float(band_tiles) * TILE
	var h: float = float(band_rows) * TILE
	return Rect2(minf(near_x, far_x), feet.y - h, absf(far_x - near_x), h)


func get_health() -> float:
	return _health.health if _health != null else 0.0


func get_center() -> Vector2:
	return global_position + Vector2(0.0, -center_y_px)


func get_body_rect() -> Rect2:
	return Rect2(get_center() - body_size * 0.5, body_size)


func get_push_count() -> int:
	return _pushes


func get_hit_count() -> int:
	return _hits


## Rotacion actual de la rueda (dibujo).
func get_spin() -> float:
	return _spin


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


## Aturde stun_s x `duration_scale`: no refresca mientras (el reloj sigue).
func stun(duration_scale: float = 1.0) -> void:
	if not _ready_ok or _state == STATE_DEFEATED:
		return
	_stun_left = stun_s * maxf(duration_scale, 0.0)
	_change_state(STATE_STUNNED)
	stunned.emit()


func receive_pulse(area: Area2D) -> bool:
	if _state == STATE_DEFEATED or not PulseReceiver.pulse_reaches(area, get_body_rect()):
		return false
	stun(GameState.get_pulse_stun_multiplier())
	if GameState.claim_pulse_return(self) > 0.0:
		UpgradeFx.spawn(get_parent(), UpgradeFx.ENERGY_RETURN, get_center())
	return true


## Estado inicial (reaparicion de Isak): sin aturdir, vida llena; el reloj sigue libre.
func reset_patrol() -> void:
	if not _ready_ok:
		return
	_stun_left = 0.0
	_flash_left = 0.0
	_health.reset(max_health)
	if _state != STATE_DEFEATED:
		var next: StringName = _phase_state()
		_change_state(STATE_REST if next == STATE_PUSH else next)
	queue_redraw()


# --- Interno ---

## Estado que toca por la fase del reloj.
func _phase_state() -> StringName:
	var t: float = get_cycle_time()
	if t < warn_s:
		return STATE_WARN
	if t < warn_s + push_s:
		return STATE_PUSH
	return STATE_REST


func _change_state(next: StringName) -> void:
	var previous: StringName = _state
	_state = next
	_state_t = 0.0
	if previous != next:
		state_changed.emit(previous, next)


func _try_hit() -> void:
	var isak: Isak = _find_player()
	if isak == null or isak.is_dead():
		return
	if not LevelLookup.isak_body_rect(isak).intersects(get_band_rect()):
		return
	if isak.take_hit(float(direction)):
		GameState.apply_enemy_damage(contact_damage)
		_hit_done = true
		_hits += 1
		hit_player.emit(contact_damage)


func _defeat() -> void:
	_stun_left = 0.0
	_change_state(STATE_DEFEATED)
	_body.collision_layer = 0
	defeated.emit()
	EventBus.enemy_defeated.emit(self)
	RechargePickup.spawn_drops(get_parent() if get_parent() != null else self, get_center(), drops)


func _find_player() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = LevelLookup.find_isak(self)
	return target


func _on_pulse_fired(area: Area2D) -> void:
	receive_pulse(area)


# --- Dibujo (provisional por codigo, colores de mundo2.gpl) ---

func _draw() -> void:
	if _state == STATE_DEFEATED:
		_draw_sparks()
		return
	var center := Vector2(0.0, -center_y_px)
	var alpha: float = 1.0
	if _flash_left > 0.0 and int(floor(_flash_left * 25.0)) % 2 == 0:
		alpha = 0.45
	var stunned_now: bool = _state == STATE_STUNNED
	var arc_col: Color = Palette.GRIS if stunned_now else Palette.MAGENTA
	var shade_col: Color = Palette.GRIS_SOMBRA if stunned_now else Palette.MAGENTA_SOMBRA
	var r: float = minf(body_size.x, body_size.y) * 0.5
	draw_circle(center, r, Color(Palette.FEED_NOCHE, alpha))
	draw_circle(center, r - 2.0, Color(Palette.TARJETA_BASE, alpha))
	var start: float = _spin
	var end: float = _spin + TAU * 0.75
	draw_arc(center + Vector2(1.0, 2.0), wheel_radius_px, start, end, 24, Color(shade_col, alpha), wheel_width_px)
	draw_arc(center, wheel_radius_px, start, end, 24, Color(arc_col, alpha), wheel_width_px)
	# Flecha de «refrescar» en la punta del arco.
	var tip: Vector2 = center + Vector2.from_angle(end) * wheel_radius_px
	var tangent: Vector2 = Vector2.from_angle(end + PI * 0.5)
	var normal: Vector2 = Vector2.from_angle(end)
	var a: float = wheel_width_px
	draw_colored_polygon(PackedVector2Array([tip + tangent * a * 1.2, tip + normal * a, tip - normal * a]),
		Color(arc_col, alpha))


func _draw_sparks() -> void:
	var k: float = clampf(_state_t / maxf(damage_flash_s * 2.0, 0.01), 0.0, 1.0)
	if k >= 1.0:
		return
	var center := Vector2(0.0, -center_y_px)
	var n: int = 8
	for i: int in n:
		var dir: Vector2 = Vector2.from_angle(TAU * float(i) / float(n) + _spin)
		var p0: Vector2 = center + dir * wheel_radius_px * (0.5 + k)
		var p1: Vector2 = p0 + dir * wheel_width_px
		draw_line(p0, p1, Color(Palette.MAGENTA if i % 2 == 0 else Palette.BLANCO, 1.0 - k), 2.0)


func _load_data() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not parsed is Dictionary:
		push_error("RefreshSpinner: no se pudo leer '%s'." % data_path)
		return false
	var d: Dictionary = parsed
	var params: Dictionary = get_meta(&"params", {})
	center_y_px = float(d.get("center_y_px", center_y_px))
	var bs: Array = d.get("body_size", [body_size.x, body_size.y])
	body_size = Vector2(float(bs[0]), float(bs[1]))
	if not params.has("band_tiles"):
		band_tiles = int(d["band_tiles"])
	band_rows = int(d.get("band_rows", band_rows))
	if not params.has("direction"):
		direction = int(d.get("direction", direction))
	if not params.has("interval_s"):
		interval_s = float(d["interval_s"])
	if not params.has("warn_s"):
		warn_s = float(d["warn_s"])
	if not params.has("push_s"):
		push_s = float(d["push_s"])
	if not params.has("offset_s"):
		offset_s = float(d.get("offset_s", offset_s))
	min_rest_s = float(d.get("min_rest_s", min_rest_s))
	contact_damage = float(d["contact_damage"])
	stun_s = float(d["stun_s"])
	if not params.has("health"):
		max_health = float(d["health"])
	deflect_s = float(d.get("deflect_s", deflect_s))
	anim_fps = float(d.get("anim_fps", anim_fps))
	z_index_band = int(d.get("z_index_band", z_index_band))
	damage_flash_s = float(d.get("damage_flash_s", damage_flash_s))
	drops = EnemyHealth.parse_drops(d.get("drops", {}))
	var art: Dictionary = d.get("draw", {})
	spin_rest_turns_s = float(art.get("spin_rest_turns_s", spin_rest_turns_s))
	spin_warn_turns_s = float(art.get("spin_warn_turns_s", spin_warn_turns_s))
	wheel_radius_px = float(art.get("wheel_radius_px", wheel_radius_px))
	wheel_width_px = float(art.get("wheel_width_px", wheel_width_px))
	stripe_speed_px_s = float(art.get("stripe_speed_px_s", stripe_speed_px_s))
	return true


## Colores de assets/palettes/mundo2.gpl.
class Palette:
	const MAGENTA := Color("#ff5cfa")
	const MAGENTA_SOMBRA := Color("#7a2290")
	const TARJETA_BASE := Color("#221e46")
	const FEED_NOCHE := Color("#0d0b24")
	const BLANCO := Color("#f2f2fa")
	const GRIS := Color("#aeb0d2")
	const GRIS_SOMBRA := Color("#0d0b24")


## Banda del Refresco por encima del nivel: en el aviso, contorno discontinuo magenta con flechas que
## parpadean hacia direction y «Actualizando…»; en el refresco, relleno magenta translucido con rayas
## blancas que se desplazan hacia direction.
class _BandLayer:
	extends Node2D
	var spinner: RefreshSpinner
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += WorldTime.scaled_delta(delta)
		queue_redraw()

	func _draw() -> void:
		if spinner == null or not is_instance_valid(spinner):
			return
		if not (spinner.is_warning() or spinner.is_pushing()):
			return
		var band: Rect2 = spinner.get_band_rect()
		var dir: float = float(spinner.direction)
		var magenta: Color = RefreshSpinner.Palette.MAGENTA
		var white: Color = RefreshSpinner.Palette.BLANCO
		if spinner.is_pushing():
			draw_rect(band, Color(magenta, 0.25))
			var rows: int = 6
			var gap: float = band.size.y / float(rows)
			var seg: float = RefreshSpinner.TILE * 0.5
			var shift: float = fposmod(_t * spinner.stripe_speed_px_s * dir, seg * 2.0)
			for i: int in rows:
				var y: float = band.position.y + gap * (float(i) + 0.5)
				var x: float = band.position.x - seg * 2.0 + shift + (seg if i % 2 == 1 else 0.0)
				while x < band.end.x:
					var x0: float = maxf(x, band.position.x)
					var x1: float = minf(x + seg, band.end.x)
					if x1 > x0:
						draw_line(Vector2(x0, y), Vector2(x1, y), Color(white, 0.7), 2.0)
					x += seg * 2.0
			return
		_dashed_rect(band, magenta, 3.0, 10.0)
		var blink: bool = int(floor(spinner.get_warn_left() * 10.0)) % 2 == 0
		if blink:
			var cy: float = band.get_center().y
			var n: int = 3
			for i: int in n:
				var cx: float = band.position.x + band.size.x * (float(i) + 0.5) / float(n)
				var s: float = RefreshSpinner.TILE * 0.25
				draw_colored_polygon(PackedVector2Array([Vector2(cx + dir * s, cy),
					Vector2(cx - dir * s * 0.5, cy - s), Vector2(cx - dir * s * 0.5, cy + s)]), Color(magenta, 0.8))
		var font: Font = ThemeDB.fallback_font
		var text: String = "Actualizando…"
		var fs: int = 16
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(band.get_center().x - w * 0.5, band.position.y + fs + 4.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, white)

	func _dashed_rect(r: Rect2, col: Color, width: float, dash: float) -> void:
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i: int in 4:
			draw_dashed_line(corners[i], corners[(i + 1) % 4], col, width, dash)
