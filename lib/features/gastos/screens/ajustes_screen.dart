import 'package:flutter/material.dart';

import '../../../core/monify_brand.dart';
import '../../../core/theme/app_design_system.dart';
import '../../../core/utils/formatos.dart';
import '../../../core/widgets/monify_mark.dart';
import '../../../core/widgets/finance_components.dart';

import '../data/almacen_local.dart';
import '../data/gasto_repository.dart';
import '../logic/backup_service.dart';
import '../logic/notificacion_service.dart';
import '../logic/settings_service.dart';
import '../models/app_settings.dart';
import '../models/notificacion_config.dart';
import '../widgets/appearance_scope.dart';
import '../widgets/editar_presupuesto.dart';
import 'acerca_de_screen.dart';
import 'avisos_screen.dart';
import 'personalizacion_screen.dart';

class AjustesScreen extends StatefulWidget {
  const AjustesScreen({
    super.key,
    required this.repository,
    required this.onSettingsChanged,
    this.onBackupRestored,
  });

  final GastoRepository repository;
  final void Function(AppSettings) onSettingsChanged;
  final void Function(AppSettings)? onBackupRestored;

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  final _settingsService = SettingsService();
  final _notifService = NotificacionService();
  AppSettings _settings = const AppSettings();
  bool _cargando = true;
  bool _importando = false;
  bool _ajustandoRecordatorio = false;
  int _espacioBytes = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final results = await Future.wait([
      _settingsService.cargar(),
      _settingsService.espacioUtilizado(),
    ]);
    if (mounted) {
      setState(() {
        _settings = results[0] as AppSettings;
        _espacioBytes = results[1] as int;
        _cargando = false;
      });
    }
  }

  Future<void> _actualizar(AppSettings nueva) async {
    setState(() => _settings = nueva);
    await _settingsService.guardar(
      nueva,
      incluirApariencia: false,
      incluirPresupuesto: false,
    );
    widget.onSettingsChanged(nueva);
  }

  Future<void> _sincNotificaciones() async {
    await _notifService.guardarConfig(
      NotificacionConfig(
        activado: _settings.notificacionesActivas,
        hora: _settings.horaRecordatorio,
        minuto: _settings.minutoRecordatorio,
      ),
    );
  }

  String _formatearEspacio(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.base,
                  AppSpacing.sm,
                  AppSpacing.base,
                  AppSpacing.lg,
                ),
                children: [
                  const FinancePanel(
                    child: Row(
                      children: [
                        MonifyMark(size: 52),
                        SizedBox(width: AppSpacing.base),
                        Expanded(
                          child: FinanceHeading(
                            MonifyBrand.name,
                            detail: MonifyBrand.tagline,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildGrupo('Apariencia', [_tilePersonalizacion(cs)]),
                  _buildGrupo('Finanzas', [
                    _tileMoneda(cs),
                    _tileFormatoFecha(cs),
                    _tilePresupuesto(cs),
                    _tileDiaInicio(cs),
                  ]),
                  _buildGrupo('Notificaciones', [
                    _tileNotifActivas(),
                    _tileHoraRecordatorio(cs),
                    ListTile(
                      leading: _iconContainer(
                        Icons.notifications_active_outlined,
                        cs,
                      ),
                      title: const Text('Avisos inteligentes'),
                      subtitle: const Text(
                        'Presupuesto, metas y resumen semanal',
                      ),
                      trailing: _chevron(cs),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              AvisosScreen(repository: widget.repository),
                        ),
                      ),
                    ),
                  ]),
                  _buildGrupo('Datos y respaldos', [
                    _tileExportar(cs),
                    _tileImportar(cs),
                    _tileEspacio(cs),
                    _tileReiniciarDatos(cs),
                  ]),
                  _buildGrupo('Información de Monify', [
                    _tileReiniciarOnboarding(),
                    _tileVersion(),
                    _tileEquipo(),
                    _tilePolitica(),
                    _tileTerminos(),
                  ]),
                ],
              ),
            ),
    );
  }

  Widget _buildGrupo(String title, List<Widget> tiles) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          FinanceHeading(title),
          FinancePanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < tiles.length; i++) ...[
                  tiles[i],
                  if (i < tiles.length - 1)
                    const Divider(height: 1, indent: 56),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tileMoneda(ColorScheme cs) {
    return ListTile(
      leading: _iconContainer(Icons.attach_money_rounded, cs),
      title: const Text('Moneda'),
      subtitle: Text(_settings.moneda),
      trailing: _chevron(cs),
      onTap: () async {
        final seleccion = await showDialog<String>(
          context: context,
          builder: (_) => SimpleDialog(
            title: const Text('Seleccionar moneda'),
            children: AppSettings.monedas
                .map(
                  (m) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, m),
                    child: Text(
                      m,
                      style: TextStyle(
                        fontWeight: m == _settings.moneda
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        );
        if (seleccion != null && seleccion != _settings.moneda) {
          await _actualizar(_settings.copyWith(moneda: seleccion));
        }
      },
    );
  }

  Widget _tileFormatoFecha(ColorScheme cs) {
    return ListTile(
      leading: _iconContainer(Icons.calendar_today_rounded, cs),
      title: const Text('Formato de fecha'),
      subtitle: Text(_settings.formatoFechaLabel),
      trailing: _chevron(cs),
      onTap: () async {
        final seleccion = await showDialog<FormatoFecha>(
          context: context,
          builder: (_) => SimpleDialog(
            title: const Text('Formato de fecha'),
            children: FormatoFecha.values
                .map(
                  (f) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, f),
                    child: Text(
                      AppSettings(formatoFecha: f).formatoFechaLabel,
                      style: TextStyle(
                        fontWeight: f == _settings.formatoFecha
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        );
        if (seleccion != null && seleccion != _settings.formatoFecha) {
          await _actualizar(_settings.copyWith(formatoFecha: seleccion));
        }
      },
    );
  }

  Widget _tilePersonalizacion(ColorScheme cs) {
    final appearance = AppearanceScope.of(context);
    return ListTile(
      leading: _iconContainer(Icons.palette_outlined, cs),
      title: const Text('Personalización'),
      subtitle: Text(appearance.palette.label),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PersonalizacionScreen()),
      ),
    );
  }

  Widget _tilePresupuesto(ColorScheme cs) {
    return ListTile(
      leading: _iconContainer(Icons.account_balance_wallet_rounded, cs),
      title: const Text('Presupuesto semanal'),
      subtitle: Text(
        _settings.presupuestoSemanal > 0
            ? Formatos.moneda(_settings.presupuestoSemanal)
            : 'Sin configurar',
      ),
      trailing: _chevron(cs),
      onTap: () async {
        final monto = await editarPresupuesto(
          context,
          _settings.presupuestoSemanal,
        );
        if (monto == null || !mounted) return;
        try {
          await widget.repository.guardarPresupuestoSemanal(monto);
          if (!mounted) return;
          final nuevos = _settings.copyWith(presupuestoSemanal: monto);
          setState(() => _settings = nuevos);
          widget.onSettingsChanged(nuevos);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('No se pudo guardar el presupuesto.'),
              ),
            );
          }
        }
      },
    );
  }

  Widget _tileDiaInicio(ColorScheme cs) {
    return ListTile(
      leading: _iconContainer(Icons.today_rounded, cs),
      title: const Text('Inicio de semana'),
      subtitle: Text(_settings.diaInicioSemanaLabel),
      trailing: _chevron(cs),
      onTap: () async {
        final seleccion = await showDialog<DiaSemana>(
          context: context,
          builder: (_) => SimpleDialog(
            title: const Text('Día de inicio'),
            children: DiaSemana.values
                .map(
                  (d) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, d),
                    child: Text(
                      AppSettings(diaInicioSemana: d).diaInicioSemanaLabel,
                      style: TextStyle(
                        fontWeight: d == _settings.diaInicioSemana
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        );
        if (seleccion != null && seleccion != _settings.diaInicioSemana) {
          await _actualizar(_settings.copyWith(diaInicioSemana: seleccion));
        }
      },
    );
  }

  Widget _tileReiniciarDatos(ColorScheme cs) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: cs.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.restore_rounded, color: cs.error, size: 20),
      ),
      title: Text('Reiniciar datos', style: TextStyle(color: cs.error)),
      subtitle: const Text('Elimina todos los datos de demostración'),
      onTap: () async {
        final confirmar = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Reiniciar datos'),
            content: const Text(
              'Se eliminarán todos los gastos, bolsillos, fiados y metas. '
              'Esta acción no se puede deshacer.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: cs.error),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Reiniciar'),
              ),
            ],
          ),
        );
        if (confirmar == true && mounted) {
          final gastos = await widget.repository.obtenerGastos();
          for (final g in gastos) {
            await widget.repository.eliminarGasto(g.id);
          }
          final bolsillos = await widget.repository.obtenerBolsillos();
          for (final b in bolsillos) {
            await widget.repository.eliminarBolsillo(b.id);
          }
          final fiados = await widget.repository.obtenerFiados();
          for (final f in fiados) {
            await widget.repository.eliminarFiado(f.id);
          }
          final metas = await widget.repository.obtenerMetas();
          for (final m in metas) {
            await widget.repository.eliminarMeta(m.id);
          }
          await widget.repository.guardarPresupuestoSemanal(0);
          await _actualizar(_settings.copyWith(presupuestoSemanal: 0));
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Datos reiniciados')));
          }
        }
      },
    );
  }

  Widget _tileNotifActivas() {
    final cs = Theme.of(context).colorScheme;
    return SwitchListTile(
      secondary: _iconContainer(Icons.notifications_outlined, cs),
      title: const Text('Recordatorios'),
      subtitle: const Text('Recibe un aviso para registrar gastos'),
      value: _settings.notificacionesActivas,
      onChanged: _ajustandoRecordatorio ? null : _cambiarRecordatorio,
    );
  }

  Future<void> _cambiarRecordatorio(bool activo) async {
    setState(() => _ajustandoRecordatorio = true);
    try {
      if (activo && !await _notifService.solicitarPermiso()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Permite las notificaciones de Monify en los ajustes de Android.',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      await _actualizar(_settings.copyWith(notificacionesActivas: activo));
      await _sincNotificaciones();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo sincronizar el recordatorio.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _ajustandoRecordatorio = false);
    }
  }

  Widget _tileHoraRecordatorio(ColorScheme cs) {
    return ListTile(
      enabled: _settings.notificacionesActivas,
      leading: _iconContainer(Icons.access_time_rounded, cs),
      title: const Text('Hora del recordatorio'),
      subtitle: Text(
        TimeOfDay(
          hour: _settings.horaRecordatorio,
          minute: _settings.minutoRecordatorio,
        ).format(context),
      ),
      trailing: _chevron(cs),
      onTap: _settings.notificacionesActivas
          ? () async {
              final hora = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: _settings.horaRecordatorio,
                  minute: _settings.minutoRecordatorio,
                ),
              );
              if (hora != null) {
                await _actualizar(
                  _settings.copyWith(
                    horaRecordatorio: hora.hour,
                    minutoRecordatorio: hora.minute,
                  ),
                );
                await _sincNotificaciones();
              }
            }
          : null,
    );
  }

  Widget _tileExportar(ColorScheme cs) {
    return ListTile(
      leading: _iconContainer(Icons.upload_rounded, cs),
      title: const Text('Exportar respaldo'),
      subtitle: const Text('Guardar datos en archivo JSON'),
      onTap: () async {
        try {
          await BackupService(widget.repository).compartir();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Error al exportar: $e')));
          }
        }
      },
    );
  }

  Widget _tileImportar(ColorScheme cs) {
    return ListTile(
      leading: _iconContainer(Icons.download_rounded, cs),
      title: const Text('Importar respaldo'),
      subtitle: const Text('Restaurar desde archivo JSON'),
      onTap: _importando ? null : _importarRespaldo,
    );
  }

  Future<void> _importarRespaldo() async {
    setState(() => _importando = true);
    try {
      final backup = BackupService(widget.repository);
      final datos = await backup.seleccionarArchivo();
      if (datos == null || !mounted) return;
      await backup.comprobar(datos);
      if (!mounted) return;
      if (!await _confirmarRespaldo()) return;
      final anteriores = _settings;
      final nuevos = await backup.importar(datos);
      if (!mounted) return;
      await _cargar();
      if (!mounted) return;
      widget.onBackupRestored?.call(_settings);
      var mensaje = nuevos == 0
          ? 'Respaldo comprobado. No hay registros nuevos.'
          : 'Respaldo importado. Registros nuevos: $nuevos.';
      final preferencias = datos['preferencias'];
      if ((preferencias is Map &&
              preferencias.containsKey('avisosFinancieros')) ||
          anteriores.notificacionesActivas != _settings.notificacionesActivas ||
          anteriores.horaRecordatorio != _settings.horaRecordatorio ||
          anteriores.minutoRecordatorio != _settings.minutoRecordatorio) {
        try {
          await _notifService.sincronizar(
            NotificacionConfig(
              activado: _settings.notificacionesActivas,
              hora: _settings.horaRecordatorio,
              minuto: _settings.minutoRecordatorio,
            ),
          );
        } catch (_) {
          mensaje =
              '$mensaje El recordatorio de Android se reintentará al abrir Monify.';
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(mensaje)));
      }
    } on FormatException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is RestauracionPendiente
                  ? error.toString()
                  : 'No se pudo completar la restauración.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _importando = false);
    }
  }

  Future<bool> _confirmarRespaldo() async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Restaurar respaldo'),
          content: const Text(
            'Se agregarán los registros nuevos y se aplicarán el presupuesto '
            'y las preferencias incluidos en el archivo. Los registros coincidentes se conservarán.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Restaurar'),
            ),
          ],
        ),
      ) ??
      false;

  Widget _tileEspacio(ColorScheme cs) {
    return ListTile(
      leading: _iconContainer(Icons.storage_rounded, cs),
      title: const Text('Espacio utilizado'),
      subtitle: Text(_formatearEspacio(_espacioBytes)),
    );
  }

  Widget _tileVersion() {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: _iconContainer(Icons.info_outline_rounded, cs),
      title: const Text('Versión'),
      subtitle: const Text('1.0.0'),
    );
  }

  Widget _tileEquipo() {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: _iconContainer(Icons.info_rounded, cs),
      title: const Text('Acerca de ${MonifyBrand.name}'),
      trailing: _chevron(cs),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const AcercaDeScreen())),
    );
  }

  Widget _tilePolitica() {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: _iconContainer(Icons.privacy_tip_outlined, cs),
      title: const Text('Política de privacidad'),
      trailing: _chevron(cs),
      onTap: () => _mostrarTextoLegal(
        'Política de privacidad',
        '${MonifyBrand.name} respeta tu privacidad.\n\n'
            '• Todos tus datos se almacenan localmente en tu dispositivo.\n'
            '• No recopilamos, transmitimos ni compartimos información personal.\n'
            '• No utilizamos servicios de análisis ni rastreo.\n'
            '• Al desinstalar la app, todos los datos se eliminan automáticamente.\n\n'
            'Última actualización: junio 2026.',
      ),
    );
  }

  Widget _tileTerminos() {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: _iconContainer(Icons.description_outlined, cs),
      title: const Text('Términos y condiciones'),
      trailing: _chevron(cs),
      onTap: () => _mostrarTextoLegal(
        'Términos y condiciones',
        'Al usar ${MonifyBrand.name} aceptas los siguientes términos:\n\n'
            '• La app se proporciona "tal cual", sin garantías.\n'
            '• ${MonifyBrand.name} es una herramienta de registro personal y no constituye asesoría financiera.\n'
            '• Eres responsable de la exactitud de los datos que ingreses.\n'
            '• No nos hacemos responsables por pérdida de datos debido a fallos del dispositivo.\n'
            '• Te recomendamos hacer respaldos periódicos desde Ajustes > Exportar respaldo.\n\n'
            'Última actualización: junio 2026.',
      ),
    );
  }

  Widget _tileReiniciarOnboarding() {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: _iconContainer(Icons.replay_rounded, cs),
      title: const Text('Repetir tutorial inicial'),
      subtitle: const Text('Volver a ver la guía de bienvenida'),
      trailing: _chevron(cs),
      onTap: () async {
        await _actualizar(_settings.copyWith(onboardingCompletado: false));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('El tutorial se mostrará al reiniciar la app'),
            ),
          );
        }
      },
    );
  }

  Widget _iconContainer(IconData icon, ColorScheme cs, {Color? color}) {
    final c = color ?? cs.primary;
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: c, size: 20),
    );
  }

  Widget _chevron(ColorScheme cs) {
    return Icon(
      Icons.chevron_right_rounded,
      size: 22,
      color: cs.onSurfaceVariant.withValues(alpha: 0.5),
    );
  }

  void _mostrarTextoLegal(String titulo, String contenido) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(titulo),
        content: SingleChildScrollView(child: Text(contenido)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}
