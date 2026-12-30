import 'package:material_ui/material_ui.dart';

import '../../../shared/l10n/app_strings.dart';

class WorkLogLoadError extends StatelessWidget {
  const WorkLogLoadError({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.cloud_off_outlined, size: 36),
        const SizedBox(height: 10),
        const Text(AppStrings.cannotLoadWorkLog),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: onRetry,
          child: const Text(AppStrings.retry),
        ),
      ],
    ),
  );
}
