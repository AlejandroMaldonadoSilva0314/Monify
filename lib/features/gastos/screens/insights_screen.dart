import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/widgets/finance_components.dart';
import '../data/gasto_repository.dart';
import '../logic/insights_calculator.dart';
import '../logic/settings_service.dart';
import '../models/app_settings.dart';
import '../models/gasto.dart';
import '../models/categoria.dart';
import 'gastos_hormiga_screen.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key, required this.repository});

  final GastoRepository repository;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  InsightResult? _insight;
  List<Categoria> _categorias = [];
  List<Gasto> _movimientos = [];
  DiaSemana _inicio = DiaSemana.lunes;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final results = await Future.wait([
      widget.repository.obtenerGastos(),
      widget.repository.obtenerCategorias(),
      SettingsService().cargar(),
    ]);
    final gastos = results[0] as List<Gasto>;
    _categorias = results[1] as List<Categoria>;
    final resultado = InsightsCalculator(
      inicio: (results[2] as AppSettings).diaInicioSemana,
      nombreCategoria: _nombreCategoria,
    ).calcular(gastos);
    if (mounted) {
      setState(() {
        _insight = resultado;
        _movimientos = gastos;
        _inicio = (results[2] as AppSettings).diaInicioSemana;
        _cargando = false;
      });
    }
  }

  String _nombreCategoria(String id) =>
      _categorias.where((c) => c.id == id).firstOrNull?.nombre ?? id;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final insight = _insight;

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: _cargando || insight == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: RefreshIndicator(
                onRefresh: _cargar,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.base),
                  children: [
                    FinancePanel(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: const Icon(Icons.receipt_long_outlined),
                        title: const Text('Gastos hormiga'),
                        subtitle: const Text(
                          'Revisa tus gastos pequeños acumulados',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GastosHormigaScreen(
                              movimientos: _movimientos,
                              categorias: _categorias,
                              inicio: _inicio,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.base),
                    if (insight.gastoSemanaActual == 0 &&
                        insight.gastoSemanaAnterior == 0)
                      const FinanceEmptyState(
                        icon: Icons.insights_rounded,
                        title: 'Sin gastos en este periodo',
                        description: 'Registra gastos para ver tus insights.',
                      )
                    else ...[
                      FinancePanel(child: _comparison(context, insight)),
                      const SizedBox(height: AppSpacing.base),
                      FinancePanel(
                        child: FinanceMetricGroup(
                          metrics: [
                            FinanceMetric(
                              label: 'Promedio diario esta semana',
                              value: Formatos.moneda(insight.promedioDiario),
                            ),
                            if (insight.categoriaMayorId case final id?)
                              FinanceMetric(
                                label: 'Mayor gasto · ${_nombreCategoria(id)}',
                                value: Formatos.moneda(
                                  insight.montoCategoriaMayor,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (insight.mensajes.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.base),
                        FinancePanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: AppSpacing.md,
                            children: [
                              const FinanceHeading('Lectura de la semana'),
                              for (final message in insight.mensajes)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.insights_rounded,
                                      color: cs.primary,
                                      size: 20,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(child: Text(message)),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Widget _comparison(BuildContext context, InsightResult insight) {
    final cs = Theme.of(context).colorScheme;
    final max = insight.gastoSemanaActual > insight.gastoSemanaAnterior
        ? insight.gastoSemanaActual
        : insight.gastoSemanaAnterior;
    final change = insight.porcentajeCambio;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.base,
      children: [
        const FinanceHeading(
          'Gasto semanal',
          detail: 'Semana actual frente a la anterior',
        ),
        FinanceChartBar(
          label: 'Semana actual',
          amount: insight.gastoSemanaActual,
          total: max,
          color: cs.negativo,
        ),
        FinanceChartBar(
          label: 'Semana anterior',
          amount: insight.gastoSemanaAnterior,
          total: max,
          color: cs.onSurfaceVariant,
        ),
        if (insight.gastoSemanaAnterior > 0)
          FinanceMetric(
            label: 'Variación frente a la semana anterior',
            value: '${change > 0 ? '+' : ''}${change.toStringAsFixed(1)} %',
            color: change > 0
                ? cs.negativo
                : (change < 0 ? cs.positivo : cs.onSurface),
          )
        else
          Text(
            'Sin gasto previo para calcular una variación',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
      ],
    );
  }
}
