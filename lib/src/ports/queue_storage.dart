import '../models/queue_item.dart';

/// Persistence contract for the offline queue.
abstract class QueueStorage {
  /// Inserts or replaces the item keyed by [id]. Storing an existing key must
  /// replace the previous content without duplicating it.
  Future<void> upsert(String id, QueueItem item);

  /// Returns the queued items without attachments, ordered by ascending
  /// [QueueItem.timestamp] (FIFO).
  Future<List<QueueItem>> getAllRequests();

  /// Returns the complete item for [id], including attachments, or `null` when
  /// it does not exist.
  Future<QueueItem?> getById(String id);

  /// Updates an existing item, replacing its content entirely.
  Future<void> update(String id, QueueItem item);

  /// Removes the item keyed by [id], discarding its attachments as well.
  Future<void> remove(String id);

  /// Whether at least one item is pending.
  Future<bool> hasPendingRequests();

  /// Whether at least one pending item is not Wi-Fi-only.
  Future<bool> hasNoWifiOnlyPendingRequests();
}
