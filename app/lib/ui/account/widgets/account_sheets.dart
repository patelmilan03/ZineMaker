// Sign-in and account sheets for Pro accounts (web: ui/account.ts).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/account_service.dart';
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';

/// Whether the account sheet says if the account has Pro. Off while the app is
/// fully free, like sign-in in the menu.
const showProStatus = false;

/// Opens sign-in, or the account when someone is signed in.
Future<void> openAccount(BuildContext context, WidgetRef ref) async {
  final current = await ref.read(appServicesProvider).account.load();
  if (!context.mounted) return;
  if (current == null) {
    final r = await showZmSheet<Refreshed>(context, title: 'Sign in', builder: (_) => const _SignIn());
    if (r != null && context.mounted) toast(context, welcome(r));
  } else {
    final done = await showZmSheet<String>(context, title: 'Your account', builder: (_) => _Account(current));
    if (done != null && context.mounted) toast(context, done);
  }
}

/// What to say after signing in.
String welcome(Refreshed r) => switch (r.note) {
      RefreshNote.keyFull => 'Signed in. This device’s Pro key is already linked to two other accounts.',
      RefreshNote.offline => 'Signed in. We couldn’t check Pro just now and will try again.',
      null => (r.account?.pro ?? false)
          ? 'Signed in as ${r.account!.email}. Pro is unlocked.'
          : 'Signed in as ${r.account?.email}. This account doesn’t have Pro yet.',
    };

/// The home screen's way to the account, with a dot while signed in.
class AccountButton extends StatelessWidget {
  const AccountButton({super.key, required this.signedIn, required this.onPressed});
  final bool signedIn;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Stack(children: [
        ZmIconButton(icon: 'user', label: signedIn ? 'Account, signed in' : 'Account, signed out', onPressed: onPressed),
        if (signedIn)
          Positioned(
            right: 2,
            top: 2,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('signed-in-dot'),
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: ZmFixed.online, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
              ),
            ),
          ),
      ]);
}

/// The account row for the menu.
class AccountRow extends ConsumerWidget {
  const AccountRow({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<AccountStatus?>(
        future: ref.read(appServicesProvider).account.load(),
        builder: (context, snap) {
          final a = snap.data;
          return ListItem(
            key: const ValueKey('account-row'),
            icon: 'shield',
            title: a == null ? 'Sign in to your Pro account' : 'Your account',
            sub: a?.email ?? '${ref.read(appServicesProvider).account.emailSignIn ? 'Email or Google' : 'With Google'}. Free use needs no account.',
            onTap: onTap,
          );
        },
      );
}

class _SignIn extends ConsumerStatefulWidget {
  const _SignIn();
  @override
  ConsumerState<_SignIn> createState() => _SignInState();
}

class _SignInState extends ConsumerState<_SignIn> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo;
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Library get _library => ref.read(libraryProvider.notifier);

  /// Runs one step with the buttons off, showing [working] and any problem.
  Future<void> _run(String working, Future<void> Function() step) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = working;
    });
    String? problem;
    try {
      await step();
    } on AuthFailure catch (e) {
      problem = e.message;
    } catch (_) {
      problem = unreachableMessage;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = problem;
    });
  }

  void _close(Refreshed? r) {
    if (r != null && mounted) Navigator.pop(context, r);
  }

  void _google() => _run('Opening Google…', () async => _close(await _library.signInWithGoogle()));

  void _send() {
    final address = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(() => _message = 'Enter your email address.');
      return;
    }
    _run('Sending…', () async {
      await ref.read(appServicesProvider).account.sendCode(address);
      if (mounted) {
        _code.clear();
        setState(() => _sentTo = address);
      }
    });
  }

  void _verify() {
    if (_code.text.trim().isEmpty) return;
    _run('Checking…', () async => _close(await _library.signInWithCode(_sentTo!, _code.text)));
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;
    final withEmail = ref.read(appServicesProvider).account.emailSignIn;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (sentTo == null) ...[
        Text('You’re not signed in.', style: zmItemTitle),
        const SizedBox(height: 4),
        Text('Only Pro needs an account. Making zines stays free, with no sign-in.', style: zmItemSub),
        const SizedBox(height: 12),
        ZmButton(label: 'Continue with Google', kind: ZmButtonKind.secondary, wide: true, onPressed: _busy ? null : _google),
        if (withEmail) ...[
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('signin-email'),
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            onSubmitted: (_) => _send(),
            decoration: zmFieldDecoration(label: 'Email', hint: 'you@example.com'),
          ),
          const SizedBox(height: 10),
          ZmButton(label: 'Email me a code', wide: true, onPressed: _busy ? null : _send),
        ],
      ] else ...[
        Text('We emailed a code to $sentTo. It can take a minute; check spam too.', style: zmItemSub),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('signin-code'),
          controller: _code,
          autofocus: true,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          onSubmitted: (_) => _verify(),
          decoration: zmFieldDecoration(label: 'Code from the email'),
        ),
        const SizedBox(height: 10),
        ZmButton(label: 'Sign in', wide: true, onPressed: _busy ? null : _verify),
        const SizedBox(height: 10),
        ZmButton(
          label: 'Use a different email',
          kind: ZmButtonKind.secondary,
          wide: true,
          onPressed: _busy
              ? null
              : () => setState(() {
                    _sentTo = null;
                    _message = null;
                  }),
        ),
      ],
      if (_message != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_message!, style: zmNoteInk)),
    ]);
  }
}

/// The signed-in account: sign out or delete it. Pops with what to say.
class _Account extends ConsumerStatefulWidget {
  const _Account(this.status);
  final AccountStatus status;
  @override
  ConsumerState<_Account> createState() => _AccountState();
}

class _AccountState extends ConsumerState<_Account> {
  String? _message;
  bool _busy = false;

  Future<void> _signOut() async {
    setState(() => _busy = true);
    await ref.read(libraryProvider.notifier).signOut();
    if (mounted) Navigator.pop(context, 'Signed out');
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'Delete your account?',
      message: 'This permanently deletes the account and anything saved to it. Zines on this device stay.',
      confirmLabel: 'Delete account',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref.read(libraryProvider.notifier).deleteAccount();
      if (mounted) Navigator.pop(context, 'Account deleted');
    } on AuthFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListItem(icon: 'user', title: widget.status.email, sub: 'Signed in'),
        if (showProStatus)
          ListItem(
            icon: 'sparkle',
            title: widget.status.pro || (ref.watch(libraryProvider).value?.pro ?? false) ? 'Pro is active' : 'No Pro yet',
            sub: widget.status.pro
                ? 'From this account'
                : (ref.watch(libraryProvider).value?.pro ?? false)
                    ? 'From the Pro key on this device'
                    : 'This account doesn’t have Pro',
          ),
        const SizedBox(height: 8),
        Text('Signing out keeps your zines on this device.', style: zmNoteInk),
        const SizedBox(height: 12),
        ZmButton(label: 'Sign out', kind: ZmButtonKind.secondary, wide: true, onPressed: _busy ? null : _signOut),
        const SizedBox(height: 10),
        ZmButton(label: 'Delete account', kind: ZmButtonKind.secondary, wide: true, onPressed: _busy ? null : _delete),
        if (_message != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_message!, style: zmNoteInk)),
      ]);
}
