## Burbuja de alerta (Mundo 1). docs/mundo-1-notificaciones.md 6.2: "Patrulla de
## lado a lado. Hace dano al contacto. Pulso para aturdir y pasar, o saltar sobre
## ella aturdida." Valores en data/enemies/alert_bubble.json (propuestas A2, A5,
## A6, A7 marcadas alli).
##
## Estados:
## - patrol: va por el suelo y gira en paredes, bordes y el limite de su rango.
##   Dana al contacto por cualquier lado, tambien desde arriba (C7).
## - stunned: el pulso la aturde (stun_duration_s). Quieta, inofensiva y
##   plataforma solida de una via.
## - anticipate: los ultimos anticipation_frames cuadros (a anim_fps) del
##   aturdimiento: avisa de que vuelve a ser peligrosa (A8). Sigue inofensiva y
##   pisable. Al terminar vuelve a patrol y el dano es posible otra vez.
## - popped: muerta (revienta): su vida (health, EnemyHealth) llego a 0 por el
##   laser. Suelta sus drops y el nodo se libera al acabar la animacion.
##
## Vida (decision 2026-10-15): health del JSON (2) o params.health del nivel;
## cada disparo del laser (on_laser_hit) resta su dano y la hace parpadear
## (damage_flash_*). El pulso solo aturde. Pisarla aturdida es solo plataforma:
## el pop por caida de C7 (caer encima a >= pop_speed_threshold_px_s la
## reventaba) queda DESACTIVADO con stomp_pop_enabled = false en el JSON (el
## codigo se conserva por si se recupera).
##
## Tiempo: todo avanza con WorldTime.scaled_delta (el Debug la ralentiza x0,5).
## Capas (project.godot): cuerpo en enemy (no choca con Isak) y mascara world;
## la plataforma esta en world (Isak la pisa). Isak se encuentra con una consulta
## a la capa player. El pulso llega por EventBus.pulse_fired(area) y se comprueba
## con el radio real de la PulseArea (PulseReceiver.pulse_reaches).
## El origen son los pies (abajo-centro), como Isak.
class_name AlertBubble
extends CharacterBody2D

signal state_changed(previous: StringName, current: StringName)
## Kernel: una copia que caza ha visto a Isak y arranca su aceleron (hunt_tiles).
signal hunt_started
## Ha danado a Isak (amount = Sync Rate restado).
signal hit_player(amount: float)
signal stunned
## Muere (revienta): vida a 0 o pop() directo.
signal popped
## Ha recibido `amount` de dano (laser) y le queda `health_left`.
signal damaged(amount: float, health_left: float)

const STATE_PATROL: StringName = &"patrol"
const STATE_STUNNED: StringName = &"stunned"
const STATE_ANTICIPATE: StringName = &"anticipate"
const STATE_POPPED: StringName = &"popped"

const ANIM_IDLE: StringName = &"idle"
const ANIM_STUNNED: StringName = &"stunned"
const ANIM_ANTICIPATE: StringName = &"anticipate"
const ANIM_POP: StringName = &"pop"

const DEFAULT_DATA_PATH: String = "res://data/enemies/alert_bubble.json"
const GROUP: StringName = &"enemy"

## Bits de capa de fisica (nombres en project.godot, [layer_names]).
const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_ENEMY: int = 4
const LAYER_PULSE: int = 8

## Margen alrededor de la burbuja en el que se busca a Isak (px). No es un
## valor de juego: solo tiene que cubrir a Isak de pie sobre la plataforma.
const QUERY_MARGIN_PX: float = 160.0
## Separacion del rayo que detecta el borde respecto al costado del cuerpo (px).
const EDGE_PROBE_INSET_PX: float = 2.0

@export_file("*.json") var data_path: String = DEFAULT_DATA_PATH
## Ancho total del recorrido de patrulla centrado en el punto de aparicion (A7:
## lo fija el nivel). Negativo = valor de data_path.
@export var patrol_range_px: float = -1.0
## Direccion inicial (1 derecha, -1 izquierda).
@export var start_direction: float = 1.0
## Liberar el nodo al acabar la animacion de pop (las pruebas pueden quitarlo).
@export var free_on_pop: bool = true
## Recargas que suelta al morir ({"debug_energy": 25, "sync_rate": 10});
## vacio = seccion drops de data_path. Ver RechargePickup.
@export var drops: Dictionary = {}
## Vida maxima (y al empezar). Negativo = `health` de data_path. Los params del
## nivel (params.health) la cambian tras _ready: vuelve a llenarla.
@export var max_health: float = -1.0:
	set(value):
		max_health = value
		if _health != null and value > 0.0:
			_health.reset(value)

