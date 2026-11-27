import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../domain/app_info.dart';

part 'home_view_model.g.dart';

/// ViewModel for the home screen. Placeholder until M6.
@riverpod
String homeTitle(Ref ref) => '${appInfo.name} ${appInfo.version}: app skeleton (M0)';
