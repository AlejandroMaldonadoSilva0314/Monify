import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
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
      text: existente != null && existente.saldoInicial > 0
          ? existente.saldoInicial.toStringAsFixed(0)
          : '',
    );
    final esEdicion = existente != null;

    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(esEdicion ? 'Editar bolsillo' : 'Nuevo bolsillo'),
        content: Column(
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
            TextField(
              controller: saldoCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Saldo inicial',
                prefixText: '\$ ',
                hintText: '0',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nombreCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (resultado != true) return;

    final nombre = nombreCtrl.text.trim();
    final saldo = double.tryParse(saldoCtrl.text.replaceAll(',', '.')) ?? 0;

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
    final cs = Theme.of(context).colorScheme;
    final saldos = [
      for (final bolsillo in _bolsillos) saldoBolsillo(bolsillo, _gastos),
    ];
    final total = saldos.fold(0.0, (sum, value) => sum + value);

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
                      child: FinanceMetricGroup(
                        metrics: [
                          FinanceMetric(
                            label: 'Saldo en bolsillos',
                            value: Formatos.moneda(total),
                            color: total < 0 ? cs.negativo : null,
                          ),
                          FinanceMetric(
                            label: 'Bolsillos',
                            value: '${_bolsillos.length}',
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: cs.primary,
                size: 24,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  bolsillo.nombre,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Gestionar bolsillo',
                onSelected: (value) =>
                    value == 'editar' ? onEditar() : onEliminar(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'editar', child: Text('Editar')),
                  PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          FinanceMetricGroup(
            metrics: [
              FinanceMetric(
                label: estado,
                value: Formatos.moneda(saldo),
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
