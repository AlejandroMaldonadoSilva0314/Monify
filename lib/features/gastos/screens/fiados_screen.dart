import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/utils/montos.dart';
import '../../../core/widgets/finance_components.dart';
import '../data/gasto_repository.dart';
import '../models/fiado.dart';

class FiadosScreen extends StatefulWidget {
  const FiadosScreen({super.key, required this.repository});

  final GastoRepository repository;

  @override
  State<FiadosScreen> createState() => _FiadosScreenState();
}

class _FiadosScreenState extends State<FiadosScreen> {
  List<Fiado> _fiados = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final fiados = await widget.repository.obtenerFiados();
    if (mounted) {
      setState(() {
        _fiados = fiados;
        _cargando = false;
      });
    }
  }

  List<Fiado> get _pendientes => _fiados.where((f) => !f.pagado).toList();
  List<Fiado> get _saldados => _fiados.where((f) => f.pagado).toList();

  double _total(TipoFiado tipo) =>
      Montos.suma(_pendientes.where((f) => f.tipo == tipo).map((f) => f.monto));

  double get _porCobrar => _total(TipoFiado.porCobrar);
  double get _porPagar => _total(TipoFiado.porPagar);
  double get _balanceNeto => Montos.suma([_porCobrar, -_porPagar]);

  Future<void> _marcarPagado(Fiado fiado) async {
    await widget.repository.actualizarFiado(fiado.copyWith(pagado: true));
    await _cargar();
  }

  Future<void> _eliminar(Fiado fiado) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar registro'),
        content: Text('¿Eliminar el fiado con ${fiado.nombre}?'),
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
    await widget.repository.eliminarFiado(fiado.id);
    await _cargar();
  }

  Future<void> _mostrarFormulario({Fiado? existente}) async {
    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final montoCtrl = TextEditingController(
      text: existente != null ? Montos.paraEditar(existente.monto) : '',
    );
    final notaCtrl = TextEditingController(text: existente?.nota ?? '');
    var tipo = existente?.tipo ?? TipoFiado.porCobrar;

    final form = GlobalKey<FormState>();
    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existente != null ? 'Editar fiado' : 'Nuevo fiado'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<TipoFiado>(
                    segments: const [
                      ButtonSegment(
                        value: TipoFiado.porCobrar,
                        label: Text('Me deben'),
                      ),
                      ButtonSegment(
                        value: TipoFiado.porPagar,
                        label: Text('Yo debo'),
                      ),
                    ],
                    selected: {tipo},
                    onSelectionChanged: (s) =>
                        setDialogState(() => tipo = s.first),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nombreCtrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nombre *',
                      hintText: 'Ej: Juan, María...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: montoCtrl,
                    validator: (valor) => Montos.validar(valor),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Monto *',
                      prefixText: '\$ ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notaCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Nota (opcional)',
                      hintText: 'Ej: Para el almuerzo del viernes',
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
      ),
    );

    if (resultado != true) return;

    final monto = Montos.interpretar(montoCtrl.text)!;
    final nota = notaCtrl.text.trim().isEmpty ? null : notaCtrl.text.trim();

    if (existente != null) {
      await widget.repository.actualizarFiado(
        Fiado(
          id: existente.id,
          nombre: nombreCtrl.text.trim(),
          monto: monto,
          fecha: existente.fecha,
          tipo: tipo,
          nota: nota,
          pagado: existente.pagado,
        ),
      );
    } else {
      await widget.repository.agregarFiado(
        Fiado(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          nombre: nombreCtrl.text.trim(),
          monto: monto,
          fecha: DateTime.now(),
          tipo: tipo,
          nota: nota,
        ),
      );
    }
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pendientes = _pendientes;
    final saldados = _saldados;
    return Scaffold(
      appBar: AppBar(title: const Text('Fiados y préstamos')),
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
                if (_fiados.isEmpty)
                  FinanceEmptyState(
                    icon: Icons.handshake_outlined,
                    title: 'No hay fiados registrados',
                    description:
                        'Registra lo que te deben y lo que tienes por pagar.',
                    action: FilledButton(
                      onPressed: () => _mostrarFormulario(),
                      child: const Text('Registrar fiado'),
                    ),
                  )
                else ...[
                  FinancePanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FinanceHeading('Saldo pendiente'),
                        const SizedBox(height: AppSpacing.md),
                        FinanceMetricGroup(
                          metrics: [
                            FinanceMetric(
                              label: 'Por cobrar',
                              value: Formatos.moneda(_porCobrar),
                              color: cs.positivo,
                            ),
                            FinanceMetric(
                              label: 'Por pagar',
                              value: Formatos.moneda(_porPagar),
                              color: cs.negativo,
                            ),
                            FinanceMetric(
                              label: 'Balance neto',
                              value: Formatos.moneda(_balanceNeto),
                              color: _balanceNeto < 0 ? cs.negativo : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  for (final group in [
                    ('Pendientes', pendientes),
                    ('Saldados', saldados),
                  ])
                    if (group.$2.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      FinanceHeading('${group.$1} (${group.$2.length})'),
                      const SizedBox(height: AppSpacing.sm),
                      for (final fiado in group.$2)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: _FiadoCard(
                            fiado: fiado,
                            onMarcarPagado: fiado.pagado
                                ? null
                                : () => _marcarPagado(fiado),
                            onEditar: () =>
                                _mostrarFormulario(existente: fiado),
                            onEliminar: () => _eliminar(fiado),
                          ),
                        ),
                    ],
                ],
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _mostrarFormulario(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo fiado'),
      ),
    );
  }
}

class _FiadoCard extends StatelessWidget {
  const _FiadoCard({
    required this.fiado,
    this.onMarcarPagado,
    required this.onEditar,
    required this.onEliminar,
  });

  final Fiado fiado;
  final VoidCallback? onMarcarPagado;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cobrar = fiado.tipo == TipoFiado.porCobrar;
    final color = cobrar ? cs.positivo : cs.negativo;
    final estado = fiado.pagado
        ? 'Saldado'
        : cobrar
        ? 'Por cobrar'
        : 'Por pagar';
    return FinancePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                cobrar ? Icons.call_received_rounded : Icons.call_made_rounded,
                color: color,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(fiado.nombre, style: theme.textTheme.titleMedium),
              ),
              PopupMenuButton<String>(
                tooltip: 'Gestionar fiado',
                onSelected: (value) {
                  switch (value) {
                    case 'pagado':
                      onMarcarPagado?.call();
                    case 'editar':
                      onEditar();
                    case 'eliminar':
                      onEliminar();
                  }
                },
                itemBuilder: (_) => [
                  if (onMarcarPagado != null)
                    const PopupMenuItem(
                      value: 'pagado',
                      child: Text('Marcar pagado'),
                    ),
                  const PopupMenuItem(value: 'editar', child: Text('Editar')),
                  const PopupMenuItem(
                    value: 'eliminar',
                    child: Text('Eliminar'),
                  ),
                ],
              ),
            ],
          ),
          FinanceMetric(
            label: estado,
            value: Formatos.moneda(fiado.monto),
            color: color,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(Formatos.fecha(fiado.fecha), style: theme.textTheme.bodySmall),
          if (fiado.nota case final nota?)
            Text(nota, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
