/// Generates unique identifiers for queued items and idempotency keys.
abstract class QueueIdGenerator {
  /// Returns a new unique identifier.
  String generate();
}
