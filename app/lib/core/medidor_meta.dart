// lib/core/medidor_meta.dart
//
// Fase K.3 — Medidor en vivo: "¿cuánto me falta?".
//
// Las reglas de profundidad ("Baja más") solo pueden decidirse AL TERMINAR
// la rep. El medidor compensa eso: muestra mientras te mueves cuánto llevas
// del recorrido hasta la meta, y hasta dónde llegaste en la rep.
//
// Dart puro (sin Flutter). El progreso es 0 en la posición inicial y 1 en
// la meta; puede pasar un poco de 1 (hasta [MetaMedidor.maxProgreso]) para
// que se vea que superaste la meta.

/// Meta del recorrido de un ejercicio (la declara cada receta).
///
/// Funciona en las dos direcciones: si [meta] < [inicio] el valor baja al
/// hacer el esfuerzo (ángulo de rodilla); si [meta] > [inicio], sube
/// (apertura de brazos en jumping jacks).
class MetaMedidor {
  /// Texto corto sobre la barra ("Profundidad", "Recorrido"...).
  final String etiqueta;

  /// Valor de la métrica principal en la posición inicial.
  final double inicio;

  /// Valor que cuenta como "llegaste". Debe coincidir con el umbral de la
  /// regla de profundidad de la receta, para que medidor y veredicto
  /// nunca se contradigan.
  final double meta;

  const MetaMedidor({
    required this.etiqueta,
    required this.inicio,
    required this.meta,
  });

  /// La barra muestra hasta un 15 % por encima de la meta.
  static const double maxProgreso = 1.15;

  /// 0 = posición inicial, 1 = meta alcanzada.
  double progreso(double valor) {
    final rango = inicio - meta;
    if (rango == 0) return 0;
    return ((inicio - valor) / rango).clamp(0.0, maxProgreso);
  }
}

/// Lo que dibuja la barra en un frame.
class EstadoMedidor {
  final String etiqueta;

  /// Progreso ahora mismo (0..maxProgreso).
  final double actual;

  /// Lo más lejos que llegaste en la rep en curso (o en la última).
  final double mejorRep;

  const EstadoMedidor({
    required this.etiqueta,
    required this.actual,
    required this.mejorRep,
  });

  bool get metaAlcanzada => mejorRep >= 1;
}