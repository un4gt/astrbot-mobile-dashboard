/// Regression: the system config screen must lay out every reported field
/// cleanly under the REAL app theme (a bare MaterialApp theme is not enough --
/// the bug lived in AppTheme's button minimumSize).
///
/// Bug: `minimumSize: Size.fromHeight(44)` in AppTheme has an INFINITE width.
/// Any FilledButton/OutlinedButton in an unbounded or Row context (the
/// `_special` selector trigger, AlertDialog actions) then produced invalid
/// `BoxConstraints forces an infinite width` constraints: the trigger button
/// swallowed the whole row so the value preview stacked one character per
/// line (插件配置 -> 插件), and the degraded frame broke the options dropdowns
/// across the platform/ext/system tabs.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/i18n/app_localizations.dart';
import 'package:astrbot_mobile/core/theme/app_theme.dart';
import 'package:astrbot_mobile/features/config/data/config_service.dart';
import 'package:astrbot_mobile/features/config/domain/config_bundle.dart';
import 'package:astrbot_mobile/features/config/ui/system_config_screen.dart';
import 'package:astrbot_mobile/features/plugin/data/plugin_service.dart';

Widget _host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh', 'CN'),
      home: child,
    );

Map<String, dynamic> _meta() => {
      // 平台配置 -> 速率限制 -> 速率限制策略 (options dropdown)
      'platform_group': {
        'name': '平台配置',
        'metadata': {
          'rate_limit': {
            'description': '速率限制',
            'type': 'object',
            'items': {
              'platform_settings.rate_limit.strategy': {
                'description': '速率限制策略',
                'type': 'string',
                'options': ['stall', 'discard'],
              },
            },
          },
        },
      },
      // 插件配置 -> 插件 -> 可用插件 (special selector trigger)
      'plugin_group': {
        'name': '插件配置',
        'metadata': {
          'plugin': {
            'description': '插件',
            'type': 'object',
            'items': {
              'plugin_set': {
                'description': '可用插件',
                'type': 'bool',
                'hint': '默认启用全部未被禁用的插件。若插件在插件页面被禁用，则此处的选择不会生效。',
                '_special': 'select_plugin_set',
              },
            },
          },
        },
      },
      // 扩展功能 -> 分段回复 -> 间隔方法 (options dropdown)
      'ext_group': {
        'name': '扩展功能',
        'metadata': {
          'segmented_reply': {
            'description': '分段回复',
            'type': 'object',
            'items': {
              'platform_settings.segmented_reply.interval_method': {
                'description': '间隔方法',
                'type': 'string',
                'options': ['random', 'log'],
              },
            },
          },
        },
      },
      // 系统配置 -> 文本转图像策略 / 控制台日志级别 (options dropdowns)
      'system_group': {
        'name': '系统配置',
        'metadata': {
          'system': {
            'description': '系统配置',
            'type': 'object',
            'items': {
              't2i_strategy': {
                'description': '文本转图像策略',
                'type': 'string',
                'options': ['remote', 'local'],
              },
              'log_level': {
                'description': '控制台日志级别',
                'type': 'string',
                'options': ['DEBUG', 'INFO', 'WARNING', 'ERROR', 'CRITICAL'],
              },
            },
          },
        },
      },
    };

Map<String, dynamic> _config() => {
      'platform_settings': {
        'rate_limit': {'strategy': 'stall'},
        'segmented_reply': {'interval_method': 'random'},
      },
      'plugin_set': ['*'],
      't2i_strategy': 'remote',
      'log_level': 'INFO',
    };

Future<void> _openDropdownsAndCheck(WidgetTester tester, double width) async {
  final dd = find.byType(DropdownButtonFormField<dynamic>);
  for (var i = 0; i < dd.evaluate().length; i++) {
    await tester.ensureVisible(dd.at(i));
    await tester.pumpAndSettle();
    // Snapshot before opening: popup items are the Texts added on top.
    final before = find.byType(Text).evaluate().toSet();
    await tester.tap(dd.at(i));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull,
        reason: 'dropdown popup caused a render overflow');
    // Every popup item text stays inside the screen horizontally.
    for (final el in find.byType(Text).evaluate()) {
      if (before.contains(el)) continue; // e.g. scrollable tab labels
      final box = el.findRenderObject()! as RenderBox;
      final left = box.localToGlobal(Offset.zero).dx;
      expect(left, greaterThanOrEqualTo(-0.5),
          reason: 'popup text starts off-screen to the left');
      expect(left + box.size.width, lessThanOrEqualTo(width + 0.5),
          reason: 'popup text overflows the right screen edge');
    }
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

void main() {
  testWidgets(
      'system config fields lay out cleanly under the app theme at 1.5x',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;

    await tester.pumpWidget(_host(ProviderScope(
      overrides: [
        systemConfigProvider.overrideWith((ref) async => ConfigBundle(
              config: _config(),
              metadata: _meta(),
            )),
        installedPluginsProvider.overrideWith(
          (ref) async => InstalledPluginsResult(plugins: []),
        ),
      ],
      child: const SystemConfigScreen(),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull,
        reason: 'screen failed to build (invalid constraints)');

    Future<void> expandTiles() async {
      for (final tile in find.byType(ExpansionTile).evaluate()) {
        await tester.tap(find.byWidget(tile.widget));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull,
          reason: 'section tiles failed to lay out');
    }

    // Tab 1: 平台配置 -> 速率限制 -> 速率限制策略.
    await expandTiles();
    await _openDropdownsAndCheck(tester, 360);

    // Tab 2: 插件配置 -> 插件 (special selector trigger row).
    await tester.tap(find.text('插件配置').last);
    await tester.pumpAndSettle();
    await expandTiles();

    // The trigger button (编辑集合), not the bottom save-bar button.
    final triggerLabel = find.text('编辑集合');
    expect(triggerLabel, findsOneWidget);
    final button =
        find.ancestor(of: triggerLabel, matching: find.byType(FilledButton));
    expect(button, findsOneWidget);
    final buttonRect = tester.getRect(button);
    expect(buttonRect.right, lessThanOrEqualTo(360),
        reason: 'trigger button clipped off the right edge');
    // The preview next to the button must keep real width -- not squeezed to
    // one character per line ("竖向文字").
    final preview = find.text('全部插件');
    expect(preview, findsOneWidget);
    final previewRect = tester.getRect(preview);
    expect(previewRect.width, greaterThanOrEqualTo(60),
        reason: 'value preview collapsed (vertical text)');
    expect(previewRect.right, lessThanOrEqualTo(buttonRect.left),
        reason: 'preview overlaps the trigger button');
    expect(tester.takeException(), isNull);

    // Tab 3: 扩展功能 -> 分段回复 -> 间隔方法.
    await tester.tap(find.text('扩展功能').last);
    await tester.pumpAndSettle();
    await expandTiles();
    await _openDropdownsAndCheck(tester, 360);

    // Tab 4: 系统配置 -> 文本转图像策略 / 控制台日志级别.
    await tester.tap(find.text('系统配置').last);
    await tester.pumpAndSettle();
    await expandTiles();
    await _openDropdownsAndCheck(tester, 360);
  });
}
