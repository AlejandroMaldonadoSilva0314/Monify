import 'dart:math';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/monify_brand.dart';

import '../data/almacen_local.dart';
import '../models/notificacion_config.dart';
import 'settings_service.dart';

class NotificacionService {
  static final NotificacionService _instance = NotificacionService._();
  factory NotificacionService() => _instance;
  NotificacionService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  static const _channelId = 'recordatorio_diario';
  static const _notifId = 0;

  static const _mensajes = [
    '¿Registraste tus gastos de hoy?',
    'Actualiza tu Plata para Hoy.',
    'No olvides anotar lo que gastaste hoy.',
    'Un minuto para registrar y mantener el control.',
  ];

  Future<void> init() async {
    tz.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings: initSettings);

    final config = await cargarConfig();
    final seConfiguraron = await AlmacenLocal.usar(
      (prefs) => prefs.containsKey(AlmacenLocal.notifProgramada),
    );
    if (config.activado || seConfiguraron) await sincronizar(config);
  }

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

  Future<void> programar(NotificacionConfig config) async {
    final mensaje = _mensajes[Random().nextInt(_mensajes.length)];

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      'Recordatorio diario',
      channelDescription: 'Recordatorio para registrar gastos',
      importance: Importance.high,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);

    final ahora = tz.TZDateTime.now(tz.local);
    var programado = tz.TZDateTime(
      tz.local,
      ahora.year,
      ahora.month,
      ahora.day,
      config.hora,
      config.minuto,
    );
    if (programado.isBefore(ahora)) {
      programado = programado.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: _notifId,
      title: MonifyBrand.name,
      body: mensaje,
      scheduledDate: programado,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelar() async {
    await _plugin.cancel(id: _notifId);
  }
}
