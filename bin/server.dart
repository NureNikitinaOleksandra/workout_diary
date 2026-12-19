import 'dart:io';

import 'package:args/args.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:workout_diary/workout_diary.dart';

const int _minPort = 1;
const int _maxPort = 65535;
const int _exitUsage = 64;
const int _exitIoErr = 74;

/// Тонка точка входу HTTP-сервісу «Щоденник тренувань» на базі `shelf`.
Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption(
      'host',
      defaultsTo: defaultServerHost,
      help: 'Адреса мережевого інтерфейсу для прив’язки сервера.',
    )
    ..addOption(
      'port',
      abbr: 'p',
      defaultsTo: Platform.environment['PORT'] ?? '$defaultServerPort',
      help: 'TCP-порт сервера ($_minPort–$_maxPort).',
    )
    ..addOption(
      'file',
      abbr: 'f',
      defaultsTo: defaultWorkoutsFilePath(),
      help: 'Шлях до JSON-файлу сховища тренувань.',
    )
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Показати довідку.');

  final ArgResults parsed;
  try {
    parsed = parser.parse(args);
  } on FormatException catch (error) {
    stderr.writeln('Помилка аргументів: ${error.message}');
    stderr.writeln(parser.usage);
    exitCode = _exitUsage;
    return;
  }

  if (parsed.flag('help')) {
    stdout.writeln('HTTP-сервіс «Щоденник тренувань» (shelf):');
    stdout.writeln(parser.usage);
    return;
  }

  final rawPort = parsed.option('port') ?? '$defaultServerPort';
  final port = int.tryParse(rawPort);
  if (port == null || port < _minPort || port > _maxPort) {
    stderr.writeln(
      'Некоректний порт "$rawPort": очікується ціле число $_minPort–$_maxPort.',
    );
    exitCode = _exitUsage;
    return;
  }

  final host = parsed.option('host') ?? defaultServerHost;
  final filePath = parsed.option('file') ?? defaultWorkoutsFilePath();
  final repository = JsonWorkoutRepository.fromFilePath(filePath);
  final handler = createWorkoutServerHandler(repository);

  try {
    final server = await io.serve(handler, host, port);
    stdout.writeln(
      'HTTP-сервіс запущено: http://${server.address.host}:${server.port}',
    );
    stdout.writeln('Сховище JSON: ${repository.filePath}');
    stdout.writeln('Натисніть Ctrl+C для зупинки.');
  } on SocketException catch (error) {
    stderr.writeln('Не вдалося запустити сервер на $host:$port: $error');
    exitCode = _exitIoErr;
  }
}
