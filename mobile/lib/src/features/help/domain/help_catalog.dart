import 'help_topic.dart';

/// The help the search can find, in the order ties are shown.
///
/// It describes only what is built. A page that is not built has no entry,
/// so the search never offers it (decision `2026-12-05-help-search-button`,
/// A). The pull request that builds a page adds its entry and search words
/// here.
const List<HelpTopic> helpTopics = <HelpTopic>[
  HelpTopic(
    id: 'move-day',
    title: 'Move a training day',
    answer:
        'On Train, find Your week and tap Move on an available day. '
        'Choose another available day to trade their places. Days that cannot '
        'be moved explain why.',
    place: 'Your week on Train',
    destination: HelpDestination.train,
    section: HelpSection.yourWeek,
    keywords: <String>['move', 'training', 'day', 'trade', 'swap', 'week'],
  ),
  HelpTopic(
    id: 'warm-up-sets',
    title: 'Add or remove warm-up sets',
    answer:
        'Start or resume a workout on Train. On a lift, tap Add warm-up '
        'to add a row above the working sets. An empty warm-up row can be '
        'removed.',
    place: 'Train',
    destination: HelpDestination.train,
    keywords: <String>['warm', 'warmup', 'up', 'add', 'remove', 'sets'],
  ),
  HelpTopic(
    id: 'reorder-lifts',
    title: 'Reorder lifts and supersets',
    answer:
        'In an open workout, tap Reorder and drag a handle. A superset '
        'moves as one. Tap Done to return to your sets. The order is for '
        'this workout.',
    place: 'Train',
    destination: HelpDestination.train,
    keywords: <String>['reorder', 'order', 'lifts', 'exercise', 'supersets'],
  ),
  HelpTopic(
    id: 'alternate-lift',
    title: 'Choose an alternate lift',
    answer:
        'In an open workout, tap Alt on an eligible lift and choose an '
        'available alternate. Alt is offered before anything is entered on '
        'the lift. The change is for this session.',
    place: 'Train',
    destination: HelpDestination.train,
    keywords: <String>['alt', 'alternate', 'swap', 'choose', 'lift'],
  ),
  HelpTopic(
    id: 'today',
    title: 'Today',
    answer:
        'Today shows the date, your streak, a progress ring and the day’s '
        'boxes. Your streak counts consecutive days with the devotional done. '
        'Open the devotional box to read, and the workout box to go '
        'to Train. The workout box checks itself when you finish the workout '
        'planned for that day. An optional extra workout done on a rest day '
        'does not check it.',
    place: 'Today',
    destination: HelpDestination.today,
    keywords: <String>[
      'today',
      'mission',
      'streak',
      'progress',
      'ring',
      'boxes',
      'checklist',
      'day',
    ],
  ),
  HelpTopic(
    id: 'devotional',
    title: 'Today’s reading',
    answer:
        'Open the devotional box on Today for the day’s reading. Read it in '
        'the BSB, or choose the ESV when it is available. Writing under it '
        'is optional. '
        'Scroll to the bottom to say Amen, which checks the devotional box.',
    place: 'Today’s reading',
    destination: HelpDestination.devotional,
    keywords: <String>[
      'devotional',
      'devotion',
      'reading',
      'scripture',
      'bible',
      'verse',
      'prayer',
      'pray',
      'amen',
      'bsb',
      'esv',
      'reflect',
    ],
  ),
  HelpTopic(
    id: 'journal',
    title: 'My journal',
    answer:
        'Your journal is private. Find it on the Walk tab, in Settings, '
        'or by writing under a reading.',
    place: 'My journal',
    destination: HelpDestination.journal,
    keywords: <String>[
      'journal',
      'entries',
      'entry',
      'notes',
      'private',
      'diary',
      'walk',
    ],
  ),
  HelpTopic(
    id: 'new-entry',
    title: 'Write a journal entry',
    answer:
        'Tap New entry in My journal, or the journal button in Today’s header, '
        'to write. You can also write about a finished workout from its '
        'summary.',
    place: 'A new journal entry',
    destination: HelpDestination.newJournalEntry,
    keywords: <String>['journal', 'new', 'entry', 'write', 'pen', 'notes'],
  ),
  HelpTopic(
    id: 'rest-timer',
    title: 'Rest timer',
    answer:
        'On Train, tap an available workout for today. Tap “Pray, then train” '
        'and choose Amen to start, or continue a workout already in progress. '
        'Most exercises on the workout page have a rest timer. Tap Start when '
        'you begin resting. Logging a set does not start it. The first '
        'exercise of a superset has no rest timer. If you allow this app’s '
        'notifications on your phone, it can alert you when a running rest '
        'is over.',
    place: 'Train',
    destination: HelpDestination.train,
    keywords: <String>[
      'rest',
      'timer',
      'alert',
      'alerts',
      'notification',
      'notifications',
      'sets',
    ],
  ),
  HelpTopic(
    id: 'train',
    title: 'Train',
    answer:
        'Train shows today’s workout and your week. Open '
        'a day to see its workout and log your sets.',
    place: 'Train',
    destination: HelpDestination.train,
    keywords: <String>[
      'train',
      'workout',
      'exercise',
      'week',
      'plan',
      'lift',
      'lifting',
      'session',
      'move',
    ],
  ),
  HelpTopic(
    id: 'finish-workout',
    title: 'Finish or discard a workout',
    answer:
        'Tap Finish workout on the workout page when you are done. A workout '
        'from an earlier day that was never finished shows a Workout in '
        'progress card on Train with Finish now and Discard. Discard asks you '
        'first.',
    place: 'Train',
    destination: HelpDestination.train,
    keywords: <String>[
      'finish',
      'discard',
      'progress',
      'workout',
      'stop',
      'remove',
    ],
  ),
  HelpTopic(
    id: 'settings',
    title: 'Settings',
    answer:
        'Open Settings with the round profile button in Today’s header. It '
        'holds the Appearance choice, the switch for point values, a way to '
        'My journal, the scripture credits and Build status.',
    place: 'Settings',
    destination: HelpDestination.settings,
    keywords: <String>[
      'settings',
      'profile',
      'preferences',
      'credits',
      'build',
      'status',
      'switch',
    ],
  ),
  HelpTopic(
    id: 'appearance',
    title: 'Appearance',
    answer:
        'Under Appearance in Settings, choose Dark, Light or Follow the '
        'phone. Follow the phone uses your phone’s light or dark setting.',
    place: 'Settings',
    destination: HelpDestination.settings,
    section: HelpSection.appearance,
    keywords: <String>[
      'appearance',
      'theme',
      'dark',
      'light',
      'mode',
      'follow',
      'matching',
      'phone',
    ],
  ),
  HelpTopic(
    id: 'points',
    title: 'Points',
    answer:
        'Point values are a preview, not official, and the app does not '
        'score anything yet. Turn them on or off with Show point values in '
        'Settings.',
    place: 'Settings',
    destination: HelpDestination.settings,
    section: HelpSection.previewPoints,
    keywords: <String>['points', 'point', 'score', 'scoring', 'preview'],
  ),
];
