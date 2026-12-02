// lib/pantallas/pantalla_reportar.dart
//
// Fase N.2: formulario "Reportar un problema".
// Al enviarse correctamente se cierra devolviendo `true`; quien la abrió
// muestra el mensaje de agradecimiento.

import 'package:flutter/material.dart';

import '../config/tema.dart';
import '../ejercicios/receta_ejercicio.dart';
import '../ejercicios/sentadilla.dart';
import '../ejercicios/curl_biceps.dart';
import '../ejercicios/plancha.dart';
import '../ejercicios/flexiones.dart';
import '../ejercicios/jumping_jacks.dart';
import '../servicios/servicio_reportes.dart';

/// Ejercicios que se pueden asociar a un reporte.
final List<RecetaEjercicio> ejerciciosReportables = [
  recetaSentadilla,
  recetaFlexiones,
  recetaCurl,
  recetaPlancha,
  recetaJumpingJacks,
];

/// Nombre visible de un ejercicio a partir de su id ('squat' -> 'Sentadilla').
String nombreDeEjercicio(String id) {
  for (final e in ejerciciosReportables) {
    if (e.id == id) return e.nombre;
  }
  return id;
}

class PantallaReportar extends StatefulWidget {
  /// Ejercicio preseleccionado (por ejemplo, si se abre desde el resumen).
  final String? ejercicioInicial;

  const PantallaReportar({super.key, this.ejercicioInicial});

  @override
  State<PantallaReportar> createState() => _PantallaReportarState();
}

class _PantallaReportarState extends State<PantallaReportar> {
  final _servicio = ServicioReportes();
  final _descripcion = TextEditingController();

  CategoriaReporte? _categoria;
  String? _ejercicioId;
  bool _incluirDatos = true;
  Map<String, dynamic> _datos = const {};
  bool _enviando = false;
  bool _intentoEnviar = false; // los errores solo aparecen tras intentar
  String? _errorGeneral;

  @override
  void initState() {
    super.initState();
    _ejercicioId = widget.ejercicioInicial;
    _descripcion.addListener(_alEscribir);
    _cargarDatos();
  }

  @override
  void dispose() {
    _descripcion.removeListener(_alEscribir);
    _descripcion.dispose();
    super.dispose();
  }

  void _alEscribir() {
    // Refresca el aviso de "mínimo 10 caracteres" mientras corrige.
    if (_intentoEnviar) setState(() {});
  }

  Future<void> _cargarDatos() async {
    final d = await ServicioReportes.datosTecnicos();
    if (!mounted) return;
    setState(() => _datos = d);
  }

  String? get _errorCategoria => _intentoEnviar && _categoria == null
      ? 'Elige qué tipo de problema es.'
      : null;

  String? get _errorDescripcion => _intentoEnviar
      ? ServicioReportes.validarDescripcion(_descripcion.text)
      : null;

