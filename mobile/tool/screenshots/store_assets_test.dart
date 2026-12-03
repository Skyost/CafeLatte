/// Generates the store artwork: Google Play phone and tablet screenshots, feature graphic and icon, and the App Store
/// iPhone and iPad screenshots.
///
/// Run from `mobile/` with `flutter test tool/screenshots/store_assets_test.dart`. See README.md in this folder.
library;

import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'artwork.dart';
import 'capture.dart';
import 'scenes.dart';

/// Folder of the generated images, relative to `mobile/`.
const String outputs = 'tool/screenshots/outputs';

/// Renders [artwork] at [size] logical pixels and writes it to [path].
Future<void> _writeArtwork(WidgetTester tester, Widget artwork, Size size, String path, {bool alpha = false}) async {
  configureView(tester, size: size, pixelRatio: artworkPixelRatio);
  await tester.pumpWidget(boundary(artwork));
  await tester.pump();
  writePng(await renderBoundary(tester), path, alpha: alpha);
  await tester.pumpWidget(const SizedBox.shrink());
}

/// Captures every view of [scene], keeping the raw images next to the artwork.
Future<List<ui.Image>> _captureScene(WidgetTester tester, StoreScene scene, String folder) async {
  final List<ui.Image> images = [];
  for (final (int index, AppView view) in scene.views.indexed) {
    final Capture capture = await captureView(tester, view);
    writePng(capture, '$outputs/raw/$folder/${scene.id}${index == 0 ? '' : '_${index + 1}'}.png');
    images.add(capture.image);
  }
  return images;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await loadApplicationFonts();
  });

  for (final (String folder, List<StoreScene> scenes, StackedLayout layout) in [
    ('phone', phoneScenes, StackedLayout.playPhone),
    ('iphone', iphoneScenes, StackedLayout.appStoreIphone),
    ('ipad', ipadScenes, StackedLayout.appStoreIpad),
  ]) {
    for (final StoreScene scene in scenes) {
      testWidgets('$folder ${scene.id}', (tester) async {
        final List<ui.Image> images = await _captureScene(tester, scene, folder);
        final artwork = StackedArtwork(layout: layout, scene: scene, images: images);
        await _writeArtwork(tester, artwork, layout.size, '$outputs/store/$folder/${scene.id}.png');
      });
    }
  }

  for (final StoreScene scene in tabletScenes) {
    testWidgets('tablet ${scene.id}', (tester) async {
      final List<ui.Image> images = await _captureScene(tester, scene, 'tablet');
      await _writeArtwork(tester, TabletArtwork(scene: scene, images: images), tabletArtworkSize, '$outputs/store/tablet/${scene.id}.png');
    });
  }

  testWidgets('feature graphic', (tester) async {
    const view = AppView(device: CaptureDevice.phone, open: openDay);
    final ui.Image image = (await captureView(tester, view)).image;
    final ui.Image logo = await renderBrandSvg(tester, 'logo-reversed.svg', width: 250, pixelRatio: artworkPixelRatio);
    await _writeArtwork(tester, FeatureGraphic(logo: logo, view: view, image: image), featureGraphicSize, '$outputs/store/feature_graphic.png');
  });

  testWidgets('icon', (tester) async {
    final ui.Image cup = await renderBrandSvg(tester, 'icon.svg', width: storeIconSize.width, pixelRatio: artworkPixelRatio);
    await _writeArtwork(tester, StoreIcon(cup: cup), storeIconSize, '$outputs/store/icon.png', alpha: true);
  });
}
