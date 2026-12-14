#!/usr/bin/env python3
"""Genera la lista de sonidos para quien hace el audio (2026-11-04).

Escribe docs/lista-sonidos.md y docs/lista-sonidos.csv (UTF-8 con BOM, para Excel) desde
data/audio.json (FUENTE UNICA: bus, bucle, senal de accesibilidad, tiempo, archivos y que senal
dispara cada sonido) y assets/audio/ (estado). Lo que no esta en el JSON (zona, donde y cuando
suena para un humano, duracion orientativa) va en SOUNDS, abajo: un ID nuevo de audio.json sin
entrada aqui es un error (asi la lista no se queda atras).

Estado de cada ID:
  - «Final»: su ID esta en FINAL (anadelo al integrar el definitivo del amigo).
  - «Provisional (script)»: todos sus archivos existen en assets/audio/ (tools/gen_audio_placeholders.py).
  - «Provisional parcial»: solo algunas variantes tienen archivo.
  - «Sin archivo»: ninguno existe (silencio en el juego).

Uso (desde la raiz del repo): python3 tools/gen_sound_list.py [--check]
--check no escribe: sale con 1 si los archivos no coinciden con lo que se generaria.
"""
from __future__ import annotations

import csv
import io
import json
import os
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO_JSON = os.path.join(REPO, "data", "audio.json")
AUDIO_DIR = os.path.join(REPO, "assets", "audio")
MD_PATH = os.path.join(REPO, "docs", "lista-sonidos.md")
CSV_PATH = os.path.join(REPO, "docs", "lista-sonidos.csv")
DATE = "2026-11-10"

# IDs con el sonido definitivo ya integrado en assets/audio/ (ninguno a 2026-11-04).
FINAL: set[str] = set()

ST_FINAL = "Final"
ST_PROV = "Provisional (script)"
ST_PARTIAL = "Provisional parcial"
ST_NONE = "Sin archivo"
ST_PLANNED = "Planeado (sin ID: no suena)"

ZONES = [
    ("isak", "Isak: movimiento, habilidades y combos (todos los mundos)"),
    ("dano", "Daño, vidas y game over"),
    ("obj", "Recogibles y objetos comunes"),
    ("eco", "Eco, ayudas y voces (blips de texto)"),
    ("ui", "UI y menús"),
    ("hub", "Hub"),
    ("w1", "Mundo 1 «Notificaciones» (1-1, 1-2, 1-3)"),
    ("b1", "Jefe del Mundo 1: Alerta Mayor"),
    ("boss", "Jefes: sonidos comunes"),
    ("w2", "Mundo 2 «El Feed» (2-1, 2-2, 2-3)"),
    ("b2", "Jefe del Mundo 2: Autoplay"),
    ("w3", "Mundo 3 «La Vitrina» (3-1, 3-2, 3-3)"),
    ("b3", "Jefe del Mundo 3: La Curadora"),
    ("w4", "Mundo 4 «El Chat» (4-1, 4-2, 4-3)"),
    ("b4", "Jefe del Mundo 4: El Visto"),
    ("w5", "Mundo 5 «La Tienda» (5-1, 5-2, 5-3)"),
    ("b5", "Jefe del Mundo 5: El Vendedor"),
    ("w6", "Mundo 6 «La Nube» (6-1, 6-2, 6-3) y Modo Avión"),
    ("b6", "Jefe del Mundo 6: Nodo Maestro"),
    ("fin", "Jefe final: Isak Optimizado (Caché)"),
    ("mus", "Música y stingers comunes (recuerdos, Eco, fin de nivel)"),
]

