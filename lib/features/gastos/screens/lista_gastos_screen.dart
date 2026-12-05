import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/monify_brand.dart';
import '../../../core/widgets/monify_mark.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/fecha_civil.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/utils/montos.dart';
import '../../../core/widgets/finance_components.dart';
import '../data/gasto_repository.dart';
import '../logic/insights_calculator.dart';
import '../logic/notificacion_service.dart';
import '../logic/plata_para_hoy.dart';
import '../logic/presupuesto_semanal.dart';
import '../logic/saldo_bolsillo.dart';
import '../logic/settings_service.dart';
import '../logic/transaccion_filter.dart';
import '../models/app_settings.dart';
import '../models/categoria.dart';
import '../models/gasto.dart';
import '../models/transaccion_filtro.dart';
import '../widgets/dashboard_resumen.dart';
import '../models/bolsillo.dart';
import '../widgets/gasto_card.dart';
import 'bolsillos_screen.dart';
import 'categorias_screen.dart';
import 'estadisticas_screen.dart';
import 'fiados_screen.dart';
import 'insights_screen.dart';
import 'metas_screen.dart';
import 'ajustes_screen.dart';
import 'registro_screen.dart';

class ListaGastosScreen extends StatefulWidget {
  const ListaGastosScreen({
    super.key,
    required this.repository,
    this.onSettingsChanged,
    this.onBackupRestored,
  });

  final GastoRepository repository;
  final void Function(AppSettings)? onSettingsChanged;
  final void Function(AppSettings)? onBackupRestored;

  @override
  State<ListaGastosScreen> createState() => _ListaGastosScreenState();
}

