// lib/pantallas/pantalla_resumen.dart
//
// Fase 5 — Resumen de sesión (pantalla posterior al entrenamiento).
// Es de SOLO VISUALIZACIÓN: la sesión ya se guardó en Supabase al pulsar
// "Finalizar" en la pantalla de cámara. Aquí celebramos el resultado y
// ofrecemos ir al progreso o repetir el ejercicio.
//
// Se adapta al tipo de ejercicio:
//   - dinámico (sentadilla/curl): anillo de % de forma + reps/correctas/incorrectas.
//   - isométrico (plancha): resalta el tiempo mantenido (no cuenta reps).
//
// Fase K.5: puntaje 0-100 por rep (gráfico), mejor y peor rep, y el
// consejo principal para la próxima serie.

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../config/tema.dart';
import '../core/motor_ejercicio.dart';
import '../core/puntaje_rep.dart';
import '../ejercicios/receta_ejercicio.dart';
import '../servicios/modelos_sesion.dart';
import 'pantalla_camara.dart';
import 'pantalla_historial.dart';

class PantallaResumen extends StatelessWidget {
  final List<CameraDescription> camaras;
  final RecetaEjercicio receta;
  final int repsTotales;
  final int repsCorrectas;
  final int repsIncorrectas;
  final int duracionSegundos;

  /// Repeticiones completadas de la sesión (para calcular los errores más
  /// frecuentes). Puede venir vacía en ejercicios isométricos.
  final List<RepeticionCompletada> repeticiones;

  /// true si no había conexión y la sesión quedó guardada en el teléfono.
  final bool pendienteDeSubir;

  const PantallaResumen({
    super.key,
    required this.camaras,
    required this.receta,
    required this.repsTotales,
    required this.repsCorrectas,
    required this.repsIncorrectas,
    required this.duracionSegundos,
    this.repeticiones = const [],
    this.pendienteDeSubir = false,
  });

  bool get _esIsometrico => receta.tipo == TipoEjercicio.isometrico;

  int get _porcentaje =>
      repsTotales > 0 ? ((repsCorrectas / repsTotales) * 100).round() : 0;

  /// Errores más frecuentes (hasta 3), ordenados por nº de apariciones.
  List<MapEntry<String, int>> get _erroresFrecuentes {
    final conteo = <String, int>{};
    for (final rep in repeticiones) {
      for (final err in rep.errores) {
        conteo[err] = (conteo[err] ?? 0) + 1;
      }
    }
    final lista = conteo.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return lista.take(3).toList();
  }

  /// M.6: consejos de la IA agrupados (consejo, nº de reps), más frecuente primero.
  List<(ConsejoIA, int)> get _consejosIA {
    final veces = <String, int>{};
    final consejos = <String, ConsejoIA>{};
    for (final r in repeticiones) {
      final c = r.consejoIA;
      if (c == null) continue;
      veces[c.id] = (veces[c.id] ?? 0) + 1;
      consejos.putIfAbsent(c.id, () => c);
    }
    return [for (final id in consejos.keys) (consejos[id]!, veces[id]!)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  /// Cómo corregir un error: la explicación larga de la regla de la receta.
  String? _consejo(String idError) {
    for (final r in receta.reglasForma) {
      if (r.id == idError) return r.mensajeLargo;
    }
    return null;
  }

  void _verProgreso(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PantallaHistorial()),
    );
  }

  void _repetir(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PantallaCamara(camaras: camaras, receta: receta),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final serie = ResumenSerie.de(repeticiones); // Fase K.5
    return Scaffold(
      backgroundColor: Colores.fondoApp,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
          children: [
            _encabezado(context),
            if (pendienteDeSubir) ...[
              const SizedBox(height: 18),
              _avisoPendiente(),
            ],
            const SizedBox(height: 26),
            _tarjetaPrincipal(),
            const SizedBox(height: 16),
            if (!_esIsometrico) ...[
              _tilesReps(),
              const SizedBox(height: 22),
              if (serie.puntajes.isNotEmpty) ...[
                _calidadPorRep(context, serie),
                const SizedBox(height: 22),
              ],
            ],
            if (serie.consejoPrincipal != null) ...[
              _consejoPrincipal(serie.consejoPrincipal!),
              const SizedBox(height: 22),
            ],
            if (_consejosIA.isNotEmpty) ...[
              _repsAPulir(context),
              const SizedBox(height: 22),
            ],
            if (_erroresFrecuentes.isNotEmpty) ...[
              Text('Errores más frecuentes',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              // El consejo del error principal ya está arriba: no se repite.
              ..._erroresFrecuentes.map((e) => _filaError(e,
                  ocultarConsejo: e.key == serie.consejoPrincipal?.id)),
              const SizedBox(height: 26),
            ],
            FilledButton(
              onPressed: () => _verProgreso(context),
              child: const Text('Ver mi progreso'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => _repetir(context),
              child: const Text('Repetir ejercicio'),
            ),
          ],
        ),
      ),
    );
  }

