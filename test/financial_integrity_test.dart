import 'package:flutter_test/flutter_test.dart';
import 'package:lab_gastos/core/utils/formatos.dart';
import 'package:lab_gastos/core/utils/montos.dart';
import 'package:lab_gastos/features/gastos/data/gasto_repository_local.dart';
import 'package:lab_gastos/features/gastos/logic/insights_calculator.dart';
import 'package:lab_gastos/features/gastos/logic/plata_para_hoy.dart';
import 'package:lab_gastos/features/gastos/logic/presupuesto_semanal.dart';
import 'package:lab_gastos/features/gastos/logic/saldo_bolsillo.dart';
import 'package:lab_gastos/features/gastos/logic/semana_financiera.dart';
import 'package:lab_gastos/features/gastos/logic/settings_service.dart';
import 'package:lab_gastos/features/gastos/models/app_settings.dart';
import 'package:lab_gastos/features/gastos/models/bolsillo.dart';
import 'package:lab_gastos/features/gastos/models/gasto.dart';
import 'package:shared_preferences/shared_preferences.dart';

Gasto movimiento(
  DateTime fecha,
  double monto, {
  TipoTransaccion tipo = TipoTransaccion.gasto,
  String? bolsillo,
}) => Gasto(
  id: '${fecha.microsecondsSinceEpoch}-$monto-${tipo.name}',
  titulo: 'Movimiento de prueba',
  monto: monto,
  categoriaId: 'comida',
  fecha: fecha,
  tipo: tipo,
  bolsilloId: bolsillo,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Montos colombianos', () {
    test('reconoce miles y decimales sin perder centavos', () {
      const casos = {
        '15.000': 15000.0,
        '15000': 15000.0,
        '150.000': 150000.0,
        '1.250.000': 1250000.0,
        '1.250.000,95': 1250000.95,
        '12,5': 12.50,
        '0,01': .01,
        '123456789012,34': 123456789012.34,
      };
      for (final caso in casos.entries) {
        final monto = Montos.interpretar(caso.key);
        expect(monto, caso.value, reason: caso.key);
        expect(Montos.interpretar(Montos.paraEditar(monto!)), caso.value);
      }
      expect(Formatos.moneda(15000), contains('15.000'));
      expect(Formatos.moneda(15000.50), contains('15.000,50'));
      expect(Montos.suma([.1, .2, -.02]), .28);
    });

    test(
      'rechaza notación ambigua, importes fuera de rango y negativos de movimientos',
      () {
        for (final entrada in [
          '15.00',
          '15,000',
          '1,250.00',
          '15.000.50',
          '1..000',
          '.50',
          '0,015',
          '1e4',
          'NaN',
          'Infinity',
          '-15.000',
          '9.000.000.000.001',
          '999999999999999999999999',
          '15 000',
          '+15000',
          ' ',
        ]) {
          expect(Montos.interpretar(entrada), isNull, reason: entrada);
        }
        expect(Montos.interpretar('0'), 0);
        expect(Montos.validar('0'), isNotNull);
        expect(Montos.validar('0', admiteCero: true), isNull);
        expect(Montos.interpretar('-15.000', admiteNegativo: true), -15000);
        expect(Montos.interpretar('9.000.000.000.000'), Montos.maximoAdmitido);
      },
    );
  });

  group('Semana local', () {
    test(
      'acepta los siete inicios, cuenta hoy e incluye sólo el límite inferior',
      () {
        final ahora = DateTime(2026, 12, 31, 20);
        for (final inicio in DiaSemana.values) {
          final semana = SemanaFinanciera(ahora: ahora, inicio: inicio);
          expect(semana.inicioActual.weekday, inicio.index + 1);
          expect(semana.contieneActual(ahora), isTrue);
          expect(semana.contieneActual(semana.inicioActual.toUtc()), isTrue);
          expect(semana.contieneActual(semana.finActual), isFalse);
          expect(semana.contieneAnterior(semana.inicioActual), isFalse);
          expect(
            semana.contieneAnterior(semana.inicioAnterior.toUtc()),
            isTrue,
          );
          expect(semana.diasRestantes + semana.diasTranscurridos, 8);
          expect(semana.finActual.hour, 0);
        }
      },
    );

    test('salta de año y de mes sin perder los gastos del instante límite', () {
      final jueves = DateTime(2026, 12, 31, 7);
      final semana = SemanaFinanciera(ahora: jueves, inicio: DiaSemana.domingo);
      expect(semana.inicioActual, DateTime(2026, 12, 27));
      expect(semana.finActual, DateTime(2027, 1, 3));
      expect(semana.diasRestantes, 3);
      final domingo = DateTime(2027, 1, 3);
      final siguiente = SemanaFinanciera(
        ahora: domingo,
        inicio: DiaSemana.domingo,
      );
      expect(siguiente.diasRestantes, 7);
      expect(siguiente.contieneActual(domingo), isTrue);
      expect(
        siguiente.contieneAnterior(
          domingo.subtract(const Duration(microseconds: 1)),
        ),
        isTrue,
      );

      final cambioMes = SemanaFinanciera(
        ahora: DateTime(2026, 9, 1),
        inicio: DiaSemana.lunes,
      );
      expect(cambioMes.inicioActual, DateTime(2026, 8, 31));
    });

    test(
      'presupuesto e Insights usan el día elegido y excluyen ingresos del gasto',
      () {
        final ahora = DateTime(2026, 12, 6, 20);
        final filas = [
          movimiento(DateTime(2026, 11, 29, 20), 7),
          movimiento(DateTime(2026, 12, 5, 20), 20),
          movimiento(DateTime(2026, 12, 6), 15.15),
          movimiento(DateTime(2026, 12, 6, 17), 9.91),
          movimiento(
            DateTime(2026, 12, 6, 18),
            100,
            tipo: TipoTransaccion.ingreso,
          ),
        ];
        final lunes = PresupuestoSemanal(ahora: ahora);
        final domingo = PresupuestoSemanal(
          ahora: ahora,
          inicio: DiaSemana.domingo,
        );
        final insights = InsightsCalculator(
          ahora: ahora,
          inicio: DiaSemana.domingo,
        ).calcular(filas);
        expect(lunes.gastadoEstaSemana(filas), 45.06);
        expect(domingo.gastadoEstaSemana(filas), 25.06);
        expect(domingo.disponible(presupuesto: 100, gastos: filas), 74.94);
        expect(insights.gastoSemanaActual, 25.06);
        expect(insights.gastoSemanaAnterior, 27);
        expect(insights.promedioDiario, 25.06);
      },
    );
  });

  group('Plata para Hoy', () {
    test('elige el menor de los límites y usa cero cuando corresponde', () {
      final ultimoDia = PlataParaHoy(ahora: DateTime(2026, 12, 6));
      expect(ultimoDia.diasRestantes, 1);
      expect(ultimoDia.calcular(saldo: 30000, disponibleSemanal: 10000), 10000);
      expect(ultimoDia.calcular(saldo: 5000, disponibleSemanal: 10000), 5000);
      expect(ultimoDia.calcular(saldo: 0, disponibleSemanal: 10000), 0);
      expect(ultimoDia.calcular(saldo: -10000, disponibleSemanal: 10000), 0);
      expect(ultimoDia.calcular(saldo: 30000, disponibleSemanal: 0), 0);
      expect(ultimoDia.calcular(saldo: 30000), 30000);
    });

    test(
      'reparte centavos hacia abajo y respeta reservas explícitas cuando existen',
      () {
        final lunes = PlataParaHoy(ahora: DateTime(2026, 12, 7));
        expect(lunes.diasRestantes, 7);
        final diario = lunes.calcular(saldo: 100);
        expect(diario, 14.28);
        expect(
          Montos.centavos(diario) * lunes.diasRestantes,
          lessThanOrEqualTo(10000),
        );
        expect(
          lunes.calcular(saldo: 100, saldoReservado: 30, disponibleSemanal: 90),
          10,
        );
        expect(lunes.calcular(saldo: 100, saldoReservado: 130), 0);
      },
    );

    test('un gasto del día reduce ambos límites sin descontarse dos veces', () {
      final ahora = DateTime(2026, 12, 7, 20);
      final calculo = PlataParaHoy(ahora: ahora);
      final semana = PresupuestoSemanal(ahora: ahora);
      final filas = [
        movimiento(ahora, 100, tipo: TipoTransaccion.ingreso, bolsillo: 'bol'),
        movimiento(ahora, 30, bolsillo: 'bol'),
      ];
      double disponible() {
        final saldo = Montos.suma(
          filas.map(
            (g) => g.tipo == TipoTransaccion.ingreso ? g.monto : -g.monto,
          ),
        );
        return calculo.calcular(
          saldo: saldo,
          disponibleSemanal: semana.disponible(presupuesto: 110, gastos: filas),
        );
      }

      expect(disponible(), 10);
      const bolsillo = Bolsillo(id: 'bol', nombre: 'Reserva', saldoInicial: 10);
      expect(saldoBolsillo(bolsillo, filas), 80);
      filas.add(movimiento(ahora, 50, tipo: TipoTransaccion.ingreso));
      expect(disponible(), 11.42);
      // El nombre de un bolsillo no declara una reserva ni duplica su saldo.
      expect(saldoBolsillo(bolsillo, filas), 80);
    });
  });

  group('Presupuesto persistido', () {
    test(
      'se prefiere el valor de Inicio, incluido el cero explícito',
      () async {
        SharedPreferences.setMockInitialValues({
          'presupuesto_semanal': 0.0,
          'settings_presupuesto_semanal': 125000.0,
        });
        final servicio = SettingsService();
        final repo = GastoRepositoryLocal();
        expect((await servicio.cargar()).presupuestoSemanal, 0);
        await repo.guardarPresupuestoSemanal(220000.50);
        expect((await servicio.cargar()).presupuestoSemanal, 220000.50);
        expect(
          (await SharedPreferences.getInstance()).getDouble(
            'settings_presupuesto_semanal',
          ),
          125000,
        );
      },
    );

    test(
      'un ajuste general no vuelve a escribir un presupuesto desactualizado',
      () async {
        SharedPreferences.setMockInitialValues({
          'settings_presupuesto_semanal': 120000.0,
        });
        final servicio = SettingsService();
        final repo = GastoRepositoryLocal();
        final viejo = await servicio.cargar();
        await repo.guardarPresupuestoSemanal(95000);
        await servicio.guardar(
          viejo.copyWith(diaInicioSemana: DiaSemana.domingo),
          incluirPresupuesto: false,
        );
        expect(await repo.obtenerPresupuestoSemanal(), 95000);
        expect((await servicio.cargar()).diaInicioSemana, DiaSemana.domingo);
      },
    );
  });
}
