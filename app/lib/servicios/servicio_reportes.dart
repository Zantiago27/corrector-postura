// lib/servicios/servicio_reportes.dart
//
// Fase N.2: reportes de fallas (tickets) que los usuarios envían desde la app.
//
//   - Se guardan en la tabla `tickets` de Supabase (ver fase_n_tickets.sql).
//   - La seguridad la pone la base: el user_id, el correo y el estado los
//     fija el servidor; desde aquí solo se mandan categoría, descripción,
//     ejercicio y datos técnicos.
//   - Sin conexión NO se encola (a diferencia de las sesiones): el usuario
//     está mirando la pantalla, así que mostramos el error y conserva su texto.

import 'dart:async';
import 'dart:io' show Platform, SocketException;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'servicio_ajustes.dart';

/// Tipo de problema. El [id] debe coincidir con el CHECK de la tabla.
enum CategoriaReporte {
  conteo('conteo', 'Conteo de reps',
      'No contó una repetición, contó de más o marcó mal tu forma.'),
  camara('camara', 'Cámara',
      'No te detecta, se ve negra, va lenta o el esqueleto no calza.'),
  voz('voz', 'Voz o sonido',
      'El entrenador no habla, se corta o los comandos de voz no responden.'),
  cierre('cierre', 'La app se cierra',
      'Se cerró sola, se quedó congelada o no abre.'),
  cuenta('cuenta', 'Cuenta o login',
      'Problemas para entrar, con el código del correo o la contraseña.'),
  otro('otro', 'Otro', 'Cualquier otra cosa que no funcione como esperabas.');

  const CategoriaReporte(this.id, this.etiqueta, this.ayuda);

  final String id;
  final String etiqueta;
  final String ayuda;

  static CategoriaReporte desdeId(String? id) =>
      values.firstWhere((c) => c.id == id, orElse: () => otro);
}

enum EstadoReporte { abierto, listo }

/// Un reporte tal como lo ve su autor en "Mis reportes".
class Reporte {
  final String id;
  final CategoriaReporte categoria;
  final String descripcion;
  final String? ejercicioId;
  final EstadoReporte estado;
  final String? notaAdmin;
  final DateTime creado; // hora local
  final DateTime? resuelto; // hora local

  const Reporte({
    required this.id,
    required this.categoria,
    required this.descripcion,
    required this.ejercicioId,
    required this.estado,
    required this.notaAdmin,
    required this.creado,
    required this.resuelto,
  });

  bool get estaListo => estado == EstadoReporte.listo;

  factory Reporte.desdeMapa(Map<String, dynamic> m) {
    final resuelto = m['resuelto_en'] as String?;
    final nota = (m['nota_admin'] as String?)?.trim();
    return Reporte(
      id: m['id'] as String,
      categoria: CategoriaReporte.desdeId(m['categoria'] as String?),
      descripcion: (m['descripcion'] as String?) ?? '',
      ejercicioId: m['ejercicio_id'] as String?,
      estado: m['estado'] == 'listo' ? EstadoReporte.listo : EstadoReporte.abierto,
      notaAdmin: (nota == null || nota.isEmpty) ? null : nota,
      creado: DateTime.parse(m['creado_en'] as String).toLocal(),
      resuelto: resuelto == null ? null : DateTime.parse(resuelto).toLocal(),
    );
  }
}

/// Error con un mensaje listo para mostrar al usuario.
class ErrorReporte implements Exception {
  final String mensaje;
  const ErrorReporte(this.mensaje);

  @override
  String toString() => mensaje;
}

class ServicioReportes {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const minCaracteres = 10;
  static const maxCaracteres = 2000;
  static const _tiempoMaximo = Duration(seconds: 10);
  static const _columnas = 'id, categoria, descripcion, ejercicio_id, estado, '
      'nota_admin, creado_en, resuelto_en';

  // ---------------------------------------------------------------------------
  // Lógica pura (con tests)
  // ---------------------------------------------------------------------------

  /// null si la descripción es válida; si no, el mensaje a mostrar.
  static String? validarDescripcion(String texto) {
    final largo = texto.trim().length;
    if (largo < minCaracteres) {
      return 'Cuéntanos un poco más (mínimo $minCaracteres caracteres).';
    }
    if (largo > maxCaracteres) {
      return 'Máximo $maxCaracteres caracteres.';
    }
    return null;
  }

