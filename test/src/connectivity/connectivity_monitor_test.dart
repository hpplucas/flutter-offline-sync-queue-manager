import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/connectivity/in_memory_connectivity_monitor.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';

void main() {
  group('InMemoryConnectivityMonitor', () {
    test('notifies listeners when the internet status changes', () async {
      final InMemoryConnectivityMonitor monitor = InMemoryConnectivityMonitor(
        internetStatus: InternetStatus.connected,
        connectionType: ConnectionType.wifi,
      );
      final List<InternetStatus> statuses = <InternetStatus>[];
      final StreamSubscription<InternetStatus> subscription =
          monitor.onInternetStatusChanged.listen(statuses.add);

      expect(monitor.internetStatus, InternetStatus.connected);
      monitor.setInternetStatus(InternetStatus.disconnected);
      monitor.setInternetStatus(InternetStatus.connected);
      await Future<void>.delayed(Duration.zero);

      expect(
        statuses,
        <InternetStatus>[
          InternetStatus.disconnected,
          InternetStatus.connected,
        ],
      );
      expect(monitor.internetStatus, InternetStatus.connected);

      await subscription.cancel();
      await monitor.dispose();
    });

    test('notifies listeners when the connection type changes', () async {
      final InMemoryConnectivityMonitor monitor = InMemoryConnectivityMonitor(
        internetStatus: InternetStatus.connected,
        connectionType: ConnectionType.mobile,
      );
      final List<ConnectionType> types = <ConnectionType>[];
      final StreamSubscription<ConnectionType> subscription =
          monitor.onConnectionTypeChanged.listen(types.add);

      monitor.setConnectionType(ConnectionType.wifi);
      await Future<void>.delayed(Duration.zero);

      expect(types, <ConnectionType>[ConnectionType.wifi]);
      expect(monitor.connectionType, ConnectionType.wifi);

      await subscription.cancel();
      await monitor.dispose();
    });

    test('does not notify when the value is set to the same status', () async {
      final InMemoryConnectivityMonitor monitor = InMemoryConnectivityMonitor(
        internetStatus: InternetStatus.connected,
      );
      final List<InternetStatus> statuses = <InternetStatus>[];
      final StreamSubscription<InternetStatus> subscription =
          monitor.onInternetStatusChanged.listen(statuses.add);

      monitor.setInternetStatus(InternetStatus.connected);
      await Future<void>.delayed(Duration.zero);

      expect(statuses, isEmpty);

      await subscription.cancel();
      await monitor.dispose();
    });
  });
}
