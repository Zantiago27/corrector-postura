"""Geometría 2D, igual que lib/core/geometria.dart (coordenadas de imagen,
y hacia ABAJO)."""
import math


def angulo(a, b, c):
    """Ángulo ABC en grados (vértice en b). None si hay un segmento nulo."""
    v1 = (a[0] - b[0], a[1] - b[1])
    v2 = (c[0] - b[0], c[1] - b[1])
    n1, n2 = math.hypot(*v1), math.hypot(*v2)
    if n1 < 1e-6 or n2 < 1e-6:
        return None
    cos = (v1[0] * v2[0] + v1[1] * v2[1]) / (n1 * n2)
    return math.degrees(math.acos(max(-1.0, min(1.0, cos))))


def inclinacion(arriba, abajo):
    """Ángulo (grados) del segmento abajo->arriba respecto a la VERTICAL."""
    dx, dy = arriba[0] - abajo[0], abajo[1] - arriba[1]  # dy > 0: arriba está más alto
    if abs(dx) < 1e-9 and abs(dy) < 1e-9:
        return None
    return math.degrees(math.atan2(abs(dx), dy))


def distancia(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])
