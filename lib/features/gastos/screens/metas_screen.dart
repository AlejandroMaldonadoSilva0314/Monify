import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/utils/montos.dart';
import '../../../core/widgets/finance_components.dart';
import '../data/gasto_repository.dart';
import '../logic/notificacion_service.dart';
import '../models/meta_ahorro.dart';

class MetasScreen extends StatefulWidget {
  const MetasScreen({super.key, required this.repository});

  final GastoRepository repository;

  @override
  State<MetasScreen> createState() => _MetasScreenState();
}

class _MetasScreenState extends State<MetasScreen> {
  List<MetaAhorro> _metas = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final metas = await widget.repository.obtenerMetas();
    if (mounted) {
      setState(() {
        _metas = metas;
        _cargando = false;
      });
      unawaited(NotificacionService().evaluarFinanzas(widget.repository));
    }
  }

  List<MetaAhorro> get _activas => _metas.where((m) => !m.completada).toList();
  List<MetaAhorro> get _completadas =>
      _metas.where((m) => m.completada).toList();

  Future<void> _crearOEditar({MetaAhorro? existente}) async {
    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final objetivoCtrl = TextEditingController(
      text: existente != null ? Montos.paraEditar(existente.montoObjetivo) : '',
    );

    final form = GlobalKey<FormState>();
    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existente != null ? 'Editar meta' : 'Nueva meta'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nombreCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nombre *',
                    hintText: 'Ej: Viaje, Emergencias, Celular...',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: objetivoCtrl,
                  validator: (valor) => Montos.validar(
                    valor,
                    admiteVacio: false,
                    admiteCero: false,
                    admiteNegativo: false,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Monto objetivo *',
                    prefixText: '\$ ',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nombreCtrl.text.trim().isEmpty) return;
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (resultado != true) return;

    final objetivo = Montos.interpretar(objetivoCtrl.text)!;

    if (existente != null) {
      await widget.repository.actualizarMeta(
        existente.copyWith(
          nombre: nombreCtrl.text.trim(),
          montoObjetivo: objetivo,
        ),
      );
    } else {
      await widget.repository.agregarMeta(
        MetaAhorro(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          nombre: nombreCtrl.text.trim(),
          montoObjetivo: objetivo,
          fechaCreacion: DateTime.now(),
        ),
      );
    }
    await _cargar();
  }

  Future<void> _abonar(MetaAhorro meta) async {
    final controller = TextEditingController();

    final form = GlobalKey<FormState>();
    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Abonar a "${meta.nombre}"'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Faltante: ${Formatos.moneda(meta.faltante)}'),
                const SizedBox(height: 12),
                TextFormField(
                  controller: controller,
                  validator: (valor) => Montos.validar(
                    valor,
                    admiteVacio: false,
                    admiteCero: false,
                    admiteNegativo: false,
                  ),
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Monto a abonar',
                    prefixText: '\$ ',
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Abonar'),
          ),
        ],
      ),
    );

    if (resultado != true) return;

    final abono = Montos.interpretar(controller.text)!;
    final nuevoActual = Montos.suma([meta.montoActual, abono]);
    if (!Montos.valido(nuevoActual)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('El total ahorrado supera el importe admitido.'),
          ),
        );
      }
      return;
    }
    final completada = nuevoActual >= meta.montoObjetivo;

    await widget.repository.actualizarMeta(
      meta.copyWith(montoActual: nuevoActual, completada: completada),
    );
    await _cargar();
  }

  Future<void> _eliminar(MetaAhorro meta) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar meta'),
        content: Text('¿Eliminar "${meta.nombre}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    await widget.repository.eliminarMeta(meta.id);
    await _cargar();
  }

  Future<void> _marcarCompletada(MetaAhorro meta) async {
    await widget.repository.actualizarMeta(meta.copyWith(completada: true));
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final activas = _activas;
    final completadas = _completadas;
    final ahorrado = Montos.suma(_metas.map((meta) => meta.montoActual));
    final objetivo = Montos.suma(_metas.map((meta) => meta.montoObjetivo));
    return Scaffold(
      appBar: AppBar(title: const Text('Metas de ahorro')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                104,
              ),
              children: [
                if (_metas.isEmpty)
                  FinanceEmptyState(
                    icon: Icons.flag_outlined,
                    title: 'No tienes metas de ahorro',
                    description:
                        'Define cuánto quieres ahorrar y registra tus abonos.',
                    action: FilledButton(
                      onPressed: () => _crearOEditar(),
                      child: const Text('Crear meta'),
                    ),
                  )
                else ...[
                  FinancePanel(
                    color: cs.surfaceContainerLow,
                    radius: AppRadius.xxl,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FinanceHeading(
                          'Avance general',
                          detail:
                              '${completadas.length} de ${_metas.length} metas cerradas',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FinanceMetricGroup(
                          metrics: [
                            FinanceMetric(
                              label: 'Ahorrado',
                              value: Formatos.moneda(ahorrado),
                              emphasized: true,
                              color: cs.positivo,
                            ),
                            FinanceMetric(
                              label: 'Objetivo total',
                              value: Formatos.moneda(objetivo),
                            ),
                          ],
                        ),
                        if (objetivo > 0) ...[
                          const SizedBox(height: AppSpacing.md),
                          FinanceProgress(
                            value: ahorrado / objetivo,
                            label: 'Avance general',
                            color: cs.primary,
                            thickness: 8,
                          ),
                        ],
                      ],
                    ),
                  ),
                  for (final group in [
                    ('Activas', activas),
                    ('Completadas', completadas),
                  ])
                    if (group.$2.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      FinanceHeading('${group.$1} (${group.$2.length})'),
                      const SizedBox(height: AppSpacing.sm),
                      for (final meta in group.$2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: _MetaCard(
                            meta: meta,
                            onAbonar: meta.completada
                                ? null
                                : () => _abonar(meta),
                            onEditar: () => _crearOEditar(existente: meta),
                            onCompletar: meta.completada
                                ? null
                                : () => _marcarCompletada(meta),
                            onEliminar: () => _eliminar(meta),
                          ),
                        ),
                    ],
                ],
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _crearOEditar(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva meta'),
      ),
    );
  }
}

