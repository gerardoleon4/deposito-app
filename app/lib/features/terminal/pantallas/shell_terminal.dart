import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tema/colores.dart';
import '../../../core/api/fallo_api.dart';
import '../../../core/config/configuracion.dart';
import '../../../core/tiempo_real/tiempo_real.dart';
import '../../../core/widgets/indicador_conexion.dart';
import '../../../core/widgets/marca.dart';
import '../../catalogo/estado/productos.dart';
import '../estado/pedido_borrador.dart';

class _Pestana {
  const _Pestana(this.ruta, this.titulo, this.icono, this.iconoActivo);

  final String ruta;
  final String titulo;
  final IconData icono;
  final IconData iconoActivo;
}

const _pestanas = [
  _Pestana(
    'escanear',
    'Escanear',
    Icons.qr_code_scanner_outlined,
    Icons.qr_code_scanner_rounded,
  ),
  _Pestana(
    'productos',
    'Productos',
    Icons.grid_view_outlined,
    Icons.grid_view_rounded,
  ),
  _Pestana('pedido', 'Pedido', Icons.receipt_outlined, Icons.receipt_rounded),
  _Pestana(
    'ajustes',
    'Ajustes',
    Icons.settings_outlined,
    Icons.settings_rounded,
  ),
];

/// Marco de la terminal: encabezado café con el estado de la conexión y
/// pestañas abajo, a la mano del pulgar.
class ShellTerminal extends ConsumerStatefulWidget {
  const ShellTerminal({super.key, required this.seccion, required this.child});

  final String seccion;
  final Widget child;

  @override
  ConsumerState<ShellTerminal> createState() => _ShellTerminalState();
}

class _ShellTerminalState extends ConsumerState<ShellTerminal>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final tr = ref.read(tiempoRealProvider).value;
      tr?.reconectar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final nombre =
        ref.watch(configuracionProvider).conexion?.nombre ?? 'Terminal';
    final indice = _pestanas
        .indexWhere((p) => p.ruta == widget.seccion)
        .clamp(0, _pestanas.length - 1);
    final estadoConexion =
        ref.watch(estadoConexionProvider).value ?? EstadoConexion.conectando;
    final error = ref.watch(productosProvider).error;
    final revocada =
        estadoConexion == EstadoConexion.revocada ||
        (error is FalloApi && error.noAutorizado);
    final sinConexion = estadoConexion == EstadoConexion.sinConexion;
    final enPedido = ref.watch(pedidoBorradorProvider).articulos;

    return Scaffold(
      body: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: c.superficie,
              border: Border(bottom: BorderSide(color: c.linea)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 16, 14),
                child: Row(
                  children: [
                    const LogoAnaquel(tamano: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _pestanas[indice].titulo,
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(color: c.tinta),
                          ),
                          const SizedBox(height: 2),
                          IndicadorConexion(
                            colorTexto: c.tinta2,
                            etiquetaEnLinea: '$nombre, conectada a la caja',
                          ),
                        ],
                      ),
                    ),
                    if (sinConexion)
                      TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: c.azul),
                        onPressed: () {
                          ref.read(tiempoRealProvider).value?.reconectar();
                          ref.invalidate(productosProvider);
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Reintentar'),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (revocada)
            MaterialBanner(
              backgroundColor: c.alertaSuave,
              content: Text(
                'La caja desvinculó esta terminal. Vuelve a escanear el código de la caja.',
                style: TextStyle(color: c.alerta, fontWeight: FontWeight.w500),
              ),
              actions: [
                TextButton(
                  onPressed: () => ref
                      .read(configuracionProvider.notifier)
                      .olvidarConexion(),
                  child: const Text('Vincular de nuevo'),
                ),
              ],
            ),
          Expanded(child: widget.child),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: indice,
        onDestinationSelected: (i) =>
            context.go('/terminal/${_pestanas[i].ruta}'),
        destinations: [
          for (final p in _pestanas)
            NavigationDestination(
              icon: p.ruta == 'pedido' && enPedido > 0
                  ? Badge(label: Text('$enPedido'), child: Icon(p.icono))
                  : Icon(p.icono),
              selectedIcon: p.ruta == 'pedido' && enPedido > 0
                  ? Badge(label: Text('$enPedido'), child: Icon(p.iconoActivo))
                  : Icon(p.iconoActivo),
              label: p.titulo,
            ),
        ],
      ),
    );
  }
}
