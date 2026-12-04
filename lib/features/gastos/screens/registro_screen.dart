import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/fecha_civil.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/utils/montos.dart';
import '../../../core/widgets/finance_components.dart';
import '../models/bolsillo.dart';
import '../models/categoria.dart';
import '../models/gasto.dart';

class RegistroScreen extends StatefulWidget {
  const RegistroScreen({
    super.key,
    required this.onGuardar,
    this.bolsillos = const [],
    this.categorias = const [],
    this.tipoInicial = TipoTransaccion.gasto,
    this.movimiento,
  });

  final Future<void> Function(Gasto) onGuardar;
  final List<Bolsillo> bolsillos;
  final List<Categoria> categorias;
  final TipoTransaccion tipoInicial;
  final Gasto? movimiento;

  @override
  State<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends State<RegistroScreen> {
  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  final _montoController = TextEditingController();

  String? _categoriaId;
  DateTime? _fechaElegida;
  late TipoTransaccion _tipo;
  String? _bolsilloId;
  bool _guardando = false;
  bool _mostrarValidacion = false;
  String? _errorGuardar;

  @override
  void initState() {
    super.initState();
    final inicial = widget.movimiento;
    _tipo = inicial?.tipo ?? widget.tipoInicial;
    if (inicial != null) {
      _tituloController.text = inicial.titulo;
      _montoController.text = Montos.paraEditar(inicial.monto);
    }
    _categoriaId = _categoriasFiltradas.any((c) => c.id == inicial?.categoriaId)
        ? inicial?.categoriaId
        : inicial == null
        ? _categoriaPorDefecto()
        : null;
    if (widget.bolsillos.any((b) => b.id == inicial?.bolsilloId)) {
      _bolsilloId = inicial?.bolsilloId;
    }
  }

  String? _categoriaPorDefecto() {
    final opciones = _categoriasFiltradas;
    if (opciones.any((c) => c.id == 'otros')) return 'otros';
    return opciones.firstOrNull?.id;
  }

  bool get _edicion => widget.movimiento != null;

  Future<void> _elegirFecha() async {
    FocusScope.of(context).unfocus();
    final hoy = FechaCivil.dia(DateTime.now());
    final vigente = FechaCivil.dia(
      _fechaElegida ?? widget.movimiento?.fecha ?? hoy,
    );
    final limite = DateTime(1900);
    final fecha = await showDatePicker(
      context: context,
      helpText: 'Fecha del movimiento',
      initialDate: vigente.isAfter(hoy) ? hoy : vigente,
      firstDate: vigente.isBefore(limite) ? vigente : limite,
      lastDate: hoy,
    );
    if (fecha != null && mounted) setState(() => _fechaElegida = fecha);
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _montoController.dispose();
    super.dispose();
  }

  List<Categoria> get _categoriasFiltradas {
    return widget.categorias.where((c) {
      if (widget.movimiento case final original?
          when original.tipo == _tipo && original.categoriaId == c.id) {
        return true;
      }
      if (_tipo == TipoTransaccion.gasto) {
        return c.tipo == TipoCategoria.gasto || c.tipo == TipoCategoria.ambos;
      } else {
        return c.tipo == TipoCategoria.ingreso || c.tipo == TipoCategoria.ambos;
      }
    }).toList();
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    if (!_formKey.currentState!.validate()) {
      if (!_mostrarValidacion) {
        setState(() => _mostrarValidacion = true);
      }
      return;
    }
    final ahora = DateTime.now();
    final original = widget.movimiento;
    final elegida = _fechaElegida;
    final hora = original?.fecha.toLocal() ?? ahora;
    final fecha = elegida == null
        ? original?.fecha ?? ahora
        : FechaCivil.dia(hora) == FechaCivil.dia(elegida)
        ? original?.fecha ?? ahora
        : DateTime(
            elegida.year,
            elegida.month,
            elegida.day,
            original == null ? 12 : hora.hour,
            original == null ? 0 : hora.minute,
            original == null ? 0 : hora.second,
          );
    if (FechaCivil.dia(fecha).isAfter(FechaCivil.dia(ahora))) {
      setState(() => _errorGuardar = 'Selecciona hoy o una fecha anterior.');
      return;
    }
    FocusScope.of(context).unfocus();

    setState(() {
      _guardando = true;
      _errorGuardar = null;
    });

    final transaccion = Gasto(
      id: original?.id ?? ahora.microsecondsSinceEpoch.toString(),
      titulo: _tituloController.text.trim(),
      monto:
          original != null &&
              _montoController.text == Montos.paraEditar(original.monto)
          ? original.monto
          : Montos.interpretar(_montoController.text)!,
      categoriaId: _categoriaId ?? 'otros',
      tipo: _tipo,
      fecha: fecha,
      bolsilloId: _bolsilloId,
    );

    try {
      await widget.onGuardar(transaccion);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _errorGuardar =
            'No se pudo guardar. Revisa los datos e inténtalo de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final filtradas = _categoriasFiltradas;
    final esIngreso = _tipo == TipoTransaccion.ingreso;
    final tipoColor = esIngreso ? cs.positivo : cs.negativo;

    return Scaffold(
      appBar: AppBar(
        title: Text(_edicion ? 'Editar movimiento' : 'Nueva transacción'),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              autovalidateMode: _mostrarValidacion
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled,
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      children: [
                        Wrap(
                          spacing: AppSpacing.sm,
                          children: [
                            for (final tipo in TipoTransaccion.values)
                              ChoiceChip(
                                label: Text(
                                  tipo == TipoTransaccion.ingreso
                                      ? 'Ingreso'
                                      : 'Gasto',
                                ),
                                avatar: Icon(
                                  tipo == TipoTransaccion.ingreso
                                      ? Icons.arrow_upward_rounded
                                      : Icons.arrow_downward_rounded,
                                  size: 18,
                                ),
                                selected: _tipo == tipo,
                                onSelected: !_guardando
                                    ? (_) => setState(() {
                                        if (_tipo == tipo) return;
                                        _tipo = tipo;
                                        if (!_categoriasFiltradas.any(
                                          (c) => c.id == _categoriaId,
                                        )) {
                                          _categoriaId = _categoriaPorDefecto();
                                        }
                                      })
                                    : null,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.base),
                        FinancePanel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                esIngreso
                                    ? 'Monto del ingreso'
                                    : 'Monto del gasto',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              TextFormField(
                                controller: _montoController,
                                enabled: !_guardando,
                                style: theme.textTheme.headlineLarge?.copyWith(
                                  color: tipoColor,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Monto (COP)',
                                  prefixText: '\$ ',
                                  hintText: '0',
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                textInputAction: TextInputAction.next,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Escribe el monto.';
                                  }
                                  final parsed = Montos.interpretar(
                                    value,
                                    admiteNegativo: true,
                                  );
                                  if (parsed == null) {
                                    return 'Usa el formato 15.000 o 15.000,50.';
                                  }
                                  if (parsed <= 0) {
                                    return 'El monto debe ser mayor a cero.';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const FinanceHeading('Detalles'),
                        const SizedBox(height: AppSpacing.sm),
                        TextFormField(
                          controller: _tituloController,
                          enabled: !_guardando,
                          decoration: const InputDecoration(
                            labelText: 'Descripción',
                            hintText: 'Ej. Almuerzo o salario',
                            prefixIcon: Icon(Icons.notes_rounded),
                          ),
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.done,
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Escribe una descripción.'
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DropdownButtonFormField<String>(
                          key: ValueKey(_tipo),
                          initialValue: filtradas.isEmpty ? null : _categoriaId,
                          isExpanded: true,
                          itemHeight: null,
                          decoration: const InputDecoration(
                            labelText: 'Categoría',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                          items: [
                            for (final categoria in filtradas)
                              DropdownMenuItem(
                                value: categoria.id,
                                child: Row(
                                  children: [
                                    Icon(categoria.icono, size: 19),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(child: Text(categoria.nombre)),
                                  ],
                                ),
                              ),
                          ],
                          validator: (value) =>
                              filtradas.isNotEmpty && value == null
                              ? 'Selecciona una categoría.'
                              : null,
                          onChanged: _guardando
                              ? null
                              : (value) {
                                  if (value != null) {
                                    setState(() => _categoriaId = value);
                                  }
                                },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.calendar_today_outlined),
                          title: const Text('Fecha del movimiento'),
                          subtitle: Text(
                            Formatos.fecha(
                              _fechaElegida ??
                                  widget.movimiento?.fecha ??
                                  DateTime.now(),
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: _guardando ? null : _elegirFecha,
                        ),
                        if (widget.bolsillos.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          DropdownButtonFormField<String?>(
                            initialValue: _bolsilloId,
                            isExpanded: true,
                            itemHeight: null,
                            decoration: const InputDecoration(
                              labelText: 'Bolsillo (opcional)',
                              prefixIcon: Icon(
                                Icons.account_balance_wallet_outlined,
                              ),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Sin bolsillo'),
                              ),
                              for (final bolsillo in widget.bolsillos)
                                DropdownMenuItem(
                                  value: bolsillo.id,
                                  child: Text(bolsillo.nombre),
                                ),
                            ],
                            onChanged: _guardando
                                ? null
                                : (value) =>
                                      setState(() => _bolsilloId = value),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_errorGuardar != null) ...[
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _errorGuardar!,
                              style: TextStyle(color: cs.error),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                        FilledButton.icon(
                          onPressed: _guardando ? null : _guardar,
                          icon: _guardando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_rounded),
                          label: Text(
                            _guardando
                                ? 'Guardando…'
                                : _edicion
                                ? 'Guardar cambios'
                                : esIngreso
                                ? 'Guardar ingreso'
                                : 'Guardar gasto',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
