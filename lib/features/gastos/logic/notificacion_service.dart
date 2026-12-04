import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/monify_brand.dart';
import '../data/almacen_local.dart';
import '../data/gasto_repository.dart';
import '../models/app_settings.dart';
import '../models/gasto.dart';
import '../models/meta_ahorro.dart';
import '../models/notificacion_config.dart';
import 'evaluador_avisos.dart';
import 'preferencias_analisis.dart';
import 'settings_service.dart';

class NotificacionService {
  static final NotificacionService _instance = NotificacionService._();
  factory NotificacionService() => _instance;
  NotificacionService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  final _entregas = EntregasAvisos();
  bool _inicializado = false;
  String? _zonaProgramada;
  static const _relojAndroid = MethodChannel('monify/local_time');
  static const _channelId = 'recordatorio_diario';
  static const _notifId = 0;

  static const _mensajes = [
    '¿Registraste tus gastos de hoy?',
    'Actualiza tu Plata para Hoy.',
    'No olvides anotar lo que gastaste hoy.',
    'Un minuto para registrar y mantener el control.',
  ];

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    tz.initializeTimeZones();
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    await _plugin.initialize(
      settings: const InitializationSettings(android: androidSettings),
    );
    _inicializado = true;

    final config = await cargarConfig();
    final seConfiguraron = await AlmacenLocal.usar(
      (prefs) => prefs.containsKey(AlmacenLocal.notifProgramada),
    );
    if (config.activado || seConfiguraron) {
      try {
        await sincronizar(config);
      } catch (error) {
        debugPrint(
          'No se pudo sincronizar el recordatorio: ${error.runtimeType}',
        );
      }
    }
  }

  Future<bool> tienePermiso() async =>
      _inicializado && (await _android?.areNotificationsEnabled() ?? false);

  Future<bool> solicitarPermiso() async =>
      await tienePermiso() ||
      (_inicializado &&
          (await _android?.requestNotificationsPermission() ?? false));

  Future<NotificacionConfig> cargarConfig() async {
    final ajustes = await SettingsService().cargar();
    return NotificacionConfig(
      activado: ajustes.notificacionesActivas,
      hora: ajustes.horaRecordatorio,
      minuto: ajustes.minutoRecordatorio,
    );
  }

  Future<void> guardarConfig(NotificacionConfig config) async {
    await AlmacenLocal.usar((prefs) async {
      await AlmacenLocal.escribir(
        prefs,
        AlmacenLocal.notifProgramada,
        config.activado,
      );
      await AlmacenLocal.escribir(
        prefs,
        AlmacenLocal.notifHoraProgramada,
        config.hora,
      );
      await AlmacenLocal.escribir(
        prefs,
        AlmacenLocal.notifMinutoProgramada,
        config.minuto,
      );
    });
    await sincronizar(config);
  }

  Future<void> sincronizar(NotificacionConfig config) =>
      config.activado ? programar(config) : cancelar();

  Future<String?> _zonaAndroid() async {
    try {
      return await _relojAndroid.invokeMethod<String>('timeZone');
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> programar(NotificacionConfig config) async {
    if (!_inicializado) return;
    final avisos = await PreferenciasAnalisis.avisos();
    final minuto = config.hora * 60 + config.minuto;
    if (!avisos.permite(minuto) || !await tienePermiso()) {
      await cancelar();
      return;
    }
    final zona = await _zonaAndroid();
    if (zona == null) {
      await cancelar();
      return;
    }
    final location = tz.getLocation(zona);
    final ahora = tz.TZDateTime.now(location);
    var programado = tz.TZDateTime(
      location,
      ahora.year,
      ahora.month,
      ahora.day,
      config.hora,
      config.minuto,
    );
    if (!programado.isAfter(ahora)) {
      programado = tz.TZDateTime(
        location,
        ahora.year,
        ahora.month,
        ahora.day + 1,
        config.hora,
        config.minuto,
      );
    }
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'Recordatorio diario',
        channelDescription: 'Recordatorio para registrar gastos',
        visibility: NotificationVisibility.private,
      ),
    );
    await _plugin.zonedSchedule(
      id: _notifId,
      title: MonifyBrand.name,
      body: _mensajes[Random().nextInt(_mensajes.length)],
      scheduledDate: programado,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    _zonaProgramada = zona;
  }

  Future<void> cancelar() async {
    if (_inicializado) await _plugin.cancel(id: _notifId);
    _zonaProgramada = null;
  }

  Future<void> alReanudar(GastoRepository repo) async {
    if (!_inicializado) return;
    try {
      final config = await cargarConfig();
      if (config.activado && await _zonaAndroid() != _zonaProgramada) {
        await programar(config);
      }
    } catch (error) {
      debugPrint(
        'No se pudo ajustar la zona del recordatorio: ${error.runtimeType}',
      );
    }
    await evaluarFinanzas(repo);
  }

  Future<void> evaluarFinanzas(GastoRepository repo) async {
    if (!_inicializado) return;
    try {
      final config = await PreferenciasAnalisis.avisos();
      final ahora = DateTime.now();
      if (config.tipos.isEmpty ||
          !config.permite(ahora.hour * 60 + ahora.minute) ||
          !await tienePermiso()) {
        return;
      }
      final resultados = await Future.wait([
        SettingsService().cargar(),
        repo.obtenerPresupuestoSemanal(),
        repo.obtenerGastos(),
        repo.obtenerMetas(),
      ]);
      final vigentes = await PreferenciasAnalisis.avisos();
      final momento = DateTime.now();
      final candidatos = EvaluadorAvisos().evaluar(
        ahora: momento,
        config: vigentes,
        inicio: (resultados[0] as AppSettings).diaInicioSemana,
        presupuesto: resultados[1] as double,
        gastos: resultados[2] as List<Gasto>,
        metas: resultados[3] as List<MetaAhorro>,
      );
      for (final aviso in await _entregas.reservar(candidatos, momento)) {
        try {
          await _plugin.show(
            id: 100 + aviso.tipo.index,
            title: aviso.tipo.titulo,
            body: aviso.tipo.mensaje,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'avisos_financieros',
                'Avisos financieros',
                channelDescription:
                    'Presupuesto, metas y resumen semanal de Monify',
                visibility: NotificationVisibility.private,
                tag: aviso.clave,
              ),
            ),
          );
        } catch (error) {
          await _entregas.liberar(aviso);
          debugPrint('No se pudo publicar un aviso: ${error.runtimeType}');
        }
      }
    } catch (error) {
      debugPrint('No se pudieron evaluar los avisos: ${error.runtimeType}');
    }
  }
}
