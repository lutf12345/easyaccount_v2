import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../assets/app_options.dart';

class AppProviders extends StatelessWidget {
  const AppProviders({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MultiProvider(providers: providerAssets(), child: child);
}
