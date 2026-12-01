import '../models/queue_item.dart';

/// Bridges the queue with the host application's authentication layer.
abstract class QueueAuthHook {
  /// Handles a `401` for [request].
  ///
  /// Returns a replacement idempotency key, or `null` to keep the current one.
  Future<String?> onUnauthorized(QueueItem request);

  /// Signals that the session is no longer valid and the host should log out.
  Future<void> onLogout();
}
