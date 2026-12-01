import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/connectivity/in_memory_connectivity_monitor.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/policy/queue_config.dart';
import 'package:offline_sync_queue/src/services/offline_queue_manager.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

import '../helpers/fakes.dart';

class CountingQueueManager extends OfflineQueueManager {
  CountingQueueManager({
    required super.storage,
    required super.transport,
    required super.connectivity,
    super.config,
  });

  int cycles = 0;

  @override
  Future<void> processQueue() async {
    cycles++;
  }
}

CountingQueueManager buildCountingManager(
  InMemoryConnectivityMonitor connectivity, {
  QueueConfig config = const QueueConfig(),
}) {
  return CountingQueueManager(
    storage: InMemoryQueueStorage(),
    transport: FakeQueueHttpTransport(
      (QueueItem request) async => const QueueHttpResponse(statusCode: 200),
    ),
    connectivity: connectivity,
    config: config,
  );
}

void main() {
  group('OfflineQueueManager revival triggers', () {
    test('requests processing when the internet connects', () {
      fakeAsync((FakeAsync async) {
        final InMemoryConnectivityMonitor connectivity =
            InMemoryConnectivityMonitor(
          internetStatus: InternetStatus.disconnected,
          connectionType: ConnectionType.mobile,
        );
        final CountingQueueManager manager = buildCountingManager(connectivity);

        manager.init();
        expect(manager.cycles, 0);

        connectivity.setInternetStatus(InternetStatus.connected);
        async.flushMicrotasks();

        expect(manager.cycles, 1);

        manager.dispose();
        connectivity.dispose();
        async.flushMicrotasks();
      });
    });

    test('requests processing when Wi-Fi connects with internet', () {
      fakeAsync((FakeAsync async) {
        final InMemoryConnectivityMonitor connectivity =
            InMemoryConnectivityMonitor(
          internetStatus: InternetStatus.connected,
          connectionType: ConnectionType.mobile,
        );
        final CountingQueueManager manager = buildCountingManager(connectivity);

        manager.init();
        connectivity.setConnectionType(ConnectionType.wifi);
        async.flushMicrotasks();

        expect(manager.cycles, 1);

        manager.dispose();
        connectivity.dispose();
        async.flushMicrotasks();
      });
    });

    test('requests processing on every periodic revival interval', () {
      fakeAsync((FakeAsync async) {
        final InMemoryConnectivityMonitor connectivity =
            InMemoryConnectivityMonitor();
        final CountingQueueManager manager = buildCountingManager(
          connectivity,
          config: const QueueConfig(
            queueRevivalInterval: Duration(seconds: 10),
          ),
        );

        manager.init();
        async.elapse(const Duration(seconds: 10));
        expect(manager.cycles, 1);

        async.elapse(const Duration(seconds: 10));
        expect(manager.cycles, 2);

        manager.dispose();
        connectivity.dispose();
      });
    });
  });

  group('OfflineQueueManager idempotent initialization', () {
    test('reinitializing does not duplicate timer triggers', () {
      fakeAsync((FakeAsync async) {
        final InMemoryConnectivityMonitor connectivity =
            InMemoryConnectivityMonitor();
        final CountingQueueManager manager = buildCountingManager(
          connectivity,
          config: const QueueConfig(
            queueRevivalInterval: Duration(seconds: 10),
          ),
        );

        manager.init();
        manager.init();

        async.elapse(const Duration(seconds: 10));
        expect(manager.cycles, 1);

        manager.dispose();
        connectivity.dispose();
      });
    });

    test('reinitializing does not duplicate connectivity triggers', () {
      fakeAsync((FakeAsync async) {
        final InMemoryConnectivityMonitor connectivity =
            InMemoryConnectivityMonitor(
          internetStatus: InternetStatus.disconnected,
        );
        final CountingQueueManager manager = buildCountingManager(connectivity);

        manager.init();
        manager.init();

        connectivity.setInternetStatus(InternetStatus.connected);
        async.flushMicrotasks();

        expect(manager.cycles, 1);

        manager.dispose();
        connectivity.dispose();
        async.flushMicrotasks();
      });
    });

    test('dispose cancels the registered triggers', () {
      fakeAsync((FakeAsync async) {
        final InMemoryConnectivityMonitor connectivity =
            InMemoryConnectivityMonitor(
          internetStatus: InternetStatus.disconnected,
        );
        final CountingQueueManager manager = buildCountingManager(
          connectivity,
          config: const QueueConfig(
            queueRevivalInterval: Duration(seconds: 10),
          ),
        );

        manager.init();
        manager.dispose();

        async.elapse(const Duration(seconds: 10));
        connectivity.setInternetStatus(InternetStatus.connected);
        async.flushMicrotasks();

        expect(manager.cycles, 0);

        connectivity.dispose();
        async.flushMicrotasks();
      });
    });

    test('initialization alone does not consume the queue', () {
      fakeAsync((FakeAsync async) {
        final InMemoryConnectivityMonitor connectivity =
            InMemoryConnectivityMonitor();
        final CountingQueueManager manager = buildCountingManager(connectivity);

        manager.init();
        async.flushMicrotasks();

        expect(manager.cycles, 0);

        manager.dispose();
        connectivity.dispose();
        async.flushMicrotasks();
      });
    });
  });
}
