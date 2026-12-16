import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:upsi_accounting/app/model/company/company_model.dart';
import 'package:upsi_accounting/app/model/network/my_response.dart';
import 'package:upsi_accounting/app/repository/auth_repository.dart';
import 'package:upsi_accounting/app/repository/company_repository.dart';
import 'package:upsi_accounting/app/viewmodel/auth/auth_view_model.dart';
import 'package:upsi_accounting/app/viewmodel/company/company_view_model.dart';

/// Dummy credential for fakes that never reach a server.
final String _dummy = 'a' * 8;

class FakeAuthRepository extends AuthRepository {
  final StreamController<bool> changes = StreamController<bool>.broadcast();
  bool signedIn = false;
  MyResponse<void, dynamic> signInResult = MyResponse.complete(null);
  MyResponse<SignUpResult, dynamic> signUpResult = MyResponse.complete(SignUpResult.confirmEmail);

  @override
  bool get isSignedIn => signedIn;

  @override
  Stream<bool> signedInChanges() => changes.stream;

  @override
  Future<MyResponse<void, dynamic>> signIn({required String email, required String password}) async =>
      signInResult;

  @override
  Future<MyResponse<SignUpResult, dynamic>> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async =>
      signUpResult;

  MyResponse<void, dynamic> anonymousResult = MyResponse.complete(null);
  int anonymousCalls = 0;

  @override
  Future<MyResponse<void, dynamic>> signInAnonymously() async {
    anonymousCalls++;
    return anonymousResult;
  }

  @override
  Future<MyResponse<void, dynamic>> signOut() async => MyResponse.complete(null);
}

class FakeCompanyRepository extends CompanyRepository {
  MyResponse<MembershipModel?, dynamic> membership = MyResponse.complete(null);
  MyResponse<String, dynamic> createResult = MyResponse.complete('c1');
  int loads = 0;

  @override
  Future<MyResponse<MembershipModel?, dynamic>> getMyMembership() async {
    loads++;
    return membership;
  }

  @override
  Future<MyResponse<String, dynamic>> createCompany({
    required String name,
    String? registrationNo,
    required int fiscalYearStartMonth,
  }) async {
    membership = MyResponse.complete(MembershipModel(
      company: CompanyModel(id: 'c1', name: name, fiscalYearStartMonth: fiscalYearStartMonth),
      role: MemberRole.owner,
    ));
    return createResult;
  }
}

void main() {
  group('AuthViewModel', () {
    test('start reads the stored session and follows changes', () async {
      final repo = FakeAuthRepository()..signedIn = true;
      var resets = 0;
      final vm = AuthViewModel(repository: repo, onSignedOut: () => resets++);

      vm.start();
      expect(vm.isSignedIn, isTrue);

      repo.changes.add(false);
      await Future<void>.delayed(Duration.zero);
      expect(vm.isSignedIn, isFalse);
      expect(resets, 1);
    });

    test('failed login publishes the error and stays signed out', () async {
      final repo = FakeAuthRepository()..signInResult = MyResponse.error('rejected');
      final vm = AuthViewModel(repository: repo)..start();

      await vm.login(email: 'a@b.co', password: _dummy);

      expect(vm.isSignedIn, isFalse);
      expect(vm.isSubmitting, isFalse);
      expect(vm.response.status, ResponseStatus.ERROR);
    });

    test('register needing email confirmation does not sign in', () async {
      final vm = AuthViewModel(repository: FakeAuthRepository())..start();

      await vm.register(fullName: 'Aisyah', email: 'a@b.co', password: _dummy);

      expect(vm.isSignedIn, isFalse);
      expect(vm.response.data, SignUpResult.confirmEmail);
    });

    test('logout signs out and resets other VMs', () async {
      final repo = FakeAuthRepository()..signedIn = true;
      var resets = 0;
      final vm = AuthViewModel(repository: repo, onSignedOut: () => resets++)..start();

      await vm.logout();

      expect(vm.isSignedIn, isFalse);
      expect(resets, 1);
    });
  });

  group('AuthViewModel skip login', () {
    test('signs in anonymously when there is no session', () async {
      final repo = FakeAuthRepository();
      final vm = AuthViewModel(repository: repo, skipLogin: true)..start();

      expect(vm.isSubmitting, isTrue);
      await Future<void>.delayed(Duration.zero);

      expect(repo.anonymousCalls, 1);
      expect(vm.isSignedIn, isTrue);
      expect(vm.isSubmitting, isFalse);
    });

    test('reuses a stored session', () {
      final repo = FakeAuthRepository()..signedIn = true;
      AuthViewModel(repository: repo, skipLogin: true).start();
      expect(repo.anonymousCalls, 0);
    });

    test('failure is published for the retry screen', () async {
      final repo = FakeAuthRepository()..anonymousResult = MyResponse.error('disabled');
      final vm = AuthViewModel(repository: repo, skipLogin: true)..start();
      await Future<void>.delayed(Duration.zero);

      expect(vm.isSignedIn, isFalse);
      expect(vm.response.status, ResponseStatus.ERROR);
    });

    test('is off by default', () {
      final repo = FakeAuthRepository();
      AuthViewModel(repository: repo).start();
      expect(repo.anonymousCalls, 0);
    });
  });

  group('CompanyViewModel', () {
    test('no membership means loaded without a company', () async {
      final vm = CompanyViewModel(repository: FakeCompanyRepository());

      await vm.load();

      expect(vm.state.hasLoaded, isTrue);
      expect(vm.state.company, isNull);
    });

    test('create then reloads the membership as owner', () async {
      final repo = FakeCompanyRepository();
      final vm = CompanyViewModel(repository: repo);
      await vm.load();

      await vm.create(name: 'Kedai Ali', fiscalYearStartMonth: 7);

      expect(repo.loads, 2);
      expect(vm.state.company?.name, 'Kedai Ali');
      expect(vm.state.canEditBooks, isTrue);
      expect(vm.state.isSaving, isFalse);
    });

    test('failed load sets loadFailed for the retry screen', () async {
      final repo = FakeCompanyRepository()..membership = MyResponse.error('offline');
      final vm = CompanyViewModel(repository: repo);

      await vm.load();

      expect(vm.state.hasLoaded, isFalse);
      expect(vm.state.loadFailed, isTrue);
      expect(vm.response.status, ResponseStatus.ERROR);
    });
  });
}
