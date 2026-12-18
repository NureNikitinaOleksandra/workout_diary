import 'dart:isolate';
import 'dart:async';
import 'dart:math' as math;

import 'workout_entry.dart';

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

/// Виконує одне важке обчислення в окремому ізоляті.
/// Винесено на верхній рівень, щоб замикання для [Isolate.run]
/// не захоплювало спільний контекст із [Timer] та [Stopwatch].
Future<({int before, int after, double score})> _runLoadInIsolate(
  List<WorkoutEntry> entries,
  int iterationsPerBatch,
) {
  return Isolate.run(() {
    final beforeInWorker = globalProcessedIterations;
    final res = computeHeavyTrainingLoad(
      entries,
      iterations: iterationsPerBatch,
    );
    return (
      before: beforeInWorker,
      after: globalProcessedIterations,
      score: res.aggregateTrimpScore,
    );
  });
}

/// Запускає два важкі обчислення по черзі в головному ізоляті
/// та паралельно у двох окремих ізолятах через [Isolate.run],
/// паралельно перевіряючи блокування циклу подій таймером та ізоляцію
/// глобальної змінної [globalProcessedIterations].
Future<
  ({
    int syncElapsedMs,
    int syncTimerTicks,
    int isolateElapsedMs,
    int isolateTimerTicks,
    double syncScore,
    double isolateScore,
    int mainBefore,
    int seenInsideIsolateBefore,
    int seenInsideIsolateAfter,
    int mainAfter,
  })
>
benchmarkIsolateExecution(
  List<WorkoutEntry> entries, {
  int iterationsPerBatch = 25000000,
}) async {
  // 1. Послідовне виконання у головному ізоляті (блокує event loop, п. 14)
  var syncTicks = 0;
  final syncTimer = Timer.periodic(
    const Duration(milliseconds: 50),
    (_) => syncTicks++,
  );
  final syncWatch = Stopwatch()..start();
  var syncScore = 0.0;
  try {
    final syncFirst = computeHeavyTrainingLoad(
      entries,
      iterations: iterationsPerBatch,
    );
    final syncSecond = computeHeavyTrainingLoad(
      entries,
      iterations: iterationsPerBatch,
    );
    syncScore = syncFirst.aggregateTrimpScore + syncSecond.aggregateTrimpScore;
  } finally {
    syncWatch.stop();
    syncTimer.cancel();
  }
  final recordedSyncTicks = syncTicks;

  // 2. Ненульове початкове значення перед Isolate.run (п. 15)
  globalProcessedIterations = 42;
  final mainBefore = globalProcessedIterations;

  var isolateTicks = 0;
  final isolateTimer = Timer.periodic(
    const Duration(milliseconds: 50),
    (_) => isolateTicks++,
  );
  final isolateWatch = Stopwatch()..start();
  final List<({int before, int after, double score})> isolateResults;
  try {
    isolateResults = await Future.wait([
      _runLoadInIsolate(entries, iterationsPerBatch),
      _runLoadInIsolate(entries, iterationsPerBatch),
    ]);
  } finally {
    isolateWatch.stop();
    isolateTimer.cancel();
  }

  return (
    syncElapsedMs: syncWatch.elapsedMilliseconds,
    syncTimerTicks: recordedSyncTicks,
    isolateElapsedMs: isolateWatch.elapsedMilliseconds,
    isolateTimerTicks: isolateTicks,
    syncScore: syncScore,
    isolateScore: isolateResults[0].score + isolateResults[1].score,
    mainBefore: mainBefore,
    seenInsideIsolateBefore: isolateResults[0].before,
    seenInsideIsolateAfter: isolateResults[0].after,
    mainAfter: globalProcessedIterations,
  );
}
