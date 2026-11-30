import 'package:corrector_postura/core/mensajes_auth.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Fase L.2/L.3: mensajes de Auth en español y validación del código.
// ---------------------------------------------------------------------------

void main() {
  test('traduce los errores conocidos de Supabase', () {
    expect(mensajeAuth('invalid_credentials', 'x'),
        'Correo o contraseña incorrectos.');
    expect(mensajeAuth('otp_expired', 'x'), contains('venció'));
    expect(mensajeAuth('same_password', 'x'), contains('distinta'));
    expect(mensajeAuth('over_email_send_rate_limit', 'x'), contains('Espera'));
  });

  test('si el error no se conoce, muestra el texto del servidor', () {
    expect(mensajeAuth('algo_nuevo', 'Mensaje original'), 'Mensaje original');
    expect(mensajeAuth(null, 'Sin código'), 'Sin código');
  });

  test('código válido: solo dígitos, de 6 a 8', () {
    expect(codigoValido('123456'), isTrue);
    expect(codigoValido('12345678'), isTrue);
    expect(codigoValido('12345'), isFalse);
    expect(codigoValido('12a456'), isFalse);
    expect(codigoValido(' 123456'), isFalse);
  });
}