import 'package:material_ui/material_ui.dart';

import '../../../core/logging/app_log.dart';
import '../../../shared/formatting/display_format.dart';
import '../../../shared/formatting/grouped_number_input.dart';
import '../../../shared/l10n/app_strings.dart';
import '../../tasks/domain/task_conversion.dart';
import '../../tasks/domain/task_definition.dart';

class BackdatedRatesDialog extends StatefulWidget {
  const BackdatedRatesDialog({
    super.key,
    required this.taskId,
    required this.tasks,
    required this.onConfirm,
    required this.errorMessage,
  });

  final int taskId;
  final List<TaskDefinition> tasks;
  final Future<void> Function(List<TaskDefinition>) onConfirm;
  final String Function(Object) errorMessage;

  @override
  State<BackdatedRatesDialog> createState() => _BackdatedRatesDialogState();
}

class _BackdatedRatesDialogState extends State<BackdatedRatesDialog> {
  final _formKey = GlobalKey<FormState>();
  final _rateInputs = <int, String>{};
  final _targetIds = <int, int>{};
  late final _tasks = {for (final task in widget.tasks) task.id: task};
  bool _saving = false;
  String? _error;

  String _rateFor(TaskDefinition task) {
    final rate = task.rate;
    return _rateInputs[task.id] ?? (rate == null ? '' : formatExactValue(rate));
  }

  int _targetFor(TaskDefinition task) => _targetIds[task.id] ?? task.targetId!;

  ({List<TaskDefinition> tasks, bool reachesVnd}) _visibleChain() {
    final chain = <TaskDefinition>[];
    final visited = <int>{};
    var currentId = widget.taskId;
    while (currentId != TaskDefinition.vndId && visited.add(currentId)) {
      final task = _tasks[currentId];
      if (task == null) break;
      chain.add(task);
      currentId = _targetFor(task);
    }
    return (tasks: chain, reachesVnd: currentId == TaskDefinition.vndId);
  }

  Future<void> _confirm(List<TaskDefinition> chain) async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final confirmed = [
        for (final task in chain)
          task.copyWithRule(
            parseGroupedNumber(_rateFor(task)),
            _targetFor(task),
          ),
      ];
      final updated = {..._tasks, for (final task in confirmed) task.id: task};
      TaskConversion(updated.values).validate();
      await widget.onConfirm(confirmed);
      if (mounted) Navigator.pop(context, true);
    } catch (error, stackTrace) {
      logError('workLog.confirmRates', error: error, stackTrace: stackTrace);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = widget.errorMessage(error);
      });
    }
  }

  String? _validateRate(String? value) {
    try {
      if (parseGroupedNumber(value ?? '').isPositive) return null;
    } on FormatException {
      return AppStrings.numberOrFractionRequired;
    }
    return AppStrings.positiveConversionQuantityRequired;
  }

  @override
  Widget build(BuildContext context) {
    final chain = _visibleChain();
    final theme = Theme.of(context);
    final error = chain.reachesVnd
        ? _error
        : AppStrings.backdatedConversionCycle;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text(AppStrings.confirmRates),
        scrollable: true,
        content: SizedBox(
          width: 560,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final task in chain.tasks)
                  Padding(
                    key: ValueKey(task.id),
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(task.name, style: theme.textTheme.titleSmall),
                        const SizedBox(height: 8),
                        TextFormField(
                          initialValue: _rateFor(task),
                          enabled: !_saving,
                          keyboardType: TextInputType.text,
                          inputFormatters: const [
                            GroupedNumberInputFormatter(allowFraction: true),
                          ],
                          onChanged: (value) => _rateInputs[task.id] = value,
                          validator: _validateRate,
                          decoration: const InputDecoration(
                            labelText: AppStrings.conversionQuantity,
                            hintText: AppStrings.conversionQuantityExample,
                            border: OutlineInputBorder(),
                            errorMaxLines: 8,
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int>(
                          initialValue: _targetFor(task),
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: AppStrings.conversionTarget,
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final target in widget.tasks)
                              if (target.id != task.id)
                                DropdownMenuItem(
                                  value: target.id,
                                  child: Text(
                                    target.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                          ],
                          onChanged: _saving
                              ? null
                              : (value) {
                                  if (value == null) return;
                                  setState(() {
                                    _targetIds[task.id] = value;
                                    _error = null;
                                  });
                                },
                        ),
                      ],
                    ),
                  ),
                if (error != null)
                  Text(error, style: TextStyle(color: theme.colorScheme.error)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: _saving || !chain.reachesVnd
                ? null
                : () => _confirm(chain.tasks),
            child: Text(_saving ? AppStrings.saving : AppStrings.confirm),
          ),
        ],
      ),
    );
  }
}
