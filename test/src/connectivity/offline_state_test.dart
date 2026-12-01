import 'package:flutter_test/flutter_test.dart';
import 'package:offline_sync_queue/src/connectivity/offline_state.dart';
import 'package:offline_sync_queue/src/ports/connectivity_monitor.dart';
import 'package:offline_sync_queue/src/policy/queue_config.dart';

import '../helpers/fakes.dart';

const QueueConfig config = QueueConfig(
  offlineWindowDuration: Duration(minutes: 1),
  offlineTriggerAttempts: 3,
  offlineModeDuration: Duration(minutes: 5),
);

OfflineState buildState(FakeQueueClock clock) {
  return OfflineState(clock: clock, config: config);
}

void main() {
  group('OfflineState hysteresis', () {
    test('activates offline mode when the failure limit is reached', () {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState state = buildState(clock);

      state.recordOfflineFailure();
      clock.current = clock.current.add(const Duration(seconds: 30));
      state.recordOfflineFailure();
      expect(state.isOfflineMode, isFalse);

      clock.current = clock.current.add(const Duration(seconds: 29));
      state.recordOfflineFailure();
      expect(state.isOfflineMode, isTrue);
    });

    test('expires offline mode after the configured duration', () {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState state = buildState(clock);

      for (int i = 0; i < config.offlineTriggerAttempts; i++) {
        state.recordOfflineFailure();
      }
      expect(state.isOfflineMode, isTrue);

      clock.current = clock.current.add(const Duration(minutes: 5));
      expect(state.isOfflineMode, isFalse);
    });

    test('discards failures outside the window', () {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState state = buildState(clock);

      state.recordOfflineFailure();
      clock.current = clock.current.add(const Duration(minutes: 2));
      state.recordOfflineFailure();
      clock.current = clock.current.add(const Duration(seconds: 1));
      state.recordOfflineFailure();

      expect(state.isOfflineMode, isFalse);
    });

    test('connecting to Wi-Fi with internet ends offline mode', () {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState state = buildState(clock);

      for (int i = 0; i < config.offlineTriggerAttempts; i++) {
        state.recordOfflineFailure();
      }
      expect(state.isOfflineMode, isTrue);

      state.recordConnection(
        InternetStatus.connected,
        ConnectionType.wifi,
      );

      expect(state.isOfflineMode, isFalse);
    });

    test('other connection types do not end offline mode', () {
      final FakeQueueClock clock =
          FakeQueueClock(DateTime.fromMillisecondsSinceEpoch(0));
      final OfflineState state = buildState(clock);

      for (int i = 0; i < config.offlineTriggerAttempts; i++) {
        state.recordOfflineFailure();
      }

      state.recordConnection(
        InternetStatus.connected,
        ConnectionType.mobile,
      );

      expect(state.isOfflineMode, isTrue);
    });
  });
}
