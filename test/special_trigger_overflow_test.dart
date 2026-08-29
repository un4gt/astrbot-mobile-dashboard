/// Regression: the `_special` selector trigger row must keep its button
/// inside the viewport on a narrow screen with a large text scale.
///
/// Bug: the long hardcoded English button label ("Choose persona") overflowed
/// the Row at text scales >= ~1.8 on 412dp (earlier on 360dp phones); in
/// release builds the clipped button left an input-looking box with no way
/// to open the picker.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/i18n/app_localizations.dart';
import 'package:astrbot_mobile/features/config/ui/widgets/persona_selector_field.dart';
import 'package:astrbot_mobile/features/persona/data/persona_service.dart';

void main() {
  testWidgets('persona trigger stays in bounds on a narrow screen at 2.0x '
      'text scale', (tester) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh', 'CN'),
      home: Scaffold(
        body: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: ProviderScope(
            overrides: [
              personasProvider.overrideWith((ref) async => const <Persona>[]),
            ],
            child: ListView(
              children: [
                PersonaSelectorField(
                  special: 'select_persona',
                  value: 'default',
                  onChanged: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final button = find.byType(FilledButton);
    expect(button, findsOneWidget);
    final rect = tester.getRect(button);
    expect(rect.right, lessThanOrEqualTo(360),
        reason: 'button clipped off the right edge');
    // Localized label (zh), not the old hardcoded English.
    expect(find.text('选择人格'), findsWidgets);
  });
}
