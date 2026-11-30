import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tema/colores.dart';
import '../../../core/api/fallo_api.dart';
import '../../../core/api/pedido.dart';
import '../../../core/api/proveedores.dart';
import '../../../core/config/configuracion.dart';
import '../../../core/formato/formato.dart';
import '../../../core/widgets/estados.dart';
import '../../../core/widgets/ilustracion_producto.dart';
import '../../pedidos/estado/pedidos_provider.dart';
import '../estado/pedido_borrador.dart';

/// Arma el pedido del cliente y lo manda a la caja para cobrarlo.
class PantallaPedido extends ConsumerStatefulWidget {
  const PantallaPedido({super.key});

  @override
  ConsumerState<PantallaPedido> createState() => _PantallaPedidoState();
}

class _PantallaPedidoState extends ConsumerState<PantallaPedido> {
  final _nota = TextEditingController();
  String? _error;
  var _enviando = false;

  @override
  void dispose() {
    _nota.dispose();
    super.dispose();
  }

  Future<void> _enviar(PedidoBorrador pedido) async {
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final api = await ref.read(apiProvider.future);
      await api.crearPedido(
        lineas: [for (final l in pedido.lineas) l.linea],
        nota: _nota.text.trim().isEmpty ? null : _nota.text.trim(),
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ref.read(pedidoBorradorProvider.notifier).vaciar();
      ref.invalidate(pedidosPendientesProvider);
      _nota.clear();
      avisar(context, 'Pedido enviado a la caja');
      context.go('/terminal/escanear');
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _error = mensajeDeError(e);
      });
    }
  }

  Future<void> _vaciar() async {
    final ok = await confirmar(
      context,
      titulo: '¿Vaciar el pedido?',
      mensaje: 'Se quitarán todos los productos que agregaste al borrador.',
      accion: 'Vaciar',
      peligrosa: true,
    );
    if (!ok || !mounted) return;
    ref.read(pedidoBorradorProvider.notifier).vaciar();
    _nota.clear();
  }

  @override
  Widget build(BuildContext context) {
    final pedido = ref.watch(pedidoBorradorProvider);
    final nombreTerminal = ref.watch(configuracionProvider).conexion?.nombre;
    final todosPendientes =
        ref.watch(pedidosPendientesProvider).value ?? const <Pedido>[];
    final enviados = [
      for (final p in todosPendientes)
        if (nombreTerminal == null || p.origen == nombreTerminal) p,
    ];

    if (pedido.vacio) {
      if (enviados.isEmpty) {
        return EstadoVacio(
          icono: Icons.receipt_long_outlined,
          titulo: 'El pedido está vacío',
          mensaje: 'Escanea o elige productos para agregarlos. Al enviarlo, la caja lo cobra.',
          accion: FilledButton.icon(
            onPressed: () => context.go('/terminal/productos'),
            icon: const Icon(Icons.grid_view_rounded),
            label: const Text('Ver productos'),
          ),
        );
      }
      return ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        children: [
          EstadoVacio(
            icono: Icons.receipt_long_outlined,
            titulo: 'El pedido está vacío',
            mensaje: 'Escanea o elige productos para armar uno nuevo.',
            accion: FilledButton.icon(
              onPressed: () => context.go('/terminal/productos'),
              icon: const Icon(Icons.grid_view_rounded),
              label: const Text('Ver productos'),
            ),
          ),
          const SizedBox(height: 18),
          _PedidosEnviados(pedidos: enviados),
        ],
      );
    }

    final c = context.colores;
    final textos = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      children: [
        Row(
          children: [
            Expanded(child: Text('Borrador actual', style: textos.titleMedium)),
            TextButton.icon(
              onPressed: _enviando ? null : _vaciar,
              style: TextButton.styleFrom(foregroundColor: c.alerta),
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Vaciar'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.linea),
            boxShadow: c.sombra,
          ),
          child: Column(
            children: [
              for (var i = 0; i < pedido.lineas.length; i++)
                _FilaPedido(
                  linea: pedido.lineas[i],
                  primera: i == 0,
                  alCambiar: (cantidad) => ref
                      .read(pedidoBorradorProvider.notifier)
                      .cambiarCantidad(pedido.lineas[i], cantidad),
                  alQuitar: () => ref
                      .read(pedidoBorradorProvider.notifier)
                      .quitar(pedido.lineas[i]),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                pedido.articulos == 1
                    ? '1 artículo'
                    : '${pedido.articulos} artículos',
                style: textos.titleMedium?.copyWith(color: c.tinta2),
              ),
            ),
            Text(dinero(pedido.subtotal), style: textos.displaySmall),
          ],
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _nota,
          maxLength: 120,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Nota para la caja (opcional)',
            hintText: 'Ej. cliente de la camioneta roja',
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 10),
          Text(error, style: TextStyle(color: c.alerta)),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _enviando ? null : () => _enviar(pedido),
          icon: _enviando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send_rounded),
          label: const Text('Enviar pedido a la caja'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58)),
        ),
        if (enviados.isNotEmpty) ...[
          const SizedBox(height: 24),
          _PedidosEnviados(pedidos: enviados),
        ],
      ],
    );
  }
}

