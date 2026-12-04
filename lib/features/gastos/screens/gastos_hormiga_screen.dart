import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/utils/montos.dart';
import '../../../core/widgets/finance_components.dart';
import '../logic/gastos_hormiga.dart';
import '../logic/preferencias_analisis.dart';
import '../models/app_settings.dart';
import '../models/categoria.dart';
import '../models/gasto.dart';
import '../widgets/gasto_card.dart';

class GastosHormigaScreen extends StatefulWidget {
  const GastosHormigaScreen({
    super.key,
    required this.movimientos,
    required this.categorias,
    required this.inicio,
  });

  final List<Gasto> movimientos;
  final List<Categoria> categorias;
  final DiaSemana inicio;

  @override
  State<GastosHormigaScreen> createState() => _GastosHormigaScreenState();
}

class _GastosHormigaScreenState extends State<GastosHormigaScreen> {
  late Future<double> _umbral;
  bool _verMovimientos = false;

  @override
  void initState() {
    super.initState();
    _umbral = PreferenciasAnalisis.umbral();
  }

  Future<void> _editarUmbral(double umbral) async {
    final form = GlobalKey<FormState>();
    var entrada = Montos.paraEditar(umbral);
    final valor = await showDialog<double>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Umbral de gastos hormiga'),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: entrada,
            onChanged: (valor) => entrada = valor,
            validator: (valor) => Montos.validar(valor),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Monto máximo (COP)'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialog, Montos.interpretar(entrada));
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (valor == null || !mounted) return;
    try {
      await PreferenciasAnalisis.guardarUmbral(valor);
      if (mounted) setState(() => _umbral = Future.value(valor));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el umbral.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gastos hormiga')),
    body: FutureBuilder<double>(
      future: _umbral,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('No se pudo cargar el umbral.'));
        }
        final umbral = snapshot.data;
        if (umbral == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final datos = GastosHormiga().calcular(
          widget.movimientos,
          umbral: umbral,
          inicio: widget.inicio,
          ahora: DateTime.now(),
        );
        return _contenido(context, umbral, datos);
      },
    ),
  );

  Widget _contenido(
    BuildContext context,
    double umbral,
    ResumenGastosHormiga datos,
  ) {
    final cs = Theme.of(context).colorScheme;
    final nombres = {for (final cat in widget.categorias) cat.id: cat.nombre};
    final secciones = <Widget>[
      FinancePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            FinanceHeading(
              'Esta semana',
              detail:
                  'Gastos de hasta ${Formatos.moneda(umbral)} por movimiento. Pueden incluir gastos necesarios.',
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: () => _editarUmbral(umbral),
                icon: const Icon(Icons.tune_rounded),
                label: const Text('Cambiar umbral'),
              ),
            ),
            FinanceMetric(
              label: 'Total de gastos pequeños',
              value: Formatos.moneda(datos.total),
              emphasized: true,
            ),
            FinanceMetricGroup(
              metrics: [
                FinanceMetric(
                  label: 'Movimientos',
                  value: '${datos.movimientos.length}',
                ),
                FinanceMetric(
                  label: 'Promedio',
                  value: Formatos.moneda(datos.promedio),
                ),
              ],
            ),
          ],
        ),
      ),
      if (datos.hayDatosAnteriores)
        FinancePanel(
          child: FinanceMetricGroup(
            metrics: [
              FinanceMetric(
                label: 'Semana actual hasta hoy',
                value: Formatos.moneda(datos.total),
              ),
              FinanceMetric(
                label: 'Mismos días de la semana anterior',
                value: Formatos.moneda(datos.totalAnterior),
              ),
            ],
          ),
        ),
      if (datos.movimientos.isEmpty)
        const FinanceEmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'Sin gastos dentro del umbral',
          description:
              'Los movimientos que cumplan el criterio aparecerán aquí.',
        )
      else ...[
        FinancePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              const FinanceHeading('Por categoría'),
              for (final cat in datos.categorias)
                FinanceChartBar(
                  label: nombres[cat.key] ?? cat.key,
                  amount: cat.value,
                  total: datos.total,
                  color: cs.primary,
                  showShare: true,
                  alignValues: true,
                ),
            ],
          ),
        ),
        FinancePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: [
              const FinanceHeading(
                'Escenarios de reducción',
                detail: 'Estimaciones sobre el total observado.',
              ),
              FinanceMetricGroup(
                metrics: [
                  FinanceMetric(
                    label: 'Si reduces 10 %',
                    value: Formatos.moneda(datos.reduccion(10)),
                  ),
                  FinanceMetric(
                    label: 'Si reduces 25 %',
                    value: Formatos.moneda(datos.reduccion(25)),
                  ),
                ],
              ),
            ],
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() => _verMovimientos = !_verMovimientos),
            icon: Icon(_verMovimientos ? Icons.expand_less : Icons.expand_more),
            label: Text(
              _verMovimientos
                  ? 'Ocultar movimientos'
                  : 'Ver movimientos incluidos',
            ),
          ),
        ),
      ],
    ];
    return SafeArea(
      top: false,
      child: ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.base),
        itemCount:
            secciones.length + (_verMovimientos ? datos.movimientos.length : 0),
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: index < secciones.length
              ? secciones[index]
              : GastoCard(
                  gasto: datos.movimientos[index - secciones.length],
                  categorias: widget.categorias,
                ),
        ),
      ),
    );
  }
}
