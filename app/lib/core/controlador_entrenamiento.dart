import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../ejercicios/receta_ejercicio.dart';
import 'coach_entrenamiento.dart';
import 'medidor_meta.dart';
import 'motor_ejercicio.dart';
import '../ml/analizador_rep.dart';
import '../ml/modelo_rep.dart';

/// Estado de la sesión (Fase D: flujo manos libres).
///
///   preparando --(encuadrado y quieto 2 s)--> cuentaRegresiva
///   cuentaRegresiva --(3, 2, 1)--> entrenando
///   cuentaRegresiva --(sales de cuadro)--> preparando
///   entrenando --(fuera de cuadro > 3 s)--> pausado
///   pausado --(vuelves al cuadro)--> entrenando
///
/// El botón "Empezar" y el comando de voz saltan directo a entrenando.
enum EstadoSesion { preparando, cuentaRegresiva, entrenando, pausado }

/// Lógica de una sesión de entrenamiento, separada de la pantalla.
///
/// Reparto de responsabilidades:
///   - PantallaCamara: cámara, permisos, voz (TTS/STT) y dibujo.
///   - ControladorEntrenamiento (este archivo): estados de la sesión,
///     motor + coach, y los datos de la serie que luego se guardan.
///
/// Es Dart puro (sin Flutter): la pantalla le pasa cada pose y él devuelve
/// qué decir. Así la lógica se puede probar sin cámara.
class ControladorEntrenamiento {
  final RecetaEjercicio receta;
  final MotorEjercicio motor;
  late final CoachEntrenamiento coach;

  // --- Ajustes del flujo manos libres ---
  static const esperaAutoInicio = Duration(seconds: 2);
  static const segundosCuenta = 3;
  static const toleranciaCuenta = Duration(milliseconds: 700);
  static const esperaPausa = Duration(seconds: 3);

  ControladorEntrenamiento(this.receta, {DateTime? ahora})
      : motor = MotorEjercicio(receta),
        _inicio = ahora ?? DateTime.now() {
    coach = CoachEntrenamiento(
      esIsometrico: esIsometrico,
      mensajePosicion: receta.mensajePosicion,
      articulacionesDe: motor.articulacionesDe,
      tipoReal: motor.tipoReal,
    );
  }

  EstadoSesion _estado = EstadoSesion.preparando;
  bool _encuadreOk = false;
  EvaluacionFrame? _ultima;
  final List<RepeticionCompletada> _reps = [];
  DateTime _inicio;

  // Preparación y cuenta regresiva
  DateTime? _encuadradoDesde;
  DateTime? _cuentaDesde;
  DateTime? _perdidoEnCuentaDesde;
  int _ultimoNumeroDicho = 0;

  // Pausa automática
  DateTime? _sinCuerpoDesde;
  DateTime? _pausaDesde;
  Duration _tiempoPausado = Duration.zero;

  // Medidor en vivo (Fase K.3): lo más lejos que llegaste en la rep.
  double _mejorRep = 0;
  bool _enRep = false;

  // Consejos de IA (Fase M.6). null = apagado o sin modelo.
  AnalizadorRep? _analizador;

  // =========================================================================
  // LECTURA (para la UI y el guardado)
  // =========================================================================

  EstadoSesion get estado => _estado;
  bool get esIsometrico => receta.tipo == TipoEjercicio.isometrico;

  /// true desde que empieza la serie (incluye la pausa automática).
  bool get entrenando =>
      _estado == EstadoSesion.entrenando || _estado == EstadoSesion.pausado;
  bool get pausado => _estado == EstadoSesion.pausado;
  bool get enCuentaRegresiva => _estado == EstadoSesion.cuentaRegresiva;
  bool get encuadreOk => _encuadreOk;
  DateTime get inicio => _inicio;

  int get repsTotales => motor.repeticiones;
  int get repsCorrectas => motor.repsCorrectas;
  int get repsIncorrectas => motor.repsIncorrectas;
  double get segundos => motor.segundosMantenidos;
  List<RepeticionCompletada> get reps => List.unmodifiable(_reps);

  /// Fase M.6: activa los consejos de IA con este modelo (null = apagado).
  /// Se llama cuando el modelo termina de cargar (es asíncrono).
  void usarModelo(ModeloRep? modelo) {
    _analizador = modelo != null && modelo.ejercicio == receta.id
        ? AnalizadorRep(modelo)
        : null;
  }

  bool get usaIA => _analizador != null;

  /// Reps correctas con consejo de la IA.
  int get repsAPulir => _reps.where((r) => r.aPulir).length;

