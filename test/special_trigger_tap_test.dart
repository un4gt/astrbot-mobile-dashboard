/// Regression: tapping the preview area (not just the button) of a
/// `_special` selector row must open the picker sheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/i18n/app_localizations.dart';
import 'package:astrbot_mobile/features/config/ui/widgets/kb_selector_field.dart';
import 'package:astrbot_mobile/features/config/ui/widgets/special_picker_sheets.dart';

void main() {
  testWidgets('tapping the preview area of the row opens the picker',
      (tester) async {
    tester.view.physicalSize = const Size(412, 600);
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
          child: ListView(
            children: [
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

    final row = find.byType(SpecialFieldTrigger);
    expect(row, findsOneWidget);
    final rowRect = tester.getRect(row);
    // Tap the left half of the row (the preview chips area), not the button.
    await tester.tapAt(Offset(rowRect.left + 40, rowRect.center.dy));
    await tester.pumpAndSettle();

    // The multi-select sheet opened: its search box and confirm bar show.
    expect(find.byType(TextField), findsOneWidget,
        reason: 'picker sheet search box should be visible');
    expect(find.text('确认'), findsOneWidget);
  });
}
