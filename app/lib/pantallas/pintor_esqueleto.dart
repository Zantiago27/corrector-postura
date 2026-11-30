import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../config/tema.dart';
import '../ejercicios/receta_ejercicio.dart' show DireccionCorreccion;

/// Dibuja el esqueleto (puntos + líneas) sobre el preview de la cámara.
/// Traduce las coordenadas de ML Kit al tamaño real en pantalla, teniendo
/// en cuenta la rotación y el espejado de la cámara frontal.
///
/// Fase K.1 — "Dónde está el fallo":
///   - El esqueleto es NEUTRO: blanco al prepararse, verde al entrenar con
///     buena forma. Ya no se pone todo naranja cuando hay un error.
///   - SOLO las articulaciones que fallan van en ROJO, con un halo que
///     pulsa, un punto más grande y el hueso entre dos de ellas más grueso.
///   - No depende solo del color (daltonismo rojo/verde): el fallo también
///     se distingue por TAMAÑO, GROSOR, borde blanco y MOVIMIENTO (pulso).
///
/// Fase K.2 — Flechas de corrección: junto a la articulación, una flecha
/// indica hacia dónde moverla (solo arriba/abajo).
class PintorEsqueleto extends CustomPainter {
  final List<Pose> poses;
  final Size tamanoImagen;
  final InputImageRotation rotacion;
  final CameraLensDirection lente;

  /// true mientras se entrena (no en preparación ni en pausa).
  final bool entrenando;

  /// Al entrenar: verde si la forma va bien; si no, blanco neutro.
  final bool formaCorrecta;

  /// Articulaciones donde está el error ahora mismo: van en rojo.
  final Set<PoseLandmarkType> articulacionesResaltadas;

  /// Animación 0..1 del pulso del halo. El pintor se repinta solo cuando
  /// cambia (sin reconstruir widgets). null = sin pulso (halo fijo).
  final Animation<double>? pulso;

  /// Flechas de corrección (K.2): articulación REAL → dirección.
  final Map<PoseLandmarkType, DireccionCorreccion> flechas;

  PintorEsqueleto({
    required this.poses,
    required this.tamanoImagen,
    required this.rotacion,
    required this.lente,
    this.entrenando = false,
    this.formaCorrecta = true,
    this.articulacionesResaltadas = const {},
    this.pulso,
    this.flechas = const {},
  }) : super(repaint: pulso);

  // --- Medidas (en píxeles lógicos) ---
  static const double _grosorHueso = 5;
  static const double _grosorHuesoError = 9;
  static const double _radioPunto = 5;
  static const double _radioPuntoError = 8;
  static const double _radioHaloMin = 14;
  static const double _radioHaloExtra = 8; // cuánto crece al pulsar
  static const double _largoFlecha = 34;
  static const double _separacionFlecha = 30; // a la derecha del punto
  static const double _empujeFlecha = 6; // cuánto se mueve al pulsar