var speed_px_s: float
## Copia de Notificacion del Mundo 6 (2026-11-03, docs/propuesta-mundo-6.md §3.3;
## params.optimized del nivel): OptimizedCopy (x1,25, sin sonido, plata con filo cian
## que destella en el aviso de anticipate). No busca a Isak: la zona sin senal no la
## cambia. Por defecto false: nada cambia.
var optimized: bool = false:
	set(value):
		optimized = value
		if value and _ready_ok:
			apply_optimized.call_deferred()
var gravity: float
var max_fall_speed_px_s: float
## Copia de Notificacion (2026-11-04, ajustes del Mundo 6; params de la copia en la
## seccion optimized de data/world6_objects.json): ACELERON. Cada copy_burst_every_s
## (tiempo del mundo; 0 = nunca, las Burbujas de siempre) se para copy_burst_warn_s
## (aviso: el filo destella) y sale copy_burst_s a copy_burst_scale veces su
## velocidad, sin salir de su patrulla. Solo dana por contacto, como siempre.
var copy_burst_every_s: float = 0.0
var copy_burst_warn_s: float = 0.5
var copy_burst_s: float = 0.6
var copy_burst_scale: float = 2.0
var _burst_t: float = 0.0
## Kernel M1 (2026-11-05, prueba del usuario: los enemigos esperaban): CAZA. Con hunt_tiles > 0 (0 =
## nunca, Caché) y una copia con aceleron, si Isak esta DELANTE (hacia donde va) a <= hunt_tiles en
## horizontal y a <= 2 tiles en vertical, la copia arranca enseguida su aceleron hacia el (aviso del filo y
## salida al doble), sin salir de su patrulla ni girarse; despues sigue con su ciclo.
var hunt_tiles: float = 0.0
var edge_probe_depth_px: float
var contact_damage: float
var body_size: Vector2
var damage_size: Vector2
var damage_center_y: float
var platform_top_px: float
var platform_width_px: float
var platform_thickness_px: float
var stun_duration_s: float
var anim_fps: float
var anticipation_frames: int
var pop_speed_threshold_px_s: float
## Si es false (decision 2026-10-15), caer sobre ella aturdida nunca la revienta.
var stomp_pop_enabled: bool = false
var damage_flash_s: float = 0.3
var damage_flash_period_s: float = 0.08
var damage_flash_alpha: float = 0.35
var pop_bounce_velocity: float
var stomp_tolerance_px: float

## Isak al que afecta. Si es null se busca con una consulta a la capa player
## alrededor de la burbuja y se recuerda (el resto de comprobaciones son
## geometricas con su hitbox, asi no dependen del retraso de un paso de la
## fase ancha de la fisica).
var target: Isak

var _state: StringName = &""
var _direction: float = 1.0
var _origin_x: float = 0.0
var _spawn_position: Vector2 = Vector2.ZERO
## Velocidad en px/s de tiempo del mundo (sin escalar).
var _world_velocity: Vector2 = Vector2.ZERO
var _stun_left: float = 0.0
var _pop_left: float = 0.0
var _has_prev: bool = false
var _prev_target_vy: float = 0.0
var _prev_target_feet_y: float = 0.0
var _ready_ok: bool = false
var _health: EnemyHealth
var _flash_left: float = 0.0
var _query: PhysicsShapeQueryParameters2D
var _opt: OptimizedCopy

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _body_shape: CollisionShape2D = $BodyShape
@onready var _platform: StaticBody2D = $Platform
@onready var _platform_shape: CollisionShape2D = $Platform/CollisionShape2D


func _ready() -> void:
	if not _load_data():
		set_physics_process(false)
		return
	add_to_group(GROUP)
	collision_layer = LAYER_ENEMY
	collision_mask = LAYER_WORLD
	_platform.collision_layer = LAYER_WORLD
	_platform.collision_mask = 0
	add_collision_exception_with(_platform)
	_setup_shapes()
	_direction = 1.0 if start_direction >= 0.0 else -1.0
	_origin_x = global_position.x
	_spawn_position = global_position
	EventBus.pulse_fired.connect(_on_pulse_fired)
	_ready_ok = true
	_change_state(STATE_PATROL)
	if optimized:
		apply_optimized.call_deferred()


