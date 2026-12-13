import 'package:flutter/scheduler.dart';

import '../core/material.dart';

/// Whether a bottom sheet is open anywhere in the app. The app shell hides
/// the floating AI assistant button while one is, so the button does not
/// cover the sheet's fields.
class SheetTracker {
  final _open = <Route<dynamic>>{};

  /// True while at least one bottom sheet is open.
  final ValueNotifier<bool> isOpen = ValueNotifier(false);

  void _sync() {
    _open.removeWhere((r) => !r.isActive);
    final open = _open.isNotEmpty;
    if (isOpen.value == open) return;
    // Routes change in the middle of a frame; notify after it.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      isOpen.value = _open.any((r) => r.isActive);
    });
  }
}

/// The app-wide tracker.
final sheetTracker = SheetTracker();

/// Feeds [sheetTracker]. A Navigator takes one observer instance, so the
/// root navigator and each tab's navigator (sheets open on either) get
/// their own `SheetObserver()`, see `router.dart`.
class SheetObserver extends NavigatorObserver {
  SheetObserver([SheetTracker? tracker]) : _tracker = tracker ?? sheetTracker;
  final SheetTracker _tracker;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is ModalBottomSheetRoute) _tracker._open.add(route);
    _tracker._sync();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _tracker._open.remove(route);
    _tracker._sync();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _tracker._open.remove(route);
    _tracker._sync();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _tracker._open.remove(oldRoute);
    if (newRoute is ModalBottomSheetRoute) _tracker._open.add(newRoute);
    _tracker._sync();
  }
}
