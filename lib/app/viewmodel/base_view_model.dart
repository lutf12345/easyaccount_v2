import 'package:flutter/foundation.dart';

import '../../l10n/l10n.dart';
import '../model/network/error_model.dart';
import '../model/network/my_response.dart';

/// Base class for every ViewModel.
///
/// - [response]: the last API result the view should react to (one-shot).
/// - [urgentError]: set when [response] is a 401/403, so the view can show
///   "session expired" and log out.
/// - [notify]: publish an API result. [consumed]: reset it once handled.
class BaseViewModel with ChangeNotifier {
  MyResponse<dynamic, dynamic> response = MyResponse.initial();
  ErrorModel urgentError = const ErrorModel(HttpErrorCode.none);

  bool _disposed = false;

  void notify(MyResponse<dynamic, dynamic> newResponse) {
    _resetUrgent();
    final code = _urgentStatusCode(newResponse);
    if (code != null) {
      urgentError = ErrorModel(code, errorMessage: S.current.sessionExpiredMessage);
    }
    response = newResponse;
    notifyListeners();
  }

  /// Call after the view handled [response] (dialog, navigation) so it
  /// doesn't fire again on the next rebuild. Does not notify.
  void consumed() {
    response = MyResponse.initial();
    _resetUrgent();
  }

  @override
  void notifyListeners() {
    if (_disposed) return; // a late await may finish after a scoped VM is gone
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// True for a 401/403 result, which must go through [notify] so the
  /// view shows "session expired".
  bool isUrgent(MyResponse<dynamic, dynamic> r) => _urgentStatusCode(r) != null;

  void _resetUrgent() => urgentError = const ErrorModel(HttpErrorCode.none);

  int? _urgentStatusCode(MyResponse<dynamic, dynamic> r) {
    if (r.status != ResponseStatus.ERROR) return null;
    final code = statusCodeOf(r.error);
    if (code == HttpErrorCode.unauthorized || code == HttpErrorCode.forbidden) {
      return code;
    }
    return null;
  }
}
