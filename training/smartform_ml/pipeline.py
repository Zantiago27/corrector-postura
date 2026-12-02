"""Une las piezas: secuencias (.npz) → reps → rasgos con su grupo."""
import re
import unicodedata
from pathlib import Path

from . import pose as P
from .motor import RECETAS, segmentar
from .rasgos import rasgos_de_secuencia

# Nombres de carpeta aceptados → id del ejercicio en la app.
ALIAS_EJERCICIO = {
    "sentadilla": "squat", "sentadillas": "squat", "squat": "squat",
    "curl": "curl", "curl biceps": "curl", "curl de biceps": "curl",
}
ALIAS_ETIQUETA = {"correcto": "correcto", "correcta": "correcto",
                  "incorrecto": "incorrecto", "incorrecta": "incorrecto"}


def normalizar_nombre(s: str) -> str:
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    return re.sub(r"\s+", " ", s.strip().lower())


def meta_desde_ruta(ruta_video: Path) -> dict:
    """<raiz>/<ejercicio>/<correcto|incorrecto>/<archivo>.

    Opcional en el nombre del archivo:
      - persona: empieza con pNN_ (ej. p02_...) → la validación aparta por persona.
      - tipo de error: la primera palabra en 'incorrecto' (ej. rebote_1.mp4).
    """
    ejercicio = ALIAS_EJERCICIO.get(normalizar_nombre(ruta_video.parent.parent.name))
    etiqueta = ALIAS_ETIQUETA.get(normalizar_nombre(ruta_video.parent.name))
    if ejercicio is None or etiqueta is None:
        return None
    base = normalizar_nombre(ruta_video.stem).replace(" ", "_")
    m = re.match(r"(p\d+)_?(.*)", base)
    persona, resto = (m.group(1), m.group(2)) if m else ("", base)
    tipo = "correcta" if etiqueta == "correcto" else (re.split(r"[_\-\d]", resto)[0] or "sin_tipo")
    return dict(ejercicio=ejercicio, etiqueta=etiqueta, tipo=tipo,
                video=f"{ejercicio}/{etiqueta}/{ruta_video.name}", persona=persona)


def grupo_de(seq: dict) -> str:
    """Unidad que la validación aparta: la persona si se conoce; si no, el video."""
    return seq["persona"] if re.fullmatch(r"p\d+", seq.get("persona", "")) else seq["video"]


def rasgos(seqs, ejercicio):
    filas = []
    for seq in seqs:
        if seq["ejercicio"] != ejercicio:
            continue
        reps, suav = segmentar(seq, RECETAS[ejercicio])
        for f in rasgos_de_secuencia(ejercicio, seq, reps, suav):
            f["grupo"] = grupo_de(seq)
            filas.append(f)
    return filas


def cargar_carpeta(carpeta) -> list:
    return [P.cargar(r) for r in sorted(Path(carpeta).rglob("*.npz"))]
