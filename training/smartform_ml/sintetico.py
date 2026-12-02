"""Generador de repeticiones SINTÉTICAS (esqueletos, no imágenes).

El modelo no ve píxeles: ve los puntos del cuerpo. Aquí se generan esos
puntos con un modelo cinemático 2D de perfil, con control total de la
técnica, así la etiqueta es EXACTA. Se varía la persona (largo de huesos),
la velocidad, los FPS, el lado visible, la orientación y el ruido.

Regla de oro: entrenar con sintético + real, EVALUAR SOLO CON REAL.

Tipos de rep (columna "tipo"):
  sentadilla: correcta, poca_profundidad, torso_inclinado, buenos_dias,
              rebote, muy_rapida
  curl:       correcta, codo_separado, balanceo, incompleto, muy_rapido
"""
import math

import numpy as np

from .pose import INDICES, NARIZ, NUM_PUNTOS, nueva_secuencia

TIPOS = {
    "squat": ["poca_profundidad", "torso_inclinado", "buenos_dias", "rebote", "muy_rapida"],
    "curl": ["codo_separado", "balanceo", "incompleto", "muy_rapido"],
}


def _suave(u):
    """0→1 con aceleración y frenada suaves."""
    u = min(max(u, 0.0), 1.0)
    return (1 - math.cos(math.pi * u)) / 2


def _persona(rnd):
    """Proporciones del cuerpo (en "unidades"; la escala final es aleatoria)."""
    return dict(
        tibia=rnd.uniform(0.95, 1.10), muslo=rnd.uniform(0.95, 1.12),
        torso=rnd.uniform(1.05, 1.30), cabeza=rnd.uniform(0.30, 0.38),
        brazo=rnd.uniform(0.62, 0.74), antebrazo=rnd.uniform(0.55, 0.66),
        pie=rnd.uniform(0.38, 0.46),
    )


# ----------------------------------------------------------------------------
# SENTADILLA (perfil; x hacia adelante, y hacia arriba; tobillo en el origen)
# ----------------------------------------------------------------------------

def _pose_sentadilla(c, rodilla, torso, brazos_adelante=True):
    flex = 180.0 - rodilla
    s, h, b = math.radians(0.36 * flex), math.radians(0.64 * flex), math.radians(torso)
    tob = (0.0, 0.0)
    rod = (tob[0] + c["tibia"] * math.sin(s), tob[1] + c["tibia"] * math.cos(s))
    cad = (rod[0] - c["muslo"] * math.sin(h), rod[1] + c["muslo"] * math.cos(h))
    hom = (cad[0] + c["torso"] * math.sin(b), cad[1] + c["torso"] * math.cos(b))
    nar = (hom[0] + c["cabeza"] * math.sin(b) + 0.08, hom[1] + c["cabeza"] * math.cos(b))
    ang_brazo = math.radians(80 if brazos_adelante else 10)  # desde la vertical hacia adelante
    codo = (hom[0] + c["brazo"] * math.sin(ang_brazo), hom[1] - c["brazo"] * math.cos(ang_brazo))
    mun = (codo[0] + c["antebrazo"] * math.sin(ang_brazo), codo[1] - c["antebrazo"] * math.cos(ang_brazo))
    return dict(hombro=hom, codo=codo, muneca=mun, cadera=cad, rodilla=rod, tobillo=tob,
                talon=(-0.25 * c["pie"], -0.04), punta=(0.75 * c["pie"], -0.04), nariz=nar)


