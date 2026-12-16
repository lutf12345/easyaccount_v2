# ViewModel + Provider pattern

How state management is structured in this app (MVVM with `provider`, Supabase backend).
The dashboard feature is the reference implementation: copy its shape for new features.

## Layers

```
View (BaseStatefulPage)        context.read<VM>().action()   ▲ watch / select / Consumer / Selector
ViewModel (BaseViewModel)      await repository.method()     ▲ MyResponse<T, dynamic>   (typed models)
Repository                     await services.method()       ▲ MyResponse<dynamic, dynamic> (raw rows)
Services (BaseServices)        callAPI((client) => client.from(...)...)   ← only layer touching Supabase
```

- Views talk only to ViewModels. ViewModels talk only to repositories.
- Repositories map raw data to models and return `MyResponse.complete` / `.error`.
  **Pass the original Supabase exception through as `error`** so session expiry can be detected.
- Services build the query and wrap it in `callAPI`, which catches everything and returns `MyResponse`.

## Folder layout

```
lib/app/
  config/app_init.dart                       logging + Supabase.initialize
  assets/app_options.dart                    providerAssets(): every global VM
  model/network/my_response.dart             result wrapper
  model/network/error_model.dart             ErrorModel, HttpErrorCode, statusCodeOf, errorMessageOf
  model/<feature>/                           DTOs + enums (fromJson/toJson)
  service/<feature>_services.dart
  repository/<feature>_repository.dart
  viewmodel/base_view_model.dart
  viewmodel/<feature>/<feature>_view_model.dart
  viewmodel/<feature>/<feature>_state.dart   part of the VM file
  view/base_stateful_page.dart
  view/<feature>/<feature>_page.dart
  view/<feature>/widgets/
```

## Session expiry (Supabase in place of Dio)

`statusCodeOf(error)` in `error_model.dart` maps Supabase errors to HTTP-like codes:

| Error | Code |
|---|---|
| `AuthSessionMissingException` | 401 |
| `AuthException.statusCode` | parsed (`'401'`, `'403'`, …) |
| `PostgrestException` code `PGRST301/302/303` (JWT missing/invalid/expired) | 401 |
| `PostgrestException` numeric code | parsed |

`BaseViewModel.notify` sets `urgentError` for 401/403. `BaseStatefulState.showErrorAlertDialog`
then shows "session expired" and calls `onSessionExpired()` (logout → first route).
RLS denials (`42501`) are normal errors, not logouts.

## Providers

- All VMs are app-wide singletons in `providerAssets()`, wrapped by `AppProviders` above `MaterialApp`.
- Global VMs keep state between visits: reset on page entry (`vm.reset()` in the post-frame callback).
- A VM that needs another VM gets a callback resolved lazily with `context.read`, no `ProxyProvider`.
- A screen that owns its VM provides it locally with `ChangeNotifierProvider.value`.
- Register each VM type once.

## ViewModel state

Immutable `State` class in a `part` file, replaced via `copyWith`. Use the `_sentinel`
trick for nullable fields that must be clearable. Simple VMs (e.g. `AuthViewModel`) may use plain fields.

| Situation | Call |
|---|---|
| UI-only change | `_updateState(copyWith(...))` → `notifyListeners()` |
| API result the screen must react to (error dialog, navigate, session expiry) | `notify(response)` |
| Both | set `_state` without notifying, then `notify(response)` (one rebuild) |

## View

- First load in `initState` → `addPostFrameCallback`, with `if (!mounted) return;` after every `await`.
- In `body()`: `select` the `urgentError` and `response`; in a post-frame callback show the
  dialog on `ERROR` and call `vm.consumed()` so it doesn't fire twice.
- `read` in callbacks; `watch` / `select` / `Consumer` / `Selector` in build, keeping rebuild scope small.

## Strings

- Widgets: `context.l10n.xxx`.
- ViewModels / repositories (no context): `S.current.xxx` (`lib/l10n/l10n.dart`), which respects `localeController`.
- Add strings to both `lib/l10n/arb/app_en.arb` and `app_ms.arb`, then regenerate.

## Checklist

- [ ] VM extends `BaseViewModel`, registered in `providerAssets()` (or provided locally).
- [ ] Repository/services constructor-injected with defaults (tests pass fakes).
- [ ] Immutable state + `copyWith`; sentinel for clearable nullables.
- [ ] `notify(response)` for API outcomes, `notifyListeners()` for UI-only.
- [ ] View calls `consumed()` after handling a one-shot response.
- [ ] `if (!mounted) return;` after every `await` in widgets.
- [ ] No `!` on JSON / network / post-await values: `is` checks, `??`, early returns.
- [ ] No hardcoded user-facing strings.
- [ ] Reset global VM state on screen entry when a fresh screen is expected.

## Testing

Extend the repository with a fake that overrides the method (see
`test/viewmodel/dashboard_view_model_test.dart`). No mocking package needed.