func _physics_process(delta: float) -> void:
	step(delta)


## Un paso completo con `delta` real (se escala aqui). Publico para las pruebas.
func step(delta: float) -> void:
	if not _ready_ok:
		return
	var dt: float = WorldTime.scaled_delta(delta)
	_sprite.speed_scale = WorldTime.scale()
	_update_flash(dt)
	if _opt != null:
		_opt.update(dt)
	match _state:
		STATE_PATROL:
			_hunt()
			_move(dt, _direction * speed_px_s * _burst_factor(dt))
			_update_direction()
		STATE_STUNNED, STATE_ANTICIPATE:
			_move(dt, 0.0)
			_stun_left -= dt
			if _stun_left <= 0.0:
				_change_state(STATE_PATROL)
			elif _state == STATE_STUNNED and _stun_left <= get_anticipation_s():
				_change_state(STATE_ANTICIPATE)
		STATE_POPPED:
			_pop_left -= dt
			if _pop_left <= 0.0 and free_on_pop:
				queue_free()
			return
	_check_player(delta)


# --- Copia optimizada (Mundo 6) ---

## Aplica OptimizedCopy una sola vez (tras los params del nivel). Publico para las pruebas.
func apply_optimized() -> void:
	if _opt != null or not _ready_ok or not optimized:
		return
	_opt = OptimizedCopy.attach(self, "alert_bubble")


func get_optimized_copy() -> OptimizedCopy:
	return _opt


## No se dibuja el filo reventada.
func is_copy_drawn() -> bool:
	return _state != STATE_POPPED


## La copia avisa (el filo destella): fin del aturdimiento o antes del aceleron.
func is_copy_warning() -> bool:
	return _state == STATE_ANTICIPATE or (_state == STATE_PATROL and is_burst_warning())


## Parada de aviso del aceleron (copia con copy_burst_every_s > 0).
func is_burst_warning() -> bool:
	if _opt == null or copy_burst_every_s <= 0.0:
		return false
	var at: float = copy_burst_every_s - copy_burst_s
	return _burst_t >= at - copy_burst_warn_s and _burst_t < at


## En pleno aceleron.
func is_bursting() -> bool:
	return _opt != null and copy_burst_every_s > 0.0 and _burst_t >= copy_burst_every_s - copy_burst_s


## Kernel: caza (hunt_tiles). Con Isak delante adelanta el aceleron si esta en crucero.
func _hunt() -> void:
	if hunt_tiles <= 0.0 or _opt == null or copy_burst_every_s <= 0.0:
		return
	var isak: Isak = _find_player()
	if isak == null or isak.is_dead():
		return
	var dx: float = isak.global_position.x - global_position.x
	if absf(dx) > hunt_tiles * 64.0 or absf(isak.global_position.y - global_position.y) > 128.0:
		return
	if signf(dx) != signf(_direction):
		return
	var at: float = copy_burst_every_s - copy_burst_s
	if _burst_t < at - copy_burst_warn_s:
		_burst_t = at - copy_burst_warn_s
		hunt_started.emit()


func _burst_factor(dt: float) -> float:
	if _opt == null or copy_burst_every_s <= 0.0:
		return 1.0
	_burst_t = fmod(_burst_t + dt, maxf(copy_burst_every_s, copy_burst_s + copy_burst_warn_s + 0.1))
	if is_burst_warning():
		return 0.0
	return copy_burst_scale if is_bursting() else 1.0


# --- Consultas ---

func get_state() -> StringName:
	return _state


## Ayuda de Eco (HelpCatalog.is_help_live): lo destruido no ayuda; reventada, no.
func is_help_available() -> bool:
	return _state != STATE_POPPED


## Verdadero si tocarla hace dano (solo patrullando).
func is_dangerous() -> bool:
	return _state == STATE_PATROL


## Verdadero si es una plataforma solida de una via (aturdida o avisando).
func is_platform() -> bool:
	return _state == STATE_STUNNED or _state == STATE_ANTICIPATE


## En combate (regeneracion pasiva de Sync 5, PassiveRegen): patrullando, sin
## aturdir ni reventar.
func is_combat_active() -> bool:
	return _ready_ok and _state == STATE_PATROL


