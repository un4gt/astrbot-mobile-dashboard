/// Sweep of every dropdown / popup-menu surface in the app under the REAL
/// AppTheme at a large text scale, so the v1.3.5-class layout degradation
/// (infinite-width constraints leaking into unrelated popups on the same
/// screen) cannot silently return on a surface the per-field tests missed.
///
/// Covered surfaces:
///   1. AppTheme button minimumSize stays finite (root-cause unit guard).
///   2. Settings-style trailing DropdownButton (theme/language pattern).
///   3. Session rule editor's DropdownButtonFormFields (persona + provider).
///   4. ListTile-trailing PopupMenuButton (chat / conversation list / item
///      card pattern).
///   5. Config options dropdowns: see config_screen_layout_regression_test.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/i18n/app_localizations.dart';
import 'package:astrbot_mobile/core/theme/app_theme.dart';
import 'package:astrbot_mobile/features/session/ui/session_rule_editor_screen.dart';

void main() {
  // Root-cause guard: Size.fromHeight(44)-style minimumSize has an infinite
  // width; any finite check here fails the moment someone reintroduces it.
  test('AppTheme button minimumSize width is finite', () {
    for (final style in [
      AppTheme.light().filledButtonTheme.style,
      AppTheme.light().outlinedButtonTheme.style,
      AppTheme.dark().filledButtonTheme.style,
      AppTheme.dark().outlinedButtonTheme.style,
    ]) {
      final size = style?.minimumSize?.resolve({});
      expect(size, isNotNull);
      expect(size!.width.isFinite, isTrue,
          reason: 'minimumSize width must be finite (was Size.fromHeight?)');
      expect(size.height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('all dropdown/popup surfaces stay in bounds under AppTheme',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const screenW = 360.0;

    Widget host(Widget home) => MaterialApp(
          theme: AppTheme.light(),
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
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: home,
        );

    /// Open `finder`, assert no layout exception, and every text that the
    /// popup ADDED stays inside the screen horizontally.
    Future<void> openAndCheck(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      final before = find.byType(Text).evaluate().toSet();
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'popup caused a render overflow');
      for (final el in find.byType(Text).evaluate()) {
        if (before.contains(el)) continue; // e.g. scrollable tab labels
        final box = el.findRenderObject()! as RenderBox;
        final left = box.localToGlobal(Offset.zero).dx;
        expect(left, greaterThanOrEqualTo(-0.5),
            reason: 'popup text starts off-screen left');
        expect(left + box.size.width, lessThanOrEqualTo(screenW + 0.5),
            reason: 'popup text runs past the right edge');
      }
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // ---------------------------------------------------------------- (2)
    // Settings screen pattern: theme/language trailing dropdowns capped at
    // 160px with isExpanded (settings_screen.dart).
    await tester.pumpWidget(host(Scaffold(
      body: ListView(children: [
        ListTile(
          title: const Text('主题'),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: DropdownButton<ThemeMode>(
              value: ThemeMode.system,
              underline: const SizedBox(),
              isExpanded: true,
              menuMaxHeight: 400,
              items: const [
                DropdownMenuItem(
                    value: ThemeMode.system, child: Text('跟随系统设置')),
                DropdownMenuItem(value: ThemeMode.light, child: Text('浅色')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('深色')),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
        ListTile(
          title: const Text('语言'),
          trailing: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: DropdownButton<String?>(
              value: 'zh-CN',
              underline: const SizedBox(),
              isExpanded: true,
              menuMaxHeight: 400,
              items: const [
                DropdownMenuItem(value: null, child: Text('跟随系统设置')),
                DropdownMenuItem(value: 'zh-CN', child: Text('简体中文')),
                DropdownMenuItem(value: 'en-US', child: Text('English')),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
      ]),
    )));
    await tester.pumpAndSettle();
    await openAndCheck(find.byType(DropdownButton<ThemeMode>));
    await openAndCheck(find.byType(DropdownButton<String?>));

    // ---------------------------------------------------------------- (3)
    // Session rule editor: real screen, persona + provider dropdowns.
    await tester.pumpWidget(host(const ProviderScope(
      child: SessionRuleEditorScreen(payload: {
        'umo': 'aiocqhttp:GroupMessage:123456',
        'rules': <String, dynamic>{},
        'available_personas': [
          'default',
          '一个非常非常非常长的人格配置名称用于测试下拉菜单边界情况',
        ],
        'available_chat_providers': <Map<String, dynamic>>[
          {'id': 'provider-with-a-very-long-identifier-name'},
          {'id': 'openai'},
        ],
        'available_stt_providers': <Map<String, dynamic>>[
          {'id': 'stt-long-provider-identifier'},
        ],
        'available_tts_providers': <Map<String, dynamic>>[],
        'available_plugins': <Map<String, dynamic>>[],
        'available_kbs': <Map<String, dynamic>>[],
      }),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull,
        reason: 'session editor failed to build');
    final dropdowns = find.byType(DropdownButtonFormField<String?>);
    expect(dropdowns.evaluate(), isNotEmpty);
    for (var i = 0; i < dropdowns.evaluate().length; i++) {
      await openAndCheck(dropdowns.at(i));
    }

    // ---------------------------------------------------------------- (4)
    // PopupMenuButton pattern (chat screen / conversation list / item card).
    await tester.pumpWidget(host(Scaffold(
      body: ListView(children: [
        ListTile(
          title: const Text('某个会话条目'),
          trailing: PopupMenuButton<String>(
            onSelected: (_) {},
            itemBuilder: (_) => const [
              PopupMenuItem(
                  value: 'rename',
                  child: Text('一个相当长的菜单项文字用于测试弹出菜单宽度')),
              PopupMenuItem(value: 'delete', child: Text('删除')),
            ],
          ),
        ),
      ]),
    )));
    await tester.pumpAndSettle();
    await openAndCheck(find.byType(PopupMenuButton<String>));
  });
}
