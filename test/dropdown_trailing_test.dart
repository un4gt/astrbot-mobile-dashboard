// Repro: settings-style DropdownButton in ListTile.trailing must not
// overflow the screen horizontally when its popup opens.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('trailing DropdownButton popup fits narrow screen', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(
        tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          ListTile(
            title: const Text('主题'),
            trailing: DropdownButton<ThemeMode>(
              value: ThemeMode.system,
              items: const [
                DropdownMenuItem(
                    value: ThemeMode.system, child: Text('跟随系统设置')),
                DropdownMenuItem(value: ThemeMode.light, child: Text('浅色')),
                DropdownMenuItem(value: ThemeMode.dark, child: Text('深色')),
              ],
              onChanged: (_) {},
            ),
          ),
          ListTile(
            title: const Text('语言'),
            trailing: DropdownButton<String?>(
              value: 'zh-CN',
              items: const [
                DropdownMenuItem(value: null, child: Text('跟随系统设置')),
                DropdownMenuItem(value: 'zh-CN', child: Text('简体中文')),
                DropdownMenuItem(value: 'en-US', child: Text('English')),
              ],
              onChanged: (_) {},
            ),
          ),
        ]),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<ThemeMode>));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final w in find.byType(Text).evaluate()) {
      final box = w.findRenderObject()! as RenderBox;
      final dx = box.localToGlobal(Offset.zero).dx;
      expect(dx, greaterThanOrEqualTo(-0.5),
          reason: 'text starts off-screen left');
      expect(dx + box.size.width, lessThanOrEqualTo(320.5),
          reason: 'text runs past the right edge');
    }
  });
}
