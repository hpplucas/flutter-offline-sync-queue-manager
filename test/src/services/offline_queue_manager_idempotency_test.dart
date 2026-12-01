import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/queue_auth_hook.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/services/offline_queue_manager.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

import '../helpers/fakes.dart';

class FakeQueueAuthHook implements QueueAuthHook {
  FakeQueueAuthHook({this.replacementKey});

  final String? replacementKey;
  int unauthorizedCalls = 0;
  int logoutCalls = 0;

  @override
  Future<String?> onUnauthorized(QueueItem request) async {
    unauthorizedCalls++;
    return replacementKey;
  }

  @override
  Future<void> onLogout() async {
    logoutCalls++;
  }
}

QueueItem buildItem({
  String id = 'first',
  String? idempotencyHeaderId,
}) {
  return QueueItem(
    id: id,
    method: 'POST',
    endpoint: 'https://example.com/$id',
    timestamp: 1,
    idempotencyHeaderId: idempotencyHeaderId,
  );
}

OfflineQueueManager buildManager({
  required InMemoryQueueStorage storage,
  required FakeQueueHttpTransport transport,
  QueueAuthHook? authHook,
}) {
  return OfflineQueueManager(
    storage: storage,
    transport: transport,
    connectivity: FakeConnectivityMonitor(
      internetStatus: InternetStatus.connected,
      connectionType: ConnectionType.wifi,
    ),
    authHook: authHook,
  );
}

void main() {
  group('OfflineQueueManager idempotency', () {
    test('resends a persisted item using its current key', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final QueueItem item = buildItem(idempotencyHeaderId: 'current-key');
      await storage.upsert(item.id, item);
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
      );
      final OfflineQueueManager manager = buildManager(
        storage: storage,
        transport: transport,
      );

      await manager.processQueue();

      expect(
        transport.sentRequests.single.idempotencyHeaderId,
        'current-key',
      );
      expect(await storage.hasPendingRequests(), isFalse);
    });

    test('persists the replacement key after a 401 and retries with it',
        () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final QueueItem item = buildItem(idempotencyHeaderId: 'original');
      await storage.upsert(item.id, item);
      int attempts = 0;
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async {
          attempts++;
          return attempts == 1
              ? const QueueHttpResponse(statusCode: 401)
              : const QueueHttpResponse(statusCode: 200);
        },
      );
      final FakeQueueAuthHook authHook =
          FakeQueueAuthHook(replacementKey: 'rotated');
      final OfflineQueueManager manager = buildManager(
        storage: storage,
        transport: transport,
        authHook: authHook,
      );

      await manager.processQueue();

      expect(transport.sentRequests.single.idempotencyHeaderId, 'original');
      expect(authHook.unauthorizedCalls, 1);
      final QueueItem? retained = await storage.getById('first');
      expect(retained, isNotNull);
      expect(retained!.idempotencyHeaderId, 'rotated');

      await manager.processQueue();

      expect(
        transport.sentRequests.last.idempotencyHeaderId,
        'rotated',
      );
      expect(await storage.hasPendingRequests(), isFalse);
    });

    test('persists the key returned by the transport after a 401', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final QueueItem item = buildItem(idempotencyHeaderId: 'original');
      await storage.upsert(item.id, item);
      int attempts = 0;
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async {
          attempts++;
          return attempts == 1
              ? const QueueHttpResponse(
                  statusCode: 401,
                  idempotencyHeaderId: 'rotated-by-transport',
                )
              : const QueueHttpResponse(statusCode: 200);
        },
      );
      final OfflineQueueManager manager = buildManager(
        storage: storage,
        transport: transport,
      );

      await manager.processQueue();

      final QueueItem? retained = await storage.getById('first');
      expect(retained, isNotNull);
      expect(retained!.idempotencyHeaderId, 'rotated-by-transport');

      await manager.processQueue();

      expect(
        transport.sentRequests.last.idempotencyHeaderId,
        'rotated-by-transport',
      );
      expect(await storage.hasPendingRequests(), isFalse);
    });

    test('preserves the key on a conflict', () async {
      final InMemoryQueueStorage storage = InMemoryQueueStorage();
      final QueueItem item = buildItem(idempotencyHeaderId: 'stable');
      await storage.upsert(item.id, item);
      int attempts = 0;
      final FakeQueueHttpTransport transport = FakeQueueHttpTransport(
        (QueueItem request) async {
          attempts++;
          return attempts == 1
              ? const QueueHttpResponse(statusCode: 409)
              : const QueueHttpResponse(statusCode: 200);
        },
      );
      final FakeQueueAuthHook authHook =
          FakeQueueAuthHook(replacementKey: 'rotated');
      final OfflineQueueManager manager = buildManager(
        storage: storage,
        transport: transport,
        authHook: authHook,
      );

      await manager.processQueue();

      expect(transport.sentRequests.single.idempotencyHeaderId, 'stable');
      expect(authHook.unauthorizedCalls, 0);
      final QueueItem? retained = await storage.getById('first');
      expect(retained, isNotNull);
      expect(retained!.idempotencyHeaderId, 'stable');

      await manager.processQueue();

      expect(transport.sentRequests.last.idempotencyHeaderId, 'stable');
      expect(await storage.hasPendingRequests(), isFalse);
    });
  });
}