  /// Progreso (0..1) de los 2 s de espera antes de la cuenta regresiva.
  double progresoAutoInicio(DateTime ahora) {
    final desde = _encuadradoDesde;
    if (_estado != EstadoSesion.preparando || desde == null) return 0;
    final p = ahora.difference(desde).inMilliseconds /
        esperaAutoInicio.inMilliseconds;
    return p.clamp(0.0, 1.0);
  }

  /// Número que se muestra en la cuenta regresiva (3, 2, 1) o null.
  int? numeroCuenta(DateTime ahora) {
    final desde = _cuentaDesde;
    if (!enCuentaRegresiva || desde == null) return null;
    final restante = segundosCuenta - ahora.difference(desde).inSeconds;
    return restante.clamp(1, segundosCuenta);
  }

  /// Mensaje del banner de feedback.
  MensajeCoach mensaje(DateTime ahora) => coach.mensaje(ahora);

  /// Articulaciones a resaltar en el esqueleto.
  Set<PoseLandmarkType> resaltadas(DateTime ahora) =>
      _estado == EstadoSesion.entrenando
          ? coach.articulacionesResaltadas(ahora)
          : const {};

  /// Medidor en vivo (K.3): null si la receta no tiene meta, si no se ve
  /// el cuerpo o si no se está entrenando.
  EstadoMedidor? get medidor {
    final meta = receta.meta;
    final e = _ultima;
    if (meta == null || e == null || !e.enPosicion) return null;
    if (_estado != EstadoSesion.entrenando) return null;
    return EstadoMedidor(
      etiqueta: meta.etiqueta,
      actual: meta.progreso(e.valorPrincipal),
      mejorRep: _mejorRep,
    );
  }

  /// Guarda hasta dónde llegaste; al empezar otra rep, la marca se reinicia.
  void _actualizarMedidor(EvaluacionFrame e) {
    final meta = receta.meta;
    if (meta == null || !e.enPosicion) return;
    final enMovimiento = e.fase != FaseMovimiento.reposo;
    if (enMovimiento && !_enRep) _mejorRep = 0; // empieza una rep nueva
    _enRep = enMovimiento;
    if (enMovimiento) {
      final p = meta.progreso(e.valorPrincipal);
      if (p > _mejorRep) _mejorRep = p;
    }
  }

  /// Flechas de corrección (K.2), solo mientras se entrena.
  Map<PoseLandmarkType, DireccionCorreccion> flechas(DateTime ahora) =>
      _estado == EstadoSesion.entrenando ? coach.flechas(ahora) : const {};

  /// Color del esqueleto: verde si todo va bien; si no, neutro (K.1).
  bool formaCorrecta(DateTime ahora) {
    final e = _ultima;
    if (_estado != EstadoSesion.entrenando || e == null) return true;
    return e.enPosicion && e.formaCorrecta && resaltadas(ahora).isEmpty;
  }

  /// Duración que se guarda: tiempo en posición (isométricos) o tiempo
  /// real de entrenamiento SIN contar las pausas.
  int duracionSegundos(DateTime ahora) {
    if (esIsometrico) return segundos.round();
    final pausaEnCurso =
        _pausaDesde == null ? Duration.zero : ahora.difference(_pausaDesde!);
    final activo = ahora.difference(_inicio) - _tiempoPausado - pausaEnCurso;
    return activo.isNegative ? 0 : activo.inSeconds;
  }

  // =========================================================================
  // ENTRADA
  // =========================================================================

  /// Procesa la pose de un frame ([pose] = null si ML Kit no vio a nadie).
  /// Devuelve lo que habría que decir en voz alta (o null).
  Anuncio? procesar(Pose? pose, DateTime ahora) {
    return switch (_estado) {
      EstadoSesion.preparando => _procesarPreparacion(pose, ahora),
      EstadoSesion.cuentaRegresiva => _procesarCuenta(pose, ahora),
      EstadoSesion.entrenando ||
      EstadoSesion.pausado =>
        _procesarEntrenamiento(pose, ahora),
    };
  }

  /// Botón "Empezar" o comando de voz: empieza YA (sin cuenta regresiva).
  /// Devuelve false si el cuerpo aún no está encuadrado.
  bool empezar(DateTime ahora) {
    if (!_encuadreOk || entrenando) return false;
    _iniciarEntrenamiento(ahora);
    return true;
  }

  /// Empieza la serie de cero (botón reiniciar).
  void reiniciarSerie(DateTime ahora) {
    motor.reiniciar();
    coach.reiniciar();
    _reps.clear();
    _ultima = null;
    _mejorRep = 0;
    _enRep = false;
    _inicio = ahora;
    _tiempoPausado = Duration.zero;
    _pausaDesde = null;
    _sinCuerpoDesde = null;
    if (_estado == EstadoSesion.pausado) _estado = EstadoSesion.entrenando;
  }

