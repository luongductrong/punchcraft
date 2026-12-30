import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/logging/app_log.dart';
import '../features/backup/presentation/backup_screen.dart';
import '../features/backup/presentation/backup_setup_screen.dart';
import '../features/backup/presentation/backup_summary.dart';
import '../features/payroll/presentation/payroll_screen.dart';
import '../features/tasks/presentation/tasks_screen.dart';
import '../features/work_log/presentation/work_log_screen.dart';
import '../shared/l10n/app_strings.dart';
import '../shared/theme/app_theme.dart';
import 'app_view_model.dart';

class PunchcraftApp extends StatelessWidget {
  const PunchcraftApp({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return DynamicColorBuilder(builder: _buildApp);
    }
    return _buildApp(null, null);
  }

  Widget _buildApp(ColorScheme? light, ColorScheme? dark) => MaterialApp(
    title: AppStrings.workLog,
    debugShowCheckedModeBanner: true,
    theme: buildAppTheme(Brightness.light, systemColors: light),
    darkTheme: buildAppTheme(Brightness.dark, systemColors: dark),
    // themeMode: ThemeMode.system,
    themeMode: ThemeMode.light, // force light mode
    locale: const Locale('vi', 'VN'),
    supportedLocales: const [Locale('vi', 'VN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const _AppBootstrap(),
  );
}

class _AppBootstrap extends StatefulWidget {
  const _AppBootstrap();

  @override
  State<_AppBootstrap> createState() => _AppBootstrapState();
}

class _AppBootstrapState extends State<_AppBootstrap> {
  late Future<AppViewModel> _initialization;
  AppViewModel? _model;

  @override
  void initState() {
    super.initState();
    _initialization = _open();
  }

  Future<AppViewModel> _open() async {
    final AppViewModel model;
    try {
      model = await AppViewModel.open();
    } catch (error, stackTrace) {
      logError('app.open', error: error, stackTrace: stackTrace);
      rethrow;
    }
    if (mounted) {
      _model = model;
    } else {
      model.dispose();
    }
    return model;
  }

  @override
  void dispose() {
    _model?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AppViewModel>(
    future: _initialization,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final model = snapshot.data;
      if (model != null) {
        return ListenableBuilder(
          listenable: model,
          builder: (context, child) => model.backup.isLinked
              ? _AppHome(model: model)
              : BackupSetupScreen(onConnect: model.connectBackup),
        );
      }

      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(AppStrings.cannotOpenWorkLog),
              TextButton(
                onPressed: () => setState(() => _initialization = _open()),
                child: const Text(AppStrings.retry),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _AppHome extends StatefulWidget {
  const _AppHome({required this.model});

  final AppViewModel model;

  @override
  State<_AppHome> createState() => _AppHomeState();
}

class _AppHomeState extends State<_AppHome> {
  int _selectedIndex = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final backup = widget.model.backup;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) =>
          backup.setForeground(state == AppLifecycleState.resumed),
    );
    final state = WidgetsBinding.instance.lifecycleState;
    backup.setForeground(state == null || state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.model.backup.setForeground(false);
    super.dispose();
  }

  void _openBackup() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BackupScreen(
          status: widget.model.backup,
          onBackup: widget.model.backup.backupNow,
          onReconnect: _reconnectBackup,
        ),
      ),
    );
  }

  void _reconnectBackup() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => BackupSetupScreen(
          onConnect: widget.model.connectBackup,
          onConnected: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: widget.model,
      builder: (context, child) {
        final model = widget.model;
        final screen = switch (_selectedIndex) {
          0 => WorkLogScreen(
            repository: model.workLog,
            payrollStartDay: model.payrollStartDay,
          ),
          1 => TasksScreen(
            tasks: model.tasks,
            onSave: model.saveTask,
            onDelete: model.deleteTask,
          ),
          _ => PayrollScreen(
            startDay: model.payrollStartDay,
            onStartDayChanged: model.setPayrollStartDay,
            loadTotals: model.payroll.loadTotals,
            backupNotice: BackupSummary(
              status: model.backup,
              onOpen: _openBackup,
            ),
          ),
        };
        return ClipRect(
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 450),
            transitionBuilder: _tabTransition,
            layoutBuilder: _tabLayout,
            child: KeyedSubtree(key: ValueKey(_selectedIndex), child: screen),
          ),
        );
      },
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) => setState(() => _selectedIndex = index),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          label: AppStrings.workLog,
        ),
        NavigationDestination(
          icon: Icon(Icons.list_alt_outlined),
          label: AppStrings.tasks,
        ),
        NavigationDestination(
          icon: Icon(Icons.summarize_outlined),
          label: AppStrings.payrollSummary,
        ),
      ],
    ),
  );
}

Widget _tabTransition(Widget child, Animation<double> animation) =>
    DualTransitionBuilder(
      animation: animation,
      forwardBuilder: (context, progress, child) => SlideTransition(
        position: Tween(
          begin: const Offset(0.18, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(progress),
        child: FadeTransition(
          opacity: progress.drive(CurveTween(curve: Curves.easeOut)),
          child: child,
        ),
      ),
      reverseBuilder: (context, progress, child) => SlideTransition(
        position: Tween(
          begin: Offset.zero,
          end: const Offset(-0.18, 0),
        ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(progress),
        child: FadeTransition(
          opacity: ReverseAnimation(progress),
          child: child,
        ),
      ),
      child: child,
    );

Widget _tabLayout(Widget? current, List<Widget> outgoing) {
  Widget slot(Widget child, {required bool active}) => IgnorePointer(
    key: child.key,
    ignoring: !active,
    child: ExcludeSemantics(
      excluding: !active,
      child: HeroMode(enabled: active, child: child),
    ),
  );

  return Stack(
    fit: StackFit.expand,
    children: [
      // Rapid tab changes only need the latest outgoing screen on screen.
      if (outgoing.lastOrNull case final previous?)
        slot(previous, active: false),
      if (current != null) slot(current, active: true),
    ],
  );
}
