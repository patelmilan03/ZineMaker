// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Overridden in main.dart (and in tests) with the opened services.

@ProviderFor(appServices)
final appServicesProvider = AppServicesProvider._();

/// Overridden in main.dart (and in tests) with the opened services.

final class AppServicesProvider
    extends $FunctionalProvider<AppServices, AppServices, AppServices>
    with $Provider<AppServices> {
  /// Overridden in main.dart (and in tests) with the opened services.
  AppServicesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'appServicesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$appServicesHash();

  @$internal
  @override
  $ProviderElement<AppServices> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  AppServices create(Ref ref) {
    return appServices(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AppServices value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AppServices>(value),
    );
  }
}

String _$appServicesHash() => r'77beffee5183e679ac108329830732bd7e2e0b22';

@ProviderFor(Library)
final libraryProvider = LibraryProvider._();

final class LibraryProvider
    extends $AsyncNotifierProvider<Library, LibraryState> {
  LibraryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'libraryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$libraryHash();

  @$internal
  @override
  Library create() => Library();
}

String _$libraryHash() => r'd9de978e300f68b6e133565d9d256a0bbf505b1c';

abstract class _$Library extends $AsyncNotifier<LibraryState> {
  FutureOr<LibraryState> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<AsyncValue<LibraryState>, LibraryState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<LibraryState>, LibraryState>,
              AsyncValue<LibraryState>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
