import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';

/// Hide private workout content immediately when the store changes, then
/// remove this exact route even if another dialog is covering it.
class StoreBoundWorkoutRoute extends ConsumerWidget {
  const StoreBoundWorkoutRoute({
    super.key,
    required this.store,
    required this.child,
  });

  final LocalStore store;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (identical(ref.watch(localStoreProvider), store)) return child;
    final route = ModalRoute.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted &&
          !identical(ref.read(localStoreProvider), store) &&
          route != null &&
          route.isActive) {
        route.navigator?.removeRoute(route);
      }
    });
    return const SizedBox.shrink();
  }
}
