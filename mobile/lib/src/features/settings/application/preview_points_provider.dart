import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';

/// The optional preview preference belongs to one local store. A slow or
/// unreadable preference cannot hold up Today or the reading.
final previewPointsProvider = StreamProvider.autoDispose
    .family<bool, LocalStore>((ref, store) {
      // A covered Today page can still hold a paused subscription.
      // Release its stream when the store changes, before it resumes.
      if (!identical(ref.watch(localStoreProvider), store)) {
        return const Stream<bool>.empty();
      }
      return store.settings.watchShowPreviewPoints();
    }, retry: (_, _) => null);
