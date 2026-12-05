abstract final class FechaCivil {
  static DateTime dia(DateTime fecha, [int desplazamiento = 0]) {
    final local = fecha.toLocal();
    return DateTime(local.year, local.month, local.day + desplazamiento);
  }
}
