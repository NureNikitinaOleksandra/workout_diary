import 'dart:io';

import 'package:args/args.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../models/wellbeing.dart';
import '../models/workout_entry.dart';
import '../network/weather_api_client.dart';
import '../storage/json_workout_repository.dart';
import '../storage/workout_stream_importer.dart';

/// Успішне завершення (sysexits.h).
const int exitOk = 0;

/// Загальна помилка виконання.
const int exitFailure = 1;

/// Некоректні аргументи командного рядка (`EX_USAGE`).
const int exitUsage = 64;

/// Некоректні вхідні дані або відповідь API (`EX_DATAERR`).
const int exitDataErr = 65;

/// Вхідний файл не знайдено або недоступний (`EX_NOINPUT`).
const int exitNoInput = 66;

/// Помилка файлового або мережевого введення-виведення (`EX_IOERR`).
const int exitIoErr = 74;

/// Широта Харкова за замовчуванням для команди `weather`.
const String defaultKharkivLat = '49.9935';

/// Довгота Харкова за замовчуванням для команди `weather`.
const String defaultKharkivLon = '36.2304';

/// Будує парсер аргументів командного рядка пакета `workout_diary`.
ArgParser buildWorkoutArgParser() {
  final parser = ArgParser()
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Вивести цю довідку та завершити роботу.',
    )
    ..addOption(
      'file',
      abbr: 'f',
      defaultsTo: defaultWorkoutsFilePath(),
      valueHelp: 'шлях',
      help: 'Шлях до JSON-файлу локального сховища тренувань.',
    );

  parser.addCommand('list')
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Довідка до команди.')
    ..addOption(
      'activity',
      abbr: 'a',
      valueHelp: 'назва',
      help: 'Фільтрувати за видом активності (без урахування регістру).',
    )
    ..addOption(
      'min-pulse',
      valueHelp: 'уд/хв',
      help: 'Фільтрувати записи із пульсом не нижче вказаного.',
    )
    ..addOption(
      'feeling',
      valueHelp: 'стан',
      help:
          'Фільтрувати за самопочуттям (good/Добре, excellent/Відмінно тощо).',
    );

  parser.addCommand('add')
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Довідка до команди.')
    ..addOption('date', valueHelp: 'РРРР-ММ-ДД', help: 'Дата тренування.')
    ..addOption(
      'activity',
      abbr: 'a',
      valueHelp: 'назва',
      help: 'Вид активності.',
    )
    ..addOption(
      'duration',
      abbr: 'd',
      valueHelp: 'хв',
      help: 'Тривалість (хв).',
    )
    ..addOption(
      'distance',
      abbr: 'k',
      defaultsTo: '0.0',
      valueHelp: 'км',
      help: 'Дистанція (км).',
    )
    ..addOption('pulse', abbr: 'p', valueHelp: 'уд/хв', help: 'Середній пульс.')
    ..addOption(
      'feeling',
      defaultsTo: 'good',
      valueHelp: 'стан',
      help: 'Оцінка самопочуття.',
    );

  parser.addCommand('import')
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Довідка до команди.')
    ..addOption(
      'source',
      abbr: 's',
      defaultsTo: p.join(defaultDataDirectory, 'sample_large.csv'),
      valueHelp: 'шлях',
      help: 'Шлях до CSV-файлу для потокового сканування через openRead().',
    )
    ..addOption(
      'generate',
      valueHelp: 'кількість',
      help: 'Згенерувати тестовий CSV із вказаною кількістю рядків перед скануванням.',
    );

  parser.addCommand('weather')
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Довідка до команди.')
    ..addOption(
      'lat',
      defaultsTo: defaultKharkivLat,
      valueHelp: 'широта',
      help: 'Широта точки прогнозу (за замовчуванням — Харків).',
    )
    ..addOption(
      'lon',
      defaultsTo: defaultKharkivLon,
      valueHelp: 'довгота',
      help: 'Довгота точки прогнозу (за замовчуванням — Харків).',
    )
    ..addOption(
      'timeout',
      defaultsTo: '10',
      valueHelp: 'сек',
      help: 'Тайм-аут HTTP-запиту в секундах.',
    )
    ..addOption(
      'endpoint',
      valueHelp: 'URL',
      help: 'Необов\'язковий URL для перевірки сценаріїв збою API.',
    );

  parser
      .addCommand('stats')
      .addFlag(
        'help',
        abbr: 'h',
        negatable: false,
        help: 'Довідка до команди.',
      );

  return parser;
}

