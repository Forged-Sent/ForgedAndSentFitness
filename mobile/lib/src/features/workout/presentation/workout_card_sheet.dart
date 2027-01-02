import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/local_store.dart';
import '../../../design/fs_button.dart';
import '../../../design/fs_colors.dart';
import '../../../design/fs_shell.dart';
import '../../../design/fs_tokens.dart';
import '../../../design/fs_typography.dart';
import '../application/workout_card.dart';
import '../data/workout_library.dart';
import 'workout_card_catalog_provider.dart';
import 'workout_card_image.dart';
import 'workout_view_model.dart';

bool _isTopCardRoute(BuildContext context) {
  if (!context.mounted ||
      !TickerMode.valuesOf(context).enabled ||
      ModalRoute.isCurrentOf(context) != true) {
    return false;
  }
  // A branch route can stay current inside Train while a root dialog covers
  // the entire shell.
  var shellIsCurrent = true;
  context.visitAncestorElements((element) {
    if (element.widget is! FsShell) return true;
    shellIsCurrent = ModalRoute.isCurrentOf(element) == true;
    return false;
  });
  return shellIsCurrent;
}

/// The button passes a lookup key only. Never capture a screenshot of the
/// summary, which may contain private names and information about swaps.
class WorkoutCardButton extends ConsumerWidget {
  const WorkoutCardButton({
    super.key,
    required this.workout,
    required this.ownerId,
  });
  final WorkoutKey workout;
  final String ownerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(localStoreProvider);
    if (store.ownerId != ownerId) return const SizedBox.shrink();
    return Semantics(
      container: true,
      child: FsButton.ghost(
        key: const ValueKey('fs-view-workout-card'),
        label: 'View workout card',
        onPressed: () {
          if (!_isTopCardRoute(context) ||
              !identical(store, ref.read(localStoreProvider)) ||
              (context.widget as WorkoutCardButton).workout != workout) {
            return;
          }
          showDialog<void>(
            context: context,
            useRootNavigator: true,
            useSafeArea: false,
            builder: (context) => Dialog.fullscreen(
              backgroundColor: FsColors.of(context).background,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(FsSpacing.page),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                'Workout card · On this device',
                                style: FsText.sectionTitle.copyWith(
                                  color: FsColors.of(context).text,
                                ),
                              ),
                            ),
                          ),
                          CloseButton(
                            onPressed: () {
                              if (_isTopCardRoute(context)) {
                                // Header Close dismisses the preview even
                                // when system Back would close its picker.
                                Navigator.of(context).pop();
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _CardBody(store: store, workout: workout),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CardBody extends ConsumerWidget {
  const _CardBody({required this.store, required this.workout});
  final LocalStore store;
  final WorkoutKey workout;

  bool _canRetry(AsyncValue<Object?> read) => read.hasError && !read.isLoading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const unavailable = Center(
      child: Text('This workout is no longer available.'),
    );
    if (!identical(ref.watch(localStoreProvider), store)) return unavailable;
    final history = sessionsOnDayProvider(workout.day);
    final marks = personalRecordsProvider(workout);
    final sessions = ref.watch(history);
    final records = ref.watch(marks);
    final plan = ref.watch(workoutLibraryProvider);
    final names = ref.watch(workoutCardCatalogProvider);
    final reads = [sessions, records, plan, names];
    if (reads.any(_canRetry)) {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Could not load the workout card.'),
              const SizedBox(height: 12),
              FsButton.ghost(
                label: 'Try again',
                onPressed: () {
                  if (!_isTopCardRoute(context) ||
                      !identical(store, ref.read(localStoreProvider))) {
                    return;
                  }
                  if (_canRetry(ref.read(history))) ref.invalidate(history);
                  if (_canRetry(ref.read(marks))) ref.invalidate(marks);
                  if (_canRetry(ref.read(workoutLibraryProvider))) {
                    ref.invalidate(workoutLibraryProvider);
                  }
                  if (_canRetry(ref.read(workoutCardCatalogProvider))) {
                    ref.invalidate(workoutCardCatalogProvider);
                  }
                },
              ),
            ],
          ),
        ),
      );
    }
    if (reads.any((read) => read.isLoading || !read.hasValue)) {
      return const WorkoutCardImage.loading();
    }
    final saved = sessions.requireValue.where(
      (s) =>
          s.id == workout.sessionId &&
          s.day == workout.day &&
          s.ownerId == store.ownerId,
    );
    if (saved.length != 1) return unavailable;
    final card = projectWorkoutCard(
      saved.single,
      ownerId: store.ownerId,
      library: plan.requireValue,
      catalog: names.requireValue,
      records: records.requireValue,
    );
    if (card == null) return unavailable;
    return WorkoutCardImage(card: card);
  }
}
