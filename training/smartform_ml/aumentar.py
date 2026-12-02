"""Aumento de datos para videos REALES (solo en entrenamiento).

Convierte unas pocas tomas reales en varias versiones plausibles:
espejo (mira al otro lado), escala, rotación leve de la cámara, velocidad
±20 %, menos FPS y algo de ruido. La etiqueta no cambia.
"""
import math

import numpy as np


def aumentar(seq: dict, semilla: int) -> dict:
    r = np.random.default_rng(semilla)
    p = seq["puntos"].copy()
    w, h = seq["ancho"], seq["alto"]
    xy = p[..., :2]
    cx, cy = w / 2, h / 2
    if r.random() < 0.5:  # espejo: la persona mira hacia el otro lado
        xy[..., 0] = w - xy[..., 0]
    esc = r.uniform(0.85, 1.15)
    rot = math.radians(r.uniform(-6, 6))
    x, y = xy[..., 0] - cx, xy[..., 1] - cy
    xy[..., 0] = cx + esc * (x * math.cos(rot) - y * math.sin(rot))
    xy[..., 1] = cy + esc * (x * math.sin(rot) + y * math.cos(rot))
    xy += r.normal(0, h * 0.002, xy.shape)
    t = seq["t"] / r.uniform(0.8, 1.25)  # más rápido o más lento
    paso = int(r.choice([1, 1, 2]))      # a veces, la mitad de FPS
    nuevo = dict(seq)
    nuevo.update(puntos=p[::paso].astype(np.float32), t=t[::paso],
                 video=seq["video"], origen="real_aumentado")
    return nuevo