# id -> (zona, donde y cuando suena, duracion orientativa)
SOUNDS: dict[str, tuple[str, str, str]] = {
    # Isak
    "sfx_isak_step": ("isak", "Pasos de Isak al andar o correr (cuadros de contacto, solo en el suelo; también en el hub). 4 variantes; muy suaves: se oyen miles de veces", "0,05-0,1 s"),
    "sfx_isak_jump": ("isak", "Isak salta", "0,1-0,15 s"),
    "sfx_isak_land": ("isak", "Isak aterriza tras un salto o una caída", "0,1 s"),
    "sfx_isak_pulse": ("isak", "Pulso de datos (G / X), la acción más usada: cálido, nada agresivo", "0,25-0,35 s"),
    "sfx_isak_laser_fire": ("isak", "Disparo del láser (F / gatillo izquierdo)", "0,2-0,3 s"),
    "sfx_laser_denied": ("isak", "Láser sin energía o en enfriamiento («clic» sordo); en el hub, también cuando una comprobación del acertijo «Actualización» se rechaza", "0,1 s"),
    "sfx_isak_dash": ("isak", "Deslizar (dash, L / B), desde el 1-3: barrido de datos rápido", "0,2-0,25 s"),
    "sfx_dash_denied": ("isak", "El dash no sale (sin energía, enfriamiento o con el Debug); familia de sfx_laser_denied", "0,1 s"),
    "sfx_debug_on": ("isak", "Se activa el Debug (mantener K), desde el 1-2: filtro que se abre", "0,4 s"),
    "sfx_debug_off": ("isak", "Se apaga el Debug (inverso del anterior)", "0,3 s"),
    "sfx_gesture_ground_pound": ("isak", "Golpe al suelo (mantener abajo) al tocar el suelo: impacto + onda; se obtiene en el 2-2", "0,3-0,4 s"),
    "sfx_gesture_pinch": ("isak", "Comprimir (I / RB): Isak se encoge; se obtiene en el 3-2", "0,2 s"),
    "sfx_gesture_unpinch": ("isak", "Isak recupera su tamaño al dejar de comprimir", "0,2 s"),
    "sfx_gesture_shake": ("isak", "Agitar (onda que aturde). SIN USO: Agitar se retiró el 2026-10-28; no hace falta hacerlo", "0,35 s"),
    "sfx_combo_ram": ("isak", "Combinación Embestida (Deslizar + abajo, en el aire): rompe persianas; desde el 5-2", "0,35 s"),
    "sfx_combo_edge": ("isak", "Combinación Filo (Comprimir + Deslizar): cruza ranuras de precios", "0,2 s"),
    "sfx_combo_quake": ("isak", "Combinación Sismo (Comprimir + abajo): onda por todo el suelo visible", "0,5 s"),
    "sfx_combo_denied": ("isak", "Una Combinación que no sale (sin energía, en el suelo…)", "0,15 s"),
    # Daño, vidas
    "sfx_isak_hurt": ("dano", "Isak recibe daño (también el tirón con daño de la tentación del Mundo 5): glitch corto, nunca un grito", "0,25 s"),
    "sfx_isak_death": ("dano", "Isak muere: se pixela y sube en líneas de código; triste, no dramático", "1,2-1,6 s"),
    "sfx_life_lost": ("dano", "Se pierde una vida (un mini teléfono del HUD se apaga)", "0,4 s"),
    "sfx_respawn": ("dano", "Isak reaparece en el punto de sincronización", "0,5-1 s"),
    "sfx_low_sync_alarm": ("dano", "El Sync Rate (vida) baja del 20 %: latido digital suave, una vez", "0,5-1 s"),
    "sfx_rollback": ("dano", "Game over: al llegar al hub Eco aplica el rollback (datos que se rebobinan)", "1-1,5 s"),
    # Recogibles y objetos comunes
    "sfx_checkpoint": ("obj", "Punto de sincronización activado: acorde suave y reconocible", "0,5 s"),
    "sfx_attention_point": ("obj", "Recoger un punto de atención (la moneda del juego)", "0,15 s"),
    "sfx_recharge_pickup": ("obj", "Recoger un drop de energía o de Sync", "0,2 s"),
    "sfx_ability_pickup": ("obj", "Recoger el chip de una habilidad (láser en el 1-1, Debug en el 1-2)", "0,3 s"),
    "sfx_extra_life_pickup": ("obj", "Recoger una vida extra (secretos)", "0,6 s"),
    "sfx_memory_pickup": ("obj", "Recoger un mensaje de secreto (sobre de Mamá o del Abuelito) o el sobre sellado del Nodo Maestro: cálido, caja de música", "0,8 s"),
    "sfx_exit_terminal": ("obj", "Terminal de salida activada con el pulso (fin de cada nivel)", "0,6 s"),
    # Eco y voces
    "sfx_eco_line": ("eco", "Llega una línea de Eco a su cuadro de texto: notificación amable, casi demasiado pulida", "0,3 s"),
    "sfx_help_learned": ("eco", "Ayuda con Q aprendida: ficha nueva del álbum («página» + nota)", "0,3 s"),
    "vox_eco_blip_cache": ("eco", "Blip de máquina de escribir de Eco en acceso Caché (vuelta 1): servicial, limpio. Uno cada 2 letras", "0,03 s"),
    "vox_eco_blip_kernel": ("eco", "Blip de Eco en acceso Kernel (vuelta 2): más insistente", "0,03 s"),
    "vox_eco_blip_raiz": ("eco", "Blip de Eco en acceso Raíz (vuelta 3): seco, más grave", "0,03 s"),
    "vox_calc_blip": ("eco", "Blip de Calc (cuadro LCD): pitido de calculadora", "0,03 s"),
    "vox_notas_blip": ("eco", "Blip de Notas: lápiz o papel suave", "0,03 s"),
    "vox_papelera_blip": ("eco", "Blip de la Papelera (hub y 4-2): grave, melancólica y cálida", "0,03-0,04 s"),
    "vox_boss_eco_filter": ("eco", "Blip de Eco cuando habla a través de un jefe (su blip con el filtro del jefe)", "0,03 s"),
    # UI
    "ui_move": ("ui", "Mover el cursor en el menú de pausa y en la tienda de Calc; no debe saturar al mantener", "0,05 s"),
    "ui_confirm": ("ui", "Aceptar en los menús; también al abrir el menú de pausa", "0,1 s"),
    "ui_back": ("ui", "Volver o cancelar; también al cerrar el menú de pausa", "0,1 s"),
    # Hub
    "amb_hub": ("hub", "Ambiente del hub (el hub NO lleva música, por diseño): aire de cuarto y un zumbido mínimo; aquí sí caben capas cálidas", "bucle 30-60 s"),
    "sfx_save_game": ("hub", "Guardar en Notas: tranquilizador y cálido", "0,6 s"),
    "sfx_calc_purchase": ("hub", "Comprar una mejora en la tienda de Calc: caja registradora honesta (contraste con la del Mundo 5)", "0,5 s"),
    "sfx_trash_recover": ("hub", "Recuperar lo de la Papelera tras un game over: «restaurar» cálido", "0,8 s"),
    "sfx_hub_wallpaper_piece": ("hub", "Se enciende una pieza de la foto del fondo del hub al volver tras vencer a un jefe", "1,5 s"),
    "sfx_hub_update_check": ("hub", "Acertijo «Actualización del sistema» (página 2): una comprobación V1 / V2 / V3 superada", "0,25 s"),
    "sfx_hub_install_bar": ("hub", "Barra de instalación de la actualización del hub", "3 s"),
    "sfx_hub_install": ("hub", "Instalación terminada (destello)", "0,7 s"),
    "sfx_hub_page_slide": ("hub", "Cambio de página del hub (la cámara se desliza)", "0,3 s"),
    "sfx_hub_folder_locked": ("hub", "Carpeta de mundo bloqueada («Sin descargar»)", "0,15 s"),
    "sfx_hub_photo_complete": ("hub", "La foto del fondo del hub queda completa (tras vencer a El Vendedor)", "1 s"),
    "sfx_hub_lock_open": ("hub", "Se abre el candado de la carpeta del Mundo 6", "0,5 s"),
    "sfx_hub_memory_blink_1": ("hub", "Revelación del jefe final: parpadea la pieza 1 (cian) de la foto; una nota del tema del Mundo 1", "0,15-0,3 s"),
    "sfx_hub_memory_blink_2": ("hub", "Revelación del jefe final: pieza 2 (ámbar); una nota del tema del Mundo 2", "0,15-0,3 s"),
    "sfx_hub_memory_blink_3": ("hub", "Revelación del jefe final: pieza 3 (verde ácido); una nota del tema del Mundo 3", "0,15-0,3 s"),
    "sfx_hub_memory_blink_4": ("hub", "Revelación del jefe final: pieza 4 (coral); una nota del tema del Mundo 4", "0,15-0,3 s"),
    "sfx_hub_memory_blink_5": ("hub", "Revelación del jefe final: pieza 5 (blanco); una nota del tema del Mundo 5", "0,15-0,3 s"),
    "sfx_hub_mirror_rise": ("hub", "Revelación del jefe final: sube el espejo en la página 1", "1,2 s"),
    "sfx_hub_mirror_enter": ("hub", "Entrar por el espejo hacia el jefe final", "0,6 s"),
    # Mundo 1
    "sfx_dnd_switch": ("w1", "Interruptor «No molestar» del 1-3 (da Deslizar). Suena también con los que heredan de él: reproductor de pausa (2-2), «Recortar» (3-2), «¿Deshacer escritura?» (4-2)", "0,5 s"),
    "sfx_metronome_tick": ("w1", "Tic del metrónomo (vibración del celular) en cada compás del Tramo 2 y del túnel de alarmas del 1-3 y de la fase 3 de Alerta Mayor. Tic propio: NO va sincronizado con la música", "0,08 s"),
    "sfx_metronome_speedup": ("w1", "El compás del metrónomo se acelera (doble vibración)", "0,3 s"),
    "sfx_blink_warn": ("w1", "Plataforma que parpadea a punto de apagarse (1-3 y Alerta Mayor): 3 pitidos descendentes suaves", "0,75 s"),
    "sfx_pulse_hit_enemy": ("w1", "El pulso aturde a una Burbuja de alerta o a un punto rojo (chispa + «tilín»)", "0,2 s"),
    "sfx_enemy_popped": ("w1", "Burbuja o punto rojo derrotado: notificación que se descarta («pop»)", "0,3 s"),
    "sfx_banner_warn": ("w1", "Banner de spam a punto de barrer su pasillo (1-2, 1-3 y Alerta Mayor)", "0,4-0,6 s"),
    "sfx_alarm_bell_warn": ("w1", "Campana de alarma del túnel del 1-3 a punto de sonar (temblor metálico suave)", "0,3 s"),
    "sfx_alarm_bell_wave": ("w1", "Onda de la campana que baja hasta el suelo (campana amortiguada, no estridente)", "0,5 s"),
    "sfx_warning_aim": ("w1", "Aviso (Kernel): ve a Isak y su mira empieza a seguirlo (zumbido fino que sube)", "0,3 s"),
    "sfx_warning_lock": ("w1", "Aviso (Kernel): la mira se bloquea, va a disparar (pitido doble de alarma)", "0,35 s"),
    "sfx_warning_fire": ("w1", "Aviso (Kernel): dispara el rayo (chasquido eléctrico seco)", "0,2 s"),
    # Alerta Mayor
    "sfx_boss1_intro": ("b1", "Aparece Alerta Mayor (un «99+» que se infla)", "1,5 s"),
    "sfx_boss1_launch": ("b1", "Alerta Mayor lanza Burbujas o hace un barrido (fase 1)", "0,4 s"),
    "sfx_boss1_popup_storm": ("b1", "Lluvia de pop-ups (fase 2)", "0,6 s"),
    "sfx_boss1_clones": ("b1", "Copias del jefe al compás (fase 3)", "0,6 s"),
    "sfx_boss1_kernel_mode": ("b1", "Kernel: Alerta Mayor entra en «Modo Kernel» (cuarta fase; glitch con una alarma grave que se corta)", "1,0-1,5 s"),
    "sfx_boss1_summon": ("b1", "Kernel: Alerta Mayor suelta un Aviso (fase 2; «pop» de notificación con un eco metálico)", "0,4 s"),
    "sfx_boss1_corrupt_tick": ("b1", "Kernel: cuenta atrás de la arena corrupta (3, 2, 1; tic seco, un poco más agudo en el 1)", "0,1 s"),
    "sfx_boss1_corrupt": ("b1", "Kernel: el suelo o la plataforma marcados se corrompen y dañan (chisporroteo de interferencia)", "0,5 s"),
    "amb_boss1_lockscreen": ("b1", "Ambiente de la arena «Pantalla de bloqueo»: relojes y notificaciones flotando; suena en la intro hasta que entra mus_boss1", "bucle 20-40 s"),
    "mus_boss1": ("b1", "Música de Alerta Mayor, de la fase 1 al golpe final", "bucle 60-120 s"),
    # Jefes (común)
    "sfx_boss_phase_change": ("boss", "Cambio de fase de cualquier jefe", "1 s"),
    "sfx_boss_defeat": ("boss", "Jefe vencido: se desarma en píxeles", "2-3 s"),
    "sfx_weak_point_hit": ("boss", "Golpe al punto débil de un jefe: satisfactorio", "0,3 s"),
    "sfx_weak_point_mark": ("boss", "El pulso marca el núcleo del jefe (o refresca la marca)", "0,3 s"),
    "sfx_weak_point_mark_warn": ("boss", "La marca está a punto de caducar (último segundo)", "1 s"),
    "sfx_weak_point_mark_end": ("boss", "La marca caduca y el núcleo se oculta", "0,2 s"),
    # Mundo 2
    "sfx_w2_autoplay_start": ("w2", "Un video en autoplay empieza su clip (aviso del ataque)", "0,1-0,2 s"),
    "sfx_w2_card_crack": ("w2", "Tarjeta frágil pisada: empieza a romperse", "0,1-0,15 s"),
    "sfx_w2_card_break": ("w2", "La tarjeta frágil cae o la rompe el golpe al suelo", "0,3 s"),
    "sfx_w2_story_timer": ("w2", "Historia (plataforma) a punto de desaparecer: contador rápido", "0,15-0,2 s"),
    "sfx_w2_clone_spawn": ("w2", "«Un video más»: nace un clon", "0,2 s"),
    "sfx_w2_commenter_spit": ("w2", "El Comentarista escupe su bocadillo de texto", "0,15 s"),
    "sfx_w2_scroll_speed": ("w2", "Aviso de que el scroll forzado cambia de velocidad o se invierte", "0,2 s"),
    "sfx_w2_clock_skip": ("w2", "El reloj del HUD salta una hora (inquietante, sutil)", "0,3 s"),
    "sfx_w2_edge_hit": ("w2", "Isak toca el borde del scroll (pierde Sync y vuelve a una tarjeta segura)", "0,25 s"),
    "sfx_w2_loop_wrap": ("w2", "La sección en bucle se repite («Solo uno más»)", "0,35 s"),
    "sfx_w2_loading_wall_crack": ("w2", "Muro «Cargando más…»: cada golpe al suelo cercano lo agrieta, y al romperse", "0,2 s"),
    "sfx_w2_pause_player": ("w2", "Reproductor con el botón de pausa (2-2): da el golpe al suelo", "0,4 s"),
    "amb_w2_feed": ("w2", "Ambiente del feed: rumor de videos superpuestos. De reserva: solo suena si falta mus_w2_level", "bucle 20-40 s"),
    "mus_w2_level": ("w2", "Música de los niveles 2-1, 2-2 y 2-3 (bucles cortos que se aceleran)", "bucle 60-120 s"),
    # Autoplay
    "mus_boss2": ("b2", "Música de Autoplay (fragmentos mezclados)", "bucle 60-120 s"),
    "sfx_boss2_intro": ("b2", "Aparece Autoplay", "0,5 s"),
    "sfx_boss2_clip_preview": ("b2", "Miniatura del clip antes de cada ataque (ola, rayos, barrido, cuenta)", "0,1 s"),
    "sfx_boss2_countdown": ("b2", "Tic de la «Cuenta atrás» de la fase 2", "0,1 s"),
    "sfx_boss2_pause": ("b2", "El golpe al suelo sobre el cabezal pausa a Autoplay", "0,25 s"),
    "sfx_boss2_resume": ("b2", "Autoplay vuelve a reproducir", "0,2 s"),
    "sfx_boss2_kernel_mode": ("b2", "Kernel: Autoplay entra en «Modo Kernel» (cuarta fase; glitch de video que se rebobina y se corta)", "1,0-1,5 s"),
    "sfx_boss2_story_warn": ("b2", "Kernel: una Historia de la barra empieza a caducar (el anillo se vacía; «tic» suave de temporizador de Historia)", "0,3 s"),
    "sfx_boss2_story_expire": ("b2", "Kernel: la Historia caduca y desaparece de la barra (chasquido de tarjeta que se cierra)", "0,25 s"),
    "sfx_boss2_rec": ("b2", "Kernel: la pantalla empieza a grabar a Isak (clic de REC con un pitido corto)", "0,3 s"),
    "sfx_boss2_replay": ("b2", "Kernel: la Repetición empieza a moverse (video que se rebobina y arranca)", "0,4 s"),
    "sfx_boss2_upload_warn": ("b2", "Kernel: «Subiendo…» (barra de progreso que se llena, zumbido ascendente)", "1,0 s"),
    "sfx_boss2_upload": ("b2", "Kernel: caen las publicaciones (golpe de varias tarjetas que caen a la vez)", "0,4 s"),
    "sfx_boss2_next_expired": ("b2", "Kernel: la cuenta «Siguiente en 3-2-1» llega a 0 sin pausa y empieza otro video (jingle de autoplay acelerado)", "0,5 s"),
    # Mundo 3
    "sfx_w3_like_collect": ("w3", "Recoger un corazón (like)", "0,1 s"),
    "sfx_w3_like_stolen": ("w3", "El Ladrón de likes roba", "0,2 s"),
    "sfx_w3_thief_swipe": ("w3", "El Ladrón de likes se lanza al zarpazo (Kernel): zarpazo rápido de aire", "0,2 s"),
    "sfx_w3_like_platform": ("w3", "Una plataforma de likes aparece o avisa de que se va", "0,2 s"),
    "sfx_w3_like_source": ("w3", "Una publicación suma likes", "0,2 s"),
    "sfx_w3_like_reset": ("w3", "«Borrar publicaciones» (pulso de espaldas): los likes vuelven a 0", "0,3 s"),
    "sfx_w3_flash_charge": ("w3", "El Influencer bot (y La Curadora) cargan el flash: aviso antes de cegar", "0,6 s"),
    "sfx_w3_flash": ("w3", "El flash que ciega la pantalla", "0,25 s"),
    "sfx_w3_mirror_bounce": ("w3", "El pulso o el láser rebota en un espejo", "0,2 s"),
    "sfx_w3_filter_shimmer": ("w3", "Cerca de un peligro oculto bajo un filtro: golpe corto «desafinado» (el filtro también se ve)", "0,6 s"),
    "sfx_w3_crop_tool": ("w3", "«Recortar» (3-2): se obtiene Comprimir", "0,45 s"),
    "sfx_w3_hunter_turn": ("w3", "El espejo cazador avisa de que va a girar", "0,1 s"),
    "sfx_w3_reflection_spawn": ("w3", "Sale un Reflejo falso", "0,3 s"),
    "sfx_w3_pose_plate": ("w3", "Se pisa una placa de pose o una placa de golpe", "0,1 s"),
    "amb_w3_gallery": ("w3", "Ambiente de la galería: brillo de cristal, flashes lejanos", "bucle 20-40 s"),
    "mus_w3_level": ("w3", "Música de los niveles 3-1, 3-2 y 3-3: alegre, de anuncio", "bucle 60-120 s"),
    # La Curadora
    "mus_boss3": ("b3", "Música de La Curadora", "bucle 60-120 s"),
    "sfx_boss3_intro": ("b3", "Aparece La Curadora", "0,6 s"),
    "sfx_boss3_turn": ("b3", "La Curadora se pone de espaldas (empieza la fase 2)", "0,4 s"),
    "sfx_boss3_frame_close": ("b3", "Aviso del marco que se cierra (fase 3)", "0,5 s"),
    # Mundo 4
    "sfx_w4_typing": ("w4", "«escribiendo…»: aviso de que va a aparecer una burbuja-plataforma (tres toques)", "0,9 s"),
    "sfx_w4_bubble_pop_in": ("w4", "Aparece la burbuja-plataforma", "0,1 s"),
    "sfx_w4_message_deleted": ("w4", "La burbuja-plataforma desaparece («mensaje eliminado»)", "0,25 s"),
    "sfx_w4_seen_freeze": ("w4", "Isak queda congelado (zona «Visto», la ola, el mensaje de El Visto y el «Procesando pago…» de El Vendedor)", "0,4 s"),
    "sfx_w4_seen_break": ("w4", "Isak se libera del congelado", "0,25 s"),
    "sfx_w4_seen_interrupt": ("w4", "Pulso al doble check de una zona «Visto» o al «escribiendo…» del jefe", "0,15 s"),
    "sfx_w4_seen_wave": ("w4", "La ola de «Visto» del 4-3 arranca o se reanuda", "1,2 s"),
    "sfx_w4_troll_shot": ("w4", "El Troll (o el Troll disfrazado) dispara un proyectil de texto", "0,15 s"),
    "sfx_w4_ghost_vanish": ("w4", "El Fantasma se esfuma", "0,35 s"),
    "sfx_w4_ghost_appear": ("w4", "El Fantasma reaparece (detrás de Isak)", "0,35 s"),
    "sfx_w4_lurker_wake": ("w4", "Un acechador del Modo oscuro se delata (unos ojos que se abren)", "0,3 s"),
    "sfx_w4_autocorrect": ("w4", "El autocorrector reescribe una burbuja (cursor que parpadea)", "0,3 s"),
    "sfx_w4_sticker_explode": ("w4", "Un Sticker explota", "0,3 s"),
    "sfx_w4_undo": ("w4", "«¿Deshacer escritura?» (4-2): deshace el muro de texto", "0,6 s"),
    "sfx_w4_typed_wall_erase": ("w4", "El muro de texto se borra", "0,4 s"),
    "sfx_w4_flashlight_on": ("w4", "Se recoge la Linterna (4-1)", "0,3 s"),
    "amb_w4_chat_night": ("w4", "Ambiente del chat de madrugada: tecleo lejano, frío", "bucle 20-40 s"),
    "mus_w4_level": ("w4", "Música de los niveles 4-1, 4-2 y 4-3: melancólica, tecleo como ritmo (se calla al apagarse la ola del 4-3)", "bucle 60-120 s"),
    # El Visto
    "mus_boss4": ("b4", "Música de El Visto", "bucle 60-120 s"),
    "sfx_boss4_intro": ("b4", "Aparece El Visto", "0,55 s"),
    "sfx_boss4_vanish": ("b4", "El Visto se esfuma para reaparecer detrás de Isak (fase 1)", "0,45 s"),
    "sfx_boss4_shield_break": ("b4", "Se rompe el escudo de El Visto (fase 2)", "0,5 s"),
    "sfx_boss4_typing": ("b4", "Cada punto del «escribiendo…» gigante (fase 3)", "0,06 s"),
    "sfx_boss4_send": ("b4", "El Visto envía el mensaje que congela", "0,3 s"),
    # Mundo 5
    "sfx_w5_temptation_pull": ("w5", "Una Oferta empieza a tirar de Isak (tentación)", "0,6 s"),
    "sfx_w5_box_open_good": ("w5", "Caja sorpresa con premio (puntos, energía, fichas, ticket)", "0,2 s"),
    "sfx_w5_box_open_bad": ("w5", "Caja sorpresa con trampa (Suscripción, Oferta, bomba, vacía)", "0,3 s"),
    "sfx_w5_subscription_attach": ("w5", "Una Suscripción se engancha a Isak", "0,2 s"),
    "sfx_w5_subscription_drain": ("w5", "La Suscripción drena un punto (tic por punto)", "0,04 s"),
    "sfx_w5_subscription_cancel": ("w5", "Se cancela la Suscripción", "0,25 s"),
    "sfx_w5_pay": ("w5", "Pagar en la tienda, un atajo o una plataforma del jefe: caja registradora «trucada»", "0,35 s"),
    "sfx_w5_countdown": ("w5", "Tic por segundo de la cuenta regresiva (plataformas y jefe)", "0,05 s"),
    "sfx_w5_shutter_break": ("w5", "La Embestida rompe una persiana", "0,45 s"),
    "sfx_w5_shelf_restock": ("w5", "Una estantería de saldos se repone", "0,2 s"),
    "sfx_w5_shelf_fall": ("w5", "El Sismo tumba una estantería de saldos", "0,5 s"),
    "sfx_w5_terms_accept": ("w5", "Términos y condiciones aceptados", "0,3 s"),
    "sfx_w5_terms_reject": ("w5", "«rechazar» en los Términos", "0,05 s"),
    "sfx_w5_free_trial": ("w5", "«Prueba gratis» del 5-2: se obtiene la Combinación", "0,8 s"),
    "sfx_w5_refund": ("w5", "Devoluciones: se recuperan puntos", "0,5 s"),
    "sfx_w5_wishlist_add": ("w5", "«Añadido al carrito» (lista de deseos)", "0,15-0,2 s"),
    "amb_w5_mall": ("w5", "Ambiente del centro comercial: megafonía sin palabras, carritos", "bucle 30-60 s"),
    "mus_w5_level": ("w5", "Música de los niveles 5-1, 5-2 y 5-3: supermercado alegre y repetitivo", "bucle 60-120 s"),
    # El Vendedor
    "mus_boss5": ("b5", "Música de El Vendedor", "bucle 60-120 s"),
    "sfx_boss5_intro": ("b5", "Aparece El Vendedor", "0,75 s"),
    "sfx_boss5_turn": ("b5", "Aviso de que El Vendedor va a girar", "0,3 s"),
    "sfx_boss5_throw": ("b5", "El Vendedor lanza cajas", "0,3 s"),
    "sfx_boss5_processing": ("b5", "«Procesando pago…» (empieza la devolución)", "1 s"),
    "sfx_boss5_glass_break": ("b5", "Se rompe el escaparate (fase 3)", "0,6 s"),
    # Mundo 6
    "amb_w6_cloud": ("w6", "Ambiente de La Nube: aire limpio, servidores, casi sin vida", "bucle 30-60 s"),
    "mus_w6_level": ("w6", "Música de los niveles 6-1, 6-2 y 6-3: limpia, sin emoción; base sobre la que irían las capas de los mundos 1-5", "bucle 60-120 s"),
    "mus_w6_layer_w1": ("w6", "Capa con el tema del Mundo 1 encima de mus_w6_level dentro de una zona remix del Mundo 1. NO SUENA TODAVÍA (ver limitaciones)", "bucle, mismo tempo y largo que mus_w6_level"),
    "mus_w6_layer_w2": ("w6", "Capa con el tema del Mundo 2 (zona remix del Mundo 2). NO SUENA TODAVÍA", "bucle, mismo tempo y largo que mus_w6_level"),
    "mus_w6_layer_w3": ("w6", "Capa con el tema del Mundo 3 (zona remix del Mundo 3). NO SUENA TODAVÍA", "bucle, mismo tempo y largo que mus_w6_level"),
    "mus_w6_layer_w4": ("w6", "Capa con el tema del Mundo 4 (zona remix del Mundo 4). NO SUENA TODAVÍA", "bucle, mismo tempo y largo que mus_w6_level"),
    "mus_w6_layer_w5": ("w6", "Capa con el tema del Mundo 5 (zona remix del Mundo 5). NO SUENA TODAVÍA", "bucle, mismo tempo y largo que mus_w6_level"),
    "sfx_w6_node_pulse": ("w6", "Un nodo de servidor lanza su onda de datos", "0,4 s"),
    "sfx_w6_node_off": ("w6", "Un nodo de servidor queda desconectado", "0,35 s"),
    "sfx_w6_session_tick": ("w6", "Una sesión empieza su cuenta atrás", "0,05 s"),
    "sfx_w6_session_closed": ("w6", "Se cierra una sesión", "0,2 s"),
    "sfx_w6_protocol_slot": ("w6", "Terminal del Protocolo (fin del 6-3): se llena una de las cinco ranuras", "0,2 s"),
    "sfx_w6_airplane_ready": ("w6", "Un interruptor de Modo Avión vuelve a estar listo (y, en el jefe final, el aparato que toca se arma)", "0,2 s"),
    "sfx_w6_airplane_on": ("w6", "Modo Avión: se abre la zona sin señal (6 s)", "0,3 s"),
    "sfx_w6_airplane_tick": ("w6", "Cada segundo de la zona sin señal", "0,05 s"),
    "sfx_w6_airplane_off": ("w6", "Se cierra la zona sin señal", "0,3 s"),
    # Nodo Maestro
    "mus_boss6": ("b6", "Música del Nodo Maestro", "bucle 60-120 s"),
    "sfx_boss6_window_open": ("b6", "Se abre la ventana de ataque (tono ascendente de tres notas, único de la ventana)", "0,35 s"),
    "sfx_boss6_window_tick": ("b6", "Cada segundo de la cuenta de la ventana (también la del «Recalculando» del jefe final)", "0,05 s"),
    "sfx_boss6_window_close": ("b6", "Se cierra la ventana de ataque", "0,25 s"),
    "sfx_boss6_copy_hit": ("b6", "Golpe a la copia del rack (sordo, chispa gris)", "0,15 s"),
    "sfx_boss6_act": ("b6", "El rack real actúa en la fase Espejo (la copia repite 1 s tarde y en silencio)", "0,1 s"),
    "sfx_boss6_beat": ("b6", "Compás de la fase Desfragmentar (cada 1,6 s)", "0,08 s"),
    "sfx_boss6_swap": ("b6", "Intercambio entre el real y la copia (fase Espejo)", "0,35 s"),
    "sfx_boss6_sector_ready": ("b6", "Los tres sectores encendidos: momento del Sismo (fase 3)", "0,25 s"),
    # Jefe final
    "mus_final_boss": ("fin", "Música de Isak Optimizado (en la fase 3 debería vaciarse)", "bucle 60-120 s"),
    "sfx_final_recalc": ("fin", "«RECALCULANDO»: la copia se para en seco (momento de actuar, fase 1)", "0,15 s"),
    "sfx_final_cable_ready": ("fin", "Con el Debug, un conector del cable brilla (fase 2)", "0,2 s"),
    "sfx_final_cable_cut": ("fin", "Se corta un cable de la copia", "0,25 s"),
    "sfx_final_miss": ("fin", "Serie de la copia al vacío (fase 3: Isak en la zona sin señal)", "0,4 s"),
    "sfx_final_escape": ("fin", "La copia escapa al espejo (final de Caché)", "1 s"),
    "sfx_mirror_break": ("fin", "El espejo se rompe", "0,7 s"),
    # Música común
    "mus_eco_motif": ("mus", "Motivo de Eco (4-6 notas) en la intro y en la derrota de los jefes de los Mundos 1-5", "2-4 s, sin bucle"),
    "stg_boss_defeated": ("mus", "Sale la recompensa del jefe vencido (antes de mus_memory)", "3-4 s"),
    "mus_memory": ("mus", "Tema de los recuerdos mientras se ve la recompensa del jefe: el más cálido del juego (pads y cuerdas suaves)", "bucle 60-90 s"),
    "stg_level_complete": ("mus", "Nivel completado", "2-3 s"),
    "stg_ability_obtained": ("mus", "Habilidad o gesto obtenido", "2 s"),
}

