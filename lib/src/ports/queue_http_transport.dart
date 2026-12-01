import '../models/queue_item.dart';

/// The outcome of a single HTTP attempt.
class QueueHttpResponse {
  /// Creates an HTTP outcome.
  const QueueHttpResponse({
    this.statusCode,
    this.data,
    this.idempotencyHeaderId,
  });

  /// The HTTP status code, or `null` when the attempt produced no status.
  final int? statusCode;

  /// The decoded response body, when present.
  final Object? data;

  /// The idempotency key actually used for the attempt, when known.
  final String? idempotencyHeaderId;

  /// Whether the status code represents a successful response.
  bool get isSuccess =>
      statusCode != null && statusCode! >= 200 && statusCode! < 300;
}

/// Executes a queued request, returning a classified outcome.
///
/// Implementations must throw `NetworkErrorException` on network failures and
/// timeouts; HTTP error statuses are returned in [QueueHttpResponse].
abstract class QueueHttpTransport {
  /// Sends [request] to the server.
  Future<QueueHttpResponse> send(QueueItem request);
}
