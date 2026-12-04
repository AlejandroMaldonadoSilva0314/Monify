import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/widgets/finance_components.dart';
import '../data/gasto_repository.dart';
import '../logic/estadisticas_calculator.dart';
import '../models/categoria.dart';
import '../models/gasto.dart';

class EstadisticasScreen extends StatefulWidget {
  const EstadisticasScreen({super.key, required this.repository});

  final GastoRepository repository;

  @override
  State<EstadisticasScreen> createState() => _EstadisticasScreenState();
}

class _EstadisticasScreenState extends State<EstadisticasScreen> {
  final _calculator = EstadisticasCalculator();
  List<Gasto> _gastos = [];
  List<Categoria> _categorias = [];
  late int _anio;
  late int _mes;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    final ahora = DateTime.now();
    _anio = ahora.year;
    _mes = ahora.month;
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final results = await Future.wait([
      widget.repository.obtenerGastos(),
      widget.repository.obtenerCategorias(),
    ]);
    _gastos = results[0] as List<Gasto>;
    _categorias = results[1] as List<Categoria>;
    if (mounted) setState(() => _cargando = false);
  }

  String _nombreCategoria(String id) =>
      _categorias.where((c) => c.id == id).firstOrNull?.nombre ?? id;

  void _mesAnterior() {
    setState(() {
      if (_mes == 1) {
        _mes = 12;
        _anio--;
      } else {
        _mes--;
      }
    });
  }

  void _mesSiguiente() {
    final ahora = DateTime.now();
    if (_anio == ahora.year && _mes >= ahora.month) return;
    setState(() {
      if (_mes == 12) {
        _mes = 1;
        _anio++;
      } else {
        _mes++;
      }
    });
  }

  String get _nombreMes {
    const nombres = [
      '',
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    return '${nombres[_mes]} $_anio';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final stats = _calculator.calcular(_gastos, _anio, _mes);
    final ahora = DateTime.now();
    final esMesActual = _anio == ahora.year && _mes == ahora.month;
    final categories = stats.gastosPorCategoria.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final comparisonMax = stats.totalIngresos > stats.totalGastos
        ? stats.totalIngresos
        : stats.totalGastos;

    return Scaffold(
      appBar: AppBar(title: const Text('Estadísticas')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.base),
                children: [
                  FinancePanel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Mes anterior',
                          icon: const Icon(Icons.chevron_left_rounded),
                          onPressed: _mesAnterior,
                        ),
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _nombreMes,
                              textAlign: TextAlign.center,
                              style: theme.titleMedium,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Mes siguiente',
                          icon: const Icon(Icons.chevron_right_rounded),
                          onPressed: esMesActual ? null : _mesSiguiente,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.base),
                  FinancePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.base,
                      children: [
                        const FinanceHeading('Resumen mensual'),
                        FinanceMetricGroup(
                          metrics: [
                            FinanceMetric(
                              label: 'Ingresos',
                              value: Formatos.moneda(stats.totalIngresos),
                              color: cs.positivo,
                            ),
                            FinanceMetric(
                              label: 'Gastos',
                              value: Formatos.moneda(stats.totalGastos),
                              color: cs.negativo,
                            ),
                          ],
                        ),
                        FinanceMetric(
                          label: 'Ahorro neto',
                          value: Formatos.moneda(stats.ahorroNeto),
                          color: stats.ahorroNeto < 0
                              ? cs.negativo
                              : cs.onSurface,
                        ),
                        if (comparisonMax > 0) ...[
                          FinanceChartBar(
                            label: 'Ingresos',
                            amount: stats.totalIngresos,
                            total: comparisonMax,
                            color: cs.positivo,
                          ),
                          FinanceChartBar(
                            label: 'Gastos',
                            amount: stats.totalGastos,
                            total: comparisonMax,
                            color: cs.negativo,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.base),
                  if (categories.isEmpty)
                    const FinanceEmptyState(
                      icon: Icons.bar_chart_rounded,
                      title: 'Sin gastos por categoría',
                      description:
                          'Los gastos registrados en este mes aparecerán aquí.',
                    )
                  else
                    FinancePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.base,
                        children: [
                          FinanceHeading(
                            'Gastos por categoría',
                            detail:
                                'Mayor gasto · ${_nombreCategoria(stats.categoriaMayorGastoId!)}',
                          ),
                          for (final entry in categories)
                            FinanceChartBar(
                              label: _nombreCategoria(entry.key),
                              amount: entry.value,
                              total: stats.totalGastos,
                              color: cs.primary,
                              showShare: true,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
