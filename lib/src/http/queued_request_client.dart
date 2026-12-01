import '../connectivity/offline_state.dart';
import '../models/queue_form_field.dart';
import '../models/queue_item.dart';
import '../policy/queue_config.dart';
import '../policy/queue_send_policy.dart';
import '../ports/connectivity_monitor.dart';
import '../ports/queue_clock.dart';
import '../ports/queue_http_transport.dart';
import '../ports/queue_id_generator.dart';
import '../ports/queue_storage.dart';
import 'queued_request_result.dart';
import 'url_query.dart';

/// Submits domain-agnostic mutations that either go straight to the transport
/// or are persisted in the queue to preserve FIFO ordering.
///
/// The client follows the original enqueueing rules: when any item is already
/// pending, or when the mutation is Wi-Fi-only and Wi-Fi is unavailable, it
/// persists the mutation without attempting a send. Otherwise it tries the
/// send immediately and only persists on network, timeout or conflict failures.
class QueuedRequestClient {
  /// Creates a queued request client from its injected ports.
  QueuedRequestClient({
    required this.storage,
    required this.transport,
    required this.connectivity,
    required this.clock,
    required this.idGenerator,
    this.config = const QueueConfig(),
    this.offlineState,
  });

  /// The persistence backend used to write queued mutations.
  final QueueStorage storage;

  /// The transport used to attempt immediate sends.
  final QueueHttpTransport transport;

  /// The connectivity source used to enforce the Wi-Fi-only restriction.
  final ConnectivityMonitor connectivity;

  /// The clock supplying the enqueue timestamp.
  final QueueClock clock;

  /// The generator used to create identifiers and idempotency keys.
  final QueueIdGenerator idGenerator;

  /// The configuration used to interpret conflict statuses.
  final QueueConfig config;

  /// The optional offline state used to block normal mutations.
  final OfflineState? offlineState;

  /// Submits a mutation, returning how it was handled.
  ///
  /// [queryParameters] are merged into [url] before persistence or sending.
  /// [requestId] is reused as both the item identifier and the initial
  /// idempotency key; when omitted a new identifier is generated.
  Future<QueuedRequestResult> submit({
    required String method,
    required String url,
    Map<String, dynamic>? queryParameters,
    Object? body,
    List<QueueFormField>? formData,
    bool sendOnlyInWifi = false,
    String? msgAlertError,
    String? msgAlertContent,
    String? requestId,
    bool ignoreOfflineMode = false,
  }) async {
    final String id = requestId ?? idGenerator.generate();
    final QueueItem item = QueueItem(
      id: id,
      method: method,
      endpoint: mergeUrlWithQuery(url, queryParameters),
      body: body,
      formData: formData,
      timestamp: clock.now().millisecondsSinceEpoch,
      msgAlertError: msgAlertError,
      msgAlertContent: msgAlertContent,
      sendOnlyInWifi: sendOnlyInWifi,
      idempotencyHeaderId: id,
    );

    final bool blockedByOfflineState = !ignoreOfflineMode &&
        (offlineState?.isOfflineMode == true ||
            await storage.hasNoWifiOnlyPendingRequests());
    if (blockedByOfflineState) {
      await storage.upsert(item.id, item);
      return QueuedRequestResult.enqueued;
    }

    if (await storage.hasPendingRequests()) {
      await storage.upsert(item.id, item);
      return QueuedRequestResult.enqueued;
    }

    if (sendOnlyInWifi && connectivity.connectionType != ConnectionType.wifi) {
      await storage.upsert(item.id, item);
      return QueuedRequestResult.wifiUnavailable;
    }

    final QueueHttpResponse response;
    try {
      response = await transport.send(item);
    } catch (failure) {
      if (isOfflineQueueFailure(failure)) {
        offlineState?.recordOfflineFailure();
        await _persistAfterFailedSend(item);
        return QueuedRequestResult.enqueued;
      }
      rethrow;
    }

    if (response.isSuccess) {
      return QueuedRequestResult.sent(response);
    }

    final int? statusCode = response.statusCode;
    if (statusCode == null || statusCode == config.conflictStatusCode) {
      await _persistAfterFailedSend(item);
      return QueuedRequestResult.enqueued;
    }

    return QueuedRequestResult.failed(response);
  }

  Future<void> _persistAfterFailedSend(QueueItem item) {
    final QueueItem stored = item.copyWith(sendOnlyInWifi: false);
    return storage.upsert(stored.id, stored);
  }
}
