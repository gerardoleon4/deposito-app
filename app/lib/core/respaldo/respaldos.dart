import 'dart:io';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

import '../api/api.dart';
import '../servidor/servidor_embebido.dart';
import '../textos.dart';

/// Cuántos respaldos guarda el iPad; los más viejos se borran.
const maximoRespaldos = 30;

/// `respaldos/` junto a la base (donde el servidor guarda también los de
/// antes de migrar).
Future<Directory> carpetaRespaldos() async =>
    Directory('${(await carpetaCaja()).path}/respaldos')
      ..createSync(recursive: true);

/// Respaldos guardados en el iPad, del más nuevo al más viejo.
Future<List<File>> respaldosLocales() async {
  final carpeta = await carpetaRespaldos();
  final archivos = [
    for (final f in carpeta.listSync())
      if (f is File && f.path.endsWith('.db')) f,
  ]..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
  return archivos;
}

/// Encabezado estándar de un archivo SQLite 3 válido (`SQLite format 3\0`).
const _cabeceraSqlite = [
  0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66, // "SQLite f"
  0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00, // "ormat 3\0"
];

bool _esSqliteValido(List<int> bytes) {
  if (bytes.length < _cabeceraSqlite.length) return false;
  for (var i = 0; i < _cabeceraSqlite.length; i++) {
    if (bytes[i] != _cabeceraSqlite[i]) return false;
  }
  return true;
}

/// Descarga el respaldo del servidor y lo guarda en el iPad. Deja solo los
/// últimos [maximoRespaldos].
Future<File> guardarRespaldo(Api api) async {
  final copia = await api.descargarRespaldo();
  if (!_esSqliteValido(copia.bytes)) {
    throw const FormatException(
      'El archivo de respaldo descargado está vacío o dañado.',
    );
  }
  final carpeta = await carpetaRespaldos();
  final archivo = File('${carpeta.path}/${copia.nombre}');
  await archivo.writeAsBytes(copia.bytes, flush: true);
  final todos = await respaldosLocales();
  for (final viejo in todos.skip(maximoRespaldos)) {
    if (await viejo.exists()) await viejo.delete();
  }
  return archivo;
}

/// Hoja de compartir del sistema (AirDrop, Guardar en Archivos, WhatsApp...).
Future<void> compartirRespaldo(File archivo, {Rect? origen}) async {
  if (!await archivo.exists()) {
    throw StateError(
      'El archivo de respaldo no se encontró en el dispositivo.',
    );
  }
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(archivo.path, mimeType: 'application/octet-stream')],
      subject: Textos.respaldoDeAnaquel,
      sharePositionOrigin: origen,
    ),
  );
}
