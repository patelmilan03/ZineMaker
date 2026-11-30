import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/main.dart';

void main() {
  test('app info has the working title and version 0.3.0', () {
    expect(app.name, 'ZineMaker');
    // Kept in sync with web's APP.version and pubspec's version (D12);
    // the shared fixture config.json checks the same value.
    expect(app.version, '0.3.0');
  });

  testWidgets('home screen shows the skeleton title and version', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ZineMakerApp()));
    expect(find.text('ZineMaker 0.3.0: app skeleton (M0)'), findsOneWidget);
  });
}
