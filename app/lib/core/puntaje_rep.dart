// lib/core/puntaje_rep.dart
//
// Fase K.5 — Calidad de cada repetición y resumen de la serie.
//
// Puntaje 0..100 por rep: se parte de 100 y cada error resta según su
// gravedad (los de seguridad pesan más). Es Dart puro: se calcula en el
// teléfono con los errores que ya tiene cada rep (no hay que guardar nada
// nuevo en Supabase).

import 'motor_ejercicio.dart';

/// Cuánto resta cada error según su severidad.
const Map<Severidad, int> penalizacionPorSeveridad = {
  Severidad.alta: 40, // seguridad (ej. torso inclinado, cadera caída)
  Severidad.media: 25, // rango (ej. poca profundidad)
  Severidad.baja: 10, // ritmo / simetría
};

/// Puntaje de una rep: 100 si fue correcta; si no, 100 menos sus errores.
int puntajeRep(RepeticionCompletada rep) {
  var puntaje = 100;
  for (final regla in rep.reglasRotas) {
    puntaje -= penalizacionPorSeveridad[regla.severidad] ?? 0;
  }
  return puntaje.clamp(0, 100);
}

/// Resumen de calidad de una serie (para la pantalla de resumen).
class ResumenSerie {
  /// Puntaje de cada rep, en orden.
  final List<int> puntajes;

  /// Índice (desde 0) de la mejor y la peor rep. null si hay menos de 2
  /// reps o si todas tienen el mismo puntaje (no hay nada que comparar).
  final int? mejor;
  final int? peor;

  /// Media de los puntajes (0 si no hay reps).
  final double promedio;

  /// El error a trabajar en la próxima serie: el más frecuente y, si hay
  /// empate, el más grave. null si no hubo errores.
  final ReglaForma? consejoPrincipal;

  const ResumenSerie({
    required this.puntajes,
    required this.promedio,
    this.mejor,
    this.peor,
    this.consejoPrincipal,
  });

  factory ResumenSerie.de(List<RepeticionCompletada> reps) {
    final puntajes = [for (final r in reps) puntajeRep(r)];
    if (puntajes.isEmpty) {
      return const ResumenSerie(puntajes: [], promedio: 0);
    }
    final promedio = puntajes.reduce((a, b) => a + b) / puntajes.length;

    int? mejor, peor;
    if (puntajes.length >= 2) {
      var iMax = 0, iMin = 0;
      for (var i = 1; i < puntajes.length; i++) {
        if (puntajes[i] > puntajes[iMax]) iMax = i;
        if (puntajes[i] < puntajes[iMin]) iMin = i;
      }
      if (puntajes[iMax] != puntajes[iMin]) {
        mejor = iMax;
        peor = iMin;
      }
    }

    return ResumenSerie(
      puntajes: puntajes,
      promedio: promedio,
      mejor: mejor,
      peor: peor,
      consejoPrincipal: _errorPrincipal(reps),
    );
  }

  /// Más frecuente; a igual frecuencia, el más grave; luego el primero.
  static ReglaForma? _errorPrincipal(List<RepeticionCompletada> reps) {
    final veces = <String, int>{};
    final reglas = <String, ReglaForma>{}; // en orden de aparición
    for (final rep in reps) {
      for (final regla in rep.reglasRotas) {
        veces[regla.id] = (veces[regla.id] ?? 0) + 1;
        reglas.putIfAbsent(regla.id, () => regla);
      }
    }
    ReglaForma? elegida;
    for (final regla in reglas.values) {
      if (elegida == null) {
        elegida = regla;
        continue;
      }
      final v = veces[regla.id]!, ve = veces[elegida.id]!;
      final masGrave = regla.severidad.index < elegida.severidad.index;
      if (v > ve || (v == ve && masGrave)) elegida = regla;
    }
    return elegida;
  }
}