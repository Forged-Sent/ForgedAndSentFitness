/// The event id a test calls [name] ("e1"), up to 16 plain characters: a
/// lowercase UUID, the only form an event id may have (rule R2), always the
/// same for the same name. Names of one length sort as their ids do.
String eid(String name) {
  final hex = <String>[
    for (final unit in name.codeUnits) unit.toRadixString(16).padLeft(2, '0'),
  ].join().padLeft(32, '0');
  return <String>[
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}
