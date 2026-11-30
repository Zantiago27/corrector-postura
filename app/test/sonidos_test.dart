import 'package:corrector_postura/core/motor_ejercicio.dart';
import 'package:corrector_postura/servicios/servicio_ajustes.dart';
import 'package:corrector_postura/servicios/servicio_sonidos.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Fase K.4: sonidos al terminar cada rep. (El audio real se prueba en el
// teléfono; aquí, la decisión de qué sonar y los valores por defecto.)
// ---------------------------------------------------------------------------

void main() {
  test('rep correcta → "ding"; rep a corregir → tono grave', () {
    final buena =
        RepeticionCompletada(numero: 1, esCorrecta: true, errores: const []);
    final mala = RepeticionCompletada(
        numero: 2, esCorrecta: false, errores: const ['profundidad_insuficiente']);
    expect(sonidoPara(buena), Sonido.repCorrecta);
    expect(sonidoPara(mala), Sonido.repACorregir);
  });

  test('hay un archivo por sonido, dentro de assets/sonidos', () {
    for (final s in Sonido.values) {
      expect(ServicioSonidos.archivos[s], startsWith('sonidos/'), reason: '$s');
    }
  });

  test('los sonidos vienen activados por defecto', () {
    expect(const Ajustes().sonidosActivos, isTrue);
  });
}