class _PedidosEnviados extends StatelessWidget {
  const _PedidosEnviados({required this.pedidos});

  final List<Pedido> pedidos;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.linea),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.hourglass_top_rounded, size: 18, color: c.azul),
              const SizedBox(width: 8),
              Text(
                'Enviados a la caja (${pedidos.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Desaparecen automáticamente cuando la caja los cobra o atiende.',
            style: TextStyle(color: c.tinta2, fontSize: 13),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < pedidos.length; i++) ...[
            if (i > 0) Divider(height: 14, color: c.linea),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pedidos[i].articulos} '
                        '${pedidos[i].articulos == 1 ? 'artículo' : 'artículos'}'
                        ' · ${hora(pedidos[i].fecha)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (pedidos[i].nota case final nota?)
                        Text(
                          'Nota: $nota',
                          style: TextStyle(color: c.tinta2, fontSize: 13),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.lagerSuave,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'En caja',
                    style: TextStyle(
                      color: c.azul,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _FilaPedido extends StatelessWidget {
  const _FilaPedido({
    required this.linea,
    required this.primera,
    required this.alCambiar,
    required this.alQuitar,
  });

  final LineaBorrador linea;
  final bool primera;
  final ValueChanged<int> alCambiar;
  final VoidCallback alQuitar;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = linea.producto;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        border: primera ? null : Border(top: BorderSide(color: c.linea)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 54,
            child: IlustracionProducto(producto: p, radio: 10),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  linea.porCaja
                      ? 'Caja de ${p.piezasPorCaja} · ${dinero(linea.precioUnitario)}'
                            '${linea.cantidad > 1 ? ' · ${dinero(linea.subtotal)}' : ''}'
                      : 'Pieza · ${dinero(linea.precioUnitario)}'
                            '${linea.cantidad > 1 ? ' · ${dinero(linea.subtotal)}' : ''}',
                  style: TextStyle(color: c.tinta2, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Quitar ${p.nombre}',
            onPressed: alQuitar,
            icon: const Icon(Icons.delete_outline_rounded),
            color: c.tinta2,
          ),
          _Cantidad(
            cantidad: linea.cantidad,
            alRestar: () => alCambiar(linea.cantidad - 1),
            alSumar: () => alCambiar(linea.cantidad + 1),
          ),
        ],
      ),
    );
  }
}

class _Cantidad extends StatelessWidget {
  const _Cantidad({
    required this.cantidad,
    required this.alRestar,
    required this.alSumar,
  });

  final int cantidad;
  final VoidCallback alRestar;
  final VoidCallback alSumar;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Container(
      decoration: BoxDecoration(
        color: c.superficie2,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Quitar uno',
            onPressed: alRestar,
            icon: const Icon(Icons.remove_rounded),
            visualDensity: VisualDensity.compact,
          ),
          Text(
            '$cantidad',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: c.tinta,
              fontSize: 16,
            ),
          ),
          IconButton(
            tooltip: 'Agregar uno',
            onPressed: alSumar,
            icon: const Icon(Icons.add_rounded),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
