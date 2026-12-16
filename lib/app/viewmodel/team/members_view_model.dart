import '../../model/company/company_model.dart';
import '../../model/network/my_response.dart';
import '../../model/team/team_models.dart';
import '../../repository/team_repository.dart';
import '../base_view_model.dart';

/// The shop's people: members with their roles and open invite codes.
/// Owned by the page.
class MembersViewModel extends BaseViewModel {
  MembersViewModel({required this.companyId, required this.myUserId, TeamRepository? repository})
      : _team = repository ?? TeamRepository();

  final String companyId;
  final String? myUserId;
  final TeamRepository _team;

  List<MemberModel> members = const [];
  List<InviteModel> invites = const [];
  bool isLoading = false;
  bool isSaving = false;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();
    final (m, i) = await (_team.getMembers(companyId: companyId), _team.getInvites(companyId: companyId)).wait;
    isLoading = false;
    if (m.isComplete && i.isComplete) {
      members = m.data ?? const [];
      invites = i.data ?? const [];
      notifyListeners();
    } else {
      notify(m.isComplete ? i : m);
    }
  }

  /// Completes with the new code to share.
  Future<MyResponse<String, dynamic>> invite(MemberRole role) async {
    final res = await _act(() => _team.createInvite(companyId: companyId, role: role));
    return res;
  }

  Future<void> setRole(MemberModel member, MemberRole role) =>
      _act(() => _team.setRole(companyId: companyId, userId: member.userId, role: role));

  Future<void> remove(MemberModel member) => _act(() => _team.removeMember(companyId: companyId, userId: member.userId));

  Future<MyResponse<T, dynamic>> _act<T>(Future<MyResponse<T, dynamic>> Function() action) async {
    isSaving = true;
    notifyListeners();
    final res = await action();
    isSaving = false;
    if (res.isComplete) {
      await load();
    } else {
      notify(res);
    }
    return res;
  }
}
