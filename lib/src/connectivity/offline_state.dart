import '../policy/queue_config.dart';
import '../ports/connectivity_monitor.dart';
import '../ports/queue_clock.dart';

/// Tracks offline failures and the hysteresis window that gates offline mode.
///
/// Failures classified as offline are counted within
/// [QueueConfig.offlineWindowDuration]; reaching
/// [QueueConfig.offlineTriggerAttempts] activates offline mode for
/// [QueueConfig.offlineModeDuration]. Connecting to Wi-Fi with internet clears
/// both the failures and the offline mode.
class OfflineState {
  /// Creates an offline state using [clock] and [config].
  OfflineState({required this.clock, this.config = const QueueConfig()});

  /// The clock used to timestamp failures and evaluate the windows.
  final QueueClock clock;

  /// The configuration providing the window, limit and duration.
  final QueueConfig config;

  final List<DateTime> _offlineFailures = <DateTime>[];
  DateTime? _offlineModeStartedAt;

  /// Whether offline mode is currently active.
  ///
  /// Offline mode expires automatically once
  /// [QueueConfig.offlineModeDuration] elapses.
  bool get isOfflineMode {
    final DateTime? startedAt = _offlineModeStartedAt;
    if (startedAt == null) {
      return false;
    }
    if (clock.now().difference(startedAt) >= config.offlineModeDuration) {
      _offlineModeStartedAt = null;
      return false;
    }
    return true;
  }

  /// Registers one offline failure and activates offline mode when the number
  /// of failures within the window reaches the configured limit.
  void recordOfflineFailure() {
    final DateTime now = clock.now();
    _offlineFailures.removeWhere(
      (DateTime failure) =>
          now.difference(failure) > config.offlineWindowDuration,
    );
    _offlineFailures.add(now);

    if (_offlineFailures.length >= config.offlineTriggerAttempts) {
      _offlineModeStartedAt = now;
      _offlineFailures.clear();
    }
  }

  /// Updates the state from the current connectivity values.
  ///
  /// Connecting to Wi-Fi with internet ends offline mode.
  void recordConnection(InternetStatus status, ConnectionType type) {
    if (status == InternetStatus.connected && type == ConnectionType.wifi) {
      clear();
    }
  }

  /// Clears the recorded failures and deactivates offline mode.
  void clear() {
    _offlineFailures.clear();
    _offlineModeStartedAt = null;
  }
}
