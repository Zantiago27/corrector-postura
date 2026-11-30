import 'dart:math';

import 'package:corrector_postura/core/controlador_entrenamiento.dart';
import 'package:corrector_postura/core/medidor_meta.dart';
import 'package:corrector_postura/ejercicios/plancha.dart';
import 'package:corrector_postura/ejercicios/sentadilla.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

// ---------------------------------------------------------------------------
// Fase K.3: medidor en vivo del recorrido.
// ---------------------------------------------------------------------------

Pose _sentadilla(double rodilla) {
  final t = rodilla * pi / 180, f = 10 * pi / 180;
  const kx = 300.0, ky = 400.0;
  final hx = kx + 100 * sin(t), hy = ky + 100 * cos(t);
  final sx = hx + 100 * sin(f), sy = hy - 100 * cos(f);
  PoseLandmark lm(PoseLandmarkType tipo, double x, double y) =>
      PoseLandmark(type: tipo, x: x, y: y, z: 0, likelihood: 0.99);
  return Pose(landmarks: {
    for (final p in [
      lm(PoseLandmarkType.rightShoulder, sx, sy),
      lm(PoseLandmarkType.rightHip, hx, hy),
      lm(PoseLandmarkType.rightKnee, kx, ky),
      lm(PoseLandmarkType.rightAnkle, kx, ky + 100),
    ])
      p.type: p,
  });
}

class _Sesion {
  DateTime reloj = DateTime(2026, 1, 1);
  late final c = ControladorEntrenamiento(recetaSentadilla, ahora: reloj);

  _Sesion() {
    frame(_sentadilla(175));
    expect(c.empezar(reloj), isTrue);
  }

  void frame(Pose p) {
    c.procesar(p, reloj);
    reloj = reloj.add(const Duration(milliseconds: 50));
  }

  /// Una sentadilla que baja hasta [hasta] grados.
  void sentadilla(double hasta) {
    for (var a = 175.0; a > hasta; a -= 5) {
      frame(_sentadilla(a));
    }
    for (var i = 0; i < 4; i++) {
      frame(_sentadilla(hasta));
    }
    for (var a = hasta; a < 175; a += 5) {
      frame(_sentadilla(a));
    }
    for (var i = 0; i < 6; i++) {
      frame(_sentadilla(175));
    }
  }
}

void main() {
  group('MetaMedidor', () {
    const sentadilla = MetaMedidor(etiqueta: 'P', inicio: 175, meta: 100);
    const brazos = MetaMedidor(etiqueta: 'B', inicio: 20, meta: 150);

    test('0 al inicio, 1 en la meta (valor que BAJA)', () {
      expect(sentadilla.progreso(175), 0);
      expect(sentadilla.progreso(100), 1);
      expect(sentadilla.progreso(137.5), closeTo(0.5, 1e-9));
    });

    test('también funciona si el valor SUBE (jumping jacks)', () {
      expect(brazos.progreso(20), 0);
      expect(brazos.progreso(150), 1);
      expect(brazos.progreso(85), closeTo(0.5, 1e-9));
    });

    test('se limita entre 0 y 1.15', () {
      expect(sentadilla.progreso(190), 0);
      expect(sentadilla.progreso(40), MetaMedidor.maxProgreso);
    });

    test('la meta de la sentadilla coincide con su regla de profundidad', () {
      expect(recetaSentadilla.meta!.meta, 100);
    });
  });

  group('En el controlador', () {
    test('antes de entrenar y en plancha no hay medidor', () {
      expect(ControladorEntrenamiento(recetaSentadilla).medidor, isNull);
      expect(recetaPlancha.meta, isNull);
    });

    test('sentadilla corta: marca ~87 % y meta NO alcanzada', () {
      final s = _Sesion()..sentadilla(110);
      final m = s.c.medidor!;
      expect(m.mejorRep, closeTo(0.87, 0.04));
      expect(m.metaAlcanzada, isFalse);
      expect(m.actual, closeTo(0, 0.05)); // ya de pie
    });

    test('sentadilla profunda: meta alcanzada', () {
      final s = _Sesion()..sentadilla(90);
      expect(s.c.medidor!.metaAlcanzada, isTrue);
    });

    test('cada rep empieza su propia marca', () {
      final s = _Sesion()
        ..sentadilla(90) // profunda
        ..sentadilla(110); // corta
      expect(s.c.medidor!.mejorRep, closeTo(0.87, 0.04));
      expect(s.c.medidor!.metaAlcanzada, isFalse);
    });
  });
}