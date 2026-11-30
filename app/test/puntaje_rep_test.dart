import 'package:corrector_postura/core/motor_ejercicio.dart';
import 'package:corrector_postura/core/puntaje_rep.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Fase K.5: puntaje por rep y resumen de la serie.
// ---------------------------------------------------------------------------

ReglaForma _regla(String id, Severidad s) => ReglaForma.alCompletar(
      id: id,
      mensajeCorto: id,
      mensajeLargo: 'Consejo de $id',
      severidad: s,
      condicionRep: (_) => true,
    );

final _torso = _regla('torso_inclinado', Severidad.alta);
final _profundidad = _regla('profundidad_insuficiente', Severidad.media);
final _ritmo = _regla('muy_rapido', Severidad.baja);

var _n = 0;
RepeticionCompletada _rep(List<ReglaForma> rotas) => RepeticionCompletada(
      numero: ++_n,
      esCorrecta: rotas.isEmpty,
      errores: [for (final r in rotas) r.id],
      reglasRotas: rotas,
    );

void main() {
  group('Puntaje por rep', () {
    test('correcta = 100', () => expect(puntajeRep(_rep([])), 100));

    test('cada error resta según su gravedad', () {
      expect(puntajeRep(_rep([_torso])), 60);
      expect(puntajeRep(_rep([_profundidad])), 75);
      expect(puntajeRep(_rep([_profundidad, _ritmo])), 65);
    });

    test('nunca baja de 0', () {
      expect(puntajeRep(_rep([_torso, _torso, _torso])), 0);
    });
  });

  group('Resumen de la serie', () {
    test('sin reps: vacío, sin mejor/peor ni consejo', () {
      final s = ResumenSerie.de([]);
      expect(s.puntajes, isEmpty);
      expect(s.promedio, 0);
      expect(s.mejor, isNull);
      expect(s.consejoPrincipal, isNull);
    });

    test('media, mejor y peor rep', () {
      final s = ResumenSerie.de([
        _rep([]), // 100
        _rep([_torso]), // 60
        _rep([_profundidad]), // 75
      ]);
      expect(s.puntajes, [100, 60, 75]);
      expect(s.promedio, closeTo(78.3, 0.1));
      expect(s.mejor, 0);
      expect(s.peor, 1);
    });

    test('todas iguales: no se marca mejor ni peor', () {
      final s = ResumenSerie.de([_rep([]), _rep([])]);
      expect(s.mejor, isNull);
      expect(s.peor, isNull);
      expect(s.consejoPrincipal, isNull);
    });

    test('consejo principal: el error más frecuente', () {
      final s = ResumenSerie.de([
        _rep([_profundidad]),
        _rep([_profundidad, _torso]),
        _rep([_profundidad]),
      ]);
      expect(s.consejoPrincipal!.id, 'profundidad_insuficiente');
    });

    test('a igual frecuencia gana el más grave', () {
      final s = ResumenSerie.de([
        _rep([_ritmo]),
        _rep([_torso]),
      ]);
      expect(s.consejoPrincipal!.id, 'torso_inclinado');
    });
  });
}