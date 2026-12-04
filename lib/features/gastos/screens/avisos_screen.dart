import 'package:flutter/material.dart';

import '../../../core/theme/app_design_system.dart';
import '../../../core/widgets/finance_components.dart';
import '../data/gasto_repository.dart';
import '../logic/notificacion_service.dart';
import '../logic/preferencias_analisis.dart';
import '../models/avisos_config.dart';

class AvisosScreen extends StatefulWidget {
  const AvisosScreen({super.key, required this.repository});

  final GastoRepository repository;

  @override
  State<AvisosScreen> createState() => _AvisosScreenState();
}

class _AvisosScreenState extends State<AvisosScreen> {
  final _servicio = NotificacionService();
  AvisosConfig? _config;
  bool _guardando = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final config = await PreferenciasAnalisis.avisos();
      if (mounted) setState(() => _config = config);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  void _mensaje(String mensaje) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mensaje)));
    }
  }

  Future<void> _guardar(
    AvisosConfig siguiente, {
    bool pedirPermiso = false,
    bool ajustarRecordatorio = false,
  }) async {
    if (_guardando) return;
    setState(() => _guardando = true);
    try {
      if (pedirPermiso && !await _servicio.solicitarPermiso()) {
        _mensaje(
          'Permite las notificaciones de Monify en los ajustes de Android.',
        );
        return;
      }
      await PreferenciasAnalisis.guardarAvisos(siguiente);
      if (mounted) setState(() => _config = siguiente);
    } catch (_) {
      _mensaje('No se pudo guardar la configuración de avisos.');
      return;
    } finally {
      if (mounted) setState(() => _guardando = false);
    }

    if (ajustarRecordatorio) {
      try {
        await _servicio.sincronizar(await _servicio.cargarConfig());
      } catch (_) {
        _mensaje('El recordatorio se volverá a sincronizar al abrir Monify.');
      }
    }
    await _servicio.evaluarFinanzas(widget.repository);
  }

  TimeOfDay _hora(int minutos) =>
      TimeOfDay(hour: minutos ~/ 60, minute: minutos % 60);

  Future<void> _elegirHora({required bool inicio}) async {
    final actual = _config!;
    final hora = await showTimePicker(
      context: context,
      initialTime: _hora(inicio ? actual.inicioSilencio : actual.finSilencio),
    );
    if (!mounted || hora == null) return;
    final minutos = hora.hour * 60 + hora.minute;
    await _guardar(
      inicio
          ? actual.copyWith(inicioSilencio: minutos)
          : actual.copyWith(finSilencio: minutos),
      ajustarRecordatorio: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return Scaffold(
      appBar: AppBar(title: const Text('Avisos inteligentes')),
      body: SafeArea(
        top: false,
        child: switch (config) {
          null when _error => Center(
            child: TextButton(
              onPressed: () {
                setState(() => _error = false);
                _cargar();
              },
              child: const Text('Reintentar cargar los avisos'),
            ),
          ),
          null => const Center(child: CircularProgressIndicator()),
          _ => ListView(
            padding: const EdgeInsets.all(AppSpacing.base),
            children: [
              const FinanceHeading(
                'Avisos financieros',
                detail:
                    'Se revisan al abrir Monify o cuando actualizas tus datos. Recibirás hasta dos por día.',
              ),
              const SizedBox(height: AppSpacing.sm),
              FinancePanel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final tipo in TipoAviso.values)
                      SwitchListTile(
                        secondary: Icon(switch (tipo) {
                          TipoAviso.presupuestoAgotado ||
                          TipoAviso.presupuestoCerca =>
                            Icons.account_balance_wallet_outlined,
                          TipoAviso.metaAlcanzada ||
                          TipoAviso.metaCerca => Icons.flag_outlined,
                          TipoAviso.resumen => Icons.bar_chart_rounded,
                        }),
                        title: Text(tipo.titulo),
                        value: config.tipos.contains(tipo),
                        onChanged: _guardando
                            ? null
                            : (activo) {
                                final tipos = {...config.tipos};
                                activo ? tipos.add(tipo) : tipos.remove(tipo);
                                _guardar(
                                  config.copyWith(tipos: tipos),
                                  pedirPermiso: activo,
                                );
                              },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const FinanceHeading(
                'Horario silencioso',
                detail:
                    'Si ambas horas coinciden, el silencio se desactiva. Los recordatorios programados dentro del horario se omiten.',
              ),
              const SizedBox(height: AppSpacing.sm),
              FinancePanel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.bedtime_outlined),
                      title: const Text('Inicio del silencio'),
                      subtitle: Text(
                        _hora(config.inicioSilencio).format(context),
                      ),
                      onTap: _guardando
                          ? null
                          : () => _elegirHora(inicio: true),
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(Icons.wb_sunny_outlined),
                      title: const Text('Fin del silencio'),
                      subtitle: Text(_hora(config.finSilencio).format(context)),
                      onTap: _guardando
                          ? null
                          : () => _elegirHora(inicio: false),
                    ),
                  ],
                ),
              ),
            ],
          ),
        },
      ),
    );
  }
}
