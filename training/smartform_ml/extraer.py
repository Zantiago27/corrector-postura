"""Extracción de puntos con MediaPipe TASKS (PoseLandmarker).

La API vieja (mp.solutions.pose) ya no existe en MediaPipe 0.10.31+; esta es
la API soportada. Corre en Colab (notebook M1). Guarda un .npz por video en
el formato de pose.py: puntos en PÍXELES + visibilidad + tiempo.
"""
from pathlib import Path

import numpy as np

from . import pose as P
from .pipeline import meta_desde_ruta

URL_MODELO = ("https://storage.googleapis.com/mediapipe-models/pose_landmarker/"
              "pose_landmarker_full/float16/latest/pose_landmarker_full.task")
EXTENSIONES = (".mp4", ".mov", ".avi", ".mkv", ".3gp", ".webm")


def extraer_video(ruta_video, ruta_modelo, cada_n=1):
    """Devuelve (puntos (T,33,3), t (T,), ancho, alto) o None."""
    import cv2
    import mediapipe as mp
    from mediapipe.tasks import python as mpp
    from mediapipe.tasks.python import vision

    opciones = vision.PoseLandmarkerOptions(
        base_options=mpp.BaseOptions(model_asset_path=str(ruta_modelo)),
        running_mode=vision.RunningMode.VIDEO,
        num_poses=1,
        min_pose_detection_confidence=0.5,
        min_pose_presence_confidence=0.5,
        min_tracking_confidence=0.5,
    )
    cap = cv2.VideoCapture(str(ruta_video))
    if not cap.isOpened():
        return None
    fps = cap.get(cv2.CAP_PROP_FPS) or 30.0
    frames, tiempos = [], []
    ancho = alto = None
    ultimo_ms, i = -1, 0
    with vision.PoseLandmarker.create_from_options(opciones) as detector:
        while True:
            ok, img = cap.read()
            if not ok:
                break
            i += 1
            if (i - 1) % cada_n:
                continue
            alto, ancho = img.shape[:2]
            ms = int(cap.get(cv2.CAP_PROP_POS_MSEC)) or int(1000 * (i - 1) / fps)
            if ms <= ultimo_ms:  # MediaPipe exige tiempos crecientes
                ms = ultimo_ms + 1
            ultimo_ms = ms
            rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
            res = detector.detect_for_video(
                mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb)), ms)
            fr = np.zeros((P.NUM_PUNTOS, 3), dtype=np.float32)  # visibilidad 0 = no se ve
            if res.pose_landmarks:
                for j, lm in enumerate(res.pose_landmarks[0][: P.NUM_PUNTOS]):
                    vis = lm.visibility if lm.visibility is not None else 1.0
                    fr[j] = (lm.x * ancho, lm.y * alto, vis)  # a PÍXELES
            frames.append(fr)
            tiempos.append(ms / 1000.0)
    cap.release()
    if not frames:
        return None
    return np.stack(frames), np.array(tiempos), float(ancho), float(alto)


def extraer_carpeta(raiz_videos, carpeta_salida, ruta_modelo, rehacer=False, cada_n=1):
    """Recorre <raiz>/<ejercicio>/<correcto|incorrecto>/* y guarda los .npz.

    Se salta los videos ya procesados (así puedes subir videos nuevos y
    volver a correr sin repetir todo). Devuelve un resumen por video.
    """
    raiz, salida = Path(raiz_videos), Path(carpeta_salida)
    resumen = []
    for ruta in sorted(p for p in raiz.rglob("*") if p.suffix.lower() in EXTENSIONES):
        meta = meta_desde_ruta(ruta)
        if meta is None:
            resumen.append((str(ruta.relative_to(raiz)), "carpeta no reconocida"))
            continue
        destino = salida / meta["ejercicio"] / meta["etiqueta"] / (ruta.stem + ".npz")
        if destino.exists() and not rehacer:
            resumen.append((meta["video"], "ya estaba"))
            continue
        r = extraer_video(ruta, ruta_modelo, cada_n=cada_n)
        if r is None:
            resumen.append((meta["video"], "no se pudo leer"))
            continue
        puntos, t, ancho, alto = r
        detectados = float((puntos[:, :, 2].max(axis=1) > 0).mean())
        P.guardar(destino, P.nueva_secuencia(puntos, t, ancho, alto, origen="real", **meta))
        resumen.append((meta["video"], f"{len(t)} frames, persona detectada en {detectados:.0%}"))
    return resumen
