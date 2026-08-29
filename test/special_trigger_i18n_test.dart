/// Regression: `_special` selector labels come from the i18n tables (zh):
/// localized button text, "(未选择)" placeholder, and the default-persona
/// display name -- no hardcoded English.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/i18n/app_localizations.dart';
import 'package:astrbot_mobile/features/config/ui/widgets/kb_selector_field.dart';
import 'package:astrbot_mobile/features/config/ui/widgets/persona_selector_field.dart';
import 'package:astrbot_mobile/features/kb/data/kb_service.dart';
import 'package:astrbot_mobile/features/persona/data/persona_service.dart';

void main() {
  testWidgets('persona and kb selectors show localized labels',
      (tester) async {
    tester.view.physicalSize = const Size(412, 800);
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
        body: ProviderScope(
          overrides: [
            personasProvider.overrideWith((ref) async => const <Persona>[]),
            kbListProvider.overrideWith((ref) async => [
                  KnowledgeBase({
                    'kb_id': 'k1',
                    'kb_name': 'docs',
                    'description': '',
                    'document_count': 2,
                    'chunk_count': 10,
                  }),
                ]),
          ],
          child: ListView(
            children: [
              PersonaSelectorField(
                special: 'select_persona',
                value: 'default',
                onChanged: (_) {},
              ),
              PersonaSelectorField(
                special: 'select_persona',
                value: null,
                onChanged: (_) {},
              ),
              KbSelectorField(
                value: const ['docs'],
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('选择人格'), findsWidgets);
    expect(find.text('默认人格'), findsOneWidget);
    expect(find.text('(未选择)'), findsOneWidget);
    expect(find.text('选择知识库'), findsOneWidget);
    expect(find.text('docs'), findsOneWidget);
    expect(find.text('(none selected)'), findsNothing);
    expect(find.text('Default persona'), findsNothing);
  });
}
