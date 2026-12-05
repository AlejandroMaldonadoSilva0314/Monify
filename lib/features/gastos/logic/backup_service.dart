import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/monify_brand.dart';
import '../data/almacen_local.dart';
import '../data/gasto_repository.dart';
import '../data/gasto_repository_local.dart';
import '../models/categoria.dart';
import '../models/respaldo.dart';
import 'preferencias_analisis.dart';
import 'settings_service.dart';

class BackupService {
  BackupService(GastoRepository repository) {
    if (repository is! GastoRepositoryLocal) {
      throw ArgumentError(
        'El respaldo requiere el repositorio local de Monify.',
      );
    }
  }

  Future<Map<String, dynamic>> exportarDatos() => AlmacenLocal.usar((prefs) {
    final datos = <String, dynamic>{
      'version': Respaldo.versionActual,
      'fecha': DateTime.now().toIso8601String(),
      for (final seccion in Respaldo.secciones.entries)
        seccion.value: AlmacenLocal.leerFilas(prefs, seccion.key),
      'presupuestoSemanal': AlmacenLocal.leerPresupuesto(prefs),
      'preferencias': {
        ...Respaldo.preferenciasDe(SettingsService.leer(prefs)),
        if (prefs.containsKey(AlmacenLocal.umbralHormiga))
          'umbralGastosHormiga': PreferenciasAnalisis.leerUmbral(prefs),
        if (prefs.containsKey(AlmacenLocal.avisos))
          'avisosFinancieros': PreferenciasAnalisis.leerAvisos(prefs).toMap(),
      },
    };
    // Comprueba que podamos restaurar este archivo por sí solo.
    final respaldo = Respaldo.leer(datos);
    _validarReferencias(
      respaldo.filas[AlmacenLocal.gastos]!,
      respaldo.filas[AlmacenLocal.bolsillos]!,
      respaldo.filas[AlmacenLocal.categorias]!,
    );
    return datos;
  });

  Future<XFile> exportar() async {
    final datos = await exportarDatos();
    final json = const JsonEncoder.withIndent('  ').convert(datos);
    final raiz = await getTemporaryDirectory();
    final dir = await raiz.createTemp('monify-');
    final archivo = File.fromUri(dir.uri.resolve('monify_backup.json'));
    await archivo.writeAsString(json, flush: true);
    return XFile(
      archivo.path,
      name: 'monify_backup.json',
      mimeType: 'application/json',
    );
  }

  Future<void> compartir() async {
    final archivo = await exportar();
    await Share.shareXFiles([archivo], text: 'Respaldo ${MonifyBrand.name}');
  }

  Future<Map<String, dynamic>?> seleccionarArchivo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    final path = result?.files.single.path;
    if (path == null) return null;
    return leerJson(await File(path).readAsString());
  }

  static Map<String, dynamic> leerJson(String contenido) {
    final Object? datos;
    try {
      datos = jsonDecode(contenido);
    } on FormatException {
      throw const FormatException('El archivo no contiene JSON válido.');
    }
    if (datos is! Map<String, dynamic>) {
      throw const FormatException('El respaldo debe ser un objeto JSON.');
    }
    return datos;
  }

  /// Comprueba formato, conflictos y referencias antes de pedir confirmación.
  Future<void> comprobar(Map<String, dynamic> datos) {
    final respaldo = Respaldo.leer(datos);
    return AlmacenLocal.usar((prefs) {
      _prepararCambios(prefs, respaldo);
    });
  }

  Future<int> importar(Map<String, dynamic> datos) async {
    final respaldo = Respaldo.leer(datos);
    return AlmacenLocal.usar((prefs) async {
      final (cambios, nuevos) = _prepararCambios(prefs, respaldo);
      await AlmacenLocal.aplicarRespaldo(prefs, cambios);
      return nuevos;
    });
  }

  (Map<String, Object>, int) _prepararCambios(
    SharedPreferences prefs,
    Respaldo respaldo,
  ) {
    final ajustes = {...respaldo.ajustes};
    if (ajustes.containsKey(AlmacenLocal.notifActivas)) {
      // El programador Android conserva tres claves históricas propias.
      ajustes[AlmacenLocal.notifProgramada] =
          ajustes[AlmacenLocal.notifActivas]!;
      ajustes[AlmacenLocal.notifHoraProgramada] =
          ajustes[AlmacenLocal.notifHora]!;
      ajustes[AlmacenLocal.notifMinutoProgramada] =
          ajustes[AlmacenLocal.notifMinuto]!;
    }
    final cambios = <String, Object>{
      for (final e in ajustes.entries)
        if (prefs.get(e.key) != e.value) e.key: e.value,
    };
    final estadoFinal = <String, List<Map<String, dynamic>>>{};
    var nuevos = 0;
    for (final clave in AlmacenLocal.colecciones) {
      final actuales = AlmacenLocal.leerFilas(prefs, clave);
      final entrantes = respaldo.filas[clave] ?? [];
      final porId = <String, List<Map<String, dynamic>>>{};
      for (final fila in actuales) {
        porId.putIfAbsent(fila['id'] as String, () => []).add(fila);
      }
      final incorporadas = <Map<String, dynamic>>[];
      for (final entrante in entrantes) {
        final id = entrante['id'] as String;
        final existentes = porId[id];
        if (existentes == null) {
          incorporadas.add(entrante);
        } else if (!existentes.every(
          (fila) => Respaldo.iguales(clave, fila, entrante),
        )) {
          throw FormatException(
            'Conflicto en ${Respaldo.secciones[clave]} para el identificador $id. '
            'El registro del respaldo difiere del que ya existe.',
          );
        }
      }
      final combinadas = [...actuales, ...incorporadas];
      estadoFinal[clave] = combinadas;
      if (incorporadas.isNotEmpty) {
        cambios[clave] = jsonEncode(combinadas);
        nuevos += incorporadas.length;
      }
    }

    _validarReferencias(
      respaldo.filas[AlmacenLocal.gastos]!,
      estadoFinal[AlmacenLocal.bolsillos]!,
      estadoFinal[AlmacenLocal.categorias]!,
    );
    return (cambios, nuevos);
  }

  static void _validarReferencias(
    List<Map<String, dynamic>> gastos,
    List<Map<String, dynamic>> bolsillos,
    List<Map<String, dynamic>> categorias,
  ) {
    final bolsillosIds = bolsillos.map((fila) => fila['id']).toSet();
    final categoriasIds = {
      ...Categoria.predeterminadas.map((c) => c.id),
      ...categorias.map((fila) => fila['id']),
    };
    for (final gasto in gastos) {
      final bolsillo = gasto['bolsilloId'];
      if (bolsillo != null && !bolsillosIds.contains(bolsillo)) {
        throw FormatException(
          'Bolsillo inexistente asociado al movimiento ${gasto['id']}.',
        );
      }
      if (!categoriasIds.contains(gasto['categoria'])) {
        throw FormatException(
          'Categoría inexistente asociada al movimiento ${gasto['id']}.',
        );
      }
    }
  }
}
