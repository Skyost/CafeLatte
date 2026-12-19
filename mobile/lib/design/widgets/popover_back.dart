import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Makes the Android back button close an open menu, list or calendar before leaving the page.
///
/// ForUI popovers live outside the navigator and only answer to the Escape key. This widget must sit above the
/// application, whose own observer would otherwise leave the page first.
class PopoverBack extends StatefulWidget {
  /// Watches the back button for the popovers of [child].
  const PopoverBack({super.key, required this.child});

  /// Application whose popovers are closed.
  final Widget child;

  /// Keeps back presses inside the application, even on its first page, so that an open menu can be closed there.
  static bool keepBack(NavigationNotification notification) {
    SystemNavigator.setFrameworkHandlesBack(true);
    return true;
  }

  @override
  State<PopoverBack> createState() => _PopoverBackState();
}

class _PopoverBackState extends State<PopoverBack> with WidgetsBindingObserver {
  /// Whether the finger on the screen landed while a popover was open.
  ///
  /// A back gesture starts with a touch outside the popover, which already closes it. The gesture has then done its
  /// work and must not leave the page as well. Android cancels that touch, whereas a simple tap ends normally.
  bool touchClosed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Every popover of the application, open or not.
  List<Element> get popovers {
    final List<Element> found = [];
    void collect(Element element) {
      if (element.widget is FPopover) {
        found.add(element);
      }
      element.visitChildElements(collect);
    }

    context.visitChildElements(collect);
    return found;
  }

  /// First widget of type [T] inside [element], which is how a popover exposes its state.
  T? inside<T extends Widget>(Element element) {
    T? found;
    void search(Element child) {
      if (child.widget case final T widget) {
        found ??= widget;
      }
      if (found == null) {
        child.visitChildElements(search);
      }
    }

    element.visitChildElements(search);
    return found;
  }

  @override
  Future<bool> didPopRoute() async {
    if (touchClosed) {
      touchClosed = false;
      return true;
    }
    const KeyEvent escape = KeyDownEvent(
      physicalKey: PhysicalKeyboardKey.escape,
      logicalKey: LogicalKeyboardKey.escape,
      timeStamp: Duration.zero,
    );
    // A popover opened from another one comes last, and closes first. Closed ones ignore the key.
    return popovers.reversed.any((popover) => inside<Focus>(popover)?.onKeyEvent?.call(FocusManager.instance.rootScope, escape) == KeyEventResult.handled);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => touchClosed = popovers.any((popover) => inside<OverlayPortal>(popover)?.controller.isShowing ?? false),
    onPointerUp: (_) => touchClosed = false,
    child: widget.child,
  );
}
