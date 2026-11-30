// lib/pantallas/pantalla_codigo_correo.dart
//
// Fase L.2 / L.3 — "Revisa tu correo": se escribe el código de 6 dígitos
// que Supabase envía (plantilla con {{ .Token }}).
//
//   - registro:     confirma el correo de una cuenta nueva → entra a la app.
//   - recuperacion: valida el código de "olvidé mi contraseña" → pide la
//                   contraseña nueva.
//
// Trade-off elegido: código en vez de enlace mágico. El enlace exige
// deep links (intent-filter en Android + Redirect URLs en Supabase) y no
// funciona si el correo se abre en otro dispositivo; el código sí.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/tema.dart';
import '../core/mensajes_auth.dart';
import 'pantalla_nueva_contrasena.dart';

enum PropositoCodigo { registro, recuperacion }

class PantallaCodigoCorreo extends StatefulWidget {
  final String email;
  final PropositoCodigo proposito;

  /// true si hay que enviar un código nuevo al abrir (ej. intentó entrar
  /// con una cuenta sin confirmar).
  final bool enviarAlAbrir;

  const PantallaCodigoCorreo({
    super.key,
    required this.email,
    required this.proposito,
    this.enviarAlAbrir = false,
  });

  @override
  State<PantallaCodigoCorreo> createState() => _PantallaCodigoCorreoState();
}

class _PantallaCodigoCorreoState extends State<PantallaCodigoCorreo> {
  /// Supabase no envía otro correo al mismo usuario antes de 60 s.
  static const int _segundosEspera = 60;

  final _codigo = TextEditingController();
  final _auth = Supabase.instance.client.auth;

  bool _verificando = false;
  int _espera = 0;
  Timer? _temporizador;

  bool get _esRegistro => widget.proposito == PropositoCodigo.registro;

  @override
  void initState() {
    super.initState();
    if (widget.enviarAlAbrir) {
      _reenviar();
    } else {
      _empezarEspera(); // el correo acaba de enviarse
    }
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _codigo.dispose();
    super.dispose();
  }

  void _empezarEspera() {
    _temporizador?.cancel();
    _espera = _segundosEspera;
    _temporizador = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _espera--);
      if (_espera <= 0) t.cancel();
    });
    // Sin setState aquí: también se llama desde initState (aún no hay build).
  }

  Future<void> _reenviar() async {
    try {
      if (_esRegistro) {
        await _auth.resend(type: OtpType.signup, email: widget.email);
      } else {
        await _auth.resetPasswordForEmail(widget.email);
      }
      _mostrar('Te enviamos un código a ${widget.email}.');
      _empezarEspera();
      if (mounted) setState(() {}); // muestra la cuenta atrás
    } on AuthException catch (e) {
      _mostrar(mensajeAuth(e.code, e.message));
    } catch (e) {
      _mostrar('No se pudo enviar el código: $e');
    }
  }

  Future<void> _verificar() async {
    final codigo = _codigo.text.trim();
    if (!codigoValido(codigo)) {
      _mostrar('Escribe el código de 6 dígitos que llegó a tu correo.');
      return;
    }
    setState(() => _verificando = true);
    try {
      await _auth.verifyOTP(
        type: _esRegistro ? OtpType.signup : OtpType.recovery,
        email: widget.email,
        token: codigo,
      );
      if (!mounted) return;
      if (_esRegistro) {
        // Ya hay sesión: volvemos a la raíz y PortalAuth muestra el menú.
        Navigator.of(context).popUntil((ruta) => ruta.isFirst);
      } else {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => const PantallaNuevaContrasena()));
      }
    } on AuthException catch (e) {
      _mostrar(mensajeAuth(e.code, e.message));
    } catch (e) {
      _mostrar('Ocurrió un error: $e');
    } finally {
      if (mounted) setState(() => _verificando = false);
    }
  }

  void _mostrar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colores.fondoApp,
      appBar: AppBar(backgroundColor: Colores.fondoApp),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 8, 26, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                    color: Colores.acentoSuave, shape: BoxShape.circle),
                child: const Icon(Icons.mark_email_unread_rounded,
                    color: Colores.acento, size: 28),
              ),
              const SizedBox(height: 18),
              Text(_esRegistro ? 'Revisa tu correo' : 'Recupera tu contraseña',
                  style: Theme.of(context).textTheme.displayMedium),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  text: 'Te enviamos un código de 6 dígitos a ',
                  style: Tipografia.manrope(14, color: Colores.suave),
                  children: [
                    TextSpan(
                      text: widget.email,
                      style: Tipografia.manrope(14,
                          peso: FontWeight.w800, color: Colores.tinta),
                    ),
                    const TextSpan(
                        text: '. Si no lo ves, revisa la carpeta de spam.'),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              TextField(
                controller: _codigo,
                autofocus: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 8,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: Tipografia.sora(28, peso: FontWeight.w800)
                    .copyWith(letterSpacing: 8),
                decoration: const InputDecoration(
                  hintText: '······',
                  counterText: '',
                ),
                onSubmitted: (_) => _verificar(),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _verificando ? null : _verificar,
                child: _verificando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colores.sobreAcento),
                      )
                    : Text(_esRegistro ? 'Verificar y entrar' : 'Continuar'),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: _espera > 0 ? null : _reenviar,
                  style: TextButton.styleFrom(foregroundColor: Colores.acento),
                  child: Text(
                    _espera > 0
                        ? 'Reenviar código en $_espera s'
                        : 'Reenviar código',
                    style: Tipografia.manrope(14, peso: FontWeight.w700),
                  ),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(foregroundColor: Colores.suave),
                  child: Text('Usar otro correo',
                      style: Tipografia.manrope(13, peso: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}