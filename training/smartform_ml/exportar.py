"""Modelo final para la app: MLP pequeña (Keras) → TensorFlow Lite.

La normalización de los rasgos va DENTRO del modelo (capa Normalization),
así la app solo calcula los mismos rasgos de rasgos.py y llama al modelo.
Junto al .tflite se guarda un .json con el orden de los rasgos y el umbral.
"""
import json
from pathlib import Path

import numpy as np

from .evaluar import UMBRAL_FUSION
from .rasgos import CANALES, N_PASOS, nombres_resumen


def entrenar_mlp(X, y, semilla=0, epocas=60):
    import tensorflow as tf
    tf.keras.utils.set_random_seed(semilla)
    norm = tf.keras.layers.Normalization()
    norm.adapt(X.astype("float32"))
    modelo = tf.keras.Sequential([
        tf.keras.Input(shape=(X.shape[1],)),
        norm,
        tf.keras.layers.Dense(32, activation="relu"),
        tf.keras.layers.Dropout(0.2),
        tf.keras.layers.Dense(16, activation="relu"),
        tf.keras.layers.Dense(1, activation="sigmoid"),
    ])
    modelo.compile(optimizer=tf.keras.optimizers.Adam(1e-3),
                   loss="binary_crossentropy", metrics=["accuracy"])
    # Pesos por clase: que "a corregir" y "correcta" pesen igual.
    n1 = max(int(y.sum()), 1)
    n0 = max(int(len(y) - y.sum()), 1)
    pesos = {0: len(y) / (2 * n0), 1: len(y) / (2 * n1)}
    modelo.fit(X.astype("float32"), y.astype("float32"), epochs=epocas, batch_size=32,
               class_weight=pesos, verbose=0, validation_split=0.1)
    return modelo


def exportar_tflite(modelo, carpeta, ejercicio, info_extra=None):
    import tensorflow as tf
    carpeta = Path(carpeta)
    carpeta.mkdir(parents=True, exist_ok=True)
    conv = tf.lite.TFLiteConverter.from_keras_model(modelo)
    ruta = carpeta / f"modelo_{ejercicio}.tflite"
    ruta.write_bytes(conv.convert())
    info = dict(ejercicio=ejercicio, rasgos=nombres_resumen(ejercicio),
                canales=CANALES[ejercicio], n_pasos=N_PASOS,
                umbral_fusion=UMBRAL_FUSION, salida="probabilidad de 'a corregir'")
    info.update(info_extra or {})
    (carpeta / f"modelo_{ejercicio}.json").write_text(json.dumps(info, indent=2, ensure_ascii=False))
    exportar_pesos_json(modelo, carpeta, ejercicio)  # M.6: para correrlo en Dart puro
    return ruta


def probar_tflite(ruta, X):
    """Corre el .tflite (como lo hará la app) y devuelve las probabilidades."""
    try:  # intérprete recomendado (LiteRT); si no está, el de TensorFlow
        from ai_edge_litert.interpreter import Interpreter
    except ImportError:
        import tensorflow as tf
        Interpreter = tf.lite.Interpreter
    interp = Interpreter(model_path=str(ruta))
    interp.allocate_tensors()
    ent, sal = interp.get_input_details()[0], interp.get_output_details()[0]
    salida = []
    for fila in X.astype("float32"):
        interp.set_tensor(ent["index"], fila[None, :])
        interp.invoke()
        salida.append(float(interp.get_tensor(sal["index"])[0, 0]))
    return np.array(salida)


# ----------------------------------------------------------------------------
# M.6 — Pesos en JSON para ejecutar la MLP en Dart puro (sin TFLite)
# ----------------------------------------------------------------------------

def _normalizacion(capa, n):
    """(media, escala) tales que capa(x) == (x - media) / escala."""
    try:  # Keras 3 guarda la media y la varianza ya adaptadas
        media = np.asarray(capa.mean, dtype="float64").reshape(-1)
        var = np.asarray(capa.variance, dtype="float64").reshape(-1)
        escala = np.maximum(np.sqrt(var), 1e-7)  # igual que Keras (epsilon)
        if media.size == n:
            return media, escala
    except Exception:
        pass
    # Respaldo: se mide llamando a la capa con dos entradas conocidas.
    a = np.asarray(capa(np.zeros((1, n), "float32")), dtype="float64")[0]
    b = np.asarray(capa(np.full((1, n), 1000.0, "float32")), dtype="float64")[0]
    escala = 1000.0 / (b - a)
    return -a * escala, escala


def mlp_numpy(pesos, X):
    """La misma cuenta que hará la app en Dart (sirve para comprobar el JSON)."""
    h = (np.asarray(X, "float64") - pesos["media"]) / pesos["escala"]
    for capa in pesos["capas"]:
        h = h @ np.asarray(capa["pesos"]) + np.asarray(capa["sesgos"])
        h = np.maximum(h, 0) if capa["activacion"] == "relu" else 1 / (1 + np.exp(-h))
    return h[:, 0]