# Planeados en la lista anterior (2026-10-20) o en los docs, SIN ID en data/audio.json: aunque se
# entreguen NO suenan hasta que se anada el ID y su conexion. id -> (descripcion, nota)
PLANNED: dict[str, tuple[str, str]] = {
    "mus_w1_level": ("Música de los niveles del Mundo 1 (1-1, 1-2, 1-3)", "Hoy el Mundo 1 no tiene música ni ambiente de nivel: suena en silencio. Prioridad alta"),
    "mus_w1_tower": ("Variante del 1-2 (torre)", "Opcional: puede ser mus_w1_level"),
    "mus_w1_dnd": ("Variante del 1-3", "Opcional; sin sincronizar con el metrónomo (decisión 3)"),
    "amb_w1_lockscreen": ("Ambiente del 1-1: zumbido eléctrico bajo, notificaciones lejanas", ""),
    "amb_w1_tower": ("Ambiente del 1-2 (centro de notificaciones)", ""),
    "amb_w1_dark_room": ("Cuarto a oscuras de la azotea del 1-2", ""),
    "amb_w1_settings": ("Sala «Ajustes» del 1-3: silencio limpio", ""),
    "amb_w1_vibration": ("Tramo «Vibración» del 1-3", ""),
    "amb_w1_alarm_tunnel": ("Túnel de alarmas del 1-3", ""),
    "amb_w1_excepciones": ("Sala secreta «Excepciones» del 1-3: cálida", ""),
    "amb_final_room": ("Cuarto de Isak del jefe final, solo la luz del celular", "La arena 6-final usa hoy mus_final_boss"),
    "amb_debug_layer": ("Capa del Debug: graves lentos", "Mejor como efecto de bus que como archivo"),
    "amb_low_sync_noise": ("Estática ligera con Sync bajo", ""),
    "mus_hub": ("Tema del hub", "Descartado: el hub lleva solo ambiente (decisión 6)"),
    "mus_calc_scene": ("Escena de Calc («Resta»)", ""),
    "mus_ending_disconnect": ("Final «desconexión»", "Los finales aún no existen"),
    "mus_ending_accept": ("Final «aceptación»", "Los finales aún no existen"),
    "mus_credits": ("Créditos", "Aún no existen"),
    "mus_title": ("Pantalla de título", "Sin decidir"),
    "stg_game_over": ("Game over por vidas", "Hoy suena sfx_rollback"),
    "stg_memory_obtained": ("Mensaje de secreto obtenido", "Hoy suena sfx_memory_pickup"),
    "stg_secret_found": ("Entrar en una sala secreta", ""),
    "stg_ally_met": ("Aliado nuevo", ""),
    "sfx_vortex_arrive": ("Vórtice de llegada (inicio de nivel y llegada al hub)", "Prioridad alta: se ve en cada nivel"),
    "sfx_vortex_depart": ("Vórtice de salida", "Prioridad alta"),
    "sfx_charger": ("Cargador de energía", "Muy usado en las arenas de jefe"),
    "sfx_dash_through": ("Capa al atravesar un banner o proyectil con el dash", ""),
    "sfx_debug_charge": ("Carga del Debug al mantener (tono que sube)", ""),
    "sfx_debug_energy_empty": ("El Debug se corta por falta de energía", ""),
    "sfx_debug_reveal": ("Aparece una plataforma o pared oculta con el Debug", ""),
    "sfx_hide_on": ("Ocultarte (mejora Pulso 4): Isak se apaga", ""),
    "sfx_hide_off": ("Fin del Ocultarte", ""),
    "sfx_pulse_hit_object": ("El pulso alcanza un objeto activable", ""),
    "sfx_pulse_energy_return": ("«+4» del Pulso de retorno", ""),
    "sfx_laser_impact": ("El láser choca con pared, enemigo o lector", ""),
    "sfx_laser_pierce": ("Láser que perfora (mejora)", ""),
    "sfx_enemy_lost_track": ("«?» del perseguidor que pierde el rastro", ""),
    "sfx_low_sync_recover": ("Salida del Sync bajo", ""),
    "sfx_fall_out": ("Caída fuera del nivel", ""),
    "sfx_power_bank_pickup": ("Recoger un power bank", ""),
    "sfx_power_bank_no_room": ("Power bank sin hueco", "Obsoleto: el power bank ya no tiene tope (2026-10-25)"),
    "sfx_ability_install": ("Instalación de la habilidad (anillo cian)", ""),
    "sfx_bridge_activate": ("Puente que se enciende (1-1)", ""),
    "sfx_pulse_receiver_on": ("Receptor de pulso activado", ""),
    "sfx_laser_receiver_on": ("Lector láser activado", ""),
    "sfx_relay_powered": ("Receptor enlazado con corriente", ""),
    "sfx_laser_switch": ("Interruptor láser / cable", ""),
    "sfx_popup_appear": ("Pop-up que aparece", ""),
    "sfx_popup_close": ("Cerrar un pop-up", ""),
    "sfx_ad_cover_tick": ("«Saltar anuncio en 5…»", ""),
    "sfx_ad_cover_break": ("Quitar el anuncio", ""),
    "sfx_reminder_tick": ("Temporizador del recordatorio (1-2)", "Señal de accesibilidad"),
    "sfx_reminder_fall": ("El recordatorio cae", ""),
    "sfx_reminder_respawn": ("El recordatorio vuelve", ""),
    "sfx_snooze": ("Botón Posponer", ""),
    "sfx_update_bar_stuck": ("Barra del 99 % trabada (1-2)", ""),
    "sfx_power_switch": ("Interruptor de pulso de la azotea (1-2)", ""),
    "sfx_debug_switch": ("Panel oculto con el Debug (1-2)", ""),
    "sfx_charge_dock_segment": ("Medidor de Calc: un segmento", ""),
    "sfx_charge_dock_full": ("Medidor de Calc lleno", ""),
    "sfx_glitch_wall_hum": ("Pared con glitch: zumbido muy bajo", ""),
    "sfx_glitch_wall_pass": ("Revelar la pared con glitch", ""),
    "sfx_exit_door": ("Puerta «Marcar como leído» (legado)", "Solo salas de prueba"),
    "sfx_blink_off": ("La plataforma que parpadea se apaga", ""),
    "sfx_blink_on": ("La plataforma que parpadea se enciende", ""),
    "sfx_bubble_patrol": ("Burbuja de alerta al girar", ""),
    "sfx_bubble_anticipate": ("Burbuja a punto de embestir", ""),
    "sfx_enemy_stunned_loop": ("Enemigo aturdido", ""),
    "sfx_enemy_recover": ("El enemigo se recupera", ""),
    "sfx_enemy_hit": ("Daño a un enemigo con el láser", "Prioridad alta"),
    "sfx_badge_wake": ("Punto rojo que despierta", ""),
    "sfx_badge_chase": ("Punto rojo persiguiendo", ""),
    "sfx_badge_lunge": ("Embestida del punto rojo", ""),
    "sfx_banner_sweep": ("Barrido del banner", ""),
    "sfx_boss_rollback_easy": ("Rollback del jefe final", "Hoy el escape usa sfx_final_escape"),
    "sfx_final_boss_rollback": ("Rollback largo tras el jefe final", "Nombre propuesto en la lista anterior"),
    "sfx_eco_line_important": ("Línea importante de Eco (pausa)", ""),
    "sfx_eco_line_close": ("Cerrar la línea importante", ""),
    "sfx_eco_encounter": ("Eco se presenta (1-1)", ""),
    "sfx_eco_companion_hover": ("Eco flotando", ""),
    "sfx_eco_teleport": ("Aliado que se teletransporta", ""),
    "sfx_help_prompt": ("Aparece la «Q» de ayuda", ""),
    "sfx_help_q": ("Eco brilla en dorado con la Q", ""),
    "sfx_hub_station_near": ("Acercarse a una estación del hub", ""),
    "sfx_hub_panel_open": ("Abrir el panel de una estación", ""),
    "sfx_hub_panel_close": ("Cerrar el panel", ""),
    "sfx_folder_open": ("Abrir una carpeta de mundo", ""),
    "sfx_level_select": ("Elegir subnivel", ""),
    "sfx_level_locked": ("Subnivel bloqueado", "Parecido a sfx_hub_folder_locked"),
    "sfx_unsaved_mark": ("Aviso «Sin guardar»", ""),
    "sfx_notas_album_page": ("Pasar página del álbum", ""),
    "sfx_memory_read": ("Abrir un recuerdo en Notas", ""),
    "sfx_calc_wake": ("Calc se enciende", ""),
    "sfx_calc_step": ("Calc caminando", ""),
    "sfx_calc_denied": ("Compra sin puntos o con tope", ""),
    "sfx_trash_pending": ("La Papelera tiene algo", ""),
    "sfx_ally_met": ("Aliado nuevo", ""),
    "sfx_hub_eco_intrusion": ("Notificaciones en el borde del hub", ""),
    "sfx_linterna_on": ("Encender la Linterna", "Hoy solo existe sfx_w4_flashlight_on (al recogerla)"),
    "sfx_linterna_off": ("Apagar la Linterna", ""),
    "sfx_isak_idle_terminal": ("Isak saca la terminal holográfica", ""),
    "ui_toggle": ("Cambiar una opción Sí / No", ""),
    "ui_error": ("Acción no permitida", ""),
    "ui_pause_open": ("Abrir la pausa", "Hoy suena ui_confirm"),
    "ui_pause_close": ("Cerrar la pausa", "Hoy suena ui_back"),
    "ui_rebind_wait": ("Esperando la nueva tecla", ""),
    "ui_rebind_done": ("Tecla asignada", ""),
    "ui_rebind_conflict": ("Conflicto de asignación", ""),
    "ui_quit_prompt": ("Aviso de salir sin guardar", ""),
    "ui_nickname_key": ("Teclear una letra del apodo", ""),
    "ui_nickname_confirm": ("Confirmar el apodo", ""),
    "ui_ability_notice": ("Aviso de control de una habilidad", ""),
    "ui_system_notice": ("Aviso del sistema («Recuerdo obtenido…»)", ""),
    "ui_hud_attention_tick": ("Contador de puntos que sube", ""),
    "ui_title_start": ("Pantalla de título", "No existe"),
    "vox_linterna_blip": ("Blip de la Linterna", ""),
    "vox_system_blip": ("Blip de los avisos del sistema", "Recomendado: sin blip"),
    "vox_isak_blip": ("Blip de Isak (habla desde el Mundo 5) y de Isak Optimizado", "Hoy hablan sin blip (no tienen entrada en text_blips)"),
    "sfx_w6_memory_photo_on": ("Foto de la galería que se enciende (6-x)", ""),
    "sfx_final_choice": ("Momento de decisión del final real (Raíz)", "Sin diseñar"),
    "sfx_eco_fade_out": ("Eco se apaga (final desconexión)", "Sin diseñar"),
    "sfx_ending_notification": ("Notificación del cuarto real (final aceptación)", "Sin diseñar"),
}

