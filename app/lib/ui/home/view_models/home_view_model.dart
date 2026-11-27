import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../domain/core/config.dart';

part 'home_view_model.g.dart';

/// ViewModel for the home screen. Placeholder until M6.
@riverpod
String homeTitle(Ref ref) => '${app.name} ${app.version}: app skeleton (M0)';
