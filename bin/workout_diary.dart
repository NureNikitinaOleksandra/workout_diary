import 'dart:io';

import 'package:workout_diary/workout_diary.dart';

/// Точка входу консольного застосунку «Щоденник тренувань».
Future<void> main(List<String> args) async {
  exitCode = await runWorkoutCli(args);
}
