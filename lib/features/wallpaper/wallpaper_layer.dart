/// Full-bleed wallpaper layer for the home shell.
///
/// Renders the user's chosen image (static) or GIF (animated, paused while
/// the app is backgrounded to save battery) with an optional blur scrim.
/// Isolated in a RepaintBoundary so the animated layer never invalidates
/// the content tree above it.
library;

import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gif_view/gif_view.dart';

import 'wallpaper_controller.dart';

class WallpaperLayer extends ConsumerStatefulWidget {
  const WallpaperLayer({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<WallpaperLayer> createState() => _WallpaperLayerState();
}

class _WallpaperLayerState extends ConsumerState<WallpaperLayer>
    with WidgetsBindingObserver {
  final GifController _gifCtrl = GifController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gifCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // GIF decoding keeps burning battery in the background otherwise.
    if (state == AppLifecycleState.resumed) {
      _gifCtrl.play();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _gifCtrl.pause();
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallpaper = ref.watch(wallpaperProvider);

    if (!wallpaper.hasWallpaper || wallpaper.path == null) {
      return widget.child;
    }
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: _buildWallpaper(context, wallpaper),
          ),
        ),
        // ONE fixed scrim between the wallpaper and the content. Nested
        // screens (each tab AND every route pushed inside a branch) own a
        // Scaffold; making them all transparent via the theme override
        // means stacking pages never stack scrims -- the wallpaper keeps a
        // constant intensity no matter how deep the navigation goes.
        Positioned.fill(
          child: ColoredBox(
            color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.80),
          ),
        ),
        Positioned.fill(
          child: Theme(
            data: _scrimTheme(context),
            child: widget.child,
          ),
        ),
      ],
    );
  }

  /// Transparent scaffold background for everything inside the layer.
  /// Memoized: rebuilding this layer on every navigation must not mint a new
  /// ThemeData (a fresh instance would rebuild the entire content subtree).
  ThemeData? _cachedScrimTheme;
  ThemeData? _cachedBaseTheme;

  ThemeData _scrimTheme(BuildContext context) {
    final base = Theme.of(context);
    if (_cachedScrimTheme == null || !identical(base, _cachedBaseTheme)) {
      _cachedBaseTheme = base;
      _cachedScrimTheme = base.copyWith(
        scaffoldBackgroundColor: Colors.transparent,
      );
    }
    return _cachedScrimTheme!;
  }

  Widget _buildWallpaper(BuildContext context, WallpaperState w) {
    final Widget image;
    if (w.isGif) {
      image = GifView(
        image: FileImage(File(w.path!)),
        controller: _gifCtrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    } else {
      final mq = MediaQuery.of(context);
      image = Image.file(
        File(w.path!),
        fit: BoxFit.cover,
        // Downsample to screen resolution-ish; keeps 4K picks from
        // exploding memory.
        cacheWidth:
            (mq.size.width * mq.devicePixelRatio).round(),
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }

    if (w.blur > 0) {
      return ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: w.blur, sigmaY: w.blur),
        child: image,
      );
    }
    return image;
  }
}