func is_stunned() -> bool:
	return is_platform()


func get_direction() -> float:
	return _direction


## Segundos de tiempo del mundo que quedan de aturdimiento (aviso incluido).
func get_stun_left() -> float:
	return _stun_left


## Duracion de la anticipacion (fin del aturdimiento): cuadros / fps.
func get_anticipation_s() -> float:
	return float(anticipation_frames) / anim_fps


## Y global de la superficie de la plataforma.
func get_platform_top_y() -> float:
	return global_position.y - platform_top_px


## Zona de dano en coordenadas globales.
func get_damage_rect() -> Rect2:
	return Rect2(global_position + Vector2(-damage_size.x * 0.5, damage_center_y - damage_size.y * 0.5), damage_size)


## Cuerpo visible en coordenadas globales (lo que alcanza el pulso).
func get_body_rect() -> Rect2:
	return Rect2(global_position + Vector2(-body_size.x * 0.5, -body_size.y), body_size)


func get_animation() -> StringName:
	return _sprite.animation


## Vida actual (0 = muerta).
func get_health() -> float:
	return _health.health if _health != null else 0.0


func get_max_health() -> float:
	return _health.max_health if _health != null else 0.0


## Verdadero mientras parpadea por un golpe recibido.
func is_flashing() -> bool:
	return _flash_left > 0.0


# --- Acciones ---

## Interfaz del laser (LaserProjectile): recibe `damage` de `source`.
func on_laser_hit(damage: float, _source: Node) -> void:
	take_damage(damage)


## Resta vida (parpadeo); al llegar a 0 muere (pop) y suelta sus drops.
## Verdadero si el golpe cuenta (no estaba muerta).
func take_damage(amount: float) -> bool:
	if not _ready_ok or _state == STATE_POPPED or amount <= 0.0:
		return false
	var dies: bool = _health.take_damage(amount)
	_flash_left = damage_flash_s
	damaged.emit(amount, _health.health)
	if dies:
		pop()
	return true

## Aturde (o reinicia el aturdimiento) stun_duration_s x `duration_scale`. Sin
## efecto si ya ha reventado. El pulso pasa el multiplicador de las mejoras (Pulso 3,
## GameState.get_pulse_stun_multiplier); el aviso final no cambia.
func stun(duration_scale: float = 1.0) -> void:
	if _state == STATE_POPPED:
		return
	_stun_left = stun_duration_s * maxf(duration_scale, 0.0)
	_change_state(STATE_STUNNED)
	stunned.emit()


## Comprueba si el pulso (`area`, con un CircleShape2D) la alcanza y la aturde.
## Con el Pulso 5 (Pulso de retorno) da energia una vez por intento («+4»).
func receive_pulse(area: Area2D) -> bool:
	if _state == STATE_POPPED or not PulseReceiver.pulse_reaches(area, get_body_rect()):
		return false
	stun(GameState.get_pulse_stun_multiplier())
	if GameState.claim_pulse_return(self) > 0.0:
		UpgradeFx.spawn(get_parent(), UpgradeFx.ENERGY_RETURN, get_body_rect().get_center())
	return true


## Vuelve a su punto de aparicion patrullando, sin aturdimiento (reaparicion de
## Isak, LevelRunner). Sin efecto si ha reventado (sigue reventada).
func reset_patrol() -> void:
	if not _ready_ok or _state == STATE_POPPED:
		return
	global_position = _spawn_position
	velocity = Vector2.ZERO
	_world_velocity = Vector2.ZERO
	_direction = 1.0 if start_direction >= 0.0 else -1.0
	_has_prev = false
	_burst_t = 0.0
	if _opt != null:
		_opt.reset()
	_change_state(STATE_PATROL)


## Muere (revienta), suelta sus drops y hace rebotar a `bouncer` (si lo hay).
func pop(bouncer: Isak = null) -> void:
	if _state == STATE_POPPED:
		return
	_flash_left = 0.0
	_sprite.self_modulate.a = 1.0
	_change_state(STATE_POPPED)
	if bouncer != null:
		bouncer.velocity.y = pop_bounce_velocity
	popped.emit()
	EventBus.enemy_defeated.emit(self)
	RechargePickup.spawn_drops(get_parent(), global_position, drops)


# --- Interno ---

