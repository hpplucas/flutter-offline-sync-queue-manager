import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/errors/queue_exceptions.dart';
import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/queue_alert_port.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/ports/queue_notification_port.dart';
import 'package:offline_sync_queue/src/services/offline_queue_manager.dart';
import 'package:offline_sync_queue/src/storage/in_memory_queue_storage.dart';

import '../helpers/fakes.dart';

QueueItem buildItem({
  required String id,
  int timestamp = 0,
  bool sendOnlyInWifi = false,
  String? msgAlertError,
  String? msgAlertContent,
}) {
  return QueueItem(
    id: id,
    method: 'POST',
    endpoint: 'https://example.com/$id',
    timestamp: timestamp,
    sendOnlyInWifi: sendOnlyInWifi,
    msgAlertError: msgAlertError,
    msgAlertContent: msgAlertContent,
  );
}

class QueueManagerFixture {
  QueueManagerFixture({
    required this.storage,
    required this.transport,
    required this.connectivity,
    required this.manager,
  });

  final InMemoryQueueStorage storage;
  final FakeQueueHttpTransport transport;
  final FakeConnectivityMonitor connectivity;
  final OfflineQueueManager manager;
}

Future<QueueManagerFixture> buildFixture(
  List<QueueItem> items,
  FakeTransportHandler handler, {
  InternetStatus internetStatus = InternetStatus.connected,
  ConnectionType connectionType = ConnectionType.mobile,
  QueueNotificationPort? notification,
  QueueAlertPort? alert,
  QueueItemErrorHandler? onItemError,
}) async {
  final InMemoryQueueStorage storage = InMemoryQueueStorage();
  for (final QueueItem item in items) {
    await storage.upsert(item.id, item);
  }
  final FakeQueueHttpTransport transport = FakeQueueHttpTransport(handler);
  final FakeConnectivityMonitor connectivity = FakeConnectivityMonitor(
    internetStatus: internetStatus,
    connectionType: connectionType,
  );
  final OfflineQueueManager manager = OfflineQueueManager(
    storage: storage,
    transport: transport,
    connectivity: connectivity,
    notification: notification,
    alert: alert,
    onItemError: onItemError,
  );
  return QueueManagerFixture(
    storage: storage,
    transport: transport,
    connectivity: connectivity,
    manager: manager,
  );
}

Future<QueueHttpResponse> successHandler(QueueItem request) async {
  return const QueueHttpResponse(statusCode: 200);
}

Future<void> expectRetention(
  Future<QueueHttpResponse> Function(QueueItem request) failingHandler,
) async {
  final QueueManagerFixture fixture = await buildFixture(
    <QueueItem>[
      buildItem(id: 'first', timestamp: 1),
      buildItem(id: 'second', timestamp: 2),
    ],
    failingHandler,
  );

  await fixture.manager.processQueue();

  expect(
    fixture.transport.sentRequests.map((QueueItem item) => item.id).toList(),
    <String>['first'],
  );
  final List<QueueItem> remaining = await fixture.storage.getAllRequests();
  expect(
    remaining.map((QueueItem item) => item.id).toList(),
    <String>['first', 'second'],
  );
}