# Nombres antiguos que ya tienen sustituto en el catálogo (no hay que hacerlos aparte).
RENAMED: dict[str, str] = {
    "sfx_combo_embestida": "sfx_combo_ram",
    "sfx_combo_filo": "sfx_combo_edge",
    "sfx_combo_sismo": "sfx_combo_quake",
    "sfx_w6_node_disconnect": "sfx_w6_node_off",
    "sfx_w6_protocol_ready": "sfx_w6_protocol_slot",
    "sfx_w6_pause_on": "sfx_w6_airplane_on / sfx_w6_airplane_off",
    "vox_eco_blip": "vox_eco_blip_cache / _kernel / _raiz",
}

COLUMNS = ["Zona", "ID", "Archivo(s) esperado(s)", "Ruta", "Bus", "Tipo", "Dónde y cuándo suena",
           "Duración orientativa", "Estado", "Accesibilidad", "Tiempo", "Disparo (técnico)"]


def load_catalog(path: str = AUDIO_JSON) -> dict:
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def connections(data: dict) -> dict[str, list[str]]:
    """id -> descripciones técnicas de lo que lo dispara (event_bus, nodes, ambience...)."""
    out: dict[str, list[str]] = {}

    def add(sound: str, text: str) -> None:
        out.setdefault(sound, [])
        if text not in out[sound]:
            out[sound].append(text)

    def when(item: dict) -> str:
        w = item.get("when")
        if not w:
            return ""
        parts = []
        for k, v in sorted(w.items()):
            parts.append("%s=%s" % (k, "|".join(str(x) for x in v) if isinstance(v, list) else v))
        return " [" + ", ".join(parts) + "]"

    for e in data.get("event_bus", []):
        add(e["sound"], "EventBus.%s%s" % (e["signal"], when(e)))
    for e in data.get("nodes", []):
        add(e["sound"], "%s.%s%s%s" % (e["class"], e["signal"], when(e), " (posicional)" if e.get("positional") else ""))
    for e in data.get("ambience", []):
        add(e["sound"], "fondo de %s (prioridad %s)" % (e["class"], e.get("priority", 0)))
    steps = data.get("steps")
    if steps:
        add(steps["sound"], "pasos de %s (%s)" % (steps["class"], ", ".join(sorted(steps.get("frames", {})))))
    blips = data.get("text_blips", {})
    for speaker, v in sorted(blips.get("speakers", {}).items()):
        name = speaker or "eco (por defecto)"
        if "sound" in v:
            add(v["sound"], "blip de %s" % name)
        for lap, sound in sorted(v.get("by_lap", {}).items()):
            add(sound, "blip de %s, acceso %s" % (name, {"1": "Caché", "2": "Kernel", "3": "Raíz"}.get(lap, lap)))
    return out


