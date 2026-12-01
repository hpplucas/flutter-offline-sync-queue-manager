/// The decision to apply after a single queue item attempt.
class QueueSendResult {
  /// Creates a send result with the given [remove] and [stop] flags.
  const QueueSendResult({required this.remove, required this.stop});

  /// The attempt succeeded; remove the item and continue.
  static const QueueSendResult success = QueueSendResult(
    remove: true,
    stop: false,
  );

  /// The attempt must be retried later; keep the item and stop the cycle.
  static const QueueSendResult retainAndStop = QueueSendResult(
    remove: false,
    stop: true,
  );

  /// The attempt failed permanently; remove the item and continue.
  static const QueueSendResult removeAndContinue = QueueSendResult(
    remove: true,
    stop: false,
  );

  /// Whether the item must be removed from the queue.
  final bool remove;

  /// Whether the processing cycle must stop.
  final bool stop;

  @override
  bool operator ==(Object other) {
    return other is QueueSendResult &&
        other.remove == remove &&
        other.stop == stop;
  }

  @override
  int get hashCode => Object.hash(remove, stop);

  @override
  String toString() => 'QueueSendResult(remove: $remove, stop: $stop)';
}
