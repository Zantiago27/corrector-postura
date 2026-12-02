// test/analizador_rep_test.dart
//
// Fase M.6.4: consejos de la IA.
//   - El analizador solo da consejo si la probabilidad >= 0.8.
//   - El consejo se elige por el grupo de rasgos que más se desvía.
//   - El coach: la rep sigue siendo correcta; el consejo se dice la 1.ª vez
//     y luego cada 3 (no repite lo mismo en cada rep).

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:corrector_postura/core/coach_entrenamiento.dart';
import 'package:corrector_postura/core/motor_ejercicio.dart';
import 'package:corrector_postura/ml/analizador_rep.dart';
import 'package:corrector_postura/ml/modelo_rep.dart';
import 'package:corrector_postura/ml/rasgos_rep.dart';

/// Modelo de juguete: normalización neutra y una sola neurona cuyo sesgo
/// fija la probabilidad (sesgo 5 → 0.993; sesgo -5 → 0.007).
ModeloRep modeloFijo(String ejercicio, double sesgo) => ModeloRep.desdeJson({
      'ejercicio': ejercicio,
      'media': List.filled(40, 0.0),
      'escala': List.filled(40, 1.0),
      'capas': [
        {
          'pesos': List.generate(40, (_) => [0.0]),
          'sesgos': [sesgo],
          'activacion': 'sigmoid',
        }
      ],
    });

/// Sentadilla sintética de costado (lado derecho), 1.5 s a 30 fps.
List<FrameRep> sentadilla() => [
      for (var k = 0; k < 46; k++)
        () {
          final fase = math.sin(math.pi * (k / 30) / 1.5);
          final cx = 300 + 60 * fase, cy = 500 + 150 * fase;
          return FrameRep(k / 30, {
            12: (x: cx - 40 - 80 * fase, y: cy - 260 + 40 * fase),
            24: (x: cx, y: cy),
            26: (x: 380.0, y: 650.0),
            28: (x: 360.0, y: 800.0),
          });
        }()
    ];

List<double> zCon(Map<int, double> valores) {
  final z = List.filled(40, 0.0);
  valores.forEach((i, v) => z[i] = v);
  return z;
}

void main() {
  group('AnalizadorRep', () {
    test('probabilidad alta → consejo', () {
      final c = AnalizadorRep(modeloFijo('squat', 5)).analizar(sentadilla(), false);
      expect(c, isNotNull);
      expect(c!.probabilidad, greaterThan(0.8));
    });

    test('probabilidad baja → sin consejo', () {
      expect(AnalizadorRep(modeloFijo('squat', -5)).analizar(sentadilla(), false),
          isNull);
    });

    test('sin frames suficientes → sin consejo', () {
      expect(AnalizadorRep(modeloFijo('squat', 5)).analizar(const [], false),
          isNull);
    });

    test('elige el grupo que más se desvía', () {
      expect(AnalizadorRep.consejoPara('squat', zCon({16: 3}), 0.9).id,
          'ia_tronco');
      expect(AnalizadorRep.consejoPara('squat', zCon({39: 4}), 0.9).id,
          'ia_rebote');
      expect(AnalizadorRep.consejoPara('squat', zCon({35: -3}), 0.9).id,
          'ia_ritmo');
      expect(AnalizadorRep.consejoPara('squat', zCon({37: 2.5}), 0.9).id,
          'ia_coordinacion');
      expect(AnalizadorRep.consejoPara('curl', zCon({30: 3}), 0.9).id,
          'ia_codo');
    });

    test('nada destaca → consejo genérico', () {
      expect(AnalizadorRep.consejoPara('curl', zCon({16: 1.0}), 0.9).id,
          'ia_tecnica');
    });
  });

  group('Coach con consejo de IA', () {
    const consejo = ConsejoIA(
        id: 'ia_tronco',
        corto: 'Tronco quieto',
        largo: 'Mantén la espalda recta.',
        probabilidad: 0.9);
    final t0 = DateTime(2026, 12, 2, 10);

    EvaluacionFrame rep(int n, {bool correcta = true, ConsejoIA? c}) =>
        EvaluacionFrame(
          valorPrincipal: 170,
          repeticiones: n,
          fase: FaseMovimiento.reposo,
          erroresActivos: const [],
          repCompletada: RepeticionCompletada(
            numero: n,
            esCorrecta: correcta,
            errores: const [],
            consejoIA: c,
          ),
        );

    test('la rep cuenta como correcta y se dice el consejo la 1.ª vez', () {
      final coach = CoachEntrenamiento(esIsometrico: false);
      final a = coach.procesar(rep(1, c: consejo), t0);
      expect(coach.veredictos, [true]);
      expect(a?.texto, '1. Tronco quieto');
      expect(coach.mensaje(t0).titulo, 'Tronco quieto');
    });

    test('la 2.ª vez solo el número; la 3.ª vuelve a recordarlo', () {
      final coach = CoachEntrenamiento(esIsometrico: false);
      coach.procesar(rep(1, c: consejo), t0);
      final a2 = coach.procesar(rep(2, c: consejo), t0.add(const Duration(seconds: 5)));
      final a3 = coach.procesar(rep(3, c: consejo), t0.add(const Duration(seconds: 10)));
      expect(a2?.texto, '2');
      expect(a3?.texto, '3. Tronco quieto');
    });

    test('tras una rep a corregir gana el "¡Corregido!"', () {
      final coach = CoachEntrenamiento(esIsometrico: false);
      coach.procesar(rep(1, correcta: false), t0);
      final a = coach.procesar(rep(2, c: consejo), t0.add(const Duration(seconds: 5)));
      expect(a?.texto, startsWith('¡Eso es!'));
    });
  });
}