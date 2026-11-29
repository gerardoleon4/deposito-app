import 'package:deposito_backend/deposito_backend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/proveedores.dart';
import '../../../core/config/configuracion.dart';
import '../../../core/tiempo_real/tiempo_real.dart';

/// Alertas del día tal como las manda `GET /api/v1/alertas`.
typedef AlertasDelDia = ({String dia, int dias, List<Alerta> alertas});

/// Clave única para identificar una alerta y saber si ya fue vista.
String claveAlerta(Alerta a) => '${a.producto.id}:${a.tipo}';

/// Días hacia adelante que se revisan las caducidades. La pantalla lo cambia
/// entre 7, 15 y 30; el contrato acepta de 1 a 365.
final diasAlertasProvider = NotifierProvider<DiasAlertasNotifier, int>(
  DiasAlertasNotifier.new,
);

class DiasAlertasNotifier extends Notifier<int> {
  @override
  int build() => diasAlertaCaducidad;

  void cambiar(int dias) => state = dias;
}

/// Claves (`productoId:tipo`) de las alertas que el usuario ya vio al abrir la
/// pantalla de Alertas. Se guarda en preferencias locales y se poda cuando una
/// alerta desaparece (si el producto vuelve a caer bajo mínimo, reaparece como
/// nueva).
final alertasVistasProvider =
    NotifierProvider<AlertasVistasNotifier, Set<String>>(
      AlertasVistasNotifier.new,
    );

class AlertasVistasNotifier extends Notifier<Set<String>> {
  static const _clavePrefs = 'alertas.vistas';

  SharedPreferences? _leerPrefs() {
    try {
      return ref.read(preferenciasProvider);
    } on Object {
      return null;
    }
  }

  @override
  Set<String> build() {
    final prefs = _leerPrefs();
    return prefs?.getStringList(_clavePrefs)?.toSet() ?? const {};
  }

  Future<void> marcarVistas(Iterable<Alerta> alertas) async {
    final nuevas = {for (final a in alertas) claveAlerta(a)};
    if (nuevas.isEmpty || state.containsAll(nuevas)) return;
    final actualizado = {...state, ...nuevas};
    state = actualizado;
    await _leerPrefs()?.setStringList(_clavePrefs, actualizado.toList());
  }

  /// Elimina de "vistas" cualquier alerta que ya no exista en la lista activa,
  /// para que si reaparece después vuelva a contarse como sin leer.
  Future<void> sincronizarActivas(Iterable<Alerta> activas) async {
    if (state.isEmpty) return;
    final clavesActivas = {for (final a in activas) claveAlerta(a)};
    final podadas = state.intersection(clavesActivas);
    if (podadas.length == state.length) return;
    state = podadas;
    await _leerPrefs()?.setStringList(_clavePrefs, podadas.toList());
  }
}

/// Cantidad de alertas activas que aún no han sido vistas por el usuario.
final alertasSinLeerProvider = Provider<int>((ref) {
  final alertas = ref.watch(alertasProvider).value?.alertas ?? const <Alerta>[];
  if (alertas.isEmpty) return 0;
  final vistas = ref.watch(alertasVistasProvider);
  var sinLeer = 0;
  for (final a in alertas) {
    if (!vistas.contains(claveAlerta(a))) sinLeer++;
  }
  return sinLeer;
});

/// Alertas calculadas por el servidor, al día con el WebSocket:
/// se vuelven a pedir al recibir `alerta.nueva`, `producto.actualizado`,
/// `producto.eliminado`, `venta.*` y al reconectarse (regla del contrato).
final alertasProvider = AsyncNotifierProvider<AlertasNotifier, AlertasDelDia>(
  AlertasNotifier.new,
  retry: (_, _) => null,
);

class AlertasNotifier extends AsyncNotifier<AlertasDelDia> {
  @override
  Future<AlertasDelDia> build() async {
    final api = await ref.watch(apiProvider.future);
    final dias = ref.watch(diasAlertasProvider);
    ref.listen(eventosProvider, (_, siguiente) {
      final evento = siguiente.value;
      if (evento == null) return;
      switch (evento.tipo) {
        case TiposEvento.alertaNueva:
        case TiposEvento.productoActualizado:
        case TiposEvento.productoEliminado:
        case TiposEvento.ventaRegistrada:
        case TiposEvento.ventaCancelada:
        case TiposEvento.ventaDevuelta:
        case eventoReconectado:
          _refrescarSinParpadeo();
      }
    });
    final resultado = await api.listarAlertas(dias: dias);
    Future.microtask(
      () => ref
          .read(alertasVistasProvider.notifier)
          .sincronizarActivas(resultado.alertas),
    );
    return resultado;
  }

  /// Vuelve a pedir la lista (al abrir la pantalla o jalar para refrescar).
  Future<void> refrescar() async {
    final api = await ref.read(apiProvider.future);
    final dias = ref.read(diasAlertasProvider);
    final siguiente = await AsyncValue.guard(
      () => api.listarAlertas(dias: dias),
    );
    state = siguiente;
    if (siguiente.value case final valor?) {
      await ref
          .read(alertasVistasProvider.notifier)
          .sincronizarActivas(valor.alertas);
    }
  }

  /// Refresco por WebSocket: no pasa por "cargando" para no borrar la lista
  /// que la persona está viendo.
  Future<void> _refrescarSinParpadeo() async => refrescar();
}
