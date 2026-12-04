import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/features/gastos/data/almacen_local.dart';
import 'package:lab_gastos/features/gastos/data/gasto_repository_local.dart';
import 'package:lab_gastos/features/gastos/logic/backup_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/shared_preferences');
  final messenger = binding.defaultBinaryMessenger;
  final repo = GastoRepositoryLocal();
  final backup = BackupService(repo);
  final respaldo = BackupService.leerJson(
    File('test/fixtures/monify_respaldo_v2.json').readAsStringSync(),
  );
  const presupuesto = 'flutter.presupuesto_semanal';
  const gastos = 'flutter.gastos';
  const fiados = 'flutter.fiados';
  const diario = 'flutter.${AlmacenLocal.diarioRestauracion}';
  late Map<String, Object> persistencia;
  late Map<String, Object> anterior;
  late bool noEscribeFiados;
  late bool fallaReversionPresupuesto;

  setUp(() {
    SharedPreferences.resetStatic();
    anterior = {
      presupuesto: 55000.0,
      gastos: jsonEncode([
        {
          'id': 'previo',
          'titulo': 'Gasto existente',
          'monto': 12000,
          'categoria': 'comida',
          'fecha': '2026-12-02T16:00:00.000',
          'tipo': 'gasto',
        },
      ]),
      'flutter.active_theme_id': 'premium',
    };
    persistencia = {...anterior};
    noEscribeFiados = true;
    fallaReversionPresupuesto = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method.startsWith('getAll')) return {...persistencia};
      final args = call.arguments as Map;
      final key = args['key'] as String;
      if (call.method == 'remove') {
        persistencia.remove(key);
        return true;
      }
      if (key == fiados && noEscribeFiados) {
        noEscribeFiados = false;
        expect(persistencia[diario], isA<String>());
        expect(persistencia[presupuesto], 140000.0);
        expect(persistencia[gastos], isNot(anterior[gastos]));
        return false;
      }
      if (key == presupuesto &&
          args['value'] == 55000.0 &&
          fallaReversionPresupuesto) {
        fallaReversionPresupuesto = false;
        return false;
      }
      persistencia[key] = args['value'] as Object;
      return true;
    });
  });

  tearDown(() {
    SharedPreferences.resetStatic();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'una escritura fallida revierte datos y preferencias antes de liberar el repositorio',
    () async {
      await expectLater(backup.importar(respaldo), throwsStateError);
      expect(persistencia, anterior);
      expect(await repo.obtenerPresupuestoSemanal(), 55000);
      expect((await repo.obtenerGastos()).single.id, 'previo');
      expect(await backup.importar(respaldo), 6);
      expect(persistencia.containsKey(diario), isFalse);
    },
  );

  test(
    'si la reversión falla, reiniciar recupera el estado previo desde el diario',
    () async {
      fallaReversionPresupuesto = true;
      await expectLater(
        backup.importar(respaldo),
        throwsA(isA<RestauracionPendiente>()),
      );
      expect(persistencia.containsKey(diario), isTrue);
      expect(persistencia[presupuesto], 140000.0);
      SharedPreferences.resetStatic();
      expect((await repo.obtenerGastos()).single.id, 'previo');
      expect(persistencia, anterior);
    },
  );
}
