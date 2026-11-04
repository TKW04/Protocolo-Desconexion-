## Fondo del Mundo 6 «La Nube» (scenes/levels/world6_background.tscn, de
## tools/gen_world6_background.py; segunda parte del paso 7 de docs/propuesta-mundo-6.md,
## 2026-11-03): el mismo World1Background con su JSON (capas horizontales y la capa de racks
## del modo torre) y una clase propia, como World3Background-World5Background, para que el
## audio del Mundo 6 (paso 25) se enlace por ella: el ambiente amb_w6_cloud de
## data/audio.json por esta clase y, fuera de las arenas de jefe (sin nodos del grupo
## «boss»), un CloudMusic hijo para la musica del nivel mus_w6_level.
class_name World6Background
extends World1Background

var _music: CloudMusic


func _ready() -> void:
	super._ready()
	_add_music.call_deferred()


## Musica del nivel (null en las arenas de jefe).
func get_music() -> CloudMusic:
	return _music if _music != null and is_instance_valid(_music) else null


func _add_music() -> void:
	if not is_inside_tree() or not get_tree().get_nodes_in_group(BossBase.GROUP).is_empty():
		return
	_music = CloudMusic.new()
	_music.name = "CloudMusic"
	add_child(_music)
