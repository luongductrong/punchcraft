import 'package:material_ui/material_ui.dart';

import '../features/payroll/presentation/payroll_screen.dart';
import '../features/tasks/presentation/tasks_screen.dart';
import '../features/work_log/presentation/work_log_screen.dart';
import 'app_view_model.dart';

class PunchcraftApp extends StatelessWidget {
  const PunchcraftApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Sổ công',
    debugShowCheckedModeBanner: true,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFF28664A),
      dialogTheme: const DialogThemeData(
        insetPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        constraints: BoxConstraints(minWidth: 336, maxWidth: 640),
      ),
    ),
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
    final model = await AppViewModel.open();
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
      if (model != null) return _AppHome(model: model);

      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Không mở được sổ công trên thiết bị.'),
              TextButton(
                onPressed: () => setState(() => _initialization = _open()),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _AppHome extends StatefulWidget {
  const _AppHome({required this.model, this.selectedIndex = 0});

  final AppViewModel model;
  final int selectedIndex;

  @override
  State<_AppHome> createState() => _AppHomeState();
}

class _AppHomeState extends State<_AppHome> {
  int _tabReturnCount = 0;
  bool _tabOpen = false;

  Future<void> _selectTab(int index) async {
    if (index == widget.selectedIndex || _tabOpen) return;
    _tabOpen = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _AppHome(model: widget.model, selectedIndex: index),
      ),
    );
    if (!mounted) return;
    _tabOpen = false;
    setState(() => _tabReturnCount++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: widget.model,
      builder: (context, child) {
        final model = widget.model;
        return switch (widget.selectedIndex) {
          0 => WorkLogScreen(
            key: ValueKey(_tabReturnCount),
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
            refreshVersion: _tabReturnCount,
            onStartDayChanged: model.setPayrollStartDay,
            loadTotals: model.payroll.loadTotals,
          ),
        };
      },
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: widget.selectedIndex,
      onDestinationSelected: _selectTab,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          label: 'Sổ công',
        ),
        NavigationDestination(
          icon: Icon(Icons.list_alt_outlined),
          label: 'Công việc',
        ),
        NavigationDestination(
          icon: Icon(Icons.summarize_outlined),
          label: 'Tổng kết',
        ),
      ],
    ),
  );
}
