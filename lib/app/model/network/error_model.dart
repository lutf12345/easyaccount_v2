import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../l10n/l10n.dart';

class HttpErrorCode {
  HttpErrorCode._();

  static const int? none = null;
  static const int unauthorized = 401;
  static const int forbidden = 403;
}

/// An error the whole app must react to (e.g. session expired → logout).
class ErrorModel {
  const ErrorModel(this.code, {this.errorMessage});

  final int? code;
  final String? errorMessage;

  bool get isUrgent =>
      code == HttpErrorCode.unauthorized || code == HttpErrorCode.forbidden;

  @override
  bool operator ==(Object other) =>
      other is ErrorModel &&
      other.code == code &&
      other.errorMessage == errorMessage;

  @override
  int get hashCode => Object.hash(code, errorMessage);
}

/// PostgREST codes that mean the JWT is missing, invalid or expired.
/// https://postgrest.org/en/stable/references/errors.html
const Set<String> _postgrestAuthCodes = {'PGRST301', 'PGRST302', 'PGRST303'};

/// HTTP-like status code for a Supabase error, or null if it isn't one.
///
/// Supabase's equivalent of `DioException.response?.statusCode`.
int? statusCodeOf(Object? error) {
  if (error is AuthSessionMissingException) return HttpErrorCode.unauthorized;
  if (error is AuthException) return int.tryParse(error.statusCode ?? '');
  if (error is PostgrestException) {
    final code = error.code;
    if (code == null) return null;
    if (_postgrestAuthCodes.contains(code)) return HttpErrorCode.unauthorized;
    return int.tryParse(code); // PostgREST puts the HTTP status here when no PG code exists
  }
  return null;
}

/// Postgres error code (e.g. `23505` unique violation) of a PostgREST error.
String? postgresCodeOf(Object? error) => error is PostgrestException ? error.code : null;

/// Postgres codes with the same meaning in every feature.
const String pgUniqueViolation = '23505';
const String pgForeignKeyViolation = '23503';
const String pgInsufficientPrivilege = '42501';

/// `.single()` matched no row: usually RLS hid it from the caller.
const String postgrestNoRows = 'PGRST116';

/// User-facing message for an error coming out of a repository.
///
/// Repositories return already-localized `String` errors for known cases
/// (parsing failures, duplicates). Permission and network errors are mapped
/// here; other raw backend exceptions fall back to the generic message,
/// since their text isn't localized.
String errorMessageOf(Object? error) {
  if (error is String && error.isNotEmpty) return error;
  final pgCode = postgresCodeOf(error);
  if (pgCode == pgInsufficientPrivilege || pgCode == postgrestNoRows) {
    return S.current.errorNoPermission;
  }
  if (error is AuthRetryableFetchException) return S.current.errorNetwork;
  return S.current.errorGeneric;
}
