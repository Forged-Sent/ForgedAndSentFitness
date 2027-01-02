import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../devotional/data/devotional_library.dart' show assetBundleProvider;
import '../application/workout_card.dart';
import '../data/workout_library.dart';

final workoutCardCatalogProvider = FutureProvider<WorkoutCardCatalog>((
  ref,
) async {
  final bundle = ref.watch(assetBundleProvider);
  final source = await bundle.loadString(WorkoutLibrary.movementsAsset);
  return WorkoutCardCatalog.fromJson(source);
});