  // --- Encabezado (check + títulos) ---
  Widget _encabezado(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 66,
          height: 66,
          decoration: const BoxDecoration(
            color: Colores.okSuave,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, color: Colores.ok, size: 32),
        ),
        const SizedBox(height: 12),
        Text('¡Buen trabajo!',
            style: Theme.of(context).textTheme.displayMedium,
            textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text('Terminaste tu sesión de ${receta.nombre}.',
            style: Tipografia.manrope(14, color: Colores.suave),
            textAlign: TextAlign.center),
      ],
    );
  }

  // --- Aviso: guardado sin conexión ---
  Widget _avisoPendiente() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colores.acentoSuave,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: Colores.acento),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Sin conexión: guardamos tu sesión en el teléfono. '
              'Se subirá sola cuando vuelvas a tener internet.',
              style: Tipografia.manrope(13,
                  peso: FontWeight.w600, altura: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  // --- Tarjeta oscura principal (anillo % o tiempo) ---
  Widget _tarjetaPrincipal() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: Componentes.tarjetaOscura(radio: 22),
      child: _esIsometrico ? _contenidoTiempo() : _contenidoForma(),
    );
  }

  Widget _contenidoForma() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Forma correcta',
                style: Tipografia.manrope(12.5,
                    peso: FontWeight.w600, color: const Color(0xFFA49D92))),
            const SizedBox(height: 4),
            Text('$_porcentaje%',
                style: Tipografia.sora(46,
                    peso: FontWeight.w800, color: Colors.white, altura: 1)),
            const SizedBox(height: 4),
            Text('$repsCorrectas de $repsTotales repeticiones',
                style: Tipografia.manrope(12.5, color: const Color(0xFFA49D92))),
          ],
        ),
        _anillo(),
      ],
    );
  }

  Widget _contenidoTiempo() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tiempo en posición',
                style: Tipografia.manrope(12.5,
                    peso: FontWeight.w600, color: const Color(0xFFA49D92))),
            const SizedBox(height: 4),
            Text(formatearDuracion(duracionSegundos),
                style: Tipografia.sora(46,
                    peso: FontWeight.w800, color: Colors.white, altura: 1)),
            const SizedBox(height: 4),
            Text('Mantuviste la posición',
                style: Tipografia.manrope(12.5, color: const Color(0xFFA49D92))),
          ],
        ),
        const Icon(Icons.timer_outlined, color: Colores.acento, size: 54),
      ],
    );
  }

  /// Anillo de progreso (% de forma) con número al centro.
  Widget _anillo() {
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: CircularProgressIndicator(
              value: (_porcentaje / 100).clamp(0.0, 1.0),
              strokeWidth: 9,
              backgroundColor: const Color(0xFF3A352F),
              valueColor: const AlwaysStoppedAnimation(Colores.acento),
            ),
          ),
          Text('$_porcentaje%',
              style: Tipografia.sora(15, peso: FontWeight.w800, color: Colors.white)),
        ],
      ),
    );
  }

  // --- Tiles: reps / correctas / a corregir ---
  Widget _tilesReps() {
    return Row(
      children: [
        Expanded(child: _Tile(valor: '$repsTotales', etiqueta: 'Reps')),
        const SizedBox(width: 12),
        Expanded(
            child: _Tile(
                valor: '$repsCorrectas',
                etiqueta: 'Correctas',
                color: Colores.ok)),
        const SizedBox(width: 12),
        Expanded(
            child: _Tile(
                valor: '$repsIncorrectas',
                etiqueta: 'A corregir',
                color: Colores.acento)),
      ],
    );
  }

  // --- Calidad por repetición (Fase K.5) ---
  Widget _calidadPorRep(BuildContext context, ResumenSerie serie) {
    final mejor = serie.mejor;
    final peor = serie.peor;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: Componentes.tarjeta(radio: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Calidad por repetición',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              Text('Media ${serie.promedio.round()}',
                  style: Tipografia.manrope(13,
                      peso: FontWeight.w800, color: Colores.suave)),
            ],
          ),
          const SizedBox(height: 4),
          Text('100 = técnica perfecta. Cada error resta según su gravedad.',
              style: Tipografia.manrope(12, color: Colores.suave)),
          const SizedBox(height: 14),
          SizedBox(
            height: 104,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: serie.puntajes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => _barraRep(i, serie.puntajes[i],
                  destacada: i == mejor || i == peor,
                  pulir: i < repeticiones.length && repeticiones[i].aPulir),
            ),
          ),
          if (mejor != null && peor != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Componentes.chip(
                  'Mejor: rep ${mejor + 1} (${serie.puntajes[mejor]})',
                  fondo: Colores.okSuave,
                  color: Colores.okFuerte,
                ),
                Componentes.chip(
                    'A mejorar: rep ${peor + 1} (${serie.puntajes[peor]})'),
              ],
            ),
          ] else if (serie.puntajes.length > 1) ...[
            const SizedBox(height: 12),
            Text('Todas tus reps tuvieron el mismo puntaje.',
                style: Tipografia.manrope(12.5, color: Colores.suave)),
          ],
          if (repeticiones.any((r) => r.aPulir)) ...[
            const SizedBox(height: 10),
            Text('Verde claro = correcta, pero la IA sugiere pulirla.',
                style: Tipografia.manrope(12, color: Colores.suave)),
          ],
        ],
      ),
    );
  }

  /// Una barra del gráfico: altura = puntaje; verde si fue perfecta
  /// (verde claro si la IA sugirió pulirla).
  Widget _barraRep(int i, int puntaje,
      {bool destacada = false, bool pulir = false}) {
    const alturaMax = 64.0;
    final color = puntaje < 100
        ? Colores.acento
        : (pulir ? Colores.ok.withValues(alpha: 0.4) : Colores.ok);
    return SizedBox(
      width: 22,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text('$puntaje',
              style: Tipografia.manrope(10,
                  peso: FontWeight.w800,
                  color: destacada ? Colores.tinta : Colores.suave)),
          const SizedBox(height: 3),
          Container(
            height: (alturaMax * puntaje / 100).clamp(4.0, alturaMax),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
              border: destacada
                  ? Border.all(color: Colores.tinta, width: 1.5)
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          Text('${i + 1}',
              style: Tipografia.manrope(10.5,
                  peso: FontWeight.w700, color: Colores.suave)),
        ],
      ),
    );
  }

  // --- Reps a pulir (Fase M.6) ---
  Widget _repsAPulir(BuildContext context) {
    final consejos = _consejosIA;
    final total = consejos.fold<int>(0, (s, c) => s + c.$2);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Componentes.tarjeta(radio: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  color: Colores.acento, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Reps a pulir',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              Text('$total',
                  style: Tipografia.manrope(13,
                      peso: FontWeight.w800, color: Colores.suave)),
            ],
          ),
          const SizedBox(height: 4),
          Text('Contaron como correctas, pero la IA notó detalles para mejorar.',
              style: Tipografia.manrope(12, color: Colores.suave)),
          const SizedBox(height: 12),
          ...consejos.map((c) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        '${c.$1.corto} · ${c.$2} ${c.$2 == 1 ? "rep" : "reps"}',
                        style: Tipografia.manrope(14, peso: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(c.$1.largo,
                        style: Tipografia.manrope(12.5, altura: 1.35)),
                  ],
                ),
              )),
        ],
      ),
    );
  }
  
  // --- Consejo principal de la serie (Fase K.5) ---
  Widget _consejoPrincipal(ReglaForma regla) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colores.acentoSuave,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_rounded, color: Colores.acento, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PARA TU PRÓXIMA SERIE',
                    style: Tipografia.manrope(11,
                        peso: FontWeight.w800, color: Colores.acentoTexto)),
                const SizedBox(height: 4),
                Text(regla.mensajeCorto,
                    style: Tipografia.sora(17,
                        peso: FontWeight.w700, altura: 1.2)),
                const SizedBox(height: 6),
                Text(regla.mensajeLargo,
                    style: Tipografia.manrope(13.5, altura: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Fila de error frecuente ---
  Widget _filaError(MapEntry<String, int> e, {bool ocultarConsejo = false}) {
    final veces = e.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: Componentes.tarjeta(radio: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colores.acentoSuave,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: Colores.acento, size: 20),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(embellecerError(e.key),
                      style: Tipografia.manrope(14, peso: FontWeight.w700)),
                  Text('$veces ${veces == 1 ? "vez" : "veces"} esta sesión',
                      style: Tipografia.manrope(12, color: Colores.suave)),
                  if (!ocultarConsejo && _consejo(e.key) != null) ...[
                    const SizedBox(height: 6),
                    Text(_consejo(e.key)!,
                        style: Tipografia.manrope(12.5, altura: 1.35)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tile cuadrado (número grande + etiqueta).
class _Tile extends StatelessWidget {
  final String valor;
  final String etiqueta;
  final Color color;
  const _Tile({
    required this.valor,
    required this.etiqueta,
    this.color = Colores.tinta,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: Componentes.tarjeta(radio: 16),
      child: Column(
        children: [
          Text(valor,
              style: Tipografia.sora(24, peso: FontWeight.w800, color: color)),
          const SizedBox(height: 2),
          Text(etiqueta,
              style: Tipografia.manrope(11.5,
                  peso: FontWeight.w600, color: Colores.suave)),
        ],
      ),
    );
  }
}