  Future<void> _enviar() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _intentoEnviar = true;
      _errorGeneral = null;
    });
    if (_categoria == null ||
        ServicioReportes.validarDescripcion(_descripcion.text) != null) {
      return;
    }

    setState(() => _enviando = true);
    try {
      var datos = const <String, dynamic>{};
      if (_incluirDatos) {
        datos = _datos.isEmpty ? await ServicioReportes.datosTecnicos() : _datos;
      }
      await _servicio.enviar(
        categoria: _categoria!,
        descripcion: _descripcion.text,
        ejercicioId: _ejercicioId,
        datosTecnicos: datos,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ErrorReporte catch (e) {
      if (!mounted) return;
      setState(() {
        _errorGeneral = e.mensaje;
        _enviando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colores.fondoApp,
      appBar: AppBar(
        backgroundColor: Colores.fondoApp,
        title: Text('Reportar un problema',
            style: Theme.of(context).textTheme.titleLarge),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Medidas.paddingPantalla, 8, Medidas.paddingPantalla, 32),
        children: [
          Text(
            'Cuéntanos qué falló y lo revisaremos. Podrás ver la respuesta '
            'en "Mis reportes".',
            style: Tipografia.manrope(13.5, color: Colores.suave, altura: 1.4),
          ),
          const SizedBox(height: 20),
          _seccionCategoria(),
          const SizedBox(height: 16),
          _seccionEjercicio(),
          const SizedBox(height: 16),
          _seccionDescripcion(),
          const SizedBox(height: 16),
          _seccionDatos(),
          const SizedBox(height: 20),
          if (_errorGeneral != null) ...[
            _avisoError(_errorGeneral!),
            const SizedBox(height: 12),
          ],
          FilledButton.icon(
            onPressed: _enviando ? null : _enviar,
            icon: _enviando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colores.sobreAcento),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(_enviando ? 'Enviando...' : 'Enviar reporte'),
          ),
        ],
      ),
    );
  }

  // --- Tipo de problema ---
  Widget _seccionCategoria() {
    return _tarjeta(
      titulo: '¿Qué pasó?',
      hijos: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: CategoriaReporte.values
              .map((c) => _chip(c.etiqueta, _categoria == c,
                  () => setState(() => _categoria = c)))
              .toList(),
        ),
        if (_categoria != null) ...[
          const SizedBox(height: 10),
          Text(_categoria!.ayuda,
              style: Tipografia.manrope(12.5, color: Colores.suave)),
        ],
        if (_errorCategoria != null) ...[
          const SizedBox(height: 8),
          Text(_errorCategoria!,
              style: Tipografia.manrope(12.5,
                  peso: FontWeight.w700, color: Colores.error)),
        ],
      ],
    );
  }

  // --- Ejercicio (opcional) ---
  Widget _seccionEjercicio() {
    return _tarjeta(
      titulo: '¿En qué ejercicio? (opcional)',
      hijos: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chip('Ninguno', _ejercicioId == null,
                () => setState(() => _ejercicioId = null)),
            ...ejerciciosReportables.map((e) => _chip(e.nombre,
                _ejercicioId == e.id, () => setState(() => _ejercicioId = e.id))),
          ],
        ),
      ],
    );
  }

  // --- Descripción ---
  Widget _seccionDescripcion() {
    return _tarjeta(
      titulo: 'Descríbelo',
      hijos: [
        TextField(
          controller: _descripcion,
          enabled: !_enviando,
          minLines: 4,
          maxLines: 8,
          maxLength: ServicioReportes.maxCaracteres,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Qué estabas haciendo, qué esperabas y qué pasó.\n'
                'Ej.: "En la 3.ª sentadilla bajé bien y no la contó."',
            errorText: _errorDescripcion,
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }

  // --- Datos técnicos (transparencia: se ve exactamente qué se envía) ---
  Widget _seccionDatos() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      decoration: Componentes.tarjeta(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: Colores.acento,
            title: Text('Incluir datos técnicos',
                style: Tipografia.manrope(14, peso: FontWeight.w700)),
            subtitle: Text(
              'Nos ayudan a reproducir la falla. Nunca se envían videos, '
              'fotos ni audio.',
              style: Tipografia.manrope(12.5, color: Colores.suave),
            ),
            value: _incluirDatos,
            onChanged: _enviando ? null : (v) => setState(() => _incluirDatos = v),
          ),
          if (_incluirDatos && _datos.isNotEmpty) ...[
            const Divider(color: Colores.linea),
            const SizedBox(height: 4),
            Text('Se enviará:',
                style: Tipografia.manrope(12,
                    peso: FontWeight.w800, color: Colores.suave)),
            const SizedBox(height: 4),
            Text(
              _datos.entries
                  .map((e) => '• ${_etiquetaDato(e.key)}: ${_valorDato(e.value)}')
                  .join('\n'),
              style: Tipografia.manrope(12.5, color: Colores.suave, altura: 1.5),
            ),
          ],
        ],
      ),
    );
  }

  String _etiquetaDato(String clave) {
    switch (clave) {
      case 'app':
        return 'Versión de la app';
      case 'dispositivo':
        return 'Teléfono';
      case 'android':
        return 'Android';
      case 'ios':
        return 'iOS';
      case 'sdk':
        return 'Nivel de API';
      case 'modo_rendimiento':
        return 'Modo rendimiento';
      case 'modo_diagnostico':
        return 'Modo diagnóstico';
      default:
        return clave;
    }
  }

  String _valorDato(Object? v) {
    if (v is bool) return v ? 'Activado' : 'Desactivado';
    return '$v';
  }

  // --- Piezas reutilizables ---
  Widget _tarjeta({required String titulo, required List<Widget> hijos}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: Componentes.tarjeta(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: Tipografia.manrope(14, peso: FontWeight.w700)),
          const SizedBox(height: 12),
          ...hijos,
        ],
      ),
    );
  }

  Widget _chip(String texto, bool seleccionado, VoidCallback alTocar) {
    return ChoiceChip(
      label: Text(texto),
      selected: seleccionado,
      showCheckmark: false,
      onSelected: _enviando ? null : (_) => alTocar(),
      backgroundColor: Colores.tarjeta,
      selectedColor: Colores.acentoSuave,
      side: BorderSide(color: seleccionado ? Colores.acento : Colores.linea),
      labelStyle: Tipografia.manrope(13,
          peso: FontWeight.w700,
          color: seleccionado ? Colores.acentoTexto : Colores.suave),
    );
  }

  Widget _avisoError(String mensaje) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colores.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colores.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              color: Colores.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(mensaje,
                style: Tipografia.manrope(13,
                    peso: FontWeight.w600, color: Colores.error)),
          ),
        ],
      ),
    );
  }
}