class _MetaCard extends StatelessWidget {
  const _MetaCard({
    required this.meta,
    this.onAbonar,
    required this.onEditar,
    this.onCompletar,
    required this.onEliminar,
  });

  final MetaAhorro meta;
  final VoidCallback? onAbonar;
  final VoidCallback onEditar;
  final VoidCallback? onCompletar;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final alcanzada =
        meta.montoObjetivo > 0 && meta.montoActual >= meta.montoObjetivo;
    final color = alcanzada ? cs.positivo : cs.primary;
    final porcentaje = '${(meta.progreso * 100).round()} %';
    final estado = meta.montoActual > meta.montoObjetivo && alcanzada
        ? 'Objetivo superado'
        : alcanzada
        ? 'Objetivo alcanzado'
        : meta.completada
        ? 'Marcada como completada'
        : meta.montoActual == 0
        ? 'Sin abonos'
        : 'En curso';

    return FinancePanel(
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: color.withValues(alpha: .12),
                foregroundColor: color,
                child: Icon(
                  alcanzada ? Icons.check_rounded : Icons.flag_outlined,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(meta.nombre, style: theme.textTheme.titleMedium),
              ),
              PopupMenuButton<String>(
                tooltip: 'Gestionar meta ${meta.nombre}',
                onSelected: (value) {
                  switch (value) {
                    case 'abonar':
                      onAbonar?.call();
                    case 'editar':
                      onEditar();
                    case 'completar':
                      onCompletar?.call();
                    case 'eliminar':
                      onEliminar();
                  }
                },
                itemBuilder: (_) => [
                  if (onAbonar != null)
                    const PopupMenuItem(value: 'abonar', child: Text('Abonar')),
                  const PopupMenuItem(value: 'editar', child: Text('Editar')),
                  if (onCompletar != null)
                    const PopupMenuItem(
                      value: 'completar',
                      child: Text('Completar'),
                    ),
                  const PopupMenuItem(
                    value: 'eliminar',
                    child: Text('Eliminar'),
                  ),
                ],
              ),
            ],
          ),
          FinanceMetricGroup(
            metrics: [
              FinanceMetric(
                label: 'Ahorrado',
                value: Formatos.moneda(meta.montoActual),
                emphasized: true,
              ),
              FinanceMetric(
                label: 'Objetivo',
                value: Formatos.moneda(meta.montoObjetivo),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  estado,
                  style: theme.textTheme.labelLarge?.copyWith(color: color),
                ),
                Text(
                  porcentaje,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          FinanceProgress(
            value: meta.progreso,
            label: 'Progreso de ${meta.nombre}',
            color: color,
            thickness: 8,
            animate: true,
          ),
          if (!alcanzada || onAbonar != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (!alcanzada)
                      Text(
                        'Faltan ${Formatos.moneda(meta.faltante)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    if (onAbonar != null)
                      FilledButton.tonalIcon(
                        onPressed: onAbonar,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Abonar'),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
