#!/usr/bin/env python3
"""Sonidos PROVISIONALES del juego (2026-10-20; docs/lista-sonidos.md, «Integracion»).

Sintesis simple con numpy + wave (sin IA ni librerias de audio): ondas seno,
triangulo y cuadrada suavizada, ruido filtrado y envolventes cortas, en la
linea del tono general de la lista (chiptune suave, sin agudos estridentes).
Escribe WAV mono de 16 bits a 44,1 kHz en assets/audio/<archivo>.wav, con los
nombres que espera data/audio.json (nombre = ID; variantes con _1, _2...).

Son un andamio para probar la mezcla: el amigo del usuario los sustituye por
los definitivos con el MISMO nombre (.wav u .ogg); este script no se vuelve a
ejecutar sobre los reales (pisaria los .wav con el mismo nombre). Con
--only <id> regenera solo los archivos que empiezan por ese ID.

Uso: python3 tools/gen_audio_placeholders.py [--out assets/audio] [--only sfx_isak_jump]
"""
from __future__ import annotations

import argparse
import os
import sys
import wave

import numpy as np

RATE = 44100
PEAK = 10 ** (-6 / 20)  # -6 dBFS
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(dur * RATE)) / RATE


def phase(freq) -> np.ndarray:
    """Fase acumulada de una frecuencia constante o variable (barridos)."""
    f = np.asarray(freq, dtype=np.float64)
    return 2 * np.pi * np.cumsum(f) / RATE


def sine(freq, dur: float) -> np.ndarray:
    f = np.broadcast_to(np.asarray(freq, dtype=np.float64), t_axis(dur).shape)
    return np.sin(phase(f))


def tri(freq, dur: float) -> np.ndarray:
    f = np.broadcast_to(np.asarray(freq, dtype=np.float64), t_axis(dur).shape)
    p = (phase(f) / (2 * np.pi)) % 1.0
    return 4 * np.abs(p - 0.5) - 1


def soft_square(freq, dur: float, hardness: float = 4.0) -> np.ndarray:
    """Cuadrada redondeada (tanh de un seno): pulso de chiptune sin aspereza."""
    return np.tanh(hardness * sine(freq, dur)) / np.tanh(hardness)


def noise(dur: float, rng: np.random.Generator) -> np.ndarray:
    return rng.uniform(-1, 1, len(t_axis(dur)))


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    """Filtro de un polo (suaviza ruido y bordes)."""
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def env(n: int, attack: float = 0.005, release: float = 0.05, curve: float = 1.0) -> np.ndarray:
    """Envolvente ataque lineal + caida exponencial hasta 0 al final."""
    t = np.arange(n) / RATE
    dur = n / RATE
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    decay = np.exp(-curve * t / max(dur, 1e-4) * 4)
    r = np.clip((dur - t) / max(release, 1e-4), 0, 1)
    return a * decay * r


def pad(x: np.ndarray, dur: float) -> np.ndarray:
    n = int(dur * RATE)
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n]


def mix_at(base: np.ndarray, part: np.ndarray, start: float) -> np.ndarray:
    i = int(start * RATE)
    end = min(len(base), i + len(part))
    base[i:end] += part[: end - i]
    return base


def note(freq: float, dur: float, wave_fn=sine, curve: float = 1.0) -> np.ndarray:
    x = wave_fn(freq, dur)
    return x * env(len(x), 0.004, min(0.05, dur / 3), curve)


def normalize(x: np.ndarray, peak: float = PEAK) -> np.ndarray:
    m = float(np.max(np.abs(x))) if len(x) else 0.0
    return x if m == 0 else x / m * peak


def sweep(f0: float, f1: float, dur: float) -> np.ndarray:
    return np.linspace(f0, f1, len(t_axis(dur)))


# --- Sonidos ---

