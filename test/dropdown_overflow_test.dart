// Repro: options dropdown popup must stay within the screen horizontally.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/i18n/app_localizations.dart';
import 'package:astrbot_mobile/features/config/ui/config_form.dart';

Widget _host(Widget body) => MaterialApp(
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh', 'CN'),
      home: Scaffold(body: body),
    );

void main() {
  testWidgets('options dropdown popup fits a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // Large text scale, as commonly enabled on real devices.
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;

    await tester.pumpWidget(_host(ConfigForm(
      sectionMeta: {
        'type': 'object',
        'items': {
          'websearch_provider': {
            'type': 'string',
            'description': '网页搜索提供商',
            'options': ['default', 'tavily', 'baidu_ai_search'],
            'labels': ['内置默认搜索', 'Tavily 搜索', '百度 AI 搜索(千帆 AppBuilder)'],
          },
        },
      },
      initial: {
        'provider_settings': {'websearch_provider': 'default'},
      },
      mode: ConfigFormMode.schemaItems,
    )));
    await tester.pumpAndSettle();

    // Open the dropdown.
    await tester.tap(find.byType(DropdownButtonFormField<dynamic>));
    await tester.pumpAndSettle();

    // No layout overflow exceptions while the popup is open.
    expect(tester.takeException(), isNull,
        reason: 'dropdown popup caused a render overflow');

    // Every rendered popup item text must be inside the 320px screen.
    for (final w in find.byType(Text).evaluate()) {
      final box = renderBox(tester, w);
      expect(box.localToGlobal(Offset.zero).dx, greaterThanOrEqualTo(-0.5));
      expect(
        box.localToGlobal(Offset.zero).dx + box.size.width,
        lessThanOrEqualTo(320.5),
      );
    }
  });
}

RenderBox renderBox(WidgetTester tester, Element e) =>
    e.findRenderObject()! as RenderBox;
