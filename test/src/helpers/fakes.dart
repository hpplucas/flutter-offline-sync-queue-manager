import 'dart:async';

import 'package:offline_sync_queue/src/models/queue_item.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/queue_alert_port.dart';
import 'package:offline_sync_queue/src/ports/queue_clock.dart';
import 'package:offline_sync_queue/src/ports/queue_http_transport.dart';
import 'package:offline_sync_queue/src/ports/queue_id_generator.dart';
import 'package:offline_sync_queue/src/ports/queue_notification_port.dart';

class FakeQueueClock implements QueueClock {
  FakeQueueClock(this.current);

  DateTime current;

  @override
  DateTime now() => current;
}

class SequentialQueueIdGenerator implements QueueIdGenerator {
  SequentialQueueIdGenerator({this.prefix = 'id'});

  final String prefix;
  int _counter = 0;

  @override
  String generate() => '$prefix-${++_counter}';
}

class FakeConnectivityMonitor implements ConnectivityMonitor {
  FakeConnectivityMonitor({
    this.internetStatus = InternetStatus.connected,
    this.connectionType = ConnectionType.wifi,
  });

  @override
  InternetStatus internetStatus;

  @override
  ConnectionType connectionType;

  final StreamController<InternetStatus> _internetStatusController =
      StreamController<InternetStatus>.broadcast();
  final StreamController<ConnectionType> _connectionTypeController =
      StreamController<ConnectionType>.broadcast();

  @override
  Stream<InternetStatus> get onInternetStatusChanged =>
      _internetStatusController.stream;

  @override
  Stream<ConnectionType> get onConnectionTypeChanged =>
      _connectionTypeController.stream;

  @override
  Future<void> refresh() async {}

  @override
  Future<void> dispose() async {
    await _internetStatusController.close();
    await _connectionTypeController.close();
  }
}

typedef FakeTransportHandler = Future<QueueHttpResponse> Function(
  QueueItem request,
);

class FakeQueueHttpTransport implements QueueHttpTransport {
  FakeQueueHttpTransport(this._handler);

  final FakeTransportHandler _handler;
  final List<QueueItem> sentRequests = <QueueItem>[];

  @override
  Future<QueueHttpResponse> send(QueueItem request) {
    sentRequests.add(request);
    return _handler(request);
  }
}

class RecordedNotification {
  const RecordedNotification({this.title, this.message});

  final String? title;
  final String? message;
}

class RecordingNotificationPort implements QueueNotificationPort {
  final List<RecordedNotification> notifications = <RecordedNotification>[];

  @override
  Future<void> notifyFailure({String? title, String? message}) async {
    notifications.add(RecordedNotification(title: title, message: message));
  }
}

class RecordedAlert {
  const RecordedAlert({this.title, this.content});

  final String? title;
  final String? content;
}

class RecordingAlertPort implements QueueAlertPort {
  final List<RecordedAlert> alerts = <RecordedAlert>[];

  @override
  Future<void> showAlert({String? title, String? content}) async {
    alerts.add(RecordedAlert(title: title, content: content));
  }
}
