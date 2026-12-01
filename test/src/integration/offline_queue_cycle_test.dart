import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/offline_sync_queue.dart';

import '../helpers/fakes.dart';

void main() {
  test(
    'enqueues while offline and processes the full cycle after reconnecting',
    () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueClock clock = FakeQueueClock(DateTime.utc(2024, 1, 1, 12));
      final SequentialQueueIdGenerator idGenerator = SequentialQueueIdGenerator(
        prefix: 'mutation',
      );
      final FakeConnectivityMonitor connectivity = FakeConnectivityMonitor(
        internetStatus: InternetStatus.disconnected,
        connectionType: ConnectionType.none,
      );

      bool online = false;
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport((
        QueueItem request,
      ) async {
        if (!online) {
          throw const NetworkErrorException('offline');
        }
        return const QueueHttpResponse(statusCode: 200);
      });

      final QueuedRequestClient client = QueuedRequestClient(
        storage: storage,
        transport: transport,
        connectivity: connectivity,
        clock: clock,
        idGenerator: idGenerator,
      );

      final QueuedRequestResult first = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        queryParameters: <String, dynamic>{'page': 1},
        body: <String, dynamic>{'name': 'first'},
      );

      clock.current = DateTime.utc(2024, 1, 1, 12, 1);
      final QueuedRequestResult second = await client.submit(
        method: 'PATCH',
        url: 'https://example.com/items/2',
        body: <String, dynamic>{'name': 'second'},
      );

      expect(first.isEnqueued, isTrue);
      expect(second.isEnqueued, isTrue);
      expect(await storage.hasPendingRequests(), isTrue);

      final OfflineQueueManager manager = OfflineQueueManager(
        storage: storage,
        transport: transport,
        connectivity: connectivity,
      );

      online = true;
      connectivity.internetStatus = InternetStatus.connected;
      connectivity.connectionType = ConnectionType.wifi;

      await manager.processQueue();

      expect(
        transport.sentRequests.map((QueueItem request) => request.id).toList(),
        <String>['mutation-1', 'mutation-1', 'mutation-2'],
      );
      expect(
        transport.sentRequests[1].endpoint,
        'https://example.com/items?page=1',
      );
      expect(transport.sentRequests[1].idempotencyHeaderId, 'mutation-1');
      expect(await storage.hasPendingRequests(), isFalse);
      expect(await storage.getAllRequests(), isEmpty);
    },
  );
}
