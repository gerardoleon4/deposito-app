/// Tipos de evento del WebSocket (docs/API.md, sección WebSocket).
abstract final class TiposEvento {
  static const conexionLista = 'conexion.lista';
  static const productoActualizado = 'producto.actualizado';
  static const productoEliminado = 'producto.eliminado';
  static const pedidoCreado = 'pedido.creado';
  static const pedidoAtendido = 'pedido.atendido';
  static const balanceEnvasesActualizado = 'envases.actualizado';
  static const ventaRegistrada = 'venta.registrada';
  static const ventaCancelada = 'venta.cancelada';
  static const ventaDevuelta = 'venta.devuelta';
  static const alertaNueva = 'alerta.nueva';

  /// Los eventos `caja.*` solo se mandan a la caja: traen montos.
  static const cajaAbierta = 'caja.abierta';
  static const cajaActualizada = 'caja.actualizada';
  static const cajaCerrada = 'caja.cerrada';

  /// Cambios en terminales (registro, conexión WS, desconexión o revocación).
  /// `terminalActualizada` solo se manda a la caja; `terminalRevocada` solo a
  /// la terminal desvinculada antes de cerrar su socket con código `4001`.
  static const terminalActualizada = 'terminal.actualizada';
  static const terminalRevocada = 'terminal.revocada';
}

/// Mensaje del servidor: `{ "tipo", "datos", "fecha" }`.
class Evento {
  const Evento({required this.tipo, required this.datos, required this.fecha});

  final String tipo;
  final Map<String, Object?> datos;

  /// ISO 8601 UTC.
  final String fecha;

  factory Evento.fromJson(Map<String, Object?> j) => Evento(
    tipo: j['tipo'] as String,
    datos: (j['datos'] as Map).cast<String, Object?>(),
    fecha: j['fecha'] as String,
  );

  Map<String, Object?> toJson() => {
    'tipo': tipo,
    'datos': datos,
    'fecha': fecha,
  };
}
