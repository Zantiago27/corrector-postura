"""Evaluación honesta: SOLO con reps reales de videos que el modelo no vio.

Validación "dejando un grupo fuera" (persona si el archivo empieza con
pNN_, si no, el video). En cada vuelta se entrena con:
    reales de los otros grupos (+ sus versiones aumentadas) + sintéticos
y se prueba con las reps reales del grupo apartado.

Se comparan tres sistemas (clase positiva = "a corregir"):
    reglas        -> el veredicto de la app actual
    modelo        -> Random Forest con los rasgos de la rep
    reglas+modelo -> a corregir si las reglas lo dicen O el modelo está
                     muy seguro (prob >= UMBRAL_FUSION), como en el plan M
"""
import numpy as np
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import (accuracy_score, confusion_matrix, f1_score,
                             precision_score, recall_score)

UMBRAL_FUSION = 0.8


def nuevo_modelo(semilla=0):
    return RandomForestClassifier(n_estimators=300, min_samples_leaf=2,
                                  class_weight="balanced", random_state=semilla, n_jobs=-1)


def _matriz(filas):
    X = np.stack([f["resumen"] for f in filas])
    y = np.array([f["y"] for f in filas])
    return X, y


def metricas(y, pred):
    return dict(
        exactitud=accuracy_score(y, pred),
        precision=precision_score(y, pred, zero_division=0),
        recall=recall_score(y, pred, zero_division=0),
        f1=f1_score(y, pred, zero_division=0),
        matriz=confusion_matrix(y, pred, labels=[0, 1]).tolist(),
    )


def validar(reales, aumentados, sinteticos, usar_reales=True, usar_sinteticos=True, semilla=0):
    """Devuelve (tabla de métricas por sistema, predicciones por rep)."""
    grupos = sorted({f["grupo"] for f in reales})
    filas_pred = []
    for g in grupos:
        prueba = [f for f in reales if f["grupo"] == g]
        train = []
        if usar_reales:
            train += [f for f in reales if f["grupo"] != g]
            train += [f for f in aumentados if f["grupo"] != g]
        if usar_sinteticos:
            train += sinteticos
        if len({f["y"] for f in train}) < 2:
            continue  # no hay con qué aprender las dos clases
        Xtr, ytr = _matriz(train)
        modelo = nuevo_modelo(semilla).fit(Xtr, ytr)
        Xte, _ = _matriz(prueba)
        prob = modelo.predict_proba(Xte)[:, 1]
        for f, pr in zip(prueba, prob):
            filas_pred.append(dict(grupo=g, video=f["video"], n_rep=f["n_rep"], tipo=f["tipo"],
                                   y=f["y"], reglas=f["reglas"], prob=float(pr),
                                   modelo=int(pr >= 0.5),
                                   fusion=int(f["reglas"] or pr >= UMBRAL_FUSION)))
    if not filas_pred:
        return {}, []
    y = np.array([p["y"] for p in filas_pred])
    tabla = {s: metricas(y, np.array([p[s] for p in filas_pred]))
             for s in ("reglas", "modelo", "fusion")}
    tabla["n_reps"] = len(filas_pred)
    return tabla, filas_pred


def importancia(modelo, nombres, top=12):
    orden = np.argsort(modelo.feature_importances_)[::-1][:top]
    return [(nombres[i], float(modelo.feature_importances_[i])) for i in orden]