  /// Huesos que se dibujan (pares de articulaciones).
  static const List<(PoseLandmarkType, PoseLandmarkType)> huesos = [
    // Brazos
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow),
    (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist),
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow),
    (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist),
    // Piernas
    (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
    (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),
    (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
    (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
    // Tronco
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
    (PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
    (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
    (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),
  ];

  /// Color base del esqueleto (sin errores).
  Color get colorBase =>
      entrenando && formaCorrecta ? Colores.ok : Colors.white;

  @override
  void paint(Canvas canvas, Size size) {
    if (poses.isEmpty || tamanoImagen == Size.zero) return;

    final base = colorBase;
    final p = pulso?.value ?? 0.5; // 0..1

    final pintorHueso = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _grosorHueso
      ..strokeCap = StrokeCap.round
      ..color = base.withValues(alpha: 0.9);
    // Hueso con error: rojo grueso sobre un "contorno" blanco (se ve sobre
    // cualquier fondo de la cámara).
    final pintorHuesoContorno = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _grosorHuesoError + 4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    final pintorHuesoError = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _grosorHuesoError
      ..strokeCap = StrokeCap.round
      ..color = Colores.error;
    final pintorPunto = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    final pintorPuntoBorde = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = base;
    final pintorPuntoError = Paint()
      ..style = PaintingStyle.fill
      ..color = Colores.error;
    final pintorBordeBlanco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white;
    // El halo crece y se aclara al pulsar.
    final pintorHalo = Paint()
      ..style = PaintingStyle.fill
      ..color = Colores.error.withValues(alpha: 0.55 - 0.25 * p);

    for (final pose in poses) {
      Offset aPantalla(PoseLandmark lm) =>
          Offset(_traducirX(lm.x, size), _traducirY(lm.y, size));

      // 1) Huesos normales.
      final huesosError = <(Offset, Offset)>[];
      for (final (a, b) in huesos) {
        final pa = pose.landmarks[a];
        final pb = pose.landmarks[b];
        if (pa == null || pb == null) continue;
        final conError = articulacionesResaltadas.contains(a) &&
            articulacionesResaltadas.contains(b);
        if (conError) {
          huesosError.add((aPantalla(pa), aPantalla(pb)));
        } else {
          canvas.drawLine(aPantalla(pa), aPantalla(pb), pintorHueso);
        }
      }

      // 2) Huesos con error, encima de los normales.
      for (final (a, b) in huesosError) {
        canvas.drawLine(a, b, pintorHuesoContorno);
        canvas.drawLine(a, b, pintorHuesoError);
      }

      // 3) Puntos normales.
      pose.landmarks.forEach((tipo, lm) {
        if (articulacionesResaltadas.contains(tipo)) return;
        final c = aPantalla(lm);
        canvas.drawCircle(c, _radioPunto, pintorPunto);
        canvas.drawCircle(c, _radioPunto, pintorPuntoBorde);
      });

      // 4) Articulaciones con error: halo que pulsa + punto rojo grande.
      final radioHalo = _radioHaloMin + _radioHaloExtra * p;
      for (final tipo in articulacionesResaltadas) {
        final lm = pose.landmarks[tipo];
        if (lm == null) continue;
        final c = aPantalla(lm);
        canvas.drawCircle(c, radioHalo, pintorHalo);
        canvas.drawCircle(c, radioHalo, pintorBordeBlanco);
        canvas.drawCircle(c, _radioPuntoError, pintorPuntoError);
        canvas.drawCircle(c, _radioPuntoError, pintorBordeBlanco);
      }

      // 5) Flechas de corrección (K.2), al lado de la articulación.
      flechas.forEach((tipo, direccion) {
        final lm = pose.landmarks[tipo];
        if (lm == null) return;
        _dibujarFlecha(canvas, aPantalla(lm), direccion, p);
      });
    }
  }

  /// Flecha vertical roja con contorno blanco, a la derecha de [junto].
  /// Al pulsar se desplaza un poco en su dirección ("muévete hacia allá").
  void _dibujarFlecha(
      Canvas canvas, Offset junto, DireccionCorreccion direccion, double p) {
    final signo = direccion == DireccionCorreccion.arriba ? -1.0 : 1.0;
    final x = junto.dx + _separacionFlecha;
    final y0 = junto.dy - signo * _largoFlecha / 2 + signo * _empujeFlecha * p;
    final inicio = Offset(x, y0);
    final punta = Offset(x, y0 + signo * _largoFlecha);
    final baseCabeza = Offset(x, punta.dy - signo * 12);

    final contorno = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    final cuerpo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = Colores.error;
    final cabeza = Path()
      ..moveTo(punta.dx, punta.dy)
      ..lineTo(punta.dx - 11, baseCabeza.dy)
      ..lineTo(punta.dx + 11, baseCabeza.dy)
      ..close();

    canvas.drawLine(inicio, baseCabeza, contorno);
    canvas.drawLine(inicio, baseCabeza, cuerpo);
    canvas.drawPath(cabeza, Paint()..color = Colores.error);
    canvas.drawPath(
      cabeza,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  // Convierte la coordenada X de la imagen a la X en pantalla.
  double _traducirX(double x, Size canvas) {
    switch (rotacion) {
      case InputImageRotation.rotation90deg:
        return x * canvas.width / tamanoImagen.height;
      case InputImageRotation.rotation270deg:
        return canvas.width - x * canvas.width / tamanoImagen.height;
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        if (lente == CameraLensDirection.back) {
          return x * canvas.width / tamanoImagen.width;
        }
        return canvas.width - x * canvas.width / tamanoImagen.width;
    }
  }

  // Convierte la coordenada Y de la imagen a la Y en pantalla.
  double _traducirY(double y, Size canvas) {
    switch (rotacion) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        return y * canvas.height / tamanoImagen.width;
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        return y * canvas.height / tamanoImagen.height;
    }
  }

  // El pulso NO pasa por aquí: se repinta solo vía `repaint`.
  @override
  bool shouldRepaint(covariant PintorEsqueleto anterior) =>
      anterior.poses != poses ||
      anterior.entrenando != entrenando ||
      anterior.formaCorrecta != formaCorrecta ||
      anterior.pulso != pulso ||
      !mapEquals(anterior.flechas, flechas) ||
      !setEquals(anterior.articulacionesResaltadas, articulacionesResaltadas);
}