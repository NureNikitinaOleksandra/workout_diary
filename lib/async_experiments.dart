import 'dart:async';

import 'async_repository.dart';
import 'workout_entry.dart';

/// Результат заміру тривалості пакетного виконання асинхронних кроків.
typedef BatchTimingResult = ({List<String> steps, int elapsedMs});

/// Імітує один асинхронний етап синхронізації тривалістю [delay].
Future<String> _runSyncStep(String title, Duration delay) async {
  await Future<void>.delayed(delay);
  return '$title — виконано';
}

/// Послідовно виконує три операції по [stepDelay] через окремі `await`.
Future<BatchTimingResult> runSequentialOperations({
  Duration stepDelay = benchmarkStepDelay,
}) async {
  final stopwatch = Stopwatch()..start();
  final step1 = await _runSyncStep('1. Завантаження профілю', stepDelay);
  final step2 = await _runSyncStep('2. Синхронізація тренувань', stepDelay);
  final step3 = await _runSyncStep('3. Оновлення статистики', stepDelay);
  stopwatch.stop();
  return (
    steps: [step1, step2, step3],
    elapsedMs: stopwatch.elapsedMilliseconds,
  );
}

/// Одночасно запускає три операції по [stepDelay] і чекає через [Future.wait].
Future<BatchTimingResult> runConcurrentOperations({
  Duration stepDelay = benchmarkStepDelay,
}) async {
  final stopwatch = Stopwatch()..start();
  final steps = await Future.wait([
    _runSyncStep('1. Завантаження профілю', stepDelay),
    _runSyncStep('2. Синхронізація тренувань', stepDelay),
    _runSyncStep('3. Оновлення статистики', stepDelay),
  ]);
  stopwatch.stop();
  return (steps: steps, elapsedMs: stopwatch.elapsedMilliseconds);
}

/// Демонструє обробку часткового збою через [Future.wait]:
/// у разі помилки однієї операції результати двох успішних недоступні.
Future<String> testFutureWaitPartialFailure(
  AsyncRepository<WorkoutEntry> repository,
  List<WorkoutEntry> entries,
) async {
  try {
    await Future.wait([
      repository.save(entries[0]),
      repository.save(entries[1], simulateError: true),
      repository.save(entries[2]),
    ]);
    return 'Усі 3 операції успішні';
  } on RepositoryException catch (error) {
    return 'Future.wait спіймав першу помилку: $error\n'
        '  -> Результати успішних Future у catch недоступні '
        '(у сховищі фактично збережено записів: ${repository.count}).';
  }
}

/// Демонструє обробку часткового збою через розширення `.wait` на списку:
/// виняток [ParallelWaitError] зберігає і успішні значення, і список помилок.
Future<String> testRecordListWaitPartialFailure(
  AsyncRepository<WorkoutEntry> repository,
  List<WorkoutEntry> entries,
) async {
  try {
    await [
      repository.save(entries[0]),
      repository.save(entries[1], simulateError: true),
      repository.save(entries[2]),
    ].wait;
    return 'Усі 3 операції успішні';
  } on ParallelWaitError<List<WorkoutEntry?>, List<AsyncError?>> catch (error) {
    final buffer = StringBuffer(
      'ParallelWaitError зберіг стан кожної з 3 операцій:\n',
    );
    for (var i = 0; i < error.values.length; i++) {
      final saved = error.values[i];
      final err = error.errors[i];
      if (saved != null) {
        buffer.writeln('  [$i] Успіх: ${saved.activity} (${saved.isoDate})');
      } else {
        buffer.writeln('  [$i] Помилка: ${err?.error}');
      }
    }
    return buffer.toString().trimRight();
  }
}

/// Демонструє помилку «забутий await» (п. 3):
/// показує кількість записів до виклику, одразу після та після завершення Future.
Future<void> demonstrateForgottenAwait(
  AsyncRepository<WorkoutEntry> repository,
  WorkoutEntry entry,
) async {
  print('До виклику save (без await): записів = ${repository.count}');

  // Навмисно без await лише для демонстрації дефекту (п. 3).
  // У робочому коді тут має бути await.
  // ignore: unawaited_futures
  repository.save(entry);
  print(
    'Одразу після виклику (до завершення Future): '
    'записів = ${repository.count}',
  );

  await Future<void>.delayed(repository.ioDelay * 2);
  print(
    'Після паузи (коли Future уже завершився): '
    'записів = ${repository.count}',
  );
}

/// Демонструє неспійману асинхронну помилку (п. 6):
/// try/catch навколо виклику без await її не ловить, але її перехоплює runZonedGuarded.
Future<void> demonstrateUncaughtAsyncError(
  AsyncRepository<WorkoutEntry> repository,
  WorkoutEntry entry,
) async {
  final caught = Completer<void>();

  runZonedGuarded(
    () {
      try {
        // Навмисно без await: try/catch завершиться синхронно до виникнення збою.
        // ignore: discarded_futures
        repository.save(entry, simulateError: true);
        print('try/catch завершився синхронно — помилка не перехоплена');
      } on RepositoryException catch (e) {
        print('Перехоплено в try/catch: $e');
      }
    },
    (Object error, StackTrace stackTrace) {
      print('Перехоплено в runZonedGuarded: $error');
      if (!caught.isCompleted) {
        caught.complete();
      }
    },
  );

  await caught.future;
}
