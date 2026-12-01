import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/models/queue_attachment.dart';
import 'package:offline_sync_queue/src/models/queue_form_field.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

QueueItem buildItem({
  required String id,
  int timestamp = 0,
  String endpoint = 'https://example.com/items',
  Object? body,
  List<QueueFormField>? formData,
  bool sendOnlyInWifi = false,
}) {
  return QueueItem(
    id: id,
    method: 'POST',
    endpoint: endpoint,
    body: body,
    formData: formData,
    timestamp: timestamp,
    sendOnlyInWifi: sendOnlyInWifi,
  );
}

const QueueAttachment attachment = QueueAttachment(
  fileName: 'photo.png',
  fileType: 'image/png',
  base64Data: 'aW1n',
);

const QueueFormField attachmentField = QueueFormField(
  name: 'files',
  files: <QueueAttachment>[attachment],
);

void main() {
  group('InMemoryQueueStorage upsert', () {
    test('overwriting an existing identifier does not duplicate it', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      await storage.upsert(
        'item-1',
        buildItem(
          id: 'item-1',
          timestamp: 1,
          endpoint: 'https://example.com/items?version=1',
        ),
      );
      await storage.upsert(
        'item-1',
        buildItem(
          id: 'item-1',
          timestamp: 1,
          endpoint: 'https://example.com/items?version=2',
        ),
      );

      final List<QueueItem> items = await storage.getAllRequests();
      final QueueItem? full = await storage.getById('item-1');

      expect(items, hasLength(1));
      expect(items.single.endpoint, 'https://example.com/items?version=2');
      expect(full!.endpoint, 'https://example.com/items?version=2');
    });
  });

  group('InMemoryQueueStorage listing', () {
    test('orders items by ascending timestamp', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      await storage.upsert(
        'newest',
        buildItem(id: 'newest', timestamp: 3, endpoint: 'newest'),
      );
      await storage.upsert(
        'oldest',
        buildItem(id: 'oldest', timestamp: 1, endpoint: 'oldest'),
      );
      await storage.upsert(
        'middle',
        buildItem(id: 'middle', timestamp: 2, endpoint: 'middle'),
      );

      final List<QueueItem> items = await storage.getAllRequests();

      expect(items.map((QueueItem item) => item.endpoint).toList(), <String>[
        'oldest',
        'middle',
        'newest',
      ]);
    });

    test('lists items without attachments', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      await storage.upsert(
        'item-1',
        buildItem(
          id: 'item-1',
          timestamp: 1,
          formData: const <QueueFormField>[attachmentField],
        ),
      );

      final QueueItem listed = (await storage.getAllRequests()).single;

      expect(listed.formData, isNull);
    });
  });

  group('InMemoryQueueStorage retrieval', () {
    test('merges attachments when retrieving by identifier', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      await storage.upsert(
        'item-1',
        buildItem(
          id: 'item-1',
          timestamp: 1,
          formData: const <QueueFormField>[attachmentField],
        ),
      );

      final QueueItem? full = await storage.getById('item-1');

      expect(full, isNotNull);
      expect(full!.formData, hasLength(1));
      expect(full.formData!.single.name, 'files');
      expect(full.formData!.single.files!.single, attachment);
    });

    test('returns null for an unknown identifier', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      expect(await storage.getById('missing'), isNull);
    });
  });

  group('InMemoryQueueStorage removal', () {
    test('discards the light record and its attachments', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      await storage.upsert(
        'item-1',
        buildItem(
          id: 'item-1',
          timestamp: 1,
          formData: const <QueueFormField>[attachmentField],
        ),
      );

      await storage.remove('item-1');

      expect(await storage.getById('item-1'), isNull);
      expect(await storage.getAllRequests(), isEmpty);
      expect(await storage.hasPendingRequests(), isFalse);
    });
  });

  group('InMemoryQueueStorage update', () {
    test('does not recreate obsolete attachments', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      await storage.upsert(
        'item-1',
        buildItem(
          id: 'item-1',
          timestamp: 1,
          endpoint: 'old',
          formData: const <QueueFormField>[attachmentField],
        ),
      );
      await storage.update(
        'item-1',
        buildItem(id: 'item-1', timestamp: 1, endpoint: 'updated'),
      );

      final QueueItem? full = await storage.getById('item-1');

      expect(full, isNotNull);
      expect(full!.endpoint, 'updated');
      expect(full.formData, isNull);
    });
  });

  group('InMemoryQueueStorage pending queries', () {
    test('reports no pending items for an empty queue', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      expect(await storage.hasPendingRequests(), isFalse);
      expect(await storage.hasNoWifiOnlyPendingRequests(), isFalse);
    });

    test(
      'reports pending items but none non-Wi-Fi for a Wi-Fi-only queue',
      () async {
        final InMemoryQueueStorage storage = InMemoryQueueStorage();

        await storage.upsert(
          'wifi-only',
          buildItem(id: 'wifi-only', timestamp: 1, sendOnlyInWifi: true),
        );

        expect(await storage.hasPendingRequests(), isTrue);
        expect(await storage.hasNoWifiOnlyPendingRequests(), isFalse);
      },
    );

    test('reports a pending non-Wi-Fi item when present', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();

      await storage.upsert(
        'wifi-only',
        buildItem(id: 'wifi-only', timestamp: 1, sendOnlyInWifi: true),
      );
      await storage.upsert(
        'any-network',
        buildItem(id: 'any-network', timestamp: 2),
      );

      expect(await storage.hasNoWifiOnlyPendingRequests(), isTrue);
    });
  });
}
