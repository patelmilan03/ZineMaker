// Pro sign-in screens with a stand-in for Supabase.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/account_service.dart';
import 'package:zinemaker/data/services/pro_service.dart';

import 'support/test_app.dart';

class _Gateway implements AuthGateway {
  static const _session = Session(userId: 'u1', email: 'a@example.test', accessToken: 't');
  Session? current;

  @override
  Future<void> sendCode(String email) async {}
  @override
  Future<Session> verifyCode(String email, String code) async {
    if (code != '123456') throw const AuthFailure('That code is wrong or has expired.');
    return current = _session;
  }

  @override
  Future<Session?> signInWithGoogle() async => null;
  @override
  Future<Session?> session() async => current;
  @override
  Future<void> signOut() async => current = null;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late TestEnv env;

  setUp(() async {
    env = await TestEnv.create(
      account: (repo) => AccountService(
        repo,
        ProService(repo),
        gateway: () async => _Gateway()..current = const Session(userId: 'u1', email: 'a@example.test', accessToken: 't'),
        post: (url, headers, body) async => (500, '{}'),
      ),
    );
  });
  tearDown(() async => env.dispose());

  testWidgets('sign in with an emailed code, then sign out', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await _settle(tester);

    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.tap(f);
      await _settle(tester);
    }

    await tap(find.byTooltip('Menu'));
    await tap(find.byKey(const ValueKey('account-row')));
    expect(find.text('Continue with Google'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('signin-email')), 'a@example.test');
    await tap(find.text('Email me a code'));
    await tester.enterText(find.byKey(const ValueKey('signin-code')), '000000');
    await tap(find.text('Sign in').last);
    expect(find.text('That code is wrong or has expired.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('signin-code')), '123456');
    await tap(find.text('Sign in').last);
    expect(find.textContaining('We couldn’t check Pro just now'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5)); // the toast goes
    await tap(find.byTooltip('Menu'));
    expect(find.text('a@example.test'), findsOneWidget);
    await tap(find.byKey(const ValueKey('account-row')));
    await tap(find.text('Sign out'));
    await tester.pump(const Duration(seconds: 5));
    await tap(find.byTooltip('Menu'));
    expect(find.text('Sign in to your Pro account'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
