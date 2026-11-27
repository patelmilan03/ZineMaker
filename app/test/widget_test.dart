import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/app_info.dart';
import 'package:zinemaker/main.dart';

void main() {
  test('app info has the working title', () {
    expect(appInfo.name, 'ZineMaker');
  });

  testWidgets('home screen shows the skeleton title', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ZineMakerApp()));
    expect(find.textContaining('app skeleton (M0)'), findsOneWidget);
  });
}
