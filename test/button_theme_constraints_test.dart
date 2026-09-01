/// Regression: AppTheme button minimumSize must have a finite width.
///
/// `Size.fromHeight(44)` is Size(infinity, 44); used as a button minimumSize
/// it forces `BoxConstraints forces an infinite width` in any unbounded
/// context (AlertDialog actions / OverflowBar, Rows next to an Expanded),
/// and in release made the button swallow its row so the sibling preview
/// stacked one character per line.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrbot_mobile/core/theme/app_theme.dart';

void main() {
  testWidgets('themed button in a row keeps finite constraints', (tester) async {
    tester.view.physicalSize = const Size(360, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Padding(
          padding: EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(child: Text('全部插件')),
              SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: null,
                icon: Icon(Icons.tune, size: 16),
                label: Text('编辑集合'),
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: 'button forced infinite width constraints');

    final buttonRect = tester.getRect(find.byType(FilledButton));
    expect(buttonRect.right, lessThanOrEqualTo(360),
        reason: 'button expanded past the screen');

    final previewRect = tester.getRect(find.text('全部插件'));
    expect(previewRect.width, greaterThanOrEqualTo(60),
        reason: 'preview collapsed to vertical text');
    expect(previewRect.right, lessThanOrEqualTo(buttonRect.left),
        reason: 'preview overlaps the button');
  });
}
