"""Motor de repeticiones + reglas, igual que la app.

Replica lib/core/motor_ejercicio.dart (Fases B, I.4 e I.5) y las recetas de
sentadilla y curl. Sirve para dos cosas:
  1. Cortar cada video en repeticiones EXACTAMENTE como lo haría la app.
  2. Calcular el veredicto de "solo reglas" (la línea base del modelo).
"""
from dataclasses import dataclass, field

import numpy as np

from .filtro import OneEuro
from .geometria import angulo, inclinacion
from .pose import indice

UMBRAL_VISIBILIDAD = 0.5
CONFIRMACION_FASE = 0.050  # s (Fase I.5)
MARGEN_LADO = 0.15


@dataclass
class Regla:
    id: str
    tipo: str  # "instantanea" | "al_completar"
    funcion: object  # ctx -> bool (instantánea) | ctx -> valor (al completar)
    condicion_rep: object = None  # (valor, duracion) -> bool
    agregado: str = "min"
    ms_minimos: int = 100


@dataclass
class Receta:
    id: str
    requeridos: tuple
    metrica: object  # ctx -> float
    umbral_extremo: float
    umbral_reposo: float
    extremo_es_menor: bool = True
    duracion_minima: float = 0.5
    reglas: list = field(default_factory=list)


class Contexto:
    """Pose de UN frame vista desde el lado elegido (como ContextoRegla)."""

    def __init__(self, pose: dict, izquierdo: bool):
        self.pose, self.izq = pose, izquierdo

    def p(self, nombre):
        return self.pose.get(indice(nombre, self.izq))

    def angulo(self, a, b, c):
        pa, pb, pc = self.p(a), self.p(b), self.p(c)
        return None if None in (pa, pb, pc) else angulo(pa, pb, pc)

    def inclinacion(self, arriba, abajo):
        pa, pb = self.p(arriba), self.p(abajo)
        return None if None in (pa, pb) else inclinacion(pa, pb)


def _v(x, defecto=0.0):
    return defecto if x is None else x


# ----------------------------------------------------------------------------
# RECETAS (mismos umbrales que lib/ejercicios/*.dart)
# ----------------------------------------------------------------------------

SENTADILLA = Receta(
    id="squat",
    requeridos=("hombro", "cadera", "rodilla", "tobillo"),
    metrica=lambda c: c.angulo("cadera", "rodilla", "tobillo"),
    umbral_extremo=120, umbral_reposo=160, duracion_minima=0.6,
    reglas=[
        Regla("profundidad_insuficiente", "al_completar",
              lambda c: c.angulo("cadera", "rodilla", "tobillo"),
              condicion_rep=lambda v, d: v > 100, agregado="min"),
        Regla("torso_inclinado", "instantanea",
              lambda c: _v(c.inclinacion("hombro", "cadera")) > 55),
    ],
)

CURL = Receta(
    id="curl",
    requeridos=("hombro", "codo", "muneca", "cadera"),
    metrica=lambda c: c.angulo("hombro", "codo", "muneca"),
    umbral_extremo=75, umbral_reposo=140, duracion_minima=0.6,
    reglas=[
        Regla("codo_separado", "instantanea",
              lambda c: _v(c.angulo("codo", "hombro", "cadera")) > 40),
        Regla("tronco_balanceo", "instantanea",
              lambda c: _v(c.inclinacion("hombro", "cadera")) > 15),
        Regla("curl_incompleto", "al_completar",
              lambda c: c.angulo("hombro", "codo", "muneca"),
              condicion_rep=lambda v, d: v > 55, agregado="min"),
    ],
)

RECETAS = {"squat": SENTADILLA, "curl": CURL}


class Racha:
    def __init__(self):
        self.desde, self.frames = None, 0

    def actualizar(self, cumple, t):
        if cumple:
            self.desde = t if self.desde is None else self.desde
            self.frames += 1
        else:
            self.desde, self.frames = None, 0

    def confirmada(self, t, minimo, frames=2):
        return self.desde is not None and self.frames >= frames and t - self.desde >= minimo - 1e-9


@dataclass
class Rep:
    """Una repetición detectada (índices de frame dentro de la secuencia)."""
    i_inicio: int
    i_fin: int
    t_inicio: float
    t_fin: float
    izquierdo: bool
    errores_reglas: list

    @property
    def correcta_reglas(self):
        return not self.errores_reglas


