import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'config/env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Env.isConfigured) {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      // The anon key works here; newer projects issue sb_publishable_ keys.
      publishableKey: Env.supabaseAnonKey,
    );
  }

  runApp(const ProviderScope(child: EazyAccountingApp()));
}

/// Shortcut to the Supabase client. Only use after a successful init.
SupabaseClient get supabase => Supabase.instance.client;
