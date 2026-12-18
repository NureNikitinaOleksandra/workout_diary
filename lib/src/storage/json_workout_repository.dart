import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/wellbeing.dart';
import '../models/workout_entry.dart';

/// Типова відносна директорія файлів даних проєкту.
const String defaultDataDirectory = 'data';

/// Типове ім'я JSON-файлу локального сховища тренувань.
const String defaultWorkoutsFileName = 'workouts.json';

/// Формує переносний шлях до JSON-сховища тренувань через `p.join`.
String defaultWorkoutsFilePath() =>
    p.join(defaultDataDirectory, defaultWorkoutsFileName);

/// Виняток шару файлового JSON-сховища тренувань.
final class StorageException implements Exception {
  /// Створює виняток із повідомленням [message], шляхом [path] та прапорцем
  /// помилки формату даних [isDataError].
  const StorageException(
    this.message, {
    required this.path,
    this.isDataError = false,
  });

  /// Людинозрозумілий опис причини збою.
  final String message;

  /// Шлях до файлу, з яким виникла помилка.
  final String path;

  /// Чи пов'язана помилка з некоректним вмістом JSON або схемою записів.
  final bool isDataError;

  @override
  String toString() => 'StorageException($path): $message';
}

/// Асинхронне сховище записів [WorkoutEntry] у локальному JSON-файлі.
///
/// Усі шляхи будуються засобами пакета `path` (`p.join`) для коректної роботи
/// на Windows, Linux та macOS.
class JsonWorkoutRepository {
  /// Створює сховище у каталозі [directoryPath] із файлом [fileName].
  const JsonWorkoutRepository({
    required this.directoryPath,
    this.fileName = defaultWorkoutsFileName,
  });

  /// Створює сховище з повного або відносного шляху [fullPath].
  factory JsonWorkoutRepository.fromFilePath(String fullPath) {
    final normalized = p.normalize(fullPath);
    return JsonWorkoutRepository(
      directoryPath: p.dirname(normalized),
      fileName: p.basename(normalized),
    );
  }

  /// Каталог, у якому зберігається JSON-файл.
  final String directoryPath;

  /// Ім'я JSON-файлу без шляху каталогу.
  final String fileName;

  /// Повний нормалізований шлях до JSON-файлу, зібраний через `p.join`.
  String get filePath => p.normalize(p.join(directoryPath, fileName));

  /// Завантажує всі записи тренувань із JSON-файлу.
  ///
  /// Повертає порожній список, якщо файл ще не створено ([PathNotFoundException]).
  /// Викидає [StorageException] у разі інших помилок файлової системи або
  /// пошкодженого вмісту JSON.
  Future<List<WorkoutEntry>> loadAll() async {
    final path = filePath;
    final String raw;
    try {
      raw = await File(path).readAsString(encoding: utf8);
    } on PathNotFoundException {
      return <WorkoutEntry>[];
    } on FileSystemException catch (error) {
      throw StorageException(
        'Не вдалося прочитати файл: ${error.message}',
        path: path,
      );
    }

    if (raw.trim().isEmpty) {
      return <WorkoutEntry>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) {
        throw const FormatException('Кореневий JSON має бути масивом записів.');
      }

      return decoded.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException(
            'Кожен елемент масиву має бути об\'єктом.',
          );
        }
        return WorkoutEntry.fromJson(item);
      }).toList();
    } on FormatException catch (error) {
      throw StorageException(
        'Некоректний JSON-формат: ${error.message}',
        path: path,
        isDataError: true,
      );
    } on TypeError catch (error) {
      throw StorageException(
        'Порушено типи полів у JSON: $error',
        path: path,
        isDataError: true,
      );
    }
  }

  /// Зберігає повний перелік записів [entries] у форматованому UTF-8 JSON-файлі.
  ///
  /// Автоматично створює цільовий каталог за його відсутності.
  /// Викидає [StorageException] у разі збою запису на диск.
  Future<void> saveAll(List<WorkoutEntry> entries) async {
    final path = filePath;
    final encoder = const JsonEncoder.withIndent('  ');
    final encoded =
        '${encoder.convert(entries.map((e) => e.toJson()).toList())}\n';

    try {
      await Directory(directoryPath).create(recursive: true);
      await File(path).writeAsString(encoded, encoding: utf8);
    } on FileSystemException catch (error) {
      throw StorageException(
        'Не вдалося записати файл: ${error.message}',
        path: path,
      );
    }
  }

  /// Додає новий запис [entry] або оновлює існуючий із тим самим [WorkoutEntry.id].
  Future<WorkoutEntry> upsert(WorkoutEntry entry) async {
    final entries = await loadAll();
    final existingIndex = entries.indexWhere((item) => item.id == entry.id);
    if (existingIndex >= 0) {
      entries[existingIndex] = entry;
    } else {
      entries.add(entry);
    }
    await saveAll(entries);
    return entry;
  }

  /// Повертає запис за ідентифікатором [id] або `null`, якщо його не знайдено.
  Future<WorkoutEntry?> findById(String id) async {
    final entries = await loadAll();
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  /// Повертає записи, що відповідають заданим фільтрам.
  Future<List<WorkoutEntry>> filter({
    String? activity,
    int? minPulse,
    Wellbeing? feeling,
  }) async {
    final entries = await loadAll();
    final normalizedActivity = activity?.trim().toLowerCase();

    return entries.where((entry) {
      if (normalizedActivity != null &&
          normalizedActivity.isNotEmpty &&
          entry.activity.toLowerCase() != normalizedActivity) {
        return false;
      }
      if (minPulse != null && entry.pulse < minPulse) {
        return false;
      }
      if (feeling != null && entry.feeling != feeling) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Видаляє запис за [id] і повертає `true`, якщо запис існував.
  Future<bool> deleteById(String id) async {
    final entries = await loadAll();
    final before = entries.length;
    entries.removeWhere((entry) => entry.id == id);
    if (entries.length == before) {
      return false;
    }
    await saveAll(entries);
    return true;
  }
}
