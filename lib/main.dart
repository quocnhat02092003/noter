import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Vietnamese date/time formatting used across the UI.
  await initializeDateFormatting('vi');
  runApp(const ProviderScope(child: NoterApp()));
}
