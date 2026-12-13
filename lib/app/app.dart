import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';

class BurgerBossApp extends ConsumerWidget {
  const BurgerBossApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'BurgerBoss',
      debugShowCheckedModeBanner: false,
      theme: buildBurgerBossTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
