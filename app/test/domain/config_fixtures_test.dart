import 'package:zinemaker/domain/core/config.dart';

import 'support/fixtures.dart';

Object? configConstant(String name) => switch (name) {
      'APP' => app,
      'TIERS' => {for (final e in tiers.entries) e.key: e.value},
      'FREE_ZINE_LIMIT' => freeZineLimit,
      'FREE_EXPORTS_PER_MONTH' => freeExportsPerMonth,
      'FORMATS' => {for (final e in formats.entries) e.key.key: e.value},
      'PAPERS' => {for (final e in papers.entries) e.key.key: e.value},
      'DEFAULT_PAPER' => defaultPaper,
      'TEXT_LIMITS' => textLimits,
      'TYPE' => typeSettings,
      'PRINT' => printSettings,
      'IMAGES' => imageSettings,
      'PHOTO' => photoLimits,
      'PAPER_COLOR' => paperColor,
      'INK_COLOR' => inkColor,
      'AUTOSAVE_MS' => autosaveMs,
      'BACKGROUND' => background,
      _ => throw UnsupportedError('No Dart constant for $name'),
    };

void main() {
  runFixtureFile('config.json', (c) {
    final i = c.input;
    return toPlain(switch (c.fn) {
      'constant' => configConstant(i['name'] as String),
      'isAllowed' => isAllowed(i['featureKey'] as String, i['proUnlocked'] as bool),
      'isProFeature' => isProFeature(i['featureKey'] as String),
      _ => unknownFn(c),
    });
  });
}