func _change_state(next: StringName) -> void:
	var previous: StringName = _state
	_state = next
	_platform_shape.disabled = not is_platform()
	match next:
		STATE_PATROL:
			_stun_left = 0.0
			_play(ANIM_IDLE)
		STATE_STUNNED:
			_world_velocity.x = 0.0
			_play(ANIM_STUNNED)
		STATE_ANTICIPATE:
			_play(ANIM_ANTICIPATE)
		STATE_POPPED:
			_body_shape.disabled = true
			_pop_left = _anim_length(ANIM_POP)
			_play(ANIM_POP)
	state_changed.emit(previous, next)


func _play(anim: StringName) -> void:
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(anim):
		_sprite.play(anim)
		_sprite.set_frame_and_progress(0, 0.0)


func _anim_length(anim: StringName) -> float:
	var frames: SpriteFrames = _sprite.sprite_frames
	if frames == null or not frames.has_animation(anim):
		return 0.0
	return float(frames.get_frame_count(anim)) / frames.get_animation_speed(anim)


## Mueve con velocidad en tiempo del mundo; move_and_slide usa el delta real,
## asi que la velocidad se escala al moverse y no se guarda escalada.
func _move(dt: float, vx: float) -> void:
	_world_velocity.x = vx
	_world_velocity.y = minf(_world_velocity.y + gravity * dt, max_fall_speed_px_s)
	velocity = _world_velocity * WorldTime.scale()
	move_and_slide()
	if is_on_floor() or is_on_ceiling():
		_world_velocity.y = 0.0


func _update_direction() -> void:
	var turn: bool = false
	if is_on_wall() and signf(get_wall_normal().x) == -_direction:
		turn = true
	elif is_on_floor() and _at_edge():
		turn = true
	var half: float = _range() * 0.5
	if half > 0.0:
		if _direction > 0.0 and global_position.x >= _origin_x + half:
			turn = true
		elif _direction < 0.0 and global_position.x <= _origin_x - half:
			turn = true
	if turn:
		_direction = -_direction


func _range() -> float:
	return patrol_range_px


