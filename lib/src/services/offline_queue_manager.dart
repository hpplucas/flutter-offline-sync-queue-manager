import 'dart:async';

import '../connectivity/offline_state.dart';
import '../models/queue_item.dart';
import '../policy/queue_config.dart';
import '../policy/queue_send_policy.dart';
import '../policy/queue_send_result.dart';
import '../ports/connectivity_monitor.dart';
import '../ports/queue_alert_port.dart';
import '../ports/queue_auth_hook.dart';
import '../ports/queue_http_transport.dart';
import '../ports/queue_notification_port.dart';
import '../ports/queue_storage.dart';

/// Receives unexpected per-item failures so the host can log them.
typedef QueueItemErrorHandler = void Function(
  String message,
  Object error,
  StackTrace stackTrace,
);

/// Consumes the offline queue sequentially, preserving FIFO order.
///
/// Each cycle processes at most one item at a time, removes items on success or
/// permanent failure, retains and stops on transient failures and skips
/// Wi-Fi-only items when Wi-Fi is unavailable.
class OfflineQueueManager {
  /// Creates a queue manager from its injected ports.
  OfflineQueueManager({
    required this.storage,
    required this.transport,
    required this.connectivity,
    this.config = const QueueConfig(),
    this.policy = const QueueSendPolicy(),
    this.notification,
    this.alert,
    this.authHook,
    this.offlineState,
    this.onItemError,
  });

  /// The persistence backend holding the queue.
  final QueueStorage storage;

  /// The transport used to send queued items.
  final QueueHttpTransport transport;

  /// The connectivity source used to gate and route the cycle.
  final ConnectivityMonitor connectivity;

  /// The configuration providing the revival interval and offline window.
  final QueueConfig config;

  /// The policy classifying each attempt.
  final QueueSendPolicy policy;

  /// The optional notification port used on permanent failure.
  final QueueNotificationPort? notification;

  /// The optional alert port used on permanent failure.
  final QueueAlertPort? alert;

  /// The optional authentication hook used to rotate the key on `401`.
  final QueueAuthHook? authHook;

  /// The optional offline state cleared when Wi-Fi with internet connects.
  final OfflineState? offlineState;

  /// The optional handler invoked on unexpected per-item failures.
  final QueueItemErrorHandler? onItemError;

  bool _isProcessingQueue = false;
  StreamSubscription<InternetStatus>? _internetStatusSubscription;
  StreamSubscription<ConnectionType>? _connectionTypeSubscription;
  Timer? _revivalTimer;

  /// Whether a processing cycle is currently running.
  bool get isProcessing => _isProcessingQueue;

  /// Registers the connectivity and periodic revival triggers.
  ///
  /// Calling this more than once cancels the previous triggers before
  /// registering new ones, so only one set stays active. The queue is not
  /// consumed by [init] itself.
  void init() {
    _cancelTriggers();

    _internetStatusSubscription =
        connectivity.onInternetStatusChanged.listen((InternetStatus status) {
      offlineState?.recordConnection(status, connectivity.connectionType);
      if (status == InternetStatus.connected) {
        unawaited(processQueue());
      }
    });

    _connectionTypeSubscription =
        connectivity.onConnectionTypeChanged.listen((ConnectionType type) {
      offlineState?.recordConnection(connectivity.internetStatus, type);
      if (type == ConnectionType.wifi &&
          connectivity.internetStatus == InternetStatus.connected) {
        unawaited(processQueue());
      }
    });

    _revivalTimer = Timer.periodic(
      config.queueRevivalInterval,
      (Timer _) => unawaited(processQueue()),
    );
  }

  /// Cancels the connectivity listeners and the periodic revival timer.
  void dispose() {
    _cancelTriggers();
  }

  void _cancelTriggers() {
    _internetStatusSubscription?.cancel();
    _internetStatusSubscription = null;
    _connectionTypeSubscription?.cancel();
    _connectionTypeSubscription = null;
    _revivalTimer?.cancel();
    _revivalTimer = null;
  }

  /// Runs a single processing cycle.
  ///
  /// Reentrant calls are ignored while a cycle is active. When there is no
  /// internet at the start of the cycle, nothing is consumed and the guard is
  /// released.
  Future<void> processQueue() async {
    if (_isProcessingQueue) {
      return;
    }
    _isProcessingQueue = true;
    try {
      if (connectivity.internetStatus != InternetStatus.connected) {
        return;
      }

      final List<QueueItem> requests = await storage.getAllRequests();
      for (final QueueItem light in requests) {
        try {
          if (light.sendOnlyInWifi &&
              connectivity.connectionType != ConnectionType.wifi) {
            continue;
          }

          final QueueItem? full = await storage.getById(light.id);
          if (full == null) {
            continue;
          }

          final QueueSendResult result = await _send(full);
          if (result.remove) {
            await storage.remove(light.id);
          }
          if (result.stop) {
            break;
          }
        } catch (failure, stackTrace) {
          onItemError?.call(
            'Unexpected failure processing queue item ${light.id}',
            failure,
            stackTrace,
          );
          continue;
        }
      }
    } finally {
      _isProcessingQueue = false;
    }
  }

  Future<QueueSendResult> _send(QueueItem item) async {
    final QueueHttpResponse response;
    try {
      response = await transport.send(item);
    } catch (failure) {
      if (isOfflineQueueFailure(failure)) {
        offlineState?.recordOfflineFailure();
        return policy.classifyFailure(failure);
      }
      rethrow;
    }

    await _applyResponseKey(item, response);
    if (response.statusCode == 401) {
      await _regenerateKeyAfterUnauthorized(item);
    }

    final QueueSendResult result = policy.classify(response);
    if (result.remove && !response.isSuccess) {
      await _notifyPermanentFailure(item);
    }
    return result;
  }

  Future<void> _applyResponseKey(
    QueueItem item,
    QueueHttpResponse response,
  ) async {
    final String? returnedKey = response.idempotencyHeaderId;
    if (returnedKey == null || returnedKey == item.idempotencyHeaderId) {
      return;
    }
    await storage.update(
      item.id,
      item.copyWith(idempotencyHeaderId: returnedKey),
    );
  }

  Future<void> _regenerateKeyAfterUnauthorized(QueueItem item) async {
    final QueueAuthHook? hook = authHook;
    if (hook == null) {
      return;
    }
    final String? replacementKey = await hook.onUnauthorized(item);
    if (replacementKey == null ||
        replacementKey == item.idempotencyHeaderId) {
      return;
    }
    await storage.update(
      item.id,
      item.copyWith(idempotencyHeaderId: replacementKey),
    );
  }

  Future<void> _notifyPermanentFailure(QueueItem item) async {
    final String? title = item.msgAlertError;
    if (title == null) {
      return;
    }

    final QueueNotificationPort? notificationPort = notification;
    if (notificationPort != null) {
      await notificationPort.notifyFailure(
        title: title,
        message: item.msgAlertContent,
      );
    }

    final QueueAlertPort? alertPort = alert;
    if (alertPort != null) {
      await alertPort.showAlert(title: title, content: item.msgAlertContent);
    }
  }
}
