// lib/pantallas/pantalla_nueva_contrasena.dart
//
// Fase L.3 — Elegir una contraseña nueva tras validar el código de
// recuperación. En este punto el usuario ya tiene sesión (la abrió el
// código), así que basta con auth.updateUser.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/tema.dart';
import '../core/mensajes_auth.dart';
import '../core/politica_contrasena.dart';
import 'widgets_contrasena.dart';

class PantallaNuevaContrasena extends StatefulWidget {
  const PantallaNuevaContrasena({super.key});

  @override
  State<PantallaNuevaContrasena> createState() =>
      _PantallaNuevaContrasenaState();
}

class _PantallaNuevaContrasenaState extends State<PantallaNuevaContrasena> {
  final _pass = TextEditingController();
  final _repetir = TextEditingController();
  bool _guardando = false;
  bool _ver = false;

  @override
  void dispose() {
    _pass.dispose();
    _repetir.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final pass = _pass.text;
    final error = PoliticaContrasena.error(pass);
    if (error != null) {
      _mostrar(error);
      return;
    }
    if (pass != _repetir.text) {
      _mostrar('Las contraseñas no coinciden.');
      return;
    }
    setState(() => _guardando = true);
    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(password: pass));
      if (!mounted) return;
      _mostrar('¡Listo! Tu contraseña se actualizó.');
      Navigator.of(context).popUntil((ruta) => ruta.isFirst);
    } on AuthException catch (e) {
      _mostrar(mensajeAuth(e.code, e.message));
    } catch (e) {
      _mostrar('Ocurrió un error: $e');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  void _mostrar(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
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
              Text('Nueva contraseña',
                  style: Theme.of(context).textTheme.displayMedium),
              const SizedBox(height: 8),
              Text('Elige una contraseña segura que no hayas usado antes.',
                  style: Tipografia.manrope(14, color: Colores.suave)),
              const SizedBox(height: 26),
              TextField(
                controller: _pass,
                obscureText: !_ver,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Nueva contraseña',
                  prefixIcon: const Icon(Icons.lock_outline_rounded,
                      color: Colores.suave, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(
                        _ver
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        color: Colores.suave,
                        size: 20),
                    onPressed: () => setState(() => _ver = !_ver),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              RequisitosContrasena(contrasena: _pass.text),
              const SizedBox(height: 14),
              TextField(
                controller: _repetir,
                obscureText: !_ver,
                decoration: const InputDecoration(
                  hintText: 'Repite la contraseña',
                  prefixIcon: Icon(Icons.lock_reset_rounded,
                      color: Colores.suave, size: 20),
                ),
                onSubmitted: (_) => _guardar(),
              ),
              const SizedBox(height: 26),
              FilledButton(
                onPressed: _guardando ? null : _guardar,
                child: _guardando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colores.sobreAcento),
                      )
                    : const Text('Guardar contraseña'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}