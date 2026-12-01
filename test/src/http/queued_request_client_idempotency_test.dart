import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/http/queued_request_client.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

import '../helpers/fakes.dart';

QueuedRequestClient buildClient({
  required InMemoryQueueStorage storage,
  required FakeQueueHttpTransport transport,
}) {
  return QueuedRequestClient(
    storage: storage,
    transport: transport,
    connectivity: FakeConnectivityMonitor(
      connectionType: ConnectionType.mobile,
    ),
    clock: FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(1)),
    idGenerator: SequentialQueueIdGenerator(),
  );
}

void main() {
  group('QueuedRequestClient idempotency key', () {
    test('reuses the caller-provided identifier as the key', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        requestId: 'mutation-1',
      );

      expect(result.isSent, isTrue);
      expect(transport.sentRequests.single.id, 'mutation-1');
      expect(
        transport.sentRequests.single.idempotencyHeaderId,
        'mutation-1',
      );
    });

    test('generates a key when no identifier is provided', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
      );

      expect(result.isSent, isTrue);
      expect(transport.sentRequests.single.id, 'id-1');
      expect(transport.sentRequests.single.idempotencyHeaderId, 'id-1');
    });
  });
}