def build(rng: np.random.Generator) -> dict[str, np.ndarray]:
    s: dict[str, np.ndarray] = {}
    # Isak: movimiento.
    d = 0.12
    s["sfx_isak_jump"] = soft_square(sweep(300, 620, d), d, 2.5) * env(len(t_axis(d)), 0.004, 0.04, 1.2)
    d = 0.1
    thump = sine(sweep(140, 55, d), d) * env(len(t_axis(d)), 0.002, 0.05, 1.5)
    s["sfx_isak_land"] = thump + 0.25 * lowpass(noise(d, rng), 900) * env(len(t_axis(d)), 0.001, 0.03, 3)
    for i in range(1, 5):
        d = 0.06
        click = lowpass(noise(d, rng), 1400 + 250 * i) * env(len(t_axis(d)), 0.001, 0.03, 4)
        body = 0.5 * sine(150 + 18 * i, d) * env(len(t_axis(d)), 0.001, 0.03, 5)
        s[f"sfx_isak_step_{i}"] = normalize(click + body, 10 ** (-12 / 20))
    # Habilidades.
    d = 0.32
    wob = sine(sweep(220, 440, d) * (1 + 0.04 * np.sin(2 * np.pi * 18 * t_axis(d))), d)
    s["sfx_isak_pulse"] = (wob + 0.35 * tri(sweep(440, 880, d), d)) * env(len(t_axis(d)), 0.01, 0.12, 1.0)
    d = 0.22
    s["sfx_isak_laser_fire"] = tri(sweep(1400, 650, d), d) * env(len(t_axis(d)), 0.002, 0.08, 1.4)
    d = 0.24
    whoosh = lowpass(noise(d, rng), 2200) * np.sin(np.pi * t_axis(d) / d) ** 2
    s["sfx_isak_dash"] = whoosh + 0.3 * sine(sweep(500, 260, d), d) * env(len(t_axis(d)), 0.01, 0.1)
    d = 0.26
    steps = np.repeat(rng.choice([180, 240, 320, 140, 260], 13), int(d * RATE / 13) + 1)[: len(t_axis(d))]
    s["sfx_isak_hurt"] = soft_square(steps, d, 3) * env(len(t_axis(d)), 0.002, 0.08, 1.2)
    # Recogibles e interruptores.
    s["sfx_attention_point"] = np.concatenate([note(880, 0.06, tri, 2), note(1320, 0.1, tri, 1.5)])
    box = np.zeros(int(0.9 * RATE))
    for k, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        mix_at(box, note(f, 0.55, sine, 1.4) + 0.2 * pad(note(f * 2, 0.4, sine, 2.5), 0.55), 0.11 * k)
    s["sfx_memory_pickup"] = box
    d = 0.5
    clk = lowpass(noise(0.02, rng), 3000) * env(len(t_axis(0.02)), 0.0005, 0.01, 3)
    hum = 0.6 * note(196, 0.22, tri, 1.5)
    s["sfx_dnd_switch"] = mix_at(mix_at(np.zeros(int(d * RATE)), clk, 0.0), hum, 0.02)
    s["sfx_checkpoint"] = mix_at(mix_at(mix_at(np.zeros(int(0.55 * RATE)),
        note(523.25, 0.4, tri), 0.0), note(659.25, 0.38, tri), 0.06), note(783.99, 0.36, tri), 0.12)
    # Ritmo (senales de accesibilidad): vibracion grave y avisos suaves.
    d = 0.08
    buzz = soft_square(95, d, 2) * (0.6 + 0.4 * np.sin(2 * np.pi * 35 * t_axis(d)))
    s["sfx_metronome_tick"] = lowpass(buzz, 700) * env(len(t_axis(d)), 0.003, 0.03, 0.8)
    s["sfx_metronome_speedup"] = mix_at(mix_at(np.zeros(int(0.3 * RATE)), s["sfx_metronome_tick"], 0.0),
        s["sfx_metronome_tick"], 0.14)
    warn = np.zeros(int(0.75 * RATE))
    for k, f in enumerate([740, 622, 523]):
        mix_at(warn, note(f, 0.14, sine, 1.5), 0.25 * k)
    s["sfx_blink_warn"] = warn
    d = 0.5
    bell = sum(a * sine(f, d) * np.exp(-t_axis(d) * r) for f, a, r in
        [(392, 1.0, 6), (392 * 2.76, 0.35, 10), (392 * 5.4, 0.12, 16), (196, 0.4, 5)])
    s["sfx_alarm_bell_wave"] = lowpass(bell, 2500) * env(len(t_axis(d)), 0.003, 0.15, 0.4)
    # Aviso (Kernel, 2026-11-05): mira que sube, bloqueo con pitido doble y rayo seco.
    d = 0.3
    s["sfx_warning_aim"] = 0.5 * tri(sweep(600, 1200, d), d) * env(len(t_axis(d)), 0.01, 0.08, 1.5)
    lock = np.zeros(int(0.35 * RATE))
    for k in range(2):
        mix_at(lock, note(1480, 0.12, tri, 1.5), 0.16 * k)
    s["sfx_warning_lock"] = lock
    d = 0.2
    s["sfx_warning_fire"] = (0.6 * lowpass(noise(d, rng), 6000) + 0.5 * sine(sweep(1800, 300, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.1, 2.0)
    # Blips de texto: Eco por acceso (Cache servicial, Kernel insistente, Raiz seco).
    s["vox_eco_blip_cache"] = note(880, 0.035, sine, 1.5)
    s["vox_eco_blip_kernel"] = note(988, 0.028, lambda f, dd: soft_square(f, dd, 1.6), 1.8)
    s["vox_eco_blip_raiz"] = note(440, 0.03, tri, 3)
    s["vox_calc_blip"] = note(660, 0.03, lambda f, dd: soft_square(f, dd, 3), 1.2)
    s["vox_notas_blip"] = 0.6 * lowpass(noise(0.03, rng), 2500) * env(len(t_axis(0.03)), 0.002, 0.015, 2)
    # UI.
    s["ui_move"] = note(660, 0.04, tri, 2)
    s["ui_confirm"] = np.concatenate([note(660, 0.05, tri, 2), note(990, 0.07, tri, 1.5)])
    s["ui_back"] = np.concatenate([note(660, 0.05, tri, 2), note(494, 0.07, tri, 1.5)])
    # Ambiente del hub: aire de cuarto y zumbido minimo, en bucle sin costura.
    d = 8.0
    t = t_axis(d)
    air = lowpass(noise(d, rng), 380)
    fade = int(0.5 * RATE)
    ramp = np.linspace(0, 1, fade)
    air[:fade] = air[:fade] * ramp + air[-fade:] * (1 - ramp)  # cruce: el final enlaza con el principio
    air = air[: len(t) - fade]
    t = t[: len(air)]
    hum = 0.25 * sine(60, len(t) / RATE) + 0.1 * sine(120, len(t) / RATE)
    swell = 1 + 0.15 * np.sin(2 * np.pi * t / (len(t) / RATE))
    s["amb_hub"] = normalize(air / max(np.max(np.abs(air)), 1e-9) * 0.8 * swell + hum, 10 ** (-18 / 20))
    world2(s, rng)
    world3(s, rng)
    hub_4_6(s, rng)
    world4(s, rng)
    world5(s, rng)
    world6(s, rng)
    return s


def loop_bars(notes: list[float], step: float, wave_fn, bass: list[float], beat: float) -> np.ndarray:
    """Bucle de chiptune suave: arpegio `notes` cada `step` s sobre un bajo de una
    nota por compas (`bass`, 4 tiempos de `beat` s). Sin costura: la duracion es
    un numero entero de pasos y todo se apaga dentro de su paso."""
    bars = len(bass)
    dur = bars * 4 * beat
    out = np.zeros(int(round(dur * RATE)))
    n = int(round(dur / step))
    for i in range(n):
        out = mix_at(out, 0.5 * note(notes[i % len(notes)], step * 0.9, wave_fn, 1.6), i * step)
    for b, f in enumerate(bass):
        for k in range(4):
            out = mix_at(out, 0.6 * note(f, beat * 0.8, tri, 1.0), (b * 4 + k) * beat)
    return out


def world2(s: dict[str, np.ndarray], rng: np.random.Generator) -> None:
    """Mundo 2 «El Feed» (paso 20 de docs/propuesta-mundo-2.md, §6.4): provisionales con los IDs de
    data/audio.json; los definitivos los hace el amigo del usuario con el mismo nombre."""
    # Golpe al suelo: caida corta y golpe grave con polvo.
    d = 0.32
    thump = sine(sweep(140, 45, d), d) * env(len(t_axis(d)), 0.002, 0.15, 1.6)
    dust = 0.35 * lowpass(noise(d, rng), 1200) * env(len(t_axis(d)), 0.001, 0.12, 2.5)
    s["sfx_gesture_ground_pound"] = mix_at(np.zeros(int(0.36 * RATE)), thump + dust, 0.04)
    # Video que arranca su clip: «tic» de play.
    s["sfx_w2_autoplay_start"] = np.concatenate([note(660, 0.04, tri, 2), note(880, 0.08, soft_square, 1.4)])
    # Tarjeta fragil: grieta (ruido agudo corto) y rotura (ruido + caida).
    d = 0.12
    s["sfx_w2_card_crack"] = lowpass(noise(d, rng), 4000) * env(len(t_axis(d)), 0.001, 0.05, 3)
    d = 0.3
    s["sfx_w2_card_break"] = (0.7 * lowpass(noise(d, rng), 2500) + 0.4 * tri(sweep(500, 180, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.12, 1.8)
    # Historia: contador (accesibilidad): dos tics.
    s["sfx_w2_story_timer"] = np.concatenate([note(1046, 0.05, tri, 2), np.zeros(int(0.06 * RATE)),
        note(1046, 0.05, tri, 2)])
    # Nace un clon: burbuja que sube.
    d = 0.18
    s["sfx_w2_clone_spawn"] = soft_square(sweep(330, 760, d), d, 2) * env(len(t_axis(d)), 0.005, 0.06, 1.2)
    # Comentarista escupe: «ptu» corto.
    d = 0.14
    s["sfx_w2_commenter_spit"] = (tri(sweep(900, 400, d), d) + 0.3 * lowpass(noise(d, rng), 2000)) \
        * env(len(t_axis(d)), 0.002, 0.06, 2)
    # Cambio o inversion del scroll (accesibilidad): tres notas que suben.
    s["sfx_w2_scroll_speed"] = np.concatenate([note(523, 0.06, tri, 2), note(659, 0.06, tri, 2),
        note(784, 0.1, tri, 1.5)])
    # El reloj salta una hora: dos campanadas suaves.
    s["sfx_w2_clock_skip"] = np.concatenate([note(784, 0.12, sine, 1.2), note(587, 0.2, sine, 1.0)])
    # Tocar el borde: zumbido grave de error.
    d = 0.25
    s["sfx_w2_edge_hit"] = soft_square(sweep(220, 150, d), d, 3) * env(len(t_axis(d)), 0.003, 0.1, 1.2)
    # El bucle se repite (sutil): un «swish» bajo.
    d = 0.35
    s["sfx_w2_loop_wrap"] = 0.6 * lowpass(noise(d, rng), 700) * env(len(t_axis(d)), 0.1, 0.2, 0.8)
    # Muro «Cargando mas...»: crujido.
    d = 0.2
    s["sfx_w2_loading_wall_crack"] = (lowpass(noise(d, rng), 1800) + 0.5 * sine(sweep(160, 90, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.08, 2)
    # Reproductor: el gesto obtenido (pausa: dos notas que bajan y se quedan).
    s["sfx_w2_pause_player"] = np.concatenate([note(784, 0.12, soft_square, 1.2), note(523, 0.3, tri, 0.8)])
    # Ambiente del feed: aire con un pulso de «scroll» lento, en bucle sin costura (8 s).
    d = 8.0
    t = t_axis(d)
    air = lowpass(noise(d, rng), 500)
    fade = int(0.5 * RATE)
    ramp = np.linspace(0, 1, fade)
    air[:fade] = air[:fade] * ramp + air[-fade:] * (1 - ramp)
    air = air[: len(t) - fade]
    t = t[: len(air)]
    hum = 0.2 * sine(90, len(t) / RATE)
    swell = 1 + 0.2 * np.sin(2 * np.pi * 4 * t / (len(t) / RATE))
    s["amb_w2_feed"] = normalize(air / max(np.max(np.abs(air)), 1e-9) * 0.8 * swell + hum, 10 ** (-18 / 20))
    # Musica del nivel (bucle de 8 s) y del jefe (la misma mezcla, mas rapida y con pulso).
    s["mus_w2_level"] = normalize(loop_bars([523, 659, 784, 659], 0.25, tri, [131, 175, 147, 196], 0.5),
        10 ** (-14 / 20))
    s["mus_boss2"] = normalize(loop_bars([523, 784, 659, 988, 784, 659], 0.125, soft_square, [131, 131, 175, 196], 0.375),
        10 ** (-14 / 20))
    # Jefe: intro (play que arranca), miniatura del clip, cuenta, pausa y reanudar.
    s["sfx_boss2_intro"] = np.concatenate([note(392, 0.1, soft_square, 1.2), note(523, 0.1, soft_square, 1.2),
        note(784, 0.3, soft_square, 0.8)])
    s["sfx_boss2_clip_preview"] = np.concatenate([note(988, 0.04, tri, 2), note(1175, 0.06, tri, 2)])
    s["sfx_boss2_countdown"] = note(880, 0.09, soft_square, 1.8)
    s["sfx_boss2_pause"] = np.concatenate([note(659, 0.08, soft_square, 1.5), note(440, 0.18, tri, 1.0)])
    s["sfx_boss2_resume"] = np.concatenate([note(440, 0.08, soft_square, 1.5), note(659, 0.12, tri, 1.2)])


def world3(s: dict[str, np.ndarray], rng: np.random.Generator) -> None:
    """Mundo 3 «La Vitrina» (paso 19 de docs/propuesta-mundo-3.md, §6.4): provisionales con los IDs de
    data/audio.json; los definitivos los hace el amigo del usuario con el mismo nombre. Va despues de
    world2: el generador de ruido es comun y asi los del Mundo 1 y 2 no cambian."""
    # Comprimir y recuperar el tamano: barrido que baja (se encoge) y que sube.
    d = 0.18
    s["sfx_gesture_pinch"] = tri(sweep(880, 440, d), d) * env(len(t_axis(d)), 0.004, 0.07, 1.4)
    s["sfx_gesture_unpinch"] = tri(sweep(440, 880, d), d) * env(len(t_axis(d)), 0.004, 0.07, 1.4)
    # Likes: coger un corazon (dos notas que suben), el Ladron roba (dos que bajan con «zip»).
    s["sfx_w3_like_collect"] = np.concatenate([note(988, 0.04, sine, 2), note(1319, 0.07, sine, 1.6)])
    d = 0.2
    zip_ = 0.4 * lowpass(noise(d, rng), 3000) * env(len(t_axis(d)), 0.002, 0.08, 2)
    # Zarpazo del Ladron de likes en Kernel (2026-11-05): golpe de aire que baja.
    d = 0.2
    s["sfx_w3_thief_swipe"] = (0.6 * lowpass(noise(d, rng), 3500) + 0.3 * tri(sweep(900, 250, d), d)) \
        * env(len(t_axis(d)), 0.002, 0.08, 1.8)
    s["sfx_w3_like_stolen"] = mix_at(np.concatenate([note(784, 0.06, tri, 2), note(523, 0.12, tri, 1.5)]),
        zip_, 0.0)
    # Plataforma de likes que aparece o avisa: acorde corto de cristal.
    s["sfx_w3_like_platform"] = mix_at(note(659, 0.2, sine, 1.4), 0.5 * note(988, 0.18, sine, 1.8), 0.02)
    # Publicacion (suma likes) y «Borrar publicaciones» (los quita).
    s["sfx_w3_like_source"] = np.concatenate([note(784, 0.05, tri, 2), note(988, 0.05, tri, 2),
        note(1175, 0.09, tri, 1.5)])
    d = 0.3
    s["sfx_w3_like_reset"] = (0.5 * lowpass(noise(d, rng), 1500) + 0.5 * tri(sweep(660, 220, d), d)) \
        * env(len(t_axis(d)), 0.002, 0.12, 1.4)
    # Flash: carga (zumbido que sube, aviso obligatorio) y disparo (destello blanco de ruido).
    d = 0.6
    s["sfx_w3_flash_charge"] = sine(sweep(400, 1600, d), d) * env(len(t_axis(d)), 0.05, 0.05, 0.6) * 0.6
    d = 0.25
    s["sfx_w3_flash"] = (lowpass(noise(d, rng), 6000) + 0.3 * sine(2093, d)) * env(len(t_axis(d)), 0.001, 0.1, 2.5)
    # Rebote en un espejo: «ting» metalico.
    d = 0.22
    s["sfx_w3_mirror_bounce"] = sum(a * sine(f, d) * np.exp(-t_axis(d) * r) for f, a, r in
        [(1568, 1.0, 14), (1568 * 2.4, 0.3, 22)]) * env(len(t_axis(d)), 0.001, 0.05, 0.4)
    # Filtro cerca (peligro oculto): brillo desafinado (dos senos a 7 Hz de distancia).
    d = 0.6
    s["sfx_w3_filter_shimmer"] = 0.5 * (sine(1046, d) + sine(1053, d)) * np.sin(np.pi * t_axis(d) / d) ** 2
    # «Recortar»: el gesto obtenido (tijeretazo y nota que se queda).
    d = 0.08
    snip = lowpass(noise(d, rng), 5000) * env(len(t_axis(d)), 0.001, 0.03, 4)
    s["sfx_w3_crop_tool"] = np.concatenate([snip, snip, note(659, 0.3, tri, 0.9)])
    # Giro del espejo cazador (accesibilidad, acompana al brillo): tic doble agudo.
    s["sfx_w3_hunter_turn"] = np.concatenate([note(1397, 0.03, tri, 2), np.zeros(int(0.04 * RATE)),
        note(1760, 0.04, tri, 2)])
    # Sale un Reflejo falso: barrido de cristal hacia arriba.
    d = 0.3
    s["sfx_w3_reflection_spawn"] = 0.6 * sine(sweep(523, 1046, d) * (1 + 0.01 * np.sin(2 * np.pi * 9 * t_axis(d))), d) \
        * env(len(t_axis(d)), 0.02, 0.15, 1.0)
    # Placa de pose pisada: «clac» grave.
    d = 0.12
    s["sfx_w3_pose_plate"] = (sine(sweep(180, 110, d), d) + 0.3 * lowpass(noise(d, rng), 1500)) \
        * env(len(t_axis(d)), 0.001, 0.05, 2)
    # Ambiente de la galeria: aire de sala con un brillo lejano, en bucle sin costura (8 s).
    d = 8.0
    t = t_axis(d)
    air = lowpass(noise(d, rng), 450)
    fade = int(0.5 * RATE)
    ramp = np.linspace(0, 1, fade)
    air[:fade] = air[:fade] * ramp + air[-fade:] * (1 - ramp)
    air = air[: len(t) - fade]
    t = t[: len(air)]
    hum = 0.12 * sine(110, len(t) / RATE) + 0.05 * sine(880, len(t) / RATE)
    swell = 1 + 0.15 * np.sin(2 * np.pi * 2 * t / (len(t) / RATE))
    s["amb_w3_gallery"] = normalize(air / max(np.max(np.abs(air)), 1e-9) * 0.8 * swell + hum, 10 ** (-18 / 20))
    # Musica del nivel (bucle de 8 s, vals lento de galeria) y del jefe (mas rapida, con pulso).
    s["mus_w3_level"] = normalize(loop_bars([659, 784, 988, 784], 0.25, sine, [165, 220, 196, 147], 0.5),
        10 ** (-14 / 20))
    s["mus_boss3"] = normalize(loop_bars([659, 988, 784, 1175, 988, 784], 0.125, tri, [165, 165, 220, 196], 0.375),
        10 ** (-14 / 20))
    # Jefe: intro (obturador y «3-2-1»), se gira de espaldas y el marco que se cierra (accesibilidad).
    d = 0.05
    shutter = lowpass(noise(d, rng), 4000) * env(len(t_axis(d)), 0.001, 0.02, 3)
    s["sfx_boss3_intro"] = np.concatenate([shutter, np.zeros(int(0.05 * RATE)), note(523, 0.1, sine, 1.2),
        note(659, 0.1, sine, 1.2), note(988, 0.3, sine, 0.8)])
    d = 0.4
    s["sfx_boss3_turn"] = (0.6 * lowpass(noise(d, rng), 900) + 0.5 * tri(sweep(330, 196, d), d)) \
        * env(len(t_axis(d)), 0.05, 0.15, 1.0)
    d = 0.5
    s["sfx_boss3_frame_close"] = soft_square(sweep(196, 392, d), d, 2) * env(len(t_axis(d)), 0.01, 0.08, 0.8) * 0.7


def hub_4_6(s: dict[str, np.ndarray], rng: np.random.Generator) -> None:
    """Hub de los Mundos 4-6 (paso 7 de docs/propuesta-hub-mundos-4-6.md, 2026-10-27): acertijo
    «Actualizacion del sistema», instalacion, paginas y candado. Va despues de world3 (el generador de
    ruido es comun: asi los anteriores no cambian)."""
    # Verificacion completada: tres notas que suben, limpias (sin rojo: nada hace dano en el hub).
    s["sfx_hub_update_check"] = np.concatenate([note(659, 0.05, tri, 2), note(784, 0.05, tri, 2),
        note(1046, 0.14, sine, 1.2)])
    # Instalacion en marcha (la barra de 3 s): pulso que sube con tics de progreso.
    d = 3.0
    t = t_axis(d)
    rise = 0.35 * tri(sweep(220, 440, d), d) * (0.6 + 0.4 * np.sin(2 * np.pi * 6 * t) ** 2)
    ticks = np.zeros(len(t))
    for k in range(12):
        ticks = mix_at(ticks, 0.4 * note(880 + 40 * k, 0.03, tri, 2), k * 0.25)
    s["sfx_hub_install_bar"] = (rise + ticks) * env(len(t), 0.05, 0.1, 1.0)
    # Instalacion terminada (el destello): acorde que se abre.
    d = 0.7
    chord = sum(a * note(f, d, sine, 0.7) for f, a in ((523, 0.6), (659, 0.5), (784, 0.5), (1046, 0.4)))
    sparkle = 0.15 * lowpass(noise(d, rng), 6000) * env(len(t_axis(d)), 0.001, 0.2, 2.5)
    s["sfx_hub_install"] = chord + sparkle
    # Deslizar de pagina: «swish» corto y suave.
    d = 0.3
    s["sfx_hub_page_slide"] = 0.6 * lowpass(noise(d, rng), 1400) * np.sin(np.pi * t_axis(d) / d) ** 2 \
        + 0.15 * sine(sweep(300, 500, d), d) * env(len(t_axis(d)), 0.05, 0.1)
    # Carpeta bloqueada (candado): «clac» metalico corto.
    d = 0.15
    s["sfx_hub_folder_locked"] = (0.6 * sine(sweep(900, 600, d), d) * np.exp(-t_axis(d) * 30)
        + 0.3 * lowpass(noise(d, rng), 3000) * env(len(t_axis(d)), 0.001, 0.03, 4))


def world4(s: dict[str, np.ndarray], rng: np.random.Generator) -> None:
    """Mundo 4 «El Chat» y El Visto (paso 20 de docs/propuesta-mundo-4.md, §6.4): provisionales con los IDs de
    data/audio.json; los definitivos los hace el amigo del usuario con el mismo nombre. Va despues de hub_4_6
    (el generador de ruido es comun: asi los anteriores no cambian). Tono de chat de madrugada: blando, frio,
    sin agudos estridentes."""
    # Agitar: sacudida (ruido grave que tiembla) con un golpe que se abre.
    d = 0.35
    t = t_axis(d)
    rattle = lowpass(noise(d, rng), 1200) * (0.6 + 0.4 * np.sin(2 * np.pi * 22 * t) ** 2)
    s["sfx_gesture_shake"] = (0.7 * rattle + 0.5 * sine(sweep(180, 90, d), d)) * env(len(t), 0.004, 0.12, 1.2)
    # «Escribiendo…»: tres toques suaves a 0,33 s (los tres puntos de dot_s; un solo sonido por burbuja).
    d = 0.9
    taps = np.zeros(len(t_axis(d)))
    for k in range(3):
        taps = mix_at(taps, note(1046 + 120 * k, 0.05, tri, 2.2), k * 0.33)
    s["sfx_w4_typing"] = taps
    # Burbuja que aparece: «pop» corto que sube.
    d = 0.12
    s["sfx_w4_bubble_pop_in"] = sine(sweep(520, 880, d), d) * env(len(t_axis(d)), 0.002, 0.05, 1.6)
    # Congelarse (cristal que se cierra, baja) y romper la congelacion (cristal que salta, sube con chasquido).
    d = 0.4
    s["sfx_w4_seen_freeze"] = (0.6 * sine(sweep(1318, 659, d), d) + 0.3 * sine(sweep(1975, 988, d), d)) \
        * env(len(t_axis(d)), 0.01, 0.15, 1.0)
    d = 0.25
    s["sfx_w4_seen_break"] = mix_at(0.5 * tri(sweep(659, 1318, d), d) * env(len(t_axis(d)), 0.002, 0.1, 1.4),
        0.5 * lowpass(noise(0.08, rng), 5000) * env(len(t_axis(0.08)), 0.001, 0.03, 3), 0.0)
    # Proyectil de texto del Troll: «fiu» de mensaje enviado.
    d = 0.16
    s["sfx_w4_troll_shot"] = tri(sweep(880, 1318, d), d) * env(len(t_axis(d)), 0.002, 0.06, 1.5)
    # Fantasma: se esfuma (soplido que baja) y aparece (soplido que sube, posicional).
    d = 0.35
    s["sfx_w4_ghost_vanish"] = (0.6 * lowpass(noise(d, rng), 900) + 0.3 * sine(sweep(440, 220, d), d)) \
        * np.sin(np.pi * t_axis(d) / d) ** 2
    s["sfx_w4_ghost_appear"] = (0.6 * lowpass(noise(d, rng), 900) + 0.3 * sine(sweep(220, 440, d), d)) \
        * np.sin(np.pi * t_axis(d) / d) ** 2
    # Acechador que se delata (2026-10-28, Modo oscuro): dos notas graves que suben, como unos ojos que se abren.
    d = 0.3
    lw = np.zeros(len(t_axis(d)))
    lw = mix_at(lw, 0.5 * note(147, 0.12, tri, 4), 0.0)
    lw = mix_at(lw, 0.6 * note(220, 0.16, tri, 3), 0.11)
    s["sfx_w4_lurker_wake"] = lw
    # Autocorrector: dos tics de cursor y un borrado rapido.
    d = 0.3
    ac = np.zeros(len(t_axis(d)))
    ac = mix_at(ac, note(1568, 0.03, tri, 2), 0.0)
    ac = mix_at(ac, note(1568, 0.03, tri, 2), 0.09)
    ac = mix_at(ac, 0.4 * lowpass(noise(0.1, rng), 3000) * env(len(t_axis(0.1)), 0.002, 0.04, 2), 0.18)
    s["sfx_w4_autocorrect"] = ac
    # Sticker que explota: confeti (ruido brillante) con un «plop».
    d = 0.3
    s["sfx_w4_sticker_explode"] = (0.5 * lowpass(noise(d, rng), 5000) + 0.6 * sine(sweep(300, 120, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.12, 2.0)
    # Pulso que interrumpe una zona «Visto»: el doble check que se apaga (dos notas que bajan).
    s["sfx_w4_seen_interrupt"] = np.concatenate([note(988, 0.05, sine, 2), note(740, 0.1, sine, 1.4)])
    # Ola de «Visto»: rumor grave que avanza (golpe largo al arrancar o reanudar; posicional).
    d = 1.2
    t = t_axis(d)
    s["sfx_w4_seen_wave"] = (0.7 * lowpass(noise(d, rng), 300) + 0.4 * sine(82, d)) \
        * (0.7 + 0.3 * np.sin(2 * np.pi * 3 * t)) * np.sin(np.pi * t / d)
    # «¿Deshacer escritura?»: Agitar obtenido (sacudida y acorde que se abre).
    d = 0.6
    chord = sum(a * note(f, d, sine, 0.8) for f, a in ((392, 0.5), (494, 0.4), (587, 0.4)))
    s["sfx_w4_undo"] = mix_at(chord, 0.3 * lowpass(noise(0.2, rng), 1500) * env(len(t_axis(0.2)), 0.002, 0.08, 2), 0.0)
    # Muro de texto que se borra: tecla de borrar repetida.
    d = 0.4
    er = np.zeros(len(t_axis(d)))
    for k in range(5):
        er = mix_at(er, 0.5 * lowpass(noise(0.04, rng), 2500) * env(len(t_axis(0.04)), 0.001, 0.02, 3), k * 0.07)
    s["sfx_w4_typed_wall_erase"] = er + 0.2 * tri(sweep(660, 330, d), d) * env(len(t_axis(d)), 0.01, 0.1)
    # «Se elimino este mensaje»: nota hueca que se apaga.
    s["sfx_w4_message_deleted"] = note(587, 0.25, tri, 1.8) * 0.7
    # Linterna recogida: clic y zumbido que se enciende.
    d = 0.3
    click = lowpass(noise(0.02, rng), 4000) * env(len(t_axis(0.02)), 0.001, 0.01, 3)
    s["sfx_w4_flashlight_on"] = mix_at(0.4 * sine(sweep(220, 330, d), d) * env(len(t_axis(d)), 0.05, 0.1, 0.8),
        click, 0.0)
    # Ambiente: madrugada fria, aire bajo con tecleo lejano, en bucle sin costura (8 s).
    d = 8.0
    t = t_axis(d)
    air = lowpass(noise(d, rng), 350)
    fade = int(0.5 * RATE)
    ramp = np.linspace(0, 1, fade)
    air[:fade] = air[:fade] * ramp + air[-fade:] * (1 - ramp)
    air = air[: len(t) - fade]
    keys = np.zeros(len(air))
    for k in range(9):
        keys = mix_at(keys, 0.08 * lowpass(noise(0.03, rng), 2500) * env(len(t_axis(0.03)), 0.001, 0.02, 3),
            0.4 + k * 0.81)
    hum = 0.08 * sine(98, len(air) / RATE)
    s["amb_w4_chat_night"] = normalize(air / max(np.max(np.abs(air)), 1e-9) * 0.7 + keys + hum, 10 ** (-18 / 20))
    # Musica del nivel (bucle de 8 s, menor y lenta, el tecleo como ritmo) y del jefe (mas fria y con pulso).
    s["mus_w4_level"] = normalize(loop_bars([440, 523, 659, 523], 0.25, sine, [110, 87, 131, 98], 0.5),
        10 ** (-14 / 20))
    s["mus_boss4"] = normalize(loop_bars([440, 659, 523, 784, 659, 523], 0.125, tri, [110, 110, 87, 98], 0.375),
        10 ** (-14 / 20))
    # El Visto: intro (doble check que se ilumina), se esfuma, escudo que estalla, cada punto y el mensaje.
    s["sfx_boss4_intro"] = np.concatenate([note(659, 0.08, sine, 1.4), note(880, 0.08, sine, 1.4),
        note(440, 0.4, tri, 0.7)])
    d = 0.45
    s["sfx_boss4_vanish"] = (0.5 * lowpass(noise(d, rng), 700) + 0.4 * sine(sweep(330, 147, d), d)) \
        * np.sin(np.pi * t_axis(d) / d) ** 2
    d = 0.5
    s["sfx_boss4_shield_break"] = (0.6 * lowpass(noise(d, rng), 4500) + 0.4 * tri(sweep(784, 196, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.2, 1.6)
    s["sfx_boss4_typing"] = note(784, 0.06, tri, 2.2)
    # Blip de la Papelera (interlocutor papelera del 4-2): un «tac» hueco y grave, de papel arrugado.
    s["vox_papelera_blip"] = 0.5 * note(247, 0.035, tri, 1.6) \
        + 0.3 * lowpass(noise(0.035, rng), 1200) * env(len(t_axis(0.035)), 0.002, 0.015, 2)
    d = 0.3
    s["sfx_boss4_send"] = soft_square(sweep(392, 784, d), d, 2) * env(len(t_axis(d)), 0.005, 0.1, 1.0) * 0.7


def world5(s: dict[str, np.ndarray], rng: np.random.Generator) -> None:
    """Mundo 5 «La Tienda» y El Vendedor (paso 20 de docs/propuesta-mundo-5.md, §6.4): provisionales con los IDs
    de data/audio.json; los definitivos los hace el amigo del usuario con el mismo nombre. Va despues de world4
    (el generador de ruido es comun: asi los anteriores no cambian). Tono de centro comercial: brillante, amable y
    un poco demasiado dulce; la caja registradora «trucada» frente a la honesta de Calc."""
    # Tiron de la Oferta (al empezar a tirar): un «uuh» que se acerca (barrido que sube y crece).
    d = 0.6
    t = t_axis(d)
    s["sfx_w5_temptation_pull"] = (0.5 * sine(sweep(220, 330, d), d) + 0.25 * tri(sweep(440, 660, d), d)) \
        * (t / d) ** 1.5 * env(len(t), 0.01, 0.08)
    # Caja sorpresa: buena (dos notas que suben y brillo) y mala (dos notas que bajan, sordas).
    s["sfx_w5_box_open_good"] = np.concatenate([note(784, 0.06, tri, 2), note(1046, 0.16, sine, 1.2)])
    s["sfx_w5_box_open_bad"] = np.concatenate([note(392, 0.08, soft_square, 1.5), note(311, 0.2, tri, 1.0)])
    # Suscripcion: se engancha (clic con muelle), drena (tic por punto) y se cancela (tijeretazo que baja).
    d = 0.18
    s["sfx_w5_subscription_attach"] = 0.6 * sine(sweep(600, 900, d), d) * env(len(t_axis(d)), 0.002, 0.08, 1.4) \
        + 0.3 * lowpass(noise(d, rng), 2500) * env(len(t_axis(d)), 0.001, 0.02, 4)
    s["sfx_w5_subscription_drain"] = note(523, 0.04, tri, 2.4)
    d = 0.25
    s["sfx_w5_subscription_cancel"] = 0.5 * tri(sweep(880, 330, d), d) * env(len(t_axis(d)), 0.002, 0.1, 1.6) \
        + 0.25 * lowpass(noise(d, rng), 5000) * env(len(t_axis(d)), 0.001, 0.04, 3)
    # Pagar: caja registradora «trucada» (campanilla dulce y un cajon que se cierra de golpe).
    bell = note(1318, 0.2, sine, 1.2) + 0.4 * pad(note(1975, 0.12, sine, 1.6), 0.2)
    s["sfx_w5_pay"] = mix_at(np.zeros(len(t_axis(0.35))), bell, 0.0) \
        + pad(0.4 * lowpass(noise(0.08, rng), 900) * env(len(t_axis(0.08)), 0.001, 0.05, 3), 0.35)
    # Cuenta regresiva (cada segundo; senal de ritmo): tic seco y claro.
    s["sfx_w5_countdown"] = note(988, 0.05, soft_square, 2.5)
    # Ambiente del centro comercial (bucle de 12 s): murmullo, megafonia lejana y el aire acondicionado.
    d = 12.0
    t = t_axis(d)
    air = lowpass(noise(d, rng), 500)
    chime = np.zeros(len(t))
    for k, f in enumerate((659, 523, 784)):
        chime = mix_at(chime, 0.15 * note(f, 0.5, sine, 0.6), 3.0 + k * 0.45)
    hum = 0.08 * sine(110, d)
    s["amb_w5_mall"] = normalize(air / max(np.max(np.abs(air)), 1e-9) * 0.7 + chime + hum, 10 ** (-18 / 20))
    # Musica del nivel (hilo musical, mayor y pegadizo) y del jefe (lo mismo, mas rapido y con un bajo insistente).
    s["mus_w5_level"] = normalize(loop_bars([523, 659, 784, 659], 0.25, tri, [131, 175, 196, 131], 0.5),
        10 ** (-14 / 20))
    s["mus_boss5"] = normalize(loop_bars([784, 659, 784, 988, 880, 784], 0.125, soft_square, [196, 196, 147, 165],
        0.375), 10 ** (-14 / 20))
    # Combos: Embestida (golpe grave que cae), Filo (corte rapido y agudo), Sismo (onda grave) y denegado.
    d = 0.35
    s["sfx_combo_ram"] = (0.6 * sine(sweep(240, 70, d), d) + 0.3 * lowpass(noise(d, rng), 900)) \
        * env(len(t_axis(d)), 0.002, 0.15, 1.6)
    d = 0.2
    s["sfx_combo_edge"] = (0.4 * tri(sweep(1400, 2200, d), d) + 0.3 * lowpass(noise(d, rng), 7000)) \
        * env(len(t_axis(d)), 0.001, 0.08, 2.0)
    d = 0.55
    s["sfx_combo_quake"] = (0.7 * sine(sweep(90, 50, d), d) * (1 + 0.3 * np.sin(2 * np.pi * 14 * t_axis(d)))
        + 0.3 * lowpass(noise(d, rng), 400)) * env(len(t_axis(d)), 0.003, 0.25, 1.4)
    s["sfx_combo_denied"] = np.concatenate([note(330, 0.06, soft_square, 2), note(262, 0.1, soft_square, 2)])
    # Persiana rota, estanteria repuesta / caida.
    d = 0.45
    s["sfx_w5_shutter_break"] = (0.5 * lowpass(noise(d, rng), 3000) + 0.3 * soft_square(sweep(300, 120, d), d, 3)) \
        * env(len(t_axis(d)), 0.001, 0.2, 1.8)
    s["sfx_w5_shelf_restock"] = np.concatenate([note(523, 0.05, tri, 2), note(659, 0.05, tri, 2),
        note(784, 0.12, tri, 1.4)])
    d = 0.5
    s["sfx_w5_shelf_fall"] = (0.6 * lowpass(noise(d, rng), 700) + 0.4 * sine(sweep(160, 60, d), d)) \
        * env(len(t_axis(d)), 0.002, 0.3, 1.5)
    # Terminos: aceptar (sello alegre: lo malo) y rechazar (clic pequeno y seco).
    s["sfx_w5_terms_accept"] = np.concatenate([note(659, 0.08, sine, 1.4), note(988, 0.25, sine, 1.0)])
    s["sfx_w5_terms_reject"] = note(1175, 0.04, tri, 3)
    # Prueba gratis (la Combinacion): fanfarria corta de regalo.
    d = 0.8
    fan = np.zeros(len(t_axis(d)))
    for k, f in enumerate((523, 659, 784, 1046)):
        fan = mix_at(fan, 0.5 * note(f, 0.3 if k == 3 else 0.12, tri, 1.2), k * 0.12)
    s["sfx_w5_free_trial"] = fan
    # Devoluciones: monedas que vuelven (tres tintineos que bajan).
    d = 0.5
    back = np.zeros(len(t_axis(d)))
    for k, f in enumerate((1568, 1318, 1175)):
        back = mix_at(back, 0.5 * note(f, 0.1, sine, 2), k * 0.12)
    s["sfx_w5_refund"] = back
    # Lista de deseos: «Anadido al carrito» (pop de compra).
    s["sfx_w5_wishlist_add"] = np.concatenate([note(880, 0.05, sine, 2), note(1175, 0.12, sine, 1.4)])
    # El Vendedor: intro (jingle de bienvenida), aviso del giro (brazos que se recogen; senal de ritmo),
    # lanzamiento de cajas, «Procesando…» y el escaparate que se rompe.
    s["sfx_boss5_intro"] = np.concatenate([note(784, 0.1, tri, 1.2), note(988, 0.1, tri, 1.2),
        note(1175, 0.1, tri, 1.2), note(784, 0.45, sine, 0.8)])
    d = 0.3
    s["sfx_boss5_turn"] = 0.5 * soft_square(sweep(330, 220, d), d, 2) * env(len(t_axis(d)), 0.004, 0.12, 1.2)
    d = 0.3
    s["sfx_boss5_throw"] = 0.5 * lowpass(noise(d, rng), 2000) * np.sin(np.pi * t_axis(d) / d) ** 2 \
        + 0.2 * sine(sweep(400, 800, d), d) * env(len(t_axis(d)), 0.01, 0.1)
    d = 1.0
    t = t_axis(d)
    s["sfx_boss5_processing"] = 0.35 * tri(440, d) * (np.sin(2 * np.pi * 4 * t) > 0) * env(len(t), 0.01, 0.1)
    d = 0.6
    s["sfx_boss5_glass_break"] = (0.6 * lowpass(noise(d, rng), 8000) + 0.25 * sine(sweep(2400, 900, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.3, 2.2)
    # Hub: el fondo completo (arpegio que recorre las cinco piezas) y el candado de M6 que se abre.
    d = 1.0
    arp = np.zeros(len(t_axis(d)))
    for k, f in enumerate((523, 659, 784, 1046, 1318)):
        arp = mix_at(arp, 0.45 * note(f, 0.3, sine, 1.0), k * 0.15)
    s["sfx_hub_photo_complete"] = arp
    d = 0.5
    s["sfx_hub_lock_open"] = mix_at(pad(0.5 * note(900, 0.1, tri, 2.5), d), 0.5 * note(1318, 0.3, sine, 1.0), 0.12)


def world6(s: dict[str, np.ndarray], rng: np.random.Generator) -> None:
    """Mundo 6 «La Nube», el Nodo Maestro, la revelacion del hub e Isak Optimizado (paso 25 de
    docs/propuesta-mundo-6.md, §9.3): provisionales con los IDs de data/audio.json; los definitivos los hace el
    amigo del usuario con el mismo nombre. Va despues de world5 (el generador de ruido es comun: asi los anteriores
    no cambian). Tono de servidor: frio, limpio y sin calidez; las copias no suenan."""
    # Ambiente de la nube (bucle de 12 s): zumbido de ventiladores y un pitido lejano de disco.
    d = 12.0
    fans = lowpass(noise(d, rng), 300)
    beep = np.zeros(len(t_axis(d)))
    for k in range(3):
        beep = mix_at(beep, 0.06 * note(1760, 0.05, sine, 2), 2.0 + k * 3.7)
    s["amb_w6_cloud"] = normalize(fans / max(np.max(np.abs(fans)), 1e-9) * 0.7 + 0.06 * sine(60, d) + beep,
        10 ** (-18 / 20))
    # Musica del nivel (menor, lenta, con eco), sus capas remix (una voz por mundo, el mismo compas) y los jefes.
    s["mus_w6_level"] = normalize(loop_bars([440, 523, 659, 523], 0.5, sine, [110, 110, 98, 82], 1.0),
        10 ** (-15 / 20))
    for n, f in enumerate((880, 988, 1046, 1175, 1318), start=1):
        s["mus_w6_layer_w%d" % n] = normalize(loop_bars([f, 0.75 * f, f, 0.84 * f], 0.5, tri, [55, 55, 49, 41], 1.0),
            10 ** (-20 / 20))
    s["mus_boss6"] = normalize(loop_bars([440, 523, 440, 659, 587, 523], 0.125, soft_square, [110, 110, 82, 98],
        0.375), 10 ** (-14 / 20))
    s["mus_final_boss"] = normalize(loop_bars([392, 466, 523, 466, 392, 349], 0.25, tri, [98, 98, 87, 78], 0.5),
        10 ** (-14 / 20))
    # Nodos de servidor: la onda de datos (barrido grave) y desconectado (dos notas que se apagan).
    d = 0.4
    s["sfx_w6_node_pulse"] = 0.6 * sine(sweep(180, 90, d), d) * env(len(t_axis(d)), 0.005, 0.2, 1.4)
    s["sfx_w6_node_off"] = np.concatenate([note(659, 0.08, tri, 1.6), note(330, 0.25, sine, 1.0)])
    # Nodo de sesion: empieza su cuenta (tic; senal de ritmo) y se cierra (clic que baja).
    s["sfx_w6_session_tick"] = note(1318, 0.04, soft_square, 2.5)
    d = 0.2
    s["sfx_w6_session_closed"] = 0.5 * tri(sweep(990, 440, d), d) * env(len(t_axis(d)), 0.002, 0.08, 1.6)
    # Modo Avion: encendido (sube), tic de la cuenta (senal de ritmo), apagado (baja) y listo otra vez (dos notas).
    d = 0.3
    s["sfx_w6_airplane_on"] = 0.5 * sine(sweep(440, 880, d), d) * env(len(t_axis(d)), 0.005, 0.12, 1.2)
    s["sfx_w6_airplane_tick"] = note(1046, 0.04, tri, 2.4)
    s["sfx_w6_airplane_off"] = 0.5 * sine(sweep(880, 440, d), d) * env(len(t_axis(d)), 0.005, 0.12, 1.2)
    s["sfx_w6_airplane_ready"] = np.concatenate([note(784, 0.06, sine, 1.6), note(1046, 0.12, sine, 1.2)])
    # Terminal del Protocolo: cada ranura que se llena (campanilla limpia).
    s["sfx_w6_protocol_slot"] = note(1568, 0.18, sine, 1.4)
    # Nodo Maestro: ventana (tres notas que suben), tic de la cuenta, cierre, intercambio del Espejo, golpe a la
    # copia (chispa gris), el real actua, el compas de la fase 3 y los sectores encendidos.
    s["sfx_boss6_window_open"] = np.concatenate([note(523, 0.08, tri, 1.4), note(659, 0.08, tri, 1.4),
        note(784, 0.18, tri, 1.0)])
    s["sfx_boss6_window_tick"] = note(880, 0.05, soft_square, 2.5)
    s["sfx_boss6_window_close"] = np.concatenate([note(784, 0.06, tri, 1.6), note(392, 0.18, tri, 1.0)])
    d = 0.35
    s["sfx_boss6_swap"] = (0.4 * sine(sweep(300, 1200, d), d) + 0.2 * lowpass(noise(d, rng), 4000)) \
        * env(len(t_axis(d)), 0.002, 0.15, 1.4)
    d = 0.15
    s["sfx_boss6_copy_hit"] = 0.4 * lowpass(noise(d, rng), 2500) * env(len(t_axis(d)), 0.001, 0.08, 3)
    s["sfx_boss6_act"] = note(220, 0.12, soft_square, 1.6)
    s["sfx_boss6_beat"] = note(110, 0.08, sine, 2.0)
    s["sfx_boss6_sector_ready"] = np.concatenate([note(659, 0.06, sine, 1.4), note(659, 0.06, sine, 1.4),
        note(988, 0.14, sine, 1.0)])
    # Revelacion del hub: cinco parpadeos de recuerdo (una nota por mundo), el espejo que sube y al entrar.
    for n, f in enumerate((523, 587, 659, 784, 880), start=1):
        s["sfx_hub_memory_blink_%d" % n] = note(f, 0.16, sine, 1.2)
    d = 1.2
    s["sfx_hub_mirror_rise"] = 0.4 * sine(sweep(220, 660, d), d) * env(len(t_axis(d)), 0.05, 0.3, 1.0)
    d = 0.6
    s["sfx_hub_mirror_enter"] = (0.4 * sine(sweep(880, 220, d), d) + 0.2 * lowpass(noise(d, rng), 3000)) \
        * env(len(t_axis(d)), 0.01, 0.25, 1.2)
    # Isak Optimizado: «RECALCULANDO» (senal de ritmo), conector encontrado, cable cortado, serie al vacio,
    # escape y el espejo que se rompe.
    s["sfx_final_recalc"] = np.concatenate([note(988, 0.05, soft_square, 2), note(740, 0.05, soft_square, 2),
        note(988, 0.05, soft_square, 2)])
    s["sfx_final_cable_ready"] = note(1175, 0.2, sine, 1.0)
    d = 0.25
    s["sfx_final_cable_cut"] = (0.4 * lowpass(noise(d, rng), 6000) + 0.3 * tri(sweep(1200, 300, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.1, 2.0)
    d = 0.4
    s["sfx_final_miss"] = 0.4 * lowpass(noise(d, rng), 1200) * np.sin(np.pi * t_axis(d) / d) ** 2
    d = 1.0
    s["sfx_final_escape"] = 0.4 * tri(sweep(660, 165, d), d) * env(len(t_axis(d)), 0.02, 0.4, 1.0)
    d = 0.7
    s["sfx_mirror_break"] = (0.6 * lowpass(noise(d, rng), 9000) + 0.25 * sine(sweep(3000, 1000, d), d)) \
        * env(len(t_axis(d)), 0.001, 0.35, 2.2)


def write_wav(path: str, data: np.ndarray) -> None:
    pcm = np.clip(data, -1, 1)
    pcm = (pcm * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", default=os.path.join(ROOT, "assets", "audio"))
    parser.add_argument("--only", default="")
    args = parser.parse_args(argv)
    os.makedirs(args.out, exist_ok=True)
    rng = np.random.default_rng(20261020)
    sounds = build(rng)
    written = 0
    for name, data in sounds.items():
        if args.only and not name.startswith(args.only):
            continue
        quiet = name.startswith(("amb_", "mus_", "sfx_isak_step"))
        write_wav(os.path.join(args.out, name + ".wav"), data if quiet else normalize(data))
        written += 1
    print(f"gen_audio_placeholders: {written} archivos en {os.path.relpath(args.out, ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
