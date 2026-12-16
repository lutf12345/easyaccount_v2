import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../model/network/my_response.dart';

/// Base for all services. Services are the only layer that touches Supabase.
///
/// Each method builds its query and hands it to [callAPI], which returns
/// `MyResponse.complete(rawData)` or `MyResponse.error(originalException)`.
abstract class BaseServices {
  BaseServices({SupabaseClient? client}) : _client = client;

  final SupabaseClient? _client;

  static final Logger _logger = Logger('BaseServices');

  /// Resolved lazily so services can be constructed before (or without)
  /// `Supabase.initialize`, e.g. in tests that never hit the network.
  SupabaseClient get client => _client ?? Supabase.instance.client;

  Future<MyResponse<dynamic, dynamic>> callAPI(
    Future<dynamic> Function(SupabaseClient client) request,
  ) async {
    try {
      final data = await request(client);
      return MyResponse.complete(data);
    } catch (e, st) {
      _logger.warning('$runtimeType request failed', e, st);
      return MyResponse.error(e);
    }
  }
}
