import 'package:flutter/foundation.dart';

// Only pass app-defined context. Exception messages can include private data.
void logError(String operation, {Object? error, StackTrace? stackTrace}) {
  const tag = '[Punchcraft]';
  final type = error == null ? '' : ' (${error.runtimeType})';
  final frames = stackTrace?.toString().trimRight().split('\n').take(6);
  debugPrint(
    [
      '$tag ERROR $operation$type',
      if (frames != null)
        for (final frame in frames) '$tag $frame',
    ].join('\n'),
  );
}
