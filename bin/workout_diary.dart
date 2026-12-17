import 'dart:async';

import 'package:workout_diary/src/analytics/workout_analytics.dart';
import 'package:workout_diary/src/analytics/workout_isolate_worker.dart';
import 'package:workout_diary/src/analytics/workout_stream_service.dart';
import 'package:workout_diary/src/models/workout_data.dart'
    show rawWorkoutRecords;
import 'package:workout_diary/src/models/workout_entry.dart';
import 'package:workout_diary/src/storage/async_experiments.dart';
import 'package:workout_diary/src/storage/async_repository.dart';

/// Точка входу застосунку (ЛР 3: Future, Stream та Isolate.run).
Future<void> main() async {
  final imported = importWorkoutsFromCsv(rawWorkoutRecords);
  final entries = imported.entries;
  final sampleEntries = entries.take(3).toList();

  // ЕТАП 1: Future та AsyncRepository
  print('1. Асинхронне сховище AsyncRepository');
  final repository = AsyncRepository<WorkoutEntry>();
  for (final entry in sampleEntries) {
    await repository.save(entry);
  }
  final allLoaded = await repository.loadAll();
  final found = await repository.load(sampleEntries.first.id);
  final removed = await repository.delete(sampleEntries.first.id);
  print('Завантажено записів: ${allLoaded.length}');
  print('Пошук за id: ${found?.activity} (${found?.isoDate})');
  print('Видалено запис: $removed, залишилось: ${repository.count}');

  print('\n2. Stopwatch: послідовно проти Future.wait');
  final sequential = await runSequentialOperations();
  print('Послідовні await (3 × 500 мс): ${sequential.elapsedMs} мс');
  final concurrent = await runConcurrentOperations();
  print('Одночасний Future.wait (3 × 500 мс): ${concurrent.elapsedMs} мс');

  print('\n3. Обробка помилок: Future.wait проти .wait');
  print(
    await testFutureWaitPartialFailure(
      AsyncRepository<WorkoutEntry>(),
      sampleEntries,
    ),
  );
  print(
    await testRecordListWaitPartialFailure(
      AsyncRepository<WorkoutEntry>(),
      sampleEntries,
    ),
  );

  // ЕТАП 2: Stream та Isolate.run
  print('\n4. Лінивий генератор async* та await for (пп. 7–8)');
  var generatorStarted = false;
  final lazyStream = streamWorkoutEntries(
    sampleEntries,
    onBodyStarted: () {
      generatorStarted = true;
      print('  [async*] Тіло генератора стартувало!');
    },
  );
  print('Одразу після виклику генератора started = $generatorStarted');
  await for (final entry in lazyStream) {
    print('  [await for] ${entry.isoDate} — ${entry.activity}');
  }
  print('Після споживання потоку started = $generatorStarted');

  print('\n5. StreamController: 3 події до підписки та listen (пп. 9–10)');
  final buffered = await runBufferedControllerDemo(sampleEntries);
  print('Отримано подій після підписки: ${buffered.length}');
  for (final event in buffered) {
    print('  $event');
  }

  print('\n6. Помилка в середині потоку: await for проти listen (п. 11)');
  final errorComparison = await compareStreamErrorHandling(sampleEntries);
  print('Поведінка await for:');
  for (final line in errorComparison.awaitForLog) {
    print('  $line');
  }
  print('Поведінка listen(cancelOnError: false):');
  for (final line in errorComparison.listenLog) {
    print('  $line');
  }

  print('\n7. Одноразовий потік проти broadcast (п. 12)');
  final streamTypes = await compareSingleAndBroadcastStreams(sampleEntries);
  print(
    'Помилка повторної підписки (single): ${streamTypes.singleStreamError}',
  );
  print(
    'Кількість доставлених подій двом слухачам (broadcast): '
    '${streamTypes.broadcastDeliveries}',
  );

  print('\n8. Конвеєр потоку where -> map -> take (п. 13)');
  final rawEventStream = Stream<WorkoutEvent>.fromIterable([
    for (final entry in entries) WorkoutEvent(WorkoutEventType.added, entry),
  ]);
  final filteredSummaries = await transformWorkoutEvents(rawEventStream);
  for (final summary in filteredSummaries) {
    print('  $summary');
  }

  print('\n9. Isolate.run та ізоляція глобальної змінної (пп. 14–15)');
  final benchmark = await benchmarkIsolateExecution(entries);
  print('Синхронно у головному ізоляті: ${benchmark.syncElapsedMs} мс');
  print('Паралельно через Isolate.run: ${benchmark.isolateElapsedMs} мс');
  print(
    'Значення globalProcessedIterations у головному ізоляті після Isolate.run: '
    '$globalProcessedIterations',
  );
}
