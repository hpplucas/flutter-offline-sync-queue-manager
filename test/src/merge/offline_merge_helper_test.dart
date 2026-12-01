import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/merge/offline_merge_helper.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/models/queue_linked_entity.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

class FakeLinkedEntity extends QueueLinkedEntity {
  const FakeLinkedEntity({required this.name, super.queueId});

  final String name;

  @override
  Map<String, dynamic> toJson() {
    return <String, dynamic>{'name': name, 'queueId': queueId};
  }

  @override
  FakeLinkedEntity withQueueId(String? queueId) {
    return FakeLinkedEntity(name: name, queueId: queueId);
  }
}

QueueItem pendingItem(String id) {
  return QueueItem(
    id: id,
    method: 'POST',
    endpoint: 'https://example.com/$id',
    timestamp: 1,
  );
}

void main() {
  test(
    'preserves pending local items when merging with a fresh list',
    () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      await storage.upsert('pending-1', pendingItem('pending-1'));

      const OfflineMergeHelper helper = OfflineMergeHelper();

      final List<FakeLinkedEntity> merged = await helper
          .merge<FakeLinkedEntity>(
            storage: storage,
            localItems: const <FakeLinkedEntity>[
              FakeLinkedEntity(name: 'offline', queueId: 'pending-1'),
              FakeLinkedEntity(name: 'already-synced', queueId: 'synced-1'),
              FakeLinkedEntity(name: 'not-linked'),
            ],
            freshItems: const <FakeLinkedEntity>[
              FakeLinkedEntity(name: 'server-a'),
              FakeLinkedEntity(name: 'server-b'),
            ],
          );

      expect(
        merged.map((FakeLinkedEntity entity) => entity.name).toList(),
        <String>['server-a', 'server-b', 'offline'],
      );
    },
  );

  test(
    'does not duplicate a pending item already present in the fresh list',
    () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      await storage.upsert('pending-1', pendingItem('pending-1'));

      const OfflineMergeHelper helper = OfflineMergeHelper();

      final List<FakeLinkedEntity> merged = await helper
          .merge<FakeLinkedEntity>(
            storage: storage,
            localItems: const <FakeLinkedEntity>[
              FakeLinkedEntity(name: 'offline', queueId: 'pending-1'),
            ],
            freshItems: const <FakeLinkedEntity>[
              FakeLinkedEntity(name: 'server-a', queueId: 'pending-1'),
            ],
          );

      expect(merged, hasLength(1));
      expect(merged.single.name, 'server-a');
    },
  );
}