def exportar_pesos_json(modelo, carpeta, ejercicio, tolerancia=1e-4):
    """Guarda modelo_<ejercicio>_pesos.json y verifica que reproduce a Keras."""
    n = int(modelo.inputs[0].shape[-1])
    pesos = {"version": 1, "ejercicio": ejercicio, "n_rasgos": n, "capas": []}
    for capa in modelo.layers:
        tipo = type(capa).__name__
        if tipo == "Normalization":
            pesos["media"], pesos["escala"] = _normalizacion(capa, n)
        elif tipo == "Dense":
            W, b = capa.get_weights()
            act = capa.activation.__name__
            if act not in ("relu", "sigmoid"):
                raise ValueError(f"activación no soportada en Dart: {act}")
            pesos["capas"].append({"pesos": W.tolist(), "sesgos": b.tolist(), "activacion": act})
        elif tipo in ("Dropout", "InputLayer"):
            continue  # Dropout no actúa al predecir
        else:
            raise ValueError(f"capa no soportada en Dart: {tipo}")
    if "media" not in pesos:
        raise ValueError("el modelo no tiene capa Normalization")

    # Comprobación: numpy (= Dart) contra Keras con entradas realistas.
    rng = np.random.default_rng(0)
    X = (pesos["media"] + rng.standard_normal((300, n)) * pesos["escala"]).astype("float32")
    keras_p = np.asarray(modelo(X, training=False), dtype="float64")[:, 0]
    dif = float(np.abs(mlp_numpy(pesos, X) - keras_p).max())
    if dif > tolerancia:
        raise AssertionError(f"{ejercicio}: el JSON no reproduce el modelo (dif {dif:.1e})")

    salida = dict(pesos, media=pesos["media"].tolist(), escala=pesos["escala"].tolist())
    ruta = Path(carpeta) / f"modelo_{ejercicio}_pesos.json"
    ruta.write_text(json.dumps(salida))
    print(f"{ejercicio}: {ruta.name} ({ruta.stat().st_size // 1024} KB) · dif Keras vs numpy = {dif:.1e}")
    return ruta

# ----------------------------------------------------------------------------
# M.6.2 — Casos de prueba para verificar que la app calcula lo mismo
# ----------------------------------------------------------------------------

# Puntos que usan los rasgos (nariz, hombros, codos, muñecas, caderas,
# rodillas, tobillos). Numeración BlazePose = ML Kit.
PUNTOS_CASO = (0, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28)


def caso_desde_frames(ejercicio, poses, tiempos, izquierdo, pesos):
    """Rasgos y probabilidad esperados a partir de los frames de UNA rep,
    tal como los recibirá la app. None si la rep no da rasgos."""
    from types import SimpleNamespace
    from .rasgos import resumen, serie_rep

    rep = SimpleNamespace(t_inicio=float("-inf"), i_fin=len(poses) - 1, izquierdo=izquierdo)
    serie, dur = serie_rep(ejercicio, {"t": np.asarray(tiempos, float)}, poses, rep)
    if serie is None:
        return None
    f = resumen(ejercicio, serie, dur)
    return dict(
        izquierdo=bool(izquierdo),
        frames=[{"t": t, "p": {str(k): [x, y] for k, (x, y) in p.items()}}
                for t, p in zip(tiempos, poses)],
        resumen=[float(v) for v in f],
        prob=float(mlp_numpy(pesos, f[None, :])[0]),
    )


def exportar_casos_prueba(seqs, ejercicio, carpeta, max_por_clase=6, max_por_video=2):
    """Guarda casos_<ejercicio>.json: reps reales con sus frames (puntos ya
    suavizados), sus 40 rasgos y la probabilidad del modelo. La app los usa
    en un test para comprobar que calcula exactamente lo mismo que Python."""
    from .motor import RECETAS, segmentar
    from .rasgos import MARGEN_PREVIO

    carpeta = Path(carpeta)
    pesos = json.loads((carpeta / f"modelo_{ejercicio}_pesos.json").read_text())
    casos, cuenta = [], {"correcto": 0, "incorrecto": 0}
    for seq in seqs:
        etiqueta = seq.get("etiqueta")
        if seq.get("ejercicio") != ejercicio or cuenta.get(etiqueta, max_por_clase) >= max_por_clase:
            continue
        reps, suav = segmentar(seq, RECETAS[ejercicio])
        ts = seq["t"]
        for rep in reps[:max_por_video]:
            if cuenta[etiqueta] >= max_por_clase:
                break
            i0 = int(np.searchsorted(ts, rep.t_inicio - MARGEN_PREVIO))
            poses, tiempos = [], []
            for i in range(i0, rep.i_fin + 1):
                if suav[i] is None:  # pausa: la app tampoco recibe ese frame
                    continue
                poses.append({k: (round(float(suav[i][k][0]), 3), round(float(suav[i][k][1]), 3))
                              for k in PUNTOS_CASO if k in suav[i]})
                tiempos.append(round(float(ts[i]), 6))
            caso = caso_desde_frames(ejercicio, poses, tiempos, rep.izquierdo, pesos)
            if caso is None:
                continue
            caso.update(video=seq["video"], etiqueta=etiqueta)
            casos.append(caso)
            cuenta[etiqueta] += 1

    ruta = carpeta / f"casos_{ejercicio}.json"
    ruta.write_text(json.dumps({"ejercicio": ejercicio, "casos": casos}))
    print(f"{ejercicio}: {ruta.name} · {len(casos)} reps "
          f"({cuenta['correcto']} correctas, {cuenta['incorrecto']} a corregir)")
    return ruta