/// Запускає консольний інтерфейс «Щоденник тренувань» із аргументами [args].
///
/// Повертає код завершення за угодою `sysexits.h`. Повідомлення про помилки
/// записуються до [errorSink], основний вивід — до [outputSink].
Future<int> runWorkoutCli(
  List<String> args, {
  StringSink? outputSink,
  StringSink? errorSink,
  http.Client Function()? httpClientFactory,
}) async {
  final out = outputSink ?? stdout;
  final err = errorSink ?? stderr;
  final parser = buildWorkoutArgParser();

  final ArgResults results;
  try {
    results = parser.parse(args);
  } on FormatException catch (error) {
    err.writeln('Помилка аргументів: ${error.message}');
    err.writeln('');
    _printUsage(parser, err);
    return exitUsage;
  }

  if (results.flag('help')) {
    _printUsage(parser, out);
    return exitOk;
  }

  final command = results.command;
  if (command == null) {
    err.writeln('Не вказано команду.');
    err.writeln('');
    _printUsage(parser, err);
    return exitUsage;
  }

  if (command.flag('help')) {
    _printCommandUsage(parser, command.name ?? '', out);
    return exitOk;
  }

  final filePath = results.option('file') ?? defaultWorkoutsFilePath();
  final repository = JsonWorkoutRepository.fromFilePath(filePath);

  return switch (command.name) {
    'list' => _handleList(repository, command, out, err),
    'add' => _handleAdd(repository, command, out, err),
    'import' => _handleImport(command, out, err),
    'weather' => _handleWeather(
      command,
      out,
      err,
      httpClientFactory ?? http.Client.new,
    ),
    'stats' => _handleStats(repository, out, err),
    _ => () async {
      err.writeln('Невідома команда "${command.name}".');
      return exitUsage;
    }(),
  };
}

void _printUsage(ArgParser parser, StringSink sink) {
  sink.writeln('Щоденник тренувань (workout_diary CLI)');
  sink.writeln(
    'Використання: dart run bin/workout_diary.dart [опції] <команда> [параметри]',
  );
  sink.writeln('');
  sink.writeln('Глобальні опції:');
  sink.writeln(parser.usage);
  sink.writeln('');
  sink.writeln('Команди:');
  sink.writeln('  list     Показати збережені тренування (із фільтрацією).');
  sink.writeln('  add      Додати нове тренування до JSON-сховища.');
  sink.writeln('  import   Потоково просканувати CSV-файл через openRead().');
  sink.writeln(
    '  weather  Отримати поточну погоду (Open-Meteo) для тренування.',
  );
  sink.writeln(
    '  stats    Вивести зведену статистику за збереженими записами.',
  );
}

void _printCommandUsage(ArgParser parser, String name, StringSink sink) {
  final subParser = parser.commands[name];
  if (subParser == null) {
    _printUsage(parser, sink);
    return;
  }
  sink.writeln('Команда: $name');
  sink.writeln(subParser.usage);
}

Future<int> _handleList(
  JsonWorkoutRepository repository,
  ArgResults command,
  StringSink out,
  StringSink err,
) async {
  final rawMinPulse = command.option('min-pulse');
  int? minPulse;
  if (rawMinPulse != null) {
    minPulse = int.tryParse(rawMinPulse);
    if (minPulse == null) {
      err.writeln('Некоректне значення --min-pulse: "$rawMinPulse".');
      return exitUsage;
    }
  }

  final rawFeeling = command.option('feeling');
  Wellbeing? feeling;
  if (rawFeeling != null) {
    feeling = Wellbeing.tryParse(rawFeeling);
    if (feeling == null) {
      err.writeln('Невідоме самопочуття --feeling: "$rawFeeling".');
      return exitDataErr;
    }
  }

  try {
    final entries = await repository.filter(
      activity: command.option('activity'),
      minPulse: minPulse,
      feeling: feeling,
    );
    if (entries.isEmpty) {
      out.writeln('Записів не знайдено (файл: ${repository.filePath}).');
      return exitOk;
    }
    out.writeln('Знайдено записів: ${entries.length} (${repository.filePath})');
    for (final entry in entries) {
      out.writeln(
        '  [${entry.id}] ${entry.isoDate} | ${entry.activity} | '
        '${entry.durationMin} хв | ${entry.distanceKm.toStringAsFixed(1)} км | '
        '${entry.pulse} уд/хв | ${entry.feeling}',
      );
    }
    return exitOk;
  } on StorageException catch (error) {
    err.writeln(error.message);
    return error.isDataError ? exitDataErr : exitIoErr;
  }
}

