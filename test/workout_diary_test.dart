import 'dart:async';

import 'package:test/test.dart';
import 'package:workout_diary/src/analytics/workout_isolate_worker.dart';
import 'package:workout_diary/src/analytics/workout_stream_service.dart';
import 'package:workout_diary/src/models/wellbeing.dart';
import 'package:workout_diary/src/models/workout_entry.dart';
import 'package:workout_diary/src/storage/async_experiments.dart';
import 'package:workout_diary/src/storage/async_repository.dart';

void main() {
  late WorkoutEntry runEntry;
  late WorkoutEntry strengthEntry;
  late WorkoutEntry swimEntry;

  setUp(() {
    runEntry = WorkoutEntry(
      date: DateTime(2026, 11, 2),
      activity: 'Біг',
      durationMin: 42,
      distanceKm: 7.4,
      pulse: 154,
      feeling: Wellbeing.excellent,
    );
    strengthEntry = WorkoutEntry(
      date: DateTime(2026, 11, 4),
      activity: 'Силове',
      durationMin: 55,
      distanceKm: 0.0,
      pulse: 128,
      feeling: Wellbeing.good,
    );
    swimEntry = WorkoutEntry(
      date: DateTime(2026, 11, 6),
      activity: 'Плавання',
      durationMin: 45,
      distanceKm: 1.8,
      pulse: 142,
      feeling: Wellbeing.fatigue,
    );
  });

  group('AsyncRepository<WorkoutEntry>', () {
    late AsyncRepository<WorkoutEntry> repository;

    setUp(() {
      repository = AsyncRepository<WorkoutEntry>(
        ioDelay: const Duration(milliseconds: 10),
      );
    });

    test('зберігає, знаходить за id та видаляє запис тренування', () async {
      await repository.save(runEntry);
      await repository.save(strengthEntry);

      final loaded = await repository.load(runEntry.id);
      final allBeforeDelete = await repository.loadAll();
      final deleted = await repository.delete(runEntry.id);
      final missingAfterDelete = await repository.load(runEntry.id);

      expect(loaded, equals(runEntry));
      expect(allBeforeDelete, hasLength(2));
      expect(deleted, isTrue);
      expect(missingAfterDelete, isNull);
      expect(repository.count, equals(1));
    });

    test('викидає RepositoryException при імітації збою збереження', () async {
      await expectLater(
        repository.save(runEntry, simulateError: true),
        throwsA(isA<RepositoryException>()),
      );
      expect(repository.count, equals(0));
    });

    test('повертає false при спробі видалити неіснуючий запис', () async {
      final removed = await repository.delete('non-existent-id');
      expect(removed, isFalse);
    });

    test(
      'ParallelWaitError зберігає успішні значення та помилку часткового збою',
      () async {
        final report = await testRecordListWaitPartialFailure(repository, [
          runEntry,
          strengthEntry,
          swimEntry,
        ]);

        expect(report, contains('[0] Успіх: Біг'));
        expect(report, contains('[1] Помилка: RepositoryException'));
        expect(report, contains('[2] Успіх: Плавання'));
        expect(repository.count, equals(2));
      },
    );
  });

  group('Потокова обробка Stream та ізоляти', () {
    test(
      'генератор async* видає записи у строгому порядку та завершується',
      () async {
        final stream = streamWorkoutEntries([
          runEntry,
          strengthEntry,
          swimEntry,
        ], interval: const Duration(milliseconds: 5));

        await expectLater(
          stream,
          emitsInOrder(<Object>[
            equals(runEntry),
            equals(strengthEntry),
            equals(swimEntry),
            emitsDone,
          ]),
        );
      },
    );

    test(
      'потік із збоєм видає перший елемент, помилку StateError і завершення',
      () async {
        final stream = streamEntriesWithMiddleError([
          runEntry,
          strengthEntry,
        ], interval: const Duration(milliseconds: 5));

        await expectLater(
          stream,
          emitsInOrder(<Object>[
            equals(runEntry),
            emitsError(isA<StateError>()),
            emitsDone,
          ]),
        );
      },
    );

    test(
      'конвеєр where -> map -> take відбирає та форматує потрібні події',
      () async {
        final events = Stream<WorkoutEvent>.fromIterable([
          WorkoutEvent(WorkoutEventType.deleted, runEntry),
          WorkoutEvent(WorkoutEventType.added, runEntry),
          WorkoutEvent(WorkoutEventType.added, strengthEntry),
          WorkoutEvent(WorkoutEventType.added, swimEntry),
        ]);

        final summaries = await transformWorkoutEvents(
          events,
          minDurationMin: 40,
          maxItems: 2,
        );

        expect(summaries, hasLength(2));
        expect(summaries[0], contains('Біг (42 хв, пульс 154)'));
        expect(summaries[1], contains('Силове (55 хв, пульс 128)'));
      },
    );

    test(
      'Isolate.run обчислює навантаження без зміни глобальної змінної',
      () async {
        globalProcessedIterations = 0;
        final result = await benchmarkIsolateExecution([
          runEntry,
          strengthEntry,
          swimEntry,
        ], iterationsPerBatch: 10000);

        expect(result.isolateScore, closeTo(result.syncScore, 0.0001));
        expect(globalProcessedIterations, equals(0));
      },
    );
  });
}
