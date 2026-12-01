import '../models/queue_item.dart';
import '../models/queue_linked_entity.dart';
import '../ports/queue_storage.dart';

/// Merges local entities that are still pending in the queue with a fresh list.
///
/// This keeps entities created while offline from disappearing when a freshly
/// fetched list replaces the local cache. The helper is domain-agnostic: it
/// only relies on the optional [QueueLinkedEntity.queueId] to know which local
/// entities are still waiting in the queue.
class OfflineMergeHelper {
  /// Creates a merge helper.
  const OfflineMergeHelper();

  /// Returns [freshItems] followed by the [localItems] whose
  /// [QueueLinkedEntity.queueId] is still pending in [storage].
  ///
  /// Pending entities already present in [freshItems] (same queue id) are not
  /// duplicated.
  Future<List<T>> merge<T extends QueueLinkedEntity>({
    required QueueStorage storage,
    required List<T> localItems,
    required List<T> freshItems,
  }) async {
    final List<QueueItem> pendingItems = await storage.getAllRequests();
    final Set<String> pendingIds = pendingItems
        .map((QueueItem item) => item.id)
        .toSet();

    final List<T> merged = List<T>.of(freshItems);
    final Set<String> mergedQueueIds = <String>{
      for (final T item in freshItems)
        if (item.queueId != null) item.queueId!,
    };

    for (final T local in localItems) {
      final String? queueId = local.queueId;
      if (queueId == null || !pendingIds.contains(queueId)) {
        continue;
      }
      if (!mergedQueueIds.add(queueId)) {
        continue;
      }
      merged.add(local);
    }

    return merged;
  }
}
