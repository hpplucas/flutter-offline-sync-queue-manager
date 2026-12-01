import '../ports/queue_http_transport.dart';

/// The outcome of submitting a mutation through the queued request client.
enum QueuedRequestStatus {
  /// The mutation was sent immediately and the server answered successfully.
  sent,

  /// The mutation was persisted in the queue without being sent.
  enqueued,

  /// The mutation requires Wi-Fi but the current connection is not Wi-Fi.
  wifiUnavailable,

  /// The server answered with a permanent failure that was not enqueued.
  failed,
}

/// The result of submitting a mutation through the queued request client.
class QueuedRequestResult {
  const QueuedRequestResult._(this.status, [this.response]);

  /// The mutation was sent immediately; [response] carries the real outcome.
  const QueuedRequestResult.sent(QueueHttpResponse response)
      : this._(QueuedRequestStatus.sent, response);

  /// The mutation failed permanently; [response] carries the error status.
  const QueuedRequestResult.failed(QueueHttpResponse response)
      : this._(QueuedRequestStatus.failed, response);

  /// The mutation was persisted in the queue without being sent.
  static const QueuedRequestResult enqueued =
      QueuedRequestResult._(QueuedRequestStatus.enqueued);

  /// The mutation requires Wi-Fi, which is currently unavailable.
  static const QueuedRequestResult wifiUnavailable =
      QueuedRequestResult._(QueuedRequestStatus.wifiUnavailable);

  /// The classification of this result.
  final QueuedRequestStatus status;

  /// The transport response associated with a sent or failed result.
  final QueueHttpResponse? response;

  /// Whether the mutation was sent immediately.
  bool get isSent => status == QueuedRequestStatus.sent;

  /// Whether the mutation was persisted in the queue.
  bool get isEnqueued => status == QueuedRequestStatus.enqueued;

  /// Whether the mutation requires Wi-Fi and Wi-Fi is unavailable.
  bool get isWifiUnavailable => status == QueuedRequestStatus.wifiUnavailable;

  /// Whether the mutation failed permanently and was not enqueued.
  bool get isFailed => status == QueuedRequestStatus.failed;
}
