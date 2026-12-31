import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';

/// The optional preview preference belongs to one local store. A slow or
/// unreadable preference cannot hold up Today or the reading.
final previewPointsProvider = StreamProvider.autoDispose
    .family<bool, LocalStore>(
      (_, store) => store.settings.watchShowPreviewPoints(),
      retry: (_, _) => null,
    );
