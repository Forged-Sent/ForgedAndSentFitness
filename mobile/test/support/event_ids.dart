/// The event id a test calls [name] ("e1"), up to 14 plain characters: a
/// lowercase version-4 UUID, as the phone makes its ids (rule R2), always the
/// same for the same name. Names of one length sort as their ids do.
String eid(String name) {
  final hex = <String>[
    for (final unit in name.codeUnits) unit.toRadixString(16).padLeft(2, '0'),
  ].join().padLeft(28, '0');
  return <String>[
    hex.substring(0, 8),
    hex.substring(8, 12),
    '4${hex.substring(12, 15)}',
    '8${hex.substring(15, 18)}',
    '00${hex.substring(18)}',
  ].join('-');
}
