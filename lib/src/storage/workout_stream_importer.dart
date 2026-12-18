import 'dart:convert';
import 'dart:io';

import '../models/workout_data.dart' show rawWorkoutRecords;
import '../models/workout_entry.dart';

/// Зведена статистика потокового сканування CSV-файлу без накопичення записів.
typedef StreamScanSummary = ({
  int totalLines,
  int validCount,
  int errorCount,
  int totalDurationMin,
  double totalDistanceKm,
  double averagePulse,
  List<String> sampleErrors,
});

/// Потоково читає CSV-файл за шляхом [filePath] через `openRead()`
/// із конвеєром `utf8.decoder` → [LineSplitter] без завантаження файлу цілком.
///
/// Зберігає в пам'яті лише лічильники, суми та щонайбільше [maxSampleErrors]
/// прикладів помилок розбору. Пропускає порожні рядки та заголовок `date;...`.
Future<StreamScanSummary> scanWorkoutCsvStream(
  String filePath, {
  int maxSampleErrors = 5,
}) async {
  var totalLines = 0;
  var validCount = 0;
  var errorCount = 0;
  var totalDurationMin = 0;
  var totalDistanceKm = 0.0;
  var totalPulse = 0;
  final sampleErrors = <String>[];

  final lines = File(filePath)
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter());

  await for (final line in lines) {
    totalLines++;
    final trimmed = line.trim();
    if (trimmed.isEmpty) {
      continue;
    }
    if (totalLines == 1 &&
        (trimmed.toLowerCase().startsWith('date;') ||
            trimmed.toLowerCase().startsWith('дата;'))) {
      continue;
    }

    try {
      final entry = WorkoutEntry.fromCsv(trimmed);
      validCount++;
      totalDurationMin += entry.durationMin;
      totalDistanceKm += entry.distanceKm;
      totalPulse += entry.pulse;
    } on FormatException catch (error) {
      errorCount++;
      if (sampleErrors.length < maxSampleErrors) {
        sampleErrors.add('Рядок $totalLines: ${error.message}');
      }
    }
  }

  return (
    totalLines: totalLines,
    validCount: validCount,
    errorCount: errorCount,
    totalDurationMin: totalDurationMin,
    totalDistanceKm: totalDistanceKm,
    averagePulse: validCount == 0 ? 0.0 : totalPulse / validCount,
    sampleErrors: sampleErrors,
  );
}

/// Генерує великий тестовий CSV-файл за шляхом [filePath] на [rowCount] рядків
/// засобами буферизованого [IOSink] (`openWrite`), циклічно використовуючи
/// [rawWorkoutRecords].
///
/// Повертає фактичний розмір створеного файлу в байтах.
Future<int> generateSampleWorkoutCsv(
  String filePath, {
  int rowCount = 5000,
}) async {
  final file = File(filePath);
  await file.parent.create(recursive: true);

  final sink = file.openWrite(encoding: utf8);
  try {
    sink.writeln('date;activity;durationMin;distanceKm;pulse;feeling');
    for (var i = 0; i < rowCount; i++) {
      sink.writeln(rawWorkoutRecords[i % rawWorkoutRecords.length]);
    }
  } finally {
    await sink.close();
  }

  return file.length();
}
