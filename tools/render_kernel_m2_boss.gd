## Capturas a 1:1 (1280x720) de los ataques nuevos de Autoplay en Kernel (2-bossk, variantes de Kernel,
## 2026-11-10; docs/propuesta-kernel.md §8.1): mira de la pantalla (sigue, se bloquea, rayo y voz de Isak), clones
## que persiguen por la barra (flecha, persiguen, golpe al suelo que los borra), Modo Kernel (rotulo y glitch), arena
## corrupta (cuenta atras, parpadeo final, activa con dos miras) y la ventana «Siguiente en 3-2-1» con su castigo.
## Necesita ventana (no funciona con --headless). Guardado de herramientas.
## Uso: Godot --fixed-fps 60 --path . -s tools/render_kernel_m2_boss.gd [-- carpeta_salida]
## La logica va en tools/render_kernel_m2_boss_node.gd (los scripts -s no pueden nombrar autoloads).
extends SceneTree


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var node: Node = Node.new()
	node.set_script(load("res://tools/render_kernel_m2_boss_node.gd"))
	node.connect(&"finished", func(code: int) -> void: quit(code))
	root.add_child(node)
