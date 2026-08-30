// Regression: the session rule editor's section-card headers must keep the
// title on a single line and keep the save button on screen, even at large
// system text scales (they used to collapse into one character per line with
// the save button pushed off-screen).
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/i18n/app_localizations.dart';
import 'package:astrbot_mobile/features/session/ui/session_rule_editor_screen.dart';

void main() {
  // All scales run inside ONE testWidgets: a second i18n-pumping test in the
  // same file renders a blank tree forever (the asset-load future never
  // resolves outside the first test's zone), so we re-pump per scale within a
  // single zone instead.
  testWidgets('section headers stay single-line across text scales',
      (tester) async {
    // 360dp matches the narrow phones where the bug shipped; at wider
    // viewports the old Row+Expanded header degraded less severely.
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    for (final scale in const [1.0, 1.3, 2.0]) {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh', 'CN'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: ProviderScope(
          key: ValueKey('scope-$scale'),
          child: const SessionRuleEditorScreen(payload: {
            'umo': 'aiocqhttp:GroupMessage:123456',
            'rules': <String, dynamic>{},
            'available_personas': ['default', 'persona-a'],
            'available_chat_providers': <Map<String, dynamic>>[],
            'available_stt_providers': <Map<String, dynamic>>[],
            'available_tts_providers': <Map<String, dynamic>>[],
            'available_plugins': <Map<String, dynamic>>[],
            'available_kbs': <Map<String, dynamic>>[],
          }),
        ),
      ));
      await tester.pumpAndSettle(const Duration(milliseconds: 50));

      for (final title in const ['Service', '服务商覆盖']) {
        final rect = tester.getRect(find.text(title));
        // Single line: wider than tall, and its height fits one line of
        // titleMedium (one line is ~20dp at scale 1; the bug stacked
        // characters into 5+ narrow lines).
        expect(rect.height < rect.width, isTrue,
            reason: '"$title" collapsed vertically at textScale $scale '
                '(rect: $rect)');
        expect(rect.height, lessThan(32 * scale),
            reason: '"$title" wrapped onto multiple narrow lines at '
                'textScale $scale (rect: $rect)');
      }

      final save = tester.getRect(find.text('保存').first);
      expect(save.right <= screen.width, isTrue,
          reason: 'save button overflows the screen at textScale $scale');
    }
  });
}