Future<int> _handleAdd(
  JsonWorkoutRepository repository,
  ArgResults command,
  StringSink out,
  StringSink err,
) async {
  final rawDate = command.option('date');
  final rawActivity = command.option('activity');
  final rawDuration = command.option('duration');
  final rawDistance = command.option('distance') ?? '0.0';
  final rawPulse = command.option('pulse');
  final rawFeeling = command.option('feeling') ?? 'good';

  if (rawDate == null ||
      rawActivity == null ||
      rawDuration == null ||
      rawPulse == null) {
    err.writeln(
      'Обов\'язкові опції команди add: --date, --activity, --duration, --pulse.',
    );
    return exitUsage;
  }

  final durationMin = int.tryParse(rawDuration);
  final distanceKm = double.tryParse(rawDistance);
  final pulse = int.tryParse(rawPulse);
  if (durationMin == null || distanceKm == null || pulse == null) {
    err.writeln('Поля --duration, --distance і --pulse мають бути числами.');
    return exitDataErr;
  }

  final WorkoutEntry entry;
  try {
    entry = WorkoutEntry.fromJson({
      'date': rawDate,
      'activity': rawActivity,
      'durationMin': durationMin,
      'distanceKm': distanceKm,
      'pulse': pulse,
      'feeling': rawFeeling,
    });
  } on FormatException catch (error) {
    err.writeln('Некоректні дані тренування: ${error.message}');
    return exitDataErr;
  }

  try {
    await repository.upsert(entry);
    out.writeln('Збережено тренування [${entry.id}] у ${repository.filePath}');
    return exitOk;
  } on StorageException catch (error) {
    err.writeln(error.message);
    return error.isDataError ? exitDataErr : exitIoErr;
  }
}

Future<int> _handleImport(
  ArgResults command,
  StringSink out,
  StringSink err,
) async {
  final sourcePath =
      command.option('source') ??
      p.join(defaultDataDirectory, 'sample_large.csv');
  final rawGenerate = command.option('generate');

  if (rawGenerate != null) {
    final rowCount = int.tryParse(rawGenerate);
    if (rowCount == null || rowCount <= 0) {
      err.writeln('Параметр --generate має бути додатним цілим числом.');
      return exitUsage;
    }
    try {
      final bytes = await generateSampleWorkoutCsv(
        sourcePath,
        rowCount: rowCount,
      );
      out.writeln('Згенеровано $sourcePath ($rowCount рядків, $bytes байт).');
    } on FileSystemException catch (error) {
      err.writeln('Помилка створення файлу: ${error.message}');
      return exitIoErr;
    }
  }

  try {
    final stopwatch = Stopwatch()..start();
    final summary = await scanWorkoutCsvStream(sourcePath);
    stopwatch.stop();

    out.writeln('Потокове сканування (openRead): $sourcePath');
    out.writeln('  Усього рядків прочитано: ${summary.totalLines}');
    out.writeln('  Коректних записів:       ${summary.validCount}');
    out.writeln('  Відхилених рядків:       ${summary.errorCount}');
    out.writeln('  Сумарна тривалість:      ${summary.totalDurationMin} хв');
    out.writeln(
      '  Сумарна дистанція:       ${summary.totalDistanceKm.toStringAsFixed(1)} км',
    );
    out.writeln(
      '  Середній пульс:          ${summary.averagePulse.toStringAsFixed(1)} уд/хв',
    );
    out.writeln(
      '  Час потокової обробки:   ${stopwatch.elapsedMilliseconds} мс',
    );

    if (summary.sampleErrors.isNotEmpty) {
      out.writeln('  Приклади відхилених рядків:');
      for (final sample in summary.sampleErrors) {
        out.writeln('    - $sample');
      }
    }
    return exitOk;
  } on PathNotFoundException catch (error) {
    err.writeln('Вхідний CSV-файл не знайдено: ${error.path}');
    return exitNoInput;
  } on FileSystemException catch (error) {
    err.writeln('Помилка читання CSV: ${error.message}');
    return exitIoErr;
  }
}

