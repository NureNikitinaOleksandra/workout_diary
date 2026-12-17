import 'dart:isolate';
import 'dart:math' as math;

import '../models/workout_entry.dart';

/// Глобальна змінна верхнього рівня для демонстрації ізоляції пам'яті (п. 15).
int globalProcessedIterations = 0;

/// Результат ресурсомісткого моделювання тренувального імпульсу.
typedef LoadSimulationResult = ({double aggregateTrimpScore, int iterations});

/// Важке синхронне обчислення індексу тренувального навантаження (TRIMP).
///
/// Змінює глобальну змінну [globalProcessedIterations] у поточному ізоляті,
/// що дозволяє перевірити відсутність спільної пам'яті між ізолятами.
LoadSimulationResult computeHeavyTrainingLoad(
  List<WorkoutEntry> entries, {
  int iterations = 25000000,
}) {
  globalProcessedIterations += iterations;

  var score = 0.0;
  final count = entries.length;
  for (var i = 0; i < iterations; i++) {
    final entry = entries[i % count];
    final hrRatio = entry.pulse / 190.0;
    final durationFactor = entry.durationMin * 0.64;
    score +=
        math.sin(hrRatio + (i % 97) * 0.01) *
        math.sqrt(durationFactor + entry.distanceKm);
  }

  return (aggregateTrimpScore: score, iterations: iterations);
}

/// Запускає два важкі обчислення по черзі в головному ізоляті
/// та паралельно у двох окремих ізолятах через [Isolate.run] (п. 14).
Future<
  ({
    int syncElapsedMs,
    int isolateElapsedMs,
    double syncScore,
    double isolateScore,
  })
>
benchmarkIsolateExecution(
  List<WorkoutEntry> entries, {
  int iterationsPerBatch = 25000000,
}) async {
  // 1. Послідовне виконання двох блоків у головному ізоляті (блокує event loop)
  final syncWatch = Stopwatch()..start();
  final syncFirst = computeHeavyTrainingLoad(
    entries,
    iterations: iterationsPerBatch,
  );
  final syncSecond = computeHeavyTrainingLoad(
    entries,
    iterations: iterationsPerBatch,
  );
  syncWatch.stop();

  // Скидаємо глобальний лічильник перед експериментом з Isolate.run
  globalProcessedIterations = 0;

  // 2. Паралельне виконання двох блоків у робочих ізолятах через Isolate.run
  final isolateWatch = Stopwatch()..start();
  final results = await Future.wait([
    Isolate.run(
      () => computeHeavyTrainingLoad(entries, iterations: iterationsPerBatch),
    ),
    Isolate.run(
      () => computeHeavyTrainingLoad(entries, iterations: iterationsPerBatch),
    ),
  ]);
  isolateWatch.stop();

  return (
    syncElapsedMs: syncWatch.elapsedMilliseconds,
    isolateElapsedMs: isolateWatch.elapsedMilliseconds,
    syncScore: syncFirst.aggregateTrimpScore + syncSecond.aggregateTrimpScore,
    isolateScore:
        results[0].aggregateTrimpScore + results[1].aggregateTrimpScore,
  );
}
