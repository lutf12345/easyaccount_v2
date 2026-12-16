import '../../model/team/team_models.dart';
import '../../repository/team_repository.dart';
import '../base_view_model.dart';

/// The audit log, newest first. Owned by the page.
class AuditLogViewModel extends BaseViewModel {
  AuditLogViewModel({required this.companyId, TeamRepository? repository}) : _team = repository ?? TeamRepository();

  final String companyId;
  final TeamRepository _team;

  List<AuditLogModel> entries = const [];
  bool isLoading = false;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    final res = await _team.getAuditLogs(companyId: companyId);
    isLoading = false;
    if (res.isComplete) {
      entries = res.data ?? const [];
      notifyListeners();
    } else {
      notify(res);
    }
  }
}