def file_names(sound_id: str, entry: dict) -> list[str]:
    files = entry.get("files") or [sound_id]
    return [str(f) for f in files]


def status(sound_id: str, entry: dict, audio_dir: str, extensions: list[str]) -> str:
    if sound_id in FINAL:
        return ST_FINAL
    names = file_names(sound_id, entry)
    found = 0
    for name in names:
        if os.path.splitext(name)[1]:
            if os.path.exists(os.path.join(audio_dir, name)):
                found += 1
        elif any(os.path.exists(os.path.join(audio_dir, "%s.%s" % (name, ext))) for ext in extensions):
            found += 1
    if found == 0:
        return ST_NONE
    return ST_PROV if found == len(names) else ST_PARTIAL


def kind(sound_id: str, entry: dict) -> str:
    loop = bool(entry.get("loop"))
    if sound_id.startswith("mus_"):
        return "Música en bucle" if loop else "Música corta (sin bucle)"
    if sound_id.startswith("amb_"):
        return "Ambiente (bucle)" if loop else "Ambiente"
    if sound_id.startswith("stg_"):
        return "Stinger (música corta)"
    if sound_id.startswith("vox_"):
        return "Blip de texto"
    if sound_id.startswith("ui_"):
        return "Efecto de UI"
    return "Efecto (bucle)" if loop else "Efecto"


