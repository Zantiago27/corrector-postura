// lib/core/politica_contrasena.dart
//
// Fase L.1 — Reglas de contraseña segura (Dart puro, testeable).
//
// Deben ser LAS MISMAS que se configuran en Supabase
// (Authentication → Providers → Email → Password requirements):
//   - longitud mínima 8
//   - al menos una minúscula, una mayúscula y un número
// Así la app avisa antes de enviar, y el servidor es la defensa real.
//
// Nota: igual que Supabase, se cuentan las letras SIN tilde (a-z / A-Z).
// Una "ñ" o "á" se aceptan en la contraseña, pero no cuentan como letra.
//
// Trade-off: los símbolos NO son obligatorios (más fricción que seguridad);
// sí suben el medidor de fuerza, igual que una longitud de 12 o más.

/// Un requisito con su texto para la lista en pantalla.
class RequisitoContrasena {
  final String texto;
  final bool Function(String contrasena) cumple;
  const RequisitoContrasena(this.texto, this.cumple);
}

enum FuerzaContrasena { vacia, debil, media, fuerte }

class PoliticaContrasena {
  PoliticaContrasena._();

  static const int longitudMinima = 8;
  static const int longitudFuerte = 12;

  static final RegExp _minuscula = RegExp(r'[a-z]');
  static final RegExp _mayuscula = RegExp(r'[A-Z]');
  static final RegExp _numero = RegExp(r'[0-9]');
  static final RegExp _simbolo = RegExp(r'[^a-zA-Z0-9\s]');

  /// Contraseñas demasiado comunes (se rechazan aunque cumplan las reglas).
  static const Set<String> _comunes = {
    'password', 'password1', 'contraseña', 'contrasena', '12345678',
    '123456789', 'qwerty123', 'abc12345', 'iloveyou', 'smartform',
    'Password1', 'Qwerty123', 'Abc12345', 'Smartform1',
  };

  static final List<RequisitoContrasena> requisitos = [
    RequisitoContrasena('Al menos $longitudMinima caracteres',
        (p) => p.length >= longitudMinima),
    RequisitoContrasena('Una letra minúscula', _minuscula.hasMatch),
    RequisitoContrasena('Una letra mayúscula', _mayuscula.hasMatch),
    RequisitoContrasena('Un número', _numero.hasMatch),
  ];

  /// Textos de los requisitos que aún no se cumplen.
  static List<String> faltantes(String p) => [
        for (final r in requisitos)
          if (!r.cumple(p)) r.texto,
      ];

  static bool esComun(String p) =>
      _comunes.contains(p) || _comunes.contains(p.toLowerCase());

  /// true si se puede enviar al servidor.
  static bool esValida(String p) => faltantes(p).isEmpty && !esComun(p);

  /// Para el medidor: débil (no cumple o es común), media (cumple lo
  /// mínimo) o fuerte (cumple y además es larga o tiene símbolos).
  static FuerzaContrasena fuerza(String p) {
    if (p.isEmpty) return FuerzaContrasena.vacia;
    if (!esValida(p)) return FuerzaContrasena.debil;
    final extra = p.length >= longitudFuerte || _simbolo.hasMatch(p);
    return extra ? FuerzaContrasena.fuerte : FuerzaContrasena.media;
  }

  /// Mensaje para el usuario si no es válida (null si está bien).
  static String? error(String p) {
    if (esComun(p)) return 'Esa contraseña es muy común. Elige otra.';
    final f = faltantes(p);
    if (f.isEmpty) return null;
    return 'A tu contraseña le falta: ${f.map((t) => t.toLowerCase()).join(', ')}.';
  }
}