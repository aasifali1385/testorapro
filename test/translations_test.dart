import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:testora/app/core/translations/app_translations.dart';
import 'package:testora/app/modules/onboarding/controllers/onboarding_controller.dart';

void main() {
  test('English and Hindi have the same keys', () {
    final en = AppTranslations.en.keys.toSet();
    final hi = AppTranslations.hi.keys.toSet();
    expect(en.difference(hi), isEmpty, reason: 'missing in Hindi');
    expect(hi.difference(en), isEmpty, reason: 'missing in English');
  });

  test('every key used in lib/ is translated', () {
    final used = <String>{};
    const key = r"'([a-z_]+(?:\.[a-z_]+)+)'";
    final single = RegExp(key + r'\.tr(?:Params)?\b');
    // 'one'.trPluralParams('other', n, {...}) uses both keys.
    final plural = RegExp(key + r'\.trPluralParams\(\s*' + key);
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final code = file.readAsStringSync();
      used.addAll(single.allMatches(code).map((m) => m.group(1)!));
      for (final m in plural.allMatches(code)) {
        used.addAll([m.group(1)!, m.group(2)!]);
      }
    }
    expect(used, containsAll(['home.today_line', 'home.today_line_one']));
    for (final page in OnboardingController.pages) {
      used.addAll([page.titleKey, page.bodyKey]);
    }
    expect(used, isNotEmpty);
    final missing = used.difference(AppTranslations.en.keys.toSet());
    expect(missing, isEmpty, reason: 'add these to app_translations.dart');
  });

  test('placeholders match between languages', () {
    final placeholder = RegExp(r'@\w+');
    for (final key in AppTranslations.en.keys) {
      Set<String> names(String text) =>
          placeholder.allMatches(text).map((m) => m.group(0)!).toSet();
      expect(
        names(AppTranslations.hi[key]!),
        names(AppTranslations.en[key]!),
        reason: key,
      );
    }
  });
}
