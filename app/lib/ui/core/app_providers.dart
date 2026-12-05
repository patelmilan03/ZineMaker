// App-wide state: the services (storage, photos, PDF saving) and the library
// of zines. Riverpod notifiers are the view models (D10).

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../data/services/account_service.dart';
import '../../data/services/app_services.dart';
import '../../data/services/pro_service.dart';
import '../../data/services/sample_zines.dart';
import '../../domain/core/config.dart';
import '../../domain/core/model.dart';
import '../../domain/core/model.dart' as core show changeFormat;

part 'app_providers.g.dart';

/// Overridden in main.dart (and in tests) with the opened services.
@Riverpod(keepAlive: true)
AppServices appServices(Ref ref) => throw UnimplementedError('appServicesProvider must be overridden');

class LibraryState {
  const LibraryState({required this.zines, required this.pro, this.search = '', this.accountEmail});

  /// Oldest first, the carousel's order.
  final List<Zine> zines;

  /// True only with a signed Pro pass: this device's friend key (ProService)
  /// or the signed-in account's (AccountService).
  final bool pro;
  final String search;

  /// Who is signed in to a Pro account; null when nobody is.
  final String? accountEmail;

  Zine? byId(String id) {
    for (final z in zines) {
      if (z.id == id) return z;
    }
    return null;
  }

  bool isAllowed(String feature) => isAllowedFeature(feature, pro);

  List<Zine> get filtered {
    final q = search.trim().toLowerCase();
    return q.isEmpty ? zines : [for (final z in zines) if (z.name.toLowerCase().contains(q)) z];
  }

  LibraryState copyWith({List<Zine>? zines, bool? pro, String? search}) =>
      LibraryState(zines: zines ?? this.zines, pro: pro ?? this.pro, search: search ?? this.search, accountEmail: accountEmail);
}

bool isAllowedFeature(String feature, bool pro) => isAllowed(feature, pro);

@Riverpod(keepAlive: true)
class Library extends _$Library {
  AppServices get _s => ref.read(appServicesProvider);

  @override
  Future<LibraryState> build() async {
    final repo = _s.repo;
    final pro = await _isPro();
    var zines = await repo.all();
    if (zines.isEmpty && (await repo.getMeta('seeded')) != true) {
      zines = await seedSamples(repo: repo, images: _s.images, importer: _s.importer);
      await repo.setMeta('seeded', true);
    }
    // Renew the account's pass once a day, without holding up the app.
    unawaited(Future(renewAccount).catchError((Object _) {}));
    return LibraryState(zines: _sorted(zines), pro: pro, accountEmail: await _accountEmail());
  }

  Future<bool> _isPro() async {
    if ((await _s.pro.load().catchError((Object _) => ProStatus.free)).pro) return true;
    return (await _s.account.load().catchError((Object _) => null))?.pro ?? false;
  }

  Future<String?> _accountEmail() async => (await _s.account.load().catchError((Object _) => null))?.email;

  /// After the account changed: Pro and who is signed in.
  Future<void> _syncAccount() async {
    final pro = await _isPro();
    final email = await _accountEmail();
    if (state.hasValue) {
      state = AsyncData(LibraryState(zines: _now.zines, pro: pro, search: _now.search, accountEmail: email));
    }
  }

  Future<void> renewAccount() async {
    await future;
    if (!await _s.account.refreshDue()) return;
    await _s.account.refresh();
    await _syncAccount();
  }

  Future<Refreshed> signInWithCode(String email, String code) async {
    final r = await _s.account.verifyCode(email, code);
    await _syncAccount();
    return r;
  }

  Future<Refreshed?> signInWithGoogle() async {
    final r = await _s.account.signInWithGoogle();
    if (r != null) await _syncAccount();
    return r;
  }

  Future<void> signOut() async {
    await _s.account.signOut();
    await _syncAccount();
  }

  Future<void> deleteAccount() async {
    await _s.account.deleteAccount();
    await _syncAccount();
  }

  LibraryState get _now => state.requireValue;

  static List<Zine> _sorted(List<Zine> z) => List.of(z)..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  void _set(List<Zine> zines) => state = AsyncData(_now.copyWith(zines: _sorted(zines)));

  Future<void> add(Zine zine) async {
    await _s.repo.put(zine);
    _set([..._now.zines, zine]);
  }

  /// Saves an edited zine and updates the list.
  Future<void> save(Zine zine) async {
    await _s.repo.put(zine);
    replaced(zine);
  }

  /// The list learns about a zine another view model already saved.
  void replaced(Zine zine) {
    if (!state.hasValue) return;
    _set([for (final z in _now.zines) z.id == zine.id ? zine : z]);
  }

  Future<void> delete(String id) async {
    final z = _now.byId(id);
    for (final img in z == null ? const <String>[] : imageIdsOf(z)) {
      _s.previews.evict(img);
    }
    await _s.repo.delete(id);
    _set([for (final z in _now.zines) if (z.id != id) z]);
  }

  /// Copies pages and photos into a new zine.
  Future<Zine> duplicate(Zine zine) async {
    final map = <String, String>{};
    // Ids first, the zine's id second: the copied photos get re-pointed.
    final copyId = uid('z');
    for (final id in imageIdsOf(zine)) {
      final n = await _s.images.copyImage(id, copyId);
      if (n != null) map[id] = n;
    }
    final copy = duplicateZine(zine, map, ModelDeps(newId: () => copyId));
    await add(copy);
    return copy;
  }

  Future<void> rename(Zine zine, String name) async {
    final v = name.trim();
    if (v.isEmpty) return;
    await save(zine.copyWith(name: v, nameLinked: false, updatedAt: DateTime.now().millisecondsSinceEpoch));
  }

  /// Switches a zine's format or page count from the library (not undoable;
  /// the sheet asks first when pages would be lost). Photos only the dropped
  /// pages used are deleted.
  Future<void> changeFormat(Zine zine, ZineFormat format, int pageCount) async {
    final r = core.changeFormat(zine, format, pageCount);
    await save(r.zine.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch));
    await _s.images.deleteUnused(zine.id, imageIdsOf(r.zine).toSet());
  }

  /// Sends a friend Pro key; unlocks Pro here when it works.
  Future<RedeemOutcome> redeemKey(String key) async {
    final r = await _s.pro.redeem(key);
    if (r is Redeemed) {
      state = AsyncData(_now.copyWith(pro: true));
      // Signed in already: link the new key to the account.
      if (await _s.account.load() != null) unawaited(_s.account.refresh().then<void>((_) {}, onError: (Object _) {}));
    }
    return r;
  }

  void setSearch(String q) => state = AsyncData(_now.copyWith(search: q));

  /// "Add the sample zines again" from the menu.
  Future<List<Zine>> addSamples() async {
    final made = await seedSamples(repo: _s.repo, images: _s.images, importer: _s.importer);
    _set([..._now.zines, ...made]);
    return made;
  }
}
