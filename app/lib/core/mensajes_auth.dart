// lib/core/mensajes_auth.dart
//
// Fase L.2/L.3 — Mensajes de error de Supabase Auth en español, y
// validación del código que llega por correo. Dart puro (testeable).

/// Traduce el código de error de Supabase (AuthException.code) a un
/// mensaje claro. Si no se conoce, usa [porDefecto] (el texto del servidor).
String mensajeAuth(String? codigo, String porDefecto) {
  switch (codigo) {
    case 'invalid_credentials':
      return 'Correo o contraseña incorrectos.';
    case 'email_not_confirmed':
      return 'Primero confirma tu correo con el código que te enviamos.';
    case 'otp_expired':
      return 'El código es incorrecto o ya venció. Pide uno nuevo.';
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return 'Espera un momento antes de pedir otro código.';
    case 'weak_password':
      return 'Tu contraseña es muy débil. Revisa los requisitos.';
    case 'same_password':
      return 'La nueva contraseña debe ser distinta de la anterior.';
    case 'user_already_exists':
    case 'email_exists':
      return 'Ya existe una cuenta con ese correo.';
    case 'email_address_invalid':
      return 'Ese correo no es válido.';
    default:
      return porDefecto;
  }
}

/// El código del correo: solo dígitos, de 6 a 8 (Supabase permite
/// configurar la longitud; por defecto usamos 6).
bool codigoValido(String codigo) => RegExp(r'^\d{6,8}$').hasMatch(codigo);