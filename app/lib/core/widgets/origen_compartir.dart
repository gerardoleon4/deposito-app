import 'package:flutter/material.dart';

/// Posición desde la que se abre la hoja de compartir en iPadOS.
///
/// Sin `bounds` / `sharePositionOrigin`, iPadOS lanza una excepción fatal de
/// `UIPopoverPresentationController`.
Rect origenCompartir(BuildContext context) {
  final size = MediaQuery.maybeSizeOf(context);
  final ancho = size?.width ?? 800;
  final alto = size?.height ?? 600;
  final box = context.findRenderObject() as RenderBox?;
  if (box != null && box.hasSize && box.size.width > 0 && box.size.height > 0) {
    final esPantallaCompleta =
        box.size.width >= ancho * 0.85 && box.size.height >= alto * 0.85;
    if (!esPantallaCompleta) {
      final pos = box.localToGlobal(Offset.zero);
      return pos & box.size;
    }
  }
  return Rect.fromCenter(
    center: Offset(ancho / 2, alto * 0.35),
    width: 40,
    height: 40,
  );
}
