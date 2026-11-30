import 'package:corrector_postura/core/politica_contrasena.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Fase L.1: reglas de contraseña (las mismas que en Supabase).
// ---------------------------------------------------------------------------

void main() {
  test('vacía: no válida y sin medidor', () {
    expect(PoliticaContrasena.esValida(''), isFalse);
    expect(PoliticaContrasena.fuerza(''), FuerzaContrasena.vacia);
  });

  test('cumple lo mínimo (8, minúscula, mayúscula, número) = media', () {
    expect(PoliticaContrasena.esValida('Entreno24'), isTrue);
    expect(PoliticaContrasena.fuerza('Entreno24'), FuerzaContrasena.media);
    expect(PoliticaContrasena.error('Entreno24'), isNull);
  });

  test('larga o con símbolo = fuerte', () {
    expect(PoliticaContrasena.fuerza('Sentadilla2026'), FuerzaContrasena.fuerte);
    expect(PoliticaContrasena.fuerza('Entreno#24'), FuerzaContrasena.fuerte);
  });

  test('lista exactamente lo que falta', () {
    expect(PoliticaContrasena.faltantes('entreno'), [
      'Al menos 8 caracteres',
      'Una letra mayúscula',
      'Un número',
    ]);
    expect(PoliticaContrasena.fuerza('entreno'), FuerzaContrasena.debil);
  });

  test('los símbolos no son obligatorios', () {
    expect(PoliticaContrasena.faltantes('Abcdefg1'), isEmpty);
  });

  test('rechaza contraseñas comunes aunque cumplan las reglas', () {
    expect(PoliticaContrasena.esValida('Password1'), isFalse);
    expect(PoliticaContrasena.error('Password1'), contains('común'));
  });

  test('las letras con tilde no cuentan como minúscula (igual que Supabase)',
      () {
    expect(PoliticaContrasena.faltantes('ÑÁÉÍÓÚ12A'), contains('Una letra minúscula'));
  });
}