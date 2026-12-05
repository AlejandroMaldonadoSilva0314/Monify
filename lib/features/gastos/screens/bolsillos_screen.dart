import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/utils/montos.dart';
import '../../../core/widgets/finance_components.dart';
import '../data/gasto_repository.dart';
import '../logic/saldo_bolsillo.dart';
import '../models/bolsillo.dart';
import '../models/gasto.dart';

class BolsillosScreen extends StatefulWidget {
  const BolsillosScreen({super.key, required this.repository});

  final GastoRepository repository;

  @override
  State<BolsillosScreen> createState() => _BolsillosScreenState();
}

class _BolsillosScreenState extends State<BolsillosScreen> {
  List<Bolsillo> _bolsillos = [];
  List<Gasto> _gastos = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    final resultados = await Future.wait([
      widget.repository.obtenerBolsillos(),
      widget.repository.obtenerGastos(),
    ]);
    if (mounted) {
      setState(() {
        _bolsillos = resultados[0] as List<Bolsillo>;
        _gastos = resultados[1] as List<Gasto>;
        _cargando = false;
      });
    }
  }

  Future<void> _mostrarDialogo({Bolsillo? existente}) async {
    final nombreCtrl = TextEditingController(text: existente?.nombre ?? '');
    final saldoCtrl = TextEditingController(
      text: existente != null ? Montos.paraEditar(existente.saldoInicial) : '',
    );
    final esEdicion = existente != null;

    final form = GlobalKey<FormState>();
    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(esEdicion ? 'Editar bolsillo' : 'Nuevo bolsillo'),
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
                    labelText: 'Nombre',
                    hintText: 'Ej: Comida, Transporte, Ahorro...',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: saldoCtrl,
                  validator: (valor) => Montos.validar(
                    valor,
                    admiteVacio: true,
                    admiteCero: true,
                    admiteNegativo: true,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Saldo inicial',
                    prefixText: '\$ ',
                    hintText: '0',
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

    final nombre = nombreCtrl.text.trim();
    final saldo = Montos.interpretar(saldoCtrl.text, admiteNegativo: true) ?? 0;

    if (esEdicion) {
      await widget.repository.actualizarBolsillo(
        existente.copyWith(nombre: nombre, saldoInicial: saldo),
      );
    } else {
      final nuevo = Bolsillo(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        nombre: nombre,
        saldoInicial: saldo,
      );
      await widget.repository.agregarBolsillo(nuevo);
    }
    await _cargar();
  }

  Future<void> _eliminar(Bolsillo bolsillo) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar bolsillo'),
        content: Text(
          '¿Eliminar "${bolsillo.nombre}"? Las transacciones asociadas no se borran.',
        ),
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
    await widget.repository.eliminarBolsillo(bolsillo.id);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final saldos = [
      for (final bolsillo in _bolsillos) saldoBolsillo(bolsillo, _gastos),
    ];
    final total = Montos.suma(saldos);

    return Scaffold(
      appBar: AppBar(title: const Text('Bolsillos')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                104,
              ),
              itemCount: _bolsillos.isEmpty ? 1 : _bolsillos.length + 1,
              itemBuilder: (context, index) {
                if (_bolsillos.isEmpty) {
                  return FinanceEmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'No tienes bolsillos aún',
                    description:
                        'Crea un bolsillo para separar dinero por propósito.',
                    action: FilledButton(
                      onPressed: () => _mostrarDialogo(),
                      child: const Text('Crear bolsillo'),
                    ),
                  );
                }
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.base),
                    child: FinancePanel(
                      color: cs.surfaceContainerLow,
                      radius: AppRadius.xxl,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.md,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: AppSpacing.sm,
                              children: [
                                FinanceMetric(
                                  label: 'Saldo en bolsillos',
                                  value: Formatos.moneda(total),
                                  emphasized: true,
                                  color: total < 0 ? cs.negativo : null,
                                ),
                                Text(
                                  _bolsillos.length == 1
                                      ? '1 bolsillo'
                                      : '${_bolsillos.length} bolsillos',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          CircleAvatar(
                            backgroundColor: cs.primaryContainer,
                            foregroundColor: cs.onPrimaryContainer,
                            child: const Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 21,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final bolsillo = _bolsillos[index - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _BolsilloCard(
                    bolsillo: bolsillo,
                    saldo: saldos[index - 1],
                    onEditar: () => _mostrarDialogo(existente: bolsillo),
                    onEliminar: () => _eliminar(bolsillo),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _mostrarDialogo(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo bolsillo'),
      ),
    );
  }
}

class _BolsilloCard extends StatelessWidget {
  const _BolsilloCard({
    required this.bolsillo,
    required this.saldo,
    required this.onEditar,
    required this.onEliminar,
  });

  final Bolsillo bolsillo;
  final double saldo;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final estado = saldo < 0
        ? 'Saldo negativo'
        : saldo == 0
        ? 'Sin saldo'
        : 'Saldo disponible';

    return FinancePanel(
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: cs.primaryContainer,
                foregroundColor: cs.onPrimaryContainer,
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 18,
                ),
              ),
              Expanded(
                child: Text(
                  bolsillo.nombre,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Gestionar bolsillo ${bolsillo.nombre}',
                onSelected: (value) =>
                    value == 'editar' ? onEditar() : onEliminar(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'editar', child: Text('Editar')),
                  PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
          const Divider(height: 1),
          FinanceMetricGroup(
            metrics: [
              FinanceMetric(
                label: estado,
                value: Formatos.moneda(saldo),
                emphasized: true,
                color: saldo < 0 ? cs.negativo : null,
              ),
              FinanceMetric(
                label: 'Saldo inicial',
                value: Formatos.moneda(bolsillo.saldoInicial),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
