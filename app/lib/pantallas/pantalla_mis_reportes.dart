// lib/pantallas/pantalla_mis_reportes.dart
//
// Fase N.2: lista de reportes del usuario con su estado (Abierto / Listo)
// y la respuesta del equipo. Desliza hacia abajo para actualizar.

import 'package:flutter/material.dart';

import '../config/tema.dart';
import '../servicios/servicio_reportes.dart';
import 'pantalla_reportar.dart';

class PantallaMisReportes extends StatefulWidget {
  const PantallaMisReportes({super.key});

  @override
  State<PantallaMisReportes> createState() => _PantallaMisReportesState();
}

class _PantallaMisReportesState extends State<PantallaMisReportes> {
  final _servicio = ServicioReportes();

  List<Reporte> _reportes = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final lista = await _servicio.misReportes();
      if (!mounted) return;
      setState(() {
        _reportes = lista;
        _error = null;
        _cargando = false;
      });
    } on ErrorReporte catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _cargando = false;
      });
    }
  }

  Future<void> _nuevoReporte() async {
    final enviado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PantallaReportar()),
    );
    if (enviado != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('¡Gracias! Recibimos tu reporte.')));
    setState(() => _cargando = true);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colores.fondoApp,
      appBar: AppBar(
        backgroundColor: Colores.fondoApp,
        title:
            Text('Mis reportes', style: Theme.of(context).textTheme.titleLarge),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _nuevoReporte,
        backgroundColor: Colores.acento,
        foregroundColor: Colores.sobreAcento,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo reporte'),
      ),
      body: _cargando
          ? const Center(
              child: CircularProgressIndicator(color: Colores.acento))
          : RefreshIndicator(
              color: Colores.acento,
              onRefresh: _cargar,
              child: _contenido(),
            ),
    );
  }

  Widget _contenido() {
    // Siempre un ListView para que "deslizar para actualizar" funcione
    // también en los estados de error y vacío.
    if (_error != null) {
      return _mensajeCentrado(
        icono: Icons.wifi_off_rounded,
        titulo: 'No pudimos cargar tus reportes',
        texto: '$_error\nDesliza hacia abajo para reintentar.',
      );
    }
    if (_reportes.isEmpty) {
      return _mensajeCentrado(
        icono: Icons.check_circle_outline_rounded,
        titulo: 'Aún no has enviado reportes',
        texto: 'Si algo no funciona bien, toca "Nuevo reporte" y cuéntanos.',
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          Medidas.paddingPantalla, 8, Medidas.paddingPantalla, 96),
      itemCount: _reportes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => _tarjetaReporte(_reportes[i]),
    );
  }

  Widget _mensajeCentrado(
      {required IconData icono, required String titulo, required String texto}) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
          horizontal: Medidas.paddingPantalla, vertical: 80),
      children: [
        Icon(icono, size: 48, color: Colores.suave),
        const SizedBox(height: 14),
        Text(titulo,
            textAlign: TextAlign.center,
            style: Tipografia.sora(17, peso: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(texto,
            textAlign: TextAlign.center,
            style: Tipografia.manrope(13.5, color: Colores.suave, altura: 1.4)),
      ],
    );
  }

  Widget _tarjetaReporte(Reporte r) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: Componentes.tarjeta(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(r.categoria.etiqueta,
                    style: Tipografia.sora(15.5, peso: FontWeight.w700)),
              ),
              _chipEstado(r),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            r.ejercicioId == null
                ? ServicioReportes.fechaCorta(r.creado)
                : '${ServicioReportes.fechaCorta(r.creado)} · '
                    '${nombreDeEjercicio(r.ejercicioId!)}',
            style: Tipografia.manrope(12, color: Colores.suave),
          ),
          const SizedBox(height: 10),
          Text(r.descripcion,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: Tipografia.manrope(13.5, altura: 1.4)),
          if (r.notaAdmin != null) ...[
            const SizedBox(height: 12),
            _respuestaEquipo(r),
          ] else if (r.estaListo) ...[
            const SizedBox(height: 10),
            Text('Lo revisamos y quedó resuelto. ¡Gracias por avisar!',
                style: Tipografia.manrope(12.5,
                    peso: FontWeight.w600, color: Colores.ok)),
          ],
        ],
      ),
    );
  }

  Widget _chipEstado(Reporte r) {
    return r.estaListo
        ? Componentes.chip('Listo',
            fondo: Colores.ok.withValues(alpha: 0.12), color: Colores.ok)
        : Componentes.chip('Abierto',
            fondo: Colores.acentoSuave, color: Colores.acentoTexto);
  }

  Widget _respuestaEquipo(Reporte r) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colores.fondoApp,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colores.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.support_agent_rounded,
                  size: 18, color: Colores.acento),
              const SizedBox(width: 6),
              Text('Respuesta del equipo',
                  style: Tipografia.manrope(12.5, peso: FontWeight.w800)),
              if (r.resuelto != null) ...[
                const Spacer(),
                Text(ServicioReportes.fechaCorta(r.resuelto!),
                    style: Tipografia.manrope(11.5, color: Colores.suave)),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(r.notaAdmin!,
              style: Tipografia.manrope(13, color: Colores.suave, altura: 1.4)),
        ],
      ),
    );
  }
}