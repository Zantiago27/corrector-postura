// lib/ml/rasgos_rep.dart
//
// Fase M.6: los 40 rasgos de una repetición, IDÉNTICOS a los de
// Training/smartform_ml/rasgos.py (y geometria.py). El modelo se entrenó con
// esos números: si aquí se calculan distinto, el modelo falla sin avisar.
// Por eso hay un test de paridad (test/modelo_rep_test.dart) con reps reales
// exportadas desde Colab.
//
// ⚠ Si cambias algo aquí, cambia también rasgos.py y vuelve a entrenar.
//
// Dart puro (sin ML Kit): trabaja con puntos (x, y) en píxeles indexados con
// la numeración BlazePose, que es la misma de ML Kit (PoseLandmarkType.index).

import 'dart:math' as math;

/// Punto en píxeles de la imagen (x hacia la derecha, y hacia ABAJO).
typedef Punto = ({double x, double y});

/// Un frame de la repetición: instante (segundos) y puntos por índice.
class FrameRep {
  final double t;
  final Map<int, Punto> puntos;
  const FrameRep(this.t, this.puntos);
}

/// Pasos a los que se re-muestrea cada rep (rasgos.N_PASOS).
const int nPasos = 32;

/// Segundos antes del inicio detectado que también entran en la rep
/// (rasgos.MARGEN_PREVIO): la app confirma el inicio un poco tarde.
const double margenPrevio = 0.3;

/// Ejercicios que tienen modelo entrenado.
const Set<String> ejerciciosConModelo = {'squat', 'curl'};

/// Índices BlazePose que usan los rasgos (para guardar solo esos por frame).
const List<int> indicesRasgos = [0, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28];

const int _nariz = 0;

/// (izquierdo, derecho) en numeración BlazePose (pose.INDICES).
const Map<String, (int, int)> _indices = {
  'hombro': (11, 12),
  'codo': (13, 14),
  'muneca': (15, 16),
  'cadera': (23, 24),
  'rodilla': (25, 26),
  'tobillo': (27, 28),
};

int _indice(String nombre, bool izquierdo) {
  final par = _indices[nombre]!;
  return izquierdo ? par.$1 : par.$2;
}

// ---------------------------------------------------------------------------
// Geometría (= geometria.py, misma fórmula para no diferir ni un decimal)
// ---------------------------------------------------------------------------

/// Ángulo ABC en grados (vértice en b). null si un segmento es nulo.
double? anguloPx(Punto a, Punto b, Punto c) {
  final v1x = a.x - b.x, v1y = a.y - b.y;
  final v2x = c.x - b.x, v2y = c.y - b.y;
  final n1 = math.sqrt(v1x * v1x + v1y * v1y);
  final n2 = math.sqrt(v2x * v2x + v2y * v2y);
  if (n1 < 1e-6 || n2 < 1e-6) return null;
  final cos = (v1x * v2x + v1y * v2y) / (n1 * n2);
  return math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
}

/// Ángulo (grados) del segmento abajo→arriba respecto a la VERTICAL.
double? inclinacionPx(Punto arriba, Punto abajo) {
  final dx = arriba.x - abajo.x;
  final dy = abajo.y - arriba.y; // > 0: "arriba" está más alto
  if (dx.abs() < 1e-9 && dy.abs() < 1e-9) return null;
  return math.atan2(dx.abs(), dy) * 180 / math.pi;
}

double distanciaPx(Punto a, Punto b) {
  final dx = a.x - b.x, dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}

// ---------------------------------------------------------------------------
// Canales por frame (= rasgos._canales_frame)
// ---------------------------------------------------------------------------

/// Los 5 canales de un frame, o null si falta algún punto.
///   squat: rodilla, cadera, torso, altura_cadera, altura_hombro
///   curl:  codo, hombro, torso, altura_muneca, avance_codo
List<double>? canalesFrame(
    String ejercicio, Map<int, Punto> pose, bool izquierdo) {
  Punto? g(String n) => pose[_indice(n, izquierdo)];
  final hom = g('hombro'), cad = g('cadera');
  if (hom == null || cad == null) return null;
  final esc = math.max(distanciaPx(hom, cad), 1e-6); // largo del torso
  final tor = inclinacionPx(hom, cad);

  final List<double?> v;
  if (ejercicio == 'squat') {
    final rod = g('rodilla'), tob = g('tobillo');
    if (rod == null || tob == null) return null;
    v = [
      anguloPx(cad, rod, tob),
      anguloPx(hom, cad, rod),
      tor,
      (tob.y - cad.y) / esc,
      (tob.y - hom.y) / esc,
    ];
  } else if (ejercicio == 'curl') {
    final codo = g('codo'), mun = g('muneca');
    if (codo == null || mun == null) return null;
    final nar = pose[_nariz];
    // Hacia dónde mira la persona: así "codo adelante" es positivo en
    // ambos perfiles.
    final adelante = (nar == null || nar.x >= hom.x) ? 1.0 : -1.0;
    v = [
      anguloPx(hom, codo, mun),
      anguloPx(codo, hom, cad),
      tor,
      (cad.y - mun.y) / esc,
      adelante * (codo.x - hom.x) / esc,
    ];
  } else {
    return null;
  }
  if (v.contains(null)) return null;
  return [for (final x in v) x!];
}

// ---------------------------------------------------------------------------
// Serie re-muestreada (= rasgos.serie_rep)
// ---------------------------------------------------------------------------

class SerieRep {
  /// [paso][canal], con [nPasos] pasos.
  final List<List<double>> valores;

  /// Segundos entre el primer y el último frame usados.
  final double duracion;