Future<int> _handleWeather(
  ArgResults command,
  StringSink out,
  StringSink err,
  http.Client Function() httpClientFactory,
) async {
  final rawLat = command.option('lat') ?? defaultKharkivLat;
  final rawLon = command.option('lon') ?? defaultKharkivLon;
  final rawTimeout = command.option('timeout') ?? '10';
  final rawEndpoint = command.option('endpoint');

  final lat = double.tryParse(rawLat);
  final lon = double.tryParse(rawLon);
  final timeoutSec = int.tryParse(rawTimeout);
  if (lat == null || lon == null || timeoutSec == null || timeoutSec <= 0) {
    err.writeln('Параметри --lat, --lon мають бути числами, --timeout > 0.');
    return exitUsage;
  }

  Uri? endpointOverride;
  if (rawEndpoint != null) {
    final parsed = Uri.tryParse(rawEndpoint);
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      err.writeln('Некоректний URL у --endpoint: "$rawEndpoint".');
      return exitUsage;
    }
    endpointOverride = parsed;
  }

  final apiClient = WeatherApiClient(
    httpClientFactory(),
    timeout: Duration(seconds: timeoutSec),
  );
  try {
    final weather = await apiClient.fetchCurrentWeather(
      latitude: lat,
      longitude: lon,
      endpointOverride: endpointOverride,
    );
    out.writeln('Погода (Open-Meteo) для ($lat, $lon):');
    out.writeln('  Час:         ${weather.observedAt.toIso8601String()}');
    out.writeln('  Стан:        ${weather.conditionDescription}');
    out.writeln('  Температура: ${weather.temperatureC.toStringAsFixed(1)} °C');
    out.writeln(
      '  Вітер:       ${weather.windSpeedKmh.toStringAsFixed(1)} км/год',
    );
    out.writeln(
      '  Опади:       ${weather.precipitationMm.toStringAsFixed(1)} мм',
    );
    out.writeln('  Порада:      ${weather.trainingAdvice}');
    return exitOk;
  } on TransportApiException catch (error) {
    err.writeln('Помилка транспорту (рівень 1): $error');
    return exitIoErr;
  } on ProtocolApiException catch (error) {
    err.writeln('Помилка протоколу HTTP (рівень 2): $error');
    return exitFailure;
  } on DataApiException catch (error) {
    err.writeln('Помилка даних відповіді (рівень 3): $error');
    return exitDataErr;
  } finally {
    apiClient.close();
  }
}

Future<int> _handleStats(
  JsonWorkoutRepository repository,
  StringSink out,
  StringSink err,
) async {
  try {
    final entries = await repository.loadAll();
    if (entries.isEmpty) {
      out.writeln('Сховище порожнє (${repository.filePath}).');
      return exitOk;
    }

    final totalMinutes = entries.fold<int>(0, (sum, e) => sum + e.durationMin);
    final totalDistance = entries.fold<double>(
      0.0,
      (sum, e) => sum + e.distanceKm,
    );
    final avgPulse =
        entries.fold<int>(0, (sum, e) => sum + e.pulse) / entries.length;
    final byActivity = <String, int>{};
    for (final entry in entries) {
      byActivity[entry.activity] = (byActivity[entry.activity] ?? 0) + 1;
    }

    out.writeln('Статистика щоденника (${repository.filePath}):');
    out.writeln('  Усього тренувань:   ${entries.length}');
    out.writeln('  Сумарна тривалість: $totalMinutes хв');
    out.writeln('  Сумарна дистанція:  ${totalDistance.toStringAsFixed(1)} км');
    out.writeln('  Середній пульс:     ${avgPulse.toStringAsFixed(1)} уд/хв');
    out.writeln('  За активностями:');
    for (final item in byActivity.entries) {
      out.writeln('    - ${item.key}: ${item.value}');
    }
    return exitOk;
  } on StorageException catch (error) {
    err.writeln(error.message);
    return error.isDataError ? exitDataErr : exitIoErr;
  }
}
