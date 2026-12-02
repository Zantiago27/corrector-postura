"""Formato de las secuencias de puntos y utilidades de pose.

Una "secuencia" es un dict (se guarda como .npz) con:
    puntos : float32 (T, 33, 3)  -> x, y en PÍXELES y visibilidad (0..1)
    t      : float64 (T,)        -> segundos desde el inicio del video
    ancho, alto                  -> tamaño del frame
    ejercicio, etiqueta, tipo, video, persona, origen  -> metadatos (str)

Los 33 puntos siguen la numeración de BlazePose, la MISMA que usa ML Kit en
la app. Se guardan en píxeles (no normalizados) porque los ángulos solo son
correctos en píxeles: en coordenadas 0..1 un frame 9:16 deforma los ángulos.
"""
from pathlib import Path

import numpy as np

NUM_PUNTOS = 33
NARIZ = 0
# (izquierdo, derecho) en numeración BlazePose.
INDICES = {
    "hombro": (11, 12),
    "codo": (13, 14),
    "muneca": (15, 16),
    "cadera": (23, 24),
    "rodilla": (25, 26),
    "tobillo": (27, 28),
    "talon": (29, 30),
    "punta": (31, 32),
}


def indice(nombre: str, izquierdo: bool) -> int:
    i, d = INDICES[nombre]
    return i if izquierdo else d


def guardar(ruta, seq: dict) -> None:
    Path(ruta).parent.mkdir(parents=True, exist_ok=True)
    np.savez_compressed(ruta, **seq)


def cargar(ruta) -> dict:
    with np.load(ruta, allow_pickle=False) as z:
        seq = {k: z[k] for k in z.files}
    for k in ("ejercicio", "etiqueta", "tipo", "video", "persona", "origen"):
        if k in seq:
            seq[k] = str(seq[k])
    for k in ("ancho", "alto"):
        if k in seq:
            seq[k] = float(seq[k])
    return seq


def nueva_secuencia(puntos, t, ancho, alto, **meta) -> dict:
    seq = {
        "puntos": np.asarray(puntos, dtype=np.float32),
        "t": np.asarray(t, dtype=np.float64),
        "ancho": float(ancho),
        "alto": float(alto),
    }
    for k in ("ejercicio", "etiqueta", "tipo", "video", "persona", "origen"):
        seq[k] = str(meta.get(k, ""))
    return seq
