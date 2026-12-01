import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/errors/queue_exceptions.dart';
import 'package:offline_sync_queue/src/http/queued_request_client.dart';
import 'package:offline_sync_queue/src/models/queue_attachment.dart';
import 'package:offline_sync_queue/src/models/queue_form_field.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

import '../helpers/fakes.dart';

QueuedRequestClient buildClient({
  required InMemoryQueueStorage storage,
  required FakeQueueHttpTransport transport,
  FakeConnectivityMonitor? connectivity,
  FakeQueueClock? clock,
}) {
  return QueuedRequestClient(
    storage: storage,
    transport: transport,
    connectivity: connectivity ??
        FakeConnectivityMonitor(connectionType: ConnectionType.mobile),
    clock: clock ?? FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(1)),
    idGenerator: SequentialQueueIdGenerator(),
  );
}

QueueItem pendingItem({String id = 'pending', int timestamp = 0}) {
  return QueueItem(
    id: id,
    method: 'POST',
    endpoint: 'https://example.com/pending',
    timestamp: timestamp,
  );
}

void main() {
  group('QueuedRequestClient immediate send', () {
    test('sends immediately with the idempotency key when the queue is empty',
        () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async =>
            const QueueHttpResponse(statusCode: 201),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        body: <String, dynamic>{'name': 'Widget'},
      );

      expect(result.isSent, isTrue);
      expect(result.response!.statusCode, 201);
      expect(transport.sentRequests, hasLength(1));
      expect(transport.sentRequests.single.method, 'POST');
      expect(transport.sentRequests.single.idempotencyHeaderId, 'id-1');
      expect(await storage.hasPendingRequests(), isFalse);
    });

    test('enqueues before trying when the queue already has pending items',
        () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      await storage.upsert('pending', pendingItem());
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'PUT',
        url: 'https://example.com/items/1',
        body: <String, dynamic>{'x': 1},
      );

      expect(result.isEnqueued, isTrue);
      expect(transport.sentRequests, isEmpty);
      final List<QueueItem> items = await storage.getAllRequests();
      expect(
        items.map((QueueItem item) => item.id).toList(),
        <String>['pending', 'id-1'],
      );
    });

    test('persists Wi-Fi-only mutations outside Wi-Fi and reports it', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
        connectivity: FakeConnectivityMonitor(
          connectionType: ConnectionType.mobile,
        ),
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/upload',
        body: <String, dynamic>{'x': 1},
        sendOnlyInWifi: true,
      );

      expect(result.isWifiUnavailable, isTrue);
      expect(transport.sentRequests, isEmpty);
      final QueueItem? stored = await storage.getById('id-1');
      expect(stored, isNotNull);
      expect(stored!.sendOnlyInWifi, isTrue);
    });
  });

  group('QueuedRequestClient persistence on transient failures', () {
    test('enqueues when the immediate send fails with a network error',
        () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async =>
            throw const NetworkErrorException('offline'),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        body: <String, dynamic>{'x': 1},
      );

      expect(result.isEnqueued, isTrue);
      expect(await storage.hasPendingRequests(), isTrue);
    });

    test('enqueues when the immediate send times out', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => throw TimeoutException('timeout'),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        body: <String, dynamic>{'x': 1},
      );

      expect(result.isEnqueued, isTrue);
      expect(await storage.hasPendingRequests(), isTrue);
    });

    test('enqueues when the immediate send returns a conflict', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 409),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        body: <String, dynamic>{'x': 1},
      );

      expect(result.isEnqueued, isTrue);
      expect(await storage.hasPendingRequests(), isTrue);
    });

    test('propagates permanent failures without enqueuing', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 400),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        body: <String, dynamic>{'x': 1},
      );

      expect(result.isFailed, isTrue);
      expect(result.response!.statusCode, 400);
      expect(transport.sentRequests, hasLength(1));
      expect(await storage.hasPendingRequests(), isFalse);
    });
  });

  group('QueuedRequestClient serialization', () {
    test('enqueues a mutation with query, body and attachments without loss',
        () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      await storage.upsert('pending', pendingItem());
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
        clock: FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(2)),
      );

      const QueueAttachment attachment = QueueAttachment(
        fileName: 'doc.pdf',
        fileType: 'application/pdf',
        base64Data: 'cGRm',
      );
      const List<QueueFormField> formData = <QueueFormField>[
        QueueFormField(name: 'title', value: 'Report'),
        QueueFormField(
          name: 'files',
          files: <QueueAttachment>[attachment],
        ),
      ];
      final Map<String, dynamic> body = <String, dynamic>{'note': 'hello'};

      final result = await client.submit(
        method: 'PATCH',
        url: 'https://example.com/items/1?existing=1',
        queryParameters: <String, dynamic>{
          'page': 2,
          'tags': <String>['a', 'b'],
          'skip': null,
        },
        body: body,
        formData: formData,
        sendOnlyInWifi: true,
        msgAlertError: 'Failed',
        msgAlertContent: 'Retry',
        requestId: 'mutation-1',
      );

      expect(result.isEnqueued, isTrue);
      expect(transport.sentRequests, isEmpty);

      final QueueItem? stored = await storage.getById('mutation-1');
      expect(stored, isNotNull);
      expect(stored!.method, 'PATCH');
      expect(
        Uri.parse(stored.endpoint).queryParametersAll,
        <String, List<String>>{
          'existing': <String>['1'],
          'page': <String>['2'],
          'tags': <String>['a', 'b'],
        },
      );
      expect(stored.body, equals(body));
      expect(stored.formData, hasLength(2));
      expect(stored.formData!.first.name, 'title');
      expect(stored.formData!.first.value, 'Report');
      expect(stored.formData!.last.name, 'files');
      expect(stored.formData!.last.files!.single, attachment);
      expect(stored.sendOnlyInWifi, isTrue);
      expect(stored.msgAlertError, 'Failed');
      expect(stored.msgAlertContent, 'Retry');
      expect(stored.idempotencyHeaderId, 'mutation-1');
    });
  });
}