  /// Traduce cualquier error de envío/lectura a un mensaje para el usuario.
  static String mensajeDeError(Object e) {
    if (e is ErrorReporte) return e.mensaje;
    if (e is PostgrestException) {
      if (e.message.contains('demasiados_reportes')) {
        return 'Enviaste varios reportes seguidos. Espera un rato e '
            'inténtalo de nuevo.';
      }
      if (e.code == '23514') {
        return 'Revisa la descripción: debe tener entre $minCaracteres y '
            '$maxCaracteres caracteres.';
      }
      if (e.code == '42501' || e.code == 'PGRST301' || e.code == '28000') {
        return 'Tu sesión expiró. Cierra sesión y vuelve a entrar.';
      }
    }
    if (e is TimeoutException || e is SocketException) {
      return 'No hay conexión. Revisa tu internet e inténtalo de nuevo.';
    }
    return 'No se pudo completar. Revisa tu conexión e inténtalo de nuevo.';
  }

  /// "05/12/2026 14:07" (hora local).
  static String fechaCorta(DateTime f) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}';
  }

  // ---------------------------------------------------------------------------
  // Datos técnicos (el usuario puede ver y desactivar lo que se envía)
  // ---------------------------------------------------------------------------

  /// Modelo del teléfono, sistema, versión de la app y modo rendimiento.
  /// Nunca lanza error: lo que no se pueda leer, simplemente no se incluye.
  static Future<Map<String, dynamic>> datosTecnicos() async {
    final datos = <String, dynamic>{};

    try {
      final p = await PackageInfo.fromPlatform();
      datos['app'] = '${p.version}+${p.buildNumber}';
    } catch (e) {
      debugPrint('Sin versión de la app: $e');
    }

    if (!kIsWeb) {
      try {
        final info = DeviceInfoPlugin();
        if (Platform.isAndroid) {
          final a = await info.androidInfo;
          datos['dispositivo'] = '${a.manufacturer} ${a.model}';
          datos['android'] = a.version.release;
          datos['sdk'] = a.version.sdkInt;
        } else if (Platform.isIOS) {
          final i = await info.iosInfo;
          datos['dispositivo'] = i.utsname.machine;
          datos['ios'] = i.systemVersion;
        }
      } catch (e) {
        debugPrint('Sin datos del dispositivo: $e');
      }
    }

    try {
      final a = await ServicioAjustes.cargar();
      datos['modo_rendimiento'] = a.calidadReducida;
      datos['modo_diagnostico'] = a.modoDiagnostico;
    } catch (e) {
      debugPrint('Sin ajustes: $e');
    }

    return datos;
  }

  // ---------------------------------------------------------------------------
  // Supabase
  // ---------------------------------------------------------------------------

  /// Envía un reporte. Lanza [ErrorReporte] con un mensaje para el usuario.
  Future<void> enviar({
    required CategoriaReporte categoria,
    required String descripcion,
    String? ejercicioId,
    Map<String, dynamic> datosTecnicos = const {},
  }) async {
    final invalida = validarDescripcion(descripcion);
    if (invalida != null) throw ErrorReporte(invalida);
    if (_supabase.auth.currentUser == null) {
      throw const ErrorReporte('Inicia sesión para enviar un reporte.');
    }

    try {
      await _supabase.from('tickets').insert({
        'categoria': categoria.id,
        'descripcion': descripcion.trim(),
        'ejercicio_id': ejercicioId,
        'datos_tecnicos': datosTecnicos,
      }).timeout(_tiempoMaximo);
    } catch (e) {
      debugPrint('No se pudo enviar el reporte: $e');
      throw ErrorReporte(mensajeDeError(e));
    }
  }

  /// Reportes del usuario actual, del más reciente al más antiguo.
  ///
  /// Filtramos por user_id aunque RLS ya lo haga: si un administrador usa la
  /// app, RLS le dejaría ver los de todos, y aquí solo queremos los suyos.
  Future<List<Reporte>> misReportes() async {
    final usuario = _supabase.auth.currentUser;
    if (usuario == null) return [];
    try {
      final filas = await _supabase
          .from('tickets')
          .select(_columnas)
          .eq('user_id', usuario.id)
          .order('creado_en', ascending: false)
          .limit(50)
          .timeout(_tiempoMaximo);
      return (filas as List)
          .map((f) => Reporte.desdeMapa(f as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('No se pudieron leer los reportes: $e');
      throw ErrorReporte(mensajeDeError(e));
    }
  }
}