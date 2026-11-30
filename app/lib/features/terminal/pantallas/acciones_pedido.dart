import 'package:deposito_backend/deposito_backend.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tema/colores.dart';
import '../estado/pedido_borrador.dart';

/// Selector de cantidad y botones para agregar un producto al pedido desde
/// la ficha de la terminal.
class AccionesPedido extends ConsumerStatefulWidget {
  const AccionesPedido({super.key, required this.producto});

  final Producto producto;

  @override
  ConsumerState<AccionesPedido> createState() => _AccionesPedidoState();
}

class _AccionesPedidoState extends ConsumerState<AccionesPedido> {
  var _cantidad = 1;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = widget.producto;
    final porCaja = p.piezasPorCaja;
    final agotado = p.existenciaPiezas <= 0;
    final excedePiezas = !agotado && _cantidad > p.existenciaPiezas;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (agotado)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.alertaSuave,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 18, color: c.alerta),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sin existencias en sistema (0 pz). La caja validará al cobrar.',
                      style: TextStyle(
                        color: c.alerta,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (excedePiezas)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Aviso: solo hay ${p.existenciaPiezas} pz en sistema.',
              style: TextStyle(
                color: c.alerta,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: c.superficie2,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: c.linea),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Quitar uno',
                    onPressed: _cantidad > 1
                        ? () => setState(() => _cantidad--)
                        : null,
                    icon: const Icon(Icons.remove_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '$_cantidad',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                        color: c.tinta,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Agregar uno',
                    onPressed: _cantidad < 99
                        ? () => setState(() => _cantidad++)
                        : null,
                    icon: const Icon(Icons.add_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  for (final n in const [1, 6, 12])
                    ChoiceChip(
                      label: Text('$n'),
                      selected: _cantidad == n,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _cantidad = n),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _agregar(context, ref, porCaja: false),
          icon: const Icon(Icons.add_rounded),
          label: Text(
            'Agregar $_cantidad ${_cantidad == 1 ? 'pieza' : 'piezas'}',
          ),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
        if (porCaja != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _agregar(context, ref, porCaja: true),
            icon: const Icon(Icons.inventory_2_outlined),
            label: Text(
              'Agregar $_cantidad ${_cantidad == 1 ? 'caja' : 'cajas'} de $porCaja',
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
        ],
      ],
    );
  }

  void _agregar(BuildContext context, WidgetRef ref, {required bool porCaja}) {
    HapticFeedback.lightImpact();
    ref
        .read(pedidoBorradorProvider.notifier)
        .agregar(widget.producto, porCaja: porCaja, cantidad: _cantidad);
    final mensajero = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    mensajero
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${widget.producto.nombre} (×$_cantidad) se agregó al pedido',
          ),
        ),
      );
  }
}