def expected_files(sound_id: str, entry: dict) -> str:
    names = file_names(sound_id, entry)
    if sound_id.startswith(("mus_", "amb_")):
        ext, alt = ".ogg", ""
    else:
        ext, alt = ".wav", " (o .ogg)"
    if len(names) == 1:
        return names[0] + ext + alt
    return "%s%s (%d variantes)" % (", ".join(n + ext for n in names), alt, len(names))


def rows(data: dict, audio_dir: str = AUDIO_DIR) -> list[dict]:
    sounds = data["sounds"]
    missing = [i for i in sounds if i not in SOUNDS]
    if missing:
        raise SystemExit("gen_sound_list: IDs de data/audio.json sin entrada en SOUNDS: " + ", ".join(missing))
    con = connections(data)
    exts = data.get("extensions", ["ogg", "wav", "mp3"])
    zone_label = dict(ZONES)
    zone_order = {k: n for n, (k, _) in enumerate(ZONES)}
    order = {sid: n for n, sid in enumerate(SOUNDS)}
    out = []
    for sid in sorted(sounds, key=lambda s: (zone_order[SOUNDS[s][0]], order[s])):
        entry = sounds[sid]
        zone, where, dur = SOUNDS[sid]
        out.append({
            "zone_key": zone,
            "Zona": zone_label[zone],
            "ID": sid,
            "Archivo(s) esperado(s)": expected_files(sid, entry),
            "Ruta": "assets/audio/",
            "Bus": entry.get("bus", "Master"),
            "Tipo": kind(sid, entry),
            "Dónde y cuándo suena": where,
            "Duración orientativa": dur,
            "Estado": status(sid, entry, audio_dir, exts),
            "Accesibilidad": "Sí (señal sonora de ritmo)" if entry.get("cue") else "",
            "Tiempo": "del mundo (el Debug baja el tono)" if entry.get("time") == "world" else "real",
            "Disparo (técnico)": "; ".join(con.get(sid, [])) or "NINGUNO (no suena)",
        })
    return out


def planned_rows(data: dict) -> list[dict]:
    sounds = data["sounds"]
    out = []
    for sid, (desc, note) in sorted(PLANNED.items()):
        if sid in sounds:
            continue
        out.append({
            "zone_key": "planned", "Zona": "Planeado: sin ID en el juego", "ID": sid,
            "Archivo(s) esperado(s)": "", "Ruta": "", "Bus": "", "Tipo": "", "Dónde y cuándo suena": desc,
            "Duración orientativa": "", "Estado": ST_PLANNED, "Accesibilidad": "", "Tiempo": "",
            "Disparo (técnico)": note or "Falta el ID en data/audio.json y su conexión",
        })
    return out


def _cell(text: str) -> str:
    return str(text).replace("|", "\\|").replace("\n", " ")


def _table(header: list[str], body: list[list[str]]) -> list[str]:
    lines = ["| " + " | ".join(header) + " |", "|" + "|".join("---" for _ in header) + "|"]
    for r in body:
        lines.append("| " + " | ".join(_cell(c) for c in r) + " |")
    return lines


