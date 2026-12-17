import 'dart:async';

import '../models/workout_entry.dart';

/// Тип події зміни стану у щоденнику тренувань.
enum WorkoutEventType {
  /// Додано новий запис тренування.
  added('Додано'),

  /// Оновлено наявний запис тренування.
  updated('Оновлено'),

  /// Видалено запис тренування.
  deleted('Видалено');

  const WorkoutEventType(this.label);

  /// Людинозрозуміла назва події українською мовою.
  final String label;
}

/// Незмінна подія зміни стану запису [entry] у потоці щоденника.
final class WorkoutEvent {
  /// Створює подію вказаного типу [type] для тренування [entry].
  const WorkoutEvent(this.type, this.entry);

  /// Тип зміни стану.
  final WorkoutEventType type;

  /// Сутність тренування, якої стосується подія.
  final WorkoutEntry entry;

  @override
  String toString() =>
      '[${type.label}] ${entry.activity} (${entry.isoDate}, '
      '${entry.durationMin} хв)';
}

/// Лінивий асинхронний генератор (`async*`), який видає записи [entries]
/// із заданим інтервалом [interval] (пп. 7–8).
///
/// Якщо [onBodyStarted] передано, колбек викликається на початку тіла
/// генератора для підтвердження того, що код не стартує до підписки.
Stream<WorkoutEntry> streamWorkoutEntries(
  Iterable<WorkoutEntry> entries, {
  Duration interval = const Duration(milliseconds: 80),
  void Function()? onBodyStarted,
}) async* {
  onBodyStarted?.call();
  for (final entry in entries) {
    await Future<void>.delayed(interval);
    yield entry;
  }
}

/// Генератор потоку, що імітує збій після першого елемента (п. 11).
Stream<WorkoutEntry> streamEntriesWithMiddleError(
  List<WorkoutEntry> entries, {
  Duration interval = const Duration(milliseconds: 50),
}) async* {
  if (entries.isNotEmpty) {
    await Future<void>.delayed(interval);
    yield entries[0];
  }
  await Future<void>.delayed(interval);
  throw StateError('Збій датчика пульсу під час потокової передачі');
}

/// Демонструє роботу [StreamController] із додаванням 3 подій ДО підписки
/// та явним скасуванням [StreamSubscription] через `listen()` (пп. 9–10).
Future<List<WorkoutEvent>> runBufferedControllerDemo(
  List<WorkoutEntry> entries,
) async {
  final controller = StreamController<WorkoutEvent>();

  // Додаємо три події ДО появи слухача — контролер буферизує їх.
  controller.add(WorkoutEvent(WorkoutEventType.added, entries[0]));
  controller.add(WorkoutEvent(WorkoutEventType.updated, entries[1]));
  controller.add(WorkoutEvent(WorkoutEventType.deleted, entries[2]));

  final delivered = <WorkoutEvent>[];
  final doneCompleter = Completer<void>();

  final StreamSubscription<WorkoutEvent> subscription = controller.stream
      .listen(
        delivered.add,
        onDone: () {
          if (!doneCompleter.isCompleted) {
            doneCompleter.complete();
          }
        },
      );

  await controller.close();
  await doneCompleter.future;
  await subscription.cancel();

  return delivered;
}

/// Порівнює обробку помилки в середині потоку через `await for`
/// та через `listen(..., cancelOnError: false)` (п. 11).
Future<({List<String> awaitForLog, List<String> listenLog})>
compareStreamErrorHandling(List<WorkoutEntry> entries) async {
  // 1. Споживання через await for: перша помилка перериває цикл і скасовує потік.
  final awaitForLog = <String>[];
  try {
    await for (final entry in streamEntriesWithMiddleError(entries)) {
      awaitForLog.add('Отримано: ${entry.activity}');
    }
  } on StateError catch (error) {
    awaitForLog.add('Цикл зупинено помилкою: $error');
  }

  // 2. Споживання через listen з cancelOnError: false: потік продовжує роботу.
  final listenLog = <String>[];
  final rawController = StreamController<WorkoutEntry>();
  final doneCompleter = Completer<void>();

  final StreamSubscription<WorkoutEntry> subscription = rawController.stream
      .listen(
        (entry) => listenLog.add('Отримано: ${entry.activity}'),
        onError: (Object error) => listenLog.add('Оброблено помилку: $error'),
        onDone: () {
          if (!doneCompleter.isCompleted) {
            doneCompleter.complete();
          }
        },
        cancelOnError: false,
      );

  rawController.add(entries[0]);
  rawController.addError(StateError('Тимчасова втрата сигналу GPS'));
  rawController.add(entries[1]);
  rawController.add(entries[2]);

  await rawController.close();
  await doneCompleter.future;
  await subscription.cancel();

  return (awaitForLog: awaitForLog, listenLog: listenLog);
}

/// Демонструє повторну підписку на потік одноразової підписки
/// та широкомовний потік (п. 12).
Future<({String singleStreamError, int broadcastDeliveries})>
compareSingleAndBroadcastStreams(List<WorkoutEntry> entries) async {
  // 1. Потік одноразової підписки (single-subscription)
  final singleController = StreamController<WorkoutEntry>();
  final StreamSubscription<WorkoutEntry> firstSub = singleController.stream
      .listen((_) {});

  var capturedError = '';
  try {
    final StreamSubscription<WorkoutEntry> secondSub = singleController.stream
        .listen((_) {});
    await secondSub.cancel();
  } on StateError catch (error) {
    capturedError = error.toString();
  }

  await firstSub.cancel();
  await singleController.close();

  // 2. Широкомовний потік (broadcast)
  final broadcastController = StreamController<WorkoutEntry>.broadcast();
  var broadcastCount = 0;

  final StreamSubscription<WorkoutEntry> subA = broadcastController.stream
      .listen((_) => broadcastCount++);
  final StreamSubscription<WorkoutEntry> subB = broadcastController.stream
      .listen((_) => broadcastCount++);

  broadcastController.add(entries[0]);
  broadcastController.add(entries[1]);
  await Future<void>.delayed(Duration.zero);

  await subA.cancel();
  await subB.cancel();
  await broadcastController.close();

  return (
    singleStreamError: capturedError,
    broadcastDeliveries: broadcastCount,
  );
}

/// Будує конвеєр трансформації потоку (`where` -> `map` -> `take`)
/// над подіями щоденника тренувань (п. 13).
Future<List<String>> transformWorkoutEvents(
  Stream<WorkoutEvent> source, {
  int minDurationMin = 40,
  int maxItems = 2,
}) {
  return source
      .where(
        (event) =>
            event.type == WorkoutEventType.added &&
            event.entry.durationMin >= minDurationMin,
      )
      .map(
        (event) =>
            '${event.entry.isoDate}: ${event.entry.activity} '
            '(${event.entry.durationMin} хв, пульс ${event.entry.pulse})',
      )
      .take(maxItems)
      .toList();
}
