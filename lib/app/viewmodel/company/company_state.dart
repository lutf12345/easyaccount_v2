part of 'company_view_model.dart';

class CompanyState {
  static const Object _sentinel = Object();

  const CompanyState({
    this.membership,
    this.isLoading = false,
    this.isSaving = false,
    this.hasLoaded = false,
    this.loadFailed = false,
  });

  /// Null until loaded, and after loading when the user has no company yet.
  final MembershipModel? membership;
  final bool isLoading;
  final bool isSaving;

  /// The last load succeeded, so a null [membership] really means "no company".
  final bool hasLoaded;
  final bool loadFailed;

  CompanyModel? get company => membership?.company;
  MemberRole get role => membership?.role ?? MemberRole.unknown;
  bool get canEditBooks => role.canEditBooks;
  bool can(Permission p) => role.can(p);

  CompanyState copyWith({
    Object? membership = _sentinel,
    bool? isLoading,
    bool? isSaving,
    bool? hasLoaded,
    bool? loadFailed,
  }) =>
      CompanyState(
        membership: identical(membership, _sentinel) ? this.membership : membership as MembershipModel?,
        isLoading: isLoading ?? this.isLoading,
        isSaving: isSaving ?? this.isSaving,
        hasLoaded: hasLoaded ?? this.hasLoaded,
        loadFailed: loadFailed ?? this.loadFailed,
      );
}