  const SerieRep(this.valores, this.duracion);

  List<double> canal(int c) => [for (final fila in valores) fila[c]];
}

/// Interpolación lineal como numpy.interp (fuera del rango, el extremo).
double _interp(double x, List<double> xp, List<double> fp) {
  if (x <= xp.first) return fp.first;
  if (x >= xp.last) return fp.last;
  var j = 0;
  while (j < xp.length - 2 && xp[j + 1] <= x) {
    j++;
  }
  final pendiente = (fp[j + 1] - fp[j]) / (xp[j + 1] - xp[j]);
  return pendiente * (x - xp[j]) + fp[j];
}

/// La rep re-muestreada a [nPasos] pasos, o null si tiene menos de 5 frames
/// válidos.
SerieRep? serieRep(String ejercicio, List<FrameRep> frames, bool izquierdo) {
  final filas = <List<double>>[];
  final tiempos = <double>[];
  for (final f in frames) {
    final v = canalesFrame(ejercicio, f.puntos, izquierdo);
    if (v == null) continue;
    filas.add(v);
    tiempos.add(f.t);
  }
  if (filas.length < 5) return null;

  final t0 = tiempos.first;
  final duracion = tiempos.last - t0;
  final u = [for (final t in tiempos) (t - t0) / math.max(duracion, 1e-6)];
  final nCanales = filas.first.length;
  final columnas = [
    for (var c = 0; c < nCanales; c++) [for (final fila in filas) fila[c]]
  ];
  final valores = [
    for (var k = 0; k < nPasos; k++)
      [
        for (var c = 0; c < nCanales; c++)
          _interp(k == nPasos - 1 ? 1.0 : k * (1.0 / (nPasos - 1)), u,
              columnas[c])
      ]
  ];
  return SerieRep(valores, duracion);
}

// ---------------------------------------------------------------------------
// Vector resumen de 40 rasgos (= rasgos.resumen)
// ---------------------------------------------------------------------------

int _argmin(List<double> x) {
  var i = 0;
  for (var k = 1; k < x.length; k++) {
    if (x[k] < x[i]) i = k;
  }
  return i;
}

int _argmax(List<double> x) {
  var i = 0;
  for (var k = 1; k < x.length; k++) {
    if (x[k] > x[i]) i = k;
  }
  return i;
}

double _min(Iterable<double> x) => x.reduce(math.min);
double _max(Iterable<double> x) => x.reduce(math.max);

/// Primer índice >= [desde] donde la curva llega a [nivel] (subiendo).
int _cruce(List<double> curva, double nivel, int desde) {
  for (var i = desde; i < curva.length; i++) {
    if (curva[i] >= nivel) return i;
  }
  return curva.length - 1;
}

/// Mínimos locales con al menos [prominencia] de profundidad (rebotes).
int _minimosLocales(List<double> x, double prominencia) {
  var n = 0;
  for (var i = 1; i < x.length - 1; i++) {
    if (x[i] < x[i - 1] && x[i] <= x[i + 1]) {
      final izq = _max(x.sublist(0, i));
      final der = _max(x.sublist(i + 1));
      if (math.min(izq, der) - x[i] >= prominencia) n++;
    }
  }
  return n;
}

/// Los 40 rasgos, en el mismo orden que nombres_resumen() de Python.
List<double> resumenRep(String ejercicio, SerieRep serie) {
  final f = <double>[];
  final dt = serie.duracion / (nPasos - 1);
  final nCanales = serie.valores.first.length;
  for (var c = 0; c < nCanales; c++) {
    final x = serie.canal(c);
    final media = x.reduce((a, b) => a + b) / x.length;
    var sumaCuad = 0.0;
    for (final v in x) {
      sumaCuad += (v - media) * (v - media);
    }
    var velMax = 0.0;
    for (var i = 0; i < x.length - 1; i++) {
      final vel = (x[i + 1] - x[i]).abs() / math.max(dt, 1e-6);
      if (vel > velMax) velMax = vel;
    }
    f.addAll([
      _min(x),
      _max(x),
      media,
      math.sqrt(sumaCuad / x.length), // desviación poblacional (numpy.std)
      _argmin(x) / (nPasos - 1),
      _argmax(x) / (nPasos - 1),
      velMax,
    ]);
  }

  final principal = serie.canal(0); // rodilla (sentadilla) o codo (curl)
  final iExt = _argmin(principal);
  f.add(serie.duracion);
  f.add((iExt + 1) / math.max(nPasos - iExt, 1));

  // Desfase en la vuelta: qué parte vuelve antes (sentadilla: cadera vs
  // hombro → "buenos días"; curl: codo vs torso).
  final (a, b) = ejercicio == 'squat' ? (3, 4) : (0, 2);
  int mitad(List<double> cur) {
    final tramo = cur.sublist(iExt);
    final lo = _min(tramo), hi = _max(tramo);
    return hi - lo > 1e-6 ? _cruce(cur, lo + 0.5 * (hi - lo), iExt) : iExt;
  }

  f.add((mitad(serie.canal(b)) - mitad(serie.canal(a))) / (nPasos - 1));
  final torso = serie.canal(2);
  f.add(_max(torso.sublist(iExt)) - torso[iExt]); // el torso se va al subir
  f.add(_minimosLocales(principal, 4.0).toDouble()); // rebotes
  return f;
}

/// Atajo: frames de una rep → 40 rasgos (null si no hay frames suficientes).
List<double>? rasgosRep(
    String ejercicio, List<FrameRep> frames, bool izquierdo) {
  final serie = serieRep(ejercicio, frames, izquierdo);
  return serie == null ? null : resumenRep(ejercicio, serie);
}