  /// Pausa técnica (cambio de cámara, app en segundo plano).
  void pausar() => motor.pausar();

  /// M.6: el modelo solo opina sobre reps que las reglas dieron por buenas.
  /// Nunca la vuelve incorrecta: como mucho le agrega un consejo.
  RepeticionCompletada _analizarConIA(RepeticionCompletada rep) {
    final analizador = _analizador;
    ConsejoIA? consejo;
    if (analizador != null && rep.esCorrecta) {
      try {
        consejo = analizador.analizar(rep.frames, rep.ladoIzquierdo);
      } catch (_) {
        consejo = null; // ante cualquier fallo, la app sigue solo con reglas
      }
    }
    return rep.analizada(consejo);
  }

  // =========================================================================
  // ESTADOS
  // =========================================================================

  /// "Prepárate": espera a que el cuerpo esté encuadrado y quieto 2 s.
  Anuncio? _procesarPreparacion(Pose? pose, DateTime ahora) {
    _encuadreOk = pose != null && motor.cuerpoEncuadrado(pose);
    if (!_encuadreOk) {
      _encuadradoDesde = null;
      return null;
    }
    final desde = _encuadradoDesde ??= ahora;
    if (ahora.difference(desde) < esperaAutoInicio) return null;

    // Arranca la cuenta regresiva.
    _estado = EstadoSesion.cuentaRegresiva;
    _cuentaDesde = ahora;
    _perdidoEnCuentaDesde = null;
    _ultimoNumeroDicho = segundosCuenta;
    return const Anuncio('$segundosCuenta', prioritario: true);
  }

  /// Cuenta regresiva 3-2-1. Se cancela si sales de cuadro.
  Anuncio? _procesarCuenta(Pose? pose, DateTime ahora) {
    _encuadreOk = pose != null && motor.cuerpoEncuadrado(pose);
    if (!_encuadreOk) {
      final perdido = _perdidoEnCuentaDesde ??= ahora;
      if (ahora.difference(perdido) > toleranciaCuenta) {
        _estado = EstadoSesion.preparando;
        _encuadradoDesde = null;
        _cuentaDesde = null;
        return const Anuncio('Vuelve a colocarte', prioritario: true);
      }
    } else {
      _perdidoEnCuentaDesde = null;
    }

    final transcurrido = ahora.difference(_cuentaDesde!);
    if (transcurrido >= const Duration(seconds: segundosCuenta)) {
      _iniciarEntrenamiento(ahora);
      return const Anuncio('¡Vamos!', prioritario: true);
    }
    final numero = segundosCuenta - transcurrido.inSeconds;
    if (numero < _ultimoNumeroDicho) {
      _ultimoNumeroDicho = numero;
      return Anuncio('$numero', prioritario: true);
    }
    return null;
  }

  void _iniciarEntrenamiento(DateTime ahora) {
    reiniciarSerie(ahora);
    _estado = EstadoSesion.entrenando;
    _cuentaDesde = null;
  }

  /// Entrenando (y pausa automática si sales de cuadro más de 3 s).
  Anuncio? _procesarEntrenamiento(Pose? pose, DateTime ahora) {
    final e = pose == null ? null : motor.evaluar(pose, instante: ahora);

    if (e == null) {
      // No se ven los puntos necesarios: no se cuenta ni se corrige.
      motor.pausar();
      _ultima = null;
      coach.sinCuerpo(ahora); // solo para el banner; la voz la manejamos aquí
      if (_estado == EstadoSesion.entrenando) {
        final desde = _sinCuerpoDesde ??= ahora;
        if (ahora.difference(desde) >= esperaPausa) {
          _estado = EstadoSesion.pausado;
          _pausaDesde = desde; // la pausa cuenta desde que saliste
          return const Anuncio('Pausa. Vuelve al cuadro para seguir');
        }
      }
      return null;
    }

    // Se te ve otra vez.
    _sinCuerpoDesde = null;
    Anuncio? reanudacion;
    if (_estado == EstadoSesion.pausado) {
      _tiempoPausado += ahora.difference(_pausaDesde!);
      _pausaDesde = null;
      _estado = EstadoSesion.entrenando;
      reanudacion = const Anuncio('¡Seguimos!', prioritario: true);
    }

    _ultima = e;
    _actualizarMedidor(e); // K.3
    var evaluacion = e;
    final rep = e.repCompletada;
    if (rep != null) {
      final analizada = _analizarConIA(rep); // M.6
      evaluacion = e.conRep(analizada);
      _reps.add(analizada);
    }
    final anuncio = coach.procesar(evaluacion, ahora);
    return reanudacion ?? anuncio;
  }
}