import '../models/queue_item.dart';
import '../policy/queue_send_policy.dart';
import '../policy/queue_send_result.dart';
import '../ports/connectivity_monitor.dart';
import '../ports/queue_alert_port.dart';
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
    this.policy = const QueueSendPolicy(),
    this.notification,
    this.alert,
    this.onItemError,
  });

  /// The persistence backend holding the queue.
  final QueueStorage storage;

  /// The transport used to send queued items.
  final QueueHttpTransport transport;

  /// The connectivity source used to gate and route the cycle.
  final ConnectivityMonitor connectivity;

  /// The policy classifying each attempt.
  final QueueSendPolicy policy;

  /// The optional notification port used on permanent failure.
  final QueueNotificationPort? notification;

  /// The optional alert port used on permanent failure.
  final QueueAlertPort? alert;

  /// The optional handler invoked on unexpected per-item failures.
  final QueueItemErrorHandler? onItemError;

  bool _isProcessingQueue = false;

  /// Whether a processing cycle is currently running.
  bool get isProcessing => _isProcessingQueue;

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
        return policy.classifyFailure(failure);
      }
      rethrow;
    }

    final QueueSendResult result = policy.classify(response);
    if (result.remove && !response.isSuccess) {
      await _notifyPermanentFailure(item);
    }
    return result;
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
