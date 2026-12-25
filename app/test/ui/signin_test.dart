// Pro sign-in screens with a stand-in for Supabase.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:zinemaker/data/services/account_service.dart';
import 'package:zinemaker/data/services/pro_service.dart';
import 'package:zinemaker/platform/auth/supabase_gateway.dart';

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
  Future<Session?> signInWithGoogle() async => current = _session;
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

Future<TestEnv> _env({bool? email, bool signedIn = false}) {
  final gateway = _Gateway();
  if (signedIn) gateway.current = _Gateway._session;
  return TestEnv.create(
    account: (repo) => email == null
        ? AccountService(repo, ProService(repo), gateway: () async => gateway, post: (url, headers, body) async => (500, '{}'))
        : AccountService(repo, ProService(repo),
            gateway: () async => gateway, post: (url, headers, body) async => (500, '{}'), emailSignIn: email),
  );
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await _settle(tester);
}

void main() {
  TestEnv? env;

  tearDown(() async {
    await env?.dispose();
    env = null;
  });

  Future<void> openSignIn(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env!.app());
    await _settle(tester);
    await _tap(tester, find.byTooltip('Menu'));
    await _tap(tester, find.byKey(const ValueKey('account-row')));
  }

  testWidgets('someone still signed in can sign out, with no word of Pro', (tester) async {
    env = (await tester.runAsync(() => _env(signedIn: true)))!;
    await tester.runAsync(() => env!.repo.setMeta('account', {'userId': 'u1', 'email': 'a@example.test', 'pass': null, 'checkedAt': 0}));
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env!.app());
    await _settle(tester);
    await _tap(tester, find.byTooltip('Menu'));
    await _tap(tester, find.text('Account'));
    expect(find.text('a@example.test'), findsOneWidget);
    expect(find.textContaining('Pro'), findsNothing);
    await _tap(tester, find.text('Sign out'));
    await tester.pump(const Duration(seconds: 5));
    await _tap(tester, find.byTooltip('Menu'));
    expect(find.text('Replay the tips'), findsOneWidget);
    expect(find.text('Account'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  // Sign-in is hidden from the menu while ZineMaker is fully free (2026-12-16);
  // the code stays, so these are skipped until the row comes back.
  testWidgets('Google is the only way in for now', skip: true, (tester) async {
    env = (await tester.runAsync(_env))!;
    await openSignIn(tester);
    expect(find.byKey(const ValueKey('signin-email')), findsNothing);
    expect(find.text('Email me a code'), findsNothing);
    await _tap(tester, find.text('Continue with Google'));
    expect(find.textContaining('We couldn’t check Pro just now'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5)); // the toast goes
    // The home screen now shows who is signed in, with a way out.
    expect(find.byKey(const ValueKey('signed-in-dot')), findsOneWidget);
    await _tap(tester, find.byTooltip('Account, signed in'));
    expect(find.text('a@example.test'), findsOneWidget);
    expect(find.text('No Pro yet'), findsOneWidget);
    await _tap(tester, find.text('Sign out'));
    await tester.pump(const Duration(seconds: 5));
    expect(find.byKey(const ValueKey('signed-in-dot')), findsNothing);
    expect(find.byTooltip('Account, signed out'), findsOneWidget);
    await _tap(tester, find.byTooltip('Menu'));
    expect(find.text('With Google. Free use needs no account.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  test('a closed or refused account picker is never silent', () {
    final closed = googleFailureMessage(const GoogleSignInException(code: GoogleSignInExceptionCode.canceled, description: '[16] nope'));
    expect(closed, startsWith('Not signed in.'));
    expect(closed, contains('canceled: [16] nope'));
  });

  testWidgets('with email switched on, a code signs in', skip: true, (tester) async {
    env = (await tester.runAsync(() => _env(email: true)))!;
    await openSignIn(tester);
    Future<void> tap(Finder f) => _tap(tester, f);
    expect(find.text('Continue with Google'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('signin-email')), 'a@example.test');
    await tap(find.text('Email me a code'));
    await tester.enterText(find.byKey(const ValueKey('signin-code')), '000000');
    await tap(find.text('Sign in').last);
    expect(find.text('That code is wrong or has expired.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('signin-code')), '123456');
    await tap(find.text('Sign in').last);
    expect(find.textContaining('We couldn’t check Pro just now'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
  });
}