GUIDE = """\
## 1. Guía para quien hace el audio

**Qué es esto.** La lista de todos los sonidos que el juego reproduce hoy, por zona. Cada fila es un **ID**: el juego lo busca por su nombre de archivo, así que **el nombre del archivo es el ID**. La columna «Estado» dice qué hay ahora: «Provisional (script)» = un pitido sintetizado de relleno que hay que sustituir; «Sin archivo» = hoy no suena nada (hueco ya conectado: en cuanto exista el archivo, suena); «Final» = ya entregado e integrado. La hoja `lista-sonidos.csv` tiene las mismas filas y una columna «Entregado» para ir marcando.

### Estilo acordado (decisiones del 2026-10-20)

- **Chiptune como base** (pulsos y triángulos, poco ruido blanco), ataques cortos, sin agudos estridentes. Lo «molesto» del mundo (notificaciones, alarmas) se sugiere con el ritmo y el timbre, no con volumen ni frecuencias agresivas. Nada por encima de ~8 kHz con energía alta en los sonidos que se repiten mucho.
- **Capas cálidas** (pads, cuerdas suaves, caja de música) **solo** en los Recuerdos (`mus_memory`, `sfx_memory_pickup`), en el **hub** (que es **solo ambiente, sin música**: `amb_hub`) y en los finales (aún sin hacer).
- **Metrónomo del 1-3:** `sfx_metronome_tick` es un **tic propio**, independiente de la música. La música **no** va sincronizada al compás (así la lectura del ritmo es fiable).
- **Eco cambia por acceso:** su blip tiene tres versiones, `vox_eco_blip_cache` (vuelta 1, servicial), `vox_eco_blip_kernel` (vuelta 2, más insistente) y `vox_eco_blip_raiz` (vuelta 3, seca y grave). En el juego nunca se dice «vuelta»: son los accesos Caché / Kernel / Raíz.
- **Nadie habla con voz:** los personajes solo hablan con texto; los `vox_*` son **blips** cortísimos (0,03 s) que suenan cada 2 letras. Varias alturas al azar las pone el juego (`pitch_random`); basta un archivo por blip.
- **Señales sonoras de accesibilidad** (columna «Accesibilidad»): avisan de algo que también se ve (ritmo, cuentas atrás, ataques a punto de salir). El jugador puede apagarlas («Señales sonoras de ritmo», activadas por defecto). Deben ser claras, cortas y reconocibles a la primera.
- **Pasos de Isak audibles** (`sfx_isak_step`, 4 variantes): muy suaves, se oyen miles de veces.
- **Tiempo del mundo:** los sonidos marcados «del mundo» bajan de tono (hasta ×0,75) cuando el Debug ralentiza el mundo. Que sigan sonando bien un poco más graves.

### Formato que espera el juego

- **Música y ambientes en bucle:** `.ogg` (**Ogg Vorbis**; Opus no funciona), estéreo, 44,1 kHz. El juego vuelve a empezar el archivo al terminar: **el final debe enlazar sin corte con el principio**, sin silencio al inicio ni al final.
- **Efectos, UI y blips:** `.wav` PCM de 16 bits (o `.ogg`), **mono**, 44,1 kHz, sin silencio delante (el sonido debe empezar en el primer milisegundo).
- **Volumen:** normalizado a una sonoridad parecida entre todos; picos por debajo de −1 dBFS. El volumen final de cada uno se ajusta en el juego (`volume_db`), así que no hace falta afinarlo a mano.
- **Nombres:** exactamente el ID, en minúsculas, más la extensión: `sfx_isak_jump.wav`, `mus_w2_level.ogg`. Las variantes llevan su sufijo: `sfx_isak_step_1.wav` … `sfx_isak_step_4.wav` (si se entrega solo `sfx_isak_step.wav`, sustituye a las cuatro). Si hay dos formatos con el mismo nombre gana `.ogg`, después `.wav`, después `.mp3`.
- **Duraciones:** la columna «Duración orientativa» es una guía, no una regla.

### Cómo probarlos en el juego (sin reexportar)

1. Junto a `Isak Fix.exe` (Windows) hay una carpeta **`audio/`**. Suelta ahí los archivos con su nombre de ID. **No hace falta reimportar nada:** el juego los carga al arrancar y **ganan** al sonido provisional que lleva dentro.
2. Si el juego ya está abierto, guarda el archivo y **vuelve a la ventana del juego**: relee la carpeta si cambió. Los bucles (música, ambientes) cambian al salir y volver a entrar del nivel o del hub; si algo no cambia, reinicia el juego.
3. Un archivo con un nombre que no es ningún ID se ignora (sale un aviso en el log). Un archivo que no se puede leer también avisa y suena el provisional. Log: `%APPDATA%\\Godot\\app_userdata\\Isak Fix\\logs\\godot.log` (Windows) o `~/Library/Application Support/Godot/app_userdata/Isak Fix/logs/godot.log` (macOS).
4. En macOS la carpeta va dentro de la app: `Isak Fix.app/Contents/MacOS/audio/`. En el editor de Godot: `user://audio_override/`. La variable de entorno `ISAK_AUDIO_DIR` sustituye a las dos.

**La carpeta `audio/` es solo para probar.** Para que los sonidos queden dentro del juego, **mándanos los archivos** (un zip con los nombres de ID) y los integramos nosotros: van a `assets/audio/` del proyecto, Godot los importa y se quita el provisional. Después se marca el ID como «Final» en esta lista.
"""

LIMITS = """\
## 2. Limitaciones conocidas (para no perder trabajo)

- **Un solo bucle de fondo a la vez.** El `AudioManager` reproduce un único bucle de fondo (música o ambiente): suena el de mayor prioridad (recuerdo 30 > jefe 20 > música del nivel 10 > ambiente 0) con un fundido de 0,8 s. Consecuencias: el ambiente de un nivel (`amb_w2_feed`, `amb_w3_gallery`…) **solo se oye si falta la música de ese nivel**; y las capas **`mus_w6_layer_w1`-`w5` no suenan todavía** (no están conectadas: haría falta mezclar dos bucles a la vez). Si se hacen, que tengan el mismo tempo y largo que `mus_w6_level` para poder superponerlas cuando se cambie el sistema.
- **Sin volumen por zona:** la «capa de silencio» de la música del Mundo 4 cerca de las burbujas de amigos y la megafonía del Mundo 5 que sube con la tentación aún no se pueden hacer; la música suena igual en todo el nivel.
- **Sin efectos de bus:** no hay paso bajo en la pausa, ducking con los stingers ni distorsión con Sync bajo. El Debug solo baja el tono de los sonidos «del mundo».
- **El Mundo 1 no tiene música ni ambiente de nivel** (no hay ID: ver §5). Hoy el 1-1, el 1-2 y el 1-3 suenan sin fondo.
- **Isak e Isak Optimizado hablan sin blip** (no tienen entrada de blip).
- **Agitar se retiró** (2026-10-28): `sfx_gesture_shake` sigue en el catálogo pero no suena nunca.
- **Sonidos posicionales** (marcados «posicional» en «Disparo»): suenan desde la posición del objeto en pantalla (paneo y distancia los pone el juego). Entregarlos en mono.
- El archivo externo de la carpeta `audio/` se carga **sin bucle propio**: el bucle lo hace el juego (no hace falta marcar puntos de bucle en el WAV; se ignoran).
"""

