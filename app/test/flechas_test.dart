import 'dart:math';

import 'package:corrector_postura/core/controlador_entrenamiento.dart';
import 'package:corrector_postura/core/geometria.dart';
import 'package:corrector_postura/ejercicios/jumping_jacks.dart';
import 'package:corrector_postura/ejercicios/plancha.dart';
import 'package:corrector_postura/ejercicios/receta_ejercicio.dart';
import 'package:corrector_postura/ejercicios/sentadilla.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

// ---------------------------------------------------------------------------
// Fase K.2: flechas de corrección (qué articulación y hacia dónde).
// ---------------------------------------------------------------------------

PoseLandmark _lm(PoseLandmarkType t, double x, double y, bool izq) =>
    PoseLandmark(
        type: izq ? espejo(t) : t, x: x, y: y, z: 0, likelihood: 0.99);

/// Sentadilla de perfil: rodilla en [rodilla]°, torso [torso]° de la vertical.
Pose _sentadilla(double rodilla, {double torso = 10, bool izq = false}) {
  final t = rodilla * pi / 180, f = torso * pi / 180;
  const kx = 300.0, ky = 400.0;
  final hx = kx + 100 * sin(t), hy = ky + 100 * cos(t);
  final sx = hx + 100 * sin(f), sy = hy - 100 * cos(f);
  return Pose(landmarks: {
    for (final p in [
      _lm(PoseLandmarkType.rightShoulder, sx, sy, izq),
      _lm(PoseLandmarkType.rightHip, hx, hy, izq),
      _lm(PoseLandmarkType.rightKnee, kx, ky, izq),
      _lm(PoseLandmarkType.rightAnkle, kx, ky + 100, izq),
    ])
      p.type: p,
  });
}

Pose _plancha({double hundimiento = 0}) => Pose(landmarks: {
      for (final p in [
        _lm(PoseLandmarkType.rightShoulder, 100, 300, false),
        _lm(PoseLandmarkType.rightHip, 250, 300 + hundimiento, false),
        _lm(PoseLandmarkType.rightKnee, 330, 300, false),
        _lm(PoseLandmarkType.rightAnkle, 400, 300, false),
      ])
        p.type: p,
    });

/// Sesión ya entrenando (botón "Empezar"), con reloj a 20 FPS.
class _Sesion {
  final ControladorEntrenamiento c;
  DateTime reloj = DateTime(2026, 1, 1);
  _Sesion(RecetaEjercicio receta, Pose inicial)
      : c = ControladorEntrenamiento(receta, ahora: DateTime(2026, 1, 1)) {
    frame(inicial);
    expect(c.empezar(reloj), isTrue);
  }
  void frame(Pose p) {
    c.procesar(p, reloj);
    reloj = reloj.add(const Duration(milliseconds: 50));
  }

  Map<PoseLandmarkType, DireccionCorreccion> get flechas => c.flechas(reloj);
}

void main() {
  test('torso inclinado al bajar: flecha ↑ en el hombro', () {
    final s = _Sesion(recetaSentadilla, _sentadilla(175));
    for (var a = 175.0; a >= 110; a -= 5) {
      s.frame(_sentadilla(a, torso: 65));
    }
    expect(s.flechas, {PoseLandmarkType.rightShoulder: DireccionCorreccion.arriba});
  });

  test('si se ve el lado izquierdo, la flecha va en el hombro izquierdo', () {
    final s = _Sesion(recetaSentadilla, _sentadilla(175, izq: true));
    for (var a = 175.0; a >= 110; a -= 5) {
      s.frame(_sentadilla(a, torso: 65, izq: true));
    }
    expect(s.flechas, {PoseLandmarkType.leftShoulder: DireccionCorreccion.arriba});
  });

  test('sentadilla corta: al terminar, flecha ↓ en la cadera ("Baja más")',
      () {
    final s = _Sesion(recetaSentadilla, _sentadilla(175));
    for (var a = 175.0; a > 110; a -= 5) {
      s.frame(_sentadilla(a));
    }
    for (var i = 0; i < 4; i++) {
      s.frame(_sentadilla(110));
    }
    for (var a = 110.0; a < 175; a += 5) {
      s.frame(_sentadilla(a));
    }
    for (var i = 0; i < 6; i++) {
      s.frame(_sentadilla(175));
    }
    expect(s.c.repsIncorrectas, 1);
    expect(s.flechas, {PoseLandmarkType.rightHip: DireccionCorreccion.abajo});
  });

  test('buena forma: sin flechas', () {
    final s = _Sesion(recetaSentadilla, _sentadilla(175));
    for (var a = 175.0; a >= 110; a -= 5) {
      s.frame(_sentadilla(a));
    }
    expect(s.flechas, isEmpty);
  });

  test('plancha con la cadera caída: flecha ↑ en la cadera', () {
    final s = _Sesion(recetaPlancha, _plancha());
    for (var i = 0; i < 10; i++) {
      s.frame(_plancha(hundimiento: 30));
    }
    expect(s.flechas, {PoseLandmarkType.rightHip: DireccionCorreccion.arriba});
  });

  test('flecha por defecto en la 1ª articulación; JJ en las dos muñecas', () {
    final torso = recetaSentadilla.reglasForma
        .firstWhere((r) => r.id == 'torso_inclinado');
    expect(torso.puntosFlecha, [PoseLandmarkType.rightShoulder]);
    final brazos = recetaJumpingJacks.reglasForma
        .firstWhere((r) => r.id == 'brazos_incompletos');
    expect(brazos.direccion, DireccionCorreccion.arriba);
    expect(brazos.puntosFlecha,
        [PoseLandmarkType.leftWrist, PoseLandmarkType.rightWrist]);
  });

  test('antes de entrenar no hay flechas', () {
    final c = ControladorEntrenamiento(recetaSentadilla);
    expect(c.flechas(DateTime.now()), isEmpty);
  });
}