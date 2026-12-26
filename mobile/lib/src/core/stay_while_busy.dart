import 'package:flutter/widgets.dart';

/// Holds a page's route while a change of his is on its way: if it fails,
/// his words and the line that says so must still be there.
///
/// It holds from the moment [busy] is set. A `PopScope` tells the route only
/// when the page is next drawn, so Back, or a tap on the page's own tab, in
/// the same moment as the tap on Save would still close the page.
///
/// The page's state calls [follow] in `didChangeDependencies` and [dispose]
/// in `dispose`.
class StayWhileBusy implements PopEntry<Object?> {
  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier<bool>(true);

  ModalRoute<Object?>? _route;

  bool get busy => !canPopNotifier.value;
  set busy(bool busy) => canPopNotifier.value = !busy;

  /// Holds the route [context] is in, and no other.
  void follow(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route == _route) return;
    _route?.unregisterPopEntry(this);
    _route = route?..registerPopEntry(this);
  }

  void dispose() {
    _route?.unregisterPopEntry(this);
    canPopNotifier.dispose();
  }

  @override
  void onPopInvoked(bool didPop) {}

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {}
}
