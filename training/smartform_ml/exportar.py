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
