import 'package:flutter/widgets.dart';

import '../../../core/theme/monify_palette.dart';
import '../models/app_settings.dart';

class AppearanceScope extends InheritedWidget {
  const AppearanceScope({
    super.key,
    required this.palette,
    required this.mode,
    required this.selectPalette,
    required this.selectMode,
    required super.child,
  });

  final MonifyPalette palette;
  final TemaApp mode;
  final Future<void> Function(MonifyPalette) selectPalette;
  final Future<void> Function(TemaApp) selectMode;

  static AppearanceScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()!;

  @override
  bool updateShouldNotify(AppearanceScope oldWidget) =>
      oldWidget.palette != palette || oldWidget.mode != mode;
}