def _rep_sentadilla(c, tipo, rnd):
    """Devuelve (duración, f(t) -> (rodilla, torso)) de una rep."""
    rod_min = float(np.clip(rnd.gauss(86, 6), 72, 96))
    torso_max = float(np.clip(rnd.gauss(30, 7), 15, 46))
    bajada, abajo, subida = rnd.uniform(1.0, 1.8), rnd.uniform(0.1, 0.5), rnd.uniform(0.8, 1.5)
    rebote = buenos_dias = 0.0
    if tipo == "poca_profundidad":
        rod_min = rnd.uniform(104, 115)
    elif tipo == "torso_inclinado":
        torso_max = rnd.uniform(58, 70)
    elif tipo == "buenos_dias":
        buenos_dias = rnd.uniform(14, 24)  # grados extra de torso al subir
    elif tipo == "rebote":
        abajo, rebote = 0.0, rnd.uniform(10, 18)
        subida = rnd.uniform(0.5, 0.8)
    elif tipo == "muy_rapida":
        bajada, abajo, subida = rnd.uniform(0.45, 0.6), 0.0, rnd.uniform(0.45, 0.6)
    t_reb = 0.35 if rebote else 0.0
    dur = bajada + abajo + t_reb + subida

    def f(t):
        if t < bajada:
            p = _suave(t / bajada)
            return 175 - (175 - rod_min) * p, 8 + (torso_max - 8) * p
        t -= bajada
        if t < abajo:
            return rod_min, torso_max
        t -= abajo
        if t < t_reb:  # sube un poco y vuelve a caer (rebote sin control)
            k = math.sin(math.pi * t / t_reb)
            return rod_min + rebote * k, torso_max - 3 * k
        t -= t_reb
        q = min(t / subida, 1.0)
        if buenos_dias:  # la cadera (rodilla) sube primero; el pecho se queda
            q_rod, q_tor = _suave(q ** 0.55), _suave(q ** 1.9)
            extra = buenos_dias * math.sin(math.pi * min(q * 1.2, 1.0))
        else:
            q_rod = q_tor = _suave(q)
            extra = 0.0
        return (rod_min + (175 - rod_min) * q_rod,
                torso_max - (torso_max - 8) * q_tor + extra)
    return dur, f


# ----------------------------------------------------------------------------
# CURL (perfil; hombro en el origen)
# ----------------------------------------------------------------------------

def _pose_curl(c, codo_ang, brazo_adelante, torso):
    """codo_ang: ángulo del codo; brazo_adelante: grados que el brazo se
    separa del torso hacia adelante; torso: inclinación (+ adelante)."""
    b = math.radians(torso)
    hom = (0.0, 0.0)
    cad = (hom[0] - c["torso"] * math.sin(b), hom[1] - c["torso"] * math.cos(b))
    alfa = math.radians(-torso + brazo_adelante)  # desde la vertical hacia abajo
    codo = (hom[0] + c["brazo"] * math.sin(alfa), hom[1] - c["brazo"] * math.cos(alfa))
    beta = alfa + math.radians(180 - codo_ang)
    mun = (codo[0] + c["antebrazo"] * math.sin(beta), codo[1] - c["antebrazo"] * math.cos(beta))
    nar = (hom[0] + c["cabeza"] * math.sin(b) + 0.08, hom[1] + c["cabeza"] * math.cos(b))
    rod = (cad[0], cad[1] - c["muslo"])
    tob = (rod[0], rod[1] - c["tibia"])
    return dict(hombro=hom, codo=codo, muneca=mun, cadera=cad, rodilla=rod, tobillo=tob,
                talon=(tob[0] - 0.25 * c["pie"], tob[1] - 0.04),
                punta=(tob[0] + 0.75 * c["pie"], tob[1] - 0.04), nariz=nar)


def _rep_curl(c, tipo, rnd):
    codo_min = float(np.clip(rnd.gauss(45, 5), 36, 53))
    adelante_max = rnd.uniform(3, 14)
    torso0 = rnd.uniform(-3, 5)
    balanceo = 0.0
    subida, arriba, bajada = rnd.uniform(0.8, 1.3), rnd.uniform(0.1, 0.4), rnd.uniform(1.0, 1.8)
    if tipo == "codo_separado":
        adelante_max = rnd.uniform(46, 65)
    elif tipo == "balanceo":
        balanceo = rnd.uniform(17, 26)  # se echa hacia atrás para subir
    elif tipo == "incompleto":
        codo_min = rnd.uniform(61, 70)
    elif tipo == "muy_rapido":
        subida, arriba, bajada = rnd.uniform(0.45, 0.6), 0.0, rnd.uniform(0.5, 0.65)
    dur = subida + arriba + bajada

    def f(t):
        if t < subida:
            p = _suave(t / subida)
            sw = balanceo * math.sin(math.pi * min(t / subida * 1.1, 1.0))
        elif t < subida + arriba:
            p, sw = 1.0, 0.0
        else:
            p = 1 - _suave((t - subida - arriba) / bajada)
            sw = 0.0
        return 168 - (168 - codo_min) * p, adelante_max * p, torso0 - sw
    return dur, f