TECH = """\
## 6. Referencia técnica (para integrar)

- **Fuente única:** `data/audio.json` (bus, volumen, variantes `files`, `pitch_random`, `loop`, `cooldown_s`, `time`, `cue` y qué señal dispara cada sonido: `event_bus`, `nodes`, `ambience`, `steps`, `text_blips`). Lo lee el autoload `AudioManager` (`scripts/autoload/audio_manager.gd`) y lo valida `python3 tools/validate_audio.py` (`--missing` lista los IDs sin archivo).
- **Buses** (`default_bus_layout.tres`): `Master` (limitador), `Music`, `World`, `Ambience`, `Voice`, `UI`, todos a `Master`. Volumen de cada uno en Pausa > Ajustes > Sonido (`settings.cfg`).
- **Archivo ausente = silencio**, sin error. Si en `files` no se pone extensión, el juego prueba `ogg`, `wav` y `mp3` en ese orden: basta con dejar un `.ogg` con el mismo nombre y borrar el `.wav` provisional, sin tocar el JSON.
- **Integrar un definitivo:** copiar el archivo a `assets/audio/` con el nombre del ID, borrar el provisional si cambia la extensión, importar (abrir el proyecto o `$GODOT --headless --path . --import`) y subir el `.import` junto al audio; añadir el ID a `FINAL` en `tools/gen_sound_list.py` y regenerar esta lista (`python3 tools/gen_sound_list.py`). No volver a ejecutar `tools/gen_audio_placeholders.py` sobre los definitivos (reescribe los `.wav` con el mismo nombre).
- **ID nuevo:** añadirlo a `data/audio.json` con su conexión, a `SOUNDS` en `tools/gen_sound_list.py` y regenerar. `tests/test_sound_list.py` falla si la lista no cubre todos los IDs del catálogo o si no está al día.

## Probar sonidos sin reexportar

Resumen de la carpeta de audio externo (2026-10-21; prueba `tests/test_audio_external.gd`): en el juego exportado, `audio/` junto al ejecutable; en el editor, `user://audio_override/`; `ISAK_AUDIO_DIR` sustituye a ambas. `<nombre>.ogg` / `.wav` / `.mp3` (mayúsculas indiferentes; prioridad ogg > wav > mp3), donde `<nombre>` es el ID (sustituye a todas sus variantes) o una variante de `files`. Formatos: Ogg **Vorbis** (no Opus), WAV PCM 8/16/24/32 bits o coma flotante, mono o estéreo, cualquier frecuencia; MP3. Bucle, bus, volumen, variación y enfriamiento siguen siendo los del catálogo. Un archivo inválido avisa una vez por ID en el log y suena el empaquetado. La carpeta se relee al volver a la ventana del juego si cambió (`AudioManager.reload_external_audio()`).

## Decisiones (2026-10-20)

1. **Origen:** lo crea a mano un amigo del usuario; sin librerías CC0 ni IA. Los nombres de archivo son los IDs.
2. **Estilo:** chiptune como base; capas cálidas solo en Recuerdos, en el hub (ambiente) y en los finales.
3. **Música del 1-3 y metrónomo:** la música no va sincronizada al compás; el metrónomo tiene su propio tic.
4. **Señales sonoras de accesibilidad:** activadas por defecto.
5. **Blips de texto:** sí; el de Eco cambia entre Caché, Kernel y Raíz. La UI nunca dice «vuelta», «Easy», «Normal» ni «Hard».
6. **Hub:** solo ambiente, sin música.
7. **Pasos de Isak:** se oyen.
8. **Créditos:** sí, al final de los finales. **Pantalla de título:** sin decidir.
9. **Sistema de audio:** `AudioManager`, `data/audio.json` y seis buses, con sonidos provisionales por script.
"""


def build_md(data: dict, main: list[dict], planned: list[dict]) -> str:
    counts: dict[str, int] = {}
    for r in main:
        counts[r["Estado"]] = counts.get(r["Estado"], 0) + 1
    total = len(main)
    files_total = sum(len(file_names(r["ID"], data["sounds"][r["ID"]])) for r in main)
    lines = [
        "# Lista de sonidos: SFX, ambientes, música, voces y UI",
        "",
        "**Actualizada el %s.** Generada por `tools/gen_sound_list.py` desde `data/audio.json` (la fuente de verdad) y `assets/audio/`: no editar a mano (cambiar el script y regenerar). Hoja de cálculo con las mismas filas: `docs/lista-sonidos.csv`." % DATE,
        "",
        "**%d IDs** en el juego (%d archivos contando variantes): **%d provisionales por script**, **%d sin archivo** (hoy en silencio), **%d finales**%s. Además, §5 lista %d sonidos planeados que todavía no tienen ID (no suenan aunque se entreguen)." % (
            total, files_total, counts.get(ST_PROV, 0), counts.get(ST_NONE, 0), counts.get(ST_FINAL, 0),
            (", %d provisionales parciales" % counts[ST_PARTIAL]) if counts.get(ST_PARTIAL) else "", len(planned)),
        "",
        GUIDE,
        LIMITS,
        "## 3. Resumen por zona",
        "",
    ]
    summary = []
    for key, label in ZONES:
        zr = [r for r in main if r["zone_key"] == key]
        if not zr:
            continue
        summary.append([label, str(len(zr)), str(sum(r["Estado"] == ST_PROV for r in zr)),
                        str(sum(r["Estado"] == ST_NONE for r in zr)), str(sum(r["Estado"] == ST_FINAL for r in zr))])
    summary.append(["**Total**", "**%d**" % total, "**%d**" % counts.get(ST_PROV, 0), "**%d**" % counts.get(ST_NONE, 0),
                    "**%d**" % counts.get(ST_FINAL, 0)])
    lines += _table(["Zona", "IDs", "Provisional", "Sin archivo", "Final"], summary)
    lines += ["", "## 4. Lista por zona", "",
              "Columnas: archivo esperado (nombre = ID), ruta en el proyecto (para probar: carpeta `audio/` junto al ejecutable), bus, tipo, dónde y cuándo suena, duración orientativa, estado, si es señal de accesibilidad, si sigue el tiempo del mundo y qué lo dispara en el código.", ""]
    cols = COLUMNS[1:]
    for key, label in ZONES:
        zr = [r for r in main if r["zone_key"] == key]
        if not zr:
            continue
        lines += ["### " + label, ""]
        lines += _table(cols, [["`%s`" % r["ID"]] + [r[c] for c in cols[1:]] for r in zr])
        lines.append("")
    loops = [r for r in main if data["sounds"][r["ID"]].get("loop")]
    prio = {e["sound"]: e.get("priority", 0) for e in data.get("ambience", [])}
    lines += ["### Música y ambientes: todos los bucles", "",
              "Un solo bucle de fondo a la vez: gana la prioridad más alta (§2).", ""]
    lines += _table(["ID", "Zona", "Prioridad", "Estado", "Disparo"],
                    [["`%s`" % r["ID"], r["Zona"], str(prio.get(r["ID"], "—")), r["Estado"], r["Disparo (técnico)"]]
                     for r in sorted(loops, key=lambda r: (-int(prio.get(r["ID"], -1)), r["ID"]))])
    lines += ["", "## 5. IDs huérfanos y planeados", "",
              "### 5.1 En el catálogo pero sin uso", ""]
    unused = [r for r in main if r["Disparo (técnico)"].startswith("NINGUNO")]
    body = [["`%s`" % r["ID"], "Sin conexión en `data/audio.json`: las capas de la zona remix del Mundo 6 (`RemixZone.layer_started` / `layer_stopped`) no están enganchadas (un solo bucle a la vez)"] for r in unused]
    body.append(["`sfx_gesture_shake`", "Conectado a `EventBus.shockwave_fired`, pero Agitar está desactivado desde el 2026-10-28 (`shockwave.enabled: false`): no suena nunca"])
    lines += _table(["ID", "Motivo"], body)
    lines += ["", "### 5.2 Usados en el código o en los datos pero no en el catálogo", "",
              "Ninguno suena por nombre fuera del catálogo: todo pasa por `data/audio.json`. El único nombre construido en el código es `mus_w6_layer_w<n>` (`scripts/levels/remix_zone.gd`), que corresponde a las capas de §5.1. Los nombres de prueba de `tests/test_audio_catalog.py` (`sfx_no_esta`, `sfx_sin_archivo`…) son a propósito inexistentes.", "",
              "### 5.3 Planeados sin ID (de la lista anterior del 2026-10-20 y de los docs)", "",
              "**No suenan aunque se entreguen:** primero hay que añadir el ID a `data/audio.json` con su conexión. Se pueden ir haciendo si sobra tiempo, avisando antes.", ""]
    lines += _table(["ID propuesto", "Qué sería", "Nota"], [["`%s`" % r["ID"], r["Dónde y cuándo suena"], r["Disparo (técnico)"]] for r in planned])
    lines += ["", "**Nombres antiguos ya sustituidos** (no hacerlos aparte): " + "; ".join("`%s` → `%s`" % (a, b) for a, b in sorted(RENAMED.items())) + ". `sfx_w6_copy_silent`: las copias del Mundo 6 no suenan a propósito.", "", TECH]
    return "\n".join(lines).rstrip("\n") + "\n"


def build_csv(main: list[dict], planned: list[dict]) -> str:
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\r\n")
    w.writerow(COLUMNS + ["Entregado"])
    for r in main + planned:
        w.writerow([r[c] for c in COLUMNS] + [""])
    return "\ufeff" + buf.getvalue()


def generate(data: dict | None = None, audio_dir: str = AUDIO_DIR) -> tuple[str, str]:
    data = data if data is not None else load_catalog()
    main = rows(data, audio_dir)
    planned = planned_rows(data)
    return build_md(data, main, planned), build_csv(main, planned)


def _read(path: str) -> str | None:
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8", newline="") as f:
        return f.read()


def main(argv: list[str]) -> int:
    md, csv_text = generate()
    if "--check" in argv:
        bad = [p for p, text in ((MD_PATH, md), (CSV_PATH, csv_text)) if _read(p) != text]
        for p in bad:
            print("gen_sound_list: %s no está al día (python3 tools/gen_sound_list.py)" % os.path.relpath(p, REPO))
        return 1 if bad else 0
    for path, text in ((MD_PATH, md), (CSV_PATH, csv_text)):
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)
    print("gen_sound_list: %s y %s" % (os.path.relpath(MD_PATH, REPO), os.path.relpath(CSV_PATH, REPO)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