void main() {
  group('OfflineQueueManager reentrancy and connectivity', () {
    test('ignores reentrant processing while a cycle is active', () async {
      final Completer<QueueHttpResponse> completer =
          Completer<QueueHttpResponse>();
      final QueueManagerFixture fixture = await buildFixture(
        <QueueItem>[
          buildItem(id: 'first', timestamp: 1),
          buildItem(id: 'second', timestamp: 2),
        ],
        (QueueItem request) => completer.future,
      );

      final Future<void> firstRun = fixture.manager.processQueue();
      await Future<void>.delayed(Duration.zero);

      expect(fixture.manager.isProcessing, isTrue);
      await fixture.manager.processQueue();
      expect(fixture.transport.sentRequests, hasLength(1));

      completer.complete(const QueueHttpResponse(statusCode: 200));
      await firstRun;
      expect(await fixture.storage.hasPendingRequests(), isFalse);
    });

    test('consumes nothing without internet and releases the guard', () async {
      final QueueManagerFixture fixture = await buildFixture(
        <QueueItem>[buildItem(id: 'first', timestamp: 1)],
        successHandler,
        internetStatus: InternetStatus.disconnected,
      );

      await fixture.manager.processQueue();

      expect(fixture.transport.sentRequests, isEmpty);
      expect(await fixture.storage.hasPendingRequests(), isTrue);
      expect(fixture.manager.isProcessing, isFalse);

      fixture.connectivity.internetStatus = InternetStatus.connected;
      await fixture.manager.processQueue();

      expect(fixture.transport.sentRequests, hasLength(1));
      expect(await fixture.storage.hasPendingRequests(), isFalse);
    });
  });

  group('OfflineQueueManager FIFO consumption', () {
    test('sends items in ascending timestamp order', () async {
      final QueueManagerFixture fixture = await buildFixture(
        <QueueItem>[
          buildItem(id: 'third', timestamp: 3),
          buildItem(id: 'first', timestamp: 1),
          buildItem(id: 'second', timestamp: 2),
        ],
        successHandler,
      );

      await fixture.manager.processQueue();

      expect(
        fixture.transport.sentRequests
            .map((QueueItem item) => item.id)
            .toList(),
        <String>['first', 'second', 'third'],
      );
      expect(await fixture.storage.hasPendingRequests(), isFalse);
    });

    test('skips Wi-Fi-only items outside Wi-Fi without blocking', () async {
      final QueueManagerFixture fixture = await buildFixture(
        <QueueItem>[
          buildItem(id: 'first', timestamp: 1),
          buildItem(id: 'wifi-only', timestamp: 2, sendOnlyInWifi: true),
          buildItem(id: 'third', timestamp: 3),
        ],
        successHandler,
        connectionType: ConnectionType.mobile,
      );

      await fixture.manager.processQueue();

      expect(
        fixture.transport.sentRequests
            .map((QueueItem item) => item.id)
            .toList(),
        <String>['first', 'third'],
      );
      final List<QueueItem> remaining = await fixture.storage.getAllRequests();
      expect(
        remaining.map((QueueItem item) => item.id).toList(),
        <String>['wifi-only'],
      );
    });
  });

  group('OfflineQueueManager retention and stop', () {
    test('retains and stops on a network error', () async {
      await expectRetention((QueueItem request) async {
        if (request.id == 'first') {
          throw const NetworkErrorException('offline');
        }
        return const QueueHttpResponse(statusCode: 200);
      });
    });

    test('retains and stops on a timeout', () async {
      await expectRetention((QueueItem request) async {
        if (request.id == 'first') {
          throw TimeoutException('timeout');
        }
        return const QueueHttpResponse(statusCode: 200);
      });
    });

    test('retains and stops on a conflict', () async {
      await expectRetention((QueueItem request) async {
        if (request.id == 'first') {
          return const QueueHttpResponse(statusCode: 409);
        }
        return const QueueHttpResponse(statusCode: 200);
      });
    });

    test('retains and stops on an unauthorized response', () async {
      await expectRetention((QueueItem request) async {
        if (request.id == 'first') {
          return const QueueHttpResponse(statusCode: 401);
        }
        return const QueueHttpResponse(statusCode: 200);
      });
    });

    test('retains and stops on a response without status', () async {
      await expectRetention((QueueItem request) async {
        if (request.id == 'first') {
          return const QueueHttpResponse();
        }
        return const QueueHttpResponse(statusCode: 200);
      });
    });
  });

  group('OfflineQueueManager permanent failures', () {
    test('removes the item and continues when an alert title is configured',
        () async {
      final RecordingNotificationPort notification =
          RecordingNotificationPort();
      final RecordingAlertPort alert = RecordingAlertPort();
      final QueueManagerFixture fixture = await buildFixture(
        <QueueItem>[
          buildItem(
            id: 'first',
            timestamp: 1,
            msgAlertError: 'Send failed',
            msgAlertContent: 'Please try again later',
          ),
          buildItem(id: 'second', timestamp: 2),
        ],
        (QueueItem request) async => request.id == 'first'
            ? const QueueHttpResponse(statusCode: 500)
            : const QueueHttpResponse(statusCode: 200),
        notification: notification,
        alert: alert,
      );

      await fixture.manager.processQueue();

      expect(
        fixture.transport.sentRequests
            .map((QueueItem item) => item.id)
            .toList(),
        <String>['first', 'second'],
      );
      expect(await fixture.storage.hasPendingRequests(), isFalse);
      expect(notification.notifications, hasLength(1));
      expect(notification.notifications.single.title, 'Send failed');
      expect(
        notification.notifications.single.message,
        'Please try again later',
      );
      expect(alert.alerts, hasLength(1));
      expect(alert.alerts.single.title, 'Send failed');
      expect(alert.alerts.single.content, 'Please try again later');
    });

    test('removes the item silently when no alert title is configured',
        () async {
      final RecordingNotificationPort notification =
          RecordingNotificationPort();
      final RecordingAlertPort alert = RecordingAlertPort();
      final QueueManagerFixture fixture = await buildFixture(
        <QueueItem>[
          buildItem(id: 'first', timestamp: 1),
          buildItem(id: 'second', timestamp: 2),
        ],
        (QueueItem request) async => request.id == 'first'
            ? const QueueHttpResponse(statusCode: 500)
            : const QueueHttpResponse(statusCode: 200),
        notification: notification,
        alert: alert,
      );

      await fixture.manager.processQueue();

      expect(await fixture.storage.hasPendingRequests(), isFalse);
      expect(notification.notifications, isEmpty);
      expect(alert.alerts, isEmpty);
    });
  });

  group('OfflineQueueManager unexpected failures', () {
    test('isolates an unexpected exception and continues with next items',
        () async {
      final List<String> errors = <String>[];
      final QueueManagerFixture fixture = await buildFixture(
        <QueueItem>[
          buildItem(id: 'first', timestamp: 1),
          buildItem(id: 'middle', timestamp: 2),
          buildItem(id: 'last', timestamp: 3),
        ],
        (QueueItem request) async {
          if (request.id == 'middle') {
            throw StateError('boom');
          }
          return const QueueHttpResponse(statusCode: 200);
        },
        onItemError: (String message, Object error, StackTrace stackTrace) {
          errors.add(message);
        },
      );

      await fixture.manager.processQueue();

      expect(
        fixture.transport.sentRequests
            .map((QueueItem item) => item.id)
            .toList(),
        <String>['first', 'middle', 'last'],
      );
      final List<QueueItem> remaining = await fixture.storage.getAllRequests();
      expect(
        remaining.map((QueueItem item) => item.id).toList(),
        <String>['middle'],
      );
      expect(errors, hasLength(1));
    });
  });
}
