/// One-shot listener that shows the update dialog after the first frame when
/// the startup auto-check found a newer release.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../data/update_service.dart';
import 'update_flow.dart';

class StartupUpdateGate extends ConsumerStatefulWidget {
  const StartupUpdateGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<StartupUpdateGate> createState() => _StartupUpdateGateState();
}

class _StartupUpdateGateState extends ConsumerState<StartupUpdateGate> {
  @override
  void initState() {
    super.initState();
    // Wait for the first frame so the dialog has a context and the app is
    // visually up before we interrupt the user.
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    try {
      final info = await ref.read(updateServiceProvider).startupAutoCheck();
      // This gate sits in MaterialApp.builder, ABOVE the Router's Navigator,
      // so showDialog would throw "context does not include a Navigator" with
      // our own context. Show dialogs on the root navigator instead.
      final navContext = rootNavigatorKey.currentContext;
      if (info == null || navContext == null || !navContext.mounted) return;
      final install = await showUpdateDialog(navContext, info);
      if (!install || !navContext.mounted) return;
      final asset = await ref.read(updateServiceProvider).matchingAsset(info);
      if (asset == null) {
        // No usable APK asset -- fall back to opening the release page.
        if (navContext.mounted) {
          ScaffoldMessenger.of(navContext).showSnackBar(
            SnackBar(content: Text(navContext.trM('update.noApkAsset'))),
          );
        }
        return;
      }
      if (!navContext.mounted) return;
      await runInstallFlow(navContext, asset);
    } catch (e) {
      // The startup check must never break app usage; log for debug builds.
      debugPrint('startup update check failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
