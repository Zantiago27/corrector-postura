"""Filtro One Euro, igual que lib/core/suavizador_pose.dart (Fase I.4)."""
import math


def alfa(corte_hz, dt):
    tau = 1.0 / (2 * math.pi * corte_hz)
    return 1.0 / (1.0 + tau / dt)


class OneEuro:
    def __init__(self, min_corte=1.0, beta=6.0, corte_derivada=1.0, reiniciar_tras=0.4):
        self.min_corte, self.beta, self.corte_d = min_corte, beta, corte_derivada
        self.reiniciar_tras = reiniciar_tras
        self.reiniciar()

    def reiniciar(self):
        self._prev, self._vel, self._t = {}, {}, None

    def __call__(self, pose: dict, t: float) -> dict:
        """pose: {indice: (x, y)} en píxeles. Devuelve otra pose suavizada."""
        if self._t is not None and t - self._t > self.reiniciar_tras:
            self._prev.clear()
            self._vel.clear()
        dt = None if self._t is None else max(t - self._t, 1e-3)
        self._t = t
        xs = [p[0] for p in pose.values()]
        ys = [p[1] for p in pose.values()]
        escala = max(max(xs) - min(xs), max(ys) - min(ys), 1.0) if pose else 1.0
        out = {}
        for k, (x, y) in pose.items():
            prev = self._prev.get(k)
            if prev is None or dt is None:
                out[k] = (x, y)
                self._vel[k] = (0.0, 0.0)
                continue
            vx0, vy0 = self._vel.get(k, (0.0, 0.0))
            ad = alfa(self.corte_d, dt)
            vx = vx0 + ad * ((x - prev[0]) / dt - vx0)
            vy = vy0 + ad * ((y - prev[1]) / dt - vy0)
            self._vel[k] = (vx, vy)
            a = alfa(self.min_corte + self.beta * math.hypot(vx, vy) / escala, dt)
            out[k] = (prev[0] + a * (x - prev[0]), prev[1] + a * (y - prev[1]))
        self._prev = dict(out)
        return out