# ----------------------------------------------------------------------------
# SERIE COMPLETA → secuencia de 33 puntos en píxeles
# ----------------------------------------------------------------------------

def generar_serie(ejercicio, tipo, semilla, n_reps=None):
    """Una "toma" sintética: varias reps del mismo tipo, como un video real."""
    rnd = np.random.default_rng(semilla)
    import random as _r
    r = _r.Random(int(semilla))
    c = _persona(r)
    n_reps = n_reps or r.randint(4, 8)
    fps = r.uniform(15, 30)
    ancho, alto = (480.0, 640.0) if r.random() < 0.7 else (640.0, 480.0)
    escala = alto * r.uniform(0.18, 0.26)  # px por unidad de cuerpo
    mira_derecha = r.random() < 0.5
    lado_izq_visible = r.random() < 0.5
    rot = math.radians(r.uniform(-4, 4))
    ruido = alto * r.uniform(0.002, 0.006)
    cx = ancho * r.uniform(0.40, 0.60)
    base_y = alto * r.uniform(0.86, 0.94) if ejercicio == "squat" else alto * r.uniform(0.25, 0.32)

    reps = [(_rep_sentadilla if ejercicio == "squat" else _rep_curl)(c, tipo, r) for _ in range(n_reps)]
    pausa_ini, pausa_fin = r.uniform(0.8, 1.5), r.uniform(0.8, 1.2)
    total = pausa_ini + sum(d + r.uniform(0.3, 0.9) for d, _ in reps) + pausa_fin

    # Línea de tiempo: (inicio, fin, f) de cada rep.
    linea, t0 = [], pausa_ini
    for d, f in reps:
        linea.append((t0, t0 + d, f))
        t0 += d + r.uniform(0.3, 0.9)

    def estado(t):
        for a, b, f in linea:
            if a <= t < b:
                return f(t - a)
        return (175.0, 8.0) if ejercicio == "squat" else (168.0, 0.0, linea[0][2](0)[2])

    ts, frames = [], []
    t = 0.0
    while t < total:
        e = estado(t)
        pose = _pose_sentadilla(c, *e) if ejercicio == "squat" else _pose_curl(c, *e)
        fr = np.zeros((NUM_PUNTOS, 3), dtype=np.float32)
        for nombre, (x, y) in pose.items():
            xx = (x if mira_derecha else -x)
            px = cx + escala * (xx * math.cos(rot) - y * math.sin(rot))
            py = base_y - escala * (xx * math.sin(rot) + y * math.cos(rot))
            if nombre == "nariz":
                fr[NARIZ] = (px + rnd.normal(0, ruido), py + rnd.normal(0, ruido), 0.95)
                continue
            i_izq, i_der = INDICES[nombre]
            cerca, lejos = (i_izq, i_der) if lado_izq_visible else (i_der, i_izq)
            fr[cerca] = (px + rnd.normal(0, ruido), py + rnd.normal(0, ruido), rnd.uniform(0.85, 0.99))
            # El lado lejano: casi en el mismo sitio, más ruidoso y poco visible.
            fr[lejos] = (px + rnd.normal(0, 3 * ruido) + escala * 0.05,
                         py + rnd.normal(0, 3 * ruido), rnd.uniform(0.15, 0.45))
        ts.append(t)
        frames.append(fr)
        t += (1.0 / fps) * r.uniform(0.85, 1.15)  # jitter entre frames

    etiqueta = "correcto" if tipo == "correcta" else "incorrecto"
    return nueva_secuencia(np.stack(frames), ts, ancho, alto, ejercicio=ejercicio,
                           etiqueta=etiqueta, tipo=tipo, video=f"sint_{ejercicio}_{tipo}_{semilla}",
                           persona=f"sint_{semilla}", origen="sintetico")


def generar_lote(ejercicio, n_series, semilla=0, proporcion_correctas=0.5):
    """n_series tomas: la mitad correctas y el resto repartido entre errores."""
    r = np.random.default_rng(semilla)
    series = []
    for k in range(n_series):
        if r.random() < proporcion_correctas:
            tipo = "correcta"
        else:
            tipo = TIPOS[ejercicio][int(r.integers(len(TIPOS[ejercicio])))]
        series.append(generar_serie(ejercicio, tipo, semilla * 100000 + k))
    return series
