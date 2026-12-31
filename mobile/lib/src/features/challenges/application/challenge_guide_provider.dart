import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../devotional/data/devotional_library.dart' show assetBundleProvider;
import '../data/challenge_guide_loader.dart';
import '../domain/challenge_guide.dart';

/// Invalidate to retry a failed local asset read.
final challengeGuideProvider = FutureProvider<ChallengeGuide>(
  (ref) => const ChallengeGuideLoader().load(ref.watch(assetBundleProvider)),
  retry: (retryCount, error) => null,
);
