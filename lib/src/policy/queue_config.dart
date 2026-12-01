/// Configuration for the offline queue.
class QueueConfig {
  /// Creates a queue configuration.
  const QueueConfig({
    this.idempotencyHeaderName = 'X-Idempotency-Key',
    this.conflictStatusCode = 409,
    this.queueRevivalInterval = const Duration(seconds: 30),
    this.offlineWindowDuration = const Duration(minutes: 1),
    this.offlineTriggerAttempts = 5,
    this.offlineModeDuration = const Duration(minutes: 5),
  });

  /// The name of the header carrying the idempotency key.
  final String idempotencyHeaderName;

  /// The HTTP status code treated as a conflict.
  final int conflictStatusCode;

  /// The interval between periodic revival triggers.
  final Duration queueRevivalInterval;

  /// The window used to count offline failures.
  final Duration offlineWindowDuration;

  /// The number of offline failures within the window that triggers offline
  /// mode.
  final int offlineTriggerAttempts;

  /// How long the offline mode remains active after being triggered.
  final Duration offlineModeDuration;
}
