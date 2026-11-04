## Marca de la musica del Nodo Maestro (paso 25 de docs/propuesta-mundo-6.md §9.3,
## 2026-11-04): mientras un MasterNodeMusic esta en el arbol suena mus_boss6
## (ambience de data/audio.json; provisional). MasterNode lo crea al empezar cada fase y
## lo quita en el golpe final (antes de la recompensa), como VendorMusic. No hereda
## de las otras marcas de musica (el ambiente se enlaza por clase). Sin logica.
class_name MasterNodeMusic
extends Node