class _ListaGastosScreenState extends State<ListaGastosScreen> {
  List<Gasto> _gastos = [];
  List<Gasto> _gastosFiltrados = [];
  List<Gasto> _movimientosOrdenados = [];
  List<Bolsillo> _bolsillos = [];
  List<Categoria> _categorias = [];
  double _presupuesto = 0;
  DiaSemana _inicioSemana = DiaSemana.lunes;
  List<String> _insightMensajes = [];
  bool _cargando = true;
  String? _error;
  TransaccionFiltro _filtro = TransaccionFiltro.vacio;
  final _filter = TransaccionFilter();
  final _busquedaController = TextEditingController();
  final _movimientosController = ScrollController();
  bool _mostrarBusqueda = false;
  final _eliminando = <String>{};
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onResume: () {
        unawaited(NotificacionService().alReanudar(widget.repository));
      },
    );
    _cargarGastos();
  }

  @override
  void dispose() {
    _ciclo.dispose();
    _busquedaController.dispose();
    _movimientosController.dispose();
    super.dispose();
  }

  String _saludoDelDia() {
    final hora = DateTime.now().hour;
    if (hora < 12) return 'Buenos días';
    if (hora < 18) return 'Buenas tardes';
    return 'Buenas noches';
  }

  List<Gasto> _movimientosVisibles() =>
      _filter.aplicar(_movimientosOrdenados, _filtro);

  void _aplicarFiltros() {
    setState(() {
      _gastosFiltrados = _movimientosVisibles();
    });
  }

  void _limpiarFiltros() {
    _busquedaController.clear();
    setState(() {
      _filtro = TransaccionFiltro.vacio;
      _gastosFiltrados = _movimientosVisibles();
      _mostrarBusqueda = false;
    });
  }

  Future<void> _cargarGastos({bool mantenerVista = false}) async {
    setState(() {
      _cargando = !mantenerVista;
      _error = null;
    });
    try {
      final resultados = await Future.wait([
        widget.repository.obtenerGastos(),
        widget.repository.obtenerPresupuestoSemanal(),
        widget.repository.obtenerBolsillos(),
        widget.repository.obtenerCategorias(),
        SettingsService().cargar(),
      ]);
      if (mounted) {
        setState(() {
          _gastos = resultados[0] as List<Gasto>;
          _movimientosOrdenados = [..._gastos]
            ..sort((a, b) => b.fecha.compareTo(a.fecha));
          _presupuesto = resultados[1] as double;
          _bolsillos = resultados[2] as List<Bolsillo>;
          _categorias = resultados[3] as List<Categoria>;
          _inicioSemana = (resultados[4] as AppSettings).diaInicioSemana;
          _insightMensajes = InsightsCalculator(
            inicio: _inicioSemana,
            nombreCategoria: _nombreCategoria,
          ).calcular(_gastos).mensajes;
          _gastosFiltrados = _movimientosVisibles();
          _cargando = false;
        });
        unawaited(NotificacionService().evaluarFinanzas(widget.repository));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error al cargar los gastos.';
          _cargando = false;
        });
      }
    }
  }

  Future<void> _eliminarGasto(String id) async {
    if (!_eliminando.add(id)) return;
    try {
      await widget.repository.eliminarGasto(id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Movimiento eliminado')));
        await _cargarGastos(mantenerVista: true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo eliminar el movimiento.')),
        );
      }
    } finally {
      _eliminando.remove(id);
    }
  }

  double _total(TipoTransaccion tipo) =>
      Montos.suma(_gastos.where((g) => g.tipo == tipo).map((g) => g.monto));

  Future<void> _actualizarPresupuesto(double monto) async {
    try {
      await widget.repository.guardarPresupuestoSemanal(monto);
      if (mounted) setState(() => _presupuesto = monto);
      unawaited(NotificacionService().evaluarFinanzas(widget.repository));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el presupuesto.')),
        );
      }
    }
  }

  String _nombreCategoria(String id) =>
      _categorias.where((c) => c.id == id).firstOrNull?.nombre ?? id;

  Future<void> _navegarA(Widget screen) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _cargarGastos(mantenerVista: true);
  }

  Future<void> _abrirRegistro(TipoTransaccion tipo, {Gasto? movimiento}) async {
    final messenger = ScaffoldMessenger.of(context);
    final guardado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RegistroScreen(
          onGuardar: movimiento == null
              ? widget.repository.agregarGasto
              : widget.repository.actualizarGasto,
          movimiento: movimiento,
          bolsillos: _bolsillos,
          categorias: _categorias,
          tipoInicial: tipo,
        ),
      ),
    );
    if (!mounted || guardado != true) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          movimiento == null ? 'Movimiento guardado' : 'Movimiento actualizado',
        ),
      ),
    );
    await _cargarGastos(mantenerVista: true);
  }

  void _abrirAjustes() => _navegarA(
    AjustesScreen(
      repository: widget.repository,
      onSettingsChanged: (settings) => widget.onSettingsChanged?.call(settings),
      onBackupRestored: widget.onBackupRestored,
    ),
  );

  void _abrirBolsillos() =>
      _navegarA(BolsillosScreen(repository: widget.repository));

  void _abrirMetas() => _navegarA(MetasScreen(repository: widget.repository));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        title: Row(
          children: [
            const MonifyMark(size: 34),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                MonifyBrand.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _mostrarBusqueda
                  ? Icons.search_off_rounded
                  : Icons.search_rounded,
            ),
            onPressed: () {
              if (_movimientosController.hasClients) {
                _movimientosController.jumpTo(0);
              }
              setState(() {
                _mostrarBusqueda = !_mostrarBusqueda;
                if (!_mostrarBusqueda) {
                  _busquedaController.clear();
                  _filtro = _filtro.copyWith(limpiarBusqueda: true);
                  _gastosFiltrados = _movimientosVisibles();
                }
              });
            },
            tooltip: _mostrarBusqueda
                ? 'Cerrar búsqueda'
                : 'Buscar movimientos',
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _abrirAjustes,
            tooltip: 'Abrir ajustes',
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          switch (index) {
            case 1:
              _abrirBolsillos();
            case 2:
              _abrirRegistro(TipoTransaccion.gasto);
            case 3:
              _abrirMetas();
            case 4:
              _mostrarMenuMas();
          }
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Inicio',
          ),
          const NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            label: 'Bolsillos',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_rounded, color: cs.primary, size: 30),
            label: 'Registrar',
          ),
          const NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            label: 'Metas',
          ),
          const NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: 'Más',
          ),
        ],
      ),
    );
  }

  void _mostrarMenuMas() {
    final cs = Theme.of(context).colorScheme;

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              _MenuTile(
                icon: Icons.auto_awesome_rounded,
                label: 'Insights',
                color: cs.alerta,
                onTap: () {
                  Navigator.pop(ctx);
                  _navegarA(InsightsScreen(repository: widget.repository));
                },
              ),
              _MenuTile(
                icon: Icons.bar_chart_rounded,
                label: 'Estadísticas',
                color: cs.primary,
                onTap: () {
                  Navigator.pop(ctx);
                  _navegarA(EstadisticasScreen(repository: widget.repository));
                },
              ),
              _MenuTile(
                icon: Icons.handshake_outlined,
                label: 'Fiados',
                color: cs.tertiary,
                onTap: () {
                  Navigator.pop(ctx);
                  _navegarA(FiadosScreen(repository: widget.repository));
                },
              ),
              _MenuTile(
                icon: Icons.category_rounded,
                label: 'Categorías',
                color: cs.primary,
                onTap: () {
                  Navigator.pop(ctx);
                  _navegarA(CategoriasScreen(repository: widget.repository));
                },
              ),
              _MenuTile(
                icon: Icons.settings_rounded,
                label: 'Ajustes',
                color: cs.onSurfaceVariant,
                onTap: () {
                  Navigator.pop(ctx);
                  _abrirAjustes();
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_cargando) return const Center(child: CircularProgressIndicator());

    final cs = Theme.of(context).colorScheme;
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          FinanceEmptyState(
            icon: Icons.error_outline,
            title: _error!,
            description: 'Vuelve a intentar cargar tus movimientos.',
            action: FilledButton(
              onPressed: _cargarGastos,
              child: const Text('Reintentar'),
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = constraints.maxWidth > 680
            ? (constraints.maxWidth - 640) / 2
            : AppSpacing.lg;
        final ahora = DateTime.now();
        final calculoSemanal = PresupuestoSemanal(
          ahora: ahora,
          inicio: _inicioSemana,
        );
        final calculoHoy = PlataParaHoy(ahora: ahora, inicio: _inicioSemana);
        final ingresos = _total(TipoTransaccion.ingreso);
        final gastos = _total(TipoTransaccion.gasto);
        final saldo = Montos.desdeCentavos(
          Montos.centavos(ingresos) - Montos.centavos(gastos),
        );
        final gastadoSemana = calculoSemanal.gastadoEstaSemana(_gastos);
        final disponibleSemana = _presupuesto > 0
            ? PresupuestoSemanal.restante(
                presupuesto: _presupuesto,
                gastado: gastadoSemana,
              )
            : null;
        final header = <Widget>[
          if (_mostrarBusqueda) ...[
            _buildBarraBusqueda(),
            const SizedBox(height: AppSpacing.base),
          ],
          if (!_mostrarBusqueda) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.xs,
                children: [
                  Text(
                    _saludoDelDia(),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    Formatos.fecha(DateTime.now()),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            DashboardResumen(
              ingresos: ingresos,
              gastos: gastos,
              saldo: saldo,
              plataParaHoy: calculoHoy.calcular(
                saldo: saldo,
                disponibleSemanal: disponibleSemana,
              ),
              presupuestoSemanal: _presupuesto,
              gastadoSemana: gastadoSemana,
              disponibleSemana: disponibleSemana ?? 0,
              diasRestantes: calculoHoy.diasRestantes,
              onEditarPresupuesto: _actualizarPresupuesto,
            ),
            const SizedBox(height: AppSpacing.lg),
            _accesosRapidos(),
            const SizedBox(height: AppSpacing.lg),
            if (_bolsillos.isNotEmpty) ...[
              FinanceHeading(
                'Tus bolsillos',
                action: TextButton(
                  onPressed: _abrirBolsillos,
                  child: const Text('Ver todos'),
                ),
              ),
              FinancePanel(
                color: cs.surfaceContainerLow,
                radius: AppRadius.lg,
                child: FinanceMetricGroup(
                  metrics: [
                    for (final bolsillo in _bolsillos.take(3))
                      FinanceMetric(
                        label: bolsillo.nombre,
                        value: Formatos.moneda(
                          saldoBolsillo(bolsillo, _gastos),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ],
          FinanceHeading(
            _mostrarBusqueda
                ? 'Buscar en movimientos'
                : 'Movimientos recientes',
            detail: _filtro.estaActivo
                ? (_gastosFiltrados.length == 1
                      ? '1 resultado'
                      : '${_gastosFiltrados.length} resultados')
                : null,
            action: _filtro.estaActivo
                ? TextButton(
                    onPressed: _limpiarFiltros,
                    child: const Text('Limpiar'),
                  )
                : null,
          ),
          if (_gastos.isNotEmpty) _buildChipsFiltro(),
          const SizedBox(height: AppSpacing.sm),
          if (_gastosFiltrados.isEmpty)
            FinanceEmptyState(
              icon: Icons.receipt_long_outlined,
              title: _gastos.isEmpty
                  ? 'Aún no hay movimientos'
                  : 'No hay coincidencias',
              description: _gastos.isEmpty
                  ? 'Registra tu primer ingreso o gasto para ver tu actividad aquí.'
                  : 'Ajusta los filtros para encontrar otros movimientos.',
              action: _gastos.isEmpty
                  ? FilledButton(
                      onPressed: () => _abrirRegistro(TipoTransaccion.gasto),
                      child: const Text('Agregar movimiento'),
                    )
                  : null,
            ),
        ];
        return RefreshIndicator(
          onRefresh: _cargarGastos,
          child: ListView.builder(
            controller: _movimientosController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              inset,
              AppSpacing.sm,
              inset,
              AppSpacing.xxl,
            ),
            itemCount:
                header.length +
                _gastosFiltrados.length +
                (_insightMensajes.isEmpty || _mostrarBusqueda ? 0 : 1),
            itemBuilder: (context, index) {
              if (index < header.length) return header[index];
              final movimiento = index - header.length;
              if (movimiento == _gastosFiltrados.length) {
                return ListTile(
                  leading: Icon(Icons.insights_outlined, color: cs.primary),
                  title: const Text('Insights'),
                  subtitle: Text(_insightMensajes.first),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      _navegarA(InsightsScreen(repository: widget.repository)),
                );
              }
              final gasto = _gastosFiltrados[movimiento];
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: GastoCard(
                  gasto: gasto,
                  categorias: _categorias,
                  onEditar: () => _abrirRegistro(gasto.tipo, movimiento: gasto),
                  onEliminar: () => _eliminarGasto(gasto.id),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _accesosRapidos() {
    final cs = Theme.of(context).colorScheme;
    final actions = [
      (
        Icons.arrow_downward_rounded,
        'Registrar gasto',
        cs.negativo,
        () => _abrirRegistro(TipoTransaccion.gasto),
      ),
      (
        Icons.arrow_upward_rounded,
        'Registrar ingreso',
        cs.positivo,
        () => _abrirRegistro(TipoTransaccion.ingreso),
      ),
      (
        Icons.account_balance_wallet_outlined,
        'Bolsillos',
        cs.primary,
        _abrirBolsillos,
      ),
      (Icons.flag_outlined, 'Metas', cs.primary, _abrirMetas),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaledLabel = MediaQuery.textScalerOf(context).scale(12);
        final compact =
            constraints.maxWidth >= scaledLabel * 28 + AppSpacing.xl;
        final columns = compact
            ? 4
            : constraints.maxWidth >= scaledLabel * 17
            ? 2
            : 1;
        final width =
            (constraints.maxWidth - (columns - 1) * AppSpacing.sm) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (icon, title, color, open) in actions)
              SizedBox(
                width: width,
                child: TextButton(
                  onPressed: open,
                  style: TextButton.styleFrom(
                    backgroundColor: cs.surfaceContainerLow,
                    foregroundColor: cs.onSurface,
                    minimumSize: const Size(48, 64),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.md,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    textStyle: Theme.of(context).textTheme.labelMedium,
                  ),
                  child: Column(
                    spacing: AppSpacing.sm,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Icon(icon, size: 20, color: color),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: columns == 4
                              ? MediaQuery.textScalerOf(context).scale(34)
                              : 0,
                        ),
                        child: Center(
                          child: Text(title, textAlign: TextAlign.center),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildBarraBusqueda() {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: TextField(
        controller: _busquedaController,
        autofocus: true,
        decoration: InputDecoration(
          hintText: 'Buscar por título...',
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: _busquedaController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Borrar búsqueda',
                  onPressed: () {
                    _busquedaController.clear();
                    _filtro = _filtro.copyWith(limpiarBusqueda: true);
                    _aplicarFiltros();
                  },
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 10,
            horizontal: 16,
          ),
        ),
        onChanged: (valor) {
          _filtro = valor.isEmpty
              ? _filtro.copyWith(limpiarBusqueda: true)
              : _filtro.copyWith(busqueda: valor);
          _aplicarFiltros();
        },
      ),
    );
  }

  Widget _buildChipsFiltro() {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          FilterChip(
            label: const Text('Ingreso'),
            selected: _filtro.tipo == TipoTransaccion.ingreso,
            onSelected: (sel) {
              setState(() {
                _filtro = sel
                    ? _filtro.copyWith(tipo: TipoTransaccion.ingreso)
                    : _filtro.copyWith(limpiarTipo: true);
              });
              _aplicarFiltros();
            },
            selectedColor: colorScheme.primaryContainer,
          ),
          FilterChip(
            label: const Text('Gasto'),
            selected: _filtro.tipo == TipoTransaccion.gasto,
            onSelected: (sel) {
              setState(() {
                _filtro = sel
                    ? _filtro.copyWith(tipo: TipoTransaccion.gasto)
                    : _filtro.copyWith(limpiarTipo: true);
              });
              _aplicarFiltros();
            },
            selectedColor: colorScheme.primaryContainer,
          ),
          if (_filtro.categoriaId case final id?)
            InputChip(
              label: Text(_nombreCategoria(id)),
              selected: true,
              onPressed: _mostrarSelectorCategoria,
              onDeleted: () {
                _filtro = _filtro.copyWith(limpiarCategoria: true);
                _aplicarFiltros();
              },
              deleteButtonTooltipMessage: 'Quitar filtro de categoría',
            )
          else
            ActionChip(
              label: const Text('Categoría'),
              onPressed: _mostrarSelectorCategoria,
            ),
          if (_filtro.fechaDesde != null || _filtro.fechaHasta != null)
            InputChip(
              label: Text(_formatoRangoFechas()),
              selected: true,
              onPressed: _mostrarSelectorFechas,
              onDeleted: () {
                _filtro = _filtro.copyWith(
                  limpiarFechaDesde: true,
                  limpiarFechaHasta: true,
                );
                _aplicarFiltros();
              },
              deleteButtonTooltipMessage: 'Quitar filtro de fechas',
            )
          else
            ActionChip(
              label: const Text('Fechas'),
              onPressed: _mostrarSelectorFechas,
            ),
          if (_filtro.bolsilloId case final id?)
            InputChip(
              label: Text(
                _bolsillos.where((b) => b.id == id).firstOrNull?.nombre ??
                    'Bolsillo',
              ),
              selected: true,
              onPressed: _mostrarSelectorBolsillo,
              onDeleted: () {
                _filtro = _filtro.copyWith(limpiarBolsillo: true);
                _aplicarFiltros();
              },
              deleteButtonTooltipMessage: 'Quitar filtro de bolsillo',
            )
          else if (_bolsillos.isNotEmpty)
            ActionChip(
              label: const Text('Bolsillo'),
              onPressed: _mostrarSelectorBolsillo,
            ),
        ],
      ),
    );
  }

  void _mostrarSelectorCategoria() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Seleccionar categoría',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          ..._categorias.map(
            (cat) => ListTile(
              leading: Icon(cat.icono, size: 20),
              title: Text(cat.nombre),
              trailing: _filtro.categoriaId == cat.id
                  ? const Icon(Icons.check)
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                _filtro = _filtro.copyWith(categoriaId: cat.id);
                _aplicarFiltros();
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _mostrarSelectorBolsillo() async {
    final elegido = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(title: Text('Seleccionar bolsillo')),
          for (final bolsillo in _bolsillos)
            ListTile(
              title: Text(bolsillo.nombre),
              selected: _filtro.bolsilloId == bolsillo.id,
              onTap: () => Navigator.pop(ctx, bolsillo.id),
            ),
        ],
      ),
    );
    if (elegido != null && mounted) {
      _filtro = _filtro.copyWith(bolsilloId: elegido);
      _aplicarFiltros();
    }
  }

  Future<void> _mostrarSelectorFechas() async {
    final hoy = FechaCivil.dia(DateTime.now());
    final primeraFecha = _gastos.fold(
      DateTime(1900),
      (anterior, g) => FechaCivil.dia(g.fecha).isBefore(anterior)
          ? FechaCivil.dia(g.fecha)
          : anterior,
    );
    final rango = await showDateRangePicker(
      context: context,
      firstDate: primeraFecha,
      lastDate: hoy,
      initialDateRange: _filtro.fechaDesde != null && _filtro.fechaHasta != null
          ? DateTimeRange(start: _filtro.fechaDesde!, end: _filtro.fechaHasta!)
          : null,
    );
    if (rango != null && mounted) {
      _filtro = _filtro.copyWith(
        fechaDesde: rango.start,
        fechaHasta: rango.end,
      );
      _aplicarFiltros();
    }
  }

  String _formatoRangoFechas() {
    String fmt(DateTime d) => '${d.day}/${d.month}/${d.year}';
    if (_filtro.fechaDesde != null && _filtro.fechaHasta != null) {
      return '${fmt(_filtro.fechaDesde!)} - ${fmt(_filtro.fechaHasta!)}';
    }
    if (_filtro.fechaDesde != null) return 'Desde ${fmt(_filtro.fechaDesde!)}';
    return 'Hasta ${fmt(_filtro.fechaHasta!)}';
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: Theme.of(
          context,
        ).colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
      onTap: onTap,
    );
  }
}
