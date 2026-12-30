import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'finish_or_discard_support.dart';

/// First file of the Discard pair: start a workout, log one set and leave
/// it in progress. The test runner then stops the app's process. Run it
/// with `--no-uninstall`; see `finish_or_discard_support.dart`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a workout started and left in progress, to be discarded the '
      'day after', (tester) async {
    await startAndLeaveInProgress(tester, name: 'Discard');
  });
}
