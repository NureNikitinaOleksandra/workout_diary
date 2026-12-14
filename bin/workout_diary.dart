import 'package:workout_diary/async_experiments.dart';
import 'package:workout_diary/async_repository.dart';
import 'package:workout_diary/workout_analytics.dart';
import 'package:workout_diary/workout_data.dart' show rawWorkoutRecords;
import 'package:workout_diary/workout_entry.dart';

/// Точка входу застосунку (ЛР 3, Future, async/await та обробка помилок).
Future<void> main() async {
  final imported = importWorkoutsFromCsv(rawWorkoutRecords);
  final sampleEntries = imported.entries.take(3).toList();

  // 1. Базові CRUD-операції асинхронного сховища (п. 2)
  final repository = AsyncRepository<WorkoutEntry>();
  for (final entry in sampleEntries) {
    await repository.save(entry);
  }
  final allLoaded = await repository.loadAll();
  final firstId = sampleEntries.first.id;
  final found = await repository.load(firstId);
  final removed = await repository.delete(firstId);

  print('1. Асинхронне сховище AsyncRepository');
  print('Завантажено записів: ${allLoaded.length}');
  print('Пошук за id: ${found?.activity} (${found?.isoDate})');
  print('Видалено запис: $removed, залишилось у сховищі: ${repository.count}');

  // 2. Демонстрація «забутого await» (пп. 1 і 3)
  // УВАГА: для першого запуску та скріншота лінтера залиште рядок без await;
  // перед фінальним комітом додайте `await` перед `repository.loadAll()`.
  print('\n2. Виклик з await (порівняння із забутим await)');
  final loadedWithAwait = await repository.loadAll();
  print(
    'Результат виклику з await: отримано ${loadedWithAwait.length} записів',
  );

  // 3. Порівняння послідовного та одночасного запуску 3 операцій по 500 мс (п. 4)
  print('\n3. Stopwatch: послідовно проти Future.wait');
  final sequential = await runSequentialOperations();
  print('Послідовні await (3 × 500 мс): ${sequential.elapsedMs} мс');

  final concurrent = await runConcurrentOperations();
  print('Одночасний Future.wait (3 × 500 мс): ${concurrent.elapsedMs} мс');

  // 4. Обробка помилки групи операцій: Future.wait проти .wait (п. 5)
  print('\n4. Обробка помилок: Future.wait проти .wait');
  final repoForFutureWait = AsyncRepository<WorkoutEntry>();
  print(await testFutureWaitPartialFailure(repoForFutureWait, sampleEntries));

  final repoForListWait = AsyncRepository<WorkoutEntry>();
  print(await testRecordListWaitPartialFailure(repoForListWait, sampleEntries));

  // 5. Неспіймана асинхронна помилка при try/catch без await (п. 6)
  // Тимчасово розкоментуйте блок нижче для отримання скріншота неспійманого
  // винятку, після чого замініть на виклик із `await` перед комітом.
  print('\n5. try/catch навколо виклику без await');
  try {
    await repository.save(sampleEntries.first, simulateError: true);
    print('Блок try завершився без винятку!');
  } on RepositoryException catch (e) {
    print('Спіймано в try/catch: $e');
  }
}