def segmentar(seq: dict, receta: Receta):
    """Recorre la secuencia como la app y devuelve (reps, poses_suavizadas).

    poses_suavizadas: lista (por frame) de {indice: (x, y)} o None si en ese
    frame no se veían los puntos requeridos (la app hace pausa).
    """
    puntos, ts = seq["puntos"], seq["t"]
    filtro = OneEuro()
    izq = False
    fase = "reposo"
    rachas = {k: Racha() for k in ("en_reposo", "fuera_reposo", "en_extremo", "fuera_extremo")}
    rachas_reglas = {}
    reps, suavizadas = [], []
    i_ini = t_ini = None
    errores_rep, agregados = set(), {}

    def descartar():
        nonlocal i_ini, t_ini
        i_ini = t_ini = None
        errores_rep.clear()
        agregados.clear()

    for i in range(len(ts)):
        t = float(ts[i])
        fr = puntos[i]
        # Lado más visible (con margen, como la app).
        conf = {}
        for lado in (False, True):
            conf[lado] = np.mean([fr[indice(n, lado), 2] for n in receta.requeridos])
        if not izq and conf[True] > conf[False] + MARGEN_LADO:
            izq = True
        elif izq and conf[False] > conf[True] + MARGEN_LADO:
            izq = False
        visibles = all(fr[indice(n, izq), 2] >= UMBRAL_VISIBILIDAD for n in receta.requeridos)
        if not visibles:  # pausa: como MotorEjercicio.pausar()
            filtro.reiniciar()
            for r in rachas.values():
                r.actualizar(False, t)
            rachas_reglas.clear()
            suavizadas.append(None)
            continue

        crudo = {j: (float(fr[j, 0]), float(fr[j, 1])) for j in range(fr.shape[0]) if fr[j, 2] > 0}
        pose = filtro(crudo, t)
        suavizadas.append(pose)
        ctx = Contexto(pose, izq)
        valor = receta.metrica(ctx)
        if valor is None:
            continue

        en_re = valor > receta.umbral_reposo if receta.extremo_es_menor else valor < receta.umbral_reposo
        en_ex = valor < receta.umbral_extremo if receta.extremo_es_menor else valor > receta.umbral_extremo
        rachas["en_reposo"].actualizar(en_re, t)
        rachas["fuera_reposo"].actualizar(not en_re, t)
        rachas["en_extremo"].actualizar(en_ex, t)
        rachas["fuera_extremo"].actualizar(not en_ex, t)
        ok = lambda k: rachas[k].confirmada(t, CONFIRMACION_FASE)

        if fase == "reposo":
            if ok("fuera_reposo"):
                fase = "ida"
                descartar()
                i_ini, t_ini = i, t
        elif fase == "ida":
            if ok("en_extremo"):
                fase = "extremo"
            elif ok("en_reposo"):
                fase = "reposo"
                descartar()
        elif fase == "extremo":
            if ok("fuera_extremo"):
                fase = "vuelta"
        elif fase == "vuelta":
            if ok("en_reposo"):
                fase = "reposo"
                if t_ini is not None and t - t_ini >= receta.duracion_minima:
                    errores = set(errores_rep)
                    for r in receta.reglas:
                        if r.tipo == "al_completar" and r.id in agregados:
                            if r.condicion_rep(agregados[r.id], t - t_ini):
                                errores.add(r.id)
                    reps.append(Rep(i_ini, i, t_ini, t, izq, sorted(errores)))
                descartar()
            elif ok("en_extremo"):
                fase = "extremo"

        # Reglas instantáneas (solo en movimiento) y medidas "al completar".
        for r in receta.reglas:
            if r.tipo != "instantanea":
                continue
            racha = rachas_reglas.setdefault(r.id, Racha())
            if fase == "reposo":
                racha.actualizar(False, t)
                continue
            racha.actualizar(bool(r.funcion(ctx)), t)
            if racha.confirmada(t, r.ms_minimos / 1000):
                errores_rep.add(r.id)
        if fase != "reposo":
            for r in receta.reglas:
                if r.tipo == "al_completar":
                    v = r.funcion(ctx)
                    if v is not None:
                        previo = agregados.get(r.id)
                        agregados[r.id] = v if previo is None else (
                            min(previo, v) if r.agregado == "min" else max(previo, v))
    return reps, suavizadas
