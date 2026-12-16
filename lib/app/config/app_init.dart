import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Pass at build/run time:
///   flutter run --dart-define-from-file=config/supabase.json
const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const String _supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

final Logger _logger = Logger('AppInit');

Future<void> init() async {
  WidgetsFlutterBinding.ensureInitialized();

  Logger.root.level = kReleaseMode ? Level.WARNING : Level.ALL;
  Logger.root.onRecord.listen((r) {
    debugPrint('[${r.level.name}] ${r.loggerName}: ${r.message}'
        '${r.error != null ? ' — ${r.error}' : ''}');
  });

  if (_supabaseUrl.isEmpty || _supabaseKey.isEmpty) {
    // Requests then fail through BaseServices.callAPI and show the error dialog.
    _logger.warning('SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY not set; Supabase is not initialized.');
    return;
  }
  await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
}
