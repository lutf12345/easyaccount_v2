import 'package:flutter/widgets.dart';

import 'app/config/app_init.dart';
import 'app/view/app.dart';
import 'app/view/app_providers.dart';

Future<void> main() async {
  await init();
  runApp(const AppProviders(child: App())); // providers sit above MaterialApp
}