func _at_edge() -> bool:
	var x: float = global_position.x + _direction * (body_size.x * 0.5 + EDGE_PROBE_INSET_PX)
	var params := PhysicsRayQueryParameters2D.create(Vector2(x, global_position.y - EDGE_PROBE_INSET_PX),
		Vector2(x, global_position.y + edge_probe_depth_px), LAYER_WORLD, [get_rid(), _platform.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(params).is_empty()


## Isak recordado o, si no lo hay, el que este en la capa player cerca.
func _find_player() -> Isak:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target
	target = null
	_query.transform = Transform2D(0.0, global_position + Vector2(0.0, -platform_top_px * 0.5))
	for hit: Dictionary in get_world_2d().direct_space_state.intersect_shape(_query, 4):
		var isak := hit.get("collider") as Isak
		if isak != null:
			target = isak
			return isak
	return null


func _check_player(real_delta: float) -> void:
	var isak: Isak = _find_player()
	if isak == null:
		_has_prev = false
		return
	var feet: Vector2 = isak.global_position
	var hurt := Rect2(feet + Vector2(-isak.get_hitbox_size().x * 0.5, -isak.get_hitbox_size().y), isak.get_hitbox_size())
	if is_dangerous():
		if hurt.intersects(get_damage_rect()):
			_hit(isak)
	elif is_platform():
		_check_stomp(isak, hurt, real_delta)
	_has_prev = true
	_prev_target_vy = isak.velocity.y
	_prev_target_feet_y = feet.y


func _hit(isak: Isak) -> void:
	var direction: float = signf(isak.global_position.x - global_position.x)
	if is_zero_approx(direction):
		direction = -isak.facing
	if not isak.take_hit(direction):
		return
	GameState.apply_enemy_damage(contact_damage)
	hit_player.emit(GameState.scaled_enemy_damage(contact_damage))


## C7 (DESACTIVADO desde 2026-10-15, stomp_pop_enabled false: pisarla nunca la
## revienta). Caer encima con velocidad vertical >= umbral la reventaba. Cubre los dos
## ordenes de paso: Isak a punto de aterrizar en este paso (prediccion con su
## velocidad) o ya apoyado (velocidad del paso anterior, antes de que el
## aterrizaje la pusiera a 0). Solo si venia de arriba (una via).
func _check_stomp(isak: Isak, hurt: Rect2, real_delta: float) -> void:
	if not stomp_pop_enabled:
		return
	var half: float = platform_width_px * 0.5
	if hurt.end.x <= global_position.x - half or hurt.position.x >= global_position.x + half:
		return
	var top: float = get_platform_top_y()
	var feet_y: float = isak.global_position.y
	var from_above: bool = not _has_prev or _prev_target_feet_y <= top + stomp_tolerance_px
	var reaches: bool = feet_y + maxf(isak.velocity.y, 0.0) * real_delta >= top - stomp_tolerance_px
	if not from_above or not reaches or feet_y > top + stomp_tolerance_px:
		return
	var impact: float = isak.velocity.y
	if _has_prev:
		impact = maxf(impact, _prev_target_vy)
	if impact >= pop_speed_threshold_px_s:
		pop(isak)


## Parpadeo tras recibir dano (tiempo del mundo).
func _update_flash(dt: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left = maxf(_flash_left - dt, 0.0)
	var dim: bool = _flash_left > 0.0 and fmod(_flash_left, damage_flash_period_s) < damage_flash_period_s * 0.5
	_sprite.self_modulate.a = damage_flash_alpha if dim else 1.0


func _on_pulse_fired(area: Area2D) -> void:
	receive_pulse(area)


func _setup_shapes() -> void:
	var body := RectangleShape2D.new()
	body.size = body_size
	_body_shape.shape = body
	_body_shape.position = Vector2(0.0, -body_size.y * 0.5)
	var plank := RectangleShape2D.new()
	plank.size = Vector2(platform_width_px, platform_thickness_px)
	_platform_shape.shape = plank
	_platform_shape.one_way_collision = true
	_platform_shape.position = Vector2(0.0, -platform_top_px + platform_thickness_px * 0.5)
	_platform_shape.disabled = true
	var area := RectangleShape2D.new()
	area.size = Vector2(maxf(body_size.x, platform_width_px) + 2.0 * QUERY_MARGIN_PX,
		platform_top_px + 2.0 * QUERY_MARGIN_PX)
	_query = PhysicsShapeQueryParameters2D.new()
	_query.shape = area
	_query.collision_mask = LAYER_PLAYER
	_query.collide_with_bodies = true
	_query.collide_with_areas = false


func _load_data() -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not parsed is Dictionary:
		push_error("AlertBubble: no se pudo leer '%s'." % data_path)
		return false
	var d: Dictionary = parsed
	speed_px_s = float(d["patrol_speed_px_s"])
	if patrol_range_px < 0.0:
		patrol_range_px = float(d["patrol_range_px"])
	gravity = float(d["gravity"])
	max_fall_speed_px_s = float(d["max_fall_speed_px_s"])
	edge_probe_depth_px = float(d["edge_probe_depth_px"])
	contact_damage = float(d["contact_damage"])
	body_size = Vector2(float(d["body_size"][0]), float(d["body_size"][1]))
	damage_size = Vector2(float(d["damage_size"][0]), float(d["damage_size"][1]))
	damage_center_y = float(d["damage_center_y"])
	platform_top_px = float(d["platform_top_px"])
	platform_width_px = float(d["platform_width_px"])
	platform_thickness_px = float(d["platform_thickness_px"])
	stun_duration_s = float(d["stun_duration_s"])
	anim_fps = float(d["anim_fps"])
	anticipation_frames = int(d["anticipation_frames"])
	pop_speed_threshold_px_s = float(d["pop_speed_threshold_px_s"])
	pop_bounce_velocity = float(d["pop_bounce_velocity"])
	stomp_tolerance_px = float(d["stomp_tolerance_px"])
	stomp_pop_enabled = bool(d.get("stomp_pop_enabled", false))
	damage_flash_s = float(d.get("damage_flash_s", damage_flash_s))
	damage_flash_alpha = float(d.get("damage_flash_alpha", damage_flash_alpha))
	damage_flash_period_s = maxf(float(d.get("damage_flash_period_s", damage_flash_period_s)), 0.001)
	if max_health <= 0.0:
		max_health = float(d["health"])
	_health = EnemyHealth.new(max_health)
	if drops.is_empty():
		drops = EnemyHealth.parse_drops(d.get("drops", {}))
	var frames: SpriteFrames = load(String(d["sprites"]["frames_resource"])) as SpriteFrames
	if frames != null:
		_sprite.sprite_frames = frames
	return true
