"""Rasgos (features) de cada repetición.

Se usan ÁNGULOS y ALTURAS normalizadas, no coordenadas crudas:
  - no dependen de la distancia a la cámara, del lado visible ni de hacia
    dónde mira la persona;
  - se calculan igual de fácil en Dart (para llevar el modelo a la app).

Por cada rep se obtiene:
  - una serie de N_PASOS frames con C canales (para modelos secuenciales);
  - un vector "resumen" con estadísticas + rasgos temporales pensados para
    los errores que las reglas no ven (buenos días, rebote, ritmo).
"""
import math

import numpy as np

from .geometria import angulo, distancia, inclinacion
from .pose import NARIZ, indice

N_PASOS = 32
MARGEN_PREVIO = 0.3  # s antes del inicio detectado (la app confirma tarde)

CANALES = {
    "squat": ["rodilla", "cadera", "torso", "altura_cadera", "altura_hombro"],
    "curl": ["codo", "hombro", "torso", "altura_muneca", "avance_codo"],
}


def _canales_frame(ejercicio, pose, izq):
    g = lambda n: pose.get(indice(n, izq))
    hom, cad = g("hombro"), g("cadera")
    if hom is None or cad is None:
        return None
    esc = max(distancia(hom, cad), 1e-6)  # largo del torso
    tor = inclinacion(hom, cad)
    if ejercicio == "squat":
        rod, tob = g("rodilla"), g("tobillo")
        if rod is None or tob is None:
            return None
        return [angulo(cad, rod, tob), angulo(hom, cad, rod), tor,
                (tob[1] - cad[1]) / esc, (tob[1] - hom[1]) / esc]
    codo, mun = g("codo"), g("muneca")
    if codo is None or mun is None:
        return None
    nar = pose.get(NARIZ)
    adelante = 1.0 if nar is None or nar[0] >= hom[0] else -1.0  # hacia dónde mira
    return [angulo(hom, codo, mun), angulo(codo, hom, cad), tor,
            (cad[1] - mun[1]) / esc, adelante * (codo[0] - hom[0]) / esc]


def serie_rep(ejercicio, seq, suavizadas, rep):
    """Matriz (N_PASOS, C) re-muestreada en el tiempo, o None."""
    ts = seq["t"]
    i0 = int(np.searchsorted(ts, rep.t_inicio - MARGEN_PREVIO))
    filas, tiempos = [], []
    for i in range(i0, rep.i_fin + 1):
        pose = suavizadas[i]
        if pose is None:
            continue
        v = _canales_frame(ejercicio, pose, rep.izquierdo)
        if v is None or any(x is None for x in v):
            continue
        filas.append(v)
        tiempos.append(ts[i])
    if len(filas) < 5:
        return None, None
    filas, tiempos = np.array(filas, float), np.array(tiempos, float)
    u = (tiempos - tiempos[0]) / max(tiempos[-1] - tiempos[0], 1e-6)
    objetivo = np.linspace(0, 1, N_PASOS)
    serie = np.stack([np.interp(objetivo, u, filas[:, c]) for c in range(filas.shape[1])], axis=1)
    return serie, float(tiempos[-1] - tiempos[0])


def _cruce(curva, nivel, desde):
    """Primer índice >= desde donde curva cruza 'nivel' (subiendo)."""
    for i in range(desde, len(curva)):
        if curva[i] >= nivel:
            return i
    return len(curva) - 1


def _minimos_locales(x, prominencia):
    n = 0
    for i in range(1, len(x) - 1):
        if x[i] < x[i - 1] and x[i] <= x[i + 1]:
            izq, der = x[:i].max(), x[i + 1:].max()
            if min(izq, der) - x[i] >= prominencia:
                n += 1
    return n


def nombres_resumen(ejercicio):
    nombres = []
    for c in CANALES[ejercicio]:
        nombres += [f"{c}_{e}" for e in ("min", "max", "media", "std", "pos_min", "pos_max", "vel_max")]
    nombres += ["duracion", "ratio_ida_vuelta", "desfase_subida", "extra_torso_vuelta", "n_minimos"]
    return nombres


def resumen(ejercicio, serie, duracion):
    """Vector de rasgos interpretables (para Random Forest / MLP)."""
    f = []
    dt = duracion / (N_PASOS - 1)
    for c in range(serie.shape[1]):
        x = serie[:, c]
        vel = np.abs(np.diff(x)) / max(dt, 1e-6)
        f += [x.min(), x.max(), x.mean(), x.std(),
              x.argmin() / (N_PASOS - 1), x.argmax() / (N_PASOS - 1), vel.max()]
    principal = serie[:, 0]  # rodilla (sentadilla) o codo (curl)
    i_ext = int(principal.argmin())
    f += [duracion, (i_ext + 1) / max(N_PASOS - i_ext, 1)]
    # Desfase en la vuelta: ¿qué parte vuelve antes? En sentadilla, la cadera
    # frente al hombro (buenos días = la cadera sube primero).
    a, b = (3, 4) if ejercicio == "squat" else (0, 2)
    ca, cb = serie[:, a], serie[:, b]
    def mitad(cur):
        lo, hi = cur[i_ext:].min(), cur[i_ext:].max()
        return _cruce(cur, lo + 0.5 * (hi - lo), i_ext) if hi - lo > 1e-6 else i_ext
    f.append((mitad(cb) - mitad(ca)) / (N_PASOS - 1))
    torso = serie[:, 2]
    f.append(torso[i_ext:].max() - torso[i_ext])  # el torso se va más al subir
    f.append(_minimos_locales(principal, 4.0))     # rebotes
    return np.array(f, dtype=np.float32)


def rasgos_de_secuencia(ejercicio, seq, reps, suavizadas):
    """Lista de dicts por rep: serie, resumen y metadatos."""
    salida = []
    for k, rep in enumerate(reps):
        serie, dur = serie_rep(ejercicio, seq, suavizadas, rep)
        if serie is None:
            continue
        salida.append(dict(
            serie=serie.astype(np.float32), resumen=resumen(ejercicio, serie, dur),
            y=int(seq["etiqueta"] == "incorrecto"), reglas=int(not rep.correcta_reglas),
            errores_reglas=";".join(rep.errores_reglas), tipo=seq.get("tipo", ""),
            video=seq["video"], persona=seq["persona"], origen=seq["origen"], n_rep=k + 1,
        ))
    return salida
