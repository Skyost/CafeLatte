import 'package:cafe_latte/features/editor/domain/event_content.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Holds a rich event while the system clipboard still carries this notebook's copy.
class EventClipboard extends ValueNotifier<EventContent?> {
  /// Starts with no pasteable event.
  EventClipboard() : super(null);

  /// Native code checks clipboard metadata without reading another app's contents.
  static const _channel = MethodChannel('fr.cafelatte/event-clipboard');

  /// Identity assigned by the platform to the last completed write.
  String? _marker;

  /// Invalidates writes still pending when the notebook or copied event changes.
  int _generation = 0;

  /// Rechecks changes made while the application was in the background.
  AppLifecycleListener? _lifecycle;

  /// Drops sensitive notebook data on a new copy, external replacement or logout.
  void clear() {
    _generation++;
    if (_marker != null) {
      _channel.setMethodCallHandler(null);
    }
    _marker = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    value = null;
  }

  /// Writes plain text for other apps and retains rich content only after a successful write.
  Future<void> copy(EventContent content) async {
    clear();
    if (content.notes.isEmpty) {
      return;
    }
    final int generation = _generation;
    final String? marker = await _channel.invokeMethod<String>('write', content.notes);
    if (generation != _generation || marker == null) {
      return;
    }
    _marker = marker;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') {
        await current();
      }
    });
    _lifecycle = AppLifecycleListener(onResume: current);
    await current();
    if (marker == _marker && generation == _generation) {
      value = content;
    }
  }

  /// Returns the current event only if its original clipboard entry is still present.
  Future<EventContent?> current() async {
    final String? marker = _marker;
    if (marker == null) {
      return null;
    }
    String? observed;
    try {
      observed = await _channel.invokeMethod<String>('marker', marker);
    } on PlatformException {
      // An inaccessible clipboard cannot verify this copy.
    }
    if (marker != _marker) {
      return null;
    }
    if (marker != observed) {
      clear();
    }
    return value;
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }
}
