import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/connectivity/offline_state.dart';
import 'package:offline_sync_queue/src/errors/queue_exceptions.dart';
import 'package:offline_sync_queue/src/http/queued_request_client.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/policy/queue_config.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

import '../helpers/fakes.dart';

const QueueConfig offlineConfig = QueueConfig(
  offlineTriggerAttempts: 1,
  offlineModeDuration: Duration(minutes: 5),
);

OfflineState buildOfflineState(FakeQueueClock clock) {
  return OfflineState(clock: clock, config: offlineConfig);
}

QueuedRequestClient buildClient({
  required InMemoryQueueStorage storage,
  required FakeQueueHttpTransport transport,
  required OfflineState offlineState,
}) {
  return QueuedRequestClient(
    storage: storage,
    transport: transport,
    connectivity: FakeConnectivityMonitor(
      connectionType: ConnectionType.mobile,
    ),
    clock: FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(1)),
    idGenerator: SequentialQueueIdGenerator(),
    offlineState: offlineState,
  );
}

void main() {
  group('QueuedRequestClient offline mode blocking', () {
    test('enqueues a normal mutation during offline mode without sending',
        () async {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState offlineState = buildOfflineState(clock)
        ..recordOfflineFailure();
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
        offlineState: offlineState,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        body: <String, dynamic>{'x': 1},
      );

      expect(offlineState.isOfflineMode, isTrue);
      expect(result.isEnqueued, isTrue);
      expect(transport.sentRequests, isEmpty);
      expect(await storage.hasPendingRequests(), isTrue);
    });

    test('allows a mutation that ignores offline mode', () async {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState offlineState = buildOfflineState(clock)
        ..recordOfflineFailure();
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
        offlineState: offlineState,
      );

      final result = await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
        body: <String, dynamic>{'x': 1},
        ignoreOfflineMode: true,
      );

      expect(result.isSent, isTrue);
      expect(transport.sentRequests, hasLength(1));
      expect(await storage.hasPendingRequests(), isFalse);
    });

    test('records offline failures that trigger the offline window', () async {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState offlineState = buildOfflineState(clock);
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async =>
            throw const NetworkErrorException('offline'),
      );
      final QueuedRequestClient client = buildClient(
        storage: storage,
        transport: transport,
        offlineState: offlineState,
      );

      await client.submit(
        method: 'POST',
        url: 'https://example.com/items',
      );

      expect(offlineState.isOfflineMode, isTrue);
    });
  });
}
