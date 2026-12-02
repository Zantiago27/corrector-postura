// lib/ml/modelo_rep.dart
//
// Fase M.6: la red neuronal del modelo (MLP 40 → 32 → 16 → 1) ejecutada en
// Dart puro con los pesos exportados desde Colab
// (assets/modelos/modelo_<ejercicio>_pesos.json).
//
// Por qué Dart puro y no TFLite: la red tiene ~1.900 pesos; son tres
// multiplicaciones de matrices (< 1 ms). Así no se agregan librerías nativas
// al APK y es fácil verificar que da lo mismo que Python.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;

class _Capa {
  /// pesos[entrada][salida] (mismo formato que Keras).
  final List<List<double>> pesos;
  final List<double> sesgos;
  final bool relu; // si no, sigmoide

  _Capa(this.pesos, this.sesgos, this.relu);

  List<double> aplicar(List<double> x) {
    final salida = List<double>.of(sesgos);
    for (var i = 0; i < x.length; i++) {
      final xi = x[i];
      if (xi == 0) continue; // tras ReLU muchos valores son 0
      final fila = pesos[i];
      for (var j = 0; j < salida.length; j++) {
        salida[j] += xi * fila[j];
      }
    }
    for (var j = 0; j < salida.length; j++) {
      final z = salida[j];
      salida[j] = relu ? (z > 0 ? z : 0.0) : 1 / (1 + math.exp(-z));
    }
    return salida;
  }
}

class ModeloRep {
  final String ejercicio;
  final List<double> _media;
  final List<double> _escala;
  final List<_Capa> _capas;

  ModeloRep._(this.ejercicio, this._media, this._escala, this._capas);

  int get nRasgos => _media.length;

  factory ModeloRep.desdeJson(Map<String, dynamic> j) {
    List<double> lista(Object? v) =>
        [for (final e in v as List) (e as num).toDouble()];
    final capas = [
      for (final c in j['capas'] as List)
        _Capa(
          [for (final fila in c['pesos'] as List) lista(fila)],
          lista(c['sesgos']),
          c['activacion'] == 'relu',
        )
    ];
    final modelo = ModeloRep._(
        j['ejercicio'] as String, lista(j['media']), lista(j['escala']), capas);
    if (modelo._escala.length != modelo.nRasgos || capas.isEmpty) {
      throw const FormatException('Pesos del modelo incompletos');
    }
    return modelo;
  }

  /// Carga el modelo de [ejercicio] desde los assets. null si no existe o
  /// está dañado: la app sigue funcionando solo con reglas.
  static Future<ModeloRep?> cargar(String ejercicio) async {
    try {
      final texto = await rootBundle
          .loadString('assets/modelos/modelo_${ejercicio}_pesos.json');
      return ModeloRep.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Modelo de $ejercicio no disponible: $e');
      return null;
    }
  }

  /// Rasgos normalizados como los ve la red: cuántas desviaciones se aleja
  /// cada uno de lo habitual en el entrenamiento (z-score).
  List<double> normalizar(List<double> rasgos) {
    if (rasgos.length != nRasgos) {
      throw ArgumentError('Se esperaban $nRasgos rasgos y llegaron '
          '${rasgos.length}');
    }
    return [
      for (var i = 0; i < nRasgos; i++) (rasgos[i] - _media[i]) / _escala[i]
    ];
  }

  /// Probabilidad (0..1) de que la rep sea "a corregir".
  double probabilidad(List<double> rasgos) {
    var h = normalizar(rasgos);
    for (final capa in _capas) {
      h = capa.aplicar(h);
    }
    return h.first;
  }
}