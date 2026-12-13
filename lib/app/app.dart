import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';

class EazyAccountingApp extends ConsumerWidget {
  const EazyAccountingApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'eazyAccounting',
      debugShowCheckedModeBanner: false,
      theme: buildEazyAccountingTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
