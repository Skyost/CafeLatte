import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cafe_latte/app.dart';
import 'package:cafe_latte/features/notebook/data/agenda_store.dart';
import 'package:cafe_latte/features/notebook/data/session.dart';
import 'package:cafe_latte/features/notebook/domain/workspace.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../../test/support/silent_reminders.dart';
import 'demo_notebook.dart';
import 'scenes.dart';

/// Key of the boundary rendered into an image.
const Key _boundary = ValueKey('screenshot-boundary');

/// A device-only notebook in memory, filled with the demonstration notebook.
final class _DemoWorkspace extends Workspace {
  _DemoWorkspace({required bool dark}) : super(reminders: SilentReminderScheduler()) {
    store = AgendaStore(db: sqlite3.openInMemory());
    session = const Session.local();
    ready = true;
    DemoNotebook(day: DemoNotebook.moment).seed(store, session!.scope);
    store.setTheme(dark ? 'dark' : 'light');
  }

  @override
  Future<void> initialize() async {}
}

/// Loads every font declared by the application and its packages, so that text and icons are drawn as on a device.
Future<void> loadApplicationFonts() async {
  final List<dynamic> families = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final Map<String, dynamic> family in families.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final Map<String, dynamic> font in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// Sizes the test window as [size] logical pixels at [pixelRatio], with system bars of [padding].
void configureView(WidgetTester tester, {required Size size, required double pixelRatio, EdgeInsets padding = EdgeInsets.zero}) {
  tester.view
    ..devicePixelRatio = pixelRatio
    ..physicalSize = size * pixelRatio
    ..padding = FakeViewPadding(top: padding.top * pixelRatio, bottom: padding.bottom * pixelRatio)
    ..viewPadding = FakeViewPadding(top: padding.top * pixelRatio, bottom: padding.bottom * pixelRatio);
}

/// An image rendered by the test window, with its pixels.
final class Capture {
  const Capture._(this.image, this.rgba);

  /// Image, independent of the widget tree it was rendered from.
  final ui.Image image;

  /// Straight RGBA pixels of [image].
  final Uint8List rgba;
}

/// Renders the widget tree pumped with [boundary] at the window's pixel ratio.
///
/// The pixels are read at once, while the rendered layers still exist: reading them after the next frame never
/// completes in a widget test.
Future<Capture> renderBoundary(WidgetTester tester) async {
  final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(_boundary));
  return (await tester.runAsync(() async {
    final ui.Image rendered = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
    final Uint8List rgba = (await rendered.toByteData())!.buffer.asUint8List();
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(rgba, rendered.width, rendered.height, ui.PixelFormat.rgba8888, completer.complete);
    final ui.Image image = await completer.future;
    rendered.dispose();
    return Capture._(image, rgba);
  }))!;
}

/// Wraps [child] in the boundary read by [renderBoundary].
Widget boundary(Widget child) => RepaintBoundary(key: _boundary, child: child);

/// Runs [body] as if it were [DemoNotebook.moment], with time still flowing as the test pumps frames.
///
/// The application reads the time from `package:clock`, which widget tests already simulate.
Future<T> _atDemoMoment<T>(Future<T> Function() body) {
  final Clock testClock = clock;
  final Duration offset = DemoNotebook.moment.difference(testClock.now());
  return withClock(Clock(() => testClock.now().add(offset)), body);
}

/// Opens the application on the demonstration notebook at [DemoNotebook.moment], shows [view] and renders it.
Future<Capture> captureView(WidgetTester tester, AppView view) => _atDemoMoment(() => _captureView(tester, view));

Future<Capture> _captureView(WidgetTester tester, AppView view) async {
  final CaptureDevice device = view.device;
  configureView(tester, size: device.size, pixelRatio: device.pixelRatio, padding: device.padding);
  debugDefaultTargetPlatformOverride = device.platform;
  final workspace = _DemoWorkspace(dark: view.dark);
  try {
    await tester.pumpWidget(
      boundary(
        ProviderScope(
          overrides: [workspaceProvider.overrideWith((_) => workspace)],
          child: const LatteApp(),
        ),
      ),
    );
    await settle(tester);
    await view.open(tester);
    await settle(tester, frames: 20);
    return await renderBoundary(tester);
  } finally {
    // Disposes the application, and the timers of its pages, before the notebook is closed.
    await tester.pumpWidget(const SizedBox.shrink());
    workspace.store.db.close();
    debugDefaultTargetPlatformOverride = null;
  }
}

/// Writes [capture] to [path] as a PNG file, without its alpha channel unless [alpha] is set.
///
/// Google Play refuses transparent screenshots and feature graphics, so they are flattened to 24-bit colors. The file
/// is written synchronously, as asynchronous input and output never complete in the simulated time of widget tests.
void writePng(Capture capture, String path, {bool alpha = false}) {
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(encodePng(capture.rgba, capture.image.width, capture.image.height, alpha: alpha));
}

/// Encodes straight RGBA pixels into a PNG file, in RGBA or RGB.
Uint8List encodePng(Uint8List rgba, int width, int height, {required bool alpha}) {
  final int channels = alpha ? 4 : 3;
  final int stride = width * channels + 1;
  final raw = Uint8List(stride * height);
  for (int y = 0; y < height; y++) {
    // Each line starts with filter type 0: no filter.
    int target = y * stride + 1;
    for (int x = 0; x < width; x++) {
      final int source = (y * width + x) * 4;
      raw[target++] = rgba[source];
      raw[target++] = rgba[source + 1];
      raw[target++] = rgba[source + 2];
      if (alpha) {
        raw[target++] = rgba[source + 3];
      }
    }
  }
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, alpha ? 6 : 2);
  final output = BytesBuilder(copy: false)
    ..add(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])
    ..add(_chunk('IHDR', header.buffer.asUint8List()))
    ..add(_chunk('IDAT', Uint8List.fromList(ZLibCodec(level: 6).encode(raw))))
    ..add(_chunk('IEND', Uint8List(0)));
  return output.takeBytes();
}

/// A PNG chunk: its length, type, data and checksum.
Uint8List _chunk(String type, Uint8List data) {
  final Uint8List typed = Uint8List.fromList([...ascii.encode(type), ...data]);
  final ByteData chunk = ByteData(typed.length + 8)..setUint32(0, data.length);
  chunk.buffer.asUint8List().setRange(4, 4 + typed.length, typed);
  chunk.setUint32(4 + typed.length, _crc32(typed));
  return chunk.buffer.asUint8List();
}

/// CRC-32 lookup table of the PNG specification.
final List<int> _crcTable = List<int>.generate(256, (n) {
  int c = n;
  for (int k = 0; k < 8; k++) {
    c = c & 1 == 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  }
  return c;
});

/// CRC-32 checksum of [bytes].
int _crc32(Uint8List bytes) {
  int crc = 0xffffffff;
  for (final int byte in bytes) {
    crc = _crcTable[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  }
  return crc ^ 0xffffffff;
}
