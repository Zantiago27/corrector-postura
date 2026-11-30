// lib/servicios/servicio_sonidos.dart
//
// Fase K.4 — Sonidos cortos ("earcons") al terminar cada repetición:
//   - rep correcta  → "ding-ding" agradable y ascendente.
//   - rep a corregir → tono grave y corto.
//
// Funcionan aunque la voz del entrenador esté apagada (útil con música o
// para quien prefiere no escuchar voz) y se pueden desactivar en Ajustes.
//
// Decisiones:
//   - audioplayers en modo de BAJA LATENCIA: suena al instante y no le
//     quita el audio a la voz (el "ding" suena encima, sin cortarla).
//   - Los WAV se generaron para el proyecto (sin licencias de terceros).
//   - Nunca lanza errores: si el audio falla, el entrenamiento sigue.

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../core/motor_ejercicio.dart' show RepeticionCompletada;

enum Sonido { repCorrecta, repACorregir }

/// Qué sonido corresponde a una repetición terminada.
Sonido sonidoPara(RepeticionCompletada rep) =>
    rep.esCorrecta ? Sonido.repCorrecta : Sonido.repACorregir;

class ServicioSonidos {
  /// Rutas dentro de assets/ (AssetSource ya antepone "assets/").
  static const Map<Sonido, String> archivos = {
    Sonido.repCorrecta: 'sonidos/rep_correcta.wav',
    Sonido.repACorregir: 'sonidos/rep_corregir.wav',
  };

  /// Volumen de los sonidos (0..1): presentes pero sin tapar la voz.
  static const double volumen = 0.8;

  /// Lo controla la pantalla según Ajustes.
  bool activo = true;

  final Map<Sonido, AudioPlayer> _reproductores = {};
  bool _listo = false;
  bool _cerrado = false;

  /// Precarga los dos sonidos (así suenan sin demora la primera vez).
  Future<void> inicializar() async {
    try {
      for (final MapEntry(key: sonido, value: ruta) in archivos.entries) {
        final p = AudioPlayer();
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setVolume(volumen);
        await p.setSource(AssetSource(ruta));
        if (_cerrado) {
          await p.dispose(); // la pantalla se cerró mientras cargaba
          return;
        }
        _reproductores[sonido] = p;
      }
      _listo = true;
    } catch (e) {
      debugPrint('Sonidos no disponibles: $e');
    }
  }

  /// Reproduce un sonido (si están activos y cargados).
  Future<void> reproducir(Sonido sonido) async {
    if (!activo || !_listo || _cerrado) return;
    final p = _reproductores[sonido];
    if (p == null) return;
    try {
      await p.stop(); // por si aún sonaba el anterior
      await p.resume();
    } catch (e) {
      debugPrint('No se pudo reproducir $sonido: $e');
    }
  }

  Future<void> cerrar() async {
    _cerrado = true;
    _listo = false;
    for (final p in _reproductores.values) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _reproductores.clear();
  }
}