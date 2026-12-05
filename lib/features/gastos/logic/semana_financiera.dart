import '../models/app_settings.dart';

/// Intervalos semiabiertos del calendario local. Construir medianoches por
/// fecha mantiene los límites aunque la duración de un día cambie.
class SemanaFinanciera {
  SemanaFinanciera({DateTime? ahora, DiaSemana inicio = DiaSemana.lunes})
    : this._((ahora ?? DateTime.now()).toLocal(), inicio);

  SemanaFinanciera._(DateTime hoy, DiaSemana inicio)
    : _hoy = hoy,
      _desfase = (hoy.weekday - 1 - inicio.index) % DateTime.daysPerWeek;

  final DateTime _hoy;
  final int _desfase;

  DateTime _dia(int delta) => DateTime(_hoy.year, _hoy.month, _hoy.day + delta);

  DateTime get inicioActual => _dia(-_desfase);
  DateTime get finActual => _dia(DateTime.daysPerWeek - _desfase);
  DateTime get inicioAnterior => _dia(-DateTime.daysPerWeek - _desfase);

  int get diasTranscurridos => _desfase + 1;
  int get diasRestantes => DateTime.daysPerWeek - _desfase;

  bool contieneActual(DateTime fecha) =>
      !fecha.isBefore(inicioActual) && fecha.isBefore(finActual);

  bool contieneAnterior(DateTime fecha) =>
      !fecha.isBefore(inicioAnterior) && fecha.isBefore(inicioActual);
}
