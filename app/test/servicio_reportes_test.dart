// test/servicio_reportes_test.dart
//
// Fase N.2: lógica pura del servicio de reportes (sin red ni Supabase).

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:corrector_postura/servicios/servicio_reportes.dart';

void main() {
  group('CategoriaReporte', () {
    test('ida y vuelta por id', () {
      for (final c in CategoriaReporte.values) {
        expect(CategoriaReporte.desdeId(c.id), c);
      }
    });

    test('id desconocido o nulo cae en "otro"', () {
      expect(CategoriaReporte.desdeId('xyz'), CategoriaReporte.otro);
      expect(CategoriaReporte.desdeId(null), CategoriaReporte.otro);
    });

    test('los ids coinciden con el CHECK de la tabla', () {
      expect(CategoriaReporte.values.map((c) => c.id).toSet(),
          {'conteo', 'camara', 'voz', 'cierre', 'cuenta', 'otro'});
    });
  });

  group('validarDescripcion', () {
    test('muy corta (los espacios no cuentan)', () {
      expect(ServicioReportes.validarDescripcion('no va'), isNotNull);
      expect(ServicioReportes.validarDescripcion('   corto    '), isNotNull);
    });

    test('justo el mínimo es válida', () {
      expect(ServicioReportes.validarDescripcion('1234567890'), isNull);
    });

    test('demasiado larga', () {
      expect(ServicioReportes.validarDescripcion('a' * 2001), isNotNull);
      expect(ServicioReportes.validarDescripcion('a' * 2000), isNull);
    });
  });

  group('Reporte.desdeMapa', () {
    test('ticket abierto sin nota ni ejercicio', () {
      final r = Reporte.desdeMapa({
        'id': 'a1',
        'categoria': 'camara',
        'descripcion': 'La cámara se ve negra',
        'ejercicio_id': null,
        'estado': 'abierto',
        'nota_admin': null,
        'creado_en': '2026-12-01T20:00:00+00:00',
        'resuelto_en': null,
      });
      expect(r.categoria, CategoriaReporte.camara);
      expect(r.estaListo, isFalse);
      expect(r.notaAdmin, isNull);
      expect(r.resuelto, isNull);
      expect(r.creado.isUtc, isFalse); // se muestra en hora local
      expect(r.creado.toUtc(), DateTime.utc(2026, 12, 1, 20));
    });

    test('ticket listo con nota; una nota en blanco se trata como vacía', () {
      final base = {
        'id': 'b2',
        'categoria': 'conteo',
        'descripcion': 'No contó la tercera',
        'ejercicio_id': 'squat',
        'estado': 'listo',
        'creado_en': '2026-12-01T20:00:00Z',
        'resuelto_en': '2026-12-02T10:30:00Z',
      };
      final conNota =
          Reporte.desdeMapa({...base, 'nota_admin': ' Corregido en 1.0.1 '});
      expect(conNota.estaListo, isTrue);
      expect(conNota.notaAdmin, 'Corregido en 1.0.1');
      expect(conNota.ejercicioId, 'squat');
      expect(conNota.resuelto, isNotNull);

      final notaVacia = Reporte.desdeMapa({...base, 'nota_admin': '   '});
      expect(notaVacia.notaAdmin, isNull);
    });
  });

  group('mensajeDeError', () {
    test('límite anti-spam', () {
      final e = PostgrestException(message: 'demasiados_reportes', code: 'P0001');
      expect(ServicioReportes.mensajeDeError(e), contains('Espera un rato'));
    });

    test('violación del CHECK de la descripción', () {
      final e = PostgrestException(message: 'check', code: '23514');
      expect(ServicioReportes.mensajeDeError(e), contains('descripción'));
    });

    test('sin conexión', () {
      expect(ServicioReportes.mensajeDeError(TimeoutException('x')),
          contains('conexión'));
    });

    test('error desconocido da un mensaje genérico', () {
      expect(ServicioReportes.mensajeDeError(Exception('?')),
          startsWith('No se pudo completar'));
    });
  });

  test('fechaCorta', () {
    expect(ServicioReportes.fechaCorta(DateTime(2026, 3, 5, 9, 7)),
        '05/03/2026 09:07');
  });
}