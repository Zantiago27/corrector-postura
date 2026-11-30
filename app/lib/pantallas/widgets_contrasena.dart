// lib/pantallas/widgets_contrasena.dart
//
// Fase L.1 — Medidor de fuerza + lista de requisitos en vivo.
// Refleja las mismas reglas que el servidor (PoliticaContrasena).
// No depende solo del color: cada requisito tiene ícono ✓/○ y texto, y el
// medidor dice "Débil / Media / Fuerte".

import 'package:flutter/material.dart';

import '../config/tema.dart';
import '../core/politica_contrasena.dart';

class RequisitosContrasena extends StatelessWidget {
  final String contrasena;

  const RequisitosContrasena({super.key, required this.contrasena});

  @override
  Widget build(BuildContext context) {
    final fuerza = PoliticaContrasena.fuerza(contrasena);
    final (int nivel, String etiqueta, Color color) = switch (fuerza) {
      FuerzaContrasena.vacia => (0, '', Colores.linea),
      FuerzaContrasena.debil => (1, 'Débil', Colores.error),
      FuerzaContrasena.media => (2, 'Media', Colores.acento),
      FuerzaContrasena.fuerte => (3, 'Fuerte', Colores.ok),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 3; i++) ...[
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= nivel ? color : Colores.linea,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              if (i < 3) const SizedBox(width: 6),
            ],
            const SizedBox(width: 10),
            SizedBox(
              width: 48,
              child: Text(etiqueta,
                  textAlign: TextAlign.right,
                  style: Tipografia.manrope(12,
                      peso: FontWeight.w800,
                      color: nivel == 0 ? Colores.suave : color)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final r in PoliticaContrasena.requisitos)
          _fila(r.texto, r.cumple(contrasena)),
        if (contrasena.isNotEmpty && PoliticaContrasena.esComun(contrasena))
          _fila('Que no sea una contraseña común', false),
      ],
    );
  }

  Widget _fila(String texto, bool ok) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            size: 16,
            color: ok ? Colores.ok : Colores.suave,
          ),
          const SizedBox(width: 8),
          Text(texto,
              style: Tipografia.manrope(12.5,
                  peso: ok ? FontWeight.w700 : FontWeight.w500,
                  color: ok ? Colores.tinta : Colores.suave)),
        ],
      ),
    );
  }
}