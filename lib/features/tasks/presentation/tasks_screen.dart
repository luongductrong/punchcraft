import 'package:material_ui/material_ui.dart';

import '../../../core/logging/app_log.dart';
import '../../../shared/formatting/display_format.dart';
import '../../../shared/formatting/exact_value.dart';
import '../../../shared/formatting/grouped_number_input.dart';
import '../../../shared/l10n/app_strings.dart';
import '../domain/task_definition.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({
    super.key,
    required this.tasks,
    required this.onSave,
    required this.onDelete,
  });

  final List<TaskDefinition> tasks;
  final Future<void> Function(
    int? id,
    String name,
    ExactValue rate,
    int targetId, {
    String? unit,
  })
  onSave;
  final Future<void> Function(int id) onDelete;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  bool _busy = false;

  Future<void> _editTask([TaskDefinition? task]) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _TaskEditorDialog(
        tasks: widget.tasks,
        task: task,
        onSave: (name, rate, target, unit) =>
            widget.onSave(task?.id, name, rate, target, unit: unit),
      ),
    );
  }

  Future<void> _confirmDelete(TaskDefinition task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.deleteTaskTitle),
        content: Text(AppStrings.deleteTaskPrompt(task.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await widget.onDelete(task.id);
      if (mounted) _showMessage(AppStrings.taskDeleted);
    } catch (error, stackTrace) {
      logError('tasks.delete', error: error, stackTrace: stackTrace);
      if (mounted) _showMessage(_taskErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _targetName(int? id) {
    if (id == TaskDefinition.vndId) return AppStrings.currencyCode;
    for (final task in widget.tasks) {
      if (task.id == id) return task.name;
    }
    return AppStrings.noConversionTargetSelected;
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks.where((task) => !task.isCurrency).toList();
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.tasks)),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : tasks.isEmpty
          ? const _EmptyTasks()
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: tasks.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final task = tasks[index];
                final rateLabel = switch (task.rate) {
                  final rate? => formatExactValue(rate),
                  null => AppStrings.notAvailable,
                };
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    title: Text(task.name),
                    subtitle: Text(
                      AppStrings.taskConversion(
                        rateLabel,
                        _targetName(task.targetId),
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: AppStrings.taskOptions,
                      onSelected: (value) {
                        if (value == 'edit') _editTask(task);
                        if (value == 'delete') {
                          _confirmDelete(task);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text(AppStrings.editTaskMenu),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text(AppStrings.delete),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : () => _editTask(),
        icon: const Icon(Icons.add),
        label: const Text(AppStrings.addTask),
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.task_alt,
            size: 48,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            AppStrings.noTasks,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          const Text(AppStrings.addTaskForConversion),
        ],
      ),
    ),
  );
}

class _TaskEditorDialog extends StatefulWidget {
  const _TaskEditorDialog({
    required this.tasks,
    required this.onSave,
    this.task,
  });

  final List<TaskDefinition> tasks;
  final TaskDefinition? task;
  final Future<void> Function(
    String name,
    ExactValue rate,
    int targetId,
    String unit,
  )
  onSave;

  @override
  State<_TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<_TaskEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  late final TextEditingController _rateController;
  late int? _targetId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.task?.name ?? '');
    _unitController = TextEditingController(text: widget.task?.unit ?? '');
    final rate = widget.task?.rate;
    _rateController = TextEditingController(
      text: rate == null ? '' : formatExactValue(rate),
    );
    _targetId = widget.task?.targetId ?? TaskDefinition.vndId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final targetId = _targetId;
    if (_saving || targetId == null || !_formKey.currentState!.validate()) {
      return;
    }
    final rate = parseGroupedNumber(_rateController.text);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        _nameController.text.trim(),
        rate,
        targetId,
        _unitController.text,
      );
      if (mounted) Navigator.pop(context);
    } catch (error, stackTrace) {
      logError('tasks.save', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _taskErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = widget.tasks
        .where((task) => task.id != widget.task?.id)
        .toList(growable: false);
    final selectedTarget = targets.any((task) => task.id == _targetId)
        ? _targetId
        : TaskDefinition.vndId;

    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.task == null ? AppStrings.addTask : AppStrings.editTask,
        ),
        content: SizedBox(
          width: 560,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _nameController,
                    enabled: !_saving,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: AppStrings.taskName,
                      errorMaxLines: 8,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? AppStrings.taskNameRequired
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _unitController,
                    enabled: !_saving,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    decoration: const InputDecoration(
                      labelText: AppStrings.unit,
                      hintText: AppStrings.unitExample,
                      helperText: AppStrings.optionalUnit,
                      errorMaxLines: 8,
                    ),
                    validator: validateTaskUnit,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _rateController,
                    enabled: !_saving,
                    keyboardType: TextInputType.text,
                    inputFormatters: const [
                      GroupedNumberInputFormatter(allowFraction: true),
                    ],
                    decoration: const InputDecoration(
                      labelText: AppStrings.conversionQuantity,
                      hintText: AppStrings.conversionQuantityExample,
                      errorMaxLines: 8,
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) {
                        return AppStrings.conversionQuantityRequired;
                      }
                      try {
                        if (!parseGroupedNumber(text).isPositive) {
                          return AppStrings.positiveConversionQuantityRequired;
                        }
                      } on FormatException {
                        return AppStrings.invalidConversionQuantity;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedTarget,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: AppStrings.conversionTarget,
                    ),
                    items: targets
                        .map(
                          (target) => DropdownMenuItem<int>(
                            value: target.id,
                            child: Text(
                              target.isCurrency
                                  ? AppStrings.currencyCode
                                  : target.name,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _targetId = value),
                  ),
                  if (_error case final error?) ...[
                    const SizedBox(height: 10),
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text(AppStrings.save),
          ),
        ],
      ),
    );
  }
}

String _taskErrorMessage(Object error) => error is TaskValidationException
    ? error.message
    : AppStrings.cannotUpdateTask;
