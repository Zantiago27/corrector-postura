import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:corrector_postura/config/tema.dart';
import 'package:corrector_postura/ejercicios/receta_ejercicio.dart';
import 'package:corrector_postura/pantallas/pintor_esqueleto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

// ---------------------------------------------------------------------------
// Fase K.1: esqueleto neutro y articulaciones con error en rojo.
// (Se prueba la lógica del pintor; el aspecto se revisa en el teléfono.)
// ---------------------------------------------------------------------------

Pose _pose() => Pose(landmarks: {
      for (final (t, x, y) in [
        (PoseLandmarkType.rightShoulder, 100.0, 100.0),
        (PoseLandmarkType.rightHip, 100.0, 250.0),
        (PoseLandmarkType.rightKnee, 120.0, 330.0),
        (PoseLandmarkType.rightAnkle, 100.0, 400.0),
      ])
        t: PoseLandmark(type: t, x: x, y: y, z: 0, likelihood: 0.9),
    });

PintorEsqueleto _pintor({
  bool entrenando = false,
  bool formaCorrecta = true,
  Set<PoseLandmarkType> resaltadas = const {},
  List<Pose>? poses,
  Animation<double>? pulso,
  Map<PoseLandmarkType, DireccionCorreccion> flechas = const {},
}) =>
    PintorEsqueleto(
      poses: poses ?? [_pose()],
      tamanoImagen: const Size(480, 640),
      rotacion: InputImageRotation.rotation0deg,
      lente: CameraLensDirection.front,
      entrenando: entrenando,
      formaCorrecta: formaCorrecta,
      articulacionesResaltadas: resaltadas,
      pulso: pulso,
      flechas: flechas,
    );

/// Pinta en un lienzo en memoria: falla si el pintor lanza una excepción.
void _pintar(PintorEsqueleto p) {
  final grabadora = ui.PictureRecorder();
  p.paint(Canvas(grabadora), const Size(360, 480));
  grabadora.endRecording();
}

void main() {
  test('color base: blanco al prepararse, verde entrenando bien', () {
    expect(_pintor().colorBase, Colors.white);
    expect(_pintor(entrenando: true).colorBase, Colores.ok);
    // Con errores el esqueleto NO se vuelve naranja: queda neutro.
    expect(_pintor(entrenando: true, formaCorrecta: false).colorBase,
        Colors.white);
  });

  test('pinta sin errores con y sin articulaciones resaltadas', () {
    _pintar(_pintor());
    _pintar(_pintor(
      entrenando: true,
      formaCorrecta: false,
      resaltadas: {PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee},
      pulso: const AlwaysStoppedAnimation(1),
    ));
    // Resaltar una articulación que no está en la pose no rompe nada.
    _pintar(_pintor(resaltadas: {PoseLandmarkType.leftWrist}));
    // Flechas arriba y abajo (K.2), también en una articulación ausente.
    _pintar(_pintor(
      resaltadas: {PoseLandmarkType.rightHip},
      flechas: {
        PoseLandmarkType.rightHip: DireccionCorreccion.arriba,
        PoseLandmarkType.rightShoulder: DireccionCorreccion.abajo,
        PoseLandmarkType.leftWrist: DireccionCorreccion.arriba,
      },
    ));
    // Sin poses: no pinta nada.
    _pintar(_pintor(poses: const []));
  });

  test('se repinta al cambiar el estado o las articulaciones con error', () {
    final a = _pintor();
    expect(_pintor().shouldRepaint(a), isTrue); // otra lista de poses
    final poses = [_pose()];
    final b = _pintor(poses: poses);
    expect(_pintor(poses: poses).shouldRepaint(b), isFalse);
    expect(
        _pintor(poses: poses, resaltadas: {PoseLandmarkType.rightHip})
            .shouldRepaint(b),
        isTrue);
    expect(_pintor(poses: poses, entrenando: true).shouldRepaint(b), isTrue);
    expect(
        _pintor(poses: poses, flechas: {
          PoseLandmarkType.rightHip: DireccionCorreccion.arriba,
        }).shouldRepaint(b),
        isTrue);
  });
}