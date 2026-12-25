// Mirrors web/test/core/titleink.test.ts.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/core/title_ink.dart';

List<int> grey(List<int> values) => [for (final v in values) ...[v, v, v, 255]];

void main() {
  test('measures brightness from black to white', () {
    expect(meanLuminance(grey([0])), 0);
    expect(meanLuminance(grey([255])), closeTo(1, 1e-9));
    expect(meanLuminance(grey([0, 255])), closeTo(0.5, 1e-9));
    expect(meanLuminance([0, 255, 0, 255]), greaterThan(meanLuminance([0, 0, 255, 255])));
    expect(meanLuminance([]), 0);
  });

  test('black on light, white on dark, whichever is easier to read in between', () {
    expect(inkOn(1), TitleInk.black);
    expect(inkOn(0), TitleInk.white);
    expect(inkOn(meanLuminance(grey([100]))), TitleInk.white);
    expect(inkOn(meanLuminance(grey([140]))), TitleInk.black);
  });

  test('stored only when black or picked by hand, as on the web', () {
    final z = createZine(const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4));
    expect(z.toJson().keys.where((k) => k.startsWith('titleInk')), isEmpty);
    final black = z.withTitleInk(TitleInk.black, fixed: false);
    expect(black.toJson()['titleInk'], 'black');
    expect(black.toJson().containsKey('titleInkFixed'), isFalse);
    final white = Zine.fromJson(black.withTitleInk(TitleInk.white, fixed: true).toJson());
    expect(white.titleInk, isNull);
    expect(white.titleInkFixed, isTrue);
    expect(white.copyWith(name: 'x').titleInkFixed, isTrue);
  });
}
