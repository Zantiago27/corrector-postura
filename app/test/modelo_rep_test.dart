// test/modelo_rep_test.dart
//
// Fase M.6.3: la app debe calcular EXACTAMENTE lo mismo que Python.
//   - Geometría básica de rasgos_rep.dart.
//   - Paridad con reps reales exportadas desde Colab:
//       test/fixtures/casos_squat.json y casos_curl.json (M2 → modelos/)
//       assets/modelos/modelo_<ej>_pesos.json
//     Para cada rep: mismos 40 rasgos y misma probabilidad.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:corrector_postura/ml/modelo_rep.dart';
import 'package:corrector_postura/ml/rasgos_rep.dart';

Punto pt(double x, double y) => (x: x, y: y);

void main() {
  group('geometría (= geometria.py)', () {
    test('ángulo recto y llano', () {
      expect(anguloPx(pt(0, 0), pt(1, 0), pt(1, 1)), closeTo(90, 1e-9));
      expect(anguloPx(pt(0, 0), pt(1, 0), pt(2, 0)), closeTo(180, 1e-9));
    });

    test('segmento nulo → null', () {
      expect(anguloPx(pt(1, 1), pt(1, 1), pt(2, 2)), isNull);
      expect(inclinacionPx(pt(3, 3), pt(3, 3)), isNull);
    });

    test('inclinación: vertical 0°, horizontal 90°, 45°', () {
      expect(inclinacionPx(pt(0, 0), pt(0, 10)), closeTo(0, 1e-9));
      expect(inclinacionPx(pt(10, 10), pt(0, 10)), closeTo(90, 1e-9));
      expect(inclinacionPx(pt(-5, 5), pt(0, 10)), closeTo(45, 1e-9));
    });
  });

  group('rasgos', () {
    test('menos de 5 frames → sin rasgos', () {
      final frames = [
        for (var i = 0; i < 4; i++)
          FrameRep(i / 30, {
            12: pt(300, 240),
            24: pt(300, 500),
            26: pt(380, 650),
            28: pt(360, 800),
          })
      ];
      expect(rasgosRep('squat', frames, false), isNull);
    });

    test('una sentadilla sintética da 40 rasgos finitos', () {
      final frames = [
        for (var k = 0; k < 46; k++)
          () {
            final fase = math.sin(math.pi * (k / 30) / 1.5);
            final cad = pt(300 + 60 * fase, 500 + 150 * fase);
            return FrameRep(k / 30, {
              12: pt(cad.x - 40 - 80 * fase, cad.y - 260 + 40 * fase),
              24: cad,
              26: pt(380, 650),
              28: pt(360, 800),
            });
          }()
      ];
      final r = rasgosRep('squat', frames, false)!;
      expect(r, hasLength(40));
      expect(r.every((v) => v.isFinite), isTrue);
      expect(r[35], closeTo(1.5, 1e-9)); // duración
    });

    test('el lado izquierdo usa los índices izquierdos', () {
      final frames = [
        for (var k = 0; k < 10; k++)
          FrameRep(k / 30, {
            11: pt(300, 240),
            23: pt(300, 500),
            25: pt(380, 650 + k.toDouble()),
            27: pt(360, 800),
          })
      ];
      expect(rasgosRep('squat', frames, true), isNotNull);
      expect(rasgosRep('squat', frames, false), isNull); // no hay derechos
    });
  });

  for (final ejercicio in ['squat', 'curl']) {
    final archivoCasos = File('test/fixtures/casos_$ejercicio.json');
    final archivoPesos = File('assets/modelos/modelo_${ejercicio}_pesos.json');
    final faltan = !archivoCasos.existsSync() || !archivoPesos.existsSync();

    test('paridad con Python: $ejercicio', () {
      final modelo = ModeloRep.desdeJson(
          jsonDecode(archivoPesos.readAsStringSync()) as Map<String, dynamic>);
      final casos = (jsonDecode(archivoCasos.readAsStringSync())
          as Map<String, dynamic>)['casos'] as List;
      expect(casos, isNotEmpty);

      for (final (i, c) in casos.indexed) {
        final caso = c as Map<String, dynamic>;
        final nombre = 'caso $i (${caso['video']})';
        final frames = [
          for (final f in caso['frames'] as List)
            FrameRep((f['t'] as num).toDouble(), {
              for (final e in (f['p'] as Map).entries)
                int.parse(e.key as String): pt(
                  ((e.value as List)[0] as num).toDouble(),
                  ((e.value as List)[1] as num).toDouble(),
                )
            })
        ];
        final rasgos = rasgosRep(ejercicio, frames, caso['izquierdo'] as bool);
        expect(rasgos, isNotNull, reason: nombre);

        final esperados = [
          for (final v in caso['resumen'] as List) (v as num).toDouble()
        ];
        expect(rasgos!.length, esperados.length, reason: nombre);
        for (var k = 0; k < esperados.length; k++) {
          final tolerancia = 1e-4 * math.max(1.0, esperados[k].abs());
          expect((rasgos[k] - esperados[k]).abs() <= tolerancia, isTrue,
              reason: '$nombre · rasgo $k: dart=${rasgos[k]} '
                  'python=${esperados[k]}');
        }
        expect(modelo.probabilidad(rasgos),
            closeTo((caso['prob'] as num).toDouble(), 1e-4),
            reason: '$nombre · probabilidad');
      }
    }, skip: faltan ? 'Faltan los archivos exportados por el M2' : false);
  }
}