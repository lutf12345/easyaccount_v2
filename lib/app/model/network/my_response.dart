// ignore_for_file: constant_identifier_names

/// Result wrapper passed from services → repositories → view models → views.
///
/// Services return `MyResponse<dynamic, dynamic>` holding raw Supabase data.
/// Repositories map that into typed models (`MyResponse<List<Foo>, dynamic>`).
/// On failure, keep the original exception as [error] so
/// `BaseViewModel.notify` can detect session expiry (401/403).
class MyResponse<T, V> {
  MyResponse.initial()
      : _status = ResponseStatus.INITIAL,
        _data = null,
        _error = null;

  MyResponse.loading()
      : _status = ResponseStatus.LOADING,
        _data = null,
        _error = null;

  MyResponse.complete(T data)
      : _status = ResponseStatus.COMPLETE,
        _data = data,
        _error = null;

  MyResponse.error(V error)
      : _status = ResponseStatus.ERROR,
        _data = null,
        _error = error;

  MyResponse.warning(T data)
      : _status = ResponseStatus.WARNING,
        _data = data,
        _error = null;

  final ResponseStatus _status;
  final T? _data;
  final V? _error;

  T? get data => _data;
  V? get error => _error;
  ResponseStatus get status => _status;

  bool get isComplete => _status == ResponseStatus.COMPLETE;
  bool get isError => _status == ResponseStatus.ERROR;
}

enum ResponseStatus { INITIAL, COMPLETE, ERROR, LOADING, CONSUMED, WARNING }
