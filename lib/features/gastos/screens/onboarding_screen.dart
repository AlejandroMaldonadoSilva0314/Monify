import 'package:flutter/material.dart';

import '../../../core/monify_brand.dart';
import '../../../core/widgets/monify_mark.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/utils/montos.dart';
import '../data/gasto_repository.dart';
import '../logic/settings_service.dart';
import '../logic/plata_para_hoy.dart';
import '../logic/presupuesto_semanal.dart';
import '../models/app_settings.dart';
import '../models/bolsillo.dart';
import '../models/categoria.dart';
import '../models/gasto.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.repository,
    required this.onCompleted,
  });

  final GastoRepository repository;
  final void Function(AppSettings) onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  final _settingsService = SettingsService();
  int _paginaActual = 0;

  final _presupuestoController = TextEditingController();
  final _bolsilloNombreController = TextEditingController();
  final _bolsilloMontoController = TextEditingController();
  final _txTituloController = TextEditingController();
  final _txMontoController = TextEditingController();
  String _txCategoriaId = 'comida';

  bool _txRegistrada = false;

  double? _presupuestoFinal;
  double? _estimadoDiario;
  String? _errorPresupuesto;
  String? _errorBolsillo;
  String? _errorTransaccion;
  String? _bolsilloNombre;
  String? _txTitulo;
  double? _txMonto;

  @override
  void dispose() {
    _pageController.dispose();
    _presupuestoController.dispose();
    _bolsilloNombreController.dispose();
    _bolsilloMontoController.dispose();
    _txTituloController.dispose();
    _txMontoController.dispose();
    super.dispose();
  }

  void _siguiente() {
    if (_paginaActual < 4) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _omitir() async {
    await _completarOnboarding();
  }

  Future<void> _completarOnboarding() async {
    final presupuesto = _presupuestoFinal;
    if (presupuesto != null) {
      await widget.repository.guardarPresupuestoSemanal(presupuesto);
    }
    final settings = (await _settingsService.cargar()).copyWith(
      onboardingCompletado: true,
    );
    await _settingsService.guardar(
      settings,
      incluirApariencia: false,
      incluirPresupuesto: false,
    );
    if (mounted) widget.onCompleted(settings);
  }

  void _guardarPresupuesto() {
    final texto = _presupuestoController.text.trim();
    final error = Montos.validar(texto, admiteVacio: true, admiteCero: true);
    setState(() => _errorPresupuesto = error);
    if (error != null) return;
    _presupuestoFinal = Montos.interpretar(texto);
    _siguiente();
  }

  Future<void> _guardarBolsillo() async {
    final nombre = _bolsilloNombreController.text.trim();
    final texto = _bolsilloMontoController.text.trim();
    if (nombre.isNotEmpty || texto.isNotEmpty) {
      final error = Montos.validar(
        texto,
        admiteVacio: true,
        admiteCero: true,
        admiteNegativo: true,
      );
      setState(
        () => _errorBolsillo =
            error ??
            (nombre.isEmpty ? 'Escribe el nombre del bolsillo.' : null),
      );
      if (_errorBolsillo != null) return;
      await widget.repository.agregarBolsillo(
        Bolsillo(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          nombre: nombre,
          saldoInicial: Montos.interpretar(texto, admiteNegativo: true) ?? 0,
        ),
      );
      _bolsilloNombre = nombre;
    }
    if (mounted) _siguiente();
  }

  Future<void> _guardarTransaccion() async {
    final titulo = _txTituloController.text.trim();
    final texto = _txMontoController.text.trim();
    if (titulo.isNotEmpty || texto.isNotEmpty) {
      final error = Montos.validar(texto);
      setState(
        () => _errorTransaccion =
            error ?? (titulo.isEmpty ? 'Escribe una descripción.' : null),
      );
      if (_errorTransaccion != null) return;
      final monto = Montos.interpretar(texto)!;
      await widget.repository.agregarGasto(
        Gasto(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          titulo: titulo,
          monto: monto,
          categoriaId: _txCategoriaId,
          fecha: DateTime.now(),
        ),
      );
      _txTitulo = titulo;
      _txMonto = monto;
      _txRegistrada = true;
    }

    final settings = await _settingsService.cargar();
    final presupuesto = _presupuestoFinal ?? settings.presupuestoSemanal;
    if (presupuesto > 0) {
      final movimientos = await widget.repository.obtenerGastos();
      final ahora = DateTime.now();
      final inicio = settings.diaInicioSemana;
      final saldo = Montos.suma(
        movimientos.map(
          (g) => g.tipo == TipoTransaccion.ingreso ? g.monto : -g.monto,
        ),
      );
      final restante = PresupuestoSemanal(
        ahora: ahora,
        inicio: inicio,
      ).disponible(presupuesto: presupuesto, gastos: movimientos);
      _estimadoDiario = PlataParaHoy(
        ahora: ahora,
        inicio: inicio,
      ).calcular(saldo: saldo, disponibleSemanal: restante);
    }
    if (mounted) setState(_siguiente);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.base,
                AppSpacing.sm,
                0,
              ),
              child: Row(
                children: [
                  Expanded(child: _buildIndicador(cs)),
                  TextButton(
                    onPressed: _omitir,
                    child: Text(
                      'Omitir',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _paginaActual = i),
                children: [
                  _paso1Bienvenida(cs),
                  _paso2Presupuesto(cs),
                  _paso3Bolsillo(cs),
                  _paso4Transaccion(cs),
                  _paso5Resumen(cs),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIndicador(ColorScheme cs) {
    final progress = 'Paso ${_paginaActual + 1} de 5';
    return Semantics(
      liveRegion: true,
      label: progress,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          Text(progress, style: Theme.of(context).textTheme.labelLarge),
          Row(
            spacing: AppSpacing.xs,
            children: [
              for (var i = 0; i < 5; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= _paginaActual
                          ? cs.primary
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _paso1Bienvenida(ColorScheme cs) {
    return _pasoBase(
      icono: const MonifyMark(size: 96),
      titulo: 'Bienvenido a ${MonifyBrand.name}',
      descripcion:
          '${MonifyBrand.tagline}\n\n'
          '"Plata para Hoy" te muestra cuánto puedes gastar hoy '
          'basado en tu presupuesto semanal y lo que ya gastaste. '
          'Así siempre sabes si vas bien o te estás pasando.',
      cs: cs,
      boton: 'Comenzar',
      onBoton: _siguiente,
    );
  }

  Widget _paso2Presupuesto(ColorScheme cs) {
    return _pasoBase(
      icono: _iconoPaso(Icons.account_balance_wallet_rounded, cs),
      titulo: 'Tu presupuesto semanal',
      descripcion:
          '¿Cuánto quieres gastar por semana?\n'
          'Esto calcula tu "Plata para Hoy" automáticamente.',
      cs: cs,
      contenidoExtra: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: TextField(
          controller: _presupuestoController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            color: cs.primary,
            letterSpacing: -0.5,
          ),
          decoration: InputDecoration(
            prefixText: '\$ ',
            errorText: _errorPresupuesto,
            hintText: '150000',
          ),
        ),
      ),
      boton: 'Siguiente',
      onBoton: _guardarPresupuesto,
    );
  }

  Widget _paso3Bolsillo(ColorScheme cs) {
    return _pasoBase(
      icono: _iconoPaso(Icons.wallet_rounded, cs),
      titulo: 'Crea un bolsillo',
      descripcion:
          'Los bolsillos separan tu plata por propósito.\n'
          'Ejemplo: "Arriendo", "Mercado", "Ahorros".\n'
          'Este paso es opcional.',
      cs: cs,
      contenidoExtra: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _bolsilloNombreController,
              decoration: const InputDecoration(
                labelText: 'Nombre del bolsillo',
                hintText: 'Ej: Mercado',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bolsilloMontoController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                prefixText: '\$ ',
                errorText: _errorBolsillo,
                labelText: 'Saldo inicial (opcional)',
                hintText: '0',
              ),
            ),
          ],
        ),
      ),
      boton: 'Siguiente',
      onBoton: _guardarBolsillo,
    );
  }

  Widget _paso4Transaccion(ColorScheme cs) {
    return _pasoBase(
      icono: _iconoPaso(Icons.receipt_long_rounded, cs),
      titulo: 'Registra tu primer gasto',
      descripcion: '¿En qué gastaste hoy?',
      cs: cs,
      contenidoExtra: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _txTituloController,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                hintText: 'Ej: Almuerzo',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _txMontoController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                prefixText: '\$ ',
                errorText: _errorTransaccion,
                labelText: 'Monto',
                hintText: '12000',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _txCategoriaId,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: Categoria.predeterminadas
                  .map(
                    (c) => DropdownMenuItem(value: c.id, child: Text(c.nombre)),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _txCategoriaId = v);
              },
            ),
          ],
        ),
      ),
      boton: 'Registrar',
      onBoton: _guardarTransaccion,
    );
  }

  Widget _paso5Resumen(ColorScheme cs) {
    return _pasoBase(
      icono: _iconoPaso(Icons.check_circle_rounded, cs),
      titulo: '¡Todo listo!',
      descripcion: 'Tu app está configurada.',
      cs: cs,
      contenidoExtra: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cs.cardSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((_presupuestoFinal ?? 0) > 0)
                _resumenItem(
                  Icons.account_balance_wallet_rounded,
                  'Presupuesto semanal',
                  Formatos.moneda(_presupuestoFinal!),
                  cs,
                ),
              if (_estimadoDiario != null)
                _resumenItem(
                  Icons.today_rounded,
                  'Plata para Hoy',
                  Formatos.moneda(_estimadoDiario!),
                  cs,
                ),
              if (_bolsilloNombre != null)
                _resumenItem(
                  Icons.wallet_rounded,
                  'Bolsillo creado',
                  _bolsilloNombre!,
                  cs,
                ),
              if (_txRegistrada && _txTitulo != null)
                _resumenItem(
                  Icons.receipt_long_rounded,
                  'Primer gasto',
                  '$_txTitulo · ${Formatos.moneda(_txMonto!)}',
                  cs,
                ),
              if ((_presupuestoFinal ?? 0) == 0 &&
                  _estimadoDiario == null &&
                  _bolsilloNombre == null &&
                  !_txRegistrada)
                Text(
                  'Puedes configurar todo desde Ajustes.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
            ],
          ),
        ),
      ),
      boton: 'Ir al Dashboard',
      onBoton: _completarOnboarding,
    );
  }

  Widget _resumenItem(
    IconData icono,
    String label,
    String valor,
    ColorScheme cs,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icono, size: 18, color: cs.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                ),
                Text(
                  valor,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconoPaso(IconData icono, ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
      ),
      child: Icon(icono, size: 48, color: cs.onPrimaryContainer),
    );
  }

  Widget _pasoBase({
    required Widget icono,
    required String titulo,
    required String descripcion,
    required ColorScheme cs,
    required String boton,
    required VoidCallback onBoton,
    Widget? contenidoExtra,
  }) {
    final textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 2 * AppSpacing.xl).clamp(
                0.0,
                double.infinity,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xl),
                  child: Column(
                    children: [
                      icono,
                      const SizedBox(height: AppSpacing.xxl),
                      Text(
                        titulo,
                        style: textTheme.displayMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        descripcion,
                        style: textTheme.bodyLarge?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (contenidoExtra != null) ...[
                        const SizedBox(height: AppSpacing.xl),
                        contenidoExtra,
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xl),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(onPressed: onBoton, child: Text(boton)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
