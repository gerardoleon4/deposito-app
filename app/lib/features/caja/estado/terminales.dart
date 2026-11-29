import 'package:deposito_backend/deposito_backend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/proveedores.dart';
import '../../../core/tiempo_real/tiempo_real.dart';

/// Terminales vinculadas. Se mantiene al día en tiempo real con el evento
/// `terminal.actualizada` del WebSocket y al reconectarse.
final terminalesProvider =
    AsyncNotifierProvider.autoDispose<TerminalesNotifier, List<Terminal>>(
      TerminalesNotifier.new,
      retry: (_, _) => null,
    );

class TerminalesNotifier extends AsyncNotifier<List<Terminal>> {
  @override
  Future<List<Terminal>> build() async {
    final api = await ref.watch(apiProvider.future);
    ref.listen(eventosProvider, (_, siguiente) {
      final evento = siguiente.value;
      if (evento == null) return;
      if (evento.tipo == TiposEvento.terminalActualizada ||
          evento.tipo == eventoReconectado) {
        refrescar();
      }
    });
    return api.listarTerminales();
  }

  Future<void> refrescar() async {
    final api = await ref.read(apiProvider.future);
    state = await AsyncValue.guard(api.listarTerminales);
  }
}
