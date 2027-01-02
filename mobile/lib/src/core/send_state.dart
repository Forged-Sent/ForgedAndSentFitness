/// Where something of his stands in the outbox (FNS-005, "The outbox is in
/// Drift" and "The workout outbox is in Drift"; S4a slice 4). Nothing is
/// sent yet: the sync worker that moves a pending one along is slice 6's
/// and 7's.
enum SendState {
  /// Nothing to send: a plan the app made by itself, or a check or undo of
  /// his creed made on this phone, which is private.
  none,

  /// Waiting to be sent.
  pending,

  /// The server holds it.
  uploaded,

  /// The server refused it, with a reason.
  refused,

  /// Held back: what it depends on was refused or blocked.
  blocked;

  /// The state stored as [name], or null for none stored.
  static SendState? fromName(String? name) =>
      name == null ? null : SendState.values.byName(name);
}
