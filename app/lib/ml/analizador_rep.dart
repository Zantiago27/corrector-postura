// lib/ml/analizador_rep.dart
//
// Fase M.6.4: decide si una rep que las REGLAS dieron por correcta merece
// un consejo de la IA, y cuál.
//
// Diseño (acordado tras la evaluación por persona del M2):
//   - El modelo NUNCA convierte una rep en incorrecta. Si la probabilidad de
//     "a corregir" es >= [umbral], la rep sigue contando como correcta y solo
//     se acompaña de un consejo ("Reps a pulir"). Así una falsa alarma del
//     modelo (~10 %) no castiga al usuario ni ensucia su historial.
//   - El modelo es binario (bien / a pulir): no dice QUÉ falló. El consejo se
//     elige por el grupo de rasgos que más se aleja de lo habitual
//     (z-score con la normalización del propio modelo). Es una heurística
//     explicable, no una salida del modelo.

import 'dart:math' as math;

import 'modelo_rep.dart';
import 'rasgos_rep.dart';

/// Consejo de la IA para una rep que contó como correcta.
class ConsejoIA {
  final String id; // ia_tronco, ia_ritmo, ...
  final String corto; // 2-3 palabras: se dice en voz
  final String largo; // para el resumen
  final double probabilidad;

  const ConsejoIA({
    required this.id,
    required this.corto,
    required this.largo,
    required this.probabilidad,
  });
}

class AnalizadorRep {
  /// = `umbral_fusion` del M2 (`modelo_<ej>.json`).
  static const double umbral = 0.8;

  /// Por debajo de esta desviación ningún grupo destaca: consejo genérico.
  static const double _zMinimo = 1.5;

  /// Tope de |z| (un rasgo casi constante en el entrenamiento tiene escala
  /// diminuta y daría z enormes).
  static const double _zMaximo = 10;

  final ModeloRep modelo;
  AnalizadorRep(this.modelo);

  String get ejercicio => modelo.ejercicio;

  /// Consejo para la rep, o null si el modelo la ve bien (o no hay datos).
  ConsejoIA? analizar(List<FrameRep> frames, bool ladoIzquierdo) {
    final rasgos = rasgosRep(ejercicio, frames, ladoIzquierdo);
    if (rasgos == null) return null;
    final p = modelo.probabilidad(rasgos);
    if (p < umbral) return null;
    return consejoPara(ejercicio, modelo.normalizar(rasgos), p);
  }

  // --- Elección del consejo -------------------------------------------------

  /// Índices de un canal en el vector de 40 (7 estadísticas por canal).
  static List<int> _canal(int c) => [for (var k = 0; k < 7; k++) c * 7 + k];

  static const _textos = {
    'ia_tronco': (
      'Tronco quieto',
      'Mantén la espalda recta y quieta durante toda la repetición.'
    ),
    'ia_ritmo': (
      'Más controlado',
      'Baja y sube a un ritmo constante, sin acelerar ni dejarte caer.'
    ),
    'ia_rebote': (
      'Sin rebotar',
      'Haz una sola bajada suave y sube sin rebotar abajo.'
    ),
    'ia_coordinacion': (
      'Sube en bloque',
      'Al subir, que la cadera y el pecho suban a la vez: no levantes '
          'primero la cadera.'
    ),
    'ia_codo': (
      'Codo quieto',
      'Mantén el codo fijo junto al costado; que solo se mueva el antebrazo.'
    ),
    'ia_tecnica': (
      'Más limpia',
      'Esa repetición no fue del todo limpia: hazla más lenta y controlada.'
    ),
  };

  /// Grupos de rasgos → consejo. Índices según nombres_resumen() de Python:
  /// canal c ocupa c*7..c*7+6; 35 duración, 36 ratio ida/vuelta,
  /// 37 desfase de subida, 38 extra de torso al volver, 39 n.º de mínimos.
  static Map<String, List<int>> _grupos(String ejercicio) => {
        'ia_tronco': [..._canal(2), 38],
        'ia_ritmo': [35, 36, 6, 13, 20, 27, 34],
        'ia_rebote': [39],
        if (ejercicio == 'squat') 'ia_coordinacion': [37],
        if (ejercicio == 'curl') 'ia_codo': [..._canal(1), ..._canal(4), 37],
      };

  /// Elige el consejo a partir de los rasgos normalizados [z].
  static ConsejoIA consejoPara(String ejercicio, List<double> z, double p) {
    var mejor = 'ia_tecnica';
    var mejorZ = _zMinimo;
    _grupos(ejercicio).forEach((id, indices) {
      for (final i in indices) {
        final v = math.min(z[i].abs(), _zMaximo);
        if (v > mejorZ) {
          mejorZ = v;
          mejor = id;
        }
      }
    });
    final (corto, largo) = _textos[mejor]!;
    return ConsejoIA(id: mejor, corto: corto, largo: largo, probabilidad: p);
  }
}