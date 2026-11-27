// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'home_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// ViewModel for the home screen. Placeholder until M6.

@ProviderFor(homeTitle)
final homeTitleProvider = HomeTitleProvider._();

/// ViewModel for the home screen. Placeholder until M6.

final class HomeTitleProvider
    extends $FunctionalProvider<String, String, String>
    with $Provider<String> {
  /// ViewModel for the home screen. Placeholder until M6.
  HomeTitleProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeTitleProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeTitleHash();

  @$internal
  @override
  $ProviderElement<String> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String create(Ref ref) {
    return homeTitle(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String>(value),
    );
  }
}

String _$homeTitleHash() => r'ce1b47e66ad1aa2fbc47560e344e496c2f2cdb94';
